import SpriteKit
import UIKit
import os

// MARK: - Board API for the shell (read this first)
//
// Make:   let scene = SlurpBoardScene(level: level, world: world, look: try SlurpLook.load(), hearts: 3)
// Host:   BoardSceneView(scene: scene, isPaused: paused, background: color)   (BoardSceneView.swift), or any SKView.
//         The scene fills the board area under Udo; its size follows the view (resizeFill). Set `mouth` after layout.
//
// Callbacks, all on the main thread:
//   onMove(moves)               every tap that did something (slurp, bump, chopsticks lift); `moves` counts this board
//   onMistake(mistakes, hearts) a bump (when it lands, after the lunge) or a pepper burn
//   onHearts(hearts)            hearts changed (bump lands, burn, revive)
//   onNoodlesLeft(left)
//   onSlurp(count, combo)       noodles that left on one tap; combo step (taps within timing.comboWindow)
//   onWin(stars)                the bowl is empty: drain, confetti, then timing.winPanelDelay later this fires
//   onFail(left)                timing.failPanelDelay after the bump that took the last heart (800 ms after a burn)
//   onHelperUsed(helper)        .hint when a hint shows, .chopsticks when a noodle was really lifted, .peek when peek starts
//   onSound(name)               names from 09_AUDIO/sounds.json (slurp_short, slurp_long, bonk, ice_crack, topping_pop,
//                               broth_drop, cloche_lift, burn, hint, win, combo2...combo5)
//   onHaptic(kind)              .tap .slurp .bump .burn .frozen .win
//   onUdo(mood)                 open, chew, hurt, happy, worry, idle
//   onMessage(kind, number)     "frozen" (noodles to go), "covered", "burned"
// Settings: mouth (scene points), tool, bowlStyle (nil = the world's own rim), reduceMotion, showsGuide, drawsTable.
// Calls:    showHint() -> Bool, showPeek() -> Bool, setChopsticks(_:), revive(), ignoreTouchesBriefly().
// Tutorial: coachPointInView() -> CGPoint?  the face of the noodle to tap now (a free one, as a hint would pick),
//           in the SKView's points with y down; nil before the scene is on screen or when nothing is free.
// VoiceOver: noodleFacts(), obstacle(_:), tapForVoiceOver(_:)   (SlurpBoardScene+Access.swift, C01-23).
// Helpers never cost anything inside the scene: count them down in onHelperUsed.

/// Timing from tokens.json "timing", in milliseconds. Defaults are the prototype's numbers.
struct SlurpTiming: Decodable {
    var press = 90.0
    var anticipation = 70.0
    var slurpMin = 420.0
    var slurpMax = 660.0
    var slurpTailLag = 0.1
    var slurpTotalFactor = 1.26
    var bumpOut = 95.0
    var bumpOutPerCell = 26.0
    var bumpBack = 260.0
    var toppingFly = 560.0
    var clocheLift = 620.0
    var boardIntro = 620.0
    var noodleIntroEach = 330.0
    var drain = 850.0
    var winPanelDelay = 1500.0
    var failPanelDelay = 620.0
    var comboWindow = 1600.0
    var gulp = 260.0
    var idleRippleEvery = [420.0, 1120.0]
    var rippleTravel = 900.0
    var blinkEvery = [1500.0, 5700.0]
    var blink = 130.0
    var shake = 260.0
    var peek = 6000.0

    enum CodingKeys: String, CodingKey {
        case press, anticipation, slurpMin, slurpMax, slurpTailLag, slurpTotalFactor, bumpOut, bumpOutPerCell, bumpBack
        case toppingFly, clocheLift, boardIntro, noodleIntroEach, drain, winPanelDelay, failPanelDelay, comboWindow, gulp
        case idleRippleEvery, rippleTravel, blinkEvery, blink, shake, peek
    }

    init() {}

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        func read(_ key: CodingKeys, _ value: inout Double) {
            if let found = try? box.decodeIfPresent(Double.self, forKey: key) { value = found }
        }
        func read(_ key: CodingKeys, _ value: inout [Double]) {
            if let found = try? box.decodeIfPresent([Double].self, forKey: key), found.count == 2 { value = found }
        }
        read(.press, &press)
        read(.anticipation, &anticipation)
        read(.slurpMin, &slurpMin)
        read(.slurpMax, &slurpMax)
        read(.slurpTailLag, &slurpTailLag)
        read(.slurpTotalFactor, &slurpTotalFactor)
        read(.bumpOut, &bumpOut)
        read(.bumpOutPerCell, &bumpOutPerCell)
        read(.bumpBack, &bumpBack)
        read(.toppingFly, &toppingFly)
        read(.clocheLift, &clocheLift)
        read(.boardIntro, &boardIntro)
        read(.noodleIntroEach, &noodleIntroEach)
        read(.drain, &drain)
        read(.winPanelDelay, &winPanelDelay)
        read(.failPanelDelay, &failPanelDelay)
        read(.comboWindow, &comboWindow)
        read(.gulp, &gulp)
        read(.idleRippleEvery, &idleRippleEvery)
        read(.rippleTravel, &rippleTravel)
        read(.blinkEvery, &blinkEvery)
        read(.blink, &blink)
        read(.shake, &shake)
        read(.peek, &peek)
    }
}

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
    let timing: SlurpTiming

    enum CodingKeys: String, CodingKey { case noodles, broth, timing }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        noodles = try box.decode([NoodleDough].self, forKey: .noodles)
        broth = try box.decode([Broth].self, forKey: .broth)
        timing = (try? box.decodeIfPresent(SlurpTiming.self, forKey: .timing)) ?? SlurpTiming()
    }

    static func load(bundle: Bundle = .main) throws -> SlurpLook {
        guard let url = bundle.url(forResource: "tokens", withExtension: "json") else {
            throw LevelStoreError.fileMissing("tokens")
        }
        return try JSONDecoder().decode(SlurpLook.self, from: Data(contentsOf: url))
    }
}

