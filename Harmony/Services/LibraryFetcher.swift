import Foundation
import MusicKit

enum LibraryFetcher {
    /// Pages through the user's entire music library. Library song IDs are
    /// account-scoped, so downstream code treats them as having no catalog ID.
    static func fetchAllLibrarySongs(progress: (Int) -> Void) async throws -> [Song] {
        let batchSize = 200
        let safetyCap = 50_000
        var all: [Song] = []
        var offset = 0
        while all.count < safetyCap {
            var request = MusicLibraryRequest<Song>()
            request.limit = batchSize
            request.offset = offset
            let response = try await request.response()
            let batch = Array(response.items)
            all.append(contentsOf: batch)
            progress(all.count)
            if batch.count < batchSize { break }
            offset += batchSize
        }
        return all
    }
}
