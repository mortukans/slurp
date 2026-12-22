# 07 Meta and collection art

You are an illustrator and prop artist. You make the things players collect: 30 paintings on the bottom of the bowls, 12 bowl rims, Udo's hats, the 12 things in his kitchen, gifts and coin packs. They are the reason to come back tomorrow.

**The game in five lines.** Slurp! Noodle Escape is a portrait iPhone puzzle game. A bowl is packed with living noodles. Each noodle has a face at one end and leaves in the direction that face looks. Tap one: if the straight line in front of the face is clear, it slides out along its own body, whips through the air and is slurped up by Chef Udo. If something is in the way it bumps, and one of three hearts is lost. Empty the bowl: the broth runs out and a painting shows on the bottom.

**What makes it ours. Never lose these:** noodles with faces, bowls in many shapes, the slurp into Udo's mouth, the painting reveal, six food places, toppings as obstacles. It must never look like arrows on a white grid, and never like snakes, worms or hoses. It is food.

**House style, the same text in every prompt. Follow it word for word.** Glossy toy food. Every object looks like a small, soft vinyl toy, photographed from slightly above: round shapes, no sharp edge anywhere, one big soft highlight at the top left, a cool fill from the right, a thin bright rim light at the upper right, a warm dark shadow under the object. Colours are warm and full: broth orange, chilli red `#E02F25`, noodle gold `#FFC750`, cream `#FFF6E4`, plum night `#2A1236`. Outlines are never black; they are a dark version of the object's own colour. Eyes are big, round and white with a large dark pupil `#24101F` and one white shine at the upper left. Cheeks are soft red ovals. Moods are friendly, curious, surprised or proud, never mean, never scary. Surfaces are clean: no text, no logos, no brand packaging, no real restaurant names. No alcohol anywhere, not even a bottle that could be read as wine, beer or sake. No emoji. No flat clip art, no plain gradients as backgrounds, no pasted stock icons. If your picture stands next to `udo_idle.png` and `egg.png` and looks like it came from another game, it is wrong.

## How collecting works
- **Paintings (30).** Ten levels share one. It shows when the broth has run out, and is "found" after the tenth. Painted in the ink of the bowl it lies in: main ink, accent, soft wash, glaze. Flat brush style, like old ceramics, not 3D. This is the one place where flat drawing is right.
- **Rims (12).** Six come with the places. Ink Kitchen 400 coins, Peach Bun 600, Matcha 900, Copper Pot 1200, Snow Dish 1600. Midnight Gold belongs to the pass.
- **Hats (6).** Chef hat from the start, Straw hat 300, Lotus leaf 500, Sunglasses 800, Star antenna 1200, Crown with the pass.
- **Kitchen (12 things).** Bought with stars, in this order: lantern 6, stool 9, soy 12, radio 18, oil 24, herbs 30, frog 40, steamer 55, coconut 75, planet 100, teapot 130, candles 170.

Never add things that can only be bought with money apart from the two pass skins, and never promise new content every month.

## Your inputs
`05_ART/paintings/` (30 PNG, 512 x 512), `05_ART/bowls/`, `05_ART/sprites/` (hats and kitchen things), `03_PLAYABLE_PROTOTYPE/src/pictures.js` (vector paths), `02_DESIGN/tokens.json` "bowls" (`painting`: I ink, A accent, S soft, C glaze), screens 10, 14 to 18.

## What to make

### Paintings, 512 x 512 PNG with transparency, plus SVG with exactly the four colours of the bowl
| ID | Bowl ink | Names |
|---|---|---|
| PA-00..04 | Lantern Red `#8F1D1D`, accent `#F08A1A` | Lazy Wave, Moon Carp, Paper Lantern, Night Cat, Mountain Tea |
| PA-05..09 | Nonna Blue `#1F4AA8`, accent `#E2532F` | Big Lemon, Olive Branch, Rooster, Little Boat, Tomato Vine |
| PA-10..14 | Celadon `#1F6A4C`, accent `#E8763A` | Lotus, Bamboo Rain, Dragonfly, Slow Snail, Banana Leaf |
| PA-15..19 | Lagoon `#0F6F86`, accent `#FF7050` | Sea Shell, Crab Dance, Big Sun, Octo Hug, Palm Island |
| PA-20..24 | Orbit `#41259C`, accent `#FF5AA8` | Ringed Planet, Soup Rocket, Visitor, Comet Tail, Moon Rabbit |
| PA-25..29 | Royal `#8C1440`, accent `#D99A14` | Gold Crown, Calm Swan, Rose, Royal Teacup, Peacock Feather |

