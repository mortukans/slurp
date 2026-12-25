import Foundation

// The pure rules of progress and money. No SaveStore, no clock, no UI: every function gets `now` and works on
// the two save structs. ProgressModel wraps it, saves after every change and logs `events`.

/// What a helper came from.
enum ProgressHelperSource: Equatable {
    /// One of the pass holder's 3 free hints of the day.
    case passFree
    case inventory
}

/// State of a rim or hat for the Bowls screen. Same cases as BowlSkinState in Screens/BowlsScreen.swift.
enum ProgressSkinState: Equatable {
    case inUse
    case owned
    case price(Int)
    /// Comes with a place: opens at this level.
    case level(Int)
    case passOnly
}

enum ProgressSkinKind: String {
    case rim, hat
}

enum ProgressEquipResult: Equatable {
    case equipped
    /// Bought now for this many coins, and equipped.
    case bought(Int)
    /// Not enough coins; this many more are needed. Offer "Wear it for one level" for an ad.
    case needsCoins(Int)
    case needsPass
    /// A place rim whose place is not reached yet.
    case locked
    case unknown
}

/// The result of a won board, for the win panel.
struct ProgressWin: Equatable {
    var mode: ProgressMode
    var level: Int
    var stars: Int
    var isFirstWin: Bool
    /// Paid now. "Double coins" (rewarded ad) pays the same again via ProgressModel.doubleLastWin().
    var coins: Int
    /// Journey: 1 to 10, the bar "n of 10 to the next painting". 0 for other modes.
    var paintingProgress: Int = 0
    /// Index 0 to 29 of the painting the bar leads to (the one shown when paintingProgress == 10).
    var paintingIndex: Int = 0
    /// Set when this win found a new painting.
    var paintingFound: Int?
    /// Set when this win opened a new place (1 to 6).
    var newWorld: Int?
    /// Where "Next" goes: a level number, or nil for the map (a replay, the end of a place, the last level).
    var nextLevel: Int?
    /// False after tutorial levels 1 and 2: go straight to the next tutorial step.
    var showsWinPanel = true
    /// Next tutorial step (2 or 3) after a tutorial win, else nil.
    var nextTutorialStep: Int?
    /// Daily Bowl: the streak after this win, and the 7-day bonus paid with it.
    var streak = 0
    var streakBonusCoins = 0
    var streakBonusHelpers = 0
}

/// The end of a Midnight Menu run.
struct ProgressMidnightResult: Equatable {
    var slurps: Int
    var bowlsEmptied: Int
    /// Paid at the end: min(120, 4 x bowls + slurps / 5).
    var coins: Int
    /// Paid during the run: 5 per bowl.
    var coinsDuringRun: Int
    var best: Int
    var isNewBest: Bool
}

/// The Daily Bowl of one calendar day.
struct ProgressDailyInfo: Equatable {
    /// "2026-12-22"
    var dayKey: String
    var year: Int
    var month: Int
    var day: Int
    /// 20261222, DayClock.seed.
    var seed: UInt32
    /// Place used for the background, app.js: Date.getDay() % 6 + 1 (Sunday = 0).
    var world: Int
    /// Painting under the broth, app.js: day of month % 30.
    var picture: Int
}

/// One cell of the Daily Bowl week row, Monday first.
struct ProgressWeekDay: Equatable {
    var dayKey: String
    var dayOfMonth: Int
    var isDone: Bool
    var isToday: Bool
}

struct ProgressBook {
    /// SaveData.bestScores key of the Midnight Menu best run.
    static let midnightScoreKey = "midnight"

    var shared: SaveData
    var own: ProgressSave
    var numbers: ProgressNumbers
    var calendar: Calendar
    /// Analytics events made by the last change. ProgressModel logs and clears them.
    var events: [AnalyticsEvent] = []
    /// Coins of the last win that "Double coins" may pay again; nil once paid or after the next change of board.
    var doubleableCoins: Int?

    init(shared: SaveData, own: ProgressSave, numbers: ProgressNumbers = .design, calendar: Calendar = DayClock.calendar) {
        self.shared = shared
        self.own = own
        self.numbers = numbers
        self.calendar = calendar
    }

    // MARK: Days

    func dayKey(_ date: Date) -> String {
        return DayClock.key(for: date, calendar: calendar)
    }

    func yesterdayKey(_ date: Date) -> String {
        return DayClock.yesterdayKey(before: date, calendar: calendar)
    }

