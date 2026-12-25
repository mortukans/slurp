import SwiftUI

/// A coin pack in the shop. `price` is StoreKit's `Product.displayPrice`; nil while the App Store has not answered.
struct ShopOffer: Identifiable, Equatable {
    /// The product id (or ProductKind raw value) the caller buys with.
    let id: String
    let coins: Int
    /// "Handful", "Big bowl", "Full pot".
    let name: String
    let price: String?
    var isBestValue: Bool = false
    /// 1, 2 or 3: how big the coin stack picture is.
    var size: Int = 1

    /// The three packs of GAME-DESIGN 7 with the given prices (small, medium, large).
    static func standard(ids: [String] = ["coins.small", "coins.medium", "coins.large"], prices: [String?]) -> [ShopOffer] {
        let coins = [500, 1500, 4000]
        return (0..<3).map { i in
            ShopOffer(id: ids[i], coins: coins[i], name: L("shop.pack.\(i + 1)"),
                      price: i < prices.count ? prices[i] : nil, isBestValue: i == 2, size: i + 1)
        }
    }
}

/// A helper for coins in the shop.
struct ShopHelperOffer: Identifiable, Equatable {
    let helper: ScreenHelperKind
    /// How many the player has.
    let owned: Int
    let price: Int
    var id: String { helper.rawValue }
}

/// 18_shop: Shop tab. Pass card, Remove Ads, three coin packs, free coins for an ad, helpers, Restore.
/// Every money price is passed in from StoreKit, never typed here.
struct SlurpShopScreen: View {
    @Environment(\.slurpFeedback) private var feedback
    let coins: Int
    /// Place of the background.
    let world: Int
    /// False when the player has the pass (the card goes away).
    let showsPass: Bool
    /// False when the player has the pass or Remove Ads.
    let showsRemoveAds: Bool
    /// StoreKit price of Remove Ads; nil while loading.
    let removeAdsPrice: String?
    let offers: [ShopOffer]
    let helpers: [ShopHelperOffer]
    var freeCoins: Int = 50
    /// False hides the free-coins card (no rewarded ad ready).
    var canWatchAd: Bool = true
    /// True while a purchase or restore runs: money buttons are disabled.
    var isBusy: Bool = false
    let onPass: () -> Void
    let onBuyRemoveAds: () -> Void
    let onBuyCoins: (ShopOffer) -> Void
    let onFreeCoins: () -> Void
    let onBuyHelper: (ScreenHelperKind) -> Void
    let onRestore: () -> Void

