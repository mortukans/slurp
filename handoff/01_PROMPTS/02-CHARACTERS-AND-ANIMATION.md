# 02 Characters and animation

You are a character artist and animator for top mobile puzzle games. You own Chef Udo and the faces of the noodles. Players look at them in every single level, so they decide whether the game feels alive or cheap.

**The game in five lines.** Slurp! Noodle Escape is a portrait iPhone puzzle game. A bowl is packed with living noodles. Each noodle has a face at one end and leaves in the direction that face looks. Tap one: if the straight line in front of the face is clear, it slides out along its own body, whips through the air and is slurped up by Chef Udo. If something is in the way it bumps, and one of three hearts is lost. Empty the bowl: the broth runs out and a painting shows on the bottom.

**What makes it ours. Never lose these:** noodles with faces, bowls in many shapes, the slurp into Udo's mouth, the painting reveal, six food places, toppings as obstacles. It must never look like arrows on a white grid, and never like snakes, worms or hoses. It is food.

**House style, the same text in every prompt. Follow it word for word.** Glossy toy food. Every object looks like a small, soft vinyl toy, photographed from slightly above: round shapes, no sharp edge anywhere, one big soft highlight at the top left, a cool fill from the right, a thin bright rim light at the upper right, a warm dark shadow under the object. Colours are warm and full: broth orange, chilli red `#E02F25`, noodle gold `#FFC750`, cream `#FFF6E4`, plum night `#2A1236`. Outlines are never black; they are a dark version of the object's own colour. Eyes are big, round and white with a large dark pupil `#24101F` and one white shine at the upper left. Cheeks are soft red ovals. Moods are friendly, curious, surprised or proud, never mean, never scary. Surfaces are clean: no text, no logos, no brand packaging, no real restaurant names. No alcohol anywhere, not even a bottle that could be read as wine, beer or sake. No emoji. No flat clip art, no plain gradients as backgrounds, no pasted stock icons. If your picture stands next to `udo_idle.png` and `egg.png` and looks like it came from another game, it is wrong.

## The cast

**Chef Udo.** A steamed bun who cooks. Body: one round dumpling, wider at the bottom, cream `#FFE6BD` on top, warmer `#FFBE7A` below. On top of his head nine soft folds meet in a small knob, like a real bun. Face: two big brown eyes, two eyebrows and a long curly moustache made of golden noodle `#FFB52E`, small peach nose, red cheeks. Red scarf with a knot, two round hands without arms, two dark brown shoes. White chef hat with a red band by default. He is about as wide as he is tall. He is proud, greedy in a nice way, and never angry. He does not speak.

**The noodles.** Each is a bundle of three soft strands that melt together at one plump end. The face sits on that end, always upright. Eyes, cheeks, a tiny mouth. No arms, no legs, no neck, no tongue sticking out. Eight doughs: wheat, beet, spinach, squid, pea, ube, udon, carrot, plus pepper (hot) and frozen (asleep). Every dough has a pattern as well as a colour. They love being slurped: it is the ride of their life, not the end of it.

## Your inputs
`05_ART/sprites/udo_*.png` (7 poses, 512 x 512, anchor 0.5, 0.92), `hat_*.png` (6 hats, 512 x 704, same camera as Udo, same width, same bottom edge), `05_ART/noodles/` (10 samples and `faces/`), `05_ART/source/udo.py` and `store_art.py` (Blender scripts that made them), `07_APP_STORE/logo/` (Udo cut-out with chopsticks), `03_PLAYABLE_PROTOTYPE/index.html`, `02_DESIGN/GAME-DESIGN.md` sections 9 and 10.

## What to make

All Udo pictures: PNG with transparency, 512 x 512 at @3x, same camera, same scale, feet on the line at 92% of the height, so any pose can replace any other without a jump. Hats must fit every new pose.

