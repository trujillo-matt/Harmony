import Foundation
import SwiftData

/// Bookkeeping about the most recent sync of a profile: what was fetched,
/// what went wrong, and whether the subscription was active at the time.
@Model
final class SnapshotMeta {
    var syncDate: Date
    var librarySongCount: Int
    var recentlyPlayedCount: Int
    var heavyRotationCount: Int
    var recommendationCandidateCount: Int
    var subscriptionActive: Bool
    var warnings: [String]

    init(
        syncDate: Date,
        librarySongCount: Int,
        recentlyPlayedCount: Int,
        heavyRotationCount: Int,
        recommendationCandidateCount: Int,
        subscriptionActive: Bool,
        warnings: [String]
    ) {
        self.syncDate = syncDate
        self.librarySongCount = librarySongCount
        self.recentlyPlayedCount = recentlyPlayedCount
        self.heavyRotationCount = heavyRotationCount
        self.recommendationCandidateCount = recommendationCandidateCount
        self.subscriptionActive = subscriptionActive
        self.warnings = warnings
    }
}
