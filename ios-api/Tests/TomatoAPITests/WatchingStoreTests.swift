import Foundation
import XCTest
@testable import TomatoAPI

final class WatchingStoreTests: XCTestCase {
    func testOldPlayerStopCannotEndNewSessionAndDeleteBlocksLateProgress() async throws {
        try await MainActor.run {
            let store = WatchingStore(defaults: defaults())
            let old = try store.beginSession(animeID: anime.id, episodeID: first.id)
            try store.save(session: old, anime: anime, episode: first, positionSeconds: 95, durationSeconds: 100)
            let next = try store.beginSession(animeID: anime.id, episodeID: second.id)
            try store.endSession(old)
            try store.save(session: next, anime: anime, episode: second, positionSeconds: 4, durationSeconds: 100)
            XCTAssertEqual(try store.records().first?.episode.id, second.id)
            try store.remove(animeID: anime.id)
            XCTAssertThrowsError(try store.save(session: next, anime: anime, episode: second, positionSeconds: 7, durationSeconds: 100))
            XCTAssertTrue(try store.records().isEmpty)
        }
    }

    private let anime = WatchedAnime(id: "anime-1", titles: ["BR": "Título"], audio: nil,
                                     poster_src: nil, poster_srcset: nil)
    private let first = WatchedEpisode(id: "ep-1", season: 1, number: 1, title: nil)
    private let second = WatchedEpisode(id: "ep-2", season: 1, number: 2, title: "Próximo")

    /// Isolated suite: tests never touch the application's real history.
    private func defaults() -> UserDefaults {
        UserDefaults(suiteName: "WatchingStoreTests." + UUID().uuidString)!
    }

    func testLegacyJSONMigratesWithoutRewritingUntilSave() async throws {
        try await MainActor.run {
            let defaults = defaults()
            let old = Data(#"[{"anime":{"id":"anime-1","titles":{"BR":"Título"}},"episode":{"id":"ep-1","season":1,"number":1},"updatedAt":123}]"#.utf8)
            defaults.set(old, forKey: WatchingStore.key)
            let store = WatchingStore(defaults: defaults)
            let legacy = try XCTUnwrap(store.records().first)
            XCTAssertEqual(legacy.episode.id, "ep-1")
            XCTAssertNil(legacy.positionSeconds)
            XCTAssertEqual(defaults.data(forKey: WatchingStore.key), old)
            let session = try store.beginSession(animeID: anime.id, episodeID: first.id)
            try store.save(session: session, anime: anime, episode: first, positionSeconds: 25, durationSeconds: 100)
            let loaded = try XCTUnwrap(WatchingStore(defaults: defaults).records().first)
            XCTAssertEqual(loaded.positionSeconds, 25)
            XCTAssertEqual(loaded.durationSeconds, 100)
        }
    }

    func testUpdatesDeduplicateAndSupportBackwardSeekAndEpisodeSwitch() async throws {
        try await MainActor.run {
            let store = WatchingStore(defaults: defaults())
            let firstSession = try store.beginSession(animeID: anime.id, episodeID: first.id)
            try store.save(session: firstSession, anime: anime, episode: first, positionSeconds: 90, durationSeconds: 100)
            try store.save(session: firstSession, anime: anime, episode: first, positionSeconds: 30, durationSeconds: 100)
            XCTAssertEqual(try store.records().first?.positionSeconds, 30)
            let secondSession = try store.beginSession(animeID: anime.id, episodeID: second.id)
            try store.save(session: secondSession, anime: anime, episode: second, positionSeconds: 2, durationSeconds: nil)
            let records = try store.records()
            XCTAssertEqual(records.count, 1)
            XCTAssertEqual(records[0].episode.id, "ep-2")
            XCTAssertEqual(records[0].positionSeconds, 2)
            XCTAssertNil(records[0].durationSeconds)
        }
    }

    func testInvalidProgressDoesNotModifySavedHistory() async throws {
        try await MainActor.run {
            let store = WatchingStore(defaults: defaults())
            let session = try store.beginSession(animeID: anime.id, episodeID: first.id)
            try store.save(session: session, anime: anime, episode: first, positionSeconds: 10, durationSeconds: 100)
            let before = try store.records()
            for invalid in [Double.nan, Double.infinity, -1] {
                XCTAssertThrowsError(try store.save(session: session, anime: anime, episode: first, positionSeconds: invalid, durationSeconds: 100))
            }
            XCTAssertThrowsError(try store.save(session: session, anime: anime, episode: first, positionSeconds: 10, durationSeconds: 0))
            XCTAssertEqual(try store.records(), before)
        }
    }

    func testCorruptHistoryIsNotOverwrittenBySaveOrDelete() async throws {
        try await MainActor.run {
            let defaults = defaults()
            let store = WatchingStore(defaults: defaults)
            let session = try store.beginSession(animeID: anime.id, episodeID: first.id)
            let corrupted = Data("not-json".utf8)
            defaults.set(corrupted, forKey: WatchingStore.key)
            XCTAssertThrowsError(try store.save(session: session, anime: anime, episode: first, positionSeconds: 10, durationSeconds: nil))
            XCTAssertThrowsError(try store.remove(animeID: anime.id))
            XCTAssertEqual(defaults.data(forKey: WatchingStore.key), corrupted)
        }
    }

    func testDurationClampAndRemoveOnlySelectedTitle() async throws {
        try await MainActor.run {
            let store = WatchingStore(defaults: defaults())
            let other = WatchedAnime(id: "anime-2", titles: ["BR": "Outro"], audio: nil,
                                     poster_src: nil, poster_srcset: nil)
            let firstSession = try store.beginSession(animeID: anime.id, episodeID: first.id)
            let otherSession = try store.beginSession(animeID: other.id, episodeID: second.id)
            try store.save(session: firstSession, anime: anime, episode: first, positionSeconds: 120, durationSeconds: 100)
            try store.save(session: otherSession, anime: other, episode: second, positionSeconds: 5, durationSeconds: nil)
            XCTAssertEqual(try store.records().last?.positionSeconds, 100)
            try store.remove(animeID: other.id)
            XCTAssertEqual(try store.records().map(\.id), [anime.id])
        }
    }
}
