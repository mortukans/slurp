import XCTest

/// Save round-trip, killed app, migration of old blobs.
@MainActor
final class ProgressSaveTests: XCTestCase {

    func testEverythingSurvivesARestart() {
        let clock = ProgressTestClock("2026-12-22 10:00")
        let folder = ProgressTestKit.folder()
        do {
            let model = ProgressTestKit.model(clock, folder: folder)
            for level in 1...12 {
                _ = model.recordJourneyWin(level: level, stars: level == 7 ? 2 : 3, hard: level == 10)
            }
            model.markRuleCardSeen("topping")
            _ = model.claimGift(twice: false)
            _ = model.recordDailyWin(stars: 3, hard: false)
            _ = model.placeKitchenItem()
            model.grantFreeCoinsForAd()
            _ = model.equip(.hat, id: "hat_boater")
            model.setEntitlements(pass: false, removeAds: true)
            model.setGuideLine(false)
            model.startMidnightRun(seed: 99)
            model.midnightSlurped(9)
            model.midnightBowlEmptied(heartsLeft: 1)
            model.midnightSlurped(3)
            model.saveBoard(ProgressTestKit.state(left: 4, hearts: 1))
        }
        // No flush call here: the model writes after every change, so a "killed" app keeps it all.
        let again = ProgressTestKit.model(clock, folder: folder)
        XCTAssertEqual(again.highestLevelFinished, 12)
        XCTAssertEqual(again.stars(ofLevel: 7), 2)
        XCTAssertEqual(again.totalStars, 35)
        XCTAssertNil(again.ruleCard(forLevel: 12))
        XCTAssertFalse(again.isGiftReady)
        XCTAssertTrue(again.isDailyDone)
        XCTAssertEqual(again.dailyStreak, 1)
        XCTAssertEqual(again.kitchenPlaced, 1)
        XCTAssertEqual(again.chosenHat, "hat_boater")
        XCTAssertTrue(again.hasRemoveAds)
        XCTAssertFalse(again.showsGuideLine)
        XCTAssertEqual(again.midnightRun?.seed, 99)
        XCTAssertEqual(again.midnightRun?.bowlsEmptied, 1)
        XCTAssertEqual(again.midnightRun?.slurps, 12)
        XCTAssertEqual(again.midnightRun?.hearts, 1)
        XCTAssertEqual(again.openBoard?.mode, .midnight)
        XCTAssertEqual(again.openBoard?.state, ProgressTestKit.state(left: 4, hearts: 1))
        XCTAssertEqual(again.helperCount(.hint), 3, "start helpers are given once")
        XCTAssertEqual(again.coins, coinsAfterScript())
    }

    /// 150 start, tutorial 0 + 0 + 25, levels 4-12 first wins (7 has 2 stars, 10 is Hard), gift 40,
    /// daily 55, kitchen 40, free 50, hat -300, Midnight bowl 5.
    private func coinsAfterScript() -> Int {
        let levels = 9 * 25 - 5 + 25
        return 150 + 25 + levels + 40 + 55 + 40 + 50 - 300 + 5
    }

    func testOpenJourneyBoardComesBack() {
        let clock = ProgressTestClock("2026-12-22 10:00")
        let folder = ProgressTestKit.folder()
        do {
            let model = ProgressTestKit.model(clock, folder: folder)
            model.skipTutorial()
            model.beginPlay(.journey, level: 1)
            model.saveBoard(ProgressTestKit.state(left: 7))
            model.saveBoard(ProgressTestKit.state(left: 6, hearts: 2, mistakes: 1))
            XCTAssertEqual(model.revive(withCoins: false), 2)
        }
        let again = ProgressTestKit.model(clock, folder: folder)
        XCTAssertEqual(again.openBoard?.mode, .journey)
        XCTAssertEqual(again.openBoard?.level, 1)
        XCTAssertEqual(again.openBoard?.state?.left, 6)
        XCTAssertEqual(again.openBoard?.usedRevive, true)
        XCTAssertFalse(again.canRevive, "the revive was used before the app was killed")
        again.abandonBoard()
        XCTAssertNil(ProgressTestKit.model(clock, folder: folder).openBoard)
    }

