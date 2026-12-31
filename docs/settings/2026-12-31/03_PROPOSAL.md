# Settings review proposal: Ka0s Loot History, 2026-12-31

## Target panel

The six pages and every tab keep their place and order, and no stored path moves. "Re-worded" means labels or tooltips only.

| Page | Tab | Change |
|---|---|---|
| General | Master controls | none (options-ui-§15) |
| General | Capture | re-worded; *Record gold* grayed by its parent (D-1) |
| General | Filters | none |
| General | AH price | re-worded (D-2) |
| General | Interface | re-worded (D-3); **new** *Date format* and *Time format* in *History window* (D-15) |
| General | History | re-worded (D-4) |
| General | Window, Skin, Keybindings | none (options-ui-§24, §20) |
| Tooltip | General | re-worded; the first box grayed by its parent (D-5); **new** *Maximum characters (0 = no limit)* in *Lines* (D-17) |
| Tooltip | Containers | re-worded (D-6) |
| Toasts | General | re-worded (D-7) |
| Toasts | Presets, Layout | none |
| Toasts | Style | re-worded (D-8) |
| Toasts | Motion | re-worded (D-9) |
| Toasts | Countdown | re-worded (D-10) |
| Toasts | Behavior | re-worded (D-11); **new** *Sound channel* in *Highlights and sounds* (D-19) |
| Farm | General | re-worded (D-12); **new** *Farm panel scale*, *Farm panel opacity* and *Hide in combat* in *Farm panel* (D-16) |
| Farm | Auto start | re-worded (D-13); **new** *Sound channel* in *Notice* (D-19) |
| Farm | Activity | re-worded; stays one list of 15 (D-14) |
| Gold | General | **new** section *Gold tooltip* with four rows (D-18) |

## Decisions

In every wording decision the default sentence goes after what the row does and before its "Needs" and "Multiplied by" tails. No stored value changes, and `/lh set` keeps every path.

### D-1: Capture's words (`SETTINGS:words:General/Capture`)

Findings SR-1 to SR-4. Recommended: **fix**.

| Row | Section | Default sentence to add |
|---|---|---|
| *Minimum quality* | Loot | Default: Common. |
| *Exclude quest items* | Loot | Default: on. |
| *Ignore ammunition used up in combat* | Loot | on on WoW Forever, off on Retail (each client says its own) |
| *Record currency* | Loot | Default: on. |
| *Record reputation* | Loot | Default: on. |
| *Record appearances* | Loot | Default: on. |
| *Record data from* | Loot | Default: every source ticked. |
| *Track holdings and losses* | Ledger | Default: on. |
| *Record gold* | Ledger | Default: on. |

- *Exclude quest items*: "Record no items of the Quest type. Default: on."
- *Ignore ammunition used up in combat* loses its sentence about Forever and says the default of the client it runs on.
- *Record currency*: "Record looted currency (Valorstones, crests and the like) in History. Obeys Record data from; ignores Minimum quality. Default: on."
- *Record reputation*: "Record reputation gains and losses in History, with the faction and its standing. Obeys Record data from. Losses are recorded only while Track holdings and losses is on. Default: on."
- *Record appearances*: "Record each appearance you collect in History, and its removal (a refund) as a loss. Obeys Record data from. Removals are recorded only while Track holdings and losses is on. Default: on."
- Each source box: "Record gains from this source. Unticking it leaves the other sources alone. Default: on."
- *Track holdings and losses* ends "While it is off, only loot gains are recorded. Default: on."
- *Record gold* is grayed while *Track holdings and losses* is off.

Consequence: *Record gold* cannot be changed in the panel while the ledger is off. Its stored value is kept.

### D-2: AH price's words (`SETTINGS:words:General/AH price`)

Finding SR-5. Recommended: **fix**.

- *Enable AH pricing*: "Turn auction-house pricing on. While it is off, no price is gathered when you loot. Default: on."

### D-3: Interface's words (`SETTINGS:words:General/Interface`)

Findings SR-6 to SR-9. Recommended: **fix**.

