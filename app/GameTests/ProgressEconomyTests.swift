import XCTest

/// Coin math against GAME-DESIGN.md section 7 and the prototype (app.js).
@MainActor
final class ProgressEconomyTests: XCTestCase {

    private func winLevels(_ model: ProgressModel, through last: Int, stars: Int = 3) {
        for level in (model.highestLevelFinished + 1)...last {
            model.beginPlay(.journey, level: level)
            _ = model.recordJourneyWin(level: level, stars: stars, hard: level % 10 == 0)
        }
    }

    /// M4 acceptance: a new player who wins levels 1 to 30 with three stars has exactly the coins of the table.
    func testScriptedNewPlayerWinsLevels1To30() {
        let clock = ProgressTestClock("2026-12-22 10:00")
        let model = ProgressTestKit.model(clock)
        XCTAssertEqual(model.coins, 150)
        XCTAssertEqual(model.helperCount(.hint), 3)
        XCTAssertEqual(model.helperCount(.sticks), 1)
        XCTAssertEqual(model.helperCount(.peek), 2)
        XCTAssertEqual(model.tutorialStep, 1)

        var paid: [Int] = []
        for level in 1...30 {
            model.beginPlay(.journey, level: level)
            let win = model.recordJourneyWin(level: level, stars: 3, hard: level % 10 == 0)
            paid.append(win.coins)
        }
        // Tutorial 0, 0, 25; then 10 + 5 x 3 = 25 per level, Hard (10, 20, 30) + 25.
        XCTAssertEqual(Array(paid.prefix(3)), [0, 0, 25])
        XCTAssertEqual(paid[3], 25)
        XCTAssertEqual(paid[9], 50)
        XCTAssertEqual(paid[19], 50)
        XCTAssertEqual(paid[29], 50)
        let expected = 150 + 25 + 27 * 25 + 3 * 25
        XCTAssertEqual(model.coins, expected)
        XCTAssertEqual(model.coins, 925)
        XCTAssertEqual(model.totalStars, 90)
        XCTAssertEqual(model.paintingsFound, 3)
        XCTAssertNil(model.tutorialStep)
        XCTAssertEqual(model.currentLevel, 31)
        print("[SLURP] progress: scripted player levels 1-30 three stars = \(model.coins) coins (table: \(expected))")
    }

    func testReplayHardAndStars() {
        let clock = ProgressTestClock("2026-12-22 10:00")
        let model = ProgressTestKit.model(clock)
        model.skipTutorial()
        // After a skip, level 1 is a normal first win.
        let first = model.recordJourneyWin(level: 1, stars: 2, hard: false)
        XCTAssertEqual(first.coins, 20)
        XCTAssertTrue(first.isFirstWin)
        XCTAssertEqual(first.nextLevel, 2)
        let replay = model.recordJourneyWin(level: 1, stars: 3, hard: false)
        XCTAssertEqual(replay.coins, 5)
        XCTAssertFalse(replay.isFirstWin)
        XCTAssertNil(replay.nextLevel)
        XCTAssertEqual(model.stars(ofLevel: 1), 3)
        _ = model.recordJourneyWin(level: 1, stars: 1, hard: false)
        XCTAssertEqual(model.stars(ofLevel: 1), 3, "the best result is kept")
        XCTAssertEqual(model.stars(mistakes: 0), 3)
        XCTAssertEqual(model.stars(mistakes: 1), 2)
        XCTAssertEqual(model.stars(mistakes: 4), 1)

        // Double coins pays the same again, once.
        let before = model.coins
        XCTAssertEqual(model.doubleLastWin(), 5)
        XCTAssertEqual(model.doubleLastWin(), 0)
        XCTAssertEqual(model.coins, before + 5)

        winLevels(model, through: 9, stars: 1)
        let hard = model.recordJourneyWin(level: 10, stars: 1, hard: true)
        XCTAssertEqual(hard.coins, 10 + 5 + 25)
        XCTAssertEqual(hard.paintingFound, 0)
        XCTAssertEqual(hard.paintingProgress, 10)
    }

