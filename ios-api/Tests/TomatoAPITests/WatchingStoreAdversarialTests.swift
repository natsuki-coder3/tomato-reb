import Foundation
import XCTest
@testable import TomatoAPI

final class WatchingStoreAdversarialTests: XCTestCase {
    private let anime = WatchedAnime(id: "a", titles: ["BR": "A"], audio: nil, poster_src: nil, poster_srcset: nil)
    private let first = WatchedEpisode(id: "one", season: 1, number: 1, title: nil)
    private let second = WatchedEpisode(id: "two", season: 1, number: 2, title: nil)

    func testLateOldEpisodeUpdateMustNotReplaceNewEpisode() async throws {
        try await MainActor.run {
            let suite = "WatchingStoreAdversarial." + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            let store = WatchingStore(defaults: defaults)
            let stale = try store.beginSession(animeID: anime.id, episodeID: first.id)
            let active = try store.beginSession(animeID: anime.id, episodeID: second.id)
            try store.save(session: active, anime: anime, episode: second, positionSeconds: 12, durationSeconds: 100,
                           at: Date(timeIntervalSince1970: 200))
            XCTAssertThrowsError(try store.save(session: stale, anime: anime, episode: first, positionSeconds: 90,
                                                durationSeconds: 100, at: Date(timeIntervalSince1970: 100)))
            XCTAssertEqual(try store.records().first?.episode.id, second.id)
        }
    }

    func testDecodedHistoryDoesNotExposeDuplicateAnime() async throws {
        try await MainActor.run {
            let suite = "WatchingStoreAdversarial." + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            let duplicate = Data(#"[{"anime":{"id":"a","titles":{"BR":"A"}},"episode":{"id":"one","season":1,"number":1},"updatedAt":1},{"anime":{"id":"a","titles":{"BR":"A"}},"episode":{"id":"two","season":1,"number":2},"updatedAt":2}]"#.utf8)
            defaults.set(duplicate, forKey: WatchingStore.key)
            let records = try WatchingStore(defaults: defaults).records()
            XCTAssertEqual(Set(records.map(\.id)).count, records.count)
        }
    }

    func testMalformedPersistedPositionIsNotReturnedForPlayback() async throws {
        try await MainActor.run {
            let suite = "WatchingStoreAdversarial." + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            let invalid = Data(#"[{"anime":{"id":"a","titles":{"BR":"A"}},"episode":{"id":"one","season":1,"number":1},"updatedAt":1,"positionSeconds":-20,"durationSeconds":0}]"#.utf8)
            defaults.set(invalid, forKey: WatchingStore.key)
            let store = WatchingStore(defaults: defaults)
            XCTAssertThrowsError(try store.records())
            XCTAssertThrowsError(try store.beginSession(animeID: anime.id, episodeID: first.id))
            XCTAssertEqual(defaults.data(forKey: WatchingStore.key), invalid)
        }
    }

    func testDeleteInvalidatesInFlightPlaybackCallbacks() async throws {
        try await MainActor.run {
            let suite = "WatchingStoreAdversarial." + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            let store = WatchingStore(defaults: defaults)
            let session = try store.beginSession(animeID: anime.id, episodeID: first.id)
            try store.save(session: session, anime: anime, episode: first, positionSeconds: 20, durationSeconds: 100)
            try store.remove(animeID: anime.id)
            XCTAssertThrowsError(try store.save(session: session, anime: anime, episode: first, positionSeconds: 21, durationSeconds: 100))
            XCTAssertTrue(try store.records().isEmpty)
        }
    }

    func testSeparateStoresShareSessionsAndLateCloseKeepsNewSession() async throws {
        try await MainActor.run {
            let suite = "WatchingStoreAdversarial." + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            let oldStore = WatchingStore(defaults: defaults)
            let newStore = WatchingStore(defaults: try XCTUnwrap(UserDefaults(suiteName: suite)))
            let old = try oldStore.beginSession(animeID: anime.id, episodeID: first.id)
            let new = try newStore.beginSession(animeID: anime.id, episodeID: second.id)
            try oldStore.endSession(old)
            XCTAssertThrowsError(try oldStore.save(session: old, anime: anime, episode: first, positionSeconds: 90, durationSeconds: 100))
            try newStore.save(session: new, anime: anime, episode: second, positionSeconds: 5, durationSeconds: 100)
            XCTAssertEqual(try oldStore.records().first?.episode.id, second.id)
            try newStore.endSession(new)
            XCTAssertThrowsError(try newStore.save(session: new, anime: anime, episode: second, positionSeconds: 6, durationSeconds: 100))
            XCTAssertEqual(try oldStore.records().first?.positionSeconds, 5)
        }
    }

    func testCorruptedSessionDataDoesNotEraseSavedHistory() async throws {
        try await MainActor.run {
            let suite = "WatchingStoreAdversarial." + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            let store = WatchingStore(defaults: defaults)
            let session = try store.beginSession(animeID: anime.id, episodeID: first.id)
            try store.save(session: session, anime: anime, episode: first, positionSeconds: 20, durationSeconds: 100)
            let before = try XCTUnwrap(defaults.data(forKey: WatchingStore.key))
            defaults.set("unexpected", forKey: WatchingStore.key + ".sessions")
            XCTAssertThrowsError(try store.remove(animeID: anime.id))
            XCTAssertThrowsError(try store.beginSession(animeID: anime.id, episodeID: second.id))
            XCTAssertEqual(defaults.data(forKey: WatchingStore.key), before)
        }
    }
}
