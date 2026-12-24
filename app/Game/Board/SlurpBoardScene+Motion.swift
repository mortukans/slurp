import SpriteKit
import UIKit

/// Easing from play.js.
enum Ease {
    static func outBack(_ t: CGFloat, _ s: CGFloat = 1.70158) -> CGFloat {
        let u = t - 1
        return u * u * ((s + 1) * u + s) + 1
    }

    static func outCubic(_ t: CGFloat) -> CGFloat { return 1 - pow(1 - t, 3) }
    static func inQuad(_ t: CGFloat) -> CGFloat { return t * t }
    static func clamp(_ v: CGFloat, _ a: CGFloat, _ b: CGFloat) -> CGFloat { return v < a ? a : (v > b ? b : v) }
}

extension SlurpBoardScene {
    // MARK: Slurp

    /// The same noodle, laid out straight, body only, as the texture that FlyingNoodle bends.
    func straightTexture(_ i: Int, dough d: NoodleDough) -> SKTexture {
        let length = max(1, tracks[i].length)
        let line = NoodleTrack(corners: [CGPoint(x: 0.6, y: 0.6), CGPoint(x: 0.6 + length, y: 0.6)])
        var options = NoodlePose.Options()
        options.tapersTail = !engine.level.noodles[i].isTwoHeaded
        options.seed = CGFloat(i) * 2.4
        let p = NoodlePose(track: line, from: 0, to: line.length, options: options)
        let cellSize = cell
        let image = UIGraphicsImageRenderer(size: CGSize(width: (length + 1.2) * cellSize, height: 1.2 * cellSize)).image { renderer in
            let c = renderer.cgContext
            c.scaleBy(x: cellSize, y: cellSize)
            paintBody(c, i, p, d)
        }
        return SKTexture(image: image)
    }

    /// Tangent of a pose at its last point (cells, y down), as a unit vector.
    func headTangent(_ p: NoodlePose) -> CGVector {
        let n = p.normals[p.count - 1]
        return CGVector(dx: -n.dy, dy: n.dx)
    }

    /// SpriteKit angle (y up) of a vector in cells (y down).
    func angle(_ v: CGVector) -> CGFloat {
        return atan2(-v.dy, v.dx)
    }

