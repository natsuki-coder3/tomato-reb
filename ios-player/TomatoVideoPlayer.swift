import SwiftUI
import AVKit
import Foundation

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

    @State private var player: AVPlayer?
    @State private var status: PlaybackStatus = .loading
    @State private var retryCount = 0
    @State private var pendingResume: ResumePoint?
    @State private var lastRequest: PlaybackRequest?

    private struct ResumePoint {
        let time: CMTime
        let shouldPlay: Bool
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
        VStack(alignment: .leading, spacing: 12) {
            if let title, !title.isEmpty {
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
            }

            ZStack {
                Color.black

                if let player {
                    VideoPlayer(player: player)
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
            .aspectRatio(16 / 9, contentMode: .fit)
        }
        .task(id: PlaybackRequest(url: url, retryCount: retryCount)) {
            await loadAndMonitor()
        }
        .onDisappear {
            player?.pause()
            player = nil
            pendingResume = nil
            lastRequest = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { notification in
            guard let item = notification.object as? AVPlayerItem, item === player?.currentItem else { return }
            onEnd?()
        }
    }

    @MainActor
    private func loadAndMonitor() async {
        guard !Task.isCancelled else { return }
        let request = PlaybackRequest(url: url, retryCount: retryCount)
        let isRetry = lastRequest?.url == url && lastRequest?.retryCount != retryCount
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
            if !Task.isCancelled, lastRequest == request { status = .failed }
            return
        }
        guard !Task.isCancelled, lastRequest == request else { return }
        let item = AVPlayerItem(url: source)
        let currentPlayer = AVPlayer(playerItem: item)
        player = currentPlayer
        if pendingResume == nil, autoplay { currentPlayer.play() }

        var loadingSince: TimeInterval? = ProcessInfo.processInfo.systemUptime
        var lastReadyPoint: ResumePoint?
        var reportedPlayback = false
        while !Task.isCancelled, player === currentPlayer {
            if item.status == .failed || currentPlayer.status == .failed {
                if preservesPositionOnURLChange, pendingResume == nil { pendingResume = lastReadyPoint }
                currentPlayer.pause()
                status = .failed
                break
            }

            if item.status == .readyToPlay, let resume = pendingResume {
                if resume.time.seconds.isFinite && resume.time.seconds > 0 {
                    await currentPlayer.seek(to: resume.time, toleranceBefore: .zero, toleranceAfter: .zero)
                }
                guard !Task.isCancelled, player === currentPlayer else { return }
                pendingResume = nil
                if resume.shouldPlay { currentPlayer.play() }
            }
            if item.status == .readyToPlay, currentPlayer.timeControlStatus != .waitingToPlayAtSpecifiedRate {
                if !reportedPlayback, currentPlayer.rate > 0, currentPlayer.currentTime().seconds > 0 {
                    reportedPlayback = true
                    onPlaybackStarted?()
                }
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
}