| Row | Section | Default sentence to add |
|---|---|---|
| *Window scale* | History window | Default: 1. |
| *Row height* | History window | Default: 18 px. |
| *Timeline lines* | History window | Default: 8. |
| *Show transfers by default* | History window | Default: on. |
| *Lock the History window* | History window | Default: off. |
| *Simulation step delay (seconds)* | Simulator | Default: 1 second. |
| *Announce load-time indexing in chat* | Chat | Default: on. |

- *Window scale*: "Scales the History window. Default: 1. Multiplied by Master scale on the General page > Master controls."
- *Row height* becomes *Row height (px)*: "Height of one row in the History table, in pixels. Lower fits more on screen. Default: 18 px."
- *Timeline lines* becomes *Maximum Timeline lines*: "The most characters the Timeline and Gold > History draw as their own line, besides the Total. Those holding the most come first. Default: 8."
- *Lock the History window*: "Stop the History window and the export window being dragged or resized. Lock frame on the General page > Master controls locks every part of the addon at once. Default: off."

### D-4: History's words (`SETTINGS:words:General/History`)

Finding SR-10. Recommended: **fix**. Both rows lose the quotation marks around *Always* and gain their default.

| Row | Section | Default sentence to add |
|---|---|---|
| *Keep history for* | none | Default: 90 days. |
| *Keep Timeline history for* | none | Default: Always. |

### D-5: the Tooltip page's General words (`SETTINGS:words:Tooltip/General`)

Findings SR-11 to SR-14. Recommended: **fix**.

| Row | Section | Default sentence to add |
|---|---|---|
| *Show holdings in item and currency tooltips* | none | Default: on. |
| *Show the per-container breakdown* | Lines | Default: on. |
| *Include the Warband* | Lines | Default: on. |
| *Show the Total line* | Lines | Default: on. |
| *Show the Total only with 2 or more holders* | Lines | Default: on. |
| *Show the "open in Loot History" hint* | Lines | Default: on. |
| *Only while holding* | Display | Default: None. |
| *Separator line* | Display | Default: on. |
| *Header size increase (px, 0 = same)* | Display | Default: 2 px. |

| Today | Chars | Proposed | Chars |
|---|---|---|---|
| *Show holdings in item and currency tooltips* | 43 | *Show holdings in tooltips* | 25 |
| *Show the Total only with 2 or more holders* | 42 | *Show a Total only for 2 or more holders* | 39 |
| *Include the Warband* (*Include the Account* on Forever) | 19 | *Show the Warband* (*Show the Account*) | 16 |
| *Separator line* | 14 | *Show the separator line* | 23 |

The first box is grayed while *Track holdings and losses* is off, and the "Needs" tail of the rows under it follows its new name.

### D-6: the Tooltip page's Containers words (`SETTINGS:words:Tooltip/Containers`)

Finding SR-15. Recommended: **fix**. *Icon size (px)* reads "Width and height of the container icons, in pixels. Default: 12 px." before its "Needs" tail.

| Row | Section | Default sentence to add |
|---|---|---|
| *Icon size (px)* | none | Default: 12 px. |
| *Layout* | none | Default: One line per holder. |
| *Show the age of old counts* | none | Default: off. |

### D-7: the Toasts page's General words (`SETTINGS:words:Toasts/General`)

Findings SR-16 to SR-19. Recommended: **fix**.

| Row | Section | Default sentence to add |
|---|---|---|
| *Enable this feed* | none | per feed: on or off, as shipped |
| *Screen slot* | Placement | the feed's own shipped slot |
| *X offset (px)* | Placement | the feed's own shipped offset |
| *Y offset (px)* | Placement | the feed's own shipped offset |
| *Grow* | Placement | Default: Up for Loot, Down for the others. |
| *Text alignment* | Placement | Default: Left. |
| *Icon side* | Placement | Default: Left. |
| *Width (px)* | Placement | Default: 320 px. |
| *Gap between toasts (px)* | Placement | Default: 0 px. |
| *Loot and money alert toasts* | Hide Blizzard alerts (all feeds) | Default: off. |

