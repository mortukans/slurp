import UIKit

/// Where everything is, for the scene. Cell units are y down with (0,0) = top left corner of cell 0, like the engine.
struct BowlGeometry {
    /// Points per cell the images were painted at.
    let cellSize: CGFloat
    /// Empty space round the board in the images, in cells (`pad` in bowl.js: rim + 1.1).
    let pad: CGFloat
    /// Rim width in cells (`S.rim` in play.js). A noodle flies `rays + 1 + rimCells` cells before it leaves the bowl.
    let rimCells: CGFloat
    /// Size of `full` / `empty` / `innerMask` in points.
    let imageSize: CGSize
    /// Top left corner of cell 0 inside the images, in points, y down.
    let boardOrigin: CGPoint
    /// The w x h cell grid inside the images, in points, y down.
    let boardRect: CGRect
    /// Bounding box of the smooth outline, in cells (Bowl.bounds() in bowl.js). Fit the board with this.
    let outlineBounds: CGRect
    /// The smooth outline, in cells.
    let outline: [CGPoint]
    /// Outer edge of the rim (offset rim + 0.13), in cells; the `rimPts` of bowl.js.
    let rimPoints: [CGPoint]
    /// Outer edge of the rim as a path, in cells.
    let rimPath: CGPath
    /// The inside of the bowl (broth / painting area), in cells. The drain and the shine are clipped to it.
    let innerPath: CGPath
    /// The broth drains from here (board centre), in cells.
    let drainCenter: CGPoint
    /// Radius the drain circle grows to, in cells: hypot(w, h) * 0.66.
    let drainRadius: CGFloat

    /// A cell point (y down) as a point in the images (y down).
    func imagePoint(_ cellPoint: CGPoint) -> CGPoint {
        return CGPoint(x: boardOrigin.x + cellPoint.x * cellSize, y: boardOrigin.y + cellPoint.y * cellSize)
    }
}

/// Both faces of one bowl plus the geometry.
struct BowlImages {
    /// Rim + broth with oil and spring onions. Shown while playing.
    let full: UIImage
    /// Rim + glaze + painting. Shown after the drain.
    let empty: UIImage
    /// White inside of the bowl on transparent, same frame as `full`, painted at scale 1. Mask for SKCropNode.
    let innerMask: UIImage
    let geometry: BowlGeometry
}

/// Port of Bowl.build() in bowl.js. Pure functions, safe to call off the main thread (only UIGraphicsImageRenderer
/// and Core Graphics). Paint once when a level loads, then make SKTextures; never per frame.
enum BowlPainter {
    enum Face { case full, empty }

    /// Paints both faces.
    /// - Parameters:
    ///   - cellSize: points per cell (`S.cell` in play.js).
    ///   - rimWidth: rim width in points (13.5, or 11.5 on small boards, as in play.js place()).
    ///   - style: rim style; `BowlStyle.auto(world:)` when the player chose "auto".
    ///   - world: 1...6, picks the broth.
    ///   - painting: picture index (`level.picture`), 0...29.
    ///   - scale: screen scale (view.contentScaleFactor). Pass it in; do not read UIScreen off the main thread.
    static func render(board: BowlBoard, cellSize: CGFloat, rimWidth: CGFloat, style: BowlStyle, world: Int,
                       painting: Int, scale: CGFloat, paintingSource: BowlPaintings.Source = .vector) -> BowlImages {
        let plan = Plan(board: board, cellSize: cellSize, rimCells: rimWidth / cellSize)
        let full = plan.image(scale: scale) { paint($0, plan, style, BowlBroth.of(world: world), .full, painting, paintingSource) }
        let empty = plan.image(scale: scale) { paint($0, plan, style, BowlBroth.of(world: world), .empty, painting, paintingSource) }
        let mask = plan.image(scale: 1) { c in
            c.setFillColor(gray: 1, alpha: 1)
            c.addPath(plan.inner)
            c.fillPath()
        }
        return BowlImages(full: full, empty: empty, innerMask: mask, geometry: plan.geometry)
    }

    /// One face only (e.g. the empty bowl for the win panel).
    static func render(board: BowlBoard, cellSize: CGFloat, rimWidth: CGFloat, style: BowlStyle, world: Int,
                       painting: Int, face: Face, scale: CGFloat, paintingSource: BowlPaintings.Source = .vector) -> UIImage {
        let plan = Plan(board: board, cellSize: cellSize, rimCells: rimWidth / cellSize)
        return plan.image(scale: scale) { paint($0, plan, style, BowlBroth.of(world: world), face, painting, paintingSource) }
    }