    /// C01-02, C01-03: a lost board comes back lost; after the revive it comes back with the hearts.
    func testLostBoardAndReviveSurviveAKilledApp() {
        let clock = ProgressTestClock("2026-12-22 10:00")
        let folder = ProgressTestKit.folder()
        var lost = ProgressTestKit.state(left: 5, hearts: 0, mistakes: 3)
        lost.status = .lost
        do {
            let model = ProgressTestKit.model(clock, folder: folder)
            model.skipTutorial()
            model.beginPlay(.journey, level: 1)
            model.saveBoard(lost)
        }
        let back = ProgressTestKit.model(clock, folder: folder)
        XCTAssertEqual(back.openBoard?.state?.status, .lost)
        XCTAssertTrue(back.canRevive)
        XCTAssertEqual(back.revive(withCoins: true), 2)
        let again = ProgressTestKit.model(clock, folder: folder)
        XCTAssertEqual(again.openBoard?.state?.status, .play)
        XCTAssertEqual(again.openBoard?.state?.hearts, 2)
        XCTAssertFalse(again.canRevive)
        XCTAssertEqual(again.coins, 150 - 90)
    }

    func testSaveBlobIsVersionedAndRoundTrips() throws {
        var own = ProgressSave()
        own.bestStreak = 9
        own.ownedRims.append("ink")
        own.openBoard = ProgressOpenBoard(mode: .daily, level: 0, dayKey: "2026-12-22",
                                          state: ProgressTestKit.state(left: 3), usedRevive: false, trialSkin: nil)
        let blob = try XCTUnwrap(own.encoded())
        var data = SaveData()
        data.blobs[ProgressSave.key] = blob
        let back = ProgressSave.load(from: data)
        XCTAssertEqual(back, own)
        XCTAssertEqual(back.version, ProgressSave.currentVersion)
        let text = String(decoding: blob, as: UTF8.self)
        XCTAssertTrue(text.contains("\"version\":1"))
    }

    func testOldSlurpProgressBlobIsMigrated() {
        // The shape of SlurpProgress (app/Game/App) before this model.
        let legacy = """
        {"rim":"ink","ownedRims":["auto","lantern","ink"],"hat":"hat_leaf","ownedHats":["none","hat_toque","hat_leaf"],
         "kitchenPlaced":3,"seenRules":["topping"],"showsGuideLine":false,"shakesScreen":true,
         "openBoard":{"level":4,"usedRevive":false,"state":{"alive":[1],"left":1,"out":0,"top":[],"lid":[],"cool":[],"loose":[],"hearts":3,"mistakes":0,"status":"play"}}}
        """
        var data = SaveData()
        data.blobs[ProgressSave.legacyKey] = Data(legacy.utf8)
        let own = ProgressSave.load(from: data)
        XCTAssertEqual(own.version, ProgressSave.currentVersion)
        XCTAssertEqual(own.rim, "ink")
        XCTAssertEqual(own.ownedHats, ["none", "hat_toque", "hat_leaf"])
        XCTAssertEqual(own.kitchenPlaced, 3)
        XCTAssertEqual(own.seenRules, ["topping"])
        XCTAssertFalse(own.showsGuideLine)
        XCTAssertNil(own.openBoard, "the old board shape is dropped")
        XCTAssertFalse(own.startHelpersGiven)
    }

    func testMissingKeysGetDefaults() throws {
        let own = try JSONDecoder().decode(ProgressSave.self, from: Data("{\"version\":1,\"bestStreak\":4}".utf8))
        XCTAssertEqual(own.bestStreak, 4)
        XCTAssertEqual(own.rim, "auto")
        XCTAssertEqual(own.hat, "hat_toque")
        XCTAssertTrue(own.showsGuideLine)
        XCTAssertNil(own.midnightRun)
    }

    func testPurchasedCoinsFromEconomyAreSeen() async {
        let clock = ProgressTestClock("2026-12-22 10:00")
        let save = SaveStore(folder: ProgressTestKit.folder())
        let economy = Economy(save: save, config: RemoteConfig(hostedURL: nil), analytics: ConsoleAnalytics())
        let model = ProgressModel(save: save, now: { clock.date }, calendar: { clock.calendar })
        let start = model.coins
        XCTAssertTrue(economy.grantPurchasedCoins(500, transactionID: "t1"))
        await Task.yield()
        await Task.yield()
        XCTAssertEqual(model.coins, start + 500)
        XCTAssertTrue(model.buyHelper(.peek))
        XCTAssertEqual(save.data.coins, start + 500 - 90)
    }
}
