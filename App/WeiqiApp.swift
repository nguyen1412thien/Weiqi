import SwiftUI

@main
struct WeiqiApp: App {
    var body: some Scene {
        Window("New Match", id: "new-match") {
            NewMatchSheet()
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        .commands {
            WeiqiCommands()
        }

        WindowGroup(id: "match", for: MatchConfiguration.self) { $config in
            if let config {
                MatchWindowView(configuration: config)
                    .id(config.id)
            } else {
                MatchWindowView(configuration: MatchConfiguration())
            }
        }
        .defaultSize(width: 1080, height: 740)
        .windowToolbarStyle(.unified)

        Window("OGS Lobby", id: "ogs-lobby") {
            OGSConnectSheet(client: OGSClient.shared, configuration: OGSClient.shared.pendingConfiguration)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)

        Window("Sign in to online-go.com", id: "ogs-login") {
            OGSWebLoginView(client: OGSClient.shared)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)

        WindowGroup(id: "ogs-private-chat", for: OGSUser.self) { $player in
            if let player {
                OGSPrivateChatView(client: OGSClient.shared, player: player)
                    .navigationTitle(player.username)
            }
        }
        .defaultSize(width: 490, height: 560)

        WindowGroup(id: "ogs-profile", for: OGSUser.self) { $player in
            if let player {
                OGSPlayerProfileView(client: OGSClient.shared, player: player) { _ in }
                    .navigationTitle(player.username)
            }
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)

        Settings {
            SettingsView()
        }

        Window("Learn Go", id: "learn") {
            LearnWindowView()
        }
        .defaultSize(width: 1120, height: 740)
        .windowToolbarStyle(.unified)
    }
}
