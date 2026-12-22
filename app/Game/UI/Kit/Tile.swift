import SwiftUI

/// A grid cell of the collection screens (paintings, rims, hats). Selected = green ring; locked = darkened.
struct Tile<Content: View>: View {
    private let selected: Bool
    private let locked: Bool
    private let content: Content

    init(selected: Bool = false, locked: Bool = false, @ViewBuilder content: () -> Content) {
        self.selected = selected
        self.locked = locked
        self.content = content()
    }

    var body: some View {
        let radius = SlurpTokens.number("radii.tile", 22)
        content
            .padding(.horizontal, 5)
            .padding(.top, 9)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity, minHeight: 118)
            .overlay {
                if locked {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill(Color(hex: 0x422448, opacity: 0.55))
                        .allowsHitTesting(false)
                }
            }
            .background(
                CreamPlate(
                    radius: radius,
                    edge: selected ? 4 : 3,
                    lip: 5,
                    top: SlurpPalette.panelTop,
                    bottom: SlurpPalette.tileBottom,
                    ring: selected ? SlurpPalette.herb : nil,
                    ringLip: selected ? SlurpPalette.herbDark : nil,
                    shadowRadius: 0,
                    shadowY: 0,
                    shadowOpacity: 0
                )
            )
            .padding(.bottom, 6)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The square cream buttons on the map sides (Daily Bowl, Midnight Menu, Gift, No ads), label chip under it.
struct SideButton: View {
    @Environment(\.slurpFeedback) private var feedback
    let image: String
    let title: String
    var showsDot: Bool = false
    var size: CGFloat = 60
    let action: () -> Void

    init(image: String, title: String, showsDot: Bool = false, size: CGFloat = 60, action: @escaping () -> Void) {
        self.image = image
        self.title = title
        self.showsDot = showsDot
        self.size = size
        self.action = action
    }

    var body: some View {
        Button {
            feedback.tap()
            action()
        } label: {
            VStack(spacing: 5) {
                SlurpImage(image)
                    .frame(width: size * 0.78, height: size * 0.78)
                    .accessibilityHidden(true)
                    .frame(width: size, height: size)
                    .background(CreamPlate(radius: size * 0.37, edge: 3, lip: 5, top: SlurpPalette.panelTop, bottom: Color(hex: 0xF7DCB0), shadowRadius: 7, shadowY: 11, shadowOpacity: 0.4))
                    .overlay(alignment: .topTrailing) {
                        if showsDot { NoticeDot().offset(x: 4, y: -6) }
                    }
                    .padding(.bottom, 5)
                Text(title)
                    .font(SlurpFont.display(12.5))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.center)
                    .lineSpacing(-2)
                    .fixedSize()
                    .padding(.horizontal, 7)
                    .padding(.top, 3)
                    .padding(.bottom, 4)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(SlurpPalette.chipBackground))
            }
            .frame(minWidth: 66)
            .contentShape(Rectangle())
        }
        .buttonStyle(SinkStyle())
        .accessibilityLabel(title)
    }
}

/// A helper in the bottom bar of the play screen (Hint, Chopsticks, Peek) with its count.
struct HelperButton: View {
    @Environment(\.slurpFeedback) private var feedback
    let image: String
    let title: String
    let count: Int
    var active: Bool = false
    var compact: Bool = false
    let action: () -> Void

    init(image: String, title: String, count: Int, active: Bool = false, compact: Bool = false, action: @escaping () -> Void) {
        self.image = image
        self.title = title
        self.count = count
        self.active = active
        self.compact = compact
        self.action = action
    }

    var body: some View {
        Button {
            feedback.tap()
            action()
        } label: {
            SlurpImage(image)
                .frame(width: 52, height: compact ? 37 : 44)
                .accessibilityHidden(true)
                .frame(width: 64, height: compact ? 46 : 54)
                .background(CreamPlate(
                    radius: 21, edge: 3, lip: 5,
                    top: active ? Color(hex: 0xFFE08A) : SlurpPalette.panelTop,
                    bottom: active ? SlurpPalette.gold : Color(hex: 0xF6D9AA),
                    shadowRadius: 6, shadowY: 10, shadowOpacity: 0.4
                ))
                .overlay(alignment: .topTrailing) {
                    CountBadge(count: count).offset(x: 6, y: -9)
                }
                .frame(width: 74, height: compact ? 56 : 64)
                .contentShape(Rectangle())
        }
        .buttonStyle(SinkStyle())
        .accessibilityLabel("\(title), \(count)")
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

/// Moves the label 4 pt down while pressed (style.css .sbtn:active .ic).
struct SinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? 4 : 0)
            .animation(.interpolatingSpring(stiffness: 900, damping: 22), value: configuration.isPressed)
    }
}

/// The On/Off switch; the word is inside, so colour is never the only signal.
struct SlurpSwitch: View {
    @Environment(\.slurpFeedback) private var feedback
    @Binding var isOn: Bool

