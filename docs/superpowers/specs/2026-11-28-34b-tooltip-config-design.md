# M5 design: holdings tooltip follow-ups (#34b)

Plan: `docs/superpowers/plans/2026-11-27-tooltip-toasts-farm.md` (decisions D28-D36, rows M5.0-M5.4;
the old whole-run review row moves to M6). Builds on M1 (`2026-11-27-34-tooltip-holdings-design.md`)
and lands after M4 on branch `feat/2026-11-28-34b-tooltip-config`, based on the farm-mode branch.
Mockups: `docs/superpowers/specs/2026-11-28-tooltip-icon-options.html` (round 1) and
`2026-11-28-tooltip-icon-options-2.html` (round 2, WoW icons). The owner chose from round 2.

## 1. Owner decisions (2026-11-28)

| ID | Decision |
|---|---|
| D28 | Key binding **Open in Loot History** (default `CTRL-ALT-L`). With an item tooltip up, it opens the History window on the Holdings tab with that item selected: searched by name and its row expanded. With no item tooltip up, it opens the Holdings tab as it was. It can be rebound under Key Bindings → Ka0s Loot History. A hint line at the foot of the block ("Ctrl-Alt-L: open in Loot History", showing the binding's live key text, or nothing when unbound) is a setting, on by default. |
| D29 | Container marks become Blizzard item icons (full color, not skin-tinted). Defaults: bags `Interface\Icons\INV_Misc_Bag_10_Blue`, equipped `INV_Chest_Leather_09`, bank `INV_Box_02`, Warband bank `Achievement_GuildPerk_MobileBanking` (Retail only, as the container is), mail `INV_Letter_15`, auctions `INV_Hammer_05`. Default icon size **12 px**. They replace the game-icons marks (`gi:knapsack` and the rest), which leave the `LibKa0s icons:` declaration and are pruned unless another surface still uses them. Icons are drawn with the standard trimmed texcoords (0.07-0.93) so the item border does not show. |
| D30 | Default layout is **one line per holder** (today's shape, plus the Total line). |
| D31 | The age text (`1d`) is **off by default**. A setting, *Show the age of old counts*, turns it on. On: the stale container's count turns `gtip.muted` with a small age after it, and the separate faded icon at the line's end is gone in every mode. Off: an old count draws like any other count. |
| D32 | Everything is configurable, the choices above being the defaults: per container shown/hidden, the order of the containers, each container's icon (picked with LibKa0s-IconBrowser-1.0, as Quick Comms does), icon size, layout, age, the Total line, the hint line. |
| D34 | A **separator line** above the "Ka0s Loot History" header, as Item Search draws above its own (`../ItemSearch/modules/ItemSearchTip.lua`, the separator section and `paintRule`): one blank spacer line with a one-physical-pixel hairline across its middle, inset from each edge, anchored (never measured) so the client's ~5 rebuilds a second neither blink it nor leave a ghost, claimed per block and released on the next frame when no block claims it. Tinted a new owner token `lh.tipRule` (follow the same role Item Search's `is.tipRule` follows). Setting *Separator line*, on by default. Port Item Search's mechanism, do not re-invent it. Two addons now carry it: record it as a LibKa0s-Tooltip-1.0 promotion candidate (library-stack-§7) for the run's LibKa0s follow-up issue; do not promote in this run. |
| D35 | The "Ka0s Loot History" header line draws **2 px larger** than the tooltip's body text. The header line's left FontString gets the tooltip text font at its own size + `headerSizeOffset` (default 2, setting range 0..6). Tooltip lines are pooled and reused by the client, so the change is undone when the line is released: restore the line's font object (`GameTooltipText` / the line's original) on the tooltip's clear and before the block claims a different line, the same claim/release lifecycle as the D34 separator. Never touch a forbidden tooltip; the replay path (memo repaint) re-applies it. Tests: the header line is larger with the default, back to the original font after a clear, and unchanged with offset 0. |
| D36 | **Toast hover shows the gain's tooltip** (owner, 2026-11-28; supersedes the "item tooltips on toast hover" exclusion in the M3 spec, 1.2 and its section 772 note). Hovering anywhere on a toast row (icon or body) keeps the toast open, which the existing Pin setting already does (`motion.pin`, default on; the whole feed holds while hovered), and shows the gain's tooltip anchored beside the row, the side away from the screen edge. ToastFeed passes the Feed's `onEnter`/`onLeave` (`libs/LibKa0s/FeedInput.lua:123-138`; no LibKa0s change). By kind: item = `SetHyperlink(link)` (so the holdings block, D28's hint and the separator appear too), currency = the currency link or `SetCurrencyByID` through Compat, reputation = faction name and standing, appearance = the source item's link when known; gold, XP and skill-up have none, so nothing shows. A new per-feed setting "Show tooltip on hover" (default on) on the Toasts page. Never in combat when click-through is on (rows take no mouse then); hide on leave, on drop of a hovered row, and on disable. Both clients; tests: the host callbacks are passed, each kind picks the right call, no tooltip for gold, hide on leave and on drop, the setting off shows none. Smoke: hover an item toast, the toast holds and the item tooltip with its holdings shows. If in-game the hover does not hold the toast with Pin on, that is an M3 bug, fixed here. |
| D33 | The tooltip settings move to a **settings page of their own, "Tooltip"**, beside Toasts and Farm. This supersedes D23 for #34: the Interface tab's "Holdings in tooltips" subgroup goes, and its five rows move to the new page unchanged in path and meaning. |

