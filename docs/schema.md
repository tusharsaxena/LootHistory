# Schema

The persisted shape: the single saved variable and its two scopes (the account-wide `db.global` and the per-profile `db.profile`), one record per loot event, the dense-array history it lives in, the `SourceType` / `Confidence` enums, the `Schema:Set` write seam, the rows it writes and its storage-only carve-outs, the `schemaVersion` migration seam, retention, and the two read seams (`ActiveHistory`, `Export`).

## The saved variable

Single saved-variable: `LootHistoryDB`, an AceDB-3.0 store. `NS:InitDB` calls `AceDB:New("LootHistoryDB", NS.defaults, true)` (`core/Database.lua`), and the store has **two scopes**, split by what a value *is* (docs/profiles.md):

- **`db.global`, account-wide: what the account RECORDED.** The loot history, the deferred warbound repair's bookkeeping, the `schemaVersion` stamp, `retentionDays` (the one setting that governs the recorded data, owner decision D6: a profile switch, copy or reset never changes what the prune deletes), and LibDBIcon's `minimap` table, which launcher-§3 pins to the global store so a profile switch never moves or hides the button.
- **`db.profile`, per profile: what the player CONFIGURED.** Every other schema row under `settings`, the three id filter lists, the window geometry and the saved table view. The `true` third argument makes every character start on the shared `Default` profile; the Profiles page (settings/Profiles.lua) moves a character to another one.

Why the history is account-wide: loot is collected across every character on the account and attributed with a `char` column on each record, so the browser and Insights tab can show one alt's drops, all alts, or any subset. A per-profile history would fragment that record and force a schema + query rewrite; the account-wide decision is load-bearing, and a profile switch, copy or reset never touches it.

