# Settings rework 2026-12-09: proposal

Phase 2a of `/dev-copilot:wow-settings-rework`. Built on [01_INVENTORY.md](01_INVENTORY.md), checked
against the Ka0s WoW Addon Standard **v2.128.0**, on LibKa0s v1.129.0. **Not approved yet**: nothing in
the addon moves until the owner approves this file. Phase 2b runs from it.

**The shape of the change, in one line:** no page and no tab is added, removed or renamed, and no row
changes page. Three tabs gain subsection headings, one row is relabeled, and two tooltips are rewritten.
Every schema path, default and Defaults blast radius stays as it is, so nothing migrates.

## 1. What is confusing now

1. **Toasts > Behavior files six rows under *Highlights and sounds*.** *Shown at once*, *Merge repeats
   within (seconds, 0 = off)*, *Show in combat*, *Click-through in combat*, *Pin a row while hovered* and
   *Show tooltip on hover* carry no `subgroup` (`settings/SchemaToasts.lua:393-406`) and follow the
   *Highlights and sounds* run. LibKa0s draws no heading for a row with no subgroup and keeps the previous
   one (`startSubgroup`, `libs/LibKa0s/OptionsFlow.lua:107`), so the six render as if they were highlight
   options. They change how the feed behaves on screen (the Feed descriptor, `modules/ToastFeed.lua`).
   options-ui-§7 lets only a leading master switch sit unheaded. (Inventory D1.)
2. **A toast's AH price depends on a page the Prices row never names.** Toasts > Behavior > Details
   *Prices* says only *AH needs a pricing addon.* (`settings/SchemaToasts.lua:197`). The AH figure comes
   from `AuctionPrice:GatherAll`, which answers nil while **Enable AH pricing** is off and gathers only the
   sources ticked in the price table (`modules/AuctionPrice.lua:49-55,84-86`). Both live on the General
   page > AH price. (D2.)
3. **Two settings share the label *Minimum quality*.** General > Capture > Loot's
   `settings.qualityThreshold` decides what gets a detailed record. Toasts > Behavior > Details'
   `settings.toasts.feeds.<fid>.minQuality` decides what toasts (`settings/SchemaToasts.lua:208`). (D3.)
4. **Tooltip > General is nine undivided rows on three subjects** (`settings/SchemaTooltip.lua:60-104`):
   which lines the block lists, when it shows, and how it looks. *Only while holding* sits on a `solo` line
   between *Show the Total only with 2 or more holders* and *Show the Total line*, which splits the two
   Total rows. options-ui-§7 requires subsection headings on a tab of several subjects. (D4.)
5. **Farm > General > Session holds three subjects** (`settings/SchemaFarm.lua:83-133`): the session clock,
   the farm panel (including its lock and its Net/Gross switch), and how many sessions are kept. (D5.)

Checked and kept: the General page's *Interface* tab name (D6) and the long Toasts > Style tab (D8). Both
are kept because of recorded rulings, set out in section 4.

## 2. The proposed layout

Pages: **landing, General, Tooltip, Toasts, Farm, Profiles.** Unchanged.

### General (8 tabs, unchanged)

Master controls · Capture · Filters · AH price · Interface · History · Skin · Keybindings. **No row moves.**
The only change on this page is to words: *Window scale*'s tooltip location string (section 5, S2,
if the owner takes Q1).

### Tooltip (2 tabs, unchanged): General gains two subsections

