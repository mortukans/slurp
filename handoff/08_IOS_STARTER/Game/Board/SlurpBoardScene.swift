import SpriteKit
import UIKit

/// What the scene needs from tokens.json to draw a board.
struct SlurpLook: Decodable {
    struct Broth: Decodable {
        let world: Int
        let light: String
        let mid: String
        let deep: String
        let oil: String
    }

    let noodles: [NoodleDough]
    let broth: [Broth]

    static func load(bundle: Bundle = .main) throws -> SlurpLook {
        guard let url = bundle.url(forResource: "tokens", withExtension: "json") else {
            throw LevelStoreError.fileMissing("tokens")
        }
        return try JSONDecoder().decode(SlurpLook.self, from: Data(contentsOf: url))
    }
}

/// Skeleton of the play board. Working here: layout, tap picking with press preview and slide-off cancel, the rules,
/// the slurp along the body and through the air, the bump, toppings, lids, ice, pepper, win and lose reports, revive, hint, chopsticks.
/// Still to build from the prototype: bowl rim, broth and painting (bowl.js, pictures.js), tie knots, badges, guide line, zoom,
/// particles, combo words, idle ripples, blinking, intro pour, drain. Each spot is marked with "PORT:".
/// Rule number one: `apply` changes the state at once, animation follows. Input never waits.
final class SlurpBoardScene: SKScene {
    enum Tool { case tap, chopsticks }

    // MARK: Hooks for the screen around the board

    var onHearts: ((Int) -> Void)?
    var onNoodlesLeft: ((Int) -> Void)?
    var onMove: (() -> Void)?
    var onWin: ((Int) -> Void)?
    var onLose: ((Int) -> Void)?
    /// Audio event name from 09_AUDIO/sounds.json.
    var onSound: ((String) -> Void)?
    /// Small message over the board: "frozen" with a number, "covered".
    var onMessage: ((String, Int) -> Void)?
    /// Udo changes face: open, chew, hurt, happy, worry.
    var onUdo: ((String) -> Void)?
    var onToolUsed: ((Tool) -> Void)?
    /// Where Udo's mouth is, in scene points. The screen sets it after layout.
    var mouth = CGPoint(x: 195, y: 700)
    var tool: Tool = .tap

    // MARK: State

    private(set) var state: SlurpState
    let engine: SlurpEngine
    private let look: SlurpLook
    private let world: Int

    private var cell: CGFloat = 40
    private var origin = CGPoint.zero          // scene position of the top left corner of cell 0
    private var tracks: [NoodleTrack] = []
    private var isBuilt = false

    private let bowlLayer = SKNode()
    private let shadowLayer = SKNode()
    private let noodleLayer = SKNode()
    private let toppingLayer = SKNode()
    private let lidLayer = SKNode()
    private let flightLayer = SKNode()
    private var noodleNodes: [Int: SKSpriteNode] = [:]
    private var shadowNodes: [Int: SKSpriteNode] = [:]
    private var toppingNodes: [Int: SKSpriteNode] = [:]
    private var lidNodes: [Int: SKSpriteNode] = [:]

    private var press: (noodle: Int, end: Int)?
    /// Touches are ignored until this moment (system uptime). Same as GUARD in play.js.
    private var touchesOpenAt: TimeInterval = 0

    init(level: SlurpLevel, world: Int, look: SlurpLook, hearts: Int = SlurpEngine.maxHearts, resume: SlurpState? = nil) {
        let engine = SlurpEngine(level: level)
        self.engine = engine
        self.look = look
        self.world = world
        self.state = resume ?? engine.start(hearts: hearts)
        super.init(size: CGSize(width: 390, height: 560))
        scaleMode = .resizeFill
        backgroundColor = .clear
        anchorPoint = .zero
        tracks = level.noodles.map { SlurpBoardScene.track(for: $0, w: level.w) }
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("Create the scene in code")
    }

    override func didMove(to view: SKView) {
        view.allowsTransparency = true
        view.ignoresSiblingOrder = true
        ignoreTouchesBriefly()
        guard !isBuilt else { return }
        isBuilt = true
        let layers: [SKNode] = [bowlLayer, shadowLayer, noodleLayer, toppingLayer, lidLayer, flightLayer]
        for (index, layer) in layers.enumerated() {
            layer.zPosition = CGFloat(index * 100)
            addChild(layer)
        }
        rebuild()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        if isBuilt, size != oldSize { rebuild() }
    }

    // MARK: Coordinates. Cells have y down as in the engine, SpriteKit has y up.

