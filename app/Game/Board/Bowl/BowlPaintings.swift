import UIKit

/// The paintings on the bottom of the bowls (pictures.js). One per 10 levels, 30 in all.
///
/// The vector data (BowlPaintingData.swift) is drawn in the four inks of the rim style, as the prototype does, so the
/// same painting is red in Lantern Red and blue in Nonna Blue (10_win.png). The bitmaps in Assets.xcassets/Paintings
/// are the same 30 pictures pre-rendered in the Lantern Red inks only; `Source.bitmap` uses them (for album tiles, say)
/// and falls back to the vectors when an image is missing.
enum BowlPaintings {
    enum Ink { case I, A, S, C }
    enum Source { case vector, bitmap }

    struct Layer {
        let fill: Bool
        let ink: Ink
        let width: CGFloat
        /// Absolute commands only: "M x y", "L x y", "Q x1 y1 x y", "C x1 y1 x2 y2 x y", "Z".
        let path: String
    }

    struct Painting {
        let name: String
        /// Image set in Assets.xcassets/Paintings.
        let asset: String
        /// Some pictures bring their own accent colour (Big Lemon, Big Sun).
        let accent: String?
        let layers: [Layer]
    }

    static var count: Int { return all.count }

    /// Paths parsed once; CGPath is immutable, so this is safe to read from any thread.
    private static let paths: [[CGPath]] = BowlPaintings.all.map { p in p.layers.map { BowlPaintings.parse($0.path) } }

    static func painting(_ index: Int) -> Painting {
        return all[((index % all.count) + all.count) % all.count]
    }

    /// Draws painting `index` centred on `center`, `size` wide (the -100...100 box), in the given inks.
    /// Pictures.draw() in pictures.js.
    static func draw(_ c: CGContext, index: Int, center: CGPoint, size: CGFloat, inks: BowlStyle.Inks, source: Source = .vector) {
        let i = ((index % all.count) + all.count) % all.count
        let p = all[i]
        if source == .bitmap, let image = UIImage(named: p.asset), let cg = image.cgImage {
            c.saveGState()
            // UIGraphicsImageRenderer contexts are y down; CGContext.draw(image) expects y up.
            c.translateBy(x: center.x - size / 2, y: center.y + size / 2)
            c.scaleBy(x: 1, y: -1)
            c.draw(cg, in: CGRect(x: 0, y: 0, width: size, height: size))
            c.restoreGState()
            return
        }
        c.saveGState()
        c.translateBy(x: center.x, y: center.y)
        c.scaleBy(x: size / 200, y: size / 200)
        c.setLineCap(.round)
        c.setLineJoin(.round)
        for (k, layer) in p.layers.enumerated() {
            let hex: String
            switch layer.ink {
            case .I: hex = inks.I
            case .A: hex = p.accent ?? inks.A
            case .S: hex = inks.S
            case .C: hex = inks.C
            }
            c.addPath(paths[i][k])
            if layer.fill {
                c.setFillColor(BowlColor.cg(hex))
                c.fillPath()
            } else {
                c.setStrokeColor(BowlColor.cg(hex))
                c.setLineWidth(layer.width)
                c.strokePath()
            }
        }
        c.restoreGState()
    }

    /// One painting on its own, e.g. for the album. Transparent background.
    static func image(index: Int, side: CGFloat, inks: BowlStyle.Inks = BowlStyle.all[0].painting, scale: CGFloat = 2) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { ctx in
            draw(ctx.cgContext, index: index, center: CGPoint(x: side / 2, y: side / 2), size: side, inks: inks)
        }
    }

    /// Parser for the generated absolute command strings.
    static func parse(_ d: String) -> CGPath {
        let p = CGMutablePath()
        let parts = d.split(separator: " ")
        var i = 0
        func num() -> CGFloat {
            guard i < parts.count, let v = Double(parts[i]) else { i += 1; return 0 }
            i += 1
            return CGFloat(v)
        }
        func pt() -> CGPoint {
            let x = num()
            return CGPoint(x: x, y: num())
        }
        while i < parts.count {
            let cmd = parts[i]
            i += 1
            switch cmd {
            case "M": p.move(to: pt())
            case "L": p.addLine(to: pt())
            case "Q":
                let c1 = pt()
                p.addQuadCurve(to: pt(), control: c1)
            case "C":
                let c1 = pt(), c2 = pt()
                p.addCurve(to: pt(), control1: c1, control2: c2)
            case "Z": p.closeSubpath()
            default: break
            }
        }
        return p
    }
}
