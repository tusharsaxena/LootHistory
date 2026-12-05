# Feedback round 6 (2026-12-05, issue #50): independent locks and test mode, farm window trims, toast defaults and presets

This is the owner's feedback of 2026-12-05 (#50), with screenshots, and the owner's answers the same day.
This file records the decisions. Where it disagrees with an earlier round's spec, this file wins.

## Intent

Each part of the addon (the History window, the toasts and the farm window) should lock and preview on its
own, so that moving or testing one never depends on a switch somewhere else. The master switches stay as
the one-click "all of them" acts. The farm window should show each figure once and never cut its words
off. Pausing a session should leave the window as it was. Toasts should start tight (1 px gap, 1 px
countdown). A preset should give the player exactly what it names, whatever they changed before.

## Decisions

| ID | Area | Decision |
|---|---|---|
| F67 | Independent locks | Three locks, each standing alone. **History**: a new stored lock of its own, covering the History window and the export modal. **Farm**: `settings.farm.panel.locked` alone, covering the farm panel and the Session summary and Session details windows; the Lock frame row no longer holds them. **Toasts**: as today (a session-only unlock, re-locked by combat). The Master controls **Lock frame** row (`settings.locked`) becomes **"lock all"**. It stores nothing of its own. It reads ticked only while all three are locked (History locked, farm locked, no toast feed unlocked). Ticking it locks all three; unticking unlocks all three (toasts: the enabled feeds, as `/lh toast unlock`, with no chat line from the checkbox). A bare `/lh lock` or `/lh unlock` is that row's `set`, as today. The launcher's **Locked** entry runs the master. The History window's header lock mark flips History's own lock. The farm lock mark's tip loses its "(Lock frame … still holds it)" clause. **Migration v21**: a stored `settings.locked = true` becomes History locked **and** farm locked (what the player saw), and the stored master value is cleared. |
| F68 | Independent test mode | There are four parts: **history** (the History table and Insights test data), **toast**, **farm** and **tooltip**. Each turns on and off alone. The Master controls **Test mode** box (`state.testMode`) reads ticked only while every part is on. Ticking it turns every part on; unticking turns every part off. A bare `/lh test` is the same toggle: all off when the box is ticked, otherwise all on. Today `BrowserTable:SetTestMode` fans out to toasts and farm; that fan-out moves to the master act, so the history part stands alone. A start in combat is refused, part or all, as today. Combat start ends every part, as today. Each window's test-mode strip follows its own part. The launcher's **Test mode** entry runs the master. |
| F69 | Slash grammar | There is a new `history` verb. `/lh history lock`, `/lh history unlock` and `/lh history test` act on the History part alone, and a bare `/lh history` toggles the History window (as `/lh toggle`). Any other word prints `Usage: /lh history [lock\|unlock\|test]`. `NS.RunTarget`'s table gains `history` for lock, unlock and test, so `/lh lock history`, `/lh unlock history` and `/lh test history` work, and the usage lines list `history \| toast \| farm` (plus `tooltip` for test). `history` is a feature verb, so a disabled addon refuses it. The deviations register's targeted-verb row now reaches `history` too. |
| F70 | Farm: Gold per hour | The **Gold per hour** table is removed from every view of the farm panel. The header boxes already show the per-hour figures, by the Gross/Net toggle. The panel's height shrinks by the table. If the Session summary or Session details windows also draw a Gold per hour block, it goes there too. |
| F71 | Farm: chips | The four chips sit in **two rows of two**: Elapsed and Mobs, then Items and XP. Each chip is as wide as the box above it: column one matches the Vendor value box, column two the Auction value box. Each keeps today's height (`CHIP_H` 22). The rows are one grid `GAP` apart, and `FH.HEIGHT` grows by a row. Text stays centered and still ellipsizes if a value outgrows its chip. The summary's HUD (`opts.chips = false`) is unchanged. |
| F72 | Farm: paused | Pausing no longer collapses the panel. Paused draws the **full view**: the tables, the boxes dimmed as today, and the paused hint kept as one line. Its action row is Resume · Finish · Details · Sessions, running's row with Resume in Pause's place. Minimized stays the player's own choice (`settings.farm.panel.minimized`). Pausing never writes it, and a minimized panel stays minimized when paused. |
| F73 | Toast gap | The default gap between toasts is **1 px** (was 5) on every feed. There is no migration: a profile that set its own gap keeps it. |
| F74 | Countdown height | The default countdown bar height is **1 px** (was 2) on every feed. There is no migration. |
| F75 | Layout: empty slot | Under an empty slot, the Layout tab draws nothing after "This slot is empty. Add an element below.". That is a bug. The slot's editor (the Add element dropdown, the slot's own rows, Copy and reset) is drawn under an empty slot as under a filled one. Root-cause it and pin it with a test. |
| F76 | Presets apply everything | Applying a preset **resets each of the three feeds to that feed's own defaults** (`defaults/Profile.lua`): placement, kinds, style, motion, countdown, layouts and every other per-feed field. It then writes the preset's fields. A feed the preset turns off is reset to its defaults with `enabled = false`. Page-wide toast settings (outside `settings.toasts.feeds.<fid>`) are untouched. It is still one `SetMany`, so one SETTINGS_CHANGED. Expert's Wallet x is built from Loot's width after the reset. The preview's snapshot and restore cover the whole feeds. The confirm, the Presets tab's and the picker's words say a preset replaces the feeds' whole setup, look included. A test drives the reported path: preview a preset on the Presets tab, Apply, confirm, then leave the tab and close Settings. The preset's values, layouts included, are still stored. |

## Approaches considered

- **The master lock.** Lock all (chosen), or the master becomes History's own lock. The owner chose lock all.
- **A preset's reach.** Placement, kinds, layouts and style (chosen), or layouts only, or placement and kinds only as in #46. The owner chose the whole feed.
- **The master test mode.** Every part (chosen), or History only. The owner chose every part.

## Constraints

- Ka0s WoW Addon Standard. A deviation is flagged, never taken silently. A Master controls row that
  stores nothing and reads three parts is new. The review checks it against options-ui-§15 and the
  slash-commands-§8 lock rule, and records a register row if it differs.
- Every write goes through the Schema seam (`NS.Schema:Set` / `SetMany`).
- Green gate on both clients, luacheck 0/0, the seeds' pytest, and no function above CCN 15.
- No LibKa0s change.

## Left to the builder

- The History lock's stored path.
- How the master rows compute their value.
- Whether `BrowserTable` or a new seam owns the master test act.
- The migration's cases.
- The exact usage, confirm and description wording.
- The docs ripple: slash-dispatch.md, schema.md, settings-panel.md, farm.md, smoke-tests.md, test-cases.md, ARCHITECTURE (module map, register), README and the badge.
