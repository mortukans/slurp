import SwiftUI

/// The three helpers. Raw values match the prototype's save keys and the strings ("play.hint", "refill.sticks").
enum ScreenHelperKind: String, CaseIterable, Identifiable {
    case hint, sticks, peek

    var id: String { rawValue }

    /// Sprite in Assets.xcassets/Sprites.
    var image: String {
        switch self {
        case .hint: return "bulb"
        case .sticks: return "chopsticks"
        case .peek: return "peek"
        }
    }

    var title: String { L("play.\(rawValue)") }
    var refillText: String { L("refill.\(rawValue)") }

    /// GAME-DESIGN 7: 60 / 120 / 90 coins (remote config may change them; pass the live price to the screens).
    var defaultPrice: Int {
        switch self {
        case .hint: return 60
        case .sticks: return 120
        case .peek: return 90
        }
    }
}

/// 26_refill: tap on a helper with 0 left. What it does, one for an ad, or one for coins.
struct HelperRefillScreen: View {
    let helper: ScreenHelperKind
    let price: Int
    /// False hides the ad button (no ad loaded).
    var canWatchAd: Bool = true
    let onWatchAd: () -> Void
    let onBuy: () -> Void
    let onClose: () -> Void

    var body: some View {
        ScrOverlayPanel(title: helper.title, onClose: onClose) { compact in
            VStack(spacing: compact ? 10 : 14) {
                Image(helper.image)
                    .resizable()
                    .scaledToFit()
                    .frame(height: compact ? 80 : 104)
                    .accessibilityHidden(true)
                ScrPanelText(text: helper.refillText, size: 17)
                    .padding(.bottom, 4)
                if canWatchAd {
                    GlossyButton(L("refill.ad"), color: .teal, icon: "video.fill", action: onWatchAd)
                }
                GlossyButton("\(price)", color: .amber, icon: "coin", action: onBuy)
                    .accessibilityLabel(scrL("fail.revive.coins", ["n": price]))
            }
        }
    }
}

#Preview("Refill, chopsticks") {
    ZStack {
        ScrPreviewBackdrop()
        HelperRefillScreen(helper: .sticks, price: 120, onWatchAd: {}, onBuy: {}, onClose: {})
    }
}
