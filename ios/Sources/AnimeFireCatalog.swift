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
        guard let poster_src, poster_src.scheme?.lowercased() == "https", poster_src.host != nil else { return nil }
        return poster_src
    }
}

private struct FirePage: Decodable {
    struct Meta: Decodable { let current_page, last_page, total: Int }
    let data: [FireTitle]
    let meta: Meta
}

private struct FireGenreCatalog: Decodable {
    struct Meta: Decodable { let genres: [String]? }
    let meta: Meta
}

private struct FireData<Value: Decodable>: Decodable { let data: Value }

private struct FireStream: Decodable {
    let audio: String
    let url: URL?
    let is_offline: Bool
}

private struct FirePlayback: Decodable { let streams: [FireStream] }

private enum FireAPI {
    static func get<Value: Decodable>(_ path: String, items: [URLQueryItem] = [], cachePolicy: URLRequest.CachePolicy = .useProtocolCachePolicy) async throws -> Value {
        guard let url = FireRequestURL.make(path: path, items: items) else { throw URLError(.badURL) }
        let request = URLRequest(url: url, cachePolicy: cachePolicy, timeoutInterval: 30)
        let (bytes, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard http.url?.scheme?.lowercased() == "https", http.url?.host?.lowercased() == "api.animefire.one" else {
            throw URLError(.badServerResponse)
        }
        guard http.statusCode == 200 else {
            throw NSError(domain: "AnimeFire", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: "O AnimeFire respondeu com HTTP \(http.statusCode)."
            ])
        }
        return try JSONDecoder().decode(Value.self, from: bytes)
    }
}

private struct FireHomeEpisodeParent: Decodable {
    let anime: FireHomeAnimeReference
    let streams: [FireStream]
}

