import Foundation
import SwiftData

/// One of the two people sharing this Mac. The profile owns a locally cached
/// snapshot of that person's Apple Music data, captured while their Apple
/// Account was active in Music.app.
@Model
final class Profile {
    var name: String
    /// 1 or 2 — fixed slot so the UI always shows two cards in stable order.
    var slot: Int
    var lastSyncedAt: Date?
    /// SHA-256 over the sorted library track keys, used to detect a re-sync
    /// that looks like the same account as the other profile.
    var libraryFingerprint: String?
    @Relationship(deleteRule: .cascade, inverse: \SnapshotTrack.profile)
    var tracks: [SnapshotTrack]
    @Relationship(deleteRule: .cascade)
    var meta: SnapshotMeta?

    init(name: String, slot: Int) {
        self.name = name
        self.slot = slot
        self.tracks = []
    }

    var hasSnapshot: Bool {
        lastSyncedAt != nil && !tracks.isEmpty
    }

    var initials: String {
        let parts = name.split(separator: " ").prefix(2).compactMap(\.first)
        return parts.isEmpty ? "?" : String(parts).uppercased()
    }
}
