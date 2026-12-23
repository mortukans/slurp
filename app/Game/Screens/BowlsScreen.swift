import SwiftUI

// 14_paintings, 15_rims, 16_hats: the Bowls tab with its three sub-tabs.

enum BowlsTab: Hashable, CaseIterable {
    case paintings, rims, hats

    var title: String {
        switch self {
        case .paintings: return L("album.tab.art")
        case .rims: return L("album.tab.rims")
        case .hats: return L("album.tab.hats")
        }
    }
}

/// What the bottom of a rim or hat tile shows.
enum BowlSkinState: Equatable {
    /// Worn now: "In use" with a tick, green frame.
    case inUse
    /// Owned or free: green "Use".
    case owned
    /// Can be bought for coins: amber button with the price.
    case price(Int)
    /// Comes with a place: "Level n", no button.
    case level(Int)
    /// Only with the No-Ads Pass: plum "Pass" button with the crown.
    case passOnly
}

// MARK: - Items

struct PaintingItem: Identifiable, Equatable {
    /// 0...29, one every ten levels.
    let id: Int
    let name: String
    let found: Bool

    var unlockLevel: Int { id * 10 + 10 }
    /// The painting asset, e.g. "painting_00_lazy-wave".
    var image: String { "painting_" + String(format: "%02d", id) + "_" + PaintingItem.slugs[id] }
    /// Paintings 0-4 sit in Lantern bowls, 5-9 in Nonna bowls, and so on.
    var rim: String { ScrPlace.rims[min(5, id / 5)] }

    /// English names; they make the asset slugs. The names on screen come from strings.en.json "art.name.<n>".
    static let names = ["Lazy Wave", "Moon Carp", "Paper Lantern", "Night Cat", "Mountain Tea", "Big Lemon", "Olive Branch",
                        "Rooster", "Little Boat", "Tomato Vine", "Lotus", "Bamboo Rain", "Dragonfly", "Slow Snail",
                        "Banana Leaf", "Sea Shell", "Crab Dance", "Big Sun", "Octo Hug", "Palm Island", "Ringed Planet",
                        "Soup Rocket", "Visitor", "Comet Tail", "Moon Rabbit", "Gold Crown", "Calm Swan", "Rose",
                        "Royal Teacup", "Peacock Feather"]

    static let slugs = names.map { $0.lowercased().replacingOccurrences(of: " ", with: "-") }

    /// All 30 paintings; the first `foundCount` are found (one per ten levels finished).
    static func all(foundCount: Int) -> [PaintingItem] {
        names.indices.map { PaintingItem(id: $0, name: L("art.name.\($0)"), found: $0 < foundCount) }
    }
}

struct RimItem: Identifiable, Equatable {
    /// "auto" for Match the place, else a rim id from tokens.json bowls ("lantern", "ink", ...).
    let id: String
    let name: String
    let state: BowlSkinState
    /// Asset to show: a full bowl with this rim.
    let image: String

    /// Ids, English names (shown from strings.en.json "rim.<id>") and coin prices (-1: pass only).
    static let catalogue: [(id: String, name: String, price: Int)] = [
        ("lantern", "Lantern Red", 0), ("nonna", "Nonna Blue", 0), ("celadon", "Garden Celadon", 0),
        ("lagoon", "Lagoon", 0), ("orbit", "Orbit", 0), ("royal", "Royal Gold", 0),
        ("ink", "Ink Kitchen", 400), ("peach", "Peach Bun", 600), ("matcha", "Matcha", 900),
        ("copper", "Copper Pot", 1200), ("snow", "Snow Dish", 1600), ("midnight", "Midnight Gold", -1)
    ]

    /// The 13 tiles of 15_rims, worked out like the prototype does.
    /// - Parameters:
    ///   - selected: the rim in use ("auto" for Match the place).
    ///   - bought: rims bought with coins.
    ///   - reachedWorld: the place of the player's current level (1...6). The first six rims come with the places.
    static func standard(selected: String, bought: Set<String>, hasPass: Bool, reachedWorld: Int) -> [RimItem] {
        let auto = RimItem(id: "auto", name: L("album.auto"), state: selected == "auto" ? .inUse : .owned,
                           image: "bowl_\(ScrPlace.rim(reachedWorld))_full")
        let rest = catalogue.indices.map { index -> RimItem in
            let rim = catalogue[index]
            let owned = bought.contains(rim.id) || (index < 6 && reachedWorld >= index + 1) || (rim.price < 0 && hasPass)
            let state: BowlSkinState
            if selected == rim.id { state = .inUse }
            else if owned { state = .owned }
            else if rim.price < 0 { state = .passOnly }
            else if index < 6 { state = .level(index * 50 + 1) }
            else { state = .price(rim.price) }
            return RimItem(id: rim.id, name: L("rim.\(rim.id)"), state: state, image: "bowl_\(rim.id)_full")
        }
        return [auto] + rest
    }
}

