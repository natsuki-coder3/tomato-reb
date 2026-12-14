import XCTest
@testable import TomatoAPI

final class FireSeriesSeasonTests: XCTestCase {
    func testNullAndMissingSeasonsPreserveEpisodesAndKnownSeasons() throws {
        let data = Data("""
        {"episodes":[{"id":"a","season":1,"number":1},
        {"id":"b","season":null,"number":2},
        {"id":"c","number":3},{"id":"d","season":2,"number":1}]}
        """.utf8)
        let episodes = try JSONDecoder().decode(FireSeries.self, from: data).episodes
        XCTAssertEqual(episodes.map(\.id), ["a", "b", "c", "d"])
        let groups = Dictionary(grouping: episodes, by: \.season)
        XCTAssertEqual(groups[1]?.map(\.id), ["a"])
        XCTAssertEqual(groups[2]?.map(\.id), ["d"])
        XCTAssertEqual(groups[nil]?.map(\.id), ["b", "c"])
        XCTAssertEqual(episodes[1].seasonLabel, "Temporada não informada")
    }

    func testMissingSeasonSurvivesWatchingHistoryRoundTrip() throws {
        let episode = WatchedEpisode(id: "b", season: nil, number: 2, title: nil)
        let data = try JSONEncoder().encode(episode)
        XCTAssertEqual(try JSONDecoder().decode(WatchedEpisode.self, from: data), episode)
        let legacy = Data("{\"id\":\"a\",\"season\":1,\"number\":1}".utf8)
        XCTAssertEqual(try JSONDecoder().decode(WatchedEpisode.self, from: legacy).season, 1)
    }
}
