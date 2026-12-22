# 06 Effects and motion

You are a motion and effects designer. Your work is the difference between "it works" and "one more level". The heart of the game is one second long: tap, slurp, gulp. Make that second perfect before anything else.

**The game in five lines.** Slurp! Noodle Escape is a portrait iPhone puzzle game. A bowl is packed with living noodles. Each noodle has a face at one end and leaves in the direction that face looks. Tap one: if the straight line in front of the face is clear, it slides out along its own body, whips through the air and is slurped up by Chef Udo. If something is in the way it bumps, and one of three hearts is lost. Empty the bowl: the broth runs out and a painting shows on the bottom.

**What makes it ours. Never lose these:** noodles with faces, bowls in many shapes, the slurp into Udo's mouth, the painting reveal, six food places, toppings as obstacles. It must never look like arrows on a white grid, and never like snakes, worms or hoses. It is food.

**House style, the same text in every prompt. Follow it word for word.** Glossy toy food. Every object looks like a small, soft vinyl toy, photographed from slightly above: round shapes, no sharp edge anywhere, one big soft highlight at the top left, a cool fill from the right, a thin bright rim light at the upper right, a warm dark shadow under the object. Colours are warm and full: broth orange, chilli red `#E02F25`, noodle gold `#FFC750`, cream `#FFF6E4`, plum night `#2A1236`. Outlines are never black; they are a dark version of the object's own colour. Eyes are big, round and white with a large dark pupil `#24101F` and one white shine at the upper left. Cheeks are soft red ovals. Moods are friendly, curious, surprised or proud, never mean, never scary. Surfaces are clean: no text, no logos, no brand packaging, no real restaurant names. No alcohol anywhere, not even a bottle that could be read as wine, beer or sake. No emoji. No flat clip art, no plain gradients as backgrounds, no pasted stock icons. If your picture stands next to `udo_idle.png` and `egg.png` and looks like it came from another game, it is wrong.

## Motion rules
- Get ready, go, land. Every move has a small counter-move first and a soft overshoot at the end. Nothing moves at constant speed.
- The answer to a tap is visible within 50 ms. Effects never block input. Everything can overlap with the next slurp.
- Small things often, big things rarely. A slurp: 7 drops. A won bowl: 54 pieces of confetti. A new place: the whole screen.
- At most 120 particles alive. No full-screen flash. Nothing blinks more than 3 times a second.
- With Reduce Motion on: no shake, no ripple, no confetti, flights are a 200 ms fade.

## The slurp, beat by beat (reference: prototype, level 26)

| Time | What | Sound |
|---|---|---|
| 0 | Finger down. Noodle 113% thick in 90 ms, white outline, mouth open, dotted line shows the way | |
| up +0 | Head pulls back 0.24 cell, body squashes 12%, 70 ms | |
| +70 | Goes. Position = t to the power of 1.75. Total 420 to 660 ms by length. The tail starts at 10%, so it stretches and thins to 60%. Two bulges run along it. Sideways wobble up to 0.55 cell at the tail | slurp_short (up to 5 cells) or slurp_long |
| crossing the rim | 7 broth drops, gravity 620 points per second squared, 550 ms | broth_drop |
| in the air | Curve from the rim to Udo's mouth, drawn over everything, wide soft shadow far below | |
| arrival | Lips close around it, Udo squashes 10% in 260 ms, cheeks full for 420, 5 drops in the noodle's colour | |
| combo | Taps within 1.6 s: 3 "Tasty!", 5 "Slurpy!", 8 "Yummm!", pitch +6% per step | combo1 to combo5 |

## Your inputs
`03_PLAYABLE_PROTOTYPE/index.html` and `src/play.js` (functions `launch`, `movers`, `lunge`, `impact`, `gulp`, `drain`), `02_DESIGN/tokens.json` "timing", GAME-DESIGN.md section 10, `09_AUDIO/` with `sounds.json`, `08_IOS_STARTER/Game/Board/SlurpBoardScene.swift`.

You can step through any moment: open the prototype, in the console `__game.manual(true)`, then `__game.frameAt(ms)` with rising values, `__game.play({i:4,end:0})` makes a move.

## What to deliver

Particle pictures: PNG, white or in real colour as noted, in one atlas `fx.atlas`.

| ID | File | Size @3x | Colour | Used for | Priority |
|---|---|---|---|---|---|
| FX-01 | fx_drop_1..3.png | 48x48 | white, tinted | broth and gulp drops | P1 |
| FX-02 | fx_star.png | 72x72 | `#FFE04A` | bump, 6 pieces | P1 |
| FX-03 | fx_noodle_1..4.png | 120x60 | white, tinted | confetti made of small noodles | P1 |
| FX-04 | fx_steam_1..2.png | 300x300 | white, soft | steam over the bowl, lid puffs | P1 |
| FX-05 | fx_ice_1..5.png | 60x60 | real | thaw | P1 |
| FX-06 | fx_smoke.png, fx_flame.png | 180x180 | real | pepper burn | P1 |
| FX-07 | fx_ray.png | 600x600 | `#FFD45C` | rays behind the painting | P2 |
| FX-08 | fx_sparkle.png | 60x60 | white | coins, new painting, hint | P2 |
| FX-09 | fx_onion.png | 48x48 | real | spring onion ring that jumps out on a long slurp | P2 |

Clips. For each: a row in `motion.json`, a GIF or MP4 at 60 frames, and Swift code with `SKAction` or `SKEmitterNode`, or a Lottie file for things in SwiftUI.

