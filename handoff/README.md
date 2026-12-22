# Slurp! Noodle Escape

A puzzle game for iPhone. A bowl is packed with living noodles. Tap one: if the way in front of its face is clear, Chef Udo slurps it up. Empty the bowl and find the painting on the bottom. 300 levels, a daily bowl, an endless mode. It earns with ads between levels, a subscription and small purchases.

## What to do first
1. **Play it.** Open `03_PLAYABLE_PROTOTYPE/index.html` in Safari or Chrome. On a computer make the window as narrow as a phone. It is the real game with placeholder ads.
2. **Look.** `06_SCREENS/00_overview.png`, `02_DESIGN/BRAND-BOOK.pdf` and `07_APP_STORE/` with icon and store pictures.
3. **Start the team.** Read `01_PROMPTS/00-START-HERE.md`. It says which agent gets which prompt and which files, and how the zip rounds work.

## What is in here
| Folder | What |
|---|---|
| 01_PROMPTS | 13 files to copy and paste: start guide, developer, 7 design agents, levels, testing, store, art director |
| 02_DESIGN | Rules of the game, brand book, money plan, all screens, roadmap, colours and texts for code |
| 03_PLAYABLE_PROTOTYPE | The playable game and its source |
| 04_LEVELS | 300 levels, all proven solvable, with generator, solver and tests |
| 05_ART | Sprites, backgrounds, bowls, noodles, paintings, buttons, fonts, and a finished asset folder for Xcode |
| 06_SCREENS | Every screen as a picture, 1170 x 2532 |
| 07_APP_STORE | 3 icons, 6 screenshots, promo picture, logo, texts, keywords, privacy answers, launch plan, 8 ad ideas |
| 08_IOS_STARTER | Swift: rules, tests, ads, purchases, start of the board, and a script that builds the Xcode project |
| 09_AUDIO | Sounds and music |

## What only you can decide or supply
| What | Where it goes | When |
|---|---|---|
| Apple Developer account, Paid Apps Agreement, bank and tax details | App Store Connect | now, it takes days |
| Final name. Checked by web search only. Enter it in App Store Connect and do a trademark search | App Store Connect | now |
| Bundle ID, for example com.yourstudio.slurp | developer | before milestone M0 |
| AdMob account, app ID and four ad unit IDs, European consent message | developer, see `08_IOS_STARTER/GameKitLite/README.md` | before M5 |
| Privacy page, support page and email. Texts to start from are in `07_APP_STORE` | your website | before M7 |
| Public contact address for the EU (trader status) | App Store Connect | before M7 |
| Prices. The proposal is in `02_DESIGN/MONETIZATION.md` | yes or change | before M5 |
| A Mac with Xcode, or an agent that has one, and a real iPhone | | from round 1 |

Search for `OWNER-TO-FILL` in `07_APP_STORE` to find every open line.

## Honest notes
- **The Swift code has not been compiled.** It passes a syntax check only. Expect an hour of fixing at the start.
- **Nobody has played this on a real phone yet**, and difficulty is a calculation, not player data. On the largest boards noodles are small. Watch for wrong taps.
- **The sounds were made by code and nobody has listened to them.** The slurp is the most important sound of the game. Listen to it first, and replace it if it does not make you smile. Prompts for that are in `09_AUDIO/README.md`.
- **Income is not promised.** The table in the money plan is an illustration from published US figures. Installs do not come by themselves.
- The market has many games with a similar rule (tap out what has a clear way). What sets this one apart is the look, the slurp and the calm. Keep those.

## Known open points
- **Store noodles do not match the game.** The big noodles in the logo, screenshots, promo picture and icon C are smooth tubes with ball heads. In the game they are three soft strands with a small face, and the brand book forbids ball heads. Agent 08 should redraw them.
- The 30 paintings are simple flat drawings. They are the main reward, so agent 07 should start with paintings 00 to 09.
- From level 200 a board holds up to 45 noodles and many look alike at first glance. Watch in tests whether late levels feel like searching instead of thinking.
- In one computer test that took free noodles in a random order and never bumped, pepper alone lost 15 of the 300 levels. That is intended pressure; check that it feels fair.
- The prototype does not save a level half way: closing the page in the middle of a bowl starts it again. The app must save after every tap.
- In the prototype, Reduce Motion, VoiceOver, reminders, real purchases, Restore and the legal links do not work yet. They are described for the developer.
- In the Swift board the rim, painting, tie knots, badges, guide line, zoom, Peek, refill card and separate faces are missing. Each place is marked `PORT:`.
- The Swift kit pays coins and gifts differently in three places, see milestone M4 in the developer prompt.
