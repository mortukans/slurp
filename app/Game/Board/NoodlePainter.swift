import UIKit

/// One dough: four steps of colour plus a pattern. Values from tokens.json, "noodles".
struct NoodleDough: Decodable, Equatable {
    enum Pattern: String, Decodable { case plain, duo, fleck, line, core, dot, sesame, ridge }

    let name: String
    let edge: String
    let dark: String
    let mid: String
    let light: String
    let pat: Pattern
    let ink: String

    static let pepper = NoodleDough(
        name: "pepper", edge: "#6B0808", dark: "#C4170C", mid: "#F7391A", light: "#FFB03A", pat: .fleck, ink: "#FFE27A")

    /// The frozen version of any dough.
    var iced: NoodleDough {
        return NoodleDough(
            name: name + "-ice",
            edge: RGB.mix(edge, "#2F6F9E", 0.55), dark: RGB.mix(dark, "#4FA8EA", 0.68),
            mid: RGB.mix(mid, "#8FD4FF", 0.74), light: RGB.mix(light, "#EEFAFF", 0.80),
            pat: pat, ink: RGB.mix(ink, "#CFEEFF", 0.60))
    }
}

/// Hex colour helpers. Mixing happens in plain sRGB numbers, exactly like mix() in noodle.js.
enum RGB {
    static func parts(_ hex: String) -> [CGFloat] {
        let text = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        let value = UInt32(text, radix: 16) ?? 0
        return [CGFloat((value >> 16) & 255), CGFloat((value >> 8) & 255), CGFloat(value & 255)]
    }

    static func mix(_ a: String, _ b: String, _ t: CGFloat) -> String {
        let p = parts(a)
        let q = parts(b)
        let r = (0..<3).map { Int((p[$0] + (q[$0] - p[$0]) * t).rounded()) }
        return String(format: "#%02X%02X%02X", r[0], r[1], r[2])
    }

    static func color(_ hex: String, _ alpha: CGFloat = 1) -> CGColor {
        let p = parts(hex)
        return UIColor(red: p[0] / 255, green: p[1] / 255, blue: p[2] / 255, alpha: alpha).cgColor
    }
}

/// Paints noodles into a CGContext whose unit is one cell and whose y axis points down (UIGraphicsImageRenderer's default).
/// Port of shadow(), body(), pattern() and head() in noodle.js. Compare with the prototype side by side before changing a number.
enum NoodlePainter {
    enum Mood { case idle, blink, open, happy, ouch, sleep, sweat }

    private static let lightX: CGFloat = -0.55
    private static let lightY: CGFloat = -0.83

    static func shadow(_ c: CGContext, _ pose: NoodlePose, alpha: CGFloat = 0.40) {
        c.setFillColor(red: 60 / 255, green: 12 / 255, blue: 8 / 255, alpha: alpha * 0.5)
        c.addPath(pose.outline(dx: 0.05, dy: 0.12, grow: 0.05))
        c.fillPath()
        c.setFillColor(red: 60 / 255, green: 12 / 255, blue: 8 / 255, alpha: alpha * 0.6)
        c.addPath(pose.outline(dx: 0.03, dy: 0.07, grow: 0.01))
        c.fillPath()
    }

