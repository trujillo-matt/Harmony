import XCTest
@testable import Harmony

final class HistoryResponseDecodingTests: XCTestCase {

    private func decode(_ json: String) throws -> HeavyRotationResponse {
        try JSONDecoder().decode(HeavyRotationResponse.self, from: Data(json.utf8))
    }

    func testDecodesSongsAndMapsToItems() throws {
        let response = try decode("""
        {"data":[
          {"id":"123","type":"songs","attributes":{"name":"Halo","artistName":"Beyoncé","genreNames":["Pop","Music"]}},
          {"id":"i.abc","type":"library-songs","attributes":{"name":"Local Song","artistName":"Someone","genreNames":["Rock"]}}
        ]}
        """)

        let items = response.data.compactMap(HeavyRotationFetcher.item(from:))

        XCTAssertEqual(items.map(\.title), ["Halo", "Local Song"])
        XCTAssertEqual(items[0].catalogID, "123")
        XCTAssertNil(items[1].catalogID, "library-scoped IDs are account-specific and must be dropped")
        XCTAssertTrue(items.allSatisfy { $0.kind == .song })
    }

    func testMalformedElementIsSkippedWithoutLosingNeighbours() throws {
        // The middle element has a wrongly-typed field and a non-object element follows it.
        let response = try decode("""
        {"data":[
          {"id":"1","type":"songs","attributes":{"name":"First","artistName":"A"}},
          {"id":"2","type":"songs","attributes":{"name":"Broken","artistName":"B","genreNames":"not-an-array"}},
          42,
          {"id":"3","type":"songs","attributes":{"name":"Third","artistName":"C"}}
        ]}
        """)

        let titles = response.data.compactMap(HeavyRotationFetcher.item(from:)).map(\.title)

        XCTAssertEqual(titles, ["First", "Third"])
    }

    func testMissingOrEmptyDataYieldsNoItems() throws {
        XCTAssertTrue(try decode(#"{"data":[]}"#).data.isEmpty)
        XCTAssertTrue(try decode("{}").data.isEmpty)
    }

    func testItemsWithoutArtistAreDropped() throws {
        // Playlists and stations in history carry no artist and add no taste signal.
        let response = try decode("""
        {"data":[{"id":"pl.1","type":"playlists","attributes":{"name":"Chill Mix"}}]}
        """)

        XCTAssertTrue(response.data.compactMap(HeavyRotationFetcher.item(from:)).isEmpty)
    }
}
