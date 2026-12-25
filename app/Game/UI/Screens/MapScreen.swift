import SwiftUI

/// What the journey map needs to know.
struct MapState: Equatable {
    /// The next level to play, 1 to 301 (301 = the journey is finished).
    var currentLevel: Int
    var coins: Int
    var totalStars: Int
    /// Stars per finished level; a finished level without an entry shows one star.
    var levelStars: [Int: Int] = [:]
    /// Hard levels from the level file; nil means every tenth level.
    var hardLevels: Set<Int>? = nil
    /// Painting index per level from the level file; missing levels use one painting per ten levels.
    var paintings: [Int: Int] = [:]
    var giftWaiting = false
    var dailyWaiting = false
    /// False with the pass or Remove Ads.
    var showsNoAds = true
    var hat: String? = "hat_toque"

    func isHard(_ level: Int) -> Bool {
        if let hard = hardLevels { return hard.contains(level) }
        return level % 10 == 0
    }

    func painting(_ level: Int) -> Int {
        paintings[level] ?? SlurpPaintings.defaultIndex(forLevel: level)
    }

    var isFinished: Bool { currentLevel > SlurpPlace.levelCount }
    var midnightOpen: Bool { currentLevel > 10 }
}

/// 03_map: one ScrollView with 300 bowls drawn lazily on the table of each place, a noodle that grows
/// along the finished path, Udo beside the current bowl, side buttons, the big Play button, the tab bar.
struct MapScreen: View {
    @Environment(\.slurpFeedback) private var feedback
    @State private var note: String?

    private let state: MapState
    private let onPlay: (Int) -> Void
    private let onDaily: () -> Void
    private let onMidnight: () -> Void
    private let onGift: () -> Void
    private let onNoAds: () -> Void
    private let onShop: () -> Void
    private let onStars: () -> Void
    private let onTab: (SlurpTab) -> Void

    /// - Parameters:
    ///   - onPlay: a bowl up to the current one, or Play (current level).
    ///   - onStars: the star pill (opens the kitchen).
    ///   - onShop: the coin pill.
    ///   - onTab: a tab other than Journey.
    init(
        state: MapState,
        onPlay: @escaping (Int) -> Void,
        onDaily: @escaping () -> Void,
        onMidnight: @escaping () -> Void,
        onGift: @escaping () -> Void,
        onNoAds: @escaping () -> Void,
        onShop: @escaping () -> Void,
        onStars: @escaping () -> Void,
        onTab: @escaping (SlurpTab) -> Void
    ) {
        self.state = state
        self.onPlay = onPlay
        self.onDaily = onDaily
        self.onMidnight = onMidnight
        self.onGift = onGift
        self.onNoAds = onNoAds
        self.onShop = onShop
        self.onStars = onStars
        self.onTab = onTab
    }

