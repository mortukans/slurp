import Combine
import Foundation
import Observation

// ProgressModel: the one game-state object of Slurp! (levels, coins, helpers, Daily Bowl, Midnight Menu,
// gift, collection, kitchen, tutorial, rule cards, entitlements). Pure Swift; the rules live in ProgressBook.
// Every change is written to SaveStore at once (update + flush), so a killed app loses nothing.
//
// ── Create (once, in the shell) ─────────────────────────────────────────────────────────────────────────
//   let progress = ProgressModel(save: services.save,
//                                numbers: ProgressNumbers(economy: services.config.values.economy),
//                                analytics: services.analytics)
//   Gives 150 coins (if Economy has not), 3 Hints, 1 Chopsticks, 2 Peeks on first launch.
//   Call `refreshDay()` on launch, on scenePhase .active and once a minute while open (day rollover).
//
// ── Read (all observable) ─────────────────────────────────────────────────────────────────────────────────
//   coins, helperBadge(.hint/.sticks/.peek), freeHintsLeft
//   currentLevel (1...301, as MapState), playLevel (1...300), isJourneyDone, isLevelOpen(n), stars(ofLevel:),
//   totalStars, levelStars, currentWorld, isWorldOpen(w), paintingsFound, isPaintingFound(i)
//   tutorialStep (1...3 or nil), ruleCard(forLevel:intro:)
//   isGiftReady, giftDayIndex, nextGift, gifts
//   daily (ProgressDailyInfo), isDailyDone, dailyStreak, bestDailyStreak, dailyWeek, minutesToNextDaily
//   isMidnightOpen, midnightBest, midnightRun, midnightBoardSpec
//   hasPass, hasRemoveAds, hasNoForcedAds
//   skinState(.rim/.hat, id:), chosenRim, chosenHat, rimId(forWorld:), hatInPlay, rims, hats
//   kitchenPlaced, kitchenStarsLeft, nextKitchenItem, kitchenCoins(index:)
//   openBoard (restore a killed game), canRevive, showsGuideLine, shakesScreen
//
// ── Play ──────────────────────────────────────────────────────────────────────────────────────────────────
//   Splash:        tutorialStep != nil ? play tutorial level `tutorialStep` : map.   Skip: skipTutorial()
//   Before a level: if let id = ruleCard(forLevel: n, intro: level.intro) { show card; markRuleCardSeen(id) }
//   Board opens:   beginPlay(.journey, level: n)  /  beginPlay(.daily, level: 0, dayKey: daily.dayKey)
//   Every tap:     saveBoard(engineState);  Midnight Menu also midnightSlurped(count)
//   Helper tap:    useHelper(h, level:) -> nil = show refill card -> buyHelper(h) or (ad) grantHelperForAd(h)
//   Won:           recordJourneyWin(level:stars:hard:) / recordDailyWin(stars:hard:) -> ProgressWin for the panel
//                  "Double coins" ad -> doubleLastWin()
//   Lost:          revive(withCoins:) (ad -> false) -> hearts to give back, nil = not allowed / too poor
//                  Map or Try again without revive: abandonBoard()
//   Midnight Menu: startMidnightRun() -> board = midnightBoard(factory:) -> per bowl midnightBowlEmptied(heartsLeft:)
//                  -> next midnightBoard(factory:) ... last heart: canRevive ? revive(withCoins:) : endMidnightRun()
//   Daily board:   dailyBoard(factory:) (same board for everyone on a calendar day)
//
// ── Map, shop, collection ─────────────────────────────────────────────────────────────────────────────────
//   claimGift(twice:)  grantFreeCoinsForAd()  buyHelper(_:)  equip(.rim/.hat, id:) -> ProgressEquipResult
//   startSkinTrial(kind, id:) after the ad   placeKitchenItem() -> coins   claimPassDaily() (refreshDay does it)
//   setEntitlements(pass:removeAds:) <- money agent, from StoreKit.  setGuideLine(_:)  setScreenShake(_:)
//
// Do not call Economy.recordJourneyWin / claimDailyGift / recordDailyWin / useHint: their amounts are the
// kit's, not Slurp's. Economy.grantPurchasedCoins (coin packs) is fine: both share SaveData.coins.

