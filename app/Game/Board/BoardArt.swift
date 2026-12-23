import SpriteKit
import UIKit

/// A straight noodle picture bent along a pose with SKWarpGeometryGrid. One node, one texture, one draw call.
final class FlyingNoodle: SKSpriteNode {
    private let columns: Int
    private let source: [SIMD2<Float>]

    /// `length` is the body length in cells; the grid gets about four columns per cell.
    init(texture: SKTexture, cell: CGFloat, length: CGFloat) {
        columns = max(12, min(96, Int((length * 4).rounded(.up))))
        var grid: [SIMD2<Float>] = []
        for row in 0...1 {
            for column in 0...columns {
                grid.append(SIMD2<Float>(Float(column) / Float(columns), Float(row)))
            }
        }
        source = grid
        super.init(texture: texture, color: .clear, size: texture.size())
        anchorPoint = .zero
        subdivisionLevels = 1
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("Create the node in code")
    }

    /// `place` turns cell coordinates into points of this node's parent. The picture is 1.2 cells high, so half of
    /// that is the edge of the strip; it has 0.6 cells of air at both ends.
    func follow(_ pose: NoodlePose, place: (CGPoint) -> CGPoint) {
        let last = pose.count - 1
        guard last > 0 else { return }
        var bottom: [SIMD2<Float>] = []
        var top: [SIMD2<Float>] = []
        bottom.reserveCapacity(columns + 1)
        top.reserveCapacity(columns + 1)
        let resting = NoodlePose.width / 2
        for column in 0...columns {
            let f = CGFloat(column) / CGFloat(columns) * CGFloat(last)
            let i = min(last, Int(f.rounded()))
            let half = 0.6 * pose.halfWidths[i] / resting
            var p = pose.points[i]
            if column == 0 || column == columns {
                let sign: CGFloat = column == 0 ? -1 : 1
                p.x += sign * -pose.normals[i].dy * 0.6
                p.y += sign * pose.normals[i].dx * 0.6
            }
            let a = place(CGPoint(x: p.x - pose.normals[i].dx * half, y: p.y - pose.normals[i].dy * half))
            let b = place(CGPoint(x: p.x + pose.normals[i].dx * half, y: p.y + pose.normals[i].dy * half))
            bottom.append(SIMD2<Float>(Float(a.x / size.width), Float(a.y / size.height)))
            top.append(SIMD2<Float>(Float(b.x / size.width), Float(b.y / size.height)))
        }
        warpGeometry = SKWarpGeometryGrid(columns: columns, rows: 1, sourcePositions: source, destinationPositions: bottom + top)
    }
}

/// Face pictures, painted once per dough, mood, direction and look (headImg() in play.js). Blinking and looking swap textures.
final class FaceCache {
    /// Side of a face picture in cells: 0.53 x 2.7.
    static let side: CGFloat = 0.53 * 2.7
    private var store: [String: SKTexture] = [:]

    func clear() { store.removeAll() }

    func texture(dough: NoodleDough, isDark: Bool, mood: NoodlePainter.Mood, dir: CGVector, look: CGFloat, cell: CGFloat) -> SKTexture {
        // Directions in eight steps are enough for the pupils.
        let step = Int((atan2(dir.dy, dir.dx) / (.pi / 4)).rounded())
        let angle = CGFloat(step) * .pi / 4
        let key = "\(dough.name)|\(isDark)|\(mood)|\(step)|\(look)"
        if let found = store[key] { return found }
        if store.count > 600 { store.removeAll() }
        let side = FaceCache.side * cell
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { renderer in
            let c = renderer.cgContext
            c.translateBy(x: side / 2, y: side / 2)
            c.scaleBy(x: cell, y: cell)
            NoodlePainter.head(c, dir: CGVector(dx: cos(angle), dy: sin(angle)), dough: dough, mood: mood, isDark: isDark, lookY: look)
        }
        let texture = SKTexture(image: image)
        store[key] = texture
        return texture
    }
}

/// Small pictures for the board, painted with Core Graphics once and cached.
enum BoardArt {
    private static var cache: [String: SKTexture] = [:]

    private static func cached(_ key: String, _ make: () -> UIImage) -> SKTexture {
        if let found = cache[key] { return found }
        let texture = SKTexture(image: make())
        cache[key] = texture
        return texture
    }

    static func render(_ size: CGSize, scale: CGFloat = 0, _ draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        if scale > 0 { format.scale = scale }
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { draw($0.cgContext) }
    }

