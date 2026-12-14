import Foundation
import XCTest
@testable import TomatoAPI

final class FireSearchAdversarialTests: XCTestCase {
    func testLiteralPlusSurvivesFormStyleQueryDecoding() throws {
        let search = FireSearchQuery(text: "C++ & ½", genre: "Ficção científica")
        let url = try XCTUnwrap(FireRequestURL.make(path: search.path, items: search.items(page: 2)))
        let parts = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let encoded = try XCTUnwrap(parts.percentEncodedQuery)
        let parameters = try Dictionary(uniqueKeysWithValues: encoded.split(separator: "&").map { entry -> (String, String) in
            let pair = entry.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            let key = try XCTUnwrap(String(pair[0]).replacingOccurrences(of: "+", with: " ").removingPercentEncoding)
            let value = try XCTUnwrap(String(pair.count > 1 ? pair[1] : "").replacingOccurrences(of: "+", with: " ").removingPercentEncoding)
            return (key, value)
        })
        XCTAssertEqual(parameters["q"], "C++ & ½")
        XCTAssertEqual(parameters["genre"], "Ficção científica")
        XCTAssertEqual(parameters["page"], "2")
    }

    func testFilterChangeCreatesDistinctRequestWithoutReusingPageOneParameters() {
        let before = FireSearchQuery(text: "Naruto", genre: "Ação")
        let after = FireSearchQuery(text: "Naruto", genre: "Romance")
        XCTAssertNotEqual(before, after)
        XCTAssertNotEqual(before.items(page: 2), after.items(page: 2))
        XCTAssertFalse(after.items(page: 1).contains { $0.name == "page" })
    }
}
