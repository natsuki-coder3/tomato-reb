import XCTest
@testable import TomatoAPI

final class FireHomeModelTests: XCTestCase {
    func testSectionTypeAndMalformedItemsDoNotDiscardOtherSections() throws {
        let json = """
        {"carousels":[
          {"key":"new-episodes","items":[{"id":"episode-1","titles":{"BR":"Anime"},"season":1,"number":2}, {"id":42}]},
          {"key":"unknown","items":null},
          {"key":"most-liked","items":[{"id":"anime-1","titles":{"BR":"Outro"},"audio":null}]}
        ]}
        """
        let result = try JSONDecoder().decode(FireHomeData.self, from: Data(json.utf8))
        XCTAssertEqual(result.carousels.map(\.key), ["new-episodes", "unknown", "most-liked"])
        XCTAssertEqual(result.carousels[0].items.map(\.id), ["episode-1"])
        XCTAssertEqual(result.carousels[0].items[0].season, 1)
        XCTAssertTrue(result.carousels[0].hasInvalidItems)
        XCTAssertTrue(result.carousels[1].hasInvalidItems)
        XCTAssertTrue(result.hasIncompleteContent)
        XCTAssertEqual(result.carousels[2].items.map(\.id), ["anime-1"])
    }

    func testMissingCarouselContainerIsFailure() {
        XCTAssertThrowsError(try JSONDecoder().decode(FireHomeData.self, from: Data("{}".utf8)))
    }

    func testDistinguishesEmptyFromInvalidItems() throws {
        let json = #"{"carousels":[{"key":"empty","items":[]},{"key":"missing"},{"key":"null","items":null},{"key":"invalid","items":[{"id":""}]}]}"#
        let result = try JSONDecoder().decode(FireHomeData.self, from: Data(json.utf8))
        XCTAssertFalse(result.carousels[0].hasInvalidItems)
        XCTAssertTrue(result.carousels[1].hasInvalidItems)
        XCTAssertTrue(result.carousels[2].hasInvalidItems)
        XCTAssertTrue(result.carousels[3].hasInvalidItems)
        XCTAssertTrue(result.hasIncompleteContent)
    }
}
