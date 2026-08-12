import Foundation
import Observation

/// State for the genre-scoped playlist builder screen.
@MainActor
@Observable
final class PlaylistBuilderModel {
    var selectedGenre: String?
    var targetLength = 25
    var deviationProportion = 0.0
    private(set) var entries: [PlaylistEntry] = []
    private(set) var hasGenerated = false

    var mutualCount: Int { entries.filter { $0.source == .mutual }.count }
    var nearMatchCount: Int { entries.filter { $0.source == .nearMatch }.count }
    var recommendedCount: Int { entries.filter { $0.source == .recommended }.count }

    func generate(from result: MatchResult?) {
        guard let result, let genre = selectedGenre else { return }
        var config = PlaylistConfig()
        config.targetLength = targetLength
        config.deviationProportion = deviationProportion
        entries = PlaylistGenerator.generate(genre: genre, from: result, config: config)
        hasGenerated = true
    }

    func reset() {
        entries = []
        hasGenerated = false
    }
}
