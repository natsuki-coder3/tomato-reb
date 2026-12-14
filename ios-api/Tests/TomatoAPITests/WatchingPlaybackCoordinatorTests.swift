import Foundation
import XCTest
@testable import TomatoAPI

final class WatchingPlaybackCoordinatorTests: XCTestCase {
    func testCloseBeforePlayerRegistersStopsOnlyItsOwnSession() async throws {
        try await MainActor.run {
            let defaults = UserDefaults(suiteName: "WatchingCoordinatorTests." + UUID().uuidString)!
            let store = WatchingStore(defaults: defaults)
            let coordinator = WatchingPlaybackCoordinator()
            let anime = WatchedAnime(id: "a", titles: [:], audio: nil, poster_src: nil, poster_srcset: nil)
            let episode = WatchedEpisode(id: "e", season: 1, number: 1, title: nil)
            let first = try store.beginSession(animeID: "a", episodeID: "e")
            let firstID = UUID()
            var closeCount = 0
            coordinator.register(animeID: "a", id: firstID) {
                closeCount += 1
                try? store.endSession(first)
            }
            coordinator.finish(animeID: "a", id: firstID)
            coordinator.finish(animeID: "a", id: firstID)
            XCTAssertEqual(closeCount, 1)
            XCTAssertFalse(coordinator.update(animeID: "a", id: firstID) { XCTFail("Closed player registered") })
            XCTAssertThrowsError(try store.save(session: first, anime: anime, episode: episode, positionSeconds: 1, durationSeconds: nil))
            let second = try store.beginSession(animeID: "a", episodeID: "e")
            let secondID = UUID()
            var secondClosed = false
            coordinator.register(animeID: "a", id: secondID) { secondClosed = true }
            XCTAssertTrue(coordinator.update(animeID: "a", id: secondID) { secondClosed = true })
            coordinator.finish(animeID: "a", id: firstID)
            XCTAssertFalse(secondClosed)
            try store.save(session: second, anime: anime, episode: episode, positionSeconds: 2, durationSeconds: nil)
            XCTAssertEqual(try store.records().first?.positionSeconds, 2)
        }
    }

    func testReplacementFlushesBeforeNewSessionAndLateUnregisterIsHarmless() async throws {
        try await MainActor.run {
            let defaults = UserDefaults(suiteName: "WatchingCoordinatorTests." + UUID().uuidString)!
            let store = WatchingStore(defaults: defaults)
            let coordinator = WatchingPlaybackCoordinator()
            let anime = WatchedAnime(id: "a", titles: [:], audio: nil, poster_src: nil, poster_srcset: nil)
            let episode = WatchedEpisode(id: "e", season: 1, number: 1, title: nil)
            let old = try store.beginSession(animeID: "a", episodeID: "e")
            let oldID = UUID()
            var flushError: Error?
            coordinator.register(animeID: "a", id: oldID) {
                do {
                    try store.save(session: old, anime: anime, episode: episode, positionSeconds: 42, durationSeconds: 100)
                    try store.endSession(old)
                } catch { flushError = error }
            }
            coordinator.finishPrevious(animeID: "a")
            XCTAssertNil(flushError)
            XCTAssertEqual(try store.records().first?.positionSeconds, 42)
            let new = try store.beginSession(animeID: "a", episodeID: "e")
            let newID = UUID()
            var newStopped = false
            coordinator.register(animeID: "a", id: newID) { newStopped = true }
            coordinator.unregister(animeID: "a", id: oldID)
            try store.endSession(old)
            try store.save(session: new, anime: anime, episode: episode, positionSeconds: 43, durationSeconds: 100)
            coordinator.finishPrevious(animeID: "a")
            XCTAssertTrue(newStopped)
            XCTAssertEqual(try store.records().first?.positionSeconds, 43)
        }
    }

    func testDeletedRecordIsNotResurrectedByReplacementFlush() async throws {
        try await MainActor.run {
            let defaults = UserDefaults(suiteName: "WatchingCoordinatorTests." + UUID().uuidString)!
            let store = WatchingStore(defaults: defaults)
            let coordinator = WatchingPlaybackCoordinator()
            let anime = WatchedAnime(id: "a", titles: [:], audio: nil, poster_src: nil, poster_srcset: nil)
            let episode = WatchedEpisode(id: "e", season: 1, number: 1, title: nil)
            let session = try store.beginSession(animeID: "a", episodeID: "e")
            try store.save(session: session, anime: anime, episode: episode, positionSeconds: 1, durationSeconds: nil)
            coordinator.register(animeID: "a", id: UUID()) {
                try? store.save(session: session, anime: anime, episode: episode, positionSeconds: 2, durationSeconds: nil)
            }
            try store.remove(animeID: "a")
            coordinator.finishPrevious(animeID: "a")
            XCTAssertTrue(try store.records().isEmpty)
        }
    }
}
