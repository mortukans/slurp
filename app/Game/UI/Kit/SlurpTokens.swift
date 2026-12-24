import SwiftUI
import UIKit

// The shared UI kit of Slurp! Contract: docs/AGENTS.md "Shared UI contract".
// Values come from tokens.json (colours, radii, sizes); the hex values written here are only fallbacks
// for a bundle without tokens.json, and they are the same numbers.

/// Reads tokens.json once. Theme (GameKitLite) skips arrays, the kit needs colors.button.* which are arrays.
enum SlurpTokens {
    private static let root: [String: Any] = {
        guard let url = Bundle.main.url(forResource: "tokens", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return object
    }()

    /// Any value by dotted path, for example "colors.ink" or "radii.panel".
    static func value(_ path: String) -> Any? {
        var current: Any? = root
        for part in path.split(separator: ".") {
            current = (current as? [String: Any])?[String(part)]
        }
        return current
    }

    static func color(_ path: String, _ fallback: String) -> Color {
        let text = value(path) as? String ?? fallback
        return Color(uiColor: Theme.parseColor(text) ?? Theme.parseColor(fallback) ?? .magenta)
    }

    static func number(_ path: String, _ fallback: CGFloat) -> CGFloat {
        if let found = value(path) as? NSNumber { return CGFloat(found.doubleValue) }
        return fallback
    }

    /// Three colours (top, bottom, lip) from colors.button.<name>.
    static func buttonColors(_ name: String, _ fallback: [String]) -> [Color] {
        let list = (value("colors.button.\(name)") as? [String]) ?? fallback
        let usable = list.count >= 3 ? list : fallback
        return usable.prefix(3).map { Color(uiColor: Theme.parseColor($0) ?? .magenta) }
    }
}

/// Colours from tokens.json "colors".
enum SlurpPalette {
    static let ink = SlurpTokens.color("colors.ink", "#3A1230")
    static let inkSoft = SlurpTokens.color("colors.inkSoft", "#64364A")
    static let cream = SlurpTokens.color("colors.cream", "#FFF6E4")
    static let creamDeep = SlurpTokens.color("colors.creamDeep", "#FBE7C6")
    static let cardLip = SlurpTokens.color("colors.cardLip", "#C99A62")
    static let cardEdge = SlurpTokens.color("colors.cardEdge", "#FFFFFF")
    static let night = SlurpTokens.color("colors.night", "#2A1236")
    static let scrim = SlurpTokens.color("colors.scrim", "#1E0622")
    static let scrimAlpha = Double(SlurpTokens.number("colors.scrimAlpha", 0.66))
    static let title = SlurpTokens.color("colors.title", "#C4231F")
    static let hudPill = SlurpTokens.color("colors.hudPill", "#2C0F3A")
    static let hudPillTop = SlurpTokens.color("colors.hudPillTop", "#4A1F5A")
    static let tabBarTop = SlurpTokens.color("colors.tabBarTop", "#5C2A6C")
    static let tabBarBottom = SlurpTokens.color("colors.tabBarBottom", "#351244")
    static let gold = SlurpTokens.color("colors.gold", "#FFB52E")

    // From the prototype's style.css; not in tokens.json.
    static let panelTop = Color(hex: 0xFFFAF0)
    static let panelBottom = Color(hex: 0xFBE9CC)
    static let tileBottom = Color(hex: 0xF9E0B8)
    static let pillLip = Color(hex: 0x17051F)
    static let chipBackground = Color(hex: 0x2A0E32, opacity: 0.92)
    static let text = Color(hex: 0x5F3240)
    static let dashed = Color(hex: 0xE6C9A0)
    static let wave = Color(hex: 0xFFD97A)
    static let dot = Color(hex: 0xEF3E2E)
    static let coinText = Color(hex: 0x8A4200)
    static let herb = Color(hex: 0x35992A)
    static let herbDark = Color(hex: 0x1D6410)
    static let hardGold = Color(hex: 0xFFD06A)
    static let progressTrack = Color(hex: 0xE4C79F)
}

/// The six button colours of tokens colors.button (top, bottom, lip). Green = go on, amber = coins,
/// teal = watch an ad, plum = back, red = close or Hard, grey = not possible now.
enum GlossyColor: String, CaseIterable {
    case green, red, amber, teal, plum, grey

