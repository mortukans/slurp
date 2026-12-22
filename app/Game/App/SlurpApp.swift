import SwiftUI

/// Replaces Template/App/GameApp.swift and ExampleBoard.swift.
/// `-preview`: mock ads, no consent, a throw-away save. `-preview -screen <name>`: one screen for CI (see ShellLaunch).
@main
struct SlurpApp: App {
    private static let isPreview = ProcessInfo.processInfo.arguments.contains("-preview")

    @StateObject private var services = GameServices(
        mode: SlurpApp.isPreview ? .preview : .live,
        gameSounds: SoundName.slurp
    )

    var body: some Scene {
        WindowGroup {
            ShellRoot(
                services: services,
                isPreview: SlurpApp.isPreview,
                // Only with -preview: the screenshot seed writes into the save, which is a throw-away one only then.
                launch: ShellLaunch(screen: SlurpApp.isPreview ? ShellLaunch.value("-screen") : nil)
            )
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