/// The play board: bowl, noodles, toppings, lids, and every motion of play.js.
/// Rule number one: `apply` changes the state at once, animation follows. Input never waits.
final class SlurpBoardScene: SKScene {
    enum Tool { case tap, chopsticks }
    enum Helper { case hint, chopsticks, peek }
    enum Buzz { case tap, slurp, bump, burn, frozen, win }

    // MARK: Hooks (see the list at the top of the file)

    var onMove: ((Int) -> Void)?
    var onMistake: ((Int, Int) -> Void)?
    var onHearts: ((Int) -> Void)?
    var onNoodlesLeft: ((Int) -> Void)?
    var onSlurp: ((Int, Int) -> Void)?
    var onWin: ((Int) -> Void)?
    var onFail: ((Int) -> Void)?
    var onHelperUsed: ((Helper) -> Void)?
    var onSound: ((String) -> Void)?
    var onHaptic: ((Buzz) -> Void)?
    var onUdo: ((String) -> Void)?
    var onMessage: ((String, Int) -> Void)?
    /// A finger came down on the board while it is played.
    var onTouch: (() -> Void)?
    /// Pinch or pan moved the board (the tutorial hand follows its noodle).
    var onView: (() -> Void)?

    /// Where Udo's mouth is, in scene points (it may be above the scene). The screen sets it after layout.
    var mouth = CGPoint(x: 195, y: 700)
    var tool: Tool = .tap
    /// The player's rim. nil = the world's own (BowlStyle.auto).
    var bowlStyle: BowlStyle? {
        didSet { if isBuilt && bowlStyle != oldValue { bowlKey = ""; rebuild() } }
    }
    /// The painting on the bottom. nil = the one of the level file (boards from gen.js have none, app.js sets it).
    var painting: Int?
    /// Shorter and fewer animations: no shake, ripple, confetti or breathing; flights are a 200 ms fade, the drain a fade.
    var reduceMotion = UIAccessibility.isReduceMotionEnabled
    /// Settings "Screen shake": only the shaking after a bump or a burn. Everything else keeps moving.
    var shakesScreen = true
    /// The dotted line while a finger is down (settings "guide").
    var showsGuide = true
    /// The table of the place under the bowl. Off when the screen paints its own background behind a clear scene.
    var drawsTable = true {
        didSet { if isBuilt && drawsTable != oldValue { rebuild() } }
    }

    // MARK: State

    private(set) var state: SlurpState
    let engine: SlurpEngine
    let look: SlurpLook
    let world: Int
    var timing: SlurpTiming { return look.timing }
    private(set) var moves = 0

    var cell: CGFloat = 40
    /// Board-local position of the top left corner of cell 0.
    var origin = CGPoint.zero
    var rimCells: CGFloat = 0.3
    var corners: [[CGPoint]] = []
    var tracks: [NoodleTrack] = []
    var mids: [CGPoint] = []
    var ties: [Tie] = []
    var isBuilt = false
    var hasEntered = false
    /// When the board was first shown. A size change right after that plays the intro again.
    var enteredAt: TimeInterval = 0

    struct Tie {
        let i: Int
        let j: Int
        let point: CGPoint
        let angle: CGFloat
    }

    struct Press {
        var noodle: Int
        var end: Int
    }

    // Node tree: scene > shaker (shake) > board (zoom, pan) > layers. Particles and steam live in the shaker.
    let shaker = SKNode()
    let board = SKNode()
    var tableNode: SKSpriteNode?
    var bowlNode: BowlNode?
    var bowlKey = ""
    #if DEBUG
    /// Board frames rendered in the last second and the longest frame in it (ms), for the test readout.
    var debugRenderFPS = 0
    var debugWorstFrameMs = 0.0
    private var debugFrames = 0
    private var debugWindowStart: TimeInterval = 0
    private var debugLastFrame: TimeInterval = 0
    private var debugWorst = 0.0
    #endif
    let bowlLayer = SKNode()
    let shadowLayer = SKNode()
    let glowLayer = SKNode()
    let noodleLayer = SKNode()
    let knotLayer = SKNode()
    let guideLayer = SKNode()
    let faceLayer = SKNode()
    let toppingLayer = SKNode()
    let lungeLayer = SKNode()
    let lidLayer = SKNode()
    let badgeLayer = SKNode()
    let flightLayer = SKNode()
    let steamLayer = SKNode()
    let fxLayer = SKNode()
    let textLayer = SKNode()

    var noodleNodes: [Int: SKSpriteNode] = [:]
    var shadowNodes: [Int: SKSpriteNode] = [:]
    var faceNodes: [Int: [FaceNode]] = [:]
    var poses: [Int: NoodlePose] = [:]
    var boxes: [Int: CGRect] = [:]
    var toppingNodes: [Int: SKNode] = [:]
    var lidNodes: [Int: SKNode] = [:]
    var knotNodes: [Int: SKSpriteNode] = [:]
    var badgeNodes: [Int: SKSpriteNode] = [:]
    var badgeKeys: [Int: String] = [:]
    var pressNodes: [SKNode] = []
    var hintNodes: [SKNode] = []
    var peekNodes: [SKNode] = []

