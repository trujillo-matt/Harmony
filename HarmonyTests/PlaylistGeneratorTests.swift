import XCTest
@testable import Harmony

final class PlaylistGeneratorTests: XCTestCase {

    /// Two people with heavy overlap in Pop, some solo Pop, and Pop candidates.
    private func makeResult(
        mutualPop: Int = 5,
        mutualRock: Int = 2,
        soloPop: Int = 10,
        candidatesPop: Int = 10
    ) -> MatchResult {
        var personA: [EngineTrack] = []
        var personB: [EngineTrack] = []

        for index in 1...mutualPop {
            let track = Fixtures.track("Mutual Pop \(index)", artist: "Shared Artist", genres: ["Pop"], catalogID: "mp\(index)")
            personA.append(track)
            personB.append(track)
        }
        for index in 1...mutualRock {
            let track = Fixtures.track("Mutual Rock \(index)", artist: "Rock Artist", genres: ["Rock"], catalogID: "mr\(index)")
            personA.append(track)
            personB.append(track)
        }
        for index in 1...soloPop {
            personA.append(
                Fixtures.track("Solo Pop \(index)", artist: "Shared Artist", genres: ["Pop"], catalogID: "sp\(index)")
            )
        }
        for index in 1...candidatesPop {
            personA.append(
                Fixtures.candidate("Discovery \(index)", artist: "Fresh Artist", genres: ["Pop"], catalogID: "d\(index)")
            )
        }
        return MatchingEngine.match(personA: personA, personB: personB)
    }

    func testStrictGenreScoping() {
        let result = makeResult()
        let playlist = PlaylistGenerator.generate(genre: "Pop", from: result)

        XCTAssertFalse(playlist.isEmpty)
        for entry in playlist {
            XCTAssertTrue(
                entry.track.genreNames.contains { $0.lowercased() == "pop" },
                "\(entry.track.title) is not Pop"
            )
        }
        XCTAssertFalse(playlist.contains { $0.track.title.hasPrefix("Mutual Rock") })
    }

    func testTierOrderingMutualThenNearMatchThenRecommended() {
        let result = makeResult()
        var config = PlaylistConfig()
        config.deviationProportion = 0.3
        let playlist = PlaylistGenerator.generate(genre: "Pop", from: result, config: config)

        let sources = playlist.map(\.source)
        let firstNearMatch = sources.firstIndex(of: .nearMatch)
        let firstRecommended = sources.firstIndex(of: .recommended)
        let lastMutual = sources.lastIndex(of: .mutual)

        if let lastMutual, let firstNearMatch {
            XCTAssertLessThan(lastMutual, firstNearMatch)
        }
        if let firstNearMatch, let firstRecommended {
            XCTAssertLessThan(firstNearMatch, firstRecommended)
        }
        XCTAssertNotNil(firstRecommended)
    }

    func testAllInGenreMutualsAlwaysIncluded() {
        let result = makeResult(mutualPop: 30) // more mutuals than the default target
        var config = PlaylistConfig()
        config.targetLength = 10
        let playlist = PlaylistGenerator.generate(genre: "Pop", from: result, config: config)

        XCTAssertEqual(playlist.filter { $0.source == .mutual }.count, 30)
    }

    func testZeroDeviationExcludesAllRecommendedTracks() {
        let result = makeResult()
        var config = PlaylistConfig()
        config.deviationProportion = 0
        let playlist = PlaylistGenerator.generate(genre: "Pop", from: result, config: config)

        XCTAssertFalse(playlist.contains { $0.source == .recommended })
    }

    func testDeviationCapOnRoundingEdge() {
        // Length 25 at 30% deviation floors to 7 recommended tracks.
        let result = makeResult(candidatesPop: 20)
        var config = PlaylistConfig()
        config.targetLength = 25
        config.deviationProportion = 0.3
        let playlist = PlaylistGenerator.generate(genre: "Pop", from: result, config: config)

        XCTAssertEqual(playlist.filter { $0.source == .recommended }.count, 7)
    }

    func testDeviationIsClampedToHardCap() {
        let result = makeResult(candidatesPop: 20)
        var config = PlaylistConfig()
        config.targetLength = 20
        config.deviationProportion = 0.9 // above the 30% cap
        let playlist = PlaylistGenerator.generate(genre: "Pop", from: result, config: config)

        XCTAssertLessThanOrEqual(playlist.filter { $0.source == .recommended }.count, 6)
    }

    func testTier2ProportionIsAHardCap() {
        let result = makeResult(mutualPop: 5, soloPop: 30)
        var config = PlaylistConfig()
        config.targetLength = 20
        config.tier2MaxProportion = 0.4
        let playlist = PlaylistGenerator.generate(genre: "Pop", from: result, config: config)

        XCTAssertLessThanOrEqual(playlist.filter { $0.source == .nearMatch }.count, 8)
    }

    func testSparseGenreProducesShortPlaylistWithoutPadding() {
        let result = makeResult(mutualPop: 2, soloPop: 1, candidatesPop: 1)
        var config = PlaylistConfig()
        config.targetLength = 25
        config.deviationProportion = 0.3
        let playlist = PlaylistGenerator.generate(genre: "Pop", from: result, config: config)

        // 2 mutual + 1 near match + 1 recommended at most — never padded to 25.
        XCTAssertLessThanOrEqual(playlist.count, 4)
        XCTAssertFalse(playlist.contains { $0.track.title.hasPrefix("Mutual Rock") })
    }

    func testUnknownGenreYieldsEmptyPlaylist() {
        let result = makeResult()
        let playlist = PlaylistGenerator.generate(genre: "Zydeco", from: result)
        XCTAssertTrue(playlist.isEmpty)
    }

    func testNoDuplicateTracksAcrossTiers() {
        let result = makeResult()
        var config = PlaylistConfig()
        config.deviationProportion = 0.3
        let playlist = PlaylistGenerator.generate(genre: "Pop", from: result, config: config)

        let keys = playlist.map(\.id)
        XCTAssertEqual(keys.count, Set(keys).count)
    }

    func testNearMatchesOrderedByProvenanceWithinPlaylist() {
        var personA = [Fixtures.track("Mutual", artist: "Shared", genres: ["Pop"], catalogID: "m1")]
        let personB = [Fixtures.track("Mutual", artist: "Shared", genres: ["Pop"], catalogID: "m1")]
        personA.append(Fixtures.track("Casual", artist: "Shared", genres: ["Pop"], catalogID: "c1"))
        personA.append(Fixtures.track("Obsessed", artist: "Shared", genres: ["Pop"], catalogID: "o1", heavy: true))

        let result = MatchingEngine.match(personA: personA, personB: personB)
        let playlist = PlaylistGenerator.generate(genre: "Pop", from: result)
        let nearMatchTitles = playlist.filter { $0.source == .nearMatch }.map(\.track.title)

        XCTAssertEqual(nearMatchTitles, ["Obsessed", "Casual"])
    }
}
