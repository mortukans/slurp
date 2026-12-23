import XCTest

/// The ad moments of handoff/02_DESIGN/MONETIZATION.md played as whole sessions through AdPacer,
/// one test per row of the QA group "Ads" (handoff/01_PROMPTS/10-QA-AGENT.md, D1 to D20) where it is pure logic.
final class MoneyPacingTests: XCTestCase {

    /// A player on a clock. Ads take no time here; the history records them as AdDirector does.
    private struct Session {
        var now: TimeInterval = 2_000_000
        var history = AdHistory()
        var rules = AdRules()
        var isPass = false
        var hasRemoveAds = false
        var shown: [TimeInterval] = []

        func context(_ level: Int) -> AdContext {
            return AdContext(progressLevel: level, now: now, isPass: isPass, hasRemoveAds: hasRemoveAds)
        }

        /// Plays a level for `seconds` and asks at its end. Returns the decision; records the ad if it shows.
        @discardableResult
        mutating func end(_ trigger: AdTrigger, level: Int, after seconds: TimeInterval = 0) -> AdDecision {
            if seconds > 0 {
                history.recordPlay()
                now += seconds
            }
            let decision = AdPacer.interstitial(trigger: trigger, context: context(level), history: history, rules: rules)
            if decision.shouldShow {
                history.recordInterstitial(at: now)
                shown.append(now)
            }
            return decision
        }

        mutating func watchRewarded() {
            now += 30
            history.recordRewarded(at: now)
        }

        mutating func returnAfter(_ away: TimeInterval?, day: Int, level: Int) -> AdDecision {
            if let away = away { now += away }
            let decision = AdPacer.appOpen(
                awaySeconds: away, dayNumber: day, context: context(level), history: history, rules: rules)
            if decision.shouldShow {
                history.recordAppOpen(at: now)
                shown.append(now)
            }
            return decision
        }
    }

    // D1: levels 1 to 3 have no forced ad and no banner.
    func testD1NoForcedAdsOrBannerOnLevels1To3() {
        var session = Session()
        for level in 1...3 {
            XCTAssertEqual(session.end(.levelWon, level: level, after: 120), .skip(.goodwillLevels))
            XCTAssertEqual(session.end(.levelFailed, level: level, after: 120), .skip(.goodwillLevels))
            XCTAssertFalse(AdPacer.banner(context: session.context(level), rules: session.rules).shouldShow)
        }
        XCTAssertTrue(session.shown.isEmpty)
    }

    // D2 + D3: level 4 shows the first interstitial; level 5 within 60 s does not.
    func testD2D3FirstAdAtLevel4ThenSixtySeconds() {
        var session = Session()
        session.end(.levelWon, level: 3, after: 90)
        XCTAssertEqual(session.end(.levelWon, level: 4, after: 90), .show)
        XCTAssertEqual(session.end(.levelWon, level: 5, after: 59), .skip(.tooSoon))
        XCTAssertEqual(session.end(.levelWon, level: 6, after: 2), .show, "61 s after the last ad")
    }

    // D4: banner from level 6, its space from level 1; nothing for Pass or Remove Ads.
    func testD4BannerFromLevel6WithSpaceFromLevel1() {
        let rules = AdRules()
        for level in 1...5 {
            let context = AdContext(progressLevel: level, now: 0)
            XCTAssertEqual(AdPacer.banner(context: context, rules: rules), .skip(.belowBannerLevel))
        }
        XCTAssertTrue(AdPacer.banner(context: AdContext(progressLevel: 6, now: 0), rules: rules).shouldShow)
        XCTAssertTrue(AdPacer.reservesBannerSpace(isPass: false, hasRemoveAds: false))
        XCTAssertFalse(AdPacer.reservesBannerSpace(isPass: true, hasRemoveAds: false))
        XCTAssertFalse(AdPacer.reservesBannerSpace(isPass: false, hasRemoveAds: true))
        XCTAssertEqual(AdPacer.banner(context: AdContext(progressLevel: 40, now: 0, isPass: true), rules: rules), .skip(.pass))
        XCTAssertEqual(
            AdPacer.banner(context: AdContext(progressLevel: 40, now: 0, hasRemoveAds: true), rules: rules),
            .skip(.removeAds))
    }

    // D5: from level 15 every level over 40 s ends with an ad; shorter levels do not.
    func testD5DenseFromLevel15() {
        var session = Session()
        session.end(.levelWon, level: 15, after: 100)
        for level in 16...25 {
            XCTAssertEqual(session.end(.levelWon, level: level, after: 41), .show, "level \(level)")
        }
        var short = Session()
        short.end(.levelWon, level: 15, after: 100)
        XCTAssertEqual(short.end(.levelWon, level: 16, after: 30), .skip(.tooSoon))
        XCTAssertEqual(short.end(.levelWon, level: 17, after: 30), .show, "60 s since the last ad")
        // Levels 4 to 14 still need 60 s.
        var early = Session()
        early.end(.levelWon, level: 10, after: 100)
        XCTAssertEqual(early.end(.levelWon, level: 11, after: 45), .skip(.tooSoon))
    }

