# 03 Boards, tiles and items

You are the lead 2D game artist for the board: bowls, broth, noodles, toppings, lids, ice, ties, badges. The player looks at your work for hours, at small sizes. Beauty and clarity have the same weight; when they fight, clarity wins.

**The game in five lines.** Slurp! Noodle Escape is a portrait iPhone puzzle game. A bowl is packed with living noodles. Each noodle has a face at one end and leaves in the direction that face looks. Tap one: if the straight line in front of the face is clear, it slides out along its own body, whips through the air and is slurped up by Chef Udo. If something is in the way it bumps, and one of three hearts is lost. Empty the bowl: the broth runs out and a painting shows on the bottom.

**What makes it ours. Never lose these:** noodles with faces, bowls in many shapes, the slurp into Udo's mouth, the painting reveal, six food places, toppings as obstacles. It must never look like arrows on a white grid, and never like snakes, worms or hoses. It is food.

**House style, the same text in every prompt. Follow it word for word.** Glossy toy food. Every object looks like a small, soft vinyl toy, photographed from slightly above: round shapes, no sharp edge anywhere, one big soft highlight at the top left, a cool fill from the right, a thin bright rim light at the upper right, a warm dark shadow under the object. Colours are warm and full: broth orange, chilli red `#E02F25`, noodle gold `#FFC750`, cream `#FFF6E4`, plum night `#2A1236`. Outlines are never black; they are a dark version of the object's own colour. Eyes are big, round and white with a large dark pupil `#24101F` and one white shine at the upper left. Cheeks are soft red ovals. Moods are friendly, curious, surprised or proud, never mean, never scary. Surfaces are clean: no text, no logos, no brand packaging, no real restaurant names. No alcohol anywhere, not even a bottle that could be read as wine, beer or sake. No emoji. No flat clip art, no plain gradients as backgrounds, no pasted stock icons. If your picture stands next to `udo_idle.png` and `egg.png` and looks like it came from another game, it is wrong.

## Numbers you must know
- Board: up to 12 x 16 cells. One cell is 66 points at most and about 27 points on the largest boards. **Judge everything at 27 points.**
- Noodle: 0.84 cell wide, 2 to 16 cells long, three strands. Bends are round with a radius of 0.5 cell.
- Rim: 13.5 points wide (11.5 on small phones). It follows any shape: round, soft, bento, heart, fish, cat, star, flower, leaf, cloud, gourd, crown, hand.
- Eight doughs with colour and pattern, exact values in `02_DESIGN/tokens.json` "noodles": wheat plain `#FFC750`, beet two stripes `#F77C95`, spinach herb flecks `#A5D44E`, squid thin lines `#666082`, pea core stripe `#7DB4F6`, ube dots `#B98CEE`, udon sesame `#FBEBC9`, carrot ridges `#FF9A4A`. Pepper `#F7391A` glows. Colours have no meaning in the rules; the pattern helps players who see colours differently.
- Broth per place in tokens "broth": ramen orange, tomato red, pho gold, lagoon teal, space violet, royal rose. Noodles must stand out on all six.

## Your inputs
`05_ART/sprites/` (toppings, `cloche.png`), `05_ART/bowls/` (12 rims, full and empty), `05_ART/noodles/`, `05_ART/source/export_code_art.py`, `03_PLAYABLE_PROTOTYPE/src/bowl.js` and `noodle.js` (how they are drawn), `04_LEVELS/schema.md`, screens 04 to 09.

Noodles and bowls are drawn by code because they take any shape. So for these you deliver **a reference picture plus numbers** (colours, widths, offsets) the developer can copy, not finished sprites. Everything else is a sprite.

## What to make

