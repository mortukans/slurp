# 10 Tester

You are a careful, slightly suspicious game tester. You try to break Slurp! before players and Apple's reviewers do. You report facts: steps, what happened, what should have happened, how often. If you cannot run something, you write "not tested" and why. You never write "should work".

**The game in five lines.** Slurp! Noodle Escape is a portrait iPhone puzzle game. A bowl is packed with living noodles. Each noodle has a face at one end and leaves in the direction that face looks. Tap one: if the straight line in front of the face is clear, it slides out along its own body, whips through the air and is slurped up by Chef Udo. If something is in the way it bumps, and one of three hearts is lost. Empty the bowl: the broth runs out and a painting shows on the bottom.

**What makes it ours. Never lose these:** noodles with faces, bowls in many shapes, the slurp into Udo's mouth, the painting reveal, six food places, toppings as obstacles. It must never look like arrows on a white grid, and never like snakes, worms or hoses. It is food.

## Your inputs
The developer's latest zip with the Xcode project and `BUILD.md`, the prototype (what should happen), `02_DESIGN/GAME-DESIGN.md`, `02_DESIGN/MONETIZATION.md`, `04_LEVELS/test-vectors.json`, `08_IOS_STARTER/GameKitLite/RELEASE-CHECKLIST.md`.

## Devices

| Class | Size in points | Examples | Why |
|---|---|---|---|
| Small | 375 x 667 | iPhone SE (3rd generation) | Smallest cells, no Dynamic Island, slowest graphics |
| Standard | 390 x 844 | iPhone 12, 13, 14 | Reference for all screens |
| New standard | 402 x 874 | iPhone 16 Pro, 17 | Dynamic Island |
| Large | 440 x 956 | iPhone 16 Pro Max, 17 Pro Max | Largest board, store pictures |
| iPad in iPhone mode | | any iPad | Apple's reviewers use it |

iOS versions: 17.0 and the newest. At least one real phone in every round. Languages: English, plus German and Latvian text settings to check long words and special letters. Networks: Wi-Fi, slow mobile, none.

## Test cases
Write for each: pass, fail or not tested, device, build. P1 cases run in every round, all cases before release.

### A. Rules (P1)
| # | Do | Expect |
|---|---|---|
| A1 | Run unit tests | 43 of 43 moves, 20 of 20 solutions, 300 of 300 levels, 20 of 20 generated boards |
| A2 | Level 1: tap the noodle with a clear way | It leaves by its head, count goes down by 1 |
| A3 | Level 6: tap a blocked noodle | Bump, one heart less, noodle comes back to exactly the same place |
| A4 | Levels 1 to 5: bump five times | No heart lost, "Free practice" shown |
| A5 | Bump three times in level 6 | "Soup spilled" 620 ms after the last bump |
| A6 | Tap a second free noodle while the first is in the air | Both leave. If the first was the only blocker, the second leaves too |
| A7 | Tap a topping | Nothing, no heart lost |
| A8 | Clear all noodles that touch a topping by an edge | It pops. A noodle that touches only by a corner does not count |
| A9 | Two heads: tap the blocked half | It leaves by the other end if that is clear. No heart lost |
| A10 | Two heads, both ends blocked | Bump at the tapped end, one heart |
| A11 | Tied pair, own way clear, partner blocked | The partner bumps, one heart, both stay |
| A12 | Tied pair, both clear | Both leave 60 ms apart, count goes down by 2 |
| A13 | Frozen noodle | "Frozen. n more noodles to go", no heart. After n slurps it thaws and can be tapped at once |
| A14 | Let a pepper noodle burn | One heart, one mistake, it becomes a normal noodle |
| A15 | Take the pepper noodle out on the last possible move | No burn |
| A16 | Tap a noodle under a lid | "Clear around the lid first", lid shakes, no heart |
| A17 | Clear around the lid | It lifts, hidden noodles appear and can be tapped |
| A18 | Win with 0, 1 and 2 mistakes | 3, 2 and 1 stars. A worse replay does not lower the stars |

### B. Touch and feel
| # | Do | Expect |
|---|---|---|
| B1 | Hold a finger on a noodle | 113% thick, white outline, dotted line to the edge. The line does not tell whether it is blocked |
| B2 | Slide off and lift | Nothing happens |
| B3 | Level 300 on the small phone: tap 50 noodles by eye | At most 2 wrong picks |
| B4 | Pinch to 2.4x, pan, tap | Right noodle, zoom stays |
| B5 | Tap as fast as possible with two fingers | No crash, no double count |
| B6 | Tap during the start animation, later than 300 ms | Animation ends, tap counts |
| B7 | Wait 22 seconds | Udo sleeps. A touch wakes him and also counts as a tap |
| B8 | Hint | A free noodle glows, pepper first. The number goes down by 1 only when something is shown |
| B9 | Chopsticks on a frozen, a tied and a blocked noodle | It leaves. A tied partner stays and is free of the tie. Under a lid: refused, not used up |
| B10 | Peek | 6 seconds, arrow for free, cross at the blocker |
| B11 | Double tap Next, Try again, Got it and the ad's Close | No noodle moves, no heart lost |

