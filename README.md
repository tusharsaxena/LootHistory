# Loot History (Retail and Forever)

![Interface](https://img.shields.io/badge/Midnight-12.1.7-purple)
![Interface](https://img.shields.io/badge/Forever-1.60.1-brown)
![CurseForge Version](https://img.shields.io/curseforge/v/1607560)
<br>
![License](https://img.shields.io/badge/License-MIT-orange)
![Standard](https://img.shields.io/badge/Ka0s-WoW_Addon_Standard-yellow)
![Tests](https://img.shields.io/badge/Tests-3514%2F3514_passing-green)

![Loot History: Every item you loot, and where it came from](https://media.forgecdn.net/attachments/2385/465/loothistory-showcase-gif.gif)

Loot History is a passive loot tracker for World of Warcraft. It records every item you pick up and works out where it came from: a kill, a chest, the mailbox, the auction house. Open its window to read back your loot, or its **History Insights** tab to see it broken down by source, value and quality. As you play, toasts pop up for what you just gained, and farm mode times a farming run and tells you what it earned per hour.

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
| Fishing | What you catch fishing: the loot window right after you cast Fishing |
| Gathering | Herbs and ore: the node's loot window right after you cast Herb Gathering or Mining |
| Other | Anything that arrived with no clear source |

Supports Retail and WoW Forever.

## Screenshots

**_Every item, every source_**

![Every item, every source](https://media.forgecdn.net/attachments/2385/466/loothistory-showcase-01-jpg.jpg)

**_Your loot, broken down_**

![Your loot, broken down](https://media.forgecdn.net/attachments/2385/467/loothistory-showcase-02-jpg.jpg)

**_Chart anything over time_**

![Chart anything over time](https://media.forgecdn.net/attachments/2385/468/loothistory-showcase-03-jpg.jpg)

**_Every gain, as it lands_**

![Every gain, as it lands](https://media.forgecdn.net/attachments/2385/469/loothistory-showcase-04-jpg.jpg)

**_What your farm earns per hour_**

![What your farm earns per hour](https://media.forgecdn.net/attachments/2385/470/loothistory-showcase-05-jpg.jpg)

**_Every run, compared_**

![Every run, compared](https://media.forgecdn.net/attachments/2385/471/loothistory-showcase-06-jpg.jpg)

**_All you own, in one list_**

![All you own, in one list](https://media.forgecdn.net/attachments/2385/472/loothistory-showcase-07-jpg.jpg)

**_Where farming pays best_**

![Where farming pays best](https://media.forgecdn.net/attachments/2385/473/loothistory-showcase-08-jpg.jpg)

**_Nine skins, one click_**

![Nine skins, one click](https://media.forgecdn.net/attachments/2385/474/loothistory-showcase-09-jpg.jpg)

## Usage

There's nothing to set up: Loot History records from the moment you log in. A new profile shows two windows once, **Choose a toast preset** and then **Choose a skin**; pick something or close them. After that you'll see only a minimap button. Left-click it for the settings, right-click it for a menu with **Enabled**, **Locked**, **Test mode**, **Show window**, **Sim mode** and **Farm session**.

Open the History window with **Show window**, `/lh toggle`, or a key you bind to **Toggle history browser** under Options > Keybindings > Ka0s Loot History (it has none until you pick one). Drag it by its title bar, size it from the bottom-right corner, and lock it with the padlock in the title bar. The minimize mark beside the gear folds it to its title bar and back. Every window fades in and out; the settings' **Window** tab turns **Fade windows and displays** off or sets the **Fade-in duration (s)** and **Fade-out duration (s)** (0 is instant). `/lh lock` and `/lh unlock` (or **Lock frame** on Master controls) lock the window, the toasts and the farm panel together. The window has six tabs: History, History Insights, Timeline, Holdings, Farm and Farm Insights. On History, click a header to sort, and narrow the rows with the filter bar (date, quality, type, source, zone, character and more), the search box and **Group by**. Each tab keeps its own filters, and only a view you **Save** survives to your next session; **Clear** goes back to it and **Reset** forgets it. Shift-click a row to link it in chat, or right-click it for **Show in Timeline**, **Blacklist item** and **Delete**. Blacklisting skips future loots of the item but keeps the row, so delete that too if you want it gone.

History Insights breaks your loot down by source, value, quality and character, with sections for currency, reputation and, on Retail, the appearances each character collected. Timeline charts gold, a currency or an item over time: a Total line, a line per character and the Warband (the Account on WoW Forever), with daily gained and lost bars. **Keep Timeline history for**, on the settings' History tab, sets how long it remembers. Every tab has an **Export** button that writes all your data or just the current view as CSV, TSV, Markdown or plain text (History's rows as CSV or TSV only). It opens a box with the text selected for you to copy with Ctrl+C.

Holdings shows who holds how many of each thing, and where: a column for each place (bags, bank, mail, auctions, worn gear and, on Retail, the warband bank), then the total, its value and how long ago each character was last seen. Click an item to list its holders; hover it for its tooltip and AH price. Only the places someone uses appear, and on a narrow window the extra columns step aside so Name and Total stay.

Item and currency tooltips also get a **Loot History: Holdings** block: a line per character, plus the Warband, with counts for bags, worn gear, bank, mail, auction house and, on Retail, the warband bank. Your own counts are live; an alt's are from the last time it played. Press **Open in Loot History** over a tooltip (`Ctrl-Alt-L`, unless you already use that key) to open the Holdings tab on that item. The block needs **Track holdings and losses**, and the **Tooltip** settings page turns it off, shows it only while a modifier is held, or changes its lines and layout. From chat, `/lh holdings ore` lists your ten biggest holdings with "ore" in the name, in the debug window.

As you play, a toast card slides onto the screen for each thing you gain: items, money, currencies, reputation gained or lost, new appearances, experience and skill-ups. It shows how many you got and now hold, the source, the value and the item level, with a green *+13* when an item beats what you wear in that slot by that many levels. Mounts, legendaries, upgrades and new looks glow and can play a sound, and repeats within a few seconds add to the card already showing. Toasts show everything you gain, even what the history leaves out, and have their own **Minimum toast quality** and sources to hide. Hover a card to hold the feed still, click it to search History for the item, shift-click to link it, ctrl-click to try it on and right-click to dismiss it.

A new profile has two feeds, **Loot** near the bottom right and **Progress** (reputation, experience and skill-ups) near the top, with a **Third feed** you can turn on. The **Toasts** settings page sets up one feed at a time: where it sits, what each slot on the card says (click the slot on a sample toast), its look and motion, and what it shows. A feed wears your skin until you change its colors, border or font. `/lh toast unlock`, `lock` and `test` act on every feed at once. **Loot and money alert toasts**, off by default, hides the game's own loot and money pop-ups. Four presets set up every feed in one go: **Simple** (one feed for items, money and currencies), **Intermediate** (one feed for everything), **Advanced** (Loot and Progress, the new-profile setup) and **Expert** (those two plus a Wallet feed for money and currencies). The **Presets** tab previews each on screen, and **Apply preset…** replaces your feeds with it; `/lh toast preset expert` does the same after asking.

For a farming run, type `/lh farm start` or press a key bound to **Start or finish farm session**. A small panel shows the zone, a clock, and the run's vendor and auction value with the take per hour; its Gross / Net switch takes off repairs, vendor buys and AH deposits. Below that it lists money, loot, costs and activity. The clock stops while you're AFK or after five minutes with no loot, and `/lh farm pause` and `resume` stop it by hand. A `/reload` keeps the session; logging out finishes it. Entering a dungeon, raid, delve, battleground or arena offers to start one, once per instance; it never starts by itself. `/lh farm finish` saves the run and shows a summary with **Details** and **Discard…** (a run that gained nothing isn't saved). The Details window's **Kills** tab lists each kill you looted or got experience from and what it dropped, grouped by mob, subzone, zone or 10-minute block. The panel's **Sessions** button lists this character's saved runs beside it, at vendor or AH prices, grouped by zone, day or week if you like; a gold star marks the best run per hour in each zone, a blue star the best of them all. Saved runs are listed on the History window's Farm tab, and its **Farm Insights** tab adds them up; click a zone there to list that zone's runs on the Farm tab. On both, the bar narrows the runs by date, zone, character and **Min. time** (hiding short runs), the Farm tab groups them by zone, day or week, and **Measure** and **Basis** switch the prices and Gross / Net. `/lh farm` or the stopwatch in the History window's title bar shows or hides the panel. The **Farm** settings page holds the pauses, how many sessions each character keeps (100 by default), which instances make an offer and which activity lines show. Costs need **Track holdings and losses** and **Record gold**.

What gets recorded is set on the **Capture** tab: **Minimum quality**, which sources count under **Record data from**, whether quest items, currency, reputation and (on Retail) appearances are kept, and **Ignore ammunition used up in combat**, on by default on WoW Forever, where every shot spends one: it drops only the arrows, bullets and thrown weapons you shoot or throw, and buying, selling, looting, mailing, trading or banking them is still recorded. `/lh disable` stops the addon watching for loot and `/lh enable` turns it back on.

To see it all before you have loot, `/lh test` (or **Test mode** on Master controls) fills every part with sample data, marked by an amber strip in the History window. Combat turns it off. `/lh sim start loot` goes further: it runs an invented kill, lockbox and quest through the real recording, a second apart, from a panel beside the window, which says SIM while it runs. The other scenarios are `vendor`, `ah`, `bank`, `social`, `craft`, `farm` and, on Retail, `key`. It only starts when you're solo, out of combat and outside instances, anything real that happens stops it, nothing it records is saved, and `/lh sim stop` ends it. `/lh skin` opens the **Choose a skin** window: hover or select one of the nine skins to preview it on the addon's windows (on sample rows, which its eye button toggles, if the History window was shut), then press **Apply** to keep it, or close the window to put things back. The settings' **Skin** tab adds font, texture and outline choices.

Everything else is on the addon's page under Settings > AddOns, which `/lh` (or `/loothistory`) opens, and `/lh help` (or `/loothistory help`) lists every command.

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

The value shown throughout the History table and Insights is the higher of an item's vendor sell price and its auction price. Nothing ever shows as worth less than a vendor would pay for it.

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
| How do I wipe everything and start clean? | `/lh purge` deletes all history, and asks you to confirm first. To reset your settings but keep the history, use `/lh resetall`, or **Reset all settings** on the Master controls tab. Both reset only the profile you're on. |
| What is `/lh test` for? | It shows sample data in every part (History and Insights, the toasts, the farm windows and sessions, and the holdings tooltip), so you can see how they look before you have real loot. The **Test mode** box on Master controls is the same switch. For one part alone, name it: `/lh history test`, `/lh toast test`, `/lh farm test` or `/lh tooltip test` (or `/lh test history` and so on). `/lh toast test edge` shows the rarer toasts instead: a reputation loss, a level-up, and a currency and a skill-up at their caps. It's never saved, and it clears when you run the command again, untick the box, or enter combat. |
| Does `/lh sim` change my history? | No. A simulation records into a scratch copy that's thrown away when it stops, so your history, holdings and Timeline are exactly as they were. While it runs, purging, deleting a row and forgetting a character are refused. |

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| Nothing is being recorded. | Check that **Master controls > Enable Loot History** is on. If you expect grays or whites, lower **Capture > Minimum quality**. The source may be turned off under **Record data from**. Quest items are skipped by default, so uncheck **Capture > Exclude quest items** if you want them. The item may also be blacklisted on the **Filters** tab. |
| The minimap button is gone. | It's hidden. Tick **Master controls > Minimap button** back on, or open the window with `/lh toggle`. |
| An item landed under the wrong source (or "Other"). | When nothing tells the addon where an item came from, it falls back to **Other**, and the row's tooltip says *Source inferred (uncertain)*. Open the debug console with `/lh debug` to see how an item was filed. |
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
  column sort arrows and group chevrons in the History and Holdings tables, the Bound lock, the
  History window's lock and unlock marks, the minimize and expand marks on the History and session
  Details windows' title bars, the farm panel's minimize, expand, running and paused
  marks, the farm session lists' best-per-zone star, the dropdown chevron and checkbox tick, the
  spreadsheet mark on the export window's Export button, which shows for CSV and TSV, the settings
  page's tick, info and drag-handle marks, the window close buttons and settings gears, the skin
  picker's eye and gear, the Tooltip page's clear mark and its icon browser's
  search mark, the debug console's copy and clear buttons, and the small marks beside skinned controls.
- **Phosphor** (the Fill weight), by Phosphor Icons, MIT license (<https://phosphoricons.com>): the
  farm session stopwatch, `timer`, on the History window's title bar and the farm panel's.
- **Game-icons.net**, CC BY 3.0 (<https://game-icons.net>), by Andy Meneely, Aussiesim, Carl Olsen,
  Caro Asercion, Cathelineau, Catsu, DarkZaitzev, Delapouite, Faithtoken, Felbrigg, GeneralAce135,
  Guard13007, HeavenlyDog, Irongamer, John Colburn, John Redman, Kier Heyl, Lorc, Lord Berandas,
  Lucas, Pepijn Poolman, Pierre Leducq, PriorBlue, Quoting, Rihlsul, Sbed, SeregaCthtuf, Skoll,
  Sparker, SpencerDub, Starseeker, Viscious Speed, Willdabeast, Zajkonur and Zeromancer. The marks
  were rasterized to 64×64, their background square removed and recolored white so the game can tint
  them; `AUTHORS.txt` names each mark's author, and the icon browser's tooltip does too.
