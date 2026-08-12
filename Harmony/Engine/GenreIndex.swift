import Foundation

/// A genre actually present in the two snapshots, with per-person track counts.
struct GenreCount: Identifiable, Hashable {
    var name: String
    var countA: Int
    var countB: Int

    var id: String { name.lowercased() }
    var total: Int { countA + countB }
}

enum GenreIndex {
    /// Union of `genreNames` across both people's listening footprints
    /// (library, heavy rotation, recently played). Recommendation-only tracks
    /// are excluded — the picker must reflect real listening data, and the
    /// umbrella "Music" genre is dropped because it appears on almost everything.
    static func build(personA: [EngineTrack], personB: [EngineTrack]) -> [GenreCount] {
        func counts(_ tracks: [EngineTrack]) -> (counts: [String: Int], display: [String: String]) {
            var counts: [String: Int] = [:]
            var display: [String: String] = [:]
            for track in tracks {
                guard track.inLibrary || track.inHeavyRotation || track.inRecentlyPlayed else { continue }
                for genre in track.genreNames {
                    let key = genre.lowercased()
                    guard key != MatchingEngine.umbrellaGenre, !key.isEmpty else { continue }
                    counts[key, default: 0] += 1
                    if display[key] == nil { display[key] = genre }
                }
            }
            return (counts, display)
        }

        let sideA = counts(personA)
        let sideB = counts(personB)
        let allKeys = Set(sideA.counts.keys).union(sideB.counts.keys)
        return allKeys
            .map { key in
                GenreCount(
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
