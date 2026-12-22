import UIKit

/// paint() and band() of bowl.js, line by line. Unit = one cell, y down. Numbers are the prototype's; compare
/// with bowl.js side by side before changing one.
extension BowlPainter {
    static func paint(_ c: CGContext, _ P: Plan, _ S: BowlStyle, _ B: BowlBroth, _ face: Face, _ picture: Int,
                      _ source: BowlPaintings.Source) {
        let empty = face == .empty
        let rim = P.rim
        let W = CGFloat(P.board.w), H = CGFloat(P.board.h)
        c.scaleBy(x: P.cell, y: P.cell)
        c.translateBy(x: P.pad, y: P.pad)
        c.setLineJoin(.round)

        // shadow on the table
        for step in 0..<7 {
            let k = CGFloat(step)
            c.saveGState()
            c.translateBy(x: 0.10 * k * rim, y: (0.28 + 0.15 * k) * rim)
            fill(c, P.rimP, BowlColor.cg(20, 5, 18, 0.085))
            c.restoreGState()
        }
        // thickness of the bowl under the rim
        c.saveGState(); c.translateBy(x: 0, y: rim * 0.42); fill(c, P.rimP, BowlColor.cg(S.edge)); c.restoreGState()
        c.saveGState(); c.translateBy(x: 0, y: rim * 0.30); fill(c, P.rimP, BowlColor.cg(BowlColor.mix(S.rimDark, S.edge, 0.45))); c.restoreGState()

        // rim
        fill(c, P.rimP, BowlColor.cg(S.edge))
        stroke(c, P.rimP, BowlColor.cg(S.edge), rim * 0.14)
        c.saveGState()
        c.addPath(P.r1)
        c.clip()
        if let g = gradient([(0, BowlColor.cg(BowlColor.mix(S.rimLight, "#ffffff", 0.35))), (0.35, BowlColor.cg(S.rimLight)), (1, BowlColor.cg(S.rimDark))]) {
            c.drawLinearGradient(g, start: CGPoint(x: 0, y: -rim), end: CGPoint(x: W * 0.5, y: H + rim), options: extend)
        }
        c.restoreGState()

        // painted band
        band(c, P.mid, rim, S)

        // glaze shine: bright arc at the top left, dark at the bottom right, clipped to the rim
        c.saveGState()
        c.addPath(P.r1)
        c.clip()
        c.saveGState(); c.translateBy(x: rim * 0.12, y: rim * 0.20); stroke(c, P.r1, BowlColor.cg(255, 255, 255, 0.42), rim * 0.34); c.restoreGState()
        c.saveGState(); c.translateBy(x: -rim * 0.10, y: -rim * 0.16); stroke(c, P.r1, BowlColor.cg(S.edge, 0.30), rim * 0.34); c.restoreGState()
        c.restoreGState()

        // three white glints where the rim faces the light (top left)
        let pp = P.highlight, n = pp.count
        var k0 = 0
        var bv = CGFloat.greatestFiniteMagnitude
        for (i, q) in pp.enumerated() where q.x * 0.9 + q.y < bv { bv = q.x * 0.9 + q.y; k0 = i }
        c.setLineCap(.round)
        for (a, b, lw) in [(-0.055, 0.035, 0.17), (0.05, 0.065, 0.17), (-0.085, -0.07, 0.13)] as [(CGFloat, CGFloat, CGFloat)] {
            let j0 = jsRound(a * CGFloat(n)), j1 = jsRound(b * CGFloat(n))
            guard j1 >= j0 else { continue }
            let pts = (j0...j1).map { pp[(((k0 + $0) % n) + n) % n] }
            let path = CGMutablePath()
            path.addLines(between: pts)
            stroke(c, path, BowlColor.cg(255, 255, 255, 0.95), rim * lw)
        }

        // inner lip
        fill(c, P.lip, BowlColor.cg(BowlColor.mix(S.rimDark, S.edge, 0.55)))
        fill(c, P.inn, BowlColor.cg(empty ? BowlColor.mix(S.glaze, S.rimDark, 0.35) : B.deep))

        // the inside
        c.saveGState()
        c.addPath(P.inn)
        c.clip()
        let R = max(W, H) * 0.62
        let stops: [(CGFloat, CGColor)] = empty
            ? [(0, BowlColor.cg(BowlColor.mix(S.glaze, "#ffffff", 0.5))), (0.62, BowlColor.cg(S.glaze)), (1, BowlColor.cg(BowlColor.mix(S.glaze, S.rimDark, 0.38)))]
            : [(0, BowlColor.cg(B.light)), (0.6, BowlColor.cg(B.mid)), (1, BowlColor.cg(B.deep))]
        if let g = gradient(stops) {
            c.drawRadialGradient(g, startCenter: CGPoint(x: W * 0.46, y: H * 0.42), startRadius: R * 0.05,
                                 endCenter: CGPoint(x: W * 0.5, y: H * 0.5), endRadius: R * 1.12, options: extend)
        }
        if empty {
            let ink = BowlColor.cg(S.painting.I, 0.55)
            stroke(c, BowlOutline.path(BowlOutline.offset(P.O, -0.32)), ink, 0.10)
            stroke(c, BowlOutline.path(BowlOutline.offset(P.O, -0.52)), ink, 0.045)
            let s = min(W, H) * 0.74
            let shape = P.board.shape
            let dy: CGFloat = shape == "heart" ? -H * 0.05 : shape == "crown" ? H * 0.14 : shape == "gourd" ? H * 0.1 : 0
            let k: CGFloat = shape == "star" ? 0.72 : shape == "gourd" ? 0.85 : 1
            BowlPaintings.draw(c, index: picture, center: CGPoint(x: W / 2, y: H / 2 + dy), size: s * k, inks: S.painting, source: source)
        } else {
            broth(c, P.board, B)
        }
        // shade thrown by the rim into the bowl, light on the far side
        for step in 0..<5 {
            let k = CGFloat(step)
            c.saveGState()
            c.translateBy(x: 0.05 * k, y: 0.10 * k)
            stroke(c, P.inn, empty ? BowlColor.cg(S.edge, 0.07) : BowlColor.cg(50, 8, 6, 0.11), 0.24 + 0.20 * k)
            c.restoreGState()
        }
        c.saveGState()
        c.translateBy(x: -0.05, y: -0.07)
        stroke(c, P.inn, empty ? BowlColor.cg(255, 255, 255, 0.8) : BowlColor.cg(B.oil, 0.35), 0.10)
        c.restoreGState()
        c.restoreGState()
    }

