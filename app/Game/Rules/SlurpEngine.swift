import Foundation

/// What stands in the way of a noodle.
struct SlurpBlocker: Equatable {
    enum Kind: String, Equatable { case noodle, topping, cloche }
    let kind: Kind
    let id: Int
    let cell: Int
    /// Free cells before it.
    let steps: Int
}

/// Things that happened in one move, in order. The scene plays them back; the rules never wait for it.
enum SlurpEvent: Equatable {
    case covered(noodle: Int, cloche: Int)
    case frozen(noodle: Int, left: Int)
    /// `tapped` was tapped, `who` is the one that bumps (a tied partner can be the stuck one).
    case bonk(tapped: Int, who: Int, end: Int, blocker: SlurpBlocker)
    case slurp(noodle: Int, end: Int, with: Int?)
    case pluck(noodle: Int)
    case pop(topping: Int)
    case lift(cloche: Int)
    case thaw(noodle: Int)
    case burn(noodle: Int)
    case won
    case lost
}

/// Everything that changes during play. Codable, so a killed app can come back to the same board.
struct SlurpState: Codable, Equatable {
    enum Status: String, Codable { case play, won, lost }

    var alive: [Int]
    var left: Int
    var out: Int
    var top: [Int]
    var lid: [Int]
    var cool: [Int]
    var loose: [Int]
    var hearts: Int
    var mistakes: Int
    var status: Status
}

struct SlurpMove: Codable, Equatable {
    let i: Int
    let end: Int
}

/// A line by line port of proto/src/engine.js. Pure: no drawing, no timers, no randomness.
/// Create it once per board; the lookup tables never change during play.
struct SlurpEngine {
    static let maxHearts = 3

    let level: SlurpLevel
    let w: Int
    let h: Int
    let n: Int
    /// 1 inside the bowl, 0 outside.
    let mask: [Int]
    /// rays[noodle][end] = cells straight ahead, nearest first, to the edge of the grid.
    let rays: [[[Int]]]
    /// 0 nothing, i + 1 noodle, -(t + 1) topping.
    let owner: [Int]
    /// 0 nothing, k + 1 covered by cloche k.
    let lidOf: [Int]
    /// The tied noodle, or -1.
    let partner: [Int]
    /// The cloche this noodle lies under, or -1.
    let under: [Int]
    let topGuards: [[Int]]
    let lidGuards: [[Int]]

    init(level: SlurpLevel) {
        let w = level.w
        let h = level.h
        let count = level.noodles.count
        let size = w * h

        var mask = [Int](repeating: 0, count: size)
        for y in 0..<h {
            let row = Array(level.mask[y].utf8)
            for x in 0..<w where row[x] == 49 {
                mask[y * w + x] = 1
            }
        }

        var rays: [[[Int]]] = []
        for noodle in level.noodles {
            var list: [[Int]] = [SlurpEngine.ray(w: w, h: h, from: noodle.path[0], dir: noodle.dir)]
            if let second = noodle.dir2 {
                list.append(SlurpEngine.ray(w: w, h: h, from: noodle.path[noodle.path.count - 1], dir: second))
            }
            rays.append(list)
        }

        var owner = [Int](repeating: 0, count: size)
        for i in 0..<count {
            for cell in level.noodles[i].path { owner[cell] = i + 1 }
        }
        for t in 0..<level.toppings.count {
            for cell in level.toppings[t].cells { owner[cell] = -(t + 1) }
        }

        var lidOf = [Int](repeating: 0, count: size)
        for k in 0..<level.cloches.count {
            for cell in level.cloches[k].cells { lidOf[cell] = k + 1 }
        }

        var partner = [Int](repeating: -1, count: count)
        for i in 0..<count {
            guard let tie = level.noodles[i].tie else { continue }
            for j in 0..<count where j != i && level.noodles[j].tie == tie {
                partner[i] = j
            }
        }

        var under = [Int](repeating: -1, count: count)
        for i in 0..<count {
            let lid = lidOf[level.noodles[i].path[0]]
            if lid != 0 { under[i] = lid - 1 }
        }

        let topGuards = level.toppings.map { SlurpEngine.touching(w: w, h: h, cells: $0.cells, owner: owner) }
        var lidGuards: [[Int]] = []
        for k in 0..<level.cloches.count {
            let all = SlurpEngine.touching(w: w, h: h, cells: level.cloches[k].cells, owner: owner)
            lidGuards.append(all.filter { under[$0] != k })
        }

        self.level = level
        self.w = w
        self.h = h
        self.n = count
        self.mask = mask
        self.rays = rays
        self.owner = owner
        self.lidOf = lidOf
        self.partner = partner
        self.under = under
        self.topGuards = topGuards
        self.lidGuards = lidGuards
    }

