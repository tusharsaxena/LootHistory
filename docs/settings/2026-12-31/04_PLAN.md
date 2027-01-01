Status: closed
Lenses: coverage, layout, words

# Settings review plan: Ka0s Loot History, 2026-12-31

## Rulings

The questions are in `docs/pre-release-checklist/attempt.json` under the `settings` step. The owner answered all of them on 2026-12-31: every recommendation as shown, and D-20 left for a later release.

| Decision | Question id | Recommended | Ruling |
|---|---|---|---|
| D-1, Capture's words | `SETTINGS:words:General/Capture` | fix | fix (2026-12-31) |
| D-2, AH price's words | `SETTINGS:words:General/AH price` | fix | fix (2026-12-31) |
| D-3, Interface's words | `SETTINGS:words:General/Interface` | fix | fix (2026-12-31) |
| D-4, History's words | `SETTINGS:words:General/History` | fix | fix (2026-12-31) |
| D-5, the Tooltip page's General words | `SETTINGS:words:Tooltip/General` | fix | fix (2026-12-31) |
| D-6, the Tooltip page's Containers words | `SETTINGS:words:Tooltip/Containers` | fix | fix (2026-12-31) |
| D-7, the Toasts page's General words | `SETTINGS:words:Toasts/General` | fix | fix (2026-12-31) |
| D-8, the Toasts page's Style words | `SETTINGS:words:Toasts/Style` | fix | fix (2026-12-31) |
| D-9, the Toasts page's Motion words | `SETTINGS:words:Toasts/Motion` | fix | fix (2026-12-31) |
| D-10, the Toasts page's Countdown words | `SETTINGS:words:Toasts/Countdown` | fix | fix (2026-12-31) |
| D-11, the Toasts page's Behavior words | `SETTINGS:words:Toasts/Behavior` | fix | fix (2026-12-31) |
| D-12, the Farm page's General words | `SETTINGS:words:Farm/General` | fix | fix (2026-12-31) |
| D-13, the Farm page's Auto start words | `SETTINGS:words:Farm/Auto start` | fix | fix (2026-12-31) |
| D-14, the Farm page's Activity words and length | `SETTINGS:words:Farm/Activity` | fix | fix (2026-12-31) |
| D-15, a date and a time format | `SETTINGS:gap:core/Util.lua:date-and-time-format` | build | build (2026-12-31) |
| D-16, the farm panel's own scale, opacity and combat rule | `SETTINGS:gap:modules/FarmPanel.lua:panel-display` | build | build (2026-12-31) |
| D-17, a limit on the holdings list | `SETTINGS:gap:modules/HoldingsTip.lua:maximum-characters` | build | build (2026-12-31) |
| D-18, what the gold tooltip shows | `SETTINGS:gap:modules/GoldTip.lua:contents` | build | build (2026-12-31) |
| D-19, the volume slider the sounds follow | `SETTINGS:gap:core/CompatGain.lua:sound-channel` | build | build (2026-12-31) |
| D-20, a choice of columns | `SETTINGS:gap:modules/BrowserTable.lua:columns` | later | later: not in this release (2026-12-31) |
| D-21, the fixed-by-design register | `SETTINGS:gap:docs/settings-panel.md:fixed-by-design` | fixed | fixed (2026-12-31) |

## Final layout

Every answer follows the proposal, so the target panel in `03_PROPOSAL.md` stands and nothing new has to be asked. No row moves to another page or tab, and no stored path moves.

| Page and tab | Rows by section after the change | New rows |
|---|---|---|
| General > Interface | *History window* 7, *Simulator* 1, *Chat* 1 | *Date format*, *Time format* |
| Tooltip > General | unheaded 1, *Lines* 6, *Display* 3 | *Maximum characters (0 = no limit)* |
| Toasts > Behavior | *Kinds on this feed* 7, *Details* 6, *Highlights and sounds* 9, *On screen* 6 | *Sound channel* |
| Farm > General | *Session* 2, *Farm panel* 7 | *Farm panel scale*, *Farm panel opacity*, *Hide in combat* |
| Farm > Auto start | *Out in the world* 6, *Instances* 6, *Ending* 3, *Notice* 6 | *Sound channel* |
| Farm > Activity | 15 in one list, kept whole by D-14: one box per activity line, read as one block | none |
| Gold > General | *Gold broker* 2, *Gold tooltip* 4 | the four rows of *Gold tooltip* |

Every other tab keeps the counts of `01_INVENTORY.md`. Only Farm > Activity stays past the 12 rows of options-ui-§34.

## Claude's calls

