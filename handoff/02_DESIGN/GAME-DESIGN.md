# Slurp! Noodle Escape: game design

For a developer who has never seen the game. The prototype `03_PLAYABLE_PROTOTYPE/index.html` is the reference for look and feel. Where this file and the prototype differ, the prototype wins, except for rules, where `03_PLAYABLE_PROTOTYPE/src/engine.js` wins.

## 1. The game in short
A bowl is packed with living noodles. Each has a face at one end. Tap a noodle: if the straight line in front of its face is clear, it slides out along its own body, whips through the air and is slurped up by Chef Udo. If something is in the way it bumps, and you lose one of 3 hearts. Empty the bowl: the broth runs out and a painting shows on the bottom.

What makes it ours, keep these: noodles with faces, bowls in many shapes, the slurp into Udo's mouth, the painting reveal, food places, toppings as obstacles. Do not turn it into arrows on a white grid.

## 2. Rules
State and functions are in `03_PLAYABLE_PROTOTYPE/src/engine.js` (pure functions). Port that file line by line and check it with `04_LEVELS/test-vectors.json`.

**Board.** A grid of w x h cells. The mask says which cells are inside the bowl. Largest board: 12 x 16.

**Noodle.** A chain of 2 to 16 cells that touch by an edge. The first cell is the head. `dir` is where the head looks.

**Way out (ray).** All cells straight ahead of the head to the edge of the grid. Cells outside the bowl are always free. A cell is blocked by a noodle still in the bowl, a topping still in the bowl, or a closed silver lid (unless the noodle itself is under that lid). A noodle that is already leaving no longer counts, even while it is still seen moving.

**Tap, in this order**
1. Noodle under a closed lid: nothing happens, the lid shakes, text "Clear around the lid first". No heart lost.
2. Frozen noodle: the ice cracks, text says how many to go. No heart lost.
3. Way out clear: the noodle leaves. `out` goes up by 1 (2 for a tied pair).
4. Way out blocked: bump. `mistakes` + 1, hearts - 1 (not in levels 1-5). At 0 hearts the level is lost.

**After noodles leave, in this order:** toppings pop, lids lift, ice thaws, pepper noodles burn, then win or lose is checked. A burn needs a noodle that is still in the bowl, so it can never happen on the move that empties it.

**Special things**

| Rule | How it works | Edge cases |
|---|---|---|
| Topping | Blocks its cells. Pops when no noodle in the bowl touches it by an edge | A frozen or hidden noodle still counts as touching |
| Two heads | Leaves by either end. The half you tap is tried first; if it is blocked and the other end is clear, it uses the other end | Only a bump when both ends are blocked. The bump is shown at the tapped end |
| Tied pair | Tap either one. Both leave, 60 ms apart, only if both ways out are clear of everything, the partner included | If your noodle is clear but the partner is not, the partner bumps. Costs one heart |
| Ice | Frozen until `out` reaches the number. The badge shows how many are left | Thaws at once, can be tapped at once |
| Pepper | Must leave before `out` reaches its number. If not, it burns: one heart, one mistake, then it is a normal noodle | A move that takes it out never burns it |
| Silver lid | Hides a 3x3 or 4x4 block. Lifts when no noodle outside the block touches it | Hidden noodles are not drawn. Lids block other ways out |

**No dead ends.** Taking a noodle out never blocks another, so a free noodle stays free and a level can never become impossible. That is why there is no undo button. Losing is only about bumps and pepper.

**Stars.** 0 mistakes: 3. 1 mistake: 2. More: 1. A revive does not remove mistakes. The best result per level is kept.

## 3. Input
- Finger down picks the nearest noodle within 0.72 cells (up to 0.85 on dense boards). It gets thicker, gets a white outline, opens its mouth, and a dotted white line shows its way out to the edge. The line never tells whether the way is blocked.
- Finger up on the same noodle: tap. Finger moved to another noodle or away: cancelled, no cost. This matters on dense boards where a cell is about 27 points.
- Pinch zooms from 1x to 2.4x, one finger pans when zoomed (12 points of movement cancels the tap).
- The rules answer at once. A second tap works while the first noodle is still in the air. Never lock input for an animation.
- One exception: touches on the board are ignored for 300 ms after a board opens or a panel closes. Otherwise the second half of a double tap on Next, Try again or Got it hits a noodle and can cost a heart.
- After 22 seconds without a tap Udo falls asleep. Any touch wakes him.

