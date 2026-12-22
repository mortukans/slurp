# 08 App icon, store pictures and ads

You are a store artist who has made top-20 icons and screenshots. A stranger gives you 60 pixels and half a second. Everything you make has one job: that this stranger taps.

**The game in five lines.** Slurp! Noodle Escape is a portrait iPhone puzzle game. A bowl is packed with living noodles. Each noodle has a face at one end and leaves in the direction that face looks. Tap one: if the straight line in front of the face is clear, it slides out along its own body, whips through the air and is slurped up by Chef Udo. If something is in the way it bumps, and one of three hearts is lost. Empty the bowl: the broth runs out and a painting shows on the bottom.

**What makes it ours. Never lose these:** noodles with faces, bowls in many shapes, the slurp into Udo's mouth, the painting reveal, six food places, toppings as obstacles. It must never look like arrows on a white grid, and never like snakes, worms or hoses. It is food.

**House style, the same text in every prompt. Follow it word for word.** Glossy toy food. Every object looks like a small, soft vinyl toy, photographed from slightly above: round shapes, no sharp edge anywhere, one big soft highlight at the top left, a cool fill from the right, a thin bright rim light at the upper right, a warm dark shadow under the object. Colours are warm and full: broth orange, chilli red `#E02F25`, noodle gold `#FFC750`, cream `#FFF6E4`, plum night `#2A1236`. Outlines are never black; they are a dark version of the object's own colour. Eyes are big, round and white with a large dark pupil `#24101F` and one white shine at the upper left. Cheeks are soft red ovals. Moods are friendly, curious, surprised or proud, never mean, never scary. Surfaces are clean: no text, no logos, no brand packaging, no real restaurant names. No alcohol anywhere, not even a bottle that could be read as wine, beer or sake. No emoji. No flat clip art, no plain gradients as backgrounds, no pasted stock icons. If your picture stands next to `udo_idle.png` and `egg.png` and looks like it came from another game, it is wrong.

## Rules that Apple enforces
- Screenshots must show the real app in use. Captions and frames are fine, invented screens are not.
- No prices, no "free", "No. 1", "best", no awards, no other apps or phones of other makers in pictures.
- Icon: 1024 x 1024, no transparency, no rounded corners (Apple cuts them), no text.
- No picture may look like another game. Look up the first 50 results for "noodle", "ramen", "arrow puzzle" and "untangle" before you start, and keep away from them.

## Your inputs
`07_APP_STORE/` (three icons, comparison sheet, six screenshots, promo picture, logo, listing), `05_ART/source/store_art.py` (Blender scripts for icon, logo and cut-outs), `02_DESIGN/BRAND-BOOK.pdf`, `06_SCREENS/`, the prototype with its frame-by-frame control (`__game.manual(true)`, `__game.frameAt(ms)`).

## What to make

| ID | File | Size | What | Priority |
|---|---|---|---|---|
| ST-01 | icon-1024.png | 1024x1024 | Main icon, next version. One face, extreme close-up, strong feeling | P1 |
| ST-02 | icon-b-1024.png, icon-c-1024.png | 1024x1024 | Two really different ideas for a store test, not two colours of one | P1 |
| ST-03 | icon-sizes.png | sheet | All three at 1024, 180, 120, 60 and 29 pixels, on a light and a dark home screen between other icons | P1 |
| ST-04 | screenshots/en-US/screenshot-1..6.jpg | 1320x2868 | One flowing background over all six. Captions of 2 to 5 words | P1 |
| ST-05 | screenshot sets with other first pictures | 1320x2868 | Set B starts with the bump, set C with the painting | P2 |
| ST-06 | promo-1024x500.png | 1024x500 | Logo, Udo, flying noodles | P1 |
| ST-07 | preview.mp4 | 886x1920, 15 to 30 s, 30 fps | App preview from real play only. First 3 seconds: a slurp with sound. Plan below | P1 |
| ST-08 | ad_{1..8}_{9x16,1x1,16x9}.mp4 | 1080x1920, 1080x1080, 1920x1080 | From `ad-creatives.md` | P1: 1, 2, 5. P2: rest |
| ST-09 | logo-slurp.png | 2400 wide, transparent | Better version of the wordmark. The S stays a living noodle, the dot stays a fish cake | P2 |
| ST-10 | iap-1024/ | 1024x1024 each | Pictures for the pass and Remove Ads if they are promoted in the store | P3 |