    /// The broth: light swirls, oil circles, spring onion rings. Same seeded random as the prototype,
    /// so a level looks the same here and there.
    private static func broth(_ c: CGContext, _ board: BowlBoard, _ B: BowlBroth) {
        let W = CGFloat(board.w), H = CGFloat(board.h), area = Double(board.w * board.h)
        let id = Double(board.id), w = Double(board.w)
        func rd(_ i: Int) -> CGFloat {
            let v = sin(Double(i) * 91.7 + id * 7.3 + w) * 43758.5
            return CGFloat(v - v.rounded(.down))
        }
        c.setLineCap(.round)
        for i in 0..<jsRound(CGFloat(area * 0.10)) + 3 {
            let x = rd(i + 40) * W, y = rd(i + 140) * H, r = 0.5 + rd(i + 240) * 1.1, a = rd(i + 340) * 6
            let p = CGMutablePath()
            p.addArc(center: CGPoint(x: x, y: y), radius: r, startAngle: a, endAngle: a + 1.1 + rd(i + 540), clockwise: false)
            stroke(c, p, BowlColor.cg(B.oil, 0.22), 0.06 + rd(i + 440) * 0.10)
        }
        let oilGradient = gradient([(0, BowlColor.cg(B.oil, 0.16)), (0.8, BowlColor.cg(B.oil, 0.34)), (1, BowlColor.cg(B.oil, 0.10))])
        for i in 0..<jsRound(CGFloat(area * 0.34)) {
            let x = rd(i) * W, y = rd(i + 500) * H, q = rd(i + 900), r = 0.06 + q * q * 0.30
            let disc = CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), transform: nil)
            if let g = oilGradient {
                c.saveGState()
                c.addPath(disc)
                c.clip()
                c.drawRadialGradient(g, startCenter: CGPoint(x: x - r * 0.3, y: y - r * 0.3), startRadius: r * 0.1,
                                     endCenter: CGPoint(x: x, y: y), endRadius: r, options: extend)
                c.restoreGState()
            }
            stroke(c, disc, BowlColor.cg(B.oil, 0.85), 0.03)
            let glint = CGMutablePath()
            glint.addArc(center: CGPoint(x: x, y: y), radius: r * 0.66, startAngle: 3.5, endAngle: 4.5, clockwise: false)
            stroke(c, glint, BowlColor.cg(255, 255, 255, 0.85), r * 0.16)
        }
        for i in 0..<jsRound(CGFloat(area * 0.13)) + 2 {
            let x = rd(i + 1300) * W, y = rd(i + 1500) * H, r = 0.15 + rd(i + 1700) * 0.07
            c.saveGState()
            c.translateBy(x: x, y: y)
            c.rotate(by: rd(i) * 3)
            c.scaleBy(x: 1, y: 0.82)
            stroke(c, CGPath(ellipseIn: CGRect(x: 0.03 - r, y: 0.06 - r, width: 2 * r, height: 2 * r), transform: nil),
                   BowlColor.cg(60, 20, 4, 0.30), r * 0.62)
            let ring = CGPath(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r), transform: nil)
            for (col, lw) in [("#3f7d14", 0.66), ("#7cc03a", 0.48), ("#d6f2a0", 0.16)] as [(String, CGFloat)] {
                stroke(c, ring, BowlColor.cg(col), r * lw)
            }
            c.restoreGState()
        }
    }

    /// The painted band along the middle of the rim, one of seven patterns.
    static func band(_ c: CGContext, _ P: [CGPoint], _ rim: CGFloat, _ S: BowlStyle) {
        let n = P.count
        guard n > 2 else { return }
        var cum: [CGFloat] = [0]
        cum.reserveCapacity(n + 1)
        var L: CGFloat = 0
        for i in 0..<n {
            L += BowlOutline.dist(P[i], P[(i + 1) % n])
            cum.append(L)
        }
        guard L > 0 else { return }
        /// Point and unit tangent at arc length s.
        func at(_ s0: CGFloat) -> (CGPoint, CGVector) {
            let s = (s0.truncatingRemainder(dividingBy: L) + L).truncatingRemainder(dividingBy: L)
            var i = min(n - 1, Int((s / L * CGFloat(n)).rounded(.down)))
            while i > 0, cum[i] > s { i -= 1 }
            while i < n - 1, cum[i + 1] < s { i += 1 }
            let span = cum[i + 1] - cum[i]
            let t = (s - cum[i]) / (span == 0 ? 1 : span)
            let a = P[i], b = P[(i + 1) % n]
            let d = max(BowlOutline.dist(a, b), 1e-9)
            return (CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t), CGVector(dx: (b.x - a.x) / d, dy: (b.y - a.y) / d))
        }
        let band = BowlColor.cg(S.band)
        c.saveGState()
        c.setFillColor(band)
        c.setStrokeColor(band)
        c.setLineCap(.round)
        c.setLineJoin(.round)
        func every(_ gap: CGFloat, _ f: (Int, CGFloat) -> Void) {
            let k = max(8, jsRound(L / gap))
            for i in 0..<k {
                let (q, t) = at(CGFloat(i) * L / CGFloat(k))
                c.saveGState()
                c.translateBy(x: q.x, y: q.y)
                c.rotate(by: atan2(t.dy, t.dx))
                f(i, L / CGFloat(k))
                c.restoreGState()
            }
        }
        func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
            c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        }
        switch S.pattern {
        case .dots:
            every(rim * 0.95) { i, _ in dot(0, 0, rim * (i & 1 == 1 ? 0.12 : 0.20)) }
        case .dash:
            c.setLineWidth(rim * 0.16)
            every(rim * 1.5) { _, g in
                c.move(to: CGPoint(x: -g * 0.26, y: 0))
                c.addLine(to: CGPoint(x: g * 0.26, y: 0))
                c.strokePath()
                dot(g / 2, 0, rim * 0.10)
            }
        case .waves:
            c.setLineWidth(rim * 0.15)
            let a = rim * 0.17, k = jsRound(L / (rim * 1.5)), N = k * 14
            guard N > 0 else { break }
            var pts: [CGPoint] = []
            pts.reserveCapacity(N + 1)
            for i in 0...N {
                let (q, t) = at(CGFloat(i) * L / CGFloat(N))
                let v = sin(CGFloat(i) / 14 * 6.2832) * a
                pts.append(CGPoint(x: q.x - t.dy * v, y: q.y + t.dx * v))
            }
            c.addLines(between: pts)
            c.closePath()
            c.strokePath()
        case .leaves:
            every(rim * 1.15) { i, _ in
                c.rotate(by: i & 1 == 1 ? 0.5 : -0.5)
                c.fillEllipse(in: CGRect(x: -rim * 0.36, y: -rim * 0.14, width: rim * 0.72, height: rim * 0.28))
            }
        case .scallop:
            c.setLineWidth(rim * 0.13)
            every(rim * 1.05) { _, g in
                c.addArc(center: CGPoint(x: 0, y: -rim * 0.22), radius: g * 0.42, startAngle: 0.15, endAngle: 2.99, clockwise: false)
                c.strokePath()
            }
        case .gems:
            every(rim * 1.35) { i, _ in
                if i & 1 == 1 {
                    dot(0, 0, rim * 0.11)
                } else {
                    let r = rim * 0.24
                    c.addLines(between: [CGPoint(x: -r, y: 0), CGPoint(x: 0, y: -r), CGPoint(x: r, y: 0), CGPoint(x: 0, y: r)])
                    c.closePath()
                    c.fillPath()
                }
            }
        case .rivets:
            every(rim * 1.4) { _, _ in
                dot(0, 0, rim * 0.18)
                c.setFillColor(BowlColor.cg(80, 30, 10, 0.35))
                dot(rim * 0.03, rim * 0.05, rim * 0.10)
                c.setFillColor(band)
            }
        }
        c.restoreGState()
    }

    // MARK: Small helpers

    static let extend: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

    static func gradient(_ stops: [(CGFloat, CGColor)]) -> CGGradient? {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        return CGGradient(colorsSpace: space, colors: stops.map { $0.1 } as CFArray, locations: stops.map { $0.0 })
    }

    static func fill(_ c: CGContext, _ path: CGPath, _ color: CGColor) {
        c.setFillColor(color)
        c.addPath(path)
        c.fillPath()
    }

    static func stroke(_ c: CGContext, _ path: CGPath, _ color: CGColor, _ width: CGFloat) {
        c.setStrokeColor(color)
        c.setLineWidth(width)
        c.addPath(path)
        c.strokePath()
    }

    /// Math.round() of JavaScript: halves go up, also for negative numbers.
    static func jsRound(_ v: CGFloat) -> Int {
        return Int((v + 0.5).rounded(.down))
    }
}
