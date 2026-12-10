# Analysis — 20261210-121019

- **Addon:** Ka0s Loot History 1.5.0 (record schema 2, client interface 16001, WoW Forever)
- **Record validated:** dump `addon` = `LootHistory`, the repository this bundle sits in; dump
  `version` = `1.5.0`, matching `LootHistory.toc:5` (`## Version: 1.5.0`); dump `schema` = 2,
  matching the vendored `libs/LibKa0s/Perf.lua:54` (`lib.SCHEMA = 2`); dump `interface` 16001 is the
  Forever half of `LootHistory.toc:1` (`## Interface: 120105, 16001`). Both arms have frames (7689 and
  6484), so the delta was computed rather than zeroed. Every rounded figure in
  [`report.md`](report.md) reconciles with the four-decimal figure in [`dump.json`](dump.json):
  40.1550 s → 40.2 s, 191.4830 → 191.5 fps, 5.2224 → 5.22 ms/frame; 33.3670 s → 33.4 s,
  194.3237 → 194.3 fps, 5.1461 → 5.15 ms/frame; 0.0763 → +0.08 ms/frame; `spellCast` 0.0077 → 0.01 ms,
  0.0077 / 40.1550 = 0.00019 → 0.000 ms/s, 0.0039 → 0.004 ms max; `ledgerEvent` 0.0223 → 0.02 ms,
  0.0223 / 40.1550 = 0.00056 → 0.001 ms/s, 0.0164 → 0.016 ms max. `dump.json` is byte-identical to
  the dump line in the paste. Nothing failed. The lead session checked addon, version, schema and
  frames first; they were re-checked here.
- **Captured:** 2026-12-10 12:10 local (the record's `timestamp`, 1796884819, renders as 12:10:19,
  which is when the run finished; the bundle stamp comes from it), label `2026-12-10 12:08`
- **Who / where:** Traxex (realm blank in the record), level 48 Hunter (spec reads `Hunter`) ·
  Desolace (no subzone) · solo
- **Delta:** +0.08 ms/frame — **unresolved below the floor**
- **Previous capture:** [20261007-104651](../20261007-104651/ANALYSIS.md)

## Headline

The first capture of Loot History on WoW Forever, and the first on 1.5.0. The addon's bracketed Lua
cost **0.0300 ms over the 40.2 s active arm, or 0.00075 ms per second of combat**
([`dump.json`](dump.json)), from four calls in two buckets. The frame-time delta (+0.08 ms/frame) is
far below the 0.5 ms/frame line, so it is unresolved, not a reading of zero. The run barely touched
the addon: **12 of the 14 declared buckets never fired**, because a solo hunter's pulls produced no
loot, money, currency, reputation, tooltip or (as far as the record shows) experience event inside
combat. The looting happened between pulls, outside both arms. Nothing here needs fixing in code; the
actions are about making the next capture exercise the paths this one missed.

## The arms

Both figures come from [`dump.json`](dump.json)'s `fps` block; the rounded forms are in
[`report.md`](report.md).

| Arm | Seconds | Frames | Avg fps | ms/frame |
|---|---|---|---|---|
| active (addon running) | 40.1550 | 7689 | 191.4830 | 5.2224 |
| suspended (addon inert) | 33.3670 | 6484 | 194.3237 | 5.1461 |
| **delta** (active − suspended) | +6.788 | +1205 | −2.8407 | **+0.0763** |

The delta is **unresolved**. It is well inside the ~0.5 ms/frame line below which `performance-§8`
says the instrument cannot see an addon, and the ±0.3 ms/frame run-to-run spread behind that line
was calibrated on 60–80 s arms. These arms are 40.2 s and 33.4 s, so the spread here is wider by an
amount no capture has measured. On arms this short, a +0.08 reading says nothing about the addon,
including its sign. For scale, the buckets put the addon's own Lua at 0.0000039 ms per active frame
(0.0300 ms over 7689 frames), about 1/19,600 of the delta, so even a real delta of this size would
not be this addon's Lua. The arms differ in length by 6.8 s (B is 16.9% shorter). Combat gating
lines up each arm's start and end with combat, not the fight inside it. Both arms ran near 190 fps,
nowhere near a round frame cap, so the client does not look pinned.

