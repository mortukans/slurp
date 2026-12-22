# GameKitLite

The shared Swift starter for all five games: ads, consent, purchases, saves, coins, sound, vibration, reminders, rating request and an example app shell. iOS 17+, SwiftUI and SpriteKit, Swift 5 language mode. Third-party code: only Google Mobile Ads (AdMob) and Google UMP (consent), added with Swift Package Manager.

**This code has not been compiled.** There was no Swift compiler where it was written. Every file was re-read for errors and passes a Swift syntax parser, the names of the Google SDK were checked against Google's pages and a published plugin that uses SDK 13.11, and the ad rules and the random generator were tested in JavaScript. A parser does not check types, so expect to fix some build errors in the first hour.

## What the developer agent does first

1. On a Mac with Xcode 26.2 or newer (the minimum for current versions of the Google SDK): `brew install xcodegen`.
2. Make the app folder:
   `tools/new-game.sh Slurp "Slurp!" com.mystudio.slurp <new folder>`
3. Copy the game's files into `Resources`: `levels.json`, `tokens.json` (add the "kit" block shown in `Theme.swift`), `audio/`, `fonts/` (only the two or three used), the sprites into `Assets.xcassets`, the icon as `AppIcon.appiconset/icon-1024.png`, and a `pass_hero` image for the paywall.
4. Run `xcodegen generate`, open the project, press Cmd+B and fix what the compiler finds.
5. Press Cmd+U. The tests cover every ad rule, the random generator, the save file, coins, streaks and level loading.
6. Run the app. `ExampleBoard` is a tiny stand-in game that uses the whole flow. Then replace `ExampleBoard` with the real board and restyle the screens in `AppShell.swift` to match the prototype. Keep the order of the calls.

To see screens without ads, network or consent windows, add the launch argument `-preview`.

### Without XcodeGen

Create a new iOS App in Xcode (SwiftUI, Swift), delete its sample files, and drag in `App`, `GameKitLite/Sources` and `Resources`. Then:

- Add both packages by URL (File, Add Package Dependencies): `https://github.com/googleads/swift-package-manager-google-mobile-ads.git` and `https://github.com/googleads/swift-package-manager-google-user-messaging-platform.git`, "Up to Next Major Version".
- Build settings: Swift Language Version 5, **Default Actor Isolation: nonisolated** (new Xcode projects use MainActor), Other Linker Flags `-ObjC`, iOS 17.0, iPhone, portrait.
- Copy the keys from `Info-plist-keys.md` into the target's Info tab.
- Scheme, Run, Options, StoreKit Configuration: choose `Products.storekit`.
- Add a Run Script phase that calls `Scripts/check-config.sh` with the paths of Config.plist and Info.plist.
- For tests, add a unit test target without a host app that contains `Sources/Core` and `Tests`.

## How the pieces fit

    GameApp ──> GameServices (builds everything) ──> AppShell ──> PlayScreen ──> your board
                                                                     │               │
                                                                AdDirector <── PlaySession (won, failed, moved)
                                                              asks AdPacer, shows through AdsManaging

| File | Job |
|---|---|
| Core/AdPacer, AdRules | The money rules as pure functions. Answer: show, or skip with a reason |
| Ads/AdDirector | The only ad door for game code: `levelEnded`, `watchRewarded`, `showsBanner`, `notePlay` |
| Ads/AdsManager, AdMobAdsManager, AdSlot, MockAdsManager | The ad protocol, AdMob behind it, one preloaded ad with retry, and the fake for previews |
| Ads/BannerSlot | The strip under the board. Same height from level 1, so nothing jumps at level 6 |
| Ads/ConsentManager | Google's form, then Apple's tracking question, then the SDK starts |
| Store/Store, PaywallView | StoreKit 2 and the "Remove ads" screen |
| Core/SaveStore, Economy | The save file with backup, coins, hints, gifts, streaks |
| Core/RemoteConfig | `remote_config.json` in the app, plus an optional file on the web with only the changes |
| Core/LevelStore, SeededRandom, DayClock, ReviewPrompt, Analytics | Level files, the JavaScript-identical random generator, days, rating rule, event list |
| Feel/ | Theme (tokens.json), fonts, glossy button, sound, vibration |
| App/Notifications | Daily puzzle reminder, asked from day 3 |

### How to connect a board

- Read `session.mode`, `session.level` and `session.seed`. Call `reportMove()` on every accepted move, then `reportWin(stars:)` or `reportFail(score:)` once.
- When `session.revives` goes up, give back a heart (or free a pad) and play on.
- Pause everything while `isPaused` is true. That covers ads, overlays and phone calls.
- Hints: `economy.useHint(level:isPass:)`. If it returns nil, offer `services.watchRewarded(.hint)`.
- Port the game's `engine.js` line by line and run `levels/test-vectors.json` as a unit test. If the JavaScript shuffles in another way than `SeededRandom.shuffle`, copy that way.