    /// Call on launch, on foreground and now and then. Returns true when a later calendar day began.
    /// A clock set backwards changes nothing here; the day checks below compare keys, so no day pays twice.
    @discardableResult
    mutating func rollDay(now: Date) -> Bool {
        let today = dayKey(now)
        guard today > own.latestDayKey else { return false }
        let isNew = !own.latestDayKey.isEmpty
        own.latestDayKey = today
        return isNew
    }

    /// Someone set the clock far ahead, took the gift and set it back: without this the gift, the pass coins, the free
    /// hints and the Daily Bowl would stay shut until that day. A day more than a week ahead becomes today; a clock set
    /// back by a few days still opens nothing twice. Call on launch and with every day refresh.
    /// It can also be the other way round: the phone's date is far back now and those days are the real ones. So they are
    /// set aside, not deleted, and come back when their date is reached.
    mutating func repairFutureDays(now: Date) {
        let today = dayKey(now)
        let limit = dayKey(calendar.date(byAdding: .day, value: 7, to: now) ?? now)
        var aside = own.setAside ?? ProgressSetAside()
        bringBackDays(from: &aside, today: today)

        if own.latestDayKey > limit { own.latestDayKey = today }
        if shared.lastGiftKey > limit {
            aside.giftKeys.append(shared.lastGiftKey)
            shared.lastGiftKey = today
        }
        if shared.lastPassGiftKey > limit {
            aside.passKeys.append(shared.lastPassGiftKey)
            shared.lastPassGiftKey = today
        }
        if shared.freeHintsKey > limit {
            aside.hintsUsed[shared.freeHintsKey] = shared.freeHintsUsed
            shared.freeHintsKey = today
        }
        if let last = shared.dailyDoneKeys.max(), last > limit {
            aside.streaks[last] = shared.dailyStreak
            aside.doneKeys = Array(Set(aside.doneKeys).union(shared.dailyDoneKeys.filter { $0 > limit })).sorted()
            shared.dailyDoneKeys.removeAll { $0 > limit }
            shared.dailyStreak = streakEndingAtLastDone()
        }
        own.setAside = aside == ProgressSetAside() ? nil : aside
    }

    private mutating func bringBackDays(from aside: inout ProgressSetAside, today: String) {
        if let key = aside.giftKeys.filter({ $0 <= today }).max() {
            shared.lastGiftKey = max(shared.lastGiftKey, key)
            aside.giftKeys.removeAll { $0 <= today }
        }
        if let key = aside.passKeys.filter({ $0 <= today }).max() {
            shared.lastPassGiftKey = max(shared.lastPassGiftKey, key)
            aside.passKeys.removeAll { $0 <= today }
        }
        if let key = aside.hintsUsed.keys.filter({ $0 <= today }).max() {
            if key > shared.freeHintsKey {
                shared.freeHintsKey = key
                shared.freeHintsUsed = aside.hintsUsed[key] ?? 0
            }
            aside.hintsUsed = aside.hintsUsed.filter { $0.key > today }
        }
        let days = aside.doneKeys.filter { $0 <= today }
        guard let last = days.max() else { return }
        let lastBefore = shared.dailyDoneKeys.max() ?? ""
        shared.dailyDoneKeys = Array(Set(shared.dailyDoneKeys).union(days).sorted().suffix(numbers.dailyHistoryKept))
        if last > lastBefore {
            let counted = streakEndingAtLastDone(knownDay: lastBefore, knownStreak: shared.dailyStreak)
            shared.dailyStreak = max(counted, aside.streaks[last] ?? 0)
        }
        aside.doneKeys.removeAll { $0 <= today }
        aside.streaks = aside.streaks.filter { $0.key > today }
    }

    /// Days in a row up to the latest solved one. The history is short: from `knownDay` back the known streak counts.
    private func streakEndingAtLastDone(knownDay: String = "", knownStreak: Int = 0) -> Int {
        let done = Set(shared.dailyDoneKeys)
        guard var day = shared.dailyDoneKeys.max().flatMap({ noon(ofDayKey: $0) }) else { return 0 }
        var count = 0
        while done.contains(dayKey(day)) {
            if dayKey(day) == knownDay { return count + knownStreak }
            count += 1
            guard let before = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = before
        }
        return count
    }

    /// Noon of "2026-12-22" in the player's calendar.
    private func noon(ofDayKey key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }

    // MARK: Start

