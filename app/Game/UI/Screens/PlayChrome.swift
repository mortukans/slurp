import SwiftUI
import UIKit

/// Heights of the play screen bands, SCREENS.md "Layout of the play screen" (points).
struct PlayLayout: Equatable {
    /// Udo and the HUD, under the status bar.
    var hud: CGFloat
    /// The helper bar under the bowl.
    var helpers: CGFloat
    /// Reserved banner strip, from level 1 (the banner itself shows from level 6).
    var banner: CGFloat
    /// Udo's size on this phone.
    var udo: CGFloat
    var isSmall: Bool

    /// - Parameter screenHeight: the full screen height, safe areas included.
    init(screenHeight: CGFloat, bannerHeight: CGFloat? = nil) {
        let small = screenHeight < 740
        let large = screenHeight >= 900
        isSmall = small
        hud = small ? 92 : (large ? 158 : 138)
        helpers = small ? 66 : 76
        banner = bannerHeight ?? SlurpTokens.number("sizes.banner", 50)
        udo = small ? SlurpTokens.number("sizes.udoPlaySmallPhone", 104)
            : (large ? SlurpTokens.number("sizes.udoPlayLargePhone", 172) : SlurpTokens.number("sizes.udoPlay", 150))
    }

    /// Where the bowl goes inside the safe area: everything between the HUD and the helper bar.
    func boardInsets() -> EdgeInsets {
        EdgeInsets(top: hud, leading: 0, bottom: helpers + banner, trailing: 0)
    }
}

/// Udo in the HUD band, as play.js `layout()` / `fitHat()` / `drawUdo()` place him: his feet 10% of his size below the
/// band's bottom edge, drawn only down to 7 pt above that edge (the counter hides the rest), and shrunk when a hat
/// would otherwise reach past the top of the band (the Dynamic Island). Used from view bodies only (main thread).
enum UdoFit {
    /// Measured on the 512 px udo_open sprite: the middle of the open mouth is 345 px from the top.
    static let mouthFromTop: CGFloat = 345.0 / 512.0
    /// play.js: `udoY = edge + udoH * .10`.
    static let feetBelowEdge: CGFloat = 0.10
    /// play.js clips Udo at `edge - 7`.
    static let clipAboveEdge: CGFloat = 7
    /// Hat pictures are 512 x 704 and share Udo's bottom edge (UdoView).
    static let hatAspect: CGFloat = 704.0 / 512.0

    private static var hatTops: [String: CGFloat] = [:]

    /// Udo's size in the band: tokens sizes.udoPlay*, made smaller for a tall hat (play.js fitHat).
    static func size(_ layout: PlayLayout, hat: String?) -> CGFloat {
        guard let hat = hat, hat != "none" else { return layout.udo }
        let free = 1 - hatTop(hat)
        guard free > 0.2 else { return layout.udo }
        return min(layout.udo, (layout.hud + layout.udo * feetBelowEdge + 1) / (hatAspect * free))
    }

    /// How far Udo's mouth is above the band's bottom edge (the top of the board scene).
    static func mouthLift(size: CGFloat) -> CGFloat {
        size * (1 - mouthFromTop - feetBelowEdge)
    }

    /// The empty share at the top of a hat picture, sampled at 32 x 44 like play.js (first row with alpha over 40).
    static func hatTop(_ hat: String) -> CGFloat {
        if let known = hatTops[hat] { return known }
        var found: CGFloat = 0
        if let image = UIImage(named: hat)?.cgImage {
            let width = 32, height = 44
            var pixels = [UInt8](repeating: 0, count: width * height * 4)
            pixels.withUnsafeMutableBytes { buffer in
                guard let context = CGContext(
                    data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) else { return }
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            }
            // Row 0 of the bitmap is the top of the picture.
            for row in 0..<height where (0..<width).contains(where: { pixels[(row * width + $0) * 4 + 3] > 40 }) {
                found = CGFloat(row) / CGFloat(height)
                break
            }
        }
        hatTops[hat] = found
        return found
    }
}

/// What the top HUD shows.
struct PlayHUDState: Equatable {
    enum Mode: Equatable {
        case journey(level: Int, hard: Bool)
        case daily
        case midnight(bowl: Int)
        /// Tutorial levels 1 to 3: Skip instead of pause, "Free practice" hearts, coach card, no helpers.
        case tutorial(step: Int)
    }

