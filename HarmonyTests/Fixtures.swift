import Foundation
@testable import Harmony

enum Fixtures {
    /// Builds an EngineTrack with sensible defaults for tests.
    static func track(
        _ title: String,
        artist: String,
        genres: [String] = ["Pop"],
        catalogID: String? = nil,
        kind: EngineTrack.Kind = .song,
        inLibrary: Bool = true,
        recent: Bool = false,
        heavy: Bool = false,
        recommended: Bool = false
    ) -> EngineTrack {
        EngineTrack(
            catalogID: catalogID,
            title: title,
            artistName: artist,
            genreNames: genres,
            kind: kind,
            inLibrary: inLibrary,
            inRecentlyPlayed: recent,
            inHeavyRotation: heavy,
            isRecommendationCandidate: recommended
        )
    }

    /// A recommendation-only candidate (not in any library).
    static func candidate(
        _ title: String,
        artist: String,
        genres: [String] = ["Pop"],
        catalogID: String? = nil
    ) -> EngineTrack {
        track(
            title, artist: artist, genres: genres, catalogID: catalogID,
            inLibrary: false, recommended: true
        )
    }
}
