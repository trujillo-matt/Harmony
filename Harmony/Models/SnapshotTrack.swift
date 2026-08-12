import Foundation
import SwiftData

/// One cached track (or album, for heavy-rotation entries) in a profile's
/// snapshot. A single row can carry several provenance flags — e.g. a song
/// that is both in the library and recently played is merged into one row.
@Model
final class SnapshotTrack {
    /// Apple Music catalog ID. Library-scoped IDs are account-specific and
    /// useless for cross-account matching, so they are never stored here.
    var catalogID: String?
    var title: String
    var artistName: String
    var albumTitle: String?
    var genreNames: [String]
    /// Raw value of `EngineTrack.Kind` — "song", "album", or "playlist".
    var kind: String
    var durationSeconds: Double?
    var artworkURL: String?
    var inLibrary: Bool
    var inRecentlyPlayed: Bool
    var inHeavyRotation: Bool
    var isRecommendationCandidate: Bool
    var profile: Profile?

    init(
        catalogID: String?,
        title: String,
        artistName: String,
        albumTitle: String?,
        genreNames: [String],
        kind: String,
        durationSeconds: Double?,
        artworkURL: String?,
        inLibrary: Bool,
        inRecentlyPlayed: Bool,
        inHeavyRotation: Bool,
        isRecommendationCandidate: Bool
    ) {
        self.catalogID = catalogID
        self.title = title
        self.artistName = artistName
        self.albumTitle = albumTitle
        self.genreNames = genreNames
        self.kind = kind
        self.durationSeconds = durationSeconds
        self.artworkURL = artworkURL
        self.inLibrary = inLibrary
        self.inRecentlyPlayed = inRecentlyPlayed
        self.inHeavyRotation = inHeavyRotation
        self.isRecommendationCandidate = isRecommendationCandidate
    }

    var engineTrack: EngineTrack {
        EngineTrack(
            catalogID: catalogID,
            title: title,
            artistName: artistName,
            genreNames: genreNames,
            kind: EngineTrack.Kind(rawValue: kind) ?? .song,
            inLibrary: inLibrary,
            inRecentlyPlayed: inRecentlyPlayed,
            inHeavyRotation: inHeavyRotation,
            isRecommendationCandidate: isRecommendationCandidate,
            durationSeconds: durationSeconds,
            artworkURL: artworkURL
        )
    }
}