    /// - Parameter broth: the oil colour of the place, `broth[world].oil` in tokens.json. It ties the noodles to the soup.
    static func body(_ c: CGContext, _ pose: NoodlePose, dough d: NoodleDough, colorIndex: Int, broth: String, isTwoHeaded: Bool) {
        let n = pose.count
        let last = n - 5
        let first = isTwoHeaded ? 5 : 0
        let wet = RGB.mix(d.dark, broth, 0.22)
        let core = RGB.mix(d.mid, d.light, 0.55)

        func fill(_ p: NoodlePose, _ hex: String, _ scale: CGFloat, _ dx: CGFloat = 0, _ dy: CGFloat = 0, _ grow: CGFloat = 0) {
            c.setFillColor(RGB.color(hex))
            c.addPath(p.outline(scale: scale, dx: dx, dy: dy, grow: grow))
            c.fillPath()
        }

        var strands: [NoodlePose] = []
        if n - first >= 9 {
            strands = [
                pose.strand(side: 0.60, share: 0.40, from: isTwoHeaded ? first : 1, to: last),
                pose.strand(side: -0.60, share: 0.40, from: first, to: last),
                pose.strand(side: 0, share: 0.42, from: first, to: last)
            ]
            if !isTwoHeaded, pose.count > 1 {
                // The middle strand sticks out a little at the tail.
                let dx = pose.points[0].x - pose.points[1].x
                let dy = pose.points[0].y - pose.points[1].y
                let raw = hypot(dx, dy)
                let length = raw == 0 ? 1 : raw
                let tail = strands[2].points[0]
                strands[2].points.insert(CGPoint(x: tail.x + dx / length * 0.10, y: tail.y + dy / length * 0.10), at: 0)
                strands[2].normals.insert(strands[2].normals[0], at: 0)
                strands[2].halfWidths.insert(strands[2].halfWidths[0], at: 0)
            }
        }
        let base = strands.isEmpty || isTwoHeaded ? pose : pose.slice(4, n)

        // Wet outline round the bundle, then one soft body under the strands.
        for strand in strands { fill(strand, d.edge, 1, 0, 0, 0.012) }
        fill(base, d.edge, 1)
        fill(base, RGB.mix(broth, d.mid, 0.35), 0.92, 0.005, 0.008)
        fill(base, wet, 0.87, -0.006, -0.01)

        for strand in strands {
            fill(strand, RGB.mix(d.edge, d.dark, 0.55), 1, 0.008, 0.012, -0.012)
            fill(strand, RGB.mix(d.dark, broth, 0.12), 0.88)
            fill(strand, RGB.mix(d.dark, d.mid, 0.70), 0.76, lightX * 0.020, lightY * 0.020)
            fill(strand, d.mid, 0.60, lightX * 0.032, lightY * 0.032)
            fill(strand, core, 0.36, lightX * 0.046, lightY * 0.046)
        }

        // The plump end where the strands melt together and the face sits.
        for atHead in (isTwoHeaded ? [false, true] : [true]) {
            let end = pose.plumpEnd(atHead: atHead)
            for k in 0..<7 {
                let t = CGFloat(k) / 6
                let w = 0.90 - 0.66 * t
                let shift = 0.30 * (1 - w) * NoodlePose.width + 0.008
                let hex = t < 0.4 ? RGB.mix(wet, d.mid, t / 0.4) : RGB.mix(d.mid, d.light, (t - 0.4) / 0.6 * 0.9)
                fill(end, hex, w, lightX * shift, lightY * shift)
            }
        }
        pattern(c, pose, d)

        // Wet shine in short bright licks.
        let gloss = 0.27 * NoodlePose.width * 0.80 * 1.16
        let runs = [7, 3, 5, 2]
        var i = 3
        var segment = 0
        while i < n - 2 {
            let end = min(n - 2, i + runs[(segment + colorIndex) % 4])
            if end - i > 1 {
                stroke(c, pose.line(side: 0, dx: lightX * gloss, dy: lightY * gloss, from: i, to: end), "#FFFFFF", 0.92, 0.056)
            }
            i = end + 5
            segment += 1
        }
    }

    /// Pepper noodles glow: two warm halos under the body (drawBody() in play.js).
    static func hotGlow(_ c: CGContext, _ pose: NoodlePose) {
        c.setFillColor(red: 1, green: 150 / 255, blue: 30 / 255, alpha: 0.32)
        c.addPath(pose.outline(grow: 0.12))
        c.fillPath()
        c.setFillColor(red: 1, green: 220 / 255, blue: 90 / 255, alpha: 0.32)
        c.addPath(pose.outline(grow: 0.05))
        c.fillPath()
    }

