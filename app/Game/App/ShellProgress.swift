import Combine
import SwiftUI

/// ADAPTER. The shell's one door to progress, coins, gifts, helpers, skins and the kitchen.
/// It uses only what exists today (GameKitLite `SaveStore` / `Economy` / `Store` and `SlurpProgress` / `SlurpRules`).
/// When the progress agent's `app/Game/Progress` lands, swap the bodies of these methods for its calls;
/// the screens and the play flow call only this type, so nothing else has to change.
@MainActor
final class ShellProgress: ObservableObject {
    enum Helper: String, CaseIterable {
        case hint, sticks, peek

        var screenKind: ScreenHelperKind {
            switch self {
            case .hint: return .hint
            case .sticks: return .sticks
            case .peek: return .peek
            }
        }

        init(_ helper: PlayHelper) {
            switch helper {
            case .hint: self = .hint
            case .sticks: self = .sticks
            case .peek: self = .peek
            }
        }

        init(_ kind: ScreenHelperKind) {
            switch kind {
            case .hint: self = .hint
            case .sticks: self = .sticks
            case .peek: self = .peek
            }
        }
    }

    struct MidnightResult: Equatable {
        var slurped: Int
        var bowls: Int
        var best: Int
        var isNewBest: Bool
        var coins: Int
    }

    let services: GameServices
    /// The 300 journey levels, read once.
    let levels: [SlurpLevel]
    private let hardLevels: Set<Int>
    private let paintingOfLevel: [Int: Int]
    private var watchers: Set<AnyCancellable> = []

