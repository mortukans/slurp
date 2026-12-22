# iOS starter for Slurp!

A head start for the developer agent, not a finished app. **Nothing here has been compiled.** There was no Swift compiler where it was written. Every file was re-read and passes a Swift syntax parser, which finds missing brackets but not wrong types. Plan an hour for build errors.

| Folder | What | State |
|---|---|---|
| `GameKitLite/` | Shared kit: ads, ad pacing, consent, purchases, saves, coins, sound, reminders, example app shell. Read its README.md | Complete, uncompiled |
| `Game/Rules/SlurpLevel.swift` | Reads levels.json | Complete |
| `Game/Rules/SlurpEngine.swift` | The rules, hint and solver, a line by line port of `engine.js` | Complete, checked by tests below |
| `Game/Rules/BoardFactory.swift` | Daily Bowl and Midnight Menu boards. Runs the original `gen.js` in JavaScriptCore, so boards are the same as in the prototype | Complete |
| `Game/Board/NoodleGeometry.swift` | Tracks, poses, outlines of noodles | Complete port of the geometry in `noodle.js` |
| `Game/Board/NoodlePainter.swift` | Draws noodles and faces with Core Graphics | Complete port, compare by eye |
| `Game/Board/SlurpBoardScene.swift` | SpriteKit board: touch, slurp, bump, toppings, lids | Skeleton. Every open spot is marked `PORT:` |
| `Game/Board/SlurpBoardView.swift` | SwiftUI view and model around the scene | Skeleton |
| `Game/App/` | App entry, own save data, economy numbers | Complete |
| `Game/Tests/` | 43 moves, 20 solutions, 300 levels, 20 generated boards | Ready to run |
| `Game/Project/` | StoreKit test file with the names and amounts of Slurp! | Ready |
| `Game/Resources/` | engine.js, gen.js, tokens.json, remote_config.json with Slurp's own numbers | Ready |

## Start, on a Mac with Xcode 26.2 or newer
1. `brew install xcodegen`
2. `08_IOS_STARTER/make-app.sh ~/Desktop/SlurpApp com.yourstudio.slurp` copies kit, game code, levels, pictures, sounds and fonts into one project folder.
3. `cd ~/Desktop/SlurpApp && xcodegen generate && open Slurp.xcodeproj`
4. Cmd+B, fix what the compiler finds. Cmd+U, all tests must pass. If a test disagrees with the Swift code, the Swift code is wrong.
5. Run. Start argument `-preview` shows the app without ads and consent windows.

Then follow the milestones in `01_PROMPTS/01-DEVELOPER-AGENT.md`.

## Known gaps
- The bowl is a plain rounded box. `BowlPainter` (port of `bowl.js` and `pictures.js`) is the first thing to write.
- A flying noodle bends one picture of a straight noodle, face included. The face must become its own node.
- `AudioManager` plays one file per event. `sounds.json` lists variants; add a random pick.
- The kit's coins differ from the design in three places. They are listed in the developer prompt, milestone M4.
