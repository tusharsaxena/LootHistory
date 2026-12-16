# Test and sim mode re-look, 2026-12-16: inventory

`/dev-copilot:wow-test-sim-mode-data` (dev-copilot 2.31.2), Phase 1 (research), on branch
`feat/2026-12-16-pre-release` at `badba3c8` (LH-JOBS, after the round 9 merge). Read-only on addon code.
Frozen from the owner's approval on; only a later `04_PLAN.md` ledger moves after that.

**Focus.** What the coming release carries that the previous deep re-look (`docs/test-sim/2026-12-14/`)
did not see. The release is everything on `master` since the tag `2.0.0-release`
(`git log 2.0.0-release..HEAD`). The first part of that span, the 2026-12-13 issue batch (LH-53 to
LH-58, LH-FK, MIN-LH, the v1.132.0 and v1.133.0 re-vendors), was the 2026-12-14 bundle's focus, and
its eleven approved rows all landed (`docs/test-sim/2026-12-14/04_PLAN.md` ledger, TS-1 to TS-11, merged
in `b6984364`). This bundle looks at what landed after it:

| Change | Commits | Player-visible |
|---|---|---|
| The fade (LibKa0s#98): a Window tab, every window shows and hides through the fader | FF-1 `769d635d`, FF-2 `684847d5` | yes (motion only) |
| The folded mode word is the fold's own marker (WidgetsHeader 6) | FF-3 `748d4cf6`, `63ae41e7` | yes (marker) |
| Gross / Net paints at once; a farm settings write skips the History filter | R8-LH1 `09887bc9` | yes (timing) |
| A flat button's mark and label center as one group | R8-LH2 `6f7cc5e7` | yes (chrome) |
| The farm tabs' two-row bar: Date, Min. time, Group (Farm), Measure and Basis on the bar, no band; the farm sample gains a 0:00 stub yesterday | R8-LH3 `c05e753f` | yes (data and layout) |
| The farm tabs' Save / Reset / Clear over Export; row 1's Search takes the spare width | R8B-LH1 `c3d4acff`, R8B-LH2 `f542069e` | yes (chrome) |
| **Ignore ammunition skips only ammunition used up; buying, mailing, selling and banking it are recorded** | R8B-LH3 `f4cb5622` | **yes (what is recorded)** |
| A locked History or Session details window hides its resize grip (Core 22) | R8B-RV1 `d030a826`, R8B-GRIP `5a623ad2` | yes (chrome) |
| Holdings opens on Character: All; Clear and Reset return it there | R9-LH1 `c43542e5` | yes (filter) |
| A locked History window's footer closes the hidden grip's gap | R9-LH2 `7d9d646c` | yes (chrome) |
| Every suite stands alone under `--jobs N` | LH-JOBS `badba3c8` | no (suites only) |

The inventory below still covers the whole addon (the 2026-12-14 bundle's groups A to H, re-read at
this HEAD), because a gap's fix usually lands in shared data; `02_COVERAGE.md` keeps the matrix rows for
the changes above and points at the 2026-12-09 and 2026-12-14 bundles for the rest.

**Inputs.**

- The Ka0s WoW Addon Standard **v2.134.0** (2026-12-16), fetched from raw GitHub into the scratchpad:
  `STANDARDS.md` and, by its Sections list, `preview-mode`, `options-ui`, `launcher`, `slash-commands`,
  `skinning`, `standalone-windows`, `frame-layering`, `compat`, `clients`, `client-quirks`,
  `forever-quirks`, `events-frames-taint`, `localization`, `savedvariables`, `library-stack`, `testing`,
  `automated-tests`, `documentation` and `anti-patterns`. preview-mode has no numbered subsections, so
  it is cited by heading; so are standalone-windows' *Locking* and *Fading in and out*.
- The vendored library is **LibKa0s v1.135.0** (`CLAUDE.md`, the provenance line). Its Sim files are
  `LibKa0s-Sim-1.0` minor 9, timeline minor 3, panel minor 13, render minor 8, so the Sim document read
  is `git -C ../LibKa0s show v1.135.0:docs/api/Sim/version-9.3.13.8-docs.md`: its new section (the step
  panel fades, LK-FADE), *The wrap rule* (a wrapped member with no provider answers its fallback, the
  live member unless guarded), *The host contract (H1-H10)*, *What the library enforces, and what it
  only documents*, and *Sample characters* (the sample "you", minor 9).
- Clients: `roster_clients.py LootHistory` answers **`retail+forever`**. TOC `## Interface: 120107, 16001`,
  unchanged since `2.0.0-release`.
- The last release answer: `docs/automated-tests/20261210-233335/ANALYSIS.md`, `## Preview and
  simulation data`, **Refreshed** (the 2026-12-09 re-look). No release has been recorded since.
- The last deep re-looks: `docs/test-sim/2026-12-09/` and `docs/test-sim/2026-12-14/`. Every approved row
  of both landed. The 2026-12-14 bundle's deferred D-1 (Retail season content ids), D-2 (the farm
  panel's paused state in test mode) and D-3 (no simulated `PlayerInCombat`) are carried forward in
  `03_FIX_LIST.md`, not rediscovered.
- `docs/ARCHITECTURE.md` → `## Documented deviations`: no row on a preview or sim surface; the
  `slash-commands-§8` row (the `test` verb's optional target) is the one touching the test verbs.
  `docs/test-sim/<date>/` is registered in the Documentation map (`docs/ARCHITECTURE.md:308`).

## 1.1 What the addon draws (the changes since 2026-12-14)

The surfaces S1 to S12 of `docs/test-sim/2026-12-09/01_INVENTORY.md`, extended by the 2026-12-14
bundle's focus rows, are unchanged in kind. Per change:

### The farm tabs' bar (S5, the Farm and Farm Insights tabs) — R8-LH3, R8B-LH1, R8B-LH2, R8-LH1

Render: `modules/BrowserFilterBar.lua` (`B.FarmBarRows`, the two rows), `modules/FarmTab.lua`
(`FT.Matches`: Date and Min. time; `FT.Rows` on the basis; `FT:SetGroup`; `FT.RateLabel`),
`modules/FarmInsightsView.lua`, `modules/FarmPanel.lua` (`FP:SetBasis`, `FP:PaintBasis`).

- **Options.** Date (`from`), Min. time (`minActive`), Group (Farm only: none, zone, day, week), Measure
  (Money, Vendor, AH), Basis (Gross, Net; the HUD's `settings.farm.hudBasis`), the tab's saved view.
- **States.** A session hidden by Min. time (a 0:00 run); a Date window that keeps today only; By zone
  with nested subzones, By day with a day of two runs, By week; a header folded; Gross/h against
  Net/h with the totals and stars moving at once; the empty list under filters (`No saved farm
  sessions match the filters.`); the narrow window (the hint cut with an ellipsis); Save / Reset /
  Clear sized over Export.
- **Client.** Both.

### Ignore ammunition (capture; S1 History, S3 Holdings, S7 toasts) — R8B-LH3

Render and capture: `modules/Reconciler.lua:564-576` (`AMMO_SPENT`, `rowAllowed`),
`modules/Collector.lua` (the ammo gate removed), `modules/GainFeed.lua` (`g.recorded` reads
`RowAllowed(kind, id, "IN", reason)`), `core/Compat.lua:607-613` (`Compat.IsAmmo`: Projectile class 6,
or a Thrown weapon), `settings/SchemaGeneral.lua:56` (`settings.excludeAmmo`, on by default on WoW
Forever only, `defaults/Profile.lua:92`).

- **Event-driven.** With the box on: ammunition **bought** from a vendor (the pushed loot line, VENDOR),
  **looted**, **mailed** to an alt (MAIL_SEND / ALT_MAIL), **sold**, **traded** or **banked** is recorded;
  ammunition **used up** (an OUT row under OTHER, CONSUME or UNTRACKED: a shot or a throw, no stamp, no
  scope) is not. With the box off, the used-up rows are recorded too (OTHER). The gain toast's recorded
  mark follows the same rule.
- **Combat.** Shooting is in combat, so the used-up diff is flushed on the regen edge (`R.deferred`).
  `rowAllowed` reads only plain ids, the reason and the direction: no secret value.
- **Client.** WoW Forever. Retail has no ammunition and its default is off; the row exists on both.

### Holdings opens on Character: All (S3) — R9-LH1

Render: `modules/BrowserViews.lua:259-268` (`scopeFor`, `initialFor`), `modules/HoldingsTab.lua` (the
spec's `scope = "all"`).

- **States.** First show, Clear and Reset land on All; a pick is parked across a tab switch; the
  History tab still opens on Current. **In test mode every tab already opens on All** (`previewing(tab)`
  answers `"all"`), so test mode cannot show the difference, and does not need to: its sample has no
  "current" character to tell apart.
- **Client.** Both.

### Window chrome: the fade, the folded marker, the locked grip, the footer, the flat button — FF-2, FF-3, R8B-GRIP, R9-LH2, R8-LH2

Render: `core/WidgetsSetup.lua` (`NS.RegisterFade`, `NS.MakeFold`'s owner), `core/CoreSetup.lua`
(`NS.SyncResizeGrips`), `modules/Browser.lua` (`buildFold`'s marker, the footer's grip),
`modules/FarmDetails.lua` (the fold's marker, `FD.IsLocked`), `modules/BrowserWidgets.lua`
(`B.MakeFlatButton`, `B.LayoutFlatButton`), `settings/SchemaGeneral.lua` (the Window tab).

- **States.** Each window fading in and out (on, off, 0 s); a double toggle reversing a fade-out; the
  History and Details windows **folded in test mode or a simulation, the fold's own marker** (TEST or
  SIM in the strip's color) and expanded, the strip; locked and unlocked (the grip hidden and shown,
  the footer's right edge moving); the farm panel's own small view keeping its own title badge for a
  simulation and its test strip (`modules/FarmPanel.lua:612-624`; `docs/farm.md:637`).
- **Data.** None of these reads a sample: they draw whatever the window holds, test, simulated or live.
- **Client.** Both.

## 1.2 The inventory of test and sim data

Discovery by name (`git ls-files` outside `libs/`, `tests/_kit/`, `docs/`) and by switch and builder grep
finds the same files as on 2026-12-14: `modules/TestData.lua`, `modules/BrowserTableTestData.lua`,
`modules/FarmTestData.lua`, `modules/ToastSample.lua`, `modules/Sim.lua`, `modules/SimDrivers.lua`,
`modules/SimPanel.lua`, `modules/SimScenario.lua`, `modules/SimWorld.lua`, `core/SimSeam.lua`; by code
only, the tooltip placeholder (`modules/HoldingsTip.lua`) and the farm panel's running sample
(`FTD.Running`). Since 2026-12-14 only `modules/FarmTestData.lua` changed among them (R8-LH3's stub).

### A. Test mode

- **Switch and one handler.** Unchanged: four parts, `BrowserTable.TEST_PARTS`, the master act and
  toggle behind the bare `/lh test`, the launcher entry, the Master controls *Test mode* row, the skin
  picker's eye; per part `/lh test history|toast|farm|tooltip`. Ended by combat, its own switch, *Reset
  all settings*, and a strip's end mark for its part; refused in combat, while a simulation runs and
  while General visibility hides the window. The lock does not touch it (R8B-GRIP changes the grip
  only).
- **Held state words.** One: `/lh toast test edge` (and `/lh test toast edge`), the toast edge state,
  which since 2026-12-14 TS-8 also draws the no-icon look.
- **Data sets.**

| Set | Builder | What the release's changes read from it | Deterministic | Store |
|---|---|---|---|---|
| Farm sample | `FTD.Build` (`modules/FarmTestData.lua`), `FTD.Running` | **Eight** finished sessions (`FTD.COUNT = #FTD.SESSIONS + 2`): the six of `FTD.SESSIONS`, the seventh (`FTD.EXTRA`, today, no subzone, 2026-12-14 TS-5) and **the stub** (`FTD.STUB`, R8-LH3: yesterday, 45 s active, under the rate's minimum, so no rate and no star). Every session carries `costs` (`REPAIR`, `BUY`), so Net differs from Gross; items carry `vu` and `au`, so Vendor and AH differ. Days 0 to 8, so By day and By week each draw several groups. | yes: `SEED = 0x0FA4E5ED`, the seventh `0x0FA4E5EE`, the stub `0x0FA4E5EF` | `NS.State.testFarm` (session) |
| Holdings and daily sample | `TD.Build` (`modules/TestData.lua`) | Four characters and the Warband (Retail) or the account holder; every location column (2026-12-14 TS-7); iLvl, Value and AH price from the sample (TS-1). Read on Holdings under All, as before R9-LH1. **No ammunition** among the sample's things. | yes: `rng(0x7E57DA7A)` | `NS.State.testHoldings`, `NS.State.testDaily` |
| History sample | `BrowserTableTestData` | Rows over every source and reason. **No ammunition row** on either client (the setting changes what is recorded, not what a row draws). | yes | `NS.State.testRecords` |
| Toast samples | `ToastSample.SAMPLES`, `EDGE` | unchanged since 2026-12-14 TS-8 | fixed literals | none |
| Tooltip placeholder | `modules/HoldingsTip.lua` | unchanged | yes | none |

### B. The unlock preview

Unchanged: each toast feed previews its samples while unlocked and empty. The windows' lock now hides
their grips; it was never a preview here.

### C. The simulator

- **Setup and seam.** `core/SimSeam.lua` (LOAD-BEARING TOC slot after the compat family);
  `tests/test_sim_seam.lua:55-71` classifies every Compat member. `Compat.IsAmmo` is **wrapped**
  (`:71`); the world (`modules/SimWorld.lua`, `PROVIDERS`) has **no `IsAmmo` provider**, so during a
  session it answers the live client's `GetItemInfoInstant` (the Sim document's wrap rule). Every
  scenario item is a real id, so the live answer is the item's own class: correct in game, and headless
  whatever the mock answers.
- **Descriptor, refusals, gate, stores.** Unchanged since 2026-12-14. The step panel fades from
  `LibKa0s v1.134.0` (Sim document 9.3.13.8, LK-FADE); the host owes nothing for it.
- **Scenarios.** Eight on Retail, seven on WoW Forever (no `key`): `loot`, `key`, `vendor`, `ah`, `bank`,
  `social`, `craft`, `farm` (`modules/SimScenario.lua:557-565`). Per change:

| Scenario | Steps that reach a change since 2026-12-14 | Clients |
|---|---|---|
| `farm` | its finish (step 6) lists the session on the Farm tab and Farm Insights, which now draw the two-row bar, honor Date, Min. time, Group and the Basis | both |
| `social` | `send` (step 2) mails **ore** and gold to the alt (MAIL_SEND / ALT_MAIL); the alt's Mail on Holdings, read under All since R9-LH1 | both |
| `vendor` | `buy` (step 4) buys **potions** (VENDOR) | both |
| none | **No step buys, mails or shoots ammunition**, so a simulation never shows Ignore ammunition's rule: a bought stack recorded with the box on, and shots used up in combat skipped (or recorded as OTHER with the box off). WoW Forever's fixture items (`Host.SCENARIO_ITEMS.forever`, `modules/SimScenario.lua:63-68`; `World.ITEMS`, `modules/SimWorld.lua:83-85`) hold no arrow, bullet or thrown weapon. | — |

### D. One-shot previews and showcases

Unchanged: the toast Test act (`/lh toast test`), the skin picker's preview, the Toast presets picker's
previews (the picker now fades, FF-2).

### E. Sample people

Every named person is the library's (preview-mode, *Sample characters*, rule 6, bound since the
`LibKa0s v1.113.0` re-vendor; the sample "you", LibKa0s#138, since `v1.132.0`). Nothing since
2026-12-14 adds a person: the stub session's character is `charKey("PRIEST")` over `Sim.Sample`. No
`Sample…`/`Mock…` person literal outside `tests/`.

### F. Suites (the changes since 2026-12-14)

| Case | What it asserts | Red if the data stopped reaching the renderer? |
|---|---|---|
| `tests/test_farm_tab.lua` (R8-LH3 cases) | the Farm tab's Date, Min. time, Group and Basis over `FTD.Build`; the stub hidden by Min. time | yes: reads `FT.Rows` off the sample |
| `tests/test_farm_insights_view.lua` (R8-LH3) | Farm Insights' rows and filters over the sample | yes |
| `tests/test_browser_filterbar.lua` (R8-LH3, R8B-LH1, R8B-LH2, R8-LH2) | the two rows' layout, the block buttons over Export, Search's width, the flat button's centering | n/a (chrome, no data) |
| `tests/test_farm_sessions.lua` (R8-LH1) | Gross / Net repaints every surface at once | yes on the sample's costs |
| `tests/test_reconciler_rows.lua:110-200` (`withArrows`, Jagged Arrow 3030 stubbed as class 6), `tests/test_escrow.lua:53` (R8B-LH3) | ammo bought, looted, mailed, sold and received recorded with the box on; ammo used up skipped | **suite-only (`K`)**: no test-mode row or scenario step reaches the rule |
| `tests/test_views.lua` (R9-LH1) | Holdings opens, clears and resets on All; History on Current | suite-only, live data (test mode opens every tab on All) |
| `tests/test_browser_fold.lua`, `tests/test_farm_details_fold.lua` (FF-3, R8B-GRIP) | the fold's marker in test and sim; the locked grip hidden | yes for the marker (it reads the mode) |
| `tests/test_fade.lua` and the per-window fade cases (FF-2) | every window through the fader | n/a (motion, no data) |
| `tests/test_browser_footer.lua` (R9-LH2) | the footer's right edge follows the grip | n/a |
| `tests/test_sim_e2e.lua` | each scenario by step and by run, per client | no ammunition in any scenario |

### G. Smoke rows (the changes since 2026-12-14)

All added with blank Results and since marked passed on the owner's word on 2026-12-16 (R9-SMOKE,
`22c7ac6b`, `9bd471f9`): PANEL-29, STATE-12 (amended), HIST-65 to HIST-69, DIAG-34, PRESET-15, FARM-58 to
FARM-72, CAP-40 (amended), CAP-42 to CAP-44. **FARM-66 to FARM-69 run in test mode** (`/lh test farm`)
and read the stub and the costs; HIST-66 and FARM-63 run the fold's marker in test and sim. CAP-40 and
CAP-42 to CAP-44 run live on WoW Forever only. The test-mode rows TM-1 to TM-6 and the simulator rows
SIM-1 to SIM-20 name no ammunition.

### H. Docs

`docs/simulator.md` (eight scenarios, what each plays), `docs/farm.md` (test mode's farm part, now with
the stub), `docs/slash-dispatch.md` (the `test` and `sim` verbs), `docs/data-flow.md` and
`docs/schema.md` (Ignore ammunition's rule), `docs/debug.md`, `docs/testing.md`, the README's usage
(`README.md:94`, Ignore ammunition). None says a simulation can show the ammunition rule.

## 1.4 The client split

`retail+forever`. Per change:

- **Exists on one client only.** Ignore ammunition's rule bites on WoW Forever only: Retail has no
  ammunition, and its default is off. A scenario step for it belongs on WoW Forever and is `n/a` on
  Retail. Everything else since 2026-12-14 exists on both.
- **What differs in the data.** The farm sample's zones and mobs are per client (unchanged); the stub
  takes the third zone and subzone of the client's own list (`P.c`, `P.c1`).
- **Currency of game content.** Nothing since 2026-12-14 adds an id to test-mode data. A WoW Forever
  ammunition step would name a real arrow (`03_FIX_LIST.md`, TS-1: Jagged Arrow 3030, the owner's own
  case), checked against the WoW Forever item DB2 in Phase 2 and read in game under its smoke row.

## 1.5 Secret values and combat

Test mode ends on combat and a simulation refuses it, so neither shows a combat-only state.

| Path | Secret on Retail in combat | Headless case with secrets |
|---|---|---|
| `rowAllowed`'s ammunition test (`modules/Reconciler.lua:572`) | none: a plain item id from the bag diff, the direction and the reason | `n/a` (and WoW Forever has no secret values) |
| A shot's used-up diff, deferred to the regen edge | none | `K`: `tests/test_reconciler_rows.lua`; a simulated combat edge through the seam exists (`OPS.combat`, the `key` scenario) and could carry it |
| The farm tabs' bar, Gross / Net | none (out-of-combat windows) | `n/a` |
| The fade (a secure frame fades in only) | none read; no window here is protected | `K`: `tests/test_fade.lua` |
| The fold's marker, the locked grip | none read | `K`: the fold suites |

The combat transition itself (test mode ending, a simulation refusing) is unchanged since 2026-12-09
and covered there.

## 1.7 The baseline

Run once at `badba3c8`, output in the session scratchpad, never the repo:

| Gate | Result |
|---|---|
| `~/.claude/dev-copilot/bin/ka0s-bounded luacheck .` | 0 warnings / 0 errors in 277 files |
| `ka0s-bounded lua tests/run.lua` (Retail) | 3513 passed, 0 failed, 2 skipped (3515) |
| `KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua` | 3492 passed, 0 failed, 23 skipped (3515) |

Green on both clients, so Phase 2 can show what it changes.
