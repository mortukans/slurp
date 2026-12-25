import XCTest

// R01 review capture. Drives the Debug app with coordinate taps, read from the DEBUG-only readout "dbg.state"
// (app/Game/App/DebugReadout.swift, launch argument -uitest). Run by .github/workflows/review-capture.yml, which
// records the simulator screen around each test. Every step prints "[STEP <unix time>] text" for video/INDEX.md.
// "live" tests use the real save and AdMob test ads (no -preview); the others use -preview (mock ads, throw-away save).

struct Dbg {
    var raw = ""
    var mode = ""
    var st = ""
    var ov = ""
    var ad = false
    var hearts = 0
    var left = 0
    var next: CGPoint?
    var blocked: CGPoint?
    var fps = 0
    var mem = 0.0
    var coins = -1
    /// The SpriteKit scene stands still (a panel is open).
    var paused = false

    init?(_ label: String) {
        guard label.contains("st=") else { return nil }
        raw = label
        for part in label.split(separator: ";") {
            let kv = part.split(separator: "=", maxSplits: 1).map(String.init)
            guard kv.count == 2 else { continue }
            switch kv[0] {
            case "mode": mode = kv[1]
            case "st": st = kv[1]
            case "ov": ov = kv[1]
            case "c": coins = Int(kv[1]) ?? -1
            case "ad": ad = kv[1] == "1"
            case "pz": paused = kv[1] == "1"
            case "h": hearts = Int(kv[1]) ?? 0
            case "left": left = Int(kv[1]) ?? 0
            case "nx": next = Dbg.point(kv[1])
            case "bk": blocked = Dbg.point(kv[1])
            case "fps": fps = Int(kv[1]) ?? 0
            case "mem": mem = Double(kv[1]) ?? 0
            default: break
            }
        }
    }

    static func point(_ text: String) -> CGPoint? {
        let xy = text.split(separator: ",").compactMap { Double($0) }
        return xy.count == 2 ? CGPoint(x: xy[0], y: xy[1]) : nil
    }
}

class SlurpDriver: XCTestCase {
    var app = XCUIApplication()
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() {
        super.setUp()
        continueAfterFailure = true
    }

    // MARK: Logging

    func step(_ text: String) {
        print(String(format: "[STEP %.3f] ", Date().timeIntervalSince1970) + text)
    }

    func mark(_ text: String) {
        print("[MARK] \(text)")
        fflush(stdout)
    }

    func pause(_ seconds: Double) {
        Thread.sleep(forTimeInterval: seconds)
    }

    // MARK: Launch

    func launch(_ args: [String], live: Bool = false) {
        app = XCUIApplication()
        app.launchArguments = (live ? [] : ["-preview"]) + args + ["-uitest"]
        step("launch \(live ? "LIVE" : "preview") \(args.joined(separator: " "))")
        app.launch()
        pause(2)
    }

    /// Splash: tap anywhere.
    func passSplash() {
        pause(2.5)
        step("tap splash")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        pause(2)
    }

    // MARK: Reading the board

    func readDbg() -> Dbg? {
        let element = app.descendants(matching: .any).matching(identifier: "dbg.state").firstMatch
        guard element.exists else { return nil }
        return Dbg(element.label)
    }

