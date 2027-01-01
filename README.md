# Loot History (Retail and Forever)

![Interface](https://img.shields.io/badge/Midnight-12.1.7-purple)
![Interface](https://img.shields.io/badge/Forever-1.60.1-brown)
![CurseForge Version](https://img.shields.io/curseforge/v/1607560)
<br>
[![License](https://img.shields.io/badge/License-MIT-orange)](LICENSE)
[![Standard](https://img.shields.io/badge/Ka0s-WoW_Addon_Standard-yellow)](https://github.com/tusharsaxena/WowAddonStandards)
[![Tests](https://img.shields.io/badge/Tests-4076%2F4076_passing-green)](docs/automated-tests/RESULTS.md)

![Loot History: Every item you loot, and where it came from](https://media.forgecdn.net/attachments/2583/768/loothistory-showcase-webp.webp)

Loot History is a passive loot tracker for World of Warcraft. It records every item you pick up and works out where it came from: a kill, a chest, the mailbox, the auction house. Open its window to read back your loot, or its **Insights** page to see it broken down by source, value and quality. A **Gold** tab keeps count of what all your characters hold, earn and spend. As you play, toasts pop up for what you just gained, and farm mode times a farming run and tells you what it earned per hour.

The history is account-wide: every character writes to and reads from the same log, and it survives reloads and logouts. You pick a minimum quality, and anything below it is ignored. Each item is filed under one of these sources:

| Source | What it covers |
| ------ | -------------- |
| Kill | Looting a creature you killed |
| Container | Opening a chest, lockbox, or lootable object |
| Mythic+ | End-of-run and Great Vault chests (Retail only) |
| Bonus Roll | Items from a bonus roll (Retail only) |
| Roll | Items you won on a group-loot roll |
| Quest | Quest rewards |
| Trade | Items received in a trade |
| Mail | Items taken from the mailbox |
| Auction House | Items won at auction |
| Vendor | Items bought from a vendor |
| Craft | Items you created by crafting |
| Refund | Items returned to you by a refund |
| Disenchant / Milling / Prospecting | Items produced by those actions (Milling and Prospecting on Retail only) |
| Fishing | What you catch right after you cast Fishing |
| Gathering | Herbs and ore: the node's loot window right after you cast Herb Gathering or Mining |
| Other | Anything that arrived with no clear source |

Supports Retail and WoW Forever.

## Screenshots

**_Every item, every source_**

![Every item, every source](https://media.forgecdn.net/attachments/2583/769/loothistory-showcase-01-jpg.jpg)

**_Your loot, broken down_**

![Your loot, broken down](https://media.forgecdn.net/attachments/2583/770/loothistory-showcase-02-jpg.jpg)

**_Chart anything over time_**

![Chart anything over time](https://media.forgecdn.net/attachments/2583/771/loothistory-showcase-03-jpg.jpg)

**_Every gain, as it lands_**

![Every gain, as it lands](https://media.forgecdn.net/attachments/2583/772/loothistory-showcase-04-jpg.jpg)

**_All you own, in one list_**

![All you own, in one list](https://media.forgecdn.net/attachments/2583/773/loothistory-showcase-05-jpg.jpg)

**_Who has it, and where_**

![Who has it, and where](https://media.forgecdn.net/attachments/2583/774/loothistory-showcase-06-jpg.jpg)

**_All your gold, by character_**

![All your gold, by character](https://media.forgecdn.net/attachments/2583/775/loothistory-showcase-07-jpg.jpg)

**_Where your gold comes and goes_**

![Where your gold comes and goes](https://media.forgecdn.net/attachments/2583/776/loothistory-showcase-08-jpg.jpg)

**_How you make your gold_**

![How you make your gold](https://media.forgecdn.net/attachments/2583/777/loothistory-showcase-09-jpg.jpg)

**_Your gold, one hover away_**

![Your gold, one hover away](https://media.forgecdn.net/attachments/2583/778/loothistory-showcase-10-jpg.jpg)

**_What your farm earns per hour_**

![What your farm earns per hour](https://media.forgecdn.net/attachments/2583/779/loothistory-showcase-11-jpg.jpg)

**_Every run, compared_**

![Every run, compared](https://media.forgecdn.net/attachments/2583/780/loothistory-showcase-12-jpg.jpg)

**_Where farming pays best_**

![Where farming pays best](https://media.forgecdn.net/attachments/2583/781/loothistory-showcase-13-jpg.jpg)

**_Nine skins, one click_**

![Nine skins, one click](https://media.forgecdn.net/attachments/2583/782/loothistory-showcase-14-jpg.jpg)

## Usage

### Getting started

There's nothing to set up: Loot History records from the moment you log in. A new profile shows two windows once, **Choose a toast preset** and then **Choose a skin**; pick something or close them. After that you'll see only a minimap button. Left-click it for the settings, right-click it for a menu with **Enabled**, **Locked**, **Test mode**, **Show window**, **Sim mode**, **Farm session** and **Gold**.

What gets recorded is set on the **Capture** tab: **Minimum quality**, which sources count under **Record data from**, whether quest items, currency, reputation and (on Retail) appearances are kept, and **Ignore ammunition used up in combat**, which is on by default on WoW Forever and drops only the ammunition you shoot or throw. `/lh disable` stops the addon watching for loot and `/lh enable` turns it back on. `/lh purge` deletes your whole history, after asking first.

### The History window

Open the History window with **Show window**, `/lh toggle` (or `/lh history`), or a key you bind to **Toggle history browser** under Options > Keybindings > Ka0s Loot History. `/lh show` and `/lh hide` only open or only close it. Drag it by its title bar, size it from the bottom-right corner, lock it with the padlock, and fold it to its title bar with the minimize mark beside the gear. Windows and displays fade in and out; the settings' **Window** tab sets how fast, or turns it off, and its **Tool window scale** resizes the export, icon, skin picker, simulator and debug windows. `/lh lock` and `/lh unlock` (or **Lock frame** on Master controls) lock the window, the toasts and the farm panel together; add `history`, `toast` or `farm` for that part alone. The window has three tabs, **Loot**, **Gold** and **Farm**, each with its own pages. Loot holds the Browser, Timeline, Holdings and Insights pages. On Browser, click a header to sort, and narrow the rows with the filter bar (date, quality, type, source, zone, character and more), the search box and **Group by**. Each page keeps its own filters, and only a view you **Save** survives to your next session; **Clear** goes back to it and **Reset** forgets it. Shift-click a row to link it in chat, or right-click it for **Show in Timeline**, **Blacklist item** and **Delete**.

### Insights and Timeline

Each tab ends with an Insights page. Loot's breaks your loot down by source, value, quality and character, with currency, reputation and, on Retail, appearances. Gold's shows where your gold comes from, where it goes and when you earn it, and Farm's adds up your saved farm sessions. Loot's Timeline charts gold, a currency or an item over time: a Total line, a line per character and, on Retail, the Warband, with daily gained and lost bars. Pick **Account** under Character for one line of everything you own. Every page has an **Export** button that writes CSV, TSV, Markdown or plain text (Browser's rows: CSV or TSV) in a box you copy from.

### Holdings

Holdings shows who holds how many of each thing, and where: a column for each place (bags, bank, mail, auctions, worn gear and, on Retail, the warband bank), then the total, its value and when each character was last seen. Click an item to list its holders.

Item and currency tooltips get the same as a **Loot History: Holdings** block. Your own counts are live; an alt's are from the last time it played. Press **Open in Loot History** over a tooltip (`Ctrl-Alt-L`, unless you already use that key) to open the Holdings page on that item. The block needs **Track holdings and losses**; the **Tooltip** settings page changes it or turns it off. From chat, `/lh holdings ore` writes what you hold with "ore" in the name, and how many of each, in the debug window. It stops at ten, in alphabetical order.

### Gold

The Gold tab has four pages: **Summary** lists each character's gold and what it made, **Income & Expenses** says where the gold came from and went, **Timeline** draws your balance day by day, a line per character or one for the account, and **Insights** sums a period up. They open on all time and every character; pick a shorter period, down to this session, or one character. Gold you mail, trade or bank between your own characters isn't counted as earned or spent. `/lh gold` opens the tab, and `/lh gold income`, `timeline` or `insights` opens that page. A broker display can show your gold too: add **Loot History: Gold** to it, hover for every character and the last 30 days, and right-click for its settings. The History table lists no single money gains; its **All Data** export has them.

### Toasts

As you play, a toast card slides onto the screen for each thing you gain: items, money, currencies, reputation, new appearances, experience and skill-ups. It shows the count, source, value and item level, with a green *+13* when an item beats what you wear by that many levels. Mounts, legendaries, upgrades and new looks glow and can play a sound. Toasts show everything you gain, even what the history leaves out, and have their own **Minimum toast quality** and sources to hide. Hover a card to hold the feed still, click it to search History for the item, shift-click to link it, ctrl-click to try it on and right-click to dismiss it.

A new profile has two feeds, **Loot** near the bottom right and **Progress** (reputation, experience and skill-ups) near the top, and you can turn on a third. The **Toasts** settings page sets up one feed at a time: its place, its slots, its look and motion, and what it shows. `/lh toast unlock`, `lock` and `test` act on every feed at once. **Hide loot and money alerts**, off by default, hides the game's own loot and money pop-ups. **Apply preset…** on the **Presets** tab, or `/lh toast preset expert`, replaces your feeds with one of four presets, from **Simple** to **Expert**. `/lh preset toast expert` does the same, and either form without a name opens the preset picker.

### Farm mode

For a farming run, type `/lh farm start` or press a key bound to **Start or finish farm session**. A small panel shows the zone, a clock, and the run's vendor and auction value with the take per hour; **Net** takes off repairs, vendor buys and AH deposits. The clock stops while you're AFK or after five minutes with no loot, and `/lh farm pause` and `resume` stop it by hand. A `/reload` keeps the session; logging out finishes it. `/lh farm finish` saves the run (unless it gained nothing) and shows a summary with **Details** and **Discard…**. The Details window's **Kills** tab lists each kill and what it dropped. The panel's **Sessions** button and the Farm tab's **Sessions** page list saved runs; a gold star marks the best run per hour in each zone, a blue star the best of them all. `/lh farm`, the stopwatch in the History window's title bar or a key bound to **Toggle farm session** shows or hides the panel. Costs need **Track holdings and losses** and **Record gold**.

Sessions also start on their own: after a few loots, which count, or when you enter a dungeon, raid, delve, battleground or arena. To start them all yourself, turn off **Start farm sessions automatically** under **Farm > Auto start**; entering an instance then asks first. One ends when you've been idle a while, and three loots in a row in another zone start a new one. A small mark in the lists shows which.

### Test mode, simulations and skins

To see it all before you have loot, `/lh test` (or **Test mode** on Master controls) fills every part with sample data, the gold broker's tooltip included, marked by an amber strip; `/lh test history`, `toast`, `farm` or `tooltip` tests that part alone. Combat turns it off. `/lh sim start loot` runs an invented kill, lockbox and quest through the real recording, a second apart, from a panel beside the window that lists the other scenarios. A simulation only starts when you're solo, out of combat and outside instances, stops if anything real happens and saves nothing; `/lh sim stop` ends it. `/lh skin` opens the **Choose a skin** window: hover or select one of the nine to preview it, then press **Apply** to keep it, or close the window to put things back.

Everything else is on the addon's page under Settings → AddOns, which `/lh` (or `/lh config`) opens, and `/lh help` lists every command; `/loothistory` works anywhere `/lh` does.

## How attribution works

The game tells addons about each item you receive through the loot message, the one that puts "You receive loot" in your chat. It says what arrived but not where from, so a kill, a chest and a mail attachment all look the same.

So when an item arrives, the addon looks at what you were just doing. Killing a creature leaves a signal it can read at the moment the loot lands. So do opening a container, turning in a quest, taking mail, trading, buying from a vendor, winning an auction and finishing a Mythic+ run.

If there's a signal, the item goes under that source, and that's how most items are filed. If nothing says where the item came from, it goes under **Other**. The addon keeps it rather than dropping it, since a record with a guessed source beats no record. A row whose source is a guess says *Source inferred (uncertain)* in its tooltip, so you can tell the guesses apart. Everything from one loot window gets the same source, so a full chest of drops lands together.

### Reputation and appearances

Reputation is recorded too. Each gain or loss is a **Reputation** row with the faction, the amount and the standing it left you at. A quest's reputation reads Quest, and reputation from a pull reads Kill, with kills less than a minute apart folded into one growing row. On Retail, each appearance you add to your transmog collection is an **Appearance** row named for its item, marked when the look is new to you, and a refund that takes one away is a loss. Neither counts toward loot value, and **Minimum quality** doesn't apply to them.

### What a drop was worth

The addon also notes what an item is worth at the moment it arrives, because a price looked up later is a price from a different day.

If you have **Auctionator**, **TSM** or **OribosExchange** installed, the addon reads an auction price for each item the moment you loot it. One of them is enough. With none installed, it skips pricing.

You decide which prices count. The **AH price** tab in the settings lists every price your installed addons can supply in one table (TSM's market value alongside its region average, for instance). Tick the ones you want and drag them by the handle on each row into the order you trust them in. When more than one has a price for an item, the highest-ranked ticked source wins. Unticked sources, and any whose addon isn't installed, drop to the bottom.

The value shown throughout the Loot table and Insights is the higher of an item's vendor sell price and its auction price. Nothing ever shows as worth less than a vendor would pay for it.

## FAQ

| Question | Answer |
|----------|--------|
| Does this track loot for my whole account or just one character? | The whole account. There's one shared history with a Character column, and every character adds to and reads from the same log. |
| Can I use different settings on different characters? | Yes. Settings live in profiles, and every character starts on the shared **Default** one. Pick, create, copy or reset a profile on the **Profiles** page in the settings, or switch from chat with `/lh profile name` (a bare `/lh profile` lists them). Your loot history is shared by every profile, so switching never hides or deletes a record. **Keep history for** is shared too: it is one setting for the whole account, so a profile switch never changes what gets cleared out. |
| Does it record other players' loot? | No. Only items **you** pick up. |
| What does "Source inferred (uncertain)" in a row's tooltip mean? | The addon couldn't tell for sure where that item came from, so its source is a guess. When it can't be worked out at all, the item is still kept, under **Other**. |
| Which sources can I toggle on or off? | Every source in the table at the top, under **Capture > Record data from** in the settings. WoW Forever has no Mythic+, bonus rolls, Milling or Prospecting, so those four are not offered there. |
| Will raising the quality threshold hide items I already looted? | No. The threshold only applies to new items. What you've already recorded stays until the retention setting clears it or you delete it by hand. |
| Do I need another addon to see auction values? | Only if you want them. Prices come from **Auctionator**, **TSM** or **OribosExchange** if you have one installed. With none, every value falls back to the vendor sell price. The value shown is always the higher of the two. |
| How do I stop tracking one specific item, or force-track one below my threshold? | Use the **Filters** tab in settings. Blacklist an item (by id, name or a shift-clicked link) to skip it from now on. Whitelist one to always record it, even if it's below **Minimum quality**, from a source unticked under **Capture > Record data from**, or a quest item. Both lists only affect future loots and never touch rows you already have. |
| Does Export send my loot anywhere? | No. It opens a box with the text for you to copy by hand. Nothing leaves the game. |
| How long is everything kept? | Loot records stay for 90 days unless you change **Keep history for** on the settings' **History** tab. Gold and your saved farm sessions are kept for good; only a session's **Log** and **Kills** tabs are cleared with the old records. |
| How do I wipe everything and start clean? | `/lh purge` deletes all history, and asks you to confirm first. To reset your settings but keep the history, use `/lh resetall`, or **Reset all settings** on the Master controls tab. Both reset only the profile you're on. |
| What is `/lh test` for? | It shows sample data in every part (Loot, Insights and Gold, the toasts, the farm windows and sessions, and the holdings tooltip), so you can see how they look before you have real loot. The **Test mode** box on Master controls is the same switch. For one part alone, name it: `/lh history test`, `/lh toast test`, `/lh farm test` or `/lh tooltip test` (or `/lh test history` and so on). `/lh toast test edge` shows the rarer toasts instead: a reputation loss, a level-up, and a currency and a skill-up at their caps. It's never saved, and it clears when you run the command again, untick the box, or enter combat. |
| Does `/lh sim` change my history? | No. A simulation records into a scratch copy that's thrown away when it stops, so your history, holdings and Timeline are exactly as they were. While it runs, purging, deleting a row and forgetting a character are refused. |

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| Nothing is being recorded. | Check that **Master controls > Enable Loot History** is on. If you expect grays or whites, lower **Capture > Minimum quality**. The source may be turned off under **Record data from**. Quest items are skipped by default, so uncheck **Capture > Exclude quest items** if you want them. The item may also be blacklisted on the **Filters** tab. |
| The minimap button is gone. | It's hidden. Tick **Master controls > Minimap button** back on, or open the window with `/lh toggle`. |
| An item landed under the wrong source (or "Other"). | When nothing tells the addon where an item came from, it falls back to **Other**, and the row's tooltip says *Source inferred (uncertain)*. To see how the next one gets filed, type `/lh debug on` before you loot, then open the debug console with `/lh debug`. |
| The AH price / value column is blank, or just matches the vendor price. | You need **Auctionator**, **TSM** or **OribosExchange** installed, **AH price > Enable AH pricing** on, and at least one price source ticked. Even then, a price only shows up once that addon actually has one for the item, which is usually after its next scan. Until then the value falls back to the vendor sell price. |
| I clicked Export but nothing was copied. | The addon can't write to your system clipboard. A box opens with the text already selected: press **Ctrl+C** to copy, then **Esc** to close. |
| An item I don't want keeps being recorded. | Blacklist it on the **Filters** tab. Type its id or name, or shift-click its link into the box. Future loots are skipped, and rows you already have stay until you delete them. |
| Rows are missing from the table. | A column filter or the search box is probably narrowing it. Press **Clear** on the filter bar to go back to your saved view, or **Reset** to drop it and every filter. Filters and sorting only carry over between sessions if you pressed **Save**. |
| `/lh debug on` doesn't open the debug window. | `on` / `off` control debug **logging**, not the window. Logging is session-only and switches off again after every reload. To show the window, use `/lh debug` with no argument, or the **Master controls > Debug console** toggle. Logging runs fine with the window closed. |
| The window is off-screen or the wrong size. | The addon remembers position, size and scale per profile. Adjust **Interface > Window scale**, or drag the window back into view. |
| Something looks wrong and I want to report it. | Follow [Reporting a bug](#reporting-a-bug) below. |

## Reporting a bug

- Type `/lh debug on` and reproduce the bug.
- Type `/lh diagnostics`.
- If the debug window isn't open, open it with `/lh debug`. Press **Copy**, copy the entire output, and include it with your bug report.

The report is added after the debug trace in the same window, so one copy carries both.

## Issues and feature requests

Bugs and feature requests are tracked at [github.com/tusharsaxena/LootHistory/issues](https://github.com/tusharsaxena/LootHistory/issues). Please file them there rather than in comments. That's where the project's to-do list lives.

## Version History

| Version | Date | Highlights |
|---------|------|------------|
| 2.3.0 | 2027-01-02 | - Added a Gold tab: what each character holds, where your gold comes from and goes, and your balance day by day. A broker display can show it too<br>- Farm sessions now start on their own after a few loots, or when you enter a dungeon, raid, delve, battleground or arena. Turn this off under Farm > Auto start<br>- Keep history for now defaults to 90 days, and a stored 30 moves to 90. Gold and saved farm sessions are kept for good, so the Sessions kept per character setting is gone. A shorter time is saved only after you confirm it<br>- The History window now has three tabs, Loot, Gold and Farm, each with its own pages and its own Insights. The loot table is the Browser page under Loot, and its Insights has a new chart of when you loot<br>- Added settings for the date and time format, the volume slider that toast and farm sounds follow, and the farm panel's own scale, opacity and Hide in combat |
| 2.2.0 | 2026-12-26 | - The History window opens and searches faster on a long history: it gets ready a few seconds after you log in, keeps its list between visits, and adds new loot to the list instead of rebuilding it<br>- Exports are written a slice at a time behind a progress button, and the Insights totals build behind a loading line, so a large history no longer stalls the game<br>- The Holdings tab draws only the lines on screen, and the holdings tooltip's lines take their colors from your skin<br>- Logging in during a fight puts off the login cleanup until the fight is over<br>- Added Announce load-time indexing in chat (General → Interface), on by default |
| 2.1.0 | 2026-12-17 | - Farm sessions gained a Kills tab in the Details window, a Vendor / AH price switch, grouping by zone, day or week, and a blue star on your best run. Farm Insights moved to its own tab<br>- The Holdings tab was laid out around who holds how many of an item and where, and now opens on every character<br>- The History and farm Details windows fold to their title bars, and every window fades in and out, set on the new Window tab<br>- Toasts can show the item's own icon. Fixed Fish caught missing catches, and Open in Loot History listing items that only share part of a name<br>- On WoW Forever, Ignore ammunition now skips only ammunition used up in combat, so arrows you buy, mail, sell or bank are recorded |
| 2.0.0 | 2026-12-13 | - Added WoW Forever support from the same download. Forever has no Mythic+, bonus rolls, Milling, Prospecting or warband bank, and leaves arrows, bullets and thrown weapons out of the history by default<br>- Added loot toasts, a card on screen for everything you gain, in up to three feeds you place and style on the new Toasts page. Four presets set up every feed at once<br>- Added farm mode, which times a farming run in a small panel (`/lh farm start`) and shows what it earns per hour. Saved sessions get a Details window and a Farm tab in the History window<br>- Item and currency tooltips gained a list of who on your account holds each one and where. Reputation changes, new appearances on Retail, fishing and gathering were added to what gets recorded<br>- Added nine skins, a simulator, test mode and locks for each part, export from every tab and new key bindings. Fixed gear moved onto your character being recorded as a transfer, and updated for game patch 12.1.7 |
| 1.5.0 | 2026-10-09 | - New Holdings tab shows what each character and the warband bank hold across bags, bank, equipped gear, currencies and gold<br>- Records gains and losses as well as loot: mail, auction posts and sales, trades, warband deposits and moves between your characters, each with a reason and a Direction column<br>- New Timeline tab charts how much of an item, currency or gold you held over time, with daily in/out bars<br>- Settings live in profiles, with a Profiles page and `/lh profile`; loot history stays account-wide. Each tab now saves its own filter view, Search suggests items as you type, and Holdings groups by quality, type or character<br>- If you upgrade with history already recorded, a one-time popup offers to reset it so gains and losses start from a clean slate. You can export first, and nothing is deleted unless you confirm |
| 1.4.0 | 2026-09-27 | - Left-click the minimap button to open settings, right-click it for Enabled, Locked, Test mode and Show window, and hover over it to see the status and record count<br>- New `/lh enable` and `/lh disable` commands and a Test mode box on Master controls. Turning the addon off now stops it watching for loot entirely<br>- New `/lh diagnostics` command and a "Reporting a bug" guide<br>- The blacklist, whitelist and currency lists on the Filters tab take item names and suggest them as you type<br>- Fixes: shortening "Keep history for" asks before it deletes records, boss loot keeps its kill source for a short grace window, the Mythic+ context clears when you leave, a hidden minimap button stays hidden through resets, and Lock frame also stops resizing |
| 1.3.0 | 2026-09-10 | - **General** and **Filters** are now tab strips, with price sources reordered by drag and a **Master controls** group<br>- Fixed the auction-house status colors rendering muted instead of saturated<br>- Attribution wiring and the lifecycle kick gained guard rails against a half-built window<br>- The saved-data byte estimate now counts every field it declares<br>- Updated for game patch 12.1.0 |
| 1.2.0 | 2026-07-26 | - **Currency capture** — currencies recorded as their own rows with a dedicated Insights section, in-game tooltips, quality colors, and blacklisting<br>- **Insights dashboard overhaul** — Loot/Currency sections, per-character companion charts, refreshed source palette and legends<br>- **More loot sources** — Bonus Roll, Craft, Roll, Refund<br>- **Removed Export to AI** — Export to CSV remains for History and Insights |
| 1.1.0 | 2026-07-20 | - **Export to AI** report (Claude — Desktop, Code, and Web); **auction-house values** via Auctionator / TSM / OribosExchange, shown in a new AH Price column with its own settings page; **Blacklist / Whitelist** item filters; a **shared** History/Insights filter bar with new **Bound** and **Sub-Type** filters and **Group by Type**; Insights valued at market price. Plus settings-panel polish — the scrollbar no longer shifts the layout between pages, and Reset All / Purge are no longer clipped. |
| 1.0.2 | 2026-07-12 | - **Exclude quest items** — a new opt-out setting (on by default) that skips the temporary items you pick up during quests. Uncheck it to record them too. |
| 1.0.1 | 2026-07-12 | - Maintenance republish — a packaging-only change to refresh the CurseForge listing. No functional changes. |
| 1.0.0 | 2026-07-12 | - Initial release: passive loot capture with source attribution and a Certain/Inferred confidence marker; account-wide history with a Character column; a standalone browser with filters (quality, type, source, zone, character), name search, sorting, and grouping; an Insights tab with breakdowns and highlights; a settings panel with full `/lh` slash support and per-source toggles; and a minimap button. |

## Credits

The addon's icons, and the glyphs the Tooltip page's icon browser offers on its Glyphs tab, come from
three icon sets, each shipped with its license beside its art:

- **Open Iconic**, by Waybury, MIT license (<https://github.com/iconic/open-iconic>): the row menus,
  column sort arrows and group chevrons in the Loot and Holdings tables, the Bound lock, the
  History window's lock and unlock marks, the minimize and expand marks on the History and session
  Details windows' title bars, the farm panel's minimize, expand, running and paused
  marks, the farm session lists' best-per-zone star, the timer on farm sessions that started on their
  own, the dropdown chevron and checkbox tick, the
  spreadsheet mark on the export window's Export button, which shows for CSV and TSV, the settings
  page's tick, info and drag-handle marks, the window close buttons and settings gears, the skin
  picker's eye and gear, the Tooltip page's clear mark and its icon browser's
  search mark, the debug console's copy and clear buttons, and the small marks beside skinned controls.
- **Phosphor** (the Fill weight), by Phosphor Icons, MIT license (<https://phosphoricons.com>): the
  farm session stopwatch, `timer`, on the History window's title bar and the farm panel's, and the up
  and down arrows beside gold changes on a broker display.
- **Game-icons.net**, CC BY 3.0 (<https://game-icons.net>), by Andy Meneely, Aussiesim, Carl Olsen,
  Caro Asercion, Cathelineau, Catsu, DarkZaitzev, Delapouite, Faithtoken, Felbrigg, GeneralAce135,
  Guard13007, HeavenlyDog, Irongamer, John Colburn, John Redman, Kier Heyl, Lorc, Lord Berandas,
  Lucas, Pepijn Poolman, Pierre Leducq, PriorBlue, Quoting, Rihlsul, Sbed, SeregaCthtuf, Skoll,
  Sparker, SpencerDub, Starseeker, Viscious Speed, Willdabeast, Zajkonur and Zeromancer. The marks
  were rasterized to 64×64, their background square removed and recolored white so the game can tint
  them; `AUTHORS.txt` names each mark's author, and the icon browser's tooltip does too.
