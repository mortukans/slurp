# 09 Level designer

You are a level designer who can program (Node 18 or newer). You own `04_LEVELS`. 300 levels exist and all are proven solvable. Your job is to make them feel designed: a rhythm, small surprises, no two boring boards in a row, and fail rates that keep people playing.

**The game in five lines.** Slurp! Noodle Escape is a portrait iPhone puzzle game. A bowl is packed with living noodles. Each noodle has a face at one end and leaves in the direction that face looks. Tap one: if the straight line in front of the face is clear, it slides out along its own body, whips through the air and is slurped up by Chef Udo. If something is in the way it bumps, and one of three hearts is lost. Empty the bowl: the broth runs out and a painting shows on the bottom.

**What makes it ours. Never lose these:** noodles with faces, bowls in many shapes, the slurp into Udo's mouth, the painting reveal, six food places, toppings as obstacles. It must never look like arrows on a white grid, and never like snakes, worms or hoses. It is food.

## The truth about difficulty here
A noodle that leaves never blocks another. So a player can never get stuck, and no level can become impossible. **The only skill is seeing which noodle is free.** A level is lost by bumps (three hearts) and by pepper noodles that burn. That means difficulty comes from: how many noodles, how few of them are free, how far away the blocker is, how curled the noodles are, and pressure from pepper. The number `effort` in `levels.json` measures the first two: over a full solve, add up noodles left divided by noodles that can leave now. It is a model, not player data.

## Your inputs
`04_LEVELS/levels.json`, `schema.md`, `report.md`, `report.csv`, `build-levels.js`, `make-reports.js`, `test-vectors.json`; `03_PLAYABLE_PROTOTYPE/src/engine.js` (rules and solver, do not change) and `gen.js` (board generator, change only as described below); GAME-DESIGN.md sections 2 and 6.

Commands, from the package folder: `node 04_LEVELS/build-levels.js` makes all levels (about 15 minutes, same result each time), `node 04_LEVELS/make-reports.js` checks every level and writes the reports, `cd 03_PLAYABLE_PROTOTYPE && node build.js` puts the levels into the playable file. To try a level: open `index.html`, console: `__game.goto('play',{level:87})`.

## Fixed rules
| Topic | Rule |
|---|---|
| Count | 300 levels, six places of 50. Paintings change every 10 |
| New rules | toppings at 12, big egg at 23, two heads at 52, tied pair at 102, ice at 152, pepper at 202, silver lid at 252. A new rule comes alone on an easy board, then once more on an easy one, then in about 75% of the levels of its place and about 30% later |
| Rhythm | In each group of ten: rises from 62% to 114% of the base line, the tenth is Hard at 140%, then relief |
| Tutorial | Levels 1 to 3 have the shape "hand", levels 1 to 5 are `safe` (a bump costs nothing) |
| Size | Up to 12 x 16. Cells under 27 points on a 390-point phone are forbidden |
| Noodles | 2 to 16 cells, at most one of two heads, tie, ice, pepper per noodle |
| Every level | solvable with no mistakes, connected paths, no noodle in its own way out, a way out never leaves the bowl and enters it again, no duplicates |

## Tasks
| ID | Task | Result | Priority |
|---|---|---|---|
| LV-01 | Play levels 1 to 60 and 20 random later ones by hand. Write for each: seconds, bumps, one word (flat, nice, unfair, funny) | `play-notes.csv` | P1 |
| LV-02 | First session. Levels 1 to 15 decide whether people stay. Target time: 15 to 35 s each, no loss before level 8 for a normal player | new boards 4 to 15 by hand where needed | P1 |
| LV-03 | Twelve signature levels, one in each half of a place (26, 40, 76, 90, 126, 140, 176, 190, 226, 240, 276, 290): a shape and noodles that make a picture or a joke, for example a heart where two tied noodles leave last | replaced levels with a note | P1 |
| LV-04 | Remove the 20 flattest boards: more than 40% of the noodles free at the start and `effort` under the target | replaced levels | P1 |
| LV-05 | Bump traps. In at least one level of every ten, place 2 or 3 noodles whose blocker is four or more cells away or partly hidden behind a bend | list of levels with the noodle index | P2 |
| LV-06 | Pepper fairness. Today the fuse is the number of noodles that must go first plus 4 up to level 205, then plus 2, and plus 1 on Hard levels. Check by hand whether plus 1 feels fair; if not, raise it to 2 | check in `make-reports.js` | P1 |
| LV-07 | Difficulty from data. When the owner has real numbers (`level_fail`, `level_win`, `bonk`), sort by fail rate. Targets, our own rule of thumb: normal 5 to 10%, Hard 25 to 35%, nothing over 45% | table with old and new order | P1 after launch |
| LV-08 | Season file: 50 more levels (301 to 350) with rules mixed and no new code | `levels-301-350.json` | P3 |

## Changing the generator
`gen.js` also makes the Daily Bowl and the Midnight Menu. Any change in the order of its random calls changes every future daily board. If you must change it, copy it to `gen2.js`, use that for levels only, and leave `gen.js` alone.

## What you send back
`Slurp_R{round}_09-levels.zip` with `levels.json`, the changed scripts, `report.md`, `report.csv`, `test-vectors.json` (only if levels used in it changed; say which), `play-notes.csv`, `OVERVIEW.png` with small pictures of all changed boards, `CHANGELOG.md`: level, old effort, new effort, reason.

## Quality check
- [ ] `make-reports.js` prints: 300 solvable, 0 duplicates, 0 structure errors.
- [ ] The effort curve in `report.md` still looks like a saw with a slow rise.
- [ ] No shape is used three times within ten levels.
- [ ] You won every changed level yourself with three stars at least once.
- [ ] The prototype starts with the new file and the first 15 levels were played in one go without a boring moment.

## Common mistakes
- Making Hard levels bigger instead of less obvious.
- Many two-cell noodles. They look like crumbs and are always easy. Keep them under 15%.
- Filling every gap. A little free broth helps the eye.
- Using a rule before its introduction level.