struct FireHome: View {
    @AppStorage("watchingAnime") private var historyChange = Data()
    @State private var home: FireHomeData?
    @State private var failed = false
    @State private var loading = true
    @State private var attempt = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    let _ = historyChange
                    switch Result(catching: { try WatchingStore().records() }) {
                    case .success(let records):
                        if !records.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Continuar assistindo").font(.title2.bold())
                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: 12) {
                                        ForEach(Array(records.prefix(10))) { record in
                                            NavigationLink { WatchingDestination(record: record) } label: {
                                                WatchingCard(record: record)
                                            }.buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                    case .failure:
                        Text("Não foi possível ler o histórico de reprodução.").foregroundStyle(.secondary)
                    }
                    if let home {
                        if failed || home.hasIncompleteContent {
                            Text(failed ? "Não foi possível atualizar o início." : "Alguns itens não puderam ser carregados.")
                                .foregroundStyle(.secondary)
                            Button("Tentar novamente") { attempt += 1 }
                                .disabled(loading)
                        }
                        homeSection(home, key: "new-episodes", title: "Lançamentos recentes", episodes: true)
                        homeSection(home, key: "most-liked", title: "Populares", episodes: false)
                        homeSection(home, key: "top-10", title: "Top 10", episodes: false)
                        homeSection(home, key: "new-animes", title: "Novidades", episodes: false)
                        if !home.hasIncompleteContent && home.carousels.allSatisfy({ !["new-episodes", "most-liked", "top-10", "new-animes"].contains($0.key) || $0.items.isEmpty }) {
                            Text("Nenhuma seção disponível no momento.").foregroundStyle(.secondary)
                        }
                    } else if failed {
                        Text("Não foi possível carregar o início.").foregroundStyle(.secondary)
                        Button("Tentar novamente") { failed = false; attempt += 1 }
                    } else {
                        ProgressView("Carregando animes…").frame(maxWidth: .infinity).padding(.vertical, 32)
                    }
                    NavigationLink("Ver catálogo completo") {
                        FireResults(search: FireSearchQuery(text: "", genre: nil))
                            .navigationTitle("Catálogo")
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.vertical, 16)
                .padding(.horizontal, 16)
            }
            .background(Color(red: 16 / 255, green: 16 / 255, blue: 16 / 255))
            .navigationTitle("Início")
            .task(id: attempt) {
                loading = true
                defer { if !Task.isCancelled { loading = false } }
                do {
                    let response: FireData<FireHomeData> = try await FireAPI.get("home")
                    try Task.checkCancellation()
                    home = response.data
                    failed = false
                } catch {
                    if !Task.isCancelled { failed = true }
                }
            }
        }
    }

    @ViewBuilder
    private func homeSection(_ data: FireHomeData, key: String, title: String, episodes: Bool) -> some View {
        let items = data.items(forKey: key)
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                            let anime = FireTitle(id: item.id, titles: item.titles, audio: item.audio,
                                                  poster_src: item.poster_src, poster_srcset: item.poster_srcset)
                            NavigationLink {
                                if episodes {
                                    FireLoad(path: "episode/" + item.id) { (parent: FireHomeEpisodeParent) in
                                        let parentAnime = FireTitle(id: parent.anime.id, titles: parent.anime.titles,
                                                                    audio: parent.anime.audio, poster_src: parent.anime.poster_src,
                                                                    poster_srcset: parent.anime.poster_srcset)
                                        FireLoad(path: "anime/" + parent.anime.id) { (series: FireSeries) in
                                            if let episode = series.episodes.first(where: { $0.id == item.id }) {
                                                FirePlayerView(anime: parentAnime, episode: episode,
                                                               episodes: series.episodes,
                                                               playback: FirePlayback(streams: parent.streams))
                                            } else {
                                                VStack(spacing: 12) {
                                                    Text("Este episódio não está disponível na série.")
                                                    NavigationLink("Ver série") { FireSeriesView(anime: parentAnime) }
                                                }.padding()
                                            }
                                        }
                                    }
                                } else {
                                    FireSeriesView(anime: anime)
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    AsyncImage(url: anime.thumbnailURL) { image in
                                        image.resizable().scaledToFill()
                                    } placeholder: {
                                        Color(red: 27 / 255, green: 27 / 255, blue: 27 / 255)
                                            .overlay(Image(systemName: "film").foregroundStyle(.secondary))
                                    }
                                    .frame(width: 112, height: 160)
                                    .clipped().clipShape(RoundedRectangle(cornerRadius: 8))
                                    Text(anime.name).font(.subheadline.weight(.semibold)).lineLimit(2)
                                        .foregroundStyle(.primary)
                                    if episodes, let number = item.number {
                                        Text("Episódio \(number.formatted())").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                .frame(width: 112, alignment: .topLeading)
                            }
                            .id(item.id)
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }
}

struct AnimeFireCatalog: View {
    var title = "Início"
    @State private var query = ""
    @State private var selectedGenre: String?
    @State private var genres: [String] = []
    @State private var genreError = false
    @State private var genreAttempt = 0

    var body: some View {
        NavigationStack {
            let search = FireSearchQuery(text: query.trimmingCharacters(in: .whitespacesAndNewlines), genre: selectedGenre)
            VStack(spacing: 0) {
                if title == "Busca" {
                    HStack {
                        if genres.isEmpty && !genreError {
                            ProgressView("Carregando gêneros…")
                        } else if genreError && genres.isEmpty {
                            Text("Gêneros indisponíveis.").foregroundStyle(.secondary)
                            Button("Tentar novamente") { genreError = false; genreAttempt += 1 }
                        } else if !genres.isEmpty {
                            Picker("Gênero", selection: $selectedGenre) {
                                Text("Todos os gêneros").tag(Optional<String>.none)
                                ForEach(genres, id: \.self) { genre in
                                    Text(genre).tag(Optional(genre))
                                }
                            }
                            .pickerStyle(.menu)
                            .accessibilityLabel("Filtrar por gênero")
                        }
                        Spacer()
                    }
                    .font(.subheadline)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
                FireResults(search: search)
                    .id(search)
            }
                .navigationTitle(title)
                .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Buscar anime")
                .task(id: genreAttempt) {
                    guard title == "Busca", genres.isEmpty else { return }
                    do {
                        let result: FireGenreCatalog = try await FireAPI.get("animes")
                        try Task.checkCancellation()
                        var seen = Set<String>()
                        genres = (result.meta.genres ?? []).filter {
                            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && seen.insert($0).inserted
                        }
                        genreError = genres.isEmpty
                    } catch {
                        if !Task.isCancelled { genreError = true }
                    }
                }
        }
    }
}

private struct FireResults: View {
    let search: FireSearchQuery
    @State private var page = 1
    @State private var titles: [FireTitle] = []
    @State private var meta: FirePage.Meta?
    @State private var loading = true
    @State private var error: String?
    @State private var attempt = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .firstTextBaseline) {
                    Text(search.trimmedText.isEmpty ? "Animes" : "Resultados")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    if let meta { Text("\(meta.total) títulos").font(.caption).foregroundStyle(.secondary) }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 105), spacing: 12)], alignment: .leading, spacing: 20) {
                    ForEach(titles) { anime in
                        NavigationLink {
                            FireSeriesView(anime: anime)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                AsyncImage(url: anime.thumbnailURL) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    Color(red: 27 / 255, green: 27 / 255, blue: 27 / 255)
                                        .overlay(Image(systemName: "film").foregroundStyle(.secondary))
                                }
                                .aspectRatio(0.7, contentMode: .fit)
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                Text(anime.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(2)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if let alternate = anime.titles["US"], alternate != anime.name {
                                    Text(alternate).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                                }
                                if let audio = anime.audio {
                                    Text(audio).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if loading { ProgressView("Buscando títulos…").frame(maxWidth: .infinity).padding() }
                else if let error {
                    Text(error).foregroundStyle(.secondary)
                    Button("Tentar novamente") { loading = true; attempt += 1 }
                } else if let meta, page < meta.last_page {
                    Button("Carregar mais títulos") { loading = true; page += 1 }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity)
                } else if titles.isEmpty {
                    Text("Nenhum título encontrado.").foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color(red: 16 / 255, green: 16 / 255, blue: 16 / 255))
        .task(id: [page, attempt]) {
            guard meta?.current_page != page else { return }
            let request = FireSearchRequest(search: search, page: page, attempt: attempt)
            do {
                if !search.trimmedText.isEmpty && page == 1 { try await Task.sleep(nanoseconds: 300_000_000) }
                let result: FirePage = try await FireAPI.get(search.path, items: search.items(page: request.page))
                try Task.checkCancellation()
                let current = FireSearchRequest(search: search, page: page, attempt: attempt)
                guard request == current else { return }
                guard request.accepts(current: current, responsePage: result.meta.current_page, lastPage: result.meta.last_page) else {
                    throw URLError(.cannotParseResponse)
                }
                var ids = Set(titles.map(\.id))
                titles += result.data.filter { ids.insert($0.id).inserted }
                meta = result.meta
                error = nil
            } catch {
                guard !Task.isCancelled, request == FireSearchRequest(search: search, page: page, attempt: attempt) else { return }
                self.error = error.localizedDescription
            }
            loading = false
        }
    }
}

private struct FireSeriesView: View {
    let anime: FireTitle
    @AppStorage("favoriteAnime") private var favoriteData = Data()
    @State private var favoriteWriteError = false
    private var favorites: [WatchedAnime]? {
        let _ = favoriteData
        return try? FavoriteStore().records()
    }
    var body: some View {
        FireLoad(path: "anime/" + anime.id) { (series: FireSeries) in
            let groups = Dictionary(grouping: series.episodes, by: \.season)
            List {
                if series.format == "movie" {
                    Text("Filme ou especial · \(series.episodes.count) episódio(s)").foregroundStyle(.secondary)
                }
                if groups.isEmpty { Text("Nenhum episódio disponível.") }
                ForEach(groups.keys.sorted { ($0 ?? Int.max) < ($1 ?? Int.max) }, id: \.self) { season in
                    NavigationLink(season.map { "Temporada \($0)" } ?? "Temporada não informada") {
                        List((groups[season] ?? []).sorted { $0.number < $1.number }) { episode in
                            NavigationLink {
                                FireLoad(path: "episode/" + episode.id) { (playback: FirePlayback) in
                                    FirePlayerView(anime: anime, episode: episode, episodes: series.episodes, playback: playback)
                                }
                                .navigationTitle("Assistir")
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(episode.label).font(.headline)
                                    if let title = episode.title { Text(title).font(.subheadline) }
                                }
                            }
                        }.navigationTitle(season.map { "Temporada \($0)" } ?? "Temporada não informada")
                    }
                }
                if let related = series.relations?.items, !related.isEmpty {
                    Section("Títulos relacionados") {
                        ForEach(related.filter { $0.id != anime.id }, id: \.id) { item in
                            let title = FireTitle(id: item.id, titles: item.titles, audio: item.audio,
                                                  poster_src: item.poster_src, poster_srcset: item.poster_srcset)
                            NavigationLink(title.name) { FireSeriesView(anime: title) }
                        }
                    }
                }
            }
        }.navigationTitle(anime.name).navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if favorites == nil || favoriteWriteError {
                Text("Não foi possível acessar os favoritos. Os dados existentes foram preservados.")
                    .font(.caption).foregroundStyle(.secondary).padding()
            }
        }
        .toolbar {
            Button {
                do {
                    try FavoriteStore().toggle(WatchedAnime(id: anime.id, titles: anime.titles, audio: anime.audio,
                                                            poster_src: anime.poster_src, poster_srcset: anime.poster_srcset))
                    favoriteWriteError = false
                } catch { favoriteWriteError = true }
            } label: {
                Image(systemName: favorites?.contains(where: { $0.id == anime.id }) == true ? "heart.fill" : "heart")
            }.disabled(favorites == nil)
             .accessibilityLabel(favorites?.contains(where: { $0.id == anime.id }) == true ? "Remover dos favoritos" : "Adicionar aos favoritos")
        }
    }
}