    var moods: [Int: (mood: NoodlePainter.Mood, until: TimeInterval)] = [:]
    var lookAt: (point: CGPoint, until: TimeInterval)?
    /// Noodles on the move (slurp or bump); they cannot be tapped.
    var live = Set<Int>()
    /// Noodles whose bump has not landed yet: the heart is lost when the lunge hits (impact).
    var bumpsInFlight = Set<Int>()
    var flights = 0
    var ending = false
    var finished = false
    var failSent = false
    var combo = 0
    var comboAt: TimeInterval = -100
    var particleCount = 0
    var zoom: CGFloat = 1
    var peekUntil: TimeInterval = 0
    var hint: SlurpMove?
    let faces = FaceCache()

    var press: Press?
    var activeTouches: [ObjectIdentifier: CGPoint] = [:]
    var pinch: (distance: CGFloat, zoom: CGFloat)?
    var drag: (start: CGPoint, position: CGPoint)?
    /// Touches are ignored until this moment (system uptime). Same as GUARD in play.js.
    var touchesOpenAt: TimeInterval = 0

    var now: TimeInterval { return ProcessInfo.processInfo.systemUptime }

    init(level: SlurpLevel, world: Int, look: SlurpLook, hearts: Int = SlurpEngine.maxHearts, resume: SlurpState? = nil) {
        let engine = SlurpEngine(level: level)
        self.engine = engine
        self.look = look
        self.world = world
        self.state = resume ?? engine.start(hearts: hearts)
        super.init(size: CGSize(width: 390, height: 560))
        scaleMode = .resizeFill
        anchorPoint = .zero
        corners = level.noodles.map { SlurpBoardScene.corners(for: $0, w: level.w) }
        tracks = corners.map { NoodleTrack(corners: $0) }
        mids = tracks.map { $0.point(at: $0.length * 0.5) }
        ties = SlurpBoardScene.ties(engine)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("Create the scene in code")
    }

    override func didMove(to view: SKView) {
        view.ignoresSiblingOrder = true
        view.isMultipleTouchEnabled = true
        ignoreTouchesBriefly()
        guard !isBuilt else { return }
        // C01-24/26: take the view's real size before the first build, so the board is not painted once at the
        // stage's guess (390 x 520) and again at once at the real size (measured: 3 builds per level open).
        if view.bounds.width > 20, view.bounds.height > 20 { size = view.bounds.size }
        isBuilt = true
        enteredAt = now
        addChild(shaker)
        shaker.addChild(board)
        let layers: [SKNode] = [bowlLayer, shadowLayer, glowLayer, noodleLayer, knotLayer, guideLayer, faceLayer,
                                toppingLayer, lungeLayer, lidLayer, badgeLayer, flightLayer]
        for (index, layer) in layers.enumerated() {
            layer.zPosition = CGFloat(index * 100)
            board.addChild(layer)
        }
        steamLayer.zPosition = 1500
        fxLayer.zPosition = 1600
        textLayer.zPosition = 1700
        shaker.addChild(steamLayer)
        shaker.addChild(fxLayer)
        addChild(textLayer)
        rebuild()
        startRipples()
        playIntro()
    }

