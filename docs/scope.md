# Scope

What Ka0s Loot History is, what's in scope, and what's not. The user-facing contract lives in [README.md](../README.md); this doc records the *boundary* decisions — including the ones already litigated and settled — so a fresh contributor can tell whether a feature request is in or out of scope without re-opening them.

## What Ka0s Loot History is

Ka0s Loot History is a WoW addon with two responsibilities: **capture** every item the player personally loots (above a configurable quality threshold), attributing each drop to a **source**; and **browse & analyze** that history in a standalone window with a filter/sort/group table plus an Insights (analytics) view. Storage is account-wide, so loot from every character is browsable together. Since 2026-10-06 it is a **personal ledger** of loot, holdings and (Phase 2) gains and losses: what every character and the Warband *holds* is kept current beside what was *looted*. It is still not a group-loot / loot-council tool.

Capture is passive and silent: the authoritative "item received (self)" signal is `CHAT_MSG_LOOT`, and peripheral events stamp a short-lived source context the collector consumes (see [data-flow.md](data-flow.md)). The window is a non-secure standalone frame, independent of the Blizzard options UI; the settings panel is a separate Blizzard Settings canvas. The message contract between collector, database, browser, analytics, and settings is documented in [architecture.md](ARCHITECTURE.md).

Target clients: Retail, WoW 12.1.7 (Midnight), and WoW Forever 1.60.1, from one codebase (`## Interface: 120107, 16001`, no load gating; clients-§2). What WoW Forever lacks (the warband bank, Mythic+, bonus rolls, Milling and Prospecting) is absent there by declaration, listed in [module-map.md's per-client feature table](module-map.md#per-client-features-clients-4). Mainline branch: `master`. English-only.

Display name in the addon list and the Settings panel: `Ka0s Loot History`. The folder, addon ID, slash commands (`/lh`, `/loothistory`), and saved-variable namespace (`LootHistoryDB`) stay unprefixed `LootHistory` for ergonomics. The loot history and its retention live account-wide in `LootHistoryDB.global`; every other setting lives in the active AceDB profile (`LootHistoryDB.profiles`, see [profiles.md](profiles.md)).

> Internal-only terms **Collector** (capture) and **Browser** (view) appear in code and docs. User-facing copy says "Loot History", "History", and "Insights" — never those internal terms.

## In scope

- **Passive capture** of every item the player personally loots — self only (items with an itemID; currency is captured separately — see below). A configurable **quality threshold** (default Common+) and an optional **quest-item filter** gate recording; a master enable switch stops all capture.
- **Source attribution** into `Constants.SourceType`: `KILL`, `CONTAINER`, `MAIL`, `TRADE`, `AH`, `QUEST`, `VENDOR`, `MPLUS`, `BONUS_ROLL`, `ROLL`, `CRAFT`, `REFUND`, `DISENCHANT`, `MILLING`, `PROSPECTING`, `FISHING`, `GATHERING`, and an `OTHER` fallback — each tagged `CERTAIN` or `INFERRED` confidence. Every source has a live capture path, so all appear in the **mute** UI (`Constants.SOURCE_IMPLEMENTED`).
- **Currency capture** (Valorstones, crests, etc.) as `Type=Currency` history rows — attributed to the same sources as items, obeying the per-source mute list and a `Record currency` master toggle, but exempt from the quality/quest gates. Each currency record carries its own `C_CurrencyInfo` quality tier: the History table colors the currency **Name** cell and fills the **Quality** column the same way it does for items, and hovering a currency row shows the in-game **currency tooltip** (`GameTooltip:SetCurrencyByID`) — still excluded from item-centric quality aggregates. Surfaced in the History table, a dedicated Insights currency block, and CSV export. Currencies can be **blacklisted** (a separate `profile.currencyBlacklist` id-set, point-in-time, same as the item blacklist) — there is no currency whitelist. (This reverses the earlier "currencies out of scope" decision — ratified 2026-07-21.)
- **Account-wide history** stored as a dense array in `LootHistoryDB.global.history`, with a `char` column so per-character views are a filter, not separate storage. **Settings are per profile** (AceDB, a Profiles settings page), and a profile never holds history — see [profiles.md](profiles.md). Automatic **retention** prune runs once per session (default 90 days; configurable, including Always, which keeps everything); it also clears the log and kills of older farm sessions, while gold and the sessions' totals are kept for good. The retention is **account-wide**, not per profile (owner decision D6), so a profile switch, copy or reset never prunes or deletes history.
- **Holdings ledger** (timeline ledger, Phase 1 shipped; spec `docs/superpowers/specs/2026-10-06-timeline-ledger-design.md`). `db.global.holdings` records, per character and for the virtual **Warband** holder, every item (any quality), every currency and gold currently owned, split by container (bags, equipped, bank, warband tabs, mail, auctions), each with the time it was last read. A **Holdings** tab in the browser window searches it account-wide. The `settings.trackLedger` row ("Track holdings and losses", default on) switches the capture on and off. Phase 2 adds gain/loss/transfer rows and gold rows; Phase 3 (shipped) adds a daily rollup and a **Timeline** tab: one thing at a time (gold, a currency or an item), Total plus a line per holder, over a Date range up to 1 y or All, with the rollup kept long-term under its own retention (`rollupRetentionDays`, default Always). Not in scope for it: back-casting balances before a holder's genesis, and per-variant (item-level) counts, since a Timeline thing is the item id. See [data-flow.md](data-flow.md#holdings-scan) and [schema.md](schema.md#the-ledger-stores).
- **Reputation and appearance records** — reputation gains and losses, and on Retail transmog appearances collected and removed, as rows of their own kind (`settings.recordReputation`, `settings.recordAppearances`, both default on). See [schema.md](schema.md#reputation-records).
- **Loot toasts** (#38) — up to three on-screen toast feeds showing each gain as it lands (items, money, currencies, reputation, appearances, experience, skill-ups), with per-type layouts, element templates and four presets, on a **Toasts** settings page. See [settings-panel.md](settings-panel.md#the-toasts-page).
- **Holdings tooltip** (#34) — every item and currency tooltip gains a block naming who on the account holds the thing, and where, shaped by a **Tooltip** settings page. See [settings-panel.md](settings-panel.md#the-tooltip-page).
- **Farm mode** (#39) — times a farming run and tallies what it earned and cost, with a HUD panel, a session summary and a Farm tab in the browser. See [farm.md](farm.md).
- **Gold** (#60) — a tab with each character's balance and profit (Summary), where the gold came from and went (Income & Expenses) and the balance by day (Timeline), Gold: Insights, and a broker data source. Moves between the player's own characters and the Warband bank are never income or expense. Gold rows are listed nowhere in History; its All Data export carries them. See [browser.md](browser.md).
- **Standalone browser window** — movable, resizable, scale-configurable — with a History table (multi-select filters for quality / type / source / zone / character, a Current/All scope, item-name search, click-to-sort, group-by, and row actions) and three Insights pages: one for the history (Loot: Insights, range-scoped breakdowns and top lists), one for the saved farm sessions (Farm: Insights) and one for gold (Gold: Insights). Rendered with pooled/virtualized rows. See [browser.md](browser.md).
- **Schema-driven settings** — one Blizzard Settings canvas plus a `/lh` slash CLI, both mutating through the single `Schema:Set` write seam. See [settings-panel.md](settings-panel.md) and [slash-dispatch.md](slash-dispatch.md).
- **Minimap button** (LibDBIcon + LDB).
- **Export seam** — `Database:Export(filter)` returns a plain array in the forward-compatible v2 export shape.

## Out of scope

These have been considered and explicitly declined for the current version.

- **AI / LLM export.** Rendering the loot data into an AI-generated report is out of scope — the addon exports **plain tables only**: CSV, TSV, Markdown or plain text. (An earlier Export-to-AI feature was removed 2026-07-26.) The `Database:Export()` seam the exports build on remains.
- **Guild bank contents** (ledger D3). The guild bank is outside the account: a deposit is recorded as a loss and a withdrawal as a gain (Phase 2), but what the guild holds is never tracked.
- **Other players' loot / group-loot council data.** The addon is a personal ledger — `CHAT_MSG_LOOT` self-lines only.
- **Cross-account sync or cloud storage.** Storage is local SavedVariables.
- **Per-item human-readable source name.** The old "From" column and its combat-log kill-name cache were removed — for the dominant real-world loot (containers, delves, pushed/quest items) no reliable name resolved, so the column was almost always blank. Records keep the machine-readable `sourceDetail` (npcID / encounterID / keystone level / questID); the human name is not captured or displayed.
- **Localization.** English only. Strings route through `NS.L` with a metatable fallback so the plumbing exists, but no non-English locale ships and localization is a deliberate non-goal for now.

## Resolved design decisions

Load-bearing choices that look like candidates for "improvement" but are intentional. Do not change these without a documented reason.

- **Account-wide history** (`.global` + a `char` column), never per-profile. Moving the history into profiles would be a schema + query rewrite; the account-wide view is the product. Settings are the other way round: per profile since schema v9 (owner decision D5, settings only).
- **Single-slot attribution context with a fixed TTL.** The source stamp deliberately survives multiple `CHAT_MSG_LOOT` lines from one loot window rather than being consumed by the first line.
- **Non-secure standalone browser window** (Standard standalone-windows). Non-secure by design — no combat-lockdown gate, ESC via `UISpecialFrames`, persisted geometry — not an oversight. This addon is standalone-windows's reference implementation.
- **Gold is in scope** (reverses the earlier "Gold" non-goal, ratified 2026-10-06 as ledger D2). The old reasoning — looted copper is high-frequency and better as an aggregate than as per-drop rows — still holds for *loot*; the ledger answers it differently: gold is read as a holder's balance and (Phase 2) written as coalesced gain/loss rows plus a daily rollup, never one row per coin pickup.
- **Timeline ledger decisions D1 to D9 (2026-10-06).** These are the ledger spec's own D-numbers; they are unrelated to the owner decisions D5/D6 above.
  - **D1** purpose: both wealth over time and where-is-my-stuff, equally weighted.
  - **D2** coverage: everything, everywhere — every item at any quality, every currency, gold; both holdings and gain/loss rows.
  - **D3** the guild bank is outside the account: deposit is a loss, withdrawal a gain, contents untracked.
  - **D4** volume: raw rows plus a sparse daily rollup. Raw rows obey the retention setting; the rollup is kept long-term (its gold for good) and feeds the Timeline. Bursts coalesce.
  - **D5** migration: the timeline starts at the upgrade. No row is rewritten; each holder's lines begin at its *genesis* (first full scan after the upgrade). Legacy gains stay visible in History and Insights. Back-casting balances before genesis was rejected.
  - **D6** capture engine: holdings-diff plus claims (a diff of successive scans, with the existing attribution context claiming the reason).
  - **D7** holdings search lives in a fourth tab, **Holdings**.
  - **D8** the Timeline charts one thing at a time (gold, one currency, or one item); its lines are holders (Total plus up to a chosen number of characters or the Warband).
  - **D9** the first load after an upgrade with existing history shows a one-time **reset recommendation** popup (Keep / Reset / Export first); see [schema.md](schema.md#the-ledger-stores).
- **Minimum quality changes meaning** (spec F5, accepted and shipped with Phase 2, 2026-10-06). **Minimum quality** no longer decides what the ledger *counts*: every item at any quality is held and diffed (D2). It now gates the *detailed* loot records (the ones the chat line writes, carrying link, source, price and zone) and the **default History view**, which hides items below the floor until the player picks qualities in the Quality filter. Whitelisted ids are exempt from both. The setting was relabeled **Minimum quality (detailed records)** then, and reads **Minimum quality** again since item 020 (2026-10-24), under the Capture tab's *Loot* heading; its tooltip says so. Raising it still removes nothing already recorded.
- **`recordGold`** (default on). Gold gains and losses are recorded as rows (kind `GOLD`, read by the Gold tab and listed nowhere in History, quantity in copper, coalesced within 60 s, never one row per coin pickup). Off, holdings still count gold and only the rows stop. It is a ledger feature, so nothing is written while `trackLedger` is off.
- **Export shape: five columns appended** (spec F4, decided 2026-10-06). The History CSV gains `dir, kind, holder, from, to` after `wowheadLink`, appended and never inserted, so existing spreadsheets keep every column index; legacy rows export `IN`, their derived kind and `char`. `Database:Export` gains `dir, kind, holder, from, to, claimed`. See [schema.md](schema.md).
- **`Database:Export` field shape.** It is the forward-compatible v2 export contract; the `SourceType` enum stays whole (keys are additive, never renamed) for the same reason.

## Known limitations

Boundaries that are real today but are not deliberate non-goals — they are places the current version stops short.

- **Loot past a window's cover.** An open loot window names one line per slot however late it lands, and a closed one for `LOOT_LINE_GRACE` (5 s). Loot with no window (a container opened from the bags) has `CONTAINER_TTL` (4 s); anything later falls back to `OTHER` / `INFERRED`.
- **Roll-win line assumption.** The `ROLL` source is stamped from `LOOT_ROLL_YOU_WON` ("You won:"). If a client emits the compact "no-spam" roll variant instead, a rolled item falls back to whatever context is fresh (usually the kill/container it dropped from). Verify in-game (smoke CAP-9, review F-009).
- **No upgrade-scoring addon interop** (Pawn / Loot Appraiser). Vendor `vendorPrice` and, since the Rev-2 AH-price integration, auction-house prices from Auctionator / TSM / OribosExchange are both captured — see [ARCHITECTURE.md](ARCHITECTURE.md) and [schema.md](schema.md) — but no third-party upgrade/BiS scoring is read.

## Backlog

The backlog lives in the GitHub issue tracker:

  https://github.com/tusharsaxena/LootHistory/issues

Revisiting the single-slot TTL and value/upgrade addon interop are tracked there. Shipped from the tracker: shared filters across History + Insights (#13), the item-id blacklist/whitelist (#14), and tab-aware Export with an Insights CSV (#15).
