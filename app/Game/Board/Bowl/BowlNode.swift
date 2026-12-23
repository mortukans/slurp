import SpriteKit
import UIKit

/// The bowl in the scene: one sprite with the full face, and the drain to the empty face (drain() in play.js).
/// No SKShapeNode, nothing drawn per frame: the drain is a cropped sprite whose round mask grows, the shine is one
/// small sprite that slides across.
///
/// Put it at the top left corner of cell 0 in scene points (`origin` in SlurpBoardScene); the images are anchored there.
final class BowlNode: SKNode {
    let geometry: BowlGeometry
    private let fullTexture: SKTexture
    private let emptyTexture: SKTexture
    private let innerMaskTexture: SKTexture
    private let face: SKSpriteNode
    private var drainCrop: SKCropNode?
    private var innerCrop: SKCropNode?
    private(set) var isEmpty = false

    private static let drainKey = "bowl.drain"
    private static let shineKey = "bowl.shine"

    /// Textures are made here; call on the main thread with images painted elsewhere.
    init(images: BowlImages) {
        let full = SKTexture(image: images.full)
        geometry = images.geometry
        fullTexture = full
        emptyTexture = SKTexture(image: images.empty)
        innerMaskTexture = SKTexture(image: images.innerMask)
        face = BowlNode.sprite(full, images.geometry)
        super.init()
        addChild(face)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("Create the bowl in code")
    }

    /// A sprite of the whole bowl image, placed so that this node's (0,0) is the top left corner of cell 0.
    private static func sprite(_ texture: SKTexture, _ g: BowlGeometry) -> SKSpriteNode {
        let node = SKSpriteNode(texture: texture, size: g.imageSize)
        node.anchorPoint = CGPoint(x: g.boardOrigin.x / g.imageSize.width, y: 1 - g.boardOrigin.y / g.imageSize.height)
        node.position = .zero
        return node
    }

    /// Cell point (y down) to a point in this node (y up).
    func nodePoint(_ cellPoint: CGPoint) -> CGPoint {
        return CGPoint(x: cellPoint.x * geometry.cellSize, y: -cellPoint.y * geometry.cellSize)
    }

    /// Back to the full bowl (retry, revive after a reset).
    func showFull() {
        removeAction(forKey: BowlNode.drainKey)
        drainCrop?.removeFromParent()
        innerCrop?.removeFromParent()
        drainCrop = nil
        innerCrop = nil
        face.texture = fullTexture
        isEmpty = false
    }

    /// The empty bowl at once (reduced motion, or coming back to a won board).
    func showEmpty(shine: Bool = true) {
        showFull()
        face.texture = emptyTexture
        isEmpty = true
        if shine { startShine() }
    }

    /// Reduce Motion: the empty face fades in over the full one, no shine.
    func fadeToEmpty(duration: TimeInterval = 0.3, completion: (() -> Void)? = nil) {
        showFull()
        let top = BowlNode.sprite(emptyTexture, geometry)
        top.alpha = 0
        top.zPosition = 1
        addChild(top)
        top.run(.sequence([.fadeIn(withDuration: duration), .run { [weak self] in
            guard let self = self else { return }
            self.face.texture = self.emptyTexture
            self.isEmpty = true
            top.removeFromParent()
            completion?()
        }]), withKey: BowlNode.drainKey)
    }

    /// The broth runs out from the middle and the painting appears: a wobbly circle grows from the board centre to
    /// hypot(w, h) * 0.66 cells with ease in-out, with a dark and a cream edge, clipped to the inside of the bowl.
    /// Then a soft white shine sweeps over the painting every 1.5 s.
    func drain(duration: TimeInterval = BowlTokens.drainSeconds, shine: Bool = true, completion: (() -> Void)? = nil) {
        showFull()
        let g = geometry
        let cell = g.cellSize
        let center = nodePoint(g.drainCenter)
        let maxRadius = g.drainRadius * cell

        // the empty face, cropped to the growing disc
        let disc = SKSpriteNode(texture: BowlNode.discTexture, size: CGSize(width: 2.12, height: 2.12))
        disc.position = center
        disc.setScale(0.001)
        let crop = SKCropNode()
        crop.maskNode = disc
        crop.addChild(BowlNode.sprite(emptyTexture, g))
        crop.zPosition = 1
        addChild(crop)
        drainCrop = crop

        // the edge of the broth, clipped to the inside of the bowl
        let ringRadius = maxRadius * 0.6
        let ring = SKSpriteNode(texture: BowlNode.ringTexture(radius: ringRadius, cell: cell))
        ring.position = center
        ring.setScale(0.001)
        let inner = innerCropNode()
        inner.addChild(ring)

        let grow = SKAction.customAction(withDuration: duration) { _, elapsed in
            let u = min(1, max(0, elapsed / CGFloat(duration)))
            let e = u < 0.5 ? 2 * u * u : 1 - pow(-2 * u + 2, 2) / 2
            let r = max(0.001, maxRadius * e)
            disc.setScale(r)
            ring.setScale(r / ringRadius)
            ring.alpha = u > 0.85 ? (1 - u) / 0.15 : 1
            // the bumps travel round the edge like sin(5a + t / 90) does in play.js
            disc.zRotation = 2.2 * elapsed
            ring.zRotation = 2.2 * elapsed
        }
        let done = SKAction.run { [weak self] in
            guard let self = self else { return }
            self.face.texture = self.emptyTexture
            self.isEmpty = true
            self.drainCrop?.removeFromParent()
            self.drainCrop = nil
            ring.removeFromParent()
            if shine { self.startShine() }
            completion?()
        }
        run(SKAction.sequence([grow, done]), withKey: BowlNode.drainKey)
    }