    func tap(_ point: CGPoint) {
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: point.x, dy: point.y)).tap()
    }

    /// A button by its label: exact, then "label, ..." (GlossyButton with subtitle), then contains.
    func button(_ text: String) -> XCUIElement {
        let exact = app.buttons.matching(NSPredicate(format: "label ==[c] %@", text)).firstMatch
        if exact.exists { return exact }
        let starts = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", text)).firstMatch
        if starts.exists { return starts }
        return app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    @discardableResult
    func tapButton(_ text: String, wait: Double = 6, note: String? = nil) -> Bool {
        let end = Date().addingTimeInterval(wait)
        repeat {
            let b = button(text)
            if b.exists {
                step("tap button '\(text)'" + (note.map { " (\($0))" } ?? ""))
                if b.isHittable {
                    b.tap()
                } else {
                    b.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                }
                pause(1.2)
                return true
            }
            pause(0.4)
        } while Date() < end
        step("button '\(text)' NOT FOUND")
        return false
    }

    /// System alerts (tracking), the UMP consent form, and the close button of a full-screen ad.
    var consentTaps = 0
    /// Set by a test right before the moment the consent form can come (Next on level 3, a first rewarded tap).
    var consentExpected = false

    @discardableResult
    func handleInterruptions(adsToo: Bool) -> Bool {
        let alert = springboard.alerts.firstMatch
        if alert.exists {
            for label in ["Ask App Not to Track", "Don’t Allow", "Don't Allow", "OK"] where alert.buttons[label].firstMatch.exists {
                step("system alert '\(alert.label)': tap '\(label)'")
                // iOS 27 lists the button twice in the alert; tap the first one by position.
                let f = alert.buttons[label].firstMatch.frame
                springboard.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY)).tap()
                pause(1)
                return true
            }
        }
        // The UMP form is a web view: its buttons may show up as buttons, links or plain elements, and only
        // after the page finished loading. Search every element type by label, web views first.
        // The form shows once per install. After a few taps it is gone, but its hidden web view can stay in the
        // accessibility tree; stop looking then, or the test taps a ghost forever.
        // Only where the form can really come (a hidden copy of the form is in the tree from launch on).
        if consentTaps >= 3 || !consentExpected { return false }
        let screen = app.frame
        let consentLabels = ["Do not consent", "Don't consent", "Do Not Consent", "Do not Consent"]
        let consentPredicate = NSPredicate(format: "label IN %@", consentLabels)
        for root in [app.webViews.firstMatch, app as XCUIElement] where root.exists {
            let b = root.descendants(matching: .any).matching(consentPredicate).firstMatch
            // The form can close between the query and the tap: one snapshot (it throws instead of failing the test),
            // then a tap on that point.
            guard let snap = try? b.snapshot() else { continue }
            let f = snap.frame
            if screen.intersects(f) && f.width > 1 && f.height > 1 {
                consentTaps += 1
                step("consent form: tap 'Do not consent' (\(consentTaps))")
                tap(CGPoint(x: f.midX, y: f.midY))
                pause(1.5)
                return true
            }
        }
        if app.webViews.firstMatch.exists, screen.intersects(app.webViews.firstMatch.frame),
           app.webViews.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'asks for your consent'")).firstMatch.exists {
            // Fallback: the form is on screen but the button is not exposed; tap the second blue button by position.
            let f = app.webViews.firstMatch.frame
            consentTaps += 1
            step("consent form: button not exposed, tap 'Do not consent' by position (\(consentTaps))")
            tap(CGPoint(x: f.midX, y: f.minY + f.height * 0.885))
            pause(1.5)
            return true
        }
        if adsToo {
            // Never our own "Close"/"Skip" buttons: this runs only while the readout says an ad is on (or is hidden by one).
            let predicate = NSPredicate(format: "label CONTAINS[c] 'close ad' OR label CONTAINS[c] 'close advertisement' OR identifier CONTAINS[c] 'close' OR label CONTAINS[c] 'skip ad' OR label CONTAINS[c] 'skip video'")
            let close = app.buttons.matching(predicate).firstMatch
            if close.exists {
                step("full-screen ad: tap '\(close.label)'")
                close.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                pause(1.5)
                return true
            }
        }
        return false
    }

    /// Waits while a full-screen ad shows (live AdMob test ad or the -preview stand-in) and closes it when it can.
    func waitThroughAd(max seconds: Double = 70) {
        let end = Date().addingTimeInterval(seconds)
        var lastCornerTap = Date()
        var said = false
        while Date() < end {
            if app.state != .runningForeground {
                step("app not in foreground (state \(app.state.rawValue)): activate")
                app.activate()
                pause(2)
            }
            let d = readDbg()
            if let d = d, !d.ad, d.ov != "waiting" { return }
            if let d = d, !d.ad {
                // Between the end of a board and its panel (or the next tutorial step): no ad on screen,
                // but Google's consent form or Apple's tracking alert may be up (they don't count as an ad).
                if handleInterruptions(adsToo: false) { continue }
                pause(0.4)
                continue
            }
            if !said {
                step("full-screen ad on screen")
                said = true
            }
            if handleInterruptions(adsToo: true) { continue }
            if Date().timeIntervalSince(lastCornerTap) > 32 {
                // Test ads put their close button in a corner; try both once the ad had its time.
                step("ad still open after 30 s: tap top corners")
                tap(CGPoint(x: 30, y: 70))
                pause(1)
                tap(CGPoint(x: app.frame.width - 30, y: 70))
                lastCornerTap = Date()
            }
            pause(1)
        }
        step("ad wait timed out")
    }

    /// Taps the free noodle the readout names until a panel opens (win, fail, rule, ...) or time runs out.
    /// Returns the panel ("win", "fail", "rule", "midnightover", ...) or "timeout".
    @discardableResult
    func play(until seconds: Double = 120, gap: Double = 0.35, live: Bool = false, stopAfterTaps: Int? = nil,
              untilLeft: Int? = nil) -> String {
        let end = Date().addingTimeInterval(seconds)
        var taps = 0
        var missing = 0
        while Date() < end {
            guard let d = readDbg() else {
                missing += 1
                if handleInterruptions(adsToo: live) { continue }
                if missing > 40 { return "nodbg" }
                pause(0.5)
                continue
            }
            missing = 0
            // Google's consent form / Apple's tracking alert sit on top of the board while the readout still answers.
            if live, handleInterruptions(adsToo: false) { continue }
            if d.ad || d.ov == "waiting" {
                waitThroughAd()
                continue
            }
            if d.ov != "none" { return d.ov }
            if let limit = untilLeft, d.st == "play", d.left <= limit { return "left" }
            if d.st == "play", let p = d.next {
                tap(p)
                taps += 1
                if let limit = stopAfterTaps, taps >= limit { return "stopped" }
                pause(gap)
            } else {
                pause(0.3)
            }
        }
        return "timeout"
    }

    /// Bumps blocked noodles `count` times (a heart each), or stops when a panel opens.
    func bonk(_ count: Int) -> String {
        var done = 0
        var tries = 0
        while done < count, tries < 40 {
            tries += 1
            guard let d = readDbg() else { pause(0.5); continue }
            if d.ov != "none" { return d.ov }
            if d.st == "play", let p = d.blocked {
                step("bonk: tap blocked noodle (hearts \(d.hearts))")
                tap(p)
                done += 1
                pause(1.2)
            } else if d.st == "play", let p = d.next {
                // Nothing blocked right now: slurp one to change the board.
                tap(p)
                pause(0.6)
            } else {
                pause(0.4)
            }
        }
        pause(1.5)
        return readDbg()?.ov ?? "nodbg"
    }

    func waitFor(_ overlay: String, max seconds: Double = 20) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            if let d = readDbg(), d.ov == overlay { return true }
            pause(0.5)
        }
        return false
    }

    /// Plays a journey level from its start: rule card (Got it), solve, win panel. Returns the final panel.
    @discardableResult
    func playLevel(_ label: String, live: Bool, double: Bool = false, next: Bool = true) -> String {
        step("\(label): start")
        var result = play(until: 240, live: live)
        if result == "rule" {
            pause(2.5)
            step("\(label): rule card")
            tapButton("Got it")
            result = play(until: 240, live: live)
        }
        step("\(label): ended with panel '\(result)'")
        if result == "win" {
            pause(2.5)
            if double {
                if tapButton("Double coins", wait: 3, note: "rewarded ad") {
                    waitThroughAd(max: 90)
                    pause(2)
                }
            }
            if next {
                tapButton("Next")
                pause(1.5)
            }
        }
        return result
    }

    func screenshot(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(data: shot.pngRepresentation, uniformTypeIdentifier: "public.png")
        attachment.name = "shot-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
        step("screenshot \(name)")
    }

    func perf(_ tag: String) {
        if let d = readDbg() {
            print("[PERF] \(tag) fps=\(d.fps) memMB=\(d.mem) mode=\(d.mode) st=\(d.st) left=\(d.left)")
        } else {
            print("[PERF] \(tag) readout not visible")
        }
    }
}

