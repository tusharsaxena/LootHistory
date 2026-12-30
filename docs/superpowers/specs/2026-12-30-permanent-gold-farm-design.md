# Gold and farm sessions that outlive the retention: design

Status: awaiting the owner's approval. Owner rulings of 2026-12-30 are marked (ruled).

## Why

**Keep history for** (30 days by default) should clear old loot rows without taking the long-term views with
it. The Gold tab's All time and the farm sessions must keep working however short it is.

## What happens today

| Data | Limited by | Default |
|---|---|---|
| Loot rows (`history`) | Keep history for | 30 days |
| Daily balances of items, currencies and gold (`daily`) | Keep Timeline history for | Always |
| Gold by source per day (`goldDaily`) | Keep Timeline history for | Always |
| Gold: Insights' weekday and hour grid | the loot rows, so Keep history for | 30 days |
| Farm sessions (`farm`) | Sessions kept per character | 100 |

## Goals

- Every Gold page answers for all time, whatever either retention setting says.
- A finished farm session is never deleted automatically.
- The saved file stays small: only the bulky detail is trimmed.

Not in scope: loot rows, Insights: History and the Timeline's items and currencies, which keep following
their settings; bringing back anything already deleted.

## Approaches

**Gold.** A (ruled): never delete the daily gold summaries. B: monthly totals after a while; it saves little
(gold costs roughly 0.25 MB a year at the owner's pace) and loses the days.

**Farm.** A: keep everything, about 14 KB a session. B (ruled): keep every session and trim old detail, by
**Keep history for** and not by a count. C: totals per zone; it loses the runs.

## Gold

1. The Timeline prune leaves gold alone. `Ledger.PruneDaily` skips the `g` cells, and `GoldStore:Prune` and
   `Ledger.PruneGold` go, so `goldSince` never moves forward. The Timeline's gold line is then permanent too.
2. The weekday and hour grid gets its own summary: each `goldDaily` holder-day gains the copper earned per
   hour, written by the hook that already counts the sources, with the grid's rule (gains only, no moves
   between own characters). About 3 KB a month in the owner's data.
3. `GM.EarnGrid` reads that summary. A Session period still reads the rows, since it can start mid-hour.
4. A migration step fills the hours from the gold rows still stored. The grid's note names the first day it
   covers and no longer mentions Keep history for.
5. The grid then behaves like the other gold figures: deleting rows or `/lh purge` no longer changes it, and
   Forget this character does.

## Farm sessions

1. **Sessions kept per character** goes: the row, its confirm, the cap, and the chat line about a full list.
   The migration removes the stored `farmKeep`.
2. A saved session that ended before the **Keep history for** cutoff loses its log and its kill list, and is
   marked as trimmed. Everything else stays: name, times, zones, items, money, currencies, costs, activity
   and totals. The list, Summary, Items, Costs, both stars, Farm Insights and their exports read only those.
3. It runs where the loot rows are pruned: once per login, and when a shorter retention is confirmed.
   **Always** trims nothing. The open session is never touched.
4. In a trimmed session's Details, the Log and Kills tabs stay and say: "Cleared after 30 days (Keep history
   for). The session's totals are kept."
5. The retention confirm also counts the farm sessions that would lose detail, and asks when only those would.
6. Deleting a session by hand works as before.

## Settings text

- **Keep history for**: also says it clears the Log and Kills detail of older farm sessions, and that gold
  and session totals are always kept.
- **Keep Timeline history for**: says it covers items and currencies, and that gold is always kept.

## Upgrade

- The first login on the new version trims sessions older than the current retention without asking, as the
  loot prune does. Setting Keep history for to Always before updating keeps that detail.
- `/lh set settings.farm.keep` stops existing.

## Checks

- Tests first: gold older than both cutoffs survives a prune while item days go; the grid from the summary
  equals the grid from the rows; a trimmed session gives the same list row, Insights and stars as before; the
  confirm counts sessions; the migration is safe to run twice; both clients.
- The login prune stays inside its performance budget with several hundred saved sessions.
- Smoke rows for each settings text, a trimmed session's Details, and gold All time after a prune.
- README, `farm.md`, `schema.md`, `data-flow.md`, `browser.md`, `settings-panel.md` and `profiles.md` follow.

## My calls

- Gold summaries have no setting of their own: they are small, and a setting would bring the problem back.
- `/lh purge` keeps clearing loot rows only.