## 2. Settings (D32, D33)

New page `Tooltip` (`settings/SchemaTooltip.lua`, `settings/PanelTooltip.lua`), registered in the
P:Register order after Interface's former position and before Toasts. It is a page of its own, not a
tab on General, so General's tab count drops by nothing (the subgroup was rows, not a tab).

Existing rows (paths unchanged, so no migration): `settings.tooltip.enabled`, `.containers`
(now "Show the per-container breakdown"), `.warband`, `.totalMin2`, `.modifier`.

New defaults under `settings.tooltip` (`defaults/Profile.lua`):

```lua
segments  = { "bags", "equipped", "bank", "tabs", "mail", "auctions" }, -- order (D32)
hidden    = {},            -- container -> true when hidden
icons     = {},            -- container -> stored icon (texture id or path); absent = the D29 default
iconSize  = 12,            -- 8..24
layout    = "line",        -- "line" | "split" | "key" | "lineTotal"  (mockup round 2 layouts 1-4)
showAge   = false,         -- D31
showTotal = true,          -- the Total line (still subject to totalMin2)
showHint  = true,          -- D28 hint line
```

`segments` is an ordered array of container keys (schema-§ ordered-array shape, the same shape the
modifier enum uses). A saved order missing a key (a client gaining a container) appends it; an
unknown key is dropped on read (`Holdings:SegmentOrder()`, pure, tested). `tabs` is drawn only where
`C.FEATURE.warbandBank`; on WoW Forever the list shows it disabled with the reason, not hidden, so
the order is the same profile on both clients.

### 2.1 The segment editor (ReorderList, PanelAuction precedent)

A LibKa0s-Widgets-1.0 `ReorderList` (through `NS.MakeReorderList`, `core/WidgetsSetup.lua:201`),
one row per container, each row a real frame like `settings/PanelAuction.lua`'s:

`[≡ handle] [checkbox shown] [icon button, 12-24 px preview] [name] [reset icon]`

- Drag the handle to reorder; `onMove(from, to)` writes `settings.tooltip.segments` through
  Schema:Set (one write, one SETTINGS_CHANGED).
- The checkbox writes `hidden[c]` (stored inverted so a new container defaults to shown).
- The icon button opens the icon browser (2.2); the reset mark (`reset` icon, already declared)
  restores that container's D29 default and is disabled while the default is in use.
- A row's tooltip names the container and where it is counted.

### 2.2 The icon picker (LibKa0s-IconBrowser-1.0)

