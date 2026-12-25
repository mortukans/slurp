import SwiftUI

/// Not enough coins for a rim or hat: wear it for one level for an ad, or get coins.
/// (The prototype's try card; SCREENS.md 15_rims / 16_hats "Try for one level by ad".)
struct SkinTryScreen: View {
    enum Skin: Equatable {
        /// Rim id, e.g. "copper".
        case rim(id: String, name: String)
        /// Hat sprite, e.g. "hat_antenna".
        case hat(id: String)
    }

    let skin: Skin
    let coinsMissing: Int
    var canWatchAd: Bool = true
    let onTry: () -> Void
    let onGetCoins: () -> Void
    let onClose: () -> Void

    private var title: String {
        switch skin {
        case .rim(_, let name): return name
        case .hat(let id): return L("hat.\(id)")
        }
    }

    var body: some View {
        ScrOverlayPanel(title: title, onClose: onClose) { compact in
            VStack(spacing: compact ? 10 : 14) {
                picture(compact: compact)
                ScrPanelText(text: scrL(coinsMissing == 1 ? "album.poor.one" : "album.poor", ["n": coinsMissing]), size: 17)
                if canWatchAd {
                    GlossyButton(L("album.try"), color: .teal, icon: "video.fill", action: onTry)
                }
                GlossyButton(L("album.get"), color: .amber, icon: "coin", action: onGetCoins)
            }
        }
    }

    @ViewBuilder
    private func picture(compact: Bool) -> some View {
        switch skin {
        case .rim(let id, _):
            // B-035: the same full bowl with noodles as the rim tiles.
            NoodleBowlArt.picture("bowl_\(id)_full")
                .resizable()
                .scaledToFit()
                .frame(width: compact ? 110 : 150, height: compact ? 110 : 150)
                .accessibilityHidden(true)
        case .hat(let id):
            ScrUdo(pose: "udo_idle", hat: id, width: compact ? 96 : 130)
                .frame(height: compact ? 124 : 168, alignment: .bottom)
        }
    }
}

#Preview("Try a hat") {
    ZStack {
        ScrPreviewBackdrop()
        SkinTryScreen(skin: .hat(id: "hat_antenna"), coinsMissing: 320, onTry: {}, onGetCoins: {}, onClose: {})
    }
}

#Preview("Try a rim") {
    ZStack {
        ScrPreviewBackdrop()
        SkinTryScreen(skin: .rim(id: "copper", name: "Copper Pot"), coinsMissing: 700, onTry: {}, onGetCoins: {}, onClose: {})
    }
}
