# Test and sim mode re-look 2026-12-09: the plan

Phase 2b (execute), from [03_FIX_LIST.md](03_FIX_LIST.md) under [APPROVAL.md](APPROVAL.md). Files 01 to 03
are frozen; only this file's ledger moves. Branch: `feat/2026-12-09-addon-polish` (the run's branch takes
precedence over `feat/<date>-test-sim`). Commit subjects start `TS: `.

## Approved rows

TS-1, TS-2, TS-3, TS-4 (P1); TS-5, TS-6, TS-7, TS-8, TS-9 (P2); TS-12, TS-13, TS-14 (P3).

## The owner's answers (the run lead's, on the owner's behalf)

- Scenario `craft`, labeled "Gather, craft and mill".
- State word `/lh toast test edge`, and `/lh test toast edge` through the target table.
- Farm sample zones: Retail Eversong Woods (Fairbreeze Village, Falconwing Square), Isle of Quel'Danas
  (Sun's Reach), Tirisfal Glades (Brill); WoW Forever Westfall (Sentinel Hill, Moonbrook), Elwynn
  Forest (Goldshire), Duskwood (Darkshire). Read in game under TM-5.

## Claude's calls

- **TS-1:** a sample item's hover is the History tab's sample tooltip (`BrowserTable.ShowSampleTooltip`),
  reached from the Holdings tab's `HT.ShowTooltip` while the Holdings sample is the active store and from
  `FL.ShowTip` while the farm sample is, each keyed on `NS.TestData.Describe` answering for the item. The
  farm windows have no right-click menu on an item, so their sample tooltip drops the menu hint.
- **TS-2:** a sample currency's hover is a text tooltip from the sample's own values (its name; held
  over cap), as the reputation's is, keyed on the payload's `sample` field, which `TS.Copy` carries.
- **TS-4:** WoW Forever's XP sample is level 40 (the simulator's Forever world level), 31,200 of 62,700.
  Retail is unchanged.
- **TS-5:** the client's currency list moves onto `BrowserTable.TestSample.currencies`, so the History,
  Holdings and Timeline samples share it. Each currency gets a gain, and the first a spend (`BUY`); gold
  gets a loot, a sale and a repair. Currency rows carry `itemSubType = "Sample"`, the subtype
  `TestData.Describe` already answers.
- **TS-6:** the placeholder's player gains equipped and auction counts, the alt's mail count goes stale
  (`staleScans`), and a Warband row holds a warband-bank count where `C.FEATURE.warbandBank` is on.
- **TS-7:** a `repLoss` sample joins the default set; the edge state swaps the XP sample for a level-up
  and the currency and skill samples for capped ones. A plain `toast test` while the edge state is up
  turns test mode's toast part off, as a second `toast test edge` does.
- **TS-8:** `craft` plays a Herb Gathering cast over a GameObject window, a craft (`CraftRecipe`) whose
  potion arrives on a `created` line, and on Retail a mill and a prospect over Item windows. The vendor
  scenario gains a buyback after the sale. The craft scenario records through the Collector, so it is
  not a ledger-only scenario.
- **TS-9:** the loot scenario's quest step gains experience past the level, a new kill step loses
  reputation with Booty Bay, and on Retail the appearance step is followed by a removal.

## Rows left for later

- **TS-10:** needs an in-game id read (APPROVAL.md).
- **TS-11:** deferred on the fix list's recommendation (APPROVAL.md).

## Ledger

| Row | Status | Commit |
|---|---|---|
| TS-1 | done | `cf6e352a` |
| TS-2 | done | `cf6e352a` |
| TS-3 | done | `cf6e352a` |
| TS-4 | done | `cf6e352a` |
| TS-5 | done | `55a58476` |
| TS-6 | done | `1e821731` |
| TS-7 | done | `4239d257` |
| TS-8 | done | `948bf671` |
| TS-9 | done | `948bf671` |
| TS-12 | done | `5cff45ec` |
| TS-13 | done | `26c00a8e` |
| TS-14 | done | `26c00a8e` |

## Changes made while executing

- **TS-7: the reputation loss rides the edge state, not the default set.** Adding it to the default set
  broke the samples' one-per-kind rule (F13, F41), which nine cases and the Test act's and the
  preview's cap lifts count on. As the edge state's reputation sample it shows the same loss on demand
  and keeps every count, so no case had to move.
- **TS-8: the mill and the prospect yield Alabaster Pigment (39151) and Malachite (774).** The world had
  no pigment or gem; both are long-standing Retail ids, so the live item reads answer for them. The
  buyback's 450 copper lands on the next step's purchase as one `BUY` row, amended inside the ledger's
  coalesce window: the engine's own behavior, pinned as it is.
- **TS-9: the reputation loss is its own step and reads `OTHER`.** Reputation's `KILL` rule reads
  `Compat.PlayerInCombat`, which the simulated world has no provider for (only the refusal and the
  automatic stop read it, `modules/SimWorld.lua`), so no simulated combat can make a loss a kill's. A
  side finding, left alone. The appearance removal reads `KILL`: its source read peeks the collect
  step's corpse window, still inside its stamp's life. With gains and losses off neither loss is
  written (the ledger rule).
- **TS-13: the "Toast elements on WoW Forever" line is a new check, FOREVER-25,** not a line added to
  FOREVER-24, whose signed text stays unchanged and keeps its sign-off.

## Finish

- **Gate at the last fix:** luacheck 0/0 over 261 files; Retail 3332 passed, 0 failed, 2 skipped; WoW
  Forever 3311 passed, 0 failed, 23 skipped (3334 cases, up from 3323).
- **Rows left for later:** TS-10 and TS-11 (APPROVAL.md).
- **Side findings left alone:** the simulated world has no `PlayerInCombat` provider, so no simulated
  reputation change can read `KILL` (TS-9 above).
- **Upstream items:** the two gap rows filed with the fix list (the Sim API document's host contract;
  preview-mode's silence on fictional ids reaching a client read). TS-1 and TS-2 now guard the second
  locally.
- **Smoke rows owed:** TM-5, TIP-26, TOAST-38, SIM-17 and FOREVER-25, Results blank.
- The next `/dev-copilot:bump-version` asks its Step 1b question; this bundle and its commits are the
  evidence for a *Refreshed* answer.
