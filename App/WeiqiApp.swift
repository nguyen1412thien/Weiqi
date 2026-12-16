import SwiftUI

@main
struct WeiqiApp: App {
    var body: some Scene {
        WindowGroup(id: "match", for: MatchConfiguration.self) { $config in
            MatchWindowView(configuration: config ?? MatchConfiguration())
        }
        .defaultSize(width: 1080, height: 740)
        .windowToolbarStyle(.unified)
        .commands {
            WeiqiCommands()
        }

        Window("New Match", id: "new-match") {
            NewMatchSheet()
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}
