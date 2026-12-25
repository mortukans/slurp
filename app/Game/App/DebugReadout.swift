#if DEBUG
import QuartzCore
import SpriteKit
import SwiftUI

// R01 review helper, DEBUG builds only, switched on by the launch argument `-uitest`.
// One invisible accessibility element ("dbg.state") on the play screen tells the UI tests (app/SlurpUITests) what the
// board is doing and where to tap. It never draws anything visible, never takes a touch and changes no game state.
// Label, `;`-separated:  mode, st (engine status), ov (open panel), ad (1 = full-screen ad on), h (hearts),
// left (noodles left), nx (screen point of the face of the noodle a hint would pick), bk (a noodle that would bump now),
// fps (main run loop frames in the last second, CADisplayLink), mem (MB, phys_footprint).

enum DebugReadoutSwitch {
    static let isOn = ProcessInfo.processInfo.arguments.contains("-uitest")
}

/// Frames per second of the main run loop (where SpriteKit renders) and the app's memory footprint.
final class DebugFrameMeter: NSObject {
    static let shared = DebugFrameMeter()
    private var link: CADisplayLink?
    private var stamps: [CFTimeInterval] = []

    func start() {
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = link.timestamp
        stamps.append(now)
        while let first = stamps.first, now - first > 1.0 { stamps.removeFirst() }
    }

    var fps: Int { stamps.count }

    var memoryMB: Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return -1 }
        return Double(info.phys_footprint) / 1_048_576
    }
}

extension SlurpBoardScene {
    /// A noodle that is on the board, not covered, not frozen and has no clear way out: tapping it bumps (a bonk).
    /// In the SKView's points, y down. Read only.
    func debugBlockedPointInView() -> CGPoint? {
        guard isBuilt, view != nil, state.status == .play, !finished else { return nil }
        for i in 0..<engine.n where state.alive[i] == 1 && !live.contains(i) && !engine.isCovered(state, i)
            && !engine.isFrozen(state, i) && engine.exitEnd(state, i) < 0 {
            guard i < corners.count, let head = corners[i].last else { continue }
            return convertPoint(toView: convert(scenePoint(head), from: board))
        }
        return nil
    }

    var debugStatus: String {
        switch state.status {
        case .play: return finished ? "done" : "play"
        case .won: return "won"
        case .lost: return "lost"
        }
    }
}

/// The invisible readout. `origin`: the global point of the board view's top left corner.
struct DebugReadout: View {
    @ObservedObject var stage: ShellBoardStage
    let origin: CGPoint
    let overlay: String
    let isShowingAd: Bool
    let mode: String
    /// The wallet, read live (C01 retest: Double coins pays, a revive with coins pays once).
    var coins: () -> Int = { -1 }
    /// An interstitial is on record for the pause between ads.
    var hasAdOnRecord: () -> Bool = { false }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.2)) { _ in
            Rectangle()
                .fill(Color.black.opacity(0.01))
                .frame(width: 2, height: 2)
                .accessibilityElement()
                .accessibilityIdentifier("dbg.state")
                .accessibilityLabel(text)
                .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .onAppear { DebugFrameMeter.shared.start() }
    }

    private var text: String {
        let meter = DebugFrameMeter.shared
        let scene = stage.scene
        func point(_ p: CGPoint?) -> String {
            guard let p = p else { return "-" }
            return String(format: "%.1f,%.1f", p.x + origin.x, p.y + origin.y)
        }
        let parts = [
            "mode=\(mode)",
            "st=\(scene?.debugStatus ?? (stage.failedToLoad ? "loadfail" : "none"))",
            "ov=\(overlay)",
            "ad=\(isShowingAd ? 1 : 0)",
            "h=\(stage.hearts)",
            "left=\(stage.noodlesLeft)",
            "nx=\(point(scene?.coachPointInView()))",
            "bk=\(point(scene?.debugBlockedPointInView()))",
            "fps=\(meter.fps)",
            "sfps=\(scene?.debugRenderFPS ?? 0)",
            String(format: "worst=%.0f", scene?.debugWorstFrameMs ?? 0),
            String(format: "mem=%.1f", meter.memoryMB),
            "c=\(coins())",
            "pz=\(scene?.isPaused == true ? 1 : 0)",
            "star=\(DebugStandIns.starSounds)",
            "ads=\(DebugStandIns.adsShown)",
            "li=\(hasAdOnRecord() ? 1 : 0)",
            "bnok=\(DebugStandIns.bannersLoaded)",
            "bnfail=\(DebugStandIns.bannersFailed)",
            "late=\(DebugStandIns.formsTooLate)"
        ]
        return parts.joined(separator: ";")
    }
}
#endif
