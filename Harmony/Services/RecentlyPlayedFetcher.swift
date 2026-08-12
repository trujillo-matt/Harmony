import Foundation
import MusicKit

enum RecentlyPlayedFetcher {
    /// Apple caps recently played at 50 items total; requests are paged in
    /// batches of 10 via offset. Light listeners return short pages, so the
    /// loop stops early on the first short batch.
    static let totalCap = 50
    static let batchSize = 10

    static func fetchRecentlyPlayedSongs() async throws -> [Song] {
        var all: [Song] = []
        var offset = 0
        while all.count < totalCap {
            var request = MusicRecentlyPlayedRequest<Song>()
            request.limit = batchSize
            request.offset = offset
            let response = try await request.response()
            let batch = Array(response.items)
            all.append(contentsOf: batch)
            if batch.count < batchSize { break }
            offset += batchSize
        }
        return Array(all.prefix(totalCap))
    }
}