private struct FireLoad<Value: Decodable, Content: View>: View {
    private struct Request: Equatable {
        let path: String
        let attempt: Int
    }
    let path: String
    @ViewBuilder let content: (Value) -> Content
    @State private var value: Value?
    @State private var error: String?
    @State private var decodingDiagnostic: String?
    @State private var attempt = 0
    @State private var loadedPath: String?

    var body: some View {
        Group {
            if loadedPath == path, let value { content(value) }
            else if loadedPath == path, let error {
                VStack {
                    Text(error)
                    if let decodingDiagnostic {
                        // This diagnostic helps identify the failing field; it does not reproduce the reported regression.
                        Text(decodingDiagnostic).font(.caption).foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    Button("Tentar novamente") { self.error = nil; decodingDiagnostic = nil; attempt += 1 }
                }.padding()
            } else { ProgressView("Carregando…") }
        }.task(id: Request(path: path, attempt: attempt)) {
            if loadedPath != path {
                value = nil
                error = nil
                decodingDiagnostic = nil
                loadedPath = path
            }
            guard value == nil else { return }
            do {
                let result: FireData<Value> = try await FireAPI.get(path)
                try Task.checkCancellation()
                value = result.data
            } catch {
                if !Task.isCancelled {
                    if path.hasPrefix("anime/") || path.hasPrefix("episode/") {
                        decodingDiagnostic = FireDecodingDiagnostic.summary(for: error)
                    }
                    self.error = error.localizedDescription
                }
            }
        }
    }
}

private struct FireTrackedVideo: View {
    private struct Context {
        let anime: WatchedAnime
        let episode: WatchedEpisode
        let session: WatchingSession?
        let initialPosition: Double?
        let coordinatorID: UUID
    }
    let anime: FireTitle
    let episode: FireEpisode
    let url: URL
    let audio: String
    let onEnd: () -> Void
    let restoreFromPictureInPicture: () -> Void
    @Binding var pictureInPictureActive: Bool
    @State private var context: Context?
    @State private var historyError = false
    @State private var ended = false
    @State private var interrupted = false

