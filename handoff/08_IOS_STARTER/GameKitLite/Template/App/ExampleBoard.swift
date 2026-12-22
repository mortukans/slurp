import SpriteKit
import SwiftUI

/// A tiny stand-in game: tap every dot to win, miss three times to fail. Delete it once the real board exists.
/// It shows how a SpriteKit scene talks to PlaySession.
struct ExampleBoard: View {
    @ObservedObject private var session: PlaySession
    private let isPaused: Bool
    @State private var scene: ExampleScene

    init(session: PlaySession, isPaused: Bool) {
        _session = ObservedObject(wrappedValue: session)
        self.isPaused = isPaused
        let scene = ExampleScene(size: CGSize(width: 390, height: 600))
        scene.scaleMode = .resizeFill
        scene.session = session
        _scene = State(initialValue: scene)
    }

    var body: some View {
        SpriteView(scene: scene, isPaused: isPaused, options: [.allowsTransparency])
            .onChange(of: session.revives) { _, _ in
                scene.giveBackOneMiss()
            }
    }
}

final class ExampleScene: SKScene {
    weak var session: PlaySession?
    private var dotsLeft = 0
    private var misses = 0
    private var hasBuilt = false

    override func didMove(to view: SKView) {
        backgroundColor = .clear
        guard !hasBuilt else { return }
        hasBuilt = true
        buildBoard()
    }

    private func buildBoard() {
        var random = SeededRandom(seed: session?.seed ?? 1)
        dotsLeft = 6
        for _ in 0..<dotsLeft {
            let dot = SKShapeNode(circleOfRadius: 34)
            dot.name = "dot"
            dot.fillColor = SKColor(hue: CGFloat(random.nextDouble()), saturation: 0.7, brightness: 1, alpha: 1)
            dot.lineWidth = 0
            let x = 50 + CGFloat(random.nextDouble()) * max(1, size.width - 100)
            let y = 50 + CGFloat(random.nextDouble()) * max(1, size.height - 100)
            dot.position = CGPoint(x: x, y: y)
            addChild(dot)
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first, let session = session, session.report == nil else { return }
        let point = touch.location(in: self)
        session.reportMove()
        if let dot = nodes(at: point).first(where: { $0.name == "dot" }) {
            dot.name = nil
            dotsLeft -= 1
            let squash = SKAction.scaleX(to: 1.3, y: 0.7, duration: 0.07)
            let pop = SKAction.group([SKAction.scale(to: 0.1, duration: 0.14), SKAction.fadeOut(withDuration: 0.14)])
            pop.timingMode = .easeIn
            dot.run(SKAction.sequence([squash, pop, SKAction.removeFromParent()]))
            if dotsLeft == 0 {
                session.reportWin(stars: max(1, 3 - misses), score: 6)
            }
        } else {
            misses += 1
            if misses >= 3 {
                session.reportFail(score: 6 - dotsLeft)
            }
        }
    }

    func giveBackOneMiss() {
        misses = max(0, misses - 1)
    }
}