    /// Frozen noodles: a pale ice shell over the body, a bright and a blue edge, small cracks (iceShell() in play.js).
    static func iceShell(_ c: CGContext, _ pose: NoodlePose) {
        let n = pose.count
        c.setFillColor(red: 170 / 255, green: 228 / 255, blue: 1, alpha: 0.36)
        c.addPath(pose.outline(scale: 1.12, grow: 0.02))
        c.fillPath()
        stroke(c, pose.line(side: -1.10, from: 0, to: n), "#FFFFFF", 0.95, 0.05)
        stroke(c, pose.line(side: 1.10, from: 0, to: n), "#78C8F0", 0.9, 0.05)
        let cracks = CGMutablePath()
        var k = 6
        while k < n - 4 {
            let s: CGFloat = k % 2 == 1 ? 1 : -1
            let a = pose.halfWidths[k]
            let nx = pose.normals[k].dx, ny = pose.normals[k].dy
            cracks.move(to: CGPoint(x: pose.points[k].x + nx * a * s, y: pose.points[k].y + ny * a * s))
            cracks.addLine(to: CGPoint(x: pose.points[k + 2].x + nx * a * s * 0.35, y: pose.points[k + 2].y + ny * a * s * 0.35))
            cracks.addLine(to: CGPoint(x: pose.points[k - 1].x - nx * a * s * 0.1, y: pose.points[k - 1].y - ny * a * s * 0.1))
            k += 11
        }
        stroke(c, cracks, "#FFFFFF", 0.85, 0.045)
    }

    private static func stroke(_ c: CGContext, _ path: CGPath, _ hex: String, _ alpha: CGFloat, _ width: CGFloat) {
        c.setStrokeColor(RGB.color(hex, alpha))
        c.setLineWidth(width)
        c.setLineCap(.round)
        c.setLineJoin(.round)
        c.addPath(path)
        c.strokePath()
    }

    private static func pattern(_ c: CGContext, _ pose: NoodlePose, _ d: NoodleDough) {
        let last = pose.count - 5
        func line(_ side: CGFloat, _ alpha: CGFloat, _ width: CGFloat, _ first: Int) {
            stroke(c, pose.line(side: side, from: first, to: last), d.ink, alpha, width)
        }
        switch d.pat {
        case .plain:
            return
        case .line:
            line(0.30, 0.45, 0.05, 2)
            line(-0.30, 0.45, 0.05, 2)
        case .duo:
            line(0.50, 0.60, 0.085, 1)
            line(-0.42, 0.60, 0.085, 1)
        case .core:
            line(0.05, 0.50, 0.17, 1)
        case .ridge:
            for side in [CGFloat(-0.60), -0.22, 0.18, 0.56] { line(side, 0.40, 0.042, 1) }
        case .dot, .sesame, .fleck:
            speckles(c, pose, d)
        }
    }

    private static func speckles(_ c: CGContext, _ pose: NoodlePose, _ d: NoodleDough) {
        let gap: CGFloat = d.pat == .dot ? 0.5 : (d.pat == .sesame ? 0.36 : 0.27)
        let end = CGFloat(pose.count - 1) * NoodleTrack.step - 0.55
        func noise(_ value: Double, _ scale: Double) -> CGFloat {
            let v = abs(sin(value) * scale)
            return CGFloat(v - v.rounded(.down))
        }
        var j = Int((0.3 / gap).rounded(.up))
        while CGFloat(j) * gap < end {
            let i = min(pose.count - 1, Int((CGFloat(j) * gap / NoodleTrack.step).rounded()))
            let r1 = noise(Double(j) * 12.9898, 43758.5453)
            let r2 = noise(Double(j) * 78.233, 12543.123)
            let isDot = d.pat == .dot
            let side: CGFloat = isDot ? (j % 2 == 1 ? 0.32 : -0.32) : (r1 - 0.5) * 1.25
            let normal = pose.normals[i]
            c.saveGState()
            c.translateBy(
                x: pose.points[i].x + normal.dx * pose.halfWidths[i] * side,
                y: pose.points[i].y + normal.dy * pose.halfWidths[i] * side)
            c.rotate(by: atan2(normal.dx, -normal.dy) + (isDot ? 0 : (r2 - 0.5) * 2.2))
            let size: CGSize
            let alpha: CGFloat
            switch d.pat {
            case .dot: size = CGSize(width: 0.095, height: 0.085); alpha = 0.72
            case .sesame: size = CGSize(width: 0.062, height: 0.034); alpha = 0.85
            default: size = CGSize(width: 0.05 + r2 * 0.045, height: 0.032); alpha = 0.55
            }
            c.setFillColor(RGB.color(d.ink, alpha))
            c.fillEllipse(in: CGRect(x: -size.width, y: -size.height, width: size.width * 2, height: size.height * 2))
            c.restoreGState()
            j += 1
        }
    }

