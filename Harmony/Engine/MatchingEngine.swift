import Foundation

/// Plain value type consumed by the engine layer. Deliberately free of
/// MusicKit and SwiftData so the matching logic is unit-testable offline.
struct EngineTrack: Hashable {
    enum Kind: String {
        case song
        case album
        case playlist
    }

    /// Apple Music catalog ID when known. Library-scoped IDs (the "i.xxxx"
    /// form) are account-specific and are stored as nil here.
    var catalogID: String?
    var title: String
    var artistName: String
    var genreNames: [String]
    var kind: Kind = .song
    var inLibrary = false
    var inRecentlyPlayed = false
    var inHeavyRotation = false
    var isRecommendationCandidate = false
    var durationSeconds: Double?
    var artworkURL: String?

    var key: TrackKey {
        TrackKey(title: title, artistName: artistName)
    }

    /// Listening-strength weight used to rank Tier 2 candidates:
    /// heavy rotation outweighs recent plays, which outweigh mere library presence.
    var provenanceWeight: Int {
        (inHeavyRotation ? 3 : 0) + (inRecentlyPlayed ? 2 : 0) + (inLibrary ? 1 : 0)
    }
}

/// A Tier 2 candidate: a song one person knows (library or heavy rotation)
/// in an artist/genre combination both people share, absent from the other library.
struct NearMatch: Hashable {
    var track: EngineTrack
    var weight: Int
    var ownerSlot: Int
}

/// An artist or genre present in both libraries, with per-person song counts.
struct SharedName: Identifiable, Hashable {
    var name: String
    var countA: Int
    var countB: Int

    var id: String { name }
    var total: Int { countA + countB }
}

struct MatchResult {
    var mutual: [EngineTrack]
    var nearMatches: [NearMatch]
    var deviationPool: [EngineTrack]
    var pairsA: Set<ArtistGenrePair>
    var pairsB: Set<ArtistGenrePair>
    var librarySongCountA: Int
    var librarySongCountB: Int
    var sharedArtists: [SharedName]
    var sharedGenres: [SharedName]

    static let empty = MatchResult(
        mutual: [], nearMatches: [], deviationPool: [],
        pairsA: [], pairsB: [], librarySongCountA: 0, librarySongCountB: 0,
        sharedArtists: [], sharedGenres: []
    )
}

enum MatchingEngine {
    /// Apple stamps the umbrella genre "Music" on nearly every catalog item;
    /// it carries no taste signal, so pair building and genre listing skip it.
    static let umbrellaGenre = "music"

    static func match(personA: [EngineTrack], personB: [EngineTrack]) -> MatchResult {
        let librarySongsA = personA.filter { $0.inLibrary && $0.kind == .song }
        let librarySongsB = personB.filter { $0.inLibrary && $0.kind == .song }

        // --- Tier 1: exact matches, catalog ID first, normalized key second.
        var bByCatalog: [String: EngineTrack] = [:]
        var bByKey: [TrackKey: EngineTrack] = [:]
        for track in librarySongsB {
            if let catalogID = track.catalogID, bByCatalog[catalogID] == nil {
                bByCatalog[catalogID] = track
            }
            if bByKey[track.key] == nil {
                bByKey[track.key] = track
            }
        }

        var mutual: [EngineTrack] = []
        var mutualKeys = Set<TrackKey>()
        var consumedBKeys = Set<TrackKey>()
        for track in librarySongsA.sorted(by: { $0.title < $1.title }) {
            guard !mutualKeys.contains(track.key) else { continue }
            var counterpart: EngineTrack?
            if let catalogID = track.catalogID, let match = bByCatalog[catalogID],
               !consumedBKeys.contains(match.key) {
                counterpart = match
            } else if let match = bByKey[track.key], !consumedBKeys.contains(match.key) {
                counterpart = match
            }
            guard let matched = counterpart else { continue }
            consumedBKeys.insert(matched.key)
            mutualKeys.insert(track.key)
            mutualKeys.insert(matched.key)
            // Prefer the representative that carries a catalog ID so the
            // playlist entry stays playable in-app.
            var representative = track.catalogID != nil ? track : matched
            if representative.catalogID == nil {
                representative.catalogID = track.catalogID ?? matched.catalogID
            }
            mutual.append(representative)
        }

        // --- Tier 2: shared artist/genre pairs, song known to one side only.
        let pairsA = artistGenrePairs(in: personA)
        let pairsB = artistGenrePairs(in: personB)
        let sharedPairs = pairsA.intersection(pairsB)

        let libraryKeysA = Set(librarySongsA.map(\.key))
        let libraryKeysB = Set(librarySongsB.map(\.key))

        var nearMatches: [NearMatch] = []
        var nearMatchKeys = Set<TrackKey>()
        let candidateSources: [(tracks: [EngineTrack], ownKeys: Set<TrackKey>, otherKeys: Set<TrackKey>, slot: Int)] = [
            (personA, libraryKeysA, libraryKeysB, 1),
            (personB, libraryKeysB, libraryKeysA, 2),
        ]
        for source in candidateSources {
            for track in source.tracks {
                guard track.kind == .song,
                      track.inLibrary || track.inHeavyRotation
                else { continue }
                let key = track.key
                guard !mutualKeys.contains(key),
                      !nearMatchKeys.contains(key),
                      !source.otherKeys.contains(key)
                else { continue }
                let trackPairs = pairs(for: track)
                guard !trackPairs.isDisjoint(with: sharedPairs) else { continue }
                nearMatchKeys.insert(key)
                nearMatches.append(NearMatch(track: track, weight: track.provenanceWeight, ownerSlot: source.slot))
            }
        }
        nearMatches.sort { lhs, rhs in
            if lhs.weight != rhs.weight { return lhs.weight > rhs.weight }
            return lhs.track.title < rhs.track.title
        }

        // --- Tier 3 pool: recommendation candidates unknown to both libraries.
        var deviationPool: [EngineTrack] = []
        var deviationKeys = Set<TrackKey>()
        for track in personA + personB {
            guard track.isRecommendationCandidate, track.kind == .song else { continue }
            let key = track.key
            guard !libraryKeysA.contains(key), !libraryKeysB.contains(key),
                  !deviationKeys.contains(key)
            else { continue }
            deviationKeys.insert(key)
            deviationPool.append(track)
        }
        deviationPool.sort { $0.title < $1.title }

        return MatchResult(
            mutual: mutual,
            nearMatches: nearMatches,
            deviationPool: deviationPool,
            pairsA: pairsA,
            pairsB: pairsB,
            librarySongCountA: librarySongsA.count,
            librarySongCountB: librarySongsB.count,
            sharedArtists: sharedNames(librarySongsA, librarySongsB) { [$0.artistName] },
            sharedGenres: sharedNames(librarySongsA, librarySongsB) { track in
                track.genreNames.filter { $0.lowercased() != umbrellaGenre }
            }
        )
    }

