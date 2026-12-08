# Settings rework 2026-12-09: plan and ledger

Phase 2b of `/dev-copilot:wow-settings-rework`, run from [02_PROPOSAL.md](02_PROPOSAL.md) as
[APPROVAL.md](APPROVAL.md) approved it (decision: approve; amendments: none). The proposal, the
inventory and the approval are frozen from approval on; only this ledger moves. Work lands on the
run's branch, `feat/2026-12-09-addon-polish`, not the `feat/<date>-settings-rework` branch the command
names (the addon-polish run's fence: one branch per repo).

## The approved layout

No page, tab or tab name changes and no row changes page. Every schema path, default, stored shape and
Defaults blast radius stays as it was, so nothing migrates and `NS.SCHEMA_VERSION` does not move.

- **Tooltip > General** (D4): the lead switch unheaded, then **Lines** (Show the per-container
  breakdown, Include the Warband, Show the Total line, Show the Total only with 2 or more holders, Show
  the "open in Loot History" hint), then **Display** (Only while holding, Separator line, Header size
  increase). Show the Total line moves up two places to sit beside its rule; Only while holding drops
  `solo` so it pairs with Separator line.
- **Toasts > Behavior** (D1): the six trailing rows (Shown at once, Merge repeats within, Show in combat,
  Click-through in combat, Pin a row while hovered, Show tooltip on hover) gain `subgroup = "On screen"`,
  order kept.
- **Farm > General** (D5): **Session** keeps Pause when AFK, Pause after idle and Sessions kept per
  character; the new **Farm panel** takes Show the panel when a session starts, Lock the farm panel,
  Show in the HUD and the undrawn `panel.minimized`; **Instances** stays.
- **Words**: Toasts > Behavior > Details *Minimum quality* reads **Minimum toast quality** (D3, Q2);
  its *Prices* tooltip names its other-page parent, *Enable AH pricing with a price source ticked (the
  General page > AH price)* (D2, options-ui-§21).

## The owner's answers

- **Q1: yes.** S2's six location strays and S3's three doc drifts are fixed in this change.
- **Q2: yes.** The toast threshold is relabeled *Minimum toast quality*; Capture's row keeps *Minimum
  quality*.
- **Q3: yes.** The layout in sections 2 and 3 is approved.

## Claude's calls

- The subgroup names are constants beside the rows: `ST.LINES_SUBGROUP` / `ST.DISPLAY_SUBGROUP`
  (`settings/SchemaTooltip.lua`), `ST.ON_SCREEN_SUBGROUP` (`settings/SchemaToasts.lua`) and
  `SF.PANEL_SUBGROUP` (`settings/SchemaFarm.lua`), as `SF.SESSION_SUBGROUP` already was.
- S2's chat lines (`modules/BrowserTable.lua`) read *Manage on the General page > Filters > ...*; the
  other four strings take the parenthesized *(the General page > ...)* form the addon already uses.
  `docs/settings-panel.md`'s *General > Keybindings* for the farm bindings got the same fix.
- The smoke doc's TOAST-15 step path now says the alert row is on General (S3); TOAST-4's toast floor
  step reads *Minimum toast quality (Behavior › Details)*; both keep their sign-off state.
- No locale keys move: every changed string is an English literal, and `locales/enUS.lua` lists no
  override for any of them.

## Side findings left alone

- **S1** (options-ui-§4, five sub-pages counting Profiles, no load-on-demand options addon): a standard
  gap, filed for P4 in the run's gaps file. Not acted on.
- **S4** (LibKa0s's flow engine draws a trailing unheaded row under the previous heading silently,
  `libs/LibKa0s/OptionsFlow.lua:107`): a library gap, filed for P4. Not acted on; the fix here does not
  depend on it.

## Ledger

| Step | What | Status | Commit |
|---|---|---|---|
| 1 | Plan: this file | done | see the SR commit |
| 2 | Rows: Tooltip > General subgroups and order, Toasts > Behavior's On screen, Farm > General's Farm panel | done | see the SR commit |
| 3 | Hooks: none moved (the Details `afterSubgroup` hook for Hide sources keeps its anchor) | n/a | none |
| 4 | Duplicates: none | n/a | none |
| 5 | Words: Minimum toast quality, the Prices tail, S2's six strays, the settings files' header comments | done | see the SR commit |
| 6 | Tests: `tests/test_holdings_tip.lua`, `tests/test_farm_offer.lua`, `tests/test_panel_toasts.lua` (three pinning cases with `-- red under:`, one drawn over Behavior's On screen run), the two S2 string pins; `docs/test-cases.md` and the README badge regenerated (3318 to 3321) | done | see the SR commit |
| 7 | Docs: `docs/settings-panel.md`, `docs/schema.md`, `docs/module-map.md`, `docs/farm.md`, `docs/testing.md`; `docs/smoke-tests.md` TIP-6, TOAST-23, FARM-24 rewritten, TOAST-4 and TOAST-15 step paths and the Loot toasts intro updated (S3), a Pending sign-off entry | done | see the SR commit |
| 8 | Gate: luacheck 0/0; `lua tests/run.lua` Retail 3321 passed, 0 failed, 2 skipped; Forever 3300 passed, 0 failed, 23 skipped | done | see the SR commit |
| 9 | Finish: smoke rows owed a new sign-off (TIP-6, TOAST-23, FARM-24); upstream S1 and S4 in the gaps file | done | see the SR commit |