    var mode: Mode
    var hearts: Int = 3
    var maxHearts: Int = 3
    var noodlesLeft: Int
    /// nil hides the coin pill (the pictures show none in play).
    var coins: Int? = nil

    var isTutorial: Bool {
        if case .tutorial = mode { return true }
        return false
    }
}

enum PlayHelper: String, CaseIterable, Identifiable {
    case hint, sticks, peek

    var id: String { rawValue }
    var image: String {
        switch self {
        case .hint: return "bulb"
        case .sticks: return "chopsticks"
        case .peek: return "peek"
        }
    }
    var title: String { L("play.\(rawValue)") }
}

struct PlayHelperState: Equatable {
    var hint: Int
    var sticks: Int
    var peek: Int
    /// The helper that is on right now (chopsticks waiting for a tap, peek showing).
    var active: PlayHelper? = nil

    func count(_ helper: PlayHelper) -> Int {
        switch helper {
        case .hint: return hint
        case .sticks: return sticks
        case .peek: return peek
        }
    }
}

/// The play screen around the board: HUD on top, helper bar, the reserved banner strip.
/// Put it over the board (`ZStack { background; board.padding(layout.boardInsets()); PlayChrome(...) }`);
/// its empty middle lets touches through to the board.
struct PlayChrome<Banner: View>: View {
    private let hud: PlayHUDState
    private let helpers: PlayHelperState
    private let udoPose: String?
    private let hat: String?
    private let place: SlurpPlace?
    private let coach: Int?
    private let chopsticksMode: Bool
    private let onPause: () -> Void
    private let onSkip: () -> Void
    private let onHelper: (PlayHelper) -> Void
    private let onCancelChopsticks: () -> Void
    private let onCoins: (() -> Void)?
    private let bannerHeight: CGFloat?
    private let banner: Banner