## The buckets — what the addon actually cost

Every figure from [`dump.json`](dump.json)'s `buckets`; `ms/s` is `totalMs` over the **active** arm's
40.1550 s, as [`report.md`](report.md) computes it. Buckets nest — **do not sum the column**.

| Bucket | Calls | Total ms | ms/s | Max ms | Parent |
|---|---|---|---|---|---|
| `spellCast` | 2 | 0.0077 | 0.00019 | 0.0039 | none declared — a root (`core/PerfSetup.lua:67`) |
| `ledgerEvent` | 2 | 0.0223 | 0.00056 | 0.0164 | none declared — a root (`core/PerfSetup.lua:68`) |
| `lootLine` | — | — | — | — | root (`core/PerfSetup.lua:64`); **absent: never fired** |
| `currencyLine` | — | — | — | — | root (`:65`); **absent** |
| `moneyLine` | — | — | — | — | root (`:66`); **absent** |
| `tooltipBlock` | — | — | — | — | root (`:69`); **absent** |
| `repEvent` | — | — | — | — | root (`:70`); **absent** |
| `appearanceEvent` | — | — | — | — | root (`:71`); **absent** |
| `gainSend` | — | — | — | — | no declared parent; each call site passes the one it ran in (`:72-75`); **absent** |
| `toastPaint` | — | — | — | — | declares `within: gainSend` (`:78`); **absent**, so the nesting was not observed |
| `xpEvent` | — | — | — | — | root (`:79`); **absent** |
| `skillScan` | — | — | — | — | root (`:80`); **absent** |
| `farmGain` | — | — | — | — | declares `within: gainSend` (`:83`); **absent**, so the nesting was not observed |
| `farmWindow` | — | — | — | — | root (`:84`); **absent** |

**Total accounted cost: 0.00075 ms per second of combat** (0.0300 ms across the two roots that fired,
over 40.1550 s). Both are roots, and neither carries `within`, `observedWithin` or `observedMixed`,
so nesting adds no over- or under-count to this sum. It is 0.0000039 ms of a 5.2224 ms frame. The
worst single call anywhere was 0.0164 ms (`ledgerEvent`), 0.31% of one frame.

The ratios that survive a change of combat duration (four calls in all, so treat them as readings,
not rates):

- **`spellCast`: 0.050 player casts per second** (2 in 40.2 s), **0.00385 ms per call.** The bracket
  wraps `Attribution:OnSpellSucceeded` (`modules/Attribution.lua:604-608`), which hears only the
  player's own casts (a player-unit registration, `modules/Attribution.lua:677-680`). The body checks
  fishing and gathering, then looks the spell up in a per-session memo and resolves a deconstruct
  source only on a miss (`modules/Attribution.lua:578-601`). Two cheap calls are consistent with memo
  hits; the record cannot say which spells they were.
- **`ledgerEvent`: 2 calls, 0.0112 ms per call**, max 0.0164 ms. The bracket wraps `R:OnEvent`
  (`modules/Reconciler.lua:234-239`), which only sets dirty bits or lights the flush fuse
  (`modules/Reconciler.lua:182-212`). In combat the flush is deferred to `PLAYER_REGEN_ENABLED` and
  dispatched before the bracket opens (`modules/Reconciler.lua:226-229`), so no flush is in this
  figure. Two events is one small bag, money or currency change at most; the record does not say
  which.

### What the run did not exercise

Every absent bucket is a result about the run, not about that handler's cost:

- **`lootLine`, `currencyLine`, `moneyLine`, `farmWindow`.** The chat handlers
  (`modules/Collector.lua:231-235` and its two siblings, registered at `modules/Collector.lua:414-416`)
  and the farm session's loot-window tally (`modules/Farm.lua:386-390`) fire on looting. The lead's
  NOTES from the post-run diagnostics (not capture output) show the history tail recording loot
  between pulls around 12:09:33–12:10:20. That is the gap between the arms (A ended 12:09:15, B began
  recording 12:09:39) and the minute after B ended (12:10:12). A solo player loots after the mob dies,
  which is after combat ends, so no loot reached a capture window.
- **`gainSend`, `farmGain`, `toastPaint`.** `GainFeed.Send` (`modules/GainFeed.lua:74-82`) runs only
  when an observer has a gain to send. No observer bucket fired, and the holdings diff's own send
  runs from the flush, which combat defers. The farm session being live (per the post-run
  diagnostics) therefore did not matter: its GAIN receiver runs only inside `gainSend`
  (`modules/Farm.lua:287-294`). The two declared `within: gainSend` nestings remain declared and
  never observed.
- **`xpEvent`, `skillScan`, `repEvent`, `appearanceEvent`.** These observers register their events
  **only while the gain feed wants that kind** (`modules/Progress.lua:11-19`), and `wants` is rebuilt
  from the toast feeds' settings and the farm session's set (`modules/GainFeed.lua:172-187`). An
  absent `xpEvent` therefore has two explanations the capture cannot tell apart: the experience
  landed on the kill outside the arm, or the XP rows were not registered because nothing wanted XP.
  `appearanceEvent` is Retail-only by the descriptor's own comment (`core/PerfSetup.lua:71`). No
  profession skill-up and no reputation change happened in combat, which is expected for open-world
  Desolace mobs.
- **`tooltipBlock`.** No item or currency tooltip was built during arm A, so nothing was hovered.
  The post-run diagnostics also say the browser window was never built in the session.

## What the capture did not hold constant

From the context block and run log in [`report.md`](report.md):

- **Arm length.** A ran 40.155 s, B ran 33.367 s, 16.9% shorter. Both are well under the 60–80 s the
  floor was calibrated on. ~30–40 s is what the owner can take on Forever, so the floor is simply
  wider here, by an amount nobody has measured.
- **The pulls.** Two separate solo combats. Nothing ties them to the same mob or the same number of
  mobs. 24 s separate the arms (`Experiment A ENDED` 12:09:15, `Experiment B RECORDING` 12:09:39),
  and the suspend landed at 12:09:37. Arm A armed in the same second the run started (12:08:24) and
  began recording 11 s later.
- **No `/reload` and no zone change.** One `run started` banner and no world transition in the log.
  The `where:` line is taken once, at 12:08:24, so arm B's zone is inferred from the absence of a
  transition.
- **What ran between the arms.** Per the post-run diagnostics, loot was recorded around 12:09:33,
  inside the gap. That looting, and the ledger flush it triggers, happened out of combat with the
  addon active, outside both arms by design.
- **The suspend is clean in the log.** `addon SUSPENDED — inert` comes before arm B armed, and
  `addon RESUMED — events and frames restored` before the save, as `performance-§6` requires. As in
  the previous capture, `dump.json` holds one aggregate `buckets` object for the whole run, so "arm B
  contributed nothing" is the library's design rather than something this record shows.
- **Order.** Arm A (active) ran first and arm B second, the same order as the previous capture.
- **Debug logging was off during the run.** Per the post-run diagnostics it was turned on at
  12:10:20, after the report; every run line in the paste is `[Perf]`.

## What moved

Compared against [20261007-104651](../20261007-104651/dump.json) on `ms/s` and per-call ratios. The
comparison is weak: different client (Forever 16001 against Retail 120100), different addon version
(1.5.0 against 1.4.0), different character (a level-48 hunter solo against a level-90 Protection
paladin in a five-player party in Murder Row), and neither run exercised the ledger much.

