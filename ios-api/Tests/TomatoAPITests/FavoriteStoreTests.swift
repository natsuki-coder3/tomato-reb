import Foundation
import XCTest
@testable import TomatoAPI

final class FavoriteStoreTests: XCTestCase {
    func testLegacyDuplicatesAndInvalidIDsStayVisibleWithoutRewrite() async throws {
        try await MainActor.run {
            let defaults = UserDefaults(suiteName: "FavoriteStoreTests." + UUID().uuidString)!
            let store = FavoriteStore(defaults: defaults)
            let legacy = Data(#"[{"id":"a","titles":{"BR":"A"}},{"id":"a","titles":{"BR":"B"}},{"id":"..","titles":{"BR":"Inválido"}}]"#.utf8)
            defaults.set(legacy, forKey: FavoriteStore.key)
            let records = try store.records()
            XCTAssertEqual(records.map(\.id), ["a", "a", ".."])
            XCTAssertEqual(defaults.data(forKey: FavoriteStore.key), legacy)
            XCTAssertTrue(FavoriteStore.canNavigate(id: "a"))
            for id in ["", ".", "..", "a/b", "a b"] {
                XCTAssertFalse(FavoriteStore.canNavigate(id: id))
            }
        }
    }

    func testUnreadableDataIsNeverOverwrittenOnToggle() async throws {
        try await MainActor.run {
            let defaults = UserDefaults(suiteName: "FavoriteStoreTests." + UUID().uuidString)!
            let store = FavoriteStore(defaults: defaults)
            let anime = WatchedAnime(id: "a", titles: [:], audio: nil, poster_src: nil, poster_srcset: nil)
            for data in [Data(), Data("broken".utf8), Data(#"[{"id":5}]"#.utf8)] {
                defaults.set(data, forKey: FavoriteStore.key)
                XCTAssertThrowsError(try store.records())
                XCTAssertThrowsError(try store.toggle(anime))
                XCTAssertEqual(defaults.data(forKey: FavoriteStore.key), data)
            }
            defaults.set("wrong type", forKey: FavoriteStore.key)
            XCTAssertThrowsError(try store.toggle(anime))
            XCTAssertEqual(defaults.string(forKey: FavoriteStore.key), "wrong type")
        }
    }

    func testLegacyFavoritesArePreservedWhenToggling() async throws {
        try await MainActor.run {
            let defaults = UserDefaults(suiteName: "FavoriteStoreTests." + UUID().uuidString)!
            let store = FavoriteStore(defaults: defaults)
            let legacy = Data(#"[{"id":"a","titles":{"BR":"Primeiro"}}]"#.utf8)
            defaults.set(legacy, forKey: FavoriteStore.key)
            let added = WatchedAnime(id: "b", titles: ["BR": "Segundo"], audio: nil, poster_src: nil, poster_srcset: nil)
            try store.toggle(added)
            XCTAssertEqual(try store.records().map(\.id), ["a", "b"])
            try store.toggle(added)
            XCTAssertEqual(try store.records().map(\.id), ["a"])
            XCTAssertEqual(try store.records().first?.titles["BR"], "Primeiro")
        }
    }
}