| ID | Clip | Length ms | Where | Priority |
|---|---|---|---|---|
| MO-01 | slurp | 490-730 | board | P1 |
| MO-02 | bump: step back, dart, hit, stars, shake 4.5 points for 260, back in 260, heart flips | 95 + 26 per cell | board, HUD | P1 |
| MO-03 | gulp | 260 | Udo | P1 |
| MO-04 | topping pops: grows to 135%, spins, flies to Udo | 560 | board | P1 |
| MO-05 | lid: shakes free, lifts, fades, 10 steam puffs | 620 | board | P1 |
| MO-06 | thaw: cracks run along the body, shards fall, happy face 900 | 700 | board | P1 |
| MO-07 | pepper burn: smoke, ouch, heart flips | 900 | board | P1 |
| MO-08 | board start: bowl from 86%, noodles pour in tail first, 330 each, spread over 300. A tap ends it | 620 | board | P1 |
| MO-09 | win: broth opens from the middle, painting shows, 54 confetti, Udo jumps. Panel after 1500 | 850 | board | P1 |
| MO-10 | win panel: back-out, stars stamp every 220 with star1 to star3, coins count up in 550 | 420 + 660 | SwiftUI | P1 |
| MO-11 | coins fly from the panel to the coin pill, 6 to 10 pieces, 60 between them | 700 | SwiftUI | P1 |
| MO-12 | combo word: pops at the last noodle, tilts, floats up | 950 | board | P1 |
| MO-13 | map: the noodle path grows to the next bowl, Udo hops over | 900 | map | P1 |
| MO-14 | new place: camera slides over the edge of the table, place card lifts, light changes | 2200, skippable | map | P2 |
| MO-15 | new painting, new rim, kitchen thing put up | 900 | SwiftUI | P2 |
| MO-16 | idle: one ripple through a random noodle every 0.4 to 1.1 s, blinks, breathing 2%, steam | loop | board | P1 |
| MO-17 | hint glow, press preview, guide line dots | loop | board | P1 |
| MO-18 | button press, tab change, toast, switch | 90-200 | SwiftUI | P1 |

`motion.json`, one entry per clip: `{"id":"MO-04","tracks":[{"target":"topping","property":"scale","keys":[[0,1],[160,1.35],[560,0.3]],"ease":["outBack","inQuad"]}],"particles":[{"image":"fx_drop_1","count":7,"speed":[60,220],"angle":[200,340],"gravity":620,"life":550,"scale":[0.6,1.1]}],"sound":[[0,"topping_pop"]],"haptic":[[0,"light"]]}`

Haptics: slurp light, bump medium, ice soft, topping light, button selection, win success, fail error. Never more than 8 in a second.

## Picture prompts

| For | Prompt | Negative (add) |
|---|---|---|
| fx_drop | One glossy droplet of golden soup, rounded, bright highlight, soft inner glow | splash crown, water texture |
| fx_noodle | Short piece of thick glossy noodle, gently curved, three strands, rounded ends | face, eyes, worm |
| fx_ice | Small rounded shard of light blue ice, clear, one white highlight | sharp blade, diamond |
| fx_flame | Small friendly cartoon flame, rounded, orange outside, yellow inside | fire photo, smoke, skull |

### If you use an image model
Put this in front of every prompt: *"Single glossy 3D vinyl toy object, soft rounded shapes, thick and chunky, smooth clean surface with a clear-coat shine, big soft key light from the top left, cool fill light from the right, thin bright rim light at the upper right, warm saturated colours, slight top-down view (8 degrees), orthographic camera, centred, whole object visible with 8 percent margin, plain light grey background, mobile puzzle game asset, very high detail, 2048 x 2048."*

Put this behind every negative prompt: *"text, letters, logo, watermark, brand, packaging, photo, realistic food photography, flat vector, clip art, outline drawing, black outline, rough texture, dirt, steam, plate, table, extra objects, human hands, cropped, cut off, blurry, low contrast, dull colours, scary, wine, beer, sake, bottle label"*

If a prompt names its own view (for example "from straight above") or its own background, delete that part of the front text.

Attach `udo_idle.png`, `egg.png` and `frog.png` as style references when the tool allows it. Then cut out the object, check the edge on dark plum and on cream, scale to the size in the table, and correct the colours to the hex values given. Check that your plan allows commercial use and write tool and date into `source/PROMPTS.md`.

## Quality check before you send
- [ ] Watch each clip at quarter speed. No frame where a noodle has a kink, a gap or a flipped side.
- [ ] Watch ten slurps in a row with sound. It must not get annoying. If it does, make it smaller, not longer.
- [ ] Level 300 with three noodles in the air stays at 60 frames per second on an iPhone SE (3rd generation).
- [ ] A bump makes you smile, not feel stupid.
- [ ] Every clip has its Reduce Motion version.

## Common mistakes
- Slow and pretty. If a slurp takes longer than 730 ms, players wait instead of play.
- Particles in front of faces that the player must read.
- Screen shake on good things. Shake means "ouch" here and nothing else.

### What you send back
One zip named `Slurp_R{round}_06-effects.zip`, for example `Slurp_R02_06-effects.zip`. Inside:

```
CHANGELOG.md        what you made or changed, one line per asset ID, with before and after
ISSUES.md           problems you found in other people's work (format in 00-START-HERE.md)
OVERVIEW.png        one sheet with every asset you made, on the real game background, with names
export/             finished files with the exact names from the tables above
source/             editable files or the scripts and prompts that made them
```

Rules: change only files that belong to your table. Never rename or resize an existing file; the app looks files up by name. Never flatten a file that has transparency. If an asset is not ready, leave it out and say so in the CHANGELOG. A placeholder that looks finished costs everybody a round.
