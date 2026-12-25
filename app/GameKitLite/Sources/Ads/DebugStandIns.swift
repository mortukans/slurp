#if DEBUG
import UIKit

/// DEBUG builds only: launch arguments that make rare moments happen, for the UI tests (SlurpUITests/StandInTests).
/// -adpage         mock ads are a real full-screen page over the game (like AdMob's), not only a pause
/// -latead         the first mock interstitial "does not come", then appears 3 s later over the game
/// -slowconsent    Google's form takes 20 s to load
/// -missatt        Apple's tracking question cannot be asked the first time
/// -bannerfail     the first banner request fails (wrong unit)
/// -purchasehangs  iOS never answers the first purchase
/// -slowstars      3 s between the star sounds on the win panel
@MainActor
enum DebugStandIns {
    static func isOn(_ name: String) -> Bool { ProcessInfo.processInfo.arguments.contains(name) }

    /// Read by the invisible readout.
    static var starSounds = 0
    static var adsShown = 0
    static var bannersLoaded = 0
    static var bannersFailed = 0
    static var didMissTracking = false
    static var formsTooLate = 0

    /// A page on top of everything for `seconds`. The view under it disappears and appears again, as with AdMob.
    static func showAdPage(seconds: Double) async {
        guard let presenter = TopViewController.find() else { return }
        let page = UIViewController()
        page.view.backgroundColor = .systemIndigo
        page.modalPresentationStyle = .fullScreen
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            presenter.present(page, animated: true) { done.resume() }
        }
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            page.dismiss(animated: true) { done.resume() }
        }
    }
}
#endif
