import SpriteKit
import UIKit

/// C01-24: the bowl (full and empty picture, the most expensive part of `rebuild`) painted off the main thread
/// before the scene is shown. `rebuild()` uses it when size, rim, style, painting and scale are the same, and paints
/// on the main thread as before otherwise (a later resize, a rim change).
struct PrepaintedBowl {
    let key: String
    let images: BowlImages
}

extension SlurpBoardScene {
    /// The same fit and rim width as `rebuild()`, so the key matches.
    static func bowlPaintKey(level: SlurpLevel, size: CGSize, style: BowlStyle, painting: Int, scale: CGFloat) -> (key: String, board: BowlBoard, cell: CGFloat, rim: CGFloat)? {
        guard size.width > 20, size.height > 20 else { return nil }
        let board = BowlBoard(level: level)
        let rim: CGFloat = size.height < 480 ? 11.5 : 13.5
        let fit = BowlPainter.fit(board: board, in: CGRect(origin: .zero, size: size), rimWidth: rim)
        guard fit.cellSize > 4 else { return nil }
        return ("\(fit.cellSize)|\(rim)|\(style.id)|\(scale)|\(painting)", board, fit.cellSize, rim)
    }

    /// Safe to call off the main thread: CoreGraphics into UIGraphicsImageRenderer only.
    static func prepaintBowl(level: SlurpLevel, world: Int, style: BowlStyle, painting: Int, size: CGSize, scale: CGFloat) -> PrepaintedBowl? {
        guard let plan = bowlPaintKey(level: level, size: size, style: style, painting: painting, scale: scale) else { return nil }
        let images = BowlPainter.render(board: plan.board, cellSize: plan.cell, rimWidth: plan.rim, style: style, world: world,
                                        painting: painting, scale: scale)
        return PrepaintedBowl(key: plan.key, images: images)
    }
}
