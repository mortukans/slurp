import SwiftUI

/// Replaces Template/App/GameApp.swift and ExampleBoard.swift. make-app.sh puts it in place.
@main
struct SlurpApp: App {
    @StateObject private var services = GameServices(
        mode: ProcessInfo.processInfo.arguments.contains("-preview") ? .preview : .live,
        gameSounds: SoundName.slurp
    )

    var body: some Scene {
        WindowGroup {
            AppShell(services: services, title: "Slurp!", levelCount: 300) { session, isPaused in
                SlurpBoardView(session: session, isPaused: isPaused)
            }
            .preferredColorScheme(.dark)
            .statusBarHidden()
        }
    }
}

extension SoundName {
    /// The game's own events. The common ones (button, coin, win ...) are loaded by the kit.
    /// PORT: variants. sounds.json lists slurp_short_1 to _4 and so on; pick one at random, never the same twice in a row.
    static let slurp: [SoundName] = [
        "slurp_short", "slurp_long", "bonk", "ice_crack", "topping_pop", "broth_drop", "cloche_lift", "burn"
    ].map { SoundName($0) }
}