- *Grow* becomes *Growth direction*, and *Gap between toasts (px)* becomes *Toast spacing (px)*: "Gap between the toasts, in pixels. Default: 0 px."
- *X offset (px)* and *Y offset (px)*: "Horizontal offset from the slot, in pixels. Dragging the unlocked feed writes this." and the vertical one.
- *Loot and money alert toasts* becomes *Hide loot and money alerts*.
- *Text alignment* and *Icon side* drop "Left is the default." for the common form.
- The Defaults button on the Tooltip, Toasts, Farm and Gold pages reads "Restore every Farm setting on this profile to its default: ..." with the page's own name and what it covers.

### D-8: the Toasts page's Style words (`SETTINGS:words:Toasts/Style`)

Findings SR-20 and SR-21. Recommended: **fix**.

| Row | Section | Default sentence to add |
|---|---|---|
| *Type* | Background | Default: Solid. |
| *Texture* | Background | Default: Solid. |
| *Use the quality color* | Border | Default: off. |
| *Secondary size* | Text | Default: 11. |
| *Show icon* | Icon | Default: on. |
| *Use the item's icon* | Icon | Default: on. |
| *Icon size (px)* | Icon | Default: 36 px. |
| *Zoom (%)* | Icon | Default: 8%. |
| *Opacity* | Icon | Default: 100%. |
| *Use the quality color* | Icon | Default: off. |
| *Row height (px)* | Size | Default: 48 px. |
| *Padding (px)* | Size | Default: 6 px. |
| *Experience* | Kind colors | none said, the swatch shows it |
| *Use the skin's color* | Kind colors | Default: on. |
| *Reputation* | Kind colors | none said, the swatch shows it |
| *Use the skin's color* | Kind colors | Default: on. |
| *Skill-ups* | Kind colors | none said, the swatch shows it |
| *Use the skin's color* | Kind colors | Default: on. |

| Today | Proposed |
|---|---|
| *Type* | *Background type* |
| *Texture* | *Background texture* |
| *Secondary size* | *Secondary font size* |
| *Zoom (%)* | *Icon crop (%)* |
| *Opacity* | *Icon opacity* |

### D-9: the Toasts page's Motion words (`SETTINGS:words:Toasts/Motion`)

Findings SR-22 and SR-23. Recommended: **fix**. *Enter time (seconds)*, *Hold (seconds)* and *Exit time (seconds)* become *Enter duration (seconds)*, *Hold duration (seconds)* and *Exit duration (seconds)*.

| Row | Section | Default sentence to add |
|---|---|---|
| *Enter* | none | Default: Slide from the right. |
| *Enter time (seconds)* | none | Default: 0.5 seconds. |
| *Hold (seconds)* | none | Default: 5 seconds. |
| *Exit* | none | Default: Slide to the right. |
| *Exit time (seconds)* | none | Default: 0.5 seconds. |
| *Pulse when a count rises* | none | Default: on. |
| *Slide rows smoothly when they move* | none | Default: on. |

### D-10: the Toasts page's Countdown words (`SETTINGS:words:Toasts/Countdown`)

Findings SR-24 and SR-25. Recommended: **fix**. *Countdown timer bar* becomes *Show the countdown bar* and *Background track* becomes *Show the background track*. The "Needs" tails follow the first one.

| Row | Section | Default sentence to add |
|---|---|---|
| *Countdown timer bar* | none | Default: on. |
| *Height (px)* | Shape | Default: 1 px. |
| *Edge* | Shape | Default: Bottom. |
| *Direction* | Shape | Default: Drains as time runs out. |
| *Side* | Shape | Default: From the left. |
| *Background track* | Track | Default: off. |

### D-11: the Toasts page's Behavior words (`SETTINGS:words:Toasts/Behavior`)

Findings SR-26 to SR-29. Recommended: **fix**.

