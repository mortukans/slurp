import SwiftUI

/// The six places of the journey, 50 levels each, with their pictures.
enum SlurpPlace: Int, CaseIterable {
    case lanternRamen = 1, trattoria, phoGarden, beachUdonBar, zeroG, royalBanquet

    static let levelsPerPlace = 50
    static let levelCount = 300

    init(level: Int) {
        let index = (min(max(level, 1), SlurpPlace.levelCount) - 1) / SlurpPlace.levelsPerPlace + 1
        self = SlurpPlace(rawValue: index) ?? .lanternRamen
    }

    var name: String { L("world.\(rawValue)") }
    var firstLevel: Int { (rawValue - 1) * SlurpPlace.levelsPerPlace + 1 }
    var lastLevel: Int { rawValue * SlurpPlace.levelsPerPlace }

    private var slug: String {
        switch self {
        case .lanternRamen: return "1_lantern-ramen"
        case .trattoria: return "2_trattoria"
        case .phoGarden: return "3_pho-garden"
        case .beachUdonBar: return "4_beach-udon-bar"
        case .zeroG: return "5_zero-g"
        case .royalBanquet: return "6_royal-banquet"
        }
    }

    var playBackground: String { "bg_play_\(slug)" }
    var tableTile: String { "table_tile_\(slug)" }
    var room: String { "room_\(slug)" }

    /// The rim that "Match the place" picks (tokens.json bowls, first six).
    var rim: String {
        switch self {
        case .lanternRamen: return "lantern"
        case .trattoria: return "nonna"
        case .phoGarden: return "celadon"
        case .beachUdonBar: return "lagoon"
        case .zeroG: return "orbit"
        case .royalBanquet: return "royal"
        }
    }

    /// Things that stand on the map table beside the road.
    var props: [String] {
        switch self {
        case .lanternRamen: return ["lantern", "soy", "fishcake", "stool"]
        case .trattoria: return ["tomato", "oil", "meatball", "herbs"]
        case .phoGarden: return ["herbs", "teapot", "lime", "frog"]
        case .beachUdonBar: return ["coconut", "lime", "prawn", "parasol"]
        case .zeroG: return ["planet", "rocket", "starcookie", "radio"]
        case .royalBanquet: return ["crown", "candles", "teapot", "egg"]
        }
    }
}

/// The 30 paintings, one per ten levels; asset names in Assets.xcassets/Paintings.
enum SlurpPaintings {
    static let assets: [String] = [
        "painting_00_lazy-wave", "painting_01_moon-carp", "painting_02_paper-lantern", "painting_03_night-cat",
        "painting_04_mountain-tea", "painting_05_big-lemon", "painting_06_olive-branch", "painting_07_rooster",
        "painting_08_little-boat", "painting_09_tomato-vine", "painting_10_lotus", "painting_11_bamboo-rain",
        "painting_12_dragonfly", "painting_13_slow-snail", "painting_14_banana-leaf", "painting_15_sea-shell",
        "painting_16_crab-dance", "painting_17_big-sun", "painting_18_octo-hug", "painting_19_palm-island",
        "painting_20_ringed-planet", "painting_21_soup-rocket", "painting_22_visitor", "painting_23_comet-tail",
        "painting_24_moon-rabbit", "painting_25_gold-crown", "painting_26_calm-swan", "painting_27_rose",
        "painting_28_royal-teacup", "painting_29_peacock-feather"
    ]

    static func asset(_ index: Int) -> String {
        assets[((index % assets.count) + assets.count) % assets.count]
    }