- Every wording finding of a tab is one question, so the owner can keep one tab as it is.
- The farm panel's three rows are one question, and so are the gold tooltip's four, because each group changes one display.
- The geometry, limits and timings are one question with one register draft. None is a choice a player would look for.
- The sound of the farm notice, the zone split and the instance grace are already ruled and are not asked again.
- General's nine tabs stay. The reason is on record in `docs/settings-panel.md`.
- The taste notes and side findings are recorded and not asked.
- The new settings come first, each in its own commit, then the register, then the wording. The wording goes in one commit per page, because the tabs of a page share one row file and one test table.
- A full date that already had its own form (*27 Nov 2026* in the farm windows, *27 Nov 2026* in the Timeline) keeps it while *Date format* is at its default, so nobody sees a change on update. Any other pick writes it in the picked form.

## Ledger

| Decision | Findings | Ruling | Files | Test | Smoke row | Status | Commit |
|---|---|---|---|---|---|---|---|
| D-1 | SR-1 to SR-4 | fix | settings/SchemaGeneral.lua, settings/Panel.lua | test_settings_words | PANEL-38 | done | fd5ebfd1 |
| D-2 | SR-5 | fix | settings/SchemaGeneral.lua | test_settings_words | PANEL-38 | done | fd5ebfd1 |
| D-3 | SR-6 to SR-9 | fix | settings/SchemaGeneral.lua | test_settings_words | PANEL-38 | done | fd5ebfd1 |
| D-4 | SR-10 | fix | settings/SchemaGeneral.lua | test_settings_words | PANEL-38 | done | fd5ebfd1 |
| D-5 | SR-11 to SR-14 | fix | settings/SchemaTooltip.lua, settings/PanelTooltip.lua | test_settings_words | TIP-34 | done | 9f7bf9a1 |
| D-6 | SR-15 | fix | settings/SchemaTooltip.lua | test_settings_words | TIP-34 | done | 9f7bf9a1 |
| D-7 | SR-16 to SR-19 | fix | settings/SchemaToasts.lua, settings/PanelToasts.lua, settings/PanelTooltip.lua, settings/PanelFarm.lua, settings/PanelGold.lua | test_settings_words | TOAST-45 | done | 0a6e2958 |
| D-8 | SR-20 and SR-21 | fix | settings/SchemaToasts.lua | test_settings_words | TOAST-45 | done | 0a6e2958 |
| D-9 | SR-22 and SR-23 | fix | settings/SchemaToasts.lua | test_settings_words | TOAST-45 | done | 0a6e2958 |
| D-10 | SR-24 and SR-25 | fix | settings/SchemaToasts.lua | test_settings_words | TOAST-45 | done | 0a6e2958 |
| D-11 | SR-26 to SR-29 | fix | settings/SchemaToasts.lua, modules/ToastLayout.lua | test_settings_words | TOAST-45 | done | 0a6e2958 |
| D-12 | SR-30 and SR-31 | fix | settings/SchemaFarm.lua | test_settings_words | FARM-92 | done | a3b8ef02 |
| D-13 | SR-32 to SR-34 | fix | settings/SchemaFarm.lua | test_settings_words | FARM-92 | done | a3b8ef02 |
| D-14 | SL-1, SR-35 and SR-36 | fix | settings/SchemaFarm.lua, docs/settings-panel.md | test_settings_words | FARM-92 | done | a3b8ef02 |
| D-15 | SC-1 | build | core/Util.lua, core/Constants.lua, settings/SchemaGeneral.lua, defaults/Profile.lua, modules/BrowserTable.lua, modules/BrowserChrome.lua, the farm, Timeline and Insights texts, modules/Export.lua | tests/test_formats.lua, tests/test_profiles.lua | PANEL-37 | done | a4ff3b72 |
| D-16 | SC-2 | build | modules/FarmPanel.lua, modules/BrowserChrome.lua, settings/SchemaFarm.lua, defaults/Profile.lua | tests/test_farm_panel.lua | FARM-91 | done | 394ea557 |
| D-17 | SC-3 | build | modules/HoldingsTip.lua, settings/SchemaTooltip.lua, defaults/Profile.lua | tests/test_holdings_tip.lua | TIP-33 | done | 8c045627 |
| D-18 | SC-4 | build | modules/GoldTip.lua, modules/GoldBroker.lua, settings/SchemaGold.lua, defaults/Profile.lua | tests/test_gold_tip.lua, tests/test_gold_broker.lua, tests/test_panel.lua | GOLD-21 | done | b0c90102 |
| D-19 | SC-5 | build | core/CompatGain.lua, core/CompatFarm.lua, core/Constants.lua, modules/ToastFeed.lua, modules/ToastModel.lua, modules/FarmAuto.lua, modules/FarmAutoNotice.lua, settings/SchemaToasts.lua, settings/SchemaFarm.lua, defaults/Profile.lua | tests/test_toast_feed.lua, tests/test_farm_auto_notice.lua, tests/test_farm_auto_rules.lua | TOAST-44 | done | 1eb2b1ab |
| D-20 | SC-6 | later | | | | later | |
| D-21 | SC-7 to SC-9 | fixed | docs/settings-panel.md | none (documents only) | none | done | 516f53d2 |
