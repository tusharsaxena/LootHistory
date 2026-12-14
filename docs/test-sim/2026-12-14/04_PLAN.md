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
- **TS-3:** the `farm` scenario's steps run in this order: start, the windowless catch, the windowed
  catch, the kill window, the experience-only kill, finish (see *Changes made while executing*). The
  creatures are `FarmTestData.MOBS`, now published; the fish is Raw Brilliant Smallfish (6291) on both
  clients. The bobber is GameObject 35591. Start and finish go through `Farm:Start` and
  `Farm:FinishVerb`, so the finish opens the session's summary as a player's finish does.
- **TS-5:** the seventh session is `FarmTestData.EXTRA` (ROGUE, today 13:20, the second zone, no
  subzone, 25 minutes, 180 gold, no fish), built after the six from seed `0x0FA4E5EE`;
  `FarmTestData.COUNT` (seven) is what the count cases read now.
- **TS-6:** the oldest sample session (the sixth spec, `noKills`) carries no `kills`; the newest (the
  first spec, `unknown`, so the panel's running sample too) gives its lowest Kill item's first unit to
  an npc 0 record; in every session with kills the items spread over eleven of the twelve looted
  corpses, so the twelfth is money only.
- **TS-7:** the post-pass splits the MAGE's sample item 2 between Bags and Mail, the WARRIOR's item 3
  between Bags and Auctions and the ROGUE's item 6 between Bags and Bank, half each way; the mail scan
  is 30 hours old, the auction scan 3. `tests/test_testdata.lua`'s holdings checksum is re-pinned; the
  daily checksum did not move.
- **TS-9:** both cases are suite-only pins of guards that already hold, so they pass on arrival; each
  was seen red by removing its guard for the run (`countMobs`'s `Compat.IsSecret` test: the mock's
  `strsplit` raises on the secret; `plainIcon`'s: with `T.installSecretType`, the secret compares with
  0 and raises), then the guard was put back untouched.

## Rows left for later

- D-1, D-2, D-3: deferred by the fix list (older features).

## Ledger

| Row | Status | Commit |
|---|---|---|
| TS-1 | done | `c6665700` |
| TS-2 | done | `dc56d5d6` |
| TS-3 | done | `c5c5f791` |
| TS-4 | done | `475de29c` |
| TS-5 | done | `f3591cc9` |
| TS-6 | done | `f8f474e1` |
| TS-7 | done | `3eef6187` |
| TS-8 | done | `98d6caea` |
| TS-9 | done | `99b713b6` |
| TS-10 | done | `b1e9d7e0` |
| TS-11 | done | this commit |

## Changes made while executing

- **TS-3: the catches play before the kill, and the catches' stacks differ.** Played after the kill, the
  windowless catch's lines were taken by the kill window's spare slot and its short-lived stamp (the
  engine's own rules, `CONTEXT_TTL` and `LOOT_LINE_GRACE`), so by step they read KILL. In game a cast
  comes seconds after any window; in a scenario the next step can play at once. The windowless catch
  brings one and then three fish and the windowed catch two, so no row repeats (the e2e suite's
  no-duplicate check).
- **TS-3: `Attribution:ResetContexts` now clears `State.fishingUntil`.** The simulator calls it at start
  and stop, and it cleared the gathering cast's window but not the Fishing cast's, so a simulated cast
  left the live client's next unsourced or GameObject window reading as a catch for up to
  `FISHING_TTL` (30 s) after the stop. Pinned by "the farm scenario's stop leaves no Fishing cast armed
  for the live client".
- **TS-5: the seventh session wears a gold star of its own.** A session with no subzone is its zone's
  own place (`FarmModel.BestPerZone`, #51 F80), and the seventh is that place's only session, so it is
  that place's best. The six sessions' stars and the blue star do not move, which is what the fix list
  meant by "neither star moves"; the mockup case drops the seventh before pinning its three rows.