## 4. States
`splash > (tutorial levels 1-3) > map > [rule card] > intro > play > (won: drain > ad? > win panel) or (lost > fail panel > revive or ad? > retry / map)`. Pause is possible only in play. The app going to the background pauses the level; the board is saved after every tap so a killed app returns to the same board (the prototype does not do this yet).

## 5. Screens
| Screen | What is on it | Opens |
|---|---|---|
| Splash | Logo (sprite `logo`), Udo behind the big bowl, "Tap to start" | tutorial on first run, else map |
| Tutorial | Levels 1-3 with a text card and Udo's hand. Skip is always there | map |
| Journey map | One long table that changes with each place. Finished bowls are clean and show their painting and stars, coming bowls are full and dim. A noodle grows along the finished path. Big Play button. Left: Daily Bowl, Midnight Menu. Right: Gift, No ads | everything |
| Play | Udo on top, bowl, 3 helpers, banner space. Top left pause and level, top right hearts and noodles left | pause, win, fail |
| Win | Stars, painting, progress to the next painting (10 levels), coins, Double coins, Next | next level, or map after a world ends |
| Fail | Noodles left, revive by ad or 90 coins (once per level), Map, Try again | |
| Daily Bowl | Week row, streak, best streak, Play today | |
| Midnight Menu | Endless mode, opens after level 10 | |
| Bowls | Paintings (30), Rims (12 + "Match the place"), Udo's hats (6, or no hat) | |
| Kitchen | A room with 12 places. Stars pay for things, each gives coins | |
| Shop | Pass, Remove Ads, 3 coin packs, 50 coins for an ad, helpers | |
| No-Ads Pass | Benefits, yearly or monthly, terms, restore. Close button from the first frame | |
| Settings | Sound, Music, Vibration, Guide line, Screen shake, Daily reminder, How to play, Restore, Ad choices, Privacy, Terms, Contact | |

Layout on play, from the top: safe area, 138 points for Udo (92 on small phones, 158 on large), board, helpers 76 (66), banner 50, safe area. The banner space is there from level 1, so nothing moves when banners start.

## 6. Levels
300 levels in 6 places of 50. Every 10th is Hard. Difficulty is a saw-tooth: each group of ten climbs from 62% to 114% of the base line, the Hard one is at 140%, then it drops again. Numbers are in `04_LEVELS/report.md`.

| Levels | Place | New rule | First seen in |
|---|---|---|---|
| 1-50 | Lantern Ramen | toppings, big egg | 12, 23 |
| 51-100 | Trattoria Nonna Lu | two heads | 52 |
| 101-150 | Pho Garden | tied pair | 102 |
| 151-200 | Beach Udon Bar | ice | 152 |
| 201-250 | Zero-G Noodles | pepper | 202 |
| 251-300 | Royal Banquet | silver lid | 252 |

A new rule comes alone on an easy board (42% of the base line), once more on an easy one, then in about 75% of the levels of its place and about 30% later. Levels 1-5 cannot be lost.

**Daily Bowl.** `daily(year, month, day)` in gen.js. Same date, same board for everyone. Monday easiest, Saturday hardest. No server.
**Midnight Menu.** Boards get harder, 3 hearts for the whole run. Difficulty t = min(1, 0.06 + 0.085 x bowls emptied). One continue per run. Score = noodles slurped.
The generator uses mulberry32, the same as `SeededRandom` in GameKitLite. Keep the order of random calls exactly.

## 7. Economy (all values from remote config)
| Thing | Value |
|---|---|
| Start | 150 coins, 3 Hints, 1 Chopsticks, 2 Peeks |
| First win | 10 + 5 per star, Hard + 25, Daily + 30. Playing an old level again: 5. In the tutorial, levels 1 and 2 pay nothing and the win panel after level 3 pays 25 |
| Double coins | the same amount again, for an ad |
| Hint / Chopsticks / Peek | 60 / 120 / 90 coins, or one for an ad when you have none |
| Revive | 2 hearts, for an ad or 90 coins, once per level |
| Midnight Menu | 5 per bowl, at the end 4 per bowl + 1 per 5 noodles (max 120) |
| Daily gift, 7 days | 40 coins, Hint, 80, Peek, 120, Chopsticks, 250. Twice for an ad |
| Streak | every 7 days in a row: 200 coins and Chopsticks |
| Rims | six come with the places, five cost 400 to 1600, one is pass only |
| Hats | 300, 500, 800, 1200, crown is pass only |
| Kitchen | 6, 9, 12, 18, 24, 30, 40, 55, 75, 100, 130, 170 stars, each gives 40 + 10 x number coins |
| Free coins | 50 for an ad |
| Coin packs | 500 for EUR 1.99, 1500 for EUR 4.99, 4000 for EUR 9.99 |
Kitchen total is 669 stars, a full game gives up to 900.

