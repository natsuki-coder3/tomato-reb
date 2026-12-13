import SwiftUI

private enum AppTab: Hashable {
    case home
    case catalog
    case search
    case favorites
    case account
}

struct AppShell: View {
    @State private var selectedTab: AppTab = .home

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HomeScreen()
            }
            .tabItem { Label("Início", systemImage: "house") }
            .tag(AppTab.home)

            AnimeFireCatalog()
                .tabItem { Label("AnimeFire", systemImage: "film.stack") }
                .tag(AppTab.catalog)

            NavigationStack {
                SearchScreen()
            }
            .tabItem { Label("Busca", systemImage: "magnifyingglass") }
            .tag(AppTab.search)

            NavigationStack {
                AnimeFireFavorites()
            }
            .tabItem { Label("Favoritos", systemImage: "heart") }
            .tag(AppTab.favorites)

            NavigationStack {
                SettingsScreen()
            }
            .tabItem { Label("Ajustes", systemImage: "gearshape") }
            .tag(AppTab.account)
        }
        .tint(.red)
    }
}

struct AppShell_Previews: PreviewProvider {
    static var previews: some View {
        AppShell()
    }
}
