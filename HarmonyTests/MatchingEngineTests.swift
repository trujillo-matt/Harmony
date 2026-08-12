import XCTest
@testable import Harmony

final class MatchingEngineTests: XCTestCase {

    // MARK: - Tier 1

    func testCatalogIDMatchProducesMutualTrack() {
        let personA = [Fixtures.track("Halo", artist: "Beyoncé", catalogID: "100")]
        let personB = [Fixtures.track("Halo (Remastered)", artist: "Beyoncé", catalogID: "100")]

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertEqual(result.mutual.count, 1)
        XCTAssertEqual(result.mutual.first?.catalogID, "100")
    }

    func testNormalizedTitleArtistMatchWithoutCatalogIDs() {
        let personA = [Fixtures.track("HALO ", artist: "beyonce")]
        let personB = [Fixtures.track("Halo", artist: "Beyoncé")]

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertEqual(result.mutual.count, 1)
    }

    func testMutualRepresentativePrefersSideWithCatalogID() {
        let personA = [Fixtures.track("Halo", artist: "Beyoncé")]
        let personB = [Fixtures.track("Halo", artist: "Beyoncé", catalogID: "100")]

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertEqual(result.mutual.first?.catalogID, "100")
    }

    func testDifferentSongsDoNotMatch() {
        let personA = [Fixtures.track("Halo", artist: "Beyoncé", catalogID: "100")]
        let personB = [Fixtures.track("Formation", artist: "Beyoncé", catalogID: "200")]

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertTrue(result.mutual.isEmpty)
    }

    func testNonLibraryTracksAreNotTier1() {
        // Recently played but not in the library on either side.
        let personA = [Fixtures.track("Halo", artist: "Beyoncé", inLibrary: false, recent: true)]
        let personB = [Fixtures.track("Halo", artist: "Beyoncé", inLibrary: false, recent: true)]

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertTrue(result.mutual.isEmpty)
    }

    // MARK: - Tier 2

    func testSharedArtistGenrePairYieldsNearMatch() {
        let personA = [
            Fixtures.track("Halo", artist: "Beyoncé", genres: ["Pop"]),
            Fixtures.track("Formation", artist: "Beyoncé", genres: ["Pop"]),
        ]
        let personB = [
            Fixtures.track("Halo", artist: "Beyoncé", genres: ["Pop"]),
        ]

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertEqual(result.mutual.count, 1)
        XCTAssertEqual(result.nearMatches.count, 1)
        XCTAssertEqual(result.nearMatches.first?.track.title, "Formation")
        XCTAssertEqual(result.nearMatches.first?.ownerSlot, 1)
    }

    func testNoSharedPairMeansNoNearMatch() {
        let personA = [Fixtures.track("Halo", artist: "Beyoncé", genres: ["Pop"])]
        let personB = [Fixtures.track("Master of Puppets", artist: "Metallica", genres: ["Metal"])]

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertTrue(result.nearMatches.isEmpty)
    }

    func testNearMatchesRankedByProvenanceWeight() {
        let personA = [
            Fixtures.track("Halo", artist: "Beyoncé", genres: ["Pop"]),
            Fixtures.track("Library Only", artist: "Beyoncé", genres: ["Pop"]),
            Fixtures.track("Heavy Favorite", artist: "Beyoncé", genres: ["Pop"], heavy: true),
        ]
        let personB = [Fixtures.track("Halo", artist: "Beyoncé", genres: ["Pop"])]

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertEqual(result.nearMatches.map(\.track.title), ["Heavy Favorite", "Library Only"])
        XCTAssertGreaterThan(result.nearMatches[0].weight, result.nearMatches[1].weight)
    }

    func testRecentlyPlayedOnlyTrackIsNotTier2Candidate() {
        // Spec: Tier 2 candidates come from library or heavy rotation.
        let personA = [
            Fixtures.track("Halo", artist: "Beyoncé", genres: ["Pop"]),
            Fixtures.track("Just Streamed", artist: "Beyoncé", genres: ["Pop"], inLibrary: false, recent: true),
        ]
        let personB = [Fixtures.track("Halo", artist: "Beyoncé", genres: ["Pop"])]

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertTrue(result.nearMatches.isEmpty)
    }

    // MARK: - Tier 3 pool

    func testDeviationPoolExcludesBothLibraries() {
        let personA = [
            Fixtures.track("Halo", artist: "Beyoncé", genres: ["Pop"]),
            Fixtures.candidate("Fresh Find", artist: "New Artist", genres: ["Pop"], catalogID: "300"),
            Fixtures.candidate("Halo", artist: "Beyoncé", genres: ["Pop"], catalogID: "100"),
        ]
        let personB = [Fixtures.track("Halo", artist: "Beyoncé", genres: ["Pop"])]

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertEqual(result.deviationPool.map(\.title), ["Fresh Find"])
    }

    // MARK: - Breakdown & helpers

    func testSharedArtistsAndGenres() {
        let personA = [
            Fixtures.track("Halo", artist: "Beyoncé", genres: ["Pop"]),
            Fixtures.track("Song X", artist: "Solo Act", genres: ["Jazz"]),
        ]
        let personB = [
            Fixtures.track("Formation", artist: "Beyoncé", genres: ["Pop"]),
        ]

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertEqual(result.sharedArtists.map(\.name), ["Beyoncé"])
        XCTAssertEqual(result.sharedArtists.first?.countA, 1)
        XCTAssertEqual(result.sharedArtists.first?.countB, 1)
        XCTAssertEqual(result.sharedGenres.map(\.name), ["Pop"])
    }

    func testUmbrellaGenreIsIgnoredForPairs() {
        // "Music" is stamped on nearly everything; it must not create fake overlap.
        let personA = [Fixtures.track("Halo", artist: "Beyoncé", genres: ["Music", "Pop"])]
        let personB = [Fixtures.track("Enter Sandman", artist: "Metallica", genres: ["Music", "Metal"])]

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertTrue(result.pairsA.intersection(result.pairsB).isEmpty)
        XCTAssertTrue(result.sharedGenres.isEmpty)
    }

    func testZeroOverlapProducesEmptyResultNotCrash() {
        let personA = [Fixtures.track("Halo", artist: "Beyoncé", genres: ["Pop"])]
        let personB: [EngineTrack] = []

        let result = MatchingEngine.match(personA: personA, personB: personB)

        XCTAssertTrue(result.mutual.isEmpty)
        XCTAssertTrue(result.nearMatches.isEmpty)
        XCTAssertEqual(CompatibilityScore.compute(from: result).value, 0)
    }

    func testLibraryJaccardDetectsSameAccount() {
        let library = (1...20).map { Fixtures.track("Song \($0)", artist: "Artist \($0)") }
        XCTAssertEqual(MatchingEngine.libraryJaccard(personA: library, personB: library), 1.0)

        let disjoint = (21...40).map { Fixtures.track("Song \($0)", artist: "Artist \($0)") }
        XCTAssertEqual(MatchingEngine.libraryJaccard(personA: library, personB: disjoint), 0.0)
    }

    func testNormalizationStripsDiacriticsAndPunctuation() {
        XCTAssertEqual(TrackKey.normalize("Beyoncé"), "beyonce")
        XCTAssertEqual(TrackKey.normalize("  Don't Stop — Now!  "), "don t stop now")
        XCTAssertEqual(
            TrackKey(title: "HALO", artistName: "Beyoncé"),
            TrackKey(title: "halo", artistName: "beyonce")
        )
    }
}