final class RecordTests: SlurpDriver {
    // 01: fresh install (the workflow uninstalls first), splash, tutorial levels 1-3, the map.
    func test01FirstStart() {
        launch([], live: true)
        passSplash()
        for stepNumber in 1...3 {
            step("tutorial step \(stepNumber)")
            pause(2.5)
            let result = play(until: 120, gap: 1.0, live: true)
            step("tutorial step \(stepNumber) ended: \(result)")
            if result == "win" { break }
        }
        pause(3)
        consentExpected = true
        tapButton("Next", note: "after tutorial")
        for _ in 0..<8 { if !handleInterruptions(adsToo: false) { pause(1) } }
        step("map after tutorial")
        pause(3)
    }

    // 02 + ads log: levels 4-20 in a row (live AdMob test ads), then level 2 again from the map.
    // The workflow stops the 02 recording at the "[MARK] end-02" line (after level 8).
    func test02LiveAdsRun() {
        launch([], live: true)
        passSplash()
        step("map")
        pause(2)
        tapButton("Play")
        // A fresh install starts with the tutorial (levels 1-3); the consent questions come after Next on level 3,
        // then the map. Play those first, so "level 4" below is really level 4.
        var tutorialRounds = 0
        while tutorialRounds < 6, let d = readDbg(), d.mode.hasPrefix("tutorial") {
            tutorialRounds += 1
            if tutorialRounds == 1 { step("CLIP-B-009-START tutorial, then consent after level 3") }
            consentExpected = true
            playLevel("tutorial \(d.mode)", live: true)
            for _ in 0..<6 { if !handleInterruptions(adsToo: false) { pause(1) } }
        }
        for level in 4...20 {
            ensureBoard(live: true)
            playLevel("level \(level)", live: true, double: level == 5)
            if level == 5 { step("CLIP-B-009-END after level 5") }
            if level == 8 {
                pause(3)
                mark("end-02")
            }
        }
        // Level 21 is open now: leave it from pause, find level 2 on the map, play it again.
        pause(2)
        tapButton("Pause")
        tapButton("Go to map")
        pause(2)
        if findMapLevel(2) {
            pause(2)
            playLevel("replay level 2", live: true, next: false)
            pause(3)
        } else {
            step("replay level 2: level 2 NOT FOUND on the map")
        }
        mark("end-adslog")
    }

    /// After Next the app may show the map (after the tutorial, or after the consent form): tap Play there.
    func ensureBoard(live: Bool) {
        let start = Date()
        var cornerTaps = 0
        while Date().timeIntervalSince(start) < 60 {
            if readDbg() != nil { return }
            if handleInterruptions(adsToo: live) { continue }
            if tapButton("Play", wait: 3) { pause(2); continue }
            // The AdMob test interstitial's close button (top right, about 366,71 pt on a 390 pt phone) has no
            // label the queries find. Tap it once the ad had a few seconds.
            if live, Date().timeIntervalSince(start) > 6, cornerTaps < 4 {
                cornerTaps += 1
                step("full-screen ad: tap its close button (top right corner)")
                tap(CGPoint(x: app.frame.width - 24, y: 71))
                pause(2)
                continue
            }
            pause(1)
        }
        // Seen on the iOS 27.3 simulator: the AdMob test interstitial's countdown froze at about 95% and its close
        // button never came. Keep proof, then restart the app so the run can go on.
        stuckAds += 1
        step("no board for 60 s: a full-screen ad seems stuck (close button never came): screenshot, restart the app")
        screenshot("stuck-ad-\(stuckAds)")
        app.terminate()
        pause(2)
        app.launch()
        passSplash()
        pause(2)
        _ = tapButton("Play", wait: 4)
        pause(2)
    }
    var stuckAds = 0

    func findMapLevel(_ level: Int) -> Bool {
        let predicate = NSPredicate(format: "label BEGINSWITH %@", "Level \(level),")
        let scroll = app.scrollViews.firstMatch
        for direction in [true, false] {
            for _ in 0..<30 {
                let b = app.buttons.matching(predicate).firstMatch
                if b.exists, b.isHittable {
                    step("map: tap level \(level)")
                    b.tap()
                    pause(1.5)
                    // Some maps open a sheet with Play.
                    if readDbg() == nil { tapButton("Play", wait: 2) }
                    return true
                }
                if direction { scroll.swipeDown(velocity: .fast) } else { scroll.swipeUp(velocity: .fast) }
            }
        }
        return false
    }

