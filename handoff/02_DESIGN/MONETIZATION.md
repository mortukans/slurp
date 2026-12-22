# Money plan

How Slurp! earns, exactly when an ad may show, what things cost, and what to expect. The rules are the same in the prototype (`src/ads.js`), in the Swift code (`AdPacer`) and here.

**Read this first.** Installs do not come by themselves. A new game without marketing usually gets a handful of installs a day. The plan below makes money per player. Whether there are players is a separate job, see `07_APP_STORE/launch-plan.md`.

## Where the ads sit

```
 App start ........... never an ad
     |
   MAP  <--------------------------------------------------------------+
     |  Gift: "Take it twice" [R]                                      |
     |  Shop: "+50 coins" [R]       Skins: "Wear it for one level" [R]  |
     v                                                                  |
   PLAY  (banner [B] from level 6, its space is there from level 1)     |
     |  Helper empty: "Get 1 free" [R]                                  |
     |                                                                  |
     +-- bowl empty > painting shows > [I] > win panel: Next -----------+
     |                                       "Double coins" [R]         |
     |                                                                  |
     +-- last heart lost > "Soup spilled": "Get 2 hearts" [R] > play on |
                                 or Try again / Map > [I] --------------+

 MIDNIGHT MENU   bowl > bowl > bowl (no ads) > last heart > one continue [R] > end > [I]
 BACK AFTER 4 HOURS, from day 2 > [O] > where you were

 [I] interstitial   [R] rewarded, only when the player taps it   [B] banner   [O] app-open
```

## Every rule in one table

| Rule | Value | Name in remote config |
|---|---|---|
| No forced ads before level | 4 | `firstAdLevel` |
| Time between full-screen ads, levels 4 to 14 | 60 s | `minGapSeconds` |
| From this level an ad can come after every level | 15 | `denseFromLevel` |
| Time between full-screen ads from level 15 | 40 s | `denseMinGapSeconds` |
| No interstitial after a rewarded ad for | 60 s | `afterRewardedGapSeconds` |
| Interstitial after a fail without revive | same rules | |
| Banner on the play screen from level | 6 | `bannerFromLevel` |
| App-open ad after being away for | 4 hours | `appOpenAwaySeconds` = 14400 |
| App-open ad from day | 2 | `appOpenFromDay` |
| Midnight Menu | only at the end of the run | |
| Rewarded continue per Midnight Menu run | 1 | `endlessContinuesPerRun` |
| Never | in a level, on app start, between Midnight Menu bowls, when leaving pause, two in a row | fixed in code |
| Pass owners | no banner, interstitial or app-open ad | |
| Remove Ads owners | the same | |
| Rewarded ads | stay for everybody, always by choice, always say what you get | `rewardedEnabled` |

The interstitial shows before the result buttons appear, never on the tap of Next. That is what AdMob asks for. After a fail it shows on Try again or Map, because the player must first get the chance to revive.

## Remote config

This file ships as `08_IOS_STARTER/Game/Resources/remote_config.json`. Put a copy on any https address and enter that address in Config.plist. Then you can change ads without an app update. The hosted file may hold only the lines you change.

```json
{
  "configVersion": 1,
  "ads": {
    "interstitialsEnabled": true,
    "bannersEnabled": true,
    "appOpenEnabled": true,
    "rewardedEnabled": true,
    "firstAdLevel": 4,
    "minGapSeconds": 60,
    "denseFromLevel": 15,
    "denseMinGapSeconds": 40,
    "afterRewardedGapSeconds": 60,
    "bannerFromLevel": 6,
    "appOpenAwaySeconds": 14400,
    "appOpenFromDay": 2,
    "endlessContinuesPerRun": 1,
    "endlessRunsCountAsLevels": true
  },
  "economy": {
    "startCoins": 150,
    "winCoins": 10,
    "coinsPerStar": 5,
    "hintCost": 60,
    "boosterCost": 120,
    "dailyGiftCoins": [40, 0, 80, 0, 120, 0, 250],
    "passDailyCoins": 50,
    "passFreeHintsPerDay": 3,
    "coinPackSmall": 500,
    "coinPackMedium": 1500,
    "coinPackLarge": 4000
  },
  "reminders": { "askFromDay": 3, "hour": 18, "minute": 30, "daysAhead": 5 },
  "review": { "minLevel": 8, "minStars": 3, "minDay": 2, "minDaysBetweenAsks": 120 },
  "consentAfterLevel": 3
}
```