@MainActor
@Observable
final class ProgressModel {
    private(set) var book: ProgressBook
    /// The time of the last refresh or change. Date-dependent values below read it, so they update on refreshDay().
    private(set) var clock: Date

    private let save: SaveStore
    private let now: () -> Date
    private let calendar: () -> Calendar
    private let analytics: AnalyticsLogging?
    @ObservationIgnored private var watcher: AnyCancellable?
    @ObservationIgnored private var isWriting = false

    /// - Parameters:
    ///   - now / calendar: injected for tests. The calendar is asked each time, so a time-zone change is seen.
    init(save: SaveStore,
         numbers: ProgressNumbers = .design,
         analytics: AnalyticsLogging? = nil,
         now: @escaping () -> Date = { Date() },
         calendar: @escaping () -> Calendar = { DayClock.calendar }) {
        self.save = save
        self.now = now
        self.calendar = calendar
        self.analytics = analytics
        let start = now()
        clock = start
        book = ProgressBook(shared: save.data, own: ProgressSave.load(from: save.data), numbers: numbers, calendar: calendar())
        change { book, date in
            book.grantStartIfNeeded()
            book.repairFutureDays(now: date)
            book.rollDay(now: date)
        }
        // Coin purchases (Economy) and iCloud merges change SaveData from outside: take them in.
        // SaveStore is main-actor bound, so $data publishes on the main actor (in willSet: use the value passed).
        watcher = save.$data.sink { [weak self] data in
            MainActor.assumeIsolated { self?.reload(data) }
        }
    }

    // MARK: Saving

    @discardableResult
    private func change<T>(_ body: (inout ProgressBook, Date) -> T) -> T {
        let date = now()
        clock = date
        var copy = book
        copy.shared = save.data
        copy.calendar = calendar()
        let result = body(&copy, date)
        let events = copy.events
        copy.events = []
        var shared = copy.shared
        if let blob = copy.own.encoded() {
            shared.blobs[ProgressSave.key] = blob
        }
        isWriting = true
        save.update { $0 = shared }
        isWriting = false
        copy.shared = save.data
        book = copy
        save.flush()
        for event in events {
            analytics?.log(event)
        }
        return result
    }

    private func reload(_ data: SaveData) {
        guard !isWriting, data != book.shared else { return }
        var copy = book
        copy.shared = data
        copy.own = ProgressSave.load(from: data)
        book = copy
    }

    /// Writes now. The model already flushes after each change; call this when the app goes to the background.
    func flush() { save.flush() }

    // MARK: Day

    /// Launch, foreground, and once a minute. Moves to a new day and pays the pass holder's 50 coins.
    /// Returns the pass coins paid (0 if none) so the shell can show a toast.
    @discardableResult
    func refreshDay() -> Int {
        return change { book, date in
            book.repairFutureDays(now: date)
            book.rollDay(now: date)
            return book.claimPassDaily(now: date)
        }
    }

    // MARK: Coins and helpers

    var coins: Int { book.coins }
    var numbers: ProgressNumbers { book.numbers }
    func helperCount(_ helper: ProgressHelper) -> Int { book.helperCount(helper) }
    func helperBadge(_ helper: ProgressHelper) -> Int { book.helperBadge(helper, now: clock) }
    var freeHintsLeft: Int { book.freeHintsLeft(now: clock) }
    func price(of helper: ProgressHelper) -> Int { book.numbers.price(of: helper) }

    /// nil = none left: show the refill card.
    func useHelper(_ helper: ProgressHelper, level: Int) -> ProgressHelperSource? {
        change { book, date in book.useHelper(helper, level: level, now: date) }
    }

    @discardableResult
    func buyHelper(_ helper: ProgressHelper) -> Bool { change { book, _ in book.buyHelper(helper) } }

    @discardableResult
    func grantHelperForAd(_ helper: ProgressHelper) -> Bool {
        change { book, date in book.grantHelperForAd(helper, now: date) }
    }

    @discardableResult
    func grantFreeCoinsForAd() -> Int { change { book, _ in book.grantFreeCoinsForAd() } }

    // MARK: Journey

