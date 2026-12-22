import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import TomatoAPI

final class AniListAPITests: XCTestCase {
    func testSearchSendsVariablesAndDecodesCatalogDetails() async throws {
        let results = try await search("  \(AniListSearchProtocol.catalogQuery)\n")

        XCTAssertEqual(results.map(\.id), [321, 654])
        let anime = try XCTUnwrap(results.first)
        XCTAssertEqual(anime.title, "Example anime")
        XCTAssertEqual(anime.coverURL?.absoluteString, "https://example.invalid/medium.jpg")
        XCTAssertEqual(anime.year, 2024)
        XCTAssertEqual(anime.episodes, 12)
        XCTAssertEqual(anime.genres, ["Adventure"])
        XCTAssertEqual(anime.synopsis, "First paragraph\nSecond paragraph")

        let sparseAnime = try XCTUnwrap(results.last)
        XCTAssertEqual(sparseAnime.title, "Second entry")
        XCTAssertNil(sparseAnime.coverURL)
        XCTAssertNil(sparseAnime.episodes)
        XCTAssertNil(sparseAnime.synopsis)
        XCTAssertTrue(sparseAnime.genres.isEmpty)
    }

    func testEmptyCatalogAndBlankQueryReturnNoResults() async throws {
        let empty = try await search("empty")
        let blank = try await search(" \n\t")

        XCTAssertTrue(empty.isEmpty)
        XCTAssertTrue(blank.isEmpty)
    }

    func testForbiddenResponseIsNotAnEmptyCatalog() async throws {
        do {
            _ = try await search("forbidden")
            XCTFail("Expected HTTP 403 to fail")
        } catch let error as AniListAPIError {
            XCTAssertEqual(error, .httpStatus(403))
        }
    }

    func testGraphQLErrorIsNotAnEmptyCatalog() async throws {
        do {
            _ = try await search("graphql error")
            XCTFail("Expected a GraphQL error to fail")
        } catch let error as AniListAPIError {
            XCTAssertEqual(error, .graphQLFailure)
        }
    }

    private func search(_ query: String) async throws -> [AniListAnime] {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [AniListSearchProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        return try await AniListAPI(session: session).search(query)
    }
}

private final class AniListSearchProtocol: URLProtocol {
    static let catalogQuery = "Anime \"特集\" { fragment }"

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        do {
            let (status, body) = try responsePayload()
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    private func responsePayload() throws -> (status: Int, body: String) {
        let payload = try JSONDecoder().decode(Payload.self, from: requestBody())
        switch payload.variables.search {
        case Self.catalogQuery:
            XCTAssertEqual(request.url?.scheme, "https")
            XCTAssertEqual(request.url?.host, "graphql.anilist.co")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
            XCTAssertTrue(payload.query.contains("search: $search"))
            XCTAssertTrue(payload.query.contains("type: ANIME"))
            XCTAssertTrue(payload.query.contains("isAdult: false"))
            XCTAssertTrue(payload.query.contains("perPage: 20"))
            XCTAssertFalse(payload.query.contains(Self.catalogQuery))

            // Synthetic envelope with a null item, an HTTPS cover fallback and missing metadata.
            return (200, #"""
                {"data":{"Page":{"media":[
                    {"id":321,"title":{"romaji":" ","english":"Example anime"},
                     "coverImage":{"large":"http://example.invalid/large.jpg","medium":"https://example.invalid/medium.jpg"},
                     "seasonYear":null,"startDate":{"year":2024},"episodes":12,"genres":["Adventure",null],
                     "description":"<i>First paragraph</i><br>Second paragraph"},
                    null,
                    {"id":654,"title":{"romaji":"Second entry"}}
                ]}}}
                """#)
        case "empty":
            return (200, #"{"data":{"Page":{"media":[]}}}"#)
        case "forbidden":
            return (403, "<html>Access denied</html>")
        case "graphql error":
            return (200, #"{"data":{"Page":{"media":[]}},"errors":[{"message":"Search error"}]}"#)
        default:
            XCTFail("Unexpected search request")
            throw URLError(.badURL)
        }
    }

    private func requestBody() throws -> Data {
        if let body = request.httpBody { return body }

        let stream = try XCTUnwrap(request.httpBodyStream)
        stream.open()
        defer { stream.close() }

        let chunkSize = 4096
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: chunkSize)
        while true {
            let length = stream.read(&buffer, maxLength: chunkSize)
            guard length >= 0 else { throw stream.streamError ?? URLError(.cannotDecodeContentData) }
            guard length > 0 else { return data }
            data.append(contentsOf: buffer.prefix(length))
        }
    }

    private struct Payload: Decodable {
        struct Variables: Decodable {
            let search: String
        }

        let query: String
        let variables: Variables
    }
}
