# Ads: 8 videos, 5 ideas for short clips, prompts

All ads show real play. Record with the prototype or the app. In the prototype every frame can be controlled: console `__game.manual(true)`, then `__game.frameAt(ms)`. Record at 1080 x 1920. Keep text out of the top 14% and the lowest 20%, where the apps put their buttons. Sound matters: the slurp is the hook. End card for all: logo, icon, "Slurp! Noodle Escape", 1.5 seconds.

## 1. "One more slurp" (satisfying)
| Second | Picture | Sound, text |
|---|---|---|
| 0-2 | Very close: a long golden noodle is pulled out of the bowl and whips into Udo's mouth | Loud slurp, no music. Text: "wait for it" |
| 2-7 | Five quick slurps, each a bit higher in pitch. "Tasty!", "Slurpy!" | slurp_short, combo1 to combo5 |
| 7-11 | Bowl almost empty. One last noodle looks into the camera, then leaves | Short silence, then the longest slurp |
| 11-13.5 | Broth drains, the painting shows | win sound |
| 13.5-15 | End card | |

## 2. "He picked the wrong one" (fail hook, real play)
| Second | Picture | Sound, text |
|---|---|---|
| 0-2 | Level 58. The finger circles over a pink noodle that is clearly blocked | Text: "Is this one free?" |
| 2-4 | Tap. Bump, stars, both faces say ouch, heart breaks | bonk |
| 4-7 | The finger tries the next. Bump. One heart left. Udo puts his hands to his mouth | bonk. Text: "No..." |
| 7-10 | Camera zooms to a small noodle at the edge. Dotted line shows it is free | hint sound. Text: "This one!" |
| 10-13 | Slurp, and now one after the other can go | combo |
| 13-15 | End card | "Can you see it faster?" |

## 3. "Which one can leave?" (quiz, can be playable)
| Second | Picture | Sound, text |
|---|---|---|
| 0-3 | Level 6 after three slurps, five noodles left, numbers 1 to 5 added in the edit | Text: "Only ONE can leave. Which?" |
| 3-8 | Nothing moves. Noodles blink | Quiet |
| 8-10 | The free one leaves. Slurp | Text: "Did you see it?" |
| 10-13 | Now the other four, one after another | rising combo |
| 13-15 | End card | "300 more inside" |

**Playable version:** the prototype cut down to levels 2, 6 and 12, one file under 5 MB, no network calls, button "Play in the App Store" after the third bowl or after 30 seconds. Works in AdMob, Meta and Unity with their own exit call.

## 4. "Do not touch the pepper" (tension, real play)
| Second | Picture | Sound, text |
|---|---|---|
| 0-2 | Level 206. A red noodle glows, number 3 on it | Text: "3 moves until it burns" |
| 2-8 | Three noodles have to go first. Finger hesitates. Number 2, number 1 | music gets quicker |
| 8-10 | Last moment: the pepper noodle flies into Udo's mouth. His cheeks fill | long slurp |
| 10-13 | Udo laughs. Ice cracks, lid lifts, everything goes | |
| 13-15 | End card | |

## 5. "Bowl of the day" (calm, evening)
| Second | Picture | Sound, text |
|---|---|---|
| 0-3 | Lanterns, steam, rain sound. A full bowl | Text: "Five quiet minutes" |
| 3-10 | Slow, regular slurps. No text | only slurps and rain |
| 10-13 | Cat painting on the bottom | soft win sound |
| 13-15 | End card | "No timer. No rush." |

## 6. "Udo is hungry" (character)
| Second | Picture | Sound, text |
|---|---|---|
| 0-3 | Udo asleep behind a full bowl | Text: "He has not eaten for 22 seconds" |
| 3-5 | Tap. He wakes, mouth open | |
| 5-11 | Everything flies into his mouth, cheeks full after each one | slurps |
| 11-13 | Sleeps again, happy | |
| 13-15 | End card | "Feed him." |

## 7. "Six places in 15 seconds"
| Second | Picture | Sound, text |
|---|---|---|
| 0-12 | One noodle flies out of the bowl at the right edge and arrives in the next place from the left: ramen bar, trattoria, garden, beach, space, palace. Two seconds each | one long slurp that changes with the place |
| 12-13.5 | All six bowls side by side, clean, with paintings | win |
| 13.5-15 | End card | "300 bowls" |

## 8. "Level 1 and level 290"
| Second | Picture | Sound, text |
|---|---|---|
| 0-3 | Level 1: two noodles. Tap, tap, done | Text: "Level 1. Easy." |
| 3-5 | Cut: level 290, more than 30 noodles and a silver lid | record scratch. Text: "Level 290." |
| 5-12 | Fast play, all correct, combo words | music faster |
| 12-13.5 | Empty. Udo jumps, the painting shows | win |
| 13.5-15 | End card | |

Fail or quiz hooks: 2, 3 and 4. All three use boards from the game. Start with 1, 2 and 5: three different feelings, so the result tells you something.

## Five ideas for TikTok, Reels and Shorts
1. **Slurp sounds, rated.** Play the seven slurps of the game, let people vote for the best one. Use the winner in the game and say so.
2. **Real noodles, game noodles.** Slurp one real noodle next to the phone, same moment, same sound.
3. **Daily Bowl together.** Every day the same board, film your time, ask "faster?". It is the same for everyone.
4. **Making of.** From three grey tubes to a living noodle in 20 seconds. Files are in `05_ART/source`.
5. **Name the noodle.** Show a new face each day; the best name becomes its name in the update notes.

## Prompts for a video tool
For mood pictures around real play only. Never let a tool invent game scenes; Apple, Google and players treat that as a false promise.

**Opening, noodle bar:** "Miniature toy diorama of a small noodle bar at night, two glowing orange paper lanterns, wooden counter, steam rising from a red bowl, soft warm light, glossy vinyl toy look, slow camera move towards the bowl, shallow depth of field, 4 seconds, vertical 9:16. No people, no text, no logos, no bottles."

**Udo laughs:** "Round steamed bun character as a chef with a white hat and a curly moustache made of golden noodle, glossy vinyl toy, stands behind a wooden counter, opens his mouth wide in happy surprise, then closes his eyes and chews with full cheeks, bouncy cartoon timing, plain dark violet background, 4 seconds, vertical 9:16. Keep the character exactly as in the reference image. No arms, no teeth, no text." Reference: `05_ART/sprites/udo_open.png` and `udo_happy.png`.

**Noodle flight:** "One thick glossy golden noodle made of three soft strands with a tiny happy face flies in a big curve through the air, small drops of broth follow, dark violet background, slow motion, soft top left light, 3 seconds, vertical 9:16. No hands, no bowl, no text, it must look like food, not like a snake."

**Negative for all:** "text, letters, logo, watermark, people, fingers, realistic food photo, snake, worm, alcohol, bottles, flicker, morphing shapes"

## Rules for ads
- Show only what is in the game. No invented choices, no "99% cannot do this", no fake phone messages, no crying people.
- No music without a licence. `09_AUDIO/music_loop.m4a` is made for this game and may be used.
- No children in ads, no "for kids".
- Change one thing per test. Give each video at least 1,000 views or EUR 30 before you judge it.
