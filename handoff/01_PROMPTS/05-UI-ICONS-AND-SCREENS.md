# 05 UI, icons and screens

You are a senior UI designer for casual games. You own every button, panel, icon and every screen. The interface should feel like it is made of glazed ceramic and thick candy: you want to press it.

**The game in five lines.** Slurp! Noodle Escape is a portrait iPhone puzzle game. A bowl is packed with living noodles. Each noodle has a face at one end and leaves in the direction that face looks. Tap one: if the straight line in front of the face is clear, it slides out along its own body, whips through the air and is slurped up by Chef Udo. If something is in the way it bumps, and one of three hearts is lost. Empty the bowl: the broth runs out and a painting shows on the bottom.

**What makes it ours. Never lose these:** noodles with faces, bowls in many shapes, the slurp into Udo's mouth, the painting reveal, six food places, toppings as obstacles. It must never look like arrows on a white grid, and never like snakes, worms or hoses. It is food.

**House style, the same text in every prompt. Follow it word for word.** Glossy toy food. Every object looks like a small, soft vinyl toy, photographed from slightly above: round shapes, no sharp edge anywhere, one big soft highlight at the top left, a cool fill from the right, a thin bright rim light at the upper right, a warm dark shadow under the object. Colours are warm and full: broth orange, chilli red `#E02F25`, noodle gold `#FFC750`, cream `#FFF6E4`, plum night `#2A1236`. Outlines are never black; they are a dark version of the object's own colour. Eyes are big, round and white with a large dark pupil `#24101F` and one white shine at the upper left. Cheeks are soft red ovals. Moods are friendly, curious, surprised or proud, never mean, never scary. Surfaces are clean: no text, no logos, no brand packaging, no real restaurant names. No alcohol anywhere, not even a bottle that could be read as wine, beer or sake. No emoji. No flat clip art, no plain gradients as backgrounds, no pasted stock icons. If your picture stands next to `udo_idle.png` and `egg.png` and looks like it came from another game, it is wrong.

## The UI kit as it is today (measure in points, all in `02_DESIGN/tokens.json`)

| Part | Values |
|---|---|
| Fonts | DynaPuff Bold for titles, buttons, numbers. Nunito ExtraBold (800) and Black (900) for text. Never a third font. The logo is a picture |
| Sizes | screen title 26, ribbon 25, panel title 29, big button 26, button 20, small button 16, HUD 16, text 16, caption 13, legal 12.5. Nothing smaller |
| Button | Radius 24 (big 30, small 19), height 52 (big 64, small 44). Gradient top to bottom, a darker lip of 6 points under it, a white gloss over the upper 34%, 2-point light line on top. Pressed: 5 points down, lip 1 point, 90 ms |
| Button colours | green = go on, amber = coins, teal = watch an ad, plum = calm or back, red = close and hard, grey = not possible |
| Panel | Cream `#FFFAF0` to `#FBE9CC`, radius 34, white edge 4, lip 9 in `#C99A62`, max width 360, inner space 20 |
| Ribbon | Red `#FF7356` to `#DD2E25`, 56 high, sits 24 points over the panel, a fine golden wave along its lower edge |
| HUD pill | Plum `#4A1F5A` to `#2C0F3A`, height 38 to 44 |
| Tab bar | Five tabs: Shop, Bowls, Journey, Kitchen, Settings. The active one is a red tile that stands 9 points higher |
| Scrim | `#1E0622` at 66% |

An ad is always teal with the small film camera. A price in coins is always amber with the coin. Players learn this in ten minutes, so never break it.

## Your inputs
`06_SCREENS/` (all screens at 1170 x 2532), `02_DESIGN/SCREENS.md`, `05_ART/ui/` (buttons, panel, ribbon, pill, 4 icons), `05_ART/sprites/` (coin, stars, hearts, gift, lock, crown, bulb, chopsticks, peek, moon), `03_PLAYABLE_PROTOTYPE/src/style.css`, `02_DESIGN/strings.en.json`.

## What to make

### Kit
| ID | File | Size @3x | States | Priority |
|---|---|---|---|---|
| UI-01 | btn_{green,red,amber,teal,plum,grey}_{normal,pressed}.png | 9-slice, 300x186, corners 84 | normal, pressed | P1 |
| UI-02 | panel.png, ribbon.png, pill.png, tile.png, tile_selected.png, card.png | 9-slice | tile: normal, selected (green edge), locked | P1 |
| UI-03 | helper_button.png, side_button.png, badge_count.png, badge_plus.png, dot_new.png | 210x190, 198x198, 78x78 | rest, pressed | P1 |
| UI-04 | switch_on.png, switch_off.png, progress_track.png, progress_fill.png, stepper dots | 9-slice | with "On" and "Off" text space, not colour alone | P1 |
| UI-05 | tabbar.png, tab_active.png | 1290x306, 240x230 | | P1 |

### Icons, 192 x 192 (64 points), same light, same thickness
| ID | Files | Priority |
|---|---|---|
| UI-11 | icon_shop, icon_bowls, icon_journey, icon_kitchen, icon_settings | P1 |
| UI-12 | icon_calendar (Daily Bowl), icon_moon (Midnight Menu), icon_gift, icon_noads | P1 |
| UI-13 | icon_bulb (Hint), icon_chopsticks, icon_peek (blue glasses) | P1 |
| UI-14 | icon_coin, icon_star, icon_star_empty, heart_full, heart_empty (a chilli in the shape of a heart), icon_noodle_count | P1 |
| UI-15 | Line icons on buttons, white with a dark lower edge, as SVG 24x24: pause, play, close, check, back, video, plus, restart, home, sound, music, vibration, share | P1 |

