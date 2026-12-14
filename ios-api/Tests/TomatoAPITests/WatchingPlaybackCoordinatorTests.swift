import Foundation
import XCTest
@testable import TomatoAPI

final class WatchingPlaybackCoordinatorTests: XCTestCase {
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
