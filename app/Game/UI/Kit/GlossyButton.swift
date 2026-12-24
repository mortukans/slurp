import SwiftUI

/// Button sizes of the prototype: .btn.sm, .btn, .btn.big.
enum GlossySize {
    case small, regular, big

    var height: CGFloat {
        switch self {
        case .small: return 44
        case .regular: return 52
        case .big: return 64
        }
    }

    var fontSize: CGFloat {
        switch self {
        case .small: return SlurpTokens.number("type.buttonSmall.size", 16)
        case .regular: return SlurpTokens.number("type.button.size", 20)
        case .big: return SlurpTokens.number("type.buttonBig.size", 26)
        }
    }

    var radius: CGFloat {
        switch self {
        case .small: return SlurpTokens.number("radii.buttonSmall", 19)
        case .regular: return SlurpTokens.number("radii.button", 24)
        case .big: return SlurpTokens.number("radii.buttonBig", 30)
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .small: return 15
        case .regular: return 22
        case .big: return 34
        }
    }
}

/// The glossy face: 3-colour gradient, a shine on top, a darker lip under it. The face sinks 5 pt on press,
/// the lip stays, so the lip "disappears" under the face (style.css .btn and .btn:active).
struct GlossyFace<Label: View>: View {
    let color: GlossyColor
    let radius: CGFloat
    let isPressed: Bool
    let label: Label

    private static var lipDepth: CGFloat { SlurpTokens.number("shadow.buttonLip", 6) }
    private static var pressDepth: CGFloat { lipDepth - SlurpTokens.number("shadow.buttonPressedLip", 1) }

    init(color: GlossyColor, radius: CGFloat, isPressed: Bool, @ViewBuilder label: () -> Label) {
        self.color = color
        self.radius = radius
        self.isPressed = isPressed
        self.label = label()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let sink = isPressed ? GlossyFace.pressDepth : 0
        label
            .background(
                shape.fill(
                    LinearGradient(
                        stops: [.init(color: color.top, location: 0), .init(color: color.bottom, location: 0.62)],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .overlay(alignment: .top) {
                    GeometryReader { proxy in
                        RoundedRectangle(cornerRadius: min(16, radius * 0.66), style: .continuous)
                            .fill(LinearGradient(
                                colors: [Color.white.opacity(0.62), Color.white.opacity(0.10)],
                                startPoint: .top, endPoint: .bottom
                            ))
                            .frame(height: proxy.size.height * 0.34)
                            .padding(.horizontal, min(12, proxy.size.width * 0.15))
                            .padding(.top, min(5, proxy.size.height * 0.09))
                    }
                    .allowsHitTesting(false)
                }
                .overlay(
                    shape.strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                        .blendMode(.overlay)
                )
            )
            .offset(y: sink)
            .background(
                ZStack {
                    shape.fill(Color(hex: 0x28081E, opacity: 0.28))
                        .padding(-2)
                        .offset(y: GlossyFace.lipDepth)
                    shape.fill(color.lip).offset(y: GlossyFace.lipDepth)
                }
                .shadow(color: Color(hex: 0x1E0418, opacity: isPressed ? 0.25 : 0.34), radius: isPressed ? 4 : 9, x: 0, y: isPressed ? 4 : 8)
            )
            .padding(.bottom, GlossyFace.lipDepth)
            .animation(.interpolatingSpring(stiffness: 900, damping: 22), value: isPressed)
    }
}

/// ButtonStyle form of the glossy button, for custom labels: `Button { } label: { ... }.buttonStyle(GlossyStyle(color: .teal))`.
struct GlossyStyle: ButtonStyle {
    var color: GlossyColor = .green
    var size: GlossySize = .regular
    var wide = false
    var minHeight: CGFloat?
    var fontSize: CGFloat?
    /// Side padding of the label; nil = the size's own (prototype .btn padding 0 22px).
    var padding: CGFloat?
    var lines = 2

    func makeBody(configuration: Configuration) -> some View {
        GlossyFace(color: color, radius: size.radius, isPressed: configuration.isPressed) {
            configuration.label
                .font(SlurpFont.display(fontSize ?? size.fontSize))
                .foregroundStyle(Color.white)
                .slurpTextOutline(color.lip)
                .lineLimit(lines)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, padding ?? size.horizontalPadding)
                .frame(maxWidth: wide ? .infinity : nil, minHeight: minHeight ?? size.height)
                .contentShape(Rectangle())
        }
        .scaleEffect(configuration.isPressed ? 0.985 : 1)
    }
}

/// The studio button in six colours. `icon` is an asset name ("coin") or an SF Symbol (SlurpIcon.video).
struct GlossyButton: View {
    @Environment(\.slurpFeedback) private var feedback
    @Environment(\.isEnabled) private var isEnabled

    private let title: String
    private let subtitle: String?
    private let color: GlossyColor
    private let icon: String?
    private let size: GlossySize
    private let wide: Bool
    private let minHeight: CGFloat?
    private let fontSize: CGFloat?
    private let padding: CGFloat?
    private let iconSide: CGFloat?
    private let lines: Int
    private let accessibility: String?
    private let action: () -> Void

