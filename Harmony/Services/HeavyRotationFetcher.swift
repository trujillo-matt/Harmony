import Foundation
import MusicKit

/// A heavy-rotation entry. The endpoint mostly returns albums (occasionally
/// songs); playlists carry no artist/genre signal and are skipped.
struct HeavyRotationItem {
    var catalogID: String?
    var title: String
    var artistName: String
    var genreNames: [String]
    var artworkURL: String?
    var kind: EngineTrack.Kind
}

enum HeavyRotationFetcher {
    /// MusicKit's Swift API has no heavy-rotation request, so this hits the
    /// Apple Music REST endpoint directly via `MusicDataRequest`, which signs
    /// the call with the app's developer and user tokens automatically.
    static func fetchHeavyRotation() async throws -> [HeavyRotationItem] {
        let batchSize = 10
        let maxPages = 3
        var items: [HeavyRotationItem] = []
        for page in 0..<maxPages {
            var components = URLComponents(string: "https://api.music.apple.com/v1/me/history/heavy-rotation")
            components?.queryItems = [
                URLQueryItem(name: "limit", value: String(batchSize)),
                URLQueryItem(name: "offset", value: String(page * batchSize)),
            ]
            guard let url = components?.url else { break }
            let request = MusicDataRequest(urlRequest: URLRequest(url: url))
            let response = try await request.response()
            let decoded = try JSONDecoder().decode(HeavyRotationResponse.self, from: response.data)
            let batch = decoded.data.compactMap(item(from:))
            items.append(contentsOf: batch)
            if decoded.data.count < batchSize { break }
        }
        return items
    }

    static func item(from resource: HeavyRotationResponse.Resource) -> HeavyRotationItem? {
        guard let attributes = resource.attributes,
              let title = attributes.name,
              let artistName = attributes.artistName, !artistName.isEmpty
        else { return nil }

        let kind: EngineTrack.Kind
        switch resource.type {
        case "songs", "library-songs":
            kind = .song
        case "albums", "library-albums":
            kind = .album
        default:
            return nil
        }
        // Library-scoped IDs (i.xxx / l.xxx) are account-specific — drop them.
        let isCatalogScoped = !resource.id.hasPrefix("i.") && !resource.id.hasPrefix("l.")
        return HeavyRotationItem(
            catalogID: isCatalogScoped ? resource.id : nil,
            title: title,
            artistName: artistName,
            genreNames: attributes.genreNames ?? [],
            artworkURL: attributes.artwork?.resolvedURL(width: 120, height: 120),
            kind: kind
        )
    }
}

struct HeavyRotationResponse: Decodable {
    struct Artwork: Decodable {
        var url: String?

        func resolvedURL(width: Int, height: Int) -> String? {
            url?
                .replacingOccurrences(of: "{w}", with: String(width))
                .replacingOccurrences(of: "{h}", with: String(height))
        }
    }

    struct Attributes: Decodable {
        var name: String?
        var artistName: String?
        var genreNames: [String]?
        var artwork: Artwork?
    }

    struct Resource: Decodable {
        var id: String
        var type: String
        var attributes: Attributes?
    }

    var data: [Resource]

    private enum CodingKeys: String, CodingKey {
        case data
    }

    /// Resources of an unexpected shape are skipped instead of failing the
    /// whole page. Shared by the heavy-rotation and recently-played endpoints.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard container.contains(.data) else {
            data = []
            return
        }
        var elements = try container.nestedUnkeyedContainer(forKey: .data)
        var resources: [Resource] = []
        while !elements.isAtEnd {
            if let resource = try? elements.decode(Resource.self) {
                resources.append(resource)
            } else {
                // A failed decode doesn't advance the container; consume the element.
                _ = try elements.decode(SkippedElement.self)
            }
        }
        data = resources
    }

    private struct SkippedElement: Decodable {}
}
