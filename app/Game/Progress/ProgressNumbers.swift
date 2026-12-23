import Foundation

/// Every number of the meta game, each with its source.
/// "GD 7" = handoff/02_DESIGN/GAME-DESIGN.md section 7, "MON" = MONETIZATION.md, "app.js" = the prototype,
/// "tokens" = Resources/tokens.json. The values that remote_config.json carries are overlaid by `init(economy:)`.
struct ProgressNumbers: Equatable {
    // Start (GD 7, remote config economy.startCoins)
    var startCoins = 150
    var startHelpers: [ProgressHelper: Int] = [.hint: 3, .sticks: 1, .peek: 2]

    // Wins (GD 7)
    var winCoins = 10
    var coinsPerStar = 5
    var hardBonus = 25
    var dailyBonus = 30
    var replayCoins = 5
    /// Tutorial levels 1, 2, 3 pay 0, 0, 25 (GD 7).
    var tutorialCoins = [0, 0, 25]
    var tutorialLevels = 3

    // Helpers (GD 7, MON): hint 60, chopsticks 120, peek 90. One for an ad when you have none.
    var helperPrices: [ProgressHelper: Int] = [.hint: 60, .sticks: 120, .peek: 90]
    var helpersPerAd = 1

    // Revive (GD 7): 2 hearts, ad or 90 coins, once per level.
    var reviveCoins = 90
    var reviveHearts = 2

    // Free coins for an ad (GD 7, MON).
    var freeCoinsForAd = 50

    // Daily gift, 7 days, then again (GD 7). Coins on days 1, 3, 5, 7, helpers on 2, 4, 6. Twice for an ad.
    var gifts: [ProgressGift] = [
        .coins(40), .helper(.hint, 1), .coins(80), .helper(.peek, 1), .coins(120), .helper(.sticks, 1), .coins(250)
    ]

    // Daily Bowl streak (GD 7): every 7 days in a row, 200 coins and one Chopsticks.
    var streakEvery = 7
    var streakCoins = 200
    var streakHelper: ProgressHelper = .sticks

    // Midnight Menu (GD 6 + 7, MON): opens after level 10, 3 hearts for the run, one continue,
    // 5 coins per bowl, at the end 4 per bowl + 1 per 5 noodles, at most 120.
    var midnightOpensAfterLevel = 10
    var midnightHearts = 3
    var midnightContinues = 1
    /// Hearts after the continue: app.js revive() calls Play.revive(2) for every mode.
    var midnightContinueHearts = 2
    var midnightCoinsPerBowl = 5
    var midnightEndCoinsPerBowl = 4
    var midnightEndNoodlesPerCoin = 5
    var midnightEndMaxCoins = 120

    // No-Ads Pass (GD 8, MON): 50 coins and 3 free hints a day.
    var passDailyCoins = 50
    var passFreeHintsPerDay = 3

    // Journey (GD 6): 300 levels in 6 places of 50, a painting every 10 levels (30 in all).
    var levelCount = 300
    var levelsPerWorld = 50
    var levelsPerPainting = 10
    var paintingCount = 30
    /// Stars by mistakes (GD 2): 0 -> 3, 1 -> 2, more -> 1.
    func stars(mistakes: Int) -> Int {
        return mistakes <= 0 ? 3 : (mistakes == 1 ? 2 : 1)
    }

    /// Kitchen (GD 7): 12 things paid for with stars, each gives 40 + 10 x index coins (index from 0, as app.js).
    var kitchen: [ProgressKitchenItem] = [
        .init(id: "lantern", stars: 6), .init(id: "stool", stars: 9), .init(id: "soy", stars: 12),
        .init(id: "radio", stars: 18), .init(id: "oil", stars: 24), .init(id: "herbs", stars: 30),
        .init(id: "frog", stars: 40), .init(id: "steamer", stars: 55), .init(id: "coconut", stars: 75),
        .init(id: "planet", stars: 100), .init(id: "teapot", stars: 130), .init(id: "candles", stars: 170)
    ]
    var kitchenBaseCoins = 40
    var kitchenCoinsStep = 10

