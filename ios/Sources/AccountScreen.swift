import SwiftUI

struct SettingsScreen: View {
    @AppStorage("fullscreenPlayback") private var fullscreenPlayback = true

    var body: some View {
        Form {
            Toggle("Abrir episódios em tela cheia", isOn: $fullscreenPlayback)
        }.navigationTitle("Ajustes")
    }
}

struct AccountScreen: View {
    var body: some View {
        List {
            Section {
                signInMethod("Conta Tomato", symbol: "person.crop.circle")
                signInMethod("Google", symbol: "globe")
            } header: {
                Text("Opções de login")
            } footer: {
                Text("O login ainda não está disponível nesta prévia para iPhone.")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Conta")
    }

    private func signInMethod(_ title: String, symbol: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                Text("Indisponível")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

struct AccountScreen_Previews: PreviewProvider {
    static var previews: some View {
        NavigationStack {
            AccountScreen()
        }
    }
}
