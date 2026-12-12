import SwiftUI

struct HomeScreen: View {
    private enum CategoryState {
        case loading
        case loaded([TomatoCategory])
        case failed
    }

    @State private var categoryState: CategoryState = .loading
    @State private var activeRequest = UUID()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Categorias")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("Explore as categorias disponíveis. A lista de animes ainda está em desenvolvimento.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                switch categoryState {
                case .loading:
                    ProgressView("Carregando categorias…")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                case .loaded(let categories):
                    if categories.isEmpty {
                        Text("Nenhuma categoria disponível no momento.")
                            .foregroundStyle(.secondary)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                            ForEach(categories) { category in
                                CategoryCard(category: category)
                            }
                        }
                    }
                case .failed:
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Não foi possível carregar as categorias.")
                        Button("Tentar novamente") { Task { await loadCategories() } }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Início")
        .task { await loadCategories() }
        .refreshable { await loadCategories() }
    }

    @MainActor
    private func loadCategories() async {
        let requestID = UUID()
        activeRequest = requestID
        categoryState = .loading
        do {
            guard let url = URL(string: "https://prod-api.tomatoanimes.com") else {
                categoryState = .failed
                return
            }
            let response = try await TomatoAPI(baseURL: url).categoryList()
            guard !Task.isCancelled, activeRequest == requestID else { return }
            guard response.status != false else {
                categoryState = .failed
                return
            }
            categoryState = .loaded(response.categories)
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled, activeRequest == requestID else { return }
            categoryState = .failed
        }
    }
}

private struct CategoryCard: View {
    let category: TomatoCategory

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Rectangle().fill(Color.gray.opacity(0.25))
            AsyncImage(url: category.imageURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.gray.opacity(0.15)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .center, endPoint: .bottom)
            Text(category.name)
                .font(.headline)
                .foregroundStyle(.white)
                .padding(12)
        }
        .frame(height: 145)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(category.name)
    }
}

struct SearchScreen: View {
    var body: some View {
        UnavailableContent(
            title: "Busca indisponível",
            message: "A busca ainda não está disponível nesta versão.",
            symbol: "magnifyingglass"
        )
        .navigationTitle("Busca")
    }
}

struct FavoritesScreen: View {
    var body: some View {
        UnavailableContent(
            title: "Favoritos indisponíveis",
            message: "Os favoritos ainda não estão disponíveis nesta versão.",
            symbol: "heart"
        )
        .navigationTitle("Favoritos")
    }
}

private struct UnavailableContent: View {
    let title: String
    let message: String
    let symbol: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 36))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
