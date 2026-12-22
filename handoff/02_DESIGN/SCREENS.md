# Screens

Every screen of the game, in the order a player meets them. Pictures at 1170 x 2532 are in `06_SCREENS/` with the same names. `06_SCREENS/00_overview.png` shows all at once. The prototype is the reference; open any screen with the calls at the end.

| Picture | Screen | When | What is on it | Leads to | Notes |
|---|---|---|---|---|---|
| 01_splash | Splash | First start and every cold start | Logo, Udo laughing behind the big ramen bowl, "Tap to start" over the whole screen | Tutorial on the first run, map later | Never an ad here. At most 1.5 s of loading |
| 02_tutorial | Tutorial, levels 1 to 3 | After the first splash | Real small bowl, coach card with title, one sentence and three dots, Udo's hand on the noodle to tap, Skip | Next step, then map | 1 Tap a noodle, 2 Clear the way first, 3 Empty the bowl. Cannot be lost |
| 03_map | Journey map | Home of the game | Coins, stars, Daily Bowl, Midnight Menu, Gift, No ads, path of 300 bowls, Udo beside the current one, big Play button, tab bar | Everything | Opens at the current level. A noodle grows along the finished path. Red dot when a gift or daily board waits |
| 04_play_ramen | Play, Lantern Ramen | Level 1 to 50 | Pause, level, hearts, noodles left, Udo, bowl, Hint, Chopsticks, Peek, banner | Win, fail, pause | Banner from level 6, its space from level 1 |
| 05_play_trattoria | Play, Trattoria Nonna Lu | 51 to 100 | The same with tomato broth, two-headed noodles | - | - |
| 06_play_garden | Play, Pho Garden | 101 to 150 | The same, tied pairs with a chive knot | - | - |
| 07_play_beach | Play, Beach Udon Bar | 151 to 200 | The same, frozen noodles with a number | - | - |
| 08_play_space | Play, Zero-G Noodles | 201 to 250 | The same, pepper noodle with a number | - | - |
| 09_play_royal | Play, Royal Banquet | 251 to 300 | The same, silver lid | - | - |
| 10_win | Win | Bowl empty, after the painting and a possible ad | Stars, title by stars (Licked clean!, So good!, Bowl empty!), painting on rays, progress of ten, coins, Double coins, Next | Next level, map after a new place | Next is green and larger than the teal ad button |
| 11_fail | Fail | Last heart lost, 620 ms later | "Soup spilled", Udo worried, noodles left, Get 2 hearts (ad), Use 90 coins, Map, Try again | Play on, retry, map | Revive once per level. No countdown |
| 12_daily | Daily Bowl | Map, left button | Small bowl, week row with today marked, day streak, best, reward line, Play today | Daily board | After playing: "Done for today" and the time to the next bowl |
| 13_midnight | Midnight Menu | Map, left button, after level 10 | Moon, rule in one sentence, best run, Start | Endless run | No ads between bowls |
| 14_paintings | Bowls: Paintings | Tab Bowls | "8 of 30 found", grid of plates, locked ones dark with their level | - | One every ten levels |
| 15_rims | Bowls: Rims | Second tab | "Match the place" and 12 rims: Use, In use, price, or level | Try for one level by ad | Six come with the places |
| 16_hats | Bowls: Udo | Third tab | Udo with each hat: Use, price or Pass | Try for one level by ad | - |
| 17_kitchen | Udo's kitchen | Tab Kitchen | Room with 12 places, dashed outlines for missing things, card with the next thing, stars and price | - | The window shows the current place |
| 18_shop | Shop | Tab Shop, coin pill | No-Ads Pass, Remove Ads, three coin packs, free coins by ad, helpers, Restore | Purchase, pass | Prices from the App Store in the real app |
| 19_pass | No-Ads Pass | Shop, map button, locked skins | Close from the first frame, five benefits, Yearly and Monthly, button, renewal text, Remove Ads as the other choice, Restore, Terms, Privacy | Purchase | "Try 7 days free" only for people who may have the trial |
| 20_settings | Settings | Tab Settings | Sound, Music, Vibration, Guide line, Screen shake, Daily Bowl reminder, How to play, Restore, Ad choices, Privacy, Terms, Contact, version | - | Switches also say On and Off |
| 21_ad | Ad placeholder | Wherever an ad comes | Grey panel "Ad plays here" with Close | Back to where you were | Prototype only. The real ad comes from AdMob |
| 22_rule_card | Rule card | Before levels 12, 23, 52, 102, 152, 202, 252 | Title, a tiny real bowl, one or two sentences, Got it | Play | Shown once |
| 23_pause | Pause | Pause button in play | Sound, Music, Vibration, Resume, Start again, Go to map | Play, map | Leaving pause never shows an ad |
| 24_gift | Daily gift | Map, right button | Seven days, today marked, Take it twice (ad), Take it | Map | 40, Hint, 80, Peek, 120, Chopsticks, 250 |
| 25_midnight_over | Midnight Menu: end | Run lost | "Kitchen closed", noodles slurped, bowls emptied, best, coins, Play again, Map | New run, map | One interstitial before this panel |
| 26_refill | Helper refill | Tap on a helper with 0 left | What it does, one for an ad, or for coins | Play | 60, 120 or 90 coins |
| 27_howto | How to play | Settings | Four sentences | Settings | - |
| 28_hard_level | Play, Hard level | Every tenth level | "Hard bowl" under the level number, more noodles | - | Here level 140 |

## Layout of the play screen, from the top (points)

| Part | 390 x 844 | 375 x 667 | 440 x 956 |
|---|---|---|---|
| Safe area | 47 | 20 | 59 |
| Udo and HUD | 138 | 92 | 158 |
| Bowl | the rest | the rest | the rest |
| Helpers | 76 | 66 | 76 |
| Banner | 50 | 50 | 50 |
| Home bar | 34 | 0 | 34 |

Never less than 44 points for a tap target, except noodles on dense boards.

## Open a screen in the prototype
In the browser console. Set progress first: `__game.setSave({onb:true,level:87,coins:1240,decor:7})`

| Screen | Call |
|---|---|
| Splash, tutorial, map | `__game.goto('splash')`, `__game.goto('onboarding',{step:2})`, `__game.goto('home')` |
| Play | `__game.goto('play',{level:158})`, add `moves:10` to start later in the level |
| Win, fail | `__game.goto('win',{level:36,stars:3})`, `__game.goto('fail',{level:36})` |
| Rule cards | `__game.goto('twist',{id:'topping'})`, also egg, two, tie, ice, hot, cloche |
| Daily, gift, endless | `__game.goto('daily')`, `'gift'`, `'endless'`, `'endless-over'` |
| Collection | `__game.goto('album')`, `'rims'`, `'hats'`, `'kitchen'` |
| Money | `__game.goto('shop')`, `'pass'`, `'ad'`, `'refill'` with `{id:'peek'}` |
| Other | `__game.goto('pause')`, `'settings'`, `'howto'` |
