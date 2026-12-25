import SwiftUI

/// A dimmed full-screen layer that tells its panel whether the phone is short (under 740 pt, like the SE).
struct PanelScreen<Content: View>: View {
    private let content: (Bool) -> Content

    init(@ViewBuilder content: @escaping (_ compact: Bool) -> Content) {
        self.content = content
    }

    var body: some View {
        GeometryReader { proxy in
            let compact = proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom < 740
            ScrimOverlay {
                content(compact)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .dynamicTypeSize(...SlurpTypeCap.tight)
    }
}

// MARK: - 10 Win

/// 10_win: stars stamp in, title by stars, the painting on rays, progress to the next painting, coins,
/// Double coins (teal, ad) and Next (green, larger).
struct WinScreen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stamped = 0
    @State private var shownCoins = 0
    @State private var spin = false
    @State private var didStart = false
    @State private var soundTask: Task<Void, Never>?

    private let stars: Int
    private let title: String
    private let painting: Int
    private let rim: String
    private let paintingProgress: Int?
    private let coins: Int
    private let newPlace: String?
    private let message: String?
    private let canDouble: Bool
    private let onDouble: () -> Void
    private let onNext: () -> Void

    /// - Parameters:
    ///   - stars: 1 to 3.
    ///   - title: nil picks "Licked clean!", "So good!" or "Bowl empty!" by stars; the tutorial passes L("onb.done").
    ///   - painting: painting index 0-29 (level file "picture").
    ///   - rim: rim id of the bowl ("lantern", "nonna", ...).
    ///   - paintingProgress: 1-10, levels done towards this painting; nil hides the bar (daily, tutorial).
    ///   - coins: coins won (before doubling).
    ///   - newPlace: name of a place that just opened ("Trattoria Nonna Lu"), or nil.
    ///   - message: one more line (the end of the journey), or nil.
    ///   - canDouble: false hides Double coins (no ad ready, or already doubled).
    init(
        stars: Int,
        title: String? = nil,
        painting: Int,
        rim: String,
        paintingProgress: Int?,
        coins: Int,
        newPlace: String? = nil,
        message: String? = nil,
        canDouble: Bool = true,
        onDouble: @escaping () -> Void,
        onNext: @escaping () -> Void
    ) {
        self.stars = min(3, max(0, stars))
        self.title = title ?? L("win.title.\(min(3, max(1, stars)))")
        self.painting = painting
        self.rim = rim
        self.paintingProgress = paintingProgress
        self.coins = coins
        self.newPlace = newPlace
        self.message = message
        self.canDouble = canDouble
        self.onDouble = onDouble
        self.onNext = onNext
    }

    var body: some View {
        PanelScreen { compact in
            Panel(topPadding: 20) {
                VStack(spacing: 0) {
                    starRow
                        .frame(height: 52, alignment: .bottom)
                    Text(title)
                        .font(SlurpFont.display(SlurpTokens.number("type.panelTitle.size", 29)))
                        .foregroundStyle(SlurpPalette.title)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                        .accessibilityAddTraits(.isHeader)
                    plate(size: compact ? 150 : 206)
                        .padding(.top, 2)
                    if let progress = paintingProgress {
                        SlurpProgressBar(
                            fraction: Double(progress) / 10,
                            label: progress >= 10
                                ? L("win.art", ["name": SlurpPaintings.name(painting)])
                                : L("win.art.progress", ["n": progress])
                        )
                        .padding(.horizontal, 10)
                        .padding(.top, 8)
                    }
                    gain
                        .padding(.top, 9)
                        .padding(.bottom, newPlace == nil && message == nil ? 13 : 4)
                    if let place = newPlace {
                        PanelText(L("win.world", ["name": place]))
                            .padding(.bottom, 12)
                    }
                    if let message = message {
                        PanelText(message)
                            .padding(.bottom, 12)
                    }
                    HStack(spacing: 10) {
                        if canDouble {
                            GlossyButton(L("win.double"), color: .teal, icon: SlurpIcon.video, size: .small, minHeight: 58, action: onDouble)
                        }
                        GlossyButton(L("win.next"), minHeight: 58, fontSize: 24, action: onNext)
                    }
                }
            }
        }
        .onAppear(perform: start)
        .onDisappear { soundTask?.cancel() }
        .onChange(of: coins) { _, new in
            // Double coins: the number counts up to the new amount.
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.55)) { shownCoins = new }
        }
    }

    private var starRow: some View {
        HStack(alignment: .bottom, spacing: -6) {
            ForEach(0..<3, id: \.self) { index in
                let won = index < stars
                let size: CGFloat = index == 1 ? 100 : 80
                Image(won ? "star_won" : "star_empty")
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .shadow(color: Color(hex: 0x3C0A14, opacity: 0.35), radius: 3, x: 0, y: 6)
                    .padding(.bottom, index == 1 ? 12 : 0)
                    .scaleEffect(won && stamped <= index && !reduceMotion ? 2.4 : 1)
                    .rotationEffect(.degrees(won && stamped <= index && !reduceMotion ? -30 : 0))
                    .opacity(won && stamped <= index && !reduceMotion ? 0 : 1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(slurpA11y("a11y.starsOf", "{n} of 3 stars", ["n": stars]))
    }

    private func plate(size: CGFloat) -> some View {
        ZStack {
            Rays()
                .frame(width: size + 92, height: size + 92)
                .rotationEffect(.degrees(spin ? 360 : 0))
                .allowsHitTesting(false)
            PaintedPlate(rim: rim, painting: SlurpPaintings.asset(painting))
                .frame(width: size, height: size)
                .shadow(color: Color(hex: 0x3C1A0A, opacity: 0.3), radius: 8, x: 4, y: 8)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SlurpPaintings.name(painting))
        .accessibilityAddTraits(.isImage)
    }

    private var gain: some View {
        HStack(spacing: 8) {
            Image("coin").resizable().scaledToFit().frame(width: 39, height: 39)
            Text("+\(shownCoins)")
                .font(SlurpFont.display(29))
                .foregroundStyle(SlurpPalette.coinText)
                .contentTransition(.numericText(value: Double(shownCoins)))
                .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("toast.coins", ["n": coins]))
    }

    private func start() {
        // The panel "appears" again when a full screen ad (Double coins) closes: no second round of stars.
        guard !didStart else { return }
        didStart = true
        var stagger = Double(SlurpTokens.number("timing.starStampStagger", 220)) / 1000
        #if DEBUG
        if DebugStandIns.isOn("-slowstars") { stagger = 3 }
        #endif
        playSounds(stagger: stagger)
        if reduceMotion {
            stamped = 3
            shownCoins = coins
            return
        }
        withAnimation(.linear(duration: 22).repeatForever(autoreverses: false)) { spin = true }
        for index in 0..<3 {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.55).delay(0.25 + Double(index) * stagger)) {
                stamped = index + 1
            }
        }
        withAnimation(.easeOut(duration: 0.55).delay(0.4)) { shownCoins = coins }
    }

    /// star1/2/3 at each star stamp (0.25 s, then every stagger), a coin per coin landing (60 ms apart),
    /// unlock when a new place opened. Sounds play with Reduce Motion as well.
    private func playSounds(stagger: Double) {
        let stars = self.stars
        let coinTicks = coins > 0 ? min(8, max(1, coins / 10)) : 0
        let opensPlace = newPlace != nil
        soundTask = Task { @MainActor in
            var clock = 0.0
            func wait(until time: Double) async {
                if time > clock { try? await Task.sleep(nanoseconds: UInt64((time - clock) * 1_000_000_000)) }
                clock = max(clock, time)
            }
            let stamps: [SoundEvent] = [.star1, .star2, .star3]
            for index in 0..<stars {
                await wait(until: 0.25 + Double(index) * stagger)
                if Task.isCancelled { return }
                Sound.play(stamps[index])
            }
            for tick in 0..<coinTicks {
                await wait(until: max(0.4, 0.25 + Double(stars) * stagger) + Double(tick) * 0.06)
                if Task.isCancelled { return }
                Sound.play(.coin, haptic: tick == 0)
            }
            if opensPlace {
                await wait(until: clock + 0.3)
                if Task.isCancelled { return }
                Sound.play(.unlock)
            }
        }
    }
}