    // 03: the first level of each new rule, its rule card, then the board to a win.
    func test03NewRules() {
        for level in [12, 23, 52, 102, 152, 202, 252] {
            launch(["-level", "\(level)"])
            pause(1)
            playLevel("rule level \(level)", live: false, next: false)
            pause(2)
            app.terminate()
        }
    }

    // 04: a hard late level from start to the end.
    func test04HardLevel() {
        launch(["-level", "240"])
        pause(2)
        let result = playLevel("hard level 240", live: false, next: false)
        step("level 240: \(result)")
        pause(4)
    }

    // 05: fail, revive with the (mock) ad, fail again, try again.
    func test05FailAndRevive() {
        launch(["-screen", "board", "-level", "36"])
        pause(2)
        play(until: 60, stopAfterTaps: 2)
        var result = bonk(3)
        step("first fail: \(result)")
        pause(2.5)
        if tapButton("Watch an ad", wait: 3) || tapButton("Get 2 hearts", wait: 3) {
            waitThroughAd(max: 20)
        }
        pause(2)
        result = bonk(3)
        step("second fail: \(result)")
        pause(3)
        tapButton("Try again")
        pause(2)
        play(until: 30, stopAfterTaps: 4)
        pause(2)
    }

    // 06: Daily Bowl played to the end, Midnight Menu run to game over.
    func test06Modes() {
        launch(["-screen", "map"])
        pause(2)
        tapButton("Daily Bowl")
        pause(2.5)
        tapButton("Play today")
        let daily = play(until: 180)
        step("daily ended: \(daily)")
        pause(3)
        if daily == "win" { tapButton("Next") }
        pause(3)
        tapButton("Close", wait: 3)
        pause(1)
        tapButton("Midnight")
        pause(2.5)
        tapButton("Start")
        // One bowl cleared, then mistakes until the run ends.
        let end = Date().addingTimeInterval(60)
        var firstBowl = true
        while Date() < end, firstBowl {
            if let d = readDbg(), d.mode.hasPrefix("midnight:"), d.mode != "midnight:1" { firstBowl = false; break }
            play(until: 3)
        }
        step("midnight: bowl 2 reached = \(!firstBowl)")
        pause(1)
        var result = bonk(3)
        step("midnight after 3 bonks: \(result)")
        if result == "fail" {
            pause(2.5)
            tapButton("Map", note: "no continue")
            _ = waitFor("midnightover", max: 20)
        } else if result == "none" || result == "nodbg" {
            result = bonk(3)
        }
        pause(5)
        step("midnight over panel")
        pause(3)
    }

    // 07: every button of the menus and pages, and back.
    func test07AllMenus() {
        launch(["-screen", "map"])
        pause(2)
        for side in ["Daily Bowl", "Midnight", "Gift"] {
            if tapButton(side) { pause(2); tapButton("Close", wait: 3); pause(1) }
        }
        if tapButton("No ads") { pause(2.5); tapButton("Close", wait: 3); pause(1) }
        // Tabs
        tapButton("Shop")
        pause(2)
        app.swipeUp()
        pause(1.5)
        app.swipeDown()
        tapButton("See the pass", wait: 3)
        pause(2.5)
        tapButton("Close", wait: 3)
        pause(1)
        tapButton("Bowls")
        pause(2)
        for tab in ["Rims", "Udo", "Paintings"] { tapButton(tab, wait: 3); pause(2) }
        tapButton("Kitchen")
        pause(2.5)
        tapButton("Put it up", wait: 3)
        pause(2)
        tapButton("Settings")
        pause(2)
        for toggle in ["Sound", "Music", "Vibration"] { tapButton(toggle, wait: 2); pause(0.8); tapButton(toggle, wait: 2); pause(0.8) }
        tapButton("How to play", wait: 3)
        pause(2.5)
        tapButton("Close", wait: 3)
        app.swipeUp()
        pause(1.5)
        app.swipeDown()
        tapButton("Journey")
        pause(2)
        tapButton("Play")
        pause(3)
        tapButton("Pause")
        pause(2)
        tapButton("Resume")
        pause(1.5)
        tapButton("Pause")
        pause(1)
        tapButton("Start again")
        pause(2.5)
        tapButton("Pause")
        pause(1)
        tapButton("Go to map")
        pause(3)
    }

    // 08: double taps, taps during animations, leaving mid-level, background and back, force quit and reopen.
    func test08Stress() {
        launch([], live: true)
        passSplash()
        tapButton("Play")
        pause(2)
        if readDbg()?.ov == "rule" { tapButton("Got it") }
        // Double taps on free noodles and taps while they fly.
        for _ in 0..<3 {
            if let d = readDbg(), let p = d.next {
                step("double tap free noodle")
                app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: p.x, dy: p.y)).doubleTap()
                pause(0.15)
                if let d2 = readDbg(), let p2 = d2.next {
                    step("tap during slurp animation")
                    tap(p2)
                }
                pause(0.8)
            }
        }
        step("double tap on Pause")
        let pauseButton = button("Pause")
        if pauseButton.exists { pauseButton.doubleTap() }
        pause(2)
        tapButton("Resume")
        pause(1)
        // Leave mid-level and come back.
        tapButton("Pause")
        tapButton("Go to map")
        pause(2)
        tapButton("Play")
        pause(2)
        play(until: 20, stopAfterTaps: 2)
        step("app to background (home)")
        XCUIDevice.shared.press(.home)
        pause(5)
        step("app back to foreground")
        app.activate()
        pause(3)
        tapButton("Resume", wait: 3)
        play(until: 20, stopAfterTaps: 2)
        step("force quit (terminate)")
        app.terminate()
        pause(3)
        step("reopen")
        app.launch()
        passSplash()
        pause(3)
        step("after reopen: board should come back")
        play(until: 20, stopAfterTaps: 3)
        // Double tap on Next of the win panel.
        let result = play(until: 120)
        if result == "win" {
            pause(2.5)
            step("double tap on Next")
            let next = button("Next")
            if next.exists { next.doubleTap() }
            pause(3)
        }
        if let d = readDbg(), d.ov == "rule" { tapButton("Got it") }
        pause(3)
    }
}