    private var columns: [GridItem] { Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: 3) }

    var body: some View {
        ZStack {
            ScrPageBackground(world: world)
            VStack(spacing: 0) {
                ScrPageHeader(title: L("shop.title")) { ScrCoinPill(coins: coins) }
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 20) {
                        if showsPass { passCard }
                        if showsRemoveAds { removeAdsCard }
                        ScrSectionTitle(text: L("shop.coins"))
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(offers) { packTile($0) }
                        }
                        if canWatchAd { freeCard }
                        ScrSectionTitle(text: L("shop.boosters"))
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(helpers) { helperTile($0) }
                        }
                        Button {
                            feedback.tap()
                            onRestore()
                        } label: {
                            Text(L("shop.restore"))
                                .font(SlurpFont.heavy(16))
                                .underline()
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.8), radius: 3, y: 1)
                                .frame(maxWidth: .infinity, minHeight: 48)
                        }
                        .buttonStyle(.plain)
                        .disabled(isBusy)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
        }
        .dynamicTypeSize(...SlurpTypeCap.page)
    }

    // MARK: Cards

    private var passCard: some View {
        Button {
            feedback.tap()
            onPass()
        } label: {
            HStack(spacing: 12) {
                Image("crown")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 76)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("shop.pass"))
                        .font(SlurpFont.display(24))
                        .foregroundStyle(.white)
                        .shadow(color: ScrColor.hex(0x3C0028, 0.6), radius: 0, y: 2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(L("shop.pass.text"))
                        .font(SlurpFont.body(15))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "play.fill")
                    .font(.system(size: 18, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .fill(LinearGradient(colors: [ScrColor.hex(0xFFC94A), ScrColor.hex(0xE88600)], startPoint: .top, endPoint: .bottom))
                            .background(RoundedRectangle(cornerRadius: 17, style: .continuous).fill(ScrColor.hex(0x934A00)).offset(y: 4))
                    )
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 15)
            .padding(.horizontal, 14)
            .background(
                ScrCardBackground(
                    radius: 26,
                    top: ScrColor.hex(0x8A3398),
                    bottom: ScrColor.hex(0xE0604A),
                    edge: ScrColor.hex(0xFFD97A),
                    lip: ScrColor.hex(0x9A5A10)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(LinearGradient(
                            stops: [.init(color: ScrColor.hex(0x6A3390), location: 0),
                                    .init(color: ScrColor.hex(0xC02F6A), location: 0.58),
                                    .init(color: ScrColor.hex(0xFF8A3A), location: 1)],
                            startPoint: .topLeading, endPoint: .bottomTrailing))
                        .padding(3)
                )
            )
        }
        .buttonStyle(ScrPressStyle())
        .accessibilityLabel("\(L("shop.pass")). \(L("shop.pass.text"))")
        .accessibilityHint(L("shop.pass.cta"))
    }

    private var removeAdsCard: some View {
        HStack(spacing: 12) {
            Image("icon_noads")
                .resizable()
                .scaledToFit()
                .frame(width: 62)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(L("shop.remove"))
                    .font(SlurpFont.display(19))
                    .foregroundStyle(ScrColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L("shop.remove.text"))
                    .font(SlurpFont.body(14.5))
                    .foregroundStyle(ScrColor.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            ScrGlossyButton(title: removeAdsPrice ?? "…", color: .green, fontSize: 18, height: 48, radius: 19,
                            horizontalPadding: 16, fillsWidth: false, action: onBuyRemoveAds)
                .fixedSize()
                .disabled(removeAdsPrice == nil || isBusy)
        }
        .scrCard()
        .accessibilityElement(children: .contain)
    }

    private var freeCard: some View {
        HStack(spacing: 12) {
            Image("coin")
                .resizable()
                .scaledToFit()
                .frame(width: 54)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(L("shop.free"))
                    .font(SlurpFont.display(19))
                    .foregroundStyle(ScrColor.text)
                Text(L("shop.free.text"))
                    .font(SlurpFont.body(14.5))
                    .foregroundStyle(ScrColor.textSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            ScrGlossyButton(title: "+\(freeCoins)", color: .teal, systemIcon: "video.fill", fontSize: 18, height: 48,
                            radius: 19, horizontalPadding: 16, fillsWidth: false,
                            spokenLabel: L("toast.coins", ["n": freeCoins]), action: onFreeCoins)
                .fixedSize()
        }
        .scrCard()
        .accessibilityElement(children: .contain)
    }

    // MARK: Tiles

    private func packTile(_ offer: ShopOffer) -> some View {
        VStack(spacing: 4) {
            ScrCoinStack(size: offer.size)
                .frame(width: 84, height: 66)
            Group {
                Text(verbatim: String(offer.coins))
                    .font(SlurpFont.display(17))
                    .foregroundStyle(ScrColor.text)
                Text(offer.name)
                    .font(SlurpFont.body(14))
                    .foregroundStyle(ScrColor.textSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .accessibilityHidden(true)
            Spacer(minLength: 2)
            ScrGlossyButton(title: offer.price ?? "…", color: .green, fontSize: 16, height: 46, radius: 17,
                            horizontalPadding: 6, spokenLabel: packLabel(offer), action: { onBuyCoins(offer) })
                .disabled(offer.price == nil || isBusy)
        }
        .padding(.horizontal, 6)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, minHeight: 176)
        .background(
            ScrCardBackground(
                radius: 22,
                bottom: ScrColor.tileBottom,
                edge: offer.isBestValue ? ScrColor.hex(0xFFB52E) : .white,
                edgeWidth: offer.isBestValue ? 4 : 3,
                lip: offer.isBestValue ? ScrColor.hex(0xB86200) : ScrColor.lip,
                lipHeight: 5
            )
        )
        .overlay(alignment: .top) {
            if offer.isBestValue {
                Text(L("shop.best"))
                    .font(SlurpFont.display(13))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(ScrColor.badgeRed))
                    .offset(y: -12)
                    .accessibilityHidden(true)
            }
        }
    }

    /// "Full pot, 4000 coins, Best value, €9.99".
    private func packLabel(_ offer: ShopOffer) -> String {
        var parts = [offer.name, L("gift.coins", ["n": offer.coins])]
        if offer.isBestValue { parts.append(L("shop.best")) }
        if let price = offer.price { parts.append(price) }
        return parts.joined(separator: ", ")
    }

    private func helperTile(_ offer: ShopHelperOffer) -> some View {
        VStack(spacing: 4) {
            Image(offer.helper.image)
                .resizable()
                .scaledToFit()
                .frame(width: 74, height: 58)
                .accessibilityHidden(true)
            Group {
                Text(offer.helper.title)
                    .font(SlurpFont.display(15))
                    .foregroundStyle(ScrColor.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(scrL("shop.have", ["n": offer.owned]))
                    .font(SlurpFont.body(13.5))
                    .foregroundStyle(ScrColor.textSoft)
            }
            .accessibilityHidden(true)
            Spacer(minLength: 2)
            ScrGlossyButton(title: "\(offer.price)", color: .amber, icon: "coin", fontSize: 16, height: 46, radius: 17,
                            horizontalPadding: 6,
                            spokenLabel: "\(offer.helper.title), \(scrL("shop.have", ["n": offer.owned])), \(L("gift.coins", ["n": offer.price]))",
                            action: { onBuyHelper(offer.helper) })
                .disabled(isBusy)
        }
        .padding(.horizontal, 6)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, minHeight: 170)
        .background(ScrCardBackground(radius: 22, bottom: ScrColor.tileBottom, lipHeight: 5))
    }
}

/// A heap of 3, 5 or 8 coins (positions from the prototype).
struct ScrCoinStack: View {
    let size: Int

    private static let spots: [[(CGFloat, CGFloat)]] = [
        [(8, 26), (38, 26), (23, 4)],
        [(2, 30), (26, 30), (46, 30), (14, 10), (36, 10)],
        [(0, 32), (20, 32), (40, 32), (52, 22), (8, 14), (30, 12), (46, 8), (23, -6)]
    ]

    var body: some View {
        let spots = Self.spots[max(0, min(2, size - 1))]
        ZStack(alignment: .topLeading) {
            ForEach(Array(spots.enumerated()), id: \.offset) { _, spot in
                Image("coin")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 34, height: 34)
                    .offset(x: spot.0, y: spot.1)
            }
        }
        .frame(width: 84, height: 66, alignment: .topLeading)
        .accessibilityHidden(true)
    }
}

