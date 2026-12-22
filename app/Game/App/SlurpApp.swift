import SwiftUI

/// Replaces Template/App/GameApp.swift and ExampleBoard.swift. make-app.sh puts it in place.
@main
struct SlurpApp: App {
    @StateObject private var services = GameServices(
        mode: ProcessInfo.processInfo.arguments.contains("-preview") ? .preview : .live,
        gameSounds: SoundName.slurp
    )

    /// The value after a launch argument, for example "map" in `-preview -screen map`.
    private static func launchValue(_ name: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    var body: some Scene {
        WindowGroup {
            // `-screen map` (and play, win, fail, shop, settings) opens one screen directly, for CI screenshots.
            AppShell(
                services: services, title: "Slurp!", levelCount: 300,
                startScreen: SlurpApp.launchValue("-screen")
            ) { session, isPaused in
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
