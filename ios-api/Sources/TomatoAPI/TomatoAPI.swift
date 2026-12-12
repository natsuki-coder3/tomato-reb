import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum TomatoAPIError: Error {
    case invalidBaseURL
    case invalidResponse
    case httpStatus(Int, Data)
}

/// HTTP client for paths observed in the Android bundle. The server, its
/// authentication protocol and response schemas have not been verified.
public struct TomatoAPI {
    public let baseURL: URL
    private let headers: [String: String]
    private let session: URLSession

    public init(baseURL: URL, headers: [String: String] = [:], session: URLSession = .shared) throws {
        guard let components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false),
              ["http", "https"].contains(components.scheme?.lowercased() ?? ""),
              components.host != nil, components.query == nil, components.fragment == nil else {
            throw TomatoAPIError.invalidBaseURL
        }
        self.baseURL = baseURL
        self.headers = headers
        self.session = session
    }

    public func feed(appVersion: String) async throws -> JSONValue {
        try await request(path: "v2/animes/feed", extraHeaders: ["x-app": appVersion])
    }

    /// Parse the envelope while leaving the as-yet-unverified sections intact.
    public func feedSections(appVersion: String) async throws -> FeedResponse {
        try FeedResponse(json: await feed(appVersion: appVersion))
    }

    public func categories() async throws -> JSONValue {
        try await request(path: "v2/content/categories")
    }

    /// Decode the response shape observed on the public category endpoint.
    public func categoryList() async throws -> CategoriesResponse {
        let value = try await categories()
        return try JSONDecoder().decode(CategoriesResponse.self, from: JSONEncoder().encode(value))
    }

    /// `tags` is deliberately generic until the backend's accepted type is known.
    public func search(text: String, contentType: JSONValue, page: Int, tags: JSONValue? = nil) async throws -> JSONValue {
        var body: [String: JSONValue] = ["search": .string(text), "content_type": contentType, "page": .number(Double(page))]
        if let tags { body["tags"] = tags }
        return try await request(path: "v2/content/search", method: "POST", body: .object(body))
    }

    public func favorites(page: Int, filter: String) async throws -> JSONValue {
        try await request(path: "v2/user/favorites", query: [URLQueryItem(name: "page", value: String(page)), URLQueryItem(name: "filter", value: filter)])
    }

    /// Types are generic because the original values have not been verified.
    public func removeFavorite(content: JSONValue, type: JSONValue) async throws -> JSONValue {
        try await request(path: "v2/user/favorites", method: "DELETE", body: .object(["content": content, "type": type]))
    }

    private func request(path: String, method: String = "GET", query: [URLQueryItem] = [], body: JSONValue? = nil, extraHeaders: [String: String] = [:]) async throws -> JSONValue {
        let url = baseURL.appendingPathComponent(path)
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { throw TomatoAPIError.invalidBaseURL }
        if !query.isEmpty { components.queryItems = query }
        guard let finalURL = components.url else { throw TomatoAPIError.invalidBaseURL }
        var request = URLRequest(url: finalURL)
        request.httpMethod = method
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        for (name, value) in extraHeaders { request.setValue(value, forHTTPHeaderField: name) }
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw TomatoAPIError.invalidResponse }
        guard (200..<300).contains(response.statusCode) else { throw TomatoAPIError.httpStatus(response.statusCode, data) }
        if data.isEmpty { return .null }
        return try JSONDecoder().decode(JSONValue.self, from: data)
    }
}