    #if DEBUG
    override func update(_ currentTime: TimeInterval) {
        super.update(currentTime)
        if debugLastFrame > 0 { debugWorst = max(debugWorst, (currentTime - debugLastFrame) * 1000) }
        debugLastFrame = currentTime
        debugFrames += 1
        if currentTime - debugWindowStart >= 1 {
            debugRenderFPS = debugFrames
            debugWorstFrameMs = debugWorst
            debugFrames = 0
            debugWorst = 0
            debugWindowStart = currentTime
        }
    }
    #endif

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard isBuilt, abs(size.width - oldSize.width) >= 1 || abs(size.height - oldSize.height) >= 1 else { return }
        // C01-24: several size changes in one layout pass (SwiftUI settles in steps) cost one build, at the last size.
        guard !isRebuildPending else { return }
        isRebuildPending = true
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.isRebuildPending = false
            guard self.size != self.builtSize else { return }
            self.rebuild()
            // The view got its real size just after the board appeared: `rebuild` threw the pouring noodles away.
            if self.moves == 0, self.now - self.enteredAt < 0.7 {
                self.hasEntered = false
                self.playIntro()
            }
        }
    }
    private var isRebuildPending = false
    /// The size of the last finished build.
    private var builtSize = CGSize.zero

    // MARK: Coordinates. Cells have y down as in the engine, SpriteKit has y up.

    /// Cell point to a point in `board`.
    func scenePoint(_ p: CGPoint) -> CGPoint {
        return CGPoint(x: origin.x + p.x * cell, y: origin.y - p.y * cell)
    }

    func cellPoint(_ p: CGPoint) -> CGPoint {
        return CGPoint(x: (p.x - origin.x) / cell, y: (origin.y - p.y) / cell)
    }

    /// Cell point to a point in the shaker (for particles).
    func fxPoint(_ p: CGPoint) -> CGPoint {
        return shaker.convert(scenePoint(p), from: board)
    }

    static func center(_ cell: Int, _ w: Int) -> CGPoint {
        return CGPoint(x: CGFloat(cell % w) + 0.5, y: CGFloat(cell / w) + 0.5)
    }

    /// Tail first. The face end leans 0.13 cell towards the way out, the tail sticks out 0.10 (prepare() in play.js).
    static func corners(for noodle: SlurpNoodle, w: Int) -> [CGPoint] {
        var p = noodle.path.map { center($0, w) }
        p.reverse()
        let head = p[p.count - 1]
        p.append(CGPoint(x: head.x + CGFloat(noodle.dir.dx) * 0.13, y: head.y + CGFloat(noodle.dir.dy) * 0.13))
        if let second = noodle.dir2 {
            let tail = p[0]
            p.insert(CGPoint(x: tail.x + CGFloat(second.dx) * 0.13, y: tail.y + CGFloat(second.dy) * 0.13), at: 0)
        } else if p.count > 1 {
            let a = p[0], b = p[1]
            p[0] = CGPoint(x: a.x + (a.x - b.x) * 0.10, y: a.y + (a.y - b.y) * 0.10)
        }
        return p
    }

    /// Where the chive knot of two tied noodles sits: a shared cell edge, away from the heads.
    static func ties(_ engine: SlurpEngine) -> [Tie] {
        let level = engine.level
        let w = level.w
        var out: [Tie] = []
        for i in 0..<engine.n {
            let j = engine.partner[i]
            guard j > i else { continue }
            var best: (head: Int, x: CGFloat, y: CGFloat, a: CGFloat)?
            for a in level.noodles[i].path {
                for z in level.noodles[j].path {
                    let dx = z % w - a % w
                    let dy = z / w - a / w
                    guard abs(dx) + abs(dy) == 1 else { continue }
                    let head = a == level.noodles[i].path[0] || z == level.noodles[j].path[0] ? 1 : 0
                    let v = (head: head, x: CGFloat(a % w) + 0.5 + CGFloat(dx) / 2, y: CGFloat(a / w) + 0.5 + CGFloat(dy) / 2,
                             a: atan2(CGFloat(dy), CGFloat(dx)))
                    if best == nil || v.head < best!.head { best = v }
                }
            }
            if let b = best { out.append(Tie(i: i, j: j, point: CGPoint(x: b.x, y: b.y), angle: b.a)) }
        }
        return out
    }

    // MARK: Building

    func rebuild() {
        guard size.width > 20, size.height > 20 else { return }
        builtSize = size
        #if DEBUG
        // C01-24: how long building the board takes on the main thread (bowl and noodles painted twice).
        let perfStart = CACurrentMediaTime()
        defer {
            let ms = (CACurrentMediaTime() - perfStart) * 1000
            Logger(subsystem: "lv.slurp.app", category: "perf").notice("[PERF] rebuild level=\(self.engine.level.id, privacy: .public) size=\(Int(self.size.width), privacy: .public)x\(Int(self.size.height), privacy: .public) ms=\(String(format: "%.1f", ms), privacy: .public)")
        }
        #endif
        let bowlBoard = BowlBoard(level: engine.level)
        let rim: CGFloat = size.height < 480 ? 11.5 : 13.5
        let fit = BowlPainter.fit(board: bowlBoard, in: CGRect(origin: .zero, size: size), rimWidth: rim)
        guard fit.cellSize > 4 else { return }
        cell = fit.cellSize
        origin = CGPoint(x: fit.origin.x, y: size.height - fit.origin.y)
        rimCells = rim / cell

        // A rebuild drops everything in flight. A bump thrown away mid-lunge still reports its lost heart (B-015).
        let droppedBump = !bumpsInFlight.isEmpty
        bumpsInFlight.removeAll()
        for layer in [shadowLayer, glowLayer, noodleLayer, knotLayer, guideLayer, faceLayer, toppingLayer, lungeLayer,
                      lidLayer, badgeLayer, flightLayer, steamLayer, fxLayer, textLayer] {
            layer.removeAllChildren()
            layer.removeAllActions()
        }
        noodleNodes = [:]
        shadowNodes = [:]
        faceNodes = [:]
        poses = [:]
        boxes = [:]
        toppingNodes = [:]
        lidNodes = [:]
        knotNodes = [:]
        badgeNodes = [:]
        badgeKeys = [:]
        pressNodes = []
        hintNodes = []
        peekNodes = []
        press = nil
        hint = nil
        live.removeAll()
        flights = 0
        particleCount = 0
        zoom = 1
        board.setScale(1)
        board.position = .zero
        shaker.position = .zero
        shaker.setScale(1)
        shaker.alpha = 1

        let scale = view?.contentScaleFactor ?? 2
        let style = bowlStyle ?? BowlStyle.auto(world: world)
        let key = "\(cell)|\(rim)|\(style.id)|\(scale)"
        if key != bowlKey || bowlNode == nil {
            bowlNode?.removeFromParent()
            let images = BowlPainter.render(board: bowlBoard, cellSize: cell, rimWidth: rim, style: style, world: world,
                                            painting: painting ?? engine.level.picture, scale: scale)
            let node = BowlNode(images: images)
            bowlLayer.addChild(node)
            bowlNode = node
            bowlKey = key
            faces.clear()
        }
        bowlNode?.position = origin
        if state.status == .won {
            bowlNode?.showEmpty(shine: !reduceMotion)
        }
        buildTable()

        for i in 0..<engine.n where state.alive[i] == 1 && !engine.isCovered(state, i) { addNoodle(i) }
        for (t, _) in engine.level.toppings.enumerated() where state.top[t] == 1 { addTopping(t) }
        for (k, _) in engine.level.cloches.enumerated() where state.lid[k] == 1 { addLid(k) }
        refreshKnots()
        refreshBadges()
        if state.status != .won { startSteam() }
        if droppedBump {
            onHearts?(state.hearts)
            onMistake?(state.mistakes, state.hearts)
        }
        if ending && flights == 0 { finish() }
        // A finished board that comes back (killed app, or a rebuild that dropped the last bump) must still end.
        if state.status == .won && !finished { finish() }
        if state.status == .lost { fail(after: timing.failPanelDelay / 1000) }
    }

    private func buildTable() {
        tableNode?.removeFromParent()
        tableNode = nil
        guard drawsTable else { return }
        let image = BoardArt.table(world: world, size: size)
        let node = SKSpriteNode(texture: SKTexture(image: image), size: size)
        node.anchorPoint = .zero
        node.zPosition = -100
        addChild(node)
        tableNode = node
    }

    func dough(_ i: Int) -> NoodleDough {
        let noodle = engine.level.noodles[i]
        let plain = look.noodles[noodle.color % look.noodles.count]
        if engine.isFrozen(state, i) { return plain.iced }
        if noodle.hot != nil && state.cool[i] == 0 { return .pepper }
        return plain
    }

    var oil: String {
        return (look.broth.first { $0.world == world } ?? look.broth[0]).oil
    }

    func pose(_ i: Int, thin: CGFloat = 1) -> NoodlePose {
        var options = NoodlePose.Options()
        options.thin = thin
        options.tapersTail = !engine.level.noodles[i].isTwoHeaded
        options.seed = CGFloat(i) * 2.4
        return NoodlePose(track: tracks[i], from: 0, to: tracks[i].length, options: options)
    }

    /// Body with its pepper glow or ice shell. No face: faces are their own nodes.
    func paintBody(_ c: CGContext, _ i: Int, _ p: NoodlePose, _ d: NoodleDough) {
        let noodle = engine.level.noodles[i]
        if d == .pepper { NoodlePainter.hotGlow(c, p) }
        NoodlePainter.body(c, p, dough: d, colorIndex: noodle.color, broth: oil, isTwoHeaded: noodle.isTwoHeaded)
        if d.name.hasSuffix("-ice") { NoodlePainter.iceShell(c, p) }
    }

    func box(of p: NoodlePose, margin: CGFloat = 0.75) -> CGRect {
        let xs = p.points.map(\.x)
        let ys = p.points.map(\.y)
        let x0 = (xs.min() ?? 0) - margin, y0 = (ys.min() ?? 0) - margin
        return CGRect(x: x0, y: y0, width: (xs.max() ?? 0) + margin - x0, height: (ys.max() ?? 0) + margin - y0)
    }

    /// Paints in cell units (y down) and returns a sprite that sits on `box`.
    func paint(_ box: CGRect, _ draw: (CGContext) -> Void) -> SKSpriteNode {
        let pixels = CGSize(width: box.width * cell, height: box.height * cell)
        let cellSize = cell
        let image = UIGraphicsImageRenderer(size: pixels).image { renderer in
            let c = renderer.cgContext
            c.scaleBy(x: cellSize, y: cellSize)
            c.translateBy(x: -box.minX, y: -box.minY)
            draw(c)
        }
        let node = SKSpriteNode(texture: SKTexture(image: image), size: pixels)
        node.position = scenePoint(CGPoint(x: box.midX, y: box.midY))
        return node
    }

    /// Each resting noodle is painted once into its own texture, and again only when it thaws or cools.
    func addNoodle(_ i: Int) {
        removeNoodle(i)
        let p = pose(i)
        let b = box(of: p)
        let d = dough(i)
        // Lag on full bowls: shadow and body in ONE texture, so a board of 40 noodles blends 40 big transparent sprites
        // per frame instead of 80. The shadow keeps its offset and softness; it now falls on the noodle beside it.
        let body = paint(b) { [self] c in
            NoodlePainter.shadow(c, p)
            paintBody(c, i, p, d)
        }
        noodleLayer.addChild(body)
        noodleNodes[i] = body
        poses[i] = p
        boxes[i] = b

        let noodle = engine.level.noodles[i]
        var list: [FaceNode] = []
        var ends: [CGPoint] = [p.points[p.count - 1]]
        if noodle.isTwoHeaded { ends.append(p.points[0]) }
        for point in ends {
            let face = FaceNode()
            face.position = scenePoint(point)
            faceLayer.addChild(face)
            list.append(face)
        }
        faceNodes[i] = list
        refreshFace(i)
        startBlinking(i)
    }

    func removeNoodle(_ i: Int) {
        noodleNodes.removeValue(forKey: i)?.removeFromParent()
        shadowNodes.removeValue(forKey: i)?.removeFromParent()
        for face in faceNodes.removeValue(forKey: i) ?? [] { face.removeFromParent() }
    }

    // MARK: Faces

    func mood(_ i: Int) -> NoodlePainter.Mood {
        if let m = moods[i], m.until > now { return m.mood }
        if engine.isFrozen(state, i) { return .sleep }
        if engine.level.noodles[i].hot != nil && state.cool[i] == 0 { return .sweat }
        if let p = press, p.noodle == i || engine.activePartner(state, p.noodle) == i { return .open }
        return .idle
    }

    func faceTexture(_ i: Int, mood: NoodlePainter.Mood, dir: CGVector, lookY: CGFloat = 0) -> SKTexture {
        let noodle = engine.level.noodles[i]
        let d = dough(i)
        let isDark = noodle.color == 3 && d == look.noodles[3]
        return faces.texture(dough: d, isDark: isDark, mood: mood, dir: dir, look: lookY, cell: cell)
    }

    func faceTexture(dough d: NoodleDough, color: Int, mood: NoodlePainter.Mood, dir: CGVector) -> SKTexture {
        let isDark = color == 3 && d == look.noodles[3]
        return faces.texture(dough: d, isDark: isDark, mood: mood, dir: dir, look: 0, cell: cell)
    }

    func refreshFace(_ i: Int, blink: Bool = false) {
        guard let list = faceNodes[i], let p = poses[i] else { return }
        let noodle = engine.level.noodles[i]
        var m = mood(i)
        if blink && m == .idle { m = .blink }
        let pressed = press.map { $0.noodle == i || engine.activePartner(state, $0.noodle) == i } ?? false
        for (k, face) in list.enumerated() {
            let dir = k == 0 ? noodle.dir : (noodle.dir2 ?? noodle.dir)
            var lookY: CGFloat = 0
            if k == 0, let target = lookAt, target.until > now {
                let head = p.points[p.count - 1]
                let dx = target.point.x - head.x, dy = target.point.y - head.y
                let distance = max(0.001, hypot(dx, dy))
                let lateral = dy / distance
                lookY = lateral > 0.4 ? 1 : (lateral < -0.4 ? -1 : 0)
            }
            face.sprite.texture = faceTexture(i, mood: m, dir: CGVector(dx: dir.dx, dy: dir.dy), lookY: lookY)
            face.sprite.size = CGSize(width: FaceCache.side * cell, height: FaceCache.side * cell)
            face.sprite.setScale(pressed ? 1.13 : 1)
        }
    }

    func setMood(_ i: Int, _ m: NoodlePainter.Mood, for seconds: TimeInterval) {
        moods[i] = (m, now + seconds)
        refreshFace(i)
        run(.sequence([.wait(forDuration: seconds + 0.01), .run { [weak self] in self?.refreshFace(i) }]))
    }

    /// Blink every 1.5 to 5.7 s (each noodle its own rhythm), 130 ms; and a slow breath of 3% on the face.
    private func startBlinking(_ i: Int) {
        guard let list = faceNodes[i], let first = list.first else { return }
        let range = timing.blinkEvery[1] - timing.blinkEvery[0]
        let every = (timing.blinkEvery[0] + Double((i * 7919) % max(1, Int(range)))) / 1000
        let blink = SKAction.sequence([
            .wait(forDuration: every - timing.blink / 1000),
            .run { [weak self] in self?.refreshFace(i, blink: true) },
            .wait(forDuration: timing.blink / 1000),
            .run { [weak self] in self?.refreshFace(i) }
        ])
        first.run(.sequence([.wait(forDuration: Double((i * 37) % 100) / 100 * every), .repeatForever(blink)]), withKey: "blink")
        guard !reduceMotion else { return }
        for face in list {
            let up = SKAction.scale(to: 1.03, duration: 1.32)
            up.timingMode = .easeInEaseOut
            let down = SKAction.scale(to: 0.97, duration: 1.32)
            down.timingMode = .easeInEaseOut
            face.run(.sequence([.wait(forDuration: Double((i * 37) % 100) / 100 * 2.64), .repeatForever(.sequence([up, down]))]),
                     withKey: "breath")
        }
    }

    // MARK: Toppings, lids, knots, badges

    func rect(of cells: [Int]) -> CGRect {
        let w = engine.w
        let a = cells[0], z = cells[cells.count - 1]
        let x0 = a % w, y0 = a / w
        return CGRect(x: CGFloat(x0), y: CGFloat(y0), width: CGFloat(z % w - x0 + 1), height: CGFloat(z / w - y0 + 1))
    }

    func addTopping(_ t: Int) {
        let topping = engine.level.toppings[t]
        let r = rect(of: topping.cells)
        let side = r.width * (r.width > 1 ? 1.02 : 1.08) * cell
        let node = SKNode()
        node.position = scenePoint(CGPoint(x: r.midX, y: r.midY))
        let shadow = SKSpriteNode(texture: BoardArt.softEllipse, size: CGSize(width: side * 0.88, height: side * 0.84))
        shadow.position = CGPoint(x: 0.06 * cell, y: -0.15 * cell)
        shadow.color = SKColor(red: 20 / 255, green: 4 / 255, blue: 10 / 255, alpha: 1)
        shadow.colorBlendFactor = 1
        shadow.alpha = 0.34
        shadow.name = "shadow"
        node.addChild(shadow)
        let sprite = SKSpriteNode(imageNamed: topping.kind)
        sprite.size = CGSize(width: side, height: side)
        sprite.zPosition = 1
        sprite.name = "sprite"
        node.addChild(sprite)
        toppingLayer.addChild(node)
        toppingNodes[t] = node
    }

    func addLid(_ k: Int) {
        let r = rect(of: engine.level.cloches[k].cells)
        let node = SKNode()
        node.position = scenePoint(CGPoint(x: r.midX, y: r.midY))
        let shadow = SKSpriteNode(texture: BoardArt.roundedShadow(width: r.width, height: r.height, cell: cell))
        shadow.position = CGPoint(x: 0.06 * cell, y: -0.18 * cell)
        shadow.name = "shadow"
        node.addChild(shadow)
        let tray = SKSpriteNode(texture: BoardArt.lidTray(width: r.width, height: r.height, cell: cell))
        tray.zPosition = 1
        tray.name = "tray"
        node.addChild(tray)
        let lid = SKSpriteNode(imageNamed: "cloche")
        let side = min(r.width, r.height) * 1.10 * cell
        lid.size = CGSize(width: side, height: side)
        lid.zPosition = 2
        tray.addChild(lid)
        lidLayer.addChild(node)
        lidNodes[k] = node
    }

    func tieIsOn(_ t: Tie) -> Bool {
        return state.alive[t.i] == 1 && state.alive[t.j] == 1 && state.loose[t.i] == 0 && state.loose[t.j] == 0
            && !live.contains(t.i) && !live.contains(t.j)
            && !engine.isCovered(state, t.i) && !engine.isCovered(state, t.j)
    }

    func refreshKnots() {
        for (k, t) in ties.enumerated() {
            if tieIsOn(t) {
                guard knotNodes[k] == nil else { continue }
                let node = SKSpriteNode(texture: BoardArt.knot(cell: cell))
                node.position = scenePoint(t.point)
                node.zRotation = -t.angle
                knotLayer.addChild(node)
                knotNodes[k] = node
            } else {
                knotNodes.removeValue(forKey: k)?.removeFromParent()
            }
        }
    }

    /// Ice and pepper counters on the middle of the noodle.
    func refreshBadges(pop: Bool = false) {
        for i in 0..<engine.n {
            let noodle = engine.level.noodles[i]
            var key: String?
            var kind = "ice"
            var value = 0
            if state.alive[i] == 1 && !live.contains(i) && !engine.isCovered(state, i) {
                if let ice = noodle.ice, state.out < ice {
                    value = ice - state.out
                    key = "ice\(value)"
                } else if let hot = noodle.hot, state.cool[i] == 0 {
                    kind = "hot"
                    value = hot - state.out
                    key = "hot\(value)"
                }
            }
            guard let found = key else {
                badgeNodes.removeValue(forKey: i)?.removeFromParent()
                badgeKeys.removeValue(forKey: i)
                continue
            }
            guard badgeKeys[i] != found else { continue }
            badgeNodes.removeValue(forKey: i)?.removeFromParent()
            let scale = max(0.95, 27 / cell)
            let art = BoardArt.badge(text: "\(value)", hot: kind == "hot", unit: cell * scale)
            let node = SKSpriteNode(texture: SKTexture(image: art.image))
            node.anchorPoint = art.anchor
            node.position = scenePoint(mids[i])
            badgeLayer.addChild(node)
            badgeNodes[i] = node
            badgeKeys[i] = found
            if pop && !reduceMotion {
                node.run(.sequence([.scale(to: 1.28, duration: 0.13), .scale(to: 1, duration: 0.13)]))
            }
            if kind == "hot" && value <= 2 && !reduceMotion {
                let a = SKAction.scale(to: 1.10, duration: 0.14)
                let b = SKAction.scale(to: 0.92, duration: 0.14)
                node.run(.repeatForever(.sequence([a, b])), withKey: "pulse")
            }
        }
    }

    // MARK: Touch

    /// 300 ms after a board opens or a panel closes, so the second half of a double tap on Next or Got it never hits a noodle.
    func ignoreTouchesBriefly() {
        touchesOpenAt = now + 0.3
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard state.status == .play, !finished, now >= touchesOpenAt else { return }
        onTouch?()
        for touch in touches { activeTouches[ObjectIdentifier(touch)] = touch.location(in: self) }
        if activeTouches.count >= 2 {
            setPress(nil)
            drag = nil
            let points = Array(activeTouches.values.prefix(2))
            pinch = (max(1, hypot(points[0].x - points[1].x, points[0].y - points[1].y)), zoom)
            return
        }
        guard let touch = touches.first else { return }
        setPress(pick(touch.location(in: board)))
        drag = (touch.location(in: self), board.position)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches where activeTouches[ObjectIdentifier(touch)] != nil {
            activeTouches[ObjectIdentifier(touch)] = touch.location(in: self)
        }
        if let p = pinch, activeTouches.count >= 2 {
            let points = Array(activeTouches.values.prefix(2))
            let distance = hypot(points[0].x - points[1].x, points[0].y - points[1].y)
            let mid = CGPoint(x: (points[0].x + points[1].x) / 2, y: (points[0].y + points[1].y) / 2)
            zoomBoard(at: mid, to: p.zoom * distance / p.distance)
            return
        }
        guard let touch = touches.first else { return }
        let location = touch.location(in: self)
        if zoom > 1, let d = drag, hypot(location.x - d.start.x, location.y - d.start.y) > 12 {
            setPress(nil)
            board.position = CGPoint(x: d.position.x + location.x - d.start.x, y: d.position.y + location.y - d.start.y)
            clampView()
            return
        }
        guard let current = press else { return }
        let found = pick(touch.location(in: board))
        if let f = found, f.noodle == current.noodle {
            press?.end = f.end
        } else {
            setPress(nil)     // slide off to cancel, no cost
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches { activeTouches.removeValue(forKey: ObjectIdentifier(touch)) }
        if activeTouches.count < 2 { pinch = nil }
        if activeTouches.isEmpty { drag = nil }
        guard let current = press else { return }
        setPress(nil)
        // B-014: a finger held while Pause opened must not tap under the pause panel (play.js up() checks !S.paused).
        guard !isPaused else { return }
        act(current.noodle, end: current.end)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        activeTouches.removeAll()
        pinch = nil
        drag = nil
        setPress(nil)
    }

    // MARK: Calls from the screen

    /// - Parameter hearts: what ProgressModel.revive returned (remote config reviveHearts, B-023).
    func revive(hearts: Int = 2) {
        state = SlurpEngine.revive(state, hearts: hearts)
        failSent = false
        onHearts?(state.hearts)
        onUdo?("idle")
        ignoreTouchesBriefly()
    }

    func setChopsticks(_ on: Bool) {
        tool = on ? .chopsticks : .tap
    }

    /// The tutorial hand's target: the face (the end that can leave) of the noodle a hint would show, in the SKView's
    /// points (origin top left). Nil before layout, while the scene is not in a view, or when no noodle is free.
    func coachPointInView() -> CGPoint? {
        guard isBuilt, view != nil, state.status == .play, !finished, let move = engine.hint(state),
              move.i < corners.count, state.alive[move.i] == 1, let tail = corners[move.i].first,
              let head = corners[move.i].last else { return nil }
        let end = move.end == 1 ? tail : head
        return convertPoint(toView: convert(scenePoint(end), from: board))
    }

    // MARK: From rules to motion

    func act(_ i: Int, end: Int = 0) {
        guard state.status == .play, !finished, !isPaused, !live.contains(i), state.alive[i] == 1 else { return }
        endIntro()
        clearHint()
        lookAt = (mids[i], now + 1.1)
        let result: (state: SlurpState, events: [SlurpEvent])
        if tool == .chopsticks {
            result = engine.pluck(state, i)
            guard !result.events.isEmpty else {
                onMessage?("covered", 0)
                return
            }
            tool = .tap
            onHelperUsed?(.chopsticks)
        } else {
            result = engine.tap(state, i, end: end)
        }
        apply(result, tapped: i)
        for k in faceNodes.keys where k != i { refreshFace(k) }
        run(.sequence([.wait(forDuration: 1.12), .run { [weak self] in
            guard let self = self else { return }
            for k in self.faceNodes.keys { self.refreshFace(k) }
        }]), withKey: "look")
    }

    func apply(_ result: (state: SlurpState, events: [SlurpEvent]), tapped i: Int) {
        let events = result.events
        guard !events.isEmpty else { return }
        // Movers must see the noodle as it looked before.
        var k = 0
        var going = 0
        for event in events {
            switch event {
            case .slurp(let noodle, let end, _):
                fly(noodle, end: end, delay: Double(k) * 0.06, plucked: false)
                k += 1
                going += 1
            case .pluck(let noodle):
                fly(noodle, end: 0, delay: Double(k) * 0.06, plucked: true)
                k += 1
                going += 1
            default:
                break
            }
        }
        let before = state
        state = result.state
        var bumped = false
        for event in events {
            switch event {
            case .covered(_, let cloche):
                jiggleLid(cloche)
                onSound?("ice_crack")
                onMessage?("covered", 0)
            case .frozen(_, let left):
                onSound?("ice_crack")
                onHaptic?(.frozen)
                onMessage?("frozen", left)
                if let node = badgeNodes[i], !reduceMotion {
                    node.run(.sequence([.scale(to: 1.28, duration: 0.13), .scale(to: 1, duration: 0.13)]))
                }
            case .bonk(_, let who, let end, let blocker):
                combo = 0
                bumped = true
                lunge(who, end: end, blocker: blocker)
            case .slurp, .pluck:
                break
            case .pop(let topping):
                popTopping(topping)
            case .lift(let cloche):
                liftLid(cloche)
            case .thaw(let noodle):
                thaw(noodle)
            case .burn(let noodle):
                burn(noodle)
            case .won, .lost:
                break
            }
        }
        if going > 0 { slurped(going, tapped: i) }
        if state.out != before.out || state.mistakes != before.mistakes || bumped {
            moves += 1
            onMove?(moves)
        }
        onNoodlesLeft?(state.left)
        refreshKnots()
        refreshBadges(pop: state.out != before.out)
        if peekUntil > now { drawPeek() }
        if state.status == .won {
            ending = true
            if flights == 0 { finish() }
        }
        if state.status == .lost && !bumped { fail(after: 0.8) }
    }

    func fail(after seconds: TimeInterval) {
        guard !failSent else { return }
        failSent = true
        onUdo?("worry")
        let left = state.left
        run(.sequence([.wait(forDuration: seconds), .run { [weak self] in
            guard let self = self, self.state.status == .lost else { return }
            self.onFail?(left)
        }]))
    }
}

/// A face on its own node: upright, cached texture, squashes along the way it moves.
final class FaceNode: SKNode {
    private let squash = SKNode()
    let sprite = SKSpriteNode()

    override init() {
        super.init()
        sprite.zPosition = 1
        squash.addChild(sprite)
        addChild(squash)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("Create the node in code")
    }

    /// `amount` > 0 stretches along `angle` (SpriteKit radians), < 0 squashes. The picture itself stays upright.
    func setSquash(_ amount: CGFloat, angle: CGFloat) {
        squash.zRotation = angle
        squash.xScale = 1 + amount
        squash.yScale = 1 - amount * 0.7
        sprite.zRotation = -angle
    }
}
