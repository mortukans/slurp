import UIKit

/// One rim style, tokens.json "bowls" (STYLES in bowl.js).
/// rimLight / rimDark = rim light and dark, band = painted band colour, edge = outline,
/// pattern = band pattern, glaze = inside of the empty bowl, painting = the four inks of the picture.
struct BowlStyle: Decodable, Equatable {
    enum Pattern: String, Decodable { case dots, waves, leaves, scallop, dash, gems, rivets }

    struct Inks: Decodable, Equatable {
        // Keys as in tokens.json: I ink, A accent, S soft wash, C glaze (cut-out).
        let I: String
        let A: String
        let S: String
        let C: String
    }

    let id: String
    let name: String
    let rimLight: String
    let rimDark: String
    let edge: String
    let band: String
    let pattern: Pattern
    let glaze: String
    let painting: Inks
    /// Coins. 0 = free, -1 = Slurp Pass only.
    let price: Int

    /// The twelve styles, same order and values as tokens.json "bowls". Index = world - 1 for the first six.
    static let all: [BowlStyle] = [
        BowlStyle(id: "lantern", name: "Lantern Red", rimLight: "#ff6a4a", rimDark: "#c81e1a", edge: "#5b0a12", band: "#ffd76a", pattern: .dots, glaze: "#fff3dc",
                  painting: Inks(I: "#8f1d1d", A: "#f08a1a", S: "#f3c9a4", C: "#fff3dc"), price: 0),
        BowlStyle(id: "nonna", name: "Nonna Blue", rimLight: "#fffaf0", rimDark: "#d9c9ae", edge: "#5a4632", band: "#2d63c8", pattern: .waves, glaze: "#fffaf0",
                  painting: Inks(I: "#1f4aa8", A: "#e2532f", S: "#a9c4ef", C: "#fffaf0"), price: 0),
        BowlStyle(id: "celadon", name: "Garden Celadon", rimLight: "#b9ecc6", rimDark: "#5fae86", edge: "#1d4f3c", band: "#f6ffe9", pattern: .leaves, glaze: "#e9fbe6",
                  painting: Inks(I: "#1f6a4c", A: "#e8763a", S: "#9fd6b0", C: "#e9fbe6"), price: 0),
        BowlStyle(id: "lagoon", name: "Lagoon", rimLight: "#5fe0e6", rimDark: "#1590a8", edge: "#07404f", band: "#fff6dc", pattern: .scallop, glaze: "#fff8e6",
                  painting: Inks(I: "#0f6f86", A: "#ff7050", S: "#9fdfe6", C: "#fff8e6"), price: 0),
        BowlStyle(id: "orbit", name: "Orbit", rimLight: "#9b7bff", rimDark: "#4a2bb0", edge: "#1c0d52", band: "#6ff0ff", pattern: .dash, glaze: "#efe8ff",
                  painting: Inks(I: "#41259c", A: "#ff5aa8", S: "#c4b2ff", C: "#efe8ff"), price: 0),
        BowlStyle(id: "royal", name: "Royal Gold", rimLight: "#ffe28a", rimDark: "#d08a12", edge: "#5b3200", band: "#9c1440", pattern: .gems, glaze: "#fff6de",
                  painting: Inks(I: "#8c1440", A: "#d99a14", S: "#efc9a0", C: "#fff6de"), price: 0),
        BowlStyle(id: "ink", name: "Ink Kitchen", rimLight: "#5a5478", rimDark: "#262040", edge: "#0e0a1e", band: "#ffb43a", pattern: .dash, glaze: "#f4efe6",
                  painting: Inks(I: "#2a2446", A: "#e8542f", S: "#bdb6cf", C: "#f4efe6"), price: 400),
        BowlStyle(id: "peach", name: "Peach Bun", rimLight: "#ffc9b0", rimDark: "#f08a70", edge: "#7a2a22", band: "#fff6e6", pattern: .dots, glaze: "#fff4ea",
                  painting: Inks(I: "#b8433a", A: "#f2a01e", S: "#ffcdb8", C: "#fff4ea"), price: 600),
        BowlStyle(id: "matcha", name: "Matcha", rimLight: "#cfe07a", rimDark: "#7f9c26", edge: "#38480a", band: "#fffbe0", pattern: .waves, glaze: "#fbfbe0",
                  painting: Inks(I: "#53701a", A: "#e06a3a", S: "#ccd99a", C: "#fbfbe0"), price: 900),
        BowlStyle(id: "copper", name: "Copper Pot", rimLight: "#ffb88a", rimDark: "#b0572a", edge: "#4c1d08", band: "#ffe6c9", pattern: .rivets, glaze: "#ffeedd",
                  painting: Inks(I: "#8a3c16", A: "#2f9d94", S: "#eebf9d", C: "#ffeedd"), price: 1200),
        BowlStyle(id: "snow", name: "Snow Dish", rimLight: "#ffffff", rimDark: "#b8d4f2", edge: "#33527c", band: "#6fb6ff", pattern: .scallop, glaze: "#f6fbff",
                  painting: Inks(I: "#2b5f9e", A: "#ff6a7c", S: "#b9d9f7", C: "#f6fbff"), price: 1600),
        BowlStyle(id: "midnight", name: "Pass: Midnight Gold", rimLight: "#3a2f78", rimDark: "#140e3a", edge: "#07041c", band: "#ffcf4a", pattern: .gems, glaze: "#fff3d6",
                  painting: Inks(I: "#2a1f6a", A: "#e0a020", S: "#c9bfee", C: "#fff3d6"), price: -1),
    ]