| Row | Section | Default sentence to add |
|---|---|---|
| *Items* | Kinds on this feed | per feed: on or off, as shipped |
| *Money* | Kinds on this feed | per feed: on or off, as shipped |
| *Currencies* | Kinds on this feed | per feed: on or off, as shipped |
| *Reputation* | Kinds on this feed | per feed: on or off, as shipped |
| *Appearances* | Kinds on this feed | per feed: on or off, as shipped |
| *Experience* | Kinds on this feed | per feed: on or off, as shipped |
| *Skill-ups* | Kinds on this feed | per feed: on or off, as shipped |
| *Prices* | Details | Default: Vendor and AH. |
| *Item level badge* | Details | Default: on. |
| *Counts* | Details | Default: on. |
| *Source tag* | Details | Default: on. |
| *Minimum toast quality* | Details | Default: Poor. |
| *Hide sources* | Details | Default: none ticked. |
| *Mounts* | Highlights and sounds | Default: on. |
| *Sound* | Highlights and sounds | Default: None. |
| *Legendaries* | Highlights and sounds | Default: on. |
| *Sound* | Highlights and sounds | Default: None. |
| *Upgrades* | Highlights and sounds | Default: on. |
| *Sound* | Highlights and sounds | Default: None. |
| *New appearances* | Highlights and sounds | Default: on. |
| *Sound* | Highlights and sounds | Default: None. |
| *Shown at once* | On screen | Default: 5. |
| *Merge repeats within (seconds, 0 = off)* | On screen | Default: 3 seconds. |
| *Show in combat* | On screen | Default: on. |
| *Click-through in combat* | On screen | Default: off. |
| *Pin a row while hovered* | On screen | Default: on. |
| *Show tooltip on hover* | On screen | Default: on. |

| Today | Proposed |
|---|---|
| *Shown at once* | *Maximum toasts* |
| *Item level badge* | *Show item level* |
| *Counts* | *Show how many you hold* |
| *Source tag* | *Show the source* |

*Upgrades*: "Glow on an item above what you wear in its slot, of an armor type you wear. Default: on."

### D-12: the Farm page's General words (`SETTINGS:words:Farm/General`)

Findings SR-30 and SR-31. Recommended: **fix**. *Show in the HUD* becomes *Gross or net values*. *Lock the farm panel* takes the same pattern as D-3's lock.

| Row | Section | Default sentence to add |
|---|---|---|
| *Pause when AFK* | Session | Default: on. |
| *Pause after idle (minutes, 0 = off)* | Session | Default: 5 minutes. |
| *Lock the farm panel* | Farm panel | Default: off. |
| *Show in the HUD* | Farm panel | Default: Gross. |
| *Sessions list price* | Farm panel | Default: AH. |

### D-13: the Farm page's Auto start words (`SETTINGS:words:Farm/Auto start`)

Findings SR-32 to SR-34. Recommended: **fix**. The owner approved this tab's board on 2026-12-28; the three labels are the only change to it.

| Today | Chars | Proposed | Chars |
|---|---|---|---|
| *Shortest automatic session kept (minutes)* | 41 | *Minimum session kept (minutes, 0 = all)* | 39 |
| *End after idle (minutes)* | 24 | *End after idle (minutes, 0 = never)* | 35 |
| *Seconds on screen* | 17 | *Notice duration (seconds)* | 25 |

### D-14: the Farm page's Activity words and length (`SETTINGS:words:Farm/Activity`)

Findings SL-1, SR-35 and SR-36. Recommended: **fix** the words and **keep** the list whole at 15 rows. Fourteen boxes, one per activity line, are scanned as one block in the order the panel draws them. *Hide lines that read 0* acts on all of them.

| Row | Section | Default sentence to add |
|---|---|---|
| *Mobs looted* | none | Default: on. |
| *Items looted* | none | Default: on. |
| *Nodes gathered* | none | Default: on. |
| *Fish caught* | none | Default: on. |
| *Quests turned in* | none | Default: on. |
| *Quest rewards* | none | Default: on. |
| *Containers opened* | none | Default: on. |
| *Drops by quality* | none | Default: on. |
| *Reputation gained* | none | Default: on. |
| *Experience gained* | none | Default: on. |
| *Skill-ups* | none | Default: on. |
| *New appearances* | none | Default: on. |
| *Currencies gained* | none | Default: off. |
| *Deaths* | none | Default: off. |
| *Hide lines that read 0* | none | Default: off. |

