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

### Aligned to M4 (2026-11-28)

This spec was first written while M4 (farm mode) was being built. M5.0a checked it against the code at
`e145dc1` (M4.7) and rewrote §2 to §6 to cite real names and lines. The decisions above are unchanged.
What moved:

- **A1. Pages.** M4 added a Farm page. `P:Register` (`settings/Panel.lua:793-843`) now registers
  General, Toasts (`:822-826`), Farm (`:827-831`), then Profiles. "Interface's former position" was
  never a page: Interface is a General tab. Tooltip is registered **after General and before
  Toasts**, so the sidebar reads General | Tooltip | Toasts | Farm | Profiles (§2).
- **A2. Bindings.** M4.5 shipped two farm bindings, so `Bindings.xml` has three lines and `NS.BINDINGS`
  (`core/LauncherSetup.lua:197-203`) three rows. D28 makes four. The house form is a
  `CLICK <Button>:LeftButton` binding on a plain hidden button (`farmButton`,
  `core/LauncherSetup.lua:106-121`), not Lua in the `<Binding>` element (§4).
- **A3. No default key (standards conflict, flagged).** launcher-§6 says `Bindings.xml` **MUST NOT**
  carry a `default` attribute, and the kit's `Kit.assertBindingsXml` (`tests/test_keybinding.lua:41`)
  fails one that does. D28's `CTRL-ALT-L` default cannot ship inside the standard. The binding ships
  **unbound**. D28's hint line already covers this case: it shows the bound key, or nothing while
  unbound. This needs an owner ruling: ratify a deviation row under `launcher-§6`, or change the
  standard upstream. Until then nothing ships with a default key.
  **Ruled 2026-11-29: a deviation.** The owner chose the register row over keeping it unbound or
  changing the standard. `Bindings.xml` gives Open in Loot History, and only it, `default="CTRL-ALT-L"`;
  the row is in `docs/ARCHITECTURE.md` → Documented deviations (`launcher-§6`), and
  `tests/test_keybinding.lua` checks the one default, then runs the kit's check on a copy without it
  (plan task M5.6).
- **A4. Adopted majors.** "The eleventh adopted major" counts the presence test, not what the addon
  uses. `tests/test_libka0s.lua:575` lists ten majors (Core, Media, DebugLog, Slash, Options,
  Widgets, Env, Pool, Item, Feed). The addon resolves twenty through `LibStub` (those ten plus Bus,
  Charts, Compat, Launcher, Lifecycle, Perf, Schema, Sim, Skin, Tooltip). IconBrowser makes the
  test's eleventh entry and the addon's twenty-first major (§2.2).
- **A5. Segment storage.** "The schema-§ ordered-array shape, the same shape the modifier enum uses"
  was wrong. `modifier` is a string Dropdown, and the one ordered array here today,
  `settings.auction.priority`, is a carve-out with a deviation row (`architecture-§5`,
  `docs/ARCHITECTURE.md:881`). `segments`, `hidden` and `icons` are **whole-value schema rows**
  instead (`type = "table"`, `skipRender`, written whole through `Schema:Set`). That is the shape of
  `settings.excludedSources` (`settings/Schema.lua:376`) and of Item Search's `tooltip.order` map row
  (`../ItemSearch/settings/ItemSearchRows.lua:257`). No new deviation row is needed, and the page
  Defaults and `/lh reset` reach all three (§2).
- **A6. Glyphs in the picker.** This addon prunes `libs/LibKa0s/media/icons/` to its declaration line.
  Quick Comms declares `all (icon browser)`; this addon does not. The browser's Glyphs tab lists the
  catalog's paths at the host's folder, so here it would show blank cells. The Glyphs tab, and the
  color swatch that only it carries, is therefore hidden (`hide = { glyphs = true }`). Markers and
  Game icons stay. This also settles D29's "no tint" (§2.2).
- **A7. Game icons first.** `Browser:Open` opens the first tab that owns the stored icon, and the Game
  icons tab owns only texture-id numbers (`libs/LibKa0s/IconBrowserSources.lua:407`). The D29 defaults
  are path strings, so a default would open on Markers with nothing selected. The opener therefore
  calls `SetTab("game")` and `SetFilter("items")` after `Open` when no tab owns the stored icon
  (§2.2).
