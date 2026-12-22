import Foundation

// Pure data and logic of the sound + haptic events (Foundation only, so the unit tests compile it too).
// The table mirrors app/Resources/audio/sounds.json (09_AUDIO); FeelSoundTests checks that they agree.
//
// API for the rest of the game (see Sound.swift):
//     Sound.play(.button)                 // sound + its haptic
//     Sound.slurp(cells: 4, combo: 2)     // slurp_short/long with combo pitch, plus combo2 when combo >= 2
//     Sound.play(.win)                    // ducks the music 8 dB for the length of the sting

/// Every event of sounds.json except the music loop. The raw value is the file name of variant 1.
enum SoundEvent: String, CaseIterable {
    case button
    case coin
    case win
    case fail
    case star1
    case star2
    case star3
    case unlock
    case combo1
    case combo2
    case combo3
    case combo4
    case combo5
    case hint
    case popup
    case slurpShort = "slurp_short"
    case slurpLong = "slurp_long"
    case bonk
    case iceCrack = "ice_crack"
    case toppingPop = "topping_pop"
    case brothDrop = "broth_drop"
    case clocheLift = "cloche_lift"
    case burn

    /// The file name of the music loop (not an event).
    static let musicFile = "music_loop"

    /// combo1 to combo5; longer combos keep combo5 (sounds.json).
    static func combo(_ step: Int) -> SoundEvent {
        switch min(5, max(1, step)) {
        case 1: return .combo1
        case 2: return .combo2
        case 3: return .combo3
        case 4: return .combo4
        default: return .combo5
        }
    }

    /// Prototype rule (play.js): noodles of 6 or more cells use slurp_long.
    static func slurp(cells: Int) -> SoundEvent {
        cells > 5 ? .slurpLong : .slurpShort
    }

    var spec: SoundSpec { SoundSpec.table[self]! }
}

/// The mix group of sounds.json.
enum SoundGroup: String {
    case tick, sfx, sting, reward, music
}

/// The vibration of an event. Mapped to UIKit generators in Haptics.swift.
enum HapticKind: String, CaseIterable {
    case none, light, medium, heavy, soft, rigid, selection, success, warning, error
}

/// One event: its files, its mix level and what goes with it.
struct SoundSpec: Equatable {
    /// File names without extension. One file = no variants.
    let files: [String]
    /// Mix level from sounds.json.
    let volume: Float
    let group: SoundGroup
    let haptic: HapticKind
    /// Random speed/pitch change, +- this fraction (0.03 = +-3 %). 09_AUDIO/README: slurp and bonk (and the
    /// other board effects); never on combos, stars, coins: they are tuned.
    let pitchJitter: Float
    /// Length of variant 1 in seconds (for ducking and the same-kind voice limit).
    let seconds: Double

    /// Win, fail and the other stings duck the music by 8 dB for their length.
    var ducksMusic: Bool { group == .sting || files == [SoundEvent.unlock.rawValue] }

    private static func variants(_ name: String, _ count: Int) -> [String] {
        (1...count).map { "\(name)_\($0)" }
    }