    /// 150 coins (unless Economy already gave them: same SaveData flag), 3 Hints, 1 Chopsticks, 2 Peeks.
    mutating func grantStartIfNeeded() {
        if !shared.startCoinsGiven {
            shared.startCoinsGiven = true
            addCoins(numbers.startCoins, source: "start")
        }
        if !own.startHelpersGiven {
            own.startHelpersGiven = true
            for helper in ProgressHelper.allCases {
                shared.boosters[helper.rawValue, default: 0] += numbers.startHelpers[helper] ?? 0
            }
        }
    }

    // MARK: Coins

    var coins: Int { return shared.coins }

    mutating func addCoins(_ amount: Int, source: String) {
        guard amount > 0 else { return }
        shared.coins += amount
        events.append(.coinsEarned(amount: amount, source: source))
    }

    /// False and no change when there are not enough coins.
    mutating func spendCoins(_ amount: Int, item: String) -> Bool {
        guard amount >= 0, shared.coins >= amount else { return false }
        shared.coins -= amount
        if amount > 0 { events.append(.coinsSpent(amount: amount, item: item)) }
        return true
    }

    // MARK: Journey

    var highestLevelFinished: Int { return shared.highestLevelFinished }

    /// The next level to play, 1 to 301 (301 = all 300 done). Same meaning as MapState.currentLevel.
    var currentLevel: Int { return min(numbers.levelCount + 1, shared.highestLevelFinished + 1) }

    /// The level the Play button opens, 1 to 300.
    var playLevel: Int { return min(numbers.levelCount, currentLevel) }

    var isJourneyDone: Bool { return shared.highestLevelFinished >= numbers.levelCount }

    func isLevelOpen(_ level: Int) -> Bool {
        return level >= 1 && level <= min(numbers.levelCount, currentLevel)
    }

    func stars(ofLevel level: Int) -> Int { return shared.stars[level] ?? 0 }

    var totalStars: Int { return shared.stars.values.reduce(0, +) }

    /// The place of the next level (1 to 6).
    var currentWorld: Int { return numbers.world(ofLevel: playLevel) }

    /// A place is open once its first level is.
    func isWorldOpen(_ world: Int) -> Bool {
        return world >= 1 && world <= numbers.worldCount && currentLevel > (world - 1) * numbers.levelsPerWorld
    }

    /// Paintings found: one per 10 levels finished.
    var paintingsFound: Int {
        return min(numbers.paintingCount, shared.highestLevelFinished / numbers.levelsPerPainting)
    }

    func isPaintingFound(_ index: Int) -> Bool { return index >= 0 && index < paintingsFound }

    // MARK: Tutorial and rule cards

    /// The tutorial step to play (1 to 3), nil when it is done or skipped.
    var tutorialStep: Int? {
        guard !shared.tutorialDone, shared.highestLevelFinished < numbers.tutorialLevels else { return nil }
        return shared.highestLevelFinished + 1
    }

    mutating func skipTutorial() {
        guard !shared.tutorialDone else { return }
        shared.tutorialDone = true
        events.append(.custom(name: "tutorial_skipped", params: [:]))
    }

    /// The rule card to show before this journey level, nil if none or already seen.
    /// `intro` is SlurpLevel.intro from levels.json; without it the table in ProgressNumbers is used.
    func ruleCard(forLevel level: Int, intro: String? = nil) -> String? {
        guard tutorialStep == nil, let id = intro ?? numbers.ruleCards[level] else { return nil }
        return own.seenRules.contains(id) ? nil : id
    }

    mutating func markRuleCardSeen(_ id: String) {
        guard !own.seenRules.contains(id) else { return }
        own.seenRules.append(id)
        events.append(.custom(name: "twist_seen", params: ["id": id]))
    }

    // MARK: Playing a board

    /// Opens a board for saving. Call when a board starts (also on Try again).
    mutating func beginPlay(mode: ProgressMode, level: Int, dayKey: String? = nil) {
        var trial: String?
        if mode == .journey, tutorialStep == nil {
            trial = own.pendingTrialSkin
            own.pendingTrialSkin = nil
        } else if mode == .journey, let step = tutorialStep {
            events.append(.tutorialStep(step))
        }
        own.openBoard = ProgressOpenBoard(mode: mode, level: mode == .journey ? level : 0, dayKey: dayKey,
                                          state: nil, usedRevive: false, trialSkin: trial)
        doubleableCoins = nil
    }

    /// After every tap.
    mutating func saveBoard(_ state: SlurpState) {
        guard own.openBoard != nil else { return }
        own.openBoard?.state = state
    }

