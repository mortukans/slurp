import CoreGraphics

/// The part of a level the bowl needs. Cell units, y down, cell (0,0) top left.
struct BowlBoard: Equatable {
    let id: Int
    let w: Int
    let h: Int
    /// "round", "heart", "star", "crown", "gourd" ... (only "round" changes the outline, a few move the painting)
    let shape: String
    /// h rows of w characters, "1" = inside.
    let mask: [String]

    init(id: Int, w: Int, h: Int, shape: String, mask: [String]) {
        self.id = id
        self.w = w
        self.h = h
        self.shape = shape
        self.mask = mask
    }

    init(level: SlurpLevel) {
        self.init(id: level.id, w: level.w, h: level.h, shape: level.shape, mask: level.mask)
    }

    func inside(_ x: Int, _ y: Int) -> Bool {
        guard x >= 0, y >= 0, x < w, y < h, y < mask.count else { return false }
        let row = Array(mask[y].utf8)
        return x < row.count && row[x] == 49
    }

    /// RND in app.js: the 5 x 5 round board used for rim tiles, the shop and the win panel.
    static func plate(id: Int = 0) -> BowlBoard {
        return BowlBoard(id: id, w: 5, h: 5, shape: "round", mask: ["01110", "11111", "11111", "11111", "01110"])
    }
}

/// outline(), offset(), ok() and bounds() of bowl.js. All points in cell units, y down.
enum BowlOutline {
    /// Smooth closed outline round the board, points about `step` cells apart, made clockwise on screen (ok() in bowl.js).
    static func outline(_ board: BowlBoard) -> [CGPoint] {
        var pts = board.shape == "round" ? ellipse(board) : traced(board)
        if !isPositive(pts) { pts.reverse() }
        return pts
    }

    /// A true ellipse just big enough for every cell, the cell corners may stick out by 0.24.
    private static func ellipse(_ board: BowlBoard) -> [CGPoint] {
        let a = Double(board.w) / 2, b = Double(board.h) / 2, sh = 0.24
        var k = 0.0
        for y in 0..<board.h {
            for x in 0..<board.w where board.inside(x, y) {
                let dx = max(0, abs(Double(x) + 0.5 - a) + 0.5 - sh)
                let dy = max(0, abs(Double(y) + 0.5 - b) + 0.5 - sh)
                k = max(k, ((dx / a) * (dx / a) + (dy / b) * (dy / b)).squareRoot())
            }
        }
        let n = max(24, Int(((a + b) * 3.14 * k / 0.16).rounded()))
        return (0..<n).map { i in
            let t = Double(i) / Double(n) * Double.pi * 2
            return CGPoint(x: a + a * k * cos(t), y: b + b * k * sin(t))
        }
    }

    /// Blurred mask, marching squares at a threshold, longest loop, even spacing, four smoothing passes.
    private static func traced(_ board: BowlBoard) -> [CGPoint] {
        let R = 5, pad = 2
        let W = (board.w + 2 * pad) * R + 1, H = (board.h + 2 * pad) * R + 1
        var f = [Double](repeating: 0, count: W * H)
        for y in 0..<H {
            for x in 0..<W {
                let cx = Int((Double(x) / Double(R) - Double(pad)).rounded(.down))
                let cy = Int((Double(y) / Double(R) - Double(pad)).rounded(.down))
                f[y * W + x] = board.inside(cx, cy) ? 1 : 0
            }
        }
        let m = min(board.w, board.h)
        let r = m > 10 ? 4 : m > 7 ? 3 : 2
        let span = Double(2 * r + 1)
        var g = [Double](repeating: 0, count: W * H)
        for _ in 0..<3 {
            for (sx, sy) in [(1, 0), (0, 1)] {
                for y in 0..<H {
                    for x in 0..<W {
                        var s = 0.0
                        for j in -r...r {
                            let X = x + sx * j, Y = y + sy * j
                            if X >= 0, Y >= 0, X < W, Y < H { s += f[Y * W + X] }
                        }
                        g[y * W + x] = s / span
                    }
                }
                swap(&f, &g)
            }
        }
        let T = r > 3 ? 0.33 : 0.36
        func V(_ x: Int, _ y: Int) -> Double { return f[y * W + x] }

        // Edge points. Key: horizontal edge (x,y)-(x+1,y) or vertical edge (x,y)-(x,y+1).
        struct EdgePoint { let x: Double; let y: Double; let key: Int }
        func hE(_ x: Int, _ y: Int) -> EdgePoint {
            return EdgePoint(x: Double(x) + (T - V(x, y)) / (V(x + 1, y) - V(x, y)), y: Double(y), key: (y * W + x) * 2)
        }
        func vE(_ x: Int, _ y: Int) -> EdgePoint {
            return EdgePoint(x: Double(x), y: Double(y) + (T - V(x, y)) / (V(x, y + 1) - V(x, y)), key: (y * W + x) * 2 + 1)
        }
        // Segment from p to q, stored under p's edge; the walk goes on from q's edge. Insertion order kept like a JS Map.
        var seg: [Int: (EdgePoint, Int)] = [:]
        var order: [Int] = []
        func add(_ p: EdgePoint, _ q: EdgePoint) {
            if seg[p.key] == nil { order.append(p.key) }
            seg[p.key] = (p, q.key)
        }
        for y in 0..<(H - 1) {
            for x in 0..<(W - 1) {
                let a = V(x, y) > T ? 1 : 0, b = V(x + 1, y) > T ? 2 : 0
                let c = V(x + 1, y + 1) > T ? 4 : 0, d = V(x, y + 1) > T ? 8 : 0
                let n = a | b | c | d
                if n == 0 || n == 15 { continue }
                let t = { hE(x, y) }, rr = { vE(x + 1, y) }, bt = { hE(x, y + 1) }, l = { vE(x, y) }
                switch n {
                case 1: add(l(), t())
                case 2: add(t(), rr())
                case 3: add(l(), rr())
                case 4: add(rr(), bt())
                case 5: add(l(), t()); add(rr(), bt())
                case 6: add(t(), bt())
                case 7: add(l(), bt())
                case 8: add(bt(), l())
                case 9: add(bt(), t())
                case 10: add(t(), rr()); add(bt(), l())
                case 11: add(bt(), rr())
                case 12: add(rr(), l())
                case 13: add(rr(), t())
                case 14: add(t(), l())
                default: break
                }
            }
        }
        var best: [CGPoint] = []
        var cursor = 0
        while cursor < order.count {
            let k0 = order[cursor]
            cursor += 1
            guard seg[k0] != nil else { continue }
            var loop: [CGPoint] = []
            var k = k0
            while let s = seg[k] {
                seg[k] = nil
                loop.append(CGPoint(x: s.0.x / Double(R) - Double(pad), y: s.0.y / Double(R) - Double(pad)))
                k = s.1
            }
            if loop.count > best.count { best = loop }
        }
        guard best.count >= 3 else { return ellipse(board) }
        return smooth(best)
    }

