import Foundation

/// Slurp's own part of the save, stored as the blob `ProgressSave.key` inside the shared SaveData.
/// Coins, helpers (boosters), stars, highest level, Daily Bowl days and streak, gift index, pass hints and
/// tutorialDone stay in SaveData itself, so Economy, AdDirector and coin purchases see the same numbers.
///
/// Versioned: `version` is written with every save; `migrate()` steps old blobs up. Missing keys get their
/// default, so adding a field never needs a migration.
struct ProgressSave: Codable, Equatable {
    static let key = "progress"
    /// The blob key of the older `SlurpProgress` (app/Game/App). Read once if there is no "progress" blob yet.
    static let legacyKey = "slurp"
    static let currentVersion = 1

    var version = ProgressSave.currentVersion
    /// The 3 Hints, 1 Chopsticks, 2 Peeks of the start were given (coins use SaveData.startCoinsGiven).
    var startHelpersGiven = false

    // Daily Bowl
    var bestStreak = 0
    /// Last day key a gift was taken for is SaveData.lastGiftKey. This is the latest day key the game has seen;
    /// a clock set backwards never pays a day twice.
    var latestDayKey = ""
    /// Days that lay far ahead of the phone's date (ProgressBook.repairFutureDays). Kept until their date comes.
    var setAside: ProgressSetAside?

    // Midnight Menu
    var midnightBest = 0
    var midnightRun: ProgressMidnightRun?

    // Collection
    /// Rim id, or "auto" for the rim of the place.
    var rim = "auto"
    var ownedRims: [String] = ["auto", "lantern"]
    /// Hat sprite name, or "none".
    var hat = "hat_toque"
    var ownedHats: [String] = ["none", "hat_toque"]
    /// How many kitchen things stand in the room, in the order of ProgressNumbers.kitchen.
    var kitchenPlaced = 0
    /// Rule cards already shown: topping, egg, two, tie, ice, hot, cloche.
    var seenRules: [String] = []
    /// A rim or hat won for one level by a rewarded ad ("rim:ink", "hat:hat_crown"), worn on the next journey level.
    var pendingTrialSkin: String?

    // Settings that SlurpProgress held
    var showsGuideLine = true
    var shakesScreen = true

    // Entitlements, set by the money agent's Store code. Cached so the map is right before StoreKit answers.
    var hasPass = false
    var hasRemoveAds = false

    /// The board the player left in the middle (killed app comes back to it).
    var openBoard: ProgressOpenBoard?

    init() {}

    enum CodingKeys: String, CodingKey {
        case version, startHelpersGiven, bestStreak, latestDayKey, setAside, midnightBest, midnightRun
        case rim, ownedRims, hat, ownedHats, kitchenPlaced, seenRules, pendingTrialSkin, showsGuideLine, shakesScreen
        case hasPass, hasRemoveAds, openBoard
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        let start = ProgressSave()
        // A blob without a version is the older SlurpProgress: version 0.
        version = try box.decodeIfPresent(Int.self, forKey: .version) ?? 0
        startHelpersGiven = try box.decodeIfPresent(Bool.self, forKey: .startHelpersGiven) ?? start.startHelpersGiven
        bestStreak = try box.decodeIfPresent(Int.self, forKey: .bestStreak) ?? start.bestStreak
        latestDayKey = try box.decodeIfPresent(String.self, forKey: .latestDayKey) ?? start.latestDayKey
        setAside = try? box.decodeIfPresent(ProgressSetAside.self, forKey: .setAside)
        midnightBest = try box.decodeIfPresent(Int.self, forKey: .midnightBest) ?? start.midnightBest
        midnightRun = try? box.decodeIfPresent(ProgressMidnightRun.self, forKey: .midnightRun)
        rim = try box.decodeIfPresent(String.self, forKey: .rim) ?? start.rim
        ownedRims = try box.decodeIfPresent([String].self, forKey: .ownedRims) ?? start.ownedRims
        hat = try box.decodeIfPresent(String.self, forKey: .hat) ?? start.hat
        ownedHats = try box.decodeIfPresent([String].self, forKey: .ownedHats) ?? start.ownedHats
        kitchenPlaced = try box.decodeIfPresent(Int.self, forKey: .kitchenPlaced) ?? start.kitchenPlaced
        seenRules = try box.decodeIfPresent([String].self, forKey: .seenRules) ?? start.seenRules
        pendingTrialSkin = try box.decodeIfPresent(String.self, forKey: .pendingTrialSkin)
        showsGuideLine = try box.decodeIfPresent(Bool.self, forKey: .showsGuideLine) ?? start.showsGuideLine
        shakesScreen = try box.decodeIfPresent(Bool.self, forKey: .shakesScreen) ?? start.shakesScreen
        hasPass = try box.decodeIfPresent(Bool.self, forKey: .hasPass) ?? start.hasPass
        hasRemoveAds = try box.decodeIfPresent(Bool.self, forKey: .hasRemoveAds) ?? start.hasRemoveAds
        // An open board from an older format is dropped rather than failing the whole save.
        openBoard = try? box.decodeIfPresent(ProgressOpenBoard.self, forKey: .openBoard)
    }