    /// Jaccard similarity of two libraries' track keys. Used by the sync flow
    /// to warn when "Person B" looks like the same Apple Music account as Person A.
    static func libraryJaccard(personA: [EngineTrack], personB: [EngineTrack]) -> Double {
        let keysA = Set(personA.filter { $0.inLibrary && $0.kind == .song }.map(\.key))
        let keysB = Set(personB.filter { $0.inLibrary && $0.kind == .song }.map(\.key))
        guard !keysA.isEmpty || !keysB.isEmpty else { return 0 }
        let unionCount = keysA.union(keysB).count
        guard unionCount > 0 else { return 0 }
        return Double(keysA.intersection(keysB).count) / Double(unionCount)
    }

    static func artistGenrePairs(in tracks: [EngineTrack]) -> Set<ArtistGenrePair> {
        var result = Set<ArtistGenrePair>()
        for track in tracks {
            guard track.inLibrary || track.inHeavyRotation || track.inRecentlyPlayed else { continue }
            result.formUnion(pairs(for: track))
        }
        return result
    }

    private static func pairs(for track: EngineTrack) -> Set<ArtistGenrePair> {
        Set(
            track.genreNames
                .filter { $0.lowercased() != umbrellaGenre }
                .map { ArtistGenrePair(artistName: track.artistName, genreName: $0) }
        )
    }

    private static func sharedNames(
        _ librarySongsA: [EngineTrack],
        _ librarySongsB: [EngineTrack],
        namesFor: (EngineTrack) -> [String]
    ) -> [SharedName] {
        func counts(_ tracks: [EngineTrack]) -> (counts: [String: Int], display: [String: String]) {
            var counts: [String: Int] = [:]
            var display: [String: String] = [:]
            for track in tracks {
                for name in namesFor(track) where !name.isEmpty {
                    let normalized = TrackKey.normalize(name)
                    counts[normalized, default: 0] += 1
                    if display[normalized] == nil { display[normalized] = name }
                }
            }
            return (counts, display)
        }
        let sideA = counts(librarySongsA)
        let sideB = counts(librarySongsB)
        let sharedKeys = Set(sideA.counts.keys).intersection(sideB.counts.keys)
        return sharedKeys
            .map { key in
                SharedName(
                    name: sideA.display[key] ?? sideB.display[key] ?? key,
                    countA: sideA.counts[key] ?? 0,
                    countB: sideB.counts[key] ?? 0
                )
            }
            .sorted { lhs, rhs in
                if lhs.total != rhs.total { return lhs.total > rhs.total }
                return lhs.name < rhs.name
            }
    }
}
