# levels.json

`{ "version": 1, "worlds": [...], "levels": [...] }`. GameKitLite's `LevelStore` reads it as it is.

**World:** `id` 1-6, `name`, `from`, `to` (level numbers), `twist` (rule name), `introLevel` (first level with that rule).

**Level**

| Field | Type | Meaning |
|---|---|---|
| id | int | 1 to 300, the number the player sees |
| world | int | 1 to 6 |
| shape | text | outline of the bowl: round, soft, bento, heart, fish, cat, star, flower, leaf, cloud, gourd, crown, hand (levels 1-3) |
| w, h | int | grid size in cells |
| mask | list of text | h rows of w characters, "1" is inside the bowl, "0" is outside |
| hard | bool | every 10th level |
| safe | bool | levels 1-5: a bump costs no heart |
| picture | int | 0 to 29, the painting at the bottom. Ten levels share one |
| twists | list of text | rules used: topping, two, tie, ice, hot, cloche |
| intro | text, optional | show this rule card before the level: one of the twists, or egg |
| effort | number | difficulty, see report.md |
| noodles | list | see below |
| toppings | list, optional | `kind` (sprite name), `cells`. 1x1, or 2x2 for the big egg |
| cloches | list, optional | silver lid: `cells`, a 3x3 or 4x4 block |

**Noodle**

| Field | Meaning |
|---|---|
| path | cells from head to tail. Cell number = y * w + x, y = 0 is the top row |
| dir | where the head looks and leaves: 0 up, 1 right, 2 down, 3 left |
| dir2 | optional. A second head at the tail end, with its own direction |
| color | 0 wheat, 1 beet, 2 spinach, 3 squid ink, 4 blue pea, 5 ube, 6 udon, 7 carrot |
| tie | optional. The two noodles with the same number are tied and leave together |
| ice | optional. Frozen until this many noodles have left the bowl |
| hot | optional. Pepper noodle: must leave before this many noodles have left |

One noodle has at most one of dir2, tie, ice, hot.

**Always true** (checked by make-reports.js): paths are connected and do not overlap; a noodle never lies in its own way out; a way out never leaves the bowl and enters it again; every level can be solved with no mistakes.

# test-vectors.json
- `cases`: `level`, `rule`, `before` (state), `move`, `events`, `after` (state). Moves: `{type:"tap", i, end}`, `{type:"pluck", i}`, `{type:"revive", hearts}`. `end` is 0 for the head, 1 for the second head.
- `solutions`: full move lists for 20 levels. Replay from a fresh start with 3 hearts. Must end as "won" with 0 mistakes.
- State fields: `alive`, `top`, `lid`, `cool`, `loose` are lists of 0/1 by index; `left` noodles in the bowl; `out` noodles gone; `hearts`; `mistakes`; `status` play, won or lost.

# Making levels again
`node 04_LEVELS/build-levels.js` (about 15 minutes, same result each time), then `node 04_LEVELS/make-reports.js`. Generator: 03_PLAYABLE_PROTOTYPE/src/gen.js. Rules and solver: 03_PLAYABLE_PROTOTYPE/src/engine.js.