Until schema v9 **every** setting lived in `db.global` too, and the profile was unused. The v8→v9 migration moved them, and the v9→v10 migration lifted `retentionDays` back out to `db.global.retentionDays` (see [schemaVersion & the migration seam](#schemaversion--the-migration-seam)).

### `db.global` shape

Defaults are declared in `defaults/Global.lua`; AceDB merges them under `db.global` on first access.

```lua
db.global = {
  schemaVersion = 27,          -- DB schema stamp; declared 0, carried to 27 by NS:RunMigrations at init
  history = {},                -- dense array of loot records (one per loot event)
  retentionDays = 90,          -- "Keep history for" (row settings.retentionDays); 0 == keep Always. Account-wide (D6). 30 before v27
  minimap = { hide = false },  -- LibDBIcon visibility state (global by launcher-§3)
  boundRepairPending = <true|nil>,  -- migration job: rows still to be split (see below)
  boundRepairAttempts = <n|nil>,    -- fruitless passes so far; both clear when the job completes
  boundRepairRevision = <n|nil>,    -- which build of that job has run; a bump re-arms it
  holdings = {},               -- timeline ledger: what each holder owns now (see The ledger stores)
  daily = {},                  -- timeline ledger: sparse daily rollup (store created v11, written by modules/Rollup.lua)
  rollupRetentionDays = 0,     -- "Keep Timeline history for" (row settings.rollupRetentionDays); 0 == keep Always. Account-wide
  rollupSeeded = <ts|nil>,     -- when the one-time rollup seed ran (undeclared bookkeeping, see The ledger stores)
  ledgerSince = <ts|nil>,      -- when ledger capture began (v11 step; the reset popup rewrites it)
  goldDaily = {},              -- gold by source per day (v26, #60; see The gold record)
  goldSince = <"YYYY-MM-DD">,  -- the first day goldDaily covers whole (undeclared)
  goldZero = <table>,          -- which of the warband's old zeros are balances (undeclared)
  goldSession = <table|nil>,   -- the logged-in character's gold session (undeclared)
  resetPrompt = <nil|"reset"|"kept">,  -- the one-time reset recommendation's recorded answer
  probe = <table|nil>,         -- the probe verbs' record (/lh probe, modules/Probe.lua; undeclared, see below)
  farm = {},                   -- farm sessions per character (#39; see The farm store)
}
```

### `db.profile` shape

Defaults are declared in `defaults/Profile.lua`; AceDB merges them into the active profile on first access, and into every profile a session switches to.

```lua
db.profile = {
  blacklist = {},              -- { [itemID]=true } — dropped at capture; existing rows untouched (registry: NS.Filters)
  whitelist = {},              -- { [itemID]=true } — always record, bypassing the gates (registry: NS.Filters)
  currencyBlacklist = {},      -- { [currencyID]=true } — currency dropped at capture (blacklist-only; registry: NS.Filters)
  settings = {
    enabled          = true,   -- master switch (Master controls tab)
    visibility       = "always",  -- always | inCombat | outOfCombat | never (Master controls tab)
    scale            = 1.0,    -- ADDON-WIDE scale; multiplies windowScale below
    alpha            = 1.0,    -- ADDON-WIDE opacity
                               -- (no `locked`: the Lock frame row is lock all and stores nothing, #50 F67)
    qualityThreshold = 1,      -- record Common (white) and above
    excludeQuestItems = true,  -- drop Quest-class items at capture (opt-out)
    excludeAmmo      = <client>,  -- ignore ammunition used up (shot or thrown): true on WoW Forever, false on Retail
    recordCurrency   = true,   -- record looted currency as Type=Currency rows (source-muted; ignores quality)
    recordReputation = true,   -- reputation gains and losses as Type=Reputation rows (source-muted; ignores quality)
    recordAppearances = true,  -- (Retail) collected/removed appearances as Type=Appearance rows
    trackLedger      = true,   -- holdings + gains/losses/transfers (the timeline ledger); off = loot gains only
    recordGold       = true,   -- gold gains/losses as ledger rows (holdings track gold regardless)
    showTransfers    = true,   -- History's Direction filter includes transfers by default
    excludedSources  = {},     -- set of MUTED SourceType keys
                               -- (no retentionDays: it is account-wide, db.global.retentionDays)
    windowScale      = 1.0,    -- the History window's OWN scale; multiplied by settings.scale
    windowLocked     = false,  -- History's own lock: the History window and the export modal (#50 F67)
    windowFolded     = false,  -- the History window folded to its title bar (MIN-LH, its minimize mark)
    windowFade       = { fade = true, fadeIn = 0.2, fadeOut = 0.2,  -- every window's fade (LibKa0s#98, the Window tab)
                         toolScale = 1 },  -- the size of the library's own windows (Tool window scale, LibKa0s#167)
    rowHeight        = 18,     -- History-table row height, in pixels
    timelineMaxLines = 8,      -- lines besides the Total on the Timeline (2-16)
    dateFormat       = "dd-mmm-yyyy",  -- how the windows write a full date (C.DATE_FORMATS)
    timeFormat       = "24h",  -- how the windows write a clock time (C.TIME_FORMATS)
    sim              = { stepDelay = 1 },  -- seconds between a playing simulation's steps
    gold             = { text = "charSession", weekStart = "reset",  -- the broker text and the gold week (#60, the Gold page)
                         tipCharacters = true, tipMaxCharacters = 15, tipChart = true, tipChanges = true },  -- the gold tooltip
    announceIndexing = true,   -- the load-time indexing notice in chat (LN-AD-LootHistory, Interface > Chat)
    tooltip          = { enabled = true, containers = true, warband = true,  -- the holdings tooltip block (#34;
                         totalMin2 = true, maxCharacters = 0, modifier = "none",           --  the Tooltip page, #34b,
                         showHint = true, showTotal = true,             --  settings/SchemaTooltip.lua)
                         segments = { "bags", "equipped", "bank", "tabs", "mail", "auctions" },
                         hidden = {}, icons = {}, iconColors = {}, iconSize = 12, layout = "line",
                         showAge = false, separator = true, headerSize = 2 },
    appearance       = { source = "ka0s", skin = "ka0s",  -- the skin this addon wears (Skin tab; core/SkinSetup.lua)
                         ignorePanel = true, ignoreFonts = false,     -- its Scope: the two exceptions
                         font = "", texture = "",                     -- its Font and texture: "" = the skin's own
                         outline = "hud",                             -- its Font outline: "all", "hud" or "off"
                         pickerSeen = false },                        -- the first-run skin picker was closed
    toasts           = {       -- the loot toast feeds (#38; the Toasts page, settings/SchemaToasts.lua)
      hideAlerts = false,      --   hide Blizzard's loot and money alert toasts (page-wide)
      presetPickerSeen = false, --  the first-run toast preset picker was closed (#46 F62; drawn by nothing)
      feeds = { main = {...}, progress = {...}, extra = {...} },  -- one table per feed, the same leaves
    },                         --   in each; main and progress ship enabled, extra off (see The Toasts rows)
    farm             = {       -- the farm session (#39; the Farm page, settings/SchemaFarm.lua; see The Farm rows)
      hudBasis = "gross", pauseOnAFK = true, idleMinutes = 5,   -- the HUD's Gross / Net (F2)
      showPanelOnStart = true, hideZero = false,
      sessionsPrice = "ah", sessionsGroup = "none",   -- the sessions list's price and grouping (#53)
      panel = { minimized = false, locked = false, scale = 1, alpha = 1, hideInCombat = false },  -- the panel's own five
                               --   rows, plus its geometry (named non-setting state)
      killsGroup = "mob",      -- the Details window's Kills tab grouping (LH-FK)
      offer = { enabled = true, party = true, raid = true, scenario = true, pvp = true },  -- the instance offer (D37)
      activity = {...},        --   the 14 activity lines' switches (currency and deaths ship off)
      details = {},            -- the Details window's geometry (named non-setting state)
      detailsFolded = false,   -- the Details window folded to its title bar (MIN-LH, a row)
    },
    window           = {},     -- persisted position/size (named non-setting state, see below)
    auction = {
      enabled = true,          -- master AH-pricing switch (Schema row)
      capture = {},            -- set of enabled "provider:key" tags — collect AND rank (Schema row, MultiCheck)
      priority = {},           -- ordered "provider:key" cascade selection list (the one carve-out, see below)
    },
  },
  savedViews = <table|nil>,    -- { [tab] = view }, one saved view per browser tab (named non-setting state, see below)
}
```

- `history` is a **dense array** — `Database:Delete`/`PruneOld` rebuild-and-swap rather than leaving holes (`core/Database.lua`). Each record's field shape is documented below.
- `settings.excludedSources` is stored as the set of **muted** sources; the panel renders it inverted ("Record data from"), so a checked box means "record this source" (`settings/SchemaGeneral.lua`, the `settings.excludedSources` row).
- `savedViews[tab]` exists once the user clicks **Save** on that tab of the browser, or (the Timeline's slot) once the Timeline remembers a pick (see below); until then reads fall back to that tab's stock view. Schema v14 replaced the single `savedView` with it.

- `settings.visibility`, `settings.scale`, `settings.alpha` and `settings.locked` are the **Master controls** tab's addon-wide rows (options-ui-§15). `settings.locked` stores nothing since #50 (F67): it is lock all over three parts, and schema v21 moved its stored value onto them (below). The other three **need no migration of their own**: none of them replaces an older stored value — this addon never shipped a *show only in combat* boolean — so a store written before them simply has no key and AceDB merges the shipped default in. `settings.scale` **multiplies** `settings.windowScale` rather than replacing it: one is addon-wide, the other is the History window's own, and options-ui-§15 forbids conflating them.

Debug is **session-only** (`NS.State.debug`) and is deliberately **never persisted** — it resets to off on every reload (no `debug` key in either defaults file; the console-visibility row `state.debugConsole` is on the Master controls tab).

## The loot record

Every acquisition is **one row** — records are keyed only by array position, never deduplicated by item. Timestamps and every column are therefore first-class for sort/filter; aggregation (group-by, Insights) is a *view* concern, never a storage concern. Records are plain tables with **no metatables**, so they serialize cleanly for `Database:Export`.

Assembled by `Collector:BuildRecord` (`modules/Collector.lua`):

```lua
-- a single entry in LootHistoryDB.global.history[]
{
  ts           = 1752230400,        -- local epoch seconds (server-local time())
  char         = "Samplehunter-Samplerealm", -- "Name-Realm" of the looter (Util.PlayerKey)
  classFile    = "MAGE",            -- locale-independent class token (for row coloring)
  itemID       = 211296,
  itemLink     = "|cffa335ee|Hitem:211296::...|h[Item Name]|h|r",
  itemName     = "Item Name",
  quality      = 4,
  itemLevel    = 639,
  bound        = "BOP",
  vendorPrice  = 25000,             -- vendor sell price, copper per unit (renamed from sellPrice in v3)
  auctionPrice = {                  -- nested map provider -> key -> copper (nil if nothing captured)
    tsm = { dbmarket = 41200, dbminbuyout = 39500 },
    oribos = { market = 40800 },
  },
  itemType     = "Armor",
  itemSubType  = "Cloth",
  quantity     = 1,
  source       = "KILL",
  sourceDetail = { npcID = 214506, encounterID = 2902, difficulty = 16 },
  zone         = "Nerub-ar Palace",
  mapID        = 2657,
  subzone      = "The Hive",
  confidence   = "CERTAIN",
}
```

### Field semantics

| Field | Meaning |
|---|---|
| `ts` | Loot time, local epoch seconds via `time()`. The primary sort/range key. |
| `char` | Looter's `"Name-Realm"` (`Util.PlayerKey`; on WoW Forever, where names are unique per region, `"First Surname"` with no realm) — the account-wide `char` column that stands in for per-character profiles. |
| `classFile` | Locale-independent class token (`"MAGE"`, `"WARRIOR"`, …) from `UnitClass`. Used only for coloring the character in the UI — never the localized class name. |
| `itemID` | Numeric item id. Denormalized from the link for fast filter/sort/group without parsing links or hitting an uncached `GetItemInfo`. |
| `itemLink` | **Canonical.** Reconstructs the *exact* tooltip (upgrade track, bonus IDs, crafted stats) via `SetHyperlink`; never re-derivable from `itemID` alone. |
| `itemName` | Denormalized name — backs text search and display without a cache lookup. |
| `quality` | Numeric `Enum.ItemQuality` (0 Poor … 5 Legendary; Heirloom/Artifact also occur and show up in the filters and Insights). Denormalized for fast filter/sort and the quality breakdown. |
| `itemLevel` | Effective item level for equippable items; `nil` otherwise. |
| `bound` | Bind state: `nil` \| `"BOE"` \| `"BOP"` \| `"WARBAND"` \| `"WARBAND_UE"` (warbound until equipped). |
| `vendorPrice` | Vendor sell price in **copper, per unit** (captured at loot time — not market price). Renamed from `sellPrice` by the v2→v3 migration (see below). Half of the "value" comparison — see `Util.RecordValue` below. |
| `auctionPrice` | **Nested map** `provider → key → copper` (e.g. `{ tsm = { dbmarket = 41200 }, oribos = { market = 40800 } }`), captured at loot time by `NS.AuctionPrice:GatherAll` (`modules/AuctionPrice.lua`) — every configured capture key from every installed pricing addon (Auctionator / TSM / OribosExchange), not just one. **`nil`** when nothing was captured (no pricing addon installed, item unpriced, the capture set is empty, or every provider errored). A single price for display/comparison is chosen at *read time* by `NS.AuctionPrice:Pick(map)`, which walks the user's configured priority list and returns the first key present (`price, tag`); it is never re-priced after capture — the map is a point-in-time snapshot, not a live market feed. There is no `priceSource` record field: `Pick`'s `tag` return *is* the provenance, computed on read, not stored. |
| `itemType` / `itemSubType` | Localized item class / subclass strings (e.g. `Armor` / `Cloth`); back the type breakdown and the type filter. |
| `quantity` | Stack size for this loot event (the `%d` from `CHAT_MSG_LOOT`; `1` for the singular line). |
| `source` | `SourceType` enum key (see below) — how the item arrived, resolved by the attribution engine. See [data-flow.md](./data-flow.md). |
| `sourceDetail` | Optional, source-specific context table (`npcID` / `encounterID` / `difficulty` / `keystoneLevel` / `questID`). Stored for the export and the M+ keystone breakdown; **not displayed** in the Source column. |
| `zone` | Human-readable zone label at loot time. |
| `mapID` | Stable numeric map id at loot time. Recorded and exported, but **not** a grouping or filtering key: one named zone spans many UiMapIDs (each dungeon floor and sub-map has its own), so grouping by it splits a zone. `zone` is the key everything user-facing uses. |
| `subzone` | Optional finer sub-area string. |
| `confidence` | `Confidence` enum key — `CERTAIN` when a live source stamp was adopted, `INFERRED` on the `OTHER` fallback. |

The denormalized item fields (`itemID`, `itemName`, `quality`, `itemLevel`, `bound`, `vendorPrice`, `auctionPrice`, `itemType`, `itemSubType`) exist so the [browser](./browser.md) table can filter/sort/group thousands of rows without touching item links or the item cache; `itemLink` remains the source of truth for the tooltip.

### Derived value — `Util.RecordValue`, never stored

There is **no `value` field on the record.** Every "worth" figure — the Insights Value breakdown,
the browser's Value column, the CSV export — computes it on read via `Util.RecordValue(record)`
(`core/Util.lua`):

```lua
function Util.RecordValue(record)
  if record == nil then return nil end
  local a = record.auctionPrice and NS.AuctionPrice:Pick(record.auctionPrice) or nil
  local v = record.vendorPrice
  if a and v then return math.max(a, v) end
  return a or v
end
```

`AuctionPrice:Pick` resolves the nested `auctionPrice` map down to a single copper figure via the
user's configured priority list (first present key wins). The map only ever holds *collected* keys
(collection and priority-participation are one flag now — `settings.auction.capture`), so `Pick`
simply returns the highest-ranked source that has a price; `RecordValue` then takes the **higher of**
that picked auction price and `vendorPrice` — a valuable item never reads as worth less than what a
vendor would pay for it. `nil` only when both `vendorPrice` and every captured auction price are
`nil`. Aggregate worth is always `RecordValue(r) * quantity`, never `RecordValue(r)` alone.

Filtering is point-in-time: a row rescued by the whitelist (it failed the normal collection gate but its item id was whitelisted) is written as a plain record, indistinguishable from any other — there is no per-record marker for how it got in, and no field is stripped from `Database:Export`.

## Storage: a dense array

All history lives at `LootHistoryDB.global.history` — an account-wide dense array (see [schema.md](./schema.md)). `Database:Add` (`core/Database.lua`) appends one record and fires `Ka0s_LootHistory_RecordAdded`; that is the only write path during normal play. `Add`, `Amend`, `History`, `Count` and `Delete` resolve the array through a local `historyStore()`, which answers a simulation's session table (`NS.SimStores.history`) first; the paths below except `Delete` always act on the saved array ([data-flow.md](./data-flow.md#capture-path-stores)).

### Rebuild-and-swap on delete

Deletion never leaves holes — every predicate/bulk path **rebuilds a fresh array and swaps it in**:

- `Database:Delete(pred)` (`core/Database.lua`) — keep everything where `pred(r)` is false.
- `Database:PruneOld()` (`core/Database.lua`) — retention cleanup; drops records older than the account-wide `retentionDays` (`0` == keep Always), gated once per session.
- `Database:RepairBoundStates()` (`core/Database.lua`) — the deferred warbound-state split; upgrades under-classified rows in place and fires `HistoryChanged` when it changes any.
- `Database:Purge()` (`core/Database.lua`) — replace with `{}`.

Each of these assigns a new table to `NS.db.global.history` and fires `Ka0s_LootHistory_HistoryChanged`, avoiding both O(n²) shifting and array holes. Because records carry no metatables, the swap is a plain value move.

## Enums

### SourceType

`Constants.SourceType` (`core/Constants.lua`) — the stored `source` values. **String keys are the export contract: do not rename them.** Extending the enum is forward-compatible.

```
KILL · CONTAINER · MAIL · TRADE · AH · QUEST · VENDOR · CRAFT · ROLL
BONUS_ROLL · MPLUS · REFUND · OTHER · DISENCHANT · MILLING · PROSPECTING
```

Companion tables in the same file: `SourceOrder` (display order for grouping/analytics, `core/Constants.lua`) and `SourceLabel` (short UI labels, `core/Constants.lua`).

`SOURCE_IMPLEMENTED` (`core/Constants.lua`) marks the sources with a **live capture path**; it gates the per-source mute UI. Every source now qualifies, so all appear in the option list — the enum stays whole because it is the export contract. See [data-flow.md](./data-flow.md).

### Currency records

A currency loot is stored as a history record with `currencyID` (the structural signal),
`itemType = "Currency"`, `itemSubType = <live currency category>`, `itemName` (currency name),
`quantity`, `quality` — the currency's **own** `C_CurrencyInfo` quality tier — and `bound`, both
captured at loot time. `quality` drives the History table's Name-cell color and fills the Quality
column for currency rows the same way it does for items, and hovering a currency row shows the in-game
currency tooltip (`GameTooltip:SetCurrencyByID`). `bound` is `"WARBAND"` for a Warband-transferable
currency (`C_CurrencyInfo.isAccountTransferable`) and `"BOP"` otherwise, driving the Bound-column lock
glyph. The remaining item-only fields (`itemID`, `itemLink`, `itemLevel`, prices) remain nil.
`itemID == nil && currencyID ~= nil` distinguishes a
currency row. Currency is excluded from every **LOOT** chart — the item-attribute charts
(quality/ilvl/bound/type/top-items) *and* the Loot-by-source / value / per-character charts — so
per-character totals tally across the section; it drives its own **CURRENCY** sections instead (under a
dedicated divider below the **LOOT** divider — see [browser.md](./browser.md)). Currency still counts
in the time/activity strips (`byDay`/`byHour`/`byWeekday`/`byWeekdayHour`/`byZone`) and the headline `records`/`characters`
KPIs. `Database:Stats` computes these off the same filtered pass as
the item stats: `byCurrency` (qty per currency name), `currencySourceMatrix` (currency name →
source → qty), `currencyCharMatrix` (character → currency name → qty — feeds the **Currency by
Character × Type** stacked chart), `currencyBySource` (source → total qty summed across every
currency — its in-dashboard chart was removed but the aggregate is still computed),
`currencyByChar`, `currencyByDay`, and `currencyTotals`
(`distinct`, `events`, `biggestHaul`).

`Database:Stats` also computes five per-character × category matrices (`char → category → magnitude`)
that back the "… by Character" stacked companion charts, **all items-only**: `charBySource`,
`charValueBySource`, `charByQuality`, `charByType`, `charByBound`. `byChar` registers every character
(for the class-color lookup and the `characters` KPI) but its `count`/`value` are items-only, so a
currency-only character is registered with `count = 0` and is skipped by "Loot by character".
(`byKeystone`/`byConfidence` feed the Export only — their dashboard charts and per-character companions
were removed.)

### Reputation records

A reputation change (both clients, `modules/Reputation.lua`, [data-flow.md](data-flow.md#reputation-and-appearances))
is a history record with `kind = "REPUTATION"` and `dir`, `holder` and `kind` stamped explicitly,
because `Util.RowKind` would infer `ITEM` for a row with an itemID and no kind. `holder = char`: the
earning character, even for a warband faction, since nothing is held.

| Field | Value |
|---|---|
| `ts`, `char`, `classFile`, `holder` | as on every row; `holder = char` |
| `dir` | `IN` for a gain, `OUT` for a loss (a loss is written only while `settings.trackLedger` is on) |
| `kind` | `REPUTATION` (`C.Kind.REPUTATION`) |
| `factionID` | the event's faction id |
| `itemName` | the faction name (the text search matches it) |
| `itemType` | `C.REPUTATION_TYPE` = `"Reputation"` (the Type column and filter) |
| `itemSubType` | the standing label **after** the change: `Honored`, `Renown 12`, the friendship rank text, or `Paragon` |
| `quantity` | `abs(delta)`, an integer of at least 1; the sign is `dir`'s. A coalesced change (same faction, direction and source within `C.REP_COALESCE` = 60 s) grows it through `Database:Amend` |
| `repType` | `"base"`, `"friendship"`, `"renown"` or `"guild"` (WoW Forever answers `"base"`) |
| `rank` | optional: the reaction index (base, guild), the renown level, or the friendship rank level |
| `standing` | optional: the bar value after the change (absolute for base, guild and friendship; `renownReputationEarned` for renown) |
| `accountWide` | optional: `true` for a warband faction, else nil |
| `source`, `sourceDetail`, `confidence` | `QUEST` with the quest id and `CERTAIN` after a turn-in; `KILL` / `INFERRED` in combat; otherwise `OTHER` / `INFERRED` |
| `zone`, `mapID`, `subzone` | as on a currency row |

Not set: `itemID`, `currencyID`, `itemLink`, `quality`, `bound`, `vendorPrice`, `auctionPrice`,
`itemLevel`, so `Util.RecordValue` is nil and the row's value is 0.

### Appearance records

A transmog source collected or removed (Retail only, `C.FEATURE.appearances`, `modules/Appearance.lua`)
is a history record with `kind = "APPEARANCE"`, one per source as the client reports it.

| Field | Value |
|---|---|
| `ts`, `char`, `classFile`, `holder` | as on every row; `holder = char` |
| `dir` | `IN` for `TRANSMOG_COLLECTION_SOURCE_ADDED`, `OUT` for `_REMOVED` (a refund; written only while `settings.trackLedger` is on) |
| `kind` | `APPEARANCE` (`C.Kind.APPEARANCE`) |
| `sourceID` | the event's source id (the itemModifiedAppearanceID) |
| `appearanceID` | optional: the visual id |
| `itemID`, `itemLink`, `quality`, `itemSubType` | optional: the source's item, its link when the client has one, its quality (colors the name) and its own subtype |
| `itemName` | the item name, or `Appearance <sourceID>` when unreadable |
| `itemType` | `C.APPEARANCE_TYPE` = `"Appearance"` |
| `quantity` | `1` |
| `newLook` | optional, IN rows only: `true` when no other source of the visual is collected |
| `source`, `sourceDetail`, `confidence` | the fresh context's source and detail (`Attribution:Peek`), always `INFERRED` |
| `zone`, `mapID`, `subzone` | as above |

Not set: `currencyID`, `bound`, `vendorPrice`, `auctionPrice`, `itemLevel`. The item row from the same
loot already carries the value, and a second price would count it twice.

**What the two kinds reach.** Both skip the Minimum quality floor of the default view, the legacy
item breakdowns (`byQuality`, `byType`, `byItem`, `totals.records`; the gate there counts only `ITEM`
and `CURRENCY` gains) and the holdings ledger: `Ledger.RowThingKey` answers nil for them, so the daily
rollup, the Timeline and "Show in Timeline" leave them out, and no claim is posted. They do count in
`Stats().ledger`'s `kindIn` / `kindOut`, and a rep loss or a removal counts toward `lostCount`.
`Database:Stats` fills two aggregates of its own in the same pass:
`reputation = { rows, gained, lost, byFaction = { [name] = { i, o } } }` and
`appearances = { collected, removed, newLooks, byChar = { [char] = n } }` (`byChar` counts IN rows).
They feed the Insights **PROGRESS** block ("Reputation By Faction", "Appearances Collected By
Character") and the Insights CSV's `Reputation Gained`, `Reputation Lost` and `Appearances` rows.

### Confidence

`Constants.Confidence` (`core/Constants.lua`): `CERTAIN` \| `INFERRED`. Surfaces attribution uncertainty in the UI and lets the export flag inferred rows.

> Not part of the record, but related: `Constants.ITEMCLASS_QUEST = 12` (`core/Constants.lua`) is the locale-independent `Enum.ItemClass.Questitem` id the collector's optional quest-item gate keys on — never the localized `itemType` string.

## The `Schema:Set` write seam

Every user *setting* mutation flows through one seam: `Schema:Set(path, value)` in `settings/Schema.lua` — validate → deep-copy → write to the active profile (`NS.db.profile`), or through the row's own `set` for the three stored rows that live in `db.global` (`minimap.shown`, `settings.retentionDays`, `settings.rollupRetentionDays`) → fire the row's `onChange`. Since LibKa0s v1.55.0 the seam is **`LibKa0s-Schema-1.0`**'s: `settings/Schema.lua` builds one runtime instance (`NS.SchemaRuntime`) over this addon's rows and keeps every host name (`Schema:Set`, `:Get`, `:FindRow`, `:Default`, `:ApplyDefault`, `.BulkBegin`, `.BulkEnd`, `:Register`) as a one-line delegate, so no call site moved. The descriptor supplies where a stored row lives (`resolveRoot`, `NS.db.profile`, asked at call time so a profile switch retargets the next read and write), the debug sink, the minimap and retention rows' sweep exemption and this addon's refusal words (`unknown path: <path>`, `invalid value`). With the library absent, a write-completing, log-silent stub in the same file keeps every read and write working. `settings/Schema.lua` holds one row per setting and is the single source of truth for the AceDB default, the panel widget, and the slash get/set/list/reset behavior (see [settings-panel.md](settings-panel.md) and [slash-dispatch.md](slash-dispatch.md)). Paths resolve against the active profile; the three stored rows outside it own their storage through their own `get`/`set`: `minimap.shown` over the global LibDBIcon table (`db.global.minimap.hide`), `settings.retentionDays` over `db.global.retentionDays` and `settings.rollupRetentionDays` over `db.global.rollupRetentionDays`. The resolved library is `NS.SchemaLib`, and the boot check `Schema:Register` is its `Validate`: row shape (`group`, `type`, no duplicate path) plus path resolution against `defaults/Profile.lua`.

The deep-copy (the library's, on every stored write) matters for the two table-valued settings (`excludedSources`, and any reset that passes a schema `default` table): without it, a write would alias the DB to a shared default table and let an in-place mutation poison the default for the rest of the session.

**`writeThrough`: the one path stored without a row.** The descriptor also lists `writeThrough = { "settings.enabled" }` (`LibKa0s-Schema-1.0` minor 2; `options-ui-§1` route (a)). It is data only: no row, label, default or validate. On a full load the Master controls composer declares `settings.enabled`, and **a path with a row always takes the row**, so the checkbox and `/lh enable`/`disable` are validated and reach the row's `onChange` (the latch, then `SettingsChanged`) as before. On a load with the library absent, the Options stub's `MasterControls` composer is hollow and emits no row, and without the list the seam would answer that write `unknown path`. With it, the degradation stub (`hostSchemaStub`, the same file) stores a listed row-less path the way the library does: the root resolved (`nowhere to store` before `InitDB`), the value copied in, **no validate and no `onChange`**, `true`. A caller that needs the reaction runs it itself after the write: the library-less Slash stub's `CliSet` (the degraded `/lh enable` / `disable`) calls `NS.Schema.OnEnabledWritten()`, the same function the row's `onChange` calls on a full load. Every other row-less path is still refused. The stub also carries minor 2's `SetMany` (all or nothing: every entry, a written-through one included, is prepared before anything is stored, and the first refusal answers `false, err, nil, index`) and forwards the instance id from `Get` to a row's `get` and from `ApplyDefault` to `Set`; no row in this addon reads the id. `tests/test_schema_stub.lua` pins each on a real degraded load.

### The rows

A row's `page` is the canvas subcategory it is edited on, its `group` is the tab within that page (options-ui-§13), its optional `subgroup` is a subsection heading inside a tab (options-ui-§7), and its `path` is where the value is stored: four independent facts. The forty-five rows below are on the General page, and the third tab, Filters, holds none; the Tooltip page's rows are under [The Tooltip rows](#the-tooltip-rows), the Toasts page's under [The Toasts rows](#the-toasts-rows) and the Farm page's under [The Farm rows](#the-farm-rows). How the pages draw them is in [settings-panel.md](settings-panel.md).

| Path | Page > Tab | Widget | Default | Notes |
|---|---|---|---|---|
| `settings.enabled` | General > Master controls | CheckBox | `true` | The addon-wide switch. Its `onChange` calls `S.OnEnabledWritten`, which calls `NS.OnEnabledChanged`, which takes or releases the `disabled` hold on the one `LibKa0s-Lifecycle-1.0` latch — so writing this path is what actually stands the addon down or back up (slash-commands-§7). Fires `SettingsChanged` second, after a stand-up has rebuilt the subscriptions. |
| `settings.visibility` | General > Master controls | Dropdown | `"always"` | `always` / `inCombat` / `outOfCombat` / `never`. Honored by `Browser:VisibilityAllows` — `B:Show` refuses, and the two combat transitions hide a window the setting has stopped allowing. Never opens the window by itself. |
| `settings.scale` | General > Master controls | Slider (0.5–2, step 0.05) | `1.0` | **Addon-wide.** `Browser:ApplyChrome` multiplies it by `settings.windowScale` for the History window; the export modal takes it alone. |
| `settings.alpha` | General > Master controls | Slider (0–1, step 0.05) | `1.0` | **Addon-wide** opacity, same two frames. |
| `settings.locked` | General > Master controls | CheckBox | `false` | **Lock all, stores nothing** (#50 F67, owner ruling 2026-12-05). The row's own `get` (`NS.Browser.AllLocked`) reads ticked only while History is locked (`settings.windowLocked`), the farm is locked (`settings.farm.panel.locked`) and no toast feed is unlocked (`NS.State.toastUnlocked`); its own `set` (`NS.Browser.LockAll`) writes History's and the farm's locks in one `SetMany`, then locks every unlocked feed or unlocks the enabled feeds, printing nothing. `/lh lock` / `/lh unlock` and the launcher's **Locked** entry are this `set`; `/lh get settings.locked` reads the computed value. A part's lock moving redraws the panel so the box follows (`NS.Browser.RepaintLockAll`). |
| `state.debugConsole` | General > Master controls | CheckBox | `false` | **Session-only** (`sessionOnly`): shows/hides the debug console; never persisted (`get`/`set` proxy `NS.DebugLog`). Moved here from Interface. |
| `minimap.shown` | General > Master controls | CheckBox | `true` *(the row's sense)* | The LibDBIcon button's visibility, composed from `minimapPath` (launcher-§3, standard v2.65.0). **The CLI path is `minimap.shown`, in the row's own sense; the one stored key is `minimap.hide`**, LibDBIcon's own, and no `shown` key is ever stored (anti-pattern #81), so its `get`/`set` invert at `Schema:Set` — one of the two **stored** rows with accessors of its own, beside `settings.retentionDays` — and the `set` calls `NS.Launcher:SetShown`, which moves the button immediately rather than at the next reload. `defaults/Global.lua` ships `hide = false`, which is the same fact in the other sense. The path carries no `settings.` prefix because LibDBIcon's table lives in the global store, outside the block's. It replaced the Interface tab's **Hide minimap button**. **Exempt from every bulk reset** (launcher-§3, standard v2.54.0): `NS.Schema.RESET_EXEMPT` names it once, as a map from the row path to the stored path (its entry is `["minimap.shown"] = "minimap.hide"`): `Schema:ApplyDefault` skips the row path while a bulk bracket is open, and *Reset all settings* is a profile reset that cannot reach the global table at all. Because the row owns its storage (its own `get` and `set`), `Schema:Register`'s defaults check skips it rather than looking for a `shown` default. A single `/lh reset minimap.shown` still resets it — that is the player naming the row. |
| `state.testMode` | General > Master controls | CheckBox | `false` | **Session-only**: test mode's master, **test all** (#50, F68), composed from `testModePath`, pairing beside **Minimap button**. `get` reads `BrowserTable.AllTestOn()` (every part on: history, toast, farm, tooltip); `set` runs the master act `BrowserTable:SetAllTestMode` only when the value differs. Never persisted. The same act as the bare `/lh test`; combat, Reset all settings and `/lh resetall` end it. |
| `state.sim` | General > Master controls | CheckBox | `false` | **Session-only**: Sim mode, composed from `isSimMode` / `toggleSim` (LibKa0s compose minor 19, R6-SIM), opening the line after Test mode. Ticked while the sim panel is open or a simulation runs; ticking it is a bare `/lh sim`, unticking it stops a running simulation and closes the panel. Never persisted. |
| `settings.qualityThreshold` | General > Capture > *Loot* | Dropdown | `1` (Common+) | Minimum quality to record. Fires `SettingsChanged`. |
| `settings.recordCurrency` | General > Capture > *Loot* | CheckBox | `true` | Record looted currency as `Type=Currency` rows; obeys **Record data from**, ignores **Minimum quality**. Fires `SettingsChanged` (`"currency"`). |
| `settings.recordReputation` | General > Capture > *Loot* | CheckBox | `true` | Record reputation gains and losses as `Type=Reputation` rows ([Reputation records](#reputation-records)); obeys **Record data from**, ignores **Minimum quality**, and a loss needs `settings.trackLedger`. Fires `SettingsChanged` (`"reputation"`); off **unregisters** the Reputation owner's row. |
| `settings.recordAppearances` | General > Capture > *Loot* | CheckBox | `true` | **Retail only** (`clients = C.FEATURE_CLIENTS.appearances`: the registry drops the row on WoW Forever). Record each appearance source collected as a `Type=Appearance` row and its removal as a loss ([Appearance records](#appearance-records)); obeys **Record data from**, ignores **Minimum quality**, and a removal needs `settings.trackLedger`. Fires `SettingsChanged` (`"appearance"`); off **unregisters** the Appearance owner's two rows. |
| `settings.trackLedger` | General > Capture > *Ledger* | CheckBox | `true` | "Track holdings and losses": keeps `db.global.holdings` current (and, from Phase 2, writes gain/loss/transfer rows). Off = loot gains only, as before. Fires `SettingsChanged` (`"ledger"`), which the Reconciler hears to register or drop its capture events. |
| `settings.recordGold` | General > Capture > *Ledger* | CheckBox | `true` | "Record gold": a recorded row for every gold gain and loss, read by the Gold tab; holdings count gold either way. Needs `settings.trackLedger`, and is grayed while it is off. Fires `SettingsChanged` (`"ledger"`). |
| `settings.excludeQuestItems` | General > Capture > *Loot* | CheckBox | `true` | Drop Quest-class items at capture (gates on `Constants.ITEMCLASS_QUEST`, locale-independent). Fires `SettingsChanged`. |
| `settings.excludeAmmo` | General > Capture > *Loot* | CheckBox | `true` on WoW Forever, `false` on Retail | "Ignore ammunition used up in combat": no Loss row for arrows, bullets and thrown weapons spent by shooting or throwing (an item OUT whose reason is `OTHER`, `CONSUME` or `UNTRACKED`, Reconciler's `rowAllowed`). Every gain (a vendor or AH buy, loot, mail, trade) and every deliberate loss or move (`SELL`, `MAIL_SEND`, `ALT_MAIL`, `TRADE_GIVE`, a bank or warband deposit, `DESTROY`) is recorded whatever the setting (R8B-LH3; until then the setting dropped every ammo row). Fires `SettingsChanged` (`"ammofilter"`). |
| `settings.excludedSources` | General > Capture > *Loot* | MultiCheck | `{}` | Stored as *muted* sources; panel renders inverted ("Record data from"), host-drawn from Loot's `afterSubgroup`. Fires `SettingsChanged`. |
| `settings.auction.enabled` | General > AH price (the unheaded lead switch) | CheckBox | `true` | Master switch; `false` short-circuits the capture path (`GatherAll` gathers nothing), so new drops store no auction map — already-stored records are unaffected. |
| `settings.auction.capture` | General > AH price > *Price sources* | MultiCheck (`skipRender`) | `Constants.AUCTION_CAPTURE_DEFAULT` | The single collect-**and**-rank flag per `"provider:key"` source. Schema-backed for the default/slash CLI, rendered as the price table's per-row Enabled checkbox. It also **declares the "Price sources" heading** — `startSubgroup` runs before the `skipRender` check. |
| `settings.windowScale` | General > Interface > *History window* | Slider (0.6–1.6, step 0.05) | `1.0` | The History window's OWN scale, multiplied by `settings.scale` (applied live). |
| `settings.rowHeight` | General > Interface > *History window* | Slider (14–28, step 1) | `18` | History-table row height in pixels; was `local ROW_H = 18` in `modules/BrowserTable.lua`. Clamped on read (`BrowserTable.RowHeight`) because the value comes from SavedVariables. Re-binds the table on change. |
| `settings.dateFormat` | General > Interface > *History window* | Dropdown (`dd-mmm-yyyy`, `yyyy-mm-dd`, `dd/mm/yyyy`, `mm/dd/yyyy`) | `dd-mmm-yyyy` | **Date format**: how full dates are written in the windows (`C.DATE_FORMATS`, `Util.FormatDate`, cached by `Util.ResolveFormats`). The farm windows, the Timeline and the busiest day keep the form they always had at the default (`Util.FormatDateOr`). Short day labels, chart axes and the exports do not follow. An unknown stored word reads as the default. Fires `SettingsChanged` (`"format"`). |
| `settings.timeFormat` | General > Interface > *History window* | Dropdown (`24h`, `12h`) | `24h` | **Time format**: how clock times are written in the windows (`C.TIME_FORMATS`, `Util.FormatClock`). The 12-hour clock widens the History table's Time column from 40 to 58 and the window's narrowest width with it. The exports do not follow. Fires `SettingsChanged` (`"format"`). |
| `settings.timelineMaxLines` | General > Interface > *History window* | Slider (2–16, step 1) | `8` | How many holders the Timeline and Gold > Timeline draw as their own line besides the Total. The richest holders of the charted thing win the slots, after the Character filter has narrowed the field. Per profile. |
| `settings.showTransfers` | General > Interface > *History window* | CheckBox | `true` | "Show transfers by default": History's default Direction filter includes transfers, read when a view that never stored a `dir` is applied (Clear, or reopening the window). Fires `SettingsChanged` (`"view"`). |
| `settings.windowLocked` | General > Interface > *History window* | CheckBox | `false` | **Lock the History window** (#50 F67): History's own lock, gating the History window's title-bar drag and the export modal's title-bar drag (`B:IsLocked`), and hiding the History window's resize grip while on (the grip's `isLocked`, R8B-GRIP; the onChange re-syncs it through `NS.SyncResizeGrips`) rather than un-setting `SetMovable`. The window's header lock mark and `/lh history lock\|unlock` (`/lh lock\|unlock history`) write it; the Lock frame row writes it with the other parts. Fires `SettingsChanged` (`"chrome"`), which repaints the lock mark. Per profile. |
| `settings.windowFolded` | General > Interface > *History window* | none (`skipRender`) | `false` | **History window minimized** (MIN-LH; standalone-windows *The minimize mark*, standard v2.132.0): the History window folded to its title bar. Its control is the window's stock minimize mark (`B:ToggleFold`, `modules/Browser.lua`), which writes it through `Schema:Set` by the window's LibKa0s fold; the onChange lays the window from it (`B:ApplyFold`), so `/lh set settings.windowFolded true` folds it too, and a profile switch re-lays it. A fold never changes `settings.window`: while folded a title-bar drag saves the height the window expands to. A profile stored before the row reads `nil`, expanded; no migration. |
| `settings.gold.text` | Gold > General | Dropdown (`account`, `char`, `charSession`) | `"charSession"` | **Gold broker text** (#60): what the `LootHistoryGold` data source shows, read by `GoldBroker:Refresh`. Fires `SettingsChanged` (`"gold"`). A new key with a default, so no migration is owed. Per profile. |
| `settings.gold.weekStart` | Gold > General | Dropdown (`reset`, `monday`) | `"reset"` | **Week starts on** (#60): where the gold model's week and last week begin (`GoldModel`'s `weekFrom`), read at each `GM.Live` / `GM.Real`, so a change applies at once. Fires `SettingsChanged` (`"gold"`). Per profile. |
| `settings.gold.tipCharacters` | Gold > General > *Gold tooltip* | CheckBox | `true` | **Show characters**: the characters' lines in the gold tooltip, the window (`modules/GoldTip.lua`) and the plain one (`GB.Lines`) alike. The four *Gold tooltip* rows are read by `GP.Contents` each time it opens. |
| `settings.gold.tipMaxCharacters` | Gold > General > *Gold tooltip* | Slider (1-30, step 1) | `15` | **Maximum characters**: the current one included; the rest are "+N more". Clamped on read. Grayed while Show characters is off. |
| `settings.gold.tipChart` | Gold > General > *Gold tooltip* | CheckBox | `true` | **Show the 30-day chart** (the window alone draws one). |
| `settings.gold.tipChanges` | Gold > General > *Gold tooltip* | CheckBox | `true` | **Show changes by period**. |
| `settings.sim.stepDelay` | General > Interface > *Simulator* | Slider (0.5–10, step 0.5) | `1` | The seconds a playing simulation waits between steps (a started simulation plays on its own since LibKa0s v1.76.0). The row's `validate` is `NS.SimHost.ValidStepDelay`, so `/lh set` refuses a value that is not a half step (and clamps one outside the range). The descriptor's `stepDelay` reads it through `NS.SimHost.StepDelay()` as each next step is set, falling back to the default on a stored value the row does not take, so a change applies from the next step. A new key with a default, so AceDB merges it into every profile and no migration is owed. Per profile. Was a fixed 1.5 s constant (OWNER_SCOPE C.11) until the owner's simulator feedback (2026-10-23). |
| `settings.announceIndexing` | General > Interface > *Chat* | CheckBox | `true` | **Announce load-time indexing in chat** (LN-AD-LootHistory): one `Indexing done: History ...` line when the History window's idle warm-up ends. `NS.AnnounceEnabled` (`core/LifecycleSetup.lua`) reads it each time the library's announcer is about to print, so it has no `onChange`. |
| `settings.windowFade.fade` | General > Window | CheckBox | `true` | **Fade windows and displays** (LibKa0s#98, options-ui-§24): the library's `O.FadeRows` row and words. On, every standalone window this addon owns (History, the farm panel, its sessions list, Details, the summary, the instance offer and the toast preset picker) and every LibKa0s window it opens (debug console, export, sim panel, icon browser) fades in on show and out on hide through `W.FadeShow`/`W.FadeHide`, at the two lengths below; off, they show and hide at once. The config is registered once in `OnInitialize` (`NS.RegisterFade`, `core/WidgetsSetup.lua`). |
| `settings.windowFade.fadeIn` | General > Window | Slider (0–1 s, step 0.05) | `0.2` | **Fade-in duration (s)**: seconds from transparent to the window's resting alpha (the History window's is the master opacity). `0` shows at once. Grayed while the fade is off (`disabledIf`). |
| `settings.windowFade.fadeOut` | General > Window | Slider (0–1 s, step 0.05) | `0.2` | **Fade-out duration (s)**: seconds from the resting alpha to hidden; the real `Hide` runs when the fade ends, and a show while it runs turns it back. `0` hides at once. Grayed while the fade is off. |
| `settings.windowFade.toolScale` | General > Window | Slider (0.5–2, step 0.05) | `1` | **Tool window scale** (LibKa0s#167): the size of the library's own windows for this addon: the debug console, copy, export, simulator, performance, icon and skin picker windows, each around its own center. Separate from Master scale (`settings.scale`). The library reads it through the fade's source (`NS.RegisterFade`), and the row's own `onChange` resizes the open windows at once. Never grayed. An added key with a default, so no migration. Per profile. |
| `settings.retentionDays` | General > History | Dropdown | `90` | **Account-wide, not per profile** (owner decision D6): its own `get`/`set` read and write `db.global.retentionDays`, declared in `defaults/Global.lua`, so a profile switch, copy or reset never changes it, and its tooltip says so. `NS.Schema.RESET_EXEMPT` maps it to that key, so no bulk reset reaches it and the profile reset's count leaves it out; a single `/lh reset settings.retentionDays` still resets it, through the same confirm. `0` = keep Always. A change that would delete records, or clear older farm sessions' Log and Kills detail, asks first (`KA0S_LOOTHISTORY_PRUNE`); **No** restores the previous value. The tab's other two controls — the storage readout and **Purge history…** — are bespoke and have no path. |
| `settings.rollupRetentionDays` | General > History | Dropdown | `0` | **Account-wide, not per profile**, for the reason `settings.retentionDays` is: its own `get`/`set` read and write `db.global.rollupRetentionDays` (declared in `defaults/Global.lua`), and `NS.Schema.RESET_EXEMPT` maps it to that key, so no bulk reset reaches it and the profile reset's count leaves it out. `0` = keep Always (the default); the options are `C.ROLLUP_RETENTION_OPTIONS`, with longer floors than the history's because a day is a few bytes. **No confirm:** changing it deletes nothing on the spot; the prune runs once per session from the login deferral, so a shorter window takes effect at the next login, and the tooltip says so. |
| `settings.appearance.source` | General > Skin | (the library's Skin tab; `skipRender`) | `"ka0s"` | Where the skin comes from: `ka0s` (the Ka0s skin below) or `eui` (EllesmereUI's, when its gate holds; otherwise the Ka0s skin stands). Values `NS.SKIN_SOURCE_OPTIONS`. Its `onChange` calls `NS.ApplySkinChoice(value, nil)`, which moves only the source of the applied choice (`Skin:SetChoice`), so the tab's pick and another addon's copy, which call `SetChoice` before they write, repaint once. Per profile; a new key with a default, so AceDB merges it into every profile and no migration is owed (skinning-§3, owner ruling R1). |
| `settings.appearance.skin` | General > Skin | (the library's Skin tab; `skipRender`) | `NS.DEFAULT_SKIN` (`"ka0s"` on Retail, `"forever"` on WoW Forever) | Which Ka0s skin: one of the registered skins (`NS.SKIN_OPTIONS`, built from `Skin:Skins()` in `core/SkinSetup.lua`), so `/lh set` refuses a key no skin has. `ka0s` is Ka0s Default, today's look, and `forever` is WoW Forever. The default is the client's, `Skin:DefaultSkin()` read once at load into `NS.DEFAULT_SKIN` (`core/SkinSetup.lua`, skinning-§2), so a new or reset profile wears Ka0s Default on Retail and WoW Forever on Forever. Its `onChange` calls `NS.ApplySkinChoice(nil, value)`. Read through `NS.SkinChoice()` by the owner's registered `get`; written by its `set`, `NS.WriteSkinChoice`, through this seam. Per profile, no migration. The pair reaches every surface the addon draws, the library's tool windows included (the debug console, the copy windows, the perf and sim panels, the mode strips), with the exceptions [skins.md](skins.md) lists. |
| `settings.appearance.ignorePanel` | General > Skin | (the library's Skin tab, Scope; `skipRender`) | `true` | **Ignore settings panel**: this addon's settings pages stay the client's (LibKa0s-Skin-1.0 `SetIgnore`), live both ways: the skinned chrome is handed back as it was, no reload. Its `onChange` applies only this half. |
| `settings.appearance.ignoreFonts` | General > Skin | (the library's Skin tab, Scope; `skipRender`) | `false` | **Ignore fonts**: every string keeps its own face and size; the skin still colors it. Live. Its `onChange` applies only this half. It wins over a font override. |
| `settings.appearance.font` | General > Skin | (the library's Skin tab, Font and texture; `skipRender`) | `""` | **Font**: a LibSharedMedia font key over the skin's body, title and HUD face (LibKa0s-Skin-1.0 `SetOverride`; the monospace face stays the skin's, a shipped face brings its own sizes and a media pack's face draws at Ka0s Default's), or `""` for the skin's own. Free text, so `/lh set` takes a key a media pack registers later; a key LibSharedMedia cannot resolve leaves the skin's face. Its `onChange` calls `NS.ApplySkinOverride(value, nil)`, live. |
| `settings.appearance.texture` | General > Skin | (the library's Skin tab, Font and texture; `skipRender`) | `""` | **Texture**: a LibSharedMedia status bar key for every bar of data (`NS.SkinBar`), or `""` for the skin's own bar texture. Its `onChange` calls `NS.ApplySkinOverride(nil, value)`, live. |
| `settings.appearance.outline` | General > Skin | (the library's Skin tab, Font outline; `skipRender`) | `"hud"` | **Font outline** (LibKa0s v1.82.0, Skin minor 9, ruling D-06; the default moved from `"all"` in v1.83.0, a stored mode stays): where the skin outlines this addon's text, `"all"` text, `"hud"` text only, or `"off"`; `/lh set` refuses any other value. Written by the tab and by another addon's copy through the write seam's `media.outline`; its `onChange` calls `NS.ApplySkinOutline(value)` (`Skin:SetOutline`), live, and the stored mode is applied with the skin at login and on every profile event. **Ignore fonts** wins over it. |
| `settings.appearance.pickerSeen` | General > Skin | (drawn by nothing; `skipRender`) | `false` | The first-run skin picker was closed on this profile (`core/SkinSetup.lua` `NS.MaybeShowSkinPicker`). Written `true` by the picker's `onClose`: Apply, the gear, the close control or Escape, or another Ka0s addon's **Apply to all Ka0s addons** dismissing it while it was queued; a new or reset profile starts `false`, so it shows the picker once. |
| `settings.toasts.presetPickerSeen` | General > Skin | (drawn by nothing; `skipRender`) | `false` | The first-run toast preset picker was closed on this profile (#46 F62). Declared on General beside the skin picker's memory rather than on the Toasts page, so a profile reset (`/lh resetall`, General's Defaults) puts it back to `false` and the Toasts page's own Defaults never does; a new or reset profile is offered the picker once. Schema v20 writes it `true` into every profile stored before it (`NS.ToastPresets.MarkSeen`), so an upgrade never sees the picker unprompted. |

### The Tooltip rows

The **Tooltip** page (#34b, D33) holds 17 rows on 2026-12-31, General 10 and Containers 7, built by
`settings/SchemaTooltip.lua` (`NS.SchemaTooltip.Rows()`, spliced in by `settings/Schema.lua` after
General's rows and before the Toasts rows). Every path is under `settings.tooltip`, every default reads
that table in `defaults/Profile.lua`, and every `onChange` sends `SettingsChanged("tooltip")`, which
re-reads `modules/HoldingsTip.lua`'s hot-path cache (`HT.RefreshConfig`). The six rows that sat under
General > Interface > *Holdings in tooltips* until #34b kept their paths, and the other ten are new
keys with defaults, so AceDB merges them into every profile and no migration is owed. Per profile.

| Path | Tab | Widget | Default | Notes |
|---|---|---|---|---|
| `settings.tooltip.enabled` | General | CheckBox | `true` | "Show holdings in tooltips": the holdings block (#34, `modules/HoldingsTip.lua`). The block is also hidden while `settings.trackLedger` is off (owner decision D3) and while the addon is stood down. It grays while the ledger is off, and every other Tooltip row while either is off. |
| `settings.tooltip.containers` | General (Lines) | CheckBox | `true` | "Show the per-container breakdown": each holder's count split into icons and counts, in the `segments` order less `hidden`. Off: one count per holder, and the Containers tab grays. |
| `settings.tooltip.warband` | General (Lines) | CheckBox | `true` | "Show the Warband" ("Show the Account" on WoW Forever, `C.ACCOUNT`): a line for the account holder. Off, an account-wide currency draws no block at all. |
| `settings.tooltip.showTotal` | General (Lines) | CheckBox | `true` | "Show the Total line". Off: no Total line, whatever `totalMin2` says. |
| `settings.tooltip.totalMin2` | General (Lines) | CheckBox | `true` | "Show a Total only for 2 or more holders". Off: a Total line closes every block, while `showTotal` is on. |
| `settings.tooltip.maxCharacters` | General (Lines) | Slider (0-30, step 1) | `0` | **Maximum characters (0 = no limit)**: how many characters the block lists. The rest are counted on one "+N more" line and still count in the Total. The character you play is always listed; the Warband (Account) line is outside the limit. Read from HoldingsTip's cache. |
| `settings.tooltip.showHint` | General (Lines) | CheckBox | `true` | "Show the "open in Loot History" hint" (D28): an item's block ends with `<key>: open in Loot History` while the Open in Loot History binding has a key, with the small gap above it (feedback round F21; both `block:Hint`'s, LibKa0s v1.147.0). Nothing while it has no key (it ships on Ctrl-Alt-L, written ALT-CTRL-L; the player can clear it), and never on a currency, since the binding opens items only. |
| `settings.tooltip.modifier` | General (Display) | Dropdown | `"none"` | "Only while holding": `none` / `shift` / `ctrl` / `alt` (`C.TOOLTIP_MODIFIER_OPTIONS`). Anything but `none` draws the block only while that key is down (`Compat.ModifierDown`). |
| `settings.tooltip.separator` | General (Display) | CheckBox | `true` | "Show the separator line" (D34): a spacer line above the header, with a one-pixel `lh.tipRule` hairline across it (the `rule` of `modules/HoldingsTip.lua`'s `block:Header`, LibKa0s-TooltipBlock-1.0). Off: no spacer and no rule. |
| `settings.tooltip.headerSize` | General (Display) | Slider (0-6, step 1) | `2` (`C.TIP_HEADER_SIZE`) | "Header size increase (px, 0 = same)" (D35): how many pixels larger than the tooltip's text the header line draws; 0 leaves its font alone. The `step` of `block:Header`, which rounds it and holds it to the range. |
| `settings.tooltip.segments` | Containers | reorder list (`widget = "ReorderList"` in the schema; drawn by the pooled `NS.MakeReorderPool`, LibKa0s#161; `type = "table"`, `skipRender`) | `{ "bags", "equipped", "bank", "tabs", "mail", "auctions" }` | "Container order" (D32): the order the breakdown draws, written whole by the segment editor's drag. Its `validate` (`ST.ValidSegments`) takes an array of known containers, each at most once; on read `HoldingsTip.SegmentOrder` appends any it lacks in the default order. |
| `settings.tooltip.hidden` | Containers | the editor's shown boxes (`type = "table"`, `skipRender`) | `{}` | "Hidden containers": container -> `true`, written whole, stored inverted so a container a later client adds starts shown (`ST.ValidHidden`). |
| `settings.tooltip.icons` | Containers | `IconBrowser` (`type = "table"`, `skipRender`) | `{}` | "Container icons": container -> a texture id (a positive number) or a path (`ST.ValidIcons`): a game icon, a raid marker or a LibKa0s glyph (feedback round F22). An absent entry is the D29 default (`C.TIP_ICONS`), and a pick equal to it is stored as no entry. |
| `settings.tooltip.iconColors` | Containers | the editor's Icon color swatches (`ColorPicker`, `type = "table"`, `skipRender`) | `{}` | "Container icon colors" (feedback round F22): container -> a glyph's color as the icon browser stores it, six lowercase hex digits (`"rrggbb"`, Quick Comms' storage shape; `ST.ValidIconColors` through the library's `ValidColor`). Read only while the container's icon is a glyph, which the block draws whole and tinted; an item icon is never tinted. White, a clear and a non-glyph pick store no entry. |
| `settings.tooltip.iconSize` | Containers | Slider (8-24, step 1) | `12` (`C.TIP_ICON_SIZE`) | "Icon size (px)": the container icons' size in the block (the split layout's second line draws them 2 px smaller). Clamped to the range on read. |
| `settings.tooltip.layout` | Containers | Dropdown | `"line"` | "Layout" (D30, `C.TIP_LAYOUT_OPTIONS`): `line` one line per holder; `split` the holder's total, with the breakdown on an indented second line; `key` the line, plus a key line naming the icons the block drew; `lineTotal` the line with `= n` at its end. Any other stored value reads as `line`. |
| `settings.tooltip.showAge` | Containers | CheckBox | `false` | "Show the age of old counts" (D31): the holder's oldest stored container a day or more old draws its count muted, with its age after it. Off: an old count draws like any other. |

The four whole-value rows are written whole through `Schema:Set`, like `settings.excludedSources`, and
the page Defaults, `/lh reset` and **Reset tooltip layout…** reach them as rows. Reset tooltip layout
restores `NS.SchemaTooltip.LAYOUT_PATHS` (`segments`, `hidden`, `icons`, `iconColors`, `iconSize`,
`layout`) in one bulk bracket. `tests/test_schema.lua`'s `PARTITION` pins the per-tab totals (Tooltip
General 10, Containers 7).

### The Toasts rows

The **Toasts** page (#38, toast spec §9) holds 313 rows on 2026-12-31: 104 for each of the three feeds and one page-wide. `settings/SchemaToasts.lua` builds them from **one per-feed builder** (the file-local `feedRows`), so every feed emits the same leaves in the same order; `NS.SchemaToasts.Rows()` answers `main`, `progress` and `extra` in that order, then the page-wide row, and `settings/Schema.lua` appends that array to its own before the runtime is built. Each feed row has `path = "settings.toasts.feeds.<fid>.<leaf>"`, `page = "Toasts"`, **`feed = <fid>`** (the stamp the page's banner filters on: the descriptor's `rowsForPage` keeps the rows whose `feed` is the banner's pick, plus the unstamped page-wide row) and a default read from `defaults/Profile.lua`'s `settings.toasts.feeds[fid]`. Every `onChange` sends `SettingsChanged("toasts")`, the composer rows' too, and the Screen slot row also sets `grow` to the slot's direction and clears the nudge. The slash CLI reaches every row as an ordinary path, for example `/lh set settings.toasts.feeds.progress.enabled true`.

| Tab | Rows per feed | What |
|---|---|---|
| General | 9 | `enabled`; *Placement*: `slot` (nine slots, `C.TOAST_SLOTS`), the nudge `x` / `y` (±`C.TOAST_NUDGE_MAX`, 600, the Feed's `NUDGE_MAX`), `grow`, `align`, `iconSide`, `width`, `gap` (0-24, 0 since the owner's 2026-12-07 call, 1 from #50 F73; F28: placement); then the page-wide `settings.toasts.hideAlerts` under *Hide Blizzard alerts (all feeds)*, drawn on every feed's General tab (options-ui-§14) |
| Layout | 1 | `layouts`, `{ [GainKind] = layout }` (feedback round F16-F20, F27), a `table` row with `skipRender` and `validate = ST.ValidLayouts`, drawn by the tab's layout editor (`settings/PanelToastLayout.lua`, [settings-panel.md](settings-panel.md#the-toasts-page)), which writes it whole. Empty by default, so every kind draws `NS.ToastLayout.Default`, the Advanced preset's layout (PL1, below); `ToastModel.LayoutOf` normalizes it on read. The slot shape is below |
| Style | 44 | *Background*: `bgColor` with `bgColorFromSkin` and `useClassColorBgColor`, `bgType`, `bgColor2` with `useClassColorBgColor2`, `bgTexture`; *Border*: the `O.BorderGroup` rows and `borderByQuality`; *Text*: the `O.FontGroup` rows and `fontSize2`; *Icon* (#43, F47, shared by every toast icon on the feed): `iconShow` (Show icon, on; off, no icon draws and the text takes its width), `itemIcon` (Use the item's icon, #57, on; off, an item toast draws `C.TOAST_KIND_ICON.ITEM`, the generic bag, and an appearance its kind's icon; grayed while Show icon is off), `iconSize` (16-64, 36), `iconZoom` (Icon crop (%), 8-30% in 1% steps, 8%: the library's `ICON_CROP` is both the default and the floor, and a stored lower value draws at 8%, skinning-§11, R11) and `iconAlpha` (Icon opacity, 0-100%, 100%), these three grayed while Show icon is off, then a second `O.BorderGroup` on the `icon…` leaves (`keys`: `iconBorderStyle` (`Solid`), `iconBorderSize` (1), `iconBorderColor` (black), `useClassColorIconBorder`, `iconBorderStyleFromSkin` (on: the skin draws the icon's edge, as before), `iconBorderColorFromSkin`; `fromSkin = "icon"`, so the style companion follows the skin's icon border family and governs the thickness too) and `iconBorderByQuality` (Use the quality color, off; grayed while `iconShow` is off or `iconBorderStyleFromSkin` is on); *Size*: `rowHeight`, `padding`; *Kind colors*: `colors.xp`, `.rep`, `.skill`, each with its `…FromSkin` |
| Motion | 7 | `enter` (`none`, `fade`, `left`, `right`, `up`, `down`; `up`/`down` name the way the toast moves, F14), `exit` (`none`, `fade`, `left`, `right`, `up`, `down`, the way the toast moves as it leaves, passed as is; F31), `enterTime`, `hold`, `fade` (**Exit duration (seconds)**, the Feed's `fadeTime` and `exitTime`), `pulse`, `smooth`. Defaults (owner, 2026-12-07): enter Slide from the right in 0.5 s, hold 5 s, exit Slide to the right in 0.5 s, pulse and smooth on |
| Countdown | 15 | `timerBar` (moved from Motion, on by default, F14); *Bar*: the `O.BarGroup` rows (`barTexture`, `barAlpha`, `barColor`, `useClassColorBar`, `barTextureFromSkin`, `barColorFromSkin`); *Shape*: `barHeight` (1-12, 1 since #50 F74), `barPosition` (bottom, top), `barDirection` (drain, fill), `barFrom` (left, right), each grayed while the bar is off; *Track*: `barTrack` (off), and `barTrackColor` with `useClassColorBarTrackColor` and `barTrackColorFromSkin` (F25) |
| Behavior | 28 | *Kinds on this feed*: `kinds.item`, `.money`, `.currency`, `.reputation`, `.appearance` (Retail), `.xp`, `.skill`; *Details*: `price` (none, vendor, ah, both, highest), `ilvl`, `counts`, `source`, `minQuality`, `hideSources` (a set, host-drawn); *Highlights and sounds*: `hl.mount`, `hl.legendary`, `hl.upgrade`, `hl.appearance` (Retail), each with its `…Sound` (a LibSharedMedia sound, `""` for none), and `soundChannel` (`Master`, `SFX`, `Dialog`; `C.SOUND_CHANNELS`, an unknown word plays on Master); *On screen* (settings rework 2026-12-09, D1): `shown` (up to `C.TOAST_SHOWN_MAX`, 10), `merge`, `showInCombat`, `clickThrough`, `pin`, `hoverTip` (Show tooltip on hover, D36). `minQuality`'s label is *Minimum toast quality* |

**A stored layout** is `{ kind = <GainKind>, slots = { [slot] = <slot> }, icon, fmt }`, the slots `TL.SLOTS`: `icon` (the overlay on the icon), then three rows of a left and a right slot (#51 F81): `tl` and `tr` (Row 1, the title row), `r1l` and `r1r` (Row 2) and `r2l` and `r2r` (Row 3), Rows 2 and 3 each on while one of its slots holds an element (F27). The keys kept their stored names, so no stored key changed meaning. The former bottom row (`r3l`, `r3r`) is retired (#51 F81): `Normalize` folds a stored one's elements onto the end of Row 3 on the same side (`r3l` onto `r2l`, `r3r` onto `r2r`), each once (one already there stays put) with its color override, the old slots' style dropped, and the v22 step stores that fold. The full-width line (`sub`) is retired (#43's F44): a layout stored before it loads with its `sub` elements moved, by `Normalize` after the row fold, to the end of the first empty left slot under Row 1 (`r1l`, then `r2l`), else to the end of `r2l`. The layout's own `icon` (F46) is the player's pick of a fixed-icon kind's icon (`TL.ICON_KINDS`: money, reputation, appearance, XP, skill-up), a texture path or a positive whole file id; nil keeps the kind's default (`C.TOAST_KIND_ICON`), and so does a pick the client can no longer draw (`Compat.IconResolves`, a probe texture's `SetTexture` refusing it, H5), and `Normalize` drops it for an item or a currency and for any other value. A **slot** is `{ elements = { <id>, ... }, sep, custom, size, font, outline, shadow, colorMode, color, colors, tpl }` (`tpl` the per-slot wording, #52 F86, below): the element ids in order (each one the kind offers, `TL.ElementsFor`, once per slot; an element may sit in several slots, round 2's F36), `sep` one of `space`, `pipe`, `dot`, `slash`, `dash`, `comma` or `custom` with `custom` its text (at most `TL.CUSTOM_MAX`, 8, characters), `size` 8 to 24 or nil (the row's), `font` a LibSharedMedia font or nil, `outline` `NONE`, `OUTLINE`, `THICKOUTLINE` or nil, `shadow` a boolean or nil (nil inherits the feed's), `colorMode` `element` (each element's own color), `slot` (one slot color, `color`) or `class` (the player's class color with `color`'s alpha, options-ui-§17), `color` `{ r, g, b, a }`, and `colors` `{ [id] = { r, g, b, a } }`, the per-element overrides the element mode reads (F20), kept by `Normalize` only for the slot's own elements: each slot an element sits in has its own, kept by a reorder inside the slot (`TL.Place`) and dropped when `TL.Remove` takes the element out of that slot. `Normalize` drops what it cannot read and never writes the stored table. An item no longer offers *Appearance collected* (`look`, F42): a stored one is dropped from an item's layout. Each kind's elements follow #51 F82's review (the spec's *Element review* appendix): one element per datum, so a retired id reads as its survivor (`TL.RENAMES`: item and currency `count` → `change`, currency `cap` → `progress`, money `name` → `change`, appearance `sourceItem` → `name`, skill-up `skillCap` → `progress`, XP `percent` → `progress`; dropped where the survivor already sits in the slot, its color override moving with it) and Total (`amount`) on reputation, XP and skill-up is removed (`TL.REMOVED`), both by `Normalize` on read and by the v23 step in place. An OWN element may carry a `feature` key read against `C.FEATURE` at call time (clients-§3/§4): Warband (`warband`, reputation) and money's Held by container (`bags`, #52 F93: on WoW Forever it would repeat Total) are `warbandBank`, so on WoW Forever they are neither listed, placed nor kept by `Normalize`, and `TL.Default` and `TL.Build` leave them out (no money default or preset places Held by container on WoW Forever); skill-up's Proficiency (`proficiency`) is `toastProficiency` (WoW Forever) and Expansion (`expansion`) `toastExpansion` (Retail), #52 F92. #52 F89 split Item's Upgrade into Upgrade full (`upgradeFull`) and Upgrade short (`upgradeShort`): a stored `upgrade` reads as `upgradeFull` (`TL.RENAMES_V24`, by `Normalize` on read and by the v24 step in place). #52 F91 added XP's XP at level (`xpCur`), XP for level (`xpMax`) and Time to level (`timeToLevel`).

**The element templates and formats** (#52 F84, F85; `modules/ToastTemplate.lua`) are the layout's `fmt`, `{ [id] = { tpl, money, num } }`, sparse: nil (no entry, or a missing field) is the shipped default. `tpl` is the element's template on this toast type: text with tags, at most `TT.MAX` (64) characters on one line, keeping the element's one value token (`{value}`, or `{diff}` on `upgradeFull` and `upgradeShort`, `TL.ValueToken`), with the global tokens `{icon:<glyph>}` (a glyph of the vendored LibKa0s catalog) and `{atlas:<name>}` anywhere; a typed `|` draws a bar (escaped to `||`). The shipped defaults stay localized strings (`L["Total: %s"]`, read through `ToastTemplate.FromFormat`; `TC.DefaultTemplate(kind, id)` answers one in template form). `money` is `gold` (`1,234` and the gold coin) or `short` (`1.2k` and the gold coin), each the full coins under a gold, on a money-valued element (`TL.ValueKind`: money's Change, Total, Held by container, Session total and Per hour; an item's Price, AH price and Vendor price); nil is `coins`, the full amount in the client's coin icons. The letters form `gsc` is retired (LH-02): `Normalize` drops a stored one like any unknown word, so it reads as coins with no migration. `num` is `short` (`1.2M`) on a count-valued element; nil is `full`, the client's digit grouping. `Normalize` keeps an entry only for an element the kind offers on this client, drops a template that does not compile (`ToastTemplate.Compile`: too long, more than one line, an open `{`, an unknown tag, icon or atlas name, or no value token), so the element draws its default, and drops a format on the wrong kind of element or a word it does not know (the default words, `coins` and `full`, are stored as nil). A layout's templates compile once, when `ToastModel.LayoutOf` builds its cache (`Normalize`'s sink, read back by `ToastModel.TemplatesOf`), and are dropped with it on `Rebuild`; a paint only fills them (`ToastTemplate.Fill`). An element whose value is nil draws nothing, its template's words with it, so the slot never shows `Session:` with no session; a state word (Capped at a cap, a level-up's `Level 71`) is the whole piece and takes no template.

**The slot string and the Text elements** (#52 F86, F87; `TL.SlotString`, `TL.ParseSlotString`). A slot may also carry `tpl`, `{ [id] = <wording> }`, sparse: its **per-slot wording**. An element's wording is a template (as `fmt[id].tpl`, at most 64 characters) written with `{value}` whatever the element's value token (the upgrade elements' too); it wins over the type template in this slot only, hides with its element's nil value, and goes with the element when `TL.Remove` takes it out of the slot. A **Text element** (`text1`..`text4`, `TL.TEXT_IDS`) is offered on every type (`TL.Offers`; `TL.ElementsFor` does not list them), up to four per slot: its wording is its text, a template with no value token (`{value}` is an unknown tag in it), drawn as one piece in the slot's color mode, its color override `colors[textN]`, dropped and ellipsized like any element. `Normalize` keeps an entry of `tpl` only for an element the slot holds whose wording compiles (a renamed element's follows it), drops a Text element with no wording that compiles to some text, and moves no Text element out of a retired slot; a slot with no wording left has no `tpl`. Each slot's wording compiles once with the layout's cache (`Normalize`'s slot sink, read back by `ToastModel.SlotTemplatesOf`) and is dropped on `Rebuild`. The **slot string** is the slot's pieces joined by its separator (`TL.SepText`): an element's piece is its wording with `{value}` written `{<id>}`, else `{<id>}`; a Text element's is its text. `TL.ParseSlotString` reads a typed one back into a new slot table (the slot's style and its elements' color overrides kept; a Text piece whose text the slot already holds keeps that Text id, and so its color; a new one takes the lowest free id), never writing the layout. On every separator each piece the slot already shows that stands untouched and set off by the separator stays whole (an element with wording, then each Text's text; a bare `{<id>}` is not one, so words typed before it lead it), so a wording or a Text that holds the separator (a custom `-` in `Per-hr`, or a comma wording kept when the separator becomes Comma) survives an edit elsewhere in the string (#52 R1). The rest it splits on the separator, never inside a `{...}` token, so a custom `-` leaves `{atlas:bags-greenarrow}` whole (each piece trimmed, empty pieces skipped). A blank separator (the space, or a custom one of spaces or nothing) cannot tell two pieces' words apart, so there the words between the held pieces are cut between two element tags at the first separator after the left one: the words before the first tag lead its piece, a gap's words after that separator lead the next piece, the words after the last tag end the last, a gap with no separator leaves both tags in one piece (refused), and a run of words with no element tag is one Text piece. A new word typed between an untouched piece and its neighbor therefore goes with the neighbor when that one was edited or bare, and stands as a new Text piece between two untouched ones. A piece with one element tag (which may repeat) is that element and its words its wording; a piece with none is a Text element. It refuses, with the reason and saving nothing, a string longer than `TL.SLOT_STRING_MAX` (256) characters or on more than one line, and a piece that names two elements, an unknown tag (`{value}` and `{textN}` included), an element the type does not offer on this client, an element already in the slot, a fifth Text piece, or a wording that does not compile. The string `TL.SlotString` shows answers an equal copy of the slot, so a commit with no change changes nothing.

**The toast presets** (#46 F61, `defaults/ToastPresets.lua` and `modules/ToastPresets.lua`) are four setups of these rows: Simple, Intermediate, Advanced (a new profile's feeds) and Expert (Loot, Progress, and the third feed as a Wallet for money and currencies, its `x` built from Loot's `x` less Loot's `width` after the reset (its default) less 12, held inside the nudge range). **A preset replaces each feed whole** (#50 F76): `NS.ToastPresetData.Fields(name)` builds every feed from its own defaults (`defaults/Profile.lua`) and lays the preset's own fields (`FIELDS`: `enabled`, `kinds.*`, `slot`, `x`, `y`, `grow`, `shown`, `minQuality`) on top; a feed it turns off is its defaults with `enabled = false`. `NS.ToastPresets.Apply(name)` writes every stored row of all three feeds (every Toasts row whose `feed` is that feed) in **one** `NS.Schema:SetMany` (act `preset`, so one `[Set] preset <id>: N rows` line and one `SETTINGS_CHANGED "toasts"`), telling the slot row it is a batch with its own grow and offsets (`NS.SchemaToasts.dropping`, as a drag's drop does); `Match(feeds)` names the preset the feeds equal on its own fields, or nil (a look changed after an apply still names it; a feed the preset turns off is held to `enabled = false` alone); `Snapshot()` and `Restore(snap)` take and write back the same rows, the feeds whole (a restore refuses a profile other than the one it was taken on). The page-wide toast settings (`hideAlerts`, `presetPickerSeen`) are never a preset's. Each preset also carries **its own toast layouts** (#51 F83): a feed's `layouts` spec, per kind it shows, built at apply time by `NS.ToastLayout.Build` with the dot separator (an element the client lacks is left out), a kind left at its default storing none, and `layouts` is not a `D.FIELDS` key, so the match never reads it. A slot spec is its element ids with two optional fields (PL1): `sep`, its own separator (a `TL.SEPARATORS` word, which wins over the dot), and `tpl`, its per-slot wording (`{ [id] = wording }`, kept as `Normalize` keeps a stored slot's: a wording that does not compile, or names an element not in the slot, is dropped). **The layouts follow the owner's SmokeTest1 profile** (PL1, `docs/superpowers/specs/2026-12-06-preset-layouts-design.md`, amending #51 F83 and #52 F94's "no new element, no wording"): Intermediate is SmokeTest1 as stored (its money placeholder Text left out); Simple is Intermediate less Row 3 and less Source; Advanced is Intermediate plus a figure or two and stores none, because `modules/ToastLayout.lua`'s `DEFAULTS` are its layouts, so a new profile equals Advanced; Expert is the richest. The item's Name and Upgrade short and the appearance's Equip slot and Item type keep the owner's space, the appearance's Item type reads `({value})` (*Chest (Plate)*), and the skill-up's Row 3 left lists Proficiency then Expansion, so each client draws its own. Per type (Row 1 / Row 2 / Row 3, left / right; `·` the dot, `␣` the space): **Item**: Simple ilvl, Name␣Upgrade short / Change, Held by container / Price (Prices pick); Intermediate and Advanced ilvl, Name␣Upgrade short / Change, Held by container / Source, Vendor price / AH price; Expert as Intermediate with Held by container · Session total and Vendor price · Bind type. **Money**: Simple Change, Total; Intermediate Change / Source, Total; Advanced Change / Source, Total / Session total; Expert (the Wallet) Change / Source, Total / Held by container (Retail), Session total / Per hour. **Currency**: Simple Name / Change, Progress; Intermediate Name / Change, Progress / Source; Advanced adds To go in Row 3 left; Expert Weekly cap · Session total / To go in Row 3. **Appearance**: Intermediate Name, Equip slot␣(Item type); Advanced Name, Equip slot␣(Item type) / Source, New look; Expert Name / Source, Equip slot␣(Item type) / New look. **Reputation**: Intermediate Faction / Change, Progress / Source, Standing; Advanced adds To go in Row 3 right; Expert Standing · Session total / To go · Warband (Retail) in Row 3. **XP**: Intermediate and Advanced Title / Change, Progress / Source, To go / Time to level; Expert To go · Rested / Time to level · Per hour in Row 3. **Skill-up**: every preset that shows it Name / Change, Progress / To go, Proficiency (WoW Forever) or Expansion (Retail). `tests/test_toast_presets.lua` pins each preset's layouts against this table on both clients, and `tests/test_toast_render.lua` pins every default and preset's render against `tests/toast_render_golden.txt`, re-cut from the PL1 code on both clients.

Each feed's three appearance rows (`kinds.appearance`, `hl.appearance` and its sound) are declared `clients = C.FEATURE_CLIENTS.toastAppearances`, which serves Retail and WoW Forever (#43, F43), so both clients draw them. The defaults (feedback round F19: no feed is built in): Loot (`main`) is on at Bottom Right, nudged (-220, 180), growing up, with items, money, currencies and appearances; Progress (reputation, experience and skill-ups) is on at Top Center, 40 below the top edge (`y = -40`, #45 F58; it was -160), growing down; the Third feed (every kind) at Top Left ships off. `core/DatabaseMigrations.lua`'s v18 step writes the old defaults (Main with every kind, Progress off) into every profile that existed before it and stored nothing, so an existing profile looks as it did; a fresh install (no history, and a profile with no settings of its own) is left on the new ones. Every `FromSkin` companion defaults true, so a new feed wears the skin. The leaves are keys with defaults, so AceDB merges them into every profile; the only migration owed is v18's, which keeps an existing profile's feeds as they were under F19's new defaults. `tests/test_panel_toasts.lua` pins the leaves per feed (equal across feeds, each with a default equal to the row's), and `tests/test_schema.lua`'s `PARTITION` pins the per-tab totals.

**The leaves the Feed reads.** `NS.ToastModel`'s three getters turn a feed's leaves into the Feed descriptor's tables, one reused table per feed, read by the Feed only when it builds and on `Refresh()`:

| Getter | Feed key ← profile leaf |
|---|---|
| `M.LayoutFor` | `slot`, `x`, `y`, `shown`, `width`, `rowHeight`, `iconSize`, `padding`, `gap`, `align`, `iconSide` ← the same leaves; `grow` ← `"DOWN"` when the leaf is `"down"`, else `"UP"`; `countEdge` ← `true`, always (#43, F45: the Row 1 right slot draws at the toast's top-right text edge, right-aligned with Rows 2 and 3's right slots, the title fitted before it; mirrored under right alignment) |
| `M.MotionFor` | `enter` ← `enter`, `up` and `down` swapped into the Feed's side-it-comes-from words (F14; a word outside the six is left out, so the Feed's default applies); `enterTime`, `hold`, `pulse`, `smooth`, `pin` ← the same leaves; `timerBar` ← the leaf, on unless `false` (F14); `fadeTime` ← `fade`; `mergeWindow` ← `merge`; `rightDismiss` ← `true` (not a setting, D14); `settle` ← `C.TOAST_COUNT_SETTLE` |
| `M.StyleFor` | the background, border and font leaves under their own names (`bgColorFromSkin`, `bgType`, `bgColor`, `bgColor2`, `bgTexture`, `borderStyleFromSkin`, `borderStyle`, `borderSize`, `borderColorFromSkin`, `borderColor`, `fontFromSkin`, `font` (left out when `""`), `fontSize`, `fontSize2`, `fontFlags`, `fontShadowFromSkin`, `fontShadow`, `fontColorFromSkin`, `fontColor`); the countdown bar's `barTexture`, `barTextureFromSkin`, `barColorFromSkin`, `barHeight`, `barPosition`, `barDirection`, `barFrom`, `barTrack`, `barTrackColor`, `barTrackColorFromSkin` under their own names, `barColor` ← the swatch (or the class color under `useClassColorBar`, which turns `barColorFromSkin` off) at the swatch's own alpha, `barAlpha` passed through for the library to multiply into whichever color it draws, the skin's included (F48), and the track's class color the same way (F25); `borderTint` ← `borderByQuality`; `borderClass` ← `useClassColorBorder`; `fontClass` ← `useClassColorFont`; `fontSizeFromSkin` ← `false`, so the stored sizes draw; the icon's `iconZoom`, `iconAlpha`, `iconBorderStyle`, `iconBorderSize` under their own names, `iconBorderFromSkin` ← `iconBorderStyleFromSkin`, `iconBorderColor` ← the swatch, or the class color at the swatch's alpha under `useClassColorIconBorder` (F47). The Feed has no class fill, so the getter resolves `useClassColorBgColor` (and `useClassColorBgColor2` for the gradient end) itself: a resolved class color is passed as `bgColor` with `bgColorFromSkin` off. The glow's color is left out, so the Feed draws it from the skin; its width and breath are fixed, `glowThickness` ← `C.TOAST_GLOW_THICKNESS` (1 UI unit) and `glowIntensity` ← `C.TOAST_GLOW_INTENSITY` (a 0.4 peak), constants and not settings |

The kind colors are not Feed style: `NS.ToastContent` reads `colors.<kind>` (or the owner token `lh.toast.<kind>` while its `FromSkin` is on) into the row's title color. The icon's per-row part is the content's too (#43, F46, F47): no `spec.icon` while `iconShow` is off; an item's and an appearance's own icon while `itemIcon` is on (#57: the payload's, else `Compat.ItemIcon`'s chain over `C_Item.GetItemIconByID`, `GetItemInfoInstant`'s fifth return and `GetItemIcon`, by id then by the link's id; an item not loaded yet draws the question mark, an appearance its kind's icon, while `Toasts.AwaitItemIcon` waits for its data and repaints the row in place); a fixed-icon kind's `layout.icon` ahead of `C.TOAST_KIND_ICON`; and `spec.iconBorderColor`, which wins over the style's, the quality color (items, currencies and appearances) while `iconBorderByQuality` is on, else, while the icon's edge is the style's (`iconBorderStyleFromSkin` off) and its color the skin's with no class color, the skin's `icon.border` token, read per paint so a skin switch's repaint takes it.

### The Farm rows

The **Farm** page (#39, farm spec §9) holds 49 rows on 2026-12-31, General 13, Auto start 21 and Activity 15, built by
`settings/SchemaFarm.lua` (`NS.SchemaFarm.Rows()`, appended by `settings/Schema.lua` after the Toasts
rows). Every row's `onChange` calls `Farm:OnSettingChanged(leaf, v)` first (the idle ticker re-arms,
and **Pause when AFK** off resumes an AFK pause), then sends `SettingsChanged("farm")`, which the
instance offer (`modules/FarmOffer.lua`, D37) hears to register or unregister its two events.

| Path | Tab | Widget | Default | Notes |
|---|---|---|---|---|
| `settings.farm.pauseOnAFK` | General (Session) | CheckBox | `true` | **Pause when AFK** (F3). |
| `settings.farm.idleMinutes` | General (Session) | Slider (0-30, step 1) | `5` | **Pause after idle**; 0 is off (F2, D16). |
| `settings.farm.showPanelOnStart` | General (Farm panel) | CheckBox | `true` | **Show the panel when a session starts**: one the player starts. An automatic one follows `auto.panel`. |
| `settings.farm.panel.locked` | General (Farm panel) | CheckBox | `false` | **Lock the farm panel** (feedback round 2, F30; #50 F67): the farm's own lock, alone over the farm panel, its Sessions list and the Session summary and details windows (`FarmPanel.IsLocked`, `FarmDetails.IsLocked`); History's lock no longer holds them. Its header's lock mark, `/lh farm lock|unlock` (`/lh lock|unlock farm`) and the Lock frame row write it. Per profile. |
| `settings.farm.hudBasis` | General (Farm panel) | Dropdown | `"gross"` | **Gross or net values**: `gross` or `net` (net takes costs off), feedback round F2. The Gross / Net switches on the farm panel's HUD, the sessions list and the summary write it through `Schema:Set` (`FP:SetBasis`); the HUD's two boxes, the sessions list's totals, rates and star, the summary and the finish chat line all read it. Schema v17 carried the retired `headlineBasis` into it. The retired **Headline value** (`headlineValue`, F3) has no row: the HUD shows vendor and AH value side by side, the sessions list and the summary rank by AH value, and the Farm tab's Measure starts at AH. |
| `settings.farm.sessionsPrice` | General (Farm panel) | Dropdown | `"ah"` | **Sessions list price** (#53): `vendor` or `ah`, the price the docked sessions list values items at (its totals, rates, headers and both stars). The list's Vendor / AH switch writes it through `Schema:Set` (`FP:SetSessionsPrice`, `modules/FarmSessions.lua`). An item with no AH price counts at its vendor price (`FarmModel.Totals`, F8), so on WoW Forever with no AH addon both read the same. Money is not offered here (the Farm tab's Measure has it). Per profile; a new key with a default, so no migration. |
| `settings.farm.panel.scale` | General (Farm panel) | Slider (0.5-2, step 0.05) | `1` | **Farm panel scale**: the farm panel's own, times Master scale (`FP:OnChromeChanged`, `B:ApplyChrome`). The Sessions list and the Session windows keep the master rows alone. |
| `settings.farm.panel.alpha` | General (Farm panel) | Slider (10%-100%, step 5%) | `1` | **Farm panel opacity**: the farm panel's own resting opacity, times Master opacity. |
| `settings.farm.panel.hideInCombat` | General (Farm panel) | CheckBox | `false` | **Hide in combat**: the farm panel hides at the pull and comes back when the fight ends (`FP:ApplyVisibility`); the session keeps running. General visibility is asked first. A panel the player closed stays closed. |
| `settings.farm.sessionsGroup` | General (Farm panel) | none (`skipRender`) | `"none"` | **Sessions list groups** (#53): `none`, `zone` (subzones nested), `day` or `week`. Its control is the sessions list's Group dropdown (`FP:SetSessionsGroup`), which writes it through `Schema:Set`; a row because a control chooses it (`architecture-§5`). Which groups are folded is the window's own state, not saved. |
| `settings.farm.killsGroup` | General (Farm panel) | none (`skipRender`) | `"mob"` | **Kills tab groups** (LH-FK): `none`, `mob`, `subzone`, `zone` or `block` (10 minutes). Its control is the session Details window's Kills tab **Group by** dropdown (`View:SetMode`, `modules/FarmKillsView.lua`), which writes it through `Schema:Set`; a row because a control chooses it (`architecture-§5`). Which groups are unfolded is the tab's own state, not saved. Per profile; a new key with a default, so no migration. |
| `settings.farm.panel.minimized` | General (Farm panel) | none (`skipRender`) | `false` | **Farm panel minimized**: the companion panel's minimized view. Its control is the panel's own minimize mark and a title-bar double-click (`FP:ToggleMinimized`, `modules/FarmPanel.lua`), which write it through `Schema:Set`; the row's `onChange` repaints the mark and the view (`FP:OnMinimizedChanged`), so `/lh set` reaches the same repaint. A row because a control chooses it (`architecture-§5`); the panel's point beside it is named non-setting state. |
| `settings.farm.detailsFolded` | General (Farm panel) | none (`skipRender`) | `false` | **Session details minimized** (MIN-LH): the session Details window folded to its title bar. Its control is the window's stock minimize mark (`FD:ToggleFold`, `modules/FarmDetails.lua`); the onChange lays the window (`FD:ApplyFold`) and sends the farm's `SETTINGS_CHANGED`. A fold never changes `settings.farm.details`. Not the farm panel's own small view (`settings.farm.panel.minimized`, ruling D5). |
| `settings.farm.auto.enabled` | Auto start (Out in the world) | CheckBox | `true` | **Start farm sessions automatically** (LH#61; a simulation reads none of the `auto` rows): the master switch, on as shipped. Every other `auto.` row grays out, and says *Needs Start farm sessions automatically.*, while it is off. |
| `settings.farm.auto.kills` | Auto start (Out in the world) | CheckBox | `true` | **Kills**: corpses and Mythic+ chests count toward a start. |
| `settings.farm.auto.loots` | Auto start (Out in the world) | Slider (1-20, step 1) | `3` | **Loots before starting**. Gains in the same second are one loot. |
| `settings.farm.auto.gathering` | Auto start (Out in the world) | CheckBox | `true` | **Gathering** counts toward a start. |
| `settings.farm.auto.within` | Auto start (Out in the world) | Slider (1-30, step 1) | `5` | **Within (minutes)**: how close together those loots must be. |
| `settings.farm.auto.fishing` | Auto start (Out in the world) | CheckBox | `true` | **Fishing** counts toward a start. |
| `settings.farm.auto.instances` | Auto start (Instances) | CheckBox | `true` | **Start in instances without asking**, in the kinds ticked below. |
| `settings.farm.offer.enabled` | Auto start (Instances) | CheckBox | `true` | **Offer a farm session in instances** (D37): asks on entering an instance. Off unregisters the offer's `PLAYER_ENTERING_WORLD` and `ZONE_CHANGED_NEW_AREA`. |
| `settings.farm.offer.party` | Auto start (Instances) | CheckBox | `true` | **Dungeons**: instance kind `party`, Mythic+ and Timewalking included. One of the four kinds the offer asks in and automatic sessions start in. The four gray out, and their tooltips end *Needs Offer a farm session in instances or Start in instances without asking.*, while neither is in force. |
| `settings.farm.offer.raid` | Auto start (Instances) | CheckBox | `true` | **Raids**: kind `raid`. Grayed as Dungeons is. |
| `settings.farm.offer.scenario` | Auto start (Instances) | CheckBox | `true` | **Delves and scenarios**: kind `scenario`. Grayed as Dungeons is. |
| `settings.farm.offer.pvp` | Auto start (Instances) | CheckBox | `true` | **Battlegrounds and arenas**: kinds `pvp` and `arena`. Grayed as Dungeons is. |
| `settings.farm.auto.endIdle` | Auto start (Ending) | Slider (0-60, step 1) | `15` | **End after idle (minutes, 0 = never)**; 0 never ends one. |
| `settings.farm.auto.shortest` | Auto start (Ending) | Slider (0-30, step 1) | `5` | **Minimum session kept (minutes, 0 = all)**, open-world sessions only; 0 keeps all. |
| `settings.farm.auto.split` | Auto start (Ending) | CheckBox | `true` | **New session in each zone**: three loots in a row in another zone start a new session. |
| `settings.farm.auto.notice` | Auto start (Notice) | CheckBox | `true` | **Show a notice** when a session starts by itself. |
| `settings.farm.auto.noticeSec` | Auto start (Notice) | Slider (3-30, step 1) | `8` | **Notice duration (seconds)**. Also grayed while Show a notice is off. |
| `settings.farm.auto.chat` | Auto start (Notice) | CheckBox | `true` | **Say it in chat**. |
| `settings.farm.auto.sound` | Auto start (Notice) | CheckBox | `false` | **Play a sound**. |
| `settings.farm.auto.soundChannel` | Auto start (Notice) | Dropdown (`Master`, `SFX`, `Dialog`) | `"Master"` | **Sound channel**: the volume slider the sound follows, on the notice's shell (`channel`) and in `Compat.PlayAlert` alike. Grayed while Play a sound is off. |
| `settings.farm.auto.panel` | Auto start (Notice) | CheckBox | `false` | **Open the farm panel too**. `showPanelOnStart` is for sessions the player starts. |
| `settings.farm.activity.<line>` | Activity | CheckBox | on, but `currency` and `deaths` off | One per activity line (`mobs`, `items`, `nodes`, `fish`, `quests`, `questRewards`, `containers`, `quality`, `rep`, `xp`, `skill`, `looks`, `currency`, `deaths`): which lines the panel and the summary draw. A switch only hides a line; the session counts every kind regardless. `looks` (**New appearances**) is Retail only (`clients = C.FEATURE_CLIENTS.appearances`), so WoW Forever has 13. |
| `settings.farm.hideZero` | Activity | CheckBox | `false` | **Hide lines that read 0** on the panel and the summary's Activity table. |

`tests/test_schema.lua`'s `PARTITION` pins the per-tab totals (Farm General 13, five of them `skipRender`; Auto start 21,
LH#61; Activity 15).

### State outside the rows

Several pieces of persisted state, in both scopes, are not schema rows, so nothing writes them through `Schema:Set`, and only one of them is a carve-out. `architecture-§5` sorts the rest into **named non-setting state**, which no control chooses and no row addresses, and a **structural registry**. Neither needs a register row once its owner and writers are named, and [*Named non-setting state*](#named-non-setting-state-owners-and-writers) and [*The id filter sets*](#the-id-filter-sets-a-structural-registry) below name them (for the window, so does the NOTE above `SaveWindow`, `modules/Browser.lua`):

- **`settings.window`** (profile) — named non-setting state: the browser window geometry `{ point, rel, x, y, w, h }` relative to UIParent, which only a drag or a resize determines (`rel`, MIN-LH: the UIParent point when it is not `point`, after a fold pinned the window by its top edge; a folded window saves the height it expands to, never its title bar's). Saved by `SaveWindow` on move/resize (`modules/Browser.lua`), restored by `RestoreWindow` on show (`modules/Browser.lua`). This is the standalone-windows window position/size persistence.
- **`savedViews`** (profile) — named non-setting state: one saved view per browser tab, `{ History = view, Insights = view, Timeline = view, Holdings = view, Farm = view, ["Farm Insights"] = view }` (keyed by the tab's stable name: Loot: Insights is still `Insights` and Farm: Insights `Farm Insights`, #60) (timeline-ledger P11, owner decision 2026-10-07; schema v14 split the old single `savedView` into it). A view is captured whole from the **active** tab when the player clicks the filter bar's **Save** there: group-by, sort keys, the multi-select column filters (bound / quality / type / subtype / source / zone / direction) plus the date range and search text, and the tab's own fields (Holdings: its `groupBy` / `sortKey` / `sortAsc`; Farm, #39: its `sortKey` / `sortAsc` and `farmMeasure`, nil for the headline value; Farm Insights, #54: its own `farmMeasure` (the retired Sessions / Insights switch's `farmView`, #48, was dropped by the v25 step); Timeline: the two fields below). Captured by `B:CaptureView`, written by `B:SaveView` into `savedViews[<active tab>]`; **Clear** applies it (the tab's stock view when its slot is absent) and keeps the slot; **Reset** deletes the slot (dropping `savedViews` when it was the last) and applies the stock view. Character scope is **not** part of a view — it is a session-only default: the current player, or every character on Holdings (its tab spec's `scope = "all"`, R9-LH1). When a tab's slot is absent, `savedViewOrStock(tab)` returns that tab's stock view (`STOCK_VIEW`, with the tab spec's `stock` fields over it: Holdings sorts by Name). **The Timeline's slot may be materialized without a Save:** picking a thing on the Timeline (or **Show in Timeline** from a row) calls `B:SetViewField("timelineThing", key, "Timeline")`, which, when the slot is absent, first writes a *copy of the Timeline's stock view* and then sets the field, so the remembered pick survives `/reload` and a later Clear or Save sees nothing but the same stock values. `savedViews.Timeline.timelineThing` is the thing key (`"g"`, `"c:<id>"`, `"i:<id>"`), default `"g"`; the Timeline's `captureView` carries it through a Save. `savedViews.Timeline.timelineTotalOnly` (boolean, default off) is the Timeline's **Total only** toggle, written the same way and carried through a Save the same way. Test mode never writes a slot (Save refuses).
- **`history`** (global) — named non-setting state, **recorded data**: the loot log, owned by `NS.Database` (`core/Database.lua`). The player deletes rows of it or clears it but never authors a row. Beside it sits the deferred warbound repair's bookkeeping, **`boundRepairPending`**, **`boundRepairAttempts`** and **`boundRepairRevision`**: recorded data with the same owner, which the load pass arms (see [schemaVersion & the migration seam](#schemaversion--the-migration-seam)). [*Recorded data*](#recorded-data-history-and-the-repair-bookkeeping) below lists every writer.
- **`blacklist` / `whitelist` / `currencyBlacklist`** (profile) — the id filter lists (issue #14; the currency list added with currency capture). They are a **structural registry** (`architecture-§5`): the player adds and removes members and no row names one, so they are written by their one registry writer, `NS.Filters` (`modules/Filters.lua`), rather than through `Schema:Set`. That is compliant and needs no register row; the storage keys, the writer and the load pass (the v8→v9 move, once) are named in [*The id filter sets*](#the-id-filter-sets-a-structural-registry) below. The writer's callers are the Filters tab (`settings/Panel.lua`, `filterWrite`), the History right-click menu (`modules/BrowserTable.lua`, `BrowserTable:RowMenuItems`), and the Clear-all confirms (`settings/Slash.lua`, the `KA0S_LOOTHISTORY_CLEAR_*` popups). The global reset (`Sl:CliResetAll`, `settings/Slash.lua`, reached by `/lh resetall`, the General page's **Defaults** button and **Reset all settings**) also empties the sets, because it resets the whole profile, and `architecture-§5` does not count wholesale replacement as a registry write. Copy-on-write mutation, then a direct `Collector:RefreshUpvalues()` re-cache + `Database:FireHistoryChanged()` (the browser re-queries). All are strictly **point-in-time**: they decide what happens at capture, not what happens to rows already stored. Blacklisted item ids are dropped at capture (`CHAT_MSG_LOOT`) and never written to `history`; existing rows are never hidden or removed. Whitelisted ids are always recorded, bypassing the quality/source/quest gates, as plain rows with no special flag. `currencyBlacklist` is keyed by **currencyID** (a separate namespace, since item and currency ids can collide) and is **blacklist-only** (no currency whitelist): a blacklisted currency is dropped at capture (`CHAT_MSG_CURRENCY`). Changing any list fires `Database:FireHistoryChanged()` and calls `Collector:RefreshUpvalues()` so the browser/Insights re-query and future captures see the new lists — it never hides or reveals existing rows. An item id lives on at most one of the item lists. See [settings-panel.md](settings-panel.md).
- **`settings.auction.priority`** (profile) — **the one carve-out**, with a register row under [ARCHITECTURE.md → *Documented deviations*](ARCHITECTURE.md#documented-deviations): the ordered `"provider:key"` AH-price cascade selection list (`AuctionPrice:Pick` walks it front-to-back; first present key wins). An ordered list has no fixed Schema widget (CheckBox/Dropdown/Slider/MultiCheck) to express reordering, so it is read/written directly via `AuctionPrice:GetPriority` / `ReconcilePriority` / `MovePriorityWithin` (`modules/AuctionPrice.lua`) and **dragged** on the AH price tab through the library's pooled reorder list (`ReorderPool`, LibKa0s#161, through `NS.MakeReorderPool`; options-ui-§18). `MovePriorityWithin(subset, from, to)` is a **splice to index** — one write, however far the row traveled — and re-lays the dragged subset into its own slots in the stored array, so reordering the sources you collect never moves the ones you do not. It replaced the pairwise `SwapPriorityTags` the old ▲▼ arrows drove, which is gone. Its sibling `settings.auction.capture` (now the single collect-**and**-rank flag per source) **is** a normal Schema row (`MultiCheck`, `settings/Schema.lua`) — only the ordering half is a carve-out. (There is no longer a separate `priorityDisabled` set: collection and priority-participation are one flag — an unticked source is neither collected nor ranked.)

`minimap` (global) is not on that list because LibDBIcon owns it: `NS.Launcher:Register()` (`core/LauncherSetup.lua`) hands the table to LibDBIcon and the library keeps the button's state in it, storing `minimapPos` when the button is dragged. Only its `hide` leaf is a schema row. Setup does not seed the table when it is missing (#30): replacing the whole table would be a write over the `minimap.shown` row's stored `hide` key, and the AceDB default (`defaults/Global.lua`) already supplies it. The table is **global** (launcher-§3), so no profile event and no reset replaces it: the button keeps the table it was handed at `Register`, its visibility and its dragged position survive *Reset all settings* and the page's **Defaults** button, and a profile switch neither moves nor hides it.

> **Standards note (accepted carve-out).** `settings.auction.priority` bypasses the schema-as-single-source rule (`architecture-§5`: every write to a schema-row path goes through `Schema:Set`, and any other persistent state written outside it needs a register row). It carries one, in [ARCHITECTURE.md → *Documented deviations*](ARCHITECTURE.md#documented-deviations). **`window` and `savedView` are no longer in this class.** Standard v2.44.0 calls geometry only a drag determines, and a view captured whole by a *Save* act, **named non-setting state**. Neither needs a row once its owner and writers are named, and LibDBIcon's `minimapPos` falls under the same rule's library clause. [*Named non-setting state*](#named-non-setting-state-owners-and-writers) names all three, so `window` and `savedView` left the register on 2026-09-12 (#30); `minimapPos` was never in it. **The id sets are no longer in this class either.** They were ratified as a carve-out on 2026-07-17. Standard v2.43.0 then called a player-built id set a **structural registry**, compliant when it has one named writer. `NS.Filters` is that writer and the load pass is none (AceDB defaults only), so the sets left the register on 2026-09-12. `settings.auction.priority` follows the older precedent (Rev-2 R5, 2026-07-19): an ordered list is not one of the four schema widget types, so it is managed directly by `modules/AuctionPrice.lua` + the AH price panel. (The former `settings.auction.priorityDisabled` per-tag carve-out was removed when collection and priority-participation were unified into the single `settings.auction.capture` flag — see the AH price table in [settings-panel.md](settings-panel.md).) Standard v2.43.0 made the id-set pattern first-class, as a registry with one named writer. The ordered-list pattern still has no schema row type, and that is the register row's re-check trigger.

Note `settings.windowScale` **is** a Schema row (a General > Interface > *History window* slider, beside `settings.rowHeight`) even though `settings.window` is not — the scale is a user-facing setting, the geometry is runtime state. The geometry is still reachable from the panel, through the Master controls tab's **Reset position** button (`Browser:ResetWindow`), which is an act rather than a setting.

### Named non-setting state: owners and writers

Five more pieces are **named non-setting state** (`architecture-§5`): no control chooses their
values and no row addresses them, so they are written outside the helper with no register row. The
first three have one owner, `NS.Browser` (`modules/Browser.lua`, whose per-tab view layer, with the saved views'
writers, is `modules/BrowserViews.lua`), the fourth `NS.FarmPanel` and the fifth `NS.FarmDetails`, and every writer is listed with the act that reaches it.

- **`NS.db.profile.settings.window`**, the window geometry `{ point, rel, x, y, w, h }`. The local
  `SaveWindow` writes it when a title-bar drag stops (the title bar's `OnDragStop` in `EnsureFrame`) and when a resize ends
  (the `onResizeStop` the browser hands `Core.MakeResizable`, which runs once per release
  of a sizing the grip started and never after a press Lock frame refused). `B:ResetWindow` writes `{}`, reached from the Master controls
  **Reset position** button (`onResetPosition`, `settings/Schema.lua`). A profile reset brings
  it back with the rest of the profile, and every profile event re-reads it (`B:AdoptProfile`,
  `modules/Browser.lua`).
- **`NS.db.profile.savedViews`**, the remembered views, one per tab. `B:SaveView` stores the
  active tab's whole `B:CaptureView()` in its slot when the player clicks the filter bar's **Save**;
  `B:SetViewField` writes one field of a tab's slot (the Timeline's remembered thing and Total only).
  Nothing else writes it: **Reset** and **Clear** only apply a view. A profile reset clears it with the
  rest of the profile. The load pass reshaped the old single `savedView` while it still lived in
  global (migrations `to = 6` and `to = 8` in `core/DatabaseMigrations.lua`), moved it into the profile
  (`to = 9`) and split it into one copy per tab (`to = 14`).
- **`NS.db.global.minimap`**, apart from its `hide` row. `NS.Launcher:Register()`
  (`core/LauncherSetup.lua`) hands the table to LibDBIcon and writes nothing to it, since the AceDB
  default (`defaults/Global.lua`, `minimap`) supplies it. The one writer is the library: dragging the minimap
  button stores `minimapPos` (`libs/LibDBIcon-1.0/LibDBIcon-1.0.lua`, the drag `onUpdate`). The addon never calls the
  library's `Lock`, `Unlock` or compartment functions, its only other writes into the table. The
  scope is **global** and launcher-§3 fixes it there: a profile switch must not move a player's
  buttons, and no reset reaches it either.
- **`NS.db.profile.settings.farm.panel`**, the farm panel's `{ point, x, y }` (#39, farm
  spec §4.5); unset, the panel opens at `DEFAULT_POINT`, `LEFT` 40, 60 (#45 F58; it was `RIGHT` -40, 80), read live, so a never-moved panel takes it. `modules/FarmPanel.lua` is its only writer: the title bar's `OnDragStop` stores the
  point. The table's other two keys are not named state: a control chooses each, so `minimized` (the
  header's minimize mark and a title-bar double-click) is the `settings.farm.panel.minimized` row and
  `locked` the `settings.farm.panel.locked` row, both written only through `Schema:Set`. A profile reset brings it back with the rest of the profile, and every profile event
  re-reads it (`FP:AdoptProfile`, fanned out from `B:AdoptProfile`).
- **`NS.db.profile.settings.farm.details`**, the farm Details window's `{ point, rel, x, y, w, h }` (#39,
  farm spec §4.5; `rel`, MIN-LH, the UIParent point when it is not `point`, after a fold pinned the window by its top). Its Kills tab's **Group by** pick is not here: a control chooses it, so it is the
  `settings.farm.killsGroup` row (LH-FK), and its folded state is the `settings.farm.detailsFolded` row (MIN-LH); a fold never writes this table's height. `modules/FarmDetails.lua` is its only writer: the title bar's `OnDragStop` and
  the resize grip's release (`onResizeStop`) store it, never a size tick. A profile reset brings it
  back with the rest of the profile, and `FD:AdoptProfile` (fanned out from `B:AdoptProfile`)
  re-reads it.
- **`NS.db.profile.settings.farm.auto.point`**, the automatic farm session's notice's
  `{ point, relPoint, x, y }` (LH#61); unset, it opens where the instance offer does, its center 75 % of the way up
  the screen. The table's other keys are the Auto start tab's rows. `modules/FarmAutoNotice.lua` is its only writer: the end
  of a drag, which works only on the sample test mode's farm part shows. A profile reset clears it with the rest
  of the profile, and `FN:AdoptProfile` (fanned out from `B:AdoptProfile`) re-reads it.

### The id filter sets: a structural registry

The id filter sets are a structural registry (`architecture-§5`): the player adds and removes ids,
the defaults ship the sets empty, and no schema row or whole-value path names them, so they need no
register row while only the writer and load pass named here touch them. Their storage keys are
`NS.db.profile.blacklist` and `.whitelist` (`{ [itemID] = true }`) and `.currencyBlacklist`
(`{ [currencyID] = true }`), declared empty in `defaults/Profile.lua`, so every profile has its
own three. Their one writer is `NS.Filters` (`modules/Filters.lua`), whose per-id and clear verbs
are called by the Filters tab, the History right-click menu and the Clear-all confirms, none of
which writes the sets itself. Their load pass is the v8→v9 step (`moveSettingsToProfile`,
`core/DatabaseMigrations.lua`), which moved each stored set out of `db.global` into the `Default` profile
once; nothing else in `MIGRATIONS` touches them, and a profile created later is seeded by the AceDB
defaults.

### Recorded data: `history` and the repair bookkeeping

[*State outside the rows*](#state-outside-the-rows) names both as recorded data;
this is the writer list. The player deletes rows of the log or clears it, but never authors a row.
Its one owner, `NS.Database` (`core/Database.lua`), holds every writer. `Add` (`core/Database.lua`)
appends each kept loot, currency or gold line (`modules/Collector.lua`, `lootLine`, `currencyLine` and `moneyLine`). `PruneOld`
(`core/Database.lua`, `Database:PruneOld`) drops rows past the account-wide `retentionDays` once per session after
`PLAYER_ENTERING_WORLD` (`core/LootHistory.lua`, `addon:OnEnterWorld`) and when the player accepts the prune confirm
that row's `onChange` raises (`S:OnRetentionChanged`, `settings/Schema.lua`). `Purge` (`core/Database.lua`) empties it from the purge confirm
(`settings/Slash.lua`, the `KA0S_LOOTHISTORY_PURGE` popup's `OnAccept`) that `/lh purge` and **Purge history…** open, or directly with no
`StaticPopup_Show` (the `purge` command in `settings/Schema.lua`'s `NS.COMMANDS`, and `settings/Panel.lua`'s **Purge history…** button). `Delete`
(`core/Database.lua`) drops the row the History right-click **Delete** names
(`modules/BrowserTable.lua`, `BrowserTable:RowMenuItems`). `RepairBoundStates` (`core/Database.lua`) rewrites a row's
`bound` (`core/Database.lua`, `examineRow`) from two deferrals after login (both in `core/LootHistory.lua`'s `addon:OnEnterWorld`)
and each window open (`modules/Browser.lua`, `EnsureFrame`). No settings reset and no profile event reaches
it: the history is account-wide and outside every profile. Purge and delete each log one `[Data]`
line, the prune one `[Prune]` (`debug-logging-§8`).

The repair bookkeeping is the deferred warbound repair's job state (see
[schemaVersion & the migration seam](#schemaversion--the-migration-seam)). **`boundRepairRevision`** is
written only by the load pass: `NS:ArmBoundRepair` (`core/DatabaseMigrations.lua`), which only
`NS:RunMigrations` calls, stamps it when it arms the job, setting **`boundRepairPending`** and clearing
**`boundRepairAttempts`**. After that the repair's `finishPass`
(`core/Database.lua`, `finishPass`) advances `boundRepairAttempts` and clears both once nothing is pending or
the fruitless-pass cap is reached. The defaults declare none of the three.

### The ledger stores

The timeline ledger (spec `docs/superpowers/specs/2026-10-06-timeline-ledger-design.md` §4) adds four pieces of account-wide state beside `history`. All four are `db.global`, outside every profile, and no settings reset reaches them. `core/Ledger.lua` holds the pure primitives (thing keys, `Diff`); `NS.Holdings` (`modules/Holdings.lua`) owns `holdings`.

```lua
db.global.holdings = {            -- one writer: NS.Reconciler, through the NS.Holdings Apply* calls
  ["Samplehunter-Samplerealm"] = {         -- NS.Util.PlayerKey(); the Warband is the literal key "§warband"
    meta    = { genesis = <ts>, lastSeen = <ts>, partial = <bool>, completeAt = <ts|nil>, classFile = "MAGE",
                faction = "Alliance",                  -- or "Horde" / "Neutral"; a character's, refreshed at each login
                bankSlots = { [bagID] = <slots> } },   -- a character's, from its last ready bank read
    scanned = { bags = <ts>, equipped = <ts>, bank = <ts>, money = <ts>, currency = <ts> },
    items   = { [itemID] = { bags = 12, bank = 40 } },   -- count per container (bags / equipped / bank / mail / auctions / tabs)
    currency = { [currencyID] = quantity },
    links   = { [itemID] = "|cff...|Hitem:...|h[Name]|h|r" },  -- the last link seen, for display
    money   = <copper>,           -- gold
    escrow  = { mailOwn = {}, mailAlt = {}, mailMoney = 0, mailMoneyAlt = 0, exits = {} },  -- created on first use (see below)
  },
  ["§warband"] = { ... },         -- tabs (warband bank), warband gold, account-wide currency; on WoW Forever, which has no warband bank, account-wide currency alone
}
db.global.daily      = {}         -- ["YYYY-MM-DD"][holder][thingKey] = { c, i, o } (close, gained, lost): created empty at v11, written since Phase 3
db.global.rollupRetentionDays = 0  -- 0 = keep every day; declared in defaults/Global.lua (reset-exempt, account-wide)
db.global.rollupSeeded = <ts|nil>  -- stamped once when the first seed ran; deliberately undeclared
db.global.ledgerSince = <ts>      -- when capture began; a Reset from the popup restamps it
db.global.resetPrompt = nil | "reset" | "kept"   -- the answer to the one-time popup
db.global.resetPromptPending = nil | true      -- armed by the v11 step when history existed; the popup's Keep/Reset and a purge clear it
```

- **Keys.** Container ids are derived from `Enum.BagIndex` member names, never hardcoded numbers. A thing key is `"i:<itemID>"`, `"c:<currencyID>"` or `"g"` (gold) (`Ledger.ThingKey` / `ParseThingKey`). `§` marks a system holder: code that means "characters" skips keys that start with it.
- **`scanned` is the staleness clock.** A container never read has no timestamp, and the Holdings tab shows it as "never". `meta.partial` is true until the holder's bank (or, for the Warband, its tabs) has been read once, so a first-login character is not presented as owning an empty bank.
- **Row fields written since Phase 2.** A ledger row carries `dir` (`IN` / `OUT` / `MOVE`), `kind` (`ITEM` / `CURRENCY` / `GOLD`, and since the reputation and appearance capture `REPUTATION` / `APPEARANCE`, which are not ledger things: see [Reputation records](#reputation-records)), `holder` (whose holdings it belongs to: a `PlayerKey` or `"§warband"`), `from` / `to` (the two ends of a `MOVE`, each `holder/container`, for example `Samplehunter-Samplerealm/bags` to `Samplehunter-Samplerealm/bank`, or `Alt-Realm/mail`, `Alt-Realm/currency`, `Samplehunter-Samplerealm/auctions`), `claimed` (true when a chat line wrote the row and the diff then confirmed it) and `pairId` (since Phase 7: the `OUT` and `IN` of one move between two holders written in one pass share it, `"<ts>:<n>"`, or `"<ts>:m<n>"` on a pair the v13 step converted; an own-alt mail's halves are written in different passes, often different sessions, and carry none). `quantity` stays **unsigned**; the sign is `Ledger.DirSign[dir]` (`Ledger.Signed`), and a `MOVE` signs as zero. Every reader goes through `Util.RowDir` / `RowKind` / `RowHolder`, which default an unmarked row to a gain by `char`, so no pre-ledger row was rewritten.
- **The GOLD row shape.** `kind = "GOLD"`, `itemName = "Gold"`, `itemType = Constants.GOLD_TYPE` (`"Gold"`), `quantity` in **copper**, no `itemID`, `itemLink`, `quality` or price fields. A looted-gold row also carries `source` / `sourceDetail` / `zone` from the loot context (and `claimed = true` once the diff confirms it); a diff-written one has `source` = the reason (`SELL`, `REPAIR`, `MAIL_SEND`, ...).
- **A ledger row's `source` is its reason.** Item and currency diff rows reuse the `source` column for the reason (`SourceType`, appended 2026-10-06 with the 18 ledger members in `C.LEDGER_REASON`, and the 5 holder-move members `WARBAND_DEPOSIT`, `WARBAND_WITHDRAW`, `ALT_MAIL`, `ALT_TRADE` and `CURRENCY_TRANSFER` in Phase 7, 23 in all), with `confidence` `INFERRED` for `OTHER` / `UNTRACKED` and `CERTAIN` otherwise. A `MOVE` row stays inside one holder and its reason is `TRANSFER`. A move between two holders is an `OUT` on the sender and an `IN` on the receiver, both under the holder-move reason and, except for an own-alt mail, one `pairId`; `TRANSFER` also names the `OUT` for currency a transfer consumed beyond what arrived.
- **Escrow.** `holdings[h].escrow` is created on first use by `Holdings:Escrow(h)`. `mailOwn[itemID]` counts how much of that holder's inbox it (or another own character) sent, so taking it is not an outside gain; `mailAlt[itemID]` (Phase 7, created on first use by `Holdings:MailAlt`) is the part of `mailOwn` an own alt sent, so taking it is an `IN ALT_MAIL` while the rest of `mailOwn` (an auction's return) is a `MOVE`; `mailMoney` is own-origin copper waiting in the inbox; `mailMoneyAlt` (Phase 7, absent until the first alt send credits it) is the part of `mailMoney` an own alt sent since Phase 7, so taking it is an `IN ALT_MAIL` while the rest (sent before, its pair converted by v13) is a `MOVE`; `exits[itemID] = { n, ts }` is what left the owned-auction list and has not yet resolved (returned by mail, sold, or aged out after 30 days). Written only by `modules/Escrow.lua`'s commit step; see [data-flow.md](data-flow.md#the-ledger-holdings-diff--claims).
- **Settings the ledger reads.** `settings.trackLedger` (the capture switch), `settings.recordGold` (default on: gold gains and losses become rows; holdings count gold either way) and `settings.showTransfers` (default on since v12; on adds `MOVE` to History's default Direction filter). `settings.qualityThreshold` was relabeled **Minimum quality (detailed records)** (F5, 2026-10-06) and reads **Minimum quality** again since item 020 (2026-10-24), under the Capture tab's *Loot* heading, its tooltip carrying the nuance: it gates the detailed chat-written rows and History's default view floor, not what the ledger counts; see [scope.md](scope.md). All three new rows ship in `defaults/Profile.lua` and `settings/Schema.lua`.
- **`probe`** is the WoW Forever port's probe record (ruling R4): `{ client, version, build, addonVersion, started, stopped, rejected, dropped, entries }`, at most 500 entries of `{ kind, t, ... }`, the oldest dropped first. Written only by `modules/Probe.lua` while `/lh probe start` has it running, removed by `/lh probe clear`, read by nothing in the addon. Undeclared, so an account that never ran it carries no key. [forever-probes.md](forever-probes.md) lists each entry kind.
- **`ledgerSince`, `resetPrompt` and `resetPromptPending` are deliberately not declared in `defaults/Global.lua`.** AceDB strips a stored value equal to its default and backfills a declared default onto old accounts; an undeclared `nil` means "never decided" on an account that was upgraded and "not applicable" on a new one.
- **The reset popup** (`KA0S_LOOTHISTORY_LEDGER_RESET`, `settings/Slash.lua`) is offered once, about five seconds after login, when `resetPromptPending` is set (the v11 step arms it on an upgrade that carried history, and it is persisted so it outlives the load that migrated), the history is non-empty and `resetPrompt` is `nil`. **Keep** stores `"kept"`. Esc stores nothing, so the next login asks again. **Export first** opens the export window and re-asks when it closes (a stand-down drops that re-ask). **Reset** confirms, calls `Database:Purge`, stores `"reset"` and restamps `ledgerSince`; holdings are untouched. A combat login holds the offer for `PLAYER_REGEN_ENABLED`, and `NS.StandDown` drops a held offer (`NS.DropLedgerResetOffer`).
- **Writers.** `holdings`: `Reconciler:Flush` (the diff pass); `Reconciler:ForgetHolder` → `Holdings:ForgetHolder` (the Forget popup, `KA0S_LOOTHISTORY_FORGET_HOLDER`, `settings/Slash.lua`); `R.MarkLoginGenesis` → `Holdings:MarkGenesis` (the login scan, after its `Flush`). `ledgerSince`: the v11 step and the popup's Reset. `resetPrompt`: the popup only. `resetPromptPending`: the v11 step sets it; the popup's Keep / Reset and `Database:Purge` clear it. `daily`: the v11 step creates it; `modules/Rollup.lua` writes it (closes from `NS.Holdings`' write methods, gained/lost tallies from the `Database:OnWrite` hook) and prunes it, and `Rollup:ForgetHolder` (through `Reconciler:ForgetHolder`) drops one holder's cells. `rollupSeeded`: `Rollup:SeedOnce` only.
- **The daily rollup is sparse twice over.** `daily["YYYY-MM-DD"][holder][thingKey]` exists only for a day, holder and thing that *changed*, and inside a cell a field exists only when it is known or non-zero: `c` is the holder's total of the thing at the end of that day (as far as the addon has seen), `i` the quantity gained that day, `o` the quantity lost. A day with no cell carries the last `c` forward (the Timeline does that at read time, `TimelineModel`), so a balance that never moves costs one cell, not one per day. `MOVE` rows tally nothing: a transfer changes two holders' closes and no one's gained or lost. The day key is the local calendar day (`Ledger.DayKey`, `date("%Y-%m-%d")`), zero-padded so string order is time order.
- **`meta.bankSlots`** is each character-bank container's slot count on the holder's last ready bank read, keyed by bag id (`Holdings:NoteBankSlots`, from every bank read). The Reconciler's readiness guard (ruling R8) reads it on the next visit: a container that had slots and now answers 0 is still loading, so the bank waits rather than writing its contents as an UNTRACKED loss. A holder whose bank was read before the field existed has none, and its next visit is not guarded.
- **`meta.completeAt`** is stamped once, by `Holdings`, the first time a holder's gate container is read (the bank for a character, the tabs for the Warband; on WoW Forever the account holder has no gate container and is never partial), at the moment `meta.partial` flips to false. The Timeline draws a holder's line dashed from its genesis to that moment and solid after; a holder that completed before the field existed has none and draws solid.
- **`rollupRetentionDays`** (global, `0` = Always) is read only by `Rollup:Prune`, from the login deferral. A shorter window drops every day before the cutoff and folds each thing's last close onto the cutoff day first, so a line still starts at its last known value. `settings.rollupRetentionDays` is reset-exempt for the reason `retentionDays` is, and sits in `S.RESET_EXEMPT` as the third entry.
- **`rollupSeeded` is deliberately not declared** in `defaults/Global.lua`, for the reason `ledgerSince` is not: AceDB strips a value equal to its default. It is the timestamp of `Rollup:SeedOnce`, which writes today's close for everything held, once per account, so a thing that never changes again still has a cell to draw from.
### The gold record

Schema v26 (LootHistory#60, `modules/GoldStore.lua`). The rollup's `g` cells hold how much gold a holder had; this record says where it came from.

```lua
db.global.goldDaily["YYYY-MM-DD"][holder] = {     -- sparse, the local calendar day (Ledger.DayKey)
  r = { [reason] = { i = copper, o = copper } },  -- reason = the row's source; i / o absent when 0
  h = { [hour] = copper },                        -- earned per local hour, 0-23 (v27); absent when nothing was
  m = copper,                                     -- gold in the mail to this holder from own characters at the end of the day
}
db.global.goldSince = "YYYY-MM-DD"                -- the first day covered whole; never declared in defaults/Global.lua
db.global.goldZero = { doubt = day, run = day, from = day }  -- the warband's zeros from before v26 (below); never declared
db.global.goldSession = {                         -- one record, the logged-in character's; never declared
  char = "Samplehunter-Samplerealm", at = <ts>,
  start = { [holder] = copper },                  -- every holder's held gold at login, mail left out
  r = { [holder] = { [reason] = { i, o } } },     -- what came in and went out since
}
```

- **One writer, `NS.GoldStore`.** Flows come from the `Database:OnWrite` hook: only `GOLD` rows with direction `IN` or `OUT`, a new row on its own day and an amended one on today, by the quantity that changed. The same write adds what was earned to its hour in `h`: an `IN` amount that is no move between own holders (`Ledger.GoldEarned`), at the time of the write, so an amended row's added part goes to the hour it came in. `m` comes from `modules/Escrow.lua`'s commit, whenever `escrow.mailMoneyAlt` changes. With `settings.trackLedger` off nothing is counted.
- **The session** begins at the end of the login scan, so gold that changed while the character was offline is no part of it. A `/reload` keeps it when it belongs to the same character; a login drops it at the world entry (`GoldStore:NoteEntry`), and so does a load with the addon switched off (`GoldStore:DropSession`); another character replaces it. It begins once per load, so switching the addon off and on again leaves it alone, and a ledger that was off at login begins it at the scan that turning it on arms.
- **Kept for good.** No retention reaches it, and `Rollup:Prune` leaves the rollup's `g` cells and the days that hold them, so a year is a few hundred small cells. `Reconciler:ForgetHolder` drops a holder from every day and from the session.
- **`goldZero`** tells the warband's old false zeros from real ones ([data-flow.md](data-flow.md#how-gold-figures-are-worked-out)): `doubt` is the day the v26 step ran, `run` the first of the zeros its closes ended on, gone once the bank is read again, and `from` the day from which every 0 counts. `GoldStore:NoteClose` settles `run` into `from`; the closes themselves are never changed, so the Timeline still draws them.
- **Deleting the history leaves it alone**, as it leaves the daily closes: `/lh purge` and **Purge history** empty `history` only.
- **The backfill** is the v26 step's, run once from the rows still stored, and the hours are the v27 step's; see [the migration ladder](#schemaversion--the-migration-seam).

### The farm store

Farm mode (#39, farm spec §4) keeps its sessions in `db.global.farm`, **recorded data** outside every
profile: no settings reset reaches it, and `/lh purge` does not either (it purges the history). The
runtime is [farm.md](farm.md).

```lua
db.global.farm[charKey] = {          -- NS.Util.PlayerKey()
  active   = <session>|nil,          -- at most one open session per character
  sessions = { <session>, ... },     -- finished, oldest first; none is ever deleted but by hand
  nextId   = 1,                      -- ids are unique within a character
  offerAnswered = <instanceID>|nil,  -- the instance offer's last answer (D37): quiet there until
                                     -- a different instance is entered
  autoQuiet = "z:<zone>"|"i:<instanceID>"|nil,  -- where automatic sessions stay quiet after a Stop or
                                     -- a finish by hand (LH#61), until the player is elsewhere
}
-- a session
{
  v = 1,                             -- the session's own shape stamp; a reshape migrates by `v`
  id, name, char, classFile,         -- name: the place at finish, "Zone - Subzone" or the zone ("" while open), renamable (48 bytes)
  startedAt, endedAt, endReason,     -- endReason "manual" | "logout" | "stale"
  activeSec, runningSince, pauseReason,   -- the clock: banked seconds, epoch while running, the pause's reason
  lastGainAt, lastSeen, resumeOnLoad, wasRunning,
  zone, zoneSince, zoneSec = { [zone] = sec }, zoneOrder = { zone, ... }, primaryZone,
  subzone, subSec = { [zone] = { [subzone] = sec } }, primarySubzone,   -- #51 F80; "" = no subzone text;
                                     -- primarySubzone nil when none won (and on a session saved before #51)
  subTrail = { { t, z, sb }, ... },  -- the open session only: its place stretches since the clock started
  items = { [itemID] = { link, q, qty, vu, au, src = { [SOURCE] = qty } } },   -- vu/au copper per unit or nil
  money = { [SOURCE] = copper }, currencies = { [currencyID] = { qty, src } },
  costs = { [REASON] = copper }, costCurrencies = { [currencyID] = qty },
  activity = { mobs, items, nodes, fish, quests, questRewards, containers, quality = { [q] = n },
               rep = { [factionID] = { name, delta } }, xp, skill = { [lineID] = { name, from, to } },
               looks, currency, deaths },
  log = { "<t>|<k>|<fields>", ... }, logDropped,   -- packed lines, oldest first, at most 2,000 once finished
  trimmed = true|nil,                -- the retention cleared this session's log and kills
  kills = { "<t>|<npc>|<name>|<place>|<copper>|<xp>|<looted>|<id:qty;...>", ... }, killsDropped,  -- LH-FK, the
                                     -- Kills tab: one per kill, oldest first, at most 2,000 once finished
  killPlaces = { "zone\tsubzone", ... },       -- LH-FK: the places a kill's <place> indexes
  totals = { money, vendor, ah, costs },           -- written once at finish
  mobRing = { guid, ... }, mobPos,                 -- the open session only
  auto, autoN, autoSec, autoFrom, owned, endMin,   -- LH#61, below
  pausedAt, lootZone, instanceID, leftAt,          -- LH#61, below; the open session only
  awayZone, awayN, awayAt, awayWindow,             -- LH#61, below; the open session only
}
```

A session that starts by itself (LH#61, `modules/FarmAutoRules.lua`) carries these too. All are additive:
`v` stays 1, there is no migration, and a session without `auto` is one the player started.

| Field | Values | Kept after finish |
|---|---|---|
| `auto` | `"loot"`, `"instance"`: what started it | yes |
| `autoN`, `autoSec` | the loots that started it, and the seconds from the first to the last | yes |
| `autoFrom` | `"zone"` when a zone split started it | yes |
| `owned` | `true` once the player paused, resumed or finished it by hand: no automatic rule touches it again | yes |
| `endMin` | the idle setting, in minutes, that ended it | yes |
| `endReason` | also `"idle"`, `"left"`, `"zone"`, `"instance"` | yes |
| `pausedAt` | when the running clock stopped, epoch, on any session; cleared by a resume | no |
| `lootZone` | the zone the session belongs to: its last loot's, but for loots counted as away | no |
| `awayZone`, `awayN`, `awayAt`, `awayWindow` | the other zone being looted in, the loots in a row there, when the last of them was, and when its last window opened | no |
| `instanceID`, `leftAt` | the instance it belongs to; when the player left it | no |

- **No migration.** `farm = {}` is declared in `defaults/Global.lua`, additive and
  backfilled by AceDB, so `schemaVersion` did not move for it (the v11 precedent). The subzone
  fields (#51 F80) are additive too, and the session's `v` stays 1: a session saved before them has no
  `subSec` or `primarySubzone` and reads as its zone alone, and an open one starts banking subzones
  at its first read. The kill fields (LH-FK) are additive the same way: a session saved before them has
  no `kills`, its Kills tab is empty with a note, and nothing is backfilled.
- **Writers.** `NS.Farm` (`modules/Farm.lua`) alone: start, the tallies, the edges, finish, the
  retention's trim, and `Farm:Rename` / `Farm:Delete` (the Farm tab's and the sessions list's row menu, through
  their popups, and the Session summary's **Discard…** button, `FD:SummaryDiscard`, through
  `KA0S_LOOTHISTORY_FARM_DISCARD`). A simulation writes `NS.SimStores.farm` instead and never the saved store; test
  mode's sample (`NS.State.testFarm`) is never written. `offerAnswered` alone is
  `NS.FarmOffer`'s (`modules/FarmOffer.lua`), always in the live store: an answer to the instance
  offer, or a session started inside an instance.
- **`trimmed`** is set by `FarmModel.TrimDetail`, from `Database:PruneOld` alone, on a finished session that
  ended before the retention's cutoff: `log` becomes `{}` and `kills` goes. Everything else stays, and
  nothing but the Log and Kills tabs reads the two. The number of sessions is not limited (the cap
  `farmKeep` was dropped by the v27 step).

### Reset semantics

The reset surfaces write these tables. Since profiles arrived, the global reset is ONE act behind three controls, and its blast radius is the active profile (`options-ui-§12`):

| Reset | Trigger | Schema settings | id lists | `savedViews` | `settings.window` | `history` | `retentionDays` | `minimap` |
|-------|---------|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| **Global (profile) reset** | `/lh resetall` · the General page's **Defaults** · **Reset all settings** → confirm (all `Sl:CliResetAll`) | ✓ | ✓ | ✓ | ✓ | — | — | — |
| **Profiles → Reset Profile** | AceDBOptions' own button on the Profiles page | ✓ | ✓ | ✓ | ✓ | — | — | — |
| **Position only** | **Reset position** (Master controls) | — | — | — | ✓ (`Browser:ResetWindow`) | — | — | — |
| **Single** | `/lh reset <path>` (`Sl:CliReset`) | one row | — | — | — | — | if named | if named |
| **Tooltip page** | the Tooltip page's **Defaults** (`O.RestoreDefaults("Tooltip")`) | the 17 Tooltip rows | — | — | — | — | — | — |
| **Tooltip layout** | **Reset tooltip layout…** on the Tooltip page's Containers tab → confirm (`KA0S_LOOTHISTORY_RESET_TIP_LAYOUT`) | `segments`, `hidden`, `icons`, `iconColors`, `iconSize`, `layout`, one bulk bracket | — | — | — | — | — | — |
| **Toasts page** | the Toasts page's **Defaults** (`O.RestoreDefaults("Toasts")`) | the Toasts rows of all three feeds and `settings.toasts.hideAlerts` | — | — | — | — | — | — |
| **Farm page** | the Farm page's **Defaults** (`O.RestoreDefaults("Farm")`) | the Farm rows | — | — | — | — | — | — |
| **One feed** | **Reset feed…** in the band beside the feed picker (F32) → confirm (`KA0S_LOOTHISTORY_RESET_FEED`) | that feed's rows (104 on 2026-12-31), one bulk bracket | — | — | — | — | — | — |
| **Purge** | `/lh purge` · **Purge history…** → confirm | — | — | — | — | ✓ | — | — |

**The global reset is `db:ResetProfile()`, never a walk of the schema** (`options-ui-§12`). `Sl:CliResetAll` (`settings/Slash.lua`) calls the library's `O.RestoreAllDefaults`, over an Options descriptor that supplies `resetProfile` (`settings/OptionsSetup.lua`): the session-only rows (the debug console and test mode, whose storage is their own `set()`) are restored row by row, then `S.ResetProfile` (`settings/Schema.lua`) runs `db:ResetProfile()` inside the Schema runtime's `ResetCounted`, and every panel re-renders. AceDB empties the active profile in place and merges `defaults/Profile.lua` back, so every setting, the three id lists, the AH cascade, the saved views and the window geometry come back as a fresh profile has them, and `OnProfileReset` reaches the adopt path (`NS.OnProfileEvent`, `core/LootHistory.lua`), which re-applies them all. No other profile and not the profile list is touched. The veto the row walk honors is named once, `S.VetoedFromResetAll` (`settings/Schema.lua`): every stored row (the profile reset takes it) and anything on the Profiles page.

**The history is not settings.** `db.global` holds the recorded loot and is outside every profile, so no reset reaches it, and neither does the retention that prunes it (`global.retentionDays`, owner decision D6), so a reset can never change what the next prune deletes: clearing it is `/lh purge`, a separate act with its own confirm (`KA0S_LOOTHISTORY_PURGE`). That is `options-ui-§12`'s rule for an addon with **both** scopes, and it is why the Reset all settings confirm uses the first canonical wording (*"Reset this profile to the addon's defaults? … your other profiles are not affected."*). Before profiles, the same button emptied `db.global` wholesale, history and all, and `/lh resetall` walked the schema rows and the id lists instead; the two acts differed, and that difference was a ratified deviation. It is gone.

**One line** (`debug-logging-§10`). The profile event logs `[Set] reset profile '<name>' to defaults (N rows)`, N the stored rows that were off their default just before the reset (the Minimap button and the two retention rows are not counted: all three are stored in `db.global`, and `S.RESET_EXEMPT` names them). A reset driven straight at the db (AceDBOptions' Reset Profile) was counted by nothing, so its line carries no count. The reset's own bulk bracket adds no second line: the adopt path's `ConsumeResetCount` marks it as a profile reset. A reset that raised before it reached the handler is logged by the bracket instead, as `[Set] reset all: N rows (stopped by an error)`. The single reset logs `[Set] <path> = <value>`.

- The Filters **tab** carries per-list **Clear all…** buttons (drawn after each list) (confirm-gated, `KA0S_LOOTHISTORY_CLEAR_BLACKLIST`/`_WHITELIST`/`_CURRENCY`) so a list can be emptied without a full reset. `Filters:ClearList` / `Filters:ClearAll` do a single copy-on-write replace + one `_notify` (`ClearAll` empties all three lists).
- **One "Defaults" button, and it is page-wide.** Filters and AH price stopped being sub-pages in R6, so their two header buttons are gone; the General page's is the only one left and options-ui-§13 forbids narrowing its blast radius to the visible tab. It is the global reset above, so it covers the schema rows, the three id-lists **and** the auction cascade. It no longer recenters the window on its own: **Reset position** is its own button on the Master controls tab, and the geometry comes back with the profile.
- **Test mode ends** on the global reset: it is a session-only row, and the row walk restores it to `false` (`options-ui-§15`).

## schemaVersion & the migration seam

`schemaVersion` is a version stamp on the persisted DB, declared `0` in `defaults/Global.lua` and carried to the current shape **27** (`NS.SCHEMA_VERSION`, the ladder's highest `to`) by the migrations below. It lives alongside `history` and `minimap` under `global`: one stamp for the account, because every step is account-wide.

**The `0` floor** (savedvariables-§1, standard v2.65.0). The declared default is the pre-migration floor, never the current version, and it never moves. AceDB's `removeDefaults` strips a stored value equal to its default at logout, and its defaults merge backfills a declared default onto an account that stored no stamp; `0` has neither problem, since any stamp the runner advanced differs from it and persists, and an unstamped account reads `0` and walks every step. The runner, not the defaults, owns the stamp. Every step is idempotent against an empty history, so a brand-new install walking the whole ladder changes nothing but the stamp.

**No step is profile-scoped** (savedvariables-§1). Every step runs once, against `db.global`, before anything has read a profile: v6 and v8 reshaped `savedView` while it still lived in global, v9 is the step that moved it and every setting into the profile, v10 lifted `retentionDays` back out of the raw profiles into global, and v14 split each raw profile's `savedView` into per-tab `savedViews`. A profile created, copied or switched to later is born in today's shape, so the profile events' adopt path (`NS.OnProfileEvent`, `core/LootHistory.lua`) has no step to run; it is where one would go if a future step ever needs a per-profile stamp.

`NS:InitDB` (`core/Database.lua`) creates the AceDB store, then immediately calls `NS:RunMigrations` to normalize the persisted schema **before any history read, and before anything reads `db.profile`** — the v9 step writes the raw `Default` profile, and AceDB merges the defaults into it on that first read.

`NS:RunMigrations` (`core/DatabaseMigrations.lua`) is the single, idempotent upgrade seam. `InitDB` (`core/Database.lua`) calls it immediately after `AceDB:New` and **before any history read**. The steps are **not** written into the runner's body: they live in the module-level `MIGRATIONS` array (`core/DatabaseMigrations.lua`), one entry per step, and the runner does nothing but walk it. **Adding a migration is one appended entry there** — the runner is never edited.

```lua
-- core/DatabaseMigrations.lua — MIGRATIONS, walked in array order by NS:RunMigrations()
-- { to = 2, apply = function(g) <strip r.viaWhitelist from each record>            return n end },
-- { to = 3, apply = function(g) <rename each record's sellPrice -> vendorPrice>    return n end },
-- { to = 4, apply = function(g) <backfill currency-record quality from C_CurrencyInfo> return n end },
-- { to = 5, apply = function(g) <backfill currency-record bound from C_CurrencyInfo>   return n end },
-- { to = 6, apply = function(g) <re-scan retired ACCOUNT rows -> WARBAND / WARBAND_UE>  return n end },
-- { to = 7, apply = function()  <hand the warbound split to the deferred repair>   return 0 end },
-- { to = 8, apply = function(g) <rewrite a savedView mapID filter as zone names>   return n end },
-- { to = 9, apply = function(g) <move every setting into the Default profile>      return n end },
-- { to = 10, apply = function(g) <lift retentionDays out of every profile into global> return n end },
-- { to = 11, apply = function(g) <create holdings{} and daily{}, stamp ledgerSince; rewrites no row> return 0 end },
-- { to = 12, apply = function()  <drop a stored showTransfers = false from every raw profile> return n end },
-- { to = 13, apply = function(g) <holder moves -> OUT + IN; rebuild the touched rollup in/out> return n end },
-- { to = 14, apply = function()  <split each raw profile's savedView into savedViews[tab]> return n end },
-- { to = 15, apply = function()  <a stored Ka0s Friz Quadrata TT -> Ka0s Ubuntu in each raw profile> return n end },
-- { to = 16, apply = function()  <drop the removed settings.itemSources from every raw profile> return n end },
-- { to = 17, apply = function()  <settings.farm.headlineBasis -> hudBasis; drop headlineValue> return n end },
-- { to = 18, apply = function(g) <pin the old toast feed defaults where a pre-existing profile stored none (F19)> return n end },
-- { to = 19, apply = function()  <split a stored Item Price that spilled into Vendor price + AH price; store the old Item default on a non-Both feed with none (#45 F54)> return n end },
-- { to = 20, apply = function(g) <mark the toast preset picker seen in every stored profile (#46 F62)> return n end },
-- { to = 21, apply = function()  <a stored settings.locked = true -> windowLocked + farm.panel.locked; drop settings.locked (#50 F67)> return n end },
-- { to = 22, apply = function()  <fold each stored toast layout's r3l/r3r onto r2l/r2r (#51 F81)> return n end },
-- { to = 23, apply = function()  <rename retired toast element ids; drop Total from rep/XP/skill-up (#51 F82)> return n end },
-- { to = 24, apply = function()  <a stored Item layout's upgrade -> upgradeFull (#52 F89)> return n end },
-- { to = 25, apply = function()  <a saved Farm view's farmView dropped; Insights seeds Farm Insights (#54)> return n end },
-- { to = 26, apply = function(g) <build goldDaily and goldSince from the stored gold rows (#60)> return rowsUsed end },
-- { to = 27, apply = function(g) <a stored retentionDays 30 -> 90; drop farmKeep; fill goldDaily hours> return n end },
```

Array order **is** run order, so a step always sees every earlier step's output and entries are appended, never reordered. The runner owns the version arithmetic that each step used to carry itself: it runs a step when `g.schemaVersion < m.to` (which is what makes the chain skip-forward and idempotent), writes `g.schemaVersion = m.to` **after** `apply` returns — so an error mid-chain can never advance the stamp past unapplied work — and emits the `[Migrate]` line from the row count `apply` returns.

The **v1→v2** migration strips the retired per-record `viaWhitelist` field from every stored row — point-in-time filtering simply no longer hides stored rows, so the old soft-delete annotation is dead weight. The **v2→v3** migration (Rev-2 AH-price integration) renames the per-record `sellPrice` field to `vendorPrice` on every stored row — non-destructive, the value is preserved, only the key changes (making room for the derived `value` model's vendor/auction naming). The **v3→v4** migration (currency quality) backfills `quality` on every stored currency row (`currencyID` set, `quality` still nil) from `C_CurrencyInfo`, so currency looted before this change gets the same Name-color + Quality-column treatment as currency looted after it; a currency the client can't resolve at init stays nil. The **v4→v5** migration (currency bound) likewise backfills `bound` on every stored currency row (`currencyID` set, `bound` still nil) — `"WARBAND"` for a Warband-transferable currency, else `"BOP"` — so currency looted before the change gets the Bound-glyph too; unresolved ids stay nil. The **v5→v6** migration retires the `"ACCOUNT"` bind state: Retail has had no account-bound wording distinct from Warbound since 11.0, so every stored `ACCOUNT` row is a mislabeled warbound drop of one kind or the other (see [midnight-quirks.md](midnight-quirks.md)). Which kind isn't recoverable from the record, so it parks them all on `"WARBAND"` and rewrites a `savedView` Bound filter naming the retired token (else the restored view would match nothing). The **v6→v7** migration then hands the split to a deferred repair, whose arming is versioned by its own `boundRepairRevision` rather than by the schema stamp — that job has been wrong more than once, and each fix has to re-run it on DBs that already ran and cleared a broken pass ([schema.md](schema.md)). **Neither does the work inline, and that is the point:** migrations run from `InitDB` at `ADDON_LOADED`, when the item cache is cold — `C_Item.GetItemInfo` answers nothing and the tooltip carries no bind line — so a one-shot pass reads "no rows to fix" and then bumps the stamp, burning the only chance. Instead they set `boundRepairPending`, and `Database:RepairBoundStates` (deferred: twice per session after login, plus every window open) does the split off both bind signals, keeping the flag until every candidate row is **settled** (item cached *and* a real tooltip, not the `RETRIEVING_ITEM_INFO` placeholder) or the fruitless-pass cap is hit. The **v7→v8** migration follows the Zone filter's move from `mapID` to the zone **name** (see the `mapID` row above): it rewrites a `savedView`'s stored `mapID` set into the names those ids were recorded under, since the restored view would otherwise filter on a field nothing reads. Ids no longer present in the history resolve to nothing and the filter drops. The **v8→v9** migration (profiles; `moveSettingsToProfile`, `core/DatabaseMigrations.lua`) moves what the player configured out of the account-wide store: the `settings` block, the three id lists and `savedView` are copied from `db.global` into the raw `Default` profile (`db.sv.profiles.Default`, created if absent) and then cleared from global. `Default` is the profile every character was already on, because `InitDB` has always passed `true`. A stored table is laid over one the profile already holds, key by key, so a value the account stored wins and a key it never stored (AceDB's logout strip removed it for equaling the default) keeps the default. The history, its repair bookkeeping and LibDBIcon's `minimap` table stay where they are. A second run finds nothing left in global and moves nothing. The **v9→v10** migration (`moveRetentionToGlobal`, owner decision D6) takes `retentionDays` back out: the setting that decides what the prune deletes from the shared history belongs to the account, not to a profile. It reads both stored shapes — a `retentionDays` still under `global.settings` (left there when the v9 step had no raw file to move it through) and one in any raw profile under `db.sv.profiles` (where v9 put it, and wherever a character wrote it while it was per profile) — clears every one, and stores the value that deletes the least as `global.retentionDays`: `0` (keep Always) beats any day count, otherwise the longer window wins, so the move can never shorten what is kept. With nothing stored anywhere the account keeps its own value, and a second run lifts nothing. The **v11→v12** migration supports the `settings.showTransfers` default moving to on. The flip itself is in `defaults/Profile.lua`: under the old default (`false`) AceDB stripped a stored false at logout, so an existing profile picks up the new `true` from the defaults alone. The step only walks every raw profile under `db.sv.profiles` and drops an explicit `showTransfers = false` that reached the raw profile without going through AceDB (for example, one the v8→v9 raw copy carried in), so the new default applies there too; a false the player sets afterwards is kept, because the step runs once. The **v12→v13** migration (`convertHolderMoves`, timeline-ledger Phase 7, owner decision 2026-10-06) rewrites every stored `MOVE` whose `from` and `to` name **different** holders (the holder is what precedes the last `/`) into a loss and a gain: the row on the from-holder becomes `OUT`, the other `IN`, and both take the action's reason through `Ledger.HolderMoveReason` — an end on `§warband` gives `WARBAND_DEPOSIT` / `WARBAND_WITHDRAW`; between characters a `mail` end gives `ALT_MAIL`, a currency `CURRENCY_TRANSFER`, and anything else the row cannot tell apart (an item or gold with no mail end) `ALT_TRADE`. A move inside one holder (bags to bank, mail money taken) stays a `MOVE`. A converted row without a `pairId` gets one: the two halves of a pair (same `ts`, thing, quantity and ends, opposite direction) share `"<ts>:m<n>"`, and a half whose partner is gone gets its own. Every (day, holder, thing) a converted row touched then has its rollup `i` / `o` rebuilt from the rows of that day (`Ledger.RecomputeFlows`); closes are untouched, and a day the rollup no longer holds is not recreated. The row count is the rows converted, and a re-run finds nothing. The **v13→v14** migration (`splitSavedViewPerTab`, timeline-ledger Phase 11, owner decision 2026-10-07) gives every browser tab its own saved view: in every raw profile under `db.sv.profiles` that stored a `savedView` table, a deep copy goes into each of `savedViews.History`, `.Insights`, `.Timeline` and `.Holdings` (a slot the profile already holds is kept), so every tab opens exactly where the player left the window, and then `savedView` is removed. A non-table `savedView` is removed and creates nothing; a profile with no saved view gains nothing. The tab list is a frozen literal of the four tabs as they stood at v14. The row count is the profiles changed, and a re-run finds no `savedView` left. None of the migrations deletes any records.

All are safe no-ops when the DB isn't ready yet, and idempotent once a DB is already at v27. The **v14→v15** migration (R3-FRIZ) moves every stored string naming `Ka0s Friz Quadrata TT`, which LibKa0s v1.85.0 deleted (R3-L7), to `Ka0s Ubuntu`, WoW Default's face now (R3-L6), in every raw profile (the skin's Font override); Blizzard's own `Friz Quadrata TT` stays and the history is not walked. The **v15→v16** migration (`dropItemSourcesSetting`, IS-LH-01, Ka0sAddonsCommonTasks `docs/2026-11-25-ITEM_SEARCH/`) removes `settings.itemSources` from every raw profile, whatever it held: the WoW Forever History tooltip's ForeverDB lines (SF-LH-02) it switched are gone, and nothing reads the key; the row count is the profiles changed. The **v16→v17** migration (`retireFarmHeadline`, feedback round 2026-11-29 F2, F3) moves a stored `settings.farm.headlineBasis` (`gross` or `net`) to `settings.farm.hudBasis` in every raw profile that has not set one, and drops the retired `headlineValue` whatever it held; the row count is the profiles changed. The **v18→v19** migration (`NS.ToastLayout.MigrateStoredPrice` on the per-feed walk `eachStoredFeed`, #45 F54) follows the Item **Price** element losing its spill (it no longer draws its AH half in its row's empty right slot; under Prices: Both it draws `Vendor … · AH …` inline): in every raw profile, on each toast feed whose `price` is `both` or unset (the default), a stored Item layout (`layouts.ITEM`) with `price` in a bottom row's left slot (`r1l`, `r2l`, `r3l`) whose right slot is empty or absent has that `price` become `vendor` (its color override with it; dropped if `vendor` already sits there) and the right slot take `{ "ah" }` (`NS.ToastLayout.SplitStoredPrice`), so the toast draws what it drew. A `price` in the title row, beside an occupied right slot or on another Prices pick stays and draws inline, and a Both or unset feed with no stored layout gets nothing written (it draws the new default, `r2l = { "vendor" }, r2r = { "ah" }`). A feed on any other Prices pick (`vendor`, `ah`, `highest`, `none`) with no stored Item layout (an entry with no `slots` table counts as none, as `ToastLayout.Normalize` reads it) drew the old default's one `price`, so the step stores that old default there (`icon = { "ilvl" }`, `tl = { "name" }`, `tr = { "count" }`, `r1l = { "bags" }`, `r1r = { "source" }`, `r2l = { "price", "upgrade" }`; #45 F54+, owner 2026-12-04; stored since #51 F81 in the three rows, the old default's bottom-row `upgrade` at the end of `r2l` where v22 would fold it, while the split itself still reads a Price in the old bottom row, which v22 then folds) and it keeps showing its one price; a stored layout is never replaced. Both go through `NS.ToastLayout.MigrateStoredPrice`, and the row count is the rows split plus the layouts stored. The **v19→v20** migration (`NS.ToastPresets.MarkSeen`, `modules/ToastPresets.lua`, #46 F62) writes `settings.toasts.presetPickerSeen = true` into every raw profile stored before it, so an upgrade never offers the first-run toast preset picker; it tells a stored profile from a fresh install's as v18 does (history on the account, or settings of the profile's own), so a brand-new install's blank `Default` keeps `false` and is offered the picker. The body lives beside the presets, as v19's per-feed work lives in `modules/ToastLayout.lua`, because `core/Database.lua` sat just under the layout cap then; the row count is the profiles changed. The **v20→v21** migration (`NS.Browser.SplitLockFrame`, `modules/BrowserChrome.lua`, #50 F67) follows the Lock frame row becoming lock all: in every raw profile a stored `settings.locked = true` becomes `settings.windowLocked = true` and `settings.farm.panel.locked = true` (the two windows it held stay held), and any stored `settings.locked`, true or false, is removed; a profile that never stored one is untouched, so a fresh profile has both unlocked. The body lives beside History's lock for the same reason v20's lives beside the presets (`core/Database.lua` was at the layout cap then); the row count is the profiles changed. The **v21→v22** migration (`NS.ToastLayout.MigrateStoredRows`, `modules/ToastLayout.lua`, #51 F81) follows the toast layout becoming three rows of a left and a right slot: in every raw profile, on every toast feed, each stored layout of every kind has its former bottom row's elements appended to the end of Row 3 on the same side (`r3l` onto `r2l`, `r3r` onto `r2r`), each once (an element already in Row 3 stays where it is), its color override with it and Row 3's own style kept (`TL.FoldStoredRows`); the `r3l` and `r3r` keys are then removed, whatever they held, and no slot is made for an empty old one. It runs on v19's per-feed walk (`eachStoredFeed`); the row count is the layouts changed, and a second run changes nothing. The **v22→v23** migration (`NS.ToastLayout.MigrateStoredElements`, `modules/ToastLayout.lua`, #51 F82) follows the element review: in every raw profile, on every toast feed, each stored layout of every kind (`TL.ReviewStoredLayout`) has its retired element ids renamed in place to the element that draws the same thing (`TL.RENAMES`), or removed where that element already sits in the slot, a renamed element's color override moving with it and a removed one's dropped; Total (`amount`) is removed from reputation, XP and skill-up layouts (`TL.REMOVED`); and a skill-up layout that holds `name` and no `progress` in any slot gets `progress` right after `name` (Name no longer carries the rank). It never consults the client (a Retail-only element stays stored; `Normalize` leaves it out on WoW Forever), runs on the same walk, counts the layouts changed, and a second run changes nothing. The **v23→v24** migration (`NS.ToastLayout.MigrateStoredUpgrade`, `modules/ToastLayout.lua`, #52 F89) follows Item's Upgrade becoming two elements, Upgrade full and Upgrade short: in every raw profile, on every toast feed, a stored Item layout's `upgrade` becomes `upgradeFull` in every slot (`TL.RenameStoredUpgrade`, by `TL.RENAMES_V24`), its color override with it, and is dropped where `upgradeFull` already sits in the slot; another kind's layout is not touched. It runs on the same walk, counts the layouts changed, and a second run changes nothing. The **v24→v25** migration (`splitFarmInsightsView`, #54) follows Farm Insights becoming a header tab of its own: in every raw profile a saved Farm view's `farmView` is removed whatever it held, and when it was `"insights"` and the profile has no `savedViews["Farm Insights"]`, that slot gets a copy of the Farm view without its `sortKey`, `sortAsc` and `farmView` (its filters and `farmMeasure` kept), so the insights open where the player saved them; a stored Farm Insights view is kept. The tab names are frozen in the step. The row count is the profiles changed, and a second run changes nothing. `tests/test_profiles.lua` pins the v9, v10 and v12 steps (and `tests/test_views.lua` the v14, v15, v16, v17, v18, v19, v20, v21, v22, v23, v24 and v25 steps): the values land, global is cleared, recorded data is untouched, an unstored key keeps its default, the retention lands in global from either shape keeping the longest window, and a re-run is a no-op.

The **v25→v26** migration (`NS.GoldStore.Migrate`, `modules/GoldStore.lua`, #60) builds [the gold record](#the-gold-record) from the rows still stored and rewrites none of them. `goldSince` is the ledger's first day, or, when the oldest stored row is later, the day after that row's (the history was pruned, and that day may be cut), never later than today; with no `ledgerSince` or no gold row it is today and the record starts empty. Rows before it are not counted. A warband row counts only under a holder-move reason: before LH-03 a lone 0 reading of the warband's gold wrote large false losses and gains under other reasons, and the warband's own `daily` tallies hold them too, which is why the step reads `history` and never `daily`. The step also takes a stored warband balance of 0 for one of those readings and forgets it (`holdings["§warband"].money` and its `scanned.money`), unless the newest warband gold row is a withdrawal: the next trusted reading is then a baseline and no gain. Today's `m` comes from `holdings[*].escrow.mailMoneyAlt`; earlier days have none. Running it again gives the same record; the row count is the rows used.

The **v26→v27** migration (the permanent gold and farm sessions design, 2026-12-30) does three things. A `retentionDays` of 30, the default until then, becomes 90, written as a value; any other value is the player's and stays, and a 30 chosen later stays too, since the step runs once. `farmKeep` goes with the cap it stored. `NS.GoldStore.FillHours` fills `h` in every holder-day of `goldDaily` that has none, from the gold rows still stored, so running it again adds nothing and the write hook, which starts after the steps, counts none of the same rows. It covers the stored days before `goldSince` as well, for the week grid alone, and leaves out the warband's rows other than moves up to `goldZero.doubt`, as the v26 step does.

**Arming the deferred repair is versioned separately**, by `boundRepairRevision` against a `BOUND_REPAIR_REVISION` constant (`NS:ArmBoundRepair`, run on every init) — not by `schemaVersion`. The repair has been wrong more than once, and each fix must re-run it on DBs that already ran and *cleared* a broken pass; tying that to the schema stamp meant a migration per bug. Bumping the constant re-arms on the next login and is a no-op otherwise. `Database:RepairBoundStates` runs it deferred — twice per session from `OnEnterWorld`, and again on every window open, where the item cache is warmest and the wrong lock is about to be looked at. Each candidate row (parked `"WARBAND"` **or** `"BOE"` — BoE because a capture that trusted the lying bind type filed these one state too loose — with an id or a link) is re-read through `Compat.ItemBindState` and merged with `BestBound`, so a row only ever moves toward the more specific warbound state; a genuine BoE reads back BoE and stays. A row counts as resolved only once its **item data is cached and its tooltip is real** — an uncached item returns a legible `RETRIEVING_ITEM_INFO` tooltip, which must not count (the bind type answering BoE is not evidence it isn't warbound — that mistake made an earlier revision of this job clear itself in one pass); unsettled rows are requested and left for the next pass, as is anything past the 200-row per-pass budget; `boundRepairPending`/`boundRepairAttempts` clear once none are pending, or after 10 *fruitless* passes (a pass that fixed something resets the budget, since it proves the client is answering). The `defaults/Global.lua` value stays `0` for brand-new DBs; every DB is carried to the current shape (`NS.SCHEMA_VERSION`, `27`) by these migrations on its first load after upgrade.

## Retention prune

`Database:PruneOld` (`core/Database.lua`) enforces the account-wide `db.global.retentionDays` (the row `settings.retentionDays`) over the account-wide history: it drops every record older than `now - retentionDays × 86400`, rebuild-and-swap, and fires `Ka0s_LootHistory_HistoryChanged` — only when it removed at least one row; a prune that removes nothing leaves the store untouched and fires nothing. With the same cutoff it then clears the `log` and `kills` of every saved farm session that ended before it (`Farm:TrimDetail`, [the farm store](#the-farm-store)), whether or not a row went. Gold and farm session totals are not pruned at all. `retentionDays == 0` means "keep Always" and returns early. It runs once per session after login, and after a retention change — but a change never prunes on its own say-so.

The row's `onChange` is `S:OnRetentionChanged` (`settings/Schema.lua`). It asks `Database:CountOlderThan(days)` (`core/Database.lua`, an allocation-free count, `0` for Always) how many records the new value would drop, and `Farm:CountExpired(days)` how many sessions would lose their detail:

- **None** — the value becomes the confirmed retention and nothing else happens.
- **Some, in-game** — it raises `KA0S_LOOTHISTORY_PRUNE` (`settings/Slash.lua`), naming the new retention and what goes: the records, the sessions or both. The last *confirmed* retention is written back before the popup shows, so the store never holds the new one while the question is open. **Yes** stores the value the popup named, then runs `PruneOld`, so the prune and the dropdown both land on the retention the player agreed to. **No** keeps the last *confirmed* retention and prints `retention kept at <label>; no records were deleted.` — so the stored value, which the login prune reads, never holds a retention the player refused, or left unanswered over a `/reload` or a logout, and the next login deletes nothing either (`S:ConfirmRetention`, `settings/Schema.lua`). A second change while the popup is open re-shows it for the newer value; Blizzard cancels the open one with reason `"override"` first, and `OnCancel` ignores that reason rather than treating it as **No**.
- **Some, with no `StaticPopup_Show`** (headless) — it prunes at once.

The confirmed retention is seeded from the store by `S:SyncRetention` in `addon:OnInitialize`. `/lh set settings.retentionDays <n>` goes through the same seam and so raises the same confirm.

**A profile event never prunes** (owner decision D6). The retention is account-wide, stored at `db.global.retentionDays` outside every profile, so a profile the addon adopts (a switch, a copy, a reset) brings no retention of its own and the adopt path (`NS.OnProfileEvent`, `S:AdoptProfile`) has nothing to count, confirm or prune. `/lh resetall` and AceDBOptions' Reset Profile reset the profile and cannot reach it either; `S.RESET_EXEMPT` keeps it out of every bulk sweep. A per-profile retention would let a switch to a profile that keeps a week delete everything older at the next login, for every profile. `tests/test_profiles.lua` pins it: a switch, a copy, a reset and `/lh resetall` over records a 7-day retention would drop call no prune, no count and no confirm, and leave every record.

## Read seams

### ActiveHistory — the test-mode swap

Every read-path query resolves against `Database:ActiveHistory` (`core/Database.lua`), **not** `history` directly:

```lua
function Database:ActiveHistory()
  return (NS.State and NS.State.testRecords) or NS.db.global.history
end
```

`NS.State.testRecords` (`core/State.lua`) is a session-only synthetic dataset published by test mode (`BrowserTable:SetTestMode`, behind the Master controls `Test mode` checkbox and `/lh test`). When set, `Query`, `Stats`, `Export`, and thus the History table **and** the Insights tab all render off the same fake data. Write paths (`Add`, the delete/prune family) always target the real `history` and never see the override. Beside it, `NS.State.testHoldings` and `NS.State.testDaily` (`modules/TestData.lua`) are the Holdings and Timeline sample, in the shapes of `db.global.holdings` and `db.global.daily`; their reads go through `Holdings:ActiveStore` and `Rollup:ActiveStore`, and no ledger write touches them. `NS.State.testGold` (`{ daily, since, session }`, the shapes of `goldDaily`, `goldSince` and `goldSession`) is the gold half, read through `GoldModel.Live`. The gold broker's text reads `GoldModel.Real` and never sees it; its hover draws it while it is up (`modules/GoldBroker.lua`, `hovered`).

**Blacklist/whitelist filtering is point-in-time (decided at capture), not a read-time filter.**
`modules/Collector.lua`'s gate runs on every `CHAT_MSG_LOOT`: a **blacklisted** id is an absolute
veto and the item is never written; a **whitelisted** id that would otherwise fail the normal gate
is rescued and written as a plain row. `ActiveHistory` (and therefore `Query`/`Stats`/`Export`)
always return the raw, already-stored history — there is no per-record hide flag and nothing is
ever filtered out at read time. Editing either list only changes what happens to *future* loots;
it never hides, restores, or otherwise touches rows already in `db.global.history` (removing a row
still requires `Database:Delete`). The blacklist/whitelist lists are owned by `NS.Filters`
(`modules/Filters.lua`). See [schema.md](schema.md).

`profile.currencyBlacklist` (`{ [currencyID]=true }`) is a third id set in the same `NS.Filters` registry, alongside `blacklist`/
`whitelist`, but keyed by **currencyID** rather than itemID — a separate namespace, since the two ids
can collide. It is **blacklist-only** (there is no currency whitelist) and, like the item lists, is
strictly point-in-time: a blacklisted currency id is dropped at capture and never written to
`history`; existing currency rows are never hidden or removed.

`Database:Query(filter)` (`core/Database.lua`) runs the generic `QueryList` (`core/Database.lua`) — an AND-combined filter over quality / source / char / itemType / zone (scalar equality or set membership; `zone` matches the record's zone **name**, with nameless rows under the empty string), a `from`/`to` timestamp range, and a case-insensitive `itemName` substring. `Database:Stats(filter)` (`core/Database.lua`) aggregates the filtered result in one O(n) pass for Insights.

### Export — the v2 contract

`Database:Export(filter)` (`core/Database.lua`) returns a plain, **metatable-free** copy of the (optionally filtered) history — the forward-compatible v2 export contract. The nested `auctionPrice` and `sourceDetail` tables are deep-copied (`NS.Util.DeepCopy`), so a consumer that mutates an export never rewrites the live SavedVariables row; the copy is paid once per export. It rebuilds each record field-by-field so the emitted shape is explicit and stable across internal refactors (the retired `sourceName` field, for example, is intentionally absent). The exported fields are exactly the record fields listed above:

```
ts · char · classFile · itemID · currencyID · itemLink · itemName · quality · itemLevel · bound ·
vendorPrice · auctionPrice · itemType · itemSubType · quantity · source · sourceDetail ·
zone · mapID · subzone · confidence · dir · kind · holder · from · to · claimed ·
factionID · repType · rank · standing · accountWide · sourceID · appearanceID · newLook
```

`dir`, `kind` and `holder` are emitted through the `NS.Util.RowDir` / `RowKind` / `RowHolder`
accessors, so a pre-ledger row exports `IN`, its derived kind and its `char`; `from`, `to` and
`claimed` are copied as stored (nil on a legacy row). The eight reputation and appearance fields are
copied as stored and are nil on every other kind.

**History CSV column list (F4, decided 2026-10-06).** `modules/Export.lua`'s `COLUMNS` order is: `ts, date, time, char, classFile, itemID, currencyID, itemName, quality, qualityRaw, itemLevel, bound, vendorPrice, vendorPriceRaw, auctionPrice, auctionPriceRaw, value, valueRaw, auctionSource, itemType, itemSubType, quantity, source, zone`, then one `auc_<provider>_<key>` per `AUCTION_KEYS` entry, then `wowheadLink`, then the **five appended ledger columns** `dir, kind, holder, from, to`, then the **seven progress columns** `factionID, repType, rank, standing, sourceID, appearanceID, newLook` (blank on every item, currency and gold row; `newLook` is `true` or blank; `accountWide` stays in `Database:Export` only). They are appended, never inserted, so every earlier column keeps its index in a user's spreadsheet, and a legacy row exports `IN`, its derived kind, its `char`, and empty `from` / `to`. The CSV does not carry `claimed`. The Insights CSV gains `Ledger` and `Losses by ...` sections when the range holds losses, and `Reputation Gained` / `Reputation Lost` (one row per faction, by name) and `Appearances` (`Collected`, `Removed`, `New looks`) rows after them when the range holds reputation or appearance rows.

### Database write seam and `Stats().ledger`

`Database:OnWrite(fn)` registers `fn(record, delta, isNew)`, called **synchronously** for every row `Add` writes (`delta` = its quantity, `isNew` true) and every `Amend` (`delta` = the added quantity, `isNew` false). It is synchronous on purpose: a bus message would let a receiver see the row after a later amend, and Phase 3's daily rollup must add each delta exactly once. `RemoveWriteHook(fn)` unregisters. `Database:Amend(index, addQty)` grows `history[index].quantity` in place and sends `RECORD_ADDED` again with the same `(record, index)`; it is how the 60 s coalescing in [data-flow.md](data-flow.md#coalescing) works.

`Database:Stats(filter).ledger` is one table filled by `accumulateLedger` for **every** row in the range (the legacy breakdowns still count only item and currency gains, so a gains-only history produces the numbers it always did; the `IN` half of a holder move (`Ledger.HOLDER_MOVE_REASON`) is a move, not loot, and stays out of them, since it is written by the sender and these charts have no `OUT` to offset it): `gainedCount`, `lostCount`, `movedCount`, `gainedValue`, `lostValue`, `netCount`, `netValue` (value is copper: gold rows count their copper, items their `RecordValue x quantity`, currency 0), `reasonIn` / `reasonOut` (row counts per reason), `valueReasonIn` / `valueReasonOut`, `charIn` / `charOut` (value per character), `kindIn` / `kindOut` (row counts per kind), `goldIn`, `goldOut` (copper), and `preLedgerRows` (rows older than `ledgerSince`, for the Insights caveat).

The CSV/Insights export (`modules/Export.lua`) serializes on top of this seam. See [module-map.md](./module-map.md) for where the pieces live.

**The per-view export column sets (LibKa0s#122, 2026-12-08).** Every History window tab and the Farm Details window export through `LibKa0s-Export-1.0` (CSV, TSV, Markdown, plain text; History CSV and TSV only). The History CSV above and the Insights CSV are byte-for-byte what they were (`tests/export_golden.txt`, `tests/analytics_golden.txt`). The other views are new and not stored: each is built from the tab's own model at export time, and nothing in the saved variable changes. Their columns, each money cell plain `Ng Ns Nc` with a copper raw beside it in CSV and TSV (`<label>Raw`), are:

| View | Builder | Columns |
|---|---|---|
| Timeline, Holdings over time | `TimelineModel.ExportBook` | `Date` (epoch raw), one per shown line in legend order, `Total` last |
| Timeline, Flows | `TimelineModel.ExportBook` | `Date`, `In`, `Out` |
| Holdings | `HoldingsTab.ExportTable` | `Group` (grouped only), `Name`, `iLvl`, `Quality`, `Type`, `SubType`, `AH price`, one column per location (`Bags`, `Bank`, `Warband bank` on Retail only, `Mail`, `Auctions`, `Equipped`: the thing's sums, `0` where none is, blank for gold and currencies), `Total`, `Value`; per character the locations move after `Holder` and carry that holder's counts, then `Count` and `Scanned` (epoch raw). The full flat form whatever the pane shows (LH-56) |
| Farm sessions | `FarmTab.ExportTable` | `Date` (epoch raw), `Name`, `Character` (Name-Realm), `Zone`, `Active` (seconds raw), `Total`, the rate (`Gross/h`), `Best` |
| Farm: Insights | `FarmInsightsView.ExportBook` | Summary (`Label`, `Value`), By zone, Top items, Money |
| Farm Details | `FarmDetails.ExportTable` / `ExportBook` | each tab's own columns (Items, Money, Currencies, Costs, Activity, Log) |
