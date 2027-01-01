# Settings review findings: Ka0s Loot History, 2026-12-31

Anti-patterns #141 and #145 to #147 bind this addon's existing rows only once this bundle's rulings are applied. Until then each finding below is a review item, not a violation.

## Coverage now

58 elements and knobs: 23 with a control, 3 on the fixed-by-design register and 32 with none. The totals are the same on both clients. The register in `docs/settings-panel.md` has three rows, all for automatic farm sessions, and none of their triggers has fired.

## Missing (SC)

No P1 item. The two open issues, LootHistory#16 and LootHistory#49, ask for features and not for a setting, and the CurseForge journal holds no comments for this addon.

| Id | Priority | Element | Where | Today | Rule | Decision |
|---|---|---|---|---|---|---|
| SC-1 | P2 | Dates and clock times in the windows | core/Util.lua:42, :48 | 11-Jul-2026, 24-hour clock | options-ui-§25 | D-15 |
| SC-2 | P2 | The farm panel has no scale, opacity or *Hide in combat* of its own | modules/FarmPanel.lua:499, :905 | only the master rows, which move every window | options-ui-§25 | D-16 |
| SC-3 | P2 | How many characters the holdings block lists | modules/HoldingsTip.lua:435 | every holder | options-ui-§25 | D-17 |
| SC-4 | P2 | What the gold tooltip shows and how many characters it lists | modules/GoldTip.lua:21, modules/GoldBroker.lua:25 | all three sections, 15 characters | options-ui-§25 | D-18 |
| SC-5 | P2 | Which volume slider the highlight and farm sounds follow | core/CompatGain.lua:378, core/CompatFarm.lua:265 | Master | options-ui-§25, §33 | D-19 |
| SC-6 | P2 | Which columns the History table shows | modules/BrowserTable.lua | all | options-ui-§25 | D-20 |
| SC-7 | P3 | Row height in the Holdings, Gold and Farm lists | modules/HoldingsTab.lua:24, modules/GoldTab.lua:24, modules/FarmList.lua:39 | 18 px; *Row height* reaches the History table alone | options-ui-§25, §27 | D-21 |
| SC-8 | P3 | How much Insights and the farm summary list; the opening tab; search suggestions; the export form | modules/Analytics.lua:622, modules/FarmDetails.lua:48, modules/Browser.lua:259 | fixed | options-ui-§25, §27 | D-21 |
| SC-9 | P3 | Geometry in the windows and cards, the glow, farm limits and the internal timings | see the register draft | fixed | options-ui-§25, §27 | D-21 |

## Misplaced (SL)

| Id | Place | Finding | Rule | Decision |
|---|---|---|---|---|
| SL-1 | Farm > Activity | 15 rows in one section, over the ceiling of 12 with no recorded reason. They are one box per activity line, which is the standard's own example of a list that may stay. | options-ui-§34 | D-14 |

Every other row sits where its section's name says. General has nine tabs, one past the usual eight, with its reason in `docs/settings-panel.md`.

## Badly worded (SR)

### General > Capture (D-1)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-1 | all nine rows | 9 rows have no "Default: ..." sentence. *Ignore ammunition used up in combat* says its default for one client only. | options-ui-§32 |
| SR-2 | *Record data from* (settings/SchemaGeneral.lua:98) | No tooltip on the picker or on its boxes. | options-ui-§32 |
| SR-3 | *Record currency*, *Record reputation*, *Record appearances*, *Track holdings and losses* | "Type=Currency rows" and "Off = record loot gains only, as before." are written for the code, not the player. | options-ui-§21 |
| SR-4 | *Record gold* (settings/SchemaGeneral.lua:114) | Says "Needs Track holdings and losses." and stays live while that is off. | options-ui-§21, §22 |

### General > AH price (D-2)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-5 | *Enable AH pricing* (settings/SchemaGeneral.lua:131) | No default, and it does not say what stops while it is off. | options-ui-§32, §33 |

### General > Interface (D-3)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-6 | 7 rows | No default. | options-ui-§32 |
| SR-7 | *Row height* (settings/SchemaGeneral.lua:183) | No unit in the label. | options-ui-§21, §33 |
| SR-8 | *Window scale* (settings/SchemaGeneral.lua:166) | The master-scale tail is not in its fixed form. | options-ui-§21 |
| SR-9 | *Timeline lines*, *Lock the History window* | A count limit without "Maximum", and a lock without the glossary's pattern. | options-ui-§33 |

### General > History (D-4)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-10 | *Keep history for*, *Keep Timeline history for* | No default; the entry *Always* is in quotation marks. | options-ui-§32 |

