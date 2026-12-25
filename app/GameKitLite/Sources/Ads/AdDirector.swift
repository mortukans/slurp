import Combine
import Foundation
#if DEBUG
import os
#endif

// MARK: - Public API (money agent). Every ad moment of handoff/02_DESIGN/MONETIZATION.md and where the shell calls it
//
// Rules live in AdPacer (pure, tested); numbers come from remote_config.json "ads". The Pass and Remove Ads switch off
// banner, interstitial and app-open (AdPacer.commonBlock + AdsManaging.setForcedAdsAllowed); rewarded stays opt-in.
//
// [B] Banner, play screen only. Space reserved from level 1, ad visible from level 6 (bannerFromLevel).
//     BannerSlot(level:width:height: director.reservedBannerHeight(width:)) under the board. Read the height once per level.
// [I] Level won: after the painting shows, BEFORE the win panel buttons appear (never on the tap of Next):
//         await director.levelWon(level:)            then show the win panel
//     Fail without revive: only when the player taps Try again or Map on the fail panel (the revive offer comes first):
//         await director.failLeft(level:)            then restart / go to the map
//     Midnight Menu: only when the run ends:        await director.endlessRunEnded()  (save the run first)
//     Never: between Midnight Menu bowls, mid-level, on app start, leaving pause, two in a row; and for 60 s after a
//     rewarded ad (afterRewardedGapSeconds). Gaps: 60 s on levels 4 to 14, 40 s from level 15; none before level 4.
// [R] Rewarded, only on the player's tap of a button that names the reward: services.watchRewarded(<RewardedPlacement>)
//     (asks for consent first), give the reward only for .earned; .closedEarly / .notAvailable cost nothing:
//     show RewardedOutcome.message. Show rewarded buttons while director.offersRewarded is true.
//     Midnight continue: only while director.canOfferEndlessContinue(usedThisRun:) (1 per run).
// [O] App-open: return after 2 h or more (Google's app open ads run out after 4 h), from day 2, never on a cold start:
//         scenePhase .background -> director.appDidEnterBackground(); .active -> await director.appDidBecomeActive()
//     Then the player is back where they were.
// Call director.notePlay() when a level starts and on every move: it re-arms "never two in a row".

/// The one door between the game and ads. It collects the facts, asks AdPacer, shows the ad and remembers it.
/// Game code calls these methods and never talks to AdsManaging itself.
@MainActor
final class AdDirector: ObservableObject {
    @Published private(set) var isShowingAd = false
    @Published private(set) var isRewardedReady = false

    let ads: AdsManaging
    /// True on the pass page and the splash: no app-open ad there (the player is about to pay, or has just started).
    var holdsAppOpen = false
    private let store: Store
    private let config: RemoteConfig
    private let save: SaveStore
    private let analytics: AnalyticsLogging

    /// Read from the save at launch and written back after every full-screen ad: a relaunch must not reset the gaps.
    private var history: AdHistory {
        didSet {
            if history != oldValue { save.setValue(history, key: AdHistory.saveKey) }
        }
    }
    private var backgroundedAt: Date?

    init(ads: AdsManaging, store: Store, config: RemoteConfig, save: SaveStore, analytics: AnalyticsLogging) {
        self.ads = ads
        self.store = store
        self.config = config
        self.save = save
        self.analytics = analytics
        history = save.value(AdHistory.self, key: AdHistory.saveKey) ?? AdHistory()
        ads.onReadinessChange = { [weak self] in self?.updateReadiness() }
        ads.onLateAd = { [weak self] kind in
            guard let self = self else { return }
            self.history = self.history.recording(kind.rawValue, at: Date().timeIntervalSince1970)
        }
    }

    /// While an ad is on the screen the save already says it was shown: closing the game during the ad must not bring the
    /// next one early. `settle` writes afterwards what really happened.
    private func saveAsShown(_ kind: FullScreenAdKind) {
        guard ads.isReady(kind) else { return }
        save.setValue(history.recording(kind.rawValue, at: Date().timeIntervalSince1970), key: AdHistory.saveKey)
        save.flush()
    }

    private func settle() {
        save.setValue(history, key: AdHistory.saveKey)
    }

    private func updateReadiness() {
        isRewardedReady = ads.isReady(.rewarded)
    }

