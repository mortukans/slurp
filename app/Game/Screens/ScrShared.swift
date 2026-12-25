import SwiftUI

// Small building blocks shared by the screens in this folder. Everything here is prefixed `Scr`
// so it never collides with the UI kit (app/Game/UI/Kit) or the foundation code.
// Colours that are not in SlurpPalette come from tokens.json / the prototype's style.css.

// MARK: - Text

/// `L(key)` with `{name}` placeholders filled in.
func scrL(_ key: String, _ args: [String: CustomStringConvertible] = [:]) -> String {
    var text = L(key)
    for (name, value) in args {
        text = text.replacingOccurrences(of: "{\(name)}", with: value.description)
    }
    return text
}

// MARK: - Colours

enum ScrColor {
    static func hex(_ value: UInt32, _ alpha: Double = 1) -> Color {
        Color(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255,
            opacity: alpha
        )
    }

    static let cardTop = hex(0xFFFAF0)
    static let cardBottom = hex(0xFBE7C6)
    static let tileBottom = hex(0xF9E0B8)
    static let text = hex(0x3A1230)
    static let textSoft = hex(0x64364A)
    static let panelText = hex(0x5F3240)
    static let dash = hex(0xE6C9A0)
    static let statEdge = hex(0xEFD4AA)
    static let chilli = hex(0xEF3E2E)
    static let badgeRed = hex(0xD92C24)
    static let titleRed = hex(0xC4231F)
    static let herb = hex(0x35992A)
    static let herbDark = hex(0x1D6410)
    /// 0x2D8822 (prototype 0x2F8F24): a hair darker so the white "On" reaches 4.5:1.
    static let switchOn = hex(0x2D8822)
    static let switchOff = hex(0xB39A9C)
    static let lip = hex(0xC99A62)
    static let pillTop = hex(0x4A1F5A)
    static let pillBottom = hex(0x2C0F3A)
    static let pillLip = hex(0x17051F)
    static let plus = hex(0x8ADE4C)
    static let chevron = hex(0xA5563A)
    static let gainBrown = hex(0x8A4200)
    static let shadowInk = hex(0x3A0A30)
    static let tabsBack = hex(0x2A0E32, 0.86)

    /// Button colours from tokens.json colors.button: top, bottom, lip.
    static func button(_ color: ScrButtonColor) -> (top: Color, bottom: Color, lip: Color) {
        switch color {
        case .green: return (hex(0x7FD343), hex(0x35992A), hex(0x1D6410))
        case .red: return (hex(0xFF7A5C), hex(0xE02F25), hex(0x96121A))
        case .amber: return (hex(0xFFC94A), hex(0xE88600), hex(0x934A00))
        case .teal: return (hex(0x4FC9C6), hex(0x16808B), hex(0x0A4B56))
        case .plum: return (hex(0xA56FD0), hex(0x6C3790), hex(0x3B1758))
        case .grey: return (hex(0xC9B6B8), hex(0x8F767C), hex(0x5C474E))
        }
    }
}

enum ScrButtonColor { case green, red, amber, teal, plum, grey }

// MARK: - Places

/// Asset names of the six places, in order (world 1 to 6).
enum ScrPlace {
    static let slugs = ["lantern-ramen", "trattoria", "pho-garden", "beach-udon-bar", "zero-g", "royal-banquet"]
    /// Rim ids of the six places, in order.
    static let rims = ["lantern", "nonna", "celadon", "lagoon", "orbit", "royal"]

    static func clamp(_ world: Int) -> Int { min(6, max(1, world)) }
    static func room(_ world: Int) -> String { "room_\(clamp(world))_\(slugs[clamp(world) - 1])" }
    static func tableTile(_ world: Int) -> String { "table_tile_\(clamp(world))_\(slugs[clamp(world) - 1])" }
    static func rim(_ world: Int) -> String { rims[clamp(world) - 1] }
}

// MARK: - Page background (room on top, table below)

/// The background of the list pages: the room of the place in the upper part, the table cloth below.
struct ScrPageBackground: View {
    let world: Int
    var horizon: CGFloat = 0.40