final class CaptureTests: SlurpDriver {
    /// A noodle halfway out and a bonk, captured with XCUIScreen (attachments, exported by the workflow).
    func testHalfwayAndBonk() {
        launch(["-screen", "board", "-level", "26"])
        pause(4)
        if let d = readDbg(), let p = d.next {
            tap(p)
            pause(0.22)
            screenshot("noodle-halfway-out")
        }
        pause(2)
        if let d = readDbg(), let p = d.blocked {
            tap(p)
            pause(0.12)
            screenshot("bonk")
            pause(0.25)
            screenshot("bonk-after")
        }
        pause(1.5)
        // The hint helper, peek, chopsticks (with their counts as they are).
        for helper in ["Hint", "Peek"] {
            if tapButton(helper, wait: 2) {
                pause(1.0)
                screenshot("helper-\(helper.lowercased())")
                pause(1)
            }
        }
        if tapButton("Chopsticks", wait: 2) {
            pause(0.8)
            screenshot("helper-chopsticks")
        }
        // Three bonks: the fail panel after a real fail (not the preset).
        _ = bonk(3)
        pause(2)
        screenshot("fail-real")
    }

    /// The win panel after a real win, and the tutorial step 2 / 3.
    func testRealWinAndTutorial() {
        launch(["-screen", "board", "-level", "2"])
        pause(3)
        let result = play(until: 90)
        if result == "win" {
            pause(3)
            screenshot("win-real")
        }
        launch(["-screen", "tutorial"])
        pause(3)
        play(until: 40, gap: 1.0)
        pause(3)
        screenshot("tutorial-step-2")
    }
}

final class PerfTests: SlurpDriver {
    private func launchMetric(level: Int) {
        let target = XCUIApplication()
        target.launchArguments = ["-preview", "-screen", "board", "-level", "\(level)"]
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        print("[PERF] launch metric for level \(level) (cold launch to responsive, simulator)")
        measure(metrics: [XCTApplicationLaunchMetric(waitUntilResponsive: true)], options: options) {
            target.launch()
        }
        target.terminate()
    }

    private func sample(level: Int) {
        launch(["-screen", "board", "-level", "\(level)"])
        let start = Date()
        perf("level=\(level) t=0")
        // Play for 20 s, sampling every ~4 s.
        var nextSample = 4.0
        while Date().timeIntervalSince(start) < 20 {
            let result = play(until: 1.5, gap: 0.3)
            if result != "timeout" && result != "stopped" { break }
            let t = Date().timeIntervalSince(start)
            if t >= nextSample {
                perf(String(format: "level=%d t=%.0f", level, t))
                nextSample += 4
            }
        }
        perf("level=\(level) end")
    }

    /// Lag on full bowls: 10 s idle on level 300, then taps as fast as the readout allows (many noodles in the air),
    /// logging the board's own frame rate (sfps) and its longest frame (worst, ms) about every second.
    func testPerfStress300() {
        launch(["-screen", "board", "-level", "300"])
        pause(3)
        let idleEnd = Date().addingTimeInterval(10)
        while Date() < idleEnd {
            if let d = readDbg() { print("[PERF] stress300 idle \(d.raw)") }
            pause(1)
        }
        var lastLog = Date()
        let end = Date().addingTimeInterval(25)
        while Date() < end {
            guard let d = readDbg() else { pause(0.2); continue }
            if d.ov != "none" || d.st != "play" { print("[PERF] stress300 end \(d.raw)"); break }
            if let p = d.next { tap(p) }
            if Date().timeIntervalSince(lastLog) > 1 {
                print("[PERF] stress300 taps \(d.raw)")
                lastLog = Date()
            }
            pause(0.05)
        }
    }

    func testPerfLevel001() { launchMetric(level: 1); sample(level: 1) }
    func testPerfLevel140() { launchMetric(level: 140); sample(level: 140) }
    func testPerfLevel300() { launchMetric(level: 300); sample(level: 300) }

    /// Midnight Menu played without mistakes for 5 minutes; fps and memory every 15 s.
    func testPerfMidnight5Min() {
        launch(["-screen", "midnightplay"])
        let start = Date()
        var nextSample = 0.0
        while Date().timeIntervalSince(start) < 300 {
            let result = play(until: 2, gap: 0.3)
            let t = Date().timeIntervalSince(start)
            if t >= nextSample {
                perf(String(format: "midnight t=%.0f", t))
                nextSample += 15
            }
            if result == "fail" || result == "midnightover" {
                print("[PERF] midnight run ended early at t=\(Int(t)) with \(result)")
                break
            }
        }
        perf("midnight t=300 end")
    }
}