    /// 70 ms of getting ready, then along its own body, over the rim and through the air into Udo's mouth (launch() and
    /// movers() in play.js). Position = t^1.75, 420 to 660 ms; the tail starts at 10% of the time, so it stretches.
    func fly(_ i: Int, end: Int, delay: TimeInterval, plucked: Bool) {
        let noodle = engine.level.noodles[i]
        let d = dough(i)
        live.insert(i)
        flights += 1
        let restBody = noodleNodes.removeValue(forKey: i)
        let restShadow = shadowNodes.removeValue(forKey: i)
        let restFaces = faceNodes.removeValue(forKey: i) ?? []
        var rest: [SKNode] = []
        if let node = restBody { rest.append(node) }
        if let node = restShadow { rest.append(node) }
        for face in restFaces { rest.append(face) }
        onUdo?("open")

        if reduceMotion {
            // A 200 ms fade where it lies.
            for node in rest {
                node.removeAllActions()
                node.run(.sequence([.wait(forDuration: delay), .fadeOut(withDuration: 0.2), .removeFromParent()]))
            }
            run(.sequence([.wait(forDuration: delay + 0.2), .run { [weak self] in self?.landed(i, color: noodle.color) }]))
            return
        }

        var points = tracks[i].points
        if end == 1 { points.reverse() }
        let dir = end == 1 ? (noodle.dir2 ?? noodle.dir) : noodle.dir
        var exit = points[points.count - 1]
        var out: CGFloat = 0
        if !plucked {
            let inside = engine.rays[i][end].filter { engine.mask[$0] == 1 }.count
            out = CGFloat(inside) + 1 + rimCells
            exit.x += CGFloat(dir.dx) * out
            exit.y += CGFloat(dir.dy) * out
            points.append(exit)
        }
        let goal = cellPoint(board.convert(mouth, from: self))
        let unit = 58 / cell
        let side: CGFloat = exit.x < goal.x ? -1 : 1
        let c1: CGPoint
        let c2: CGPoint
        if plucked {
            c1 = CGPoint(x: exit.x, y: exit.y - 2.2 * unit)
            c2 = CGPoint(x: goal.x + side * 0.3 * unit, y: goal.y + 2.4 * unit)
        } else {
            switch dir {
            case .down:
                c1 = CGPoint(x: exit.x + side * 0.9 * unit, y: exit.y + 4.6 * unit)
                c2 = CGPoint(x: goal.x + side * 5.6 * unit, y: goal.y + 4.6 * unit)
            case .up:
                c1 = CGPoint(x: exit.x, y: exit.y - 1.1 * unit)
                c2 = CGPoint(x: goal.x + side * 0.5 * unit, y: goal.y + 1.9 * unit)
            case .left, .right:
                c1 = CGPoint(x: exit.x + CGFloat(dir.dx) * 2.5 * unit, y: exit.y + 0.25 * unit)
                c2 = CGPoint(x: goal.x + CGFloat(dir.dx) * 2.5 * unit, y: goal.y + 0.75 * unit)
            }
        }
        for k in 1...40 { points.append(NoodleTrack.cubic(exit, c1, c2, goal, CGFloat(k) / 40)) }

        let track = NoodleTrack(dense: points)
        let bodyLength = tracks[i].length
        let total = max(0.5, track.length - bodyLength)
        let duration = Double(Ease.clamp(CGFloat(330 + Double(total * cell) * 0.52), CGFloat(timing.slurpMin), CGFloat(timing.slurpMax))) / 1000
        let ready = timing.anticipation / 1000
        let lag = timing.slurpTailLag
        let factor = timing.slurpTotalFactor
        let flight = FlyingNoodle(texture: straightTexture(i, dough: d), cell: cell, length: bodyLength)
        flight.isHidden = true
        flightLayer.addChild(flight)
        let headFace = FaceNode()
        headFace.zPosition = 5
        headFace.isHidden = true
        flightLayer.addChild(headFace)
        var tailFace: FaceNode?
        if noodle.isTwoHeaded {
            let face = FaceNode()
            face.zPosition = 5
            face.isHidden = true
            flightLayer.addChild(face)
            tailFace = face
        }
        let faceSide = FaceCache.side * cell
        let rimCells = self.rimCells
        var splashed = plucked
        let color = noodle.color

        let move = SKAction.customAction(withDuration: ready + duration * factor) { [weak self] node, elapsed in
            guard let self = self, let flying = node as? FlyingNoodle else { return }
            let t = Double(elapsed)
            var head = bodyLength
            var tail: CGFloat = 0
            var options = NoodlePose.Options()
            options.tapersTail = !noodle.isTwoHeaded
            options.seed = CGFloat(i) * 2.4
            var mood = NoodlePainter.Mood.open
            var squash: CGFloat = 0
            var thin: CGFloat = 1
            if t < ready {
                let q = CGFloat(sin(t / ready * .pi / 2))
                head = bodyLength - 0.24 * q
                thin = 1 + 0.12 * q
                mood = .happy
                squash = -0.12
            } else {
                let u = (t - ready) / duration
                func curve(_ x: Double) -> CGFloat { return x <= 0 ? 0 : CGFloat(pow(x, 1.75)) }
                head = min(track.length, bodyLength - 0.24 * (1 - CGFloat(min(1, u * 6))) + total * curve(min(1, u)))
                tail = min(track.length, (total + bodyLength) * curve((u - lag) / (factor - lag)))
                let visible = max(0.2, head - tail)
                thin = Ease.clamp(sqrt(bodyLength / visible), 0.60, 1.1)
                let inAir = head > bodyLength + out
                options.wave = NoodlePose.Wave(
                    amplitude: min(0.55, CGFloat(0.10 + 0.75 * u)) * (inAir ? 1 : 0.35),
                    phase: CGFloat(-t * 1000 / 34), frequency: 1.5, falloff: 0.8)
                let phase = CGFloat((t * 1000 / 1.6).truncatingRemainder(dividingBy: 1000) / 200)
                let span = max(1, visible)
                options.bulges = [
                    NoodlePose.Bulge(at: tail + phase.truncatingRemainder(dividingBy: span), amount: 0.22, radius: 0.5),
                    NoodlePose.Bulge(at: tail + (phase + 2.5).truncatingRemainder(dividingBy: span), amount: 0.22, radius: 0.5)
                ]
                squash = 0.16 * CGFloat(min(1, max(0, u) * 3))
                if !splashed && u > 0.30 {
                    splashed = true
                    let at = track.point(at: bodyLength + out - rimCells * 0.5)
                    self.splash(at: at, dir: dir)
                }
            }
            options.thin = thin
            if head - tail < 0.15 {
                flying.isHidden = true
                headFace.isHidden = true
                tailFace?.isHidden = true
                return
            }
            var pose = NoodlePose(track: track, from: tail, to: head, options: options)
            let gone = head >= track.length - 0.01
            if gone {
                // Narrows at the lips.
                for k in 0..<pose.count {
                    let q = CGFloat(pose.count - 1 - k) * NoodleTrack.step
                    if q < 1.4 { pose.halfWidths[k] *= 0.50 + 0.50 * q / 1.4 }
                }
            }
            flying.isHidden = false
            flying.follow(pose, place: self.scenePoint)
            headFace.isHidden = gone
            if !gone {
                let tangent = self.headTangent(pose)
                headFace.position = self.scenePoint(pose.points[pose.count - 1])
                headFace.sprite.texture = self.faceTexture(dough: d, color: color, mood: mood, dir: tangent)
                headFace.sprite.size = CGSize(width: faceSide, height: faceSide)
                headFace.setScale(max(0.74, min(1.05, thin)))
                headFace.setSquash(squash, angle: self.angle(tangent))
            }
            if let face = tailFace {
                let a = pose.points[0], b = pose.points[1]
                let raw = CGVector(dx: a.x - b.x, dy: a.y - b.y)
                let length = max(0.001, hypot(raw.dx, raw.dy))
                face.isHidden = false
                face.position = self.scenePoint(a)
                face.sprite.texture = self.faceTexture(dough: d, color: color, mood: .happy, dir: CGVector(dx: raw.dx / length, dy: raw.dy / length))
                face.sprite.size = CGSize(width: faceSide, height: faceSide)
                face.setScale(max(0.7, thin))
            }
        }
        flight.run(.sequence([
            .wait(forDuration: delay),
            .run { for node in rest { node.removeFromParent() } },
            move,
            .run { [weak self] in
                headFace.removeFromParent()
                tailFace?.removeFromParent()
                self?.landed(i, color: color)
            },
            .removeFromParent()
        ]))
    }