    /// GameServices passes the ad's start and end on to this.
    func setShowingAd(_ showing: Bool) {
        isShowingAd = showing
    }

    // MARK: Facts

    /// The higher of the level being played and what is already finished.
    func progressLevel(currentLevel: Int?) -> Int {
        var progress = max(currentLevel ?? 0, save.data.highestLevelFinished)
        if config.values.ads.endlessRunsCountAsLevels {
            progress = max(progress, save.data.endlessRunsFinished)
        }
        return progress
    }

    private func makeContext(currentLevel: Int?) -> AdContext {
        return AdContext(
            progressLevel: progressLevel(currentLevel: currentLevel),
            now: Date().timeIntervalSince1970,
            isPass: store.isPass,
            hasRemoveAds: store.hasRemoveAds
        )
    }

    /// Call when a level starts and on every move.
    func notePlay() {
        history.recordPlay()
    }

    // MARK: Interstitial

    /// [I] after a won level: call after the painting shows and await it before the result buttons appear.
    @discardableResult
    func levelWon(level: Int?) async -> Bool {
        return await levelEnded(.levelWon, level: level)
    }

    /// [I] after a fail without revive: call on the tap of Try again or Map, not when the fail panel opens.
    @discardableResult
    func failLeft(level: Int?) async -> Bool {
        return await levelEnded(.levelFailed, level: level)
    }

    /// [I] at the end of a Midnight Menu run (game over or stopped). Never between bowls.
    @discardableResult
    func endlessRunEnded() async -> Bool {
        return await levelEnded(.endlessGameOver, level: nil)
    }

    /// Call at the end of a level and wait for it, then make the result buttons tappable.
    /// For an endless game over, save the run first (Economy.recordEndlessRun).
    /// Returns true if an ad was really shown.
    @discardableResult
    func levelEnded(_ trigger: AdTrigger, level: Int?) async -> Bool {
        let context = makeContext(currentLevel: level)
        history.clampFutureTimes(now: context.now)
        let decision = AdPacer.interstitial(
            trigger: trigger, context: context, history: history, rules: config.values.ads)
        switch decision {
        case .skip(let reason):
            analytics.log(.adSkipped(kind: FullScreenAdKind.interstitial.rawValue, reason: reason.rawValue))
            #if DEBUG
            debugLog("interstitial", trigger.rawValue, level: level, context: context, result: "skipped", reason: reason.rawValue)
            #endif
            return false
        case .show:
            saveAsShown(.interstitial)
            let shown = await ads.showInterstitial()
            defer { settle() }
            #if DEBUG
            debugLog("interstitial", trigger.rawValue, level: level, context: context,
                     result: shown ? "shown" : "skipped", reason: shown ? "pacer allowed" : "pacer allowed, no ad ready")
            #endif
            if shown {
                history.recordInterstitial(at: Date().timeIntervalSince1970)
                analytics.log(.adShown(kind: FullScreenAdKind.interstitial.rawValue, placement: trigger.rawValue))
            } else {
                analytics.log(.adNotReady(kind: FullScreenAdKind.interstitial.rawValue))
            }
            return shown
        }
    }

    // MARK: Rewarded

    /// Show rewarded buttons while this is true. Readiness is not required: if no ad is ready, the tap says so in one
    /// line (RewardedOutcome.notAvailable.message), never a dead button. Before consent no ad can be ready yet.
    var offersRewarded: Bool {
        return AdPacer.rewarded(rules: config.values.ads).shouldShow
    }

    /// Give the reward only for `.earned`. Start it only from a button that names the reward.
    func watchRewarded(_ placement: RewardedPlacement) async -> RewardedOutcome {
        guard AdPacer.rewarded(rules: config.values.ads).shouldShow else { return .notAvailable }
        // C01-08: the first tap starts the SDK, and after each ad the next one still has to load.
        if !ads.isReady(.rewarded) { await ads.waitForRewarded(seconds: 5) }
        saveAsShown(.rewarded)
        let outcome = await ads.showRewarded()
        defer { settle() }
        #if DEBUG
        debugLog("rewarded", placement.rawValue, level: nil, context: makeContext(currentLevel: nil),
                 result: outcome == .notAvailable ? "skipped" : "shown", reason: "player tap, outcome \(outcome)")
        #endif
        switch outcome {
        case .earned, .closedEarly:
            history.recordRewarded(at: Date().timeIntervalSince1970)
            analytics.log(.adShown(kind: FullScreenAdKind.rewarded.rawValue, placement: placement.rawValue))
            analytics.log(.rewardedFinished(placement: placement.rawValue, earned: outcome == .earned))
        case .notAvailable:
            analytics.log(.adNotReady(kind: FullScreenAdKind.rewarded.rawValue))
        }
        return outcome
    }