    /// Style by id ("lantern" ... "midnight"); nil when unknown.
    static func named(_ id: String) -> BowlStyle? { return all.first { $0.id == id } }

    /// The automatic rim of a world (1...6): world 1 lantern, 2 nonna, 3 celadon, 4 lagoon, 5 orbit, 6 royal.
    static func auto(world: Int) -> BowlStyle { return all[max(0, min(5, world - 1))] }
}

/// Broth colours of one world, tokens.json "broth" (BROTH in bowl.js): light, mid, deep, oil.
struct BowlBroth: Decodable, Equatable {
    let world: Int
    let light: String
    let mid: String
    let deep: String
    let oil: String

    static let all: [BowlBroth] = [
        BowlBroth(world: 1, light: "#f0a23c", mid: "#d47a1e", deep: "#9a4a10", oil: "#ffe08a"),
        BowlBroth(world: 2, light: "#ea6a3e", mid: "#cc4426", deep: "#8a2416", oil: "#ffc48a"),
        BowlBroth(world: 3, light: "#d9c25a", mid: "#b79a34", deep: "#75621a", oil: "#fff3a8"),
        BowlBroth(world: 4, light: "#5cc6c2", mid: "#2f9ca4", deep: "#176272", oil: "#d6fff0"),
        BowlBroth(world: 5, light: "#8a63dc", mid: "#5f3cb8", deep: "#351c7c", oil: "#e6c4ff"),
        BowlBroth(world: 6, light: "#e07a80", mid: "#bd4a62", deep: "#7c2442", oil: "#ffd6bc"),
    ]

    /// Broth of a world (1...6); world 1 when out of range, as `BROTH[world - 1] || BROTH[0]` in bowl.js.
    static func of(world: Int) -> BowlBroth { return all.first { $0.world == world } ?? all[0] }
}

/// The parts of tokens.json the bowl reads, for when the integrator prefers the file over the built-in tables.
struct BowlTokens: Decodable {
    struct Timing: Decodable {
        /// Milliseconds the broth takes to run out (850).
        let drain: Double
    }

    let bowls: [BowlStyle]
    let broth: [BowlBroth]
    let timing: Timing?

    /// tokens.json "timing.drain" in seconds, 0.85 when the file cannot be read.
    static let drainSeconds: TimeInterval = (BowlTokens.load()?.timing?.drain).map { $0 / 1000 } ?? 0.85

    static func load(bundle: Bundle = .main) -> BowlTokens? {
        guard let url = bundle.url(forResource: "tokens", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(BowlTokens.self, from: data)
    }
}

/// Hex colour helpers for the bowl, same maths as Noodle.mix() / Noodle.rgba() in noodle.js (plain sRGB numbers).
enum BowlColor {
    static func parts(_ hex: String) -> (CGFloat, CGFloat, CGFloat) {
        let text = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        let value = UInt32(text, radix: 16) ?? 0
        return (CGFloat((value >> 16) & 255), CGFloat((value >> 8) & 255), CGFloat(value & 255))
    }

    static func mix(_ a: String, _ b: String, _ t: CGFloat) -> String {
        let p = parts(a), q = parts(b)
        func m(_ x: CGFloat, _ y: CGFloat) -> Int { return Int((x + (y - x) * t).rounded()) }
        return String(format: "#%02X%02X%02X", m(p.0, q.0), m(p.1, q.1), m(p.2, q.2))
    }

    static func cg(_ hex: String, _ alpha: CGFloat = 1) -> CGColor {
        let p = parts(hex)
        return CGColor(srgbRed: p.0 / 255, green: p.1 / 255, blue: p.2 / 255, alpha: alpha)
    }

    static func cg(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ alpha: CGFloat) -> CGColor {
        return CGColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: alpha)
    }
}
