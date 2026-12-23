import UIKit

/// Short vibrations. Respects the game's own Vibration switch (`isOn`, from settings.hapticsOn);
/// iOS adds its system setting on top. Never more than 8 in a second (06-EFFECTS-AND-MOTION).
/// New code uses `Sound.play(.bonk)` (sound + haptic) or `Sound.haptic(.medium)`; the named methods stay
/// for old callers.
@MainActor
final class Haptics {
    var isOn = true

    private var limiter = HapticLimiter()
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let selection = UISelectionFeedbackGenerator()
    private let notice = UINotificationFeedbackGenerator()

    init() {
        Sound.register(haptics: self)
    }

    /// Call when a level starts, so the first tap has no delay.
    func prepare() {
        guard isOn else { return }
        light.prepare()
        medium.prepare()
        soft.prepare()
        notice.prepare()
    }

    /// One vibration of the event table (SoundSpec.table) or any other kind.
    func play(_ kind: HapticKind, intensity: CGFloat = 1) {
        guard isOn, kind != .none, limiter.allow(at: ProcessInfo.processInfo.systemUptime) else { return }
        let strength = min(1, max(0, intensity))
        switch kind {
        case .none:
            break
        case .light:
            light.impactOccurred(intensity: strength)
            light.prepare()
        case .medium:
            medium.impactOccurred(intensity: strength)
            medium.prepare()
        case .heavy:
            heavy.impactOccurred(intensity: strength)
        case .soft:
            soft.impactOccurred(intensity: strength)
            soft.prepare()
        case .rigid:
            rigid.impactOccurred(intensity: strength)
        case .selection:
            selection.selectionChanged()
        case .success:
            notice.notificationOccurred(.success)
        case .warning:
            notice.notificationOccurred(.warning)
        case .error:
            notice.notificationOccurred(.error)
        }
    }

    /// Buttons, picking something up.
    func tap() { play(.light) }

    /// Placing, landing, a normal clear.
    func thump() { play(.medium) }

    /// Big clears and celebrations. `strength` from 0 to 1.
    func boom(strength: CGFloat = 1) { play(.heavy, intensity: strength) }

    func tick() { play(.selection) }

    func success() { play(.success) }

    func mistake() { play(.error) }
}
