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
    /// DEBUG review helper: the journey level whose rule card is marked as seen before the board opens, so
    /// `-screen play -level 152` shows the bare board (the card itself: `-screen rule -level 152`).
    var debugRuleSeenLevel: Int?

    /// The value after a launch argument, for example "map" in `-preview -screen map`.
    static func value(_ name: String, in arguments: [String] = ProcessInfo.processInfo.arguments) -> String? {
        guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
        return arguments[index + 1]
    }

    // swiftlint:disable:next cyclomatic_complexity
    init(screen: String?) {
        #if DEBUG
        // Review helper (R01, DEBUG only, with -preview): `-level N` opens journey level N (alone: the normal start
        // of that level, rule card included; with -screen play/board/hard/pause/win/fail/rule/refill: that screen on
        // level N). `-noseed` keeps the fresh save instead of the level-87 screenshot player.
        let debugLevel = ShellLaunch.debugLevel
        let noSeed = ShellLaunch.hasDebugFlag("-noseed")
        if screen == nil, let level = debugLevel {
            seedsProgress = !noSeed
            route = .play(ShellPlayRequest(mode: .journey(level: level)))
            return
        }
        func lv(_ normal: Int) -> Int { debugLevel ?? normal }
        #else
        func lv(_ normal: Int) -> Int { normal }
        #endif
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
            route = play(.journey(level: lv(26)))
        case "hard":
            route = play(.journey(level: lv(140)))
        case "hard30":
            route = play(.journey(level: 30))
        case "pause":
            route = play(.journey(level: lv(26)), .pause)
        case "win":
            route = play(.journey(level: lv(36)), .win)
        case "fail":
            route = play(.journey(level: lv(36)), .fail)
        case "rule":
            route = play(.journey(level: lv(12)), .rule)
        case "refill":
            route = play(.journey(level: lv(26)), .refill)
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
        #if DEBUG
        case "board":
            route = play(.journey(level: lv(26)))
        case "dailyplay":
            route = play(.daily)
        case "midnightplay":
            route = play(.midnight)
        #endif
        default:
            seedsProgress = false
        }
        #if DEBUG
        if noSeed { seedsProgress = false }
        if let level = debugLevel, ["play", "board", "hard", "pause", "refill"].contains(screen) {
            debugRuleSeenLevel = level
        }
        #endif
    }

    /// Builds the progress once (ShellRoot's StateObject autoclosure): the screenshot seed and, DEBUG only, the
    /// rule card of `debugRuleSeenLevel` marked as seen.
    @MainActor
    static func makeProgress(services: GameServices, launch: ShellLaunch) -> ShellProgress {
        let progress = ShellProgress.make(services: services, seeded: launch.seedsProgress)
        #if DEBUG
        // Review helper (C01 retest, DEBUG only): `-liveseed N` on the LIVE save (no -preview) marks levels 1...N as
        // finished once, so kill tests can run on a level that costs hearts (1-5 are safe) and with Midnight Menu
        // open (after level 10). Does nothing when the save is already past N.
        if !hasDebugFlag("-preview"), let text = value("-liveseed"), let level = Int(text), (1...299).contains(level) {
            progress.seedLiveForReview(level: level)
        }
        if let level = launch.debugRuleSeenLevel, let rule = progress.level(level)?.intro {
            progress.model.markRuleCardSeen(rule)
        }
        #endif
        return progress
    }

    #if DEBUG
    /// `-level N` (1...300), read only together with `-preview` (the throw-away save).
    static var debugLevel: Int? {
        guard hasDebugFlag("-preview"), let text = value("-level"), let level = Int(text), (1...300).contains(level) else { return nil }
        return level
    }

    static func hasDebugFlag(_ name: String) -> Bool {
        ProcessInfo.processInfo.arguments.contains(name)
    }
    #endif
}