    private var colors: [Color] {
        switch self {
        case .green: return GlossyColor.greenColors
        case .red: return GlossyColor.redColors
        case .amber: return GlossyColor.amberColors
        case .teal: return GlossyColor.tealColors
        case .plum: return GlossyColor.plumColors
        case .grey: return GlossyColor.greyColors
        }
    }

    var top: Color { colors[0] }
    var bottom: Color { colors[1] }
    var lip: Color { colors[2] }

    private static let greenColors = SlurpTokens.buttonColors("green", ["#7FD343", "#35992A", "#1D6410"])
    private static let redColors = SlurpTokens.buttonColors("red", ["#FF7A5C", "#E02F25", "#96121A"])
    private static let amberColors = SlurpTokens.buttonColors("amber", ["#FFC94A", "#E88600", "#934A00"])
    private static let tealColors = SlurpTokens.buttonColors("teal", ["#4FC9C6", "#16808B", "#0A4B56"])
    private static let plumColors = SlurpTokens.buttonColors("plum", ["#A56FD0", "#6C3790", "#3B1758"])
    private static let greyColors = SlurpTokens.buttonColors("grey", ["#C9B6B8", "#8F767C", "#5C474E"])
}

/// DynaPuff 700 for titles, buttons and numbers; Nunito 800 and 900 for reading.
/// The fonts follow Dynamic Type (relative to the text style nearest in size): at the default text size
/// they are exactly `size` points. Screens cap the growth with `.dynamicTypeSize(...)`, the game UI has fixed boxes.
enum SlurpFont {
    static func display(_ size: CGFloat) -> Font { custom("dynapuff-700", size, weight: .heavy) }
    static func body(_ size: CGFloat) -> Font { custom("nunito-800", size, weight: .bold) }
    static func heavy(_ size: CGFloat) -> Font { custom("nunito-900", size, weight: .black) }

    /// For SpriteKit labels or UIKit.
    static func uiFont(file: String, size: CGFloat) -> UIFont {
        if let name = FontRegistry.postScriptName(file: file), let font = UIFont(name: name, size: size) {
            return font
        }
        return UIFont.systemFont(ofSize: size, weight: .heavy)
    }

    private static func custom(_ file: String, _ size: CGFloat, weight: Font.Weight) -> Font {
        if let name = FontRegistry.postScriptName(file: file) {
            return Font.custom(name, size: size, relativeTo: textStyle(for: size))
        }
        // Only when the bundled fonts are missing; stays at its fixed size.
        return Font.system(size: size, weight: weight, design: .rounded)
    }

    /// The text style whose default size is nearest, so each size grows like the system text around it.
    private static func textStyle(for size: CGFloat) -> Font.TextStyle {
        switch size {
        case ..<11.5: return .caption2
        case ..<12.5: return .caption
        case ..<14: return .footnote
        case ..<16: return .subheadline
        case ..<18.5: return .body
        case ..<21: return .title3
        case ..<25: return .title2
        case ..<31: return .title
        default: return .largeTitle
        }
    }
}

/// Dynamic Type caps of the game UI. The layouts are fixed game boards and plates, so text may grow only so far.
enum SlurpTypeCap {
    /// Play screen HUD, tab bar, map chrome, panels over the board.
    static let tight = DynamicTypeSize.xLarge
    /// List pages and pop-ups that scroll or fit themselves.
    static let page = DynamicTypeSize.xxLarge
}

/// Text that VoiceOver reads and strings.en.json has no key for. The key wins once a string catalogue
/// or strings.en.json has it; until then the English fallback is used. Keys: see the "a11y." list in the
/// feel agent's report.
func slurpA11y(_ key: String, _ english: String, _ values: [String: Any] = [:]) -> String {
    var text = L(key)
    if text == key { text = english }
    for (name, value) in values {
        text = text.replacingOccurrences(of: "{\(name)}", with: "\(value)")
    }
    return text
}

extension View {
    /// `.animation(animation, value:)` that is off when Reduce Motion is on.
    func slurpMotion<V: Equatable>(_ animation: Animation?, value: V) -> some View {
        modifier(SlurpMotionAnimation(animation: animation, value: value))
    }
}

private struct SlurpMotionAnimation<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation?
    let value: V