- **A8. The IconBrowser stub.** Its API doc (`../LibKa0s/docs/api/IconBrowser/version-1.3.2-docs.md`)
  has no stub table. The degraded shape to follow is Quick Comms' `core/IconBrowserSetup.lua`
  (§2.2).
- **A9. Toast hover.** `FeedInput.lua:122-138` is the pointer pair, and only onEnter is a host call
  there (`:128`). onLeave is the kernel's `unhover` (`libs/LibKa0s/Feed.lua:159-164`), reached from
  the row's leave, a drop (`:310-313`), a free (`:197-198`) and click-through (`FeedInput.lua:161`).
  So "hide on drop" and "hide on disable" come from the library's one onLeave per onEnter, and the
  host draws through the existing Compat tooltip helpers (§3.4).
- **A10. Header size precedent.** Item Search's label size is `modules/ItemSearchTipFonts.lua`, not
  the separator code. It restores the font (face, size, flags) **and** the font object, because a
  font set with `SetFont` beats a font object. D35's "restore the line's font object" is followed in
  that fuller form (§3.3).
- **A11. Segment order default.** The `segments` default follows D29's listing (Warband bank fourth).
  Today the block's `ORDER` (`modules/HoldingsTip.lua:36-37`) puts `tabs` last. The default therefore
  moves the Warband bank's mark on Retail. The Holdings tab's own order
  (`modules/HoldingsTab.lua:16-17`) is not touched.

## 2. Settings (D32, D33)

New page `Tooltip`: rows in `settings/SchemaTooltip.lua` (`NS.SchemaTooltip`, `PAGE = "Tooltip"`,
the `settings/SchemaFarm.lua` shape), the builder in `settings/PanelTooltip.lua` (`NS.TooltipPage.Build`,
the `settings/PanelFarm.lua:19-31` shape: `O.CreatePanel` with `pageKey` and a page Defaults button
whose tooltip ends with `O.KEYBINDS_UNCHANGED`, `O.RestoreDefaults`, and `O.RenderTabbedSchema` with the
editor hook).

- **Load order** (`LootHistory.toc`): `settings\SchemaTooltip.lua` goes above `settings\Schema.lua`,
  beside `SchemaToasts`/`SchemaFarm`. `settings\PanelTooltip.lua` goes below `settings\Panel.lua`
  (it reads `NS.Panel` at load, as `PanelToasts.lua:7` does), before `PanelToasts.lua`.
- **Schema splice** (`settings/Schema.lua:664-672`): `NS.SchemaTooltip.Rows()` are appended after
  `ROWS` and before the Toasts rows, so `/lh list` follows the sidebar order. The five rows
  (`:509-541`), their comment (`:504-508`) and `tooltipChanged` (`:291-295`) move to
  `SchemaTooltip.lua`. The header comment's page count (`:36-39`, "There are TWO", already stale
  since Farm) becomes four: General, Tooltip, Toasts, Farm.
- **Registration**: `O.RegisterOptionsPage("Tooltip", "Tooltip", NS.TooltipPage.Build)` in
  `P:Register` between General (`settings/Panel.lua:806-821`) and Toasts (`:822`). The comment at
  `:803` ("FOUR sub-pages") becomes five, and `tests/test_libka0s.lua:632` becomes
  `"General | Tooltip | Toasts | Farm | Profiles"`.
- **`/lh list`**: no change. `groupKey` (`settings/Slash.lua:486-490`) already keys a non-General
  row as `<page> > <group>`, so the rows list as `Tooltip > General` and `Tooltip > Containers`.
- **General's strip** keeps its eight tabs (`settings/Panel.lua:650-685`). Interface keeps its
  *History window* and *Simulator* subgroups (five rows). `docs/settings-panel.md:34,67,74-80,131`
  are updated in M5.4.

**Tabs** (options-ui-§13: every page draws a strip, and every row carries a `group`), within the
eight-tab budget:

| Tab | Rows |
|---|---|
| General | the five moved rows (`enabled`, `containers`, `warband`, `totalMin2`, `modifier`), then Show the Total line, Show the "open in Loot History" hint, Separator line, Header text size |
| Containers | the segment editor (2.1, drawn from the tab's `afterGroup` hook over the three whole-value rows), Icon size, Layout, Show the age of old counts, then Reset tooltip layout closing the tab (the Toasts page's *Reset style to skin* precedent) |

