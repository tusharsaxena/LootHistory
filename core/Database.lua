local _, NS = ...

-- AceDB init. Two scopes: the loot history (recorded data) and the retention that prunes it are
-- account-wide in NS.db.global, and every other setting is profile-scoped in NS.db.profile
-- (docs/schema.md, docs/profiles.md). The `true`
-- names the shared `Default` profile, so a character starts on it until the Profiles page moves it.
function NS:InitDB()
  NS.db = LibStub("AceDB-3.0"):New("LootHistoryDB", NS.defaults, true)
  -- BEFORE anything reads db.profile (savedvariables-§1): the v8->v9 step writes the stored
  -- settings into the raw `Default` profile, and AceDB merges the defaults in on that first read.
  NS:RunMigrations()   -- normalize the persisted schema before any history read
end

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

NS.Database = NS.Database or {}
local Database = NS.Database

-- How many *fruitless* passes the WARBAND repair gets before it gives up (two run per login, plus
-- one per window open). An id the client never resolves — a removed item — would otherwise keep the
-- job pending for the life of the DB.
local BOUND_REPAIR_MAX_ATTEMPTS = 10

-- Rows examined per pass. Each one costs a GetItemInfo plus a tooltip build, and a large history
-- has hundreds of candidates — enough to be felt as a hitch on the frame that opens the window.
-- Whatever the budget doesn't reach stays pending and is picked up by the next pass.
local BOUND_REPAIR_PER_PASS = 200

-- Deferred half of the v6->v7 migration: raise every under-classified row to the warbound state it
-- really has. Candidates are the parked WARBAND rows and the BOE rows — BOE because the bind type
-- lies about these items (a warbound cache reports 2/OnEquip), so a capture that trusted it filed
-- them one state too loose. Each row is re-read through Compat.ItemBindState (both signals) and
-- merged with BestBound, which only ever moves a row toward the more specific warbound state — a
-- genuine BoE reads back BOE and stays put. A row the client can't answer for at all is requested
-- and left for the next pass; the job clears once none remain, or after BOUND_REPAIR_MAX_ATTEMPTS
-- fruitless passes. Candidates need an id OR a link, so a row missing one is repaired by the other.
-- Returns fixed, pending, candidates (for the tests and the debug line).
local REPAIR_CANDIDATE = { WARBAND = true, BOE = true }

-- Re-read one candidate row and merge the answer in. Returns "fixed" when the row moved, "pending"
-- when the client couldn't answer yet, and nil when the row was settled but already correct — that
-- third case counts toward `candidates` alone, which is what lets the job clear.
local function examineRow(r)
  local state, settled = NS.Compat.ItemBindState(r.itemID or r.itemLink, r.itemLink)
  if not settled then
    -- Unsettled means the TOOLTIP wasn't readable. A bind type of BOE is not evidence the
    -- row isn't warbound (it lies for these items), so it must not end the row's retries.
    -- A link-only row has no itemID; the link names the same item, so warm the cache from it.
    NS.Item.LoadItem(r.itemID or NS.Item.ItemIDFromLink(r.itemLink))
    return "pending"
  end
  local merged = NS.Compat.BestBound(r.bound, state)
  if merged ~= r.bound then
    r.bound = merged
    return "fixed"
  end
end

-- One pass over the history: pick the candidates, spend the per-pass budget on them, and tally.
-- Returns fixed, pending, candidates.
local function scanRows(g)
  local fixed, pending, candidates, examined = 0, 0, 0, 0
  for _, r in ipairs(g.history or {}) do
    if REPAIR_CANDIDATE[r.bound] and (r.itemID or r.itemLink) then
      candidates = candidates + 1
      if examined >= BOUND_REPAIR_PER_PASS then
        pending = pending + 1     -- past the per-pass budget: not looked at, so not resolved
      else
        examined = examined + 1
        local outcome = examineRow(r)
        if outcome == "pending" then pending = pending + 1
        elseif outcome == "fixed" then fixed = fixed + 1 end
      end
    end
  end
  return fixed, pending, candidates
end

-- Pass bookkeeping: the fruitless-attempt counter, the give-up/done clear, and the debug line.
local function finishPass(g, fixed, pending, candidates)
  -- The cap counts *fruitless* passes, not passes: a run that fixed something proves the client is
  -- answering, so the job has earned its full budget again for whatever is still unresolved.
  g.boundRepairAttempts = fixed > 0 and 0 or (g.boundRepairAttempts or 0) + 1
  local attempt, outcome = g.boundRepairAttempts, "still pending"
  if pending == 0 or g.boundRepairAttempts >= BOUND_REPAIR_MAX_ATTEMPTS then
    g.boundRepairPending, g.boundRepairAttempts = nil, nil
    outcome = pending == 0 and "done" or "gave up"
  end
  -- The outcome word is the deferred job's end (debug-logging-§8, deferred work): the attempt read
  -- BEFORE the clear, so a give-up names the pass it gave up on rather than a reset 0.
  if NS.State.debug and NS.Debug then
    NS.Debug("Migrate", "bound repair: %s fixed, %s pending, %s candidates (attempt %s, %s)",
      tostring(fixed), tostring(pending), tostring(candidates), tostring(attempt), outcome)
  end
end

function Database:RepairBoundStates()
  local g = NS.db and NS.db.global
  if not (g and g.boundRepairPending) then return 0, 0, 0 end
  local fixed, pending, candidates = scanRows(g)
  finishPass(g, fixed, pending, candidates)
  -- The window can already be open when a pass lands, and it renders the bound column off these
  -- rows — repaint it rather than leave stale locks until the next open.
  if fixed > 0 and NS.bus then NS.bus:SendMessage(NS.MSG.HISTORY_CHANGED) end
  return fixed, pending, candidates