    /// The noodle is in Udo's mouth: he chews, 5 drops in the noodle's colour.
    func landed(_ i: Int, color: Int) {
        flights = max(0, flights - 1)
        live.remove(i)
        onUdo?("chew")
        if !reduceMotion {
            let mouthPoint = shaker.convert(mouth, from: self)
            let mid = look.noodles[color % look.noodles.count].mid
            for k in 0..<5 {
                let tint = k % 2 == 1 ? mid : "#FFD98A"
                let r = CGFloat.random(in: 2.4...4.8)
                particle(BoardArt.drop(tint), at: CGPoint(x: mouthPoint.x, y: mouthPoint.y - 20), size: r * 2 + 2,
                         vx: CGFloat.random(in: -110...110), vy: -60 - CGFloat.random(in: 0...120), g: 640, life: 0.5, stretch: true)
            }
        }
        refreshKnots()
        refreshBadges()
        if ending && flights == 0 { finish() }
    }

    /// 7 broth drops where the noodle crosses the rim.
    func splash(at p: CGPoint, dir: SlurpDirection) {
        onSound?("broth_drop")
        let broth = BowlBroth.of(world: world)
        let start = fxPoint(p)
        let dx = CGFloat(dir.dx), dy = CGFloat(dir.dy)
        for k in 0..<7 {
            let a = CGFloat.random(in: -0.85...0.85)
            let v = CGFloat.random(in: 90...280)
            let vx = dx * cos(a) - dy * sin(a)
            let vy = dx * sin(a) + dy * cos(a)
            let r = CGFloat.random(in: 1.5...4)
            particle(BoardArt.drop(k % 3 == 0 ? broth.light : broth.oil), at: start, size: r * 2 + 2,
                     vx: vx * v, vy: vy * v - 70, g: 620, life: 0.55 + Double.random(in: 0...0.2), stretch: true)
        }
    }

    /// Combo, sound, haptic and words after a tap that sent noodles out.
    func slurped(_ count: Int, tapped i: Int) {
        let t = now
        combo = t - comboAt < timing.comboWindow / 1000 ? combo + 1 : 1
        comboAt = t
        // slurp_short / slurp_long at combo pitch, combo2...combo5 from the 2nd slurp in a row, and the slurp haptic.
        Sound.slurp(cells: engine.level.noodles[i].path.count, combo: combo)
        onSlurp?(count, combo)
        if combo == 3 || combo == 5 || combo == 8 || (combo > 8 && combo % 5 == 0) {
            let text: String
            switch combo {
            case 3: text = L("combo.3")
            case 5: text = L("combo.5")
            case 8: text = L("combo.8")
            default: text = L("combo.more", ["n": combo])
            }
            let color = combo > 7 ? "#FF2F6A" : (combo > 4 ? "#FF7A12" : "#2F9A3F")
            say(text, size: combo > 5 ? 34 : 29, color: color)
        }
    }

    /// A word over the top of the board (texts() in play.js): pops in, rises 26 points, fades.
    func say(_ text: String, size: CGFloat, color: String) {
        let image = BoardArt.word(text, size: size, color: color)
        let node = SKSpriteNode(texture: SKTexture(image: image))
        let half = image.size.width / 2
        node.position = CGPoint(x: min(max(self.size.width / 2, half), self.size.width - half), y: self.size.height - 50)
        node.zRotation = 0.06
        textLayer.addChild(node)
        let life = 0.95
        if reduceMotion {
            node.run(.sequence([.wait(forDuration: life * 0.75), .fadeOut(withDuration: life * 0.25), .removeFromParent()]))
            return
        }
        let start = node.position
        node.setScale(0.01)
        node.run(.sequence([.customAction(withDuration: life) { n, elapsed in
            let u = elapsed / CGFloat(life)
            n.setScale(u < 0.25 ? max(0.01, Ease.outBack(u / 0.25, 2.6)) : 1)
            n.position = CGPoint(x: start.x, y: start.y + 26 * Ease.outCubic(u))
            n.alpha = u > 0.75 ? (1 - u) / 0.25 : 1
        }, .removeFromParent()]))
    }