Existing rows (paths unchanged, so no migration): `settings.tooltip.enabled`, `.containers`
(now "Show the per-container breakdown"), `.warband`, `.totalMin2`, `.modifier`.

New defaults under `settings.tooltip` (`defaults/Profile.lua:93`, today
`{ enabled, containers, warband, totalMin2, modifier }`):

```lua
segments    = { "bags", "equipped", "bank", "tabs", "mail", "auctions" }, -- order (D32; A11)
hidden      = {},          -- container -> true when hidden
icons       = {},          -- container -> stored icon (texture id or path); absent = the D29 default
iconSize    = 12,          -- 8..24
layout      = "line",      -- "line" | "split" | "key" | "lineTotal"  (mockup round 2 layouts 1-4)
showAge     = false,       -- D31
showTotal   = true,        -- the Total line (still subject to totalMin2)
showHint    = true,        -- D28 hint line
separator   = true,        -- D34
headerSize  = 2,           -- D35 headerSizeOffset, 0..6
```

`segments`, `hidden` and `icons` are whole-value rows (A5). Each row's default reads
`defaults/Profile.lua`, as every row does (savedvariables-§2), and each row's `validate` refuses a
malformed table. A saved order missing a key (a client gaining a container) appends it, and an unknown
key is dropped on read. That rule is `HoldingsTip.SegmentOrder(stored)` in `modules/HoldingsTip.lua`
(pure, tested; its reader is the block, not the store in `modules/Holdings.lua`). `tabs` is drawn
only where `C.FEATURE.warbandBank` (`core/Constants.lua:27`). On WoW Forever the editor shows its
row disabled with the reason rather than hidden, so one profile keeps the same order on both clients.
Every row's onChange sends `SETTINGS_CHANGED "tooltip"`, which `HoldingsTip:Enable`
(`modules/HoldingsTip.lua:336-344`) already re-reads.

### 2.1 The segment editor (ReorderList, PanelAuction precedent)

A LibKa0s-Widgets-1.0 `ReorderList` through `NS.MakeReorderList` (`core/WidgetsSetup.lua:201-210`;
the handle is the `segment` icon, already declared), one row per container. Each row is a real frame,
as in `settings/PanelAuction.lua` (`:259-270` builds the list, `:379` onward the reusable row slots):

`[handle] [checkbox shown] [icon button, 12-24 px preview] [name] [reset icon]`

- Drag the handle to reorder. `onMove(from, to)` writes `settings.tooltip.segments` whole through
  `Schema:Set`: one write, one SETTINGS_CHANGED.
- The checkbox writes `hidden` whole (stored inverted, so a new container defaults to shown).
- The icon button opens the icon browser (2.2). The reset mark (`reset` icon, already declared)
  restores that container's D29 default, and is disabled while the default is in use.
- A row's tooltip names the container and where it is counted.
- options-ui-§18 applies: cancel the controller at the top of every render, keep rows a uniform
  height, and draw no host row fill or border. Without the library there is no handle and no box
  (the accepted degradation), and the rows still show and hide.

### 2.2 The icon picker (LibKa0s-IconBrowser-1.0)

Adopted through a new seam `core/IconBrowserSetup.lua`, listed in the TOC after
`core\WidgetsSetup.lua`. It follows Quick Comms' 29-line `core/IconBrowserSetup.lua` (A8):
`LibStub("LibKa0s-IconBrowser-1.0", true)`, published as `NS.IconBrowserLib`, or a stub with no `New`.
With no browser, the icon button is disabled and its tooltip says why (`NS.LIBKA0S_MISSING`). Tests:
`tests/test_libka0s.lua:575` lists it as the eleventh presence entry (A4), and its path joins the
silent-flag list (`:603`). If the seam publishes a stub that parity reads, it also gets a
`Kit.setSurfaceSource` row (`tests/run.lua:279`).