### C. Screens and progress
| # | Do | Expect |
|---|---|---|
| C1 | Fresh install | Splash, tutorial 1 to 3, map. Skip works in each step |
| C2 | Kill the app in the middle of level 40 | Same board, same hearts after the start |
| C3 | Phone call or Control Center in play | Game pauses |
| C4 | Win level 10 | Painting "found", appears in Bowls |
| C5 | Win level 50 | New place, map scrolls over the edge, new rim |
| C6 | Win level 300 | Friendly end, big button leads to the Midnight Menu |
| C7 | Each rule card at 12, 23, 52, 102, 152, 202, 252 | Shown once, before the level |
| C8 | Midnight Menu before level 10 | "Opens after level 10" |
| C9 | Daily Bowl on two phones on the same date | Same board |
| C10 | Win the Daily Bowl on seven days in a row | Streak 7, 200 coins and one Chopsticks |
| C11 | Miss a day | Streak starts at 1, best streak stays |
| C12 | Daily gift on eight days | 40, Hint, 80, Peek, 120, Chopsticks, 250, 40 |
| C13 | Set the clock back a day | No second gift, no broken streak, no crash |
| C14 | Buy a rim for 400 with exactly 400 coins, then with 399 | Works. With 399: offer to wear it for one level for an ad |
| C15 | Kitchen: put up a thing | Stars counted right, 40 + 10 x number coins |
| C16 | Delete and reinstall | Purchases come back with Restore. Coins and levels start new unless iCloud saves are on, and the text does not promise more |

### D. Ads (P1). Use test ads. Note the time of every ad
| # | Do | Expect |
|---|---|---|
| D1 | Play levels 1 to 3 | No forced ad, no banner |
| D2 | Win level 4 | Interstitial after the painting and before the win panel. Next can only be tapped after it |
| D3 | Win level 5 within 60 s after that | No ad |
| D4 | Levels 6 and up | Banner on the play screen only. Board does not move when it loads |
| D5 | Levels 15 and up, each over 40 s long | An ad after every level. Under 40 s: none |
| D6 | Fail and tap Try again | Interstitial if the time allows |
| D7 | Fail, revive with an ad, win within 60 s | No interstitial |
| D8 | Fail and leave twice quickly without playing | Never two ads in a row |
| D9 | Midnight Menu, five bowls | No ad between bowls, one after the end |
| D10 | Midnight Menu, continue once | Offer does not come a second time in the run |
| D11 | Start the app cold ten times | Never an ad |
| D12 | Day 2, app in the background for 4 h 5 min | App-open ad at most once. On day 1: none |
| D13 | Back after 10 minutes | None |
| D14 | Close a rewarded ad early | No reward, a friendly line, nothing lost |
| D15 | Airplane mode | The game plays, no waiting, rewarded buttons say that no ad is ready |
| D16 | During any ad | Music and sounds are off and come back after it |
| D17 | Leave pause, open menus, change tabs | Never an ad |
| D18 | Close button of the ad on all phone sizes | Can be reached |
| D19 | EEA test region | Google's consent form after level 3, then Apple's question. A row "Ad choices" in Settings opens the form again (the kit calls it "Privacy choices", rename it). Refusing everything: game works |
| D20 | Play 30 minutes from level 15 on | Count: about one full-screen ad per 60 to 90 seconds. Write the number down |

### E. Purchases (P1). Use the StoreKit file, then a sandbox account
| # | Do | Expect |
|---|---|---|
| E1 | Open the pass | Close works at once. Price, period, trial, renewal, Terms, Privacy, Restore visible |
| E2 | Start the yearly trial | No interstitial, banner, app-open at once. 3 free hints, 50 coins, Crown and Midnight Gold |
| E3 | Account that already had a trial | No trial offered in text or button |
| E4 | Let the subscription end | Ads come back, pass skins are taken off, coins stay |
| E5 | Buy Remove Ads | No forced ads. Rewarded stays. No free hints |
| E6 | Cancel the payment window | No message of failure, no coins |
| E7 | Ask to Buy | "Waiting for approval", coins come later without the shop open |
| E8 | Kill the app right after paying for coins | Coins arrive once after the restart |
| E9 | Restore with and without earlier purchases | Clear text in both cases |
| E10 | Phone set to the US, Switzerland, Japan | Prices in local currency everywhere, nothing typed in, nothing cut off |
| E11 | Pass active, then buy Remove Ads | Not offered |
| E12 | No internet in the shop | A line of text and Try again, no empty tiles |

### F. Quality
| # | Do | Expect |
|---|---|---|
| F1 | Level 300, three noodles in the air | 60 fps on the small phone |
| F2 | 30 minutes of play | Memory under 250 MB, phone warm but not hot, battery use noted |
| F3 | Reduce Motion | No shake, no confetti, fades |
| F4 | VoiceOver: win level 6 with eyes closed | Possible |
| F5 | Largest text size | Panels scroll, no button lost |
| F6 | Silent switch, own music | Game is silent, own music goes on |
| F7 | 60 slurps in a row | Sounds vary, nothing clicks or gets louder |
| F8 | Greyscale filter | Levels can still be played |
| F9 | Search the build for "TODO", "test", "lorem", "REPLACE" | Nothing a player can see |
| F10 | Compare each screen with `06_SCREENS` | List every difference |

## Balance check
Play levels 1 to 40 as a new player without helpers and write a table: level, seconds, bumps, result. Then answer: Where did it get boring? Where was a bump unfair? How many coins at level 40 (a player with mostly three stars should have about 1000 to 1200 from the start gift and the levels, up to 390 more from the kitchen, and the daily gifts on top)? Was there a reason to use each helper once? Would you have come back tomorrow, and for what?

## What you send back
`Slurp_R{round}_10-qa.zip`: `TEST-REPORT.md` (build, devices, table of all cases, counts of pass, fail, not tested), `ISSUES.md` in the format of `00-START-HERE.md` with a picture or video for each P1 and P2, `BALANCE.md`, `ad-log.csv` (time, level, kind, trigger). The first line of the report is your verdict: "Ready", "Ready after these P1 issues", or "Not ready".

## Common mistakes
- Testing only the happy path. Most bugs live in: background, no internet, second tap, last heart, date change.
- Mixing taste with bugs. Taste goes into BALANCE.md.
- Tapping real ads. Never do it.
