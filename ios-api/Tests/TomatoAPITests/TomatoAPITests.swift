import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import TomatoAPI

final class TomatoAPITests: XCTestCase {
    func testJSONRoundTrip() throws {
        let input = JSONValue.object(["items": .array([.string("x"), .bool(true), .null])])
        XCTAssertEqual(try JSONDecoder().decode(JSONValue.self, from: JSONEncoder().encode(input)), input)
    }

    func testRejectsInvalidBaseURL() {
        XCTAssertThrowsError(try TomatoAPI(baseURL: URL(string: "file:///tmp/data")!))
        XCTAssertThrowsError(try TomatoAPI(baseURL: URL(string: "https://example.invalid/?q=x")!))
    }

    func testCategoriesSendsConfiguredHeaders() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubProtocol.self]
        StubProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/prefix/v2/content/categories")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Test"), "example")
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, Data(#"{"categories":[]}"#.utf8))
        }
        let client = try TomatoAPI(baseURL: URL(string: "https://example.invalid/prefix")!, headers: ["X-Test": "example"], session: URLSession(configuration: config))
        let result = try await client.categories()
        XCTAssertEqual(result, .object(["categories": .array([])]))
    }

    func testObservedCategoryResponse() throws {
        // One object from the public response; no account data or credentials.
        let sample = ##"{"status":true,"message":"Categories found!","categories":[{"name":"Aventura","cape":"https://cdn.tomatoanimes.com/cape/GW0MNKmz4gO7SzSclJQmDiHeKrePHFGSMPHbMovsoiZAjzJpKS.jpg","color":"#6d9dce"}]}"##
        let response = try JSONDecoder().decode(CategoriesResponse.self, from: Data(sample.utf8))
        XCTAssertEqual(response.status, true)
        XCTAssertEqual(response.categories.count, 1)
        XCTAssertEqual(response.categories[0].id, "Aventura")
        XCTAssertEqual(response.categories[0].color, "#6d9dce")
        XCTAssertEqual(response.categories[0].imageURL?.host, "cdn.tomatoanimes.com")
    }

    func testCategoryListDecodesEndpointResponse() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubProtocol.self]
        StubProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/v2/content/categories")
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, Data(##"{"status":true,"message":"Categories found!","categories":[{"name":"Aventura","cape":"https://cdn.tomatoanimes.com/cape/GW0MNKmz4gO7SzSclJQmDiHeKrePHFGSMPHbMovsoiZAjzJpKS.jpg","color":"#6d9dce"}]}"##.utf8))
        }
        let client = try TomatoAPI(baseURL: URL(string: "https://example.invalid")!, session: URLSession(configuration: config))
        let result = try await client.categoryList()
        XCTAssertEqual(result.categories.first?.name, "Aventura")
    }

    func testCategoryRejectsInsecureImageURL() throws {
        let response = try JSONDecoder().decode(CategoriesResponse.self, from: Data(#"{"categories":[{"name":"Aventura","cape":"http://example.invalid/a.jpg"}]}"#.utf8))
        XCTAssertNil(response.categories[0].imageURL)
    }

    func testFeedSectionsPassesVersionAndParsesSyntheticResponse() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubProtocol.self]
        StubProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/v2/animes/feed")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "x-app"), "test-version")
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            // Synthetic payload: no real feed response is available yet.
            return (response, Data(#"{"data":[{"type":1234,"future_field":true}]}"#.utf8))
        }
        let client = try TomatoAPI(baseURL: URL(string: "https://example.invalid")!, session: URLSession(configuration: config))
        let feed = try await client.feedSections(appVersion: "test-version")
        XCTAssertEqual(feed.sections, [.object(["type": .number(1234), "future_field": .bool(true)])])
    }
}

private final class StubProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            guard let handler = Self.handler else { throw URLError(.badServerResponse) }
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
    override func stopLoading() {}
}