    func canOfferEndlessContinue(usedThisRun: Int) -> Bool {
        return AdPacer.endlessContinue(usedThisRun: usedThisRun, rules: config.values.ads).shouldShow
    }

    // MARK: App open

    func appDidEnterBackground() {
        backgroundedAt = Date()
    }

    /// Call when the scene becomes active. Does nothing on a cold launch, because `backgroundedAt` is then empty.
    func appDidBecomeActive() async {
        guard let leftAt = backgroundedAt else { return }
        backgroundedAt = nil
        // Not over the App Store payment sheet or a running purchase.
        guard !ads.isShowingFullScreenAd, !store.isPurchasing, !holdsAppOpen else { return }
        let now = Date()
        let context = makeContext(currentLevel: nil)
        history.clampFutureTimes(now: context.now)
        let decision = AdPacer.appOpen(
            awaySeconds: now.timeIntervalSince(leftAt),
            dayNumber: DayClock.dayNumber(of: now, installedAt: save.data.installedAt),
            context: context,
            history: history,
            rules: config.values.ads
        )
        #if DEBUG
        if case .skip(let reason) = decision {
            debugLog("appOpen", "return", level: nil, context: context, result: "skipped", reason: reason.rawValue)
        }
        #endif
        guard decision.shouldShow else {
            if case .skip(let reason) = decision {
                analytics.log(.adSkipped(kind: FullScreenAdKind.appOpen.rawValue, reason: reason.rawValue))
            }
            return
        }
        saveAsShown(.appOpen)
        let shown = await ads.showAppOpen()
        defer { settle() }
        #if DEBUG
        debugLog("appOpen", "return", level: nil, context: context, result: shown ? "shown" : "skipped",
                 reason: shown ? "pacer allowed" : "pacer allowed, no ad ready")
        #endif
        if shown {
            history.recordAppOpen(at: Date().timeIntervalSince1970)
            analytics.log(.adShown(kind: FullScreenAdKind.appOpen.rawValue, placement: "return"))
        } else {
            analytics.log(.adNotReady(kind: FullScreenAdKind.appOpen.rawValue))
        }
    }

    #if DEBUG
    var debugHasInterstitialOnRecord: Bool { history.lastInterstitialAt != nil }

    /// R01 review helper (DEBUG only): one line per ad decision, for logs/ads-log.txt
    /// (`log stream --predicate 'subsystem == "lv.slurp.app" AND category == "ads-debug"'`).
    private static let debugLogger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "game", category: "ads-debug")

    private func debugLog(_ kind: String, _ trigger: String, level: Int?, context: AdContext, result: String, reason: String) {
        let time = ISO8601DateFormatter().string(from: Date())
        let line = "[ADS] time=\(time) kind=\(kind) trigger=\(trigger) level=\(level.map(String.init) ?? "-") "
            + "progressLevel=\(context.progressLevel) result=\(result) reason=\(reason) "
            + "banner=\(showsBanner(currentLevel: level) ? "on" : "off")"
        Self.debugLogger.notice("\(line, privacy: .public)")
    }
    #endif

    // MARK: Banner

    func showsBanner(currentLevel: Int?) -> Bool {
        return AdPacer.banner(context: makeContext(currentLevel: currentLevel), rules: config.values.ads).shouldShow
    }

    /// Space to keep free under the board. Read it once when the play screen opens and keep it for that level.
    func reservedBannerHeight(width: CGFloat) -> CGFloat {
        guard AdPacer.reservesBannerSpace(isPass: store.isPass, hasRemoveAds: store.hasRemoveAds) else { return 0 }
        return ads.bannerHeight(forWidth: width)
    }
}
