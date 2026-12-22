import XCTest

/// Unlock order: tutorial, levels, places, paintings, rule cards, Midnight Menu, rims and hats.
@MainActor
final class ProgressUnlockTests: XCTestCase {

    private func win(_ model: ProgressModel, through last: Int) {
        guard last > model.highestLevelFinished else { return }
        for level in (model.highestLevelFinished + 1)...last {
            model.beginPlay(.journey, level: level)
            _ = model.recordJourneyWin(level: level, stars: 3, hard: level % 10 == 0)
        }
    }

    func testTutorialSteps() {
        let model = ProgressTestKit.model(ProgressTestClock("2026-12-22 10:00"))
        XCTAssertEqual(model.tutorialStep, 1)
        XCTAssertNil(model.ruleCard(forLevel: 12), "no rule cards during the tutorial")
        let one = model.recordJourneyWin(level: 1, stars: 1, hard: false)
        XCTAssertFalse(one.showsWinPanel)
        XCTAssertEqual(one.nextTutorialStep, 2)
        XCTAssertEqual(one.stars, 3, "tutorial levels always give three stars")
        XCTAssertEqual(model.tutorialStep, 2)
        _ = model.recordJourneyWin(level: 2, stars: 3, hard: false)
        let three = model.recordJourneyWin(level: 3, stars: 3, hard: false)
        XCTAssertTrue(three.showsWinPanel)
        XCTAssertEqual(three.coins, 25)
        XCTAssertNil(three.nextLevel, "after the tutorial: the map")
        XCTAssertNil(model.tutorialStep)

        let skipper = ProgressTestKit.model(ProgressTestClock("2026-12-22 10:00"))
        skipper.skipTutorial()
        XCTAssertNil(skipper.tutorialStep)
        XCTAssertEqual(skipper.playLevel, 1)
    }

    func testLevelsPlacesAndPaintingsOpenInOrder() {
        let model = ProgressTestKit.model(ProgressTestClock("2026-12-22 10:00"))
        XCTAssertTrue(model.isLevelOpen(1))
        XCTAssertFalse(model.isLevelOpen(2))
        XCTAssertTrue(model.isWorldOpen(1))
        XCTAssertFalse(model.isWorldOpen(2))

        win(model, through: 49)
        XCTAssertFalse(model.isWorldOpen(2))
        XCTAssertEqual(model.paintingsFound, 4)
        model.beginPlay(.journey, level: 50)
        let fifty = model.recordJourneyWin(level: 50, stars: 3, hard: true)
        XCTAssertEqual(fifty.newWorld, 2)
        XCTAssertNil(fifty.nextLevel, "the end of a place goes to the map")
        XCTAssertEqual(fifty.paintingFound, 4)
        XCTAssertTrue(model.isWorldOpen(2))
        XCTAssertEqual(model.currentWorld, 2)
        XCTAssertTrue(model.isPaintingFound(4))
        XCTAssertFalse(model.isPaintingFound(5))

        win(model, through: 299)
        XCTAssertTrue(model.isWorldOpen(6))
        XCTAssertFalse(model.isJourneyDone)
        let last = model.recordJourneyWin(level: 300, stars: 3, hard: true)
        XCTAssertNil(last.newWorld)
        XCTAssertNil(last.nextLevel)
        XCTAssertTrue(model.isJourneyDone)
        XCTAssertEqual(model.currentLevel, 301)
        XCTAssertEqual(model.playLevel, 300)
        XCTAssertEqual(model.paintingsFound, 30)
        XCTAssertEqual(model.totalStars, 900)
        print("[SLURP] progress: 300 levels -> 6 places, 30 paintings, 900 stars, \(model.coins) coins")
    }