- *Deaths*: "Shows how many times you died. Default: off."

### D-15: a date and a time format (`SETTINGS:gap:core/Util.lua:date-and-time-format`)

Finding SC-1. Recommended: **build**. Every History row shows both, and Bank Ledger gets the same two rows in this release.

| Field | |
|---|---|
| Element | Full dates and clock times in the History, Insights, Gold and Farm windows, core/Util.lua:42 and :48 |
| Kind | row, two of them |
| Control | two dropdowns |
| Label and tooltip | *Date format*: "How full dates are written in Loot History's windows. The export keeps its own form. Default: 11-Jul-2026." *Time format*: "How clock times are written in Loot History's windows. The export keeps its own form. Default: 24-hour." |
| Default | today's: `%d-%b-%Y` and `%H:%M` |
| Range and units | dates: 11-Jul-2026, 2026-07-11, 11/07/2026 (day first), 07/11/2026 (month first); times: 24-hour, 12-hour |
| Scope | profile |
| Placement | General > Interface > History window |
| Hot path | hot: the format string is kept in a local, refreshed on the setting, a profile change and a reset. Perf: the History table's row paint |
| Apply | live |
| Stored key | new, `settings.dateFormat` and `settings.timeFormat` |
| Test | the defaults give today's two strings; each entry reaches the cell and the day header; the export does not move |
| Smoke | change each one with the History window open: cells and day headers change at once |
| Clients | both |
| Follow-ups | the Time column widens for the 12-hour clock; chart axes and short day labels keep their own forms |

### D-16: the farm panel's own scale, opacity and combat rule (`SETTINGS:gap:modules/FarmPanel.lua:panel-display`)

Finding SC-2. Recommended: **build**. It is the one display that stays up while you play, and today a smaller or fainter panel means a smaller or fainter History window too.

| Field | |
|---|---|
| Element | The farm panel, modules/FarmPanel.lua:499 and :905 |
| Kind | row, three of them |
| Control | two sliders and a check box |
| Label and tooltip | *Farm panel scale*: "Scales the farm panel. Default: 1. Multiplied by Master scale on the General page > Master controls." *Farm panel opacity*: "Opacity of the farm panel. Default: 100%. Multiplied by Master opacity on the General page > Master controls." *Hide in combat*: "Hide the farm panel in combat. The session keeps running. Default: off." |
| Default | 1, 100%, off |
| Range and units | 0.5 to 2 in steps of 0.05; 10% to 100% in steps of 5% |
| Scope | profile |
| Placement | Farm > General > Farm panel |
| Hot path | cold: read when a row changes and at a combat edge |
| Apply | live |
| Stored key | new, `settings.farm.panel.scale`, `settings.farm.panel.alpha` and `settings.farm.panel.hideInCombat` |
| Test | the defaults draw today's panel; the scale multiplies; the panel hides and comes back at the two combat edges with the clock running |
| Smoke | set each one with a session running, then enter and leave combat |
| Clients | both |
| Follow-ups | the Sessions and Details windows keep the master rows only |

### D-17: a limit on the holdings list (`SETTINGS:gap:modules/HoldingsTip.lua:maximum-characters`)

Finding SC-3. Recommended: **build**. A player with many characters gets one line for each of them on every tooltip, two in the two-line layout.

| Field | |
|---|---|
| Element | How many holders the block lists, modules/HoldingsTip.lua:435 |
| Kind | row |
| Control | slider |
| Label and tooltip | *Maximum characters (0 = no limit)*: "The most characters the block lists; the rest are counted on one line. The Total still counts them all. Default: 0." with the page's two "Needs" tails |
| Default | 0, no limit, which is today |
| Range and units | 0 to 30, step 1 |
| Scope | profile |
| Placement | Tooltip > General > Lines |
| Hot path | hot: kept in the block's settings cache, which is already refreshed on every change. Perf: the tooltip fill |
| Apply | live |
| Stored key | new, `settings.tooltip.maxCharacters` |
| Test | 0 gives today's lines; 3 gives three, one "+N more" line and the same Total; the character you play is always listed |
| Smoke | set 2 and hover an item held by four characters |
| Clients | both |
| Follow-ups | the Warband line is outside the limit |

