import SwiftUI
import AVKit

/// Plays a URL already obtained and authorized by the application.
/// Authentication, stream resolution and history belong to the caller.
struct TomatoVideoPlayer: View {
    let url: URL
    var title: String? = nil
    var autoplay = true

    @State private var player: AVPlayer?
    @State private var status: PlaybackStatus = .loading
    @State private var retryCount = 0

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
        }
    }

    @MainActor
    private func loadAndMonitor() async {
        player?.pause()
        status = .loading
        let item = AVPlayerItem(url: url)
        let currentPlayer = AVPlayer(playerItem: item)
        player = currentPlayer
        if autoplay { currentPlayer.play() }

        while !Task.isCancelled {
            if item.status == .failed || currentPlayer.status == .failed {
                status = .failed
                currentPlayer.pause()
                break
            }

            if item.status == .readyToPlay {
                status = currentPlayer.timeControlStatus == .waitingToPlayAtSpecifiedRate
                    ? .loading : .ready
            } else {
                status = .loading
            }

            do {
                try await Task.sleep(nanoseconds: 250_000_000)
            } catch {
                break
            }
        }

        // A task replaced for another URL must never stop the newer player.
        currentPlayer.pause()
    }
}