    var body: some View {
        GeometryReader { proxy in
            let safe = proxy.safeAreaInsets
            let small = proxy.size.height + safe.top + safe.bottom < 740
            ZStack(alignment: .top) {
                MapTable(state: state, width: proxy.size.width + safe.leading + safe.trailing, onBowl: tapBowl)
                    .ignoresSafeArea()

                LinearGradient(
                    stops: [
                        .init(color: Color(hex: 0x200628, opacity: 0.88), location: 0),
                        .init(color: Color(hex: 0x200628, opacity: 0.62), location: 0.6),
                        .init(color: Color(hex: 0x200628, opacity: 0), location: 1)
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: safe.top + 78)
                .offset(y: -safe.top)
                .allowsHitTesting(false)

                topBar
                    .frame(height: 52)
                    .padding(.horizontal, 12)

                sideButtons(small: small)
                    .padding(.top, 66 - 6)
                    .padding(.horizontal, 10)

                VStack(spacing: 0) {
                    Spacer()
                    playButton
                        .padding(.bottom, 20)
                    TabBar(selected: .map, onSelect: onTab)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .background(SlurpPalette.night.ignoresSafeArea())
        .toast($note)
        .dynamicTypeSize(...SlurpTypeCap.tight)
    }

    // MARK: Chrome

    private var topBar: some View {
        HStack {
            CoinPill(coins: state.coins, onTap: onShop)
            Spacer()
            Button {
                feedback.tap()
                onStars()
            } label: {
                Pill("\(state.totalStars)", icon: "star_won")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(state.totalStars == 1 ? L("a11y.stars.one") : slurpA11y("a11y.stars", "{n} stars", ["n": state.totalStars]))
            .accessibilityHint(L("kitchen.title"))
        }
    }

    private func sideButtons(small: Bool) -> some View {
        HStack(alignment: .top) {
            VStack(spacing: small ? 9 : 14) {
                SideButton(image: "icon_calendar", title: L("home.daily"), showsDot: state.dailyWaiting, size: small ? 54 : 60, action: onDaily)
                SideButton(image: "moon", title: twoLines(L("home.menu")), size: small ? 54 : 60) {
                    if state.midnightOpen { onMidnight() } else { note = L("menu.locked") }
                }
                // O-3: the picture title is broken over two lines; VoiceOver reads the name in one piece.
                .accessibilityLabel(L("home.menu"))
                .accessibilityValue(state.midnightOpen ? "" : L("menu.locked"))
            }
            Spacer()
            VStack(alignment: .trailing, spacing: small ? 9 : 14) {
                SideButton(image: "gift", title: L("home.gift"), showsDot: state.giftWaiting, size: small ? 54 : 60, action: onGift)
                    .modifier(Bob(enabled: state.giftWaiting))
                if state.showsNoAds {
                    SideButton(image: "icon_noads", title: L("home.noads"), size: small ? 54 : 60, action: onNoAds)
                }
            }
        }
    }

    @ViewBuilder
    private var playButton: some View {
        if state.isFinished {
            GlossyButton(L("home.menu"), color: .plum, size: .big, wide: false, action: onMidnight)
                .padding(.horizontal, 40)
        } else {
            let level = max(1, state.currentLevel)
            let hard = state.isHard(level)
            GlossyButton(
                L("home.play"),
                subtitle: L("home.level", ["n": level]) + (hard ? " · " + L("home.hard") : ""),
                color: hard ? .red : .green,
                size: .big,
                minHeight: 70
            ) { onPlay(level) }
            .frame(width: 216)
            .slurpPulse()
        }
    }

    private func twoLines(_ text: String) -> String {
        guard let space = text.firstIndex(of: " ") else { return text }
        var copy = text
        copy.replaceSubrange(space...space, with: "\n")
        return copy
    }

    private func tapBowl(_ level: Int) {
        if level <= state.currentLevel {
            onPlay(level)
        } else {
            note = L("home.locked", ["n": level - 1])
        }
    }
}

/// Gentle up and down for the gift when it waits (style.css bob, 1.2 s).
private struct Bob: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let enabled: Bool
    @State private var up = false

    init(enabled: Bool) {
        self.enabled = enabled
    }

    func body(content: Content) -> some View {
        content
            .offset(y: up && enabled && !reduceMotion ? -5 : 0)
            .onAppear {
                guard enabled, !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) { up = true }
            }
    }
}

// MARK: - The table

/// Geometry of the map, from the prototype (app.js buildMap): 96 pt per level, 214 pt per place card,
/// level 1 at the bottom, level 300 at the top.
struct MapGeometry {
    static let gap: CGFloat = 96
    static let head: CGFloat = 214
    static let topMargin: CGFloat = 330
    static let bottomMargin: CGFloat = 284

    let width: CGFloat

    /// Bowl centre x of a level.
    func x(_ level: Int) -> CGFloat {
        let l = Double(level)
        let a = sin(l * 0.82) * 0.27 + sin(l * 0.31 + 1) * 0.05
        return width * CGFloat(0.5 + a)
    }

    var tileHeight: CGFloat { width * 1440 / 1290 }

    enum Row: Identifiable, Equatable {
        case margin(top: Bool, place: SlurpPlace)
        case level(Int)
        case header(SlurpPlace)

        var id: String {
            switch self {
            case .margin(let top, _): return top ? "top" : "bottom"
            case .level(let level): return "l\(level)"
            case .header(let place): return "h\(place.rawValue)"
            }
        }

        var height: CGFloat {
            switch self {
            case .margin(let top, _): return top ? MapGeometry.topMargin : MapGeometry.bottomMargin
            case .level: return MapGeometry.gap
            case .header: return MapGeometry.head
            }
        }

        var place: SlurpPlace {
            switch self {
            case .margin(_, let place): return place
            case .level(let level): return SlurpPlace(level: level)
            case .header(let place): return place
            }
        }
    }

    struct PlacedRow: Identifiable {
        let row: MapGeometry.Row
        let top: CGFloat
        var id: String { row.id }
    }

    /// All rows from the top of the scroll content down, with their y.
    static let rows: [PlacedRow] = {
        var list: [MapGeometry.Row] = [.margin(top: true, place: .royalBanquet)]
        for place in SlurpPlace.allCases.reversed() {
            for level in stride(from: place.lastLevel, through: place.firstLevel, by: -1) {
                list.append(.level(level))
            }
            list.append(.header(place))
        }
        list.append(.margin(top: false, place: .lanternRamen))
        var y: CGFloat = 0
        return list.map { row in
            defer { y += row.height }
            return PlacedRow(row: row, top: y)
        }
    }()
}

/// The scrolling table: three lazy layers (cloth, road, bowls) so nothing of one row covers the next.
private struct MapTable: View {
    let state: MapState
    let width: CGFloat
    let onBowl: (Int) -> Void

    var body: some View {
        let geometry = MapGeometry(width: width)
        ScrollViewReader { reader in
            ScrollView(.vertical, showsIndicators: false) {
                ZStack(alignment: .top) {
                    LazyVStack(spacing: 0) {
                        ForEach(MapGeometry.rows) { placed in
                            TableCloth(row: placed.row, top: placed.top, geometry: geometry)
                        }
                    }
                    LazyVStack(spacing: 0) {
                        ForEach(MapGeometry.rows) { placed in
                            RoadPiece(row: placed.row, current: state.currentLevel, geometry: geometry)
                                .frame(height: placed.row.height)
                        }
                    }
                    .allowsHitTesting(false)
                    LazyVStack(spacing: 0) {
                        ForEach(MapGeometry.rows) { placed in
                            MapRowContent(row: placed.row, state: state, geometry: geometry, onBowl: onBowl)
                                .frame(width: width, height: placed.row.height)
                                .zIndex(placed.row == .level(state.currentLevel) ? 1 : 0)
                                .id(placed.row.id)
                        }
                    }
                }
                .frame(width: width)
            }
            .onAppear {
                let level = min(SlurpPlace.levelCount, max(1, state.currentLevel))
                DispatchQueue.main.async {
                    reader.scrollTo(MapGeometry.Row.level(level).id, anchor: .center)
                }
            }
        }
    }
}

/// The checked cloth (or wood, or sand) of the row's place, tiled in phase with the rows around it.
private struct TableCloth: View {
    let row: MapGeometry.Row
    let top: CGFloat
    let geometry: MapGeometry

    var body: some View {
        let tile = geometry.tileHeight
        let phase = top.truncatingRemainder(dividingBy: tile)
        let place = row.place
        VStack(spacing: 0) {
            Image(place.tableTile).resizable().frame(width: geometry.width, height: tile)
            Image(place.tableTile).resizable().frame(width: geometry.width, height: tile)
        }
        .offset(y: -phase)
        .frame(width: geometry.width, height: row.height, alignment: .top)
        .clipped()
        .overlay(alignment: .bottom) {
            if showsEdge {
                PlaceEdge()
            }
        }
        .overlay {
            // Side vignette of the prototype.
            LinearGradient(
                stops: [
                    .init(color: Color(hex: 0x1E0418, opacity: 0.34), location: 0),
                    .init(color: Color(hex: 0x1E0418, opacity: 0), location: 0.22),
                    .init(color: Color(hex: 0x1E0418, opacity: 0), location: 0.78),
                    .init(color: Color(hex: 0x1E0418, opacity: 0.34), location: 1)
                ],
                startPoint: .leading, endPoint: .trailing
            )
        }
        .accessibilityHidden(true)
    }
}

extension TableCloth {
    /// A wooden edge under every place card but the first: there the table of the place below begins.
    var showsEdge: Bool {
        if case .header(let place) = row { return place != .lanternRamen }
        return false
    }
}

/// The edge where one place's table meets the next one below.
private struct PlaceEdge: View {
    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(LinearGradient(colors: [Color(hex: 0xC98A52), Color(hex: 0x6B3A1E)], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.55)).frame(height: 1.6).padding(.top, 1) }
                .frame(height: 16)
        }
        .shadow(color: Color(hex: 0x14020E, opacity: 0.5), radius: 8, x: 0, y: 10)
    }
}