**Helpers.** Hint: glows on the best free noodle (pepper first) with its way out. Chopsticks: tap any visible noodle, it is lifted out even when stuck or frozen; a tied partner stays and is untied. Peek: 6 seconds of lines for every noodle, green with an arrow when clear, red with a cross at the thing in the way.

## 8. Ads and purchases
Use GameKitLite `AdPacer` and `AdDirector`. The prototype uses the same rules in `03_PLAYABLE_PROTOTYPE/src/ads.js`.

| Moment | Ad |
|---|---|
| After the painting shows, before the win panel appears | interstitial if the pacer allows |
| Fail, then Try again or Map without a revive | interstitial if the pacer allows |
| Midnight Menu ends | interstitial if the pacer allows |
| Revive, helper refill, Double coins, gift x2, free coins, wear a skin for one level | rewarded, only by the player's choice |
| Play screen from level 6 | banner |
| Back after 4 hours, from day 2 | app-open |

Never during a level, never between two Midnight Menu bowls, never when leaving pause. Levels 1-3 have no forced ads, also not after winning level 3. The level that counts for the ad rules is the higher of the level just played and the highest level finished, not the next one.
Products: pass monthly EUR 3.99, pass yearly EUR 19.99 with 7 days free, Remove Ads EUR 7.99, three coin packs. The pass gives: no forced ads, 3 free hints a day, 50 coins a day, the crown and the Midnight Gold rim. A skin the player cannot pay for yet can be worn for one level for an ad.

## 9. How noodles are drawn (the star of the game)
Code: `03_PLAYABLE_PROTOTYPE/src/noodle.js`. They must look like food, not like snakes or hoses. A noodle is a bundle of three soft strands along a track, melting together at one plump end where the face sits.
1. Track: line through the cell centres, corners rounded with radius 0.5 cell, points every 0.1 cell. The face end leans 0.13 cell towards the way out, the tail sticks out 0.10.
2. Pose: the visible part of the track with a half width at each point (body 0.84 cell wide). A boiled noodle is never straight: a small wave of 0.042 cell runs along it, different for each noodle, and fades out at the face. The face end is 13% plumper. Bulges, wobble and thinning only change these numbers.
3. Layers: two warm shadows; wet outline round the bundle; a thin light in the colour of the broth along the lower right edge (`env.broth`, set per place); three strands at -0.6, 0 and +0.6 of the half width, each with its own dark groove, base, mid and pale core; the plump end with 7 soft steps; pattern; short bright licks of shine.
4. Face: always upright, small eyes with the pupils towards the way out, dumpling cheeks, small smile. Moods: idle, blink, open, happy, ouch, sleep, sweat. Eyes follow the last tap a little.
Each resting noodle is painted once into its own small image (one for the shadow, one for the body) and the board is put together from those. Paint again only when it thaws or cools. Faces, one or two rippling bodies and moving noodles are drawn per frame. In SpriteKit: paint with `UIGraphicsImageRenderer` into an `SKTexture` per noodle. For moving noodles draw the same strips into one full-board `CALayer` or texture each frame, or bend a painted straight noodle with `SKWarpGeometryGrid`. Try the first way first.
Eight doughs differ in colour and in pattern (plain, two stripes, herbs, lines, core stripe, dots, sesame, ridges), so colour is never the only signal. Colours have no meaning in the rules.

**Bowl:** `bowl.js` traces a smooth outline round the mask (a true ellipse for round bowls) and paints shadow, side, rim, pattern band, shine, lip and broth. The broth is warm liquid with light swirls, oil circles and spring onion rings, tinted per place, and steam rises over the far edge. **Rooms:** `scenes.js`. **Paintings:** `pictures.js`, vector paths, can be copied into `Path`.