    var body: some View {
        VStack {
            if interrupted {
                Text("Esta reprodução foi substituída por outra sessão.").foregroundStyle(.white)
            } else if let context {
                TomatoVideoPlayer(url: url, title: episode.title ?? episode.label,
                    preservesPositionOnURLChange: true, refreshURL: {
                        let fresh: FireData<FirePlayback> = try await FireAPI.get(
                            "episode/" + context.episode.id, cachePolicy: .reloadIgnoringLocalCacheData)
                        guard let renewed = fresh.data.streams.first(where: {
                            $0.audio == audio && !$0.is_offline && $0.url?.scheme == "https"
                        })?.url else { throw URLError(.resourceUnavailable) }
                        return renewed
                    }, onEnd: {
                        guard !ended else { return }
                        ended = true
                        onEnd()
                    }, initialPositionSeconds: context.initialPosition,
                    onProgress: { position, duration in
                        guard let session = context.session else { return }
                        do {
                            try WatchingStore().save(session: session, anime: context.anime, episode: context.episode,
                                                     positionSeconds: position, durationSeconds: duration)
                        } catch WatchingStoreError.staleSession {
                            // Removal or a newer session deliberately invalidates this callback.
                        } catch { historyError = true }
                    }, onStopped: {
                        WatchingPlaybackCoordinator.shared.unregister(animeID: context.anime.id, id: context.coordinatorID)
                        guard let session = context.session else { return }
                        do { try WatchingStore().endSession(session) }
                        catch { historyError = true }
                    }, registerStop: { stop in
                        guard context.session != nil else { return true }
                        return WatchingPlaybackCoordinator.shared.update(animeID: context.anime.id, id: context.coordinatorID) {
                            stop()
                            interrupted = true
                        }
                    }, restoreFromPictureInPicture: restoreFromPictureInPicture,
                    onPictureInPictureChange: { pictureInPictureActive = $0 })
            } else {
                ProgressView().onAppear { prepare() }
            }
            if historyError { Text("Não foi possível salvar o histórico de reprodução.").foregroundStyle(.white) }
        }
        .onDisappear {
            guard !pictureInPictureActive else { return }
            if let context {
                WatchingPlaybackCoordinator.shared.finish(animeID: context.anime.id, id: context.coordinatorID)
            }
            context = nil
            ended = false
            interrupted = false
        }
    }