/// One row's share of the road: a quadratic B-spline through the bowl centres, so pieces meet smoothly
/// at row edges. Finished parts are a gold noodle, the rest a dotted line.
private struct RoadPiece: View {
    let row: MapGeometry.Row
    let current: Int
    let geometry: MapGeometry

    private static let overflow: CGFloat = 30

    var body: some View {
        let height = row.height
        Canvas { context, _ in
            context.translateBy(x: 0, y: RoadPiece.overflow)
            switch row {
            case .margin:
                break
            case .header(let place):
                guard place != .lanternRamen else { break }
                var line = Path()
                line.move(to: CGPoint(x: geometry.width / 2, y: 0))
                line.addLine(to: CGPoint(x: geometry.width / 2, y: height))
                RoadPiece.stroke(line, done: place.firstLevel <= current, in: &context)
            case .level(let level):
                drawLevel(level, height: height, in: &context)
            }
        }
        .frame(width: geometry.width, height: height + 2 * RoadPiece.overflow)
        .frame(width: geometry.width, height: height)
        .accessibilityHidden(true)
    }

    private func drawLevel(_ level: Int, height: CGFloat, in context: inout GraphicsContext) {
        let center = CGPoint(x: geometry.x(level), y: height / 2)
        let top: CGPoint?
        if level >= SlurpPlace.levelCount {
            top = nil
        } else if level % SlurpPlace.levelsPerPlace == 0 {
            top = CGPoint(x: geometry.width / 2, y: 0)
        } else {
            top = CGPoint(x: (center.x + geometry.x(level + 1)) / 2, y: 0)
        }
        let bottom: CGPoint?
        if level == 1 {
            bottom = nil
        } else if (level - 1) % SlurpPlace.levelsPerPlace == 0 {
            bottom = CGPoint(x: geometry.width / 2, y: height)
        } else {
            bottom = CGPoint(x: (center.x + geometry.x(level - 1)) / 2, y: height)
        }
        let p0 = top ?? center
        let p2 = bottom ?? center
        let middle = CGPoint(x: 0.25 * p0.x + 0.5 * center.x + 0.25 * p2.x, y: 0.25 * p0.y + 0.5 * center.y + 0.25 * p2.y)

        if top != nil {
            var upper = Path()
            upper.move(to: p0)
            upper.addQuadCurve(to: middle, control: CGPoint(x: (p0.x + center.x) / 2, y: (p0.y + center.y) / 2))
            RoadPiece.stroke(upper, done: level + 1 <= current, in: &context)
        }
        if bottom != nil {
            var lower = Path()
            lower.move(to: middle)
            lower.addQuadCurve(to: p2, control: CGPoint(x: (center.x + p2.x) / 2, y: (center.y + p2.y) / 2))
            RoadPiece.stroke(lower, done: level <= current, in: &context)
        }
    }