    /// Even spacing (0.16 cell, at least 80 points) and four passes of [.25 .5 .25].
    private static func smooth(_ P: [CGPoint]) -> [CGPoint] {
        let c = P.count
        var len: CGFloat = 0
        for i in 0..<c { len += dist(P[i], P[(i + 1) % c]) }
        let n = max(80, Int((len / 0.16).rounded()))
        let st = len / CGFloat(n)
        var Q: [CGPoint] = []
        Q.reserveCapacity(n)
        var i = 0
        var a = P[0], b = P[1 % c]
        var d = dist(a, b)
        var pos: CGFloat = 0
        for _ in 0..<n {
            while pos > d {
                pos -= d
                i += 1
                a = P[i % c]
                b = P[(i + 1) % c]
                d = max(dist(a, b), 1e-6)
            }
            Q.append(CGPoint(x: a.x + (b.x - a.x) * pos / d, y: a.y + (b.y - a.y) * pos / d))
            pos += st
        }
        for _ in 0..<4 {
            let Z = (0..<n).map { j -> CGPoint in
                let u = Q[(j + n - 1) % n], v = Q[(j + 1) % n], q = Q[j]
                return CGPoint(x: q.x * 0.5 + (u.x + v.x) * 0.25, y: q.y * 0.5 + (u.y + v.y) * 0.25)
            }
            Q = Z
        }
        return Q
    }

    /// The outline moved by r cells along its normal; positive r = outwards.
    static func offset(_ Q: [CGPoint], _ r: CGFloat) -> [CGPoint] {
        let n = Q.count
        return (0..<n).map { i in
            let a = Q[(i + n - 2) % n], b = Q[(i + 2) % n]
            let dx = b.x - a.x, dy = b.y - a.y
            let d = max((dx * dx + dy * dy).squareRoot(), 1e-9)
            return CGPoint(x: Q[i].x + dy / d * r, y: Q[i].y - dx / d * r)
        }
    }

    static func path(_ P: [CGPoint]) -> CGPath {
        let p = CGMutablePath()
        p.addLines(between: P)
        p.closeSubpath()
        return p
    }

    /// Bounding box of the outline in cells (bounds() in bowl.js). play.js fits the board with it.
    static func bounds(_ board: BowlBoard) -> CGRect {
        return bounds(of: outline(board))
    }

    static func bounds(of pts: [CGPoint]) -> CGRect {
        var x0 = CGFloat.greatestFiniteMagnitude, y0 = x0, x1 = -x0, y1 = -x0
        for q in pts {
            x0 = min(x0, q.x); y0 = min(y0, q.y); x1 = max(x1, q.x); y1 = max(y1, q.y)
        }
        return CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    private static func isPositive(_ Q: [CGPoint]) -> Bool {
        var s: CGFloat = 0
        for i in 0..<Q.count {
            let a = Q[i], b = Q[(i + 1) % Q.count]
            s += a.x * b.y - b.x * a.y
        }
        return s > 0
    }

    static func dist(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x, dy = b.y - a.y
        return (dx * dx + dy * dy).squareRoot()
    }
}