    /// - Parameters:
    ///   - hud: level, hearts, noodles left, mode.
    ///   - helpers: counts for Hint, Chopsticks, Peek.
    ///   - udoPose: draw Udo in the HUD band ("idle", "open", "chew", ...); nil when the board draws him.
    ///   - place: draws the place's two things on the counter beside Udo (B-031); nil draws none.
    ///   - coachStep: 1 to 3 shows the tutorial coach card; nil none.
    ///   - chopsticksMode: shows the "Tap any noodle to lift it out" bar with Cancel.
    ///   - bannerHeight: the reserved strip (AdDirector.reservedBannerHeight, read once per level); nil = tokens sizes.banner.
    ///   - banner: what fills the reserved strip (BannerSlot in the app, AdBannerPlaceholder in previews).
    init(
        hud: PlayHUDState,
        helpers: PlayHelperState,
        udoPose: String? = nil,
        hat: String? = "hat_toque",
        place: SlurpPlace? = nil,
        coachStep: Int? = nil,
        chopsticksMode: Bool = false,
        onPause: @escaping () -> Void,
        onSkip: @escaping () -> Void = {},
        onHelper: @escaping (PlayHelper) -> Void,
        onCancelChopsticks: @escaping () -> Void = {},
        onCoins: (() -> Void)? = nil,
        bannerHeight: CGFloat? = nil,
        @ViewBuilder banner: () -> Banner
    ) {
        self.hud = hud
        self.helpers = helpers
        self.udoPose = udoPose
        self.hat = hat
        self.place = place
        self.coach = coachStep
        self.chopsticksMode = chopsticksMode
        self.onPause = onPause
        self.onSkip = onSkip
        self.onHelper = onHelper
        self.onCancelChopsticks = onCancelChopsticks
        self.onCoins = onCoins
        self.bannerHeight = bannerHeight
        self.banner = banner()
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = PlayLayout(screenHeight: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom,
                                    bannerHeight: bannerHeight)
            VStack(spacing: 0) {
                top(layout)
                    .frame(height: layout.hud)
                Spacer(minLength: 0)
                bottom(layout)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .dynamicTypeSize(...SlurpTypeCap.tight)
    }

    // MARK: Top

    /// The band is exactly `layout.hud` high; Udo and the HUD are overlays, so a tall Udo with a hat can never make
    /// the band (and with it the whole chrome) taller than the screen.
    private func top(_ layout: PlayLayout) -> some View {
        Color.clear
            .overlay {
                // play.js paintBg: not on small phones (G.small), where the band is too low.
                if let place = place, !layout.isSmall {
                    CounterProps(place: place)
                }
            }
            .overlay(alignment: .bottom) {
                if let pose = udoPose {
                    udo(pose, layout: layout)
                }
            }
            .overlay(alignment: .top) {
                hudRow(layout)
            }
    }

    /// Udo standing behind the counter: feet below the band edge, cut 7 pt above it (play.js drawUdo).
    private func udo(_ pose: String, layout: PlayLayout) -> some View {
        let size = UdoFit.size(layout, hat: hat)
        let headroom: CGFloat = 120
        return ZStack(alignment: .bottom) {
            UdoView(pose: pose, hat: hat, size: size)
                .offset(y: size * UdoFit.feetBelowEdge + UdoFit.clipAboveEdge)
        }
        .frame(width: size * 1.3, height: layout.hud - UdoFit.clipAboveEdge + headroom, alignment: .bottom)
        .clipped()
        .offset(y: -UdoFit.clipAboveEdge)
        .allowsHitTesting(false)
    }

    private func hudRow(_ layout: PlayLayout) -> some View {
        HStack(alignment: .top) {
            // C01-44: on small phones (SE, 92 pt band) the pause button is 40 pt in a 44 pt tap area and the row starts
            // at the top, so "Level 140 / Hard bowl" stays above the bowl.
            VStack(alignment: .leading, spacing: layout.isSmall ? 2 : 8) {
                if hud.isTutorial {
                    GlossyButton(L("onb.skip"), color: .plum, size: .small, wide: false, action: onSkip)
                } else if layout.isSmall {
                    GlossyIconButton(icon: SlurpIcon.pause, color: .plum, size: 40, accessibilityLabel: L("a11y.pause"), action: onPause)
                        .frame(width: 44, height: 44, alignment: .leading)
                        .contentShape(Rectangle())
                } else {
                    GlossyIconButton(icon: SlurpIcon.pause, color: .plum, size: 46, accessibilityLabel: L("a11y.pause"), action: onPause)
                }
                levelChip
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: layout.isSmall ? 6 : 12) {
                HStack(spacing: 8) {
                    if let coins = hud.coins {
                        CoinPill(coins: coins, onTap: onCoins)
                    }
                    HeartsPill(hearts: hud.hearts, maxHearts: hud.maxHearts, practice: hud.isTutorial)
                }
                .padding(.top, 4)
                noodlesLeftChip
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, layout.isSmall ? 0 : 5)
    }

    private var levelChip: some View {
        LabelChip {
            VStack(alignment: .leading, spacing: 0) {
                Text(levelText)
                    .font(SlurpFont.display(16))
                    .foregroundStyle(Color.white)
                if isHard {
                    Text(L("play.hard"))
                        .font(SlurpFont.display(12))
                        .foregroundStyle(SlurpPalette.hardGold)
                }
            }
            .lineLimit(1)
            .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    private var isHard: Bool {
        if case .journey(_, let hard) = hud.mode { return hard }
        return false
    }

    private var levelText: String {
        switch hud.mode {
        case .journey(let level, _): return L("play.level", ["n": level])
        case .daily: return L("play.daily")
        case .midnight(let bowl): return L("play.menu", ["n": bowl])
        case .tutorial(let step): return L("play.level", ["n": step])
        }
    }

    private var noodlesLeftChip: some View {
        LabelChip {
            HStack(spacing: 6) {
                NoodleSquiggle().frame(width: 26, height: 17)
                Text("\(hud.noodlesLeft)")
                    .font(SlurpFont.display(16))
                    .foregroundStyle(Color.white)
                    .monospacedDigit()
            }
            .padding(.leading, -4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(hud.noodlesLeft) \(hud.noodlesLeft == 1 ? L("menu.one") : L("menu.many"))")
    }

    // MARK: Bottom

    @ViewBuilder
    private func bottom(_ layout: PlayLayout) -> some View {
        if let step = coach {
            CoachCard(step: step)
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
                .frame(minHeight: layout.helpers + layout.banner, alignment: .bottom)
        } else {
            ZStack(alignment: .top) {
                HStack(spacing: layout.isSmall ? 16 : 20) {
                    ForEach(PlayHelper.allCases) { helper in
                        HelperButton(
                            image: helper.image,
                            title: helper.title,
                            count: helpers.count(helper),
                            active: helpers.active == helper,
                            compact: layout.isSmall
                        ) { onHelper(helper) }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, layout.isSmall ? 4 : 9)
                if chopsticksMode {
                    chopsticksBar
                        .padding(.horizontal, 14)
                        .padding(.top, 6)
                }
            }
            .frame(height: layout.helpers, alignment: .top)
            banner
                .frame(maxWidth: .infinity)
                .frame(height: layout.banner)
                // 04_play: the strip and the home bar under it are night; the board's picture stops at the helpers.
                .background { SlurpPalette.night.ignoresSafeArea(edges: .bottom) }
        }
    }

    private var chopsticksBar: some View {
        HStack(spacing: 10) {
            Text(L("play.sticks.on"))
                .font(SlurpFont.display(16))
                .foregroundStyle(Color.white)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            GlossyButton(L("play.cancel"), color: .red, size: .small, wide: false, action: onCancelChopsticks)
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(SlurpPalette.night)
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(SlurpPalette.gold, lineWidth: 3))
        )
    }
}

extension PlayChrome where Banner == AdBannerPlaceholder {
    /// Chrome with the grey "Ad banner" placeholder in the reserved strip (previews, prototype look).
    init(
        hud: PlayHUDState,
        helpers: PlayHelperState,
        udoPose: String? = nil,
        hat: String? = "hat_toque",
        coachStep: Int? = nil,
        chopsticksMode: Bool = false,
        showsBanner: Bool = true,
        onPause: @escaping () -> Void,
        onSkip: @escaping () -> Void = {},
        onHelper: @escaping (PlayHelper) -> Void,
        onCancelChopsticks: @escaping () -> Void = {},
        onCoins: (() -> Void)? = nil
    ) {
        self.init(
            hud: hud, helpers: helpers, udoPose: udoPose, hat: hat, coachStep: coachStep,
            chopsticksMode: chopsticksMode, onPause: onPause, onSkip: onSkip, onHelper: onHelper,
            onCancelChopsticks: onCancelChopsticks, onCoins: onCoins,
            banner: { AdBannerPlaceholder(visible: showsBanner) }
        )
    }
}

/// The prototype's grey banner ("Ad  Ad banner"); empty strip when not visible (space reserved from level 1).
struct AdBannerPlaceholder: View {
    var visible: Bool = true

    var body: some View {
        if visible {
            HStack(spacing: 10) {
                Text(L("ad.pill"))
                    .font(SlurpFont.heavy(12))
                    .padding(.horizontal, 5)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(hex: 0x55485E), lineWidth: 1.5))
                Text(L("ad.banner"))
                    .font(SlurpFont.heavy(14))
            }
            .foregroundStyle(Color(hex: 0x55485E))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(hex: 0xE9E4EA), ignoresSafeAreaEdges: [])
            .overlay(alignment: .top) { Rectangle().fill(Color(hex: 0xB9AEBF)).frame(height: 1) }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("ad.banner"))
        } else {
            Color.clear
        }
    }
}

/// The gold squiggle in front of "noodles left".
struct NoodleSquiggle: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 26
            let sy = size.height / 17
            var path = Path()
            path.move(to: CGPoint(x: 3 * sx, y: 12 * sy))
            path.addCurve(to: CGPoint(x: 13 * sx, y: 8 * sy), control1: CGPoint(x: 6 * sx, y: 1 * sy), control2: CGPoint(x: 11 * sx, y: 2 * sy))
            path.addCurve(to: CGPoint(x: 23 * sx, y: 5 * sy), control1: CGPoint(x: 15 * sx, y: 14 * sy), control2: CGPoint(x: 20 * sx, y: 15 * sy))
            context.stroke(path, with: .color(Color(hex: 0x7A3A00)), style: StrokeStyle(lineWidth: 7 * sy, lineCap: .round))
            context.stroke(path, with: .color(SlurpPalette.gold), style: StrokeStyle(lineWidth: 4.6 * sy, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

/// The tutorial card: title, one sentence, three step dots (02_tutorial).
struct CoachCard: View {
    let step: Int

    var body: some View {
        VStack(spacing: 3) {
            Text(L("onb.\(step).title"))
                .font(SlurpFont.display(22))
                .foregroundStyle(SlurpPalette.title)
                .accessibilityAddTraits(.isHeader)
            Text(L("onb.\(step).text"))
                .font(SlurpFont.body(16.5))
                .foregroundStyle(Color(hex: 0x4D2334))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 7) {
                ForEach(1...3, id: \.self) { index in
                    Capsule()
                        .fill(index <= step ? SlurpPalette.herb : Color(hex: 0xE2C29A))
                        .frame(width: 26, height: 9)
                }
            }
            .padding(.top, 6)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("onb.step", ["n": step]))
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.top, 13)
        .padding(.bottom, 15)
        .background(CreamPlate(radius: 26, edge: 4, lip: 6, top: SlurpPalette.panelTop, bottom: SlurpPalette.panelBottom, shadowRadius: 11, shadowY: 14, shadowOpacity: 0.4))
        .padding(.bottom, 6)
    }
}

/// The two things standing on the counter left and right of Udo (scenes.js SIDE, play.js paintBg): 64 pt high at 19% and
/// 81% of the width, their middle 27 pt above the band's bottom edge, each on a soft shadow. Behind Udo and the HUD.
struct CounterProps: View {
    let place: SlurpPlace

    private static let side: [[String]] = [
        ["soy", "stool"], ["oil", "herbs"], ["steamer", "herbs"], ["coconut", "parasol"], ["radio", "planet"], ["candles", "teapot"]
    ]
    private static let height: CGFloat = 64

    var body: some View {
        let names = Self.side[min(max(place.rawValue, 1), Self.side.count) - 1]
        GeometryReader { geo in
            ForEach(0..<2, id: \.self) { k in
                let x = geo.size.width * (k == 0 ? 0.19 : 0.81)
                Ellipse()
                    .fill(EllipticalGradient(stops: [
                        .init(color: Color(red: 20 / 255, green: 4 / 255, blue: 16 / 255, opacity: 0.55), location: 0),
                        .init(color: Color(red: 20 / 255, green: 4 / 255, blue: 16 / 255, opacity: 0.275), location: 0.6),
                        .init(color: Color(red: 20 / 255, green: 4 / 255, blue: 16 / 255, opacity: 0), location: 1)
                    ]))
                    .frame(width: Self.height * 0.84, height: 12)
                    .position(x: x, y: geo.size.height - 3)
                Image(names[k])
                    .resizable()
                    .scaledToFit()
                    .frame(height: Self.height)
                    .position(x: x, y: geo.size.height - Self.height * 0.42)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The place picture behind the play screen; fills the whole screen, safe areas included.
struct PlayBackdrop: View {
    let place: SlurpPlace

    var body: some View {
        // Color.clear decides the size; the picture only fills it. A bare scaledToFill image reports its own (taller)
        // size and pushed the whole play screen past the bottom of the phone.
        Color.clear
            .overlay {
                Image(place.playBackground)
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

// MARK: - Previews

private struct PlayChromePreview: View {
    let hud: PlayHUDState
    var coach: Int? = nil
    var place: SlurpPlace = .lanternRamen
    var sticks = false

    var body: some View {
        ZStack {
            PlayBackdrop(place: place)
            PlayChrome(
                hud: hud,
                helpers: PlayHelperState(hint: 3, sticks: 1, peek: 2),
                udoPose: "idle",
                coachStep: coach,
                chopsticksMode: sticks,
                onPause: {},
                onHelper: { _ in }
            )
        }
    }
}

#Preview("Play 04") {
    PlayChromePreview(hud: PlayHUDState(mode: .journey(level: 26, hard: false), noodlesLeft: 15))
}

#Preview("Tutorial 02") {
    PlayChromePreview(hud: PlayHUDState(mode: .tutorial(step: 2), noodlesLeft: 3), coach: 2)
}

#Preview("Hard 28") {
    PlayChromePreview(hud: PlayHUDState(mode: .journey(level: 140, hard: true), noodlesLeft: 36), place: .phoGarden)
}

#Preview("Chopsticks, SE") {
    PlayChromePreview(hud: PlayHUDState(mode: .midnight(bowl: 4), hearts: 1, noodlesLeft: 12, coins: 1240), place: .zeroG, sticks: true)
}

// MARK: - 02 Tutorial

/// 02_tutorial: the play chrome for levels 1 to 3 with Skip (always there), "Free practice" hearts,
/// no helpers and no banner, and the coach card at the bottom. Put it over the tutorial board.
struct TutorialOverlay: View {
    private let step: Int
    private let noodlesLeft: Int
    private let udoPose: String?
    private let hat: String?
    private let onSkip: () -> Void

    init(step: Int, noodlesLeft: Int, udoPose: String? = nil, hat: String? = "hat_toque", onSkip: @escaping () -> Void) {
        self.step = min(3, max(1, step))
        self.noodlesLeft = noodlesLeft
        self.udoPose = udoPose
        self.hat = hat
        self.onSkip = onSkip
    }

    var body: some View {
        PlayChrome(
            hud: PlayHUDState(mode: .tutorial(step: step), noodlesLeft: noodlesLeft),
            helpers: PlayHelperState(hint: 0, sticks: 0, peek: 0),
            udoPose: udoPose,
            hat: hat,
            coachStep: step,
            showsBanner: false,
            onPause: {},
            onSkip: onSkip,
            onHelper: { _ in }
        )
    }
}

/// Udo's hand pointing at the noodle to tap (02_tutorial, hand() in play.js): a dough finger with a red cuff that
/// presses every 1.1 s. The board places it: `.position(face of the noodle)` puts the fingertip there.
struct CoachHand: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init() {}

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate / 1.1
                let u = reduceMotion ? 0.1 : CGFloat(time - time.rounded(.down))
                context.translateBy(x: size.width / 2, y: size.height / 2)
                CoachHand.draw(in: context, at: u, ring: !reduceMotion)
            }
        }
        .frame(width: 220, height: 220)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func draw(in base: GraphicsContext, at u: CGFloat, ring: Bool) {
        var context = base
        let press: CGFloat = u < 0.5 ? sin(u * 2 * .pi) : 0
        context.translateBy(x: 4 + 6 * (1 - press), y: 6 + 12 * (1 - press))
        if ring, u > 0.24, u < 0.8 {
            let r = (u - 0.24) / 0.56
            let radius = 10 + r * 34
            let circle = Path(ellipseIn: CGRect(x: -4 - radius, y: -6 - radius, width: radius * 2, height: radius * 2))
            context.stroke(circle, with: .color(Color.white.opacity(Double(1 - r))), lineWidth: 4)
        }
        context.rotate(by: .radians(-0.45))
        context.scaleBy(x: 1 - press * 0.08, y: 1 - press * 0.08)

        var hand = Path()
        hand.move(to: CGPoint(x: -8, y: 8))
        hand.addCurve(to: CGPoint(x: 9, y: 8), control1: CGPoint(x: -8, y: -7), control2: CGPoint(x: 9, y: -7))
        hand.addLine(to: CGPoint(x: 9, y: 26))
        hand.addCurve(to: CGPoint(x: 35, y: 44), control1: CGPoint(x: 22, y: 22), control2: CGPoint(x: 36, y: 28))
        hand.addCurve(to: CGPoint(x: 8, y: 72), control1: CGPoint(x: 35, y: 64), control2: CGPoint(x: 22, y: 72))
        hand.addCurve(to: CGPoint(x: -19, y: 46), control1: CGPoint(x: -10, y: 72), control2: CGPoint(x: -20, y: 60))
        hand.addCurve(to: CGPoint(x: -8, y: 34), control1: CGPoint(x: -18, y: 36), control2: CGPoint(x: -13, y: 34))
        hand.closeSubpath()
        context.stroke(hand, with: .color(Color(hex: 0x5A2A1A)), style: StrokeStyle(lineWidth: 5, lineJoin: .round))
        context.fill(hand, with: .linearGradient(
            Gradient(colors: [Color(hex: 0xFFF4DF), Color(hex: 0xEEB983)]),
            startPoint: CGPoint(x: -14, y: 0), endPoint: CGPoint(x: 24, y: 50)))

        context.fill(Path(ellipseIn: CGRect(x: -4.9, y: 0, width: 4.8, height: 12)), with: .color(Color.white.opacity(0.75)))
        var folds = Path()
        folds.move(to: CGPoint(x: 11, y: 30))
        folds.addQuadCurve(to: CGPoint(x: 11, y: 45), control: CGPoint(x: 14, y: 38))
        folds.move(to: CGPoint(x: 20, y: 30))
        folds.addQuadCurve(to: CGPoint(x: 20, y: 45), control: CGPoint(x: 23, y: 38))
        context.stroke(folds, with: .color(Color(hex: 0x8C4628, opacity: 0.5)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        context.fill(Path(roundedRect: CGRect(x: -17, y: 68, width: 48, height: 13), cornerRadius: 6), with: .color(Color(hex: 0xE8372C)))
        context.fill(Path(CGRect(x: -12, y: 70, width: 38, height: 3)), with: .color(Color.white.opacity(0.35)))
    }
}

#Preview("02 Tutorial") {
    ZStack {
        PlayBackdrop(place: .lanternRamen)
        TutorialOverlay(step: 2, noodlesLeft: 3, udoPose: "idle") {}
        CoachHand().position(x: 320, y: 310)
    }
}
