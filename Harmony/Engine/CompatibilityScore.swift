import Foundation

/// Weights for the compatibility score, kept in one place so they can be
/// tuned without touching the computation.
struct ScoringConfig {
    var tier1Weight = 0.7
    var tier2Weight = 0.3
}

struct CompatibilityScore: Equatable {
    /// 0...100, weighted toward Tier 1 (exact mutual songs).
    var value: Int
    /// Mutual songs normalized by the smaller library, so a small library
    /// matched against a huge one isn't unfairly punished.
    var tier1Ratio: Double
    /// Jaccard similarity of the two artist/genre pair sets.
    var pairSimilarity: Double

    static func compute(from result: MatchResult, config: ScoringConfig = ScoringConfig()) -> CompatibilityScore {
        let smallerLibrary = min(result.librarySongCountA, result.librarySongCountB)
        let tier1Ratio: Double
        if smallerLibrary > 0 {
            tier1Ratio = min(1.0, Double(result.mutual.count) / Double(smallerLibrary))
        } else {
            tier1Ratio = 0
        }

        let pairUnion = result.pairsA.union(result.pairsB)
        let pairSimilarity: Double
        if pairUnion.isEmpty {
            pairSimilarity = 0
        } else {
            pairSimilarity = Double(result.pairsA.intersection(result.pairsB).count) / Double(pairUnion.count)
        }

        let raw = config.tier1Weight * tier1Ratio + config.tier2Weight * pairSimilarity
        let value = Int((raw * 100).rounded())
        return CompatibilityScore(
            value: min(100, max(0, value)),
            tier1Ratio: tier1Ratio,
            pairSimilarity: pairSimilarity
        )
    }
}
