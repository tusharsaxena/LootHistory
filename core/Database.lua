local _, NS = ...

-- AceDB init. Two scopes: the loot history (recorded data) and the retention that prunes it are
-- account-wide in NS.db.global, and every other setting is profile-scoped in NS.db.profile
-- (docs/schema.md, docs/profiles.md). The `true`
-- names the shared `Default` profile, so a character starts on it until the Profiles page moves it.
function NS:InitDB()
  NS.db = LibStub("AceDB-3.0"):New("LootHistoryDB", NS.defaults, true)
  -- BEFORE anything reads db.profile (savedvariables-§1): the v8->v9 step writes the stored
  -- settings into the raw `Default` profile, and AceDB merges the defaults in on that first read.
  NS:RunMigrations()   -- normalize the persisted schema before any history read (core/DatabaseMigrations.lua)
  NS.Util.ResolveFormats()   -- the profile's date and clock forms, before anything is drawn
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

-- THE REVISIONS (PL-R-LootHistory). The browser's caches (the History display list, the footer
-- count, the storage estimate, the option sets, the Insights totals) are keyed by them, so a cache
-- built before a change is never served after it. `rev` moves on EVERY write this module makes or
-- sends word of: a row added or amended, deleted, pruned or purged, a bound repair, a blacklist or
-- whitelist edit (FireHistoryChanged). `baseRev` moves on every write that changes rows already
-- there (a delete, a prune, a purge, a repair, a list edit), `amendRev` on an amend (a row's quantity
-- grew), and neither on an append, so a cache built over a store's first N rows can take rows N+1..
-- on as they come while the ones it reads hold: the storage estimate and the option sets read no
-- quantity, so an amend costs them nothing. A swapped store (test mode, a simulation, a
-- rebuild-and-swap) is a different table, which every key carries too.
local rev, baseRev, amendRev = 0, 0, 0
local function bumpAppend() rev = rev + 1 end
local function bumpAmend() rev, amendRev = rev + 1, amendRev + 1 end
local function bumpBase() rev, baseRev = rev + 1, baseRev + 1 end

--- The revisions: (rev, baseRev, amendRev). See THE REVISIONS above.
function Database:Rev() return rev, baseRev, amendRev end

function Database:RepairBoundStates()
  local g = NS.db and NS.db.global
  if not (g and g.boundRepairPending) then return 0, 0, 0 end
  local fixed, pending, candidates = scanRows(g)
  finishPass(g, fixed, pending, candidates)
  if fixed > 0 then bumpBase() end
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
  bumpAppend()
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
  bumpAmend()
  runWriteHooks(r, addQty, false)
  if NS.bus then NS.bus:SendMessage(NS.MSG.RECORD_ADDED, r, index) end
  return r
end

