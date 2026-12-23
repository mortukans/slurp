import SpriteKit
import UIKit

extension SlurpBoardScene {
    enum GuideKind { case press, peek, hint }

    // MARK: Picking and pressing

    /// The nearest noodle within 0.72 cells, a little more when cells are small. Same numbers as pick() in play.js.
    func pick(_ point: CGPoint) -> Press? {
        let q = cellPoint(point)
        let w = engine.w
        var best = -1
        var bestEnd = 0
        var distance = 0.72 + max(0, (34 - cell * zoom) / 60)
        for i in 0..<engine.n where state.alive[i] == 1 && !live.contains(i) {
            let path = engine.level.noodles[i].path
            for k in 0..<path.count {
                let p = SlurpBoardScene.center(path[k], w)
                var d = max(abs(q.x - p.x), abs(q.y - p.y))
                if k == 0 { d -= 0.06 }
                if k < path.count - 1 {
                    let next = SlurpBoardScene.center(path[k + 1], w)
                    d = min(d, max(abs(q.x - (p.x + next.x) / 2), abs(q.y - (p.y + next.y) / 2)))
                }
                if d < distance {
                    distance = d
                    best = i
                    bestEnd = engine.level.noodles[i].isTwoHeaded && k * 2 >= path.count ? 1 : 0
                }
            }
        }
        return best < 0 ? nil : Press(noodle: best, end: bestEnd)
    }