    init(animation: Animation?, value: V) {
        self.animation = animation
        self.value = value
    }

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

/// Text from strings.en.json. A Localizable string catalogue wins when it has the key.
func L(_ key: String) -> String {
    let localized = Bundle.main.localizedString(forKey: key, value: nil, table: nil)
    if localized != key { return localized }
    return SlurpStrings.table[key] ?? key
}

/// Text with placeholders: `L("play.level", ["n": 26])` gives "Level 26".
func L(_ key: String, _ values: [String: Any]) -> String {
    var text = L(key)
    for (name, value) in values {
        text = text.replacingOccurrences(of: "{\(name)}", with: "\(value)")
    }
    return text
}

enum SlurpStrings {
    static let table: [String: String] = {
        guard let url = Bundle.main.url(forResource: "strings.en", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: String] else {
            return [:]
        }
        return object
    }()
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// What a button tap does besides its action: a click sound and a light haptic.
/// The app sets it once: `.environment(\.slurpFeedback, SlurpFeedback { audio.play(.button); haptics.tap() })`.
struct SlurpFeedback {
    var tap: @MainActor () -> Void

    init(tap: @escaping @MainActor () -> Void) {
        self.tap = tap
    }

    /// Used until the app sets its own: a light impact only.
    static let standard = SlurpFeedback { @MainActor in
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static let silent = SlurpFeedback {}
}

private struct SlurpFeedbackKey: EnvironmentKey {
    static let defaultValue = SlurpFeedback.standard
}

extension EnvironmentValues {
    var slurpFeedback: SlurpFeedback {
        get { self[SlurpFeedbackKey.self] }
        set { self[SlurpFeedbackKey.self] = newValue }
    }
}

/// An image that is an asset when one with that name exists, otherwise an SF Symbol.
struct SlurpImage: View {
    let name: String

    init(_ name: String) {
        self.name = name
    }

    var body: some View {
        if UIImage(named: name) != nil {
            Image(name).resizable().scaledToFit()
        } else {
            Image(systemName: name).resizable().scaledToFit()
        }
    }
}

/// SF Symbols for the prototype's line icons.
enum SlurpIcon {
    static let video = "video.fill"
    static let play = "play.fill"
    static let pause = "pause.fill"
    static let restart = "arrow.clockwise"
    static let home = "house.fill"
    static let close = "xmark"
    static let plus = "plus"
    static let check = "checkmark"
    static let back = "chevron.left"
}

extension View {
    /// The prototype's text shadow: a hard 2 pt line of the lip colour under white letters.
    func slurpTextLip(_ color: Color, y: CGFloat = 2) -> some View {
        shadow(color: color, radius: 0, x: 0, y: y)
    }

    /// B-013: white button text on the light top of the gloss is under 3:1. A 1 pt outline in the lip colour
    /// (6.5:1 or more against white for every button colour) puts a dark edge around each letter, then the
    /// prototype's 2 pt lip line under it. The button colours stay the package's own.
    func slurpTextOutline(_ color: Color, y: CGFloat = 2) -> some View {
        self
            .shadow(color: color, radius: 0, x: 1, y: 0)
            .shadow(color: color, radius: 0, x: -1, y: 0)
            .shadow(color: color, radius: 0, x: 0, y: 1)
            .shadow(color: color, radius: 0, x: 0, y: -1)
            .shadow(color: color, radius: 0, x: 0, y: y)
    }
}