-- Filter an arbitrary record array by the filter spec. Fields, all optional (AND-combined).
-- source/char/itemType/zone each accept a scalar (equality) OR a set table (membership, for
-- the Browser's multi-select filters); quality accepts a number (EXACT match) or a set table.
--   quality · source · char · itemType · zone · from/to (ts, inclusive) · text (case-
--   insensitive substring on itemName) · dir · minQuality · minQualityExempt · noGold (gold rows
--   left out: History and Insights: History, #60). Empty/nil filter returns all.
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

local function matchLedger(r, dirSet, minQ, exempt, noGold)
  if noGold and r.kind == "GOLD" then return false end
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

-- The char clause. The Timeline's Account pick is everyone, so it narrows no rows (its footer counts
-- them), whoever is picked beside it.
local function charSet(char)
  if char and char[NS.Constants.ACCOUNT_TOTAL] then return nil end
  return membershipSet(char)
end

local function compileFilter(filter)
  local q = filter.quality
  local p = {
    qSet     = clauseOfType(q, "table"),
    qExact   = clauseOfType(q, "number"),
    srcSet   = membershipSet(filter.source),
    chrSet   = charSet(filter.char),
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
    noGold   = filter.noGold == true or nil,   -- History and Insights: History leave gold rows out (#60)
  }
  p.anyQ      = p.qSet or p.qExact
  p.anyScalar = p.srcSet or p.chrSet or p.itypeSet or p.isubSet or p.zoneSet
  p.anyRange  = p.boundSet or p.from or p.to or p.text
  p.anyLedger = p.dirSet or p.minQ or p.noGold
  return p
end

-- walkList's range (records[first..last], all of them by default) and the slot in `out` its first
-- match goes after (0 with no `out`).
local function walkBounds(records, out, first, last)
  return first or 1, last or #records, out and #out or 0
end

-- One walk for QueryList, CountList and QueryRange: each matching record of records[first..last]
-- (all of them by default) is appended to `out` when there is one, and the matches are counted
-- either way, so a count allocates nothing.
local function walkList(records, filter, out, first, last)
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
  local anyLedger, dirSet, minQ, minQEx, noGold = p.anyLedger, p.dirSet, p.minQ, p.minQEx, p.noGold

  local lo, hi, base = walkBounds(records, out, first, last)
  local n = 0
  for i = lo, hi do
    local r = records[i]
    if (not anyQ or matchQuality(r, qSet, qExact))
        and (not anyScalar or matchScalarOrSet(r, srcSet, chrSet, itypeSet, isubSet, zoneSet))
        and (not anyRange or matchRange(r, boundSet, from, to, text))
        and (not anyLedger or matchLedger(r, dirSet, minQ, minQEx, noGold)) then
      n = n + 1
      if out then out[base + n] = r end
    end
  end
  return n
end

function Database:QueryList(records, filter)
  local out = {}
  walkList(records, filter, out)
  return out
end

--- How many of `records` the filter keeps, as #QueryList would answer, without building the list:
--- the footer's count on a tab that does not show the History table (PL-R-LootHistory).
function Database:CountList(records, filter)
  return walkList(records, filter, nil)
end

--- QueryList over records[first..last] alone, appended to `out` in order; answers how many matched.
--- The idle warm-up filters the History list a slice a step through it (PL-R-LootHistory).
function Database:QueryRange(records, filter, out, first, last)
  return walkList(records, filter, out, first, last)
end

-- Query the active dataset (live history, or the test dataset in Browser test mode).
function Database:Query(filter)
  return self:QueryList(self:ActiveHistory(), filter)
end

-- One history row as the export's plain copy (Database:Export, Database:ExportStep).
local function exportRow(r)
  return {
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

-- Plain, metatable-free copy of the (optionally filtered) history, nested auctionPrice/sourceDetail
-- deep-copied so an export never aliases a live row: the v2 export contract (docs/schema.md). Field
-- shape is stable except for schema bumps (v4 dropped the retired `sourceName`). It is the stepped
-- build below (ExportBegin, ExportStep) run to its end in one call.
function Database:Export(filter)
  local S = self:ExportBegin(filter)
  self:ExportStep(S)
  return S.out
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
    byWeekdayHour = {},   -- [wday 0 = Sunday][hour 0-23] = n, only the filled hours (the heatmap, LH-12)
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
  local hours = A.byWeekdayHour[m.wday]
  if not hours then hours = {}; A.byWeekdayHour[m.wday] = hours end
  hours[m.hour] = (hours[m.hour] or 0) + 1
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

-- One compiled filter plan (compileFilter) as a test of one record: the stepped Stats reads the
-- dataset itself, a slice at a time, rather than a QueryList of all of it first.
local function matchOne(p, r)
  return (not p.anyQ or matchQuality(r, p.qSet, p.qExact))
    and (not p.anyScalar or matchScalarOrSet(r, p.srcSet, p.chrSet, p.itypeSet, p.isubSet, p.zoneSet))
    and (not p.anyRange or matchRange(r, p.boundSet, p.from, p.to, p.text))
    and (not p.anyLedger or matchLedger(r, p.dirSet, p.minQ, p.minQEx, p.noGold))
end

-- One record into a Stats build's accumulators: the ledger, the progress, and the loot breakdowns.
local function accumulateRow(S, r)
  local qty, dir, kind, value, src = rowFacts(r)
  local ch = r.char
  -- The ledger's by-character chart reads the HOLDER (inline Util.RowHolder), as the History
  -- Character column does, so each half of a holder move lands on its own holder.
  accumulateLedger(S.L, dir, kind, qty, value, src, r.holder or ch)
  if S.since and r.ts and r.ts < S.since then S.L.preLedgerRows = S.L.preLedgerRows + 1 end
  accumulateProgress(S.P, r, kind, dir, qty)

  -- Only gains of items and currency feed the legacy breakdowns, so a pre-ledger history
  -- produces the numbers it always did. The IN half of a holder move is not loot: it is written
  -- by the sender (char = the depositor), and these gains-only charts have no OUT to offset it.
  -- Reputation and appearance rows are progress, not loot: they feed only P and the ledger.
  if dir == "IN" and (kind == "ITEM" or kind == "CURRENCY") and not S.moveReason[src] then
    S.loot = S.loot + 1
    accumulateLoot(S.A, r, ch, src, qty, value, kind == "CURRENCY")
  end
end

-- ── An Export build in steps (IR-R-LootHistory, LibKa0s#159) ───────────────────────────────────
-- ExportBegin(filter) answers a build over the active dataset; ExportStep(S, rows) filters and copies
-- up to `rows` more of its rows (all of them by default) into S.out, in order, and answers whether
-- every row is read. The History tab's All Data export hands it to the library's export modal as a
-- stepped dataset provider (modules/Export.lua's E.Prepared), so 20,000 rows are gathered a slice a
-- frame behind the modal's "Preparing..." button rather than in the click's frame.
function Database:ExportBegin(filter)
  return { records = self:ActiveHistory(), plan = compileFilter(filter or {}), n = 0, out = {} }
end

function Database:ExportStep(S, rows)
  local records, plan, out = S.records, S.plan, S.out
  local last = #records
  if rows then last = math.min(last, S.n + rows) end
  for i = S.n + 1, last do
    local r = records[i]
    if matchOne(plan, r) then out[#out + 1] = exportRow(r) end
  end
  if last > S.n then S.n = last end
  return S.n >= #records
end

-- ── A Stats build in steps (PL-R-LootHistory, the audit's CACHE + STEP 6) ──────────────────────
-- StatsBegin(filter) answers a build over the active dataset; StatsStep(S, rows) reads up to `rows`
-- more of its rows (all of them by default) and answers whether every row is read; StatsResult(S)
-- answers the struct below for the rows read so far, and may be asked again after more steps: the
-- accumulators are only ever added to, so a build that has read a store's first N rows takes rows
-- N+1.. on as they are appended (the Insights tab's live refresh) and answers again. Stats(filter)
-- is the three at once.
function Database:StatsBegin(filter)
  return { records = self:ActiveHistory(), plan = compileFilter(filter or {}), n = 0,
           A = newAccumulator(), L = newLedger(), P = newProgress(), loot = 0,
           since = NS.db and NS.db.global and NS.db.global.ledgerSince,
           moveReason = NS.Ledger.HOLDER_MOVE_REASON }
end

function Database:StatsStep(S, rows)
  local records, plan = S.records, S.plan
  local last = #records
  if rows then last = math.min(last, S.n + rows) end
  for i = S.n + 1, last do
    local r = records[i]
    if matchOne(plan, r) then accumulateRow(S, r) end
  end
  if last > S.n then S.n = last end
  return S.n >= #records
end

-- Aggregate the (optionally filtered) history in one O(n) pass. Returns count maps, value maps,
-- per-character/type/bound/time breakdowns, pre-sorted top lists, and totals/highlights — the
-- struct all Insights widgets consume (see docs/browser.md). "Value" is the derived value: (auctionPrice or vendorPrice) × quantity
-- (captured at loot time). New fields are additive.
--
-- The per-record work lives in the accumulate* helpers above, one per breakdown group. The single
-- pass is deliberate and load-bearing (docs/browser.md); the helpers split the *body*, not the pass.
function Database:Stats(filter)
  local S = self:StatsBegin(filter)
  self:StatsStep(S)
  return self:StatsResult(S)
end

function Database:StatsResult(S)
  local A, L, P, loot = S.A, S.L, S.P, S.loot
  L.netValue = L.gainedValue - L.lostValue
  L.netCount = L.gainedCount - L.lostCount

  local topZones, topItems, topItemsByValue, activeDays, busiestDay = derive(A)

  return {
    bySource = A.bySource, byQuality = A.byQuality, byDay = A.byDay,
    byZone = A.byZone, byItem = A.byItem, topZones = topZones,
    topItems = topItems, topItemsByValue = topItemsByValue,
    valueBySource = A.valueBySource, valueByDay = A.valueByDay, valueByZone = A.valueByZone,
    byChar = A.byChar, byType = A.byType, byBound = A.byBound,
    byHour = A.byHour, byWeekday = A.byWeekday, byWeekdayHour = A.byWeekdayHour, byKeystone = A.byKeystone,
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
  bumpBase()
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

-- The estimate's running state over the saved store (PL-R-LootHistory, the audit's CACHE 4): the
-- store it read, how many of its rows, the earliest ts and the bytes so far, and the baseRev it was
-- read at (THE REVISIONS above). An append is read on as it comes (rows n+1..); a write that changes
-- rows already there (a delete, prune, purge, repair or list edit), or another store, reads it again
-- from the top. `scanned` counts rows read, for the suite.
local storage = { n = 0, bytes = 0, scanned = 0 }

-- Read up to `rows` more of the store's rows (all of them by default) into the running state;
-- answers whether every row has been read. The idle warm-up (the browser's) reads it a slice at a time.
local function readStorage(rows)
  local history = NS.db.global.history
  local s = storage
  if s.store ~= history or s.base ~= baseRev or s.n > #history then
    s.store, s.base, s.n, s.firstTs, s.bytes = history, baseRev, 0, nil, 0
  end
  local last = rows and math.min(#history, s.n + rows) or #history
  local firstTs, bytes = s.firstTs, s.bytes
  for i = s.n + 1, last do
    local r = history[i]
    if r.ts and (not firstTs or r.ts < firstTs) then firstTs = r.ts end
    bytes = bytes + estimateRecordBytes(r)
  end
  s.scanned = s.scanned + math.max(0, last - s.n)
  s.n, s.firstTs, s.bytes = math.max(s.n, last), firstTs, bytes
  return s.n >= #history
end

--- Read up to `rows` more rows of the storage estimate (the idle warm-up's slice); answers whether
--- the estimate is complete.
function Database:WarmStorage(rows)
  return readStorage(rows or 0)
end

--- Rows the storage estimate has read since load (tests/test_browser_perf.lua).
function Database:StorageRowsRead() return storage.scanned end

-- Storage summary for the settings panel: record count, span in days since the earliest
-- record, and an ESTIMATED SavedVariables byte size (see estimateRecordBytes), plus the farm
-- sessions' count and estimate (#39, NS.Farm:StorageStats; the saved store, never a simulation's).
-- `now` is injectable for tests; it defaults to time(). Incremental (readStorage above): only rows
-- not yet read are walked.
function Database:StorageStats(now)
  local history = NS.db.global.history
  readStorage()
  local firstTs, bytes = storage.firstTs, storage.bytes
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
  -- The same cutoff ends an older farm session's Log and Kills detail; the session itself is never pruned.
  if NS.Farm and NS.Farm.TrimDetail then NS.Farm:TrimDetail(cutoff) end
  if NS.State.debug and NS.Debug then
    NS.Debug("Prune", "retention %sd: removed %s rows", tostring(days), tostring(removed))
  end
  return removed
end
