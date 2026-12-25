import StoreKit
import SwiftUI

/// One board to play, as the shell asks for it.
struct ShellPlayRequest: Equatable, Identifiable {
    /// A panel opened straight away, for `-screen` screenshots.
    enum Preset: Equatable {
        case none, pause, win, fail, refill, rule, midnightOver
    }

    let id = UUID()
    var mode: ShellPlayMode
    var preset: Preset = .none
    /// The engine state of a board the player left (killed app): ProgressModel.openBoard.
    var resume: SlurpState? = nil
}

/// Where the play screen sends the player.
enum ShellPlayExit {
    case map
    /// The map with the Daily Bowl pop-up open.
    case daily
    case play(ShellPlayRequest)
    case shop
}

/// The play screen: place backdrop, the SpriteKit bowl, PlayChrome (or the tutorial overlay), and the panels
/// win / fail / pause / rule card / helper refill / Midnight Menu end. Keeps GameKitLite PlayScreen's order of
/// calls for ads, consent and the rating request: board celebrates, AdDirector.levelWon / failLeft / endlessRunEnded, consent, then the panel.
struct ShellPlayView: View {
    private enum Overlay: Equatable {
        case none
        case rule(String)
        case pause
        case win(WinInfo)
        case fail(left: Int)
        case refill(ShellProgress.Helper)
        case midnightOver(ProgressMidnightResult)
        /// C01-37: the one-time reminder offer after a Daily Bowl win panel; then leaves like Next would.
        case reminder(WinInfo)
        /// Between the end of a board and its panel (the ad may be playing).
        case waiting
    }

    private struct WinInfo: Equatable {
        var stars: Int
        var title: String?
        var coins: Int
        var painting: Int
        var rim: String
        var paintingProgress: Int?
        var newPlace: String?
        /// One more line on the panel (the end of the journey).
        var message: String? = nil
        var next: ShellPlayExit.Kind
        var canDouble = true
    }

    @EnvironmentObject private var services: GameServices
    @EnvironmentObject private var director: AdDirector
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject private var progress: ShellProgress
    @StateObject private var stage: ShellBoardStage
    @State private var overlay: Overlay = .none
    @State private var didDouble = false
    @State private var isBusy = false
    /// `begin` runs once per board. `.task` starts again when a full screen ad closes.
    @State private var didBegin = false
    /// The win, booked at the winning tap; the panel shows it after the painting and the ad.
    @State private var bookedWin: ProgressWin?
    /// Udo's hat of this board. The one-level trial ends with the win, the panel comes later.
    @State private var wornHat: String?
    @State private var chopsticksOn = false
    @State private var note: String?
    @State private var startedAt = Date()
    /// The reserved banner strip, read once when the screen opens (AdDirector: keep it for the whole level).
    @State private var bannerHeight: CGFloat?

    private let request: ShellPlayRequest
    private let isPreview: Bool
    private let onExit: (ShellPlayExit) -> Void

    init(request: ShellPlayRequest, progress: ShellProgress, isPreview: Bool = false, onExit: @escaping (ShellPlayExit) -> Void) {
        self.request = request
        self.isPreview = isPreview
        _progress = ObservedObject(wrappedValue: progress)
        _stage = StateObject(wrappedValue: ShellBoardStage(mode: request.mode))
        self.onExit = onExit
    }

    private var mode: ShellPlayMode { request.mode }

    private var isBoardPaused: Bool {
        overlay != .none || director.isShowingAd || scenePhase != .active
    }

    /// ProgressModel.hatInPlay: the worn hat, or the one-level trial.
    private var hat: String? { didBegin ? wornHat : progress.hatOrNil }
    private var model: ProgressModel { progress.model }

