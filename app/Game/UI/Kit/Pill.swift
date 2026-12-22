import SwiftUI

/// The dark plum capsule behind HUD values (style.css .pill).
struct PillBackground: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: SlurpTokens.number("radii.pill", 19), style: .continuous)
        shape
            .fill(LinearGradient(colors: [SlurpPalette.hudPillTop, SlurpPalette.hudPill], startPoint: .top, endPoint: .bottom))
            .overlay(
                shape.stroke(Color.white.opacity(0.28), lineWidth: 1.5)
                    .mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .center))
            )
            .background(shape.fill(SlurpPalette.pillLip).offset(y: 3))
            .shadow(color: Color(hex: 0x140218, opacity: 0.3), radius: 5, x: 0, y: 6)
    }
}

/// Dark HUD pill with an optional picture: coins, stars, level. `icon` is an asset name or an SF Symbol.
struct Pill: View {
    private let text: String
    private let icon: String?
    private let trailingIcon: String?
    private let height: CGFloat

    init(_ text: String, icon: String? = nil, trailingIcon: String? = nil, height: CGFloat = 44) {
        self.text = text
        self.icon = icon
        self.trailingIcon = trailingIcon
        self.height = height
    }

    var body: some View {
        HStack(spacing: 6) {
            if let icon = icon {
                SlurpImage(icon)
                    .frame(width: 30, height: 30)
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(SlurpFont.display(17))
                .foregroundStyle(Color.white)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
            if let trailing = trailingIcon {
                SlurpImage(trailing)
                    .foregroundStyle(Color(hex: 0x8ADE4C))
                    .frame(width: 15, height: 15)
                    .fontWeight(.black)
                    .accessibilityHidden(true)
            }
        }
        .padding(.leading, icon == nil ? 13 : 6)
        .padding(.trailing, 13)
        .frame(height: height)
        .background(PillBackground())
        .accessibilityElement(children: .combine)
    }
}

/// Coin pill with a green plus; tapping opens the shop.
struct CoinPill: View {
    @Environment(\.slurpFeedback) private var feedback
    let coins: Int
    var onTap: (() -> Void)?

    init(coins: Int, onTap: (() -> Void)? = nil) {
        self.coins = coins
        self.onTap = onTap
    }

    var body: some View {
        if let onTap = onTap {
            Button {
                feedback.tap()
                onTap()
            } label: {
                Pill("\(coins)", icon: "coin", trailingIcon: SlurpIcon.plus)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("gift.coins", ["n": coins]))
            .accessibilityHint(L("shop.title"))
        } else {
            Pill("\(coins)", icon: "coin")
                .accessibilityLabel(L("gift.coins", ["n": coins]))
        }
    }
}

/// Three hearts in a pill; in a practice level a single heart and "Free practice".
struct HeartsPill: View {
    let hearts: Int
    var maxHearts: Int = 3
    var practice: Bool = false

    var body: some View {
        HStack(spacing: 1) {
            if practice {
                Image("heart_full").resizable().scaledToFit().frame(width: 29, height: 29)
                Text(L("play.safe"))
                    .font(SlurpFont.display(14))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.leading, 4)
                    .padding(.trailing, 5)
            } else {
                ForEach(0..<maxHearts, id: \.self) { index in
                    Image(index < hearts ? "heart_full" : "heart_empty")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 29, height: 29)
                        .scaleEffect(index < hearts ? 1 : 0.9)
                        .slurpMotion(.spring(response: 0.3, dampingFraction: 0.4), value: hearts)
                }
            }
        }
        .padding(.horizontal, 9)
        .frame(height: 40)
        .background(PillBackground())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(practice ? L("play.safe") : slurpA11y("a11y.hearts", "{n} of {m} hearts", ["n": hearts, "m": maxHearts]))
    }
}

/// The small dark rounded label under the HUD ("Level 26", "Hard bowl") and under side buttons.
struct LabelChip<Content: View>: View {
    private let content: Content
    private let radius: CGFloat

    init(radius: CGFloat = 14, @ViewBuilder content: () -> Content) {
        self.radius = radius
        self.content = content()
    }

    var body: some View {
        content
            .padding(.horizontal, 12)
            .padding(.top, 5)
            .padding(.bottom, 6)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(SlurpPalette.chipBackground))
    }
}

/// Red count bubble on helpers and side buttons; green "+" when empty.
struct CountBadge: View {
    let count: Int

    var body: some View {
        Text(count > 0 ? "\(count)" : "+")
            .font(SlurpFont.display(14))
            .foregroundStyle(Color.white)
            .padding(.horizontal, 5)
            .frame(minWidth: 25, minHeight: 25)
            .background(
                Capsule().fill(count > 0 ? Color(hex: 0xD92C24) : Color(hex: 0x2D8822))
                    .overlay(Capsule().stroke(Color.white, lineWidth: 2.5))
            )
    }
}

/// The red dot that says "something waits here".
struct NoticeDot: View {
    var body: some View {
        Circle()
            .fill(SlurpPalette.dot)
            .overlay(Circle().stroke(Color.white, lineWidth: 3))
            .frame(width: 21, height: 21)
            .accessibilityHidden(true)
    }
}

#Preview("Pills") {
    VStack(spacing: 16) {
        HStack {
            CoinPill(coins: 2480) {}
            Spacer()
            Pill("241", icon: "star_won")
        }
        HStack {
            HeartsPill(hearts: 2)
            HeartsPill(hearts: 3, practice: true)
        }
        LabelChip {
            VStack(alignment: .leading, spacing: 0) {
                Text(L("play.level", ["n": 140])).font(SlurpFont.display(16)).foregroundStyle(.white)
                Text(L("play.hard")).font(SlurpFont.display(12)).foregroundStyle(SlurpPalette.hardGold)
            }
        }
        HStack { CountBadge(count: 3); CountBadge(count: 0); NoticeDot() }
    }
    .padding()
    .background(SlurpPalette.night)
}