There is one browser, built on first use:
`IB:New{ owner = addonName, helpers = NS.Options, title = NS.BRAND, print = NS.Print, schedule = C_Timer.After, copyWindow = NS.CopyWindow, hide = { glyphs = true } }`
(`libs/LibKa0s/IconBrowser.lua:808`). The row's icon button opens it with
`Browser:Open{ icon = stored, onChoose = fn, owner = c, valid = fn }` (`:836`). When no tab owns the
stored icon, the opener then calls `SetTab("game")` and `SetFilter("items")` (A7), so the Game icons
tab shows first. `onChoose(icon)` writes `icons` whole with the pick, and Cancel writes nothing.

Further rules:

- The browser is a companion window of the settings page (IconBrowser 1.3.2,
  `IconBrowserWindow.lua` minor 3), so it has no settings mark of its own. Leaving the page calls
  `Browser:Cancel()`, and the addon's stand-down calls `StandDown()` and `StandUp()`.
- No color tint is offered for these marks, because they are full-color art (D29). The Glyphs tab
  and its swatch are hidden (A6), so `onChoose`'s color is always nil.
- A stored pick is drawn untinted. A texture id and an `Interface\Icons` path both draw in
  `|T...|t` markup.

### 2.3 Other rows

| Row | Tab | Widget | Default |
|---|---|---|---|
| Show the Total line | General | CheckBox | on |
| Show the "open in Loot History" hint | General | CheckBox | on |
| Separator line | General | CheckBox | on |
| Header text size | General | Slider +0..+6 px over the body text | +2 |
| Icon size | Containers | Slider 8-24, step 1 | 12 |
| Layout | Containers | Dropdown: One line per holder · Total, breakdown underneath · One line plus a key row · Per-holder total at the end | One line per holder |
| Show the age of old counts | Containers | CheckBox | off |
| Reset tooltip layout | Containers | Button, confirm | restores segments, hidden, icons, iconSize, layout |

Dependent rows gray out under `enabled = false`. The segment editor, icon size, layout and age also
gray out under `containers = false` (options-ui dependent rows). Every row's tooltip keeps the
existing "Needs Track holdings and losses (General > Capture)" clause, which the moved rows already
carry (`settings/Schema.lua:512-540`).

## 3. The tooltip block (`modules/HoldingsTip.lua`, 355 lines today)

### 3.1 Order, icons, age, layouts (D29-D31)

- **Order.** `ORDER` (`:36-38`) becomes the live, filtered order: `HoldingsTip.SegmentOrder(segments)`
  minus `hidden`, minus the containers the client lacks. It is rebuilt in `HT.RefreshConfig`
  (`:61-70`), which every SETTINGS_CHANGED "tooltip" already reaches. The hot-path `cfg` (`:41`) gains
  the new fields.
- **Icons.** `refreshIcons` (`:103-113`) stops calling `NS.IconMarkup`, which draws catalog names,
  untrimmed when tinted (`core/MediaSetup.lua:127-132`). It builds
  `|T<icon>:<size>:<size>:0:0:64:64:4:60:4:60|t` per container instead (trimmed texcoords, no vertex
  tint). Tint triples no longer key the icon memo, and `HT._mutedIcons` goes. The order of fallbacks
  is: the stored icon, then the D29 default, then `C.TIP_ICON_FALLBACK` (`core/Constants.lua:348`).
  `C.TIP_ICONS` (`:342-346`) becomes the six `Interface\Icons\...` paths of D29.
  `C.TIP_ICON_SIZE` (`:349`) stays as the slider's default source through `defaults/Profile.lua`.
- **Age.** `staleText` (`:176-180`) and the trailing muted icon go, and `holderLine` (`:182-188`)
  changes with them. With `showAge` on, the stale container's count part in `countText`
  (`:158-173`) is drawn `gtip.muted` with `NS.HoldingsTab.FormatAge(r.staleAt, now)`
  (`modules/HoldingsTab.lua:66`) after it. Off, nothing changes. The tally keeps computing
  `staleAt`/`staleContainer`, which the Holdings tab still uses.
- **Layouts.** `line` is today's layout. `split` puts holder and total on the line, with the
  breakdown on an indented second line at icon size - 2. `key` is the line plus one dim key line
  naming the icons in use. `lineTotal` is the line plus "= n" in `gtip.value` per holder. All four
  are built in `buildLines` (`:191-210`).
- **The Total line** (`:205-208`) also needs `showTotal`.
- **Replay memo.** No change is needed for layout, size or order. `memoMatches` (`:230-234`) already
  keys on `cfg.cfgVer`, and every RefreshConfig bumps it.
