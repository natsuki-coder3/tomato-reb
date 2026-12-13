import SwiftUI

private enum AppTab: Hashable {
    case home
    case search
    case watching
    case favorites
    case account
}

struct AppShell: View {
    @State private var selectedTab: AppTab = .home

    var body: some View {
        TabView(selection: $selectedTab) {
            AnimeFireCatalog()
            .tabItem { Label("Início", systemImage: "house") }
            .tag(AppTab.home)

            AnimeFireCatalog(title: "Busca")
            .tabItem { Label("Busca", systemImage: "magnifyingglass") }
            .tag(AppTab.search)

            NavigationStack {
                AnimeFireWatching()
            }
            .tabItem { Label("Assistindo", systemImage: "play.rectangle") }
            .tag(AppTab.watching)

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
        .tint(Color(red: 229 / 255, green: 57 / 255, blue: 53 / 255))
        .preferredColorScheme(.dark)
    }
}

struct AppShell_Previews: PreviewProvider {
    static var previews: some View {
        AppShell()
    }
}