struct HatItem: Identifiable, Equatable {
    /// "none" or a hat sprite name ("hat_toque", ...).
    let id: String
    let state: BowlSkinState
    var name: String { L("hat.\(id)") }

    static let catalogue: [(id: String, price: Int)] = [
        ("none", 0), ("hat_toque", 0), ("hat_boater", 300), ("hat_leaf", 500),
        ("hat_shades", 800), ("hat_antenna", 1200), ("hat_crown", -1)
    ]

    static func standard(selected: String, bought: Set<String>, hasPass: Bool) -> [HatItem] {
        catalogue.map { hat -> HatItem in
            let owned = hat.price == 0 || bought.contains(hat.id) || (hat.price < 0 && hasPass)
            let state: BowlSkinState
            if selected == hat.id { state = .inUse }
            else if owned { state = .owned }
            else if hat.price < 0 { state = .passOnly }
            else { state = .price(hat.price) }
            return HatItem(id: hat.id, state: state)
        }
    }
}

// MARK: - Screen

/// The Bowls tab. Tapping Use or a price calls `onRim` / `onHat` with the tile; the caller decides
/// (equip, buy, or the try-for-one-level card when coins are short). Pass buttons call `onPass`.
struct BowlsScreen: View {
    @Binding var tab: BowlsTab
    let coins: Int
    /// Place of the background (the player's current place).
    let world: Int
    let paintings: [PaintingItem]
    let rims: [RimItem]
    let hats: [HatItem]
    let onRim: (RimItem) -> Void
    let onHat: (HatItem) -> Void
    let onPass: () -> Void
    var onCoins: (() -> Void)?

    private var columns: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: 3) }

    var body: some View {
        ZStack {
            ScrPageBackground(world: world)
            VStack(spacing: 0) {
                ScrPageHeader(title: L("album.title")) { ScrCoinPill(coins: coins, action: onCoins) }
                ScrTabs(tabs: BowlsTab.allCases.map { ($0, $0.title) }, selection: $tab)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 8)
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 12) {
                        switch tab {
                        case .paintings: paintingsGrid
                        case .rims: rimsGrid
                        case .hats: hatsGrid
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
            }
        }
        .dynamicTypeSize(...SlurpTypeCap.page)
    }

    // MARK: Paintings

    private var paintingsGrid: some View {
        VStack(spacing: 12) {
            ScrSectionTitle(text: scrL("album.count", ["n": paintings.filter(\.found).count, "m": paintings.count]))
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(paintings) { item in
                    Tile {
                        VStack(spacing: 6) {
                            ScrPaintingPlate(item: item)
                                .frame(width: 92, height: 92)
                            Text(item.found ? item.name : scrL("home.level", ["n": item.unlockLevel]))
                                .font(item.found ? SlurpFont.display(15) : SlurpFont.heavy(15))
                                .foregroundStyle(item.found ? ScrColor.text : ScrColor.textSoft)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .minimumScaleFactor(0.75)
                        }
                        .frame(maxWidth: .infinity, minHeight: 136, alignment: .top)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(item.found ? item.name : scrL("album.art.how", ["n": item.unlockLevel]))
                }
            }
        }
    }

    // MARK: Rims

    private var rimsGrid: some View {
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(rims) { rim in
                Tile(selected: rim.state == .inUse) {
                    VStack(spacing: 6) {
                        NoodleBowlArt.picture(rim.image)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 92, height: 92)
                            .accessibilityHidden(true)
                        Text(rim.name)
                            .font(SlurpFont.display(15))
                            .foregroundStyle(ScrColor.text)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 0)
                        ScrSkinFooter(state: rim.state, action: { onRim(rim) }, onPass: onPass)
                    }
                    .frame(maxWidth: .infinity, minHeight: 186)
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(rim.name)
            }
        }
    }

    // MARK: Hats

    private var hatsGrid: some View {
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(hats) { hat in
                Tile(selected: hat.state == .inUse) {
                    VStack(spacing: 6) {
                        ScrUdo(pose: "udo_idle", hat: hat.id, width: 88)
                            .frame(height: 112, alignment: .bottom)
                        Text(hat.name)
                            .font(SlurpFont.display(15))
                            .foregroundStyle(ScrColor.text)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 0)
                        ScrSkinFooter(state: hat.state, action: { onHat(hat) }, onPass: onPass)
                    }
                    .frame(maxWidth: .infinity, minHeight: 196)
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(hat.name)
            }
        }
    }
}