    /// Leaving a board without winning (Map, or Try again before beginPlay). Keeps a Midnight Menu run.
    mutating func abandonBoard() {
        own.openBoard = nil
    }

    var canRevive: Bool {
        guard let board = own.openBoard else { return false }
        if board.mode == .midnight {
            guard let run = own.midnightRun else { return false }
            return run.continuesUsed < numbers.midnightContinues
        }
        return !board.usedRevive
    }

    /// Revive (journey, daily) or continue (Midnight Menu). Once per level / run.
    /// withCoins: pays 90 coins, false when there are not enough. Otherwise the shell showed the rewarded ad.
    /// Returns the hearts to give back, or nil when not allowed.
    mutating func revive(withCoins: Bool) -> Int? {
        guard canRevive, let board = own.openBoard else { return nil }
        if withCoins, !spendCoins(numbers.reviveCoins, item: "revive") { return nil }
        if board.mode == .midnight {
            own.midnightRun?.continuesUsed += 1
            own.midnightRun?.hearts = numbers.midnightContinueHearts
            own.openBoard?.state = board.state.map { SlurpEngine.revive($0, hearts: numbers.midnightContinueHearts) }
            events.append(.levelRevived(mode: board.mode.rawValue, level: 0))
            return numbers.midnightContinueHearts
        }
        own.openBoard?.usedRevive = true
        // The saved board gets the hearts at once: a killed app must not come back to the lost board.
        own.openBoard?.state = board.state.map { SlurpEngine.revive($0, hearts: numbers.reviveHearts) }
        events.append(.levelRevived(mode: board.mode.rawValue, level: board.level))
        return numbers.reviveHearts
    }

    // MARK: Wins

    /// A won journey level. `stars` 1 to 3 (numbers.stars(mistakes:)); `hard` = SlurpLevel.hard.
    mutating func recordJourneyWin(level: Int, stars rawStars: Int, hard: Bool) -> ProgressWin {
        let stars = min(3, max(1, rawStars))
        own.openBoard = nil
        let isFirst = level > shared.highestLevelFinished

        // Tutorial levels 1 to 3: three stars, coins 0, 0, 25, the panel only after level 3.
        if !shared.tutorialDone, level <= numbers.tutorialLevels {
            shared.stars[level] = 3
            shared.highestLevelFinished = max(shared.highestLevelFinished, level)
            let pay = isFirst ? numbers.tutorialCoins[min(level, numbers.tutorialCoins.count) - 1] : 0
            addCoins(pay, source: "tutorial")
            var win = ProgressWin(mode: .journey, level: level, stars: 3, isFirstWin: isFirst, coins: pay)
            win.paintingProgress = (level - 1) % numbers.levelsPerPainting + 1
            win.paintingIndex = (level - 1) / numbers.levelsPerPainting
            if level >= numbers.tutorialLevels {
                shared.tutorialDone = true
                events.append(.custom(name: "tutorial_done", params: [:]))
                win.nextLevel = nil
            } else {
                win.showsWinPanel = false
                win.nextTutorialStep = level + 1
                win.nextLevel = level + 1
            }
            doubleableCoins = win.showsWinPanel && pay > 0 ? pay : nil
            return win
        }

        shared.stars[level] = max(stars, shared.stars[level] ?? 0)
        shared.highestLevelFinished = max(shared.highestLevelFinished, level)
        let pay = isFirst ? numbers.winCoins + numbers.coinsPerStar * stars + (hard ? numbers.hardBonus : 0)
            : numbers.replayCoins
        addCoins(pay, source: isFirst ? "level" : "replay")

        var win = ProgressWin(mode: .journey, level: level, stars: stars, isFirstWin: isFirst, coins: pay)
        win.paintingProgress = (level - 1) % numbers.levelsPerPainting + 1
        win.paintingIndex = (level - 1) / numbers.levelsPerPainting
        if isFirst, level % numbers.levelsPerPainting == 0, win.paintingIndex < numbers.paintingCount {
            win.paintingFound = win.paintingIndex
        }
        if isFirst, level % numbers.levelsPerWorld == 0, level < numbers.levelCount {
            win.newWorld = level / numbers.levelsPerWorld + 1
        }
        // app.js acts.next: straight on after a first win, except at the end of a place and after level 300.
        if isFirst, level < numbers.levelCount, level % numbers.levelsPerWorld != 0 {
            win.nextLevel = level + 1
        }
        doubleableCoins = pay
        return win
    }