    @MainActor
    private func prepare() {
        guard context == nil else { return }
        let watchedAnime = WatchedAnime(id: anime.id, titles: anime.titles, audio: anime.audio,
                                        poster_src: anime.poster_src, poster_srcset: anime.poster_srcset)
        let watchedEpisode = WatchedEpisode(id: episode.id, season: episode.season, number: episode.number, title: episode.title)
        let store = WatchingStore()
        let coordinator = WatchingPlaybackCoordinator.shared
        coordinator.finishPrevious(animeID: anime.id)
        let coordinatorID = UUID()
        do {
            let record = try store.records().first { $0.anime.id == anime.id && $0.episode.id == episode.id }
            let session = try store.beginSession(animeID: anime.id, episodeID: episode.id)
            context = Context(anime: watchedAnime, episode: watchedEpisode, session: session,
                              initialPosition: record?.positionSeconds, coordinatorID: coordinatorID)
            coordinator.register(animeID: anime.id, id: coordinatorID) {
                try? store.endSession(session)
                interrupted = true
            }
        } catch {
            historyError = true
            context = Context(anime: watchedAnime, episode: watchedEpisode, session: nil, initialPosition: nil,
                              coordinatorID: coordinatorID)
        }
    }
}

private struct FirePlayerView: View {
    let anime: FireTitle
    let episodes: [FireEpisode]
    @State private var episode: FireEpisode
    @State private var playback: FirePlayback
    @State private var selected = 0
    @State private var showingPlayer = false
    @State private var advancing = false
    @State private var nextError: String?
    @State private var sessionID = UUID()
    @State private var reachedEnd = false
    @State private var pictureInPictureActive = false
    @State private var showClose = true
    @State private var controlsRevision = 0
    @AppStorage("fullscreenPlayback") private var fullscreenPlayback = true

    init(anime: FireTitle, episode: FireEpisode, episodes: [FireEpisode], playback: FirePlayback) {
        self.anime = anime
        self.episodes = episodes
        _episode = State(initialValue: episode)
        _playback = State(initialValue: playback)
    }