end


-- The capture-path history store (req-lh-sim §4): the simulator's session table while one runs
-- (NS.SimStores.history, core/State.lua), else the saved account-wide history. Add, Amend, History,
-- Count and Delete go through it; the live-only paths below (RepairBoundStates, Purge, PruneOld,
-- StorageStats, CountOlderThan, the migrations) name NS.db.global.history explicitly instead.
local function historyStore()
  local s = NS.SimStores
  return (s and s.history) or NS.db.global.history
end

-- Swap a rebuilt array in for whichever store historyStore() answered (Delete's rebuild-and-swap).
local function setHistoryStore(rows)
  local s = NS.SimStores
  if s and s.history then s.history = rows else NS.db.global.history = rows end
end

function Database:History()
  return historyStore()
end

--- One row of the capture-path store by index (the session store during a simulation), or nil. The
--- reputation capture's coalescing reads it to check its last row is still at that index.
function Database:HistoryRow(i)
  return historyStore()[i]
end

-- The dataset every read-path query (Query/Stats/Export, and thus the table + Insights tab)
-- resolves against. In Browser test mode this is the synthetic preview dataset published to
-- State by BrowserTable:ToggleTestMode; otherwise it is the live account-wide history. Filtering
-- is point-in-time (decided at capture) — reads never hide stored rows. During a simulation the
-- live history is the session store (historyStore).
function Database:ActiveHistory()
  return (NS.State and NS.State.testRecords) or historyStore()
end

function Database:Count()
  return #historyStore()
end

-- Per-row write hooks (timeline-ledger spec §4.3): the daily rollup (Phase 3) and any later
-- per-row accountant register here and are called SYNCHRONOUSLY for every row this module writes
-- or amends, with the quantity that changed. Synchronous on purpose: a bus message would let a
-- receiver see the row after a later amend, and the rollup's in/out cells must add each delta once.
local writeHooks = {}

function Database:OnWrite(fn)
  writeHooks[#writeHooks + 1] = fn
  return fn
end

function Database:RemoveWriteHook(fn)
  for i = #writeHooks, 1, -1 do if writeHooks[i] == fn then table.remove(writeHooks, i) end end
end

local function runWriteHooks(record, delta, isNew)
  for i = 1, #writeHooks do writeHooks[i](record, delta, isNew) end
end

-- Append a record to the history (historyStore: the session store during a simulation); run the
-- write hooks; fire RecordAdded; return its index.
function Database:Add(record)
  local history = historyStore()
  history[#history + 1] = record
  local index = #history
  runWriteHooks(record, record.quantity or 1, true)
  if NS.bus then
    NS.bus:SendMessage(NS.MSG.RECORD_ADDED, record, index)
  end
  return index
end

-- Grow an existing row in place (the Reconciler's 60 s coalescing, spec §5.5). RecordAdded is sent
-- again with the same (record, index): every receiver is a coalesced repaint, never a counter.
function Database:Amend(index, addQty)
  local r = historyStore()[index]
  if not r or not addQty or addQty == 0 then return nil end
  r.quantity = (r.quantity or 1) + addQty
  runWriteHooks(r, addQty, false)
  if NS.bus then NS.bus:SendMessage(NS.MSG.RECORD_ADDED, r, index) end
  return r
end

-- Filter an arbitrary record array by the filter spec. Fields, all optional (AND-combined).
-- source/char/itemType/zone each accept a scalar (equality) OR a set table (membership, for
-- the Browser's multi-select filters); quality accepts a number (EXACT match) or a set table.
--   quality · source · char · itemType · zone · from/to (ts, inclusive) · text (case-
--   insensitive substring on itemName) · dir · minQuality · minQualityExempt. Empty/nil filter
--   returns all.
-- `zone` matches the zone NAME, not mapID: one named zone spans many UiMapIDs (each dungeon floor
-- and sub-map carries its own), so an id-keyed filter splits a single zone into several. A record
-- with no captured name matches the empty string — the "Unknown" bucket.
-- Kept generic (not tied to the live history) so the Browser can filter its test dataset too.
--
-- QueryList is the read path's hot loop: every filter change in the Browser re-runs it over the
-- whole history. The rule the helpers below exist to respect is that NOTHING loop-invariant may
-- be re-derived per record — not a `type()` test, not a `filter.<field>` lookup, not the decision
-- that a clause is unfiltered, and not a per-clause helper call. QueryList hoists all of it into
-- locals once per call and hands the results down as arguments; the helpers only ever touch `r`
-- and those arguments. A descriptor table walked per record would put that work straight back
-- into the loop, which is what this shape is guarding against.

-- Normalize one scalar-or-set clause into a membership set, ONCE PER CALL. A set filter is used
-- as it stands; a scalar becomes a one-key set, so the per-record test is a single table lookup —
-- no `type()`, no branch on which form the clause took, and no nested helper call. An unfiltered
-- clause stays nil, so the loop skips it on one local test; the falsy filter values master also
-- read as unfiltered (`false`) still do.
-- The table built here is per QUERY, never per record: QueryList runs once per filter change and
-- then walks the whole history.
local function membershipSet(want)
  if not want then return nil end
  if type(want) == "table" then return want end
  return { [want] = true }
end

-- A numeric quality matches that quality exactly; a set table matches any listed quality
-- (multi-select). Anything else (e.g. a stray "all" sentinel) is ignored so it can never
-- crash the comparison and take the window with it.
-- The two forms differ on a record with no quality: the exact form reads it as 0, the set form
-- looks the raw nil up and misses. That asymmetry is the shipped behavior — do not "unify" it.
local function matchQuality(r, qSet, qExact)
  if qSet then return qSet[r.quality] end
  if qExact then return (r.quality or 0) == qExact end
  return true
end

-- The clauses that accept a scalar (equality) OR a set table (membership), in the order they were
-- tested when each was written out by hand. Every argument arrives as a membership set (or nil for
-- an unfiltered clause), so a clause costs one local test and at most one lookup — no nested call.
-- `zone` is the only one with a default: a record with no captured name matches "" — the
-- "Unknown" bucket. The Character clause matches the row's HOLDER (Util.RowHolder, inlined: a
-- legacy row's holder is its char), so the Warband half of a holder move answers to the Warband
-- and the character's half to the character (timeline-ledger Phase 7).
local function matchScalarOrSet(r, srcSet, chrSet, itypeSet, isubSet, zoneSet)
  if srcSet and not srcSet[r.source] then return false end
  if chrSet and not chrSet[r.holder or r.char] then return false end
  if itypeSet and not itypeSet[r.itemType] then return false end
  if isubSet and not isubSet[r.itemSubType] then return false end
  if zoneSet and not zoneSet[r.zone or ""] then return false end
  return true
end

-- The clauses with no scalar form: bound is set-only (a non-table bound filter is ignored), the
-- ts window is inclusive on both ends, and `text` arrives already lowered — once per call, never
-- per record.
local function matchRange(r, boundSet, from, to, text)
  -- "NONE" (a persisted savedView.bound key) is the unbound sentinel here; Stats uses "UNBOUND".
  if boundSet and not boundSet[r.bound or "NONE"] then return false end
  if from and (r.ts or 0) < from then return false end
  if to and (r.ts or 0) > to then return false end
  if text then
    local name = r.itemName and r.itemName:lower() or ""
    if not name:find(text, 1, true) then return false end
  end
  return true
end

-- The ledger clauses (timeline-ledger spec §7): direction (a legacy row has no `dir` and is a gain)
-- and the default view's min-quality floor, which applies to ITEM rows only — currency never had
-- the quality gate, gold has no quality, and an APPEARANCE row (which carries its source's itemID)
-- is not item loot (rep-appearance spec A7) — and never to a whitelisted id. A row with no `kind`
-- is a legacy item row.
local function underFloor(r, minQ, exempt)
  local kind = r.kind
  if kind ~= nil and kind ~= "ITEM" then return false end
  return (r.quality or 0) < minQ and not (exempt and exempt[r.itemID])
end

local function matchLedger(r, dirSet, minQ, exempt)
  if dirSet and not dirSet[r.dir or "IN"] then return false end
  if minQ and r.itemID ~= nil and underFloor(r, minQ, exempt) then return false end
  return true
end

-- Compile a filter into a query plan, ONCE PER CALL. Every clause is normalized to the exact form
-- the loop wants — a membership set, a number, or nil for unfiltered — and each of the three groups
-- carries a flag saying whether anything in it is filtered at all, so an unfiltered group costs one
-- local test per record instead of a call.
--
-- This is where the "nothing loop-invariant may be re-derived per record" rule is ENFORCED rather
-- than merely observed: a derivation that lives in this function cannot be per record, because this
-- function does not see a record. QueryList below is then only the loop.
--
-- The `any*` flags stay plain `or` chains here rather than going through a helper. A three-line
-- `anyFiltered(a, b, c, d, e)` returning `a or b or c or d or e` would move eight decisions out of
-- whatever function held it and buy nothing at runtime — it is called three times per query, not
-- per record. Complexity moved is not complexity removed (performance-§11, anti-pattern #52).
--
-- The type-gated clauses DO go through one: clauseOfType answers the clause when it has the form
-- the loop reads and nil otherwise, so a clause of the wrong type (a stray "all" sentinel, a
-- string quality) is unfiltered. That is one rule applied to five clauses, not five decisions.
local function clauseOfType(v, t)
  if type(v) == t then return v end
  return nil
end

local function compileFilter(filter)
  local q = filter.quality
  local p = {
    qSet     = clauseOfType(q, "table"),
    qExact   = clauseOfType(q, "number"),
    srcSet   = membershipSet(filter.source),
    chrSet   = membershipSet(filter.char),
    itypeSet = membershipSet(filter.itemType),
    isubSet  = membershipSet(filter.itemSubType),
    zoneSet  = membershipSet(filter.zone),
    boundSet = clauseOfType(filter.bound, "table"),
    from     = filter.from,
    to       = filter.to,
    text     = filter.text and filter.text:lower(),
    dirSet   = membershipSet(filter.dir),
    minQ     = clauseOfType(filter.minQuality, "number"),
    minQEx   = clauseOfType(filter.minQualityExempt, "table"),
  }
  p.anyQ      = p.qSet or p.qExact
  p.anyScalar = p.srcSet or p.chrSet or p.itypeSet or p.isubSet or p.zoneSet
  p.anyRange  = p.boundSet or p.from or p.to or p.text
  p.anyLedger = p.dirSet or p.minQ
  return p
end

function Database:QueryList(records, filter)
  local p = compileFilter(filter or {})

  -- Hoist the plan into locals BEFORE the loop. These are plain assignments carrying no decisions,
  -- so they cost nothing in complexity — and they keep every per-record read an upvalue read rather
  -- than a hash lookup on `p`. Measured over the whole history that is worth 20-40% on a filtered
  -- query; reading `p.anyScalar` per record instead was the one shape that made this loop slower
  -- than the flat version it replaced.
  local anyQ, anyScalar, anyRange = p.anyQ, p.anyScalar, p.anyRange
  local qSet, qExact = p.qSet, p.qExact
  local srcSet, chrSet, itypeSet, isubSet, zoneSet = p.srcSet, p.chrSet, p.itypeSet, p.isubSet, p.zoneSet
  local boundSet, from, to, text = p.boundSet, p.from, p.to, p.text
  local anyLedger, dirSet, minQ, minQEx = p.anyLedger, p.dirSet, p.minQ, p.minQEx

  local out = {}
  for _, r in ipairs(records) do
    if (not anyQ or matchQuality(r, qSet, qExact))
        and (not anyScalar or matchScalarOrSet(r, srcSet, chrSet, itypeSet, isubSet, zoneSet))
        and (not anyRange or matchRange(r, boundSet, from, to, text))
        and (not anyLedger or matchLedger(r, dirSet, minQ, minQEx)) then
      out[#out + 1] = r
    end
  end
  return out
end

-- Query the active dataset (live history, or the test dataset in Browser test mode).
function Database:Query(filter)
  return self:QueryList(self:ActiveHistory(), filter)
end

-- Plain, metatable-free copy of the (optionally filtered) history, nested auctionPrice/sourceDetail
-- deep-copied so an export never aliases a live row: the v2 export contract (docs/schema.md). Field
-- shape is stable except for schema bumps (v4 dropped the retired `sourceName`).
function Database:Export(filter)
  local out = {}
  for _, r in ipairs(self:Query(filter or {})) do
    out[#out + 1] = {
      ts = r.ts, char = r.char, classFile = r.classFile, itemID = r.itemID, currencyID = r.currencyID, itemLink = r.itemLink,
      itemName = r.itemName, quality = r.quality, itemLevel = r.itemLevel, bound = r.bound,
      vendorPrice = r.vendorPrice, auctionPrice = r.auctionPrice and NS.Util.DeepCopy(r.auctionPrice),
      itemType = r.itemType, itemSubType = r.itemSubType,
      quantity = r.quantity,
      source = r.source or "OTHER", sourceDetail = r.sourceDetail and NS.Util.DeepCopy(r.sourceDetail),
      zone = r.zone, mapID = r.mapID, subzone = r.subzone, confidence = r.confidence,
      dir = NS.Util.RowDir(r), kind = NS.Util.RowKind(r), holder = NS.Util.RowHolder(r),
      from = r.from, to = r.to, claimed = r.claimed,
      -- Reputation and appearance fields (rep-appearance spec §2), nil on every other kind.
      factionID = r.factionID, repType = r.repType, rank = r.rank, standing = r.standing,
      accountWide = r.accountWide, sourceID = r.sourceID, appearanceID = r.appearanceID,
      newLook = r.newLook,
    }
  end
  return out
end

-- The keystone breakdown (byKeystone) only where the keystone is a feature (C.FEATURE.mythicPlus,
-- clients-§4; ruling R2): on WoW Forever Stats answers no byKeystone at all.
local MYTHIC_PLUS = NS.Constants.FEATURE.mythicPlus

-- Nested-table increment used by the per-character category matrices.
local function bump(matrix, k1, k2, amt)
  if k1 == nil or k2 == nil then return end
  local m = matrix[k1]; if not m then m = {}; matrix[k1] = m end
  m[k2] = (m[k2] or 0) + amt
end

-- One bucket set for a single Stats() pass. Every field below is written by exactly one of the
-- accumulate* helpers that follow, which is the property that lets them be read independently:
-- adding a breakdown means one field here and one line in its helper, not a longer loop body.
local function newAccumulator()
  return {
    bySource = {}, byQuality = {}, byDay = {}, byZone = {}, byItem = {},
    valueBySource = {}, valueByDay = {}, valueByZone = {},
    byChar = {}, byType = {}, byBound = {}, byHour = {}, byWeekday = {},
    byKeystone = MYTHIC_PLUS and {} or nil, byConfidence = {},
    -- Per-character × category matrices (feed the "… by Character" stacked companion charts). Each
    -- mirrors its parent aggregation's guards; { [charKey] = { [categoryKey] = magnitude } }.
    charBySource = {}, charValueBySource = {}, charByQuality = {},
    charByType = {}, charByBound = {},
    byCurrency = {}, currencySourceMatrix = {}, currencyByChar = {},
    currencyByDay = {}, currencyCharMatrix = {}, currencyBySource = {},
    distinctItems = 0, distinctChars = 0,
    currencyDistinct = 0, currencyEvents = 0,
    totalValue = 0, totalQuantity = 0, epicPlus = 0,
    firstTs = nil, lastTs = nil,
    bestDrop = nil, richestDrop = nil, biggestHaul = nil,
    -- accumulateTime's per-pass memo: floor(ts / 900) -> { day, hour, wday }. Scratch, not output.
    timeMemo = {},
  }
end

-- The ledger half of a Stats pass (timeline-ledger spec §6). Every row lands here; only gains of
-- items and currency also feed the legacy breakdowns, so their meaning does not change.
local function newLedger()
  return {
    gainedCount = 0, lostCount = 0, movedCount = 0, gainedValue = 0, lostValue = 0,
    reasonIn = {}, reasonOut = {}, valueReasonIn = {}, valueReasonOut = {},
    charIn = {}, charOut = {}, kindIn = {}, kindOut = {}, goldIn = 0, goldOut = 0,
    preLedgerRows = 0,
  }
end

-- The progress half of a Stats pass (rep-appearance spec §6.1): reputation sums its quantity per
-- direction, overall and per faction name; appearances count collected (IN) and removed (OUT)
-- sources, the IN rows that were a new look, and the IN rows per character. Neither kind feeds the
-- legacy breakdowns, and both still reach the ledger's kindIn / kindOut through accumulateLedger.
local function newProgress()
  return {
    reputation = { rows = 0, gained = 0, lost = 0, byFaction = {} },
    appearances = { collected = 0, removed = 0, newLooks = 0, byChar = {} },
  }
end

local function accumulateReputation(R, r, dir, qty)
  R.rows = R.rows + 1
  local name = r.itemName or ("faction " .. tostring(r.factionID))
  local f = R.byFaction[name]
  if not f then f = { i = 0, o = 0 }; R.byFaction[name] = f end
  if dir == "OUT" then
    R.lost, f.o = R.lost + qty, f.o + qty
  else
    R.gained, f.i = R.gained + qty, f.i + qty
  end
end

local function accumulateAppearance(Ap, r, dir)
  if dir == "OUT" then Ap.removed = Ap.removed + 1; return end
  Ap.collected = Ap.collected + 1
  if r.newLook then Ap.newLooks = Ap.newLooks + 1 end
  local ch = r.char
  if ch then Ap.byChar[ch] = (Ap.byChar[ch] or 0) + 1 end
end

local function accumulateProgress(P, r, kind, dir, qty)
  if kind == "REPUTATION" then
    accumulateReputation(P.reputation, r, dir, qty)
  elseif kind == "APPEARANCE" then
    accumulateAppearance(P.appearances, r, dir)
  end
end

-- One side's breakdowns (the In or the Out maps) for a single gain or loss: count and value by
-- reason, value by holder (a row with none lands on no character), count by kind.
local function tallySide(reasons, values, chars, kinds, src, ch, kind, v)
  reasons[src] = (reasons[src] or 0) + 1
  values[src] = (values[src] or 0) + v
  if ch then chars[ch] = (chars[ch] or 0) + v end
  kinds[kind] = (kinds[kind] or 0) + 1
end

local function accumulateLedger(L, dir, kind, qty, value, src, ch)
  if dir == "MOVE" then L.movedCount = L.movedCount + 1; return end
  local isGold = kind == "GOLD"
  local v = isGold and qty or value
  if dir ~= "OUT" then
    L.gainedCount, L.gainedValue = L.gainedCount + 1, L.gainedValue + v
    if isGold then L.goldIn = L.goldIn + qty end
    tallySide(L.reasonIn, L.valueReasonIn, L.charIn, L.kindIn, src, ch, kind, v)
  else
    L.lostCount, L.lostValue = L.lostCount + 1, L.lostValue + v
    if isGold then L.goldOut = L.goldOut + qty end
    tallySide(L.reasonOut, L.valueReasonOut, L.charOut, L.kindOut, src, ch, kind, v)
  end
end

-- Highlights: best gear (max itemLevel, ties → higher quality) + richest single drop. Ties keep the
-- record seen first, so these track the caller's record order.
local function accumulateHighlights(A, r, value)
  local ilvl = r.itemLevel or 0
  if ilvl > 0 and (not A.bestDrop or ilvl > A.bestDrop.itemLevel
      or (ilvl == A.bestDrop.itemLevel and (r.quality or 0) > (A.bestDrop.quality or 0))) then
    A.bestDrop = { itemName = r.itemName, quality = r.quality, itemLevel = ilvl, itemLink = r.itemLink }
  end
  if value > 0 and (not A.richestDrop or value > A.richestDrop.value) then
    A.richestDrop = { itemName = r.itemName, quality = r.quality, value = value, itemLink = r.itemLink }
  end
end

-- One item's contribution to the byItem roll-up, which is also where distinctItems is counted.
local function accumulateItemEntry(A, r, value)
  local id = r.itemID
  if id == nil then return end
  local e = A.byItem[id]
  if e then
    e.count = e.count + 1
    e.value = e.value + value
  else
    A.byItem[id] = { itemID = id, itemName = r.itemName, quality = r.quality,
                     count = 1, value = value }
    A.distinctItems = A.distinctItems + 1
  end
end

-- Item-attribute breakdowns and their per-character companions. Items only: currency has its own
-- CURRENCY section, so counting it here would make per-character totals disagree with the item
-- attribute companions (Bound/Quality/Type by Character).
local function accumulateItem(A, r, ch, src, value)
  A.bySource[src] = (A.bySource[src] or 0) + 1
  A.valueBySource[src] = (A.valueBySource[src] or 0) + value
  bump(A.charBySource, ch, src, 1)
  bump(A.charValueBySource, ch, src, value)

  local q = r.quality or 0
  A.byQuality[q] = (A.byQuality[q] or 0) + 1
  bump(A.charByQuality, ch, q, 1)
  if q >= 4 then A.epicPlus = A.epicPlus + 1 end

  local ty = r.itemType
  if ty and ty ~= "" then A.byType[ty] = (A.byType[ty] or 0) + 1; bump(A.charByType, ch, ty, 1) end

  -- "UNBOUND" keys the Analytics/BrowserTable styling; matchRange's filter uses "NONE" instead.
  local bk = r.bound or "UNBOUND"
  A.byBound[bk] = (A.byBound[bk] or 0) + 1
  bump(A.charByBound, ch, bk, 1)

  accumulateItemEntry(A, r, value)
  accumulateHighlights(A, r, value)
end

-- Day / hour / weekday buckets and the first-last timestamp span. Records with no ts contribute
-- to every other breakdown but not to these.
--
-- date() is memoized per 900 s bucket of ts for the length of one Stats pass (A.timeMemo). Every
-- real timezone offset is a multiple of 15 minutes, so a 900 s bucket never straddles a local
-- day or hour, and records in one bucket share day, hour and weekday. Measured over 50,000
-- records, the two unmemoized date() calls were the bulk of a Stats pass.
local function timeBucket(A, ts)
  local b = math.floor(ts / 900)
  local m = A.timeMemo[b]
  if not m then
    local d = date("*t", ts)
    m = { day = string.format("%04d-%02d-%02d", d.year, d.month, d.day), hour = d.hour,
          wday = d.wday - 1 }  -- Lua wday 1=Sun → key 0=Sun
    A.timeMemo[b] = m
  end
  return m
end

local function accumulateTime(A, r, value)
  if not r.ts then return end
  local m = timeBucket(A, r.ts)
  local day = m.day
  A.byDay[day] = (A.byDay[day] or 0) + 1
  A.valueByDay[day] = (A.valueByDay[day] or 0) + value
  A.byHour[m.hour] = (A.byHour[m.hour] or 0) + 1
  A.byWeekday[m.wday] = (A.byWeekday[m.wday] or 0) + 1
  if not A.firstTs or r.ts < A.firstTs then A.firstTs = r.ts end
  if not A.lastTs or r.ts > A.lastTs then A.lastTs = r.ts end
end

-- Zone, confidence and keystone level — the breakdowns that count items and currency alike.
local function accumulateProvenance(A, r, value)
  -- "" (what NS.Zone answers with no zone text yet) buckets with nil, matching the Zone
  -- filter's single Unknown option — otherwise a blank-labeled row sits beside Unknown.
  local zone = (r.zone ~= nil and r.zone ~= "" and r.zone) or "Unknown"
  A.byZone[zone] = (A.byZone[zone] or 0) + 1
  A.valueByZone[zone] = (A.valueByZone[zone] or 0) + value

  local conf = r.confidence or "INFERRED"
  A.byConfidence[conf] = (A.byConfidence[conf] or 0) + 1

  local kl = MYTHIC_PLUS and r.sourceDetail and r.sourceDetail.keystoneLevel
  if kl then A.byKeystone[kl] = (A.byKeystone[kl] or 0) + 1 end
end

-- Register every character (for the class-color lookup + the "characters" KPI), but count and
-- value only their items — "Loot by character" is items-only so it tallies with the item charts.
local function accumulateChar(A, r, ch, isCurrency, value)
  if not ch then return end
  local ce = A.byChar[ch]
  if not ce then
    ce = { char = ch, classFile = r.classFile, count = 0, value = 0 }
    A.byChar[ch] = ce
    A.distinctChars = A.distinctChars + 1
  end
  if not isCurrency then
    ce.count = ce.count + 1
    ce.value = ce.value + value
  end
end

-- The CURRENCY section's own buckets, keyed by currency name rather than itemID.
local function accumulateCurrency(A, r, src, qty)
  A.currencyEvents = A.currencyEvents + 1
  local cname = r.itemName or ("currency " .. tostring(r.currencyID))
  if A.byCurrency[cname] == nil then A.currencyDistinct = A.currencyDistinct + 1 end
  A.byCurrency[cname] = (A.byCurrency[cname] or 0) + qty

  local m = A.currencySourceMatrix[cname]
  if not m then m = {}; A.currencySourceMatrix[cname] = m end
  m[src] = (m[src] or 0) + qty

  A.currencyBySource[src] = (A.currencyBySource[src] or 0) + qty

  if r.char then
    local cc = A.currencyByChar[r.char]
    if cc then cc.quantity = cc.quantity + qty
    else A.currencyByChar[r.char] = { char = r.char, classFile = r.classFile, quantity = qty } end
    bump(A.currencyCharMatrix, r.char, cname, qty)
  end

  if r.ts then
    local cday = date("%Y-%m-%d", r.ts)
    A.currencyByDay[cday] = (A.currencyByDay[cday] or 0) + qty
  end

  if not A.biggestHaul or qty > A.biggestHaul.quantity then
    A.biggestHaul = { name = cname, quantity = qty }
  end
end

-- One record's ledger facts, with the legacy defaults of NS.Util.RowDir/RowKind inlined so the
-- read path makes one local call per record rather than one per field: quantity (1), direction (a
-- gain), kind (CURRENCY for a row with only a currencyID, else ITEM) and source (OTHER). `src` is
-- read for the currency charts too, which is why it is resolved here rather than in the ledger.
-- A currency row carries no vendor/auction price, so its value was always 0; gold is valued in
-- copper by accumulateLedger, never here.
local function rowFacts(r)
  local qty = r.quantity or 1
  local kind = r.kind or ((r.itemID == nil and r.currencyID ~= nil) and "CURRENCY" or "ITEM")
  local value = (kind == "ITEM") and (NS.Util.RecordValue(r) or 0) * qty or 0
  return qty, r.dir or "IN", kind, value, r.source or "OTHER"
end

-- One loot record (a gain of an item or currency that is not half of a holder move) into the
-- legacy breakdowns: the totals, its item or currency group, then time, provenance and character.
local function accumulateLoot(A, r, ch, src, qty, value, isCurrency)
  A.totalValue = A.totalValue + value
  A.totalQuantity = A.totalQuantity + qty
  if isCurrency then
    accumulateCurrency(A, r, src, qty)
  else
    accumulateItem(A, r, ch, src, value)
  end
  accumulateTime(A, r, value)
  accumulateProvenance(A, r, value)
  accumulateChar(A, r, ch, isCurrency, value)
end

-- The orderings and day rollup derived from the buckets once the pass is done.
local function derive(A)
  local topZones = {}
  for zone, count in pairs(A.byZone) do
    topZones[#topZones + 1] = { zone = zone, count = count, value = A.valueByZone[zone] or 0 }
  end
  table.sort(topZones, function(a, b)
    if a.count ~= b.count then return a.count > b.count end
    return a.zone < b.zone
  end)

  -- topItems and topItemsByValue share the same entry tables (from byItem) — two orderings.
  local topItems, topItemsByValue = {}, {}
  for _, e in pairs(A.byItem) do
    topItems[#topItems + 1] = e
    topItemsByValue[#topItemsByValue + 1] = e
  end
  table.sort(topItems, function(a, b)
    if a.count ~= b.count then return a.count > b.count end
    if (a.quality or 0) ~= (b.quality or 0) then return (a.quality or 0) > (b.quality or 0) end
    return (a.itemID or 0) < (b.itemID or 0)
  end)
  table.sort(topItemsByValue, function(a, b)
    if a.value ~= b.value then return a.value > b.value end
    if a.count ~= b.count then return a.count > b.count end
    return (a.itemID or 0) < (b.itemID or 0)
  end)

  local activeDays, busiestDay = 0, nil
  for day, count in pairs(A.byDay) do
    activeDays = activeDays + 1
    if not busiestDay or count > busiestDay.count then busiestDay = { day = day, count = count } end
  end

  return topZones, topItems, topItemsByValue, activeDays, busiestDay
end

-- Aggregate the (optionally filtered) history in one O(n) pass. Returns count maps, value maps,
-- per-character/type/bound/time breakdowns, pre-sorted top lists, and totals/highlights — the
-- struct all Insights widgets consume (see docs/browser.md). "Value" is the derived value: (auctionPrice or vendorPrice) × quantity
-- (captured at loot time). New fields are additive.
--
-- The per-record work lives in the accumulate* helpers above, one per breakdown group. The single
-- pass is deliberate and load-bearing (docs/browser.md); the helpers split the *body*, not the pass.
function Database:Stats(filter)
  local records = self:Query(filter or {})
  local A = newAccumulator()
  local L = newLedger()
  local P = newProgress()
  local since = NS.db and NS.db.global and NS.db.global.ledgerSince
  local loot = 0
  local HOLDER_MOVE_REASON = NS.Ledger.HOLDER_MOVE_REASON

  for _, r in ipairs(records) do
    local qty, dir, kind, value, src = rowFacts(r)
    local ch = r.char
    -- The ledger's by-character chart reads the HOLDER (inline Util.RowHolder), as the History
    -- Character column does, so each half of a holder move lands on its own holder.
    accumulateLedger(L, dir, kind, qty, value, src, r.holder or ch)
    if since and r.ts and r.ts < since then L.preLedgerRows = L.preLedgerRows + 1 end
    accumulateProgress(P, r, kind, dir, qty)

    -- Only gains of items and currency feed the legacy breakdowns, so a pre-ledger history
    -- produces the numbers it always did. The IN half of a holder move is not loot: it is written
    -- by the sender (char = the depositor), and these gains-only charts have no OUT to offset it.
    -- Reputation and appearance rows are progress, not loot: they feed only P and the ledger.
    if dir == "IN" and (kind == "ITEM" or kind == "CURRENCY") and not HOLDER_MOVE_REASON[src] then
      loot = loot + 1
      accumulateLoot(A, r, ch, src, qty, value, kind == "CURRENCY")
    end
  end
  L.netValue = L.gainedValue - L.lostValue
  L.netCount = L.gainedCount - L.lostCount

  local topZones, topItems, topItemsByValue, activeDays, busiestDay = derive(A)

  return {
    bySource = A.bySource, byQuality = A.byQuality, byDay = A.byDay,
    byZone = A.byZone, byItem = A.byItem, topZones = topZones,
    topItems = topItems, topItemsByValue = topItemsByValue,
    valueBySource = A.valueBySource, valueByDay = A.valueByDay, valueByZone = A.valueByZone,
    byChar = A.byChar, byType = A.byType, byBound = A.byBound,
    byHour = A.byHour, byWeekday = A.byWeekday, byKeystone = A.byKeystone,
    byConfidence = A.byConfidence,
    charBySource = A.charBySource, charValueBySource = A.charValueBySource,
    charByQuality = A.charByQuality,
    charByType = A.charByType, charByBound = A.charByBound,
    byCurrency = A.byCurrency, currencySourceMatrix = A.currencySourceMatrix,
    currencyByChar = A.currencyByChar, currencyByDay = A.currencyByDay,
    currencyCharMatrix = A.currencyCharMatrix,
    currencyBySource = A.currencyBySource,
    currencyTotals = { distinct = A.currencyDistinct, events = A.currencyEvents,
                       biggestHaul = A.biggestHaul },
    ledger = L,
    reputation = P.reputation, appearances = P.appearances,
    totals = {
      records = loot, distinctItems = A.distinctItems, distinctChars = A.distinctChars,
      firstTs = A.firstTs, lastTs = A.lastTs,
      totalValue = A.totalValue, totalQuantity = A.totalQuantity,
      activeDays = activeDays, busiestDay = busiestDay,
      epicPlus = A.epicPlus, bestDrop = A.bestDrop, richestDrop = A.richestDrop,
    },
  }
end

local function fireHistoryChanged()
  if NS.bus then NS.bus:SendMessage(NS.MSG.HISTORY_CHANGED) end
end

-- Public HistoryChanged emitter for non-Database owners of a visible-history change (the
-- blacklist/whitelist lists in NS.Filters call this after mutating the profile). Keeps Database the
-- single sending module for this message (message-bus's one-sender-per-message invariant).
function Database:FireHistoryChanged()
  fireHistoryChanged()
end

-- Delete every record of historyStore() for which pred(record) is true. Rebuild-and-swap (no holes).
-- Returns the number removed; fires HistoryChanged.
function Database:Delete(pred)
  local history = historyStore()
  local kept, removed = {}, 0
  for _, r in ipairs(history) do
    if pred(r) then
      removed = removed + 1
    else
      kept[#kept + 1] = r
    end
  end
  setHistoryStore(kept)
  fireHistoryChanged()
  if NS.State.debug and NS.Debug then
    NS.Debug("Data", "delete removed %s rows", tostring(removed))
  end
  return removed
end

-- Wipe all history (the /lh purge command). Fires HistoryChanged. Returns the count removed.
function Database:Purge()
  local removed = #NS.db.global.history
  NS.db.global.history = {}
  -- An emptied history leaves nothing pre-ledger for the reset recommendation to offer to delete,
  -- so a purge answers it: without this, loot recorded after `/lh purge` would re-arm the popup.
  NS.db.global.resetPromptPending = nil
  fireHistoryChanged()
  if NS.State.debug and NS.Debug then
    NS.Debug("Data", "purge-all removed %s rows", tostring(removed))
  end
  return removed
end

-- Rough per-record byte cost as written to the SavedVariables .lua file. WoW gives addons
-- no way to read the real on-disk file size, so we estimate: a fixed overhead covering the
-- record's key names, table syntax, and numeric fields, plus the length of each string field.
local RECORD_OVERHEAD = 256
local function strLen(s)
  return type(s) == "string" and #s or 0
end

-- Summed inline, and deliberately not by walking a literal { r.itemLink, ... } array: ipairs
-- stops at the first nil, and a currency record has no itemLink at all (modules/Collector.lua),
-- so that walk ended before its first iteration and charged the row nothing but the overhead.
-- Any record missing a zone truncated the same way. Summing the seven fields by name also drops
-- the per-record table the array constructor allocated on every row of every StorageStats pass.
local function estimateRecordBytes(r)
  return RECORD_OVERHEAD
    + strLen(r.itemLink) + strLen(r.itemName)
    + strLen(r.zone) + strLen(r.subzone) + strLen(r.char)
    + strLen(r.itemType) + strLen(r.itemSubType)
end

-- Storage summary for the settings panel: record count, span in days since the earliest
-- record, and an ESTIMATED SavedVariables byte size (see estimateRecordBytes), plus the farm
-- sessions' count and estimate (#39, NS.Farm:StorageStats; the saved store, never a simulation's).
-- `now` is injectable for tests; it defaults to time().
function Database:StorageStats(now)
  local history = NS.db.global.history
  local firstTs, bytes = nil, 0
  for _, r in ipairs(history) do
    if r.ts and (not firstTs or r.ts < firstTs) then firstTs = r.ts end
    bytes = bytes + estimateRecordBytes(r)
  end
  local days = 0
  if firstTs then
    now = now or time()
    days = math.max(1, math.ceil((now - firstTs) / 86400))
  end
  local farm = NS.Farm and NS.Farm.StorageStats and NS.Farm:StorageStats()
  return { count = #history, days = days, bytes = bytes,
           farmSessions = farm and farm.sessions or 0, farmBytes = farm and farm.bytes or 0 }
end

-- How many records a retention of `days` would drop, WITHOUT dropping them: what the
-- "Keep history for" confirm names before anything is deleted (settings/Schema.lua,
-- S:OnRetentionChanged). 0 for nil or 0 days ("Always"). Allocation-free: one counted pass.
function Database:CountOlderThan(days)
  if not days or days == 0 then return 0 end
  local cutoff = time() - days * 86400
  local history = NS.db.global.history
  local n = 0
  for i = 1, #history do
    if (history[i].ts or 0) < cutoff then n = n + 1 end
  end
  return n
end

-- Retention cleanup. Drops records older than the account-wide `global.retentionDays` (0 ==
-- Never). The setting and the history it prunes are both account-wide (D6), so which profile is
-- active never changes what a prune deletes.
-- Rebuild-and-swap avoids O(n^2) shifting and array holes. Fires HistoryChanged when it removes
-- rows; a prune that removes nothing leaves the store untouched and fires nothing (the login
-- prune over a fresh history must not make the Browser rebuild).
function Database:PruneOld()
  local days = NS.db.global.retentionDays
  if not days or days == 0 then
    -- The no-op names its reason (debug-logging-§8): "old rows were not pruned" is answered here.
    if NS.State.debug and NS.Debug then NS.Debug("Prune", "skipped: retention is Always") end
    return 0
  end
  local cutoff = time() - days * 86400
  local history = NS.db.global.history
  local kept = {}
  for _, r in ipairs(history) do
    if (r.ts or 0) >= cutoff then kept[#kept + 1] = r end
  end
  local removed = #history - #kept
  if removed > 0 then
    NS.db.global.history = kept
    fireHistoryChanged()
  end
  if NS.State.debug and NS.Debug then
    NS.Debug("Prune", "retention %sd: removed %s rows", tostring(days), tostring(removed))
  end
  return removed
end
