import Foundation

struct PlaylistConfig {
    /// Soft target — all in-genre mutual matches are always included even if
    /// that exceeds it, and sparse genres produce shorter playlists rather
    /// than off-genre padding.
    var targetLength = 25
    /// Hard cap on the Tier 2 share of the playlist.
    var tier2MaxProportion = 0.4
    /// User-set share of Apple-recommended "discovery" tracks, 0...deviationCap.
    var deviationProportion = 0.0

    static let deviationCap = 0.3
}

struct PlaylistEntry: Identifiable, Hashable {
    enum Source: String {
        case mutual
        case nearMatch
        case recommended
    }

    var track: EngineTrack
    var source: Source
    /// Slot (1 or 2) of the person who knows a near-match track; nil otherwise.
    var ownerSlot: Int?

    var id: String { track.key.normalized }
}

enum PlaylistGenerator {
    static func generate(genre: String, from result: MatchResult, config: PlaylistConfig = PlaylistConfig()) -> [PlaylistEntry] {
        let genreKey = genre.lowercased()
        func inGenre(_ track: EngineTrack) -> Bool {
            track.genreNames.contains { $0.lowercased() == genreKey }
        }

        var entries: [PlaylistEntry] = []
        var usedKeys = Set<TrackKey>()

        // 1. Every in-genre mutual match.
        for track in result.mutual.sorted(by: { $0.title < $1.title }) where inGenre(track) {
            guard usedKeys.insert(track.key).inserted else { continue }
            entries.append(PlaylistEntry(track: track, source: .mutual, ownerSlot: nil))
        }

        let length = max(config.targetLength, entries.count)

        // 2. Near matches, ranked by listening strength, hard-capped at their proportion.
        let tier2Cap = Int(floor(Double(length) * config.tier2MaxProportion))
        var tier2Taken = 0
        for nearMatch in result.nearMatches {
            guard tier2Taken < tier2Cap, entries.count < length else { break }
            guard inGenre(nearMatch.track), !usedKeys.contains(nearMatch.track.key) else { continue }
            usedKeys.insert(nearMatch.track.key)
            entries.append(PlaylistEntry(track: nearMatch.track, source: .nearMatch, ownerSlot: nearMatch.ownerSlot))
            tier2Taken += 1
        }

        // 3. Discovery tracks, gated by the deviation slider (0 disables entirely).
        let deviation = min(max(0, config.deviationProportion), PlaylistConfig.deviationCap)
        let deviationCap = Int(floor(Double(length) * deviation))
        var tier3Taken = 0
        for track in result.deviationPool {
            guard tier3Taken < deviationCap, entries.count < length else { break }
            guard inGenre(track), !usedKeys.contains(track.key) else { continue }
            usedKeys.insert(track.key)
            entries.append(PlaylistEntry(track: track, source: .recommended, ownerSlot: nil))
            tier3Taken += 1
        }

        return entries
    }
}
