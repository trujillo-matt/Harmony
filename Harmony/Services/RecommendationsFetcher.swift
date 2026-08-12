import Foundation
import MusicKit

enum RecommendationsFetcher {
    /// Pulls the current account's personalized recommendations and flattens
    /// them into individual catalog songs for the Tier 3 "deviation" pool.
    ///
    /// The Apple Music API cannot filter recommendations by genre server-side,
    /// so candidates are captured broadly here and filtered by `genreNames`
    /// at playlist-generation time. When a song carries no genre metadata of
    /// its own, the containing album/playlist's genres are used as a fallback.
    static func fetchCandidates(maxCount: Int = 250) async throws -> [(song: Song, fallbackGenres: [String])] {
        var request = MusicPersonalRecommendationsRequest()
        request.limit = 10
        let response = try await request.response()

        var seen = Set<String>()
        var candidates: [(song: Song, fallbackGenres: [String])] = []

        func add(_ song: Song, fallbackGenres: [String]) {
            guard candidates.count < maxCount else { return }
            guard seen.insert(song.id.rawValue).inserted else { return }
            candidates.append((song, fallbackGenres))
        }

        let tracksPerContainer = 25
        let containersPerRecommendation = 4

        for recommendation in response.recommendations {
            guard candidates.count < maxCount else { break }
            var containersUsed = 0
            for item in recommendation.items {
                guard candidates.count < maxCount, containersUsed < containersPerRecommendation else { break }
                switch item {
                case .album(let album):
                    containersUsed += 1
                    guard let detailed = try? await album.with([.tracks]) else { continue }
                    for track in (detailed.tracks ?? []).prefix(tracksPerContainer) {
                        if case .song(let song) = track {
                            add(song, fallbackGenres: album.genreNames)
                        }
                    }
                case .playlist(let playlist):
                    containersUsed += 1
                    guard let detailed = try? await playlist.with([.tracks]) else { continue }
                    for track in (detailed.tracks ?? []).prefix(tracksPerContainer) {
                        if case .song(let song) = track {
                            add(song, fallbackGenres: [])
                        }
                    }
                case .station:
                    continue
                @unknown default:
                    continue
                }
            }
        }
        return candidates
    }
}