    /// Pays the last win's coins again (rewarded ad). Returns the amount, 0 if there is nothing to double.
    mutating func doubleLastWin() -> Int {
        guard let amount = doubleableCoins, amount > 0 else { return 0 }
        doubleableCoins = nil
        addCoins(amount, source: "double")
        return amount
    }

    // MARK: Daily Bowl

    func dailyInfo(now: Date) -> ProgressDailyInfo {
        let parts = calendar.dateComponents([.year, .month, .day, .weekday], from: now)
        let year = parts.year ?? 2026, month = parts.month ?? 1, day = parts.day ?? 1
        let jsWeekday = (parts.weekday ?? 1) - 1   // Date.getDay(): Sunday 0
        return ProgressDailyInfo(dayKey: dayKey(now), year: year, month: month, day: day,
                                 seed: DayClock.seed(for: now, calendar: calendar),
                                 world: jsWeekday % 6 + 1, picture: day % numbers.paintingCount)
    }

    /// True when today's bowl was solved, or the clock is set back before the last solved day.
    func isDailyDone(now: Date) -> Bool {
        let today = dayKey(now)
        if shared.dailyDoneKeys.contains(today) { return true }
        if let last = shared.dailyDoneKeys.max(), last > today { return true }
        return false
    }

    /// The streak to show: 0 when neither today nor yesterday was solved.
    func dailyStreak(now: Date) -> Int {
        let done = shared.dailyDoneKeys
        let alive = done.contains(dayKey(now)) || done.contains(yesterdayKey(now))
        return alive ? shared.dailyStreak : 0
    }

    var bestDailyStreak: Int { return max(own.bestStreak, shared.dailyStreak) }

    /// Monday to Sunday of this week.
    func dailyWeek(now: Date) -> [ProgressWeekDay] {
        let weekday = calendar.component(.weekday, from: now)   // 1 = Sunday
        let fromMonday = (weekday + 5) % 7
        let today = dayKey(now)
        let done = Set(shared.dailyDoneKeys)
        return (0..<7).map { index in
            let date = calendar.date(byAdding: .day, value: index - fromMonday, to: now) ?? now
            let key = dayKey(date)
            return ProgressWeekDay(dayKey: key, dayOfMonth: calendar.component(.day, from: date),
                                   isDone: done.contains(key), isToday: key == today)
        }
    }

    /// Minutes to the next Daily Bowl (local midnight), at least 1.
    func minutesToNextDaily(now: Date) -> Int {
        let start = calendar.startOfDay(for: now)
        let next = calendar.date(byAdding: .day, value: 1, to: start) ?? now.addingTimeInterval(86_400)
        return max(1, Int((next.timeIntervalSince(now) / 60).rounded()))
    }

    /// A won Daily Bowl. First win of the day: 10 + 5 per star (+25 Hard) + 30, streak + 1,
    /// every 7th day of the streak 200 coins and one Chopsticks. Again on the same day: 5.
    /// A bowl opened on an earlier day (over midnight, or days ago in a sleeping app) counts for the day it belongs to.
    mutating func recordDailyWin(stars rawStars: Int, hard: Bool, now clockNow: Date) -> ProgressWin {
        let stars = min(3, max(1, rawStars))
        var now = clockNow
        if let board = own.openBoard, board.mode == .daily, let key = board.dayKey, key < dayKey(clockNow),
           let day = noon(ofDayKey: key) {
            now = day
        }
        own.openBoard = nil
        rollDay(now: now)
        let today = dayKey(now)
        guard !isDailyDone(now: now) else {
            addCoins(numbers.replayCoins, source: "daily_replay")
            doubleableCoins = numbers.replayCoins
            var win = ProgressWin(mode: .daily, level: 0, stars: stars, isFirstWin: false, coins: numbers.replayCoins)
            win.streak = dailyStreak(now: now)
            return win
        }
        let streak = shared.dailyDoneKeys.contains(yesterdayKey(now)) ? shared.dailyStreak + 1 : 1
        shared.dailyStreak = streak
        own.bestStreak = max(own.bestStreak, streak)
        shared.dailyDoneKeys.append(today)
        shared.dailyDoneKeys = Array(Set(shared.dailyDoneKeys).sorted().suffix(numbers.dailyHistoryKept))

        let pay = numbers.winCoins + numbers.coinsPerStar * stars + (hard ? numbers.hardBonus : 0) + numbers.dailyBonus
        addCoins(pay, source: "daily")
        doubleableCoins = pay
        var win = ProgressWin(mode: .daily, level: 0, stars: stars, isFirstWin: true, coins: pay)
        win.streak = streak
        if streak % numbers.streakEvery == 0 {
            addCoins(numbers.streakCoins, source: "streak")
            shared.boosters[numbers.streakHelper.rawValue, default: 0] += 1
            win.streakBonusCoins = numbers.streakCoins
            win.streakBonusHelpers = 1
        }
        events.append(.dailyFinished(streak: streak))
        return win
    }

