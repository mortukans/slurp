import SwiftUI
import UIKit

/// A small full bowl with three noodles in it, as `bowlImg(style, world, pic, size, true)` in app.js draws the rim tiles
/// (15_rims) and the Daily Bowl picture (12_daily). The bowl pictures in Assets.xcassets/Bowls are broth only (B-035).
enum NoodleBowlArt {
    /// app.js bowlImg: three bent noodles on a 5 x 5 cell board, tail first.
    private static let paths: [[CGPoint]] = [
        [CGPoint(x: 0.7, y: 2), CGPoint(x: 1.5, y: 1.2), CGPoint(x: 2.6, y: 1.5), CGPoint(x: 3.8, y: 1.3)],
        [CGPoint(x: 4.2, y: 2.3), CGPoint(x: 3.2, y: 2.9), CGPoint(x: 2.1, y: 2.2), CGPoint(x: 1, y: 3.1)],
        [CGPoint(x: 1.3, y: 3.9), CGPoint(x: 2.4, y: 3.5), CGPoint(x: 3.3, y: 3.9), CGPoint(x: 4, y: 3.2)]
    ]
    /// Dough of each noodle, by place (app.js bowlImg).
    private static let colors: [[Int]] = [[0, 1, 6], [0, 2, 1], [6, 4, 1], [6, 7, 1], [4, 0, 1], [0, 5, 1]]
    /// The place a rim belongs to; bought rims use place 1, as the prototype's rim page does.
    private static let worlds: [String: Int] = ["lantern": 1, "nonna": 2, "celadon": 3, "lagoon": 4, "orbit": 5, "royal": 6]

    private static var cache: [String: UIImage] = [:]
    private static let look: SlurpLook? = try? SlurpLook.load()

    /// `bowl_<rim>_full` with its noodles; any other name is shown as it is.
    static func picture(_ name: String) -> Image {
        if let image = image(name) { return Image(uiImage: image) }
        return Image(name)
    }

    static func image(_ name: String) -> UIImage? {
        if let known = cache[name] { return known }
        guard name.hasPrefix("bowl_"), name.hasSuffix("_full"), let bowl = UIImage(named: name),
              let look = look, !look.noodles.isEmpty else { return nil }
        let rim = String(name.dropFirst("bowl_".count).dropLast("_full".count))
        let world = worlds[rim] ?? 1
        // The bowl picture is the whole canvas of bowlImg: 5 cells of 1.13, two rims of 0.95 and 0.1 of air.
        let cell = bowl.size.width / (5 * 1.13 + 2 * 0.95 + 0.1)
        let broth = BowlBroth.of(world: world).oil
        let format = UIGraphicsImageRendererFormat()
        format.scale = bowl.scale
        let image = UIGraphicsImageRenderer(size: bowl.size, format: format).image { renderer in
            bowl.draw(in: CGRect(origin: .zero, size: bowl.size))
            let c = renderer.cgContext
            c.translateBy(x: bowl.size.width / 2, y: bowl.size.height / 2)
            c.scaleBy(x: cell, y: cell)
            c.translateBy(x: -2.5, y: -2.5)
            for (k, corners) in paths.enumerated() {
                let track = NoodleTrack(corners: corners, radius: 0.5)
                let pose = NoodlePose(track: track, from: 0, to: track.length)
                NoodlePainter.shadow(c, pose, alpha: 0.3)
                let color = colors[world - 1][k]
                // nocut in app.js: both ends round, no face.
                NoodlePainter.body(c, pose, dough: look.noodles[color % look.noodles.count], colorIndex: color,
                                   broth: broth, isTwoHeaded: true)
            }
        }
        cache[name] = image
        return image
    }
}