    var currentLevel: Int { book.currentLevel }
    var playLevel: Int { book.playLevel }
    var highestLevelFinished: Int { book.highestLevelFinished }
    var isJourneyDone: Bool { book.isJourneyDone }
    func isLevelOpen(_ level: Int) -> Bool { book.isLevelOpen(level) }
    func stars(ofLevel level: Int) -> Int { book.stars(ofLevel: level) }
    var levelStars: [Int: Int] { book.shared.stars }
    var totalStars: Int { book.totalStars }
    var currentWorld: Int { book.currentWorld }
    func isWorldOpen(_ world: Int) -> Bool { book.isWorldOpen(world) }
    var paintingsFound: Int { book.paintingsFound }
    func isPaintingFound(_ index: Int) -> Bool { book.isPaintingFound(index) }
    func stars(mistakes: Int) -> Int { book.numbers.stars(mistakes: mistakes) }

    // MARK: Tutorial and rule cards

    var tutorialStep: Int? { book.tutorialStep }
    func skipTutorial() { change { book, _ in book.skipTutorial() } }
    func ruleCard(forLevel level: Int, intro: String? = nil) -> String? { book.ruleCard(forLevel: level, intro: intro) }
    func markRuleCardSeen(_ id: String) { change { book, _ in book.markRuleCardSeen(id) } }

    // MARK: Boards

    /// The board left in the middle: on launch, offer to continue it (restore `state` into the engine).
    var openBoard: ProgressOpenBoard? { book.own.openBoard }
    var canRevive: Bool { book.canRevive }

    func beginPlay(_ mode: ProgressMode, level: Int, dayKey: String? = nil) {
        change { book, date in
            book.beginPlay(mode: mode, level: level, dayKey: mode == .daily ? (dayKey ?? book.dayKey(date)) : dayKey)
        }
    }

    func saveBoard(_ state: SlurpState) { change { book, _ in book.saveBoard(state) } }
    func abandonBoard() { change { book, _ in book.abandonBoard() } }

    /// Hearts to give back, nil when not allowed or (withCoins) too poor.
    func revive(withCoins: Bool) -> Int? { change { book, _ in book.revive(withCoins: withCoins) } }

    func recordJourneyWin(level: Int, stars: Int, hard: Bool) -> ProgressWin {
        change { book, _ in book.recordJourneyWin(level: level, stars: stars, hard: hard) }
    }

    /// Pays the last win again after the "Double coins" ad. 0 if already doubled.
    @discardableResult
    func doubleLastWin() -> Int { change { book, _ in book.doubleLastWin() } }

    // MARK: Daily Bowl

    var daily: ProgressDailyInfo { book.dailyInfo(now: clock) }
    var isDailyDone: Bool { book.isDailyDone(now: clock) }
    var dailyStreak: Int { book.dailyStreak(now: clock) }
    var bestDailyStreak: Int { book.bestDailyStreak }
    var dailyWeek: [ProgressWeekDay] { book.dailyWeek(now: clock) }
    var minutesToNextDaily: Int { book.minutesToNextDaily(now: clock) }

    /// Today's board. Uses `now()`, not the cached clock, so it is right even before refreshDay().
    func dailyBoard(factory: BoardFactory) async throws -> SlurpLevel {
        let info = book.dailyInfo(now: now())
        return try await factory.daily(year: info.year, month: info.month, day: info.day)
    }

    func recordDailyWin(stars: Int, hard: Bool) -> ProgressWin {
        change { book, date in book.recordDailyWin(stars: stars, hard: hard, now: date) }
    }

    // MARK: Midnight Menu

    var isMidnightOpen: Bool { book.isMidnightOpen }
    var midnightBest: Int { book.midnightBest }
    var midnightRun: ProgressMidnightRun? { book.own.midnightRun }
    /// emptied, seed, world (background) and picture of the board to play now.
    var midnightBoardSpec: (emptied: Int, seed: UInt32, world: Int, picture: Int)? { book.midnightBoardSpec }

    /// seed nil = from the clock, as app.js: Date.now() & 0xfffffff.
    @discardableResult
    func startMidnightRun(seed: UInt32? = nil) -> Bool {
        change { book, date in book.startMidnightRun(seed: seed ?? ProgressModel.clockSeed(date)) }
    }