    init(isOn: Binding<Bool>) {
        _isOn = isOn
    }

    var body: some View {
        Button {
            feedback.tap()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.6)) { isOn.toggle() }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? Color(hex: 0x2D8822) : Color(hex: 0xB39A9C))
                    .overlay(Capsule().stroke(Color(hex: 0x320A1E, opacity: 0.25), lineWidth: 2).blur(radius: 1.5).offset(y: 1.5).mask(Capsule()))
                Text(isOn ? L("set.on") : L("set.off"))
                    .font(SlurpFont.heavy(13))
                    .foregroundStyle(isOn ? Color.white : Color(hex: 0x2D0F22))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: isOn ? .leading : .trailing)
                    .padding(.horizontal, 10)
                Circle()
                    .fill(LinearGradient(colors: [.white, Color(hex: 0xEADAC6)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: Color(hex: 0x320A1E, opacity: 0.4), radius: 2, x: 0, y: 3)
                    .frame(width: 30, height: 30)
                    .padding(3)
            }
            .frame(width: 66, height: 36)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: $isOn) { EmptyView() }
        }
    }
}

/// A settings line: title on the left, switch on the right, dashed line below (style.css .set).
struct SettingRow: View {
    let title: String
    @Binding var isOn: Bool
    var showsDivider: Bool = true

    var body: some View {
        HStack {
            Text(title)
                .font(SlurpFont.body(17))
                .foregroundStyle(SlurpPalette.ink)
            Spacer(minLength: 8)
            SlurpSwitch(isOn: $isOn)
        }
        .padding(.horizontal, 4)
        .frame(minHeight: 54)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Line()
                    .stroke(SlurpPalette.dashed, style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                    .frame(height: 2)
            }
        }
        .accessibilityRepresentation {
            Toggle(title, isOn: $isOn)
        }
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}

/// The orange progress bar with a label inside ("Painting 6 of 10").
struct SlurpProgressBar: View {
    let fraction: Double
    let label: String
    var height: CGFloat = 22

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(SlurpPalette.progressTrack)
                    .overlay(Capsule().stroke(Color(hex: 0x5A2814, opacity: 0.2), lineWidth: 3).blur(radius: 2).offset(y: 2).mask(Capsule()))
                Capsule()
                    .fill(LinearGradient(colors: [Color(hex: 0xFFD45C), Color(hex: 0xF08C00)], startPoint: .top, endPoint: .bottom))
                    .overlay(Capsule().stroke(Color.white.opacity(0.6), lineWidth: 1.5).mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .center)))
                    .frame(width: max(height, proxy.size.width * min(1, max(0, fraction))))
                    .opacity(fraction > 0 ? 1 : 0)
                Text(label)
                    .font(SlurpFont.heavy(13.5))
                    .foregroundStyle(SlurpPalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

/// A white number box (best run, streak) used on daily, menu and end panels.
struct StatBox: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 0) {
            Text(value)
                .font(SlurpFont.display(27))
                .foregroundStyle(SlurpPalette.title)
            Text(label)
                .font(SlurpFont.body(13.5))
                .foregroundStyle(SlurpPalette.inkSoft)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 9)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color(hex: 0xEFD4AA), lineWidth: 2))
        )
        .accessibilityElement(children: .combine)
    }
}

private struct KitControlsDemo: View {
    @State private var sound = true
    @State private var music = false

    init() {}

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                    Tile(selected: true) { Image("bowl_lantern_empty").resizable().scaledToFit().frame(width: 80) }
                    Tile { Image("painting_05_big-lemon").resizable().scaledToFit().frame(width: 80) }
                    Tile(locked: true) { Image("painting_06_olive-branch").resizable().scaledToFit().frame(width: 80) }
                }
                HStack(spacing: 30) {
                    SideButton(image: "icon_calendar", title: L("home.daily"), showsDot: true) {}
                    SideButton(image: "moon", title: L("home.menu").replacingOccurrences(of: " ", with: "\n")) {}
                }
                HStack(spacing: 20) {
                    HelperButton(image: "bulb", title: L("play.hint"), count: 3) {}
                    HelperButton(image: "chopsticks", title: L("play.sticks"), count: 0) {}
                    HelperButton(image: "peek", title: L("play.peek"), count: 2, active: true) {}
                }
                VStack(spacing: 0) {
                    SettingRow(title: L("set.sound"), isOn: $sound)
                    SettingRow(title: L("set.music"), isOn: $music, showsDivider: false)
                }
                .padding()
                .background(CreamPlate())
                SlurpProgressBar(fraction: 0.6, label: L("win.art.progress", ["n": 6]))
                HStack { StatBox(value: "12", label: L("daily.streak")); StatBox(value: "31", label: L("daily.best")) }
            }
            .padding(20)
        }
        .background(SlurpPalette.night)
    }
}

#Preview("Tiles and controls") {
    KitControlsDemo()
}