    /// The face. Always upright; only the pupils and a small shift show where the noodle wants to go.
    /// Draw it at the centre of the context, scaled so that one unit is one cell.
    static func head(_ c: CGContext, dir: CGVector, dough d: NoodleDough, mood: Mood, isDark: Bool, lookY: CGFloat = 0) {
        let ln = isDark ? "#FFF3E0" : RGB.mix(d.edge, "#1C0A18", 0.62)
        let r = NoodlePose.width / 2 * (1 + NoodlePose.plump)
        c.saveGState()
        c.translateBy(x: dir.dx * r * 0.10, y: dir.dy * r * 0.20 - r * 0.04)
        c.setLineCap(.round)
        c.setLineJoin(.round)
        let ex = r * 0.41
        let ey = -r * 0.10
        let er = r * 0.30

        func circle(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ hex: String, _ alpha: CGFloat = 1) {
            c.setFillColor(RGB.color(hex, alpha))
            c.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
        }

        for side in [CGFloat(-1), 1] {
            circle(side * ex * 1.40 + dir.dx * r * 0.06, ey + r * 0.42, r * 0.19, r * 0.13,
                   isDark ? "#FF8CA0" : "#FF5454", isDark ? 0.62 : 0.42)
            let x = side * ex
            switch mood {
            case .idle, .open, .sweat:
                circle(x, ey, er * 1.14, er * 1.14, ln)
                circle(x, ey, er * 0.98, er * 0.98, "#FFFDF8")
                let pr = er * (mood == .sweat ? 0.50 : 0.70)
                let px = x + dir.dx * er * 0.34
                let py = ey + dir.dy * er * 0.34 + lookY * er * 0.3
                circle(px, py, pr, pr, "#24101F")
                circle(px - pr * 0.30, py - pr * 0.36, pr * 0.38, pr * 0.38, "#FFFFFF")
            case .ouch, .happy, .blink, .sleep:
                let path = CGMutablePath()
                if mood == .ouch {
                    path.move(to: CGPoint(x: x + side * er * 0.6, y: ey - er * 0.6))
                    path.addLine(to: CGPoint(x: x - side * er * 0.55, y: ey))
                    path.addLine(to: CGPoint(x: x + side * er * 0.6, y: ey + er * 0.6))
                } else if mood == .happy {
                    path.addArc(center: CGPoint(x: x, y: ey + er * 0.35), radius: er * 0.75,
                                startAngle: .pi * 1.12, endAngle: .pi * 1.88, clockwise: false)
                } else {
                    path.addArc(center: CGPoint(x: x, y: ey - er * 0.35), radius: er * 0.75,
                                startAngle: .pi * 0.12, endAngle: .pi * 0.88, clockwise: false)
                }
                stroke(c, path, ln, 1, r * 0.13)
            }
        }

        let my = ey + r * 0.47
        switch mood {
        case .open, .ouch:
            let open = mood == .open
            circle(0, my + r * 0.03, r * 0.11, r * (open ? 0.15 : 0.10), isDark ? "#FFF3E0" : RGB.mix(d.edge, "#3A0814", 0.6))
            if open { circle(0, my + r * 0.10, r * 0.07, r * 0.055, "#FF7D8E") }
        case .sweat:
            let path = CGMutablePath()
            path.move(to: CGPoint(x: -r * 0.12, y: my + r * 0.03))
            path.addQuadCurve(to: CGPoint(x: 0, y: my + r * 0.02), control: CGPoint(x: -r * 0.04, y: my - r * 0.06))
            path.addQuadCurve(to: CGPoint(x: r * 0.12, y: my), control: CGPoint(x: r * 0.04, y: my + r * 0.09))
            stroke(c, path, ln, 1, r * 0.085)
        case .idle, .blink, .happy, .sleep:
            let path = CGMutablePath()
            path.addArc(center: CGPoint(x: 0, y: my - r * 0.07), radius: r * 0.12,
                        startAngle: 0.35, endAngle: .pi - 0.35, clockwise: false)
            stroke(c, path, ln, 1, r * 0.085)
        }
        c.restoreGState()
    }
}
