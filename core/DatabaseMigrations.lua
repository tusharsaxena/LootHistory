local _, NS = ...

-- The schema-migration half of core/Database.lua, peeled out verbatim (LH-105, layout-§1:
-- Database.lua sat two lines under the 1500-line cap). The migration ladder, its runner
-- NS:RunMigrations, the bound-repair arming and the two pure summaries. LOAD-BEARING POSITION:
-- directly after core\Database.lua in the TOC; NS:InitDB (that file) calls NS:RunMigrations at
-- ADDON_LOADED, long after both have loaded, and NS.SCHEMA_VERSION is read at call time only.

-- The [Migrate] line every step emits, in one place — the tail was written out once per step and
-- is pure formatting, so it has no business being part of a step's body.
local function migrateLog(from, to, n)
  if NS.State.debug and NS.Debug then NS.Debug("Migrate", "%s", NS.MigrationSummary(from, to, n)) end
end

-- The v8->v9 move: every key the profile now owns, lifted out of the account-wide store. The
-- settings block, the three id filter lists and the saved view are what the player CONFIGURED;
-- `history`, the repair bookkeeping and LibDBIcon's `minimap` table stay where they are.
local MOVED_TO_PROFILE = { "settings", "blacklist", "whitelist", "currencyBlacklist", "savedView" }

-- The profile every character used before profiles existed: InitDB has always passed `true`, which
-- maps each character to AceDB's shared `Default`, and nothing could move one off it.
local LEGACY_PROFILE = "Default"

-- Lay `src` over `dest`, key by key, so a value the account stored wins and a key it never stored
-- keeps whatever `dest` already holds. A stored scalar or a stored table that `dest` lacks is moved
-- across as it stands; two tables are merged. Every value in `src` came off disk, so no table here
-- is shared with NS.defaults.
local function layOver(dest, src)
  for k, v in pairs(src) do
    if type(v) == "table" and type(dest[k]) == "table" then
      layOver(dest[k], v)
    else
      dest[k] = v
    end
  end
end

-- The v8->v9 step's body: copy each stored settings value from db.global into the `Default`
-- profile (created if absent), then clear it from global. Reads the RAW SavedVariables through
-- `db.sv`, because the runner runs before anything has read db.profile. Answers the number of keys
-- moved; a second run finds nothing left in global and moves none.
local function moveSettingsToProfile(g)
  local sv = NS.db and NS.db.sv
  if type(sv) ~= "table" then return 0 end
  sv.profiles = sv.profiles or {}
  local n = 0
  for _, key in ipairs(MOVED_TO_PROFILE) do
    local v = g[key]
    if v ~= nil then
      local dest = sv.profiles[LEGACY_PROFILE] or {}
      sv.profiles[LEGACY_PROFILE] = dest
      if type(v) == "table" and type(dest[key]) == "table" then
        layOver(dest[key], v)
      else
        dest[key] = v
      end
      g[key] = nil
      n = n + 1
    end
  end
  return n
end

-- The retention that is kept when more than one stored value competes: the one that deletes the
-- least. 0 is "keep Always", so it beats any day count; otherwise the longer window wins.
local function keepsMore(a, b)
  if a == nil then return b end
  if b == nil then return a end
  if a == 0 or b == 0 then return 0 end
  return math.max(a, b)
end

-- The v9->v10 step's body (owner decision D6): `retentionDays` governs RECORDED data, so it lives
-- account-wide in `db.global.retentionDays`, outside every profile, and no profile switch, copy or
-- reset can change what the login prune deletes. Two stored shapes reach this step:
--   * `global.settings.retentionDays` -- the pre-profiles store, left where it was only when the v9
--     step had no raw file to move it through;
--   * `profiles.<name>.settings.retentionDays` -- where the v9 step put it (the `Default` profile),
--     plus any profile a character wrote it into while the setting was per profile.
-- Every value found is lifted out, and the one that deletes the least becomes the account's, so the
-- move itself can never shorten the window. Reads the RAW SavedVariables through `db.sv`, before
-- anything has read db.profile. Answers the number of stored values lifted; a second run finds none
-- and changes nothing.
local function moveRetentionToGlobal(g)
  local found, n = nil, 0
  local legacy = g.settings
  if type(legacy) == "table" and legacy.retentionDays ~= nil then
    found, n = keepsMore(found, legacy.retentionDays), n + 1
    legacy.retentionDays = nil
    if next(legacy) == nil then g.settings = nil end
  end
  local sv = NS.db and NS.db.sv
  local profiles = type(sv) == "table" and sv.profiles
  if type(profiles) == "table" then
    for _, prof in pairs(profiles) do
      local s = type(prof) == "table" and prof.settings
      if type(s) == "table" and s.retentionDays ~= nil then
        found, n = keepsMore(found, s.retentionDays), n + 1
        s.retentionDays = nil
      end
    end
  end
  if found ~= nil then g.retentionDays = found end
  return n