If reviews complain about ads, the first step is `{"ads": {"denseMinGapSeconds": 75}}`.

## Prices

| Product | Price | What the player gets |
|---|---|---|
| No-Ads Pass, yearly | EUR 19.99 a year, first 7 days free | No banners, interstitials or app-open ads. 3 free hints a day, 50 coins a day, Crown and Midnight Gold rim |
| No-Ads Pass, monthly | EUR 3.99 a month | The same, no trial |
| Remove Ads forever | EUR 7.99 once | No banners, interstitials or app-open ads |
| 500 coins | EUR 1.99 | |
| 1500 coins | EUR 4.99 | |
| 4000 coins | EUR 9.99 | |

The hints and coins come every day. That is the lasting value Apple asks for in a subscription. Never promise new content every month. Apple keeps 15% (Small Business Program, you must apply) or 30%.

**What coins are for.** Hint 60, Peek 90, Revive 90, Chopsticks 120, rims 400 to 1600, hats 300 to 1200. A good player earns about 25 per level. So coins feel useful, and nobody has to buy them.

## What it could bring: an illustration, not a forecast

Ad income per day = daily players x income per player. The three columns are assumptions. 0.07 and 0.16 dollars are the ends of the range reported for puzzle games **in the US** (revenuelab.fyi, clearhop.io, nextappinc.com, read 22 December 2026). Players in most other countries bring much less; in low-income markets about one eighth. 0.03 is a careful mix of countries.

| Daily players | $0.03 each | $0.07 each | $0.16 each |
|---|---|---|---|
| 100 | $3 a day, about $90 a month | $7, about $210 | $16, about $480 |
| 1,000 | $30, about $900 | $70, about $2,100 | $160, about $4,800 |
| 10,000 | $300, about $9,000 | $700, about $21,000 | $1,600, about $48,000 |
| 50,000 | $1,500, about $45,000 | $3,500, about $105,000 | $8,000, about $240,000 |

A month is 30 days. Costs for advertising, tax and tools are not taken off. Most new games never reach 1,000 daily players. The big numbers in the news (Arrows - Puzzle Escape was reported at about $250,000 a day with more than 4 million daily players) belong to games with very large advertising budgets.

**What decides it:** how many people come back the next day, and what one install costs. If an install costs $1.00 and a player brings $0.40 in 30 days, more advertising means more loss.

## Week 1: what to measure

| Number | How | Rule of thumb |
|---|---|---|
| Back on day 1 | App Store Connect, or your analytics | 35 to 42% |
| Back on day 7 | the same | 10 to 15% |
| Session length | analytics | 7 to 12 minutes |
| Full-screen ads per daily player | AdMob impressions divided by daily players | 5 to 9 |
| Rewarded ads per daily player | AdMob | 0.8 to 2 |
| Ad fill (asked and got one) | AdMob | over 90% |
| Tutorial finished | `tutorial_done` / `tutorial_step 1` | over 85% |
| Fail rate per level | `level_fail` / `level_start` | 5 to 10%, Hard 25 to 35% |
| Players who start the trial | App Store Connect | 0.5 to 2% of installs |

These targets are rules of thumb from general experience, not from the research above. With fewer than 300 installs the numbers jump around; do not decide on them.

## What to test, one thing at a time, at least 14 days each

| # | Test | A | B | Look at |
|---|---|---|---|---|
| 1 | First forced ad | level 4 | level 7 | day-1 return and ad income per install |
| 2 | Gap from level 15 | 40 s | 60 s | day-7 return, ads per player, reviews |
| 3 | Banner | from level 6 | off | income per player, wrong taps on banners |
| 4 | Revive | 2 hearts | 1 heart | taps on revive, next level started |
| 5 | Paywall moment | only in the shop and on the map | also once after the 10th interstitial | trials, day-7 return |
| 6 | Yearly price | 19.99 with trial | 14.99 with trial | income per install after 60 days |
| 7 | Start gift | 150 coins | 400 coins | helper use, day-1 return |

Tests 1 to 4 need only remote config, given to half the players. Test 5 needs code. Test 6 runs in App Store Connect.

## A small, honest test budget
About EUR 300 to 700: 20 to 50 euros a day for 7 days on each of two sources, three videos. It shows which video people tap, what an install costs, and whether they come back. It does not make money. It tells you if the next 1,000 euros make sense. Details in `07_APP_STORE/launch-plan.md`.
