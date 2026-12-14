import Foundation

private func validHomeIdentifier(_ id: String) -> Bool {
    !id.isEmpty && id != "." && id != ".." &&
        id.rangeOfCharacter(from: .whitespacesAndNewlines) == nil && !id.contains("/")
}

/// The episode's parent anime uses the title fields only; unrelated extra fields are ignored.
struct FireHomeAnimeReference: Decodable {
    let id: String
    let titles: [String: String]
    let audio: String?
    let poster_src: URL?
    let poster_srcset: String?

    private enum CodingKeys: String, CodingKey { case id, titles, audio, poster_src, poster_srcset }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let identifier = try container.decode(String.self, forKey: .id)
        guard validHomeIdentifier(identifier) else {
            throw DecodingError.dataCorruptedError(forKey: .id, in: container, debugDescription: "Invalid identifier")
        }
        id = identifier
        titles = try container.decode([String: String].self, forKey: .titles)
        audio = try container.decodeIfPresent(String.self, forKey: .audio)
        poster_src = try container.decodeIfPresent(URL.self, forKey: .poster_src)
        poster_srcset = try container.decodeIfPresent(String.self, forKey: .poster_srcset)
    }
}

struct FireHomeItem: Decodable, Identifiable {
    let id: String
    let titles: [String: String]
    let audio: String?
    let poster_src: URL?
    let poster_srcset: String?
    let season: Int?
    let number: Double?

    private enum CodingKeys: String, CodingKey { case id, titles, audio, poster_src, poster_srcset, season, number }
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let identifier = try container.decode(String.self, forKey: .id)
        guard validHomeIdentifier(identifier) else {
            throw DecodingError.dataCorruptedError(forKey: .id, in: container, debugDescription: "Invalid identifier")
        }
        id = identifier
        titles = try container.decode([String: String].self, forKey: .titles)
        audio = try container.decodeIfPresent(String.self, forKey: .audio)
        poster_src = try container.decodeIfPresent(URL.self, forKey: .poster_src)
        poster_srcset = try container.decodeIfPresent(String.self, forKey: .poster_srcset)
        season = try container.decodeIfPresent(Int.self, forKey: .season)
        number = try container.decodeIfPresent(Double.self, forKey: .number)
    }
}

struct FireHomeSection: Decodable {
    let key: String
    let items: [FireHomeItem]
    let hasInvalidItems: Bool

    private enum CodingKeys: String, CodingKey { case key, items }
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        key = try container.decode(String.self, forKey: .key)
        if let values = try? container.decode([LossyHomeValue<FireHomeItem>].self, forKey: .items) {
            items = values.compactMap(\.value)
            hasInvalidItems = values.count != items.count
        } else {
            items = []
            hasInvalidItems = true
        }
    }
}

struct FireHomeData: Decodable {
    let carousels: [FireHomeSection]
    let hasInvalidSections: Bool

    private enum CodingKeys: String, CodingKey { case carousels }
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let sections = try container.decode([LossyHomeValue<FireHomeSection>].self, forKey: .carousels)
        carousels = sections.compactMap(\.value)
        hasInvalidSections = sections.count != carousels.count
    }

    var hasIncompleteContent: Bool {
        hasInvalidSections || carousels.contains { $0.hasInvalidItems }
    }

    /// Preserve all valid cards if the source repeats a carousel key.
    func items(forKey key: String) -> [FireHomeItem] {
        carousels.filter { $0.key == key }.flatMap(\.items)
    }
}

private struct LossyHomeValue<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}