### Tooltip > General (D-5)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-11 | 9 rows | No default. | options-ui-§32 |
| SR-12 | *Show holdings in item and currency tooltips*, *Show the Total only with 2 or more holders* (settings/SchemaTooltip.lua:72, :89) | 43 and 42 characters, over the budget of 40. | options-ui-§21 |
| SR-13 | *Show holdings in item and currency tooltips* | Says "Needs Track holdings and losses" and stays live while that is off. | options-ui-§22 |
| SR-14 | *Include the Warband* (*Include the Account* on Forever), *Separator line* | Not the "Show <thing>" form the rows around them use. | options-ui-§33 |

### Tooltip > Containers (D-6)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-15 | *Icon size (px)*, *Layout*, *Show the age of old counts* | No default; the size row does not use the glossary's pattern. | options-ui-§32, §33 |

### Toasts > General (D-7)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-16 | 10 rows | No default. *Text alignment* and *Icon side* say "Left is the default." in their own form. | options-ui-§32 |
| SR-17 | *Grow*, *Gap between toasts (px)* (settings/SchemaToasts.lua:145, :154) | Both are forms the glossary rules out. | options-ui-§33 |
| SR-18 | *Loot and money alert toasts* (settings/SchemaToasts.lua:455) | A ticked box hides the alerts, but the label reads as if it shows them. | options-ui-§21, §33 |
| SR-19 | The Defaults button on Tooltip, Toasts, Farm and Gold | Four wordings, none in the glossary's pattern. | options-ui-§33 |

### Toasts > Style (D-8)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-20 | 18 rows | No default. | options-ui-§32 |
| SR-21 | *Type*, *Texture*, *Secondary size*, *Opacity*, *Zoom (%)* (settings/SchemaToasts.lua:253, :337, :298) | Each leaves out what it belongs to, and *Zoom* does not say that it crops. | options-ui-§33 |

### Toasts > Motion (D-9)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-22 | 7 rows | No default. | options-ui-§32 |
| SR-23 | *Enter time (seconds)*, *Hold (seconds)*, *Exit time (seconds)* | A duration is "<Thing> duration (seconds)". | options-ui-§33 |

### Toasts > Countdown (D-10)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-24 | 6 rows | No default. | options-ui-§32 |
| SR-25 | *Countdown timer bar*, *Background track* | Boxes that show an element, without "Show". | options-ui-§33 |

### Toasts > Behavior (D-11)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-26 | 27 rows | No default. | options-ui-§32 |
| SR-27 | *Shown at once* | A count limit without "Maximum". | options-ui-§33 |
| SR-28 | *Item level badge*, *Counts*, *Source tag* | Boxes that show an element, without "Show". *Counts* does not say of what. | options-ui-§33 |
| SR-29 | *Upgrades* (settings/SchemaToasts.lua:182) | Its tooltip names an item and does not say what happens. | options-ui-§32 |

### Farm > General (D-12)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-30 | 5 rows | No default. | options-ui-§32 |
| SR-31 | *Show in the HUD* (settings/SchemaFarm.lua:85) | Reads as a switch for the panel. It picks Gross or Net. | options-ui-§21 |

### Farm > Auto start (D-13)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-32 | *Shortest automatic session kept (minutes)* (settings/SchemaFarm.lua:184) | 41 characters, and 0 has a meaning the label leaves out. | options-ui-§21 |
| SR-33 | *End after idle (minutes)* | 0 has a meaning the label leaves out. | options-ui-§21 |
| SR-34 | *Seconds on screen* | A duration is "<Thing> duration (seconds)". | options-ui-§33 |

### Farm > Activity (D-14)

| Id | Row | Finding | Rule |
|---|---|---|---|
| SR-35 | all fifteen rows | No default. | options-ui-§32 |
| SR-36 | *Deaths* (settings/SchemaFarm.lua:243) | "Your own deaths." does not say what the box does. | options-ui-§32 |

Master controls, Filters, Window, Skin, Keybindings, Presets, Layout and the Gold page's two rows have no finding against a rule.

## Upstream items

None new.

## Side findings

- `docs/smoke-tests.md:294` still counts eight General tabs. There have been nine since the *Window* tab came. The docs step owns it.
- `settings.auction.capture` and the Skin tab's rows carry labels or tooltips that only the slash commands show.
- Only the History table reads *Row height*. A player who raises it sees the other lists stay at 18 px (SC-7).

## Taste notes

- *Interface* is a broad tab name. Bank Ledger uses the same one, so changing it here alone would split the pair.
- *Hide lines that read 0* hides an element. "Show lines that read 0" would match the glossary better, but the stored value would have to flip with a migration.
- A feed's rows stay live while *Enable this feed* is off, so a player can set a feed up before turning it on.
- *Kills*, *Fishing* and *Gathering* under *Out in the world* are short. Their heading and tooltips carry the meaning.

## For another part

None.

## Carried forward

- Audit row LH-108, open under the `fixes` step, covers stale statements in the settings docs. It is not asked again here.
- The layout rulings of 2026-12-09 hold. Nothing here reopens them.
