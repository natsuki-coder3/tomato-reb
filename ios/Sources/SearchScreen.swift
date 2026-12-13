import SwiftUI

struct SearchScreen: View {
    private struct SearchRequest: Equatable {
        let query: String
        let id = UUID()
    }

    private enum SearchState {
        case idle
        case loading
        case loaded([AniListAnime])
        case failed
    }

    @State private var query = ""
    @State private var request: SearchRequest?
    @State private var state: SearchState = .idle

    var body: some View {
        let submittedRequest = request

        List {
            switch state {
            case .idle:
                Text("Busque um anime pelo título.")
                    .foregroundStyle(.secondary)
            case .loading:
                ProgressView("Buscando animes…")
            case .loaded(let results) where results.isEmpty:
                Text("Nenhum anime encontrado.")
                    .foregroundStyle(.secondary)
            case .loaded(let results):
                ForEach(results) { anime in
                    NavigationLink {
                        AnimeDetailsScreen(anime: anime)
                    } label: {
                        HStack(spacing: 12) {
                            AnimeCover(url: anime.coverURL, width: 52, height: 74)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(anime.title)
                                    .font(.headline)
                                if !anime.releaseSummary.isEmpty {
                                    Text(anime.releaseSummary)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            case .failed:
                VStack(alignment: .leading, spacing: 10) {
                    Text("Não foi possível consultar o AniList.")
                    Button("Tentar novamente") { submitSearch() }
                }
            }
        }
        .navigationTitle("Busca")
        .searchable(
            text: $query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Buscar no AniList"
        )
        .onSubmit(of: .search) { submitSearch() }
        .onChange(of: query) { _ in
            if request?.query != trimmedQuery {
                request = nil
                state = .idle
            }
        }
        .task(id: submittedRequest) {
            if let submittedRequest {
                await loadResults(for: submittedRequest)
            }
        }
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func submitSearch() {
        guard !trimmedQuery.isEmpty else { return }
        request = SearchRequest(query: trimmedQuery)
        state = .loading
    }

    @MainActor
    private func loadResults(for submittedRequest: SearchRequest) async {
        guard !Task.isCancelled, request == submittedRequest, case .loading = state else { return }
        do {
            let results = try await AniListAPI().search(submittedRequest.query)
            guard !Task.isCancelled, request == submittedRequest else { return }
            state = .loaded(results)
        } catch {
            guard !Task.isCancelled, request == submittedRequest else { return }
            state = .failed
        }
    }
}

private struct AnimeDetailsScreen: View {
    let anime: AniListAnime

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AnimeCover(url: anime.coverURL, width: 152, height: 216)

                Text(anime.title)
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)

                if !anime.releaseSummary.isEmpty {
                    Text(anime.releaseSummary)
                        .foregroundStyle(.secondary)
                }
                if !anime.genres.isEmpty {
                    Text(anime.genres.joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let synopsis = anime.synopsis, !synopsis.isEmpty {
                    Text("Sinopse")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text(synopsis)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .navigationTitle("Detalhes")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AnimeCover: View {
    let url: URL?
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                Rectangle()
                    .fill(Color.gray.opacity(0.15))
                    .overlay {
                        Image(systemName: "film")
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityHidden(true)
    }
}

private extension AniListAnime {
    var releaseSummary: String {
        var parts: [String] = []
        if let year {
            parts.append(String(year))
        }
        if let episodes {
            parts.append(episodes == 1 ? "1 episódio" : "\(episodes.formatted()) episódios")
        }
        return parts.joined(separator: " · ")
    }
}