    private static func stroke(_ path: Path, done: Bool, in context: inout GraphicsContext) {
        if done {
            context.stroke(path, with: .color(Color(hex: 0x28081E, opacity: 0.3)), style: StrokeStyle(lineWidth: 22, lineCap: .butt))
            context.stroke(path, with: .color(Color(hex: 0xA35A08)), style: StrokeStyle(lineWidth: 19, lineCap: .butt))
            context.stroke(path, with: .color(Color(hex: 0xEEA02C)), style: StrokeStyle(lineWidth: 16, lineCap: .butt))
            context.stroke(path, with: .color(Color(hex: 0xFFC750)), style: StrokeStyle(lineWidth: 10, lineCap: .butt))
            context.stroke(path, with: .color(Color(hex: 0xD98A14, opacity: 0.55)), style: StrokeStyle(lineWidth: 1.2, lineCap: .butt))
            var shine = context
            shine.translateBy(x: -2.5, y: -1.5)
            shine.stroke(path, with: .color(Color(hex: 0xFFF0B4, opacity: 0.9)), style: StrokeStyle(lineWidth: 2.4, lineCap: .butt))
        } else {
            context.stroke(path, with: .color(Color(hex: 0x280818, opacity: 0.42)), style: StrokeStyle(lineWidth: 21, lineCap: .butt))
            context.stroke(path, with: .color(Color(hex: 0xFFF0D6, opacity: 0.34)), style: StrokeStyle(lineWidth: 15, lineCap: .butt))
            context.stroke(path, with: .color(Color(hex: 0xFFFAEB, opacity: 0.95)), style: StrokeStyle(lineWidth: 6, lineCap: .round, dash: [0.1, 16]))
        }
    }
}