    func testRuleCardsShowOnceInLevelOrder() {
        let model = ProgressTestKit.model(ProgressTestClock("2026-12-22 10:00"))
        model.skipTutorial()
        var shown: [String] = []
        for level in 1...300 {
            if let card = model.ruleCard(forLevel: level) {
                shown.append(card)
                model.markRuleCardSeen(card)
            }
            XCTAssertNil(model.ruleCard(forLevel: level), "once only")
        }
        XCTAssertEqual(shown, ["topping", "egg", "two", "tie", "ice", "hot", "cloche"])
        // levels.json intro wins over the table.
        let other = ProgressTestKit.model(ProgressTestClock("2026-12-22 10:00"))
        other.skipTutorial()
        XCTAssertEqual(other.ruleCard(forLevel: 12, intro: "egg"), "egg")
        XCTAssertNil(other.ruleCard(forLevel: 13))
    }

    func testRimsAndHats() {
        let model = ProgressTestKit.model(ProgressTestClock("2026-12-22 10:00"))
        XCTAssertEqual(model.skinState(.rim, id: "auto"), .inUse)
        XCTAssertEqual(model.skinState(.rim, id: "lantern"), .owned)
        XCTAssertEqual(model.skinState(.rim, id: "nonna"), .level(51))
        XCTAssertEqual(model.skinState(.rim, id: "ink"), .price(400))
        XCTAssertEqual(model.skinState(.rim, id: "midnight"), .passOnly)
        XCTAssertEqual(model.skinState(.hat, id: "hat_toque"), .inUse)
        XCTAssertEqual(model.skinState(.hat, id: "hat_boater"), .price(300))
        XCTAssertEqual(model.skinState(.hat, id: "hat_crown"), .passOnly)
        XCTAssertEqual(model.rimId(forWorld: 3), "celadon", "Match the place")

        XCTAssertEqual(model.equip(.rim, id: "nonna"), .locked)
        XCTAssertEqual(model.equip(.rim, id: "ink"), .needsCoins(250))
        XCTAssertEqual(model.equip(.hat, id: "hat_crown"), .needsPass)
        XCTAssertEqual(model.equip(.hat, id: "hat_boater"), .needsCoins(150))

        // Wear it for one level (rewarded ad): only the next journey level.
        model.skipTutorial()
        model.startSkinTrial(.hat, id: "hat_shades")
        model.beginPlay(.journey, level: 1)
        XCTAssertEqual(model.hatInPlay, "hat_shades")
        _ = model.recordJourneyWin(level: 1, stars: 3, hard: false)
        model.beginPlay(.journey, level: 2)
        XCTAssertEqual(model.hatInPlay, "hat_toque")

        model.grantFreeCoinsForAd()
        model.grantFreeCoinsForAd()
        model.grantFreeCoinsForAd()   // 150 + 25 + 150 = 325
        XCTAssertEqual(model.equip(.hat, id: "hat_boater"), .bought(300))
        XCTAssertEqual(model.skinState(.hat, id: "hat_boater"), .inUse)
        XCTAssertEqual(model.equip(.hat, id: "none"), .equipped)
        XCTAssertEqual(model.equip(.hat, id: "hat_boater"), .equipped, "owned: no second payment")
        XCTAssertEqual(model.coins, 25)

        model.setEntitlements(pass: true, removeAds: false)
        XCTAssertEqual(model.equip(.rim, id: "midnight"), .equipped)
        XCTAssertEqual(model.rimId(forWorld: 1), "midnight")
        model.setEntitlements(pass: false, removeAds: false)
        XCTAssertEqual(model.chosenRim, "auto", "pass ended: back to Match the place")
        XCTAssertEqual(model.skinState(.rim, id: "midnight"), .passOnly)
    }

    func testPlaceRimsComeWithThePlaces() {
        let model = ProgressTestKit.model(ProgressTestClock("2026-12-22 10:00"))
        win(model, through: 50)
        XCTAssertEqual(model.skinState(.rim, id: "nonna"), .owned)
        XCTAssertEqual(model.skinState(.rim, id: "celadon"), .level(101))
        XCTAssertEqual(model.equip(.rim, id: "nonna"), .equipped)
        XCTAssertEqual(model.rimId(forWorld: 5), "nonna")
    }
}