## 10. Motion
| What | ms | Easing and detail |
|---|---|---|
| Press | 90 | width to 113%, back-out |
| Slurp: get ready | 70 | head pulls back 0.24 cell, squashes 12% |
| Slurp: go | 420-660, longer for a longer way | position = t^1.75. The tail starts at 10% and ends at 126%, so the noodle stretches and gets thinner (down to 60%). Sideways wobble up to 0.55 cell at the tail |
| Broth drops | 550 | 7 drops where it crosses the rim, gravity 620 |
| Flight | in the slurp time | curve from the rim to Udo's mouth, drawn above everything with a soft far shadow |
| Gulp | 260 | Udo squashes 10%, cheeks full for 420, 5 drops |
| Bump out | 95 + 26 per cell | small step back, then quick in |
| Bump hit | 0 | 6 stars, screen shake 4.5 points for 260, both faces "ouch" for 700, heart flips to empty |
| Bump back | 260 | back-out |
| Topping | 560 | grows to 135%, spins, flies to Udo |
| Lid | 620 | shakes free, lifts, fades, 10 steam puffs |
| Thaw | 700 | ice pieces along the body, happy face 900 |
| Burn | 900 | smoke, "ouch", shake |
| Board start | 620 | bowl scales from 86%, noodles pour in tail first, 330 each, spread over 300. A tap ends it |
| Win | 850 | broth opens from the middle, painting shows, 54 noodle confetti, Udo jumps. Panel after 1500 |
| Win panel | 420 | back-out, stars stamp every 220, coins count up in 550 |
| Combo words | 950 | taps within 1.6 s: 3 Tasty!, 5 Slurpy!, 8 Yummm!, then every 5 |
| Idle | | one ripple along a random noodle every 0.4-1.1 s, blinks every 1.5-5.7 s, heads breathe 2% |

Reduce Motion on: no shake, no ripple, no confetti, flights become a 200 ms fade, drain becomes a fade.

## 11. Sound and vibration
Files in `09_AUDIO/`. Pitch goes up 6% per combo step, up to 5 steps.

| Event | When | Vibration |
|---|---|---|
| slurp_short / slurp_long | noodle of up to 5 cells / longer | light |
| broth_drop | noodle crosses the rim | none |
| bonk | bump hits | medium |
| ice_crack | tap on ice or lid, thaw | soft |
| topping_pop | topping leaves | light |
| combo1 to combo5 | 2nd tap in a combo and up | none |
| button, popup, coin, hint, unlock | as named | selection |
| win, star1, star2, star3 | bowl empty, each star | success |
| fail | last heart lost | error |
| music_loop | everywhere, quieter in play | none |

Two more events: `cloche_lift` when a silver lid lifts (vibration soft) and `burn` when a pepper noodle burns (vibration rigid). Both have two variants.

## 12. Accessibility
- Every noodle colour has its own pattern. Guide lines use arrow and cross, not only green and red.
- VoiceOver: each noodle is an element, "Beet noodle, looks left, 5 cells, frozen, 3 to go". Double tap is a tap. A rotor action reads what is in the way.
- Text is at least 12.5 points, body 16. Panels scroll with large text.
- Settings has Guide line, Screen shake and Vibration. No timers anywhere in the game.
- Tap areas are 44 points, except noodles on dense boards, which have the press preview and zoom.

## 13. Analytics
`tutorial_step {step}`, `tutorial_skipped`, `tutorial_done`, `level_start {level, mode}`, `level_win {level, mode, stars, seconds}`, `level_fail {level, mode, left}`, `bonk {level, by}`, `revive {level}`, `booster_used {id, level}`, `twist_seen {id}`, `ad_shown {kind, trigger or place}`, `ad_skipped {trigger, reason}`, `coins_earned / coins_spent {n, from}`, `decor_placed {id}`, `skin_equipped {kind, id}`, `endless_over {slurps, bowls}`, `paywall_view {from}`, `subscribe {plan}`, `purchase {id}`.
Look first at: tutorial_done rate, fail rate per level (aim for 5-10% on normal and 25-35% on Hard, our own targets), and level_win to next level_start.

## 14. Limits of this work
The Swift in `08_IOS_STARTER` was not compiled. Difficulty is a model and not tested on people. Prices and ad pacing are starting values. No alcohol appears anywhere in the game, keep it that way.