/// Bowl, number, stars, props and Udo of one row; or the place card of a header row.
private struct MapRowContent: View {
    let row: MapGeometry.Row
    let state: MapState
    let geometry: MapGeometry
    let onBowl: (Int) -> Void

    var body: some View {
        switch row {
        case .margin:
            Color.clear
        case .header(let place):
            PlaceCard(place: place, open: state.currentLevel >= place.firstLevel, width: geometry.width)
        case .level(let level):
            MapBowlRow(level: level, state: state, geometry: geometry, onBowl: onBowl)
        }
    }
}

private struct MapBowlRow: View {
    @Environment(\.slurpFeedback) private var feedback
    let level: Int
    let state: MapState
    let geometry: MapGeometry
    let onBowl: (Int) -> Void

    var body: some View {
        let x = geometry.x(level)
        let middle = MapGeometry.gap / 2
        let isCurrent = level == state.currentLevel
        let done = level < state.currentLevel
        let hard = state.isHard(level)
        let size: CGFloat = isCurrent ? 92 : (hard ? 80 : 68)
        let place = SlurpPlace(level: level)
        ZStack(alignment: .topLeading) {
            if let prop = makeProp(place: place, x: x) {
                Image(prop.name)
                    .resizable()
                    .scaledToFit()
                    .frame(width: prop.size, height: prop.size)
                    .rotationEffect(.radians(prop.big ? 0 : Double((CGFloat(level) * 1.7).truncatingRemainder(dividingBy: 1) - 0.5)))
                    .background(
                        Ellipse().fill(Color(hex: 0x1E0414, opacity: 0.3))
                            .frame(width: prop.size * 0.9, height: prop.size * 0.35)
                            .blur(radius: 4)
                            .offset(x: 3, y: prop.size * 0.4)
                    )
                    .position(x: prop.x, y: middle + 30)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            if level % 5 == 2, (level - 1) % SlurpPlace.levelsPerPlace >= 1 {
                // Chopsticks, a napkin or a sauce dish on the free side of the road (app.js tableware()).
                let shift = 0.05 * CGFloat(level % 3)
                MapTableware(place: place, level: level)
                    .position(x: geometry.width * (x > geometry.width / 2 ? 0.17 + shift : 0.83 - shift), y: MapGeometry.gap + 6)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            if isCurrent {
                CurrentGlow()
                    .position(x: x, y: middle)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            Button {
                feedback.tap()
                onBowl(level)
            } label: {
                bowl(level: level, place: place, done: done, isCurrent: isCurrent, size: size)
                    .frame(width: max(size, 64), height: max(size, 64))
                    .contentShape(Circle())
            }
            .buttonStyle(SinkStyle())
            .position(x: x, y: middle)
            .accessibilityLabel(accessibility(done: done, hard: hard))
            .accessibilityAddTraits(isCurrent ? .isSelected : [])

            if hard {
                HardBadge()
                    .position(x: x + size * 0.33, y: middle - size * 0.36)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            if done {
                HStack(spacing: -1) {
                    ForEach(0..<3, id: \.self) { index in
                        Image(index < (state.levelStars[level] ?? 1) ? "star_won" : "star_empty")
                            .resizable()
                            .scaledToFit()
                            .frame(width: index == 1 ? 23 : 20, height: index == 1 ? 23 : 20)
                            .offset(y: index == 1 ? 3 : 0)
                    }
                }
                .position(x: x, y: middle + size * 0.37)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            if isCurrent && level <= SlurpPlace.levelCount {
                let side: CGFloat = x > geometry.width / 2 ? -1 : 1
                MapUdo(hat: state.hat)
                    .position(x: x + side * 82, y: middle + 40 - 92 * 704 / 512 / 2)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: geometry.width, height: MapGeometry.gap)
    }

    @ViewBuilder
    private func bowl(level: Int, place: SlurpPlace, done: Bool, isCurrent: Bool, size: CGFloat) -> some View {
        ZStack {
            if done {
                PaintedPlate(rim: place.rim, painting: SlurpPaintings.asset(state.painting(level)))
            } else {
                Image("bowl_\(place.rim)_full")
                    .resizable()
                    .scaledToFit()
                    .overlay {
                        if !isCurrent {
                            Color(hex: 0x422448, opacity: 0.6)
                                .mask(Image("bowl_\(place.rim)_full").resizable().scaledToFit())
                        }
                    }
            }
            OutlinedText(
                text: "\(level)",
                size: isCurrent ? 30 : (state.isHard(level) ? 24 : 21),
                fill: done || isCurrent ? .white : Color(hex: 0xF3DFF0),
                edge: done ? Color(hex: 0x8A2A1A) : SlurpPalette.ink
            )
        }
        .frame(width: size, height: size)
    }

    private struct Prop {
        let name: String
        let x: CGFloat
        let size: CGFloat
        let big: Bool
    }

    /// The prototype's rule for things beside the road.
    private func makeProp(place: SlurpPlace, x: CGFloat) -> Prop? {
        let l = level
        guard l >= 2 else { return nil }
        if (l % 3 != 1 && l % 7 != 3) || (l % 5 == 2 || (l % 5 == 1 && l % 7 != 3)) { return nil }
        let big = l % 7 == 3
        let props = place.props
        let name = props[l % props.count]
        let side: CGFloat = x > geometry.width / 2 ? 0.13 : 0.87
        return Prop(name: name, x: geometry.width * side, size: big ? 88 : 46, big: big)
    }

    private func accessibility(done: Bool, hard: Bool) -> String {
        var text = L("home.level", ["n": level])
        if hard { text += ", " + L("home.hard") }
        if done { text += ", " + ((state.levelStars[level] ?? 1) == 1 ? L("a11y.stars.one") : slurpA11y("a11y.stars", "{n} stars", ["n": state.levelStars[level] ?? 1])) }
        if level > state.currentLevel { text += ", " + L("home.locked", ["n": level - 1]) }
        return text
    }
}

/// Small things that lie on the table: chopsticks on a rest, a folded napkin, a sauce dish (app.js tableware()).
private struct MapTableware: View {
    let place: SlurpPlace
    let level: Int

    var body: some View {
        Canvas { context, size in
            context.translateBy(x: size.width / 2, y: size.height / 2)
            switch level % 3 {
            case 0: chopsticks(in: context)
            case 1: napkin(in: context)
            default: dish(in: context)
            }
        }
        .frame(width: 120, height: 120)
    }

    /// Main colour, second colour and sauce of the place.
    private var colors: (main: UInt32, light: UInt32, sauce: UInt32) {
        switch place {
        case .lanternRamen: return (0xC8332A, 0xFFCF6A, 0x5A1F0C)
        case .trattoria: return (0x2F6FC4, 0xFFFFFF, 0xE8B52A)
        case .phoGarden: return (0x3F8F4A, 0xF4FFD9, 0xC8331A)
        case .beachUdonBar: return (0xFF7050, 0xFFF6DC, 0x7A3A12)
        case .zeroG: return (0x8D6BFF, 0x6FF0FF, 0xFF5AA8)
        case .royalBanquet: return (0x9C1440, 0xFFCF5A, 0xF2C14A)
        }
    }

    private func shade(in context: GraphicsContext, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
        var soft = context
        soft.addFilter(.blur(radius: 5))
        soft.fill(Path(ellipseIn: CGRect(x: x - width, y: y - height, width: width * 2, height: height * 2)),
                  with: .color(Color(hex: 0x1E0414, opacity: 0.32)))
    }

    private func line(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: x0, y: y0))
        path.addLine(to: CGPoint(x: x1, y: y1))
        return path
    }

    private func chopsticks(in base: GraphicsContext) {
        var context = base
        context.rotate(by: .radians(0.5 + Double(level % 4) * 0.5))
        shade(in: context, x: 4, y: 6, width: 44, height: 14)
        for o in [CGFloat(-6), CGFloat(6)] {
            context.stroke(line(-40, o + 2, 40, o * 0.5 + 2), with: .color(Color(hex: 0x3A0F14)), style: StrokeStyle(lineWidth: 8, lineCap: .round))
            context.stroke(line(-40, o, 40, o * 0.5), with: .color(Color(hex: colors.main)), style: StrokeStyle(lineWidth: 6.5, lineCap: .round))
            context.stroke(line(-40, o - 1.6, 40, o * 0.5 - 1.6), with: .color(Color.white.opacity(0.55)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            context.stroke(line(-31, o * 0.97, -27, o * 0.95), with: .color(Color(hex: colors.light)), style: StrokeStyle(lineWidth: 6.5, lineCap: .round))
        }
        context.fill(Path(roundedRect: CGRect(x: 14, y: -13, width: 13, height: 27), cornerRadius: 6), with: .color(Color(hex: 0xC9B08A)))
        context.fill(Path(roundedRect: CGRect(x: 14, y: -15, width: 13, height: 27), cornerRadius: 6), with: .color(Color(hex: 0xFFF4DE)))
    }

    private func napkin(in base: GraphicsContext) {
        var context = base
        context.rotate(by: .radians(-0.25 + Double(level % 5) * 0.12))
        shade(in: context, x: 3, y: 6, width: 36, height: 32)
        var back = Path()
        back.move(to: CGPoint(x: -32, y: 26))
        back.addQuadCurve(to: CGPoint(x: -28, y: -31), control: CGPoint(x: -34, y: -30))
        back.addQuadCurve(to: CGPoint(x: 32, y: -26), control: CGPoint(x: 30, y: -32))
        back.addQuadCurve(to: CGPoint(x: -32, y: 26), control: CGPoint(x: 4, y: 2))
        back.closeSubpath()
        context.fill(back, with: .color(Color(hex: colors.main)))
        context.fill(back, with: .linearGradient(
            Gradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0), Color(hex: 0x1A0510, opacity: 0.22)]),
            startPoint: CGPoint(x: -30, y: -30), endPoint: CGPoint(x: 30, y: 30)))
        var front = Path()
        front.move(to: CGPoint(x: -32, y: 26))
        front.addQuadCurve(to: CGPoint(x: 28, y: 30), control: CGPoint(x: 2, y: 28))
        front.addQuadCurve(to: CGPoint(x: 32, y: -26), control: CGPoint(x: 34, y: 0))
        front.addQuadCurve(to: CGPoint(x: -32, y: 26), control: CGPoint(x: 4, y: 2))
        front.closeSubpath()
        context.fill(front, with: .color(Color(hex: colors.main)))
        context.fill(front, with: .color(Color.white.opacity(0.14)))
        var seam = Path()
        seam.move(to: CGPoint(x: -25, y: 21))
        seam.addLine(to: CGPoint(x: 24, y: 24))
        seam.addLine(to: CGPoint(x: 27, y: -18))
        context.stroke(seam, with: .color(Color(hex: colors.light, opacity: 0.9)), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
    }

    private func dish(in base: GraphicsContext) {
        shade(in: base, x: 3, y: 6, width: 28, height: 25)
        func circle(_ radius: CGFloat, _ color: Color, x: CGFloat = 0, y: CGFloat = 0) {
            base.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
        }
        circle(26, Color(hex: colors.main), y: 3)
        circle(26, Color(hex: 0x1A0510, opacity: 0.45), y: 3)
        circle(26, Color(hex: colors.main))
        circle(22.5, Color(hex: colors.light))
        circle(20, Color(hex: 0x6A3A1A, opacity: 0.35))
        circle(18.5, Color(hex: colors.sauce))
        var shine = Path()
        shine.addArc(center: .zero, radius: 13, startAngle: .radians(3.5), endAngle: .radians(4.6), clockwise: false)
        base.stroke(shine, with: .color(Color.white.opacity(0.75)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        circle(2.5, Color.white.opacity(0.5), x: 5, y: 4)
        circle(1.5, Color.white.opacity(0.5), x: -4, y: 7)
        circle(1.5, Color.white.opacity(0.5), x: 8, y: -3)
    }
}

private struct CurrentGlow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grow = false

    init() {}

    var body: some View {
        let radius: CGFloat = 54 + (grow ? 4 : 0)
        ZStack {
            Circle().fill(Color(hex: 0xFFF0AA, opacity: 0.38)).frame(width: (radius + 8) * 2, height: (radius + 8) * 2)
            Circle().fill(Color(hex: 0xFFF6C8, opacity: 0.65)).frame(width: radius * 2, height: radius * 2)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.82).repeatForever(autoreverses: true)) { grow = true }
        }
    }
}

private struct HardBadge: View {
    var body: some View {
        ZStack {
            Circle().fill(Color.white).frame(width: 28, height: 28)
            Circle().fill(Color(hex: 0xE02F25)).frame(width: 23, height: 23)
            Flame().fill(Color(hex: 0xFFE08A)).frame(width: 12, height: 14).offset(y: -1)
        }
    }

    private struct Flame: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            let w = rect.width, h = rect.height
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addCurve(to: CGPoint(x: rect.midX, y: rect.maxY), control1: CGPoint(x: rect.minX + w * 1.08, y: rect.minY + h * 0.5), control2: CGPoint(x: rect.minX + w * 0.92, y: rect.maxY))
            path.addCurve(to: CGPoint(x: rect.midX, y: rect.minY), control1: CGPoint(x: rect.minX + w * 0.08, y: rect.maxY), control2: CGPoint(x: rect.minX - w * 0.08, y: rect.minY + h * 0.57))
            return path
        }
    }
}

private struct MapUdo: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let hat: String?
    @State private var hop = false