    static func color(_ hex: String, _ alpha: CGFloat = 1) -> CGColor { return RGB.color(hex, alpha) }

    // MARK: Particles

    /// Broth drop: dark rim, colour, white shine. 16 points, scaled by the particle.
    static func drop(_ hex: String) -> SKTexture {
        return cached("drop" + hex) {
            render(CGSize(width: 16, height: 16)) { c in
                c.setFillColor(red: 60 / 255, green: 12 / 255, blue: 6 / 255, alpha: 0.45)
                c.fillEllipse(in: CGRect(x: 0, y: 0, width: 16, height: 16))
                c.setFillColor(color(hex))
                c.fillEllipse(in: CGRect(x: 1.5, y: 1.5, width: 13, height: 13))
                c.setFillColor(gray: 1, alpha: 0.75)
                c.fillEllipse(in: CGRect(x: 5, y: 3.6, width: 4, height: 4))
            }
        }
    }

    static var star: SKTexture {
        return cached("star") {
            render(CGSize(width: 32, height: 32)) { c in
                func starPath(_ r: CGFloat) -> CGPath {
                    let p = CGMutablePath()
                    for k in 0..<10 {
                        let a = CGFloat(k) * .pi / 5
                        let q = k % 2 == 1 ? r * 0.48 : r
                        let pt = CGPoint(x: 16 + sin(a) * q, y: 16 - cos(a) * q)
                        if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                    }
                    p.closeSubpath()
                    return p
                }
                c.setFillColor(color("#8A4A00"))
                c.addPath(starPath(15))
                c.fillPath()
                c.setFillColor(color("#FFE04A"))
                c.addPath(starPath(12))
                c.fillPath()
            }
        }
    }

    static var shard: SKTexture {
        return cached("shard") {
            render(CGSize(width: 24, height: 24)) { c in
                for (hex, q) in [("#FFFFFF", CGFloat(1)), ("#9FDCF7", 0.6)] {
                    c.setFillColor(color(hex, hex == "#FFFFFF" ? 0.95 : 1))
                    let r: CGFloat = 11
                    c.move(to: CGPoint(x: 12 - r * q, y: 12 + r * 0.4 * q))
                    c.addLine(to: CGPoint(x: 12, y: 12 - r * q))
                    c.addLine(to: CGPoint(x: 12 + r * 0.8 * q, y: 12 + r * 0.5 * q))
                    c.closePath()
                    c.fillPath()
                }
            }
        }
    }

