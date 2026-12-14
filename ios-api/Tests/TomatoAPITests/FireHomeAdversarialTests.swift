import Foundation
import XCTest
@testable import TomatoAPI

final class FireHomeAdversarialTests: XCTestCase {
    private struct EpisodeParent: Decodable { let anime: FireHomeAnimeReference }

    func testDotSegmentsRejectedInCardsAndEpisodeParent() throws {
        for id in [".", "..", "", "a/b", "with space"] {
            let payload = try JSONSerialization.data(withJSONObject: ["anime": ["id": id, "titles": ["BR": "Test"]]])
            XCTAssertThrowsError(try JSONDecoder().decode(EpisodeParent.self, from: payload), "Unexpected valid ID: \(id)")
            let home = try JSONSerialization.data(withJSONObject: ["carousels": [["key": "top-10", "items": [["id": id, "titles": ["BR": "Test"]]]]]])
            let decoded = try JSONDecoder().decode(FireHomeData.self, from: home)
            XCTAssertTrue(decoded.items(forKey: "top-10").isEmpty)
            XCTAssertTrue(decoded.hasIncompleteContent)
        }
        let valid = Data(#"{"anime":{"id":"valid-1","titles":{"BR":"Test"}}}"#.utf8)
        XCTAssertEqual(try JSONDecoder().decode(EpisodeParent.self, from: valid).anime.id, "valid-1")
    }

    func testEpisodeParentIgnoresUnrelatedFieldsEvenWhenTheirTypesDiffer() throws {
        let payload = Data(#"{"anime":{"id":"valid-1","titles":{"BR":"Test"},"season":"unknown","number":{},"extra":[true]}}"#.utf8)
        XCTAssertEqual(try JSONDecoder().decode(EpisodeParent.self, from: payload).anime.id, "valid-1")
    }

    func testInvalidIdentifiersAreNotExposedAsNavigableCards() throws {
        let data = Data(#"{"carousels":[{"key":"most-liked","items":[{"id":"","titles":{"BR":"Sem ID"}},{"id":"   ","titles":{"BR":"Espaços"}},{"id":"valid","titles":{"BR":"Válido"}}]}]}"#.utf8)
        let home = try JSONDecoder().decode(FireHomeData.self, from: data)
        XCTAssertEqual(home.carousels.first?.items.map(\.id), ["valid"])
    }

    func testNullAndPrimitiveElementsDoNotHideValidCards() throws {
        let data = Data(#"{"carousels":[null,123,{"key":"new-animes","items":[null,false,"bad",{"id":"valid","titles":{"BR":"Válido"}}]}]}"#.utf8)
        let home = try JSONDecoder().decode(FireHomeData.self, from: data)
        XCTAssertEqual(home.carousels.map(\.key), ["new-animes"])
        XCTAssertEqual(home.carousels.first?.items.map(\.id), ["valid"])
    }

    func testInvalidEnvelopeTypeIsAnError() {
        for json in ["null", "[]", #"{"carousels":null}"#, #"{"carousels":{}}"#] {
            XCTAssertThrowsError(try JSONDecoder().decode(FireHomeData.self, from: Data(json.utf8)))
        }
    }
}
