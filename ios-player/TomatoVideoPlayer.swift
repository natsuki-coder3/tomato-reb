import SwiftUI
import AVKit
import Foundation

private struct NativePicturePlayer: UIViewControllerRepresentable {
    let player: AVPlayer
    @Binding var pictureInPictureActive: Bool
    var restore: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = true
        controller.allowsPictureInPicturePlayback = true
        controller.canStartPictureInPictureAutomaticallyFromInline = true
        controller.videoGravity = .resizeAspect
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        context.coordinator.parent = self
        if controller.player !== player { controller.player = player }
    }
    final class Coordinator: NSObject, AVPlayerViewControllerDelegate {
        var parent: NativePicturePlayer
        init(_ parent: NativePicturePlayer) { self.parent = parent }
        func playerViewControllerDidStartPictureInPicture(_ playerViewController: AVPlayerViewController) {
            parent.pictureInPictureActive = true
        }
        func playerViewControllerDidStopPictureInPicture(_ playerViewController: AVPlayerViewController) {
            parent.pictureInPictureActive = false
        }
        func playerViewController(_ playerViewController: AVPlayerViewController,
                                  restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
            parent.restore()
            completionHandler(true)
        }
    }
}

private final class PlaybackEvidence {
    private let lock = NSLock()
    private var playing = false
    func markPlaying() { lock.lock(); defer { lock.unlock() }; playing = true }
    func clear() { lock.lock(); defer { lock.unlock() }; playing = false }
    func wasPlaying() -> Bool { lock.lock(); defer { lock.unlock() }; return playing }
}

/// Plays a URL already obtained and authorized by the application.
/// Authentication, stream resolution and history belong to the caller.
struct TomatoVideoPlayer: View {
    let url: URL
    var title: String? = nil
    var autoplay = true
    var preservesPositionOnURLChange = false
    var refreshURL: (() async throws -> URL)? = nil
    var onEnd: (() -> Void)? = nil
    var onPlaybackStarted: (() -> Void)? = nil
    /// Used only on the first load of this view; later URL changes use the active position.
    var initialPositionSeconds: Double? = nil
    /// Reports position and optional finite duration while playing, on pause, exit and end.
    var onProgress: ((Double, Double?) -> Void)? = nil
    /// Called synchronously after the final disappearance progress report.
    var onStopped: (() -> Void)? = nil
    /// Installs a synchronous flush-and-stop operation for session replacement.
    var registerStop: ((@escaping () -> Void) -> Bool)? = nil
    var restoreFromPictureInPicture: (() -> Void)? = nil
    var onPictureInPictureChange: ((Bool) -> Void)? = nil

    @State private var player: AVPlayer?
    @State private var status: PlaybackStatus = .loading
    @State private var retryCount = 0
    @State private var pendingResume: ResumePoint?
    @State private var lastRequest: PlaybackRequest?
    @State private var hasPlayed = false
    @State private var didReportPlaybackStarted = false
    @State private var activeSeek: UUID?
    @State private var endBaseline: Double = 0
    @State private var playbackEvidence = PlaybackEvidence()
    @State private var playbackObservation: NSKeyValueObservation?
    @State private var stopped = false
    @State private var loadGeneration = UUID()
    @State private var pictureInPictureActive = false
    @State private var viewDisappeared = false

    private struct ResumePoint {
        let time: CMTime
        let shouldPlay: Bool
        var isInitial = false
    }

    private enum PlaybackStatus: Equatable {
        case loading
        case ready
        case failed
    }

    private struct PlaybackRequest: Equatable {
        let url: URL
        let retryCount: Int
    }