    static func ray(w: Int, h: Int, from cell: Int, dir: SlurpDirection) -> [Int] {
        var cells: [Int] = []
        var x = cell % w + dir.dx
        var y = cell / w + dir.dy
        while x >= 0 && y >= 0 && x < w && y < h {
            cells.append(y * w + x)
            x += dir.dx
            y += dir.dy
        }
        return cells
    }

    /// Noodles that share an edge with any of these cells, in the order they are found.
    static func touching(w: Int, h: Int, cells: [Int], owner: [Int]) -> [Int] {
        var seen: [Int] = []
        for cell in cells {
            for dir in SlurpDirection.allCases {
                let x = cell % w + dir.dx
                let y = cell / w + dir.dy
                if x < 0 || y < 0 || x >= w || y >= h { continue }
                let o = owner[y * w + x]
                if o > 0 && !seen.contains(o - 1) { seen.append(o - 1) }
            }
        }
        return seen
    }

    // MARK: State

    func start(hearts: Int = SlurpEngine.maxHearts) -> SlurpState {
        return SlurpState(
            alive: [Int](repeating: 1, count: n),
            left: n,
            out: 0,
            top: [Int](repeating: 1, count: topGuards.count),
            lid: [Int](repeating: 1, count: lidGuards.count),
            cool: [Int](repeating: 0, count: n),
            loose: [Int](repeating: 0, count: n),
            hearts: hearts,
            mistakes: 0,
            status: .play
        )
    }

    // MARK: Questions

    /// First thing in the way of noodle `i` leaving by `end`, or nil when the way is clear.
    func blocker(_ s: SlurpState, _ i: Int, end: Int) -> SlurpBlocker? {
        let ray = rays[i][end]
        for k in 0..<ray.count {
            let cell = ray[k]
            let lid = lidOf[cell]
            let o = owner[cell]
            if lid != 0 && s.lid[lid - 1] == 1 && under[i] != lid - 1 {
                return SlurpBlocker(kind: .cloche, id: lid - 1, cell: cell, steps: k)
            }
            if o > 0 && s.alive[o - 1] == 1 {
                return SlurpBlocker(kind: .noodle, id: o - 1, cell: cell, steps: k)
            }
            if o < 0 && s.top[-o - 1] == 1 {
                return SlurpBlocker(kind: .topping, id: -o - 1, cell: cell, steps: k)
            }
        }
        return nil
    }

    func isFrozen(_ s: SlurpState, _ i: Int) -> Bool {
        guard let ice = level.noodles[i].ice else { return false }
        return s.out < ice
    }

    func isCovered(_ s: SlurpState, _ i: Int) -> Bool {
        return under[i] >= 0 && s.lid[under[i]] == 1
    }

    /// The tied noodle that would leave with this one, or -1.
    func activePartner(_ s: SlurpState, _ i: Int) -> Int {
        let j = partner[i]
        return j >= 0 && s.alive[j] == 1 && s.loose[i] == 0 ? j : -1
    }