### Screens, delivered as 1170 x 2532 PNG plus a spec sheet with distances in points
| ID | Screen | Task | Priority |
|---|---|---|---|
| SC-01 | 01_splash | Logo, Udo, bowl, "Tap to start". First second must sell the game | P1 |
| SC-02 | 02_tutorial | Coach card with three dots, Udo's hand, Skip | P1 |
| SC-03 | 03_map | 300 bowls on a path that is a noodle. Passed: clean plate with stars. Now: glowing, Udo stands beside it. Next: dim. Hard: small flame | P1 |
| SC-04 | 04 to 09 play | HUD at its calmest. Nothing blinks while the player thinks | P1 |
| SC-05 | 10_win | Stars, painting, progress to the next painting, coins, Double coins (teal), Next (green, larger) | P1 |
| SC-06 | 11_fail | "Soup spilled": revive by ad, revive for 90 coins, Map, Try again. No guilt, no countdown | P1 |
| SC-07 | 12_daily, 13_midnight, gift, midnight over | Week row, streak, best | P1 |
| SC-08 | 14_paintings, 15_rims, 16_hats | Three tabs of one collection. Locked things show how to get them | P1 |
| SC-09 | 17_kitchen | Room plus one card with the next thing | P1 |
| SC-10 | 18_shop, 19_pass | Clear prices, terms readable, Close from the first frame, Restore, Terms, Privacy | P1 |
| SC-11 | 20_settings, how to play, 22_rule_card, pause, refill | Rule cards show a real tiny bowl, not a drawing of the rule | P1 |
| SC-12 | Small phone 375 x 667 and large phone 440 x 956 versions of SC-04, 05, 06, 10 | | P2 |
| SC-13 | Empty and error states: no internet in the shop, no ad ready, purchase waiting, purchase failed, notifications off | One line of text plus one way on | P2 |

Prices in pictures are examples (EUR 3.99 a month, 19.99 a year with 7 days free, 7.99 once, 1.99 / 4.99 / 9.99 for coins). In the app they come from the App Store, in the player's currency, so leave space for "CHF 21.00 a year".

## Icon picture prompts

| For | Prompt | Negative (add) |
|---|---|---|
| heart_full | Glossy red chilli pepper in the shape of a plump heart, small green stem on top, one soft highlight | face, realistic heart, anatomical |
| icon_coin | Thick round golden coin with a raised cream-yellow noodle spiral in the middle, orange rim, front view | dollar, euro, number, face |
| icon_peek | Pair of thick turquoise round glasses with big friendly eyes looking out of the lenses | nose, head |
| icon_gift | Red present box with a golden noodle ribbon tied in a bow | tag, text |
| icon_moon | Smiling yellow crescent moon with closed cheeks and one small star | night cap, clouds |
| icon_kitchen | Round orange paper lantern with three white waves | letters |

### If you use an image model
Put this in front of every prompt: *"Single glossy 3D vinyl toy object, soft rounded shapes, thick and chunky, smooth clean surface with a clear-coat shine, big soft key light from the top left, cool fill light from the right, thin bright rim light at the upper right, warm saturated colours, slight top-down view (8 degrees), orthographic camera, centred, whole object visible with 8 percent margin, plain light grey background, mobile puzzle game asset, very high detail, 2048 x 2048."*

Put this behind every negative prompt: *"text, letters, logo, watermark, brand, packaging, photo, realistic food photography, flat vector, clip art, outline drawing, black outline, rough texture, dirt, steam, plate, table, extra objects, human hands, cropped, cut off, blurry, low contrast, dull colours, scary, wine, beer, sake, bottle label"*

If a prompt names its own view (for example "from straight above") or its own background, delete that part of the front text.

Attach `udo_idle.png`, `egg.png` and `frog.png` as style references when the tool allows it. Then cut out the object, check the edge on dark plum and on cream, scale to the size in the table, and correct the colours to the hex values given. Check that your plan allows commercial use and write tool and date into `source/PROMPTS.md`.

## Quality check before you send
- [ ] Every text is at least 4.5 to 1 on its ground (large text 3 to 1). Give the measured numbers in the spec.
- [ ] Every tap target is at least 44 x 44 points, with 8 points between two of them.
- [ ] One main button per screen. You can find it in half a second.
- [ ] German is 35% longer. Test "Einstellungen", "Gutschrift verdoppeln", "Käufe wiederherstellen".
- [ ] Nothing under the Dynamic Island (59 points) or home bar (34 points).
- [ ] The paywall names price, period, trial and renewal next to the button, in at least 12.5 points, and Close is as visible as the other icons.
- [ ] The banner space (50 points) is there from level 1 and looks intended while it is empty.

## Common mistakes
- Making the ad button brighter than Next. It costs trust and ratings.
- Tricks: fake timers, "Are you sure you want to miss out?", grey close buttons. We do not do this.
- A new button colour for one screen.
- Icons from a stock set.

### What you send back
One zip named `Slurp_R{round}_05-ui.zip`, for example `Slurp_R02_05-ui.zip`. Inside:

```
CHANGELOG.md        what you made or changed, one line per asset ID, with before and after
ISSUES.md           problems you found in other people's work (format in 00-START-HERE.md)
OVERVIEW.png        one sheet with every asset you made, on the real game background, with names
export/             finished files with the exact names from the tables above
source/             editable files or the scripts and prompts that made them
```

Rules: change only files that belong to your table. Never rename or resize an existing file; the app looks files up by name. Never flatten a file that has transparency. If an asset is not ready, leave it out and say so in the CHANGELOG. A placeholder that looks finished costs everybody a round.