    /// - Parameter accessibilityLabel: what VoiceOver reads instead of title and subtitle
    ///   (for a bare price like "90" with the coin icon: "90 coins").
    init(
        _ title: String,
        subtitle: String? = nil,
        color: GlossyColor = .green,
        icon: String? = nil,
        size: GlossySize = .regular,
        wide: Bool = true,
        minHeight: CGFloat? = nil,
        fontSize: CGFloat? = nil,
        padding: CGFloat? = nil,
        iconSide: CGFloat? = nil,
        lines: Int = 2,
        accessibilityLabel: String? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.subtitle = subtitle
        self.color = color
        self.icon = icon
        self.size = size
        self.wide = wide
        self.minHeight = minHeight
        self.fontSize = fontSize
        self.padding = padding
        self.iconSide = iconSide
        self.lines = lines
        self.accessibility = accessibilityLabel
        self.action = action
    }

    var body: some View {
        Button {
            feedback.tap()
            action()
        } label: {
            HStack(spacing: 9) {
                if let icon = icon {
                    SlurpImage(icon)
                        .frame(width: iconSize, height: iconSize)
                        .shadow(color: Color(hex: 0x28061E, opacity: 0.42), radius: 0, x: 0, y: 1.7)
                        .accessibilityHidden(true)
                }
                VStack(spacing: 0) {
                    Text(title)
                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(SlurpFont.heavy(size == .big ? 17 : 13))
                    }
                }
            }
        }
        .buttonStyle(GlossyStyle(color: isEnabled ? color : .grey, size: size, wide: wide, minHeight: minHeight, fontSize: fontSize,
                                 padding: padding, lines: lines))
        .accessibilityLabel(accessibility ?? subtitle.map { "\(title), \($0)" } ?? title)
    }

    private var iconSize: CGFloat {
        if let side = iconSide { return side }
        switch size {
        case .small: return 20
        case .regular: return 26
        case .big: return 30
        }
    }
}

/// A square glossy button with one icon (pause, close). `icon` is an asset name or an SF Symbol.
struct GlossyIconButton: View {
    @Environment(\.slurpFeedback) private var feedback

    private let icon: String
    private let color: GlossyColor
    private let size: CGFloat
    private let accessibility: String?
    private let action: () -> Void

    init(icon: String, color: GlossyColor = .plum, size: CGFloat = 52, accessibilityLabel: String? = nil, action: @escaping () -> Void) {
        self.icon = icon
        self.color = color
        self.size = size
        self.accessibility = accessibilityLabel
        self.action = action
    }

    var body: some View {
        Button {
            feedback.tap()
            action()
        } label: {
            SlurpImage(icon)
                .foregroundStyle(Color.white)
                .frame(width: size * 0.42, height: size * 0.42)
                .shadow(color: Color(hex: 0x28061E, opacity: 0.42), radius: 0, x: 0, y: 1.7)
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(IconStyle(color: color, radius: size * 0.37))
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityLabel(accessibility ?? GlossyIconButton.spokenName(icon))
    }

    /// VoiceOver names of the kit's icons when the caller gives none.
    private static func spokenName(_ icon: String) -> String {
        switch icon {
        case SlurpIcon.close: return L("ad.close")
        case SlurpIcon.pause: return slurpA11y("a11y.pause", "Pause")
        case SlurpIcon.play: return L("pause.resume")
        case SlurpIcon.restart: return L("pause.restart")
        case SlurpIcon.home: return L("pause.home")
        case SlurpIcon.back: return slurpA11y("a11y.back", "Back")
        case SlurpIcon.video: return L("ad.reward")
        default: return icon
        }
    }

    private struct IconStyle: ButtonStyle {
        let color: GlossyColor
        let radius: CGFloat

        func makeBody(configuration: Configuration) -> some View {
            GlossyFace(color: color, radius: radius, isPressed: configuration.isPressed) {
                configuration.label
            }
        }
    }
}

#Preview("Buttons") {
    ScrollView {
        VStack(spacing: 14) {
            ForEach(GlossyColor.allCases, id: \.self) { color in
                GlossyButton(color.rawValue.capitalized, color: color) {}
            }
            GlossyButton(L("home.play"), subtitle: L("home.level", ["n": 87]), size: .big, wide: false) {}
            GlossyButton(L("fail.revive"), subtitle: L("fail.revive.free"), color: .teal, icon: SlurpIcon.video) {}
            GlossyButton(L("fail.revive.coins", ["n": 90]), color: .amber, icon: "coin") {}
            HStack {
                GlossyButton(L("pause.restart"), color: .amber, icon: SlurpIcon.restart, size: .small) {}
                GlossyButton(L("pause.home"), color: .plum, icon: SlurpIcon.home, size: .small) {}
            }
            HStack(spacing: 20) {
                GlossyIconButton(icon: SlurpIcon.pause) {}
                GlossyIconButton(icon: SlurpIcon.close, color: .red, size: 46) {}
                GlossyButton(L("set.off"), wide: false) {}.disabled(true)
            }
        }
        .padding(20)
    }
    .background(SlurpPalette.night)
}