    // D6: a fail without revive follows the same rules (the shell asks on Try again or Map).
    func testD6FailWithoutReviveSameRules() {
        var session = Session()
        XCTAssertEqual(session.end(.levelFailed, level: 8, after: 70), .show)
        XCTAssertEqual(session.end(.levelFailed, level: 8, after: 30), .skip(.tooSoon))
        XCTAssertEqual(session.end(.levelRevived, level: 8, after: 300), .skip(.levelContinues))
    }

    // D7: fail, revive with a rewarded ad, win within 60 s: no interstitial, also where the dense gap is 40 s.
    func testD7NoInterstitialWithinSixtySecondsOfRewarded() {
        var session = Session()
        session.end(.levelWon, level: 20, after: 100)
        session.now += 200
        session.history.recordPlay()
        session.watchRewarded()
        XCTAssertEqual(session.end(.levelWon, level: 20, after: 50), .skip(.afterRewarded))
        XCTAssertEqual(session.end(.levelWon, level: 21, after: 11), .show)
    }

    // D8: fail and leave twice quickly without playing: never two ads in a row.
    func testD8NeverTwoInARow() {
        var session = Session()
        XCTAssertEqual(session.end(.levelFailed, level: 9, after: 80), .show)
        session.now += 500
        XCTAssertEqual(session.end(.levelFailed, level: 9), .skip(.twoInARow))
        // An app-open right after an interstitial without play is also blocked.
        XCTAssertEqual(session.returnAfter(5 * 3_600, day: 3, level: 9), .skip(.twoInARow))
    }

    // D9 + D10: Midnight Menu: no ad between bowls, one after the end, one continue per run.
    func testD9D10MidnightMenu() {
        var session = Session()
        session.end(.levelWon, level: 30, after: 100)
        for _ in 1...5 {
            XCTAssertEqual(session.end(.endlessBowlCleared, level: 30, after: 60), .skip(.betweenBowls))
        }
        XCTAssertEqual(session.end(.endlessGameOver, level: 30, after: 60), .show)
        let rules = AdRules()
        XCTAssertTrue(AdPacer.endlessContinue(usedThisRun: 0, rules: rules).shouldShow)
        XCTAssertEqual(AdPacer.endlessContinue(usedThisRun: 1, rules: rules), .skip(.continueLimit))
    }

    // D11: a cold start never shows an ad.
    func testD11NeverOnColdStart() {
        var session = Session()
        session.end(.levelWon, level: 50, after: 100)
        session.now += 10 * 3_600
        XCTAssertEqual(session.returnAfter(nil, day: 9, level: 50), .skip(.appLaunch))
        XCTAssertEqual(session.end(.appLaunch, level: 50), .skip(.appLaunch))
    }

    // D12 + D13: app-open after 4 h from day 2, at most once; not on day 1, not after 10 minutes.
    func testD12D13AppOpen() {
        var dayOne = Session()
        dayOne.end(.levelWon, level: 6, after: 100)
        XCTAssertEqual(dayOne.returnAfter(4 * 3_600 + 300, day: 1, level: 6), .skip(.tooEarlyInLife))

        var session = Session()
        session.end(.levelWon, level: 6, after: 100)
        session.history.recordPlay()
        XCTAssertEqual(session.returnAfter(10 * 60, day: 2, level: 6), .skip(.notAwayLongEnough))
        XCTAssertEqual(session.returnAfter(4 * 3_600 + 300, day: 2, level: 6), .show)
        XCTAssertEqual(session.returnAfter(4 * 3_600 + 300, day: 2, level: 6), .skip(.twoInARow), "at most once")
        // And no interstitial right after it either.
        XCTAssertEqual(session.end(.levelWon, level: 7), .skip(.twoInARow))
    }

    // D17: leaving pause or any mid-level moment never shows an ad.
    func testD17NeverMidLevelOrLeavingPause() {
        var session = Session()
        session.end(.levelWon, level: 40, after: 100)
        session.now += 1_000
        session.history.recordPlay()
        XCTAssertEqual(session.end(.pauseLeft, level: 41), .skip(.leavingPause))
        XCTAssertEqual(session.end(.midLevel, level: 41), .skip(.midLevel))
    }

    // D20: 30 minutes from level 15: never two full-screen ads closer than 40 s.
    func testD20ThirtyMinutesFromLevel15KeepsTheGap() {
        var session = Session()
        let lengths: [TimeInterval] = [25, 38, 52, 47, 33, 61, 29, 44, 70, 35]
        var level = 15
        var index = 0
        let start = session.now
        while session.now - start < 30 * 60 {
            session.end(.levelWon, level: level, after: lengths[index % lengths.count])
            level += 1
            index += 1
        }
        let gaps = zip(session.shown.dropFirst(), session.shown).map { $0 - $1 }
        XCTAssertTrue(gaps.allSatisfy { $0 >= 40 }, "gaps \(gaps)")
        XCTAssertLessThanOrEqual(session.shown.count, 30 * 60 / 40 + 1)
        XCTAssertGreaterThan(session.shown.count, 10)
    }

