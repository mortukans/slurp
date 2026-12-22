import Foundation

/// What Slurp! saves on top of the shared SaveData. Store it with `save.setValue(progress, key: SlurpProgress.key)`.
/// The shared save already holds coins, stars per level, boosters (hint, sticks, peek), streak, gifts and settings.
struct SlurpProgress: Codable, Equatable {
    static let key = "slurp"

    /// Rim id from tokens.json "bowls", or "auto" for the rim of the place.
    var rim = "auto"
    var ownedRims: [String] = ["auto", "lantern"]
    /// Sprite name, or "none".
    var hat = "hat_toque"
    var ownedHats: [String] = ["none", "hat_toque"]
    /// How many kitchen things stand in the room, in the order of SlurpRules.kitchen.
    var kitchenPlaced = 0
    /// Rule cards that were shown: topping, egg, two, tie, ice, hot, cloche.
    var seenRules: [String] = []
    var showsGuideLine = true
    var shakesScreen = true
    /// The board the player left in the middle.
    var openBoard: OpenBoard?

    struct OpenBoard: Codable, Equatable {
        var level: Int
        var state: SlurpState
        var usedRevive: Bool
    }
}

/// Numbers from DESIGN.md section 7. The ones the shop and ads need also live in Resources/remote_config.json.
enum SlurpRules {
    static let reviveCoins = 90
    static let reviveHearts = 2
    static let hardBonus = 25
    static let dailyBonus = 30
    static let replayCoins = 5
    static let chopsticksCost = 120
    static let peekCost = 90
    static let freeCoins = 50
    static let midnightOpensAfterLevel = 10

    enum Gift: Equatable {
        case coins(Int)
        case helper(String)
    }

    /// Seven days, then from the start again.
    static let gifts: [Gift] = [
        .coins(40), .helper("hint"), .coins(80), .helper("peek"), .coins(120), .helper("sticks"), .coins(250)
    ]

    /// Sprite name and price in stars. Each one pays 40 + 10 x index coins when it is put up.
    static let kitchen: [(sprite: String, stars: Int)] = [
        ("lantern", 6), ("stool", 9), ("soy", 12), ("radio", 18), ("oil", 24), ("herbs", 30),
        ("frog", 40), ("steamer", 55), ("coconut", 75), ("planet", 100), ("teapot", 130), ("candles", 170)
    ]

    /// Coin price, 0 = owned from the start, nil = pass only.
    static let hats: [(sprite: String, price: Int?)] = [
        ("none", 0), ("hat_toque", 0), ("hat_boater", 300), ("hat_leaf", 500),
        ("hat_shades", 800), ("hat_antenna", 1200), ("hat_crown", nil)
    ]

    static func coinsForWin(stars: Int, isFirstWin: Bool, isHard: Bool, isDaily: Bool) -> Int {
        guard isFirstWin else { return replayCoins }
        return 10 + 5 * stars + (isHard ? hardBonus : 0) + (isDaily ? dailyBonus : 0)
    }

    /// Paid when a Midnight Menu run ends, on top of 5 coins per bowl during the run.
    static func coinsForMidnight(bowls: Int, noodles: Int) -> Int {
        return min(120, 4 * bowls + noodles / 5)
    }

    static func paintings(foundWith highestLevelFinished: Int) -> Int {
        return min(30, highestLevelFinished / 10)
    }
}