    private func scenePoint(_ p: CGPoint) -> CGPoint {
        return CGPoint(x: origin.x + p.x * cell, y: origin.y - p.y * cell)
    }

    private func cellPoint(_ p: CGPoint) -> CGPoint {
        return CGPoint(x: (p.x - origin.x) / cell, y: (origin.y - p.y) / cell)
    }

    private static func center(_ cell: Int, _ w: Int) -> CGPoint {
        return CGPoint(x: CGFloat(cell % w) + 0.5, y: CGFloat(cell / w) + 0.5)
    }

    /// Tail first. The face end leans 0.13 cell towards the way out, the tail sticks out 0.10.
    private static func track(for noodle: SlurpNoodle, w: Int) -> NoodleTrack {
        var p = noodle.path.map { center($0, w) }
        p.reverse()
        let head = p[p.count - 1]
        p.append(CGPoint(x: head.x + CGFloat(noodle.dir.dx) * 0.13, y: head.y + CGFloat(noodle.dir.dy) * 0.13))
        if let second = noodle.dir2 {
            let tail = p[0]
            p.insert(CGPoint(x: tail.x + CGFloat(second.dx) * 0.13, y: tail.y + CGFloat(second.dy) * 0.13), at: 0)
        } else {
            let a = p[0], b = p[1]
            p[0] = CGPoint(x: a.x + (a.x - b.x) * 0.10, y: a.y + (a.y - b.y) * 0.10)
        }
        return NoodleTrack(corners: p)
    }

    // MARK: Building

    private func rebuild() {
        let rim: CGFloat = size.height < 480 ? 11.5 : 13.5
        let w = CGFloat(engine.w)
        let h = CGFloat(engine.h)
        cell = min((size.width - 14 - rim * 2) / w, (size.height - rim * 2.5) / h, 66)
        guard cell > 4 else { return }
        origin = CGPoint(x: (size.width - w * cell) / 2, y: size.height - (size.height - h * cell) / 2)

        for layer in [bowlLayer, shadowLayer, noodleLayer, toppingLayer, lidLayer, flightLayer] { layer.removeAllChildren() }
        noodleNodes = [:]
        shadowNodes = [:]
        toppingNodes = [:]
        lidNodes = [:]

        buildBowlPlaceholder(rim: rim)
        for i in 0..<engine.n where state.alive[i] == 1 && !engine.isCovered(state, i) { addNoodle(i) }
        for (t, topping) in engine.level.toppings.enumerated() where state.top[t] == 1 {
            let node = sprite(topping.kind, over: topping.cells, scale: topping.cells.count > 1 ? 1.02 : 1.08)
            toppingNodes[t] = node
            toppingLayer.addChild(node)
        }
        for (k, cloche) in engine.level.cloches.enumerated() where state.lid[k] == 1 {
            // PORT: the drawn silver tray under the lid sprite, lids() in play.js.
            let node = sprite("cloche", over: cloche.cells, scale: 1.10)
            lidNodes[k] = node
            lidLayer.addChild(node)
        }
    }

    /// PORT: replace with BowlPainter, a port of bowl.js: outline() gives the smooth rim, build() paints rim, band, broth and picture.
    private func buildBowlPlaceholder(rim: CGFloat) {
        let rect = CGRect(x: origin.x, y: origin.y - CGFloat(engine.h) * cell,
                          width: CGFloat(engine.w) * cell, height: CGFloat(engine.h) * cell)
        let node = SKShapeNode(rect: rect.insetBy(dx: -rim / 2, dy: -rim / 2), cornerRadius: cell * 1.4)
        let broth = look.broth.first { $0.world == world } ?? look.broth[0]
        node.fillColor = SKColor(cgColor: RGB.color(broth.mid))
        node.strokeColor = SKColor(cgColor: RGB.color("#E02F25"))
        node.lineWidth = rim
        bowlLayer.addChild(node)
    }

    private func sprite(_ name: String, over cells: [Int], scale: CGFloat) -> SKSpriteNode {
        let a = SlurpBoardScene.center(cells[0], engine.w)
        let z = SlurpBoardScene.center(cells[cells.count - 1], engine.w)
        let node = SKSpriteNode(imageNamed: name)
        let side = (min(z.x - a.x, z.y - a.y) + 1) * cell * scale
        node.size = CGSize(width: side, height: side)
        node.position = scenePoint(CGPoint(x: (a.x + z.x) / 2, y: (a.y + z.y) / 2))
        return node
    }

