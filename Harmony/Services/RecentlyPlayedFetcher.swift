import Foundation
import MusicKit

enum RecentlyPlayedError: LocalizedError {
    case unreadableResponse(String)

    var errorDescription: String? {
        switch self {
        case .unreadableResponse(let detail):
            return "Apple Music returned recently played data in an unexpected format (\(detail))."
        }
    }
}

enum RecentlyPlayedFetcher {
    /// Apple keeps at most 50 recently played items; requests are paged in
    /// batches of 10 via offset. Light listeners return short pages, so the
    /// loop stops early on the first short batch.
    static let totalCap = 50
    static let batchSize = 10

    /// Fetches recent plays from the REST endpoint instead of
    /// `MusicRecentlyPlayedRequest<Song>`, which decodes strictly and failed
    /// with "isn't in the correct format" on a real account. Items of an
    /// unexpected shape are skipped rather than failing the whole sync stage.
    static func fetchRecentlyPlayedTracks() async throws -> [HeavyRotationItem] {
        var items: [HeavyRotationItem] = []
        var offset = 0
        while offset < totalCap {
            var components = URLComponents(string: "https://api.music.apple.com/v1/me/recent/played/tracks")
            components?.queryItems = [
                URLQueryItem(name: "types", value: "songs,library-songs"),
                URLQueryItem(name: "limit", value: String(batchSize)),
                URLQueryItem(name: "offset", value: String(offset)),
            ]
            guard let url = components?.url else { break }
            let response = try await MusicDataRequest(urlRequest: URLRequest(url: url)).response()

            let decoded: HeavyRotationResponse
            do {
                decoded = try JSONDecoder().decode(HeavyRotationResponse.self, from: response.data)
            } catch {
                throw RecentlyPlayedError.unreadableResponse(describe(error, data: response.data))
            }
            items.append(contentsOf: decoded.data.compactMap(HeavyRotationFetcher.item(from:)))
            if decoded.data.count < batchSize { break }
            offset += batchSize
        }
        return Array(items.prefix(totalCap))
    }

    /// The system's default decoding message hides the cause, so include the
    /// coding path and the start of the payload to make a failure diagnosable.
    private static func describe(_ error: Error, data: Data) -> String {
        let payload = String(decoding: data.prefix(200), as: UTF8.self)
        if let decodingError = error as? DecodingError {
            return "\(decodingError) — payload starts: \(payload)"
        }
        return "\(error.localizedDescription) — payload starts: \(payload)"
    }
}
