import Foundation
import Observation

/// Holds the engine's output for the current pair of snapshots. Matching is
/// pure in-memory set work, so it's recomputed on demand whenever a relevant
/// screen appears or a sync finishes.
@MainActor
@Observable
final class MatchStore {
    private(set) var result: MatchResult?
    private(set) var score: CompatibilityScore?
    private(set) var genres: [GenreCount] = []
    private(set) var bothSynced = false

    func recompute(profiles: [Profile]) {
        let sorted = profiles.sorted { $0.slot < $1.slot }
        guard sorted.count >= 2, sorted[0].hasSnapshot, sorted[1].hasSnapshot else {
            result = nil
            score = nil
            genres = []
            bothSynced = false
            return
        }
        let tracksA = sorted[0].tracks.map(\.engineTrack)
        let tracksB = sorted[1].tracks.map(\.engineTrack)
        let matchResult = MatchingEngine.match(personA: tracksA, personB: tracksB)
        result = matchResult
        score = CompatibilityScore.compute(from: matchResult)
        genres = GenreIndex.build(personA: tracksA, personB: tracksB)
        bothSynced = true
    }
}
