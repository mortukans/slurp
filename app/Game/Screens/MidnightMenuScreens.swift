import SwiftUI

/// 13_midnight: the Midnight Menu start pop-up over the map (endless mode, opens after level 10).
struct MidnightMenuScreen: View {
    /// Best run so far, in noodles slurped.
    let bestRun: Int
    let onStart: () -> Void
    let onClose: () -> Void

    var body: some View {
        ScrOverlayPanel(title: L("menu.title"), onClose: onClose) { compact in
            VStack(spacing: compact ? 10 : 16) {
                Image("moon")
                    .resizable()
                    .scaledToFit()
                    .frame(height: compact ? 96 : 124)
                    .accessibilityHidden(true)
                ScrPanelText(text: L("menu.text"), size: 17.5)
                ScrStatBox(value: "\(bestRun)", label: L("menu.best"))
                GlossyButton(L("menu.start"), color: .plum, size: .big, action: onStart)
                    .padding(.top, 4)
            }
        }
    }
}

/// 25_midnight_over: "Kitchen closed", the end of a Midnight Menu run. No close button: Map or Play again.
struct MidnightOverScreen: View {
    let slurped: Int
    let bowlsEmptied: Int
    let bestRun: Int
    let isNewBest: Bool
    /// Coins paid for the run (4 per bowl + 1 per 5 noodles, max 120).
    let coins: Int
    let onMap: () -> Void
    let onPlayAgain: () -> Void

    var body: some View {
        ScrOverlayPanel(title: L("menu.over")) { compact in
            VStack(spacing: compact ? 6 : 10) {
                Image("udo_sleep")
                    .resizable()
                    .scaledToFit()
                    .frame(height: compact ? 92 : 128)
                    .accessibilityHidden(true)
                VStack(spacing: 0) {
                    Text("\(slurped)")
                        .font(SlurpFont.display(compact ? 46 : 56))
                        .foregroundStyle(ScrColor.titleRed)
                        .monospacedDigit()
                    (Text(L(slurped == 1 ? "menu.slurped.one" : "menu.slurped")).foregroundColor(ScrColor.panelText)
                     + Text(isNewBest && slurped > 0 ? "  " + L("menu.newbest") : "").foregroundColor(ScrColor.herbDark))
                        .font(SlurpFont.heavy(17))
                        .multilineTextAlignment(.center)
                }
                .accessibilityElement(children: .combine)
                HStack(spacing: 10) {
                    ScrStatBox(value: "\(bowlsEmptied)", label: L("menu.bowls"))
                    ScrStatBox(value: "\(bestRun)", label: L("menu.best"))
                }
                HStack(spacing: 8) {
                    Image("coin").resizable().scaledToFit().frame(width: 38, height: 38)
                    Text("+\(coins)")
                        .font(SlurpFont.display(29))
                        .foregroundStyle(ScrColor.gainBrown)
                }
                .padding(.vertical, compact ? 2 : 6)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(scrL("toast.coins", ["n": coins]))
                GeometryReader { geo in
                    HStack(spacing: 12) {
                        GlossyButton(L("fail.home"), color: .plum, action: onMap)
                            .frame(width: (geo.size.width - 12) * 0.4)
                        GlossyButton(L("menu.again"), color: .green, action: onPlayAgain)
                            .frame(width: (geo.size.width - 12) * 0.6)
                    }
                }
                .frame(height: 64)
            }
        }
    }
}

#Preview("Midnight Menu") {
    ZStack {
        ScrPreviewBackdrop()
        MidnightMenuScreen(bestRun: 0, onStart: {}, onClose: {})
    }
}

#Preview("Midnight Menu, kitchen closed") {
    ZStack {
        ScrPreviewBackdrop()
        MidnightOverScreen(slurped: 87, bowlsEmptied: 5, bestRun: 87, isNewBest: true, coins: 37, onMap: {}, onPlayAgain: {})
    }
}