    func testHelpersPricesAndRefills() {
        let clock = ProgressTestClock("2026-12-22 10:00")
        let model = ProgressTestKit.model(clock)
        XCTAssertEqual(model.price(of: .hint), 60)
        XCTAssertEqual(model.price(of: .sticks), 120)
        XCTAssertEqual(model.price(of: .peek), 90)

        XCTAssertTrue(model.buyHelper(.hint))
        XCTAssertEqual(model.coins, 90)
        XCTAssertEqual(model.helperCount(.hint), 4)
        XCTAssertFalse(model.buyHelper(.sticks), "120 > 90 coins")
        XCTAssertEqual(model.coins, 90)
        XCTAssertTrue(model.buyHelper(.peek))
        XCTAssertEqual(model.coins, 0)

        XCTAssertFalse(model.grantHelperForAd(.sticks), "an ad gives one only when you have none")
        XCTAssertEqual(model.useHelper(.sticks, level: 4), .inventory)
        XCTAssertNil(model.useHelper(.sticks, level: 4), "none left: refill card")
        XCTAssertTrue(model.grantHelperForAd(.sticks))
        XCTAssertEqual(model.helperCount(.sticks), 1)
        XCTAssertEqual(model.grantFreeCoinsForAd(), 50)
        XCTAssertEqual(model.coins, 50)
    }

    func testReviveOncePerLevelFor90Coins() {
        let clock = ProgressTestClock("2026-12-22 10:00")
        let model = ProgressTestKit.model(clock)
        model.skipTutorial()
        model.beginPlay(.journey, level: 1)
        XCTAssertTrue(model.canRevive)
        XCTAssertEqual(model.revive(withCoins: true), 2)
        XCTAssertEqual(model.coins, 60)
        XCTAssertFalse(model.canRevive)
        XCTAssertNil(model.revive(withCoins: false))
        model.beginPlay(.journey, level: 1)   // Try again: a fresh level
        XCTAssertNil(model.revive(withCoins: true), "60 < 90 coins")
        XCTAssertEqual(model.revive(withCoins: false), 2, "by ad")
    }

    func testDailyGiftCycleTwiceAndClockBackwards() {
        let clock = ProgressTestClock("2026-12-22 10:00")
        let model = ProgressTestKit.model(clock)
        XCTAssertTrue(model.isGiftReady)
        XCTAssertEqual(model.claimGift(twice: false), .coins(40))
        XCTAssertNil(model.claimGift(twice: false), "once a day")
        XCTAssertEqual(model.coins, 190)

        clock.set("2026-12-23 08:00")
        model.refreshDay()
        XCTAssertEqual(model.claimGift(twice: true), .helper(.hint, 2))
        XCTAssertEqual(model.helperCount(.hint), 5)

        // The phone date set back a day gives nothing.
        clock.set("2026-12-22 12:00")
        model.refreshDay()
        XCTAssertFalse(model.isGiftReady)
        XCTAssertNil(model.claimGift(twice: false))

        var got: [ProgressGift] = [.coins(40), .helper(.hint, 2)]
        for day in 24...28 {
            clock.set("2026-12-\(day) 09:00")
            got.append(model.claimGift(twice: false)!)
        }
        XCTAssertEqual(got, [.coins(40), .helper(.hint, 2), .coins(80), .helper(.peek, 1), .coins(120),
                             .helper(.sticks, 1), .coins(250)])
        clock.set("2026-12-29 09:00")
        XCTAssertEqual(model.giftDayIndex, 0)
        XCTAssertEqual(model.claimGift(twice: false), .coins(40), "seven days, then from the start")
    }

    func testKitchenStarsAndCoins() {
        let clock = ProgressTestClock("2026-12-22 10:00")
        let model = ProgressTestKit.model(clock)
        XCTAssertNil(model.placeKitchenItem(), "no stars yet")
        winLevels(model, through: 2)   // tutorial: 3 + 3 stars
        XCTAssertEqual(model.kitchenStarsLeft, 6)
        let coins = model.coins
        XCTAssertEqual(model.placeKitchenItem(), 40)
        XCTAssertEqual(model.coins, coins + 40)
        XCTAssertEqual(model.kitchenStarsLeft, 0)
        XCTAssertEqual(model.nextKitchenItem?.id, "stool")
        winLevels(model, through: 5)   // 9 more stars
        XCTAssertEqual(model.placeKitchenItem(), 50)
        XCTAssertEqual(model.numbers.kitchen.reduce(0) { $0 + $1.stars }, 669)
        XCTAssertEqual((0..<12).map { model.kitchenCoins(index: $0) }.last, 150)
    }