    var body: some View {
        GeometryReader { proxy in
            let layout = PlayLayout(screenHeight: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom,
                                    bannerHeight: bannerHeight)
            let udoSize = UdoFit.size(layout, hat: hat)
            ZStack {
                ShellBoardView(stage: stage, isPaused: isBoardPaused, mouthLift: UdoFit.mouthLift(size: udoSize))
                    .padding(layout.boardInsets())

                chrome(layout: layout, width: proxy.size.width)
                    // VoiceOver must not reach the helpers under an open panel.
                    .accessibilityHidden(overlay != .none)

                if isTutorial, overlay == .none, let point = stage.coachPoint {
                    // Udo's hand on the noodle to tap (02_tutorial); the board gives the face in its own view points.
                    CoachHand()
                        .position(x: point.x + layout.boardInsets().leading, y: point.y + layout.boardInsets().top)
                        .transition(.opacity)
                        .animation(.easeInOut(duration: 0.25), value: point)
                }

                if let message = stage.message {
                    Text(message)
                        .font(SlurpFont.heavy(15))
                        .foregroundStyle(SlurpPalette.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(SlurpPalette.cream))
                        .frame(maxHeight: .infinity, alignment: .top)
                        .padding(.top, layout.hud + 8)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }

                panel
                    // While an ad loads or the consent questions run: no second tap, no other way out.
                    .disabled(isBusy)

                #if DEBUG
                if DebugReadoutSwitch.isOn {
                    // R01 review helper (`-uitest`): invisible, untouchable state readout for the UI tests.
                    let global = proxy.frame(in: .global).origin
                    let insets = layout.boardInsets()
                    DebugReadout(stage: stage,
                                 origin: CGPoint(x: global.x + insets.leading, y: global.y + insets.top),
                                 overlay: debugOverlayName, isShowingAd: director.isShowingAd, mode: debugModeName,
                                 coins: { [progress] in progress.coins })
                }
                #endif
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .onAppear { readBannerHeight(width: proxy.size.width) }
        }
        .background { PlayBackdrop(place: stage.place) }
        .toast($note)
        .task { await begin() }
        .onChange(of: overlay) { _, new in
            switch new {
            case .none, .waiting: break
            // The board already sounded the win (drain); the win panel plays its stars and coins itself.
            case .win: break
            case .fail: Sound.play(.fail)
            default: Sound.play(.popup)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background, overlay == .none, !isTutorial, !stage.isOver { overlay = .pause }
        }
    }

    #if DEBUG
    /// R01 review helper: the open panel and the mode, for DebugReadout.
    private var debugOverlayName: String {
        switch overlay {
        case .none: return "none"
        case .rule: return "rule"
        case .pause: return "pause"
        case .win: return "win"
        case .fail: return "fail"
        case .refill: return "refill"
        case .midnightOver: return "midnightover"
        case .waiting: return "waiting"
        case .reminder: return "reminder"
        }
    }

    private var debugModeName: String {
        switch mode {
        case .tutorial(let step): return "tutorial:\(step)"
        case .journey(let level): return "journey:\(level)"
        case .daily: return "daily"
        case .midnight: return "midnight:\(stage.bowl)"
        }
    }
    #endif

    // MARK: Chrome

    /// Live: AdDirector's strip (0 with the pass or Remove Ads; the adaptive banner's height otherwise, from level 1).
    /// `-preview` keeps the design's 50 pt (tokens sizes.banner) for the grey stand-in.
    private func readBannerHeight(width: CGFloat) {
        guard bannerHeight == nil, !isPreview, width > 0 else { return }
        bannerHeight = director.reservedBannerHeight(width: width)
    }

    private var isTutorial: Bool {
        if case .tutorial = mode { return true }
        return false
    }

    private var hudMode: PlayHUDState.Mode {
        switch mode {
        case .tutorial(let step): return .tutorial(step: step)
        case .journey(let level): return .journey(level: level, hard: progress.isHard(level))
        case .daily: return .daily
        case .midnight: return .midnight(bowl: stage.bowl)
        }
    }

    @ViewBuilder
    private func chrome(layout: PlayLayout, width: CGFloat) -> some View {
        if case .tutorial(let step) = mode {
            TutorialOverlay(step: step, noodlesLeft: stage.noodlesLeft, udoPose: stage.udo, hat: hat) {
                if !stage.isOver { model.abandonBoard() }
                model.skipTutorial()
                onExit(.map)
            }
        } else {
            let isMidnight: Bool = {
                if case .midnight = mode { return true }
                return false
            }()
            PlayChrome(
                hud: PlayHUDState(
                    mode: hudMode,
                    hearts: stage.hearts,
                    noodlesLeft: isMidnight ? stage.runScore : stage.noodlesLeft
                ),
                helpers: {
                    var state = progress.helperState
                    state.active = chopsticksOn ? .sticks : nil
                    return state
                }(),
                udoPose: stage.udo,
                hat: hat,
                place: stage.place,
                chopsticksMode: chopsticksOn,
                onPause: {
                    guard overlay == .none, !stage.isOver else { return }
                    overlay = .pause
                },
                onHelper: useHelper,
                onCancelChopsticks: { setChopsticks(false) },
                bannerHeight: bannerHeight,
                banner: {
                    if isPreview {
                        // `-preview` has mock ads with no picture: show the prototype's grey "Ad banner" where one would be.
                        AdBannerPlaceholder(visible: director.showsBanner(currentLevel: mode.journeyLevel))
                    } else if overlay != .none {
                        // Never a live ad under or beside an open card (AdMob rules); the strip keeps its height.
                        Color.clear
                    } else {
                        BannerSlot(level: mode.journeyLevel, width: width, height: layout.banner)
                    }
                }
            )
        }
    }

    // MARK: Panels

    @ViewBuilder
    private var panel: some View {
        switch overlay {
        case .none, .waiting:
            EmptyView()
        case .rule(let rule):
            RuleCardScreen(rule: rule, onGotIt: {
                model.markRuleCardSeen(rule)
                overlay = .none
            }, demo: {
                RuleDemoBoard(rule: rule, world: stage.place.rawValue)
            })
        case .pause:
            PauseScreen(
                sound: setting(\.sound),
                music: setting(\.music),
                haptics: setting(\.haptics),
                onResume: { overlay = .none },
                onRestart: restart,
                onMap: leaveFromPause
            )
        case .win(let info):
            WinScreen(
                stars: info.stars,
                title: info.title,
                painting: info.painting,
                rim: info.rim,
                paintingProgress: info.paintingProgress,
                coins: didDouble ? info.coins * 2 : info.coins,
                newPlace: info.newPlace,
                message: info.message,
                canDouble: info.canDouble && !didDouble && director.offersRewarded,
                onDouble: { Task { await doubleCoins() } },
                onNext: {
                    if case .daily = mode, !isBusy, services.notifications.shouldOfferReminder() {
                        overlay = .reminder(info)
                    } else {
                        leaveResult { info.next.exit }
                    }
                }
            )
        case .reminder(let info):
            ReminderOfferScreen(
                onYes: {
                    guard !isBusy else { return }
                    isBusy = true
                    let notifications = services.notifications
                    Task {
                        _ = await notifications.turnOn()
                        progress.objectWillChange.send()
                        isBusy = false
                        leaveResult { info.next.exit }
                    }
                },
                onNo: {
                    services.notifications.declineReminder()
                    leaveResult { info.next.exit }
                }
            )
        case .fail(let left):
            FailScreen(
                noodlesLeft: left,
                canRevive: model.canRevive,
                reviveCoins: model.numbers.reviveCoins,
                isMidnight: mode == .midnight,
                canWatchAd: director.offersRewarded,
                onReviveAd: { Task { await reviveByAd() } },
                onReviveCoins: reviveByCoins,
                onMap: { Task { await giveUp(retry: false) } },
                onRetry: { Task { await giveUp(retry: true) } }
            )
        case .refill(let helper):
            HelperRefillScreen(
                helper: helper.screenKind,
                price: progress.price(helper),
                canWatchAd: director.offersRewarded,
                onWatchAd: { Task { await refillByAd(helper) } },
                onBuy: {
                    if model.buyHelper(helper) {
                        Sound.play(.unlock)
                        overlay = .none
                    } else {
                        note = L("shop.poor")
                    }
                },
                onClose: { overlay = .none }
            )
        case .midnightOver(let result):
            MidnightOverScreen(
                slurped: result.slurps,
                bowlsEmptied: result.bowlsEmptied,
                bestRun: result.best,
                isNewBest: result.isNewBest,
                coins: result.coins,
                onMap: { leaveResult { .map } },
                onPlayAgain: {
                    leaveResult {
                        model.startMidnightRun()
                        return .play(ShellPlayRequest(mode: .midnight))
                    }
                }
            )
        }
    }

    private func setting(_ key: WritableKeyPath<SlurpSettingsValues, Bool>) -> Binding<Bool> {
        Binding(
            get: { progress.settingsValues[keyPath: key] },
            set: { value in
                var values = progress.settingsValues
                values[keyPath: key] = value
                progress.apply(values)
            }
        )
    }

    /// Start again from pause: a fresh board (Midnight Menu: a new run, keeping the best, paying nothing).
    private func restart() {
        if case .midnight = mode {
            model.restartMidnightRun()
        }
        onExit(.play(ShellPlayRequest(mode: mode)))
    }

    /// Leaving pause never shows an ad.
    private func leaveFromPause() {
        switch mode {
        case .midnight:
            if let result = model.endMidnightRun() {
                overlay = .midnightOver(result)
            } else {
                onExit(.map)
            }
        case .daily:
            model.abandonBoard()
            onExit(.daily)
        case .tutorial, .journey:
            model.abandonBoard()
            onExit(.map)
        }
    }

    // MARK: Start

    private func begin() async {
        guard !didBegin else { return }
        startedAt = Date()
        let director = self.director
        stage.onMove = { [weak director] in director?.notePlay() }
        stage.onEvent = { event in
            Task { await handle(event) }
        }
        stage.onWonAtOnce = { stars in bookWin(stars: stars) }
        stage.onHelperUsed = { helper in helperUsed(helper) }
        director.notePlay()
        services.haptics.prepare()
        services.analytics.log(.levelStarted(mode: mode.analyticsName, level: mode.journeyLevel ?? 0))

        // Opens the board for saving (and takes a pending one-level skin trial). A resumed board is open already.
        if request.resume == nil {
            switch mode {
            case .tutorial(let step): model.beginPlay(.journey, level: step)
            case .journey(let level): model.beginPlay(.journey, level: level)
            case .daily: model.beginPlay(.daily, level: 0)
            case .midnight: if model.midnightRun == nil { model.startMidnightRun() }
            }
        }

        wornHat = progress.hatOrNil
        didBegin = true
        let settings = progress.settingsValues
        stage.look = ShellBoardStage.Look(
            showsGuide: settings.guideLine,
            // The switch only stops the shaking (play.js `opt.motion`). All other motion follows the iPhone's Reduce Motion.
            shakesScreen: settings.screenShake,
            reduceMotion: reduceMotion
        )
        await stage.load(progress: model, audio: services.audio, haptics: services.haptics, resume: request.resume,
                         journey: { progress.level($0) })

        switch request.preset {
        case .none:
            if case .journey(let level) = mode, request.resume == nil,
               let card = model.ruleCard(forLevel: level, intro: stage.level?.intro) {
                overlay = .rule(card)
            }
        case .pause:
            overlay = .pause
        case .rule:
            overlay = .rule(stage.level?.intro ?? "topping")
        case .refill:
            overlay = .refill(.peek)
        case .fail:
            overlay = .fail(left: max(1, stage.noodlesLeft))
        case .midnightOver:
            // Screenshot only: the run of SCREENS.md (`'endless-over'`, 87 noodles, 6 bowls); nothing is paid.
            let numbers = model.numbers
            overlay = .midnightOver(ProgressMidnightResult(
                slurps: 87, bowlsEmptied: 6,
                coins: min(numbers.midnightEndMaxCoins, numbers.midnightEndCoinsPerBowl * 6 + 87 / numbers.midnightEndNoodlesPerCoin),
                coinsDuringRun: 30, best: 87, isNewBest: true))
        case .win:
            // Screenshot only: a first three-star win of this level; nothing is paid.
            if case .journey(let level) = mode {
                let numbers = model.numbers
                overlay = .win(WinInfo(
                    stars: 3, title: nil, coins: numbers.winCoins + 3 * numbers.coinsPerStar,
                    painting: progress.painting(level), rim: stage.rim,
                    paintingProgress: (level - 1) % numbers.levelsPerPainting + 1, newPlace: nil, next: .level(level + 1)))
            }
        }
    }

    // MARK: Helpers

    private func useHelper(_ playHelper: PlayHelper) {
        guard overlay == .none, stage.scene != nil, !stage.isOver else { return }
        let helper = ShellProgress.Helper(playHelper)
        guard progress.count(helper) > 0 else {
            setChopsticks(false)
            overlay = .refill(helper)
            return
        }
        // Helpers are counted down in helperUsed, which the board calls only when the helper really did something.
        switch helper {
        case .hint:
            _ = stage.showHint()
        case .sticks:
            setChopsticks(!chopsticksOn)
        case .peek:
            _ = stage.showPeek()
        }
    }

    private func setChopsticks(_ on: Bool) {
        chopsticksOn = on
        stage.setChopsticks(on)
    }

    /// The board says the helper really did something: count it down now.
    private func helperUsed(_ helper: ShellProgress.Helper) {
        _ = model.useHelper(helper, level: mode.journeyLevel ?? 0)
        if helper == .sticks { setChopsticks(false) }
    }

    private func refillByAd(_ helper: ShellProgress.Helper) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        let placement: RewardedPlacement = helper == .hint ? .hint : .booster
        let outcome = await services.watchRewarded(placement)
        guard outcome == .earned else {
            note = outcome.message
            return
        }
        model.grantHelperForAd(helper)
        Sound.play(.unlock)
        overlay = .none
    }

    // MARK: End of a board

    private func handle(_ event: ShellBoardStage.Event) async {
        switch event {
        case .bowlEmptied:
            // ProgressModel.midnightBowlEmptied (5 coins) was called by the stage.
            Sound.play(.coin)
        case .won(let stars):
            await won(stars: stars)
        case .lost(let left):
            await lost(left: left)
        }
    }

    /// Stars, coins and progress, written at the winning tap. Once per board.
    private func bookWin(stars: Int) {
        guard bookedWin == nil else { return }
        let seconds = max(0, Int(Date().timeIntervalSince(startedAt)))
        services.analytics.log(.levelWon(mode: mode.analyticsName, level: mode.journeyLevel ?? 0, stars: stars, seconds: seconds))
        switch mode {
        case .tutorial(let step):
            bookedWin = model.recordJourneyWin(level: step, stars: stars, hard: false)
        case .journey(let level):
            bookedWin = model.recordJourneyWin(level: level, stars: stars, hard: progress.isHard(level))
        case .daily:
            bookedWin = model.recordDailyWin(stars: stars, hard: stage.level?.hard ?? false)
        case .midnight:
            break
        }
    }

    /// The painting has been shown: the ad the rules allow, then the panel.
    private func won(stars: Int) async {
        setChopsticks(false)
        overlay = .waiting
        // Normally booked already; a won board saved by an older build comes here first.
        bookWin(stars: stars)
        guard let win = bookedWin else { return }

        switch mode {
        case .tutorial:
            if !win.showsWinPanel, let next = win.nextTutorialStep {
                onExit(.play(ShellPlayRequest(mode: .tutorial(step: next))))
                return
            }
            // Levels 1-3 never show a forced ad, also not after the tutorial.
            overlay = .win(winInfo(win, title: L("onb.done"), next: .map, canDouble: false))
        case .journey(let level):
            let sawAd = await director.levelWon(level: level)
            var info = winInfo(win, title: nil, next: win.nextLevel.map { .level($0) } ?? .map, canDouble: win.coins > 0)
            if win.isFirstWin, level == model.numbers.levelCount { info.message = L("home.done") }
            overlay = .win(info)
            askForReviewIfRight(level: level, stars: win.stars, sawAd: sawAd)
        case .daily:
            await director.levelWon(level: nil)
            overlay = .win(winInfo(win, title: nil, next: .daily, canDouble: win.coins > 0))
        case .midnight:
            break
        }
    }

    private func winInfo(_ win: ProgressWin, title: String?, next: ShellPlayExit.Kind, canDouble: Bool) -> WinInfo {
        let isJourney = win.mode == .journey && !isTutorial
        return WinInfo(
            stars: win.stars,
            title: title,
            coins: win.coins,
            painting: isJourney ? win.paintingIndex : stage.picture,
            rim: stage.rim,
            paintingProgress: isJourney && win.paintingProgress > 0 ? win.paintingProgress : nil,
            newPlace: win.newWorld.flatMap { SlurpPlace(rawValue: $0)?.name },
            next: next,
            canDouble: canDouble
        )
    }

    /// Next, Map or Play again on a result panel. The consent questions wait for this tap, so they never stand between
    /// the last noodle and the stars. After level 3 they come here, and the first ad can be loaded during level 4.
    private func leaveResult(_ exit: @escaping () -> ShellPlayExit) {
        guard !isBusy else { return }
        isBusy = true
        Task {
            await services.askConsentIfDue(currentLevel: mode.journeyLevel)
            onExit(exit())
        }
    }

    private func lost(left: Int) async {
        setChopsticks(false)
        if case .midnight = mode, !model.canRevive {
            await endMidnightRun()
            return
        }
        services.analytics.log(.rewardedOffered(placement: revivePlacement.rawValue))
        overlay = .fail(left: left)
    }

    private var revivePlacement: RewardedPlacement {
        if case .midnight = mode { return .endlessContinue }
        return .revive
    }

    /// Gives the hearts back on the board once ProgressModel allowed (and, with coins, paid) the revive.
    private func revive(withCoins: Bool) -> Bool {
        guard let hearts = model.revive(withCoins: withCoins) else { return false }
        overlay = .none
        stage.revive(hearts: hearts)
        Sound.play(.unlock)
        return true
    }

    private func reviveByAd() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        let outcome = await services.watchRewarded(revivePlacement)
        if outcome == .earned {
            _ = revive(withCoins: false)
        } else {
            note = outcome.message
        }
    }

