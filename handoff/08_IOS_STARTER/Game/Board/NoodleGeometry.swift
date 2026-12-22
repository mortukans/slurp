import CoreGraphics
import Foundation

/// The path of one noodle as evenly spaced points, tail first. Measured in cells. Port of track(), even() and at() in noodle.js.
struct NoodleTrack {
    static let step: CGFloat = 0.1

    let points: [CGPoint]
    var length: CGFloat { return CGFloat(max(0, points.count - 1)) * NoodleTrack.step }

    /// Corner points in, rounded and evenly spaced points out.
    init(corners: [CGPoint], radius: CGFloat = 0.5) {
        var raw: [CGPoint] = [corners[0]]
        if corners.count > 2 {
            for i in 1..<(corners.count - 1) {
                let a = corners[i - 1], b = corners[i], c = corners[i + 1]
                let d1 = hypot(a.x - b.x, a.y - b.y)
                let d2 = hypot(c.x - b.x, c.y - b.y)
                let cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x)
                if abs(cross) < 1e-6 {
                    raw.append(b)
                    continue
                }
                let room1 = d1 / 2 + (i == 1 ? d1 / 2 : 0)
                let room2 = d2 / 2 + (i == corners.count - 2 ? d2 / 2 : 0)
                let r = min(radius, min(room1, room2))
                let p = CGPoint(x: b.x + (a.x - b.x) / d1 * r, y: b.y + (a.y - b.y) / d1 * r)
                let q = CGPoint(x: b.x + (c.x - b.x) / d2 * r, y: b.y + (c.y - b.y) / d2 * r)
                let k: CGFloat = 0.56
                let p1 = CGPoint(x: p.x + (b.x - p.x) * k, y: p.y + (b.y - p.y) * k)
                let q1 = CGPoint(x: q.x + (b.x - q.x) * k, y: q.y + (b.y - q.y) * k)
                let n = max(6, Int((r * 14).rounded(.up)))
                for j in 0...n {
                    raw.append(NoodleTrack.cubic(p, p1, q1, q, CGFloat(j) / CGFloat(n)))
                }
            }
        }
        raw.append(corners[corners.count - 1])
        points = NoodleTrack.even(raw)
    }

    /// For the flight to Udo's mouth, where the curve is already dense.
    init(dense raw: [CGPoint]) {
        points = NoodleTrack.even(raw)
    }

    static func cubic(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint, _ t: CGFloat) -> CGPoint {
        let u = 1 - t
        let w0 = u * u * u
        let w1 = 3 * u * u * t
        let w2 = 3 * u * t * t
        let w3 = t * t * t
        let x = w0 * a.x + w1 * b.x + w2 * c.x + w3 * d.x
        let y = w0 * a.y + w1 * b.y + w2 * c.y + w3 * d.y
        return CGPoint(x: x, y: y)
    }

    private static func even(_ raw: [CGPoint]) -> [CGPoint] {
        var out: [CGPoint] = [raw[0]]
        var p = raw[0]
        var need = step
        for i in 1..<raw.count {
            var dx = raw[i].x - p.x
            var dy = raw[i].y - p.y
            var d = hypot(dx, dy)
            while d >= need && d > 0 {
                p.x += dx / d * need
                p.y += dy / d * need
                out.append(p)
                dx = raw[i].x - p.x
                dy = raw[i].y - p.y
                d = hypot(dx, dy)
                need = step
            }
            p = raw[i]
            need -= d
            if need < 1e-6 {
                out.append(p)
                need = step
            }
        }
        if out.count < 2 { out.append(raw[raw.count - 1]) }
        return out
    }

    func point(at s: CGFloat) -> CGPoint {
        let f = max(0, min(CGFloat(points.count) - 1.001, s / NoodleTrack.step))
        let i = Int(f)
        let t = f - CGFloat(i)
        let a = points[i]
        let b = points[min(i + 1, points.count - 1)]
        return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
}

/// The visible strip of a noodle at one moment: points, normals and half widths. Port of pose() in noodle.js.
/// Bulges, wobble and thinning only change these numbers; the drawing code never changes.
struct NoodlePose {
    struct Bulge {
        var at: CGFloat
        var amount: CGFloat
        var radius: CGFloat = 0.6
    }

