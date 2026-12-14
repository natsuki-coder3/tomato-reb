import Foundation
import SwiftUI
#if DEBUG || PLAYER_TEST
import UniformTypeIdentifiers
#endif

@main
struct TomatoPersonalApp: App {
    @UIApplicationDelegateAdaptor(YumeApplicationDelegate.self) private var applicationDelegate
    var body: some Scene {
        WindowGroup {
#if PLAYER_TEST
            TabView {
                AnimeFireCatalog().tabItem { Label("Catálogo", systemImage: "film.stack") }
                PlayerTestScreen().tabItem { Label("Testes", systemImage: "play.rectangle") }
            }.tint(Color(red: 160 / 255, green: 45 / 255, blue: 245 / 255))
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
    private enum LiveChannel: String, CaseIterable {
        case naruto = "Naruto Brasil"
        case onePiece = "One Piece BR"
        case anime = "Pluto TV Anime"
        case action = "Pluto TV Anime Ação"

        var url: URL {
            let id: String
            switch self {
            case .naruto: id = "5f6df5a173d7340007c559f7"
            case .onePiece: id = "624b1c8d4321e200073ee421"
            case .anime: id = "5f12136385bccc00070142ed"
            case .action: id = "604b79c558393100078faeef"
            }
            return URL(string: "https://jmp2.uk/plu-\(id).m3u8")!
        }
    }

    @State private var showingImporter = false
    @State private var media: TestMedia?
    @State private var importFailed = false
    @State private var episodeRequest: UUID?
    @State private var episodeError: String?

    private static let sampleURL = URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8")!

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Button("Attack on Titan · T1 E1 · Dublado") {
                    importFailed = false
                    episodeError = nil
                    media = nil
                    episodeRequest = UUID()
                }
                .buttonStyle(.borderedProminent)
                if episodeRequest != nil { ProgressView("Buscando episódio…") }
                if let episodeError { Text(episodeError) }
                Text("Anime ao vivo").font(.headline)
                Text("Pluto TV Brasil via IPTV-org • A programação já está em andamento.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Menu(media?.liveTitle ?? "Escolher canal") {
                    ForEach(LiveChannel.allCases, id: \.self) { channel in
                        Button(channel.rawValue) {
                            episodeRequest = nil
                            episodeError = nil
                            media = TestMedia(url: channel.url, liveTitle: channel.rawValue)
                            importFailed = false
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                Divider()
                Button("Abrir vídeo dos Arquivos") {
                    episodeRequest = nil
                    episodeError = nil
                    showingImporter = true
                }
                    .buttonStyle(.borderedProminent)
                Button("Testar stream da Apple") {
                    episodeRequest = nil
                    episodeError = nil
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
        .task(id: episodeRequest) {
            guard let request = episodeRequest else { return }
            do {
                let endpoint = URL(string: "https://api.animefire.one/episode/3R-N-u7fqxN")!
                let (data, response) = try await URLSession.shared.data(from: endpoint)
                guard episodeRequest == request, !Task.isCancelled else { return }
                defer { episodeRequest = nil }
                guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                    episodeError = "A fonte não entregou os dados do episódio."
                    return
                }
                let episode = try JSONDecoder().decode(EpisodeResponse.self, from: data)
                guard let url = episode.data.streams.first(where: {
                    $0.audio == "dublado" && !$0.is_offline && $0.url?.scheme == "https"
                })?.url else {
                    episodeError = "A faixa dublada está indisponível."
                    return
                }
                media = TestMedia(url: url, liveTitle: "Attack on Titan · T1 E1 · Dublado")
            } catch {
                guard !Task.isCancelled, episodeRequest == request || episodeRequest == nil else { return }
                episodeError = "Falha ao buscar o episódio: \(error.localizedDescription)"
                episodeRequest = nil
            }
        }
    }

    private struct EpisodeResponse: Decodable {
        struct Episode: Decodable {
            struct Stream: Decodable {
                let audio: String
                let is_offline: Bool
                let url: URL?
            }
            let streams: [Stream]
        }
        let data: Episode
    }
}

private final class TestMedia {
    let url: URL
    let liveTitle: String?
    private let hasScopedAccess: Bool

    init?(url: URL, liveTitle: String? = nil) {
        let hasScopedAccess = url.isFileURL && url.startAccessingSecurityScopedResource()
        guard !url.isFileURL || hasScopedAccess || FileManager.default.isReadableFile(atPath: url.path) else {
            return nil
        }
        self.url = url
        self.liveTitle = liveTitle
        self.hasScopedAccess = hasScopedAccess
    }

    var title: String {
        liveTitle ?? (url.isFileURL ? url.deletingPathExtension().lastPathComponent : "Bip Bop")
    }

    deinit {
        if hasScopedAccess {
            url.stopAccessingSecurityScopedResource()
        }
    }
}
#endif
