import Foundation

public enum FavoriteStoreError: Error { case unreadableFavorites }

/// Uses the original favoriteAnime JSON shape and never replaces unreadable data.
@MainActor
public final class FavoriteStore {
    public static let key = "favoriteAnime"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public static func canNavigate(id: String) -> Bool {
        !id.isEmpty && id != "." && id != ".." && !id.contains("/") &&
            id.rangeOfCharacter(from: .whitespacesAndNewlines) == nil
    }

    public func records() throws -> [WatchedAnime] {
        guard let value = defaults.object(forKey: Self.key) else { return [] }
        guard let data = value as? Data else { throw FavoriteStoreError.unreadableFavorites }
        do { return try JSONDecoder().decode([WatchedAnime].self, from: data) }
        catch { throw FavoriteStoreError.unreadableFavorites }
    }

    public func toggle(_ anime: WatchedAnime) throws {
        var current = try records()
        if current.contains(where: { $0.id == anime.id }) {
            current.removeAll { $0.id == anime.id }
        } else {
            current.append(anime)
        }
        let encoded = try JSONEncoder().encode(current)
        defaults.set(encoded, forKey: Self.key)
    }
}