| Order | Row | Subsection | Change |
|---|---|---|---|
| 1 | Show holdings in item and currency tooltips (`settings.tooltip.enabled`) | none (the lead switch, unheaded, options-ui-§7) | stays |
| 2 | Show the per-container breakdown (`.containers`) | **Lines** | gains `subgroup` |
| 3 | Include the Warband (`.warband`; Include the Account on WoW Forever) | **Lines** | gains `subgroup` |
| 4 | Show the Total line (`.showTotal`) | **Lines** | gains `subgroup`; **moves up** two places so it pairs with its rule |
| 5 | Show the Total only with 2 or more holders (`.totalMin2`) | **Lines** | gains `subgroup` |
| 6 | Show the "open in Loot History" hint (`.showHint`) | **Lines** | gains `subgroup` |
| 7 | Only while holding (`.modifier`) | **Display** | gains `subgroup`; **drops `solo`** so it pairs with Separator line |
| 8 | Separator line (`.separator`) | **Display** | gains `subgroup` |
| 9 | Header size increase (px, 0 = same) (`.headerSize`) | **Display** | gains `subgroup` |

Drawn: the lead switch, then *Lines*: [breakdown][Warband] / [Total line][Total only with 2 or more] /
[hint], then *Display*: [Only while holding][Separator line] / [Header size increase]. Containers: no change.

### Toasts (7 tabs, unchanged): Behavior gains its fourth subsection

| Subsection | Rows | Change |
|---|---|---|
| Kinds on this feed | Items, Money, Currencies, Reputation, Appearances (Retail), Experience, Skill-ups | stays |
| Details | Prices, Item level badge, Counts, Source tag, **Minimum toast quality**, Hide sources (host-drawn) | *Minimum quality* relabeled (Q2); Prices' tooltip rewritten (section 2, *Words*) |
| Highlights and sounds | Mounts, Legendaries, Upgrades, New appearances (Retail), each with its Sound | stays |
| **On screen** (new) | Shown at once, Merge repeats within, Show in combat, Click-through in combat, Pin a row while hovered, Show tooltip on hover | the six rows gain `subgroup = "On screen"`; order kept |

Drawn under *On screen*: [Shown at once][Merge repeats within] / [Show in combat][Click-through in combat] /
[Pin a row while hovered][Show tooltip on hover]. General, Presets, Layout, Style, Motion, Countdown: no change.

### Farm (2 tabs, unchanged): General's Session subsection splits in two

| Subsection | Rows, in order | Change |
|---|---|---|
| **Session** | Pause when AFK, Pause after idle (minutes, 0 = off), Sessions kept per character (0 = all) | `hudBasis` and the two panel rows leave it; declaration order becomes AFK, idle, keep |
| **Farm panel** (new) | Show the panel when a session starts, Lock the farm panel, Show in the HUD, then `panel.minimized` (skipRender, draws nothing) | `subgroup = "Farm panel"` (a new `SF.PANEL_SUBGROUP` beside `SF.SESSION_SUBGROUP`) |
| Instances | Offer a farm session in instances, then Dungeons, Raids, Delves and scenarios, Battlegrounds and arenas | stays |

Drawn: *Session*: [Pause when AFK][Pause after idle] / [Sessions kept per character]; *Farm panel*:
[Show the panel when a session starts][Lock the farm panel] / [Show in the HUD]; *Instances* as now.
Activity: no change.

### Words

- **Toasts > Behavior > Details *Prices*** tooltip (`settings/SchemaToasts.lua:197`) becomes: *The value line
  on item toasts. AH needs a pricing addon, and Enable AH pricing with a price source ticked (the General
  page > AH price). Highest is the larger of the two. Needs Items.* This is options-ui-§21's dependent-row
  tail for a parent on another page.
- **Toasts > Behavior > Details *Minimum quality*** becomes **Minimum toast quality** (Q2). The tooltip
  stays: *Items below this never toast here. Recording is not changed.*
- The six location strays in section 5 (S2), if the owner takes Q1.
- No Defaults tooltip changes, because no row changes page (options-ui-§13, options-ui-§14).
- No locale keys: every one of these strings is an English literal outside `locales/enUS.lua` (the
  ratified `localization-§1` row), so the unused-key case has nothing to catch.

## 3. Why it stays inside the standard