    /// sounds.json, 22 December 2026. Haptics follow 06-EFFECTS-AND-MOTION ("slurp light, bump medium,
    /// ice soft, topping light, button selection, win success, fail error"); every other event uses the
    /// haptic of sounds.json.
    static let table: [SoundEvent: SoundSpec] = [
        .button: SoundSpec(files: variants("button", 3), volume: 0.55, group: .tick, haptic: .selection, pitchJitter: 0, seconds: 0.21),
        .coin: SoundSpec(files: variants("coin", 3), volume: 0.7, group: .sfx, haptic: .light, pitchJitter: 0, seconds: 0.45),
        .win: SoundSpec(files: ["win"], volume: 0.85, group: .sting, haptic: .success, pitchJitter: 0, seconds: 2.217),
        .fail: SoundSpec(files: ["fail"], volume: 0.85, group: .sting, haptic: .error, pitchJitter: 0, seconds: 1.605),
        .star1: SoundSpec(files: ["star1"], volume: 0.75, group: .reward, haptic: .light, pitchJitter: 0, seconds: 0.998),
        .star2: SoundSpec(files: ["star2"], volume: 0.75, group: .reward, haptic: .medium, pitchJitter: 0, seconds: 0.942),
        .star3: SoundSpec(files: ["star3"], volume: 0.75, group: .reward, haptic: .heavy, pitchJitter: 0, seconds: 1.477),
        .unlock: SoundSpec(files: ["unlock"], volume: 0.75, group: .reward, haptic: .success, pitchJitter: 0, seconds: 2.261),
        .combo1: SoundSpec(files: ["combo1"], volume: 0.7, group: .sfx, haptic: .light, pitchJitter: 0, seconds: 0.644),
        .combo2: SoundSpec(files: ["combo2"], volume: 0.7, group: .sfx, haptic: .light, pitchJitter: 0, seconds: 0.791),
        .combo3: SoundSpec(files: ["combo3"], volume: 0.7, group: .sfx, haptic: .medium, pitchJitter: 0, seconds: 0.81),
        .combo4: SoundSpec(files: ["combo4"], volume: 0.7, group: .sfx, haptic: .medium, pitchJitter: 0, seconds: 0.744),
        .combo5: SoundSpec(files: ["combo5"], volume: 0.7, group: .sfx, haptic: .rigid, pitchJitter: 0, seconds: 1.224),
        .hint: SoundSpec(files: ["hint"], volume: 0.7, group: .sfx, haptic: .soft, pitchJitter: 0, seconds: 1.477),
        .popup: SoundSpec(files: ["popup"], volume: 0.55, group: .tick, haptic: .soft, pitchJitter: 0, seconds: 0.6),
        .slurpShort: SoundSpec(files: variants("slurp_short", 4), volume: 0.7, group: .sfx, haptic: .light, pitchJitter: 0.03, seconds: 0.476),
        .slurpLong: SoundSpec(files: variants("slurp_long", 3), volume: 0.7, group: .sfx, haptic: .light, pitchJitter: 0.03, seconds: 1.135),
        .bonk: SoundSpec(files: variants("bonk", 3), volume: 0.7, group: .sfx, haptic: .medium, pitchJitter: 0.03, seconds: 0.237),
        .iceCrack: SoundSpec(files: variants("ice_crack", 2), volume: 0.7, group: .sfx, haptic: .soft, pitchJitter: 0.03, seconds: 0.614),
        .toppingPop: SoundSpec(files: variants("topping_pop", 3), volume: 0.7, group: .sfx, haptic: .light, pitchJitter: 0.03, seconds: 0.766),
        .brothDrop: SoundSpec(files: variants("broth_drop", 4), volume: 0.55, group: .tick, haptic: .none, pitchJitter: 0.03, seconds: 0.241),
        .clocheLift: SoundSpec(files: variants("cloche_lift", 2), volume: 0.7, group: .sfx, haptic: .soft, pitchJitter: 0.03, seconds: 1.476),
        .burn: SoundSpec(files: variants("burn", 2), volume: 0.7, group: .sfx, haptic: .rigid, pitchJitter: 0.03, seconds: 0.531)
    ]

    /// Music: mix level, fade-in and duck (sounds.json music_loop + README).
    static let musicVolume: Float = 0.4
    static let musicFadeIn: Double = 0.6
    static let duckDecibels: Float = 8
    /// The music gain while a sting plays: 10^(-8/20) = 0.398.
    static var duckGain: Float { powf(10, -duckDecibels / 20) }
    /// Frames of one loop of music_loop (sounds.json loop_frames), to trim the decoder's padding.
    static let musicLoopFrames: Int64 = 2_886_656

    /// 09_AUDIO/README: at most 8 effects at once, 3 of the same kind.
    static let maxVoices = 8
    static let maxSameKind = 3

    /// 06-EFFECTS: slurp pitch +6 % per combo step, steps 1 to 5 (play.js: 1 + 0.06 * (min(5, combo) - 1)).
    static func comboPitch(_ combo: Int) -> Float {
        1 + 0.06 * Float(min(5, max(1, combo)) - 1)
    }
}

/// Picks a variant at random, never the same one twice in a row ("random, no repeat").
struct VariantPicker {
    private var last: [String: Int] = [:]

    /// `random(n)` returns a number in 0..<n; tests pass a fixed sequence.
    mutating func pick(_ files: [String], key: String, random: (Int) -> Int = { Int.random(in: 0..<$0) }) -> String? {
        guard !files.isEmpty else { return nil }
        guard files.count > 1 else { return files[0] }
        var index = random(files.count) % files.count
        if index < 0 { index += files.count }
        if index == last[key] {
            index = (index + 1) % files.count
        }
        last[key] = index
        return files[index]
    }
}

/// 06-EFFECTS: never more than 8 haptics in a second.
struct HapticLimiter {
    let limit: Int
    let window: TimeInterval
    private var times: [TimeInterval] = []

    init(limit: Int = 8, window: TimeInterval = 1) {
        self.limit = limit
        self.window = window
    }

    /// True when a haptic may fire now; it is then counted.
    mutating func allow(at now: TimeInterval) -> Bool {
        times.removeAll { now - $0 >= window }
        guard times.count < limit else { return false }
        times.append(now)
        return true
    }
}

