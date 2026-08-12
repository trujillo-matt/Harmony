import Foundation
import CryptoKit
import MusicKit
import SwiftData

enum SyncStage: Int, CaseIterable {
    case library
    case recentlyPlayed
    case heavyRotation
    case recommendations

    var label: String {
        switch self {
        case .library: return "Reading library"
        case .recentlyPlayed: return "Reading recently played"
        case .heavyRotation: return "Reading heavy rotation"
        case .recommendations: return "Collecting discovery candidates"
        }
    }

    var fractionComplete: Double {
        Double(rawValue) / Double(SyncStage.allCases.count)
    }
}

struct SyncSummary {
    var librarySongCount: Int
    var recentlyPlayedCount: Int
    var heavyRotationCount: Int
    var recommendationCandidateCount: Int
    var warnings: [String]
    /// True when the fresh snapshot's library is nearly identical to the other
    /// profile's — a strong hint the account wasn't switched in Music.app.
    var sameAccountSuspected: Bool
}

@MainActor
enum SnapshotService {
    /// Fetches all Apple Music data for the currently active system account
    /// and atomically replaces `profile`'s cached snapshot. Nothing is written
    /// to SwiftData unless the critical stages succeed, so a failed or aborted
    /// sync keeps the previous snapshot intact.
    static func sync(
        profile: Profile,
        otherProfile: Profile?,
        context: ModelContext,
        progress: @escaping @MainActor (SyncStage, String) -> Void
    ) async throws -> SyncSummary {
        try await MusicAuthService.preflight()

        var warnings: [String] = []
        var pending = PendingSnapshot()

        // Library — the critical stage; failure aborts the whole sync.
        progress(.library, "Starting…")
        let librarySongs = try await withOneRetry {
            try await LibraryFetcher.fetchAllLibrarySongs { count in
                Task { @MainActor in progress(.library, "\(count) songs…") }
            }
        }
        for song in librarySongs {
            pending.upsert(song: song, fallbackGenres: [], flag: \.inLibrary)
        }

        // Recently played — capped at 50 by Apple; non-fatal.
        progress(.recentlyPlayed, "Up to 50 tracks…")
        var recentlyPlayedCount = 0
        do {
            let recent = try await withOneRetry { try await RecentlyPlayedFetcher.fetchRecentlyPlayedSongs() }
            recentlyPlayedCount = recent.count
            for song in recent {
                pending.upsert(song: song, fallbackGenres: [], flag: \.inRecentlyPlayed)
            }
        } catch {
            warnings.append("Recently played could not be fetched: \(error.localizedDescription)")
        }

        // Heavy rotation — REST-only endpoint; non-fatal.
        progress(.heavyRotation, "Fetching…")
        var heavyRotationCount = 0
        do {
            let heavy = try await withOneRetry { try await HeavyRotationFetcher.fetchHeavyRotation() }
            heavyRotationCount = heavy.count
            for item in heavy {
                pending.upsert(heavyRotationItem: item)
            }
        } catch {
            warnings.append("Heavy rotation could not be fetched: \(error.localizedDescription)")
        }

        // Recommendation candidates for the deviation feature — non-fatal.
        progress(.recommendations, "Fetching…")
        var candidateCount = 0
        do {
            let candidates = try await withOneRetry { try await RecommendationsFetcher.fetchCandidates() }
            candidateCount = candidates.count
            for candidate in candidates {
                pending.upsert(
                    song: candidate.song,
                    fallbackGenres: candidate.fallbackGenres,
                    flag: \.isRecommendationCandidate
                )
            }
        } catch {
            warnings.append("Recommendations could not be fetched: \(error.localizedDescription)")
        }

        // Commit atomically: replace tracks, meta, fingerprint, timestamp.
        let rows = pending.rows()
        for track in profile.tracks {
            context.delete(track)
        }
        if let oldMeta = profile.meta {
            context.delete(oldMeta)
        }
        profile.tracks = rows
        profile.meta = SnapshotMeta(
            syncDate: Date(),
            librarySongCount: librarySongs.count,
            recentlyPlayedCount: recentlyPlayedCount,
            heavyRotationCount: heavyRotationCount,
            recommendationCandidateCount: candidateCount,
            subscriptionActive: true,
            warnings: warnings
        )
        profile.lastSyncedAt = Date()
        profile.libraryFingerprint = fingerprint(of: rows)
        try context.save()

        var sameAccountSuspected = false
        if let otherProfile, otherProfile.hasSnapshot {
            let jaccard = MatchingEngine.libraryJaccard(
                personA: rows.map(\.engineTrack),
                personB: otherProfile.tracks.map(\.engineTrack)
            )
            sameAccountSuspected = jaccard >= 0.9
        }

        return SyncSummary(
            librarySongCount: librarySongs.count,
            recentlyPlayedCount: recentlyPlayedCount,
            heavyRotationCount: heavyRotationCount,
            recommendationCandidateCount: candidateCount,
            warnings: warnings,
            sameAccountSuspected: sameAccountSuspected
        )
    }

