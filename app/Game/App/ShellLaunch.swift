import Foundation

/// The launch argument `-screen <name>` (with `-preview`) opens one screen straight away, for CI screenshots.
/// Every name in app/Scripts/screens.txt must be handled here. No name: the normal start with the splash.
struct ShellLaunch {
    var route: ShellRoute = .splash
    var sheet: ShellSheet?
    var bowlsTab: BowlsTab = .paintings
    /// A player at level 87 with 1240 coins (SCREENS.md), so the map and pages are not empty.
    var seedsProgress = false
    /// `shopoffline`: the shop as it looks when the App Store does not answer (Store.simulateOfflineForScreenshots).
    var pricesOffline = false

    /// The value after a launch argument, for example "map" in `-preview -screen map`.
    static func value(_ name: String, in arguments: [String] = ProcessInfo.processInfo.arguments) -> String? {
        guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    // swiftlint:disable:next cyclomatic_complexity
    init(screen: String?) {
        guard let screen = screen else { return }
        seedsProgress = true
        func play(_ mode: ShellPlayMode, _ preset: ShellPlayRequest.Preset = .none) -> ShellRoute {
            .play(ShellPlayRequest(mode: mode, preset: preset))
        }
        switch screen {
        case "splash":
            seedsProgress = false
            route = .splash
        case "tutorial":
            seedsProgress = false
            route = play(.tutorial(step: 1))
        case "map", "home":
            route = .map
        case "play":
            route = play(.journey(level: 26))
        case "hard":
            route = play(.journey(level: 140))
        case "hard30":
            route = play(.journey(level: 30))
        case "pause":
            route = play(.journey(level: 26), .pause)
        case "win":
            route = play(.journey(level: 36), .win)
        case "fail":
            route = play(.journey(level: 36), .fail)
        case "rule":
            route = play(.journey(level: 12), .rule)
        case "refill":
            route = play(.journey(level: 26), .refill)
        case "daily":
            route = .map
            sheet = .daily
        case "midnight":
            route = .map
            sheet = .midnight
        case "midnightover":
            route = play(.midnight, .midnightOver)
        case "gift":
            route = .map
            sheet = .gift
        case "shop":
            route = .tab(.shop)
        case "shopoffline":
            route = .tab(.shop)
            pricesOffline = true
        case "pass":
            route = .pass
        case "settings":
            route = .tab(.settings)
        case "howto":
            route = .tab(.settings)
            sheet = .howto
        case "bowls":
            route = .tab(.album)
        case "rims":
            route = .tab(.album)
            bowlsTab = .rims
        case "hats":
            route = .tab(.album)
            bowlsTab = .hats
        case "kitchen":
            route = .tab(.kitchen)
        case "skintry":
            route = .tab(.album)
            bowlsTab = .rims
            sheet = .skinTry(.rim(id: "snow", name: "Snow Dish"), missing: 1600 - 1240)
        case "ad":
            route = .map
            sheet = .ad
        default:
            seedsProgress = false
        }
    }
}