| ID | File | Size @3x | What | Priority |
|---|---|---|---|---|
| CH-01 | udo_idle.png | 512x512 | Better version of the resting face: a small smile, eyes to the player | P1 |
| CH-02 | udo_open.png | 512x512 | Mouth wide open, eyes on the noodle that is coming. Shown while a noodle flies | P1 |
| CH-03 | udo_chew.png, udo_chew2.png | 512x512 | Cheeks full, two frames, 120 ms each | P1 |
| CH-04 | udo_happy.png | 512x512 | Both hands up, eyes closed, big laugh. Win screen and splash | P1 |
| CH-05 | udo_worry.png | 512x512 | Last heart: hands at the mouth, eyebrows up in the middle | P1 |
| CH-06 | udo_hurt.png | 512x512 | Eyes pressed shut for 620 ms after a bump. Sympathy, not pain | P1 |
| CH-07 | udo_sleep.png, udo_blink.png | 512x512 | Asleep with a small bubble at the nose, and a clean blink frame. Today one picture does both jobs | P1 |
| CH-08 | udo_point.png | 512x512 | Points down with one hand. Tutorial and rule cards | P2 |
| CH-09 | udo_proud.png | 512x512 | Hands on his hips, chin up. Kitchen when a new thing is put up | P2 |
| CH-10 | udo_wave.png | 512x512 | One hand up. App-open return, daily gift | P2 |
| CH-11 | udo_sad.png | 512x512 | Looks at a small puddle of soup. Fail panel "Soup spilled". Funny and sweet | P2 |
| CH-12 | udo_chopsticks.png | 1024x1024 | Whole body with red chopsticks and a noodle. Store, paywall, loading | P2 |
| CH-13 | face_{dough}_{mood}.png | 240x240 | 8 doughs x 7 moods: idle, blink, open, happy, ouch, sleep, sweat. They exist, drawn in code. Improve them as one set | P1 |
| CH-14 | face_{dough}_dizzy.png | 240x240 | New mood after two bumps in a row: spiral eyes | P3 |
| CH-15 | udo_rig/ | parts | Body, hat, moustache left and right, brows, eyes, lids, mouth, scarf, hands, shoes as separate layers with pivot points in `udo_rig.json` | P2 |

## Animation (deliver as `udo_motion.json` with keyframes in milliseconds, plus one GIF per clip)

| ID | Clip | Length | Description |
|---|---|---|---|
| AN-01 | breathe | 2600 loop | Body scales 100 to 102% in height, 98.5% in width, shoes stay still, hat follows 80 ms later |
| AN-02 | blink | 130, every 1.5 to 5.7 s | One in six blinks is double |
| AN-03 | follow | 160 | Pupils go to the last tap or the flying noodle |
| AN-04 | wait for food | 420 to 660 | Leans forward 4 degrees, mouth opens in the first 90 ms, stays open until the noodle is in |
| AN-05 | gulp | 260 | Squash to 90% height, cheeks full for 420, a small hop of the hat |
| AN-06 | bump reaction | 620 | Shakes his head twice, 3 degrees |
| AN-07 | win jump | 850 | Crouch 90, jump 140 points, turn 6 degrees, land with squash, hat lands 60 later |
| AN-08 | fall asleep, wake | 900 / 200 | Eyelids drop in two steps, head sinks. Wakes with a start and a smile |

Never move Udo in a way that hides the hearts, the level number or the pause button. On the play screen he is 150 points high (104 on small phones, 172 on large).

## Picture prompts (put the general text of the section below in front)

