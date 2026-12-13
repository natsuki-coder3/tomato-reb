import Foundation
import SwiftUI
#if DEBUG || PLAYER_TEST
import UniformTypeIdentifiers
#endif

@main
struct TomatoPersonalApp: App {
    var body: some Scene {
        WindowGroup {
#if PLAYER_TEST
            PlayerTestScreen()
#elseif DEBUG
            if ProcessInfo.processInfo.arguments.contains("--test-player") {
                PlayerTestScreen()
            } else {
                AppShell()
            }
#else
            AppShell()
#endif
        }
    }
}

#if DEBUG || PLAYER_TEST
private struct PlayerTestScreen: View {
    @State private var showingImporter = false
    @State private var media: TestMedia?
    @State private var importFailed = false

    private static let sampleURL = URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8")!

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button("Abrir vídeo dos Arquivos") { showingImporter = true }
                    .buttonStyle(.borderedProminent)
                Button("Testar stream da Apple") {
                    media = TestMedia(url: Self.sampleURL)
                    importFailed = false
                }

                if importFailed {
                    Text("Não foi possível abrir o arquivo selecionado.")
                }

                if let media {
                    TomatoVideoPlayer(url: media.url, title: media.title)
                        .id(ObjectIdentifier(media))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.movie]) { result in
            if let url = try? result.get(), let selectedMedia = TestMedia(url: url) {
                media = selectedMedia
                importFailed = false
            } else {
                importFailed = true
            }
        }
    }
}

private final class TestMedia {
    let url: URL
    private let hasScopedAccess: Bool

    init?(url: URL) {
        let hasScopedAccess = url.isFileURL && url.startAccessingSecurityScopedResource()
        guard !url.isFileURL || hasScopedAccess || FileManager.default.isReadableFile(atPath: url.path) else {
            return nil
        }
        self.url = url
        self.hasScopedAccess = hasScopedAccess
    }

    var title: String {
        url.isFileURL ? url.deletingPathExtension().lastPathComponent : "Bip Bop"
    }

    deinit {
        if hasScopedAccess {
            url.stopAccessingSecurityScopedResource()
        }
    }
}
#endif
