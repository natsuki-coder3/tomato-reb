import Foundation
import XCTest
@testable import TomatoAPI

final class FireHomeAdversarialTests: XCTestCase {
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