### D-18: what the gold tooltip shows (`SETTINGS:gap:modules/GoldTip.lua:contents`)

Finding SC-4. Recommended: **build**. The tooltip is tall, and a player on a small screen can shorten it only by owning fewer characters.

| Field | |
|---|---|
| Element | The gold tooltip on a broker bar, modules/GoldTip.lua:91 and modules/GoldBroker.lua:63 |
| Kind | row, four of them |
| Control | a slider and three check boxes |
| Label and tooltip | *Show characters*: "Show each character's gold in the gold tooltip. Default: on." *Maximum characters*: "The most characters the gold tooltip lists. Default: 15. Needs Show characters." *Show the 30-day chart*: "Show everyone's gold over the last 30 days as a line in the gold tooltip. Default: on." *Show changes by period*: "Show how everyone's gold changed over each period in the gold tooltip. Default: on." |
| Default | on, 15, on, on |
| Range and units | 1 to 30, step 1 |
| Scope | profile |
| Placement | Gold > General, a new section *Gold tooltip*; the two rows there now take the heading *Gold broker* |
| Hot path | cold: read when the tooltip opens |
| Apply | the next time the tooltip opens |
| Stored key | new, `settings.gold.tipCharacters`, `settings.gold.tipMaxCharacters`, `settings.gold.tipChart` and `settings.gold.tipChanges` |
| Test | the defaults give today's view; each box removes its section and its height; the plain tooltip of a bar that draws its own follows the same rows |
| Smoke | untick each box and hover the gold display |
| Clients | both |
| Follow-ups | the Total and the Warband line always show |

### D-19: the volume slider the sounds follow (`SETTINGS:gap:core/CompatGain.lua:sound-channel`)

Finding SC-5. Recommended: **build**. Both sounds play on Master, so a player who turns effects down still hears them in full.

| Field | |
|---|---|
| Element | The highlight sounds, core/CompatGain.lua:378, and the farm session sound, core/CompatFarm.lua:265 and modules/FarmAutoNotice.lua:238 |
| Kind | row, one per feed and one for farm sessions |
| Control | dropdown |
| Label and tooltip | *Sound channel*: "The game's volume slider the sound follows. Default: Master." |
| Default | Master |
| Range and units | Master, Effects, Dialog, the three the library's toast takes |
| Scope | profile |
| Placement | Toasts > Behavior > Highlights and sounds, and Farm > Auto start > Notice |
| Hot path | cold: read when a sound plays |
| Apply | live |
| Stored key | new, `settings.toasts.feeds.<fid>.soundChannel` and `settings.farm.auto.soundChannel` |
| Test | the default plays on Master; each choice reaches the sound call and the library's toast; an unknown stored word falls back to Master |
| Smoke | pick Effects, turn the Effects slider to 0 and test the feed: silent |
| Clients | both |
| Follow-ups | the toast presets carry the feed's channel through unchanged |

### D-20: a choice of columns (`SETTINGS:gap:modules/BrowserTable.lua:columns`)

Finding SC-6. Recommended: **later**. Sorting, grouping, the filter bar, saved views and the smallest window width all depend on the full column list, so it needs a design of its own. The owner put the same question for Bank Ledger off on 2026-12-31. If it is built, the fields below hold.

| Field | |
|---|---|
| Element | Which columns the History table shows, modules/BrowserTable.lua |
| Kind | row |
| Control | a grid of check boxes, as *Record data from* is drawn |
| Label and tooltip | *History columns*: "Show this column in the History table. Default: on." |
| Default | all shown |
| Range and units | every column but Item, which always stays |
| Scope | profile |
| Placement | General > Interface, a new section *Columns* |
| Hot path | hot: the visible list is worked out once per change. Perf: the History table's row paint |
| Apply | live |
| Stored key | new, `settings.hiddenColumns` |
| Test | the default list is today's; a hidden column leaves the header, the row and the minimum width |
| Smoke | untick a column with the window open, then sort and group by it |
| Clients | both |
| Follow-ups | needs a rule for a view saved with a hidden column as its sort or group |