### Decisions worth knowing

- **"Level" in the ad rules means progress:** the higher of the level being played and the highest level finished. Replaying level 2 does not bring back the ad-free start.
- **Endless runs count as levels for the ad-free start.** Otherwise someone who only plays Rowhouse Classic would never see an ad. So the first possible ad there is at the end of run 4. Switch it off with `endlessRunsCountAsLevels`.
- **App-open ads will be rare.** They need the app to survive 4 hours in the background, and iOS often closes it earlier. A fresh start never shows one, as STANDARD.md asks.
- **Banner size:** the compact adaptive banner is used. Google now prefers a larger one, up to 150 pt high, and marks the compact one as deprecated (it still works). See `bannerSize` in `AdMobAdsManager.swift`.
- **The consent questions come after level 3,** not at first launch, or earlier when the player taps a rewarded offer.
- **Do not create an "IDFA message" in AdMob.** The app asks Apple's tracking question itself; with that message Google's form would ask it instead, at a moment you do not control.
- **Coin amounts, hint price and pack sizes (1,000 / 3,000 / 8,000) are starting values,** not tested economics. Take the numbers from each DESIGN.md and put them in `remote_config.json`.
- **The pass never promises monthly content.** Its ongoing value is 3 free hints and a coin gift every day, which run by themselves. Pass-only skins ship with the game.
- **Store checks run on the phone only.** That is normal for this price range. There is no server that detects tampered phones.

## Set-up steps for the owner, in this order

Do steps 3 to 7 once per game.

1. **Apple Developer Program** membership. In App Store Connect, Business: sign the Paid Apps Agreement and fill in bank and tax details. Without it the products do not load.
2. **AdMob account** at admob.google.com with address and payment details.
3. **AdMob, Apps, Add app:** iOS, one entry per game. Copy the app ID (it contains `~`) to `GADApplicationIdentifier` in `project.yml`.
4. **AdMob, Ad units:** create Banner (automatic refresh 60 s), Interstitial, Rewarded (amount 1, item "reward") and App open. Copy the four IDs (they contain `/`) to `Resources/Config.plist`. Debug builds ignore them and use Google's test ads.
5. **AdMob, Privacy & messaging:** create and publish the European regulations message for the game, with the privacy policy link. Add the US states message too. Do not create the IDFA message.
6. **App Store Connect, your app:** create one subscription group "No-Ads Pass" with `<prefix>.pass.yearly` (€19.99, free trial of 1 week for new subscribers) and `<prefix>.pass.monthly` (€3.99), a non-consumable `<prefix>.removeads.forever` (€7.99), and consumables `<prefix>.coins.small` (€1.99), `.coins.medium` (€4.99), `.coins.large` (€9.99). Each needs a name, a description and a review screenshot. The prefix is `ProductPrefix` in Config.plist. An ID can never be reused, so check the spelling.
7. **App Privacy and age rating:** the answers are in `RELEASE-CHECKLIST.md`.
8. **app-ads.txt:** put a text file at `https://<your domain>/app-ads.txt` with the one line AdMob shows under Apps, View all apps, app-ads.txt. It looks like `google.com, pub-0000000000000000, DIRECT, f08c47fec0942fa0`. The same domain must be the developer website or marketing URL on the App Store page. One file covers all five games.
9. **After the app is live:** link it to its store page in AdMob. Until Google has reviewed it, ads can be limited.

Never tap your own real ads. On your own phone use a Debug build or TestFlight with test ads (`ForceTestAds` true and the build setting `ALLOW_TEST_ADS=YES`).

## What the owner must supply

| Item | Where it goes |
|---|---|
| Apple team ID, bundle ID | `project.yml` |
| AdMob app ID | `project.yml` |
| Four ad unit IDs, product prefix | `Resources/Config.plist` |
| Privacy policy address (must name Google AdMob) | `Resources/Config.plist` and App Store Connect |
| Terms of use address | Preset to Apple's standard licence agreement |
| Support email and support web page | `Resources/Config.plist`, App Store Connect |
| Address for a hosted remote config (optional) | `Resources/Config.plist` |
| A domain for app-ads.txt | The web host |

`Scripts/check-config.sh` stops a release build that still contains placeholders or test IDs.

## Remote config

Host a JSON file on any https address and put that address in Config.plist. It may contain only the values to change, for example `{"ads": {"minGapSeconds": 75}}`. The app reads it at each launch and falls back to the last good copy. Values that would make ads abusive are pushed back to a safe minimum in `AdRules.sanitised()`.

## Checks you can repeat

`node tools/crosscheck.mjs` runs the 60 ad-rule cases (the same file the Swift tests use), a simulation of 12,000 level ends, the random generator, and a comparison of all default numbers. Last result: all good.