    var body: some View {
        GeometryReader { geo in
            let roomHeight = geo.size.height * horizon
            ZStack(alignment: .top) {
                ScrColor.hex(0x2A1236)
                Image(ScrPlace.tableTile(world))
                    .resizable(resizingMode: .tile)
                    .frame(width: geo.size.width, height: geo.size.height)
                Image(ScrPlace.room(world))
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: roomHeight, alignment: .bottom)
                    .clipped()
                // The front edge of the table.
                LinearGradient(colors: [ScrColor.hex(0xFFF3DC), ScrColor.hex(0xE8C99A)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 12)
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 3)
                    .offset(y: roomHeight - 6)
                // Dark shade at the very top so the title and status bar read well.
                LinearGradient(
                    stops: [
                        .init(color: ScrColor.hex(0x200628, 0.88), location: 0),
                        .init(color: ScrColor.hex(0x200628, 0.55), location: 0.55),
                        .init(color: ScrColor.hex(0x200628, 0), location: 1)
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 150)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Page header

/// "Shop", "Bowls", ... in white on the left, a pill on the right.
struct ScrPageHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(SlurpFont.display(26))
                .foregroundStyle(.white)
                .shadow(color: ScrColor.shadowInk, radius: 0, x: 0, y: 3)
                .shadow(color: ScrColor.hex(0x1E001E, 0.6), radius: 7)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 12)
        .frame(height: 64)
    }
}

// MARK: - HUD pill (coins with "+", stars)

struct ScrHudPill: View {
    let icon: String
    let value: Int
    var showsPlus: Bool = false
    var accessibilityName: String
    /// What VoiceOver reads instead of "<accessibilityName> <value>", e.g. "2505 coins".
    var accessibilityText: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: 32, height: 32)
            // "1240" as on the map and in the prototype: an Int in a LocalizedStringKey would be grouped ("1,240"), B-034.
            Text(verbatim: String(value))
                .font(SlurpFont.display(17))
                .foregroundStyle(.white)
                .monospacedDigit()
                .lineLimit(1)
            if showsPlus {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .black))
                    .foregroundStyle(ScrColor.plus)
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, 14)
        .frame(height: 44)
        .background(
            Capsule()
                .fill(LinearGradient(colors: [ScrColor.pillTop, ScrColor.pillBottom], startPoint: .top, endPoint: .bottom))
                .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 1))
                .background(Capsule().fill(ScrColor.pillLip).offset(y: 3))
                .shadow(color: ScrColor.hex(0x140218, 0.3), radius: 5, y: 5)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText ?? "\(accessibilityName) \(value)")
    }
}

/// Coin pill that opens the shop when tapped (when `action` is given).
struct ScrCoinPill: View {
    @Environment(\.slurpFeedback) private var feedback
    let coins: Int
    var action: (() -> Void)?

    var body: some View {
        if let action {
            Button {
                feedback.tap()
                action()
            } label: {
                ScrHudPill(icon: "coin", value: coins, showsPlus: true, accessibilityName: L("shop.coins"),
                           accessibilityText: L("gift.coins", ["n": coins]))
            }
            .buttonStyle(ScrPressStyle())
            .accessibilityHint(L("shop.title"))
        } else {
            ScrHudPill(icon: "coin", value: coins, showsPlus: true, accessibilityName: L("shop.coins"),
                       accessibilityText: L("gift.coins", ["n": coins]))
        }
    }
}

// MARK: - Cards

/// Cream card with a white edge and a wooden lip (".card" in the prototype).
struct ScrCardBackground: View {
    var radius: CGFloat = 26
    var top: Color = ScrColor.cardTop
    var bottom: Color = ScrColor.cardBottom
    var edge: Color = .white
    var edgeWidth: CGFloat = 3
    var lip: Color = ScrColor.lip
    var lipHeight: CGFloat = 6

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        shape
            .fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
            .overlay(shape.strokeBorder(edge, lineWidth: edgeWidth))
            .background(
                shape.fill(lip)
                    .offset(y: lipHeight)
                    .shadow(color: ScrColor.hex(0x140214, 0.32), radius: 9, y: 7)
            )
    }
}

extension View {
    func scrCard(radius: CGFloat = 26, padding: CGFloat = 14) -> some View {
        self.padding(padding)
            .background(ScrCardBackground(radius: radius))
    }
}