    /// Soft white puff: steam and smoke.
    static var puff: SKTexture {
        return cached("puff") {
            render(CGSize(width: 128, height: 128), scale: 1) { c in
                let colors = [color("#FFFAF0", 0.55), color("#FFFAF0", 0.22), color("#FFFAF0", 0)] as CFArray
                if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.5, 1]) {
                    c.drawRadialGradient(g, startCenter: CGPoint(x: 64, y: 64), startRadius: 4, endCenter: CGPoint(x: 64, y: 64), endRadius: 62, options: [])
                }
            }
        }
    }

    /// A little noodle for the confetti: dark edge, colour, white shine.
    static func confetti(_ hex: String) -> SKTexture {
        return cached("conf" + hex) {
            render(CGSize(width: 40, height: 20)) { c in
                c.setLineCap(.round)
                let darker = RGB.mix(hex, "#30101A", 0.45)
                for (col, lw) in [(color(darker), CGFloat(7)), (color(hex), 5), (CGColor(gray: 1, alpha: 0.65), 1.4)] {
                    c.setStrokeColor(col)
                    c.setLineWidth(lw)
                    c.move(to: CGPoint(x: 5, y: 10))
                    c.addCurve(to: CGPoint(x: 35, y: 10), control1: CGPoint(x: 14, y: 2), control2: CGPoint(x: 26, y: 18))
                    c.strokePath()
                }
            }
        }
    }

    static var softEllipse: SKTexture {
        return cached("ellipse") {
            render(CGSize(width: 64, height: 64)) { c in
                c.setFillColor(gray: 1, alpha: 1)
                c.fillEllipse(in: CGRect(x: 0, y: 0, width: 64, height: 64))
            }
        }
    }

    // MARK: Guide

    static func guideDot(_ hex: String) -> SKTexture {
        return cached("dot" + hex) {
            render(CGSize(width: 30, height: 30)) { c in
                c.setFillColor(red: 30 / 255, green: 4 / 255, blue: 20 / 255, alpha: 0.6)
                c.fillEllipse(in: CGRect(x: 0, y: 0, width: 30, height: 30))
                c.setFillColor(color(hex))
                let r: CGFloat = 15 * 0.085 / 0.125
                c.fillEllipse(in: CGRect(x: 15 - r, y: 15 - r, width: r * 2, height: r * 2))
            }
        }
    }

    /// Arrow (pointing right) or cross, 0.6 cells drawn on 60 points.
    static func guideTip(_ hex: String, cross: Bool) -> SKTexture {
        return cached("tip\(hex)\(cross)") {
            render(CGSize(width: 60, height: 60)) { c in
                c.translateBy(x: 30, y: 30)
                c.scaleBy(x: 100, y: 100)
                c.setLineCap(.round)
                c.setLineJoin(.round)
                for (col, lw) in [(CGColor(srgbRed: 30 / 255, green: 4 / 255, blue: 20 / 255, alpha: 0.65), CGFloat(0.26)), (color(hex), 0.14)] {
                    c.setStrokeColor(col)
                    c.setLineWidth(lw)
                    if cross {
                        c.move(to: CGPoint(x: -0.13, y: -0.15))
                        c.addLine(to: CGPoint(x: 0.13, y: 0.15))
                        c.move(to: CGPoint(x: 0.13, y: -0.15))
                        c.addLine(to: CGPoint(x: -0.13, y: 0.15))
                    } else {
                        c.move(to: CGPoint(x: -0.12, y: -0.2))
                        c.addLine(to: CGPoint(x: 0.1, y: 0))
                        c.addLine(to: CGPoint(x: -0.12, y: 0.2))
                    }
                    c.strokePath()
                }
            }
        }
    }

    // MARK: Board pieces

    /// Chive ribbon round two tied noodles (knot() in play.js). Centre of the picture = the knot; angle 0 = along x.
    static func knot(cell: CGFloat) -> SKTexture {
        return cached("knot\(cell)") {
            render(CGSize(width: 2 * cell, height: 1.4 * cell)) { c in
                c.translateBy(x: cell, y: 0.7 * cell)
                c.scaleBy(x: cell, y: cell)
                c.setLineCap(.round)
                for (hex, w, o) in [("#1D4A10", CGFloat(0.30), CGFloat(0)), ("#4FA52C", 0.22, 0), ("#A5E36A", 0.07, -0.05)] {
                    c.setStrokeColor(color(hex))
                    c.setLineWidth(w)
                    c.move(to: CGPoint(x: -0.86, y: o))
                    c.addQuadCurve(to: CGPoint(x: 0.86, y: o), control: CGPoint(x: 0, y: -0.10 + o))
                    c.strokePath()
                }
                for s in [CGFloat(-1), 1] {
                    for (hex, w) in [("#1D4A10", CGFloat(0.19)), ("#6CC93A", 0.11)] {
                        c.setStrokeColor(color(hex))
                        c.setLineWidth(w)
                        c.move(to: .zero)
                        c.addCurve(to: CGPoint(x: 0.30, y: 0.18 * s), control1: CGPoint(x: 0.05 * s, y: 0.42 * s), control2: CGPoint(x: 0.42, y: 0.52 * s))
                        c.addQuadCurve(to: .zero, control: CGPoint(x: 0.18, y: 0.02 * s))
                        c.strokePath()
                    }
                }
                for (col, r, o) in [(color("#1D4A10"), CGFloat(0.19), CGFloat(0)), (color("#86DC4A"), 0.135, -0.02), (CGColor(gray: 1, alpha: 0.75), 0.04, -0.06)] {
                    c.setFillColor(col)
                    c.fillEllipse(in: CGRect(x: o - r, y: o - r, width: r * 2, height: r * 2))
                }
            }
        }
    }

    /// Ice or pepper counter (badge() in play.js), painted at `unit` points per cell. The anchor is the badge centre.
    static func badge(text: String, hot: Bool, unit: CGFloat) -> (image: UIImage, anchor: CGPoint) {
        let w: CGFloat = 1.3, h: CGFloat = 1.8, cy: CGFloat = 1.05
        let image = render(CGSize(width: w * unit, height: h * unit)) { c in
            c.saveGState()
            c.translateBy(x: w / 2 * unit, y: cy * unit)
            c.scaleBy(x: unit, y: unit)
            let r: CGFloat = 0.40
            let cols = hot ? ["#7A1206", "#FF7A1A", "#FFE08A"] : ["#1B5F93", "#5FBDF0", "#D9F4FF"]
            func dot(_ col: CGColor, _ radius: CGFloat, _ x: CGFloat, _ y: CGFloat) {
                c.setFillColor(col)
                c.fillEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
            }
            dot(CGColor(srgbRed: 20 / 255, green: 4 / 255, blue: 20 / 255, alpha: 0.35), r + 0.03, 0.03, 0.07)
            if !hot {
                c.setLineCap(.round)
                for (col, lw) in [(color(cols[0]), CGFloat(0.13)), (CGColor(gray: 1, alpha: 1), 0.06)] {
                    c.setStrokeColor(col)
                    c.setLineWidth(lw)
                    for k in 0..<6 {
                        let a = CGFloat(k) * .pi / 3 + .pi / 6
                        c.move(to: CGPoint(x: cos(a) * r, y: sin(a) * r))
                        c.addLine(to: CGPoint(x: cos(a) * (r + 0.15), y: sin(a) * (r + 0.15)))
                    }
                    c.strokePath()
                }
            }
            dot(color(cols[0]), r + 0.03, 0, 0)
            dot(color(cols[1]), r - 0.03, 0, 0)
            dot(color(cols[2]), r - 0.10, -0.03, -0.04)
            if hot {
                for (hex, k) in [("#7A1206", CGFloat(1.25)), ("#FF5A1A", 1), ("#FFD24A", 0.5)] {
                    c.saveGState()
                    c.translateBy(x: 0, y: -r - 0.06)
                    c.scaleBy(x: k, y: k)
                    c.setFillColor(color(hex))
                    c.move(to: CGPoint(x: 0, y: -0.28))
                    c.addCurve(to: CGPoint(x: 0, y: 0.14), control1: CGPoint(x: 0.26, y: -0.02), control2: CGPoint(x: 0.20, y: 0.14))
                    c.addCurve(to: CGPoint(x: 0, y: -0.28), control1: CGPoint(x: -0.20, y: 0.14), control2: CGPoint(x: -0.22, y: -0.04))
                    c.fillPath()
                    c.restoreGState()
                }
            }
            c.restoreGState()
            let font = displayFont(0.52 * unit)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor(cgColor: color(hot ? "#6B0F04" : "#0D3F68"))
            ]
            let string = NSAttributedString(string: text, attributes: attributes)
            let size = string.size()
            string.draw(at: CGPoint(x: w / 2 * unit - size.width / 2, y: (cy + 0.03) * unit - size.height / 2))
        }
        return (image, CGPoint(x: 0.5, y: 1 - cy / h))
    }

    static func displayFont(_ size: CGFloat) -> UIFont {
        if let name = FontRegistry.postScriptName(file: "dynapuff-700"), let font = UIFont(name: name, size: size) { return font }
        return UIFont.systemFont(ofSize: size, weight: .heavy)
    }

    /// A combo word: dark outline, white outline, coloured fill (texts() in play.js).
    static func word(_ text: String, size: CGFloat, color hex: String) -> UIImage {
        let font = displayFont(size)
        let plain = NSAttributedString(string: text, attributes: [.font: font])
        let bounds = plain.size()
        let pad = size * 0.4
        return render(CGSize(width: bounds.width + pad * 2, height: bounds.height + pad * 2)) { _ in
            let at = CGPoint(x: pad, y: pad)
            let back = NSAttributedString(string: text, attributes: [
                .font: font, .strokeColor: UIColor(cgColor: color("#4A1024")), .strokeWidth: 36.0
            ])
            back.draw(at: CGPoint(x: at.x, y: at.y + 2))
            let rim = NSAttributedString(string: text, attributes: [
                .font: font, .strokeColor: UIColor.white, .strokeWidth: 20.0
            ])
            rim.draw(at: at)
            let fill = NSAttributedString(string: text, attributes: [
                .font: font, .foregroundColor: UIColor(cgColor: color(hex))
            ])
            fill.draw(at: at)
        }
    }

    /// The soft dark shadow under a lid tray.
    static func roundedShadow(width: CGFloat, height: CGFloat, cell: CGFloat) -> SKTexture {
        return cached("lidshadow\(width)x\(height)@\(cell)") {
            render(CGSize(width: width * cell, height: height * cell)) { c in
                c.setFillColor(red: 20 / 255, green: 4 / 255, blue: 10 / 255, alpha: 0.40)
                c.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: width * cell, height: height * cell),
                                 cornerWidth: min(0.7 * cell, width * cell / 2), cornerHeight: min(0.7 * cell, height * cell / 2), transform: nil))
                c.fillPath()
            }
        }
    }

    /// The silver tray under a cloche (lids() in play.js).
    static func lidTray(width ww: CGFloat, height hh: CGFloat, cell: CGFloat) -> SKTexture {
        return cached("tray\(ww)x\(hh)@\(cell)") {
            render(CGSize(width: ww * cell, height: hh * cell)) { c in
                c.translateBy(x: ww / 2 * cell, y: hh / 2 * cell)
                c.scaleBy(x: cell, y: cell)
                func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath {
                    let radius = min(r, w / 2, h / 2)
                    return CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: radius, cornerHeight: radius, transform: nil)
                }
                c.setFillColor(color("#4A5478"))
                c.addPath(box(-ww / 2 + 0.02, -hh / 2 + 0.02, ww - 0.04, hh - 0.04, 0.72))
                c.fillPath()
                c.saveGState()
                c.addPath(box(-ww / 2 + 0.08, -hh / 2 + 0.07, ww - 0.16, hh - 0.17, 0.66))
                c.clip()
                let colors = [color("#FFFFFF"), color("#B9C4DC"), color("#EEF3FF"), color("#7F8BB0")] as CFArray
                if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.4, 0.6, 1]) {
                    c.drawLinearGradient(g, start: CGPoint(x: -ww / 2, y: -hh / 2), end: CGPoint(x: ww / 2, y: hh / 2), options: [])
                }
                c.restoreGState()
                c.setStrokeColor(color("#D99A24"))
                c.setLineWidth(0.06)
                c.addPath(box(-ww / 2 + 0.20, -hh / 2 + 0.19, ww - 0.40, hh - 0.41, 0.55))
                c.strokePath()
            }
        }
    }

    // MARK: Table

    private static let tables = ["table_tile_1_lantern-ramen", "table_tile_2_trattoria", "table_tile_3_pho-garden",
                                 "table_tile_4_beach-udon-bar", "table_tile_5_zero-g", "table_tile_6_royal-banquet"]
    /// LIGHT in scenes.js: soft-light glow colour and strength, then the dark round the edges.
    private static let lights: [(String, CGFloat, CGFloat)] = [
        ("#FFB35A", 0.55, 0.50), ("#FFE6A0", 0.45, 0.20), ("#FDFFC0", 0.50, 0.30),
        ("#FFFFFF", 0.40, 0.25), ("#8A6BFF", 0.5, 0.55), ("#FFC86A", 0.50, 0.50)
    ]

    /// The table of a place under the bowl: the tile repeats every 480 points down, full width; light on top (play() in scenes.js).
    static func table(world: Int, size: CGSize) -> UIImage {
        let index = max(0, min(5, world - 1))
        let tile = UIImage(named: tables[index])
        let light = lights[index]
        return render(size, scale: 2) { c in
            c.setFillColor(color("#4A2A1C"))
            c.fill(CGRect(origin: .zero, size: size))
            if let tile = tile {
                var y: CGFloat = 0
                while y < size.height {
                    tile.draw(in: CGRect(x: 0, y: y, width: size.width, height: 480.5))
                    y += 480
                }
            }
            let w = size.width, h = size.height
            let space = CGColorSpaceCreateDeviceRGB()
            c.saveGState()
            c.setBlendMode(.softLight)
            let glow = [color(light.0, light.1), color(light.0, 0)] as CFArray
            if let g = CGGradient(colorsSpace: space, colors: glow, locations: [0, 1]) {
                c.drawRadialGradient(g, startCenter: CGPoint(x: w * 0.5, y: h * 0.38), startRadius: 0,
                                     endCenter: CGPoint(x: w * 0.5, y: h * 0.38), endRadius: max(w, h) * 0.62, options: [])
            }
            c.restoreGState()
            let dark = [CGColor(srgbRed: 20 / 255, green: 2 / 255, blue: 20 / 255, alpha: 0),
                        CGColor(srgbRed: 20 / 255, green: 2 / 255, blue: 20 / 255, alpha: light.2)] as CFArray
            if let g = CGGradient(colorsSpace: space, colors: dark, locations: [0, 1]) {
                c.drawRadialGradient(g, startCenter: CGPoint(x: w / 2, y: h * 0.42), startRadius: w * 0.30,
                                     endCenter: CGPoint(x: w / 2, y: h * 0.46), endRadius: h * 0.78, options: [.drawsAfterEndLocation])
            }
        }
    }
}
