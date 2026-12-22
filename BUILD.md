# Slurp! Noodle Escape — build

## How it is built
There is no Mac. The project is compiled only on GitHub Actions (`.github/workflows/ios-ci.yml`,
runner `macos-26`, Xcode 26.6, simulator iPhone 17 Pro).

1. `cd app && xcodegen generate` (project.yml → Slurp.xcodeproj; targets `Slurp` and `SlurpTests`)
2. `xcodebuild build-for-testing test-without-building -scheme Slurp -configuration Debug -destination "platform=iOS Simulator,name=iPhone 17 Pro" CODE_SIGNING_ALLOWED=NO`
3. Screenshots: `gh workflow run ios-ci.yml -R mortukans/slurp --ref main -f screens=true`. The app is launched with
   `-preview -screen <name>` for every name in `app/Scripts/screens.txt` (map, play, win, fail, shop, settings).
4. TestFlight: `testflight.yml` (manual). Release builds run `Scripts/check-config.sh`; the lane passes
   `ALLOW_TEST_ADS=YES`, which turns test-ad findings into warnings. An App Store build needs `ForceTestAds` = false
   in `Resources/Config.plist`.

## M0 / M1 results
CI run: https://github.com/mortukans/slurp/actions/runs/51152282774 (agent/bowl on top of main c416390; same code as main 4c97e74).
`** TEST BUILD SUCCEEDED **`, `** TEST EXECUTE SUCCEEDED **`, 35 tests, 0 failures.

| Suite | Tests | Result |
|---|---|---|
| GameKitLite AdPacerTests | 14 | pass |
| GameKitLite CoreTests | 11 | pass |
| GameKitLite SeededRandomTests | 5 | pass |
| SlurpEngineTests | 4 | pass |
| BoardFactoryTests | 1 | pass |

M1 numbers (lines `[SLURP]` in the CI log):

    [SLURP] single moves: 43/43 match engine.js (state and events)
    [SLURP] solutions: 20/20 win with 0 mistakes, solver route identical in 20/20
    [SLURP] solver: 300/300 levels solved in 2.16 s (limit 5 s)
    [SLURP] boards: daily 12/12, midnight 8/8 match board-vectors.json and are solvable

Warnings in our own code on that run: 4, all in AdMobAdsManager (deprecated `paidEventHandler` and compact banner
size); fixed in 67355e4.

## Tested where
- Simulator on CI only (unit tests, launch screenshots). Not tested on a phone.
- Not tested: real ads, consent form, purchases, Release/TestFlight build.

## Known problems
- The board is still the starter skeleton (`PORT:` marks in SlurpBoardScene.swift); screens are the kit's example screens
  until the screens agents land.