    private func innerCropNode() -> SKCropNode {
        if let crop = innerCrop { return crop }
        let crop = SKCropNode()
        crop.maskNode = BowlNode.sprite(innerMaskTexture, geometry)
        crop.zPosition = 2
        addChild(crop)
        innerCrop = crop
        return crop
    }

    /// Two white bars, tilted 0.35 rad, slide from x = -2 to w + 3 cells; alpha 0.32 * sin(pi * k). Every 1.5 s.
    private func startShine() {
        let g = geometry
        let cell = g.cellSize
        let w = g.boardRect.width / cell, h = g.boardRect.height / cell
        let bar = SKSpriteNode(texture: BowlNode.shineTexture(height: h + 9, cell: cell))
        bar.anchorPoint = CGPoint(x: 0.35 / 0.83, y: (h + 5) / (h + 9))
        bar.zRotation = -0.35
        bar.alpha = 0
        innerCropNode().addChild(bar)
        let x0 = -2 * cell, x1 = (w + 3) * cell
        let sweep = SKAction.customAction(withDuration: 1.5) { node, elapsed in
            let k = min(1, max(0, elapsed / 1.5))
            node.position = CGPoint(x: x0 + (x1 - x0) * k, y: 0)
            node.alpha = 0.32 * sin(k * .pi)
        }
        bar.run(SKAction.repeatForever(sweep), withKey: BowlNode.shineKey)
    }

    // MARK: Small textures, painted once

    /// Disc of radius 1 point when shown 2.12 points wide, with the five soft bumps of the prototype's wobbly drain edge.
    private static let discTexture: SKTexture = {
        let side: CGFloat = 256
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { ctx in
            ctx.cgContext.addPath(BowlNode.wobble(center: CGPoint(x: side / 2, y: side / 2), radius: side / 2 / 1.06))
            ctx.cgContext.setFillColor(gray: 1, alpha: 1)
            ctx.cgContext.fillPath()
        }
        return SKTexture(image: image)
    }()

    private static func wobble(center: CGPoint, radius: CGFloat) -> CGPath {
        let p = CGMutablePath()
        let pts = (0...60).map { k -> CGPoint in
            let a = CGFloat(k) / 60 * .pi * 2
            let r = radius * (1 + 0.06 * sin(a * 5))
            return CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r)
        }
        p.addLines(between: pts)
        p.closeSubpath()
        return p
    }

    /// The broth edge: 0.5 cell of rgba(60,10,10,.25) under 0.16 cell of rgba(255,240,200,.9).
    private static func ringTexture(radius: CGFloat, cell: CGFloat) -> SKTexture {
        let side = (radius * 1.06 + cell * 0.5) * 2
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { ctx in
            let c = ctx.cgContext
            let path = wobble(center: CGPoint(x: side / 2, y: side / 2), radius: radius)
            c.setLineJoin(.round)
            c.addPath(path)
            c.setStrokeColor(BowlColor.cg(60, 10, 10, 0.25))
            c.setLineWidth(cell * 0.5)
            c.strokePath()
            c.addPath(path)
            c.setStrokeColor(BowlColor.cg(255, 240, 200, 0.9))
            c.setLineWidth(cell * 0.16)
            c.strokePath()
        }
        return SKTexture(image: image)
    }

    /// fillRect(-.35, -4, .5, h + 9) and fillRect(.3, -4, .18, h + 9) in white; texture spans x -0.35...0.48 cells.
    private static func shineTexture(height: CGFloat, cell: CGFloat) -> SKTexture {
        let size = CGSize(width: 0.83 * cell, height: height * cell)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            ctx.cgContext.setFillColor(gray: 1, alpha: 1)
            ctx.cgContext.fill(CGRect(x: 0, y: 0, width: 0.5 * cell, height: size.height))
            ctx.cgContext.fill(CGRect(x: 0.65 * cell, y: 0, width: 0.18 * cell, height: size.height))
        }
        return SKTexture(image: image)
    }
}