Adopted through a new seam `core/IconBrowserSetup.lua` (silent `LibStub(..., true)`, degrade per its
API doc's stub table: no browser → the icon button is disabled with a tooltip saying why). This is
the eleventh adopted major: `tests/test_libka0s.lua` "ten" becomes "eleven", and the seam joins the
silent-flag paths. One browser instance (`IB:New{ owner = addonName, helpers = <Options instance> }`),
opened with `Browser:Open{ ... }` from the row's icon button, showing the **Game icons** tab first
(the macro item icons, `MacroIcons("items")`, then spells); the markers and glyphs tabs stay
available. `Choose` stores the pick in `icons[c]`; `Cancel` stores nothing. The browser is a
companion window of the settings page (IconBrowser 1.3.2): no settings mark of its own. Color tint
is not offered for these marks (full-color art, D29): the browser's Icon color swatch is hidden or
ignored for this host; a glyph pick (white art) is drawn untinted (white) and that is documented.

### 2.3 Other rows

| Row | Widget | Default |
|---|---|---|
| Icon size | Slider 8-24, step 1 | 12 |
| Layout | Dropdown: One line per holder · Total, breakdown underneath · One line plus a key row · Per-holder total at the end | One line per holder |
| Show the age of old counts | CheckBox | off |
| Show the Total line | CheckBox | on |
| Show the "open in Loot History" hint | CheckBox | on |
| Separator line | CheckBox | on |
| Header text size | Slider +0..+6 px over the body text | +2 |
| Reset tooltip layout | Button, confirm | restores segments, hidden, icons, iconSize, layout |

Dependent rows grey out under `enabled = false` and, for the segment editor, icon size and layout,
under `containers = false` (options-ui dependent rows).

## 3. The tooltip block (`modules/HoldingsTip.lua`)

- `ORDER` becomes the live, filtered order: `Holdings:SegmentOrder()` minus hidden minus
  containers the client lacks, rebuilt on SETTINGS_CHANGED "tooltip" (it already rebuilds the icon
  memo there).
- The icon memo builds `|T<icon>:<size>:<size>:0:0:64:64:4:60:4:60|t` markup (trimmed texcoords)
  per container, no vertex tint. A stored icon that resolves to nothing falls back to the D29 default,
  then `C.TIP_ICON_FALLBACK`.
- `staleText` and the trailing faded icon go. With `showAge` on, the stale container's count is drawn
  `gtip.muted` with the age after it (`HoldingsTab.FormatAge`), in the count column; off, nothing.
  The tally keeps computing staleAt (the Holdings tab still uses it).
- Layouts: `line` (today), `split` (holder + total on the line, breakdown on an indented second line
  at icon size - 2), `key` (line, plus one dim key line naming the icons in use), `lineTotal` (line,
  plus "= n" in `gtip.value` per holder). The memo/replay path (`HT` repaints without re-composing)
  keys on layout, size and order too.
- The hint line (D28): `GetBindingKey("LOOTHISTORY_OPEN_ITEM")` read once per memo build, formatted
  with the client's `GetBindingText`, drawn `gtip.muted`; absent when unbound or `showHint` off.

## 4. The key binding (D28)

- `Bindings.xml`: `<Binding name="LOOTHISTORY_OPEN_ITEM" default="CTRL-ALT-L" category="BINDING_HEADER_LOOTHISTORY">LootHistory_OpenItem()</Binding>`
  (or the M4.5 `runVerb` shape if that is the house form; follow M4.5's Bindings.xml work), its label
  in the locale (`BINDING_NAME_LOOTHISTORY_OPEN_ITEM`), and an `NS.BINDINGS` row.
- Handler: read the item from the tooltip that is shown (GameTooltip, then ItemRefTooltip,
  then the shopping tooltips) through the M1 Compat id readers (secret-safe; a secret or missing id
  falls back to "open the Holdings tab as it was"). Then `B:Show()`, `B:SelectTab("Holdings")`, set the
  search to the item's name, and expand that item's row (`HoldingsTab:Toggle(key)` when collapsed).
  A new `B:ShowHolding(itemID)` in `modules/BrowserViews.lua` beside `ShowTimeline`/`ShowGain`.
- In combat: the History window is not protected, so it opens; nothing is touched while a
  Blizzard tooltip is forbidden. Disabled state: the binding prints the disabled notice
  (slash-commands-§7), like the other bindings.
- Check `CTRL-ALT-L` against the default binding set on both clients; if taken, report it (do not
  silently change the default).

## 5. Standards notes (flag, do not deviate)

- skinning: the marks are art, not typed colors, so no owner token is needed; record it in the
  Tooltip page's design notes. The muted count uses `gtip.muted`.
- library-stack-§7: IconBrowser is a new adopted major (census row in ARCHITECTURE).
- library-stack icon declaration: drop the six `gi:` marks if nothing else uses them; README's
  Game-icons credit goes with them if no game-icons art is left.
- options-ui: a new page, ≤ 8 tabs; row wording per options-ui; the Reset confirm.
- events-frames-taint: the binding never touches a forbidden tooltip.

## 6. Tasks

| Task | Contents |
|---|---|
| M5.0 | Toast hover tooltip D36: `onEnter`/`onLeave` in `modules/ToastFeed.lua`, the per-kind tooltip picker in ToastContent, the per-feed "Show tooltip on hover" row (schema + Toasts page), tests, smoke row TST-xx. Independent of the tooltip page; runs first. |
| M5.1 | Key binding D28: Bindings.xml + label + NS.BINDINGS, `B:ShowHolding`, the tooltip item read, the hint line (behind `showHint`), tests (test_keybinding, test_browser, test_holdings_tip), smoke rows. |
| M5.2 | Tooltip page D33: move the five rows to `settings/SchemaTooltip.lua` + `settings/PanelTooltip.lua`, the new defaults, icon size / layout / age / total / hint rows, Reset, D29 icons + D31 age + layouts in HoldingsTip, `Holdings:SegmentOrder`, icon declaration prune + README credit, tests (test_schema, test_panel, test_holdings_tip, test_profiles). |
| M5.3 | Segment editor + icon picker D32: ReorderList rows (PanelAuction precedent), `core/IconBrowserSetup.lua` seam (eleventh major), browser wiring, per-row reset, disabled-state, tests (test_libka0s, test_panel_tooltip). |
| M5.3b | Header size D35 and separator line D34: the spacer + anchored hairline ported from Item Search, `lh.tipRule` token (SkinSetup + skin_values row), the setting, both clients, tests (rebuild claim/release, the setting off draws no spacer). |
| M5.4 | Docs (ARCHITECTURE: module map, adopted majors, settings pages, key bindings, Documentation map; settings-panel, schema, smoke-tests TIP-10..; test-cases regen; README features + badge), then the lead's review pass, fixes, push. |
