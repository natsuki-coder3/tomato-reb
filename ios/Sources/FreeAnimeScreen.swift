import SwiftUI

struct FreeAnimeScreen: View {
    private let episodes = [
        Episode(number: 1, videoID: "4peE47ST-mw"),
        Episode(number: 2, videoID: "R--INUiUisY")
    ]

    var body: some View {
        List {
            Section {
                ForEach(episodes) { episode in
                    if let url = episode.playbackURL {
                        Link(destination: url) {
                            Label("Episódio \(episode.number)", systemImage: "play.circle")
                        }
                        .accessibilityHint("Abre o YouTube")
                    }
                }
            } header: {
                Text("Pokémon: Horizontes · Temporada 1")
            } footer: {
                Text("Episódios completos publicados pelo canal oficial da Pokémon em português. A reprodução abre no YouTube.")
            }
        }
        .navigationTitle("Assistir grátis")
    }

    private struct Episode: Identifiable {
        let number: Int
        let videoID: String

        var id: String { videoID }

        var playbackURL: URL? {
            var components = URLComponents()
            components.scheme = "https"
            components.host = "www.youtube.com"
            components.path = "/watch"
            components.queryItems = [URLQueryItem(name: "v", value: videoID)]
            return components.url
        }
    }
}