| Rule | Check |
|---|---|
| options-ui-§5 (landing page) | Not touched. |
| options-ui-§15, anti-pattern #68 (General page, *Master controls*) | Not touched: the composed set, its order and its words stay the composer's. |
| options-ui-§20, anti-pattern #98 (Keybindings tab) | Not touched: still General's last tab, one intro line, the library's rows. |
| options-ui-§3 (Profiles) | Not touched. |
| options-ui-§13, anti-pattern #69 (tab strip) | No tab added, removed or renamed. Strips stay at 8 / 2 / 7 / 2, inside the eight-label ceiling. Every row keeps its `group`, and every tab keeps at least two lines. The active tab stays session state. No row changes page, so each page's Defaults resets the same set as before. |
| options-ui-§7, anti-pattern #71 (subsection headings) | All four changes add headings through a row's `subgroup`, drawn by `O.Section`, the one heading widget. The Tooltip lead switch stays the only unheaded row on its tab. The change removes the one place where setting rows sat unheaded after a heading (Toasts > Behavior). No new subsection restates its tab (*Lines*, *Display*, *Farm panel*, *Session*, *On screen* against *General* and *Behavior*), and none is a one-row subsection. Each subgroup's rows are declared contiguous, so no heading draws twice. |
| options-ui-§4 (sub-page count, counting Profiles) | No page added. The count stays five, which already meets the threshold (S1). |
| options-ui-§21 (labels) | New headings are sentence case. *Minimum toast quality* is sentence case with no unit. The Prices tail follows *Needs …* with the parent's location. The S2 fixes bring six strings to *the General page > …*. |
| options-ui-§22 (hidden sections) | Not touched: no `shownWhen` or `disabledIf` changes. The Tooltip rows keep `disabledIf = offBlock`, and the Farm offer rows keep `offerOff`. |
| options-ui-§17 (class-color companion) | No color row moves. |
| options-ui-§18, anti-pattern #75 (reorder lists) | The container editor and the AH price table are not touched. |
| options-ui-§14 (banner, row stamping) | The Toasts banner and its four acts stay. Every row stays stamped to the page that draws it. The ratified Presets row is not touched. |
| skinning-§3 (Skin tab) | Not touched: still immediately before Keybindings. |
| preview-mode (test mode switch) | Not touched. |
| launcher-§6 (default keys) | Not touched (the ratified `CTRL-ALT-L` row stands). |
| savedvariables | No path, default or stored shape changes, so there is no migration step and no `NS.SCHEMA_VERSION` move. |
| testing-§5 (case inventory, badge) | Phase 2b adds pinning cases, so it regenerates `docs/test-cases.md` and the README badge. |
| documentation-§3 (doc homes) | The layout lives in `docs/settings-panel.md`, the row tables in `docs/schema.md`, and the in-game checks in `docs/smoke-tests.md`. Phase 2b updates all three. |

Nothing in the proposal deviates, so it needs no new register row.

## 4. Trade-offs