    // Pass and Remove Ads (QA E2, E5): no banner, interstitial or app-open; rewarded stays.
    func testPassAndRemoveAdsStopForcedAdsButNotRewarded() {
        for (pass, removeAds) in [(true, false), (false, true)] {
            var session = Session()
            session.isPass = pass
            session.hasRemoveAds = removeAds
            let reason: AdSkipReason = pass ? .pass : .removeAds
            XCTAssertEqual(session.end(.levelWon, level: 30, after: 300), .skip(reason))
            XCTAssertEqual(session.end(.endlessGameOver, level: 30, after: 300), .skip(reason))
            XCTAssertEqual(session.returnAfter(8 * 3_600, day: 5, level: 30), .skip(reason))
            XCTAssertEqual(AdPacer.banner(context: session.context(30), rules: session.rules), .skip(reason))
            XCTAssertTrue(AdPacer.rewarded(rules: session.rules).shouldShow)
            XCTAssertTrue(session.shown.isEmpty)
        }
    }

    // A subscription that ends brings ads back (QA E4).
    func testAdsComeBackWhenPassEnds() {
        var session = Session()
        session.isPass = true
        XCTAssertEqual(session.end(.levelWon, level: 20, after: 100), .skip(.pass))
        session.isPass = false
        XCTAssertEqual(session.end(.levelWon, level: 21, after: 100), .show)
    }

    // "If reviews complain about ads, the first step is {"ads": {"denseMinGapSeconds": 75}}".
    func testRemoteGapIsUsedAndBadValuesAreGuarded() {
        var session = Session()
        session.rules.denseMinGapSeconds = 75
        session.end(.levelWon, level: 20, after: 100)
        XCTAssertEqual(session.end(.levelWon, level: 21, after: 70), .skip(.tooSoon))
        XCTAssertEqual(session.end(.levelWon, level: 22, after: 6), .show)

        var bad = AdRules()
        bad.firstAdLevel = 0
        bad.minGapSeconds = 1
        bad.denseMinGapSeconds = 0
        bad.appOpenAwaySeconds = 5
        bad.bannerFromLevel = 0
        let safe = bad.sanitised()
        XCTAssertGreaterThanOrEqual(safe.firstAdLevel, 2)
        XCTAssertGreaterThanOrEqual(safe.minGapSeconds, 30)
        XCTAssertGreaterThanOrEqual(safe.denseMinGapSeconds, 30)
        XCTAssertGreaterThanOrEqual(safe.appOpenAwaySeconds, 1_800)
        XCTAssertGreaterThanOrEqual(safe.bannerFromLevel, 2)
    }

    // remote_config.json ships exactly the numbers of MONETIZATION.md "Every rule in one table".
    func testBundledRemoteConfigMatchesTheMoneyPlan() throws {
        let url = appFolder().appendingPathComponent("Resources/remote_config.json")
        let values = try JSONDecoder().decode(RemoteConfigValues.self, from: Data(contentsOf: url))
        let ads = values.ads
        XCTAssertEqual(ads, AdRules(), "code defaults and the bundled file must agree")
        XCTAssertEqual(ads.firstAdLevel, 4)
        XCTAssertEqual(ads.minGapSeconds, 60)
        XCTAssertEqual(ads.denseFromLevel, 15)
        XCTAssertEqual(ads.denseMinGapSeconds, 40)
        XCTAssertEqual(ads.afterRewardedGapSeconds, 60)
        XCTAssertEqual(ads.bannerFromLevel, 6)
        XCTAssertEqual(ads.appOpenAwaySeconds, 7_200, "2 hours: Google's app open ads run out after 4")
        XCTAssertEqual(ads.appOpenFromDay, 2)
        XCTAssertEqual(ads.endlessContinuesPerRun, 1)
        XCTAssertTrue(ads.rewardedEnabled && ads.interstitialsEnabled && ads.bannersEnabled && ads.appOpenEnabled)
        XCTAssertEqual(values.consentAfterLevel, 3)
        XCTAssertEqual(values.economy.passDailyCoins, 50)
        XCTAssertEqual(values.economy.passFreeHintsPerDay, 3)
        XCTAssertEqual(values.economy.coinPackSmall, ProductKind.coinsSmall.coinAmount)
        XCTAssertEqual(values.economy.coinPackMedium, ProductKind.coinsMedium.coinAmount)
        XCTAssertEqual(values.economy.coinPackLarge, ProductKind.coinsLarge.coinAmount)
        XCTAssertEqual(ads, ads.sanitised(), "the shipped values pass the guard unchanged")
    }

    private func appFolder() -> URL {
        return URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    }
}
