import Foundation

// The money logic that needs no StoreKit: product ids, coin amounts, who is ad-free, paywall maths.
// Pure Swift, compiled into the unit tests (app/GameTests/MoneyStoreTests.swift). Store.swift does the StoreKit part.
// Products and prices: handoff/02_DESIGN/MONETIZATION.md "Prices". Never change ids or amounts without the owner.

/// The products of the game. The full id is "<ProductPrefix>.<rawValue>", here "lv.slurp.pass.yearly".
/// The same ids are in App Store Connect and in Products.storekit.
enum ProductKind: String, CaseIterable, Codable {
    case passMonthly = "pass.monthly"
    case passYearly = "pass.yearly"
    case removeAds = "removeads.forever"
    case coinsSmall = "coins.small"
    case coinsMedium = "coins.medium"
    case coinsLarge = "coins.large"

    var isCoinPack: Bool {
        return coinAmount != nil
    }

    var isPass: Bool {
        return self == .passMonthly || self == .passYearly
    }

    /// Coins a pack gives. Fixed here, not in remote config: the App Store text of the product promises the number.
    var coinAmount: Int? {
        switch self {
        case .coinsSmall: return 500
        case .coinsMedium: return 1_500
        case .coinsLarge: return 4_000
        case .passMonthly, .passYearly, .removeAds: return nil
        }
    }

    /// The three packs, small to large, in shop order.
    static let coinPacks: [ProductKind] = [.coinsSmall, .coinsMedium, .coinsLarge]
}

/// Turns full product ids into ProductKind and back.
struct ProductCatalog: Equatable {
    let prefix: String

    func productID(_ kind: ProductKind) -> String {
        return "\(prefix).\(kind.rawValue)"
    }

    var allProductIDs: [String] {
        return ProductKind.allCases.map { productID($0) }
    }

    /// Accepts the full id ("lv.slurp.coins.small") and the short one ("coins.small", as ShopOffer uses).
    func kind(for id: String) -> ProductKind? {
        if let kind = ProductKind.allCases.first(where: { productID($0) == id }) {
            return kind
        }
        return ProductKind(rawValue: id)
    }
}

/// What the player owns right now. Forced ads (banner, interstitial, app-open) are off when `isAdFree`.
/// Rewarded ads stay for everybody (MONETIZATION.md "Every rule in one table": Rewarded ads stay for everybody).
struct StoreEntitlements: Equatable, Codable {
    /// No-Ads Pass, monthly or yearly, including the free trial week.
    var isPass: Bool = false
    /// Remove Ads forever (non-consumable).
    var hasRemoveAds: Bool = false

    var isAdFree: Bool { return isPass || hasRemoveAds }
    /// Pass perks: 3 free hints a day, 50 coins a day, Crown and Midnight Gold rim. Remove Ads does NOT give them.
    var hasPassPerks: Bool { return isPass }

    /// One verified transaction from StoreKit's current entitlements, reduced to what matters.
    struct Owned: Equatable {
        var productID: String
        var revokedAt: Date?
        /// Subscriptions only. Nil for a non-consumable.
        var expiresAt: Date?
        /// True for a refunded or upgraded-away transaction, which no longer counts.
        var isUpgraded: Bool = false

        init(productID: String, revokedAt: Date? = nil, expiresAt: Date? = nil, isUpgraded: Bool = false) {
            self.productID = productID
            self.revokedAt = revokedAt
            self.expiresAt = expiresAt
            self.isUpgraded = isUpgraded
        }
    }

    /// The entitlement from a list of owned items. Coin packs never count; revoked, upgraded or expired items do not count.
    static func resolve(_ owned: [Owned], catalog: ProductCatalog, now: Date) -> StoreEntitlements {
        var result = StoreEntitlements()
        for item in owned where item.revokedAt == nil && !item.isUpgraded {
            guard let kind = catalog.kind(for: item.productID) else { continue }
            if let expires = item.expiresAt, expires <= now { continue }
            switch kind {
            case .passMonthly, .passYearly: result.isPass = true
            case .removeAds: result.hasRemoveAds = true
            case .coinsSmall, .coinsMedium, .coinsLarge: break
            }
        }
        return result
    }