    private func dough(_ i: Int) -> NoodleDough {
        let noodle = engine.level.noodles[i]
        let plain = look.noodles[noodle.color]
        if engine.isFrozen(state, i) { return plain.iced }
        if noodle.hot != nil && state.cool[i] == 0 { return .pepper }
        return plain
    }

    private func pose(_ i: Int, thin: CGFloat = 1) -> NoodlePose {
        var options = NoodlePose.Options()
        options.thin = thin
        options.tapersTail = !engine.level.noodles[i].isTwoHeaded
        options.seed = CGFloat(i) * 2.4
        return NoodlePose(track: tracks[i], from: 0, to: tracks[i].length, options: options)
    }

    /// Each resting noodle is painted once into its own texture, and again only when it thaws or cools.
    private func addNoodle(_ i: Int) {
        noodleNodes[i]?.removeFromParent()
        shadowNodes[i]?.removeFromParent()
        let p = pose(i)
        let shadow = paint(around: p) { NoodlePainter.shadow($0, p) }
        let body = paint(around: p) { [self] context in paintNoodle(context, i, p, mood: restingMood(i)) }
        shadowLayer.addChild(shadow)
        noodleLayer.addChild(body)
        shadowNodes[i] = shadow
        noodleNodes[i] = body
    }

    private func restingMood(_ i: Int) -> NoodlePainter.Mood {
        if engine.isFrozen(state, i) { return .sleep }
        if engine.level.noodles[i].hot != nil && state.cool[i] == 0 { return .sweat }
        return .idle
    }

    /// PORT: put faces on their own small nodes with cached textures, so blinking and looking cost nothing (headImg() in play.js).
    private func paintNoodle(_ c: CGContext, _ i: Int, _ p: NoodlePose, mood: NoodlePainter.Mood) {
        let noodle = engine.level.noodles[i]
        let d = dough(i)
        let oil = (look.broth.first { $0.world == world } ?? look.broth[0]).oil
        NoodlePainter.body(c, p, dough: d, colorIndex: noodle.color, broth: oil, isTwoHeaded: noodle.isTwoHeaded)
        let isDark = noodle.color == 3 && d == look.noodles[3]
        face(c, at: p.points[p.count - 1], noodle.dir, d, mood, isDark)
        if let second = noodle.dir2 { face(c, at: p.points[0], second, d, mood, isDark) }
    }

    private func face(_ c: CGContext, at p: CGPoint, _ dir: SlurpDirection, _ d: NoodleDough, _ mood: NoodlePainter.Mood, _ isDark: Bool) {
        c.saveGState()
        c.translateBy(x: p.x, y: p.y)
        NoodlePainter.head(c, dir: CGVector(dx: dir.dx, dy: dir.dy), dough: d, mood: mood, isDark: isDark)
        c.restoreGState()
    }

    /// Paints in cell units and returns a sprite that sits in the right place.
    private func paint(around p: NoodlePose, _ draw: (CGContext) -> Void) -> SKSpriteNode {
        let xs = p.points.map(\.x)
        let ys = p.points.map(\.y)
        let margin: CGFloat = 0.75
        let box = CGRect(x: (xs.min() ?? 0) - margin, y: (ys.min() ?? 0) - margin,
                         width: (xs.max() ?? 0) - (xs.min() ?? 0) + margin * 2,
                         height: (ys.max() ?? 0) - (ys.min() ?? 0) + margin * 2)
        let pixels = CGSize(width: box.width * cell, height: box.height * cell)
        let image = UIGraphicsImageRenderer(size: pixels).image { renderer in
            let c = renderer.cgContext
            c.scaleBy(x: cell, y: cell)
            c.translateBy(x: -box.minX, y: -box.minY)
            draw(c)
        }
        let node = SKSpriteNode(texture: SKTexture(image: image), size: pixels)
        node.position = scenePoint(CGPoint(x: box.midX, y: box.midY))
        return node
    }

    // MARK: Touch

    /// 300 ms after a board opens or a panel closes, so the second half of a double tap on Next or Got it never hits a noodle.
    func ignoreTouchesBriefly() {
        touchesOpenAt = ProcessInfo.processInfo.systemUptime + 0.3
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard state.status == .play, ProcessInfo.processInfo.systemUptime >= touchesOpenAt, let touch = touches.first else { return }
        // PORT: two fingers zoom from 1x to 2.4x, one finger pans when zoomed (zoomAt() and clampView() in play.js).
        setPress(pick(touch.location(in: self)))
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let current = press, let touch = touches.first else { return }
        let found = pick(touch.location(in: self))
        if found?.noodle == current.noodle { press = found } else { setPress(nil) }     // slide off to cancel, no cost
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let current = press else { return }
        setPress(nil)
        act(current.noodle, end: current.end)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        setPress(nil)
    }