- **Size.** Keep the file under the 1500-line cap and every function under CCN 15. The separator
  and font code (3.3) may go in a sibling `modules/HoldingsTipPaint.lua`, listed in the TOC after
  `HoldingsTip.lua`.

### 3.2 The hint line (D28)

- The hint goes at the foot of the block, after Total, drawn `gtip.muted`. Its text is
  `L["%s: open in Loot History"]`. The key is
  `GetBindingText(GetBindingKey("CLICK LootHistoryOpenItem:LeftButton"))`, as Item Search writes its
  own hint. There is no hint line while the action is unbound (the default, A3) or while `showHint`
  is off.
- The key is read once per memo build. A rebind does not move `cfgVer`, so HoldingsTip's private
  target `__ev` also registers `UPDATE_BINDINGS` and runs `RefreshConfig` on it. `HT:Disable`
  (`:348-355`) already unregisters all events.

### 3.3 Separator and header size (D34, D35)

- **The spacer.** `buildLines` already writes a blank first line (`:203`) above the header (`:204`).
  D34's hairline hangs across that line. With *Separator line* off, the spacer is not written,
  following Item Search's `head()` (`../ItemSearch/modules/ItemSearchTip.lua:775-785`).
- **Line indexes.** `Compat.AppendTooltipRows` (`core/CompatTooltip.lua:129-145`) answers the
  tooltip's line index of its first appended row (`tt:NumLines() + 1` before the first add), so the
  block can find the spacer's and the header's `<name>TextLeft<n>` font strings without reading any
  line's text.
- **The hairline.** Port Item Search's kept-region and separator code
  (`ItemSearchTip.lua:899-1018`: `keep`/`markStale`/`dropKept`/`snapped`, `onePixel` over
  LibKa0s-Core `__PixelSize`, `paintRule`, `edgeOf`, `anchorRule`, `ruleOf`, `claimRule`). The rule
  is anchored, claimed per block, marked stale on clear and hide, and swept on the next frame. A
  `C.TIP_RULE_INSET` stands in for `C.ITEM_SEARCH.RULE_INSET`. The texture is the client's white
  square, tinted `lh.tipRule`.
- **The token.** `lh.tipRule` is a constant beside `C.TOAST_TOKENS` (`core/Constants.lua:249`). Its
  entry `{ default = { 0.55, 0.46, 0.25, 0.9 }, follow = "divider" }` (Item Search's `is.tipRule`,
  `../ItemSearch/core/SkinSetup.lua:60`) goes in the owner token table at `core/SkinSetup.lua:807-811`
  (today `TOAST_TOKENS`, registered at `:813-819`). A `Kit.skinValues` row (`tests/run.lua:312`)
  is added only if the gate flags it, which it does not for the toast tokens' table today.
- **The header size.** Port `../ItemSearch/modules/ItemSearchTipFonts.lua` for one role (A10). The
  header line's left font string is set to its own size + `headerSize`. The first reading of the
  font (face, size, flags) and the font object is kept per fill. Both are restored on the tooltip's
  OnTooltipCleared and OnHide, through the existing `watch` hooks (`modules/HoldingsTip.lua:268-275`).
  With offset 0 nothing is touched, and neither is a forbidden tooltip (`Compat.TooltipWritable`
  gates it first). The replay path re-applies it because every post call paints again.
- **The promotion note.** This is the second addon to carry the separator. Record it as a
  LibKa0s-Tooltip-1.0 promotion candidate (library-stack-§7) for the run's LibKa0s follow-up issue,
  and do not promote it in this run.

### 3.4 Toast hover (D36; `modules/ToastFeed.lua`, `modules/ToastContent.lua`)

- **Callbacks.** `descriptor(fid)` (`modules/ToastFeed.lua:47-60`) gains `onEnter(row, p, key)` and
  `onLeave(row, p, key)` beside `onClick` (`:55`). Both pass through the Feed's pcall'd `hostCall`
  (`libs/LibKa0s/Feed.lua:151-155`).
