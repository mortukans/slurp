import StoreKitTest
import XCTest

// Second look, 2026-12-25. Rare moments made on purpose with the DEBUG launch arguments of DebugStandIns, and purchases
// in Apple's local test shop (Products.storekit). Every test fails when the behaviour is wrong.

/// A real full-screen page over the game as the ad, and an ad that comes late.
final class StandInAdTests: SlurpDriver {
    private func wait(_ seconds: Double, _ isTrue: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end { if isTrue() { return true }; pause(0.3) }
        return isTrue()
    }

    /// Double coins: the win panel is covered and comes back. No second round of stars, coins counted once.
    func testDoubleCoinsUnderAPage() {
        launch(["-screen", "win", "-adpage"])
        XCTAssertTrue(waitFor("win"))
        pause(3)
        XCTAssertEqual(readDbg()?.more["star"], 3)
        tapButton("Double coins")
        pause(3)
        screenshot("ad-page")
        XCTAssertTrue(wait(25) { readDbg().map { !$0.ad && $0.more["ads"] == 1 } ?? false }, "the page is gone")
        pause(5)
        XCTAssertEqual(readDbg()?.ov, "win")
        XCTAssertEqual(readDbg()?.more["star"], 3, "the stars do not sound again")
        XCTAssertFalse(button("Double coins").exists, "doubled once only")
    }

    /// The forced ad between the win and the panel; the player even goes Home during it.
    func testWinAdAndHomeUnderAPage() {
        launch(["-screen", "board", "-level", "87", "-adpage"])
        _ = play(until: 5, stopAfterTaps: 1)
        let before = readDbg()?.coins ?? -1
        let end = Date().addingTimeInterval(120)
        while Date() < end, let d = readDbg(), d.st == "play" { if let p = d.next { tap(p) }; pause(0.3) }
        XCTAssertTrue(wait(15) { readDbg()?.ad == true || readDbg() == nil }, "the ad comes")
        pause(2)
        XCUIDevice.shared.press(.home)
        pause(2)
        app.activate()
        XCTAssertTrue(waitFor("win", max: 25), "the win panel, not pause: \(readDbg()?.raw ?? "-")")
        pause(3)
        let d = readDbg()
        XCTAssertEqual(d?.more["ads"], 1)
        XCTAssertEqual(d?.more["star"], 3)
        XCTAssertEqual(d?.more["li"], 1)
        let paid = (d?.coins ?? -1) - before
        XCTAssertTrue([15, 20, 25, 40, 45, 50].contains(paid), "paid once: \(paid)")
        step("paid \(paid)")
        tapButton("Next")
        XCTAssertTrue(wait(15) { readDbg()?.ov != "win" })
    }

    /// Revive for a video: the same board goes on, awake.
    func testReviveUnderAPage() {
        launch(["-screen", "board", "-level", "26", "-adpage"])
        _ = play(until: 20, stopAfterTaps: 2)
        XCTAssertEqual(bonk(3), "fail")
        let left = readDbg()?.left
        tapButton("Get 2 hearts")
        XCTAssertTrue(wait(25) { readDbg().map { !$0.ad && $0.ov == "none" } ?? false }, "back on the board")
        pause(1.5)
        let d = readDbg()
        XCTAssertEqual(d?.hearts, 2)
        XCTAssertEqual(d?.left, left)
        XCTAssertEqual(d?.paused, false)
        _ = play(until: 10, stopAfterTaps: 1)
        pause(1.5)
        XCTAssertLessThan(readDbg()?.left ?? 99, left ?? 0, "the board takes taps")
    }

    /// The ad comes up only after the game has gone on: the next board waits under it, and it counts for the pause.
    func testLateAdPausesTheBoardAndCounts() {
        launch(["-screen", "board", "-level", "87", "-latead"])
        let end = Date().addingTimeInterval(120)
        while Date() < end, let d = readDbg(), d.st == "play" { if let p = d.next { tap(p) }; pause(0.3) }
        XCTAssertTrue(waitFor("win", max: 15))
        XCTAssertTrue(wait(20) { readDbg().map { $0.more["ads"] == 1 && !$0.ad } ?? false }, "the late ad came and went")
        XCTAssertEqual(readDbg()?.more["li"], 1, "it is on record")
        XCTAssertEqual(readDbg()?.ov, "win")
        tapButton("Next")
        XCTAssertTrue(wait(15) { readDbg().map { $0.st == "play" && !$0.paused } ?? false }, "the next board runs")
    }