    init(hat: String?) {
        self.hat = hat
    }

    var body: some View {
        UdoView(pose: "idle", hat: hat, size: 92)
            .background(alignment: .bottom) {
                Ellipse().fill(Color(hex: 0x1E0414, opacity: 0.35))
                    .frame(width: 72, height: 18)
                    .blur(radius: 4)
                    .offset(y: 4)
            }
            .offset(y: hop ? -6 : 0)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.42).repeatForever(autoreverses: true)) { hop = true }
            }
    }
}

/// The picture card of a place across the road, its name on a red ribbon; dark with a lock until it opens.
private struct PlaceCard: View {
    let place: SlurpPlace
    let open: Bool
    let width: CGFloat

    var body: some View {
        let cardWidth = min(330, width - 56)
        let cardHeight: CGFloat = 132
        ZStack {
            Image(place.room)
                .resizable()
                .scaledToFill()
                .frame(width: cardWidth, height: cardHeight)
                .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                .overlay {
                    if !open {
                        RoundedRectangle(cornerRadius: 19, style: .continuous).fill(Color(hex: 0x30123A, opacity: 0.6))
                        VStack(spacing: 6) {
                            Image("lock").resizable().scaledToFit().frame(height: 46)
                            OutlinedText(text: L("home.level", ["n": place.firstLevel]), size: 18)
                        }
                        .offset(y: -8)
                    }
                }
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color(hex: 0xFFF8EA))
                        .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color(hex: 0xA8733F)).offset(y: 4))
                        .shadow(color: Color(hex: 0x14020E, opacity: 0.5), radius: 14, x: 4, y: 16)
                )
            Text(place.name)
                .font(SlurpFont.display(21))
                .foregroundStyle(Color.white)
                .slurpTextLip(Color(hex: 0x941119))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 22)
                .frame(height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: 0xFF7356), Color(hex: 0xDD2E25)], startPoint: .top, endPoint: .bottom))
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(hex: 0x941119)).offset(y: 5))
                )
                .offset(y: cardHeight / 2 + 4)
        }
        .frame(width: width, height: MapGeometry.head)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(open ? place.name : "\(place.name), \(L("home.locked", ["n": place.firstLevel - 1]))")
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Previews

#Preview("03 Map, level 87") {
    MapScreen(
        state: MapState(currentLevel: 87, coins: 2480, totalStars: 241, levelStars: [85: 3, 86: 3], giftWaiting: true, dailyWaiting: true),
        onPlay: { _ in }, onDaily: {}, onMidnight: {}, onGift: {}, onNoAds: {}, onShop: {}, onStars: {}, onTab: { _ in }
    )
}

#Preview("03 Map, first run") {
    MapScreen(
        state: MapState(currentLevel: 4, coins: 150, totalStars: 9, levelStars: [1: 3, 2: 3, 3: 3]),
        onPlay: { _ in }, onDaily: {}, onMidnight: {}, onGift: {}, onNoAds: {}, onShop: {}, onStars: {}, onTab: { _ in }
    )
}

#Preview("03 Map, hard and finished") {
    MapScreen(
        state: MapState(currentLevel: 301, coins: 9000, totalStars: 900, showsNoAds: false, hat: "hat_crown"),
        onPlay: { _ in }, onDaily: {}, onMidnight: {}, onGift: {}, onNoAds: {}, onShop: {}, onStars: {}, onTab: { _ in }
    )
}