### Screenshot plan
| # | Caption | Screen | It must tell |
|---|---|---|---|
| 1 | Tap. Slurp. Gone. | Level 26, a noodle on its way into Udo's mouth | What you do |
| 2 | Find the free one | Level 58 with Peek lines, green arrows and red crosses | How you think |
| 3 | Find 30 paintings | Win panel | What you get |
| 4 | 300 bowls, 6 places | Level 206 in space, smaller views of other places | How much there is |
| 5 | Ice, pepper, silver lids | Level 262 | That it stays new |
| 6 | Fill Udo's kitchen | Kitchen | Why you come back |

Text at least 110 pixels high, DynaPuff Bold, cream with a dark edge. Check at 200 pixels wide: the first two still work.

### App preview, 24 seconds
0-3 one long slurp, close, with sound. 3-8 five quick slurps with combo words. 8-11 a bump, heart flips. 11-15 ice cracks, lid lifts. 15-19 last noodle, broth drains, painting. 19-22 six places, one second each half. 22-24 kitchen, logo. No hands, no people, only screen recording and short captions.

## Picture prompts

| For | Prompt | Negative (add) |
|---|---|---|
| Icon A | Extreme close-up of a cute round nest of glossy golden noodles with a big happy face, huge round eyes with white shine, open laughing mouth, red cheeks, sitting in a red ramen bowl with cream rim, spring onion ring and half an egg at the edge, deep violet background with a soft glow behind the head, fills the whole square, app icon, very strong contrast | text, letters, chopsticks in front of the face, border, frame, rounded corners, small details, wig, hair |
| Icon B | Extreme close-up of a round steamed bun chef with golden noodle moustache and white hat, eyes wide with joy, slurping a thick golden noodle that has its own tiny surprised face, bright red background with light rays | human face, tongue, teeth, arms |
| Icon C | Three plump noodle characters squeezed together in one bowl, pink, green and blue, big eyes looking in different directions, the pink one in front laughing, golden broth | worms, snakes, balls, candy |
| ST-06 | Wide scene: noodle bar at night with lanterns, the bun chef laughing on the right with chopsticks, three colourful noodles flying through the air, empty calm area on the left for a logo | text, logo, people |

### If you use an image model
Put this in front of every prompt: *"Single glossy 3D vinyl toy object, soft rounded shapes, thick and chunky, smooth clean surface with a clear-coat shine, big soft key light from the top left, cool fill light from the right, thin bright rim light at the upper right, warm saturated colours, slight top-down view (8 degrees), orthographic camera, centred, whole object visible with 8 percent margin, plain light grey background, mobile puzzle game asset, very high detail, 2048 x 2048."*

Put this behind every negative prompt: *"text, letters, logo, watermark, brand, packaging, photo, realistic food photography, flat vector, clip art, outline drawing, black outline, rough texture, dirt, steam, plate, table, extra objects, human hands, cropped, cut off, blurry, low contrast, dull colours, scary, wine, beer, sake, bottle label"*

If a prompt names its own view (for example "from straight above") or its own background, delete that part of the front text.

Attach `udo_idle.png`, `egg.png` and `frog.png` as style references when the tool allows it. Then cut out the object, check the edge on dark plum and on cream, scale to the size in the table, and correct the colours to the hex values given. Check that your plan allows commercial use and write tool and date into `source/PROMPTS.md`.

## Quality check before you send
- [ ] Icon at 60 pixels, next to 20 real icons: you find it first. Ask a person who has not seen it.
- [ ] Icon in greyscale still has one clear face.
- [ ] Screenshots at 200 pixels wide: what the game is becomes clear without reading.
- [ ] Every screenshot is a real screen of the current build. Repeat them when the UI changes.
- [ ] Nothing important in the rounded corners or in the lowest 5%.
- [ ] Ads show real play. A "fail" ad uses a real wrong move, not a fake puzzle.

## Common mistakes
- Whole scenes in an icon. One face, one bowl, done.
- Bowls full of tiny noodles nobody can read.
- Ads with a game that does not exist. It brings installs that leave the same day, and Apple and Google can reject it.

### What you send back
One zip named `Slurp_R{round}_08-store.zip`, for example `Slurp_R02_08-store.zip`. Inside:

```
CHANGELOG.md        what you made or changed, one line per asset ID, with before and after
ISSUES.md           problems you found in other people's work (format in 00-START-HERE.md)
OVERVIEW.png        one sheet with every asset you made, on the real game background, with names
export/             finished files with the exact names from the tables above
source/             editable files or the scripts and prompts that made them
```

Rules: change only files that belong to your table. Never rename or resize an existing file; the app looks files up by name. Never flatten a file that has transparency. If an asset is not ready, leave it out and say so in the CHANGELOG. A placeholder that looks finished costs everybody a round.
