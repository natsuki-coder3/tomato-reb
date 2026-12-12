import Foundation

/// The observed public category response. Fields other than categories are
/// optional because the service has not published a compatibility contract.
public struct CategoriesResponse: Decodable, Equatable {
    public let status: Bool?
    public let message: String?
    public let categories: [TomatoCategory]
}

/// Category values observed on the public API on 12 December 2026.
public struct TomatoCategory: Decodable, Equatable, Identifiable {
    public let name: String
    public let cape: String?
    public let color: String?

    public var id: String { name }

    /// UI code can fall back gracefully if the server sends an invalid image URL.
    public var imageURL: URL? {
        guard let cape, let url = URL(string: cape),
              url.scheme?.lowercased() == "https", url.host != nil else { return nil }
        return url
    }
}