    /// "Big lemon" from "painting_05_big-lemon".
    static func name(_ index: Int) -> String {
        let parts = asset(index).split(separator: "_")
        guard let last = parts.last else { return "" }
        let words = last.replacingOccurrences(of: "-", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    /// The painting under level n when the level file does not say: one per ten levels.
    static func defaultIndex(forLevel level: Int) -> Int {
        ((max(level, 1) - 1) / 10) % assets.count
    }
}

/// Chef Udo in a pose, with his hat on. Pose names: idle, open, chew, happy, hurt, worry, sleep.
struct UdoView: View {
    var pose: String = "idle"
    var hat: String? = "hat_toque"
    var size: CGFloat = 92

    var body: some View {
        ZStack(alignment: .bottom) {
            Image("udo_\(pose)")
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
            if let hat = hat, hat != "none" {
                // Hat pictures are 512 x 704 and share Udo's bottom edge.
                Image(hat)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size * 704 / 512)
            }
        }
        .frame(width: size, height: size * 704 / 512, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// A finished bowl seen from above: the rim of the place, clean glaze and the painting on the bottom.
struct PaintedPlate: View {
    let rim: String
    let painting: String
    var glaze: Color = Color(hex: 0xFFFAF0)

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                Image("bowl_\(rim)_full").resizable().scaledToFit()
                Circle()
                    .fill(RadialGradient(colors: [glaze, glaze.opacity(0.96), Color(hex: 0xEADCC4)], center: .center, startRadius: side * 0.12, endRadius: side * 0.37))
                    .frame(width: side * 0.73, height: side * 0.73)
                Circle()
                    .stroke(Color(hex: 0x8C7A6A, opacity: 0.35), lineWidth: max(1, side * 0.008))
                    .frame(width: side * 0.62, height: side * 0.62)
                Image(painting).resizable().scaledToFit()
                    .frame(width: side * 0.5, height: side * 0.5)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// DynaPuff numbers with a dark edge, like the canvas strokeText of the prototype map.
struct OutlinedText: View {
    let text: String
    let size: CGFloat
    var fill: Color = .white
    var edge: Color = SlurpPalette.ink

    var body: some View {
        let width = max(1.5, size * 0.11)
        let label = Text(text).font(SlurpFont.display(size))
        ZStack {
            ForEach(0..<8, id: \.self) { index in
                let angle = Double(index) * .pi / 4
                label.foregroundStyle(edge)
                    .offset(x: CGFloat(cos(angle)) * width, y: CGFloat(sin(angle)) * width)
            }
            label.foregroundStyle(fill)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

/// Body text on cream panels.
struct PanelText: View {
    let text: String
    var size: CGFloat = 16

    init(_ text: String, size: CGFloat = 16) {
        self.text = text
        self.size = size
    }

    var body: some View {
        Text(text)
            .font(SlurpFont.body(size))
            .foregroundStyle(SlurpPalette.text)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }
}

extension View {
    /// The soft pulse of the prototype's .pulse class (1.7 s, 4.5%). Off with Reduce Motion.
    func slurpPulse(_ enabled: Bool = true, period: Double = 1.7, amount: CGFloat = 0.045) -> some View {
        modifier(PulseModifier(enabled: enabled, period: period, amount: amount))
    }
}

private struct PulseModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let enabled: Bool
    let period: Double
    let amount: CGFloat
    @State private var up = false

    init(enabled: Bool, period: Double, amount: CGFloat) {
        self.enabled = enabled
        self.period = period
        self.amount = amount
    }

    func body(content: Content) -> some View {
        content
            .scaleEffect(up && enabled && !reduceMotion ? 1 + amount : 1)
            .onAppear {
                guard enabled, !reduceMotion else { return }
                withAnimation(.easeInOut(duration: period / 2).repeatForever(autoreverses: true)) { up = true }
            }
    }
}

#Preview("Parts") {
    VStack(spacing: 20) {
        HStack {
            UdoView(pose: "idle")
            UdoView(pose: "happy", hat: "hat_crown")
            UdoView(pose: "worry", hat: nil)
        }
        PaintedPlate(rim: "nonna", painting: SlurpPaintings.asset(5)).frame(width: 200)
        HStack {
            OutlinedText(text: "87", size: 30, edge: Color(hex: 0x3A1230))
            OutlinedText(text: "86", size: 21, edge: Color(hex: 0x8A2A1A))
            Text(SlurpPaintings.name(5)).foregroundStyle(.white)
        }
    }
    .padding()
    .background(SlurpPalette.night)
}