- **The per-kind picker.** A pure `TC.HoverTip(p)` in `modules/ToastContent.lua` answers what to
  show:
  - an item: `Compat.ShowItemTooltip(row, p.link)` (`core/Compat.lua:721`), which brings the
    holdings block, the hint and the separator with it;
  - a currency: `Compat.ShowCurrencyTooltip(row, p.id)` (`:730`);
  - a reputation: `Compat.ShowTextTooltip(row, p.name, <standing label>)` (`:757`);
  - an appearance: the item link (`p.link`) when known, else nothing;
  - gold, XP and a skill-up: nothing.

  Placement is the Compat helpers' body placement (`Compat.PlaceTooltip`, `:690`): beside the row's
  group on the side away from the screen edge, never at the cursor.
- **Hide.** onLeave hides `GameTooltip` only while the toast row still owns it
  (`GameTooltip:GetOwner() == row`), so another addon's tooltip is never hidden. The library sends
  that onLeave on a leave, on a drop (`Feed.lua:310-313`), on a free, so also on `Toasts:Disable`'s
  `feed:Clear()` (`ToastFeed.lua:324-338`), and on click-through on (A9).
- **Combat.** With click-through on, rows take no mouse in combat (`ToastFeed.lua:220-231`), so
  no tooltip opens.
- **The setting.** A new per-feed row `settings.toasts.feeds.<fid>.hoverTip`, "Show tooltip on
  hover", default on. It goes on the Behavior tab after `pin` (`settings/SchemaToasts.lua:295-307`).
  Its default sits in the feed template (`defaults/Profile.lua:33`), and the flat snapshot
  `M.Config` (`modules/ToastModel.lua:61`, read through `:66`) reads it. Pin itself (`motion.pin`, default on) is
  unchanged.

## 4. The key binding (D28)

- **`Bindings.xml`**: a fourth line,
  `<Binding name="CLICK LootHistoryOpenItem:LeftButton" category="BINDING_HEADER_LOOTHISTORY"/>`. It
  has no `default` attribute (launcher-§6; A3) and no Lua in the element. The button name
  `LootHistoryOpenItem` is permanent.
- **`core/LauncherSetup.lua`**: a plain, hidden, non-secure button of that name, made like
  `farmButton` (`:106-121`) above the degraded exit (`:205`), registered `AnyDown`. Its click asks
  `NS.RefusalLine()` first, so the disabled notice and the perf-hold line work as they do for the
  other three (slash-commands-§7). Its label is
  `rawset(_G, "BINDING_NAME_CLICK LootHistoryOpenItem:LeftButton", NS.L["Open in Loot History"])`
  (`:189-192`, a verb phrase, launcher-§6). It gets a fourth `NS.BINDINGS` row with its tooltip
  (`:197-203`), so the General page's Keybindings tab (`settings/Panel.lua:678-685`) draws four rows.
  `tests/test_keybinding.lua:48,65` change from three to four.
- **Handler.** Read the item from the shown tooltip: GameTooltip, then ItemRefTooltip, then the
  shopping tooltips. A new secret-safe reader `Compat.ShownTooltipItemID(tt)` in
  `core/CompatTooltip.lua` does this. The M1 readers (`Compat.TooltipItemID(data)`, `:77`) take a
  post call's `data`, so the new reader feeds them the tooltip's own data where the client has it,
  else its item link. A secret or missing id falls back to opening the Holdings tab as it was.
- **`B:ShowHolding(itemID)`** goes in `modules/BrowserViews.lua` beside `ShowTimeline` (`:297-304`)
  and `ShowGain` (`:309-318`), in their shape. It runs `self:Show()` (`modules/Browser.lua:889`;
  that already refuses while stood down or hidden by visibility), then
  `self:SelectTab("Holdings")` (`:299`). When `B:ActiveTab() == "Holdings"` it runs
  `self:SetSearchText(name)` (`modules/BrowserFilterBar.lua:132`), with the name from
  `NS.Holdings:Describe("i:" .. id)`. Then it opens the item's row: it sets
  `NS.HoldingsTab.expanded[expandKey] = true` and runs `Refresh()`, not `Toggle`
  (`modules/HoldingsTab.lua:571-574`), because Toggle would close a row that is already open. Under
  a holder group mode the expand key carries the holder (`:228`), so every copy's row is opened.
- **Combat.** The History window is not protected, so it opens in combat. Nothing is touched while
  a Blizzard tooltip is forbidden.
