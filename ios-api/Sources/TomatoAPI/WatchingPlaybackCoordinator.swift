import Foundation

/// Coordinates players within this process; this is not a cross-process lock.
@MainActor
public final class WatchingPlaybackCoordinator {
    public static let shared = WatchingPlaybackCoordinator()
    private struct Active {
        let id: UUID
        var finish: () -> Void
    }
    private var active: [String: Active] = [:]

    public init() {}

    /// Finish the old player synchronously before starting another session for this anime.
    public func finishPrevious(animeID: String) {
        guard let previous = active.removeValue(forKey: animeID) else { return }
        previous.finish()
    }

    /// Close only the matching player, so a late disappearance cannot stop its successor.
    public func finish(animeID: String, id: UUID) {
        guard active[animeID]?.id == id else { return }
        finishPrevious(animeID: animeID)
    }

    public func register(animeID: String, id: UUID, finish: @escaping () -> Void) {
        active[animeID] = Active(id: id, finish: finish)
    }

    @discardableResult
    public func update(animeID: String, id: UUID, finish: @escaping () -> Void) -> Bool {
        guard active[animeID]?.id == id else { return false }
        active[animeID]?.finish = finish
        return true
    }

    public func unregister(animeID: String, id: UUID) {
        guard active[animeID]?.id == id else { return }
        active.removeValue(forKey: animeID)
    }
}