    init(services: GameServices) {
        self.services = services
        let loaded = (try? LevelStore<SlurpLevel>())?.levels ?? []
        levels = loaded
        var hard = Set<Int>()
        var paintings: [Int: Int] = [:]
        for (index, level) in loaded.enumerated() {
            if level.hard { hard.insert(index + 1) }
            paintings[index + 1] = level.picture
        }
        hardLevels = hard
        paintingOfLevel = paintings

        services.save.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &watchers)
        services.store.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &watchers)
        giveStartHelpersOnce()
    }

    static func make(services: GameServices, seeded: Bool) -> ShellProgress {
        let progress = ShellProgress(services: services)
        if seeded { progress.seedForScreenshots() }
        return progress
    }

    // MARK: Reading

    private var save: SaveData { services.save.data }
    private var economy: Economy { services.economy }
    private var store: Store { services.store }

    var progress: SlurpProgress {
        services.save.value(SlurpProgress.self, key: SlurpProgress.key) ?? SlurpProgress()
    }

    private func changeProgress(_ change: (inout SlurpProgress) -> Void) {
        var copy = progress
        change(&copy)
        services.save.setValue(copy, key: SlurpProgress.key)
    }

    var coins: Int { economy.coins }
    var tutorialDone: Bool { save.tutorialDone }
    var highestFinished: Int { save.highestLevelFinished }
    /// The next journey level, 1 to 301 (301 = finished).
    var currentLevel: Int { min(SlurpPlace.levelCount + 1, save.highestLevelFinished + 1) }
    /// The level the Play button opens (300 when everything is finished).
    var playLevel: Int { min(SlurpPlace.levelCount, currentLevel) }
    var world: Int { SlurpPlace(level: playLevel).rawValue }
    var totalStars: Int { save.stars.values.reduce(0, +) }
    var isAdFree: Bool { store.isAdFree }
    var hat: String { progress.hat }
    var hatOrNil: String? { progress.hat == "none" ? nil : progress.hat }

    func level(_ number: Int) -> SlurpLevel? {
        guard levels.indices.contains(number - 1) else { return nil }
        return levels[number - 1]
    }

    func isHard(_ number: Int) -> Bool { hardLevels.contains(number) }
    func painting(_ number: Int) -> Int { paintingOfLevel[number] ?? SlurpPaintings.defaultIndex(forLevel: number) }

    var mapState: MapState {
        MapState(
            currentLevel: currentLevel,
            coins: coins,
            totalStars: totalStars,
            levelStars: save.stars,
            hardLevels: hardLevels.isEmpty ? nil : hardLevels,
            paintings: paintingOfLevel,
            giftWaiting: economy.isDailyGiftReady(),
            dailyWaiting: !economy.isDailyDone(),
            showsNoAds: !store.isAdFree,
            hat: hatOrNil
        )
    }

    // MARK: Tutorial

    func finishTutorialStep(_ step: Int) {
        services.save.update { data in
            data.stars[step] = max(3, data.stars[step] ?? 0)
            data.highestLevelFinished = max(step, data.highestLevelFinished)
            if step >= 3 { data.tutorialDone = true }
        }
        if step >= 3 {
            economy.addCoins(SlurpRules.tutorialCoins, source: "tutorial")
            services.analytics.log(.custom(name: "tutorial_done", params: [:]))
        }
    }

    func skipTutorial() {
        services.save.update { $0.tutorialDone = true }
        services.analytics.log(.custom(name: "tutorial_skipped", params: [:]))
    }

    // MARK: Wins and runs

    /// Saves a journey win and pays it (SlurpRules.coinsForWin). Returns the coins and whether it was the first win.
    func recordJourneyWin(level: Int, stars: Int) -> (coins: Int, isFirst: Bool) {
        let isFirst = level > save.highestLevelFinished
        let coins = SlurpRules.coinsForWin(stars: stars, isFirstWin: isFirst, isHard: isHard(level), isDaily: false)
        services.save.update { data in
            data.stars[level] = max(stars, data.stars[level] ?? 0)
            data.highestLevelFinished = max(level, data.highestLevelFinished)
        }
        economy.addCoins(coins, source: "level_win")
        return (coins, isFirst)
    }

    /// Saves the Daily Bowl and its streak, pays the win and every 7th day in a row.
    func recordDailyWin(stars: Int) -> Int {
        let wasDone = economy.isDailyDone()
        let streak = economy.recordDailyWin()
        changeProgress { $0.bestStreak = max($0.bestStreak, streak) }
        if !wasDone, streak > 0, streak % SlurpRules.streakEvery == 0 {
            economy.addCoins(SlurpRules.streakCoins, source: "daily_streak")
            economy.addBooster("sticks")
        }
        let coins = SlurpRules.coinsForWin(stars: stars, isFirstWin: !wasDone, isHard: false, isDaily: true)
        economy.addCoins(coins, source: "daily_win")
        services.notifications.reschedule()
        return coins
    }

    func midnightBowlEmptied() {
        economy.addCoins(SlurpRules.midnightBowlCoins, source: "midnight_bowl")
    }

    var midnightBest: Int { save.bestScores["endless"] ?? 0 }

    func finishMidnightRun(slurped: Int, bowls: Int) -> MidnightResult {
        let isBest = economy.recordEndlessRun(mode: "endless", score: slurped)
        let coins = SlurpRules.coinsForMidnight(bowls: bowls, noodles: slurped)
        economy.addCoins(coins, source: "midnight_end")
        return MidnightResult(slurped: slurped, bowls: bowls, best: midnightBest, isNewBest: isBest && slurped > 0, coins: coins)
    }

    // MARK: Daily Bowl

    var dailyWeek: [DailyBowlDay] {
        let done = Set(save.dailyDoneKeys)
        return DailyBowlDay.week(of: Date()) { done.contains(DayClock.key(for: $0)) }
    }

    var isDailyDone: Bool { economy.isDailyDone() }
    var streak: Int { economy.currentStreak() }
    var bestStreak: Int { max(progress.bestStreak, economy.currentStreak()) }

    var minutesToNextDaily: Int {
        let now = Date()
        let calendar = DayClock.calendar
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        return max(1, Int(tomorrow.timeIntervalSince(now) / 60))
    }

    // MARK: Daily gift (SlurpRules.gifts: days 2, 4 and 6 are helpers)

    var giftDayIndex: Int { save.giftIndex % SlurpRules.gifts.count }
    var canTakeGift: Bool { economy.isDailyGiftReady() }

    /// Pays today's gift `times` times (2 after the ad). Returns the toast text, or nil if it was taken already.
    func takeGift(times: Int) -> String? {
        guard economy.isDailyGiftReady() else { return nil }
        let gift = SlurpRules.gifts[giftDayIndex]
        let today = DayClock.key(for: Date())
        services.save.update { data in
            data.lastGiftKey = today
            data.giftIndex += 1
        }
        switch gift {
        case .coins(let amount):
            economy.addCoins(amount * times, source: "daily_gift")
            return L("toast.coins", ["n": amount * times])
        case .helper(let id):
            economy.addBooster(id, count: times)
            return "\(L("play.\(id)")) x\(times)"
        }
    }

    /// The pass holder's 50 coins a day. Returns the amount paid now (0 when not due).
    func claimPassGift() -> Int {
        economy.claimPassGift(isPass: store.isPass)
    }

    // MARK: Helpers

    private func giveStartHelpersOnce() {
        guard !progress.startHelpersGiven else { return }
        for (id, count) in SlurpRules.startHelpers {
            economy.addBooster(id, count: count)
        }
        changeProgress { $0.startHelpersGiven = true }
    }

    /// Inventory plus the pass's free hints for today.
    func count(_ helper: Helper) -> Int {
        let owned = economy.count(of: helper.rawValue)
        return helper == .hint ? owned + economy.freeHintsLeft(isPass: store.isPass) : owned
    }

    func owned(_ helper: Helper) -> Int { economy.count(of: helper.rawValue) }

    /// GAME-DESIGN 7: Hint 60 (remote config), Chopsticks 120, Peek 90.
    func price(_ helper: Helper) -> Int {
        switch helper {
        case .hint: return services.config.values.economy.hintCost
        case .sticks: return SlurpRules.chopsticksCost
        case .peek: return SlurpRules.peekCost
        }
    }

    var helperState: PlayHelperState {
        PlayHelperState(hint: count(.hint), sticks: count(.sticks), peek: count(.peek))
    }

    /// Buys one helper for coins. False when the coins are short.
    func buyHelper(_ helper: Helper) -> Bool {
        guard economy.spendCoins(price(helper), item: helper.rawValue) else { return false }
        economy.addBooster(helper.rawValue)
        return true
    }

    func grantHelper(_ helper: Helper) {
        economy.addBooster(helper.rawValue)
    }

    /// Uses one hint (pass free hints first). Call only after the board showed it.
    func useHint(level: Int) {
        _ = economy.useHint(level: level, isPass: store.isPass)
    }

    func useHelper(_ helper: Helper, level: Int) {
        if helper == .hint {
            useHint(level: level)
        } else {
            economy.useBooster(helper.rawValue, level: level)
        }
    }

    // MARK: Revive

    func payRevive() -> Bool {
        economy.spendCoins(SlurpRules.reviveCoins, item: "revive")
    }

    // MARK: Rule cards

    func needsRuleCard(_ rule: String?) -> Bool {
        guard let rule = rule else { return false }
        return !progress.seenRules.contains(rule)
    }

    func markRuleSeen(_ rule: String) {
        changeProgress { if !$0.seenRules.contains(rule) { $0.seenRules.append(rule) } }
        services.analytics.log(.custom(name: "twist_seen", params: ["id": rule]))
    }

    // MARK: Kitchen

    var kitchenPlaced: Int { progress.kitchenPlaced }

    var kitchenStarsToSpend: Int {
        let spent = SlurpRules.kitchen.prefix(kitchenPlaced).reduce(0) { $0 + $1.stars }
        return max(0, totalStars - spent)
    }

    /// Puts up the next thing. Returns the coins it paid, or nil when the stars are short (or the kitchen is full).
    func putUpKitchenThing() -> Int? {
        let index = kitchenPlaced
        guard index < SlurpRules.kitchen.count, kitchenStarsToSpend >= SlurpRules.kitchen[index].stars else { return nil }
        let reward = KitchenThing.reward(forIndex: index)
        changeProgress { $0.kitchenPlaced = index + 1 }
        economy.addCoins(reward, source: "kitchen")
        services.analytics.log(.custom(name: "decor_placed", params: ["id": SlurpRules.kitchen[index].sprite]))
        return reward
    }

    var kitchenStarsMissing: Int {
        guard kitchenPlaced < SlurpRules.kitchen.count else { return 0 }
        return max(0, SlurpRules.kitchen[kitchenPlaced].stars - kitchenStarsToSpend)
    }

    // MARK: Bowls (paintings, rims, hats)

    var paintings: [PaintingItem] {
        PaintingItem.all(foundCount: SlurpRules.paintings(foundWith: highestFinished))
    }

    var rims: [RimItem] {
        RimItem.standard(selected: progress.rim, bought: Set(progress.ownedRims), hasPass: store.isPass, reachedWorld: world)
    }

    var hats: [HatItem] {
        HatItem.standard(selected: progress.hat, bought: Set(progress.ownedHats), hasPass: store.isPass)
    }

    enum SkinAnswer: Equatable {
        case equipped
        case bought
        case needsCoins(missing: Int)
        case needsPass
        case nothing
    }

    func chooseRim(_ item: RimItem) -> SkinAnswer {
        switch item.state {
        case .inUse, .level:
            return .nothing
        case .owned:
            changeProgress { $0.rim = item.id }
            logSkin("rim", item.id)
            return .equipped
        case .price(let price):
            guard economy.spendCoins(price, item: "rim_\(item.id)") else { return .needsCoins(missing: price - coins) }
            changeProgress { progress in
                progress.ownedRims.append(item.id)
                progress.rim = item.id
            }
            logSkin("rim", item.id)
            return .bought
        case .passOnly:
            return .needsPass
        }
    }

    func chooseHat(_ item: HatItem) -> SkinAnswer {
        switch item.state {
        case .inUse, .level:
            return .nothing
        case .owned:
            changeProgress { $0.hat = item.id }
            logSkin("hat", item.id)
            return .equipped
        case .price(let price):
            guard economy.spendCoins(price, item: "hat_\(item.id)") else { return .needsCoins(missing: price - coins) }
            changeProgress { progress in
                progress.ownedHats.append(item.id)
                progress.hat = item.id
            }
            logSkin("hat", item.id)
            return .bought
        case .passOnly:
            return .needsPass
        }
    }

    private func logSkin(_ kind: String, _ id: String) {
        services.analytics.log(.custom(name: "skin_equipped", params: ["kind": kind, "id": id]))
    }

    /// The rim the bowl wears in a place ("auto" follows the place).
    func rim(for place: SlurpPlace, trial: String? = nil) -> String {
        let chosen = trial ?? progress.rim
        return chosen == "auto" ? place.rim : chosen
    }

    // MARK: Settings

    var settingsValues: SlurpSettingsValues {
        let settings = save.settings
        let progress = self.progress
        return SlurpSettingsValues(
            sound: settings.soundOn,
            music: settings.musicOn,
            haptics: settings.hapticsOn,
            guideLine: progress.showsGuideLine,
            screenShake: progress.shakesScreen,
            reminder: settings.reminderOn
        )
    }

    func apply(_ values: SlurpSettingsValues) {
        let old = settingsValues
        services.save.update { data in
            data.settings.soundOn = values.sound
            data.settings.musicOn = values.music
            data.settings.hapticsOn = values.haptics
        }
        if values.guideLine != old.guideLine || values.screenShake != old.screenShake {
            changeProgress { progress in
                progress.showsGuideLine = values.guideLine
                progress.shakesScreen = values.screenShake
            }
        }
        if values.reminder != old.reminder {
            if values.reminder {
                let notifications = services.notifications
                Task { _ = await notifications.turnOn() }
            } else {
                services.notifications.turnOff()
            }
        }
    }

    // MARK: Screenshots

    /// For `-preview -screen <name>` only (throw-away save): a player at level 87 with 1240 coins and 7 kitchen
    /// things, like `__game.setSave({onb:true,level:87,coins:1240,decor:7})` in SCREENS.md.
    func seedForScreenshots() {
        services.save.update { data in
            data.tutorialDone = true
            data.highestLevelFinished = 86
            for level in 1...86 {
                data.stars[level] = level % 7 == 3 ? 2 : 3
            }
            data.coins = 1240
        }
        changeProgress { $0.kitchenPlaced = 7 }
    }
}