    /// Finger down: the noodle (and its tied partner) grows to 113% with a white outline, mouth open, dotted way out.
    func setPress(_ new: Press?) {
        let old = press
        for node in pressNodes { node.removeFromParent() }
        pressNodes = []
        press = new
        if let o = old {
            refreshFace(o.noodle)
            let j = engine.activePartner(state, o.noodle)
            if j >= 0 { refreshFace(j) }
        }
        guard let p = new, state.alive[p.noodle] == 1, !live.contains(p.noodle), !engine.isCovered(state, p.noodle) else { return }
        var list = [p.noodle]
        let j = engine.activePartner(state, p.noodle)
        if j >= 0 { list.append(j) }
        let fadeIn = timing.press / 1000
        for i in list where noodleNodes[i] != nil {
            let thick = pose(i, thin: 1.13)
            let d = dough(i)
            let node = paint(box(of: thick, margin: 0.9)) { [self] c in
                c.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.95)
                c.addPath(thick.outline(grow: 0.07))
                c.fillPath()
                paintBody(c, i, thick, d)
            }
            node.zPosition = 10
            node.alpha = 0
            node.run(.fadeIn(withDuration: fadeIn))
            noodleLayer.addChild(node)
            pressNodes.append(node)
            refreshFace(i)
        }
        if showsGuide && !engine.isFrozen(state, p.noodle) {
            for e in engine.rays[p.noodle].indices {
                if let guide = makeGuide(p.noodle, end: e, kind: .press) { pressNodes.append(guide) }
            }
        }
    }

    // MARK: Guide line

    /// Dots along the way out with an arrow, or with a cross where something is in the way (guide() in play.js).
    func makeGuide(_ i: Int, end e: Int, kind: GuideKind) -> SKNode? {
        guard let p = poses[i] else { return nil }
        let noodle = engine.level.noodles[i]
        let dir = e == 1 ? (noodle.dir2 ?? noodle.dir) : noodle.dir
        let start = e == 1 ? p.points[0] : p.points[p.count - 1]
        let blocked = kind == .peek ? engine.blocker(state, i, end: e) : nil
        let length: CGFloat = blocked.map { CGFloat($0.steps) + 0.05 }
            ?? CGFloat(engine.rays[i][e].filter { engine.mask[$0] == 1 }.count)
        let reach = length + (blocked != nil ? 0.35 : 0.75)
        let color: String
        switch kind {
        case .hint: color = "#FFF29A"
        case .peek: color = blocked != nil ? "#FF6A5A" : "#9DFF7A"
        case .press: color = "#FFFFFF"
        }
        let container = SKNode()
        container.zPosition = kind == .hint ? 5 : 0
        let dotTexture = BoardArt.guideDot(color)
        let dotSide = 0.25 * cell
        let count = max(0, Int(((reach - 0.15 - 0.72) / 0.5).rounded(.up)) + 1)
        var dots: [SKSpriteNode] = []
        for _ in 0..<count {
            let dot = SKSpriteNode(texture: dotTexture, size: CGSize(width: dotSide, height: dotSide))
            container.addChild(dot)
            dots.append(dot)
        }
        let tip = SKSpriteNode(texture: BoardArt.guideTip(color, cross: blocked != nil), size: CGSize(width: 0.6 * cell, height: 0.6 * cell))
        tip.position = scenePoint(CGPoint(x: start.x + CGFloat(dir.dx) * reach, y: start.y + CGFloat(dir.dy) * reach))
        tip.zRotation = atan2(-CGFloat(dir.dy), CGFloat(dir.dx))
        container.addChild(tip)
        let place: (CGFloat) -> Void = { [weak self] offset in
            guard let self = self else { return }
            var k = 0.72 + offset
            for dot in dots {
                if k < reach - 0.15 {
                    dot.isHidden = false
                    dot.position = self.scenePoint(CGPoint(x: start.x + CGFloat(dir.dx) * k, y: start.y + CGFloat(dir.dy) * k))
                } else {
                    dot.isHidden = true
                }
                k += 0.5
            }
        }
        place(0.3)
        if !reduceMotion {
            container.run(.repeatForever(.customAction(withDuration: 0.13) { _, elapsed in
                place(elapsed / 0.13 * 0.5)
            }))
        }
        guideLayer.addChild(container)
        return container
    }

    // MARK: Zoom

    /// Two fingers zoom from 1x to 2.4x round the point between them (zoomAt() in play.js).
    func zoomBoard(at point: CGPoint, to value: CGFloat) {
        let z = Ease.clamp(value, 1, 2.4)
        let pos = board.position
        board.position = CGPoint(x: point.x - (point.x - pos.x) * z / zoom, y: point.y - (point.y - pos.y) * z / zoom)
        zoom = z
        board.setScale(z)
        clampView()
    }

    func clampView() {
        defer { onView?() }
        if zoom < 1.02 {
            zoom = 1
            board.setScale(1)
            board.position = .zero
            return
        }
        board.position = CGPoint(x: Ease.clamp(board.position.x, size.width * (1 - zoom), 0),
                                 y: Ease.clamp(board.position.y, size.height * (1 - zoom), 0))
    }

    // MARK: Hint and peek

    /// Glows on the best free noodle with a gold way out, until the next tap. False when there is nothing to show;
    /// then no hint may be used up. Also false while a hint still glows: a double tap costs one hint, not two.
    @discardableResult
    func showHint() -> Bool {
        guard state.status == .play, !finished, hint == nil, let move = engine.hint(state), !live.contains(move.i), noodleNodes[move.i] != nil,
              let p = poses[move.i] else { return false }
        clearHint()
        hint = move
        let glow = paint(box(of: p, margin: 0.95)) { c in
            c.setFillColor(red: 1, green: 1, blue: 190 / 255, alpha: 1)
            c.addPath(p.outline(grow: 0.16))
            c.fillPath()
        }
        glowLayer.addChild(glow)
        hintNodes.append(glow)
        if reduceMotion {
            glow.alpha = 0.7
        } else {
            glow.alpha = 0.45
            let up = SKAction.fadeAlpha(to: 0.85, duration: 0.53)
            up.timingMode = .easeInEaseOut
            let down = SKAction.fadeAlpha(to: 0.45, duration: 0.53)
            down.timingMode = .easeInEaseOut
            glow.run(.repeatForever(.sequence([up, down])))
        }
        if let guide = makeGuide(move.i, end: move.end, kind: .hint) { hintNodes.append(guide) }
        onSound?("hint")
        onHelperUsed?(.hint)
        return true
    }

    func clearHint() {
        hint = nil
        for node in hintNodes { node.removeFromParent() }
        hintNodes = []
    }

    /// Six seconds of guide lines for every noodle: green with an arrow, red with a cross where it would bump.
    @discardableResult
    func showPeek() -> Bool {
        // A second tap while the lines are up must not take a second Peek.
        guard state.status == .play, !finished, peekUntil == 0 else { return false }
        // The action below ends it. A clock time would run on while the game is paused.
        peekUntil = .greatestFiniteMagnitude
        onSound?("hint")
        drawPeek()
        onHelperUsed?(.peek)
        removeAction(forKey: "peek")
        run(.sequence([.wait(forDuration: timing.peek / 1000), .run { [weak self] in
            guard let self = self else { return }
            self.peekUntil = 0
            for node in self.peekNodes { node.removeFromParent() }
            self.peekNodes = []
        }]), withKey: "peek")
        return true
    }

    func drawPeek() {
        for node in peekNodes { node.removeFromParent() }
        peekNodes = []
        for i in 0..<engine.n where state.alive[i] == 1 && !live.contains(i) && !engine.isCovered(state, i) {
            for e in engine.rays[i].indices {
                if let guide = makeGuide(i, end: e, kind: .peek) { peekNodes.append(guide) }
            }
        }
    }
}