    // MARK: Midnight Menu

    var isMidnightOpen: Bool { return shared.highestLevelFinished >= numbers.midnightOpensAfterLevel }

    var midnightBest: Int { return max(own.midnightBest, shared.bestScores[ProgressBook.midnightScoreKey] ?? 0) }

    /// Starts a run (also "Play again"). Returns false while the Menu is closed.
    @discardableResult
    mutating func startMidnightRun(seed: UInt32) -> Bool {
        guard isMidnightOpen else { return false }
        own.midnightRun = ProgressMidnightRun(seed: seed, hearts: numbers.midnightHearts)
        own.openBoard = ProgressOpenBoard(mode: .midnight, level: 0, dayKey: nil, state: nil, usedRevive: false, trialSkin: nil)
        doubleableCoins = nil
        return true
    }

    /// Board k of the run: world k % 6 + 1 and painting k % 30, as nextBowl() in app.js.
    var midnightBoardSpec: (emptied: Int, seed: UInt32, world: Int, picture: Int)? {
        guard let run = own.midnightRun else { return nil }
        let k = run.bowlsEmptied
        return (k, run.seed, k % numbers.worldCount + 1, k % numbers.paintingCount)
    }

    /// Noodles slurped (2 for a tied pair) during the run. Call after each move that took noodles out.
    mutating func midnightSlurped(_ count: Int) {
        guard count > 0, own.midnightRun != nil else { return }
        own.midnightRun?.slurps += count
    }

    /// A bowl of the run is empty: 5 coins, hearts carry to the next bowl. Returns the coins.
    mutating func midnightBowlEmptied(heartsLeft: Int) -> Int {
        guard own.midnightRun != nil else { return 0 }
        own.midnightRun?.bowlsEmptied += 1
        own.midnightRun?.hearts = max(0, heartsLeft)
        own.midnightRun?.coinsDuringRun += numbers.midnightCoinsPerBowl
        own.openBoard?.state = nil
        addCoins(numbers.midnightCoinsPerBowl, source: "menu")
        return numbers.midnightCoinsPerBowl
    }

    /// The run is over (last heart lost with the continue used, or the player left). Pays and keeps the best.
    mutating func endMidnightRun() -> ProgressMidnightResult? {
        guard let run = own.midnightRun else { return nil }
        let coins = min(numbers.midnightEndMaxCoins,
                        numbers.midnightEndCoinsPerBowl * run.bowlsEmptied + run.slurps / numbers.midnightEndNoodlesPerCoin)
        let isBest = run.slurps > midnightBest
        own.midnightBest = max(midnightBest, run.slurps)
        shared.bestScores[ProgressBook.midnightScoreKey] = own.midnightBest
        shared.endlessRunsFinished += 1
        own.midnightRun = nil
        if own.openBoard?.mode == .midnight { own.openBoard = nil }
        addCoins(coins, source: "menu_end")
        events.append(.endlessFinished(score: run.slurps))
        events.append(.custom(name: "endless_over", params: ["slurps": String(run.slurps), "bowls": String(run.bowlsEmptied)]))
        return ProgressMidnightResult(slurps: run.slurps, bowlsEmptied: run.bowlsEmptied, coins: coins,
                                      coinsDuringRun: run.coinsDuringRun, best: own.midnightBest, isNewBest: isBest && run.slurps > 0)
    }

    /// Restart from pause (app.js acts.restart): keeps the best score, pays nothing, starts a new run.
    mutating func restartMidnightRun(seed: UInt32) {
        if let run = own.midnightRun {
            own.midnightBest = max(midnightBest, run.slurps)
            shared.bestScores[ProgressBook.midnightScoreKey] = own.midnightBest
        }
        startMidnightRun(seed: seed)
    }

    // MARK: Helpers

    func helperCount(_ helper: ProgressHelper) -> Int { return shared.boosters[helper.rawValue] ?? 0 }

