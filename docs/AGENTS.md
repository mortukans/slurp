# Slurp! build team — ownership, contracts, CI

Source of truth: `handoff/` (the designer package). Read `handoff/01_PROMPTS/01-DEVELOPER-AGENT.md`
first; it is the spec. Rules: `handoff/03_PLAYABLE_PROTOTYPE/src/engine.js` wins on rules,
`app/Resources/tokens.json` on colours/sizes/timing, the prototype on look and feel,
`handoff/06_SCREENS/*.png` (1170x2532) on screen layout, `handoff/02_DESIGN/strings.en.json` on texts.

There is NO Mac here. Code is compiled only on GitHub Actions (macOS runner):
- `gh workflow run ios-ci.yml -R mortukans/slurp --ref <your-branch>` builds the app + runs unit tests.
  Add `-f screens=true` to also save simulator screenshots (artifact `ci-output`).
- Then `gh run list -R mortukans/slurp --workflow ios-ci.yml --branch <your-branch> -L 1` and
  `gh run watch <id> -R mortukans/slurp --exit-status` (it takes ~10-20 min), then
  `gh run view <id> -R mortukans/slurp --log | grep -E "error:|failed|Executed"`.
- A run only proves anything once `main` compiles. Filter compiler errors to YOUR files.
- macOS runners are scarce: batch your fixes, do not dispatch more than one run at a time per branch.

## Ownership (never edit a file you do not own; ask the lead instead)

| Owner | Paths |
|---|---|
| **Wave 2 (from 2026-12-22, main = fc73231)** | |
| shell (integrator) | `app/Game/App/`, `app/GameKitLite/Sources/App/`, `app/Scripts/screens.txt` |
| board | `app/Game/Board/` (incl. `Bowl/`), `app/Game/Rules/` (rules logic must stay identical to engine.js) |
| progress | `app/Game/Progress/` (new): coins, gifts, Daily Bowl / Midnight Menu state, streaks, unlocks, tutorial + rule-card triggers; pure Swift + tests in `app/GameTests/Progress*` |
| money | `app/GameKitLite/Sources/Ads/`, `app/GameKitLite/Sources/Store/`, `app/GameKitLite/Sources/Core/Ad*.swift`, `app/Products.storekit`, `app/Resources/Config.plist`, `app/Resources/remote_config.json` |
| feel | `app/GameKitLite/Sources/Feel/`, `app/Resources/audio/`, `app/Game/UI/` and `app/Game/Screens/` (only accessibility/Dynamic Type/Reduce Motion fixes and strings) |
| lead | `project.yml`, `.github/`, `docs/`, anything else; ask the lead |

Cross-owner needs: the shell wires everything. Others expose small public APIs (documented at the top of
their main file) and tell the lead what the shell must call. Do not edit another owner's files; if you need
a change there, put it in your report.
New folders under `app/Game/` are picked up by XcodeGen automatically (no project.yml change).

## Shared UI contract (implemented by ui-kit in `app/Game/UI/Kit/`, used by everyone)

```swift
// Colours from tokens.json "colors" (the kit's Theme also reads tokens.json)
enum SlurpPalette { static let ink, inkSoft, cream, creamDeep, cardLip, night, title, hudPill, gold: Color }
enum GlossyColor: String, CaseIterable { case green, red, amber, teal, plum, grey }   // tokens colors.button
struct GlossyButton: View {        // lip sinks 5 pt when pressed, haptic tap
    init(_ title: String, color: GlossyColor = .green, icon: String? = nil, wide: Bool = true, action: @escaping () -> Void)
}
struct GlossyIconButton: View { init(icon: String, color: GlossyColor = .plum, size: CGFloat = 52, action: @escaping () -> Void) }
struct Panel<Content: View>: View { init(title: String? = nil, onClose: (() -> Void)? = nil, @ViewBuilder content: () -> Content) }
struct Ribbon: View { init(_ text: String, color: GlossyColor = .red) }
struct Pill: View { init(_ text: String, icon: String? = nil) }             // dark HUD pill (coins, hearts, level)
struct Tile<Content: View>: View { init(selected: Bool = false, locked: Bool = false, @ViewBuilder content: () -> Content) }
struct Toast: ViewModifier { }  extension View { func toast(_ text: Binding<String?>) -> some View }
struct ScrimOverlay<Content: View>: View { init(@ViewBuilder content: () -> Content) }  // dimmed full-screen overlay
enum SlurpFont { static func display(_ size: CGFloat) -> Font; static func body(_ size: CGFloat) -> Font; static func heavy(_ size: CGFloat) -> Font } // DynaPuff 700 / Nunito 800 / Nunito 900
func L(_ key: String) -> String   // text from strings.en.json via String(localized:) fallback to the json
```
Images: use `Image("<asset name>")` from `app/Resources/Assets.xcassets` (see its folders: Sprites, UI, Faces,
Paintings, Bowls, Backgrounds, AppIcon). Every screen view takes plain values + closures (no global singletons),
so the integrator can wire it into `AppShell`, e.g. `MapScreen(progress: MapState, onPlay: (Int) -> Void, ...)`.
Every screen gets a `#Preview`.

## Definition of done for every agent
Your branch compiles on CI together with current `main` (rebase on main before the final run), no
warnings in your files, and you report: files, what matches the reference picture, what does not, "not tested" where true.
