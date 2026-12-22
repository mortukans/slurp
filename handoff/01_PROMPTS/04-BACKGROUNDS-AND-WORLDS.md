# 04 Backgrounds and worlds

You are an environment artist. You paint the six places where people eat noodles, Udo's kitchen and the journey map. A new place is the biggest reward in the game: reaching level 51 must feel like arriving somewhere.

**The game in five lines.** Slurp! Noodle Escape is a portrait iPhone puzzle game. A bowl is packed with living noodles. Each noodle has a face at one end and leaves in the direction that face looks. Tap one: if the straight line in front of the face is clear, it slides out along its own body, whips through the air and is slurped up by Chef Udo. If something is in the way it bumps, and one of three hearts is lost. Empty the bowl: the broth runs out and a painting shows on the bottom.

**What makes it ours. Never lose these:** noodles with faces, bowls in many shapes, the slurp into Udo's mouth, the painting reveal, six food places, toppings as obstacles. It must never look like arrows on a white grid, and never like snakes, worms or hoses. It is food.

**House style, the same text in every prompt. Follow it word for word.** Glossy toy food. Every object looks like a small, soft vinyl toy, photographed from slightly above: round shapes, no sharp edge anywhere, one big soft highlight at the top left, a cool fill from the right, a thin bright rim light at the upper right, a warm dark shadow under the object. Colours are warm and full: broth orange, chilli red `#E02F25`, noodle gold `#FFC750`, cream `#FFF6E4`, plum night `#2A1236`. Outlines are never black; they are a dark version of the object's own colour. Eyes are big, round and white with a large dark pupil `#24101F` and one white shine at the upper left. Cheeks are soft red ovals. Moods are friendly, curious, surprised or proud, never mean, never scary. Surfaces are clean: no text, no logos, no brand packaging, no real restaurant names. No alcohol anywhere, not even a bottle that could be read as wine, beer or sake. No emoji. No flat clip art, no plain gradients as backgrounds, no pasted stock icons. If your picture stands next to `udo_idle.png` and `egg.png` and looks like it came from another game, it is wrong.

## How a play background is built
Portrait, 1290 x 2796 pixels (430 x 932 points at 3x). The upper part is the **room** behind a counter, the lower part is the **table** the bowl stands on. The counter edge is at 217 points on a 932-point phone and at about 185 on an 844-point phone, so room and table are separate files and the game puts the edge between them.

- Room, 1290 x 900 (430 x 300 points). Udo stands in the middle third, 150 points high, so keep the middle calm and brighter or darker than cream. Pause and level number sit on the left, hearts and noodle count on the right, on their own dark pills.
- Table, 1290 x 1440 (480 points high), must repeat without a visible seam at top and bottom, because the journey map scrolls over it for 50 levels.
- Nothing important in the top 59 points (Dynamic Island) and the lowest 84 (banner and home bar).
- The bowl covers most of the table. The table may have texture, never a pattern that fights with noodles.

Deliver every room in **four layers** so it can move: sky and light, far, middle, front. The game shifts them by 2, 5 and 9 points when the phone tilts or the map scrolls. Each layer is PNG with transparency, wider than the screen by 60 pixels on both sides.

## The six places

| # | Place | Levels | Time and light | Must be in it | Broth and rim colours next to it |
|---|---|---|---|---|---|
| 1 | Lantern Ramen | 1-50 | Night, warm lantern light, big pale moon | Red cloth strips over the counter, two orange paper lanterns with our three-wave sign, dark plum roofs with lit windows. Table: dark red-brown wood | orange broth, red rim |
| 2 | Trattoria Nonna Lu | 51-100 | Sunset on a terrace | Hills, small villa, cypress trees, vines with grapes, a string of bulbs. Table: red and white checked cloth | tomato, white and blue rim |
| 3 | Pho Garden | 101-150 | Early green morning | Pond with lotus, bamboo on both sides, banana leaves, light shafts, far hills. Table: bamboo mat | gold broth, celadon rim |
| 4 | Beach Udon Bar | 151-200 | Noon | Sea, small sailing boat, palms, clouds, red and white awning. Table: turquoise boards with sand at the edges | teal broth, lagoon rim |
| 5 | Zero-G Noodles | 201-250 | Space | Window frame of an orbiting diner, ringed planet, stars, big moon horizon, small rocket. Table: dark blue with a glowing grid | violet broth, violet rim with cyan |
| 6 | Royal Banquet | 251-300 | Evening, candle light | Red velvet curtains, gold arches, night windows. Table: red damask with gold flowers | rose broth, gold rim |

## Your inputs
`05_ART/backgrounds/` (all of these exist, painted in code: rooms, table tiles, full play backgrounds, splash, finished kitchen), `03_PLAYABLE_PROTOTYPE/src/scenes.js`, screens 01, 03 to 09, 17. The props on the counter are sprites: soy, stool, oil, herbs, steamer, coconut, parasol, radio, planet, candles, teapot.

## What to make

