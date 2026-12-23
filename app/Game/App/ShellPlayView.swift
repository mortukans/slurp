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
    /// "Wear it for one level" (a rim id or a hat sprite).
    var trialRim: String? = nil
    var trialHat: String? = nil
    var preset: Preset = .none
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
        case midnightOver(ShellProgress.MidnightResult)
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
        var next: ShellPlayExit.Kind
    }

    @EnvironmentObject private var services: GameServices
    @EnvironmentObject private var director: AdDirector
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ObservedObject private var progress: ShellProgress
    @StateObject private var stage: ShellBoardStage
    @State private var overlay: Overlay = .none
    @State private var usedRevive = false
    @State private var didDouble = false
    @State private var isBusy = false
    @State private var chopsticksOn = false
    @State private var note: String?
    @State private var startedAt = Date()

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

    private var hat: String? {
        if let trial = request.trialHat { return trial == "none" ? nil : trial }
        return progress.hatOrNil
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = PlayLayout(screenHeight: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom)
            ZStack {
                PlayBackdrop(place: stage.place)

                ShellBoardView(stage: stage, isPaused: isBoardPaused, mouthLift: layout.udo * 0.32)
                    .padding(layout.boardInsets())

                chrome(layout: layout, width: proxy.size.width)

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
            }
        }
        .toast($note)
        .task { await begin() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background, overlay == .none, !isTutorial { overlay = .pause }
        }
    }

    // MARK: Chrome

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
                progress.skipTutorial()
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
                chopsticksMode: chopsticksOn,
                onPause: {
                    guard overlay == .none else { return }
                    overlay = .pause
                },
                onHelper: useHelper,
                onCancelChopsticks: { setChopsticks(false) },
                banner: {
                    if isPreview {
                        // `-preview` has mock ads with no picture: show the prototype's grey "Ad banner" where one would be.
                        AdBannerPlaceholder(visible: director.showsBanner(currentLevel: mode.journeyLevel))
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
            RuleCardScreen(rule: rule, place: stage.place) {
                progress.markRuleSeen(rule)
                overlay = .none
            }
        case .pause:
            PauseScreen(
                sound: setting(\.sound),
                music: setting(\.music),
                haptics: setting(\.haptics),
                onResume: { overlay = .none },
                onRestart: { onExit(.play(ShellPlayRequest(mode: restartMode, trialRim: request.trialRim, trialHat: request.trialHat))) },
                onMap: leaveFromPause
            )
        case .win(let info):
            WinScreen(
                stars: info.stars,
                title: info.title,
                painting: info.painting,
                rim: info.rim,
                paintingProgress: info.paintingProgress,
                coins: info.coins,
                newPlace: info.newPlace,
                canDouble: info.coins > 0 && !didDouble && !isTutorial && director.offersRewarded,
                onDouble: { Task { await doubleCoins(info.coins) } },
                onNext: { onExit(info.next.exit) }
            )
        case .fail(let left):
            FailScreen(
                noodlesLeft: left,
                canRevive: canRevive,
                reviveCoins: SlurpRules.reviveCoins,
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
                    if progress.buyHelper(helper) {
                        services.audio.play(.unlock)
                        overlay = .none
                    } else {
                        note = L("shop.poor")
                    }
                },
                onClose: { overlay = .none }
            )
        case .midnightOver(let result):
            MidnightOverScreen(
                slurped: result.slurped,
                bowlsEmptied: result.bowls,
                bestRun: result.best,
                isNewBest: result.isNewBest,
                coins: result.coins,
                onMap: { onExit(.map) },
                onPlayAgain: { onExit(.play(ShellPlayRequest(mode: .midnight(seed: ShellPlayView.newSeed())))) }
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

    static func newSeed() -> UInt32 { UInt32.random(in: 1...UInt32.max) }

    private var restartMode: ShellPlayMode {
        if case .midnight = mode { return .midnight(seed: ShellPlayView.newSeed()) }
        return mode
    }

    /// Leaving pause never shows an ad.
    private func leaveFromPause() {
        switch mode {
        case .midnight:
            let result = progress.finishMidnightRun(slurped: stage.runScore, bowls: stage.emptied)
            overlay = .midnightOver(result)
        case .daily:
            onExit(.daily)
        case .tutorial, .journey:
            onExit(.map)
        }
    }

    // MARK: Start

    private func begin() async {
        startedAt = Date()
        let director = self.director
        stage.onMove = { [weak director] in director?.notePlay() }
        stage.onEvent = { event in
            Task { await handle(event) }
        }
        director.notePlay()
        services.haptics.prepare()
        services.analytics.log(.levelStarted(mode: mode.analyticsName, level: mode.journeyLevel ?? 0))
        if case .tutorial(let step) = mode {
            services.analytics.log(.tutorialStep(step))
        }
        stage.onHelperUsed = { helper in helperUsed(helper) }
        let settings = progress.settingsValues
        stage.look = ShellBoardStage.Look(
            rim: request.trialRim ?? progress.progress.rim,
            showsGuide: settings.guideLine,
            // Screen shake off is the game's own Reduce Motion (SlurpSettingsValues.screenShake).
            reduceMotion: reduceMotion || !settings.screenShake
        )
        await stage.load(audio: services.audio, haptics: services.haptics, journey: { progress.level($0) })

        switch request.preset {
        case .none:
            if case .journey = mode, let intro = stage.level?.intro, progress.needsRuleCard(intro) {
                overlay = .rule(intro)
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
            // Screenshot only: the run of SCREENS.md (`'endless-over'`, 87 noodles, 6 bowls).
            overlay = .midnightOver(ShellProgress.MidnightResult(
                slurped: 87, bowls: 6, best: 87, isNewBest: true, coins: SlurpRules.coinsForMidnight(bowls: 6, noodles: 87)))
        case .win:
            if case .journey(let level) = mode {
                overlay = .win(winInfo(level: level, stars: 3, coins: SlurpRules.coinsForWin(
                    stars: 3, isFirstWin: true, isHard: progress.isHard(level), isDaily: false), isFirst: true))
            }
        }
    }

    // MARK: Helpers

    private func useHelper(_ playHelper: PlayHelper) {
        guard overlay == .none, stage.scene != nil else { return }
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
            if stage.showPeek() { services.audio.play(.hint) }
        }
    }

    private func setChopsticks(_ on: Bool) {
        chopsticksOn = on
        stage.setChopsticks(on)
    }

    private func helperUsed(_ helper: ShellProgress.Helper) {
        progress.useHelper(helper, level: mode.journeyLevel ?? 0)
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
        progress.grantHelper(helper)
        services.audio.play(.unlock)
        overlay = .none
    }

    // MARK: End of a board

    private func handle(_ event: ShellBoardStage.Event) async {
        switch event {
        case .bowlEmptied:
            progress.midnightBowlEmptied()
            services.audio.play(.coin)
        case .won(let stars):
            await won(stars: stars)
        case .lost(let left):
            await lost(left: left)
        }
    }

    private func won(stars: Int) async {
        services.audio.play(.win)
        services.haptics.success()
        setChopsticks(false)
        let seconds = max(0, Int(Date().timeIntervalSince(startedAt)))
        services.analytics.log(.levelWon(mode: mode.analyticsName, level: mode.journeyLevel ?? 0, stars: stars, seconds: seconds))
        overlay = .waiting

        switch mode {
        case .tutorial(let step):
            progress.finishTutorialStep(step)
            if step < 3 {
                onExit(.play(ShellPlayRequest(mode: .tutorial(step: step + 1))))
                return
            }
            // Levels 1-3 never show a forced ad, also not after the tutorial.
            overlay = .win(WinInfo(
                stars: 3, title: L("onb.done"), coins: SlurpRules.tutorialCoins, painting: progress.painting(3),
                rim: progress.rim(for: .lanternRamen), paintingProgress: nil, newPlace: nil, next: .map))
        case .journey(let level):
            let result = progress.recordJourneyWin(level: level, stars: stars)
            let sawAd = await director.levelWon(level: level)
            await services.askConsentIfDue(currentLevel: level)
            overlay = .win(winInfo(level: level, stars: stars, coins: result.coins, isFirst: result.isFirst))
            askForReviewIfRight(level: level, stars: stars, sawAd: sawAd)
        case .daily:
            let coins = progress.recordDailyWin(stars: stars)
            await director.levelWon(level: nil)
            await services.askConsentIfDue(currentLevel: nil)
            overlay = .win(WinInfo(
                stars: stars, title: nil, coins: coins, painting: stage.level?.picture ?? 0,
                rim: progress.rim(for: stage.place, trial: request.trialRim), paintingProgress: nil, newPlace: nil, next: .daily))
        case .midnight:
            break
        }
    }

    private func winInfo(level: Int, stars: Int, coins: Int, isFirst: Bool) -> WinInfo {
        let place = SlurpPlace(level: level)
        let endsPlace = level % SlurpPlace.levelsPerPlace == 0 && level < SlurpPlace.levelCount
        let newPlace = isFirst && endsPlace ? SlurpPlace(level: level + 1).name : nil
        let goesOn = isFirst && !endsPlace && level < SlurpPlace.levelCount
        return WinInfo(
            stars: stars,
            title: nil,
            coins: coins,
            painting: progress.painting(level),
            rim: progress.rim(for: place, trial: request.trialRim),
            paintingProgress: (level - 1) % 10 + 1,
            newPlace: newPlace,
            next: goesOn ? .level(level + 1) : .map
        )
    }

    private var canRevive: Bool {
        guard !usedRevive else { return false }
        if case .midnight = mode {
            return director.canOfferEndlessContinue(usedThisRun: 0)
        }
        return true
    }

    private func lost(left: Int) async {
        services.audio.play(.fail)
        services.haptics.mistake()
        setChopsticks(false)
        if case .midnight = mode, !canRevive {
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

    private func revive() {
        usedRevive = true
        overlay = .none
        stage.revive()
        services.audio.play(.unlock)
        services.analytics.log(.levelRevived(mode: mode.analyticsName, level: mode.journeyLevel ?? 0))
    }

    private func reviveByAd() async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        let outcome = await services.watchRewarded(revivePlacement)
        if outcome == .earned {
            revive()
        } else {
            note = outcome.message
        }
    }

    private func reviveByCoins() {
        guard !isBusy else { return }
        if progress.payRevive() {
            revive()
        } else {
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
        overlay = .waiting
        await director.failLeft(level: mode.journeyLevel)
        await services.askConsentIfDue(currentLevel: nil)
        if retry {
            onExit(.play(ShellPlayRequest(mode: mode, trialRim: request.trialRim, trialHat: request.trialHat)))
        } else if case .daily = mode {
            onExit(.daily)
        } else {
            onExit(.map)
        }
    }

    /// One interstitial (if the pacer allows) before the "Kitchen closed" panel.
    private func endMidnightRun() async {
        let result = progress.finishMidnightRun(slurped: stage.runScore, bowls: stage.emptied)
        overlay = .waiting
        await director.endlessRunEnded()
        await services.askConsentIfDue(currentLevel: nil)
        overlay = .midnightOver(result)
    }

    private func doubleCoins(_ amount: Int) async {
        guard !isBusy, !didDouble else { return }
        isBusy = true
        defer { isBusy = false }
        let outcome = await services.watchRewarded(.doubleCoins)
        guard outcome == .earned else {
            note = outcome.message
            return
        }
        didDouble = true
        services.economy.addCoins(amount, source: "double_coins")
        services.audio.play(.coin)
        note = L("toast.coins", ["n": amount])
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

/// Texts the design has no key for yet; the lead may move them to strings.en.json.
enum ShellText {
    static let pricesNotLoaded = "Prices could not be loaded."
}