    /// Which end would this noodle leave by? -1 when it cannot leave now. `prefer` is the tapped end.
    func exitEnd(_ s: SlurpState, _ i: Int, prefer: Int = 0) -> Int {
        if s.alive[i] == 0 || isFrozen(s, i) || isCovered(s, i) { return -1 }
        let ends = rays[i].count
        let first = prefer != 0 && ends > 1 ? 1 : 0
        var end = -1
        if blocker(s, i, end: first) == nil {
            end = first
        } else if ends > 1 && blocker(s, i, end: 1 - first) == nil {
            end = 1 - first
        }
        if end < 0 { return -1 }
        let j = activePartner(s, i)
        if j >= 0 && blocker(s, j, end: 0) != nil { return -1 }
        return end
    }

    func freeNoodles(_ s: SlurpState) -> [Int] {
        return (0..<n).filter { exitEnd(s, $0) >= 0 }
    }

    static func stars(for s: SlurpState) -> Int {
        return s.mistakes == 0 ? 3 : (s.mistakes == 1 ? 2 : 1)
    }

    // MARK: Moves

    /// The only move of the game.
    func tap(_ s0: SlurpState, _ i: Int, end: Int = 0) -> (state: SlurpState, events: [SlurpEvent]) {
        if s0.status != .play || s0.alive[i] == 0 { return (s0, []) }
        if isCovered(s0, i) { return (s0, [.covered(noodle: i, cloche: under[i])]) }
        if isFrozen(s0, i) {
            let ice = level.noodles[i].ice ?? 0
            return (s0, [.frozen(noodle: i, left: ice - s0.out)])
        }
        var s = s0
        var events: [SlurpEvent] = []
        let exit = exitEnd(s, i, prefer: end)

        if exit < 0 {
            var who = i
            var usedEnd = rays[i].count > 1 ? end : 0
            var found = blocker(s, i, end: usedEnd)
            if found == nil {
                // The tied partner is the one that is stuck.
                who = partner[i]
                usedEnd = 0
                found = blocker(s, who, end: 0)
            }
            if let blocker = found {
                events.append(.bonk(tapped: i, who: who, end: usedEnd, blocker: blocker))
            }
            s.mistakes += 1
            if !level.safe { s.hearts -= 1 }
            if s.hearts <= 0 {
                s.status = .lost
                events.append(.lost)
            }
            return (s, events)
        }

        let j = activePartner(s, i)
        leave(&s, i)
        events.append(.slurp(noodle: i, end: exit, with: nil))
        if j >= 0 {
            leave(&s, j)
            events.append(.slurp(noodle: j, end: 0, with: i))
        }
        settle(&s, &events)
        return (s, events)
    }

    /// Chopsticks: lift any visible noodle out, blocked or frozen. A tied partner stays and is untied.
    func pluck(_ s0: SlurpState, _ i: Int) -> (state: SlurpState, events: [SlurpEvent]) {
        if s0.status != .play || s0.alive[i] == 0 || isCovered(s0, i) { return (s0, []) }
        var s = s0
        var events: [SlurpEvent] = [.pluck(noodle: i)]
        let j = activePartner(s, i)
        if j >= 0 { s.loose[j] = 1 }
        leave(&s, i)
        settle(&s, &events)
        return (s, events)
    }

    static func revive(_ s0: SlurpState, hearts: Int = 2) -> SlurpState {
        var s = s0
        s.hearts = hearts
        s.status = .play
        return s
    }

    private func leave(_ s: inout SlurpState, _ i: Int) {
        s.alive[i] = 0
        s.left -= 1
        s.out += 1
    }

