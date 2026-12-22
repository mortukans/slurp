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
    /// Longest Daily Bowl streak so far (the kit keeps only the current one).
    var bestStreak = 0
    /// GAME-DESIGN 7: the start helpers (3 Hints, 1 Chopsticks, 2 Peeks) were given.
    var startHelpersGiven = false

    init() {}

    private enum CodingKeys: String, CodingKey {
        case rim, ownedRims, hat, ownedHats, kitchenPlaced, seenRules, showsGuideLine, shakesScreen, openBoard
        case bestStreak, startHelpersGiven
    }

    /// Missing keys keep their start value, so a save from an older build still loads.
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        let start = SlurpProgress()
        rim = try box.decodeIfPresent(String.self, forKey: .rim) ?? start.rim
        ownedRims = try box.decodeIfPresent([String].self, forKey: .ownedRims) ?? start.ownedRims
        hat = try box.decodeIfPresent(String.self, forKey: .hat) ?? start.hat
        ownedHats = try box.decodeIfPresent([String].self, forKey: .ownedHats) ?? start.ownedHats
        kitchenPlaced = try box.decodeIfPresent(Int.self, forKey: .kitchenPlaced) ?? start.kitchenPlaced
        seenRules = try box.decodeIfPresent([String].self, forKey: .seenRules) ?? start.seenRules
        showsGuideLine = try box.decodeIfPresent(Bool.self, forKey: .showsGuideLine) ?? start.showsGuideLine
        shakesScreen = try box.decodeIfPresent(Bool.self, forKey: .shakesScreen) ?? start.shakesScreen
        openBoard = try? box.decodeIfPresent(OpenBoard.self, forKey: .openBoard)
        bestStreak = try box.decodeIfPresent(Int.self, forKey: .bestStreak) ?? start.bestStreak
        startHelpersGiven = try box.decodeIfPresent(Bool.self, forKey: .startHelpersGiven) ?? start.startHelpersGiven
    }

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
    /// GAME-DESIGN 7: Midnight Menu pays 5 coins per bowl during the run.
    static let midnightBowlCoins = 5
    /// GAME-DESIGN 7: every 7 Daily Bowls in a row pay 200 coins and one Chopsticks.
    static let streakCoins = 200
    static let streakEvery = 7
    /// GAME-DESIGN 7: the start helpers.
    static let startHelpers: [String: Int] = ["hint": 3, "sticks": 1, "peek": 2]
    /// GAME-DESIGN 7: in the tutorial, levels 1 and 2 pay nothing and the win panel after level 3 pays 25.
    static let tutorialCoins = 25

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
