import SpriteKit
import SwiftUI

/// Sample boards for previews and screenshots (masks copied from levels.json).
enum BowlSamples {
    static let level26 = BowlBoard(id: 26, w: 9, h: 11, shape: "round", mask: [
        "000111000", "011111110", "011111110", "111111111", "111111111", "111111111",
        "111111111", "111111111", "011111110", "011111110", "000111000"])
    static let level262 = BowlBoard(id: 262, w: 12, h: 16, shape: "soft", mask: [
        "011111111110", "011111111110"] + Array(repeating: "111111111111", count: 12) + ["011111111110", "011111111110"])
    static let heart = BowlBoard(id: 51, w: 8, h: 10, shape: "heart", mask: [
        "01111110", "11111111", "11111111", "11111111", "11111111", "11111111", "11111111", "01111110", "00111100", "00011000"])
    static let star = BowlBoard(id: 153, w: 12, h: 14, shape: "star", mask: [
        "000001100000", "000001100000", "000011110000", "000011110000", "111111111111", "111111111111", "011111111110",
        "001111111100", "000111111000", "000111111000", "000111111000", "001111111100", "001110011100", "001100001100"])
    static let fish = BowlBoard(id: 20, w: 12, h: 8, shape: "fish", mask: [
        "001111100011", "011111110111", "111111110111", "111111111110", "111111111110", "111111110111", "011111110111", "001111100011"])
    static let crown = BowlBoard(id: 264, w: 12, h: 15, shape: "crown", mask: [
        "000001100000", "000001100000", "110001100011", "110011110011", "111011110111"] + Array(repeating: "111111111111", count: 10))
}

/// Several bowls side by side, both faces, for comparing with 04...09_play_*.png and 10_win.png.
struct BowlGallery: View {
    struct Item: Identifiable {
        let id = UUID()
        let title: String
        let image: UIImage
    }

    let items: [Item]

    init(scale: CGFloat = 2) {
        func bowl(_ title: String, _ board: BowlBoard, _ style: Int, _ world: Int, _ picture: Int, _ face: BowlPainter.Face, cell: CGFloat) -> Item {
            let image = BowlPainter.render(board: board, cellSize: cell, rimWidth: 13.5, style: BowlStyle.all[style], world: world,
                                           painting: picture, face: face, scale: scale)
            return Item(title: title, image: image)
        }
        var list = [
            bowl("26 lantern full", BowlSamples.level26, 0, 1, 2, .full, cell: 20),
            bowl("26 lantern empty", BowlSamples.level26, 0, 1, 2, .empty, cell: 20),
            bowl("262 royal full", BowlSamples.level262, 5, 6, 26, .full, cell: 13),
            bowl("262 royal empty", BowlSamples.level262, 5, 6, 26, .empty, cell: 13),
            bowl("heart nonna full", BowlSamples.heart, 1, 2, 5, .full, cell: 20),
            bowl("heart nonna empty", BowlSamples.heart, 1, 2, 5, .empty, cell: 20),
            bowl("star orbit full", BowlSamples.star, 4, 5, 15, .full, cell: 14),
            bowl("star orbit empty", BowlSamples.star, 4, 5, 15, .empty, cell: 14),
            bowl("fish lagoon full", BowlSamples.fish, 3, 4, 1, .full, cell: 14),
            bowl("crown celadon empty", BowlSamples.crown, 2, 3, 25, .empty, cell: 12),
        ]
        for (i, style) in BowlStyle.all.enumerated() {
            list.append(Item(title: style.id, image: BowlPainter.plate(side: 110, style: style, painting: i * 2 + 1, face: i % 2 == 0 ? .empty : .full, scale: scale)))
        }
        items = list
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 8)], spacing: 8) {
                ForEach(items) { item in
                    VStack(spacing: 2) {
                        Image(uiImage: item.image)
                        Text(item.title).font(.caption2).foregroundStyle(.white)
                    }
                }
            }
            .padding(8)
        }
        .background(Color(red: 0.33, green: 0.18, blue: 0.12))
    }
}

/// A board-sized SpriteKit scene with one BowlNode; tap to drain, tap again to fill.
final class BowlPreviewScene: SKScene {
    private var bowl: BowlNode?

    override func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 0.33, green: 0.18, blue: 0.12, alpha: 1)
        anchorPoint = .zero
        let board = BowlSamples.level26
        // fit() works y down; the scene is y up, so flip the origin.
        let fit = BowlPainter.fit(board: board, in: CGRect(origin: .zero, size: size), rimWidth: 13.5)
        let images = BowlPainter.render(board: board, cellSize: fit.cellSize, rimWidth: 13.5, style: BowlStyle.all[0],
                                        world: 1, painting: 2, scale: view.contentScaleFactor)
        let node = BowlNode(images: images)
        node.position = CGPoint(x: fit.origin.x, y: size.height - fit.origin.y)
        addChild(node)
        bowl = node
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let bowl = bowl else { return }
        if bowl.isEmpty { bowl.showFull() } else { bowl.drain() }
    }
}

#Preview("Bowls") {
    BowlGallery()
}

#Preview("Drain") {
    SpriteView(scene: {
        let scene = BowlPreviewScene(size: CGSize(width: 390, height: 560))
        scene.scaleMode = .resizeFill
        return scene
    }())
    .frame(width: 390, height: 560)
}