/// White box with a big red number and a small label (".stat").
struct ScrStatBox: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(SlurpFont.display(27))
                .foregroundStyle(ScrColor.titleRed)
                .monospacedDigit()
            Text(label)
                .font(SlurpFont.body(14))
                .foregroundStyle(ScrColor.textSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.white)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(ScrColor.statEdge, lineWidth: 2))
        )
        .accessibilityElement(children: .combine)
    }
}

/// White title over the table (".sec").
struct ScrSectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(SlurpFont.display(20))
            .foregroundStyle(.white)
            .shadow(color: ScrColor.shadowInk, radius: 0, x: 0, y: 2)
            .shadow(color: ScrColor.hex(0x1E001E, 0.7), radius: 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Panel body text (".txt").
struct ScrPanelText: View {
    let text: String
    var size: CGFloat = 16

    var body: some View {
        Text(text)
            .font(SlurpFont.body(size))
            .foregroundStyle(ScrColor.panelText)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Buttons

/// Sinks a little when pressed. For cards, pills and tiles that are buttons as a whole.
struct ScrPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? 3 : 0)
            .animation(.easeOut(duration: 0.09), value: configuration.isPressed)
    }
}

/// A glossy button in the sizes the kit's GlossyButton does not cover (".btn.sm" in tiles and cards).
/// `icon` is an asset name; `systemIcon` an SF Symbol. Height 44 (never smaller, it is a tap target).
struct ScrGlossyButton: View {
    let title: String
    var color: ScrButtonColor = .green
    var icon: String?
    var systemIcon: String?
    var fontSize: CGFloat = 16
    var height: CGFloat = 44
    var radius: CGFloat = 17
    var horizontalPadding: CGFloat = 12
    var fillsWidth: Bool = true
    /// What VoiceOver reads instead of the title (a bare price: "400 coins").
    var spokenLabel: String? = nil
    let action: () -> Void
    @Environment(\.slurpFeedback) private var feedback

    var body: some View {
        Button {
            feedback.tap()
            action()
        } label: {
            HStack(spacing: 6) {
                if let icon {
                    Image(icon).resizable().scaledToFit().frame(width: fontSize + 6, height: fontSize + 6)
                        .accessibilityHidden(true)
                }
                if let systemIcon {
                    Image(systemName: systemIcon).font(.system(size: fontSize, weight: .black))
                        .accessibilityHidden(true)
                }
                if !title.isEmpty {
                    Text(title)
                        .font(SlurpFont.display(fontSize))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, horizontalPadding)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: height)
        }
        .buttonStyle(ScrGlossyStyle(color: color, radius: radius))
        .accessibilityLabel(Text(spokenLabel ?? title))
    }
}

struct ScrGlossyStyle: ButtonStyle {
    let color: ScrButtonColor
    var radius: CGFloat = 17
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let tone = ScrColor.button(isEnabled ? color : .grey)
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return configuration.label
            .shadow(color: tone.lip, radius: 0, x: 0, y: 2)
            .background(
                ZStack(alignment: .top) {
                    shape.fill(LinearGradient(
                        stops: [.init(color: tone.top, location: 0), .init(color: tone.bottom, location: 0.62)],
                        startPoint: .top, endPoint: .bottom))
                    // Shine on the upper third.
                    RoundedRectangle(cornerRadius: max(4, radius - 6), style: .continuous)
                        .fill(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.1)], startPoint: .top, endPoint: .bottom))
                        .frame(height: 13)
                        .padding(.horizontal, 9)
                        .padding(.top, 4)
                }
            )
            .background(
                shape.fill(tone.lip)
                    .offset(y: pressed ? 1 : 5)
                    .shadow(color: ScrColor.hex(0x1E0418, 0.34), radius: pressed ? 3 : 7, y: pressed ? 3 : 7)
            )
            .offset(y: pressed ? 4 : 0)
            .animation(.easeOut(duration: 0.09), value: pressed)
    }
}

// MARK: - Switch with "On" / "Off" written on it

struct ScrSwitch: View {
    let label: String
    @Binding var isOn: Bool
    @Environment(\.slurpFeedback) private var feedback