    private func reviveByCoins() {
        guard !isBusy else { return }
        if !revive(withCoins: true) {
            note = L("shop.poor")
        }
    }

    /// Fail panel without a revive: Map or Try again, after the ad the rules allow.
    private func giveUp(retry: Bool) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        if case .midnight = mode {
            await endMidnightRun()
            return
        }
        let seconds = max(0, Int(Date().timeIntervalSince(startedAt)))
        services.analytics.log(.levelFailed(mode: mode.analyticsName, level: mode.journeyLevel ?? 0, seconds: seconds))
        model.abandonBoard()
        overlay = .waiting
        await director.failLeft(level: mode.journeyLevel)
        await services.askConsentIfDue(currentLevel: nil)
        if retry {
            onExit(.play(ShellPlayRequest(mode: mode)))
        } else if case .daily = mode {
            onExit(.daily)
        } else {
            onExit(.map)
        }
    }

    /// One interstitial (if the pacer allows) before the "Kitchen closed" panel.
    private func endMidnightRun() async {
        guard let result = model.endMidnightRun() else {
            onExit(.map)
            return
        }
        overlay = .waiting
        await director.endlessRunEnded()
        overlay = .midnightOver(result)
    }

    private func doubleCoins() async {
        guard !isBusy, !didDouble else { return }
        isBusy = true
        defer { isBusy = false }
        let outcome = await services.watchRewarded(.doubleCoins)
        guard outcome == .earned else {
            note = outcome.message
            return
        }
        didDouble = true
        let paid = model.doubleLastWin()
        Sound.play(.coin)
        if paid > 0 { note = L("toast.coins", ["n": paid]) }
    }

    private func askForReviewIfRight(level: Int, stars: Int, sawAd: Bool) {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let save = services.save
        let facts = ReviewPrompt.Facts(
            didWin: true,
            stars: stars,
            level: level,
            dayNumber: DayClock.dayNumber(of: Date(), installedAt: save.data.installedAt),
            adWasJustShown: sawAd,
            lastAskedAt: save.data.lastReviewAskAt,
            lastAskedVersion: save.data.lastReviewVersion,
            currentVersion: version,
            now: Date()
        )
        guard ReviewPrompt.shouldAsk(facts, rules: services.config.values.review) else { return }
        save.update { data in
            data.lastReviewAskAt = Date()
            data.lastReviewVersion = version
        }
        services.analytics.log(.reviewAsked(level: level))
        requestReview()
    }
}

extension ShellPlayExit {
    /// What Next on the win panel does (a value, so the panel state stays Equatable).
    enum Kind: Equatable {
        case map, daily, level(Int)

        var exit: ShellPlayExit {
            switch self {
            case .map: return .map
            case .daily: return .daily
            case .level(let level): return .play(ShellPlayRequest(mode: .journey(level: level)))
            }
        }
    }
}
