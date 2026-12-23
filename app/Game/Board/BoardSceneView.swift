import SpriteKit
import SwiftUI
import UIKit

/// Hosts the board scene in our own SKView: presented once, opaque, multitouch on. Pausing stops the scene's actions
/// but keeps the view drawing, so the board never shows an empty grey view.
struct BoardSceneView: UIViewRepresentable {
    let scene: SKScene
    var isPaused: Bool
    var background: UIColor

    func makeUIView(context: Context) -> SKView {
        // At the scene's own size from the start, so presenting it does not resize (and repaint) the board.
        let view = SKView(frame: CGRect(origin: .zero, size: scene.size))
        view.ignoresSiblingOrder = true
        view.isMultipleTouchEnabled = true
        // A clear background (the rule card's demo bowl) needs a see-through view; the play board stays opaque.
        view.allowsTransparency = background.cgColor.alpha < 1
        view.backgroundColor = background
        scene.backgroundColor = background
        view.presentScene(scene)
        return view
    }

    func updateUIView(_ view: SKView, context: Context) {
        if view.scene !== scene {
            scene.backgroundColor = background
            view.presentScene(scene)
        }
        if scene.isPaused != isPaused { scene.isPaused = isPaused }
    }
}
