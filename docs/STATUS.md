# Slurp! build status (saved 2026-12-22 for a restart)

Goal: build the designer package (handoff/) into a native iOS app and send it to TestFlight.
Spec: handoff/01_PROMPTS/01-DEVELOPER-AGENT.md. Team rules + UI contract: docs/AGENTS.md.

## Accounts / ids (all done)
- GitHub mortukans/slurp (public, default branch main). Secrets set (ASC key, dist cert).
- App Store Connect app 6850788950 "Slurp! Noodle Escape", bundle lv.slurp.app, SKU slurp-ios.
  Internal TestFlight group created, owner added (tools/asc/testers.mjs).
- Products READY_TO_SUBMIT, prefix lv.slurp: pass.yearly (19.99, 1 wk trial) / pass.monthly (3.99) in group 22741555,
  removeads.forever (7.99), coins.small/medium/large (1.99/4.99/9.99). Scripts tools/asc/{subscriptions,iaps,appinfo,status-iap}.mjs.
  Age rating done (advertising=true), category Games/Puzzle+Casual. Listing text set (tools/asc/listing.mjs on agent/site).
- AdMob: docs/ADMOB.md. EU consent message published (31 languages, Do not consent on).

## Branches (all pushed)
| Branch | What | State |
|---|---|---|
| main | foundation: compile fixes, -screen arg, Config.plist real ids | first CI run 51152097942 started; compile not yet green |
| agent/bowl | BowlPainter (app/Game/Board/Bowl/) | CI 51152282774 dispatched |
| agent/ui | UI kit app/Game/UI/Kit + core screens (splash, map, play chrome, win, fail, pause, rule card, ad) | written, never compiled |
| agent/screens | shop, pass, settings, kitchen, paintings, rims, hats, daily, midnight, gift, refill, howto | CI on check/screens-ui (= screens+ui) run 51152361976 |
| agent/site | docs/site (index/privacy/terms) + tools/asc/listing.mjs | done; needs GitHub Pages workflow serving docs/site |

## Next steps
1. Get main green (M0 build, M1 tests: 43 moves, 20 solutions, 300 levels, board vectors).
2. Rebase + merge agent/bowl, agent/ui, agent/screens, agent/site into main; fix compile errors.
3. Wave 2 (agents, separate files): integrate screens into AppShell + board; board feel M2 (slurp/bump/touch);
   economy/progress M4; ads + purchases M5; sound/haptics/accessibility M6; QA.
4. TestFlight: `gh workflow run testflight.yml -R mortukans/slurp` (build number = run number).
5. Pages: add a Pages Actions workflow that publishes docs/site.
Owner to confirm before release: EU trader address, 12-month email retention, Latvian law in terms; Paid Apps Agreement.
