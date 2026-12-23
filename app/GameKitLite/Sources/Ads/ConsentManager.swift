import AppTrackingTransparency
import Combine
import UIKit
import UserMessagingPlatform

// MARK: - Public API (money agent)
//   await consent.refreshOnLaunch()        every launch (GameServices.start). No window. Starts ads if consent is known.
//   await consent.runFlowIfNeeded()        after level 3 is finished (GameServices.askConsentIfDue) and before the first
//                                          rewarded ad (GameServices.watchRewarded). UMP form, then ATT, then ads start.
//   consent.needsPrivacyRow                Settings shows the row "Ad choices" (strings set.ads; QA D19) while true.
//   await consent.showPrivacyOptions()     the row's action: opens Google's form again.
// Ads (all four kinds) load only after this flow allowed them: AdsManaging.start() is called from here only.

/// Order: Google's consent form (UMP), then Apple's tracking question (ATT), then the ad SDK starts.
///
/// Nothing is asked on the first launch. The questions come after level 3 (`consentAfterLevel`), just before ads can
/// start at level 4, or earlier if the player taps a rewarded offer. From then on every launch starts the ads silently.
@MainActor
final class ConsentManager: ObservableObject {
    /// When true, Settings must show a "Privacy choices" row that calls showPrivacyOptions().
    @Published private(set) var needsPrivacyRow = false

    private let analytics: AnalyticsLogging
    private let startAds: () -> Void
    private var isRunning = false
    private var isFinished = false
    private var didUpdateInfo = false
    private var lastInfoFailure: Date?
    private let finishedKey = "consent_flow_finished"

    /// - Parameter isEnabled: false in previews and UI tests, where no window may appear.
    init(analytics: AnalyticsLogging, isEnabled: Bool, startAds: @escaping () -> Void) {
        self.analytics = analytics
        isFinished = !isEnabled
        self.startAds = startAds
    }

    /// Call on every launch. Google asks for the consent status to be refreshed each time. Shows no window.
    func refreshOnLaunch() async {
        if isFinished {
            startAds()
            return
        }
        await updateInfo()
        let formIsWaiting = ConsentInformation.shared.consentStatus == .required
        let askedBefore = UserDefaults.standard.bool(forKey: finishedKey)
        if ConsentInformation.shared.canRequestAds, !formIsWaiting, askedBefore {
            isFinished = true
            startAds()
        }
    }

    /// Shows what still has to be asked, then starts the ads. Safe to call many times; does nothing once finished.
    func runFlowIfNeeded() async {
        guard !isRunning, !isFinished else { return }
        isRunning = true
        defer { isRunning = false }

        // Offline: do not let the player wait again at every level. Two minutes later it is tried again.
        let failedJustNow = lastInfoFailure.map { Date().timeIntervalSince($0) < 120 } ?? false
        if !didUpdateInfo, !failedJustNow {
            await updateInfo()
        }
        if didUpdateInfo, let presenter = TopViewController.find() {
            do {
                try await ConsentForm.loadAndPresentIfRequired(from: presenter)
            } catch {
                // No network or no message set up in AdMob. canRequestAds below still gives the right answer.
            }
        }
        refreshPrivacyRow()

        if ConsentInformation.shared.canRequestAds {
            await askTrackingIfUseful()
            isFinished = true
            UserDefaults.standard.set(true, forKey: finishedKey)
            startAds()
        }
        analytics.log(.consentFinished(
            canRequestAds: ConsentInformation.shared.canRequestAds,
            tracking: trackingText
        ))
    }

    /// Opens Google's form again so the player can change their mind.
    func showPrivacyOptions() async {
        guard let presenter = TopViewController.find() else { return }
        do {
            try await ConsentForm.presentPrivacyOptionsForm(from: presenter)
        } catch {
            return
        }
        refreshPrivacyRow()
        if !isFinished, ConsentInformation.shared.canRequestAds {
            isFinished = true
            UserDefaults.standard.set(true, forKey: finishedKey)
            startAds()
        }
    }

    // MARK: Steps

    private func updateInfo() async {
        let parameters = RequestParameters()
        #if DEBUG
        // To see the EU form while testing outside the EU, uncomment these lines and add your device ID,
        // which UMP prints in the Xcode console.
        // let debug = DebugSettings()
        // debug.geography = .EEA
        // debug.testDeviceIdentifiers = ["YOUR-DEVICE-ID"]
        // parameters.debugSettings = debug
        #endif
        // C01-14: only a real answer counts. Offline at launch: ask again when the flow runs.
        // Never more than 5 seconds: the player may be waiting on "Next".
        didUpdateInfo = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            let answer = OneAnswer(continuation)
            ConsentInformation.shared.requestConsentInfoUpdate(with: parameters) { error in
                let isGood = error == nil
                Task { @MainActor in answer.give(isGood) }
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                answer.give(false)
            }
        }
        lastInfoFailure = didUpdateInfo ? nil : Date()
        refreshPrivacyRow()
    }

    private func refreshPrivacyRow() {
        needsPrivacyRow = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
    }

    private func askTrackingIfUseful() async {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined,
              !storageConsentWasRefused else { return }
        // iOS ignores the request while another window is closing or the app is not active.
        try? await Task.sleep(nanoseconds: 600_000_000)
        guard UIApplication.shared.applicationState == .active else { return }
        _ = await ATTrackingManager.requestTrackingAuthorization()
    }

    /// Someone who just said no to storage in the EU form should not be asked about tracking right after it.
    /// The keys are part of the IAB TCF standard that UMP writes to UserDefaults.
    private var storageConsentWasRefused: Bool {
        let defaults = UserDefaults.standard
        guard defaults.integer(forKey: "IABTCF_gdprApplies") == 1,
              let purposes = defaults.string(forKey: "IABTCF_PurposeConsents") else { return false }
        return !purposes.hasPrefix("1")
    }

    private var trackingText: String {
        switch ATTrackingManager.trackingAuthorizationStatus {
        case .authorized: return "authorized"
        case .denied: return "denied"
        case .restricted: return "restricted"
        case .notDetermined: return "not_determined"
        @unknown default: return "unknown"
        }
    }
}

/// Hands a continuation its answer once; a second answer is dropped.
@MainActor
private final class OneAnswer {
    private var continuation: CheckedContinuation<Bool, Never>?

    init(_ continuation: CheckedContinuation<Bool, Never>) {
        self.continuation = continuation
    }

    func give(_ value: Bool) {
        continuation?.resume(returning: value)
        continuation = nil
    }
}