### D-21: the fixed-by-design register (`SETTINGS:gap:docs/settings-panel.md:fixed-by-design`)

Findings SC-7 to SC-9. Recommended: **fixed**: add the 24 rows of the draft below to the register in `docs/settings-panel.md`, beside its three rows of 2026-12-28 and 2026-12-29. Documents only. The owner may pull any single row out and ask for a setting instead.

## Standards check

- No page or tab is added, moved or renamed. General keeps nine tabs, for the reason already in `docs/settings-panel.md` (options-ui-§13, §24).
- With every recommendation applied the longest section is still Farm > Activity at 15, now with its reason (options-ui-§34). *Farm panel* grows from 4 to 7, *Highlights and sounds* from 8 to 9, *History window* from 5 to 7, *Lines* from 5 to 6 and *Notice* from 5 to 6.
- No label passes 40 characters (options-ui-§21).
- New rows default to today's values (options-ui-§26). The hot ones are cached (options-ui-§29).
- Each page's Defaults button also resets its new rows. The new keys are additive, so none needs a migration.
- No deviation is needed.

## Trade-offs

- **Three farm panel rows or the master rows.** The master rows would cover it only if the player wanted every window to change with it.
- **One sound channel or two.** Feeds and farm sessions are set on different pages, so each carries its own row, and a player finds it beside the sound it changes.
- **Row height for every list, or a register row.** *Row height (px)* could reach the Holdings, Gold and Farm lists. Players who already changed it would then see those lists change on update, so the register is safer, with a trigger.
- **Label changes and the smoke sheet.** The renamed rows owe the smoke rows that name them a new sign-off.

## Mockups

Farm > General with D-12 and D-16:

```
Session
  [x] Pause when AFK                    Pause after idle (minutes, 0 = off) [ 5 ]
Farm panel
  [x] Show the panel when a session starts   [ ] Lock the farm panel
  Gross or net values  [ Gross ]        Sessions list price  [ AH ]
  Farm panel scale  [ 1.0 ] (new)       Farm panel opacity  [ 100% ] (new)
  [ ] Hide in combat  (new)
```

Gold > General with D-18:

```
Gold broker
  Gold broker text  [ This character and session ]   Week starts on  [ Weekly reset ]
Gold tooltip  (new)
  [x] Show characters          Maximum characters  [ 15 ]
  [x] Show the 30-day chart    [x] Show changes by period
```

The farm panel is 320 px wide at scale 1, 160 px at 0.5 and 640 px at 2.

## Fixed-by-design draft