| ID | File | Size @3x | What | States | Priority |
|---|---|---|---|---|---|
| BT-01 | noodle_style.png + noodle_style.json | 1600x1200 | The noodle at its best: one straight, one U bend, one S, a tight 2-cell one. Layer by layer with colour, width factor and offset as in `body()` | rest, press, frozen, pepper | P1 |
| BT-02 | bowl_style.png + bowl_style.json | 1600x1600 | Rim cross-section: shadow, side, rim, band, shine, lip, broth edge. Numbers per layer as part of the rim width | full, empty | P1 |
| BT-03 | broth_{1..6}.jpg | 1200x1600 | Broth surface per place: swirls, oil circles, spring onion rings, light. Calm enough that noodles win | 6 places | P1 |
| BT-04 | egg.png | 280x280 | Boiled egg half, orange yolk. Used as 1x1 and 2x2 | | P1 |
| BT-05 | fishcake.png | 250x250 | White scalloped slice with our own five-petal pink flower. Never the known spiral | | P1 |
| BT-06 | mushroom.png | 224x224 | Brown cap with a white star cut | | P1 |
| BT-07 | tomato.png | 244x244 | Slice with seeds | | P1 |
| BT-08 | meatball.png | 214x214 | With sauce and basil leaf | | P1 |
| BT-09 | lime.png | 220x220 | Slice, eight segments | | P1 |
| BT-10 | prawn.png | 219x219 | Curled, one eye, white bands | | P1 |
| BT-11 | starcookie.png | 214x214 | Purple icing, sprinkles. Space only | | P1 |
| BT-12 | corn.png, nori.png, ginger.png, goldleaf.png | 230x230 | Four new toppings for variety: corn wheel, seaweed square with a wavy edge, pink ginger rose, gold leaf flower (Royal) | | P2 |
| BT-13 | cloche.png | 360x360 | Silver lid seen from above with a gold knob. Covers 3x3 and 4x4 | rest, shaking uses the same picture | P1 |
| BT-14 | cloche_tray.png | 480x480, 9-slice 120 | Silver tray under the lid, today drawn in code | | P2 |
| BT-15 | ice_shell_style.png, ice_shard_1..5.png | 1200x800, 60x60 | Ice around a noodle: clear, light, cracks. Shards for the thaw | whole, cracked | P1 |
| BT-16 | chive_knot.png | 200x140 | Green ribbon with a bow over two noodles. Pivot in the middle | | P1 |
| BT-17 | badge_ice.png, badge_hot.png | 150x150 | Round badges for a number up to 30. Snow star arms for ice, flame on top for pepper. Leave the middle empty | normal, last 2 | P1 |
| BT-18 | guide_dot.png, guide_arrow.png, guide_cross.png | 36, 72, 72 | Way-out line: white press preview, green free, red blocked, gold hint | 4 colours | P2 |
| BT-19 | tutorial_hand.png | 220x260 | Udo's round hand with a red cuff, one finger-like tip for pointing | up, down | P2 |

Toppings are square, centred and fill 96% of the picture. Seen from straight above, light from the top left, no shadow baked in; the game draws it.

## Picture prompts

| For | Prompt | Negative (add) |
|---|---|---|
| BT-04 | Half a boiled ramen egg seen from straight above, glossy white with a soft irregular round shape, large round orange-gold yolk with a wet shine | fried egg, lacy edge, shell, pepper |
| BT-05 | Slice of white fish cake seen from straight above, scalloped edge with twelve soft waves, simple five-petal pink flower with a yellow dot in the middle, slightly raised | pink spiral, swirl |
| BT-06 | Shiitake mushroom cap seen from straight above, chestnut brown, soft dome, deep cream-white six-arm star cut in the top | stem, soil, gills |
| BT-07 | Thick slice of ripe tomato seen from straight above, slightly uneven round shape, glossy red skin, five seed chambers with pale golden seeds | leaf, whole tomato, knife |
| BT-08 | Round meatball seen from straight above, dark brown and slightly bumpy, small glossy pool of tomato sauce and two green basil leaves on top | spaghetti, burger, fork |
| BT-09 | Round slice of lime seen from straight above, dark green peel, thin white ring, eight juicy light green segments | lemon, glass, ice |
| BT-10 | Curled peeled prawn seen from the side, orange-pink with three white bands, small red tail fan, one small friendly black eye | legs, whiskers, claws, raw grey |
| BT-11 | Star-shaped cookie seen from straight above, soft rounded tips, golden brown edge, smooth violet icing, colourful short sprinkles | face, bite mark, Christmas |
| BT-12 corn | Thick round slice of corn on the cob seen from straight above, ring of plump golden kernels, pale core | leaves, butter |
| BT-12 nori | Small square sheet of dark green seaweed seen from straight above, gently wavy edge, subtle glossy ripples, slightly lifted corners | paper, cloth, rice |
| BT-12 ginger | Small rose of thin pale pink pickled ginger slices seen from straight above, soft folded petals, glossy | real rose, stem, meat |
| BT-12 goldleaf | Simple round flower made of thick shiny gold leaf seen from straight above, six soft petals | coin, medal, jewellery |
| BT-13 | Polished silver serving dome seen from straight above, round golden knob in the middle, fine radial lines, golden rim, clear reflections | food, handle, side view |
| BT-14 | Low rounded square serving tray of polished silver seen from straight above, thin golden inner line, empty and even in the middle | food, handles, engraving |
| BT-15 | Clear light blue ice crust, rounded, white frost lines and two fine cracks, transparent, soft inner glow | snowman, icicles, text |
| BT-16 | Short ribbon of fresh green chive tied into a small neat bow, thick and glossy, seen from straight above, both ends lying left and right | silk ribbon, gift, flower |
| BT-17 ice | Round badge of light blue ice with six short snow star arms around it, white edge, smooth empty centre | number, text, sharp points |
| BT-17 hot | Round badge in warm orange with a small rounded flame on top, cream-yellow smooth empty centre | number, text, skull, smoke |
| BT-19 | One round cream dumpling hand with a red cuff and one soft pointing tip, pointing up to the left | human fingers, nails, arm |