    // MARK: Bump

    /// A blocked noodle steps back, darts forward along its own line, hits, and springs back (lunge() in play.js).
    func lunge(_ i: Int, end: Int, blocker: SlurpBlocker) {
        let noodle = engine.level.noodles[i]
        let dir = end == 1 ? (noodle.dir2 ?? noodle.dir) : noodle.dir
        var points = corners[i]
        if end == 1 { points.reverse() }
        let head = points[points.count - 1]
        let hit = CGPoint(x: head.x + CGFloat(dir.dx) * (CGFloat(blocker.steps) + 0.5),
                          y: head.y + CGFloat(dir.dy) * (CGFloat(blocker.steps) + 0.5))
        guard !live.contains(i), let body = noodleNodes[i] else {
            impact(i, blocker: blocker, dir: dir, at: hit)
            return
        }
        live.insert(i)
        bumpsInFlight.insert(i)
        points.append(CGPoint(x: head.x + CGFloat(dir.dx) * (CGFloat(blocker.steps) + 1),
                              y: head.y + CGFloat(dir.dy) * (CGFloat(blocker.steps) + 1)))
        let track = NoodleTrack(corners: points)
        let length = tracks[i].length
        let reach = CGFloat(blocker.steps) + 0.30
        let out = (timing.bumpOut + timing.bumpOutPerCell * Double(blocker.steps)) / 1000
        let back = timing.bumpBack / 1000
        let d = dough(i)
        var rest: [SKNode] = [body]
        if let node = shadowNodes[i] { rest.append(node) }
        for face in faceNodes[i] ?? [] { rest.append(face) }
        for node in rest { node.isHidden = true }
        let flight = FlyingNoodle(texture: straightTexture(i, dough: d), cell: cell, length: length)
        lungeLayer.addChild(flight)
        let headFace = FaceNode()
        headFace.zPosition = 5
        lungeLayer.addChild(headFace)
        var tailFace: FaceNode?
        if noodle.isTwoHeaded {
            let face = FaceNode()
            face.zPosition = 5
            lungeLayer.addChild(face)
            tailFace = face
        }
        let faceSide = FaceCache.side * cell
        let headDir = CGVector(dx: dir.dx, dy: dir.dy)
        var didHit = false
        let move = SKAction.customAction(withDuration: out + back) { [weak self] node, elapsed in
            guard let self = self, let flying = node as? FlyingNoodle else { return }
            let t = Double(elapsed)
            let q = t - out
            var dist: CGFloat
            if t < out {
                let u = CGFloat(t / out)
                dist = u < 0.3 ? -0.20 * sin(u / 0.3 * .pi) : reach * Ease.inQuad((u - 0.3) / 0.7)
            } else {
                dist = reach * (1 - Ease.outBack(Ease.clamp(CGFloat(q / back), 0, 1), 1.4))
            }
            if !didHit && t >= out {
                didHit = true
                self.bumpsInFlight.remove(i)
                self.impact(i, blocker: blocker, dir: dir, at: hit)
            }
            var options = NoodlePose.Options()
            options.tapersTail = !noodle.isTwoHeaded
            options.seed = CGFloat(i) * 2.4
            options.thin = 1 + 0.10 * sin(Ease.clamp(CGFloat(q / 0.16), 0, 1) * .pi)
            let pose = NoodlePose(track: track, from: max(0, dist), to: length + min(dist, reach), options: options)
            flying.follow(pose, place: self.scenePoint)
            let m: NoodlePainter.Mood = q > -0.02 ? .ouch : .open
            headFace.position = self.scenePoint(pose.points[pose.count - 1])
            headFace.sprite.texture = self.faceTexture(dough: d, color: noodle.color, mood: m, dir: headDir)
            headFace.sprite.size = CGSize(width: faceSide, height: faceSide)
            headFace.setSquash(q > 0 && q < 0.2 ? -0.30 * CGFloat(1 - q / 0.2) : 0, angle: self.angle(headDir))
            if let face = tailFace {
                let a = pose.points[0], b = pose.points[1]
                let raw = CGVector(dx: a.x - b.x, dy: a.y - b.y)
                let l = max(0.001, hypot(raw.dx, raw.dy))
                face.position = self.scenePoint(a)
                face.sprite.texture = self.faceTexture(dough: d, color: noodle.color, mood: .ouch, dir: CGVector(dx: raw.dx / l, dy: raw.dy / l))
                face.sprite.size = CGSize(width: faceSide, height: faceSide)
            }
        }
        flight.run(.sequence([move, .run { [weak self] in
            headFace.removeFromParent()
            tailFace?.removeFromParent()
            guard let self = self else { return }
            self.live.remove(i)
            if self.state.alive[i] == 1 {
                if self.dough(i) != d {
                    // B-020: it thawed or burned while bumping (burn() and thaw() skip a moving noodle): paint it again.
                    self.addNoodle(i)
                } else {
                    for node in rest { node.isHidden = false }
                    self.refreshFace(i)
                }
            }
            self.refreshKnots()
            self.refreshBadges()
        }, .removeFromParent()]))
    }