end

-- v11 -> v12 helper: Show transfers now defaults on. The flip itself is defaults/Profile.lua's: under
-- the old default (false) AceDB stripped a stored false at logout, so an existing profile simply
-- picks up the new `true`. This step only drops an explicit `false` that reached the raw profile
-- without going through AceDB (one the v8 -> v9 raw copy carried in, say), so the new default
-- applies there too. Raw profiles, as the v9/v10 steps walk them.
-- The row count is the profiles changed. A false the player sets AFTER the step is not touched: the
-- step runs once, gated by the stamp.
local function dropStoredTransfersOff()
  local n = 0
  local sv = NS.db and NS.db.sv
  local profiles = type(sv) == "table" and sv.profiles
  if type(profiles) == "table" then
    for _, prof in pairs(profiles) do
      local s = type(prof) == "table" and prof.settings
      if type(s) == "table" and s.showTransfers == false then
        s.showTransfers = nil
        n = n + 1
      end
    end
  end
  return n
end

-- v12 -> v13 helper (timeline-ledger Phase 7, owner decision 2026-10-06): a move between two
-- DIFFERENT holders is a loss on the sender and a gain on the receiver, not a MOVE pair. Every stored
-- MOVE whose `from` and `to` name different holders becomes an OUT on the from-holder's row and an IN
-- on the other, under the action's reason (Ledger.HolderMoveReason). A move inside one holder (bags
-- to bank, mail money taken) stays a MOVE. A converted row with no pairId gets one: the two halves
-- of a pair (same ts, thing, quantity and ends, opposite direction) share `<ts>:m<n>`, and a half
-- with no partner left gets its own. Then every (day, holder, thing) a converted row touched has its
-- rollup in/out rebuilt from the rows (closes are Holdings' and stay). The row count is the rows
-- converted; a second run finds no inter-holder MOVE and changes nothing.
local function pairBucket(r)
  return table.concat({ tostring(r.ts), tostring(NS.Ledger.RowThingKey(r)), tostring(r.quantity),
    r.from, r.to }, "|")
end

-- A converted row with no pairId waits in `queued` (conversion order) and in its bucket's side, so
-- assignPairIds can hand each half the first unpaired partner on the opposite side.
local function queueForPairing(r, queued, buckets)
  queued[#queued + 1] = r
  local b = pairBucket(r)
  buckets[b] = buckets[b] or { OUT = {}, IN = {} }
  local side = buckets[b][r.dir]
  side[#side + 1] = r
end

-- Record the (day, holder, thing) cell a converted row lands in, for the rollup rebuild. A row with
-- no ts, holder or thing key touches no cell.
local function markTouched(touched, r, holder)
  local key = NS.Ledger.RowThingKey(r)
  if not (key and r.ts and holder) then return end
  local day = NS.Ledger.DayKey(r.ts)
  touched[day] = touched[day] or {}
  touched[day][holder] = touched[day][holder] or {}
  touched[day][holder][key] = true
end

-- Each queued half still unpaired takes `<ts>:m<its queue index>` and gives it to the first
-- unpaired half on the opposite side of its bucket.
local function assignPairIds(queued, buckets)
  for i, r in ipairs(queued) do
    if r.pairId == nil then
      r.pairId = tostring(r.ts) .. ":m" .. i
      for _, other in ipairs(buckets[pairBucket(r)][r.dir == "OUT" and "IN" or "OUT"]) do
        if other.pairId == nil then other.pairId = r.pairId; break end
      end
    end
  end
end

local function convertHolderMoves(g)
  local L, U = NS.Ledger, NS.Util
  local rows = g.history or {}
  local n, queued, buckets, touched = 0, {}, {}, {}
  for _, r in ipairs(rows) do
    local fromH, toH = L.LocationHolder(r.from), L.LocationHolder(r.to)
    if r.dir == "MOVE" and fromH and toH and fromH ~= toH then
      local holder = U.RowHolder(r)
      r.dir = (holder == fromH) and "OUT" or "IN"
      r.source = L.HolderMoveReason(r, fromH, toH)
      n = n + 1
      if r.pairId == nil then queueForPairing(r, queued, buckets) end
      markTouched(touched, r, holder)
    end
  end
  assignPairIds(queued, buckets)
  if n > 0 and type(g.daily) == "table" then L.RecomputeFlows(g.daily, rows, touched) end
  return n
end

-- v13 -> v14 helper (timeline-ledger Phase 11, owner decision 2026-10-07): every browser tab keeps
-- its own saved view. The one `savedView` a profile stored is copied into each tab's slot of
-- `savedViews`, so every tab opens exactly where the player left the window, and then removed. A
-- slot the profile already holds is kept. The tab names are the four tabs as they stood at v14, a
-- frozen list (a step is never re-derived from code that can move). Raw profiles, as the v9/v10/v12
-- steps walk them. The row count is the profiles changed; a profile with no saved view gains
-- nothing, and a second run finds no `savedView` left and changes nothing.
local V14_TABS = { "History", "Insights", "Timeline", "Holdings" }

local function splitSavedViewPerTab()
  local n = 0
  local sv = NS.db and NS.db.sv
  local profiles = type(sv) == "table" and sv.profiles
  if type(profiles) ~= "table" then return 0 end
  for _, prof in pairs(profiles) do
    local view = type(prof) == "table" and prof.savedView
    if view ~= nil then
      if type(view) == "table" then
        if type(prof.savedViews) ~= "table" then prof.savedViews = {} end
        for _, tab in ipairs(V14_TABS) do
          if prof.savedViews[tab] == nil then prof.savedViews[tab] = NS.Util.DeepCopy(view) end
        end
      end
      prof.savedView = nil
      n = n + 1
    end
  end
  return n
end

-- The schema-upgrade chain, in ascending order — one entry per step, `to` being the version the
-- step stamps once it has run. Each `apply(g)` mutates db.global in place and returns the number
-- of rows it touched (for the [Migrate] line). Array order IS the run order: a step sees every
-- earlier step's output, so entries are appended, never reordered.
--
-- Every step here is ACCOUNT-WIDE: each one runs once, against db.global, before anything has read
-- a profile. The v6 and v8 steps reshape `savedView` while it still lives in global, v9 is the
-- step that moves it, v10 lifts `retentionDays` out of the raw profiles back into global, and v14
-- splits each raw profile's `savedView` into per-tab `savedViews`. No
-- step is profile-scoped (savedvariables-§1), so a profile created, copied
-- or switched to later has nothing to be carried through; the profile events' adopt path
-- (core/LootHistory.lua) is where one would run if a step ever needs it.
-- The shipped faces LibKa0s retired, each to its successor (R3-FRIZ; LibKa0s R3-L7).
local RETIRED_FONTS = { ["Ka0s Friz Quadrata TT"] = "Ka0s Ubuntu" }

--- Moves every string naming a retired face, at any depth of `t`, to its successor. Answers how many moved.
function NS.RetireFonts(t)
  local n = 0
  for k, v in pairs(t) do
    if type(v) == "table" then
      n = n + NS.RetireFonts(v)
    elseif RETIRED_FONTS[v] then
      t[k], n = RETIRED_FONTS[v], n + 1
    end
  end
  return n
end

--- v15's walk: every stored profile, never the account-wide history.
local function retireFontsInProfiles()
  local sv = NS.db and NS.db.sv
  local profiles = type(sv) == "table" and sv.profiles
  if type(profiles) ~= "table" then return 0 end
  local n = 0
  for _, prof in pairs(profiles) do
    if type(prof) == "table" then n = n + NS.RetireFonts(prof) end
  end
  return n
end

-- v15 -> v16 helper (IS-LH-01, Ka0sAddonsCommonTasks docs/2026-11-25-ITEM_SEARCH/ section 5): Item
-- sources (SF-LH-02, the History item tooltip's ForeverDB lines) is removed, so its stored switch
-- `settings.itemSources` leaves every stored profile; nothing reads it any more. The row count is the
-- profiles changed. Idempotent: a second pass finds no key.
local function dropItemSourcesSetting()
  local n = 0
  local sv = NS.db and NS.db.sv
  local profiles = type(sv) == "table" and sv.profiles
  if type(profiles) == "table" then
    for _, prof in pairs(profiles) do
      local s = type(prof) == "table" and prof.settings
      if type(s) == "table" and s.itemSources ~= nil then
        s.itemSources = nil
        n = n + 1
      end
    end
  end
  return n
end

-- v16 -> v17 helper (feedback round 2026-11-29, F2 and F3): the farm panel's Headline (Gross or Net)
-- becomes the HUD's switch, `settings.farm.hudBasis`, so a stored `headlineBasis` moves to it when the
-- profile has not set one; the retired Headline value, `headlineValue`, is dropped with no meaning
-- carried (the HUD shows vendor and AH value side by side, the lists rank by AH). The row count is the
-- profiles changed. Idempotent: a second pass finds neither key.
local function retireFarmHeadline()
  local n = 0
  local sv = NS.db and NS.db.sv
  local profiles = type(sv) == "table" and sv.profiles
  if type(profiles) ~= "table" then return 0 end
  for _, prof in pairs(profiles) do
    local farm = type(prof) == "table" and type(prof.settings) == "table" and prof.settings.farm
    if type(farm) == "table" and (farm.headlineBasis ~= nil or farm.headlineValue ~= nil) then
      if farm.hudBasis == nil and (farm.headlineBasis == "gross" or farm.headlineBasis == "net") then
        farm.hudBasis = farm.headlineBasis
      end
      farm.headlineBasis, farm.headlineValue = nil, nil
      n = n + 1
    end
  end
  return n
end

-- v24 -> v25 helper (#54): Farm Insights leaves the Farm tab's Sessions / Insights switch for a header
-- tab of its own. A stored Farm view's `farmView` goes; a profile whose saved Farm view opened on
-- Insights gains a "Farm Insights" saved view (when it has none) holding that view's filters and
-- Measure, so the insights open where the player saved them. The tab names are frozen here, as
-- V14_TABS is. The row count is the profiles changed. Idempotent: a second pass finds no `farmView`.
local V25_FARM, V25_FARM_INSIGHTS = "Farm", "Farm Insights"

local function splitFarmInsightsView()
  local n = 0
  local sv = NS.db and NS.db.sv
  local profiles = type(sv) == "table" and sv.profiles
  if type(profiles) ~= "table" then return 0 end
  for _, prof in pairs(profiles) do
    local views = type(prof) == "table" and type(prof.savedViews) == "table" and prof.savedViews
    local farm = views and views[V25_FARM]
    if type(farm) == "table" and farm.farmView ~= nil then
      if farm.farmView == "insights" and views[V25_FARM_INSIGHTS] == nil then
        local copy = NS.Util.DeepCopy(farm)
        copy.farmView, copy.sortKey, copy.sortAsc = nil, nil, nil
        views[V25_FARM_INSIGHTS] = copy
      end
      farm.farmView = nil
      n = n + 1
    end
  end
  return n
end

-- v17 -> v18 (feedback round F19): a new profile's feeds become Loot (items, money, currency,
-- appearance) and Progress (reputation, XP, skill-ups), both on. An existing profile keeps what it
-- had: wherever it stored nothing, the old defaults are written down (Main showed every kind, Progress
-- was off), so the new defaults change nothing on screen. A fresh install, no history yet, has nothing
-- to keep and is left on the new defaults. Idempotent (only unset values are written).
local OLD_MAIN_KINDS = { "reputation", "xp", "skill" }

--- `parent[key]` as a table: the stored one, or a new empty one written in its place.
local function subTable(parent, key)
  if type(parent[key]) ~= "table" then parent[key] = {} end
  return parent[key]
end

--- One profile's feeds under the old defaults, wherever it stored nothing.
local function keepProfileFeeds(prof)
  local feeds = subTable(subTable(subTable(prof, "settings"), "toasts"), "feeds")
  local kinds = subTable(subTable(feeds, "main"), "kinds")
  for _, k in ipairs(OLD_MAIN_KINDS) do
    if kinds[k] == nil then kinds[k] = true end
  end
  local progress = subTable(feeds, "progress")
  if progress.enabled == nil then progress.enabled = false end
end

local function keepFeedsUnderNewDefaults(g)
  -- An account with history predates this step; so does any profile that already stores settings of
  -- its own, whatever the history (a purge, a short retention). A blank profile on an empty account
  -- is a fresh install's, and keeps the new defaults.
  local olderAccount = type(g.history) == "table" and next(g.history) ~= nil
  local sv = NS.db and NS.db.sv
  local profiles = type(sv) == "table" and sv.profiles
  if type(profiles) ~= "table" then return 0 end
  local n = 0
  for _, prof in pairs(profiles) do
    if type(prof) == "table" and (olderAccount or type(prof.settings) == "table") then
      keepProfileFeeds(prof)
      n = n + 1
    end
  end
  return n
end

-- v18 -> v19 (#45 F54): the Item Price element stops spilling its AH half into its row's empty right
-- slot, so each stored profile's stored Item layouts on a feed whose Prices is Both (unset: the
-- default, Both) are split where they drew that way; a feed on another Prices pick with no stored Item
-- layout gets the old default stored, so it keeps its one price (F54+). NS.ToastLayout.MigrateStoredPrice
-- does both; v22, v23 and v24 run on the same walk. `perFeed(f)` answers its rows; the sum is the count.
local function feedsOf(prof)
  local toasts = type(prof) == "table" and type(prof.settings) == "table" and prof.settings.toasts
  return type(toasts) == "table" and type(toasts.feeds) == "table" and toasts.feeds or nil
end

local function eachStoredFeed(perFeed)
  local sv = NS.db and NS.db.sv
  local profiles = type(sv) == "table" and sv.profiles
  if type(profiles) ~= "table" then return 0 end
  local n = 0
  for _, prof in pairs(profiles) do
    for _, f in pairs(feedsOf(prof) or {}) do n = n + perFeed(f) end
  end
  return n
end

-- v26 -> v27 helper (2026-12-30): the default retention went from 30 days to 90. AceDB strips a value
-- equal to its default at logout, so most accounts store none and follow the new default by themselves;
-- a 30 that is literally stored moves here, and any other value is the player's. It writes 90, never nil:
-- AceDB has already copied the defaults into this raw table, so a nil would read as no value until the
-- next load. Both figures are frozen here, as V14_TABS is.
local V26_RETENTION, V27_RETENTION = 30, 90

local function raiseDefaultRetention(g)
  if g.retentionDays ~= V26_RETENTION then return 0 end
  g.retentionDays = V27_RETENTION
  return 1
end

-- "Sessions kept per character" is retired: every saved farm session stays.
local function dropFarmKeep(g)
  if g.farmKeep == nil then return 0 end
  g.farmKeep = nil
  return 1
end

local MIGRATIONS = {
  -- v1 -> v2: point-in-time filtering (removed soft-add/soft-delete). Strip the retired
  -- per-record `viaWhitelist` flag; rows are never hidden/resurrected after capture. Non-
  -- destructive — no rows are deleted (see docs/superpowers/specs/2026-07-18-*).
  { to = 2, apply = function(g)
    local n = 0
    for _, r in ipairs(g.history or {}) do
      if r.viaWhitelist ~= nil then r.viaWhitelist = nil; n = n + 1 end
    end
    return n
  end },

  -- v2 -> v3: rename per-record sellPrice -> vendorPrice (non-destructive; value preserved).
  { to = 3, apply = function(g)
    local n = 0
    for _, r in ipairs(g.history or {}) do
      if r.sellPrice ~= nil then r.vendorPrice = r.sellPrice; r.sellPrice = nil; n = n + 1 end
    end
    return n
  end },

  -- v3 -> v4: backfill currency-record quality (rows with currencyID but no quality) from
  -- C_CurrencyInfo, so the History browser can color the currency name + fill the Quality column
  -- for currencies looted before quality was captured. In-game only (C_CurrencyInfo); a currency the
  -- client can't resolve at init stays nil. Non-destructive.
  { to = 4, apply = function(g)
    local n = 0
    for _, r in ipairs(g.history or {}) do
      if r.currencyID and r.quality == nil then
        local q = NS.Compat.CurrencyQuality(r.currencyID)
        if q ~= nil then r.quality = q; n = n + 1 end
      end
    end
    return n
  end },

  -- v4 -> v5: backfill currency-record bound (rows with currencyID but no bound) from C_CurrencyInfo —
  -- "WARBAND" for a Warband-transferable currency, else "BOP" — so the History browser shows the bound
  -- glyph for currencies looted before bound was captured. In-game only (C_CurrencyInfo); a currency
  -- the client can't resolve at init stays nil. Non-destructive.
  { to = 5, apply = function(g)
    local n = 0
    for _, r in ipairs(g.history or {}) do
      if r.currencyID and r.bound == nil then
        local b = NS.Compat.CurrencyBound(r.currencyID)
        if b ~= nil then r.bound = b; n = n + 1 end
      end
    end
    return n
  end },

  -- v5 -> v6: retire the "ACCOUNT" bind state, splitting warbound into WARBAND / WARBAND_UE.
  -- Retail has had no account-bound wording distinct from Warbound since 11.0 (every
  -- ITEM_*ACCOUNTBOUND* global reads "Warbound"), and the old scanner filed *all* warbound loot
  -- under ACCOUNT because "Binds to Warband" sat in its account list — so every stored ACCOUNT row
  -- is a mislabeled warbound drop of one kind or the other. Which kind isn't recoverable from the
  -- record, so park every such row on the plain WARBAND state and let the deferred repair below
  -- (RepairBoundStates) split it once the client can answer. Any saved Bound filter naming the
  -- retired token follows too, else the view would match nothing. Non-destructive.
  { to = 6, apply = function(g)
    local n = 0
    for _, r in ipairs(g.history or {}) do
      if r.bound == "ACCOUNT" then r.bound = "WARBAND"; n = n + 1 end
    end
    local view = g.savedView
    if type(view) == "table" and type(view.bound) == "table" and view.bound.ACCOUNT then
      view.bound.ACCOUNT = nil
      view.bound.WARBAND, view.bound.WARBAND_UE = true, true
    end
    return n
  end },

  -- v6 -> v7: hand the warbound split to the deferred repair below. It can't be done inline —
  -- migrations run from InitDB at ADDON_LOADED with a cold item cache, so a one-shot pass here
  -- learns nothing and then bumps the stamp, burning the only chance to fix anything.
  { to = 7, apply = function()
    return 0
  end },

  -- v7 -> v8: the Zone filter moved from mapID to the zone NAME (one named zone spans many
  -- UiMapIDs — every dungeon floor has its own — so the id-keyed menu listed a zone once per
  -- floor and each entry filtered only part of it). Translate a saved view's mapID set into the
  -- names those ids were recorded under, else the stored view would filter on a field nothing
  -- reads and silently show everything. Ids absent from the history resolve to nothing and drop.
  { to = 8, apply = function(g)
    local n = 0
    local view = g.savedView
    if type(view) == "table" and type(view.mapID) == "table" then
      local names = {}
      for _, r in ipairs(g.history or {}) do
        if r.mapID ~= nil and view.mapID[r.mapID] then names[r.zone or ""] = true end
      end
      view.zone = next(names) and names or nil
      view.mapID = nil
      n = 1
    end
    return n
  end },

  -- v8 -> v9: profiles (D5, settings only). Every setting, the three id filter lists and the saved
  -- view move from db.global into the `Default` profile every character was already on; the loot
  -- history and its repair bookkeeping stay account-wide. The row count is the keys moved.
  { to = 9, apply = function(g) return moveSettingsToProfile(g) end },

  -- v9 -> v10: retention back to the account (D6). The one setting that governs recorded data
  -- leaves every profile for `global.retentionDays`, keeping the value that deletes the least. The
  -- row count is the stored values lifted.
  { to = 10, apply = function(g) return moveRetentionToGlobal(g) end },

  -- v10 -> v11: the timeline ledger (docs/superpowers/specs/2026-10-06-timeline-ledger-design.md
  -- §9.1). Creates the holdings and daily-rollup stores and records when ledger capture began.
  -- REWRITES NO ROW: every legacy row was a gain recorded by `char`, which is exactly what the
  -- NS.Util.Row* accessors default to, so stamping `dir`/`kind`/`holder` would only bloat the file.
  -- Idempotent: an existing store or stamp is kept.
  -- It also ARMS the one-time reset recommendation (spec §9.2) when there is pre-ledger history to
  -- reset. The arming is persisted, not held in NS.State: this step stamps schemaVersion = 11 in the
  -- same load, so a session-only marker was gone by the next login, and a player who closed the
  -- popup with Esc (which decides nothing) was never asked again. The popup's Keep / Reset and a
  -- purge retire it. A fresh install walks this step with an empty history and is never armed.
  { to = 11, apply = function(g)
    g.holdings = g.holdings or {}
    g.daily = g.daily or {}
    g.ledgerSince = g.ledgerSince or time()
    if g.resetPrompt == nil and type(g.history) == "table" and #g.history > 0 then
      g.resetPromptPending = true
    end
    return 0
  end },

  -- v11 -> v12: Show transfers by default flips to on (P4 owner review). Removes an explicit
  -- `showTransfers = false` from every stored profile so the new default applies. Idempotent.
  { to = 12, apply = function() return dropStoredTransfersOff() end },

  -- v12 -> v13: holder moves become a loss and a gain (timeline-ledger Phase 7). Converts every
  -- stored MOVE between two different holders to OUT + IN under its action's reason and rebuilds the
  -- touched days' rollup in/out. Idempotent.
  { to = 13, apply = function(g) return convertHolderMoves(g) end },

  -- v13 -> v14: per-tab filter views (timeline-ledger Phase 11). Each stored profile's single
  -- `savedView` becomes one copy per tab under `savedViews`, and the old key goes. Idempotent.
  { to = 14, apply = function() return splitSavedViewPerTab() end },

  -- v14 -> v15 (R3-FRIZ): a stored skin Font naming the deleted Ka0s Friz Quadrata TT (R3-L7) moves to
  -- Ka0s Ubuntu, WoW Default's face (R3-L6), in every profile; Blizzard's own Friz stays. Idempotent.
  { to = 15, apply = function() return retireFontsInProfiles() end },

  -- v15 -> v16 (IS-LH-01): Item sources is removed; `settings.itemSources` leaves every profile.
  { to = 16, apply = function() return dropItemSourcesSetting() end },
  -- v16 -> v17 (F2, F3): the headline's basis moves to `settings.farm.hudBasis`; Headline value goes.
  { to = 17, apply = function() return retireFarmHeadline() end },
  -- v17 -> v18 (F19): existing profiles keep their feeds under the new Loot and Progress defaults.
  { to = 18, apply = function(g) return keepFeedsUnderNewDefaults(g) end },
  -- v18 -> v19 (#45 F54): a spilled Item Price under Both splits; a non-Both feed keeps the old one (F54+).
  { to = 19, apply = function() return eachStoredFeed(NS.ToastLayout.MigrateStoredPrice) end },
  -- v19 -> v20 (#46 F62): every stored profile marks the preset picker seen (NS.ToastPresets.MarkSeen).
  { to = 20, apply = function(g) return NS.ToastPresets.MarkSeen(g) end },
  -- v20 -> v21 (#50 F67): a stored Lock frame becomes History's and the farm's own locks (B.SplitLockFrame).
  { to = 21, apply = function() return NS.Browser.SplitLockFrame(NS.db and NS.db.sv) end },
  -- v21 -> v22 (#51 F81): a stored layout's retired bottom row folds onto the end of Row 3, same side.
  { to = 22, apply = function() return eachStoredFeed(NS.ToastLayout.MigrateStoredRows) end },
  -- v22 -> v23 (#51 F82): the element review's renames and removals (ToastLayout.MigrateStoredElements, which runs ReviewStoredLayout on each stored layout).
  { to = 23, apply = function() return eachStoredFeed(NS.ToastLayout.MigrateStoredElements) end },
  -- v23 -> v24 (#52 F89): a stored Item `upgrade` becomes `upgradeFull`, its color override with it.
  { to = 24, apply = function() return eachStoredFeed(NS.ToastLayout.MigrateStoredUpgrade) end },
  -- v24 -> v25 (#54): a saved Farm view's Sessions / Insights `farmView` goes; Insights moves to the Farm Insights tab's view.
  { to = 25, apply = function() return splitFarmInsightsView() end },
  -- v25 -> v26 (#60): gold by source per day, filled once from the stored rows (GoldStore.Migrate). Rewrites no row; idempotent.
  { to = 26, apply = function(g) return NS.GoldStore.Migrate(g) end },
  -- v26 -> v27 (2026-12-30): a stored retention of 30 days, the old default, becomes 90; the gold record
  -- gains the hours earned, filled from the stored rows (GoldStore.FillHours). Idempotent.
  { to = 27, apply = function(g) return raiseDefaultRetention(g) + dropFarmKeep(g) + NS.GoldStore.FillHours(g) end },
}

-- The runner's target (savedvariables-§1): the ladder's highest step, which is the version a migrated
-- DB carries. Derived from the table so appending a step moves it; the defaults stay at 0.
NS.SCHEMA_VERSION = MIGRATIONS[#MIGRATIONS].to

-- Schema-migration runner (toc-file-§2 / savedvariables-§1, standard v2.65.0). Reads/writes
-- db.global.schemaVersion, invoked once at init before any read of db.global.history, and a safe
-- no-op when the DB isn't ready yet. The defaults declare 0 (defaults/Global.lua says why), so a
-- brand-new install and an account from before the stamp existed both enter at 0 and walk every
-- step; each step is idempotent against an empty history. The runner owns the stamp: it is written
-- AFTER apply() returns and only for steps that actually ran, so a step that raises leaves it at the
-- last completed step and the next load retries rather than skips.
function NS:RunMigrations()
  local g = NS.db and NS.db.global
  if not g then return end
  g.schemaVersion = g.schemaVersion or 0
  for i = 1, #MIGRATIONS do
    local m = MIGRATIONS[i]
    if g.schemaVersion < m.to then
      local n = m.apply(g) or 0
      g.schemaVersion = m.to
      migrateLog(m.to - 1, m.to, n)
    end
  end
  NS:ArmBoundRepair(g)
end

-- Arming is versioned by REVISION, not by schemaVersion, because this repair has been wrong more
-- than once and each fix has to re-run it on DBs that already ran (and cleared) a broken pass.
-- Tying that to the schema stamp meant a migration per bug; a revision constant re-arms on the next
-- login when it is bumped, and stays a no-op otherwise. Bump it whenever the repair's *judgment*
-- changes — not when unrelated code moves.
--   1  the original: read the bind type alone, which lies for warbound caches (reports OnEquip)
--   2  read both signals, and treat only a readable tooltip as settling a row
--   3  don't count RETRIEVING_ITEM_INFO as a readable tooltip, and require the item data cached
--   4  match bind wordings as whole lines: "Warbound Cache of …" is an item NAME, and a substring
--      match hit it on line 1, settling the row as plain warbound before the real bind line
local BOUND_REPAIR_REVISION = 4
function NS:ArmBoundRepair(g)
  g = g or (NS.db and NS.db.global)
  if not g then return false end
  if g.boundRepairRevision == BOUND_REPAIR_REVISION then return false end
  g.boundRepairRevision = BOUND_REPAIR_REVISION
  g.boundRepairPending, g.boundRepairAttempts = true, nil
  if NS.State.debug and NS.Debug then
    NS.Debug("Migrate", "bound repair armed (revision %s)", tostring(BOUND_REPAIR_REVISION))
  end
  return true
end

-- Pure migration summary for the [Migrate] line.
function NS.MigrationSummary(from, to, rows)
  return ("v%s -> v%s, %s rows touched"):format(tostring(from), tostring(to), tostring(rows))
end

-- Pure [Init] session summary for the SetEnabled seam (debug-logging-§5/§8): addon name + version,
-- schema/DB version, active profile, and record count — e.g.
-- "LootHistory v1.1.0, schema v2, profile 'Default', 1423 records".
-- Guarded so it can't error before the DB is ready (db.global / GetCurrentProfile may be absent).
-- All values are plain constants/counts, so a raw tostring is secret-safe here.
function NS.InitSummary()
  local g = NS.db and NS.db.global
  local schema = (g and g.schemaVersion) or 0
  local profile = (NS.db and NS.db.GetCurrentProfile and NS.db:GetCurrentProfile()) or "?"
  local records = (g and g.history and #g.history) or 0
  return ("%s v%s, schema v%s, profile '%s', %s records"):format(
    tostring(NS.name), tostring(NS.version), tostring(schema), tostring(profile), tostring(records))
end
