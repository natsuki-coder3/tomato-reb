import Foundation
import SwiftUI

private struct FireTitle: Decodable, Identifiable {
    let id: String
    let titles: [String: String]
    let audio: String?
    let poster_src: URL?
    var name: String { titles["BR"] ?? titles["JP"] ?? titles["US"] ?? titles.values.sorted().first ?? id }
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
    static func get<Value: Decodable>(_ path: String, items: [URLQueryItem] = []) async throws -> Value {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "api.animefire.one"
        parts.path = "/" + path
        if !items.isEmpty { parts.queryItems = items }
        guard let url = parts.url else { throw URLError(.badURL) }
        let (bytes, response) = try await URLSession.shared.data(from: url)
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
                        AsyncImage(url: anime.poster_src) { image in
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
                    TomatoVideoPlayer(url: url, title: episode.title ?? episode.label)
                        .id(url)
                } else { Text("Este episódio está sem faixas disponíveis no AnimeFire.") }
            }.padding()
        }
    }
}
