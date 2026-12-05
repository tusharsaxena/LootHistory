# Toasts > Presets tab (2026-12-05, issue #47)

The owner's feedback of 2026-12-05, with screenshots, and the owner's answers the same day. It
supersedes #46 F63's settings half, the "Presets (all feeds)" row at the end of the Toasts page's
General tab.

## Intent

Presets should be easy to find, and as easy to try out as they are in Ka0s Aura Master. A player
should be able to see a preset on screen before keeping it.

## Decisions

| ID | Area | Decision |
|---|---|---|
| P1 | Tab | The Toasts page gets a **Presets** tab, **second, right after General**. The General tab loses its "Presets (all feeds)" row. The tab is modelled on Aura Master's General > Presets tab (`AuraMaster/settings/GeneralPresets.lua`). |
| P2 | Contents, top to bottom | An intro line: a preset is a ready-made set of toast feeds, saying where each feed sits and what it shows, and applying one changes all three feeds in this profile while their look (style, motion, layout) is kept. The **Preset** dropdown ("Name - N feeds"). A status line. A **What it sets** section with one line per feed the preset turns on: feed name, its kinds, its position and its toast count, plus "Off" lines for feeds it turns off. Then **Apply preset…** and **Stop preview** as a button pair. Aura Master's Style dropdown and When applied section have no counterpart here and are left out. |
| P3 | Preview | Picking a preset **previews it on screen**: the first pick snapshots the feeds (`NS.ToastPresets.Snapshot`) and records the test mode and lock found, writes the preset and turns toast test mode on, so the real feeds show samples where they will sit. A later pick swaps the preview without a new snapshot. **Apply preset…** raises the #46 confirm; **Accept keeps the preset, drops the snapshot, turns test mode off and locks every feed** (the picker's Apply does the same); **Cancel leaves the preview up**. **Stop preview**, **leaving the tab** and **closing Settings** restore the snapshot and put back the test mode and lock found. The other routes **copy the picker's existing behaviour exactly**: the restore runs at AceDB OnProfileShutdown (while the old profile is still active, since `Restore` refuses another profile) and at OnDatabaseShutdown (logout, /reload); a profile reset or copy drops the snapshot instead of restoring it; the stand-down restores without unlocking. The status line says "Pick a preset to see it on your screen." with no preview up, and "Previewing X on your screen in test mode. Nothing is saved until Apply; leaving this tab or closing Settings puts your feeds back." while one is up. |
| P4 | Feed banner | The Feed banner (the feed picker and its acts) is **not drawn on the Presets tab**. It returns on every other tab. |
| P5 | One preview at a time | The tab and the first-run / on-demand picker never both hold a preview. Opening the picker ends the tab's preview with a restore, and the tab ends the picker's the same way. A preset **confirmed from anywhere else** (the slash command) while the tab's preview is up **ends the preview keeping that preset**: the snapshot is dropped and the test mode and lock found are put back (as `NS.ToastPresetPickerAdopt` re-baselines the picker). |

## Approaches considered

- Keep the row on General and add the preview there (rejected: the owner asked for a tab).
- A tab with no preview (rejected by the owner).

## Constraints

- Ka0s WoW Addon Standard. If hiding the banner on one tab, or detecting a tab leave, needs anything
  the vendored LibKa0s does not offer, it is flagged rather than worked around. A LibKa0s change is
  out of scope unless the owner agrees.
- Writes go through `NS.Schema:SetMany`, one SETTINGS_CHANGED per apply, preview or restore.
- Green gate on both clients, luacheck 0/0, the seeds' pytest, and no function above CCN 15.

## Left to the builder

The file split (a new `settings/PanelToastPresets.lua` is expected), how the tab detects a leave
(the page's render sees `ctx.activeTab`; the panel's OnHide), the exact wording, and the docs ripple:
settings-panel.md, smoke-tests.md (PRESET rows), module-map.md, ARCHITECTURE, README, test-cases.md.
