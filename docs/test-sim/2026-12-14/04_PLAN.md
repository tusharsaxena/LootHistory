# Test and sim mode re-look 2026-12-14: the plan

Phase 2b (execute), from [03_FIX_LIST.md](03_FIX_LIST.md) under its *Owner approval* section. Files 01 to
03 are frozen; only this file's ledger and its *Changes made while executing* move. Branch:
`feat/2026-12-14-test-sim`. Commit subjects start `TS-<n>: `.

## Approved rows

TS-1, TS-2 (P1); TS-3, TS-4, TS-5, TS-6 (P2); TS-7, TS-8, TS-9, TS-10, TS-11 (P3). D-1 to D-3 stay
deferred (03_FIX_LIST.md, *Deferred*).

## The owner's answers

The request that started the run (2026-12-14): "add test mode/sim mode data for all the new features you
added - e.g. in AbsorbTracker, add sim mode data for the new heal absorbs". Read for this addon in
03_FIX_LIST.md's *Owner approval*: every P1 row, and every P2 or P3 row on one of the 2026-12-13 batch's
features.

## Claude's calls

The seven in 03_FIX_LIST.md's *Decisions made*, and these made while executing:

- **TS-1:** `NS.TestData.Worth(id)` answers a sample item's item level (gear only), vendor price and
  AH price map, fixed functions of the item's index in the History sample's ranges (its item-level
  span now rides on `BrowserTable.TestSample.ilvl`). Three items in ten have no AH price, as in the
  History sample. `HoldingsTab`'s `enrich` reads it while `NS.State.testHoldings` is up and never
  reaches the client then.
- **TS-2:** `World.OpenLoot` takes an optional per-slot list (`{ kind, id, guids, qty }`); the world's
  `LootSlotInfo`, `LootSourceGUID(s)` (with the quantity table) and `UnitGUIDName` answer from it and
  from `w.target`, and nothing where the world does not say. `D.Target(npc, name)` sets the target and
  fires `PLAYER_TARGET_CHANGED`; the `loot` kill step and the `key` boss kills call it first, so the
  step counts do not move. `XPGainFormats` stays live (recorded in `modules/SimWorld.lua`'s header).

## Rows left for later

- D-1, D-2, D-3: deferred by the fix list (older features).

## Ledger

| Row | Status | Commit |
|---|---|---|
| TS-1 | done | `c6665700` |
| TS-2 | done | this commit |
| TS-3 | open | |
| TS-4 | open | |
| TS-5 | open | |
| TS-6 | open | |
| TS-7 | open | |
| TS-8 | open | |
| TS-9 | open | |
| TS-10 | open | |
| TS-11 | open | |

## Changes made while executing

None yet.
