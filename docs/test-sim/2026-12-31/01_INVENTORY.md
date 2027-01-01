# Test and sim mode re-look, 2026-12-31: inventory

`/dev-copilot:wow-test-sim-mode-data release orchestrated` (dev-copilot 3.1.1) on `feat/2026-12-30-pre-release` at
`940e27c5`. Part of the pre-release run. Files 01 to 03 and 05 freeze with this commit; only `04_PLAN.md`'s ledger moves later.

**Why now.** `prerelease.py holds --step sim` answered "changed since docs/test-sim/2026-12-26": addon code moved after
that bundle's commit (`86a2554a`; 86 files, +7551 / -1378).

## What changed since the last re-look

| Change | What a player sees | Sample or scenario it arrived with |
|---|---|---|
| Gold tab (Summary, Income & Expenses, Gold History) and Insights: Gold (#60) | three pages, cards, charts | `NS.State.testGold`, the session, `vendor`'s flight (LH-17; TM-7, SIM-22) |
| The gold broker and its hover window (`modules/GoldBroker.lua`, `modules/GoldTip.lua`) | launcher text, a window | none by design: both read the saved record only |
| One Insights tab, last; the "When you loot" heatmap | tab order, a map | the History sample's rows |
| Automatic farm sessions (#61): start, notice, chat, end, a split in a new zone | sessions that start alone | two marked samples, a sample notice, the `farm` scenario's start and idle end (LH-27; FARM-86). **Not the split** |
| 90-day retention; old farm sessions keep totals and lose the log and kills | *Cleared with old history* in Details | **none** |
| Exports without color or icon markers | the CSV | the samples' exports |
| Save boxes on the Layout tab | settings panel only | n/a |
| Farm tables reach the window's right edge | layout | the farm sample's Details |

## 1.1 What the addon draws

Surfaces S1 to S12 of `docs/test-sim/2026-12-09/01_INVENTORY.md`, with the later bundles' focus rows and the table above.

## 1.2 What feeds them

- **Test mode:** `modules/BrowserTableTestData.lua` (History), `TestData.lua` (Holdings, Timeline, Gold), `FarmTestData.lua` (eight
  sessions and the running one), `ToastSample.lua`, the tooltip placeholder.
- **Simulator:** `loot`, `key` (Retail), `vendor`, `ah`, `bank`, `social`, `craft`, `farm`, over `SimWorld.lua` and `SimDrivers.lua`.
- **Sample people:** the library's, through `NS.SampleCharacters` and `SampleCrowd`.

## 1.3 Inputs

- **Standard** v2.153.1 (2026-12-30), the clean sibling checkout at `2a41941`, equal to `git ls-remote origin master`.
  `preview-mode` changed since v2.142.0 only in when the re-look runs and who answers it, and that an open P1 blocks a release.
- **Sim document:** `docs/api/Sim/version-9.3.14.9-docs.md`, matching the vendored minors (Sim 9, SimTimeline 3, SimPanel 14,
  SimPanelRender 9; LibKa0s v1.151.1). Against 9.3.13.8 only the panel's renderer moved to its own file. No host duty changed.
- **Clients:** `retail+forever`; TOC `120107, 16001`.
- **Last release answer:** `docs/automated-tests/20261226-122922/ANALYSIS.md`, **Refreshed**, with two items named as Deferred:
  the `key` scenario's dungeon and Retail's sample item levels.

## 1.4 Currency

| Content | Holds | Current? |
|---|---|---|
| Retail currencies, renown faction, dust, potion, expansion word | Midnight's | yes |
| `key` scenario's dungeon | Priory of the Sacred Flame, The War Within | **no** |
| Retail sample item levels | 561 to 660 | **no**: from before the item level squish; Midnight Season 2 rewards 279 to 318 |
| `loot` scenario's kill | *Rookery Bat* 219000 | **no**: an id of The War Within's range, in a step played in Silvermoon City |
| WoW Forever's content | 1.x | yes |

## 1.5 Baseline

Before any edit: `luacheck .` 0 / 0 in 315 files. Retail suite 4048 passed, 0 failed, 4 skipped. WoW Forever suite 4020 passed,
0 failed, 32 skipped. `python3 -m pytest -q tools/seeds` 19 passed.
