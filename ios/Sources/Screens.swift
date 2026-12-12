import SwiftUI

struct HomeScreen: View {
    var body: some View {
        UnavailableContent(
            title: "Início indisponível",
            message: "O catálogo ainda não está disponível nesta versão.",
            symbol: "play.rectangle"
        )
        .navigationTitle("Início")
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
