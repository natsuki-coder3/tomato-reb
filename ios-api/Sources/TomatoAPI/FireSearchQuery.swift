import Foundation

/// Parameters for the public catalog search; a genre is the value provided by the source.
struct FireSearchQuery: Equatable, Hashable {
    let text: String
    let genre: String?

    var trimmedText: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    var path: String { trimmedText.isEmpty ? "animes" : "animes/pesquisar" }

    func items(page: Int) -> [URLQueryItem] {
        let search = trimmedText.lowercased() == "tqq" ? "Quintessential" : trimmedText
        var items: [URLQueryItem] = []
        if !search.isEmpty { items.append(URLQueryItem(name: "q", value: search)) }
        if let genre, !genre.isEmpty { items.append(URLQueryItem(name: "genre", value: genre)) }
        if page > 1 { items.append(URLQueryItem(name: "page", value: String(page))) }
        return items
    }
}

/// A response is usable only while the originating request is current.
struct FireSearchRequest: Equatable {
    let search: FireSearchQuery
    let page: Int
    let attempt: Int

    func accepts(current: FireSearchRequest, responsePage: Int, lastPage: Int) -> Bool {
        self == current && page > 0 && responsePage == page && lastPage >= responsePage
    }
}

enum FireRequestURL {
    static func make(path: String, items: [URLQueryItem]) -> URL? {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "api.animefire.one"
        parts.path = "/" + path
        if !items.isEmpty {
            parts.queryItems = items
            // A literal plus is interpreted as a space by form-style decoders.
            parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        return parts.url
    }
}
