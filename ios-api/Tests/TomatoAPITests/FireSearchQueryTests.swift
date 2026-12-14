import Foundation
import XCTest
@testable import TomatoAPI

final class FireSearchQueryTests: XCTestCase {
    func testCombinedQueryPreservesActualGenreAndSpecialCharacters() {
        let query = FireSearchQuery(text: "  Naruto & família  ", genre: "Ação")
        XCTAssertEqual(query.path, "animes/pesquisar")
        let items = query.items(page: 2)
        XCTAssertEqual(items, [URLQueryItem(name: "q", value: "Naruto & família"),
                               URLQueryItem(name: "genre", value: "Ação"),
                               URLQueryItem(name: "page", value: "2")])
        var components = URLComponents(string: "https://example.invalid")!
        components.queryItems = items
        XCTAssertEqual(URLComponents(url: components.url!, resolvingAgainstBaseURL: false)?.queryItems, items)
    }

    func testEmptySearchAndGenreOnlyUseCatalog() {
        let query = FireSearchQuery(text: " \n", genre: "Romance")
        XCTAssertEqual(query.path, "animes")
        XCTAssertEqual(query.items(page: 1), [URLQueryItem(name: "genre", value: "Romance")])
    }

    func testAliasesAndUnfilteredRequest() {
        XCTAssertEqual(FireSearchQuery(text: "TQQ", genre: nil).items(page: 1), [URLQueryItem(name: "q", value: "Quintessential")])
        XCTAssertTrue(FireSearchQuery(text: "", genre: nil).items(page: 1).isEmpty)
    }

    func testResponseMustMatchRequestedPageAndRetryGeneration() {
        let search = FireSearchQuery(text: "Naruto", genre: "Ação")
        let pageTwo = FireSearchRequest(search: search, page: 2, attempt: 0)
        XCTAssertFalse(pageTwo.accepts(current: pageTwo, responsePage: 1, lastPage: 5))
        XCTAssertFalse(pageTwo.accepts(current: pageTwo, responsePage: 2, lastPage: 1))
        XCTAssertTrue(pageTwo.accepts(current: pageTwo, responsePage: 2, lastPage: 5))
        let retry = FireSearchRequest(search: search, page: 2, attempt: 1)
        XCTAssertFalse(pageTwo.accepts(current: retry, responsePage: 2, lastPage: 5))
        XCTAssertTrue(retry.accepts(current: retry, responsePage: 2, lastPage: 5))
    }

    func testLateResponseForChangedFilterOrPageIsRejected() {
        let original = FireSearchRequest(search: FireSearchQuery(text: "Naruto", genre: "Ação"), page: 1, attempt: 0)
        let nextPage = FireSearchRequest(search: original.search, page: 2, attempt: 0)
        let changedFilter = FireSearchRequest(search: FireSearchQuery(text: "Naruto", genre: "Romance"), page: 1, attempt: 0)
        XCTAssertFalse(original.accepts(current: nextPage, responsePage: 1, lastPage: 2))
        XCTAssertFalse(original.accepts(current: changedFilter, responsePage: 1, lastPage: 2))
    }
}
