import SwiftUI

/// The app's start. Rename nothing here except the title, the level count and the board.
@main
struct GameApp: App {
    @StateObject private var services = GameServices(
        mode: ProcessInfo.processInfo.arguments.contains("-preview") ? .preview : .live,
        gameSounds: []
    )

    var body: some Scene {
        WindowGroup {
            AppShell(services: services, title: "GAME_TITLE", levelCount: 300) { session, isPaused in
                ExampleBoard(session: session, isPaused: isPaused)
            }
            .preferredColorScheme(.dark)
            .statusBarHidden()
        }
    }
}