    /// Next while the stars are still being counted (3 s apart here): the rest stays silent.
    func testStarSoundsStopAfterNext() {
        launch(["-screen", "win", "-slowstars"])
        XCTAssertTrue(waitFor("win"))
        tapButton("Next")
        XCTAssertTrue(wait(10) { readDbg().map { $0.ov != "win" } ?? false })
        let heard = readDbg()?.more["star"] ?? -1
        XCTAssertTrue((1...2).contains(heard), "left in the middle: \(heard)")
        pause(8)
        XCTAssertEqual(readDbg()?.more["star"], heard)
    }
}

/// Live app (Google's real consent form and test ads). The script installs the app fresh before each test.
final class StandInLiveTests: SlurpDriver {
    private func winLevel13() {
        launch(["-liveseed", "12"] + arguments, live: true)
        passSplash()
        tapButton("Play")
        pause(2)
        if play(until: 240) == "rule" { tapButton("Got it"); _ = play(until: 240) }
        XCTAssertTrue(waitFor("win", max: 20))
        pause(2)
    }
    private var arguments: [String] = []

    /// Google's form takes 20 s: the player waits about 5 s after Next, and the form does not come later over the board.
    func testSlowConsentFormDoesNotHoldThePlayer() {
        arguments = ["-slowconsent"]
        winLevel13()
        let start = Date()
        tapButton("Next")
        var waited = 99.0
        while Date().timeIntervalSince(start) < 40 {
            if let d = readDbg(), d.mode == "journey:14", d.st == "play" { waited = Date().timeIntervalSince(start); break }
            pause(0.3)
        }
        step("waited \(waited) s after Next")
        XCTAssertLessThan(waited, 18)
        XCTAssertEqual(readDbg()?.more["late"], 1, "the form really was too slow")
        pause(22)
        screenshot("slow-consent-after")
        let left = readDbg()?.left ?? 0
        _ = play(until: 10, stopAfterTaps: 1)
        pause(1.5)
        XCTAssertLessThan(readDbg()?.left ?? 99, left, "no form over the board")
    }

    private var trackingAlert: XCUIElement { springboard.alerts.firstMatch }

    /// Apple's question could not be asked right after the form: ads run, and it comes before the next chance.
    /// The first banner request fails: it is asked for again.
    func testMissedTrackingQuestionAndBannerComeAgain() {
        arguments = ["-missatt", "-bannerfail"]
        winLevel13()
        tapButton("Next")
        var didConsent = false
        let end = Date().addingTimeInterval(30)
        while Date() < end, !didConsent {
            let yes = app.webViews.descendants(matching: .any).matching(NSPredicate(format: "label == 'Consent'")).firstMatch
            if let snap = try? yes.snapshot(), app.frame.intersects(snap.frame), snap.frame.height > 1 {
                step("consent form: tap Consent")
                tap(CGPoint(x: snap.frame.midX, y: snap.frame.midY))
                didConsent = true
            }
            pause(1)
        }
        XCTAssertTrue(didConsent, "Google's form")
        pause(5)
        XCTAssertFalse(trackingAlert.exists, "missed on purpose")
        XCTAssertEqual(readDbg()?.mode, "journey:14")
        // Asked again after 30 s, when a panel closes or the next board opens.
        pause(34)
        step("banner: \(readDbg()?.raw ?? "-")")
        XCTAssertGreaterThan(readDbg()?.more["bnfail"] ?? 0, 0, "the first request failed")
        XCTAssertEqual(readDbg()?.more["bnok"], 0)
        tapButton("Pause")
        tapButton("Resume")
        let bannerEnd = Date().addingTimeInterval(20)
        while Date() < bannerEnd, (readDbg()?.more["bnok"] ?? 0) == 0 { pause(0.5) }
        step("banner: \(readDbg()?.raw ?? "-")")
        XCTAssertGreaterThan(readDbg()?.more["bnok"] ?? 0, 0, "asked again and loaded")
        screenshot("banner-after-failure")
        tapButton("Pause")
        tapButton("Go to map")
        pause(2)
        tapButton("Gift")
        tapButton("Take it twice")
        XCTAssertTrue(trackingAlert.waitForExistence(timeout: 15), "the question comes again")
        screenshot("tracking-again")
        handleInterruptions(adsToo: false)
    }
}

/// Apple's local test shop.
final class StandInShopTests: SlurpDriver {
    private var shop: SKTestSession!