    func freeHintsLeft(now: Date) -> Int {
        guard own.hasPass else { return 0 }
        let today = dayKey(now)
        if shared.freeHintsKey > today { return 0 }   // clock set back
        let used = shared.freeHintsKey == today ? shared.freeHintsUsed : 0
        return max(0, numbers.passFreeHintsPerDay - used)
    }

    /// What the helper button shows: owned + (for Hint) today's free pass hints.
    func helperBadge(_ helper: ProgressHelper, now: Date) -> Int {
        return helperCount(helper) + (helper == .hint ? freeHintsLeft(now: now) : 0)
    }

    /// Takes one. nil = none left: show the refill card (ad or coins).
    mutating func useHelper(_ helper: ProgressHelper, level: Int, now: Date) -> ProgressHelperSource? {
        if helper == .hint, freeHintsLeft(now: now) > 0 {
            let today = dayKey(now)
            if shared.freeHintsKey != today {
                shared.freeHintsKey = today
                shared.freeHintsUsed = 0
            }
            shared.freeHintsUsed += 1
            events.append(.boosterUsed(name: helper.rawValue, level: level))
            return .passFree
        }
        guard helperCount(helper) > 0 else { return nil }
        shared.boosters[helper.rawValue, default: 0] -= 1
        events.append(.boosterUsed(name: helper.rawValue, level: level))
        return .inventory
    }

    /// Buys one for coins (refill card or shop). False when there are not enough coins.
    mutating func buyHelper(_ helper: ProgressHelper) -> Bool {
        guard spendCoins(numbers.price(of: helper), item: "booster_" + helper.rawValue) else { return false }
        shared.boosters[helper.rawValue, default: 0] += 1
        return true
    }

    /// One for a rewarded ad, only when the player has none.
    mutating func grantHelperForAd(_ helper: ProgressHelper, now: Date) -> Bool {
        guard helperBadge(helper, now: now) == 0 else { return false }
        shared.boosters[helper.rawValue, default: 0] += numbers.helpersPerAd
        return true
    }

    mutating func grantFreeCoinsForAd() -> Int {
        addCoins(numbers.freeCoinsForAd, source: "free")
        return numbers.freeCoinsForAd
    }

    // MARK: Daily gift

    func isGiftReady(now: Date) -> Bool { return dayKey(now) > shared.lastGiftKey }

    /// 0 to 6: the day of the 7-day row that is next.
    var giftDayIndex: Int { return shared.giftIndex % numbers.gifts.count }

    var nextGift: ProgressGift { return numbers.gifts[giftDayIndex] }

    /// Takes today's gift; twice = after a rewarded ad. nil when today's gift was taken.
    mutating func claimGift(twice: Bool, now: Date) -> ProgressGift? {
        guard isGiftReady(now: now) else { return nil }
        rollDay(now: now)
        let times = twice ? 2 : 1
        let gift = nextGift
        let paid: ProgressGift
        switch gift {
        case .coins(let amount):
            addCoins(amount * times, source: "gift")
            paid = .coins(amount * times)
        case .helper(let helper, let count):
            shared.boosters[helper.rawValue, default: 0] += count * times
            paid = .helper(helper, count * times)
        }
        shared.lastGiftKey = dayKey(now)
        shared.giftIndex += 1
        return paid
    }

    // MARK: Pass and Remove Ads

    var hasPass: Bool { return own.hasPass }
    var hasRemoveAds: Bool { return own.hasRemoveAds }
    /// No banners, interstitials or app-open ads.
    var hasNoForcedAds: Bool { return own.hasPass || own.hasRemoveAds }

    mutating func setEntitlements(pass: Bool, removeAds: Bool) {
        own.hasPass = pass
        own.hasRemoveAds = removeAds
    }

    /// The pass holder's 50 coins of the day. Returns the coins, 0 if none are due.
    mutating func claimPassDaily(now: Date) -> Int {
        let today = dayKey(now)
        guard own.hasPass, today > shared.lastPassGiftKey else { return 0 }
        shared.lastPassGiftKey = today
        addCoins(numbers.passDailyCoins, source: "pass_gift")
        return numbers.passDailyCoins
    }

    // MARK: Rims and hats

    private func skin(_ kind: ProgressSkinKind, _ id: String) -> ProgressSkin? {
        return (kind == .rim ? numbers.rims : numbers.hats).first { $0.id == id }
    }