    /// Rims (GD 7 + tokens.json "bowls" + bowl.js STYLES): six come with the places, five cost coins, one is pass only.
    /// `world` = the place that gives it; price nil = pass only. "auto" (Match the place) is always owned.
    var rims: [ProgressSkin] = [
        .init(id: "lantern", price: 0, world: 1), .init(id: "nonna", price: 0, world: 2),
        .init(id: "celadon", price: 0, world: 3), .init(id: "lagoon", price: 0, world: 4),
        .init(id: "orbit", price: 0, world: 5), .init(id: "royal", price: 0, world: 6),
        .init(id: "ink", price: 400), .init(id: "peach", price: 600), .init(id: "matcha", price: 900),
        .init(id: "copper", price: 1200), .init(id: "snow", price: 1600), .init(id: "midnight", price: nil)
    ]
    /// Udo's hats (GD 7 + app.js HATS): none and the chef hat are free, crown is pass only.
    var hats: [ProgressSkin] = [
        .init(id: "none", price: 0), .init(id: "hat_toque", price: 0), .init(id: "hat_boater", price: 300),
        .init(id: "hat_leaf", price: 500), .init(id: "hat_shades", price: 800), .init(id: "hat_antenna", price: 1200),
        .init(id: "hat_crown", price: nil)
    ]

    /// Rule cards (levels.json "intro", GD 6). Shown once, before the level.
    var ruleCards: [Int: String] = [12: "topping", 23: "egg", 52: "two", 102: "tie", 152: "ice", 202: "hot", 252: "cloche"]

    /// Days of Daily Bowl history kept in the save (app.js keeps 14; we keep more for the week row and merges).
    var dailyHistoryKept = 60

    static let design = ProgressNumbers()

    init() {}

    /// The design values, with the ones remote_config.json carries taken from there.
    /// `ads.endlessContinuesPerRun` is the Midnight Menu continue count (B-028).
    /// Coin pack amounts stay fixed in ProductKind.coinAmount: they are part of the App Store product.
    init(economy: EconomyRules, ads: AdRules = AdRules()) {
        self.init()
        midnightContinues = ads.endlessContinuesPerRun
        startCoins = economy.startCoins
        winCoins = economy.winCoins
        coinsPerStar = economy.coinsPerStar
        helperPrices[.hint] = economy.hintCost
        helperPrices[.sticks] = economy.boosterCost
        passDailyCoins = economy.passDailyCoins
        passFreeHintsPerDay = economy.passFreeHintsPerDay
        // dailyGiftCoins is [40, 0, 80, 0, 120, 0, 250]: a non-zero entry replaces the coins of that day,
        // a zero keeps the helper of that day.
        if economy.dailyGiftCoins.count == gifts.count {
            for (index, amount) in economy.dailyGiftCoins.enumerated() where amount > 0 {
                if case .coins = gifts[index] { gifts[index] = .coins(amount) }
            }
        }
    }

    func price(of helper: ProgressHelper) -> Int {
        return helperPrices[helper] ?? 0
    }

    func world(ofLevel level: Int) -> Int {
        let clamped = min(max(level, 1), levelCount)
        return (clamped - 1) / levelsPerWorld + 1
    }

    var worldCount: Int { return levelCount / levelsPerWorld }
}

enum ProgressHelper: String, Codable, CaseIterable {
    /// Same keys as SaveData.boosters and Economy.hintKey.
    case hint, sticks, peek
}

enum ProgressGift: Equatable {
    case coins(Int)
    case helper(ProgressHelper, Int)
}

struct ProgressKitchenItem: Equatable {
    let id: String
    let stars: Int
}

struct ProgressSkin: Equatable {
    let id: String
    /// 0 = free, nil = pass only.
    let price: Int?
    /// The place that gives this rim, nil for bought ones.
    var world: Int? = nil
}