    /// The first moment a counted subscription runs out (B-026): Store checks the entitlements again then, so a pass that
    /// ends during a long session stops its perks and brings the ads back without waiting for the next foreground.
    static func nextExpiry(_ owned: [Owned], catalog: ProductCatalog, now: Date) -> Date? {
        return owned.filter { item in
            item.revokedAt == nil && !item.isUpgraded && catalog.kind(for: item.productID) != nil
        }
        .compactMap { $0.expiresAt }
        .filter { $0 > now }
        .min()
    }
}

/// Remembers which coin transactions were already paid out, so a transaction StoreKit sends twice
/// (purchase result and Transaction.updates, or an unfinished one after a crash) gives its coins once.
/// The progress agent's grant should still be idempotent by transaction id; this is the second lock.
struct CoinDeliveryLog: Codable, Equatable {
    private(set) var deliveredIDs: [String] = []
    /// Oldest ids are dropped after this many. StoreKit never re-sends a finished transaction, so a short memory is enough.
    var capacity: Int = 200

    func wasDelivered(_ transactionID: String) -> Bool {
        return deliveredIDs.contains(transactionID)
    }

    mutating func markDelivered(_ transactionID: String) {
        guard !wasDelivered(transactionID) else { return }
        deliveredIDs.append(transactionID)
        if deliveredIDs.count > capacity {
            deliveredIDs.removeFirst(deliveredIDs.count - capacity)
        }
    }
}

/// Paywall maths and which money cards are shown. Prices themselves always come from StoreKit.
enum StoreOfferRules {
    /// "Save 58%" for the yearly plan: 1 - yearly / (12 x monthly), rounded down. Nil if it would not be a saving.
    static func savePercent(yearly: Decimal, monthly: Decimal) -> Int? {
        guard yearly > 0, monthly > 0 else { return nil }
        let fullYear = monthly * 12
        guard yearly < fullYear else { return nil }
        let saving = (fullYear - yearly) / fullYear * 100
        var value = saving
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 0, .down)
        let percent = NSDecimalNumber(decimal: rounded).intValue
        return percent > 0 ? percent : nil
    }

    /// The pass card in the shop disappears once the pass is active.
    static func showsPassCard(_ owned: StoreEntitlements) -> Bool {
        return !owned.isPass
    }

    /// Remove Ads is not offered to someone who already has the pass or Remove Ads (QA E11).
    static func offersRemoveAds(_ owned: StoreEntitlements) -> Bool {
        return !owned.isAdFree
    }

    /// The trial words are shown only when Apple says this account may still get the trial (QA E3).
    static func trialText(periodText: String?, isEligible: Bool) -> String? {
        guard isEligible, let text = periodText, !text.isEmpty else { return nil }
        return text
    }

    /// "7 days", "1 month", "1 year". A week is written in days, as the trial is described everywhere.
    static func periodText(unit: PeriodUnit, value: Int) -> String {
        switch unit {
        case .day: return value == 1 ? "1 day" : "\(value) days"
        case .week: return "\(value * 7) days"
        case .month: return value == 1 ? "1 month" : "\(value) months"
        case .year: return value == 1 ? "1 year" : "\(value) years"
        }
    }

    /// "month" or "year", for "€3.99 a month".
    static func perText(unit: PeriodUnit, value: Int) -> String {
        let name: String
        switch unit {
        case .day: name = "day"
        case .week: name = "week"
        case .month: name = "month"
        case .year: name = "year"
        }
        return value == 1 ? name : "\(value) \(name)s"
    }

    enum PeriodUnit: Equatable {
        case day, week, month, year
    }
}
