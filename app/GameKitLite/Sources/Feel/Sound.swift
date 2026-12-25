import UIKit

/// The one call for game feedback: sound + haptic of an event.
///
///     Sound.play(.button)                  // any button touch-down (GlossyButton does it via slurpFeedback)
///     Sound.play(.popup)                   // a panel or sheet springs in
///     Sound.slurp(cells: 4, combo: 2)      // noodle leaves: slurp_short/long at combo pitch, + combo2 sound
///     Sound.play(.bonk)                    // blocked noodle hits another
///     Sound.play(.win)                     // ducks the music for the sting
///     Sound.haptic(.light)                 // a vibration without a sound
///
/// Events and their files, volume, pitch change and haptic: SoundSpec.table (SoundCatalog.swift).
/// The AudioManager and Haptics of GameServices register themselves when they are created; before that,
/// and in SwiftUI previews, every call does nothing. Settings (sound, music, vibration) are applied by
/// GameServices through `AudioManager.apply` and `Haptics.isOn`. Call from the main thread.
@MainActor
enum Sound {
    private(set) static weak var audio: AudioManager?
    private(set) static weak var haptics: Haptics?

    static func register(audio: AudioManager) {
        Sound.audio = audio
    }

    static func register(haptics: Haptics) {
        Sound.haptics = haptics
    }

    /// Sound and (when `haptic` is true) the event's vibration. `pitch` 1 = as recorded.
    static func play(_ event: SoundEvent, volume: Float = 1, pitch: Float = 1, haptic: Bool = true) {
        #if DEBUG
        if [.star1, .star2, .star3].contains(event) { DebugStandIns.starSounds += 1 }
        #endif
        audio?.play(event: event, volume: volume, pitch: pitch)
        if haptic {
            haptics?.play(event.spec.haptic)
        }
    }

    /// A noodle slides out (06-EFFECTS "The slurp, beat by beat", play.js): slurp_short up to 5 cells,
    /// slurp_long from 6, pitch +6 % per combo step up to step 5, and from combo 2 the combo sound
    /// (combo2 to combo5; longer combos keep combo5). `combo` counts slurps within 1.6 s, 1 = no combo.
    static func slurp(cells: Int, combo: Int = 1) {
        play(SoundEvent.slurp(cells: cells), pitch: SoundSpec.comboPitch(combo))
        if combo >= 2 {
            play(SoundEvent.combo(combo), haptic: false)
        }
    }

    /// A vibration on its own (still respects the Vibration switch and the 8-per-second limit).
    static func haptic(_ kind: HapticKind) {
        haptics?.play(kind)
    }
}