    /// bowlImg() in app.js: the 5 x 5 round plate centred in a square of `side` points. Used for rim tiles,
    /// the rim shop and the win panel ("Licked clean!").
    static func plate(side: CGFloat, style: BowlStyle, world: Int = 1, painting: Int = 0, face: Face,
                      scale: CGFloat, paintingSource: BowlPaintings.Source = .vector) -> UIImage {
        let index = BowlStyle.all.firstIndex(of: style) ?? 0
        let cell = side / (5 * 1.13 + 2 * 0.95 + 0.1)
        let src = render(board: .plate(id: index + 1), cellSize: cell, rimWidth: 0.74 * cell, style: style, world: world,
                         painting: painting, face: face, scale: scale, paintingSource: paintingSource)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            src.draw(at: CGPoint(x: (side - src.size.width) / 2, y: (side - src.size.height) / 2))
        }
    }

    /// play.js place(): fits the board into `area` (points, y down). Returns points per cell and the top left
    /// corner of cell 0 in the same y-down space. Board width is measured on the smooth outline, not the grid.
    static func fit(board: BowlBoard, in area: CGRect, rimWidth: CGFloat, maxCell: CGFloat = 66) -> (cellSize: CGFloat, origin: CGPoint) {
        let b = BowlOutline.bounds(board)
        let aw = area.width - 14 - rimWidth * 2, ah = area.height - rimWidth * 2.5
        let cell = max(1, min(aw / b.width, ah / b.height, maxCell))
        let ox = area.midX - b.midX * cell
        let oy = area.minY + rimWidth + (ah - b.height * cell) / 2 - b.minY * cell
        return (cell, CGPoint(x: ox, y: oy))
    }

    // MARK: Layout of one bowl

    /// Everything that depends on the board shape only, computed once for both faces.
    struct Plan {
        let board: BowlBoard
        let cell: CGFloat
        let rim: CGFloat
        let pad: CGFloat
        let size: CGSize
        let O: [CGPoint]
        let inner: CGPath      // in points, for the mask
        let inn: CGPath        // cells
        let rimP: CGPath
        let r1: CGPath
        let lip: CGPath
        let mid: [CGPoint]
        let highlight: [CGPoint]
        let rimPoints: [CGPoint]

        init(board: BowlBoard, cellSize: CGFloat, rimCells: CGFloat) {
            self.board = board
            cell = cellSize
            rim = rimCells
            pad = rimCells * 1.0 + 1.1
            size = CGSize(width: ((CGFloat(board.w) + 2 * pad) * cellSize).rounded(.up),
                          height: ((CGFloat(board.h) + 2 * pad) * cellSize).rounded(.up))
            O = BowlOutline.outline(board)
            inn = BowlOutline.path(BowlOutline.offset(O, 0.13))
            rimPoints = BowlOutline.offset(O, rim + 0.13)
            rimP = BowlOutline.path(rimPoints)
            r1 = BowlOutline.path(BowlOutline.offset(O, rim * 0.94 + 0.13))
            lip = BowlOutline.path(BowlOutline.offset(O, 0.13 + rim * 0.16))
            mid = BowlOutline.offset(O, rim * 0.52 + 0.13)
            highlight = BowlOutline.offset(O, rim * 0.70 + 0.13)
            var t = CGAffineTransform(scaleX: cellSize, y: cellSize).translatedBy(x: pad, y: pad)
            inner = inn.copy(using: &t) ?? inn
        }

        var geometry: BowlGeometry {
            let o = CGPoint(x: pad * cell, y: pad * cell)
            let w = CGFloat(board.w), h = CGFloat(board.h)
            return BowlGeometry(
                cellSize: cell, pad: pad, rimCells: rim, imageSize: size, boardOrigin: o,
                boardRect: CGRect(x: o.x, y: o.y, width: w * cell, height: h * cell),
                outlineBounds: BowlOutline.bounds(of: O), outline: O, rimPoints: rimPoints, rimPath: rimP,
                innerPath: inn, drainCenter: CGPoint(x: w / 2, y: h / 2), drainRadius: (w * w + h * h).squareRoot() * 0.66)
        }

        /// A transparent canvas of the bowl's size, in points, y down. `paint` switches to cell units itself.
        func image(scale: CGFloat, _ draw: (CGContext) -> Void) -> UIImage {
            let format = UIGraphicsImageRendererFormat()
            format.scale = scale
            format.opaque = false
            return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
                ctx.cgContext.saveGState()
                draw(ctx.cgContext)
                ctx.cgContext.restoreGState()
            }
        }
    }
}