#Preview("Shop") {
    SlurpShopScreen(
        coins: 2505, world: 2, showsPass: true, showsRemoveAds: true, removeAdsPrice: "€7.99",
        offers: ShopOffer.standard(prices: ["€1.99", "€4.99", "€9.99"]),
        helpers: ScreenHelperKind.allCases.map { ShopHelperOffer(helper: $0, owned: 2, price: $0.defaultPrice) },
        onPass: {}, onBuyRemoveAds: {}, onBuyCoins: { _ in }, onFreeCoins: {}, onBuyHelper: { _ in }, onRestore: {}
    )
    .safeAreaInset(edge: .bottom, spacing: 0) { ScrPreviewTabBar() }
}

#Preview("Shop, loading prices, pass owner") {
    SlurpShopScreen(
        coins: 140, world: 5, showsPass: false, showsRemoveAds: false, removeAdsPrice: nil,
        offers: ShopOffer.standard(prices: []),
        helpers: ScreenHelperKind.allCases.map { ShopHelperOffer(helper: $0, owned: 0, price: $0.defaultPrice) },
        canWatchAd: false,
        onPass: {}, onBuyRemoveAds: {}, onBuyCoins: { _ in }, onFreeCoins: {}, onBuyHelper: { _ in }, onRestore: {}
    )
    .safeAreaInset(edge: .bottom, spacing: 0) { ScrPreviewTabBar() }
}
