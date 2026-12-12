import XCTest
@testable import TomatoAPI

// Synthetic cases exercise parser behavior and are not production responses.
final class FeedTests: XCTestCase {
    func testPreservesUnknownSectionsAndFields() throws {
        let raw: JSONValue = .object([
            "data": .array([
                .object(["type": .number(1234), "future_field": .object(["nested": .bool(true)])]),
                .object(["title": .string("synthetic section without type")]),
                .null
            ]),
            "future_metadata": .string("synthetic metadata")
        ])
        let parsed = try FeedResponse(json: raw)
        XCTAssertEqual(parsed.fields["future_metadata"], .string("synthetic metadata"))
        guard case let .object(fields) = raw, case let .array(sections)? = fields["data"] else {
            return XCTFail("Invalid synthetic test data")
        }
        XCTAssertEqual(parsed.sections, sections)
    }

    func testAcceptsEmptyArray() throws {
        let parsed = try FeedResponse(json: .object(["data": .array([])]))
        XCTAssertTrue(parsed.sections.isEmpty)
    }

    func testRejectsNonObjectEnvelope() {
        XCTAssertThrowsError(try FeedResponse(json: .array([]))) { error in
            XCTAssertEqual(error as? FeedParseError, .envelopeNotObject)
        }
    }

    func testRejectsMissingOrNonArrayData() {
        let inputs: [JSONValue] = [.object([:]), .object(["data": .null]), .object(["data": .object([:])])]
        for value in inputs {
            XCTAssertThrowsError(try FeedResponse(json: value)) { error in
                XCTAssertEqual(error as? FeedParseError, .dataNotArray)
            }
        }
    }
}
