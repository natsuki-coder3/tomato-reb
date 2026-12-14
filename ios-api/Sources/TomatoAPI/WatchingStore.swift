import Foundation

/// A catalog title in the same persisted format used by earlier app builds.
public struct WatchedAnime: Codable, Equatable {
    public let id: String
    public let titles: [String: String]
    public let audio: String?
    public let poster_src: URL?
    public let poster_srcset: String?

    public init(id: String, titles: [String: String], audio: String?, poster_src: URL?, poster_srcset: String?) {
        self.id = id
        self.titles = titles
        self.audio = audio
        self.poster_src = poster_src
        self.poster_srcset = poster_srcset
    }
}

public struct WatchedEpisode: Codable, Equatable {
    public let id: String
    public let season: Int?
    public let number: Double
    public let title: String?

    public init(id: String, season: Int?, number: Double, title: String?) {
        self.id = id
        self.season = season
        self.number = number
        self.title = title
    }
}

public struct WatchingRecord: Codable, Equatable, Identifiable {
    public let anime: WatchedAnime
    public let episode: WatchedEpisode
    public let updatedAt: Date
    /// Nil means that the older app did not record a position.
    public let positionSeconds: Double?
    public let durationSeconds: Double?
    public var id: String { anime.id }

    public init(anime: WatchedAnime, episode: WatchedEpisode, updatedAt: Date,
                positionSeconds: Double?, durationSeconds: Double?) {
        self.anime = anime
        self.episode = episode
        self.updatedAt = updatedAt
        self.positionSeconds = positionSeconds
        self.durationSeconds = durationSeconds
    }
}

public enum WatchingStoreError: Error, Equatable {
    case unreadableHistory
    case invalidRecord
    case staleSession
}

/// Opaque identity for a single playback session, tied to one title and episode.
public struct WatchingSession: Equatable {
    fileprivate let animeID: String
    fileprivate let episodeID: String
    fileprivate let token: String
}

/// One source of truth for Home and Assistindo, serialized on the main actor.
/// Old records keep their original shape; absent progress means unknown, not zero.
/// Invalid records are rejected without rewriting, and legacy duplicates are deduplicated
/// in memory by most recent updatedAt. Session identities live in the same defaults suite
/// under `<key>.sessions`, so instances sharing defaults and key invalidate one another.
/// Begin only after an explicit playback selection, save the last position before ending,
/// and stop saving when `staleSession` is returned. Delete invalidates pending callbacks.
@MainActor
public final class WatchingStore {
    public static let key = "watchingAnime"
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = WatchingStore.key) {
        self.defaults = defaults
        self.key = key
    }

    public static func decode(_ data: Data) throws -> [WatchingRecord] {
        do {
            let records = try JSONDecoder().decode([WatchingRecord].self, from: data)
            guard records.allSatisfy({ record in
                !record.anime.id.isEmpty && !record.episode.id.isEmpty && record.episode.number.isFinite &&
                record.updatedAt.timeIntervalSinceReferenceDate.isFinite &&
                (record.positionSeconds.map { $0.isFinite && $0 >= 0 } ?? true) &&
                (record.durationSeconds.map { $0.isFinite && $0 > 0 } ?? true) &&
                (record.positionSeconds == nil || record.durationSeconds == nil ||
                 record.positionSeconds! <= record.durationSeconds!)
            }) else { throw WatchingStoreError.unreadableHistory }
            // Old versions could contain duplicates; expose the most recent without rewriting storage.
            var newest: [String: WatchingRecord] = [:]
            for record in records {
                if let previous = newest[record.id], previous.updatedAt >= record.updatedAt { continue }
                newest[record.id] = record
            }
            return newest.values.sorted { $0.updatedAt > $1.updatedAt }
        }
        catch { throw WatchingStoreError.unreadableHistory }
    }

    public func records() throws -> [WatchingRecord] {
        guard let value = defaults.object(forKey: key) else { return [] }
        guard let data = value as? Data else { throw WatchingStoreError.unreadableHistory }
        return try Self.decode(data)
    }

    /// Start explicitly when playback opens or changes episode. Invalidates the previous session.
    public func beginSession(animeID: String, episodeID: String) throws -> WatchingSession {
        guard !animeID.isEmpty, !episodeID.isEmpty else { throw WatchingStoreError.invalidRecord }
        _ = try records() // Do not mutate anything if existing history cannot be read.
        let session = WatchingSession(animeID: animeID, episodeID: episodeID, token: UUID().uuidString)
        var sessions = try readSessions()
        sessions[animeID] = session.token
        defaults.set(sessions, forKey: key + ".sessions")
        return session
    }

    /// Close the player after flushing its last progress. Never invalidate a newer session.
    public func endSession(_ session: WatchingSession) throws {
        var sessions = try readSessions()
        guard sessions[session.animeID] == session.token else { return }
        sessions.removeValue(forKey: session.animeID)
        defaults.set(sessions, forKey: key + ".sessions")
    }

    /// A seek backwards is intentional and therefore replaces the saved position.
    /// Passing nil for an unknown duration is valid; a position must be finite and nonnegative.
    public func save(session: WatchingSession, anime: WatchedAnime, episode: WatchedEpisode, positionSeconds: Double,
                     durationSeconds: Double?, at date: Date = Date()) throws {
        guard session.animeID == anime.id, session.episodeID == episode.id,
              try readSessions()[anime.id] == session.token else { throw WatchingStoreError.staleSession }
        guard !anime.id.isEmpty, !episode.id.isEmpty, episode.number.isFinite,
              positionSeconds.isFinite, positionSeconds >= 0,
              date.timeIntervalSinceReferenceDate.isFinite,
              durationSeconds.map({ $0.isFinite && $0 > 0 }) ?? true else {
            throw WatchingStoreError.invalidRecord
        }
        let position = durationSeconds.map { min(positionSeconds, $0) } ?? positionSeconds
        var current = try records()
        current.removeAll { $0.anime.id == anime.id }
        current.insert(WatchingRecord(anime: anime, episode: episode, updatedAt: date,
                                     positionSeconds: position, durationSeconds: durationSeconds), at: 0)
        try write(current)
    }

    public func remove(animeID: String) throws {
        var current = try records()
        var sessions = try readSessions()
        current.removeAll { $0.anime.id == animeID }
        try write(current)
        sessions.removeValue(forKey: animeID)
        defaults.set(sessions, forKey: key + ".sessions")
    }

    private func readSessions() throws -> [String: String] {
        guard let value = defaults.object(forKey: key + ".sessions") else { return [:] }
        guard let sessions = value as? [String: String] else { throw WatchingStoreError.unreadableHistory }
        return sessions
    }

    private func write(_ records: [WatchingRecord]) throws {
        let data = try JSONEncoder().encode(records)
        defaults.set(data, forKey: key)
    }
}