    func testMidnightMenuCoins() {
        let clock = ProgressTestClock("2026-12-22 21:00")
        let model = ProgressTestKit.model(clock)
        winLevels(model, through: 9)
        XCTAssertFalse(model.isMidnightOpen)
        XCTAssertFalse(model.startMidnightRun(seed: 77))
        winLevels(model, through: 10)
        XCTAssertTrue(model.isMidnightOpen)
        XCTAssertTrue(model.startMidnightRun(seed: 77))
        XCTAssertEqual(model.midnightRun?.hearts, 3)
        XCTAssertEqual(model.midnightBoardSpec?.emptied, 0)
        XCTAssertEqual(model.midnightBoardSpec?.world, 1)

        let start = model.coins
        for bowl in 0..<3 {
            model.midnightSlurped(7)
            if bowl == 2 { model.midnightSlurped(2) }
            XCTAssertEqual(model.midnightBowlEmptied(heartsLeft: 2), 5)
        }
        XCTAssertEqual(model.midnightBoardSpec?.emptied, 3)
        XCTAssertEqual(model.midnightBoardSpec?.world, 4)
        XCTAssertEqual(model.midnightRun?.hearts, 2)
        // One continue per run.
        XCTAssertEqual(model.revive(withCoins: false), 2)
        XCTAssertFalse(model.canRevive)
        let result = model.endMidnightRun()
        XCTAssertEqual(result?.slurps, 23)
        XCTAssertEqual(result?.coinsDuringRun, 15)
        XCTAssertEqual(result?.coins, min(120, 4 * 3 + 23 / 5))
        XCTAssertEqual(result?.isNewBest, true)
        XCTAssertEqual(model.coins, start + 15 + 16)
        XCTAssertEqual(model.midnightBest, 23)
        XCTAssertNil(model.midnightRun)

        // The end pay is capped at 120.
        model.startMidnightRun(seed: 5)
        for _ in 0..<40 {
            model.midnightSlurped(20)
            model.midnightBowlEmptied(heartsLeft: 3)
        }
        XCTAssertEqual(model.endMidnightRun()?.coins, 120)
        XCTAssertEqual(model.midnightBest, 800)
    }

    func testPassDailyCoinsAndFreeHints() {
        let clock = ProgressTestClock("2026-12-22 10:00")
        let model = ProgressTestKit.model(clock)
        XCTAssertEqual(model.freeHintsLeft, 0)
        model.setEntitlements(pass: true, removeAds: false)
        XCTAssertTrue(model.hasNoForcedAds)
        XCTAssertEqual(model.coins, 200, "pass pays 50 coins on the day it starts")
        XCTAssertEqual(model.refreshDay(), 0, "once a day")
        XCTAssertEqual(model.freeHintsLeft, 3)
        XCTAssertEqual(model.helperBadge(.hint), 6)
        for _ in 0..<3 { XCTAssertEqual(model.useHelper(.hint, level: 5), .passFree) }
        XCTAssertEqual(model.useHelper(.hint, level: 5), .inventory)
        XCTAssertEqual(model.helperCount(.hint), 2)

        clock.set("2026-12-23 07:00")
        XCTAssertEqual(model.refreshDay(), 50)
        XCTAssertEqual(model.freeHintsLeft, 3)
        model.setEntitlements(pass: false, removeAds: true)
        XCTAssertTrue(model.hasNoForcedAds)
        XCTAssertEqual(model.freeHintsLeft, 0)
    }

    func testRemoteConfigOverlay() {
        var rules = EconomyRules()
        rules.startCoins = 400
        rules.hintCost = 75
        rules.dailyGiftCoins = [40, 0, 80, 0, 120, 0, 300]
        let numbers = ProgressNumbers(economy: rules)
        XCTAssertEqual(numbers.startCoins, 400)
        XCTAssertEqual(numbers.price(of: .hint), 75)
        XCTAssertEqual(numbers.gifts[6], .coins(300))
        XCTAssertEqual(numbers.gifts[1], .helper(.hint, 1), "a zero keeps the helper day")
        XCTAssertEqual(ProgressNumbers.design.startCoins, 150)
    }

    /// B-028: the Midnight continue count comes from ads.endlessContinuesPerRun, and hosted values apply without a relaunch.
    func testHostedValuesApplyDuringTheSession() {
        var ads = AdRules()
        XCTAssertEqual(ProgressNumbers(economy: EconomyRules(), ads: ads).midnightContinues, 1)
        ads.endlessContinuesPerRun = 0
        XCTAssertEqual(ProgressNumbers(economy: EconomyRules(), ads: ads).midnightContinues, 0)

        let clock = ProgressTestClock("2026-12-22 12:00")
        let model = ProgressTestKit.model(clock)
        XCTAssertEqual(model.price(of: .hint), ProgressNumbers.design.price(of: .hint))
        var rules = EconomyRules()
        rules.hintCost = 75
        model.setNumbers(ProgressNumbers(economy: rules))
        XCTAssertEqual(model.price(of: .hint), 75)
    }
}
