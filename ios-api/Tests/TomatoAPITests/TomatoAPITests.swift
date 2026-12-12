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