final class AdsLogPreviewTests: SlurpDriver {
    /// Backup ads log with the -preview mock ads (1 s stand-in), fresh save: levels 1-20, then level 2 again.
    func testAdsLogPreview() {
        launch(["-level", "1", "-noseed"])
        for level in 1...20 {
            playLevel("preview level \(level)", live: false)
        }
        pause(2)
        tapButton("Pause")
        tapButton("Go to map")
        pause(2)
        let predicate = NSPredicate(format: "label BEGINSWITH %@", "Level 2,")
        let scroll = app.scrollViews.firstMatch
        var found = false
        for direction in [true, false] where !found {
            for _ in 0..<30 {
                let b = app.buttons.matching(predicate).firstMatch
                if b.exists, b.isHittable {
                    b.tap()
                    found = true
                    break
                }
                if direction { scroll.swipeDown(velocity: .fast) } else { scroll.swipeUp(velocity: .fast) }
            }
        }
        if found {
            pause(1.5)
            if readDbg() == nil { tapButton("Play", wait: 2) }
            playLevel("preview replay level 2", live: false, next: false)
        } else {
            step("preview replay level 2: NOT FOUND on the map")
        }
        mark("end-adslog-preview")
    }
}

/// One short recording per bug of docs BUGS.md (R01). Each prints "CLIP-START" a few seconds before the bug moment;
/// the workflow cuts video/B-xxx.mp4 from 3 s before that line. Nothing here fixes anything.
final class BugTests: SlurpDriver {
    func waitPlay(_ seconds: Double = 15) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            if let d = readDbg() {
                if d.ov == "rule" { tapButton("Got it"); continue }
                if d.st == "play", d.ov == "none", d.next != nil { return }
            } else {
                handleInterruptions(adsToo: false)
            }
            pause(0.5)
        }
    }

    /// Live app on a fresh journey board: leaves a board that came back after a relaunch, then Play on the map.
    /// C01 retest: live save seeded to level 12 finished (`-liveseed 12`, DEBUG), so the board is level 13: it costs
    /// hearts (levels 1-5 are safe by design) and Midnight Menu is open.
    func freshLiveBoard(seed: Int = 12) {
        launch(["-liveseed", "\(seed)"], live: true)
        passSplash()
        pause(2)
        if readDbg() != nil {
            step("a board came back after launch: leave it from pause")
            tapButton("Pause")
            tapButton("Go to map")
            pause(2)
        }
        tapButton("Play")
        pause(2)
        waitPlay()
    }

    /// Slurps until the bowl is empty (the last tap), returns at once.
    func finishBoard() {
        let end = Date().addingTimeInterval(60)
        while Date() < end {
            guard let d = readDbg() else { pause(0.3); continue }
            if d.st != "play" || d.ov != "none" { return }
            if let p = d.next { tap(p); pause(0.25) } else { pause(0.2) }
        }
    }

    func relaunchAfterKill(_ shot: String) {
        step("KILL the app (terminate)")
        app.terminate()
        pause(1.5)
        step("reopen")
        app.launch()
        passSplash()
        pause(6)
        screenshot(shot)
        if let d = readDbg() { step("after reopen: readout \(d.raw)") } else { step("after reopen: no board on screen") }
        pause(3)
    }

    func testB001KillDuringWinDrain() {
        freshLiveBoard()
        _ = play(until: 120, live: true, untilLeft: 2)
        step("CLIP-START B-001 (win drain kill)")
        pause(2)
        finishBoard()
        step("last noodle slurped")
        pause(0.6)
        relaunchAfterKill("B-001")
    }

    func testB001KillOnFailPanel() {
        freshLiveBoard()
        _ = bonk(2)
        step("CLIP-START B-001 (fail panel kill)")
        pause(2)
        let result = bonk(1)
        step("after third bonk: \(result)")
        _ = waitFor("fail", max: 6)
        pause(2)
        relaunchAfterKill("B-001-fail")
        let d = readDbg()
        step("CHECK C01-02 fail panel back after kill: \(d?.ov == "fail" ? "PASS" : "FAIL") (ov=\(d?.ov ?? "-"), h=\(d?.hearts ?? -1))")
    }

    func testB002PauseDuringWinDrain() {
        // C01-01: last tap and Pause in the same moment, 10 times (preview save, level 87 player): the win panel
        // must come every time, never the pause panel.
        var passes = 0
        for round in 1...10 {
            launch(["-screen", "board", "-level", "\(80 + round)"])
            pause(2)
            if play(until: 120, untilLeft: 1) == "rule" {
                tapButton("Got it")
                _ = play(until: 120, untilLeft: 1)
            }
            let pauseButton = button("Pause")
            let pausePoint = pauseButton.exists ? CGPoint(x: pauseButton.frame.midX, y: pauseButton.frame.midY) : CGPoint(x: 40, y: 80)
            if round == 1 { step("CLIP-START B-002 (pause during win drain, 10 rounds)") }
            finishBoard()
            tap(pausePoint)
            step("round \(round): tap Pause right after the last slurp")
            pause(1.0)
            let during = readDbg()?.ov ?? "-"
            let end = Date().addingTimeInterval(20)
            var ov = during
            while Date() < end {
                if !handleInterruptions(adsToo: true) { pause(0.5) }
                ov = readDbg()?.ov ?? "-"
                if ov == "win" || ov == "pause" { break }
            }
            let ok = ov == "win" && during != "pause"
            if ok { passes += 1 }
            step("round \(round): overlay right after = \(during), then \(ov): \(ok ? "PASS" : "FAIL")")
            if round == 1 { screenshot("B-002") }
            app.terminate()
        }
        step("CHECK C01-01 pause during drain: \(passes)/10 PASS")
    }

    func testB003ReviveThenKill() {
        freshLiveBoard()
        _ = bonk(3)
        _ = waitFor("fail", max: 6)
        pause(2)
        step("CLIP-START B-003 (revive, then kill)")
        let before = readDbg()?.coins ?? -1
        pause(2)
        if !tapButton("coins", wait: 3) {
            if tapButton("Get 2 hearts", wait: 3) { waitThroughAd(max: 90) }
        }
        pause(2)
        let after = readDbg()
        step("revived, hearts \(after?.hearts ?? -1), coins \(before) -> \(after?.coins ?? -1)")
        relaunchAfterKill("B-003")
        let d = readDbg()
        step("CHECK C01-03 revive survives a kill: \(d?.hearts == 2 && d?.ov == "none" ? "PASS" : "FAIL") (h=\(d?.hearts ?? -1), ov=\(d?.ov ?? "-"), coins=\(d?.coins ?? -1))")
    }

    func testB004MidnightKill() {
        // C01-05 / C01-10 (RETEST A5): Midnight bowl 3, kill, start: same bowl, same noodles; then lose: one plum
        // button "Kitchen closed", ad, end panel. Live save seeded past level 10 so Midnight Menu is open.
        launch(["-liveseed", "12"], live: true)
        passSplash()
        pause(2)
        if readDbg() != nil { tapButton("Pause"); tapButton("Go to map"); pause(2) }
        tapButton("Midnight")
        pause(2)
        tapButton("Start")
        let end = Date().addingTimeInterval(180)
        while Date() < end {
            _ = handleInterruptions(adsToo: true)
            if let d = readDbg(), d.mode == "midnight:3" { break }
            _ = play(until: 3)
        }
        _ = play(until: 2, untilLeft: max(1, (readDbg()?.left ?? 4) - 3))
        let before = readDbg()
        step("CLIP-START B-004 (Midnight run, kill) \(before?.raw ?? "?")")
        pause(1)
        step("KILL the app (terminate)")
        app.terminate()
        pause(1.5)
        app.launch()
        passSplash()
        pause(4)
        screenshot("B-004")
        if readDbg() == nil {
            tapButton("Midnight")
            pause(2)
            tapButton("Start")
            pause(4)
        }
        let after = readDbg()
        step("after reopen: \(after?.raw ?? "no board")")
        let same = after?.mode == before?.mode && after?.left == before?.left && after?.hearts == before?.hearts
        step("CHECK C01-05 Midnight run survives a kill: \(same ? "PASS" : "FAIL")")
        screenshot("B-004-menu")
        _ = bonk(after?.hearts ?? 3)
        _ = waitFor("fail", max: 6)
        pause(2)
        screenshot("C01-10-midnight-fail")
        let tryAgain = button("Try again").exists
        step("CHECK C01-10 no 'Try again' in the Midnight fail panel: \(tryAgain ? "FAIL" : "PASS")")
        tapButton("Kitchen closed")
        waitThroughAd(max: 70)
        pause(3)
        screenshot("C01-10-midnight-over")
        step("after Kitchen closed: \(readDbg()?.ov ?? "-")")
    }

    func testB005UdoPose() {
        launch(["-screen", "board", "-level", "26"])
        pause(3)
        step("CLIP-START B-005 (Udo after a slurp and a bump)")
        pause(2)
        if let d = readDbg(), let p = d.next { tap(p) }
        pause(4)
        screenshot("B-005")
        pause(2)
        if let d = readDbg(), let p = d.blocked { step("bump"); tap(p) }
        pause(4)
        screenshot("B-005-hurt")
        pause(2)
        // C01-06: 25 s without a touch: asleep. Then a touch: awake.
        step("waiting 25 s without a touch")
        pause(25)
        screenshot("C01-06-asleep")
        if let d = readDbg(), let p = d.next { tap(p) }
        pause(1.5)
        screenshot("C01-06-awake")
    }

    func testB007ScreenShakeOff() {
        launch(["-screen", "settings"])
        pause(2)
        step("CLIP-START B-007 (Screen shake off)")
        pause(1)
        // Settings rows are switches, not buttons.
        let shake = app.switches.matching(NSPredicate(format: "label CONTAINS[c] 'Screen shake'")).firstMatch
        if shake.waitForExistence(timeout: 5) {
            step("tap switch 'Screen shake' (value before: \(shake.value ?? "?"))")
            shake.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
            pause(1)
            step("switch 'Screen shake' value after: \(shake.value ?? "?")")
        } else {
            step("switch 'Screen shake' NOT FOUND")
        }
        pause(1.5)
        screenshot("B-007-settings")
        tapButton("Journey")
        pause(2)
        tapButton("Play")
        waitPlay()
        pause(1)
        _ = play(until: 8, gap: 1.0, stopAfterTaps: 4)
        if let d = readDbg(), let p = d.blocked { step("bump with shake off"); tap(p) }
        pause(3)
    }

    /// Run on a NEW install (the workflow uninstalls first): Skip the tutorial, then Gift > Take it twice.
    func testB008FirstRewardedTap() {
        launch([], live: true)
        passSplash()
        pause(2)
        tapButton("Skip", note: "tutorial")
        pause(3)
        step("CLIP-START B-008 (first rewarded tap)")
        pause(2)
        tapButton("Gift")
        pause(2)
        consentExpected = true
        tapButton("Take it twice")
        let end = Date().addingTimeInterval(40)
        while Date() < end {
            if !handleInterruptions(adsToo: true) { pause(1) }
        }
        screenshot("B-008")
        pause(3)
    }

    func testB010MidnightTryAgain() {
        launch(["-screen", "midnightplay"])
        pause(3)
        _ = bonk(2)
        step("CLIP-START B-010 (Midnight fail panel: one plum button, C01-10)")
        pause(2)
        _ = bonk(1)
        _ = waitFor("fail", max: 6)
        pause(2.5)
        screenshot("B-010-panel")
        step("CHECK C01-10 Try again shown: \(button("Try again").exists ? "yes (FAIL)" : "no (PASS)"), Kitchen closed shown: \(button("Kitchen closed").exists)")
        tapButton("Kitchen closed")
        pause(6)
        screenshot("B-010")
        step("after Kitchen closed: \(readDbg()?.ov ?? "-")")
        pause(2)
    }

    /// C01-04 (RETEST A4): win with an ad, then Double coins: the coins are really paid.
    func testC01DoubleCoins() {
        launch(["-screen", "board", "-level", "30"])
        pause(2)
        step("CLIP-START C01-04 (Double coins after an ad)")
        var result = play(until: 120)
        if result == "rule" { tapButton("Got it"); result = play(until: 120) }
        _ = waitFor("win", max: 30)
        pause(2)
        let before = readDbg()?.coins ?? -1
        step("win panel, coins \(before)")
        screenshot("C01-04-win")
        if tapButton("Double coins", wait: 4) {
            waitThroughAd(max: 70)
            pause(3)
        }
        let after = readDbg()?.coins ?? -1
        screenshot("C01-04-doubled")
        step("CHECK C01-04 Double coins pays: coins \(before) -> \(after): \(after > before ? "PASS" : "FAIL")")
    }

    /// C01-19 (RETEST A7): Hint and Peek, two quick taps each: one less.
    func testC01HelperDoubleTap() {
        launch(["-screen", "board", "-level", "26"])
        pause(3)
        step("CLIP-START C01-19 (helper double taps)")
        for name in ["Hint", "Peek"] {
            let b = button(name)
            guard b.waitForExistence(timeout: 5) else { step("button '\(name)' NOT FOUND"); continue }
            let before = b.label + " " + ((b.value as? String) ?? "")
            b.tap()
            b.tap()
            pause(2.5)
            let after = button(name).label + " " + ((button(name).value as? String) ?? "")
            step("CHECK C01-19 \(name) double tap: before '\(before)', after '\(after)'")
            screenshot("C01-19-\(name.lowercased())")
            pause(6)
        }
    }
}

