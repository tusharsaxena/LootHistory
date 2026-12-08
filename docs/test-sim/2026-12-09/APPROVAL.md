# Test and sim mode re-look 2026-12-09: lead approval

**Decision: approve, with two rows deferred.** Phase 2b may run from [03_FIX_LIST.md](03_FIX_LIST.md).
This is the run lead's delegate deciding for the owner, under the owner's ruling in the 2026-12-09
addon-polish plan (the run executes the audit's fix list; the run lead approves on the owner's behalf).
Files 01 to 03 are frozen from this approval on; [04_PLAN.md](04_PLAN.md) carries the ledger.

## Open decisions

- **Q1 (which rows to take now): TS-1 to TS-9, TS-12, TS-13 and TS-14.** All four P1 rows, all five P2
  rows (the craft scenario and the loot scenario's steps included: the drivers exist, so a scenario's
  worth of work is cheap here, and gathering is the farm mode's headline source), and the P3 rows that
  ride with them. **Deferred:** TS-10 and TS-11 (below).
- **Q2 (the new scenario's name): `craft`, labeled "Gather, craft and mill".** On WoW Forever, which has
  no Milling or Prospecting (`C.SOURCE_ABSENT`), the label still reads true for the gather and the
  craft; the mill and prospect steps are Retail's.
- **Q3 (the toast state word): `/lh toast test edge` and `/lh test toast edge`.** The second goes
  through `NS.RunTarget`, so the target hands the rest of the line on.
- **Q4 (the farm sample's Retail subzones): Claude's call, read in game under TM-5.** No in-game read is
  possible in this run, so the Retail set uses zones the History sample already names and settlements
  long present in them: Eversong Woods (Fairbreeze Village, Falconwing Square), Isle of Quel'Danas
  (Sun's Reach) and Tirisfal Glades (Brill). WoW Forever takes the fix list's proposal: Westfall
  (Sentinel Hill, Moonbrook), Elwynn Forest (Goldshire) and Duskwood (Darkshire). TM-5 reads each name
  on its client before the row is signed.

## Deferred, with reasons

- **TS-10 (Retail season content).** The fix list makes it conditional on reading every new id in game
  first. That read cannot happen in this run, and every current id still resolves (staleness, not
  breakage). Guessing Midnight currency, renown and dungeon ids headless would trade a stale id for a
  possibly wrong one, which is the P1 shape. Carried to the next release's re-look.
- **TS-11 (the farm panel's paused state in test mode).** The fix list recommends deferring it. The
  paused view has a suite (`tests/test_farm_panel.lua`) and the simulator reaches it live; a state word
  for one panel state is not worth its cost now.

## Why

I checked the P1 claims against the code before deciding:

- **TS-1 is real.** `HT.ShowTooltip` hands `item:<id>` to `Compat.ShowItemTooltip`
  (`modules/HoldingsTab.lua:341`) for the sample's fictional ids, and the farm sample builds
  `|Hitem:%d|h` links on the same ids (`modules/FarmTestData.lua:77`) that `FL.ShowTip` passes on
  (`modules/FarmList.lua:48`). Ids near 100000 are real Retail items, so the hover names another item.
- **TS-2 is real.** The currency sample's `id = 900005` (`modules/ToastSample.lua:55`) reaches
  `HOVER[K.CURRENCY]` (`modules/ToastContent.lua:1099-1101`).
- **TS-3 and TS-4 are real.** `FTD.SESSIONS` is one Khaz Algar list for both clients
  (`modules/FarmTestData.lua:31-44`), and the XP sample is level 70 on both (`modules/ToastSample.lua:63`).

## Conditions for Phase 2b

- A characterization case first for each row, with a `-- red under:` comment, seen red where the fix is
  additive. The new cases live in one new suite, `tests/test_testsim_data.lua`, because
  `tests/test_toast_content.lua` sits at 1464 of its 1500 lines.
- Every new History row is a fixed literal appended after the progress rows, so the seeded rows stay
  byte-identical; the re-pinned daily checksum says why it moved.
- Smoke rows with blank Results; no signed row's text changes.
- The two upstream items stay gap rows (already filed in the run's gap file). Phase 2b does not act on
  them.

## Amendments

None.
