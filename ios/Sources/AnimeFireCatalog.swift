import Foundation
import SwiftUI

private struct FireTitle: Codable, Identifiable {
    let id: String
    let titles: [String: String]
    let audio: String?
    let poster_src: URL?
    let poster_srcset: String?
    var name: String { titles["BR"] ?? titles["JP"] ?? titles["US"] ?? titles.values.sorted().first ?? id }

    var thumbnailURL: URL? {
        for candidate in poster_srcset?.split(separator: ",") ?? [] {
            let parts = candidate.split(whereSeparator: { $0.isWhitespace })
            if parts.count == 2, parts[1] == "185w",
               let url = URL(string: String(parts[0])), url.scheme == "https" {
                return url
            }
        }
        return poster_src
    }
}

private struct FirePage: Decodable {
    struct Meta: Decodable { let current_page, last_page, total: Int }
    let data: [FireTitle]
    let meta: Meta
}

private struct FireData<Value: Decodable>: Decodable { let data: Value }

private struct FireEpisode: Decodable, Identifiable {
    let id: String
    let season: Int
    let number: Double
    let title: String?
    var label: String { "Episódio " + number.formatted() }
}

private struct FireSeries: Decodable {
    let episodes: [FireEpisode]
}

private struct FireStream: Decodable {
    let audio: String
    let url: URL?
    let is_offline: Bool
}

private struct FirePlayback: Decodable { let streams: [FireStream] }

private enum FireAPI {
    static func get<Value: Decodable>(_ path: String, items: [URLQueryItem] = [], cachePolicy: URLRequest.CachePolicy = .useProtocolCachePolicy) async throws -> Value {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "api.animefire.one"
        parts.path = "/" + path
        if !items.isEmpty { parts.queryItems = items }
        guard let url = parts.url else { throw URLError(.badURL) }
        let request = URLRequest(url: url, cachePolicy: cachePolicy, timeoutInterval: 30)
        let (bytes, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard http.statusCode == 200 else {
            throw NSError(domain: "AnimeFire", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: "O AnimeFire respondeu com HTTP \(http.statusCode)."
            ])
        }
        return try JSONDecoder().decode(Value.self, from: bytes)
    }
}

struct AnimeFireCatalog: View {
    @State private var query = ""

    var body: some View {
        NavigationStack {
            FireResults(query: query.trimmingCharacters(in: .whitespacesAndNewlines))
                .id(query.trimmingCharacters(in: .whitespacesAndNewlines))
                .navigationTitle("AnimeFire")
                .searchable(text: $query, prompt: "Buscar anime")
        }
    }
}

private struct FireResults: View {
    let query: String
    @State private var page = 1
    @State private var titles: [FireTitle] = []
    @State private var meta: FirePage.Meta?
    @State private var loading = true
    @State private var error: String?
    @State private var attempt = 0

    var body: some View {
        List {
            if let meta { Text("\(meta.total) títulos").foregroundStyle(.secondary) }
            ForEach(titles) { anime in
                NavigationLink {
                    FireSeriesView(anime: anime)
                } label: {
                    HStack {
                        AsyncImage(url: anime.thumbnailURL) { image in
                            image.resizable().scaledToFill()
                        } placeholder: { Color.secondary.opacity(0.15) }
                        .frame(width: 48, height: 68).clipped().cornerRadius(5)
                        VStack(alignment: .leading) {
                            Text(anime.name).font(.headline)
                            if let audio = anime.audio { Text(audio).font(.caption).foregroundStyle(.secondary) }
                        }
                    }
                }
            }
            if loading { ProgressView("Buscando títulos…") }
            else if let error {
                Text(error)
                Button("Tentar novamente") { loading = true; attempt += 1 }
            } else if let meta, page < meta.last_page {
                Button("Carregar mais títulos") { loading = true; page += 1 }
            } else if titles.isEmpty {
                Text("Nenhum título encontrado.")
            }
        }
        .task(id: [page, attempt]) {
            guard meta?.current_page != page else { return }
            do {
                if !query.isEmpty && page == 1 { try await Task.sleep(nanoseconds: 300_000_000) }
                let term = query.lowercased() == "tqq" ? "Quintessential" : query
                var items: [URLQueryItem] = []
                if !term.isEmpty { items.append(.init(name: "q", value: term)) }
                if page > 1 { items.append(.init(name: "page", value: String(page))) }
                let result: FirePage = try await FireAPI.get(term.isEmpty ? "animes" : "animes/pesquisar", items: items)
                try Task.checkCancellation()
                var ids = Set(titles.map(\.id))
                titles += result.data.filter { ids.insert($0.id).inserted }
                meta = result.meta
                error = nil
            } catch {
                guard !Task.isCancelled else { return }
                self.error = error.localizedDescription
            }
            loading = false
        }
    }
}