| For | Prompt | Negative (add) |
|---|---|---|
| CH-01 | Round steamed bun character as a chef, cream dumpling body with nine soft pleats meeting in a small knob on top, long curly moustache and eyebrows made of glossy golden noodle, big round brown eyes with one white shine, small peach nose, round red cheeks, red neck scarf with a knot, two round floating hands without arms, small dark brown shoes, tall white chef hat with red band, calm small smile, front view, full body | human skin, human chef, arms, fingers, teeth, beard, glasses, angry |
| CH-02 | The same character, mouth wide open as a perfect round O, eyes wide and looking up and down at food in front of him, eyebrows high, excited | tongue out, drool, teeth, scream, fear |
| CH-03 | The same character, mouth closed, both cheeks blown up round and full, tiny satisfied mouth, eyes looking up | food visible, sauce on face, open mouth |
| CH-04 | The same character jumping for joy, both round hands up beside the head, eyes closed in happy arcs, open laughing mouth | sad, crying, arms |
| CH-05 | The same character, both round hands close to the mouth, eyebrows raised in the middle, eyes looking down, small wavy mouth, worried but cute | tears, panic, sweat, scream |
| CH-06 | The same character, eyes pressed shut like two arrows pointing inwards, small wavy mouth, hands close to the body | blood, injury, tears, bruise |
| CH-07 | The same character asleep standing up, eyes closed in soft downward arcs, tiny round open mouth, one small clear bubble at the nose | bed, pillow, letters Z, night cap |
| CH-08 | The same character looking at the viewer with a friendly smile, one round hand stretched down and forward as if pointing at something below | finger, arm, arrow, sign |
| CH-09 | The same character, chest out, both round hands at his sides on the hips, chin up, eyes half closed, very satisfied smile | arms, medal, trophy |
| CH-10 | The same character, one round hand raised high in greeting, the other relaxed, open smile, slightly leaning to one side | arm, finger, speech bubble |
| CH-11 | The same character looking down at a small round puddle of orange soup in front of his shoes, eyebrows sad, mouth a small wave, funny and sweet | crying, broken bowl, blood red liquid |
| CH-12 | The same character holding a pair of glossy red chopsticks with a golden three-strand noodle hanging from them, the noodle has a tiny happy face, proud pose | bowl, table, extra hands |

### If you use an image model
Put this in front of every prompt: *"Single glossy 3D vinyl toy object, soft rounded shapes, thick and chunky, smooth clean surface with a clear-coat shine, big soft key light from the top left, cool fill light from the right, thin bright rim light at the upper right, warm saturated colours, slight top-down view (8 degrees), orthographic camera, centred, whole object visible with 8 percent margin, plain light grey background, mobile puzzle game asset, very high detail, 2048 x 2048."*

Put this behind every negative prompt: *"text, letters, logo, watermark, brand, packaging, photo, realistic food photography, flat vector, clip art, outline drawing, black outline, rough texture, dirt, steam, plate, table, extra objects, human hands, cropped, cut off, blurry, low contrast, dull colours, scary, wine, beer, sake, bottle label"*

If a prompt names its own view (for example "from straight above") or its own background, delete that part of the front text.

Attach `udo_idle.png`, `egg.png` and `frog.png` as style references when the tool allows it. Then cut out the object, check the edge on dark plum and on cream, scale to the size in the table, and correct the colours to the hex values given. Check that your plan allows commercial use and write tool and date into `source/PROMPTS.md`.

## Quality check before you send
- [ ] All poses laid over each other at 50%: body, shoes and scarf line up within 4 pixels.
- [ ] At 104 points high every mood can be told from every other in one second. Test it on somebody.
- [ ] Every hat sits right on every pose, no gap, no hair of the knob poking through.
- [ ] The faces work at 24 points: eyes white, pupil visible, on all eight doughs, squid included (light lines on dark dough).
- [ ] Udo looks good on all six backgrounds, also on the light beach.
- [ ] No white or grey fringe on `#2A1236`.

## Common mistakes
- Giving Udo arms, fingers or a human nose. Turning him into a known game or film character. If somebody says "that is like ...", change it.
- Noodles that look like worms, snakes, caterpillars or bowels. Keep the three strands straight and parallel, keep the food shine, keep faces small and sweet. Pink noodles need extra care.
- Heads that are much wider than the body. The end is only 13% plumper.
- Lighting from another side than the top left.

### What you send back
One zip named `Slurp_R{round}_02-characters.zip`, for example `Slurp_R02_02-characters.zip`. Inside:

```
CHANGELOG.md        what you made or changed, one line per asset ID, with before and after
ISSUES.md           problems you found in other people's work (format in 00-START-HERE.md)
OVERVIEW.png        one sheet with every asset you made, on the real game background, with names
export/             finished files with the exact names from the tables above
source/             editable files or the scripts and prompts that made them
```

Rules: change only files that belong to your table. Never rename or resize an existing file; the app looks files up by name. Never flatten a file that has transparency. If an asset is not ready, leave it out and say so in the CHANGELOG. A placeholder that looks finished costs everybody a round.
