# Level report

Made by `node 04_LEVELS/build-levels.js` and `node 04_LEVELS/make-reports.js`.

- Levels: 300. Solvable with no mistakes: 300. Duplicates: 0. Structure errors: 0.
- Every level was solved again from the file by the same rules engine the game uses.
- A noodle that leaves never blocks anything, so a free noodle stays free. That means a player can never get into a dead end. The only ways to lose are bumps and burned pepper noodles.
- Test vectors: 43 single moves covering 18 rules, and 20 full solutions.

**effort** is the difficulty number: over a whole solve, add up (noodles left / noodles that can leave now). It is about how many noodles a player has to look at before finding a free one. It is averaged over 3 random orders. It is a model, not player data, so tune it with real fail rates after launch.

| Levels | Board | Noodles | Effort, normal | Effort, hard | Free noodles on average |
|---|---|---|---|---|---|
| 1-25 | 7x7 | 12 | 19 | 38 | 3.5 |
| 26-50 | 9x11 | 20 | 40 | 61 | 5.1 |
| 51-75 | 10x12 | 23 | 48 | 80 | 5.6 |
| 76-100 | 11x13 | 27 | 63 | 91 | 5.9 |
| 101-125 | 11x13 | 28 | 67 | 113 | 5.7 |
| 126-150 | 12x15 | 32 | 82 | 123 | 5.9 |
| 151-175 | 12x15 | 32 | 82 | 136 | 6.2 |
| 176-200 | 12x15 | 33 | 97 | 150 | 5.7 |
| 201-225 | 12x15 | 33 | 92 | 154 | 6.0 |
| 226-250 | 12x15 | 33 | 105 | 150 | 5.3 |
| 251-275 | 12x16 | 34 | 108 | 176 | 5.9 |
| 276-300 | 12x16 | 34 | 121 | 156 | 5.1 |

## One round of the saw-tooth, levels 131 to 141

| Level | Effort | Shape | Rules |
|---|---|---|---|
| 131 | 52.5 | soft | two+tie |
| 132 | 61.9 | flower | tie |
| 133 | 68.8 | bento | tie |
| 134 | 74.3 | bento | topping+tie |
| 135 | 80.6 | leaf | two+tie |
| 136 | 85.1 | soft | tie |
| 137 | 89.7 | round | tie |
| 138 | 92.2 | flower | two |
| 139 | 100.3 | soft | topping+two+tie |
| 140 (Hard) | 122.9 | soft | - |
| 141 | 54.9 | flower | tie |

## How often each rule appears

- topping: 111 levels, first in level 12
- two: 103 levels, first in level 52
- tie: 77 levels, first in level 102
- ice: 71 levels, first in level 152
- hot: 49 levels, first in level 202
- cloche: 36 levels, first in level 252

Full list per level: report.csv.