    /// The nearest noodle within 0.72 cells, a little more when cells are small. Same numbers as pick() in play.js.
    private func pick(_ point: CGPoint) -> (noodle: Int, end: Int)? {
        let q = cellPoint(point)
        let w = engine.w
        var best = -1
        var bestEnd = 0
        var distance = 0.72 + max(0, (34 - cell) / 60)
        for i in 0..<engine.n where state.alive[i] == 1 {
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
        return best < 0 ? nil : (best, bestEnd)
    }

    private func setPress(_ new: (noodle: Int, end: Int)?) {
        if let old = press, let node = noodleNodes[old.noodle] {
            node.removeAction(forKey: "press")
            node.zPosition = 0
            node.run(.scale(to: 1, duration: 0.09))
        }
        press = new
        guard let now = new, let node = noodleNodes[now.noodle] else { return }
        // PORT: white outline, body at 113% width, open mouth and the dotted guide line (frame() and guide() in play.js).
        node.zPosition = 10
        let grow = SKAction.scale(to: 1.06, duration: 0.09)
        grow.timingMode = .easeOut
        node.run(grow, withKey: "press")
    }

    // MARK: From rules to motion

    func act(_ i: Int, end: Int = 0) {
        guard state.status == .play else { return }
        let usedTool = tool
        let result = usedTool == .chopsticks ? engine.pluck(state, i) : engine.tap(state, i, end: end)
        if usedTool == .chopsticks {
            guard !result.events.isEmpty else {
                onMessage?("covered", 0)
                return
            }
            tool = .tap
            onToolUsed?(usedTool)
        }
        let before = state
        state = result.state
        if state.out != before.out || state.mistakes != before.mistakes { onMove?() }
        play(result.events)
        onNoodlesLeft?(state.left)
        if state.hearts != before.hearts { onHearts?(state.hearts) }
    }

    private func play(_ events: [SlurpEvent]) {
        for event in events {
            switch event {
            case .covered:
                onSound?("ice_crack")
                onMessage?("covered", 0)
            case .frozen(let noodle, let left):
                onSound?("ice_crack")
                onMessage?("frozen", left)
                shake(noodleNodes[noodle])
            case .bonk(_, let who, let end, let blocker):
                bump(who, end: end, blocker: blocker)
            case .slurp(let noodle, let end, let with):
                fly(noodle, end: end, delay: with == nil ? 0 : 0.06, plucked: false)
            case .pluck(let noodle):
                fly(noodle, end: 0, delay: 0, plucked: true)
            case .pop(let topping):
                popTopping(topping)
            case .lift(let cloche):
                liftLid(cloche)
            case .thaw(let noodle):
                onSound?("ice_crack")
                addNoodle(noodle)
            case .burn(let noodle):
                onSound?("burn")
                onUdo?("hurt")
                addNoodle(noodle)
                shake(noodleNodes[noodle])
            case .won:
                onUdo?("happy")
                let stars = SlurpEngine.stars(for: state)
                // PORT: drain 850 ms from the middle, painting, 54 noodle confetti. The panel comes 1500 ms after the last slurp.
                run(.sequence([.wait(forDuration: 1.5), .run { [weak self] in self?.onWin?(stars) }]))
            case .lost:
                onUdo?("worry")
                let left = state.left
                run(.sequence([.wait(forDuration: 0.62), .run { [weak self] in self?.onLose?(left) }]))
            }
        }
    }

    /// 70 ms of getting ready, then along its own body, over the rim and through the air into Udo's mouth.
    /// Position = t^1.75. The tail starts at 10% of the time, so the noodle stretches and gets thinner.
    private func fly(_ i: Int, end: Int, delay: TimeInterval, plucked: Bool) {
        let noodle = engine.level.noodles[i]
        var points = tracks[i].points
        if end == 1 { points.reverse() }
        let dir = end == 1 ? (noodle.dir2 ?? noodle.dir) : noodle.dir
        var exit = points[points.count - 1]
        if !plucked {
            let inside = engine.rays[i][end].filter { engine.mask[$0] == 1 }.count
            let run = CGFloat(inside) + 1.4
            exit.x += CGFloat(dir.dx) * run
            exit.y += CGFloat(dir.dy) * run
            points.append(exit)
        }
        let goal = cellPoint(mouth)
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
        let duration = min(0.66, max(0.42, 0.33 + Double(total * cell) * 0.00052))
        let ready = 0.07
        let flight = FlyingNoodle(texture: straightTexture(i), cell: cell)
        flightLayer.addChild(flight)
        noodleNodes.removeValue(forKey: i)?.removeFromParent()
        shadowNodes.removeValue(forKey: i)?.removeFromParent()

        let move = SKAction.customAction(withDuration: ready + duration * 1.26) { [weak self] node, elapsed in
            guard let self = self, let flying = node as? FlyingNoodle else { return }
            let t = Double(elapsed)
            var head = bodyLength
            var tail: CGFloat = 0
            var options = NoodlePose.Options()
            options.tapersTail = !noodle.isTwoHeaded
            if t < ready {
                let q = CGFloat(sin(t / ready * .pi / 2))
                head = bodyLength - 0.24 * q
                options.thin = 1 + 0.12 * q
            } else {
                let u = (t - ready) / duration
                func curve(_ x: Double) -> CGFloat { return x <= 0 ? 0 : CGFloat(pow(x, 1.75)) }
                head = min(track.length, bodyLength + total * curve(min(1, u)))
                tail = min(track.length, (total + bodyLength) * curve((u - 0.10) / 1.16))
                options.thin = min(1.1, max(0.60, sqrt(bodyLength / max(0.2, head - tail))))
                options.wave = NoodlePose.Wave(
                    amplitude: min(0.55, CGFloat(0.10 + 0.75 * u)) * (head > bodyLength + 2 ? 1 : 0.35),
                    phase: CGFloat(-t * 29), frequency: 1.5, falloff: 0.8)
            }
            if head - tail < 0.15 {
                flying.isHidden = true
                return
            }
            let pose = NoodlePose(track: track, from: tail, to: head, options: options)
            flying.follow(pose, place: self.scenePoint)
        }
        onSound?(noodle.path.count > 5 ? "slurp_long" : "slurp_short")
        onUdo?("open")
        // PORT: "broth_drop" and 7 drops when the head crosses the rim.
        flight.run(.sequence([
            .wait(forDuration: delay), move,
            .run { [weak self] in self?.onUdo?("chew") },
            .removeFromParent()
        ]))
    }

    /// The same noodle, laid out straight, as the texture that FlyingNoodle bends.
    private func straightTexture(_ i: Int) -> SKTexture {
        let length = max(1, tracks[i].length)
        let line = NoodleTrack(corners: [CGPoint(x: 0.6, y: 0.6), CGPoint(x: 0.6 + length, y: 0.6)])
        var options = NoodlePose.Options()
        options.tapersTail = !engine.level.noodles[i].isTwoHeaded
        let p = NoodlePose(track: line, from: 0, to: line.length, options: options)
        let image = UIGraphicsImageRenderer(size: CGSize(width: (length + 1.2) * cell, height: 1.2 * cell)).image { renderer in
            let c = renderer.cgContext
            c.scaleBy(x: cell, y: cell)
            paintNoodle(c, i, p, mood: .open)
        }
        // PORT: draw the face as a separate upright node on top, as head() does. In this skeleton it bends with the body.
        return SKTexture(image: image)
    }

    private func bump(_ i: Int, end: Int, blocker: SlurpBlocker) {
        onSound?("bonk")
        onUdo?("hurt")
        guard let node = noodleNodes[i] else { return }
        let noodle = engine.level.noodles[i]
        let dir = end == 1 ? (noodle.dir2 ?? noodle.dir) : noodle.dir
        let reach = (CGFloat(blocker.steps) + 0.30) * cell
        let there = SKAction.moveBy(x: CGFloat(dir.dx) * reach, y: -CGFloat(dir.dy) * reach,
                                    duration: 0.095 + 0.026 * Double(blocker.steps))
        there.timingMode = .easeIn
        let home = SKAction.move(to: node.position, duration: 0.26)
        home.timingMode = .easeOut
        // PORT: move along the body with NoodlePose instead of sliding the whole sprite (lunges() in play.js),
        // 6 stars, screen shake of 4.5 points for 260 ms, "ouch" faces for 700 ms on both noodles.
        node.run(.sequence([there, home]), withKey: "bump")
        if blocker.kind == .noodle { shake(noodleNodes[blocker.id]) }
        if blocker.kind == .topping { shake(toppingNodes[blocker.id]) }
        if blocker.kind == .cloche { shake(lidNodes[blocker.id]) }
    }

    private func shake(_ node: SKNode?) {
        guard let node = node, node.action(forKey: "shake") == nil else { return }
        let a = SKAction.rotate(byAngle: 0.06, duration: 0.05)
        let b = SKAction.rotate(byAngle: -0.12, duration: 0.09)
        node.run(.sequence([a, b, a]), withKey: "shake")
    }

    private func popTopping(_ t: Int) {
        guard let node = toppingNodes.removeValue(forKey: t) else { return }
        onSound?("topping_pop")
        let grow = SKAction.scale(to: 1.35, duration: 0.16)
        grow.timingMode = .easeOut
        let go = SKAction.group([.move(to: mouth, duration: 0.40), .scale(to: 0.3, duration: 0.40), .rotate(byAngle: 5, duration: 0.40)])
        go.timingMode = .easeIn
        node.run(.sequence([grow, go, .removeFromParent()]))
    }

    private func liftLid(_ k: Int) {
        guard let node = lidNodes.removeValue(forKey: k) else { return }
        onSound?("cloche_lift")
        for i in 0..<engine.n where state.alive[i] == 1 && engine.under[i] == k { addNoodle(i) }
        let up = SKAction.group([.moveBy(x: 0, y: cell * 6, duration: 0.62), .scale(by: 1.3, duration: 0.62), .fadeOut(withDuration: 0.62)])
        up.timingMode = .easeIn
        node.run(.sequence([up, .removeFromParent()]))
    }

    // MARK: Calls from the screen

    func revive() {
        state = SlurpEngine.revive(state)
        onHearts?(state.hearts)
        onUdo?("idle")
    }

    /// Glows on the best free noodle. Returns false when there is nothing to show; then no hint may be used up.
    @discardableResult
    func showHint() -> Bool {
        guard let move = engine.hint(state), let node = noodleNodes[move.i] else { return false }
        onSound?("hint")
        let pulse = SKAction.sequence([.scale(to: 1.10, duration: 0.25), .scale(to: 1.0, duration: 0.25)])
        node.run(.repeat(pulse, count: 6), withKey: "hint")
        return true
    }
}

/// A straight noodle picture bent along a pose with SKWarpGeometryGrid. One node, one texture, one draw call.
final class FlyingNoodle: SKSpriteNode {
    private static let columns = 36
    private let unit: CGFloat
    private let source: [SIMD2<Float>]