    private func owns(_ kind: ProgressSkinKind, _ id: String) -> Bool {
        if kind == .rim, id == "auto" { return true }
        guard let item = skin(kind, id) else { return false }
        if item.price == nil { return own.hasPass }
        if item.price == 0, item.world == nil { return true }
        if let world = item.world, isWorldOpen(world) { return true }
        return (kind == .rim ? own.ownedRims : own.ownedHats).contains(id)
    }

    func skinState(_ kind: ProgressSkinKind, id: String) -> ProgressSkinState {
        let worn = kind == .rim ? own.rim : own.hat
        if worn == id && owns(kind, id) { return .inUse }
        if owns(kind, id) { return .owned }
        guard let item = skin(kind, id) else { return .passOnly }
        if item.price == nil { return .passOnly }
        if let world = item.world { return .level((world - 1) * numbers.levelsPerWorld + 1) }
        return .price(item.price ?? 0)
    }

    /// Wear it, buying it first when it costs coins and there are enough.
    mutating func equip(_ kind: ProgressSkinKind, id: String) -> ProgressEquipResult {
        guard (kind == .rim && id == "auto") || skin(kind, id) != nil else { return .unknown }
        var result = ProgressEquipResult.equipped
        if !owns(kind, id) {
            guard let item = skin(kind, id) else { return .unknown }
            guard let price = item.price else { return .needsPass }
            if item.world != nil { return .locked }
            guard spendCoins(price, item: kind.rawValue + "_" + id) else { return .needsCoins(price - shared.coins) }
            if kind == .rim { own.ownedRims.append(id) } else { own.ownedHats.append(id) }
            result = .bought(price)
        }
        if kind == .rim { own.rim = id } else { own.hat = id }
        events.append(.custom(name: "skin_equipped", params: ["kind": kind.rawValue, "id": id]))
        return result
    }

    /// After the "Wear it for one level" rewarded ad: worn on the next journey level only.
    mutating func startSkinTrial(_ kind: ProgressSkinKind, id: String) {
        own.pendingTrialSkin = kind.rawValue + ":" + id
    }

    private func trial(_ kind: ProgressSkinKind) -> String? {
        guard let value = own.openBoard?.trialSkin else { return nil }
        let prefix = kind.rawValue + ":"
        return value.hasPrefix(prefix) ? String(value.dropFirst(prefix.count)) : nil
    }

    /// The rim chosen ("auto" or an id). A pass-only rim falls back to "auto" when the pass ended.
    var chosenRim: String { return owns(.rim, own.rim) ? own.rim : "auto" }
    /// The hat worn ("none" or a sprite). A pass-only hat falls back to the chef hat when the pass ended.
    var chosenHat: String { return owns(.hat, own.hat) ? own.hat : "hat_toque" }

    /// The rim id to draw on a board of this place, with a one-level trial on top.
    func rimId(forWorld world: Int) -> String {
        let chosen = trial(.rim) ?? chosenRim
        guard chosen == "auto" else { return chosen }
        let index = min(max(world, 1), numbers.worldCount) - 1
        return numbers.rims[index].id
    }

    /// The hat to draw in play, with a one-level trial on top.
    var hatInPlay: String { return trial(.hat) ?? chosenHat }

    // MARK: Kitchen

    var kitchenPlaced: Int { return min(own.kitchenPlaced, numbers.kitchen.count) }

    var kitchenStarsSpent: Int { return numbers.kitchen.prefix(kitchenPlaced).reduce(0) { $0 + $1.stars } }

    var kitchenStarsLeft: Int { return max(0, totalStars - kitchenStarsSpent) }

    /// nil when the kitchen is complete.
    var nextKitchenItem: ProgressKitchenItem? {
        return kitchenPlaced < numbers.kitchen.count ? numbers.kitchen[kitchenPlaced] : nil
    }

    /// 40 + 10 x index.
    func kitchenCoins(index: Int) -> Int { return numbers.kitchenBaseCoins + numbers.kitchenCoinsStep * index }

    /// Puts up the next thing when there are enough stars. Returns the coins it paid, nil when not possible.
    mutating func placeKitchenItem() -> Int? {
        guard let item = nextKitchenItem, kitchenStarsLeft >= item.stars else { return nil }
        let pay = kitchenCoins(index: kitchenPlaced)
        own.kitchenPlaced = kitchenPlaced + 1
        addCoins(pay, source: "kitchen")
        events.append(.custom(name: "decor_placed", params: ["id": item.id]))
        return pay
    }
}