    /// The migration hook. Add `if version == 1 { ...; version = 2 }` steps here when the format changes.
    mutating func migrate() {
        if version < 1 {
            // Version 0 = SlurpProgress blob: same field names; its openBoard had another shape and is dropped.
            version = 1
        }
        if version < ProgressSave.currentVersion {
            version = ProgressSave.currentVersion
        }
        if !ownedRims.contains("auto") { ownedRims.insert("auto", at: 0) }
        if !ownedHats.contains("none") { ownedHats.insert("none", at: 0) }
        kitchenPlaced = max(0, kitchenPlaced)
    }

    // MARK: Reading from and writing to SaveData

    static func load(from data: SaveData) -> ProgressSave {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        var result: ProgressSave
        if let blob = data.blobs[key], let decoded = try? decoder.decode(ProgressSave.self, from: blob) {
            result = decoded
        } else if let blob = data.blobs[legacyKey], let decoded = try? decoder.decode(ProgressSave.self, from: blob) {
            result = decoded
            result.openBoard = nil
        } else {
            result = ProgressSave()
        }
        result.migrate()
        return result
    }

    func encoded() -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(self)
    }
}

/// Day keys taken out of the save because they were far ahead of the phone's date. Either that date was set ahead once,
/// or the phone's date is wrong now (flat battery) and these are the real ones: then they come back with the right date.
struct ProgressSetAside: Codable, Equatable {
    var doneKeys: [String] = []
    /// The streak by its last solved day.
    var streaks: [String: Int] = [:]
    var giftKeys: [String] = []
    var passKeys: [String] = []
    /// Free pass hints used, by day.
    var hintsUsed: [String: Int] = [:]
}

/// Which board a saved game belongs to.
enum ProgressMode: String, Codable {
    case journey, daily, midnight
}

/// A board left in the middle. `state` is the engine state after the last tap.
struct ProgressOpenBoard: Codable, Equatable {
    var mode: ProgressMode
    /// Journey level number; 0 for Daily Bowl and Midnight Menu.
    var level: Int
    /// Daily Bowl: the day key ("2026-12-22") of the board, so the same board is made again.
    var dayKey: String?
    var state: SlurpState?
    /// A revive was used on this board (once per level).
    var usedRevive: Bool
    /// The rim or hat worn for one level after a rewarded ad ("rim:ink", "hat:hat_crown").
    var trialSkin: String?
}

/// One Midnight Menu run. Saved, so a killed app continues the same run.
struct ProgressMidnightRun: Codable, Equatable {
    /// Fixed for the run; board k is BoardFactory.midnight(emptied: k, seed: seed).
    var seed: UInt32
    var bowlsEmptied = 0
    /// Score = noodles slurped in the run.
    var slurps = 0
    /// Hearts carried from bowl to bowl.
    var hearts: Int
    var continuesUsed = 0
    /// Coins paid during the run (5 per bowl), for the end screen.
    var coinsDuringRun = 0
}