| Trade-off | Choice | Why |
|---|---|---|
| Split Toasts > Behavior back into *Content* and *Behavior* (8 tabs, at the ceiling) | **No.** A fourth subsection instead. | F28 (`4abaf5c`, *N3.3a: Regroup the Toasts tabs*) merged the old Content tab into Behavior. That is a recorded owner ruling, and the defect is the missing heading, not the tab. |
| Move Style's *Size* rows (Row height, Padding) beside Width and Gap in General > Placement | **No.** | F28 put Width and Gap on General and kept "the remaining size rows" on Style, by name. Style stays long (43 rows per feed), but each subject has its heading. |
| Rename the General page's *Interface* tab | **No.** | The strip's names and order are shared with Ka0s Bank Ledger (item 020, XC-26, recorded above `GENERAL_TABS` in `settings/Panel.lua`). *History* is options-ui-§21's family name for a data-lifetime tab, and the *History window* heading already names the window. A rename would make the two addons differ for a small gain. |
| Tabs against subsections | Subsections throughout. | Every page already has the tabs its subjects need. A new tab would lengthen strips to buy what a heading gives. |
| Defaults blast radius | Unchanged on every page. | No row changes page. The Farm split keeps `settings.farm.keep` on the Farm page under its resetExempt veto, and its Defaults tooltip already says so. |
| Library-owned words | None touched. | The composed Master controls, Style, Countdown and Skin rows keep the library's words. No upstream issue is needed. |
| Cross-addon consistency | No shared page or tab is renamed. | Tooltip, Toasts and Farm are this addon's alone. |
| Test churn | Small and named. | `tests/test_holdings_tip.lua:571` (asserts `subgroup == nil` on Tooltip > General) and `tests/test_farm_offer.lua:615` (*Session* for every General leaf) move with the layout. Toasts > Behavior's subsections are pinned by no case today (`tests/test_panel_toasts.lua:509` pins Style's). Phase 2b adds one strip-order case per changed tab, each with a `-- red under:` comment. No case here only ever exercised a first tab: every one moved is a schema-row assertion. |
| Smoke records | Three layout rows owe a new sign-off. | **TIP-6** (*The General tab's switches*), **FARM-24** (*the five session rows sit under Session*) and **TOAST-23** (*Show tooltip on hover … on that feed's Behavior*, whose step path gains *> On screen*) are rewritten. Other rows only need their step paths updated. |

## 5. Side findings (reported, changed only on the owner's word)

- **S1. options-ui-§4: five sub-pages, counting Profiles.** General, Tooltip, Toasts, Farm and Profiles
  meet the "≥5 options sub-panels" SHOULD for a load-on-demand options addon, and no
  `LootHistory_Options.toc` exists. The register has no row for it. The standard's own sentence "None
  of the current Ka0s addons need this" (options-ui-§4) is now out of date. This proposal adds no page.
  Filed as a standard gap for P4.
- **S2. options-ui-§21 location strays.** The addon has a General **tab** on three pages, so these six strings
  must read *the General page > …*: `settings/SchemaGeneral.lua:170` (*Multiplied by Master scale on
  General > Master controls.*), `settings/SchemaFarm.lua:124` (*Lock frame on the Master controls tab*),
  `modules/FarmPanel.lua:207` and `modules/FarmDetails.lua:864` (*(General > Capture)*), and
  `modules/BrowserTable.lua:1190`, `:1197` (chat route lines *Manage in Settings > General > Filters > …*).
- **S3. Documentation drift.** `docs/settings-panel.md:164` says the Toasts strip has six tabs, but it has
  seven: General, Presets, Layout, Style, Motion, Countdown, Behavior. `docs/smoke-tests.md:2630` (TOAST
  intro) lists six without Presets. `docs/smoke-tests.md:2744` (TOAST-15) ticks *Loot and money alert
  toasts* "on Behavior", but the row has been on General since N3.3a (`4abaf5c`). Phase 2b touches all
  three files anyway, so it can fix these along the way if the owner agrees (folded into Q1).
- **S4. Library: a trailing unheaded row is silent.** LibKa0s's flow engine draws a row with no `subgroup` that
  follows a subgrouped run under the previous heading, and reports nothing (`startSubgroup`,
  `libs/LibKa0s/OptionsFlow.lua:107`). That is how D1 shipped. Filed as a library gap for P4. The fix
  here does not depend on it.

## 6. Open decisions

Each comes with a recommendation. Everything else above is Claude's call.

- **Q1. Fix S2 (six location strays) and S3 (three doc drifts) in the same Phase 2b change?**
  Recommended: **yes.** It changes words only, moves no path, and Phase 2b edits the same files.
- **Q2. Relabel the toast row *Minimum quality* as *Minimum toast quality*?** Recommended: **yes.** It
  ends the clash with Capture's *Minimum quality* (D3), and its tooltip already says recording is not
  changed. The other option is to keep the label and rely on the tooltip.
- **Q3. Approve the layout above (sections 2 and 3) for Phase 2b?** Recommended: **yes.**
