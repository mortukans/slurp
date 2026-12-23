import SwiftUI

/// The switches on the Settings page. The caller saves them (GameSettings / the game's own save).
struct SlurpSettingsValues: Equatable {
    var sound: Bool = true
    var music: Bool = true
    var haptics: Bool = true
    /// Dotted guide line when a noodle is pressed.
    var guideLine: Bool = true
    /// Screen shake on a bump, nothing else. The system Reduce Motion switch turns shaking off as well,
    /// whatever this says.
    var screenShake: Bool = true
    /// Daily Bowl reminder (local notification).
    var reminder: Bool = false
}

/// 20_settings: Settings tab. Sound, Music, Vibration, Guide line, Screen shake, Daily Bowl reminder,
/// How to play, Restore purchases, Ad choices, Privacy, Terms, Contact us, version.
struct SlurpSettingsScreen: View {
    @Binding var values: SlurpSettingsValues
    let coins: Int
    /// Place of the background.
    let world: Int
    /// App version, e.g. "1.0 (12)".
    let version: String
    /// False hides "Ad choices" (no consent form needed for this user, or the player has no ads).
    var showsAdChoices: Bool = true
    let onHowToPlay: () -> Void
    let onRestore: () -> Void
    let onAdChoices: () -> Void
    let onPrivacy: () -> Void
    let onTerms: () -> Void
    let onContact: () -> Void
    var onCoins: (() -> Void)?
    @Environment(\.slurpFeedback) private var feedback

    var body: some View {
        ZStack {
            ScrPageBackground(world: world)
            VStack(spacing: 0) {
                ScrPageHeader(title: L("set.title")) { ScrCoinPill(coins: coins, action: onCoins) }
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 22) {
                        group {
                            ScrSwitch(label: L("set.sound"), isOn: $values.sound)
                            ScrDashedDivider()
                            ScrSwitch(label: L("set.music"), isOn: $values.music)
                            ScrDashedDivider()
                            ScrSwitch(label: L("set.haptics"), isOn: $values.haptics)
                        }
                        group {
                            ScrSwitch(label: L("set.guide"), isOn: $values.guideLine)
                            ScrDashedDivider()
                            ScrSwitch(label: L("set.motion"), isOn: $values.screenShake)
                            ScrDashedDivider()
                            ScrSwitch(label: L("set.notify"), isOn: $values.reminder)
                        }
                        group {
                            row(L("set.how"), onHowToPlay)
                            ScrDashedDivider()
                            row(L("set.restore"), onRestore)
                            if showsAdChoices {
                                ScrDashedDivider()
                                row(L("set.ads"), onAdChoices)
                            }
                            ScrDashedDivider()
                            row(L("set.privacy"), onPrivacy)
                            ScrDashedDivider()
                            row(L("set.terms"), onTerms)
                            ScrDashedDivider()
                            row(L("set.support"), onContact)
                        }
                        Text("\(L("app.name")) \(L("set.version").replacingOccurrences(of: "1.0", with: version))")
                            .font(SlurpFont.body(14))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.85), radius: 3, y: 1)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
            }
        }
        .dynamicTypeSize(...SlurpTypeCap.page)
    }

    private func group<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .background(ScrCardBackground(radius: 26))
    }

    private func row(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button {
            feedback.tap()
            action()
        } label: {
            HStack {
                Text(title)
                    .font(SlurpFont.heavy(17))
                    .foregroundStyle(ScrColor.text)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundStyle(ScrColor.chevron)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct SettingsPreview: View {
    @State var values = SlurpSettingsValues()

    var body: some View {
        SlurpSettingsScreen(
            values: $values, coins: 2505, world: 2, version: "1.0",
            onHowToPlay: {}, onRestore: {}, onAdChoices: {}, onPrivacy: {}, onTerms: {}, onContact: {}, onCoins: {}
        )
        .safeAreaInset(edge: .bottom, spacing: 0) { ScrPreviewTabBar() }
    }
}

#Preview("Settings") { SettingsPreview() }
