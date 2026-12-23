import SpriteKit
import UIKit

/// VoiceOver play (C01-23): the scene has no accessibility elements of its own, so the shell puts one button per
/// noodle over the board. Only asked for while VoiceOver runs; nothing here is used otherwise.
extension SlurpBoardScene {
    /// What VoiceOver needs to say about one noodle, and where its face is.
    struct NoodleFacts: Equatable {
        let index: Int
        /// The face (the head) in the SKView's points, origin top left, like coachPointInView().
        let point: CGPoint
        /// Dough name from tokens.json: wheat, beet, spinach, squid, pea, ube, udon, carrot.
        let dough: String
        let dir: SlurpDirection
        let dir2: SlurpDirection?
        let cells: Int
        /// Noodles still to leave before it thaws; nil when not frozen.
        let frozen: Int?
        /// Noodles still to leave before it burns; nil when not a hot pepper noodle.
        let pepper: Int?
        let tied: Bool
    }

    /// Why a noodle cannot leave now, read from the rules (SlurpEngine.blocker).
    enum Obstacle: Equatable {
        case clear
        case frozen(left: Int)
        case covered
        /// What stands in its own way: `steps` free cells before it.
        case thing(SlurpBlocker)
        /// The tied partner (by index) is the stuck one.
        case partner(Int, SlurpBlocker)
    }

    /// Every noodle a finger could tap now (alive, not under a lid), in board order. Empty before layout.
    func noodleFacts() -> [NoodleFacts] {
        guard isBuilt, view != nil, state.status == .play, !finished else { return [] }
        var list: [NoodleFacts] = []
        for i in 0..<engine.n where state.alive[i] == 1 && !live.contains(i) && !engine.isCovered(state, i) {
            guard i < corners.count, let head = corners[i].last else { continue }
            let noodle = engine.level.noodles[i]
            let pepper = noodle.hot.flatMap { state.cool[i] == 0 ? $0 - state.out : nil }
            list.append(NoodleFacts(
                index: i,
                point: convertPoint(toView: convert(scenePoint(head), from: board)),
                dough: look.noodles[noodle.color % look.noodles.count].name,
                dir: noodle.dir,
                dir2: noodle.dir2,
                cells: noodle.path.count,
                frozen: engine.isFrozen(state, i) ? (noodle.ice ?? 0) - state.out : nil,
                pepper: pepper,
                tied: engine.activePartner(state, i) >= 0))
        }
        return list
    }

    /// The dough name of a noodle, for "the beet noodle is in the way".
    func doughName(_ i: Int) -> String {
        return look.noodles[engine.level.noodles[i].color % look.noodles.count].name
    }

    /// Same order of checks as SlurpEngine.tap: lid, ice, own way out (either head), then the tied partner.
    func obstacle(_ i: Int) -> Obstacle {
        guard state.alive[i] == 1 else { return .clear }
        if engine.isCovered(state, i) { return .covered }
        if engine.isFrozen(state, i) { return .frozen(left: (engine.level.noodles[i].ice ?? 0) - state.out) }
        let ends = engine.rays[i].indices
        let blockers = ends.map { engine.blocker(state, i, end: $0) }
        guard blockers.contains(where: { $0 == nil }) else { return blockers[0].map { Obstacle.thing($0) } ?? .clear }
        let j = engine.activePartner(state, i)
        if j >= 0, let stuck = engine.blocker(state, j, end: 0) { return .partner(j, stuck) }
        return .clear
    }

    /// A VoiceOver double tap on a noodle: the same path as a finger lifting off it (act), so rules, sounds,
    /// chopsticks and the save after the move are all the same.
    func tapForVoiceOver(_ i: Int) {
        guard state.status == .play, !finished, now >= touchesOpenAt else { return }
        onTouch?()
        act(i, end: 0)
    }
}