    override func setUp() {
        super.setUp()
        shop = try? SKTestSession(configurationFileNamed: "Products")
        XCTAssertNotNil(shop)
        shop?.resetToDefaultState()
        shop?.disableDialogs = true
        shop?.clearTransactions()
        pause(1.5)
    }

    override func tearDown() {
        app.terminate()
        shop?.resetToDefaultState()
        shop?.clearTransactions()
        super.tearDown()
    }

    private func says(_ text: String, _ seconds: Double = 15) -> Bool {
        return app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch.waitForExistence(timeout: seconds)
    }

    private func hasCoins(_ count: Int, _ seconds: Double = 10) -> Bool {
        let any = NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", "\(count) coins", "\(count) coins")
        return app.descendants(matching: .any).matching(any).firstMatch.waitForExistence(timeout: seconds)
    }

    private func openShop(_ more: [String] = []) {
        // The test shop starts its transaction numbers again each time, so the app's list of delivered ones must be empty.
        // A launch argument stands in front of UserDefaults (key of Store.deliveryKey).
        launch(["-screen", "shop", "-coin_delivery_log", "empty"] + more)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Handful' AND label CONTAINS '1.99'")).firstMatch
            .waitForExistence(timeout: 20), "prices")
        XCTAssertTrue(hasCoins(1240))
    }

    /// Restore is under the last tile.
    private func tapRestore() {
        app.swipeUp()
        app.swipeUp()
        pause(1)
        screenshot("shop-bottom")
        XCTAssertTrue(button("Restore purchases").isHittable)
        tapButton("Restore purchases")
    }

    func testPurchaseAndWaitingForAParent() throws {
        openShop()
        tapButton("Handful")
        XCTAssertTrue(says("Thank you!") || hasCoins(1740))
        XCTAssertTrue(hasCoins(1740))
        shop.askToBuyEnabled = true
        tapButton("Big bowl")
        XCTAssertTrue(says("Waiting for approval"))
        XCTAssertTrue(hasCoins(1740))
        let waiting = try XCTUnwrap(shop.allTransactions().first { $0.pendingAskToBuyConfirmation })
        try shop.approveAskToBuyTransaction(identifier: waiting.identifier)
        XCTAssertTrue(hasCoins(3240), "approved later: paid once")
    }

    /// Paid, but Apple's receipt does not check out yet.
    @MainActor
    func testPaidButNotDelivered() async throws {
        openShop()
        try await shop.setSimulatedError(.verification(.invalidSignature), forAPI: .verification)
        tapButton("Handful")
        XCTAssertTrue(says("could not be delivered yet"))
        screenshot("shop-undelivered")
        pause(2)
        XCTAssertTrue(says("could not be delivered yet", 1), "long enough to read")
        XCTAssertTrue(hasCoins(1240), "nothing paid out")
        try await shop.setSimulatedError(nil, forAPI: .verification)
        tapRestore()
        let texts = app.staticTexts.allElementsBoundByIndex.prefix(4).map { $0.label }   // the short note is gone in 1.7 s
        step("says: " + texts.joined(separator: " | "))
        XCTAssertTrue(texts.contains("Purchases restored"), "the message told the player to do this")
        XCTAssertTrue(hasCoins(1740))
    }

    @MainActor
    func testRestoreWithoutInternet() async throws {
        openShop()
        try await shop.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .appStoreSync)
        tapRestore()
        XCTAssertTrue(says("could not be reached"))
        try await shop.setSimulatedError(nil, forAPI: .appStoreSync)
        pause(9)
        tapRestore()
        XCTAssertTrue(says("No earlier purchases found"))
    }

    /// iOS never answers: a minute later the shop sells again.
    func testPurchaseWithoutAnswer() {
        openShop(["-purchasehangs"])
        tapButton("Handful")
        pause(3)
        XCTAssertFalse(button("Handful").isEnabled, "busy")
        pause(62)
        XCTAssertTrue(button("Handful").isEnabled, "free again")
        tapButton("Handful")
        screenshot("shop-after-hang")
        step("says: " + app.staticTexts.allElementsBoundByIndex.prefix(12).map { $0.label }.joined(separator: " | "))
        let waiting = shop.allTransactions().map { "\($0.productIdentifier) \($0.state.rawValue) \($0.pendingAskToBuyConfirmation)" }
        step("test shop: \(waiting)")
        XCTAssertTrue(hasCoins(1740, 25))
    }
}