// MARK: - Fleet round 2026-12-25: these fail when the behaviour is wrong (the capture tests above only print).

final class FleetTests: SlurpDriver {
    private func openBoard(_ level: Int = 26) {
        launch(["-screen", "board", "-level", "\(level)"])
        let end = Date().addingTimeInterval(25)
        while Date() < end {
            if let d = readDbg(), d.st == "play", d.next != nil { return }
            pause(0.5)
        }
        XCTFail("the board did not open")
    }

    /// Pause, go home, come back: SpriteKit wakes its scenes by itself, the board behind the panel must stay still.
    func testPausedBoardStaysPausedAfterHome() {
        openBoard()
        tapButton("Pause")
        XCTAssertEqual(readDbg()?.ov, "pause")
        XCTAssertEqual(readDbg()?.paused, true, "paused before going home")
        XCUIDevice.shared.press(.home)
        pause(3)
        app.activate()
        pause(3)
        step("back from home: \(readDbg()?.raw ?? "-")")
        XCTAssertEqual(readDbg()?.ov, "pause")
        XCTAssertEqual(readDbg()?.paused, true, "still paused after coming back")
        tapButton("Resume")
        pause(1)
        XCTAssertEqual(readDbg()?.paused, false, "runs again after Resume")
        if let p = readDbg()?.next, let left = readDbg()?.left {
            tap(p)
            pause(1.5)
            XCTAssertLessThan(readDbg()?.left ?? 99, left, "the board can be played on")
        }
    }