    struct Wave {
        var amplitude: CGFloat
        var phase: CGFloat
        var frequency: CGFloat = 1.6
        /// 1 = strongest at the tail, 0 = the same everywhere.
        var falloff: CGFloat = 1
    }

    struct Options {
        /// 1 is the resting width. Press: up to 1.13. Slurp: down to 0.60.
        var thin: CGFloat = 1
        /// False for a noodle with two heads.
        var tapersTail = true
        var seed: CGFloat = 0
        var wave: Wave?
        var bulges: [Bulge] = []
    }

    static let width: CGFloat = 0.84
    static let restWave: CGFloat = 0.042
    static let plump: CGFloat = 0.13

    var points: [CGPoint] = []
    var normals: [CGVector] = []
    var halfWidths: [CGFloat] = []
    var count: Int { return points.count }

    init() {}

    init(track: NoodleTrack, from: CGFloat, to: CGFloat, options: Options = Options()) {
        let n = max(3, Int(((to - from) / NoodleTrack.step).rounded()) + 1)
        var along: [CGFloat] = []
        for i in 0..<n {
            let s = from + (to - from) * CGFloat(i) / CGFloat(n - 1)
            along.append(s)
            points.append(track.point(at: s))
        }
        normals = NoodlePose.normals(points)

        // A boiled noodle is never quite straight: a slow small wave that fades out at the face.
        for i in 0..<n {
            let toHead = to - along[i]
            let fade = min(1, max(0, toHead - 0.35) / 0.7)
            let slow = sin(along[i] * 3.7 + options.seed)
            let quick = 0.35 * sin(along[i] * 7.9 + options.seed * 2)
            let a = NoodlePose.restWave * fade * (slow + quick)
            points[i].x += normals[i].dx * a
            points[i].y += normals[i].dy * a
        }
        if let wave = options.wave {
            for i in 0..<n {
                let u = CGFloat(i) / CGFloat(n - 1)
                let a = wave.amplitude * pow(1 - u, wave.falloff) * sin(wave.phase + u * (to - from) * wave.frequency)
                points[i].x += normals[i].dx * a
                points[i].y += normals[i].dy * a
            }
        }
        normals = NoodlePose.normals(points)

        for i in 0..<n {
            let s = along[i]
            let fromTail = s - from
            let toHead = to - s
            var hw = NoodlePose.width / 2 * options.thin * (1 + 0.022 * sin(s * 9.3 + options.seed))
            if options.tapersTail {
                hw *= 0.86 + 0.14 * min(1, fromTail / 0.55)
            } else {
                hw *= 1 + NoodlePose.plump * exp(-pow(fromTail / 0.52, 4))
            }
            let neck = (toHead - 0.78) / 0.2
            hw *= 1 + NoodlePose.plump * exp(-pow(toHead / 0.52, 4)) - 0.05 * exp(-neck * neck)
            for bulge in options.bulges {
                let q = (s - bulge.at) / bulge.radius
                hw *= 1 + bulge.amount * exp(-q * q)
            }
            halfWidths.append(hw)
        }
    }

    static func normals(_ p: [CGPoint]) -> [CGVector] {
        var out: [CGVector] = []
        for i in 0..<p.count {
            let a = p[max(0, i - 1)]
            let b = p[min(p.count - 1, i + 1)]
            let dx = b.x - a.x
            let dy = b.y - a.y
            let raw = hypot(dx, dy)
            let d = raw == 0 ? 1 : raw
            out.append(CGVector(dx: dy / d, dy: -dx / d))
        }
        return out
    }

    /// Points `first ..< last`, for the plump end and for single strands.
    func slice(_ first: Int, _ last: Int) -> NoodlePose {
        var q = NoodlePose()
        q.points = Array(points[first..<last])
        q.normals = Array(normals[first..<last])
        q.halfWidths = Array(halfWidths[first..<last])
        return q
    }