    var body: some View {
        ZStack {
                Color.black

                if let player {
                    NativePicturePlayer(player: player, pictureInPictureActive: $pictureInPictureActive) {
                        restoreFromPictureInPicture?()
                    }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                switch status {
                case .loading:
                    ProgressView("Carregando vídeo…")
                        .tint(.white)
                        .foregroundStyle(.white)
                        .padding()
                        .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 12))
                        .allowsHitTesting(false)
                case .ready:
                    EmptyView()
                case .failed:
                    VStack(spacing: 12) {
                        Text("Não foi possível reproduzir o vídeo.")
                            .multilineTextAlignment(.center)
                        Button("Tentar novamente") { retryCount += 1 }
                            .buttonStyle(.borderedProminent)
                    }
                    .foregroundStyle(.white)
                    .padding()
                    .background(.black.opacity(0.85), in: RoundedRectangle(cornerRadius: 12))
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .task(id: PlaybackRequest(url: url, retryCount: retryCount)) {
            await loadAndMonitor()
        }
        .onAppear { viewDisappeared = false }
        .onDisappear {
            viewDisappeared = true
            if !pictureInPictureActive { stopAndFlush() }
        }
        .onChange(of: pictureInPictureActive) { active in
            onPictureInPictureChange?(active)
            if !active && viewDisappeared { stopAndFlush() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { notification in
            guard let item = notification.object as? AVPlayerItem, item === player?.currentItem,
                  item.status == .readyToPlay, status != .failed, pendingResume == nil, activeSeek == nil,
                  let time = player?.currentTime().seconds, time.isFinite,
                  time > endBaseline, playbackEvidence.wasPlaying() || player?.timeControlStatus == .playing else { return }
            hasPlayed = true
            if !didReportPlaybackStarted {
                didReportPlaybackStarted = true
                onPlaybackStarted?()
            }
            if let player { reportProgress(from: player) }
            onEnd?()
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemTimeJumped)) { notification in
            guard let item = notification.object as? AVPlayerItem, item === player?.currentItem,
                  activeSeek == nil, let player else { return }
            let time = player.currentTime().seconds
            if time.isFinite, time >= 0 { endBaseline = min(endBaseline, time) }
            if player.timeControlStatus != .playing { playbackEvidence.clear() }
        }
    }

    @MainActor
    private func loadAndMonitor() async {
        guard !Task.isCancelled else { return }
        // A new task represents a new presentation or request. Older tasks are
        // invalidated by their generation, even if the view is shown again.
        stopped = false
        // Register before creating a player or awaiting a refreshed URL. A replaced
        // session refuses registration, so a delayed task cannot start playback.
        guard registerStop?({ stopAndFlush() }) ?? true else { stopped = true; return }
        let generation = UUID()
        loadGeneration = generation
        let request = PlaybackRequest(url: url, retryCount: retryCount)
        let isRetry = lastRequest?.url == url && lastRequest?.retryCount != retryCount
        if let player { reportProgress(from: player) }
        activeSeek = nil
        player?.currentItem?.cancelPendingSeeks()
        playbackObservation?.invalidate()
        playbackObservation = nil
        hasPlayed = false
        didReportPlaybackStarted = false
        playbackEvidence = PlaybackEvidence()
        endBaseline = 0
        if lastRequest == nil, let initialPositionSeconds,
           initialPositionSeconds.isFinite, initialPositionSeconds > 0 {
            pendingResume = ResumePoint(time: CMTime(seconds: initialPositionSeconds, preferredTimescale: 600),
                                        shouldPlay: autoplay, isInitial: true)
        }
        if preservesPositionOnURLChange, pendingResume == nil, let player,
           player.currentItem?.status == .readyToPlay {
            pendingResume = ResumePoint(time: player.currentTime(),
                                        shouldPlay: player.timeControlStatus != .paused)
        }
        player?.pause()
        player = nil
        lastRequest = request
        status = .loading
        let source: URL
        do {
            if isRetry, let refreshURL { source = try await refreshURL() }
            else { source = url }
        } catch {
            if !Task.isCancelled, !stopped, loadGeneration == generation, lastRequest == request { status = .failed }
            return
        }
        guard !Task.isCancelled, !stopped, loadGeneration == generation, lastRequest == request else { return }
        let item = AVPlayerItem(url: source)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
        let currentPlayer = AVPlayer(playerItem: item)
        player = currentPlayer
        let evidence = playbackEvidence
        playbackObservation = currentPlayer.observe(\.timeControlStatus, options: [.initial, .new]) { observed, _ in
            guard observed.timeControlStatus == .playing else { return }
            evidence.markPlaying()
        }
        if pendingResume == nil, autoplay { currentPlayer.play() }

        var loadingSince: TimeInterval? = ProcessInfo.processInfo.systemUptime
        var lastReadyPoint: ResumePoint?
        var lastReportedAt = ProcessInfo.processInfo.systemUptime
        var wasPlaying = false
        var lastProgress: (Double, Double?)?
        var lastReportedTime: Double?
        while !Task.isCancelled, !stopped, loadGeneration == generation, player === currentPlayer {
            if status == .failed { break }
            if item.status == .failed || currentPlayer.status == .failed {
                if preservesPositionOnURLChange, pendingResume == nil { pendingResume = lastReadyPoint }
                if hasPlayed, let lastProgress { onProgress?(lastProgress.0, lastProgress.1) }
                currentPlayer.pause()
                status = .failed
                break
            }

            if item.status == .readyToPlay, let resume = pendingResume, activeSeek == nil {
                guard resume.time.seconds.isFinite, resume.time.seconds >= 0 else {
                    currentPlayer.pause()
                    status = .failed
                    break
                }
                let duration = item.duration.seconds
                let hasDuration = duration.isFinite && duration > 0
                // A replacement stream can be shorter than the previous one. Seeking to
                // its end leaves no forward playback to establish a valid end event.
                let completed = hasDuration && (resume.isInitial
                    ? resume.time.seconds >= max(duration - 0.5, 0)
                    : resume.time.seconds >= duration)
                let seconds = completed ? 0 : (hasDuration ? min(resume.time.seconds, duration) : resume.time.seconds)
                endBaseline = seconds
                let seekID = UUID()
                activeSeek = seekID
                currentPlayer.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) { finished in
                    Task { @MainActor in
                        guard player === currentPlayer, activeSeek == seekID else { return }
                        activeSeek = nil
                        guard finished else { currentPlayer.pause(); status = .failed; return }
                        pendingResume = nil
                        if resume.shouldPlay { currentPlayer.play() }
                    }
                }
            }
            if item.status == .readyToPlay, pendingResume == nil, currentPlayer.timeControlStatus != .waitingToPlayAtSpecifiedRate {
                if !didReportPlaybackStarted, currentPlayer.rate > 0, currentPlayer.currentTime().seconds > 0 {
                    didReportPlaybackStarted = true
                    hasPlayed = true
                    onPlaybackStarted?()
                }
                let playing = currentPlayer.timeControlStatus == .playing
                let now = ProcessInfo.processInfo.systemUptime
                let point = progressSnapshot(from: currentPlayer)
                if let point { lastProgress = point }
                let changedWhilePaused = !playing && point.map { abs($0.0 - (lastReportedTime ?? $0.0)) >= 0.25 } == true
                if (wasPlaying && !playing) || (now - lastReportedAt >= 5 && (playing || changedWhilePaused)) {
                    reportProgress(from: currentPlayer)
                    lastReportedTime = point?.0
                    lastReportedAt = now
                }
                wasPlaying = playing
                if preservesPositionOnURLChange {
                    lastReadyPoint = ResumePoint(time: currentPlayer.currentTime(),
                                                 shouldPlay: currentPlayer.timeControlStatus != .paused)
                }
                loadingSince = nil
                status = .ready
            } else {
                let now = ProcessInfo.processInfo.systemUptime
                if let loadingSince, now - loadingSince >= 30 {
                    if preservesPositionOnURLChange, pendingResume == nil { pendingResume = lastReadyPoint }
                    if hasPlayed, let lastProgress { onProgress?(lastProgress.0, lastProgress.1) }
                    activeSeek = nil
                    item.cancelPendingSeeks()
                    currentPlayer.pause()
                    status = .failed
                    break
                }
                loadingSince = loadingSince ?? now
                status = .loading
            }

            do {
                try await Task.sleep(nanoseconds: 250_000_000)
            } catch {
                break
            }
        }

    }

    @MainActor
    private func stopAndFlush() {
        guard !stopped else { return }
        stopped = true
        loadGeneration = UUID()
        if let player { reportProgress(from: player) }
        onStopped?()
        activeSeek = nil
        player?.currentItem?.cancelPendingSeeks()
        playbackObservation?.invalidate()
        playbackObservation = nil
        player?.pause()
        player = nil
        pendingResume = nil
        lastRequest = nil
        hasPlayed = false
        didReportPlaybackStarted = false
    }

    @MainActor
    private func reportProgress(from currentPlayer: AVPlayer) {
        guard hasPlayed, pendingResume == nil, let point = progressSnapshot(from: currentPlayer) else { return }
        onProgress?(point.0, point.1)
    }

    @MainActor
    private func progressSnapshot(from currentPlayer: AVPlayer) -> (Double, Double?)? {
        guard player === currentPlayer,
              let item = currentPlayer.currentItem, item.status == .readyToPlay else { return nil }
        let time = currentPlayer.currentTime().seconds
        guard time.isFinite, time >= 0 else { return nil }
        let rawDuration = item.duration.seconds
        let duration: Double? = rawDuration.isFinite && rawDuration > 0 ? rawDuration : nil
        return (duration.map { min(time, $0) } ?? time, duration)
    }
}