private struct FireSeriesView: View {
    let anime: FireTitle
    @AppStorage("favoriteAnime") private var favoriteData = Data()
    private var favorites: [FireTitle] { (try? JSONDecoder().decode([FireTitle].self, from: favoriteData)) ?? [] }
    var body: some View {
        FireLoad(path: "anime/" + anime.id) { (series: FireSeries) in
            let groups = Dictionary(grouping: series.episodes, by: \.season)
            List {
                if groups.isEmpty { Text("Nenhum episódio disponível.") }
                ForEach(groups.keys.sorted(), id: \.self) { season in
                    NavigationLink("Temporada \(season)") {
                        List((groups[season] ?? []).sorted { $0.number < $1.number }) { episode in
                            NavigationLink {
                                FireLoad(path: "episode/" + episode.id) { (playback: FirePlayback) in
                                    FirePlayerView(episode: episode, playback: playback)
                                }
                                .navigationTitle(episode.label)
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(episode.label).font(.headline)
                                    if let title = episode.title { Text(title).font(.subheadline) }
                                }
                            }
                        }.navigationTitle("Temporada \(season)")
                    }
                }
            }
        }.navigationTitle(anime.name).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button {
                var saved = favorites
                if saved.contains(where: { $0.id == anime.id }) { saved.removeAll { $0.id == anime.id } }
                else { saved.append(anime) }
                favoriteData = (try? JSONEncoder().encode(saved)) ?? favoriteData
            } label: {
                Image(systemName: favorites.contains(where: { $0.id == anime.id }) ? "heart.fill" : "heart")
            }.accessibilityLabel(favorites.contains(where: { $0.id == anime.id }) ? "Remover dos favoritos" : "Adicionar aos favoritos")
        }
    }
}

private struct FireLoad<Value: Decodable, Content: View>: View {
    let path: String
    @ViewBuilder let content: (Value) -> Content
    @State private var value: Value?
    @State private var error: String?
    @State private var attempt = 0

    var body: some View {
        Group {
            if let value { content(value) }
            else if let error {
                VStack {
                    Text(error)
                    Button("Tentar novamente") { self.error = nil; attempt += 1 }
                }.padding()
            } else { ProgressView("Carregando…") }
        }.task(id: attempt) {
            guard value == nil else { return }
            do {
                let result: FireData<Value> = try await FireAPI.get(path)
                try Task.checkCancellation()
                value = result.data
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }
}

private struct FirePlayerView: View {
    let episode: FireEpisode
    let playback: FirePlayback
    @State private var selected = 0
    @State private var showingPlayer = false
    @AppStorage("fullscreenPlayback") private var fullscreenPlayback = true

    var body: some View {
        let streams = playback.streams.filter { !$0.is_offline && $0.url?.scheme == "https" }
            .sorted { $0.audio == "dublado" && $1.audio != "dublado" }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if streams.indices.contains(selected), let url = streams[selected].url {
                    Picker("Áudio", selection: $selected) {
                        ForEach(streams.indices, id: \.self) { i in
                            Text(streams[i].audio.capitalized).tag(i)
                        }
                    }.pickerStyle(.segmented)
                    let audio = streams[selected].audio
                    Button("Assistir em tela cheia") { showingPlayer = true }
                    .onAppear { if fullscreenPlayback { showingPlayer = true } }
                    .fullScreenCover(isPresented: $showingPlayer) {
                        NavigationStack {
                            TomatoVideoPlayer(url: url, title: episode.title ?? episode.label,
                                      preservesPositionOnURLChange: true) {
                        let fresh: FireData<FirePlayback> = try await FireAPI.get(
                            "episode/" + episode.id, cachePolicy: .reloadIgnoringLocalCacheData
                        )
                        guard let renewed = fresh.data.streams.first(where: {
                            $0.audio == audio && !$0.is_offline && $0.url?.scheme == "https"
                        })?.url else { throw URLError(.resourceUnavailable) }
                        return renewed
                    }
                    .id(episode.id)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.black)
                            .toolbar { ToolbarItem(placement: .navigationBarLeading) { Button("Fechar") { showingPlayer = false } } }
                        }
                    }
                } else { Text("Este episódio está sem faixas disponíveis no AnimeFire.") }
            }.padding()
        }
    }
}

struct AnimeFireFavorites: View {
    @AppStorage("favoriteAnime") private var favoriteData = Data()

    var body: some View {
        let favorites = (try? JSONDecoder().decode([FireTitle].self, from: favoriteData)) ?? []
        List {
            if favorites.isEmpty { Text("Seus animes favoritos aparecerão aqui.").foregroundStyle(.secondary) }
            ForEach(favorites) { anime in
                NavigationLink(anime.name) { FireSeriesView(anime: anime) }
            }
        }.navigationTitle("Favoritos")
    }
}