    private func isInTree(_ label: String) -> Bool {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", label)).firstMatch.exists
    }

    /// VoiceOver must not reach what lies under an open panel.
    func testNothingUnderAPanelIsReachable() {
        openBoard()
        XCTAssertTrue(isInTree("Hint"))
        tapButton("Pause")
        XCTAssertTrue(isInTree("Resume"))
        // Udo's picture is accessibilityHidden(true) in every state: if it is listed, this tool lists hidden elements too.
        print("[TREE] control: hidden images listed = \(app.images.allElementsBoundByIndex.map { $0.identifier + "/" + $0.label })")
        print("[TREE] " + app.debugDescription.replacingOccurrences(of: "\n", with: "\n[TREE] "))
        XCTAssertFalse(isInTree("Hint"), "helpers under the pause panel")
        tapButton("Resume")
        XCTAssertTrue(isInTree("Hint"), "helpers are back")
        launch(["-screen", "map"])
        pause(3)
        XCTAssertTrue(isInTree("Daily Bowl"))
        tapButton("Gift")
        XCTAssertTrue(isInTree("Take it"))
        XCTAssertFalse(isInTree("Daily Bowl"), "map buttons under the gift")
        XCTAssertFalse(isInTree("Settings"), "tabs under the gift")
        app.buttons["Close"].firstMatch.tap()
        pause(1.5)
        XCTAssertTrue(isInTree("Daily Bowl"), "map buttons are back")
    }
}