    private var nextEpisode: FireEpisode? {
        let ordered = episodes.sorted {
            $0.season == $1.season ? $0.number < $1.number : ($0.season ?? Int.max) < ($1.season ?? Int.max)
        }
        guard let index = ordered.firstIndex(where: { $0.id == episode.id }), index + 1 < ordered.count else { return nil }
        return ordered[index + 1]
    }

    var body: some View {
        let streams = playback.streams.filter { !$0.is_offline && $0.url?.scheme == "https" }
            .sorted { $0.audio == "dublado" && $1.audio != "dublado" }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("\(episode.seasonLabel) · \(episode.label)").font(.headline)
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
                        ZStack(alignment: .topLeading) {
                            Color.black.ignoresSafeArea()
                            FireTrackedVideo(anime: anime, episode: episode, url: url, audio: audio, onEnd: {
                                if nextEpisode == nil { reachedEnd = true }
                                else { Task { await advance() } }
                            }, restoreFromPictureInPicture: { showingPlayer = true },
                               pictureInPictureActive: $pictureInPictureActive)
                            .id(episode.id)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .ignoresSafeArea()
                            VStack(alignment: .leading) {
                                if showClose {
                                    Button("Fechar") { showingPlayer = false }
                                        .buttonStyle(.bordered)
                                }
                                if advancing { ProgressView("Carregando próximo episódio…").tint(.white) }
                                if reachedEnd { Text("Você chegou ao último episódio disponível.").foregroundStyle(.white) }
                                if let nextError {
                                    Text(nextError).foregroundStyle(.white)
                                    Button("Tentar próximo episódio novamente") { Task { await advance() } }
                                }
                            }
                            .foregroundStyle(.white)
                            .padding()
                        }
                        .statusBarHidden(true)
                        .simultaneousGesture(TapGesture().onEnded {
                            showClose = true
                            controlsRevision += 1
                        })
                        .task(id: controlsRevision) {
                            try? await Task.sleep(nanoseconds: 4_000_000_000)
                            if !Task.isCancelled { showClose = false }
                        }
                        .onAppear {
                            showClose = true
                            controlsRevision += 1
                            PlaybackOrientation.setLandscape()
                        }
                        .onDisappear { PlaybackOrientation.restorePortrait() }
                    }
                } else { Text("Este episódio está sem faixas disponíveis no AnimeFire.") }
            }.padding()
        }
        .onChange(of: showingPlayer) { _ in
            sessionID = UUID()
            advancing = false
            nextError = nil
            reachedEnd = false
        }
    }

    @MainActor
    private func advance() async {
        guard !advancing, let next = nextEpisode else { return }
        advancing = true
        let requestSession = sessionID
        nextError = nil
        let available = playback.streams.filter { !$0.is_offline && $0.url?.scheme == "https" }
            .sorted { $0.audio == "dublado" && $1.audio != "dublado" }
        let preferredAudio = available.indices.contains(selected) ? available[selected].audio : nil
        defer { if sessionID == requestSession { advancing = false } }
        do {
            let result: FireData<FirePlayback> = try await FireAPI.get("episode/" + next.id, cachePolicy: .reloadIgnoringLocalCacheData)
            guard showingPlayer, sessionID == requestSession else { return }
            let nextStreams = result.data.streams.filter { !$0.is_offline && $0.url?.scheme == "https" }
                .sorted { $0.audio == "dublado" && $1.audio != "dublado" }
            guard !nextStreams.isEmpty else { throw URLError(.resourceUnavailable) }
            selected = nextStreams.firstIndex(where: { $0.audio == preferredAudio }) ?? 0
            playback = result.data
            episode = next
        } catch {
            if showingPlayer, sessionID == requestSession { nextError = "Não foi possível carregar o próximo episódio." }
        }
    }
}