    /// The bump lands: stars, shake, ouch faces, heart, maybe the end (impact() in play.js).
    func impact(_ i: Int, blocker: SlurpBlocker, dir: SlurpDirection, at point: CGPoint) {
        shake()
        onSound?("bonk")
        onHaptic?(.bump)
        setMood(i, .ouch, for: 0.7)
        switch blocker.kind {
        case .noodle:
            setMood(blocker.id, .ouch, for: 0.7)
        case .topping:
            jiggleTopping(blocker.id, dir: dir)
        case .cloche:
            jiggleLid(blocker.id)
        }
        let start = fxPoint(point)
        for k in 0..<6 {
            let a = CGFloat(k) / 6 * .pi * 2 + 0.3
            particle(BoardArt.star, at: start, size: 16, vx: cos(a) * 150, vy: sin(a) * 150 - 40, g: 240, life: 0.55,
                     rotation: a, spin: 6, shrink: 0.4)
        }
        onUdo?("hurt")
        onHearts?(state.hearts)
        onMistake?(state.mistakes, state.hearts)
        if state.status == .lost { fail(after: timing.failPanelDelay / 1000) }
    }

    /// 4.5 points sideways for 260 ms, fading. Not with Reduce Motion or with "Screen shake" off.
    func shake() {
        guard !reduceMotion, shakesScreen else { return }
        let length = timing.shake / 1000
        shaker.removeAction(forKey: "shake")
        shaker.run(.sequence([.customAction(withDuration: length) { node, elapsed in
            let ms = elapsed * 1000
            node.position.x = sin(ms * 0.09) * 4.5 * (1 - elapsed / CGFloat(length))
        }, .run { [weak self] in self?.shaker.position.x = 0 }]), withKey: "shake")
    }

    func jiggleTopping(_ t: Int, dir: SlurpDirection) {
        guard let node = toppingNodes[t], node.action(forKey: "jiggle") == nil else { return }
        let base = node.position
        let unit = cell
        node.run(.sequence([.customAction(withDuration: 0.26) { n, elapsed in
            let u = elapsed / 0.26
            let k = sin(u * .pi * 3) * 0.10 * (1 - u) * unit
            n.position = CGPoint(x: base.x + CGFloat(dir.dx) * k, y: base.y - CGFloat(dir.dy) * k)
        }, .move(to: base, duration: 0)]), withKey: "jiggle")
    }

    func jiggleLid(_ k: Int) {
        guard let node = lidNodes[k], node.action(forKey: "jiggle") == nil else { return }
        node.run(.sequence([.customAction(withDuration: 0.38) { n, elapsed in
            let u = elapsed / 0.38
            n.zRotation = -sin(u * .pi * 5) * 0.05 * (1 - u)
        }, .rotate(toAngle: 0, duration: 0)]), withKey: "jiggle")
    }

    // MARK: Toppings, lids, ice, pepper

    /// Grows to 135%, spins and flies into Udo's mouth (toppings() in play.js).
    func popTopping(_ t: Int) {
        guard let node = toppingNodes.removeValue(forKey: t) else { return }
        let r = rect(of: engine.level.toppings[t].cells)
        let from = CGPoint(x: r.midX, y: r.midY)
        let goal = cellPoint(board.convert(mouth, from: self))
        let fly = timing.toppingFly / 1000
        node.zPosition = 200
        node.childNode(withName: "shadow")?.run(.fadeOut(withDuration: 0.1))
        run(.sequence([.wait(forDuration: 0.26), .run { [weak self] in self?.onSound?("topping_pop") }]))
        if reduceMotion {
            // Chew first: a node removed from the tree runs no more actions (B-021).
            node.run(.sequence([.wait(forDuration: 0.24), .fadeOut(withDuration: 0.2),
                                .run { [weak self] in self?.onUdo?("chew") }, .removeFromParent()]))
            return
        }
        node.run(.sequence([.wait(forDuration: 0.24), .customAction(withDuration: fly) { [weak self] n, elapsed in
            guard let self = self else { return }
            let u = elapsed / CGFloat(fly)
            let e = Ease.inQuad(Ease.clamp((u - 0.25) / 0.75, 0, 1))
            n.setScale(max(0.01, 1 + 0.35 * sin(min(1, u * 2.2) * .pi * 0.5) - 0.75 * e))
            let p = CGPoint(x: from.x + (goal.x - from.x) * e, y: from.y + (goal.y - from.y) * e - 1.2 * sin(u * .pi))
            n.position = self.scenePoint(p)
            n.zRotation = -u * 7
        }, .run { [weak self] in self?.onUdo?("chew") }, .removeFromParent()]))
    }

