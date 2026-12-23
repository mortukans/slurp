import SpriteKit
import SwiftUI

/// 22_rule_card: the tiny real bowl on the rule card. The boards are the prototype's `DEMO` (app.js `twist()` /
/// play.js `demo()`): a small bento bowl of the current place with the rule's noodles, toppings and lids, drawn by
/// the real board scene (it slides in and breathes). It cannot be touched. Falls back to the still picture.
struct RuleDemoBoard: View {
    let rule: String
    let world: Int

    @State private var scene: SlurpBoardScene?
    @State private var failed = false

    var body: some View {
        ZStack {
            if let scene = scene {
                BoardSceneView(scene: scene, isPaused: false, background: .clear)
                    .allowsHitTesting(false)
            } else if failed {
                RuleCardPicture(rule: rule, place: SlurpPlace(rawValue: world) ?? .lanternRamen)
            }
        }
        .accessibilityHidden(true)
        .onAppear {
            guard scene == nil, !failed else { return }
            if let level = RuleDemoBoard.level(for: rule, world: world), let look = try? SlurpLook.load() {
                let new = SlurpBoardScene(level: level, world: world, look: look)
                new.drawsTable = false
                new.showsGuide = false
                scene = new
            } else {
                failed = true
            }
        }
    }

    /// One noodle of the prototype's DEMO list: cells head first, direction, dough colour, extras.
    private struct Noodle {
        var path: [Int]
        var dir: Int
        var color: Int
        var extra: [String: Int] = [:]
    }

    private struct Demo {
        var w: Int
        var h: Int
        var noodles: [Noodle]
        var toppings: [(kind: String, cells: [Int])] = []
        var cloches: [[Int]] = []
    }

    /// app.js `DEMO`, copied as it is.
    private static let demos: [String: Demo] = [
        "topping": Demo(w: 5, h: 3, noodles: [
            Noodle(path: [7, 8, 9], dir: 3, color: 1), Noodle(path: [2, 1, 0], dir: 1, color: 6),
            Noodle(path: [14, 13, 12], dir: 1, color: 2)
        ], toppings: [("fishcake", [5])]),
        "egg": Demo(w: 4, h: 4, noodles: [
            Noodle(path: [0, 1, 2, 3], dir: 3, color: 0), Noodle(path: [4, 8, 12], dir: 0, color: 2)
        ], toppings: [("egg", [6, 7, 10, 11])]),
        "two": Demo(w: 5, h: 3, noodles: [
            Noodle(path: [5, 6, 7, 8, 9], dir: 3, color: 0, extra: ["dir2": 1]), Noodle(path: [0, 1, 2], dir: 3, color: 1),
            Noodle(path: [14, 13, 12], dir: 1, color: 2)
        ]),
        "tie": Demo(w: 5, h: 3, noodles: [
            Noodle(path: [0, 1, 2, 3], dir: 3, color: 6, extra: ["tie": 0]),
            Noodle(path: [8, 7, 6, 5], dir: 1, color: 1, extra: ["tie": 0]),
            Noodle(path: [10, 11, 12], dir: 3, color: 4)
        ]),
        "ice": Demo(w: 5, h: 3, noodles: [
            Noodle(path: [4, 3, 2, 1], dir: 1, color: 6, extra: ["ice": 2]), Noodle(path: [5, 6, 7], dir: 3, color: 1),
            Noodle(path: [14, 13, 12, 11], dir: 1, color: 7)
        ]),
        "hot": Demo(w: 5, h: 3, noodles: [
            Noodle(path: [4, 3, 2, 1], dir: 1, color: 0, extra: ["hot": 3]), Noodle(path: [5, 6, 7, 8], dir: 3, color: 4),
            Noodle(path: [14, 13, 12], dir: 1, color: 2)
        ]),
        "cloche": Demo(w: 5, h: 4, noodles: [
            Noodle(path: [4, 9, 14], dir: 0, color: 5), Noodle(path: [15, 16, 17, 18], dir: 3, color: 0),
            Noodle(path: [6, 7, 8], dir: 3, color: 1)
        ], cloches: [[0, 1, 2, 5, 6, 7, 10, 11, 12]])
    ]

    /// The demo as a level (decoded like levels.json, so it goes through the same checks as every board).
    static func level(for rule: String, world: Int) -> SlurpLevel? {
        guard let demo = demos[rule] else { return nil }
        let object: [String: Any] = [
            "id": 0,
            "world": world,
            "shape": "bento",
            "w": demo.w,
            "h": demo.h,
            "mask": Array(repeating: String(repeating: "1", count: demo.w), count: demo.h),
            "picture": 0,
            "noodles": demo.noodles.map { noodle -> [String: Any] in
                var item: [String: Any] = ["path": noodle.path, "dir": noodle.dir, "color": noodle.color]
                for (key, value) in noodle.extra { item[key] = value }
                return item
            },
            "toppings": demo.toppings.map { ["kind": $0.kind, "cells": $0.cells] as [String: Any] },
            "cloches": demo.cloches.map { ["cells": $0] }
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: object) else { return nil }
        return try? JSONDecoder().decode(SlurpLevel.self, from: data)
    }
}

#Preview("Rule demo, tie") {
    RuleDemoBoard(rule: "tie", world: 2)
        .frame(width: 316, height: 190)
        .background(SlurpPalette.panelTop)
}