private struct WatchingDestination: View {
    let record: WatchingRecord
    private func validID(_ id: String) -> Bool {
        !id.isEmpty && id != "." && id != ".." && !id.contains("/") &&
            id.rangeOfCharacter(from: .whitespacesAndNewlines) == nil
    }
    var body: some View {
        let anime = FireTitle(id: record.anime.id, titles: record.anime.titles, audio: record.anime.audio,
                              poster_src: record.anime.poster_src, poster_srcset: record.anime.poster_srcset)
        Group {
            if validID(anime.id), validID(record.episode.id) {
                FireLoad(path: "anime/" + anime.id) { (series: FireSeries) in
                    if let episode = series.episodes.first(where: { $0.id == record.episode.id }) {
                        FireLoad(path: "episode/" + episode.id) { (playback: FirePlayback) in
                            FirePlayerView(anime: anime, episode: episode, episodes: series.episodes, playback: playback)
                        }
                    } else { Text("Este episódio não está mais disponível.") }
                }
            } else {
                Text("Este item do histórico tem um identificador inválido e não pode ser aberto.")
            }
        }.navigationTitle(anime.name).navigationBarTitleDisplayMode(.inline)
    }
}

private struct WatchingCard: View {
    let record: WatchingRecord
    var body: some View {
        let anime = FireTitle(id: record.anime.id, titles: record.anime.titles, audio: record.anime.audio,
                              poster_src: record.anime.poster_src, poster_srcset: record.anime.poster_srcset)
        VStack(alignment: .leading, spacing: 6) {
            AsyncImage(url: anime.thumbnailURL) { image in image.resizable().scaledToFill() }
                placeholder: { Color.gray.overlay(Image(systemName: "film")) }
                .frame(width: 112, height: 160).clipped().clipShape(RoundedRectangle(cornerRadius: 8))
            Text(anime.name).font(.subheadline.weight(.semibold)).lineLimit(2).foregroundStyle(.primary)
            Text("Episódio \(record.episode.number.formatted())").font(.caption).foregroundStyle(.secondary)
            if let position = record.positionSeconds, let duration = record.durationSeconds {
                ProgressView(value: position, total: duration)
            }
        }.frame(width: 112, alignment: .topLeading)
    }
}

struct AnimeFireWatching: View {
    @AppStorage("watchingAnime") private var historyChange = Data()
    @State private var removalError = false

    var body: some View {
        let _ = historyChange
        List {
            switch Result(catching: { try WatchingStore().records() }) {
            case .success(let records):
                if records.isEmpty { Text("Os animes que você assistir aparecerão aqui.").foregroundStyle(.secondary) }
                ForEach(records) { record in
                    NavigationLink { WatchingDestination(record: record) } label: { WatchingCard(record: record) }
                }.onDelete { offsets in
                    do {
                        for index in offsets { try WatchingStore().remove(animeID: records[index].id) }
                    } catch { removalError = true }
                }
            case .failure:
                Text("Não foi possível ler o histórico de reprodução.").foregroundStyle(.secondary)
            }
            if removalError { Text("Não foi possível remover o histórico.").foregroundStyle(.secondary) }
        }.navigationTitle("Assistindo")
    }
}

struct AnimeFireFavorites: View {
    @AppStorage("favoriteAnime") private var favoriteData = Data()

    var body: some View {
        let _ = favoriteData
        List {
            switch Result(catching: { try FavoriteStore().records() }) {
            case .success(let favorites):
                if favorites.isEmpty { Text("Seus animes favoritos aparecerão aqui.").foregroundStyle(.secondary) }
                ForEach(Array(favorites.enumerated()), id: \.offset) { _, favorite in
                    let anime = FireTitle(id: favorite.id, titles: favorite.titles, audio: favorite.audio,
                                          poster_src: favorite.poster_src, poster_srcset: favorite.poster_srcset)
                    if FavoriteStore.canNavigate(id: anime.id) {
                        NavigationLink(anime.name) { FireSeriesView(anime: anime) }
                    } else {
                        VStack(alignment: .leading) {
                            Text(anime.name)
                            Text("Identificador inválido; não é possível abrir este favorito.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            case .failure:
                Text("Não foi possível ler os favoritos. Os dados existentes foram preservados.").foregroundStyle(.secondary)
            }
        }.navigationTitle("Favoritos")
    }
}