    /// The outline as a closed path. `scale` is a width factor, `grow` is added in cells.
    func outline(scale: CGFloat = 1, dx: CGFloat = 0, dy: CGFloat = 0, grow: CGFloat = 0) -> CGPath {
        let path = CGMutablePath()
        let n = count
        guard n > 1 else { return path }
        for i in 0..<n {
            let w = halfWidths[i] * scale + grow
            let p = CGPoint(x: points[i].x + dx + normals[i].dx * w, y: points[i].y + dy + normals[i].dy * w)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        // Round head. The context is flipped (y down) as in the prototype, so the angle runs the same way as on a canvas.
        let end = points[n - 1]
        let endNormal = normals[n - 1]
        let start = atan2(endNormal.dy, endNormal.dx)
        path.addArc(
            center: CGPoint(x: end.x + dx, y: end.y + dy),
            radius: max(0, halfWidths[n - 1] * scale + grow),
            startAngle: start, endAngle: start + .pi, clockwise: false)
        for i in stride(from: n - 1, through: 0, by: -1) {
            let w = halfWidths[i] * scale + grow
            path.addLine(to: CGPoint(x: points[i].x + dx - normals[i].dx * w, y: points[i].y + dy - normals[i].dy * w))
        }
        // Soft, slightly blunt tail.
        let w0 = halfWidths[0] * scale + grow
        let back = CGVector(dx: normals[0].dy, dy: -normals[0].dx)
        let e = w0 * 0.86
        let x = points[0].x + dx
        let y = points[0].y + dy
        let nx = normals[0].dx * w0
        let ny = normals[0].dy * w0
        let tip = CGPoint(x: x + back.dx * e, y: y + back.dy * e)
        path.addCurve(
            to: tip,
            control1: CGPoint(x: x - nx + back.dx * e * 0.8, y: y - ny + back.dy * e * 0.8),
            control2: CGPoint(x: x - nx * 0.62 + back.dx * e, y: y - ny * 0.62 + back.dy * e))
        path.addCurve(
            to: CGPoint(x: x + nx, y: y + ny),
            control1: CGPoint(x: x + nx * 0.62 + back.dx * e, y: y + ny * 0.62 + back.dy * e),
            control2: CGPoint(x: x + nx + back.dx * e * 0.8, y: y + ny + back.dy * e * 0.8))
        path.closeSubpath()
        return path
    }

    /// A line along the body at side offset `side` (-1 to 1).
    func line(side: CGFloat, dx: CGFloat = 0, dy: CGFloat = 0, from first: Int, to last: Int) -> CGPath {
        let path = CGMutablePath()
        let a = max(0, first)
        let b = min(count, last)
        guard b - a > 1 else { return path }
        for i in a..<b {
            let p = CGPoint(
                x: points[i].x + dx + normals[i].dx * halfWidths[i] * side,
                y: points[i].y + dy + normals[i].dy * halfWidths[i] * side)
            if i == a { path.move(to: p) } else { path.addLine(to: p) }
        }
        return path
    }

    /// One strand of the bundle: its own thin strip. `side` is the offset, `share` its part of the half width.
    func strand(side: CGFloat, share: CGFloat, from first: Int, to last: Int) -> NoodlePose {
        var q = NoodlePose()
        guard last > first else { return q }
        for i in first..<last {
            let hw = halfWidths[i]
            let u = min(1, CGFloat(last - 1 - i) / 7)
            let offset = side * (0.55 + 0.45 * u)
            q.points.append(CGPoint(x: points[i].x + normals[i].dx * hw * offset, y: points[i].y + normals[i].dy * hw * offset))
            q.normals.append(normals[i])
            q.halfWidths.append(hw * share)
        }
        return q
    }

    /// The plump piece at one end, narrowing where it joins the strands.
    func plumpEnd(atHead: Bool) -> NoodlePose {
        let size = min(13, count)
        let order = atHead ? Array((count - size)..<count) : Array((0..<size).reversed())
        var q = NoodlePose()
        for (k, i) in order.enumerated() {
            let u = min(1, CGFloat(k) / 7)
            let f = 0.30 + 0.70 * u * u * (3 - 2 * u)
            let sign: CGFloat = atHead ? 1 : -1
            q.points.append(points[i])
            q.normals.append(CGVector(dx: normals[i].dx * sign, dy: normals[i].dy * sign))
            q.halfWidths.append(halfWidths[i] * f)
        }
        return q
    }
}