    /// Removes a just-synced snapshot (used when the user confirms the
    /// same-account warning was right).
    static func discardSnapshot(of profile: Profile, context: ModelContext) {
        for track in profile.tracks {
            context.delete(track)
        }
        if let meta = profile.meta {
            context.delete(meta)
        }
        profile.tracks = []
        profile.meta = nil
        profile.lastSyncedAt = nil
        profile.libraryFingerprint = nil
        try? context.save()
    }

    private static func fingerprint(of rows: [SnapshotTrack]) -> String {
        let keys = rows
            .filter { $0.inLibrary && $0.kind == EngineTrack.Kind.song.rawValue }
            .map { TrackKey(title: $0.title, artistName: $0.artistName).normalized }
            .sorted()
            .joined(separator: "\n")
        let digest = SHA256.hash(data: Data(keys.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// MusicKit requests occasionally fail transiently (including on user
    /// token refresh); one retry covers that without masking real failures.
    private static func withOneRetry<T>(_ operation: () async throws -> T) async throws -> T {
        do {
            return try await operation()
        } catch {
            return try await operation()
        }
    }
}

/// Accumulates fetched items and merges duplicates (same normalized
/// title|artist) into single rows carrying combined provenance flags.
private struct PendingSnapshot {
    struct PendingTrack {
        var catalogID: String?
        var title: String
        var artistName: String
        var albumTitle: String?
        var genreNames: [String]
        var kind: EngineTrack.Kind
        var durationSeconds: Double?
        var artworkURL: String?
        var inLibrary = false
        var inRecentlyPlayed = false
        var inHeavyRotation = false
        var isRecommendationCandidate = false
    }

    private var byKey: [String: PendingTrack] = [:]
    private var order: [String] = []

    mutating func upsert(song: Song, fallbackGenres: [String], flag: WritableKeyPath<PendingTrack, Bool>) {
        let genres = song.genreNames.isEmpty ? fallbackGenres : song.genreNames
        var track = PendingTrack(
            catalogID: catalogID(of: song),
            title: song.title,
            artistName: song.artistName,
            albumTitle: song.albumTitle,
            genreNames: genres,
            kind: .song,
            durationSeconds: song.duration,
            artworkURL: song.artwork?.url(width: 120, height: 120)?.absoluteString
        )
        track[keyPath: flag] = true
        merge(track)
    }

    mutating func upsert(heavyRotationItem item: HeavyRotationItem) {
        merge(
            PendingTrack(
                catalogID: item.catalogID,
                title: item.title,
                artistName: item.artistName,
                albumTitle: nil,
                genreNames: item.genreNames,
                kind: item.kind,
                durationSeconds: nil,
                artworkURL: item.artworkURL,
                inHeavyRotation: true
            )
        )
    }

    func rows() -> [SnapshotTrack] {
        order.compactMap { key in
            guard let track = byKey[key] else { return nil }
            return SnapshotTrack(
                catalogID: track.catalogID,
                title: track.title,
                artistName: track.artistName,
                albumTitle: track.albumTitle,
                genreNames: track.genreNames,
                kind: track.kind.rawValue,
                durationSeconds: track.durationSeconds,
                artworkURL: track.artworkURL,
                inLibrary: track.inLibrary,
                inRecentlyPlayed: track.inRecentlyPlayed,
                inHeavyRotation: track.inHeavyRotation,
                isRecommendationCandidate: track.isRecommendationCandidate
            )
        }
    }

    private mutating func merge(_ track: PendingTrack) {
        // Albums and songs can share a title|artist key; keep them distinct.
        let key = track.kind.rawValue + "|" + TrackKey(title: track.title, artistName: track.artistName).normalized
        if var existing = byKey[key] {
            existing.inLibrary = existing.inLibrary || track.inLibrary
            existing.inRecentlyPlayed = existing.inRecentlyPlayed || track.inRecentlyPlayed
            existing.inHeavyRotation = existing.inHeavyRotation || track.inHeavyRotation
            existing.isRecommendationCandidate = existing.isRecommendationCandidate || track.isRecommendationCandidate
            if existing.catalogID == nil { existing.catalogID = track.catalogID }
            if existing.genreNames.isEmpty { existing.genreNames = track.genreNames }
            if existing.artworkURL == nil { existing.artworkURL = track.artworkURL }
            if existing.durationSeconds == nil { existing.durationSeconds = track.durationSeconds }
            if existing.albumTitle == nil { existing.albumTitle = track.albumTitle }
            byKey[key] = existing
        } else {
            byKey[key] = track
            order.append(key)
        }
    }

    /// Library-scoped IDs ("i.xxxx") are account-specific; only catalog IDs
    /// are stored because they are the only IDs comparable across accounts.
    private func catalogID(of song: Song) -> String? {
        let raw = song.id.rawValue
        return raw.hasPrefix("i.") || raw.hasPrefix("l.") ? nil : raw
    }
}
