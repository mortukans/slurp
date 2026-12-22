import Foundation

/// Directions as used in levels.json. The raw values are part of the file format.
enum SlurpDirection: Int, Codable, CaseIterable {
    case up = 0, right = 1, down = 2, left = 3

    var dx: Int {
        switch self {
        case .right: return 1
        case .left: return -1
        case .up, .down: return 0
        }
    }

    /// Row 0 is the top row, so "up" is minus one.
    var dy: Int {
        switch self {
        case .down: return 1
        case .up: return -1
        case .left, .right: return 0
        }
    }

    var name: String {
        switch self {
        case .up: return "up"
        case .right: return "right"
        case .down: return "down"
        case .left: return "left"
        }
    }
}

struct SlurpNoodle: Codable, Equatable {
    /// Cells from head to tail. Cell number = y * w + x.
    let path: [Int]
    let dir: SlurpDirection
    /// A second head at the tail end.
    let dir2: SlurpDirection?
    /// Index into the eight doughs in tokens.json.
    let color: Int
    /// Two noodles with the same number leave together.
    let tie: Int?
    /// Frozen until this many noodles have left the bowl.
    let ice: Int?
    /// Pepper noodle: burns when this many noodles have left and it is still in the bowl.
    let hot: Int?

    var isTwoHeaded: Bool { return dir2 != nil }
}

struct SlurpTopping: Codable, Equatable {
    /// Sprite name: egg, fishcake, mushroom, tomato, meatball, lime, prawn, starcookie.
    let kind: String
    let cells: [Int]
}

struct SlurpCloche: Codable, Equatable {
    let cells: [Int]
}

/// One board. Decodes levels.json, and the boards that gen.js makes for the Daily Bowl and the Midnight Menu.
struct SlurpLevel: Codable, Equatable {
    let id: Int
    let world: Int
    let shape: String
    let w: Int
    let h: Int
    /// h rows of w characters. "1" is inside the bowl.
    let mask: [String]
    let hard: Bool
    /// Levels 1 to 5: a bump costs no heart.
    let safe: Bool
    let picture: Int
    let twists: [String]
    /// Show this rule card before the level.
    let intro: String?
    let effort: Double
    let noodles: [SlurpNoodle]
    let toppings: [SlurpTopping]
    let cloches: [SlurpCloche]

    enum CodingKeys: String, CodingKey {
        case id, world, shape, w, h, mask, hard, safe, picture, twists, intro, effort, noodles, toppings, cloches
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decodeIfPresent(Int.self, forKey: .id) ?? 0
        world = try box.decodeIfPresent(Int.self, forKey: .world) ?? 1
        shape = try box.decodeIfPresent(String.self, forKey: .shape) ?? "round"
        w = try box.decode(Int.self, forKey: .w)
        h = try box.decode(Int.self, forKey: .h)
        mask = try box.decode([String].self, forKey: .mask)
        hard = try box.decodeIfPresent(Bool.self, forKey: .hard) ?? false
        safe = try box.decodeIfPresent(Bool.self, forKey: .safe) ?? false
        picture = try box.decodeIfPresent(Int.self, forKey: .picture) ?? 0
        twists = try box.decodeIfPresent([String].self, forKey: .twists) ?? []
        intro = try box.decodeIfPresent(String.self, forKey: .intro)
        effort = try box.decodeIfPresent(Double.self, forKey: .effort) ?? 0
        noodles = try box.decode([SlurpNoodle].self, forKey: .noodles)
        toppings = try box.decodeIfPresent([SlurpTopping].self, forKey: .toppings) ?? []
        cloches = try box.decodeIfPresent([SlurpCloche].self, forKey: .cloches) ?? []
    }

    /// True when the cell is inside the bowl.
    func isInside(_ cell: Int) -> Bool {
        guard cell >= 0, cell < w * h else { return false }
        let row = Array(mask[cell / w].utf8)
        let column = cell % w
        return column < row.count && row[column] == 49   // "1"
    }
}

/// The "worlds" list at the top of levels.json.
struct SlurpWorld: Codable, Equatable {
    let id: Int
    let name: String
    let from: Int
    let to: Int
    let twist: String
    let introLevel: Int
}

struct SlurpLevelFile: Codable {
    let version: Int
    let worlds: [SlurpWorld]
    let levels: [SlurpLevel]
}
