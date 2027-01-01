# Test and sim mode re-look, 2026-12-31: plan and ledger

Run with `release`: Phase 2 followed Phase 1 at once. No row was put to the owner first; the calls below are Claude's.

## Claude's calls

1. **TS-1 is a ninth session, not a change to one of the eight.** Its own seed, so the eight stay byte-identical. It is 95 days old, five past
   the shipped retention, and slower than its place's best, so no star moves. `FarmModel.TrimDetail`, the retention's own function, clears it.
2. **TS-2 counts the first two loots through the rule, not as loot windows.** Loots are counted by the second, and one step is
   one moment. The third is a real kill window and loot line, so the split runs the live path. It writes one more history row
   (2 of the herb), pinned.
3. **TS-3's dungeon is Den of Nalorakk**, one of Midnight Season 2's eight, chosen because its first two bosses share one map and
   one named subzone. Sources in [05_EVIDENCE.md](05_EVIDENCE.md).
4. **The step's zone map is the dungeon's `uiMapID` (2514)**, as a history row stores; the key's start keeps the instance's map (2825).
   Before, one number served both.
5. **Item levels: base 230**, so the epics cover 279 to 318, the season's own reward range. The spread and the lower qualities' steps are
   unchanged, so the range is 231 to 330.
6. **The simulated kill is a Mana Wyrm (15274)**, the farm sample's own creature, at home by Silvermoon City.
7. **The chest's object id (455000) stays made up.** No public table lists it, and it is shown nowhere.
8. **TS-4 is two steps**, pause then resume, so the paused panel stays up until the next step.
9. **Changed words in signed smoke rows** (Rookery Bat to Mana Wyrm; eight sample sessions to nine) keep their Results: the steps
   are the same, and the new names and count are read by SIM-24 and TM-8.

## Ledger

| Row | Status | Commit |
|---|---|---|
| TS-1 | Done | the commit whose subject starts `TS-1 + TS-2 + TS-3 + TS-4:` |
| TS-2 | Done | the same |
| TS-3 | Done | the same |
| TS-4 | Done | the same |
| L-1 | Asked: `SIM:2026-12-26:TS-1` | |
| L-2 | Asked: `SIM:2026-12-14:D-3` | |

Red first: with the new cases and the old code, the farm tab, farm and key scenario, automatic steps, fixture, item level, dungeon and
cleared-session cases failed, and later the pause case.

## Smoke rows this owes (Results blank)

TM-8, SIM-23, SIM-25 (both clients); SIM-24 (Retail).
