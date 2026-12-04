# Feedback round 5 (#46) Implementation Plan

> **For agentic workers:** execute task by task; each task ends green and committed (`<ID>-46: …`).

**Goal:** the farm window's chips and buttons line up with its grid (F59, F60), and toast presets ship
with a first-run picker, a slash command and a Settings row (F61–F63).

**Spec:** `docs/superpowers/specs/2026-12-04-46-feedback-round-5-design.md`

**Branch:** `feat/2026-12-04-feedback-46` (Loot History only; no LibKa0s change).

## Global Constraints

- The gate is `lua tests/run.lua`, `KA0S_KIT_CLIENT=forever lua tests/run.lua`,
  `~/.claude/dev-copilot/bin/ka0s-bounded luacheck .` and `python3 -m pytest -q tools/seeds`: 0 failed,
  0/0.
- No function above CCN 15. Run lizard through `ka0s-bounded`.
- CRLF files stay CRLF. Repair after each commit with `rm f && git checkout -- f`.
- Settings writes go through `NS.Schema:SetMany`.

## Review Focus

1. A preset applied while the picker's preview is up, or while test mode is already on, must restore
   cleanly on Not now.
2. Combat at login holds the picker, and the skin picker stays held behind it.
3. A profile switch with the picker up restores into the profile it opened on, not the new one.
4. Expert's Wallet position follows main's `width` and `x`, not a constant.
5. Forever: the appearance kind stays masked, and the picker works there.

## Status ledger (the resume checkpoint)

| Task | What | Status | Commits |
|---|---|---|---|
| R0 | Spec, plan, issue #46 | done | `R0-46: Feedback round 5 spec and plan` |
| H1 | Farm chips fixed-width and taller (F59); action row on the 12 px edges, equal widths (F60) | done | H1-46: Farm chips as four equal fixed cells, 22 px; action row on the 12 px edges |
| H2 | Preset data and apply (F61), migration v20 + `presetPickerSeen`, `/lh toast preset` and the confirm (F63 slash half) | done | H2-46: Toast presets: data, one-batch apply, v20 seen latch and /lh toast preset |
| H3 | The first-run picker (F62): window, preview, latch, skin picker ordering, combat hold, hides | done | H3-46: First-run toast preset picker before the skin picker |
| H4 | The Toasts page's Presets row (F63 settings half); docs ripple | done | H4-46: The Toasts page's Presets row; the round's docs ripple |
| R5 | Whole-branch review, fixes, docs, push, report | done | R5-46: Review fixes: stand-down keeps the feeds locked, an outside apply re-baselines the picker |
| H5 | Gold in g/s/c on every screen; compact form retired; columns widened (F64) | done | H5-46: Gold in g/s/c on every farm screen; compact form retired; money columns fit a full value |
| H6 | Session summary's Details and Close in a centered row above the footer (F65) | done | H6-46: Session summary's Details and Close centered in a row above the footer |
| H7 | Session details window default and minimum width; money columns fit (F66) | done | H7-46: Session details opens 920 px wide, sizes down to 760; every money column fits a full g/s/c value |
| R7 | Review of H5–H7, fixes, push, report | done | R7-46: Review fixes: Session's money columns hold a full signed g/s/c value; the Per hour example matches the toast |
| R6 | After the owner's go-ahead: merge, close #46, delete the branch | done | merged 2026-12-05 on the owner's go-ahead |

## Tasks

- **H1.** Files: `modules/FarmHud.lua` (`layoutChips`, `CHIP_H`, `FH.HEIGHT`) and `modules/FarmPanel.lua`
  (`LayoutButtons`, `BTN_W` becomes computed). Tests: the chips' four widths equal and spanning
  `PAD..W−PAD`, `CHIP_H` 22, the HUD height; buttons at x = 12 with the last ending at W − 12, for 4
  and 2 buttons. Smoke rows in `docs/smoke-tests.md` FARM-*.
- **H2.** `defaults/ToastPresets.lua` (pure data plus `Fields(name, profileFeeds) -> { [fid] = {…} }`),
  `modules/ToastPresets.lua` (`NS.ToastPresets`: `Names()`, `Match(feeds)`, `Apply(name)` through one
  `SetMany`, `Snapshot()`, `Restore(snap)`), the schema row `settings.toasts.presetPickerSeen` (named,
  hidden), migration v20, the slash verb, and the StaticPopup confirm. Tests: each preset's fields;
  Advanced equals defaults; Expert's Wallet x from main's width; one SETTINGS_CHANGED per apply; style
  leaves untouched; v20 sets seen on stored profiles but not on a new one; slash routing and the alias.
- **H3.** `settings/ToastPresetPicker.lua`, following Aura Master's `settings/PresetPicker.lua`
  (`NS.ToastPresetPickerDue`, `MaybeShow…`, `Show…`, `Hide…(r)`, `…Holding`). Wiring in
  `core/LootHistory.lua` (login), `core/SkinSetup.lua` (the skin picker waits), `core/LifecycleSetup.lua`
  (stand-down hide), and the profile events. Tests: due/seen latch; ordering before the skin picker;
  combat hold; preview, restore and apply; the addon's own hides not marking seen; the gear path.
- **H4.** The Presets row on the Toasts page (page-wide, beside `hideAlerts`): a dropdown and an
  "Apply preset…" button through the confirm. Docs: schema.md, settings-panel.md, slash-dispatch.md,
  smoke-tests.md (new PRESET-* rows), farm.md, ARCHITECTURE module map, README, test-cases.md, badge.
- **H5.** `modules/FarmModel.lua` (`GoldCoins`, `RateCoins` lose `compact`; `RateText` becomes
  `CopperText`'s shape), and the callers' column widths: `FarmHud.lua` (box rates), `FarmPanel.lua`
  (Session, Gold per hour), `FarmTab.lua` (Total, Gross/h, the summary rates), `FarmDetails.lua`
  (summary lists, details lists), `ToastContent.lua` (farm rate), `Farm.lua` (finish line). Tests:
  the formatters' new output, each surface's text for a sub-gold and a 1,234g 56s 78c value, and the
  widths fitting at the default and minimum sizes. Docs: farm.md, smoke FARM rows.
- **H6.** `FarmDetails.lua` `buildSummaryBody`/`LayoutSummary`: the buttons parent to the window,
  centered as a pair in a row between the body and the footer; height = body + gap + row + footer.
  Tests: the pair is centered, sits above the footer, and the window grows by the row.
- **H7.** `FarmDetails.lua` `DEFAULT_W`/`MIN_W` and the details lists' money column widths; a stored
  `settings.farm.details.w` below the new minimum is lifted on open. Tests: the minimum, the lift, and
  the money columns' widths fitting a full value.