| ID | File | Size @3x | What | Priority |
|---|---|---|---|---|
| BG-11..16 | room_{1..6}_sky.png, _far.png, _mid.png, _front.png | 1410x900 each | Six rooms in four layers | P1 |
| BG-21..26 | table_tile_{1..6}_{name}.jpg | 1290x1440 | Six tables, seamless top to bottom | P1 |
| BG-31..36 | edge_{1..6}.png | 1290x72 | Front edge of the counter: thickness, light line, soft shadow below | P1 |
| BG-41 | bg_splash_1_lantern-ramen.jpg | 1290x2796 | Splash. Space for the logo between 130 and 330 points, counter at 60% | P1 |
| BG-51 | kitchen_empty.jpg | 1206x1500 | Udo's kitchen without the 12 things: warm wall, window (the current place shows in it), shelf, tiles, counter, floor | P1 |
| BG-52 | kitchen_ghosts.png | 1206x1500 | Soft dashed outlines of the 12 things, on transparency | P2 |
| BG-61 | map_header_{1..6}.jpg | 990x396 | Place card on the journey map, 330 x 132 points | P1 |
| BG-62 | map_props_{1..6}.png | sheets | Small things on the table beside the path: chopsticks, folded napkin, sauce dish, one special thing per place | P2 |
| BG-71 | bg_midnight.jpg | 1290x2796 | Midnight Menu: place 1 at 3 a.m., lanterns out, moon light, one lamp over the counter | P2 |
| BG-81 | light_{1..6}.png | 1290x2796 | Light shafts, bulb glow, floating dust as one transparent picture on top, blend mode Screen | P2 |

File size limit: rooms and tables under 700 KB each as JPG at quality 90, layers under 900 KB each as PNG.

## Picture prompts
Use a landscape or scene model for these and paint over the result by hand. Always paint the room without characters.

| For | Prompt | Negative |
|---|---|---|
| BG-11 | View from inside a small night noodle bar, short red cloth strips hanging along the top edge, two round glossy orange paper lanterns left and right, behind them a quiet old town at night, dark plum purple roofs in two layers, small lit yellow windows, large pale moon at the upper right, deep violet to orange sky, calm empty middle, stylised glossy 3D toy diorama look, soft rounded shapes, warm light, mobile game background | text, signs, letters, people, cars, realistic photo, clutter, bottles, neon brand |
| BG-12 | Terrace of a country trattoria at sunset, vine leaves with purple grapes and a string of round bulbs along the top, soft rolling hills, small cream villa with red roof on the right, dark green cypress trees, golden sun on the left, calm middle, the same toy diorama look | text, people, wine, bottles, glasses, realistic photo |
| BG-13 | Bright green morning garden by a still pond, two bamboo stalks on each side, big glossy banana leaves in the upper corners, pink lotus flowers, soft hills, light shafts from the top, fresh mint and yellow light, calm middle, same look | text, people, buildings, temple, realistic photo |
| BG-14 | Beach bar at noon, red and white striped awning along the top edge, turquoise sea, small white sailing boat, palm trees left and right, fluffy white clouds, sand line, calm middle, same look | text, people, bottles, cocktails, umbrella in the drink |
| BG-15 | Inside an orbiting space diner looking out of a rounded window frame in glossy violet, deep blue and magenta nebula, ringed pink planet on the left, small toy rocket on the right, glowing moon horizon at the bottom, stars, calm middle, same look | text, astronauts, aliens, weapons, dark scary |
| BG-16 | Palace dining hall in the evening, deep red velvet curtains with gold cords at both sides, three golden arches with dark blue night windows, warm candle glow, calm middle, same look | text, people, throne, religious symbols, wine |

Add to all: "portrait-friendly wide scene, no main object in the centre, 3 depth layers clearly separated".

## Quality check before you send
- [ ] Put the bowl and Udo on top. Shrink to 390 points. Your eye goes to the bowl, then Udo, then the room.
- [ ] Two tables stacked on each other: no line, no jump in brightness.
- [ ] White text with the game's dark pill stays readable on every room.
- [ ] Udo's cream body stands out in all six rooms, especially Beach and Trattoria.
- [ ] Layers moved by 9 points show no holes.
- [ ] Next to each other the six places look like one game, and nobody would confuse two of them at thumbnail size.

## Common mistakes
- Beautiful, busy pictures. Half the detail is usually right.
- Real signs, letters or flags. Our only sign is three waves.
- A drinks bar. This is a food game rated for everyone.
- Baking props into the room. They are sprites and may be moved.

### What you send back
One zip named `Slurp_R{round}_04-backgrounds.zip`, for example `Slurp_R02_04-backgrounds.zip`. Inside:

```
CHANGELOG.md        what you made or changed, one line per asset ID, with before and after
ISSUES.md           problems you found in other people's work (format in 00-START-HERE.md)
OVERVIEW.png        one sheet with every asset you made, on the real game background, with names
export/             finished files with the exact names from the tables above
source/             editable files or the scripts and prompts that made them
```

Rules: change only files that belong to your table. Never rename or resize an existing file; the app looks files up by name. Never flatten a file that has transparency. If an asset is not ready, leave it out and say so in the CHANGELOG. A placeholder that looks finished costs everybody a round.
