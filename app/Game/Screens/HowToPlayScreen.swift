import SwiftUI

/// 27_howto: How to play, opened from Settings. Four numbered sentences and Got it.
struct HowToPlayScreen: View {
    let onClose: () -> Void

    var body: some View {
        ScrOverlayPanel(title: L("help.title"), onClose: onClose) { compact in
            VStack(spacing: compact ? 14 : 20) {
                VStack(alignment: .leading, spacing: compact ? 8 : 14) {
                    ForEach(1...4, id: \.self) { i in
                        HStack(alignment: .top, spacing: 12) {
                            ScrNumberBadge(number: i)
                            Text(L("help.\(i)"))
                                .font(SlurpFont.heavy(compact ? 16 : 17.5))
                                .foregroundStyle(ScrColor.text)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 4)
                GlossyButton(L("twist.ok"), color: .green, action: onClose)
            }
        }
    }
}

/// Green round badge with a number (".ben i" in the prototype).
struct ScrNumberBadge: View {
    let number: Int

    var body: some View {
        Text("\(number)")
            .font(SlurpFont.display(16))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(
                Circle()
                    .fill(LinearGradient(colors: [ScrColor.plus, ScrColor.herb], startPoint: .top, endPoint: .bottom))
                    .background(Circle().fill(ScrColor.herbDark).offset(y: 2))
            )
            .accessibilityHidden(true)
    }
}

#Preview("How to play") {
    ZStack {
        ScrPreviewBackdrop()
        HowToPlayScreen(onClose: {})
    }
}