    /// Shakes free, lifts, grows, fades; 10 steam puffs (lids() in play.js).
    func liftLid(_ k: Int) {
        guard let node = lidNodes.removeValue(forKey: k) else { return }
        onSound?("cloche_lift")
        for i in 0..<engine.n where state.alive[i] == 1 && engine.under[i] == k { addNoodle(i) }
        let r = rect(of: engine.level.cloches[k].cells)
        let center = fxPoint(CGPoint(x: r.midX, y: r.midY))
        for _ in 0..<10 {
            particle(BoardArt.puff, at: CGPoint(x: center.x + CGFloat.random(in: -35...35), y: center.y + CGFloat.random(in: -30...30)),
                     size: 60, vx: CGFloat.random(in: -25...25), vy: -30 - CGFloat.random(in: 0...40), g: 0, life: 0.9,
                     delay: Double.random(in: 0...0.1), grow: 1.4, alpha: 0.8)
        }
        node.childNode(withName: "shadow")?.run(.fadeOut(withDuration: 0.1))
        let lift = timing.clocheLift / 1000
        if reduceMotion {
            node.run(.sequence([.fadeOut(withDuration: 0.2), .removeFromParent()]))
            return
        }
        let base = node.position
        let unit = cell
        node.run(.sequence([.wait(forDuration: 0.06), .customAction(withDuration: lift) { n, elapsed in
            let u = elapsed / CGFloat(lift)
            let e = Ease.inQuad(u)
            n.setScale(1 + 0.30 * e)
            n.position = CGPoint(x: base.x, y: base.y + (e * 6 + 0.3 * sin(u * .pi)) * unit)
            n.alpha = 1 - max(0, (u - 0.6) / 0.4)
            n.zRotation = 0.35 * e
        }, .removeFromParent()]))
    }

    /// Ice cracks off: shards fall, happy face for 900 ms, the body is painted again without ice.
    func thaw(_ i: Int) {
        run(.sequence([.wait(forDuration: 0.12), .run { [weak self] in self?.onSound?("ice_crack") }]))
        if let p = poses[i], !reduceMotion {
            for q in stride(from: 0, to: p.count, by: 3) {
                particle(BoardArt.shard, at: fxPoint(p.points[q]), size: CGFloat.random(in: 10...20),
                         vx: CGFloat.random(in: -95...95), vy: -70 - CGFloat.random(in: 0...120), g: 560, life: 0.7,
                         rotation: CGFloat.random(in: 0...6), spin: 8)
            }
        }
        if state.alive[i] == 1 && !live.contains(i) { addNoodle(i) }
        setMood(i, .happy, for: 0.9)
    }

    /// A pepper noodle stayed too long: smoke, shake, a heart.
    func burn(_ i: Int) {
        onSound?("burn")
        onHaptic?(.burn)
        shake()
        if state.alive[i] == 1 && !live.contains(i) { addNoodle(i) }
        setMood(i, .ouch, for: 0.9)
        if !reduceMotion {
            let m = fxPoint(mids[i])
            for _ in 0..<8 {
                particle(BoardArt.puff, at: m, size: 44, vx: CGFloat.random(in: -35...35), vy: -50 - CGFloat.random(in: 0...40),
                         g: 0, life: 0.9, grow: 1.4, alpha: 0.8)
            }
        }
        onMessage?("burned", 0)
        onUdo?("hurt")
        onHearts?(state.hearts)
        onMistake?(state.mistakes, state.hearts)
    }

    // MARK: Win

    /// The last noodle has landed: the broth drains from the middle, the painting shows, 54 noodle confetti.
    func finish() {
        guard !finished else { return }
        finished = true
        ending = false
        setPress(nil)
        clearHint()
        peekUntil = 0
        for node in peekNodes { node.removeFromParent() }
        peekNodes = []
        onSound?("win")
        onHaptic?(.win)
        onUdo?("happy")
        steamLayer.run(.fadeOut(withDuration: 0.3))
        if reduceMotion {
            bowlNode?.fadeToEmpty(duration: 0.3)
        } else {
            bowlNode?.drain(duration: timing.drain / 1000)
            for _ in 0..<54 {
                let tint = look.noodles[Int.random(in: 0..<look.noodles.count)].mid
                particle(BoardArt.confetti(tint), at: CGPoint(x: CGFloat.random(in: 0...size.width), y: size.height - 20 - CGFloat.random(in: 0...60)),
                         size: CGFloat.random(in: 18...30), vx: CGFloat.random(in: -80...80), vy: -160 - CGFloat.random(in: 0...240),
                         g: 330, life: 2.3, delay: Double.random(in: 0...0.5), rotation: CGFloat.random(in: 0...6),
                         spin: CGFloat.random(in: -4...4), flutter: true)
            }
        }
        let stars = SlurpEngine.stars(for: state)
        run(.sequence([.wait(forDuration: timing.winPanelDelay / 1000), .run { [weak self] in self?.onWin?(stars) }]))
    }

