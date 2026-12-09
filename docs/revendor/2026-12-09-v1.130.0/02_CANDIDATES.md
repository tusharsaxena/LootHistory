# Candidates: LibKa0s v1.129.0 -> v1.130.0

Sources, in the spec's order: `git -C ../LibKa0s log --oneline v1.129.0..v1.130.0` (26 commits), the tag's
`CHANGELOG.md` `## v1.130.0` block (LG-01 to LG-13), and the `Since` / *What changed at this version* sections of
`docs/api/Options/version-41.5.48.4.7.2.9.18.3.2.4.22.2.13.7.5.8.8.12.2.1.2.5.2-docs.md` (Options),
`docs/api/Sim/version-8.3.13.6-docs.md` and the corrected `version-7.3.12.5-docs.md` (Sim),
`docs/api/Callout/version-8.1.1.7-docs.md`, `docs/api/WaypointArrow/version-4.3-docs.md` and
`docs/api/testkit/version-73-docs.md`. Cross-checked against the consumer lists of
Ka0sAddonsCommonTasks `docs/2026-12-09-ADDON_POLISH/GAPS.md` that name LootHistory (G-01, G-02, G-05, G-11,
G-15, G-39 by name; G-23, G-29, G-37 by class).

## Class A: reached the addon on the re-vendor alone

- **LG-05, the skin tooltips' location** (OptionsCompose 22, G-47): the composed font, flags and texture rows'
  tooltips now say *the General page > Skin*. This addon composes `FontGroup` (`settings/SchemaToasts.lua:321`)
  and `BarGroup` (`:369`), so the Toasts page picks the words up with no edit; nothing here quotes the old
  words.
- **LG-13, the prose gate's three skipped stores** (kit 73, G-23): `docs/test-sim/` and
  `docs/settings-rework/` are skipped by the kit now. The Documentation map already names both stores and
  `docs/seed-research/` in its out-of-scope sentence (`docs/ARCHITECTURE.md:303-306`), and
  `tests/prose_waivers.lua` carries no `skipDirs` entry to retire. Nothing owed.
- **LG-03, the Test mode row's default** (OptionsComposeMaster 2): the row now declares `default = false`;
  this host's `defaults.testMode = false` (`settings/Schema.lua:142`) already did. The guard test G-11 asks
  for is candidate C5.
- **LG-09, the stray-row report** (OptionsFlow 4): delivered with the copy. The guard that keeps it silent
  is candidate C4.

## Class B: host change required

| # | Candidate | Evidence | Files | Blast radius | Recommendation |
|---|---|---|---|---|---|
| C1 | `O.RefuseInCombat` on every settings-page confirmation's press and `OnAccept` (LG-07, G-37) | Options doc lines 40-46; standard options-ui-§2 *A host confirmation is refused in combat too* (MUST from this re-vendor), anti-pattern #132 | `settings/Panel.lua`, `settings/Slash.lua`, `settings/PanelToasts.lua`, `settings/PanelToastLayout.lua`, `settings/PanelTooltip.lua`, `settings/SchemaFarm.lua`, `settings/Schema.lua`, `settings/PanelToastPresets.lua`, `modules/ToastPresets.lua` | Additive: one refusal at each press and accept; no act moves | **Adopt.** Eleven settings-page confirmations (Purge history, three Clear all, Reset all settings, Reset feed, a toast type's layout reset, Reset tooltip layout, the farm keep trim, the retention prune, Apply preset) carry no combat check at all today; each accept can land mid-pull past the write seam. Fixes a live defect. |
| C2 | Sim step panel `close = "session"` (LG-02, Sim 8) | Sim 8.3.13.6 doc; standard preview-mode *MUST mark the session on screen* (pin when the only strip rides a closable window) | `modules/SimPanel.lua` | Additive: one descriptor field; the idle panel stays closable | **Adopt.** The simulation strip rides the History window and the toast feeds; the window closes mid-session (its close mark, Escape, `/lh`), after which nothing marks a running session if the step panel was closed too. Fixes a live defect. |
| C3 | `docs/simulator.md` H5, H7, H8 (and H10's C.11 ruling) restated to the corrected Sim host contract (LG-01, G-02) | corrected `version-7.3.12.5-docs.md` H5, H7, H8, *Unsaved (C.11, narrowed)*; CHANGELOG LG-01 names this addon | `docs/simulator.md` | Docs only | **Adopt.** Closes a recorded gap (G-02 names LootHistory's rows). |
| C4 | A guard that no settings row draws as a stray under OptionsFlow 4's report (G-39) | CHANGELOG LG-09 *What a consumer owes*; `LibKa0s/OptionsFlow.lua:122-138` | new case in `tests/test_panel.lua` | Tests only | **Adopt.** Closes a recorded gap (G-39: "the report must stay silent"). |
| C5 | The Test mode row's reset guard: set(false) while off does nothing and prints nothing (G-11) | CHANGELOG LG-03 *What a consumer owes*; GAPS G-11 consumer line | `tests/test_browsertable_testmode.lua` | Tests only | **Adopt.** Closes a recorded gap. The *Reset all settings ends test mode* case already exists (`tests/test_browsertable_testmode.lua:154`). |
| C6 | `needs` on the composed groups under a feature switch (LG-04, G-29) | Options doc lines 61-71; options-ui-§21 *Dependent rows* | `settings/SchemaToasts.lua` (the Icon border block under *Show icon*, the Countdown bar block under *Countdown timer bar*, the track color under *Background track*) | Wording only, additive to every emitted tooltip | **Adopt.** The host rows beside each block already end *Needs <label>.*; the composed rows are the ones that do not. Closes a recorded gap. |
| C7 | `O.PageHeader{ layout }` (LG-06) | Options doc, OptionsHeader 2 | none | n/a | **Decline (never).** This addon calls no `PageHeader` and hand-builds no band container. |
| C8 | `O.Section(ctx, label, { parent })` (LG-08) | Options doc, OptionsWidgets 48 | none | n/a | **Decline (never).** Every `O.Section` here draws into the page scroll; no bespoke editor container needs a heading. |
| C9 | Kit 73's `installSecretValue(env)` / `installSecretType(env)` (LG-12) | testkit version-73 doc | `tests/test_collector.lua:941-949`, `tests/test_holdings_tip.lua:365-367` | Tests only, no behavior | **Decline (not now).** Two hand rawset pairs work and are restored; a cosmetic swap, not worth a commit in this run. |

## Class C: whole-module adoption

- **Callout tag (LG-10):** not a Callout host; nothing this addon draws is a call-out. Settled as unadopted.
  The standard's sibling ruling for toasts (preview-mode v2.129.0, a test toast carries the tag in its own text)
  binds this addon's own toast feeds, not a library surface: recorded as a side finding, not a candidate.
- **WaypointArrow `sampleStrip` (LG-11):** not consumed; settled as in earlier bundles.
