# Loot History

![WoW](https://img.shields.io/badge/WoW-Midnight_12.1.5_and_Forever_1.60.1-purple)
![CurseForge Version](https://img.shields.io/curseforge/v/1607560)
![License](https://img.shields.io/badge/License-MIT-orange)
![Standard](https://img.shields.io/badge/Ka0s-WoW_Addon_Standard-yellow)
![Tests](https://img.shields.io/badge/Tests-3346%2F3346_passing-green)

Supports Retail and WoW Forever. Loot History is a passive loot tracker for World of Warcraft. It records every item you pick up and works out where it came from: a kill, a chest, the mailbox, the auction house. Open the window whenever you like to read back your loot. The **Insights** tab shows the same log broken down by source, value, quality and more. And as you play, loot toasts pop up on screen for what you just picked up, and farm mode times a farming run and tells you what it earned per hour.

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

## Screenshots

**_History browser_**

![History browser](https://media.forgecdn.net/attachments/1936/681/loothistory-screenshot-01-png.png)

![History browser](https://media.forgecdn.net/attachments/1936/682/loothistory-screenshot-02-png.png)

**_Insights panel_**

![Insights panel](https://media.forgecdn.net/attachments/1936/683/loothistory-screenshot-03-png.png)

![Insights panel](https://media.forgecdn.net/attachments/1936/684/loothistory-screenshot-04-png.png)

## Usage

There's nothing to set up. Install it, log in, and it's already recording. Two small windows come up once on each new profile: **Choose a toast preset** first, then **Choose a skin**. Pick a setup and a look, or close them, and after that all you'll see is a minimap button, because the History window stays shut until you open it. Drag the window by its title bar and pull its bottom-right corner to size it, then click the padlock in its title bar to keep it there (`/lh history lock` does the same). The toasts and the farm window lock on their own too, and `/lh lock` and `/lh unlock`, **Lock frame** on the Master controls tab and **Locked** in the minimap button's menu lock or unlock all of them at once. A new install has no loot to look at, so `/lh test`, or the **Test mode** box on Master controls, turns on test mode: sample rows in the History window (items, currency and gold, in and out) under an amber strip saying they aren't yours, sample toasts, the farm window on a sample session and a placeholder holdings tooltip. `/lh history test` does the History window alone. Combat switches it off, and it's never saved.

Reading back your loot happens in the History window, in this order:

- Open the window. Right-click the minimap button and tick **Show window**, type `/lh toggle`, or press a key you bind to **Toggle history browser** under Options > Keybindings > Ka0s Loot History or on the settings' Keybindings tab; it has no key until you pick one. A left-click on the button opens the settings instead. The window has five tabs: History (a table of every item you've recorded), Insights, Timeline, Holdings and Farm.
- Narrow it down. Click a column header to sort. The filter bar above the table picks by date, bound, quality, type, sub-type, source, zone or character, the search box matches item names, and **Group by** folds rows together. Each tab (History, Insights, Timeline, Holdings, Farm) keeps its own filters. **Save** keeps the current tab's view as its default, **Clear** goes back to that saved view, and **Reset** forgets it and returns the tab to stock. Sorting and filters only carry over to your next session if you pressed Save.
- Handle a row. Hover it for the item's tooltip, or shift-click it to link the item in chat. Right-click opens a menu with **Link to chat**, **Blacklist item** and **Delete**. Blacklisting stops future loots of that item being recorded but leaves this row where it is, so use Delete when you want the row gone.
- Open the Timeline. It charts one thing at a time (gold, a currency or an item) over time: a thick Total line plus a line per character or the Warband (the Account on WoW Forever), with daily gained and lost bars underneath. Type in the search box to pick what to chart, and hover for the day's numbers. Right-click a History or Holdings row and choose **Show in Timeline** to jump straight to it. **Keep Timeline history for**, on the settings' History tab, controls how long the daily balances are kept.
- Switch to Insights. It breaks your loot down by source, value, quality and character, and gives currency a section of its own, and reputation and appearances one more at the end (reputation gained and lost per faction, and on Retail the appearances each character collected).
- Export. Every tab has an **Export** button, and the farm Details window has one too. It copies the tab or window you're on as CSV, TSV, Markdown or plain text (History's rows, with every column, as CSV or TSV only). **Data set** picks all your data or just the current view, and **Format** picks how it is written. The addon can't reach your clipboard, so it opens a box with the text selected and you press Ctrl+C.

To see how a session would record without playing one, type `/lh sim start loot`. It opens the window and runs a simulation: an invented world (a kill, a lockbox, a quest; or `vendor`, `ah`, `bank`, `social`, `craft` for herbs, a potion and milling, and on Retail `key`) drives the real recording, step by step, from a small panel beside the window, and the window says SIM while it runs. Once started it plays on its own, a second between steps; Pause holds it, and clicking a row plays it by hand. The panel has no close button until the run ends, even if you close the window. **Interface > Simulation step delay (seconds)** in the settings changes the pace. Nothing it records is saved, and `/lh sim stop` ends it. The **Sim mode** box on Master controls and **Sim mode** in the minimap button's menu open the panel, where you pick what to simulate, and unticking either ends the run and closes it. A simulation only starts when you're solo, out of combat and outside any instance, and anything real that happens (a loot, a trade, a window) stops it and is recorded as usual.

Holdings in tooltips: every item and currency tooltip gets a short **Loot History: Holdings** block listing who on your account holds it, and where. Each character gets a line in its class color, plus the Warband (the Account on WoW Forever), with an icon and a count for the bags, worn gear, bank, mail, auction house and, on Retail, the warband bank, and a Total when two or more hold it. Your own counts are live; an alt's come from the last time it played. Press **Open in Loot History** over an item's tooltip (`Ctrl-Alt-L` by default, unless you already use that key) and the History window opens on the Holdings tab with that item found. The block has a settings page of its own, **Tooltip**. Its General tab turns the block off. Under **Lines** it picks the per-container breakdown, the Warband line, when the Total shows and the hint line; under **Display** it shows the block only while Shift, Ctrl or Alt is held, turns off the separator and sets the header's size. Its Containers tab shows, hides and reorders the containers, picks each one's icon and the icon size, chooses one of four layouts and can show how old a count is once it's a day old. It needs **Track holdings and losses**.

Loot toasts: a small card slides onto the screen for each thing you gain: items, money, currencies, reputation (gains and losses), new appearances, experience and profession skill-ups. A new profile has two feeds, **Loot** near the bottom right and **Progress** (reputation, experience and skill-ups) near the top, and a **Third feed** is there to turn on; a profile from before this version keeps the feeds it had. A card shows the icon, the name in its quality color, how many you got and how many you now hold, where it came from, what it's worth and the item level, with a green *+13* beside the name when the item beats what you wear in that slot by that many item levels. Mounts, legendaries, upgrades and new looks glow, and each can play a sound you pick. Picking up more of the same thing within a few seconds adds to the card that's already showing. Toasts show everything you gain, even what your capture settings leave out of the history, and they have their own **Minimum toast quality** and sources to hide. Hover a card to hold the feed still and see what you gained in a tooltip, click it to open History searched for that item, shift-click to link it in chat, ctrl-click to try it on and right-click to dismiss it.

Settings › AddOns › Ka0s Loot History › **Toasts** sets up one feed at a time. Pick it in the bar at the top, beside **New feed**, **Test feed** (one sample card of each kind it shows), **Unlock** (drag it anywhere; `/lh toast unlock`, `lock` and `test` do every feed at once) and **Reset feed…**. **General** places it. **Layout** uses the toast itself as the preview: click a slot to choose what goes in it, reword any element (money as coins, *12g 34s 56c*, gold only or short), or edit the whole slot as one line, its **Slot string**, with words of your own. **Copy layout** copies a type's layout to others, and each type has its own reset. **Style**, **Motion** and **Countdown** set the look. A feed wears your skin until you change its colors, border or font, and **Reset style to skin** puts it back. **Behavior** picks the kinds, the details (**Minimum toast quality** is here), the highlights and sounds, and under **On screen** how many cards show at once, how repeats merge and what the feed does in combat and under the mouse. Under **Hide Blizzard alerts** on the General tab, **Loot and money alert toasts** hides the game's own loot and money pop-ups while the toasts are on. It's off by default.

Four **toast presets** set up all three feeds in one go: **Simple** (one feed for items, money and currencies), **Intermediate** (one feed for everything), **Advanced** (Loot and Progress, a new profile's setup) and **Expert** (Loot, Progress and a Wallet feed for money and currencies beside Loot). A preset replaces each feed's whole setup, where it sits, what it shows and how it looks, and brings its own layouts, the leanest in Simple and the richest in Expert. The Toasts page's **Presets** tab, right after General, shows each one on your screen as you pick it, with sample toasts where they will sit; **Apply preset…** keeps it, and **Stop preview**, another tab or closing Settings puts your own feeds back. Or type `/lh toast preset expert` (or `/lh preset toast expert`), which asks first. `/lh toast preset` alone opens the preset window.

Farm mode: type `/lh farm start`, or press a key you bind to **Start or finish farm session**, when you start farming. A small panel shows the zone, the clock (green running, yellow paused, orange idle or AFK) and the run's vendor and auction value with their take per hour, money you looted included; a Gross / Net switch takes the costs (repairs, vendor buys, AH deposits) off both. Underneath it lists the money, your loot, the costs and what you did, from mobs looted and nodes gathered to reputation and skill-ups, counting everything you gain, even what your capture settings leave out of the history. The clock stops when you go AFK or after five minutes with no loot, and those minutes don't count; `/lh farm pause` and `resume` stop and start it by hand. A `/reload` keeps the session going, and logging out finishes it. Entering a dungeon, raid, delve, battleground or arena brings up an offer to start a session there, once per instance; it never starts one by itself. `/lh farm finish` (or the panel's Finish) saves the run and shows a summary, with **Details** for the item-by-item log and **Discard…** to throw it away. A run where you gained nothing isn't saved. Saved sessions are listed on the History window's **Farm** tab and in the panel's Sessions list, with a star on your best run per hour in each zone and subzone; rename or delete one from its right-click menu. The Farm tab's **Insights** button adds them up: time farmed, value per hour, the zones that pay best, the items that earned most and where the money went. `/lh farm` alone, the stopwatch in the History window's title bar, **Farm session** in the minimap button's menu and the **Toggle farm session** key show or hide the panel. Settings › AddOns › Ka0s Loot History › **Farm** holds the rest. On its General tab, **Session** has the AFK and idle pauses and how many sessions each character keeps (100 by default), **Farm panel** has whether the panel opens when a session starts, **Lock the farm panel** and gross or net (the same as the panel's switch), and **Instances** picks which kinds of instance offer a session. Its Activity tab picks which activity lines show. Costs need **Track holdings and losses** and **Record gold**.

A public API for other addons: `LootHistory.API.v1` answers the same counts (who holds an item or currency, how much gold, when each bag and bank was last read) and calls back with `HoldingsChanged` when they move. Every answer is a copy, so another addon can't change your records through it.

What gets recorded is up to you. The Capture tab sets a **Minimum quality**, which sources count under **Record data from**, whether quest items, currency, reputation and (on Retail) appearances are kept, and whether arrows, bullets and thrown weapons are ignored (**Ignore ammunition and thrown weapons**, on by default on WoW Forever, where every shot spends one). `/lh disable` stops the addon watching for loot and closes the window, and `/lh enable` switches it back on.

How it looks is up to you too. The addon's windows wear a skin, and the **Skin** tab in the settings has nine to pick from. The Font and Texture dropdowns there draw each choice in its own face or bar so you can see it before you take it, and **Font outline** sets whether all text gets an outline, only the HUD text, or none. `/lh skin` brings back the **Choose a skin** window with those same options. Hover or select a skin there to preview it on the addon's windows, and press **Apply** to keep it. Opened while the History window is closed, it turns test mode on so you see your pick on sample rows there; its eye button turns test mode off and on, and closing it puts things back as they were.

Everything else is on the addon's page under Settings > AddOns, which `/lh` (or `/loothistory`) opens on its own, and `/lh help` (or `/loothistory help`) lists every command.

## How attribution works

The game tells addons about each item you receive through the loot message, the one that puts "You receive loot" in your chat. It says what arrived but not where from, so a kill, a chest and a mail attachment all look the same.

So when an item arrives, the addon looks at what you were just doing. Killing a creature leaves a signal it can read at the moment the loot lands. So do opening a container, turning in a quest, taking mail, trading, buying from a vendor, winning an auction and finishing a Mythic+ run.

If there's a signal, the item goes under that source and is marked **Certain**, which is how most items are filed. If nothing says where the item came from, it goes under **Other** and is marked **Inferred**. The addon keeps it rather than dropping it, since a record with a guessed source beats no record. Every row shows which of the two it is, so you always know what you're reading. Everything from one loot window gets the same source, so a full chest of drops lands together.

### Reputation and appearances

Reputation is recorded too. Each gain or loss is a **Reputation** row with the faction, the amount and the standing it left you at. A quest's reputation reads Quest, and reputation from a pull reads Kill, with kills less than a minute apart folded into one growing row. On Retail, each appearance you add to your transmog collection is an **Appearance** row named for its item, marked when the look is new to you, and a refund that takes one away is a loss. Neither counts toward loot value, and **Minimum quality** doesn't apply to them.

### What a drop was worth

Where an item came from is half of what the addon reads when it arrives. The other half is what it's worth, and it reads that at the same moment for the same reason: a price looked up later is a price from a different day.

If you have **Auctionator**, **TSM** or **OribosExchange** installed, the addon reads an auction price for each item the moment you loot it. One of them is enough. With none installed, it skips pricing.

You decide which prices count. The **AH price** tab in the settings lists every price your installed addons can supply in one table (TSM's market value alongside its region average, for instance). Tick the ones you want and drag them by the handle on each row into the order you trust them in. When more than one has a price for an item, the highest-ranked ticked source wins. Unticked sources, and any whose addon isn't installed, drop to the bottom.

The value shown throughout the History table and Insights is the higher of an item's vendor sell price and its auction price. Nothing ever shows as worth less than a vendor would pay for it.

## FAQ

| Question | Answer |
|----------|--------|
| Does this track loot for my whole account or just one character? | The whole account. There's one shared history with a Character column, and every character adds to and reads from the same log. |
| Can I use different settings on different characters? | Yes. Settings live in profiles, and every character starts on the shared **Default** one. Pick, create, copy or reset a profile on the **Profiles** page in the settings, or switch from chat with `/lh profile name` (a bare `/lh profile` lists them). Your loot history is shared by every profile, so switching never hides or deletes a record. **Keep history for** is shared too: it is one setting for the whole account, so a profile switch never changes what gets cleared out. |
| Does it record other players' loot? | No. Only items **you** pick up. |
| What does the "confidence" marker mean? | Each item is marked **Certain** or **Inferred**. Most are Certain, filed straight from what the game reported. When the source can't be worked out, the addon still keeps the item, files it under **Other** and marks it Inferred. |
| Which sources can I toggle on or off? | Every source it records: Kill, Container, Mythic+, Bonus Roll, Roll, Quest, Trade, Mail, Auction House, Vendor, Disenchant, Milling, Prospecting, Craft, Refund, Other, Fishing and Gathering. WoW Forever has no Mythic+, bonus rolls, Milling or Prospecting, so those four are not offered there. They're under **Capture > Record data from** in the settings. |
| Will raising the quality threshold hide items I already looted? | No. The threshold only applies to new items. What you've already recorded stays until the retention setting clears it or you delete it by hand. |
| Do I need another addon to see auction values? | Only if you want them. Prices come from **Auctionator**, **TSM** or **OribosExchange** if you have one installed. With none, every value falls back to the vendor sell price. The value shown is always the higher of the two. |
| How do I stop tracking one specific item, or force-track one below my threshold? | Use the **Filters** tab in settings. Blacklist an item (by id, name or a shift-clicked link) to skip it from now on. Whitelist one to always record it, even if it's below **Minimum quality**, from a source unticked under **Capture > Record data from**, or a quest item. Both lists only affect future loots and never touch rows you already have. |
| Does Export send my loot anywhere? | No. It builds the text (CSV, TSV, Markdown or plain) and opens a box for you to copy by hand. Nothing leaves the game, and what you do with the copied text is your business. |
| How do I wipe everything and start clean? | `/lh purge` deletes all history, and asks you to confirm first. To reset your settings but keep the history, use `/lh resetall`, or **Reset all settings** on the Master controls tab. Both reset only the profile you're on. |
| What is `/lh test` for? | It shows sample data in every part (History and Insights, the toasts, the farm windows and sessions, and the holdings tooltip), so you can see how they look before you have real loot. The **Test mode** box on Master controls is the same switch. For one part alone, name it: `/lh history test`, `/lh toast test`, `/lh farm test` or `/lh tooltip test` (or `/lh test history` and so on). `/lh toast test edge` shows the rarer toasts instead: a reputation loss, a level-up, and a currency and a skill-up at their caps. It's never saved, and it clears when you run the command again, untick the box, or enter combat. |
| Does `/lh sim` change my history? | No. A simulation records into a scratch copy that's thrown away when it stops, so your history, holdings and Timeline are exactly as they were. While it runs, purging, deleting a row and forgetting a character are refused. |
| Does history survive reloads and relogs? | Yes. It's saved, and restored every time you log in. |

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| Nothing is being recorded. | Check that **Master controls > Enable Loot History** is on. If you expect grays or whites, lower **Capture > Minimum quality**. The source may be turned off under **Record data from**. Quest items are skipped by default, so uncheck **Capture > Exclude quest items** if you want them. The item may also be blacklisted on the **Filters** tab. |
| The minimap button is gone. | It's hidden. Tick **Master controls > Minimap button** back on, or open the window with `/lh toggle`. |
| An item landed under the wrong source (or "Other"). | When nothing tells the addon where an item came from, it falls back to **Other** / **Inferred**. Open the debug console with `/lh debug` to see how an item was filed. |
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
| Unreleased | Unreleased | - Runs on WoW Forever as well as Retail, from the same download. Forever has no Mythic+, bonus rolls, Milling, Prospecting or warband bank, and arrows, bullets and thrown weapons are left out of the history there by default<br>- Loot toasts: a card slides onto the screen for everything you gain, in up to three feeds you place, lay out and style on the new **Toasts** settings page<br>- Toast presets: Simple, Intermediate, Advanced and Expert set up every feed at once. A **Choose a toast preset** window asks on a new profile, the Toasts page's **Presets** tab previews each one on your screen, and `/lh toast preset` opens the window again<br>- Farm mode: `/lh farm start` times a farming run in a small panel and shows what it earns per hour. Saved sessions get a summary, a Details window and the History window's new **Farm** tab, and entering an instance offers to start one. Settings on the new **Farm** page<br>- Holdings in tooltips: every item and currency tooltip lists who on your account holds it and where, set up on the new **Tooltip** page. **Open in Loot History** (Ctrl-Alt-L by default) opens the Holdings tab on the item under the mouse<br>- Reputation gains and losses, and new appearances on Retail, are recorded and get Insights sections of their own. Two new sources, Fishing and Gathering<br>- Skins: nine looks for every window. A **Choose a skin** window asks on a new profile, and `/lh skin` or the new **Skin** tab on the General page changes the skin, font, texture and text outline<br>- A simulator: `/lh sim start loot` plays a made-up session through the real recording and saves nothing. The **Sim mode** box on Master controls and the minimap menu open its step panel, which stays up until the run ends, and **Simulation step delay (seconds)** on the Interface tab sets its pace<br>- Test mode has four parts, History, toasts, farm and tooltip. `/lh test` and the **Test mode** box turn them all on, and `/lh history test`, `/lh toast test`, `/lh farm test` and `/lh tooltip test` turn on one at a time. The samples are fuller, with currency and gold in History, a Warband line in the tooltip and your own client's zones on the farm, and `/lh toast test edge` shows the rarer toasts<br>- Each part locks on its own: the padlock in the History window's title bar (`/lh history lock`), **Lock the farm panel** and each toast feed's **Unlock**. `/lh lock`, `/lh unlock` and **Lock frame** still do them all<br>- Export works on every tab and in the farm Details window, as CSV, TSV, Markdown or plain text<br>- Key bindings for **Toggle history browser**, **Toggle farm session**, **Start or finish farm session** and **Open in Loot History**, in the game's Keybindings and on a new **Keybindings** tab<br>- Settings moved and renamed: the Tooltip page's General tab is split under **Lines** and **Display**, the Farm page's panel settings sit under a **Farm panel** heading, the Toasts Behavior tab gains an **On screen** heading, and the toasts' **Minimum quality** is now **Minimum toast quality**<br>- Tooltips open beside the History window rather than over it<br>- Fixed moving gear from your bags onto your character being recorded as a transfer, and loot that arrives late losing its source<br>- Reset all settings, a purge and the other confirmations in the settings can't be accepted once a fight starts<br>- `/lh probe` keeps a record of what your client reports, for WoW Forever bug reports<br>- Updated for game patch 12.1.5 |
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
  History window's lock and unlock marks, the farm panel's minimize, expand, running and paused
  marks, the farm session lists' best-per-zone star, the dropdown chevron and checkbox tick, the
  spreadsheet mark on the export window's Export button, which shows for CSV and TSV, the settings
  page's tick, info and drag-handle marks, the window close buttons and settings gears, the skin
  picker's eye and gear, the Tooltip page's clear mark and its icon browser's
  search mark, the debug console's copy and clear buttons, and the small marks LibKa0s draws beside
  skinned controls.
- **Phosphor** (the Fill weight), by Phosphor Icons, MIT license (<https://phosphoricons.com>): the
  farm session stopwatch, `timer`, on the History window's title bar and the farm panel's.
- **Game-icons.net**, CC BY 3.0 (<https://game-icons.net>), by Andy Meneely, Aussiesim, Carl Olsen,
  Caro Asercion, Cathelineau, Catsu, DarkZaitzev, Delapouite, Faithtoken, Felbrigg, GeneralAce135,
  Guard13007, HeavenlyDog, Irongamer, John Colburn, John Redman, Kier Heyl, Lorc, Lord Berandas,
  Lucas, Pepijn Poolman, Pierre Leducq, PriorBlue, Quoting, Rihlsul, Sbed, SeregaCthtuf, Skoll,
  Sparker, SpencerDub, Starseeker, Viscious Speed, Willdabeast, Zajkonur and Zeromancer. The marks
  were rasterized to 64×64, their background square removed and recolored white so the game can tint
  them; `AUTHORS.txt` names each mark's author, and the icon browser's tooltip does too.