    // MARK: Ambient

    /// The board pops in (scale 0.86 to 1, back ease), the noodles pour in a few at a time, toppings and lids pop.
    func playIntro() {
        guard !hasEntered else { return }
        hasEntered = true
        guard !reduceMotion, state.status == .play else { return }
        let pivot = CGPoint(x: size.width / 2, y: size.height / 2)
        shaker.removeAllActions()
        shaker.alpha = 0
        shaker.run(.customAction(withDuration: 0.42) { node, elapsed in
            let it = elapsed / 0.42
            let s = 0.86 + 0.14 * Ease.outBack(it, 2.2)
            node.setScale(s)
            node.position = CGPoint(x: pivot.x * (1 - s), y: pivot.y * (1 - s))
            node.alpha = min(1, it * 3)
        }, withKey: "intro")
        let each = timing.noodleIntroEach / 1000
        let n = max(1, engine.n)
        for (i, body) in noodleNodes {
            let delay = 0.16 + Double(i) / Double(n) * 0.3
            let nodes: [SKNode] = [body, shadowNodes[i]].compactMap { $0 }
            for node in nodes {
                node.alpha = 0
                node.setScale(0.92)
                let grow = SKAction.scale(to: 1, duration: each)
                grow.timingMode = .easeOut
                node.run(.sequence([.wait(forDuration: delay), .group([.fadeIn(withDuration: each * 0.6), grow])]), withKey: "intro")
            }
            for face in faceNodes[i] ?? [] {
                face.sprite.setScale(0.01)
                let pop = SKAction.scale(to: 1, duration: each)
                pop.timingFunction = { t in Float(Ease.outBack(CGFloat(t), 2.4)) }
                face.sprite.run(.sequence([.wait(forDuration: delay), pop]), withKey: "intro")
            }
        }
        var pops: [SKNode] = Array(toppingNodes.values) + Array(lidNodes.values)
        pops += knotNodes.values.map { $0 as SKNode }
        for node in pops {
            node.setScale(0.01)
            let pop = SKAction.scale(to: 1, duration: 0.31)
            pop.timingFunction = { t in Float(Ease.outBack(CGFloat(t), 2.0)) }
            node.run(.sequence([.wait(forDuration: 0.3), pop]), withKey: "intro")
        }
        for node in badgeNodes.values {
            node.alpha = 0
            node.run(.sequence([.wait(forDuration: 0.6), .fadeIn(withDuration: 0.2)]), withKey: "intro")
        }
    }

    /// GAME-DESIGN 10 "A tap ends it" (play.js act() sets introDone): everything still pouring in jumps to its place.
    func endIntro() {
        var nodes: [SKNode] = [shaker]
        nodes += noodleNodes.values.map { $0 as SKNode }
        nodes += shadowNodes.values.map { $0 as SKNode }
        nodes += faceNodes.values.flatMap { $0.map { $0.sprite as SKNode } }
        nodes += Array(toppingNodes.values) + Array(lidNodes.values)
        nodes += knotNodes.values.map { $0 as SKNode }
        nodes += badgeNodes.values.map { $0 as SKNode }
        for node in nodes where node.action(forKey: "intro") != nil {
            node.removeAction(forKey: "intro")
            node.setScale(1)
            node.alpha = 1
            if node === shaker { shaker.position = .zero }
        }
    }

    /// Every 420 to 1120 ms a soft bulge runs along one resting noodle (step() and the ripple in play.js). Not with Reduce Motion.
    func startRipples() {
        guard !reduceMotion else { return }
        let lo = timing.idleRippleEvery[0] / 1000, hi = timing.idleRippleEvery[1] / 1000
        let next = SKAction.sequence([
            .wait(forDuration: (lo + hi) / 2, withRange: hi - lo),
            .run { [weak self] in self?.ripple() }
        ])
        run(.sequence([.wait(forDuration: 0.9), .repeatForever(next)]), withKey: "ripples")
    }

