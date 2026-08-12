import XCTest
@testable import Harmony

final class CompatibilityScoreTests: XCTestCase {

    func testHandComputedScore() {
        // A: 4 songs, all "Art" in G1. B: shares 2 of them, plus 3 "Art" songs in G2.
        // Tier 1 ratio = 2 / min(4, 5) = 0.5
        // Pair similarity = |{art|g1}| / |{art|g1, art|g2}| = 0.5
        // Score = 100 * (0.7 * 0.5 + 0.3 * 0.5) = 50
        let personA = [
            Fixtures.track("S1", artist: "Art", genres: ["G1"], catalogID: "1"),
            Fixtures.track("S2", artist: "Art", genres: ["G1"], catalogID: "2"),
            Fixtures.track("S3", artist: "Art", genres: ["G1"], catalogID: "3"),
            Fixtures.track("S4", artist: "Art", genres: ["G1"], catalogID: "4"),
        ]
        let personB = [
            Fixtures.track("S1", artist: "Art", genres: ["G1"], catalogID: "1"),
            Fixtures.track("S2", artist: "Art", genres: ["G1"], catalogID: "2"),
            Fixtures.track("X1", artist: "Art", genres: ["G2"], catalogID: "5"),
            Fixtures.track("X2", artist: "Art", genres: ["G2"], catalogID: "6"),
            Fixtures.track("X3", artist: "Art", genres: ["G2"], catalogID: "7"),
        ]

        let result = MatchingEngine.match(personA: personA, personB: personB)
        let score = CompatibilityScore.compute(from: result)

        XCTAssertEqual(score.tier1Ratio, 0.5, accuracy: 0.0001)
        XCTAssertEqual(score.pairSimilarity, 0.5, accuracy: 0.0001)
        XCTAssertEqual(score.value, 50)
    }

    func testIdenticalLibrariesScoreOneHundred() {
        let library = (1...10).map {
            Fixtures.track("Song \($0)", artist: "Artist", genres: ["Pop"], catalogID: "\($0)")
        }

        let result = MatchingEngine.match(personA: library, personB: library)
        let score = CompatibilityScore.compute(from: result)

        XCTAssertEqual(score.value, 100)
    }

    func testEmptyLibrariesScoreZero() {
        let score = CompatibilityScore.compute(from: MatchResult.empty)
        XCTAssertEqual(score.value, 0)
    }

    func testSmallLibraryFullyContainedIsNotPunished() {
        // A has 3 songs; B has 50 including all of A's. Tier 1 ratio should be 1.
        let personA = (1...3).map {
            Fixtures.track("Song \($0)", artist: "Artist", genres: ["Pop"], catalogID: "\($0)")
        }
        let personB = (1...50).map {
            Fixtures.track("Song \($0)", artist: "Artist", genres: ["Pop"], catalogID: "\($0)")
        }

        let result = MatchingEngine.match(personA: personA, personB: personB)
        let score = CompatibilityScore.compute(from: result)

        XCTAssertEqual(score.tier1Ratio, 1.0, accuracy: 0.0001)
    }

    func testAddingASharedSongNeverLowersTheScore() {
        var personA = (1...5).map {
            Fixtures.track("Song \($0)", artist: "Artist", genres: ["Pop"], catalogID: "\($0)")
        }
        var personB = (3...8).map {
            Fixtures.track("Song \($0)", artist: "Artist", genres: ["Pop"], catalogID: "\($0)")
        }

        let before = CompatibilityScore.compute(from: MatchingEngine.match(personA: personA, personB: personB))

        let shared = Fixtures.track("Song 100", artist: "Artist", genres: ["Pop"], catalogID: "100")
        personA.append(shared)
        personB.append(shared)
        let after = CompatibilityScore.compute(from: MatchingEngine.match(personA: personA, personB: personB))

        XCTAssertGreaterThanOrEqual(after.value, before.value)
    }
}