| Figure | 20261007 | 20261210 | Movement |
|---|---|---|---|
| Accounted cost | 0.0137 ms/s | 0.00075 ms/s | −95% |
| `spellCast` calls per second | 1.399 | 0.050 | −96% |
| ms per `spellCast` | 0.00976 | 0.00385 | −61% |
| `spellCast` max | 0.0533 ms | 0.0039 ms | −93% |
| `ledgerEvent` calls | 1 | 2 | +1 |
| ms per `ledgerEvent` | 0.0023 | 0.0112 | about ×4.8 |
| worst single call | 0.0533 ms (`spellCast`) | 0.0164 ms (`ledgerEvent`) | −69% |
| frame-time delta | +0.57 ms/frame | +0.08 ms/frame | both unresolved |

- **The −95% is not an improvement.** It is the cast rate. A tank in a dungeon party cast about
  1.4 times a second; this hunter's pulls produced two player casts in 40 s. Accounted cost tracks
  what the player did, not what the code costs.
- **ms per `spellCast` fell 61%**, on 2 calls against 68. Two samples cannot carry that. It is worth
  a look only if a longer capture with real casting repeats it.
- **ms per `ledgerEvent` rose about ×4.8**, on 2 calls against 1, and the handler is a table
  dispatch whose cost depends on which event arrived. Not a finding.
- **Coverage did not move.** `lootLine`, `currencyLine` and `moneyLine` were absent in both captures.
  The descriptor grew from 5 to 14 buckets between the two (`core/PerfSetup.lua` at `ea7fcee`, the
  last `master` commit before that capture, declares five; the previous analysis named three absent,
  this one names twelve), and none of the nine new buckets fired either.
- **20261007's Action 3 is closed.** That capture had no run log. This paste carries every lifecycle
  line, so the arms' combat gating, the suspend and the absence of a `/reload` are confirmed here.
- **20261007's Actions 1 and 2 are still open** (see Actions).

## Actions

1. **Make the next capture exercise the ledger and the gain feed.** Carried forward from 20261007's
   Action 1, and widened: 12 of the 14 buckets in `core/PerfSetup.lua:63-85` have never fired across
   two captures. On Forever, solo, that means pulling a second mob while the first is still alive, so
   a kill's experience lands inside combat; using a consumable or swapping a piece of gear mid-pull
   (a bag or equipment change for `ledgerEvent`); and hovering an item in the bags during arm A
   (`tooltipBlock`). Getting `lootLine` in combat takes a party that loots mid-fight. No code change.
   Still open.
2. **Run arm B before arm A once.** Carried forward from 20261007's Action 2, still open: both captures
   ran A first. At +0.08 ms/frame there is no delta left to explain, so this is low value now. Keep it
   for the first capture whose delta clears the floor.
3. **Make the wants-gated buckets readable from a capture.** New here. `xpEvent`, `skillScan`,
   `repEvent` and `appearanceEvent` cannot fire unless the gain feed wants their kind
   (`modules/Progress.lua:11-19`, `modules/GainFeed.lua:172-187`), and neither the record nor the
   diagnostics says whether it did. Add a line to `modules/Diagnostics.lua` that prints `GainFeed.on`
   and the `wants` set (and whether the farm session contributes to it), so the next analysis can tell
   "the event did not fire" from "the row was not registered".
4. **Note which feeds were on before the run.** New here, and cheap: until Action 3 lands, take the
   next capture with the XP toast feed (or a farm set that includes XP) switched on and say so in the
   label. Then an absent `xpEvent` can only mean the kill landed outside the arm.

**Baseline for Forever (solo hunter, no in-combat loot):** 0.00075 ms/s accounted cost,
0.00385 ms per `spellCast`, 0.0112 ms per `ledgerEvent`, 0.0164 ms worst call.