    private func ripple() {
        guard state.status == .play, !finished, !reduceMotion else { return }
        let candidates = noodleNodes.keys.filter { i in
            !live.contains(i) && !engine.isFrozen(state, i) && !engine.isCovered(state, i)
                && press?.noodle != i && noodleNodes[i]?.action(forKey: "ripple") == nil
        }
        guard let i = candidates.randomElement(), let body = noodleNodes[i], let b = boxes[i] else { return }
        let track = tracks[i]
        // At most 14 x 14 (was 28 x 28): the bulge is soft, and a fine grid is rebuilt every frame of the ripple.
        let columns = max(4, min(14, Int(b.width / 0.5)))
        let rows = max(4, min(14, Int(b.height / 0.5)))
        var source: [SIMD2<Float>] = []
        for row in 0...rows {
            for column in 0...columns {
                source.append(SIMD2<Float>(Float(column) / Float(columns), Float(row) / Float(rows)))
            }
        }
        let travel = timing.rippleTravel / 1000
        body.run(.sequence([.customAction(withDuration: travel) { node, elapsed in
            guard let sprite = node as? SKSpriteNode else { return }
            let u = elapsed / CGFloat(travel)
            let s = -0.4 + (track.length + 0.8) * u
            let c = track.point(at: min(max(0, s), track.length))
            let strength = s < 0 ? max(0, 1 + s / 0.4) : (s > track.length ? max(0, 1 - (s - track.length) / 0.4) : 1)
            var destination: [SIMD2<Float>] = []
            destination.reserveCapacity(source.count)
            for v in source {
                let x = b.minX + CGFloat(v.x) * b.width
                let y = b.maxY - CGFloat(v.y) * b.height
                let dx = x - c.x, dy = y - c.y
                let k = 0.15 * strength * exp(-(dx * dx + dy * dy) / (0.55 * 0.55))
                destination.append(SIMD2<Float>(Float((x + dx * k - b.minX) / b.width), Float((b.maxY - (y + dy * k)) / b.height)))
            }
            sprite.warpGeometry = SKWarpGeometryGrid(columns: columns, rows: rows, sourcePositions: source, destinationPositions: destination)
        }, .run { body.warpGeometry = nil }]), withKey: "ripple")
    }

    /// 9 soft puffs drifting up over the rim, until the bowl is empty.
    func startSteam() {
        steamLayer.alpha = 1
        let bounds = BowlOutline.bounds(BowlBoard(level: engine.level))
        let left = scenePoint(CGPoint(x: bounds.minX, y: bounds.minY))
        let right = scenePoint(CGPoint(x: bounds.maxX, y: bounds.minY))
        var puffs: [SKSpriteNode] = []
        for _ in 0..<9 {
            let node = SKSpriteNode(texture: BoardArt.puff)
            node.alpha = 0
            steamLayer.addChild(node)
            puffs.append(node)
        }
        let still = reduceMotion
        let place = { (t: Double) in
            for (k, node) in puffs.enumerated() {
                let u = CGFloat((t / 5.2 + Double(k) * 0.137).truncatingRemainder(dividingBy: 1))
                let f = 0.12 + 0.76 * CGFloat((Double(k) * 0.377).truncatingRemainder(dividingBy: 1))
                let x = left.x + (right.x - left.x) * f + sin(u * 5 + CGFloat(k) * 2) * 12
                let y = left.y - 40 + u * 90
                let r = 34 + u * 46
                node.position = CGPoint(x: x, y: y)
                node.size = CGSize(width: r * 2, height: r * 2)
                node.alpha = 0.42 * sin(u * .pi)
            }
        }
        place(3.3)
        guard !still else { return }
        let start = now
        steamLayer.run(.repeatForever(.customAction(withDuration: 1) { [weak self] _, _ in
            guard let self = self else { return }
            place(self.now - start + 3.3)
        }), withKey: "steam")
    }

    // MARK: Particles

    /// One particle in the shaker's space. Velocities in points per second with y DOWN, like play.js.
    func particle(_ texture: SKTexture, at p: CGPoint, size: CGFloat, vx: CGFloat, vy: CGFloat, g: CGFloat, life: Double,
                  delay: Double = 0, rotation: CGFloat = 0, spin: CGFloat = 0, stretch: Bool = false, shrink: CGFloat = 0,
                  grow: CGFloat = 0, alpha: CGFloat = 1, flutter: Bool = false) {
        guard particleCount < 120 else { return }
        particleCount += 1
        let node = SKSpriteNode(texture: texture, size: CGSize(width: size, height: size * (flutter ? 0.5 : 1)))
        node.position = p
        node.zRotation = -rotation
        node.isHidden = delay > 0
        fxLayer.addChild(node)
        let fly = SKAction.customAction(withDuration: life) { n, elapsed in
            let t = elapsed
            let u = t / CGFloat(life)
            n.position = CGPoint(x: p.x + vx * t, y: p.y - (vy * t + 0.5 * g * t * t))
            n.alpha = alpha * (u > 0.7 ? (1 - u) / 0.3 : 1)
            if stretch {
                let svy = vy + g * t
                n.zRotation = atan2(-svy, vx)
                n.xScale = min(1.7, 1 + hypot(vx, svy) / 500)
                n.yScale = 1
            } else {
                n.zRotation = -(rotation + spin * t)
                var s: CGFloat = 1 - shrink * u + grow * u
                if flutter { n.yScale = cos(t * 7 + rotation) * s; n.xScale = s; return }
                s = max(0.01, s)
                n.setScale(s)
            }
        }
        node.run(.sequence([.wait(forDuration: delay), .unhide(), fly, .run { [weak self] in
            self?.particleCount -= 1
        }, .removeFromParent()]))
    }
}