    /// After noodles leave: toppings pop, cloches lift, ice thaws, pepper noodles burn, then win or lose.
    private func settle(_ s: inout SlurpState, _ events: inout [SlurpEvent]) {
        // At this point the events are exactly the noodles that left, so this is `out` before the move.
        let before = s.out - events.count
        for t in 0..<s.top.count where s.top[t] == 1 && !anyAlive(s, topGuards[t]) {
            s.top[t] = 0
            events.append(.pop(topping: t))
        }
        for k in 0..<s.lid.count where s.lid[k] == 1 && !anyAlive(s, lidGuards[k]) {
            s.lid[k] = 0
            events.append(.lift(cloche: k))
        }
        for i in 0..<n where s.alive[i] == 1 {
            if let ice = level.noodles[i].ice, s.out >= ice, before < ice {
                events.append(.thaw(noodle: i))
            }
        }
        for i in 0..<n where s.alive[i] == 1 && s.cool[i] == 0 {
            if let hot = level.noodles[i].hot, s.out >= hot {
                s.cool[i] = 1
                s.mistakes += 1
                if !level.safe { s.hearts -= 1 }
                events.append(.burn(noodle: i))
            }
        }
        if s.left == 0 {
            s.status = .won
            events.append(.won)
        } else if s.hearts <= 0 {
            s.hearts = 0
            s.status = .lost
            events.append(.lost)
        }
    }

    private func anyAlive(_ s: SlurpState, _ list: [Int]) -> Bool {
        return list.contains { s.alive[$0] == 1 }
    }

    // MARK: Hints and solver

    /// Everything that has to go before noodle `i` can leave, itself included.
    func needs(_ s: SlurpState, _ i: Int) -> Set<Int> {
        var seen = Set<Int>()
        collectNeeds(s, i, &seen)
        return seen
    }

    private func collectNeeds(_ s: SlurpState, _ i: Int, _ seen: inout Set<Int>) {
        if seen.contains(i) { return }
        seen.insert(i)
        if isCovered(s, i) {
            for g in lidGuards[under[i]] where s.alive[g] == 1 { collectNeeds(s, g, &seen) }
        }
        let j = activePartner(s, i)
        if j >= 0 { collectNeeds(s, j, &seen) }

        var best: [Int]?
        for ray in rays[i] {
            var list: [Int] = []
            for cell in ray {
                let lid = lidOf[cell]
                let o = owner[cell]
                if lid != 0 && s.lid[lid - 1] == 1 && under[i] != lid - 1 {
                    for g in lidGuards[lid - 1] where s.alive[g] == 1 { list.append(g) }
                }
                if o > 0 && s.alive[o - 1] == 1 { list.append(o - 1) }
                if o < 0 && s.top[-o - 1] == 1 {
                    for g in topGuards[-o - 1] where s.alive[g] == 1 { list.append(g) }
                }
            }
            if let current = best {
                if list.count < current.count { best = list }
            } else {
                best = list
            }
        }
        for g in best ?? [] { collectNeeds(s, g, &seen) }
    }

    /// Best next move, or nil. Pepper noodles with the shortest fuse come first.
    func hint(_ s: SlurpState) -> SlurpMove? {
        let free = freeNoodles(s)
        if free.isEmpty { return nil }

        var hot = -1
        for i in 0..<n where s.alive[i] == 1 && s.cool[i] == 0 {
            guard let fuse = level.noodles[i].hot else { continue }
            if hot < 0 || fuse < (level.noodles[hot].hot ?? Int.max) { hot = i }
        }

        var pick = -1
        if hot >= 0 {
            let need = needs(s, hot)
            for i in free where need.contains(i) {
                pick = i
                break
            }
        }
        if pick < 0 {
            // Otherwise the one that opens the most: count the rays that cross it.
            var best = -1
            for i in free {
                var value = 0
                for j in 0..<n where s.alive[j] == 1 && j != i {
                    for ray in rays[j] where ray.contains(where: { owner[$0] == i + 1 }) { value += 1 }
                }
                if value > best {
                    best = value
                    pick = i
                }
            }
        }
        return SlurpMove(i: pick, end: exitEnd(s, pick))
    }

    /// Full solution with no new mistakes, or nil.
    func solve(from s0: SlurpState? = nil) -> [SlurpMove]? {
        var s = s0 ?? start()
        let mistakes = s.mistakes
        var moves: [SlurpMove] = []
        while s.status == .play {
            guard let move = hint(s) else { return nil }
            s = tap(s, move.i, end: move.end).state
            moves.append(move)
            if s.mistakes > mistakes { return nil }
        }
        return s.status == .won ? moves : nil
    }
}