/// Twelve soft gold rays behind the painting.
struct Rays: View {
    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2
            let gradient = Gradient(stops: [
                .init(color: Color(hex: 0xFFD45C, opacity: 0.95), location: 0.3),
                .init(color: Color(hex: 0xFFD45C, opacity: 0), location: 1)
            ])
            for index in 0..<12 {
                let angle = Double(index) * .pi / 6
                var ray = Path()
                ray.move(to: .zero)
                ray.addLine(to: CGPoint(x: -0.11 * radius, y: -radius))
                ray.addLine(to: CGPoint(x: 0.11 * radius, y: -radius))
                ray.closeSubpath()
                let transform = CGAffineTransform(translationX: center.x, y: center.y).rotated(by: CGFloat(angle))
                context.fill(
                    ray.applying(transform),
                    with: .radialGradient(gradient, center: center, startRadius: 0, endRadius: radius)
                )
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 11 Fail

/// 11_fail: "Soup spilled", Udo worried, noodles left, Get 2 hearts (ad), Use 90 coins, Map, Try again.
/// Revive once per level; no countdown.
struct FailScreen: View {
    private let noodlesLeft: Int
    private let canRevive: Bool
    private let reviveCoins: Int
    private let isMidnight: Bool
    private let canWatchAd: Bool
    private let onReviveAd: () -> Void
    private let onReviveCoins: () -> Void
    private let onMap: () -> Void
    private let onRetry: () -> Void

    /// - Parameters:
    ///   - canRevive: false after the one revive of this level: Udo is hurt, only Map and Try again remain.
    ///   - reviveCoins: price of a revive (SlurpRules.reviveCoins, 90).
    ///   - isMidnight: a run cannot be tried again: one button "Kitchen closed" ends it (app.js lost()).
    ///   - canWatchAd: false hides "Get 2 hearts" (rewarded ads switched off in remote config, AdDirector.offersRewarded).
    init(
        noodlesLeft: Int,
        canRevive: Bool = true,
        reviveCoins: Int = 90,
        isMidnight: Bool = false,
        canWatchAd: Bool = true,
        onReviveAd: @escaping () -> Void,
        onReviveCoins: @escaping () -> Void,
        onMap: @escaping () -> Void,
        onRetry: @escaping () -> Void
    ) {
        self.noodlesLeft = noodlesLeft
        self.canRevive = canRevive
        self.reviveCoins = reviveCoins
        self.isMidnight = isMidnight
        self.canWatchAd = canWatchAd
        self.onReviveAd = onReviveAd
        self.onReviveCoins = onReviveCoins
        self.onMap = onMap
        self.onRetry = onRetry
    }

    var body: some View {
        PanelScreen { compact in
            Panel(title: L("fail.title")) {
                VStack(spacing: 0) {
                    Image(canRevive ? "udo_worry" : "udo_hurt")
                        .resizable()
                        .scaledToFit()
                        .frame(height: compact ? 96 : 128)
                        .padding(.top, -2)
                        .accessibilityHidden(true)
                    PanelText(text, size: 17.5)
                        .padding(.top, compact ? 4 : 10)
                        .padding(.bottom, compact ? 10 : 16)
                    VStack(spacing: compact ? 10 : 14) {
                        if canRevive {
                            if canWatchAd {
                                GlossyButton(L("fail.revive"), subtitle: L("fail.revive.free"), color: .teal, icon: SlurpIcon.video, minHeight: 62, action: onReviveAd)
                            }
                            GlossyButton(L("fail.revive.coins", ["n": reviveCoins]), color: .amber, icon: "coin", action: onReviveCoins)
                        }
                        if isMidnight {
                            GlossyButton(L("menu.over"), color: .plum, action: onMap)
                        } else {
                            // Map 1 : Try again 1.4, as in 11_fail. Fixed widths, so neither button can squeeze the other.
                            GeometryReader { row in
                                HStack(spacing: 10) {
                                    GlossyButton(L("fail.home"), color: .plum, action: onMap)
                                        .frame(width: (row.size.width - 10) / 2.4)
                                    GlossyButton(L("fail.retry"), action: onRetry)
                                        .frame(width: (row.size.width - 10) * 1.4 / 2.4)
                                }
                            }
                            .frame(height: 58)
                        }
                    }
                }
            }
        }
    }

    private var text: String {
        if !canRevive { return noodlesLeft == 1 ? L("fail.used.one") : L("fail.used", ["n": noodlesLeft]) }
        return noodlesLeft == 1 ? L("fail.text.one") : L("fail.text", ["n": noodlesLeft])
    }
}

// MARK: - 23 Pause

/// 23_pause: Sound, Music, Vibration switches, Resume, Start again, Go to map. Leaving pause never shows an ad.
struct PauseScreen: View {
    @Binding private var sound: Bool
    @Binding private var music: Bool
    @Binding private var haptics: Bool
    private let onResume: () -> Void
    private let onRestart: () -> Void
    private let onMap: () -> Void

    init(
        sound: Binding<Bool>,
        music: Binding<Bool>,
        haptics: Binding<Bool>,
        onResume: @escaping () -> Void,
        onRestart: @escaping () -> Void,
        onMap: @escaping () -> Void
    ) {
        _sound = sound
        _music = music
        _haptics = haptics
        self.onResume = onResume
        self.onRestart = onRestart
        self.onMap = onMap
    }

    var body: some View {
        PanelScreen { _ in
            Panel(title: L("pause.title"), onClose: onResume) {
                VStack(spacing: 0) {
                    VStack(spacing: 0) {
                        SettingRow(title: L("pause.sound"), isOn: $sound)
                        SettingRow(title: L("pause.music"), isOn: $music)
                        SettingRow(title: L("pause.haptics"), isOn: $haptics, showsDivider: false)
                    }
                    .padding(.horizontal, 6)
                    .padding(.top, 2)
                    .padding(.bottom, 18)
                    VStack(spacing: 14) {
                        GlossyButton(L("pause.resume"), icon: SlurpIcon.play, minHeight: 58, action: onResume)
                        // One line each, as 23_pause: app.js gives these two font 17, padding 0 8px and 20 px icons.
                        HStack(spacing: 10) {
                            GlossyButton(L("pause.restart"), color: .amber, icon: SlurpIcon.restart, fontSize: 17, padding: 8,
                                         iconSide: 20, lines: 1, action: onRestart)
                            GlossyButton(L("pause.home"), color: .plum, icon: SlurpIcon.home, fontSize: 17, padding: 8,
                                         iconSide: 20, lines: 1, action: onMap)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 22 Rule card

/// 22_rule_card: title ribbon, a tiny real bowl, one or two sentences, Got it. Shown once per rule.
/// Rule ids: topping, egg, two, tie, ice, hot, cloche (strings "twist.<id>.*").
struct RuleCardScreen<Demo: View>: View {
    private let rule: String
    private let onGotIt: () -> Void
    private let demo: Demo

    /// - Parameter demo: the tiny live board that shows the rule (made by the board code), 190 pt high.
    init(rule: String, onGotIt: @escaping () -> Void, @ViewBuilder demo: () -> Demo) {
        self.rule = rule
        self.onGotIt = onGotIt
        self.demo = demo()
    }

    var body: some View {
        PanelScreen { compact in
            Panel(title: L("twist.\(rule).title")) {
                VStack(spacing: 0) {
                    demo
                        .frame(maxWidth: .infinity)
                        .frame(height: compact ? 150 : 190)
                        .padding(.horizontal, -6)
                        .padding(.top, -2)
                    PanelText(L("twist.\(rule).text"), size: 17.5)
                        .padding(.top, 8)
                        .padding(.bottom, 14)
                    GlossyButton(L("twist.ok"), action: onGotIt)
                }
            }
        }
    }
}

extension RuleCardScreen where Demo == RuleCardPicture {
    /// Rule card with a still picture (bowl and the rule's topping) instead of a live board.
    init(rule: String, place: SlurpPlace = .trattoria, onGotIt: @escaping () -> Void) {
        self.init(rule: rule, onGotIt: onGotIt) {
            RuleCardPicture(rule: rule, place: place)
        }
    }
}

/// A still stand-in for the live rule demo: the place's full bowl with the rule's thing on it.
struct RuleCardPicture: View {
    let rule: String
    let place: SlurpPlace

    var body: some View {
        ZStack {
            Image("bowl_\(place.rim)_full").resizable().scaledToFit()
            if let sprite = sprite {
                Image(sprite).resizable().scaledToFit().frame(width: 64, height: 64)
                    .shadow(color: Color.black.opacity(0.25), radius: 3, x: 0, y: 3)
            }
        }
        .accessibilityHidden(true)
    }

    private var sprite: String? {
        switch rule {
        case "topping": return "fishcake"
        case "egg": return "egg"
        case "cloche": return "cloche"
        case "hot": return "face_beet_open"
        case "ice": return "face_pea_sleep"
        case "two": return "face_wheat_happy"
        case "tie": return "face_udon_idle"
        default: return nil
        }
    }
}

// MARK: - 21 Ads

/// 21_ad: the grey stand-in where a full-screen ad plays (prototype and DEBUG only; the real ad is AdMob's).
/// `closeIn` seconds before Close works (rewarded ads in the prototype wait 3).
struct AdPlaceholderScreen: View {
    @State private var left: Int
    private let kind: String
    private let onClose: () -> Void

    /// - Parameter kind: L("ad.inter"), L("ad.reward") or L("ad.open").
    init(kind: String, closeIn: Int = 0, onClose: @escaping () -> Void) {
        self.kind = kind
        self.onClose = onClose
        _left = State(initialValue: max(0, closeIn))
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color(hex: 0xD9D4DC).ignoresSafeArea()
            VStack(spacing: 9) {
                Text(L("ad.title")).font(SlurpFont.heavy(28)).accessibilityAddTraits(.isHeader)
                Text(kind).font(SlurpFont.body(15.5))
                Text(L("ad.note")).font(SlurpFont.body(15.5))
            }
            .foregroundStyle(Color(hex: 0x3E3347))
            .multilineTextAlignment(.center)
            .padding(.vertical, 56)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity)
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Color(hex: 0x7D7186), style: StrokeStyle(lineWidth: 3, dash: [9, 6]))
            )
            .padding(.horizontal, 36)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Button(action: onClose) {
                Text(left > 0 ? L("ad.wait", ["n": left]) : L("ad.close"))
                    .font(SlurpFont.heavy(16))
                    .foregroundStyle(Color.white)
                    .frame(minWidth: 96, minHeight: 44)
                    .padding(.horizontal, 12)
                    .background(Capsule().fill(left > 0 ? Color(hex: 0x6B6073) : Color(hex: 0x3E3347)))
            }
            .buttonStyle(.plain)
            .disabled(left > 0)
            .padding(.trailing, 14)
            .padding(.top, 6)
        }
        .dynamicTypeSize(...SlurpTypeCap.page)
        .task {
            while left > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                left -= 1
            }
        }
    }
}

/// An offer that pays for an ad or for coins (helper refill 26, rim or hat try, free coins):
/// picture, one sentence, teal "watch an ad" button, optional amber coin price, close.
struct RewardOfferScreen: View {
    private let title: String
    private let image: String
    private let text: String
    private let adTitle: String
    private let adSubtitle: String?
    private let coinPrice: Int?
    private let onWatchAd: () -> Void
    private let onCoins: () -> Void
    private let onClose: () -> Void

    /// - Parameters:
    ///   - adTitle: what the ad gives, said exactly ("Get 1 free").
    ///   - coinPrice: nil hides the coin button.
    init(
        title: String,
        image: String,
        text: String,
        adTitle: String,
        adSubtitle: String? = nil,
        coinPrice: Int? = nil,
        onWatchAd: @escaping () -> Void,
        onCoins: @escaping () -> Void = {},
        onClose: @escaping () -> Void
    ) {
        self.title = title
        self.image = image
        self.text = text
        self.adTitle = adTitle
        self.adSubtitle = adSubtitle
        self.coinPrice = coinPrice
        self.onWatchAd = onWatchAd
        self.onCoins = onCoins
        self.onClose = onClose
    }

    /// The helper refill card (26_refill): Hint 60, Chopsticks 120, Peek 90 coins.
    init(helper: PlayHelper, coinPrice: Int, onWatchAd: @escaping () -> Void, onCoins: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.init(
            title: helper.title,
            image: helper.image,
            text: L("refill.\(helper.rawValue)"),
            adTitle: L("refill.ad"),
            coinPrice: coinPrice,
            onWatchAd: onWatchAd,
            onCoins: onCoins,
            onClose: onClose
        )
    }

    var body: some View {
        PanelScreen { compact in
            Panel(title: title, onClose: onClose) {
                VStack(spacing: 0) {
                    SlurpImage(image)
                        .frame(height: compact ? 80 : 104)
                        .accessibilityHidden(true)
                    PanelText(text)
                        .padding(.top, 8)
                        .padding(.bottom, 14)
                    VStack(spacing: 14) {
                        GlossyButton(adTitle, subtitle: adSubtitle, color: .teal, icon: SlurpIcon.video, action: onWatchAd)
                        if let price = coinPrice {
                            GlossyButton("\(price)", color: .amber, icon: "coin", accessibilityLabel: L("fail.revive.coins", ["n": price]), action: onCoins)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Previews

private struct PausePreview: View {
    @State private var sound = true
    @State private var music = true
    @State private var haptics = true

    init() {}

    var body: some View {
        ZStack {
            PlayBackdrop(place: .trattoria)
            PauseScreen(sound: $sound, music: $music, haptics: $haptics, onResume: {}, onRestart: {}, onMap: {})
        }
    }
}

#Preview("10 Win") {
    ZStack {
        PlayBackdrop(place: .trattoria)
        WinScreen(stars: 3, painting: 5, rim: "nonna", paintingProgress: 6, coins: 25, onDouble: {}, onNext: {})
    }
}

#Preview("10 Win, new place") {
    ZStack {
        PlayBackdrop(place: .lanternRamen)
        WinScreen(stars: 2, painting: 4, rim: "lantern", paintingProgress: 10, coins: 45, newPlace: L("world.2"), canDouble: false, onDouble: {}, onNext: {})
    }
}

#Preview("11 Fail") {
    ZStack {
        PlayBackdrop(place: .trattoria)
        FailScreen(noodlesLeft: 21, onReviveAd: {}, onReviveCoins: {}, onMap: {}, onRetry: {})
    }
}

#Preview("11 Fail, revive used") {
    ZStack {
        PlayBackdrop(place: .trattoria)
        FailScreen(noodlesLeft: 1, canRevive: false, onReviveAd: {}, onReviveCoins: {}, onMap: {}, onRetry: {})
    }
}

#Preview("23 Pause") {
    PausePreview()
}

#Preview("22 Rule card") {
    ZStack {
        PlayBackdrop(place: .trattoria)
        RuleCardScreen(rule: "tie") {}
    }
}

#Preview("21 Ad") {
    AdPlaceholderScreen(kind: L("ad.inter")) {}
}

#Preview("26 Refill offer") {
    ZStack {
        PlayBackdrop(place: .beachUdonBar)
        RewardOfferScreen(helper: .peek, coinPrice: 90, onWatchAd: {}, onCoins: {}, onClose: {})
    }
}