    var body: some View {
        Button {
            feedback.tap()
            isOn.toggle()
        } label: {
            HStack(spacing: 12) {
                Text(label)
                    .font(SlurpFont.heavy(17))
                    .foregroundStyle(ScrColor.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                knob
            }
            .frame(minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(label, isOn: $isOn)
        }
    }

    private var knob: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(isOn ? ScrColor.switchOn : ScrColor.switchOff)
                .overlay(Capsule().stroke(ScrColor.hex(0x320A1E, 0.25), lineWidth: 1))
            Text(isOn ? L("set.on") : L("set.off"))
                .font(SlurpFont.heavy(14))
                .foregroundStyle(isOn ? .white : ScrColor.hex(0x2D0F22))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: isOn ? .leading : .trailing)
                .padding(.horizontal, 10)
            Circle()
                .fill(LinearGradient(colors: [.white, ScrColor.hex(0xEADAC6)], startPoint: .top, endPoint: .bottom))
                .shadow(color: ScrColor.hex(0x320A1E, 0.4), radius: 2, y: 2)
                .frame(width: 30, height: 30)
                .padding(3)
        }
        .frame(width: 70, height: 36)
        .animation(.spring(response: 0.25, dampingFraction: 0.7), value: isOn)
    }
}

/// Dashed line between rows (".set" border).
struct ScrDashedDivider: View {
    var body: some View {
        Line()
            .stroke(ScrColor.dash, style: StrokeStyle(lineWidth: 2, dash: [7, 6]))
            .frame(height: 2)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: 0, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}

// MARK: - Segmented tabs (".tabs")

struct ScrTabs<Tab: Hashable>: View {
    let tabs: [(Tab, String)]
    @Binding var selection: Tab
    @Environment(\.slurpFeedback) private var feedback

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(tabs.enumerated()), id: \.offset) { _, item in
                let tab = item.0
                let title = item.1
                let isOn = tab == selection
                Button {
                    feedback.tap()
                    selection = tab
                } label: {
                    Text(title)
                        .font(SlurpFont.display(17))
                        .foregroundStyle(isOn ? .white : ScrColor.hex(0xF3DCF8))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background {
                            if isOn {
                                RoundedRectangle(cornerRadius: 19, style: .continuous)
                                    .fill(LinearGradient(colors: [ScrColor.hex(0xFF7A5C), ScrColor.hex(0xD62C26)], startPoint: .top, endPoint: .bottom))
                                    .background(RoundedRectangle(cornerRadius: 19, style: .continuous).fill(ScrColor.hex(0x86101A)).offset(y: 3))
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(5)
        .background(RoundedRectangle(cornerRadius: 23, style: .continuous).fill(ScrColor.tabsBack))
    }
}

// MARK: - Udo with a hat

/// Udo (a pose sprite) with a hat sprite on top. Both sprites share the same width and bottom edge.
struct ScrUdo: View {
    var pose: String = "udo_idle"
    var hat: String?
    let width: CGFloat

    var body: some View {
        ZStack(alignment: .bottom) {
            Image(pose).resizable().scaledToFit().frame(width: width)
            if let hat, hat != "none" {
                Image(hat).resizable().scaledToFit().frame(width: width)
            }
        }
        .frame(width: width)
        .accessibilityHidden(true)
    }
}

// MARK: - Preview helpers

/// A plain map-like backdrop for the overlay previews.
struct ScrPreviewBackdrop: View {
    var body: some View {
        ScrPageBackground(world: 2, horizon: 0.3)
    }
}

/// A stand-in for the tab bar that AppShell draws, so previews show the real space.
struct ScrPreviewTabBar: View {
    var body: some View {
        LinearGradient(colors: [ScrColor.hex(0x5C2A6C), ScrColor.hex(0x351244)], startPoint: .top, endPoint: .bottom)
            .frame(height: 68)
            .overlay(Text(verbatim: "tab bar").font(SlurpFont.display(13)).foregroundStyle(.white.opacity(0.5)))
            .accessibilityHidden(true)
            .background(ScrColor.hex(0x351244).ignoresSafeArea(edges: .bottom))
    }
}
