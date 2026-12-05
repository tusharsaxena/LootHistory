# Feedback round 6 (#50) Implementation Plan

> **For agentic workers:** execute task by task; each task ends green and committed (`<ID>-50: …`).

**Goal:** History, toasts and the farm window each lock and preview on their own, with the master switches as "all" (F67–F69). The farm window loses its duplicate table, fits its chips and stays full when paused (F70–F72). Toasts get 1 px defaults, a working empty-slot editor, and presets that apply the whole feed (F73–F76).

**Spec:** `docs/superpowers/specs/2026-12-05-50-feedback-round-6-design.md`

**Branch:** `feat/2026-12-05-feedback-50` (Loot History only; no LibKa0s change).

## Global Constraints

- The gate:
  - `lua tests/run.lua`
  - `KA0S_KIT_CLIENT=forever lua tests/run.lua`
  - `~/.claude/dev-copilot/bin/ka0s-bounded luacheck .`
  - `python3 -m pytest -q tools/seeds`

  It passes with 0 failed and luacheck 0/0. The two suites take minutes, so run each with a long timeout.
- No function above CCN 15. Run lizard through `ka0s-bounded`.
- CRLF files stay CRLF. Write edits with Python, normalising and writing CRLF back, or repair after a commit with `rm f && git checkout -- f`.
- Settings writes go through `NS.Schema:Set` / `SetMany`.
- `docs/test-cases.md` is regenerated with `lua tests/run.lua --list > docs/test-cases.md`, and the README badge equals its Total.

## Review Focus

1. **The master lock and its parts.** Unticking the master unlocks the toasts too. A toast feed unlocked alone unticks the master. Combat re-locking the toasts re-ticks it when the other two are locked.
2. **Migration v21.** A stored `settings.locked = true` leaves History and farm both locked. A fresh profile has both unlocked. `/lh get settings.locked` reads the computed value.
3. **Test mode.** Turning on `/lh history test`, then the master, then `/lh farm test` off leaves the master box unticked and the other parts on. Combat ends them all.
4. **The paused full view.** Running → paused → resume keeps the same height and the action row's edges. A minimized panel stays minimized across a pause.
5. **A preset's reset.** It covers layouts, style and colors. The preview's restore puts back a customized feed exactly, including its layouts. Forever still masks appearance.

## Status ledger (the resume checkpoint)

| Task | What | Status | Commits |
|---|---|---|---|
| R0 | Spec, plan, issue #50 | done | `R0-50: Feedback round 6 spec and plan` |
| K1 | Independent locks, master lock-all row, v21, the `history` verb's lock half, launcher and marks (F67, F69) | done | `K1-50: Independent locks, Lock frame as lock all, schema v21 and the history verb's lock half`, `K1b-50: Review fixes: options-ui-§15 register row, Lock frame notes, B.LockExtra removed` |
| K2 | Independent test mode, the master test-all act, the `history` verb's test half (F68, F69) | done | `K2-50: Independent test mode, Test mode as test all and the history verb's test half`, `K2b-50: Review fixes: /lh toast test toggles the toast part, any part excludes the simulator, diagnostics names the parts` |
| W1 | Farm panel: Gold per hour gone, chips 2×2, paused full view (F70–F72) | done | `W1-50: Farm panel drops Gold per hour, chips two rows of two, paused keeps the full view`, `W1b-50: Review fixes: FARM-14 names the paused four-button row and joins the amended list` |
| T1 | Toast defaults gap 1 and bar 1; the empty slot's editor (F73–F75) | done | `T1-50: Toast gap and countdown default to 1 px, an empty slot's editor drawn in full`, `T1b-50: Review fixes: TOAST-14 names height 2 as the pre-#50 default` |
| T2 | Presets reset the whole feed; wording; the tab path's persistence test (F76) | done | `T2-50: A toast preset resets each feed whole, look and layouts included, and its preview restores them exactly`, `T2b-50: Review fixes: Match holds a feed the preset turns off to enabled alone` |
| R1 | Whole-branch review, fixes, docs ripple, badge, push, report | done | `R1-50: Review fixes: slash surface, HIST-50/51 on the split locks, README test mode for every part, the paused hint's fit asserted` |
| R2 | After the owner's go-ahead: merge, close #50, delete the branch | done | merged 2026-12-05 on the owner's go-ahead |

## Tasks

- **K1.**
  - Files: `settings/Schema.lua` (the `settings.locked` row computed, `TARGETS.history`, the `history` verb), `modules/Browser.lua` (`B:IsLocked` reads History's own lock), `modules/Export.lua`, `modules/FarmPanel.lua` (`FP.IsLocked` and `lockFace` drop the master), `modules/FarmDetails.lua` (follows `FP.IsLocked`), `core/LauncherSetup.lua` (Locked → the master), `core/Database.lua` (v21), `defaults/Profile.lua`, `modules/Diagnostics.lua`, locales.
  - Tests:
    - each lock alone;
    - the master's read over the eight combinations, with the toast unlock state included;
    - the master's set reaching all three;
    - v21 from true and from unset;
    - `/lh history lock`, `/lh lock history`, the usage lines, and the disabled refusal.
- **K2.**
  - Files: `modules/BrowserTable.lua` (`SetTestMode` becomes the history part; a master act fans out to all four), `settings/Schema.lua` (`state.testMode` reads all-on; `TARGETS.history.test`; the bare `test`), `core/LauncherSetup.lua`, `modules/HoldingsTip.lua` if needed, and the windows' strips.
  - Tests:
    - each part alone;
    - the master read and its toggle;
    - the combat end of every part;
    - the combat refusal;
    - `/lh history test` and `/lh test history`.
- **W1.**
  - Files: `modules/FarmPanel.lua` (remove `goldTable` and its rows; `ViewFor` paused draws full; the paused buttons), `modules/FarmHud.lua` (`layoutChips` 2×2, `FH.HEIGHT`), and `modules/FarmDetails.lua` only if it draws a Gold per hour block.
  - Tests:
    - no Gold per hour table in any view;
    - the chips' four frames: widths equal to the boxes above, two rows, 22 px;
    - paused draws the tables with Resume · Finish · Details · Sessions on the 12 px edges;
    - minimized survives a pause.
  - Smoke FARM rows.
- **T1.**
  - Files: `defaults/Profile.lua` (`gap = 1`, `barHeight = 1`) and `settings/PanelToastLayout.lua` (the empty slot's draw path).
  - Tests:
    - the defaults;
    - the Layout tab with an empty slot renders the Add element row and Copy/reset;
    - the Advanced preset still equals the defaults.
- **T2.**
  - Files: `defaults/ToastPresets.lua` (`Fields` builds each feed from its own defaults, then the preset), `modules/ToastPresets.lua` (`Snapshot`/`Restore` over whole feeds; one `SetMany`), `settings/PanelToastPresets.lua`, `settings/ToastPresetPicker.lua`, the confirm, and locales.
  - Tests:
    - a customized feed (gap, colors, an emptied layout slot) is reset by Apply;
    - the preview restore puts the customization back exactly;
    - one SETTINGS_CHANGED;
    - the tab path: pick, Apply, confirm, leave the tab, close the panel, and the values persist.
