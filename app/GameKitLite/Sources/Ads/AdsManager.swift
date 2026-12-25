import SwiftUI

enum FullScreenAdKind: String, CaseIterable {
    case interstitial
    case rewarded
    case appOpen = "app_open"
}

/// Every place a rewarded ad may be offered (handoff/02_DESIGN/MONETIZATION.md, "Where the ads sit", every [R]).
/// The button must always say what the player gets before the tap. Rewarded stays for Pass and Remove Ads owners.
enum RewardedPlacement: String, CaseIterable {
    /// Fail panel "Soup spilled": "Get 2 hearts", then play on.
    case revive
    /// Midnight Menu, last heart lost: one continue per run (AdDirector.canOfferEndlessContinue).
    case endlessContinue = "endless_continue"
    /// Play screen, helper empty: "Get 1 free" for the hint.
    case hint
    /// Play screen, helper empty: "Get 1 free" for Peek or Chopsticks.
    case booster
    /// Helper refill panel: "Get 1 free" (when the screen does not say which helper).
    case helperRefill = "helper_refill"
    /// Win panel: "Double coins".
    case doubleCoins = "double_coins"
    /// Map gift: "Take it twice".
    case dailyGiftDouble = "daily_gift_x2"
    /// Shop: "+50 coins" (shop.free.text "Watch an ad, get 50 coins").
    case shopFreeCoins = "shop_free_coins"
    /// Skins: "Wear it for one level".
    case skinTryOut = "skin_try_out"
}

enum RewardedOutcome {
    case earned
    /// Closed before the reward was due: give nothing.
    case closedEarly
    /// No ad could be shown: say "No ad available right now" and give nothing.
    case notAvailable

    /// One friendly line for the screen; nil when the reward was given.
    var message: String? {
        switch self {
        case .earned: return nil
        case .closedEarly: return L("ad.closedEarly")
        case .notAvailable: return L("ad.none")
        }
    }
}

/// What the game needs from an ad SDK. AdMobAdsManager is the real one, MockAdsManager is for previews and tests.
/// These methods only show ads. Whether an ad is allowed is decided by AdPacer, through AdDirector.
@MainActor
protocol AdsManaging: AnyObject {
    var isShowingFullScreenAd: Bool { get }
    /// True just before a full-screen ad appears, false after it is gone. Pause the scene and the audio here.
    var onFullScreenChange: ((Bool) -> Void)? { get set }
    var onReadinessChange: (() -> Void)? { get set }
    /// An ad came up after the game had gone on without it. It counts for the pause between ads.
    var onLateAd: ((FullScreenAdKind) -> Void)? { get set }

    /// Starts the SDK and loads the first ads. Only call it through ConsentManager.
    func start()
    /// False after a purchase of the pass or Remove Ads: forced ads are dropped and no longer loaded.
    func setForcedAdsAllowed(_ allowed: Bool)
    /// Drops ads that got too old while the app was away and loads new ones.
    func refreshExpired()
    /// The player tapped a rewarded button and no ad is loaded: load one now and wait for it. Returns early when the
    /// load fails (no internet), so nobody waits for nothing.
    func waitForRewarded(seconds: Double) async

    func isReady(_ kind: FullScreenAdKind) -> Bool
    /// Returns after the ad is closed. False means nothing was shown.
    func showInterstitial() async -> Bool
    func showAppOpen() async -> Bool
    func showRewarded() async -> RewardedOutcome

    /// Known before the ad loads, so the layout can keep the space free.
    func bannerHeight(forWidth width: CGFloat) -> CGFloat
    func makeBanner(width: CGFloat) -> AnyView
}

extension AdsManaging {
    func refreshExpired() {}
    func waitForRewarded(seconds: Double) async {}
}