File names stay `painting_{00..29}_{name}.png`. Priority P1 for 00 to 09, P2 for the rest. Task: same motifs, better drawing. Brush line with thick and thin, one funny detail in each (the cat holds a noodle, the snail's house is a noodle roll). Must read in a 92-point circle and fit inside a circle of 86% of the picture, because bowls are not always round.

### Rims, reference 1024 x 1024 plus numbers
| ID | Rim | Band pattern | Priority |
|---|---|---|---|
| RI-01..06 | lantern, nonna, celadon, lagoon, orbit, royal | dots, waves, leaves, scallop, dash, gems | P1 |
| RI-07..12 | ink, peach, matcha, copper, snow, midnight | dash, dots, waves, rivets, scallop, gems | P2 |

The band is repeated along any outline, so deliver one repeat, 180 x 41 pixels, seamless left to right, as `band_{id}.png`.

### Hats, 512 x 704, same camera as Udo, bottom edge = bottom of Udo's picture
| ID | File | Priority |
|---|---|---|
| HA-01..06 | hat_toque, hat_boater, hat_leaf, hat_shades, hat_antenna, hat_crown | P1 |
| HA-07..10 | hat_strawberry (knitted cap like a strawberry), hat_goggles (diving goggles pushed up), hat_flower (big lotus over one ear), hat_headphones | P3, for version 1.1 |

### Kitchen, height about 330 at @3x, bottom centre is the anchor
| ID | Files | Priority |
|---|---|---|
| KI-01..12 | lantern, stool, soy, radio, oil, herbs, frog, steamer, coconut, planet, teapot, candles | P1: lantern, frog, radio, planet, teapot. P2: rest |
| KI-13 | The finished kitchen as one picture with Udo, 1206 x 1500, shown when all 12 are up, and shared by players | P2 |

### Gifts and coins
| ID | File | Size @3x | Priority |
|---|---|---|---|
| CO-01 | coins_handful.png, coins_bigbowl.png, coins_fullpot.png | 360x300 | Packs of 500, 1500 and 4000. The amount must look right at a glance: a hand's worth, a bowl, a pot that spills over | P1 |
| CO-02 | gift_closed.png, gift_open.png | 300x330 | Daily gift | P1 |
| CO-03 | gift_day_1..7.png | 180x180 | 40 coins, Hint, 80, Peek, 120, Chopsticks, 250 | P2 |
| CO-04 | pass_hero.png | 1206x760 | Udo with crown and Midnight Gold bowl behind the counter, for the paywall. No price, no text | P1 |
| CO-05 | streak_7.png | 240x240 | Badge for seven Daily Bowls in a row | P2 |

## Picture prompts

| For | Prompt | Negative (add) |
|---|---|---|
| Paintings | Hand-painted ceramic plate motif of {motif}, flat brush strokes with thick and thin lines, only four flat colours: {ink}, {accent}, {soft}, cream, simple and charming like old folk pottery, centred inside a circle, plain cream background | 3D, gradient, shading, outline in black, plate rim, text, signature |
| frog | Round lucky frog figure, glossy green, cream belly, golden round medal on a red cord, big friendly eyes | coins in the mouth, letters |
| radio | Small turquoise retro radio with one round speaker, handle and short antenna | brand, text, numbers |
| stool | Round bar stool with a thick glossy red cushion and four short brown wooden legs, two golden rings | backrest, person |
| soy | Small dark soy sauce bottle with a red spout cap and a white band with one red wave | letters, wine, beer |
| oil | Round glass jug of golden olive oil with green handle, white band with three green olives | letters, wine, cork |
| herbs | Terracotta pot with a dense round bush of thick glossy green basil leaves | soil, flowers |
| steamer | Stack of three round bamboo dumpling baskets with a domed lid and a small handle | steam, dumplings, letters |
| coconut | Brown coconut with a white rim, pink straw and one pink flower | umbrella, cocktail glass |
| planet | Pink and violet ringed planet lamp with a soft inner glow and a golden ring | space, stars, stand |
| teapot | Round turquoise teapot with a golden handle and foot, one white flower on the belly | steam, cup, letters |
| candles | Three-armed golden candle holder with three white candles and small calm flames | wax drops, religious look |
| lantern | Round orange paper lantern with dark violet caps, golden tassel and three white waves | letters, dragon |
| hat_boater | Flat round straw hat with a green ribbon, seen from the front and slightly from above, empty | head, face |
| hat_leaf | Large round lotus leaf worn as a hat, glossy green with light veins and a small curved stem on top | head, umbrella |
| hat_shades | Red sunglasses with thick round frame and dark violet lenses with two light streaks, front view | face, nose |
| hat_antenna | Thin violet headband with two short springs that carry small yellow stars | head, ears |
| hat_crown | Thick golden crown with five round tips, red velvet inside, red and light blue round stones | head, cross |
| gift_open | Open red gift box, lid leaning at the side, golden noodle ribbon, warm light coming out | text, tag, confetti |
| coins_handful | Three thick golden coins with a raised noodle spiral, leaning on each other | dollar sign, hand |
| coins_bigbowl | Small red bowl with a cream rim, filled with thick golden coins with a noodle spiral | dollar sign, chopsticks |
| coins_fullpot | Copper pot spilling over with thick golden coins that carry a noodle spiral, front view | dollar sign, treasure chest |
| pass_hero | Round steamed bun chef with noodle moustache wearing a golden crown, holding a dark blue bowl with golden gems on the rim, red curtains, candle light | text, price, wine |

### If you use an image model
Put this in front of every prompt: *"Single glossy 3D vinyl toy object, soft rounded shapes, thick and chunky, smooth clean surface with a clear-coat shine, big soft key light from the top left, cool fill light from the right, thin bright rim light at the upper right, warm saturated colours, slight top-down view (8 degrees), orthographic camera, centred, whole object visible with 8 percent margin, plain light grey background, mobile puzzle game asset, very high detail, 2048 x 2048."*

Put this behind every negative prompt: *"text, letters, logo, watermark, brand, packaging, photo, realistic food photography, flat vector, clip art, outline drawing, black outline, rough texture, dirt, steam, plate, table, extra objects, human hands, cropped, cut off, blurry, low contrast, dull colours, scary, wine, beer, sake, bottle label"*

If a prompt names its own view (for example "from straight above") or its own background, delete that part of the front text.

Attach `udo_idle.png`, `egg.png` and `frog.png` as style references when the tool allows it. Then cut out the object, check the edge on dark plum and on cream, scale to the size in the table, and correct the colours to the hex values given. Check that your plan allows commercial use and write tool and date into `source/PROMPTS.md`.

For the paintings leave the front text away; they are flat on purpose.

## Quality check before you send
- [ ] All 30 paintings on one sheet at 92 points: each can be named by a stranger.
- [ ] Each painting uses only the four colours of its bowl.
- [ ] The three coin packs can be put in order without reading.
- [ ] Every hat fits `udo_idle`, `udo_open`, `udo_happy` and `udo_sleep`.
- [ ] Oil and soy look like oil and soy, never like wine. No label text.

## Common mistakes
- Motifs from known pictures, for example the famous big wave print. Ours is a small lazy wave with a sun.
- Too fine. A line under 5 points in the 200-point box disappears.
- Religious or national symbols.

### What you send back
One zip named `Slurp_R{round}_07-collection.zip`, for example `Slurp_R02_07-collection.zip`. Inside:

```
CHANGELOG.md        what you made or changed, one line per asset ID, with before and after
ISSUES.md           problems you found in other people's work (format in 00-START-HERE.md)
OVERVIEW.png        one sheet with every asset you made, on the real game background, with names
export/             finished files with the exact names from the tables above
source/             editable files or the scripts and prompts that made them
```

Rules: change only files that belong to your table. Never rename or resize an existing file; the app looks files up by name. Never flatten a file that has transparency. If an asset is not ready, leave it out and say so in the CHANGELOG. A placeholder that looks finished costs everybody a round.