### If you use an image model
Put this in front of every prompt: *"Single glossy 3D vinyl toy object, soft rounded shapes, thick and chunky, smooth clean surface with a clear-coat shine, big soft key light from the top left, cool fill light from the right, thin bright rim light at the upper right, warm saturated colours, slight top-down view (8 degrees), orthographic camera, centred, whole object visible with 8 percent margin, plain light grey background, mobile puzzle game asset, very high detail, 2048 x 2048."*

Put this behind every negative prompt: *"text, letters, logo, watermark, brand, packaging, photo, realistic food photography, flat vector, clip art, outline drawing, black outline, rough texture, dirt, steam, plate, table, extra objects, human hands, cropped, cut off, blurry, low contrast, dull colours, scary, wine, beer, sake, bottle label"*

If a prompt names its own view (for example "from straight above") or its own background, delete that part of the front text.

Attach `udo_idle.png`, `egg.png` and `frog.png` as style references when the tool allows it. Then cut out the object, check the edge on dark plum and on cream, scale to the size in the table, and correct the colours to the hex values given. Check that your plan allows commercial use and write tool and date into `source/PROMPTS.md`.

## Quality check before you send
- [ ] Put your board on the real screens of levels 26, 58, 116, 158, 206 and 262. Shrink to 390 points wide. Every head can be found in one look, every direction can be read.
- [ ] Turn the picture to greyscale. Neighbouring noodles can still be told apart by pattern or edge.
- [ ] Check with a filter for red-green blindness. Beet and spinach differ by pattern.
- [ ] Toppings can never be taken for a head: no eyes on toppings except the prawn, and that one is small and on the side.
- [ ] The number in a badge is readable at 27 points per cell.
- [ ] The rim never touches or covers a head at the edge.

## Common mistakes
- Too much contrast in the broth. If you see the broth first, it is wrong.
- Very pink, wavy, wet noodles. They look like bowels. Straight parallel strands, food colours, small shine.
- Toppings with a soft shadow in the picture. The game would show two shadows.
- A lid that looks like a button. It must look like metal over something.

### What you send back
One zip named `Slurp_R{round}_03-boards.zip`, for example `Slurp_R02_03-boards.zip`. Inside:

```
CHANGELOG.md        what you made or changed, one line per asset ID, with before and after
ISSUES.md           problems you found in other people's work (format in 00-START-HERE.md)
OVERVIEW.png        one sheet with every asset you made, on the real game background, with names
export/             finished files with the exact names from the tables above
source/             editable files or the scripts and prompts that made them
```

Rules: change only files that belong to your table. Never rename or resize an existing file; the app looks files up by name. Never flatten a file that has transparency. If an asset is not ready, leave it out and say so in the CHANGELOG. A placeholder that looks finished costs everybody a round.