    init(texture: SKTexture, cell: CGFloat) {
        unit = cell
        var grid: [SIMD2<Float>] = []
        for row in 0...1 {
            for column in 0...FlyingNoodle.columns {
                grid.append(SIMD2<Float>(Float(column) / Float(FlyingNoodle.columns), Float(row)))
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

    /// `place` turns cell coordinates into scene points. The picture is 1.2 cells high, so half of that is the edge of the strip.
    func follow(_ pose: NoodlePose, place: (CGPoint) -> CGPoint) {
        let last = pose.count - 1
        var bottom: [SIMD2<Float>] = []
        var top: [SIMD2<Float>] = []
        let resting = NoodlePose.width / 2
        for column in 0...FlyingNoodle.columns {
            // The picture has 0.6 cells of air at both ends, so the first and last columns reach past the ends of the pose.
            let f = CGFloat(column) / CGFloat(FlyingNoodle.columns) * CGFloat(last)
            let i = min(last, Int(f.rounded()))
            let half = 0.6 * pose.halfWidths[i] / resting
            var p = pose.points[i]
            if column == 0 || column == FlyingNoodle.columns {
                let sign: CGFloat = column == 0 ? -1 : 1
                p.x += sign * -pose.normals[i].dy * 0.6
                p.y += sign * pose.normals[i].dx * 0.6
            }
            let a = place(CGPoint(x: p.x - pose.normals[i].dx * half, y: p.y - pose.normals[i].dy * half))
            let b = place(CGPoint(x: p.x + pose.normals[i].dx * half, y: p.y + pose.normals[i].dy * half))
            bottom.append(SIMD2<Float>(Float(a.x / size.width), Float(a.y / size.height)))
            top.append(SIMD2<Float>(Float(b.x / size.width), Float(b.y / size.height)))
        }
        warpGeometry = SKWarpGeometryGrid(
            columns: FlyingNoodle.columns, rows: 1, sourcePositions: source, destinationPositions: bottom + top)
    }
}
