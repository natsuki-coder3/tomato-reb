import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum AniListAPIError: Error, Equatable {
    case invalidResponse
    case httpStatus(Int)
    case graphQLFailure
}

/// Public catalog search. Queries do not require an AniList account.
public struct AniListAPI {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func search(_ query: String) async throws -> [AniListAnime] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !search.isEmpty else { return [] }

        var request = URLRequest(url: Self.endpoint, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(SearchRequest(
            query: Self.searchQuery,
            variables: .init(search: search)
        ))

        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw AniListAPIError.invalidResponse
        }
        guard (200..<300).contains(response.statusCode) else {
            throw AniListAPIError.httpStatus(response.statusCode)
        }

        let result = try JSONDecoder().decode(SearchResponse.self, from: data)
        if let errors = result.errors, !errors.isEmpty {
            throw AniListAPIError.graphQLFailure
        }
        guard let media = result.data?.page?.media else {
            throw AniListAPIError.invalidResponse
        }
        return media.compactMap { $0 }
    }

    private static let endpoint = URL(string: "https://graphql.anilist.co")!
    private static let searchQuery = """
        query SearchAnime($search: String!) {
          Page(page: 1, perPage: 20) {
            media(search: $search, type: ANIME, isAdult: false, sort: SEARCH_MATCH) {
              id
              title { romaji english native }
              coverImage { large medium }
              seasonYear
              startDate { year }
              episodes
              genres
              description(asHtml: false)
            }
          }
        }
        """

    private struct SearchRequest: Encodable {
        struct Variables: Encodable {
            let search: String
        }

        let query: String
        let variables: Variables
    }

    private struct SearchResponse: Decodable {
        struct Catalog: Decodable {
            struct Page: Decodable {
                let media: [AniListAnime?]?
            }

            let page: Page?

            enum CodingKeys: String, CodingKey {
                case page = "Page"
            }
        }

        struct GraphQLError: Decodable {
            let message: String
        }

        let data: Catalog?
        let errors: [GraphQLError]?
    }
}

public struct AniListAnime: Decodable, Identifiable {
    public let id: Int
    public let episodes: Int?

    public var title: String {
        [titles?.romaji, titles?.english, titles?.native]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? "Anime nº \(id)"
    }

    public var coverURL: URL? {
        [coverImage?.large, coverImage?.medium]
            .compactMap { value -> URL? in
                guard let value, let url = URL(string: value),
                      url.scheme?.lowercased() == "https", url.host != nil else { return nil }
                return url
            }
            .first
    }

    public var year: Int? { seasonYear ?? startDate?.year }

    public var genres: [String] { genreValues?.compactMap { $0 } ?? [] }

    public var synopsis: String? {
        guard let description else { return nil }
        let text = description
            .replacingOccurrences(of: #"(?i)<br\s*/?>|</p>"#, with: "\n", options: .regularExpression)
            .replacingOccurrences(of: #"</?[A-Za-z][^>]*>"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private let titles: Titles?
    private let coverImage: CoverImage?
    private let seasonYear: Int?
    private let startDate: StartDate?
    private let genreValues: [String?]?
    private let description: String?

    private enum CodingKeys: String, CodingKey {
        case id, episodes, coverImage, seasonYear, startDate, description
        case titles = "title"
        case genreValues = "genres"
    }

    private struct Titles: Decodable {
        let romaji: String?
        let english: String?
        let native: String?
    }

    private struct CoverImage: Decodable {
        let large: String?
        let medium: String?
    }

    private struct StartDate: Decodable {
        let year: Int?
    }
}
