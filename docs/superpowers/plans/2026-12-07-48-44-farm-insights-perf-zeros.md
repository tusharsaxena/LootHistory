# Farm insights (#48) and the perf zero ceilings (#44): design and plan

> Resumable: each task ends in a commit named by its ID; the ledger at the bottom is the checkpoint.
> A fresh session resumes at the first row not marked done, on branch `feat/2026-12-07-48-44`.

**Owner's brief (2026-12-07):** build #48 and #44. "For the farm insights, use your best judgement
for now, ill iterate later." So this file records the calls I made; the owner iterates on them.

## #44: the dropped-line zero ceilings

**Cause (measured 2026-12-07).** `tests/perf.lua` scenario 1 runs a loot line the quality gate
refuses. Since the toasts (#38), `modules/Collector.lua`'s `lootLine` still hands a gated line to
`GainFeed` (`feedItem(..., gated)`), because toasts show everything you gain, even what capture
leaves out. With a toast feed listening, the line builds and merges a toast: about 17 KB per line,
in both the bracketed and the bare body. With `GainFeed.on = false`, the bare body allocates 0 and
the bracketed one 0.9 B/iter (the stack regrowth the runner's comment describes, billed to the
first scenario).

**Decision.** The zero claim stays a zero claim, about the case it was written for: a dropped line
with **nothing listening** (toasts off, no farm session) allocates nothing. The scenario turns
`GainFeed` off for its measurement and says so in the comment. The toast's work on a gated line is
real work, behind the player's own toasts, and becomes a **recorded, ungated** row
(`lootDroppedToasted`), like `toastMerge200`. The 0.9 B/iter regrowth is paid outside the measured
loop for the first scenario too, so both rows read 0.0.

## #48: farm insights

**What it is.** An **Insights** view of the saved farm sessions: how well farming has gone across
sessions, where it pays best, and what earns. It answers "is this run better than usual?", "which
zone pays best per hour?" and "what made the money?".

**Where it lives (call).** The History window's **Farm** tab gets a two-way switch at its head,
**Sessions** (today's list, unchanged) and **Insights**. One home for saved sessions, one set of
filters: Insights honors the Farm tab's Search, Character, Zone and Date, and its Measure (Vendor /
AH) and the panel's Gross / Net. The switch is part of the tab's saved view (`farmView`).

**What it shows (call), top to bottom.**
- **Headline tiles:** sessions, time farmed, total value, value per hour (total over time, not a mean
  of rates), best session per hour (name, zone).
- **Trend:** value per hour per session, in date order, as a line or bar chart from the library's
  `Charts` (what Insights already uses), with the average drawn across it.
- **By zone:** a table of zone, sessions, time, value, value per hour and best per hour, sorted by
  value per hour; a row's click sets the Zone filter.
- **Top items:** across the filtered sessions, the items with the most value, with count and value.
- **Money:** looted gold, vendor value, AH value, costs, and net, summed.

**What it leaves out (non-goals).** No new capture, no new saved data, no schema step: it reads the
sessions already stored (`Farm:ActiveStore()`), so test mode and the simulator show it with their own
data. No cross-character merge beyond what the Character filter picks. No per-session drill-down of
its own: a trend point's or a row's click opens the session's summary, which exists.

**Refinements made while building (B1-B3), recorded for the owner's iteration.**
- *Money measure and Top items (B1).* Money prices no item, so under it Top items ranks at the AH
  price (the vendor price where there is none, F8) rather than showing a list of zeros. Vendor ranks
  at the vendor price, AH at the AH price.
- *Short sessions (B1).* A session under `MIN_RATE_SEC` adds its value and time to the tiles, its
  zone and the money, but has no rate: it is never the best, draws no trend point, and a zone whose
  sessions are all that short sorts last with a dash for its rates.
- *Trend average (B1).* The line across the trend is the headline value per hour (all the value over
  all the time), so the tile and the line always agree.

**Constraints.** Ka0s WoW Addon Standard; CCN <= 15; no combat-path cost (built only while shown);
both clients (Retail and WoW Forever) green; English strings through `NS.L` where the module does.

## Tasks

| ID | Task | Done when |
|---|---|---|
| P0 | This file, committed | committed |
| A1 | #44: scenario 1 measures with nothing listening; `lootDroppedToasted` recorded; regrowth paid outside the loop; comment rewritten | `lua tests/perf.lua` all PASS; gate green |
| B1 | #48 model: `FarmInsights` aggregation (tiles, trend points, by-zone rows, top items, money) from a session list, pure, with tests on both clients | tests pass |
| B2 | #48 view: the Farm tab's Sessions / Insights switch, the Insights pane (tiles, trend chart, zone table, top items, money), honoring filters and Measure, saved view field, test mode | tests pass, gate green |
| B3 | Docs: farm.md, browser.md, schema.md (saved view field), module-map, ARCHITECTURE, README, smoke-tests rows, test-cases + badge | gate green |
| R1 | Review and fix round | reviewer's findings fixed, gate green, pushed |

## Ledger

| ID | Status | Commit |
|---|---|---|
| P0 | | |
| A1 | done | b537af89 |
| B1 | | |
| B2 | | |
| B3 | | |
| R1 | | |