- **The default key.** The old step "check `CTRL-ALT-L` against the default binding set" is gone:
  there is no default key (A3).

## 5. Standards notes (flag, do not deviate)

- **launcher-§6**: the binding has no default key, which is the open owner question in A3, and it is
  a `CLICK` button with no Lua in `Bindings.xml`.
- **skinning**: the marks are art, not typed colors, so they need no owner token; record that in
  the Tooltip page's design notes. The muted count uses `gtip.muted`. The rule is the owner token
  `lh.tipRule`, with a `follow`.
- **library-stack-§7**: IconBrowser is a newly adopted major (the ARCHITECTURE census and A4). The
  separator is a promotion candidate, recorded and not promoted.
- **library-stack, the icon declaration**: drop the six `gi:` marks (`gi:bank`, `gi:chest-armor`,
  `gi:envelope`, `gi:gavel`, `gi:knapsack`, `gi:locked-chest`; `core/Constants.lua:342-346` is their
  only user). Prune `game-icons/` with the tag extract's `tools/prune-icons.lua`, and drop README's
  Game-icons credit (`README.md:168-170`), since no game-icons art is left. Update
  `tests/test_constants.lua:573-575`, `tests/test_mediasetup.lua:57-59` and
  `tests/test_holdings_tip.lua:501` with them.
- **options-ui**: a new page on a strip of two tabs; row wording per options-ui-§21; Reset tooltip
  layout confirms first; the reorder list follows §18.
- **architecture-§5**: no new carve-out, because the three tables are whole-value rows (A5).
- **events-frames-taint**: neither the binding, the header font nor the rule ever touches a
  forbidden tooltip.

## 6. Tasks

| Task | Contents |
|---|---|
| M5.0 | Toast hover tooltip D36 (3.4): `onEnter`/`onLeave` in `ToastFeed.lua`'s descriptor, `TC.HoverTip` in ToastContent, the owner-checked hide, the per-feed `hoverTip` row (defaults, SchemaToasts Behavior, `M.Config`), tests (test_toast_feed, test_toast_content, test_schema), smoke row TOAST-23. Independent of the tooltip page; runs first. |
| M5.1 | Key binding D28 (4): the fourth `Bindings.xml` line with no default (A3), the `LootHistoryOpenItem` button, label and `NS.BINDINGS` row in `core/LauncherSetup.lua`, `Compat.ShownTooltipItemID`, `B:ShowHolding`, the hint line behind `showHint` with the `UPDATE_BINDINGS` refresh (3.2), tests (test_keybinding 3 to 4, test_panel_keybinds, test_browser, test_compat_tooltip, test_holdings_tip, test_disabled), smoke rows. |
| M5.2 | Tooltip page D33 (2): `settings/SchemaTooltip.lua` + `settings/PanelTooltip.lua` (TOC, the Schema splice, `P:Register` between General and Toasts), the five rows moved, the new defaults and rows on the General and Containers tabs, Reset tooltip layout; in HoldingsTip the D29 icons, D31 age, layouts and `showTotal` (3.1) with `HoldingsTip.SegmentOrder`; the `gi:` declaration prune and README credit; tests (test_schema, test_panel, test_libka0s pages, test_holdings_tip, test_constants, test_mediasetup, test_profiles). |
| M5.3 | Segment editor + icon picker D32 (2.1, 2.2): ReorderList rows (PanelAuction precedent) over the three whole-value rows, the `core/IconBrowserSetup.lua` seam (A4, A8; test_libka0s presence and silent flag), browser wiring with Glyphs hidden and Game icons first (A6, A7), per-row reset, the disabled and degraded states, tests (test_libka0s, the new test_panel_tooltip). |
| M5.3b | Header size D35 and separator line D34 (3.3): `AppendTooltipRows` answering its first line index, the anchored hairline ported from Item Search, `lh.tipRule` (Constants + the owner token table), the ISTF-style font restore, the two settings, both clients, tests (rebuild claim/release, the setting off draws no spacer, header larger by default, restored after a clear, untouched at offset 0). |
| M5.4 | Docs (ARCHITECTURE: module map, adopted majors, settings pages, the key binding section and its four rows, Documentation map; settings-panel, schema, smoke-tests TIP-10 onward; test-cases regen; README features, credits and badge), then the lead's review pass, fixes, push. |