    func restartMidnightRun(seed: UInt32? = nil) {
        change { book, date in book.restartMidnightRun(seed: seed ?? ProgressModel.clockSeed(date)) }
    }

    func midnightBoard(factory: BoardFactory) async throws -> SlurpLevel? {
        guard let board = book.midnightBoardSpec else { return nil }
        return try await factory.midnight(emptied: board.emptied, seed: board.seed)
    }

    func midnightSlurped(_ count: Int) { change { book, _ in book.midnightSlurped(count) } }

    @discardableResult
    func midnightBowlEmptied(heartsLeft: Int) -> Int {
        change { book, _ in book.midnightBowlEmptied(heartsLeft: heartsLeft) }
    }

    func endMidnightRun() -> ProgressMidnightResult? { change { book, _ in book.endMidnightRun() } }

    nonisolated static func clockSeed(_ date: Date) -> UInt32 {
        let millis = UInt64(max(0, date.timeIntervalSince1970 * 1000))
        return UInt32(truncatingIfNeeded: millis) & 0x0FFF_FFFF
    }

    // MARK: Daily gift

    var isGiftReady: Bool { book.isGiftReady(now: clock) }
    var giftDayIndex: Int { book.giftDayIndex }
    var nextGift: ProgressGift { book.nextGift }
    var gifts: [ProgressGift] { book.numbers.gifts }

    /// twice = after the rewarded ad. nil when today's gift was taken.
    func claimGift(twice: Bool) -> ProgressGift? { change { book, date in book.claimGift(twice: twice, now: date) } }

    // MARK: Pass and Remove Ads (flags only; StoreKit lives in the money agent's Store)

    var hasPass: Bool { book.hasPass }
    var hasRemoveAds: Bool { book.hasRemoveAds }
    var hasNoForcedAds: Bool { book.hasNoForcedAds }

    /// New values after the hosted remote config arrived (B-028). Prices and rewards change from the next action on.
    func setNumbers(_ numbers: ProgressNumbers) {
        book.numbers = numbers
    }

    func setEntitlements(pass: Bool, removeAds: Bool) {
        guard pass != book.hasPass || removeAds != book.hasRemoveAds else { return }
        change { book, date in
            book.setEntitlements(pass: pass, removeAds: removeAds)
            _ = book.claimPassDaily(now: date)
        }
    }

    @discardableResult
    func claimPassDaily() -> Int { change { book, date in book.claimPassDaily(now: date) } }

    // MARK: Rims, hats, kitchen

    var rims: [ProgressSkin] { book.numbers.rims }
    var hats: [ProgressSkin] { book.numbers.hats }
    func skinState(_ kind: ProgressSkinKind, id: String) -> ProgressSkinState { book.skinState(kind, id: id) }
    var chosenRim: String { book.chosenRim }
    var chosenHat: String { book.chosenHat }
    func rimId(forWorld world: Int) -> String { book.rimId(forWorld: world) }
    var hatInPlay: String { book.hatInPlay }

    func equip(_ kind: ProgressSkinKind, id: String) -> ProgressEquipResult {
        change { book, _ in book.equip(kind, id: id) }
    }

    func startSkinTrial(_ kind: ProgressSkinKind, id: String) { change { book, _ in book.startSkinTrial(kind, id: id) } }

    var kitchenPlaced: Int { book.kitchenPlaced }
    var kitchenStarsLeft: Int { book.kitchenStarsLeft }
    var nextKitchenItem: ProgressKitchenItem? { book.nextKitchenItem }
    func kitchenCoins(index: Int) -> Int { book.kitchenCoins(index: index) }
    func placeKitchenItem() -> Int? { change { book, _ in book.placeKitchenItem() } }

    // MARK: Settings that lived in SlurpProgress

    var showsGuideLine: Bool { book.own.showsGuideLine }
    var shakesScreen: Bool { book.own.shakesScreen }
    func setGuideLine(_ on: Bool) { change { book, _ in book.own.showsGuideLine = on } }
    func setScreenShake(_ on: Bool) { change { book, _ in book.own.shakesScreen = on } }
}