| Element | Where | Fixed value | Why | Re-open when | Ruled |
|---|---|---|---|---|---|
| Row height in the Holdings, Gold and Farm lists | modules/HoldingsTab.lua:24, modules/GoldTab.lua:24, modules/FarmList.lua:39 | 18 px | Geometry inside a complex window; their icons, bars and section heads are sized to it. | A player asks for denser or taller rows there. | `pending` |
| Column widths, gaps and header heights | modules/BrowserTable.lua:27 to 29, modules/HoldingsTab.lua:24, modules/GoldTab.lua:24 | 20 px header, 150 px item column, 8 px gap | Geometry inside a complex window; the item column takes the spare width. | A player reports a cut-off cell that widening the window does not cure. | `pending` |
| Filter bar, tab strip and title bar sizes | modules/Browser.lua:263 to 265, modules/BrowserFilterBar.lua:216 | fixed layout | Geometry inside a complex window. | The bar gains a control that does not fit. | `pending` |
| Smallest History window | modules/Browser.lua:18 | 460 px high, and as wide as the filter bar needs | Below this the filter bar and columns overlap. The player sets any larger size by dragging. | The window gains a compact mode. | `pending` |
| Row menu size | modules/BrowserTable.lua:1217 | 18 px rows, 150 px wide | Geometry sized to its own labels. | A label no longer fits. | `pending` |
| Chart layout in Insights, the Timeline and Gold | modules/Timeline.lua:21, modules/GoldInsights.lua:25, modules/AnalyticsLedger.lua:24, modules/GoldHistory.lua:22 | fixed layout | Geometry inside a complex window. | A chart is added that does not fit the grid. | `pending` |
| How much Insights lists | modules/Analytics.lua:622, :652; modules/AnalyticsFormat.lua:12; modules/FarmInsights.lua:21 | 10 items, 10 zones, 60 days | Each cap keeps its section readable; the History tab holds every row. | A player asks to see past the last bar. | `pending` |
| Rows per table in a finished session's summary | modules/FarmDetails.lua:48 | 3 | The summary is the short form; the Details button beside it opens the full lists. | A player asks for a longer summary. | `pending` |
| Tab the History window opens on after a login | modules/Browser.lua:259 | History, then the last one used | A start tab would override the last tab used, which the window remembers for the session. | A player asks for a start tab. | `pending` |
| Search suggestions | modules/BrowserFilterBar.lua:90, modules/Timeline.lua:21 | 8 | Geometry: the list hangs over the table and has no scroll bar. | The suggestion list gains a scroll bar. | `pending` |
| Export columns and date form | modules/Export.lua:65 | fixed | A spreadsheet built on one export has to read the next. | The export gains a format choice. | `pending` |
| Toast highlight glow | core/Constants.lua:270, :271 | thickness 1, strength 0.4 | The owner picked a thinner and softer glow on 2026-12-07 and ruled it out as a setting. | A player cannot see the glow, or finds it too strong. | `pending` |
| Least time between two highlight sounds of a feed | core/Constants.lua:267 | 1 second | Loot from one corpse arrives together; without it the sounds pile up. | A player misses a sound that mattered. | `pending` |
| Farm panel width and box layout | modules/FarmPanel.lua:60, modules/FarmHud.lua:39 | 320 px wide | Geometry: every box is fitted to the widest amount it can show. *Farm panel scale* changes its size, if D-16 is built. | A box or button no longer fits. | `pending` |
| Farm notice card and instance offer: size and first place | modules/FarmAutoNotice.lua:24 to 26, modules/FarmOffer.lua:118 to 120 | 380 by 76 px and 320 px wide, 75% of the way up | Sized to their own words and buttons. The offer can be dragged, and so can the card while test mode is on. | A label or button is added. | `pending` |
| Instance offer delay | core/Constants.lua:385 | 2 seconds | The client names the instance late; asking sooner could name the wrong one. | The offer comes up too late to be useful. | `pending` |
| How old an open session may be and still resume after a reload | core/Constants.lua:364 | 30 minutes | Covers a crash or a slow restart. An older one is finished and saved, never lost. | A player loses a session to a long restart. | `pending` |
| Lines and kills kept in a session's detail | core/Constants.lua:365, :369 | 2000 each | Holds the saved file to a size the client loads quickly. Totals count everything. | A session's Log or Kills tab is reported as cut short. | `pending` |
| Quality that *Drops by quality* counts on the panel | core/Constants.lua:377 | Epic and better | One line on the panel; the Details window lists every quality. | A player asks for another quality there. | `pending` |
| Size of the gold tooltip | modules/GoldTip.lua:22 to 25 | 300 to 480 px wide | A tooltip's inner geometry; it grows with its widest amount. | An amount is cut off. | `pending` |
| Age at which a count in a tooltip is old | modules/HoldingsTally.lua:27 | 1 day | The row *Show the age of old counts* names it, and the age itself is drawn. | A player asks for another age. | `pending` |
| How long a loot waits for its source | core/Constants.lua:476 to 510 | 1.5 to 60 seconds | No player meaning: each matches how late the client sends the message it waits for. | A source is reported as wrong or missing. | `pending` |
| How long the ledger waits to pair and join changes | core/Ledger.lua:47 to 50 | 5, 6 and 60 seconds | A shorter wait would lose or invent movements when the server answers late. | The game reports when a bank or mailbox has finished loading. | `pending` |
| Offers after a login | core/LootHistory.lua:212, :223 | 5 and 2 seconds | No player meaning: they keep work out of the loading screen. | Login work shows up in a performance report. | `pending` |
