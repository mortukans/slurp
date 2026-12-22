# Start here: how to run the team

This folder holds one prompt per agent. Each prompt works on its own: open the file, copy all of it, paste it into a new chat with the agent, and attach the zip named below.

## Before the first round (you, about 1 hour)

1. Open `03_PLAYABLE_PROTOTYPE/index.html` in Safari or Chrome and play ten levels. It is the reference for everything. If you do not like something, write it down now.
2. Read `README.md`, the part "What only you can decide or supply".
3. Zip this whole package folder as `Slurp_R00_MASTER.zip`. This is the first master.

## Who gets what

| # | Agent | Prompt | Give it | Starts in round |
|---|---|---|---|---|
| 01 | Developer | 01-DEVELOPER-AGENT.md | full master zip | 1 |
| 02 | Characters and animation | 02-CHARACTERS-AND-ANIMATION.md | 02_DESIGN, 03_PLAYABLE_PROTOTYPE, 05_ART, 06_SCREENS | 1 |
| 03 | Boards, tiles and items | 03-BOARDS-TILES-AND-ITEMS.md | the same | 1 |
| 04 | Backgrounds and worlds | 04-BACKGROUNDS-AND-WORLDS.md | the same | 1 |
| 05 | UI, icons and screens | 05-UI-ICONS-AND-SCREENS.md | the same | 1 |
| 06 | Effects and motion | 06-EFFECTS-AND-MOTION.md | the same plus 09_AUDIO | 2 |
| 07 | Meta and collection art | 07-META-AND-COLLECTION-ART.md | the same | 2 |
| 08 | App icon, store and ads | 08-APP-ICON-STORE-AND-ADS.md | the same plus 07_APP_STORE | 2 |
| 09 | Level designer | 09-LEVEL-DESIGNER-AGENT.md | 02_DESIGN, 03_PLAYABLE_PROTOTYPE, 04_LEVELS | 2 |
| 10 | Tester | 10-QA-AGENT.md | full master zip plus the developer's latest zip | 3 |
| 11 | Store texts and launch | 11-ASO-AND-LAUNCH-AGENT.md | 02_DESIGN, 06_SCREENS, 07_APP_STORE | 3 |
| 12 | Art director | 12-ART-DIRECTOR-REVIEW.md | all zips of the round | end of every round |

Short on agents? The minimum that works: 01, 02, 03, 05, 12. The art for 04, 06, 07 and 08 in this package is good enough for a first version.

## How the zip swap works

One round goes like this:

1. You send every agent the current master zip and its prompt. From round 2 on, add the review of the last round.
2. Every agent sends back one zip: `Slurp_R02_03-boards.zip` (round number, agent number, short name).
3. You give all returned zips to the art director (prompt 12). It returns `Slurp_R02_REVIEW.md` with scores, a list of issues and, for each asset, "take", "take after fix" or "keep the old one".
4. You give the "take" files, the review and the current code to the developer. The developer builds the new master: `Slurp_R02_MASTER.zip`. Only the developer makes a master. That keeps one truth.
5. Next round.

Two designers on the same task: give both the same prompt and call the zips `03a` and `03b`. The art director picks per asset, not per zip. In the next round each of them gets the other one's best work with the words: "This beat yours on these points. Beat it."

### What every returned zip must contain

`CHANGELOG.md`, `ISSUES.md`, `OVERVIEW.png` (the developer: `BUILD.md` and screenshots in its place), `export/`, `source/`. Send back a zip that lacks one of these without looking further.

### CHANGELOG format

```
# Slurp R02, agent 03-boards
| Asset ID | File | Change | Why |
|---|---|---|---|
| BT-04 | egg.png | yolk bigger, white shine moved to top left | read as a button at 40 points |
Not done: BT-21, needs the final broth colours.
```

### Issue format

```
R02-03-001 | P1 | play, level 58 | mushroom.png | Looks like a manhole at 27 points | Bigger white star, lighter cap | open
```

Fields: number (round, agent, counter), priority, where, file, what is wrong, proposed fix, state (open, fixed in R.., rejected with reason).

| Priority | Meaning | Rule |
|---|---|---|
| P1 | Blocks release: crash, wrong rules, wrong ad moment, purchase fails, unreadable, copied look | Must be fixed in the next round |
| P2 | A player would notice: ugly, confusing, slow | Fix before release |
| P3 | Nice to have | Fix when free, or move to ROADMAP.md |

## The rounds and when each is done

| Round | Goal | Done when |
|---|---|---|
| R1 Foundation | Developer: M0 to M2. Designers 02 to 05: all P1 assets | The app runs on a phone, levels 1 to 20 can be played with the real rules, the test vectors pass. P1 art scores 6 or more |
| R2 Complete game | Developer: M3 and M4. Agents 06, 07, 08, 09 join | All screens of SCREENS.md exist (28 pictures), all six places, all rule cards. No screen shows a placeholder picture |
| R3 Money and polish | Developer: M5 and M6. Testers join | Ads, consent, purchases and restore work with test accounts. Every ad test in prompt 10 passes. Average art score 7.5 |
| R4 Release | Developer: M7. Agent 11 finishes the store page | No open P1, no more than five P2. Average art score 8, nothing under 7. TestFlight build played by at least 5 real people for 3 days |

If a round does not reach its line, repeat it with only the open issues. Do not move on "for now".

## Rules that save you trouble

- The prototype wins on look and feel. `03_PLAYABLE_PROTOTYPE/src/engine.js` wins on rules. `02_DESIGN/tokens.json` wins on colours and sizes.
- Never let two agents change the same file in the same round.
- When an agent says "done", ask for proof: a screenshot, a passing test, a file list.
- When results stop getting better, start a new chat with the same prompt and the latest master. Fresh eyes help agents too.
- Test on a real iPhone from round 1 on. Many problems (wrong taps, heat, loud sound) never show on a computer.