/// The bottom of a rim or hat tile: Use, In use, price, Level n or Pass.
struct ScrSkinFooter: View {
    let state: BowlSkinState
    let action: () -> Void
    let onPass: () -> Void

    var body: some View {
        switch state {
        case .inUse:
            HStack(spacing: 5) {
                Image(systemName: "checkmark")
                    .font(.system(size: 15, weight: .black))
                    .foregroundStyle(ScrColor.herb)
                    .accessibilityHidden(true)
                Text(L("album.used"))
                    .font(SlurpFont.heavy(16))
                    .foregroundStyle(ScrColor.herbDark)
            }
            .frame(height: 46)
        case .owned:
            ScrGlossyButton(title: L("album.use"), color: .green, fontSize: 17, height: 46, action: action)
        case .price(let price):
            ScrGlossyButton(title: "\(price)", color: .amber, icon: "coin", fontSize: 17, height: 46,
                            spokenLabel: L("gift.coins", ["n": price]), action: action)
        case .level(let level):
            Text(scrL("home.level", ["n": level]))
                .font(SlurpFont.heavy(15))
                .foregroundStyle(ScrColor.textSoft)
                .frame(height: 46)
        case .passOnly:
            ScrGlossyButton(title: L("album.passs"), color: .plum, icon: "crown", fontSize: 16, height: 46,
                            spokenLabel: L("album.pass"), action: onPass)
        }
    }
}

/// A plate on the paintings page: found ones show the painting on the bottom of an empty bowl,
/// missing ones a dim full bowl with a question mark.
struct ScrPaintingPlate: View {
    let item: PaintingItem

    /// tokens.json bowls[].glaze, the colour of the bottom of each bowl.
    private static let glaze: [String: UInt32] = [
        "lantern": 0xFFF3DC, "nonna": 0xFFFAF0, "celadon": 0xE9FBE6,
        "lagoon": 0xFFF8E6, "orbit": 0xEFE8FF, "royal": 0xFFF6DE
    ]

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            ZStack {
                if item.found {
                    Image("bowl_\(item.rim)_empty").resizable().scaledToFit()
                    Circle()
                        .fill(ScrColor.hex(Self.glaze[item.rim] ?? 0xFFF6E4))
                        .frame(width: size * 0.56, height: size * 0.56)
                    Image(item.image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: size * 0.5, height: size * 0.5)
                } else {
                    Image("bowl_\(item.rim)_full")
                        .resizable()
                        .scaledToFit()
                        .saturation(0.45)
                        .brightness(-0.32)
                    Text("?")
                        .font(SlurpFont.display(size * 0.38))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 2)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Previews

private struct BowlsPreview: View {
    @State var tab: BowlsTab

    var body: some View {
        BowlsScreen(
            tab: $tab, coins: 2505, world: 2,
            paintings: PaintingItem.all(foundCount: 8),
            rims: RimItem.standard(selected: "auto", bought: [], hasPass: false, reachedWorld: 2),
            hats: HatItem.standard(selected: "hat_toque", bought: [], hasPass: false),
            onRim: { _ in }, onHat: { _ in }, onPass: {}, onCoins: {}
        )
        .safeAreaInset(edge: .bottom, spacing: 0) { ScrPreviewTabBar() }
    }
}

#Preview("Bowls, paintings") { BowlsPreview(tab: .paintings) }
#Preview("Bowls, rims") { BowlsPreview(tab: .rims) }
#Preview("Bowls, Udo") { BowlsPreview(tab: .hats) }
