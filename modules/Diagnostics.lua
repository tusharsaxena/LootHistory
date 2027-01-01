local _, NS = ...
NS.Diagnostics = NS.Diagnostics or {}
local Dx = NS.Diagnostics

-- The diagnostics report's sections (debug-logging-§14, the DX-LH content contract).
--
-- `/lh diagnostics` and `/lh debug diagnostics` both call `NS.DebugLog:RunDiagnostics()`, and
-- LibKa0s-DebugLog-1.0's helper (DebugLogDiagnostics.lua, key 14.1) writes everything AROUND the
-- sections below: the two markers with the brand, its half of the identity header (client build,
-- locale, debug flag, combat state, the running LibKa0s minors and NS.InitSummary's line), a pcall
-- per section, the cap and the `truncated` line, and the one append loop into the console. This file
-- writes sections only, and that split is the rule rather than a convenience: the buffer, the
-- markers, the pcall and the cap are what eleven hand copies would drift in (anti-patterns #47, #90).
--
-- ── WHAT THE REPORT READS, AND WHAT IT MUST NOT CALL ──────────────────────────────────────────
--
-- Stored state and module fields only. A section never calls GetItemInfo, Compat.ScanBound, a
-- tooltip build or C_ChallengeMode: those are the calls that are slow, that can raise on a secret,
-- or that answer differently than they did when the record was written, and a report exists to say
-- what the addon was working with, not to re-derive it. So the history tail prints the item NAME
-- the record stored, never its link (which is escapes) and never a fresh lookup; the keystone line
-- prints the stored context, never a live read; and no raw loot or currency chat text is printed,
-- because capture never keeps any (the probe verbs keep raw lines in db.global.probe only while
-- started, modules/Probe.lua, and the report does not read that record).
--
-- It changes nothing either: no hold taken or released, no event registered, no timer armed, no
-- cache rebuilt (the loot patterns are reported from the globals they are built from rather than by
-- building them), and no `GetPriority()`, which writes an empty cascade into a store that has none.
-- tests/test_diagnostics.lua spies on each of those.
--
-- Every value reaches a line through `out:add`'s `%s`, which stringifies through NS.SafeToString
-- first, and a stored number is compared only after `out:readable` says it can be. The body is
-- English diagnostic text and does not go through NS.L, like every trace line (STD-13).
--
-- WHILE STOOD DOWN every section still runs. The one whose runtime state the stand-down released,
-- the capture wiring, says so instead of printing an empty registration set; stored configuration
-- prints as normal, because that is usually what a disabled addon's report is for.

-- nil on purpose: `out:add` then writes the helper's own report tag, so every section line wears the
-- same tag as the markers without this file spelling it (and without a quoted short name here for
-- the standard's alias check to trip over).
local TAG = nil

-- The newest records the tail prints. Aggregates cover the whole history; the tail is for reading
-- the last few loots a player is asking about.
local TAIL = 25

-- The DX-LH always-print rows: printed whatever their value, beside every row that differs.
local ALWAYS = { "settings.enabled", "settings.retentionDays", "settings.auction.enabled" }

-- The client globals core/Util.lua compiles the self-loot, self-currency and roll-won patterns from.
-- Reported as present/absent by NAME, so a client that renamed one is visible without building
-- (and so caching) a pattern set from a report. Kept in step with Util.BuildLootPatterns and
-- Util.BuildCurrencyPatterns; a name missing here reads as absent, never as a raise.
local LOOT_GLOBALS = {
  "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE",
  "LOOT_ITEM_CREATED_SELF_MULTIPLE", "LOOT_ITEM_REFUND_MULTIPLE", "LOOT_ITEM_SELF",
  "LOOT_ITEM_PUSHED_SELF", "LOOT_ITEM_BONUS_ROLL_SELF", "LOOT_ITEM_CREATED_SELF", "LOOT_ITEM_REFUND",
}
local CURRENCY_GLOBALS = {
  "CURRENCY_GAINED_MULTIPLE_OVERFLOW", "CURRENCY_GAINED_MULTIPLE_BONUS", "CURRENCY_GAINED_MULTIPLE",
  "LOOT_ITEM_REFUND_MULTIPLE", "CURRENCY_GAINED", "LOOT_ITEM_REFUND",
}

-- The record fields the history summary tallies, as { lead, field, read }. A nil field counts as `none`;
-- `read` names the NS.Util reader that answers a row written before the ledger, which stored no kind or direction.
local TALLIES = {
  { "history: by kind",       "kind", "RowKind" },
  { "history: by direction",  "dir", "RowDir" },
  { "history: by source",     "source" },
  { "history: by confidence", "confidence" },
  { "history: by quality",    "quality" },
  { "history: by type",       "itemType" },
  { "history: by bound",      "bound" },
}

-- The two scopes: the account-wide store (the history, its repair bookkeeping, the schema stamp,
-- LibDBIcon's table) and the active profile (every setting, the id lists, the saved views).
local function store() return NS.db and NS.db.global end
local function profile() return NS.db and NS.db.profile end
local function yn(v) return v and "yes" or "no" end

--- `{ "NAME=n", ... }` for a tally table, keys sorted, for `out:joined`.
local function tallyParts(t)
  local keys, parts = {}, {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys)
  for i, k in ipairs(keys) do parts[i] = k .. "=" .. tostring(t[k]) end
  return parts
end

--- How many of `names` are strings in _G, and the ones that are not.
local function present(names)
  local n, missing = 0, {}
  for _, name in ipairs(names) do
    if type(_G[name]) == "string" then n = n + 1 else missing[#missing + 1] = name end
  end
  return n, missing
end

-- ── the sections ──────────────────────────────────────────────────────────────────────────────

--- The test-mode parts on now (#50, F68), comma-joined in BrowserTable.TEST_PARTS order, or "none".
--- `testMode=` beside it is the Test mode box's read: every loaded part on.
local function testParts(BT)
  local on = {}
  for _, part in ipairs(BT and BT.TEST_PARTS or {}) do
    if part.has() and part.on() then on[#on + 1] = part.name end
  end
  return #on > 0 and table.concat(on, ",") or "none"
end

--- The host half of the identity header (STD-10 (b)): what the library cannot know. The library
--- has already printed the client, locale, debug flag, combat state and NS.InitSummary's line.
local function identity(out)
  local g = store()
  out:add(TAG, "identity: %s %s (folder %s)", NS.BRAND, NS.Version and NS.Version() or NS.version,
    NS.name)
  out:add(TAG, "identity: schema stored v%s, code v%s", g and g.schemaVersion or "?",
    NS.SCHEMA_VERSION)
  out:add(TAG, "identity: profile: '%s' (settings per profile; history account-wide)",
    NS.db and NS.db.GetCurrentProfile and NS.db:GetCurrentProfile() or "?")
  local BT = NS.BrowserTable
  out:add(TAG, "identity: enabled=%s stoodDown=%s testMode=%s testParts=%s",
    tostring(not NS.AddonIsOff()), tostring(NS.IsStoodDown()),
    tostring(BT ~= nil and BT.AllTestOn ~= nil and BT.AllTestOn()), testParts(BT))
end

local function patterns(out)
  local n, missing = present(LOOT_GLOBALS)
  out:add(TAG, "patterns: self-loot source globals %s of %s present", n, #LOOT_GLOBALS)
  if #missing > 0 then out:joined(TAG, "patterns: missing", missing) end
  n, missing = present(CURRENCY_GLOBALS)
  out:add(TAG, "patterns: self-currency source globals %s of %s present", n, #CURRENCY_GLOBALS)
  if #missing > 0 then out:joined(TAG, "patterns: missing", missing) end
  out:add(TAG, "patterns: roll-won global present=%s", yn(type(_G.LOOT_ROLL_YOU_WON) == "string"))
end

local function lifecycle(out)
  local lc = NS.Lifecycle
  local holds = lc and lc.Holds and lc:Holds() or {}
  out:joined(TAG, "lifecycle: holds", holds)
  out:add(TAG, "lifecycle: stood down=%s, latch=%s", yn(NS.IsStoodDown()),
    LibStub and LibStub("LibKa0s-Lifecycle-1.0", true) and "LibKa0s" or "local fallback")
end

local function wired(recorder) return yn(recorder and recorder._enabled) end

local function capture(out)
  if NS.IsStoodDown() then
    out:add(TAG, "capture: stood down (the loot, currency and context events are unregistered)")
  else
    local C, A, P = NS.Collector, NS.Attribution, NS.Progress
    out:add(TAG, "capture: collector wired=%s, attribution wired=%s, attribution events %s",
      yn(C and C._enabled), yn(A and A._enabled), A and type(A.__events) == "table" and #A.__events or 0)
    out:add(TAG, "capture: ledger wired=%s, reputation wired=%s, appearances wired=%s, experience and skills wired=%s",
      wired(NS.Reconciler), wired(NS.Reputation), wired(NS.Appearance), yn(P and P._up))
  end
  local names = NS.RejectedEvents or {}
  if #names == 0 then
    out:add(TAG, "capture: rejected events: none")
  else
    out:list(TAG, "capture: rejected events:", names)
  end
end

--- A value as the report shows a setting: a set as its sorted keys (the CLI's own shape), anything
--- else as itself.
local function settingValue(row, v)
  if type(v) == "table" and NS.Slash and NS.Slash.FormatSchemaValue then
    return NS.Slash.FormatSchemaValue(row, v)
  end
  return v
end

local function settingRead(row)
  if type(row.get) == "function" then return row.get() end
  return NS.Schema:Get(row.path)
end

local function settings(out)
  local S = NS.Schema
  out:add(TAG, "settings: rows that differ from their defaults, plus %s", table.concat(ALWAYS, ", "))
  local n = out:nonDefaults(S and S.Schema or {}, settingRead, nil, settingValue, { always = ALWAYS })
  out:add(TAG, "settings: %s row(s) printed", n)
end

local function auction(out)
  local prof = profile()
  local a = prof and prof.settings and prof.settings.auction or {}
  local keys = 0
  for _, on in pairs(type(a.capture) == "table" and a.capture or {}) do
    if on then keys = keys + 1 end
  end
  out:add(TAG, "auction: enabled=%s, capturing %s key(s)", tostring(a.enabled ~= false), keys)
  -- Read raw: AuctionPrice:GetPriority() writes an empty cascade into a store that has none.
  out:joined(TAG, "auction: priority", type(a.priority) == "table" and a.priority or {})
  local AP = NS.AuctionPrice
  local function has(p) return yn(AP and AP.IsProviderAvailable and AP:IsProviderAvailable(p)) end
  out:add(TAG, "auction: providers auctionator=%s tsm=%s oribos=%s", has("auctionator"), has("tsm"),
    has("oribos"))
end

local function filters(out)
  local F = NS.Filters
  local lists = {
    { "blacklist", F:Blacklist() }, { "whitelist", F:Whitelist() },
    { "currency blacklist", F:CurrencyBlacklist() },
  }
  for _, l in ipairs(lists) do
    local ids = F:SortedIDs(l[2])
    out:list(TAG, "filters: " .. l[1] .. " (" .. tostring(#ids) .. ")", ids)
  end
end

--- A context's `detail` as `key=value` pairs, keys sorted. Attribution:Stamp stores a TABLE here
--- for a kill, a boss or a quest ({ npcID, encounterID, difficulty, keystoneLevel, questID }), and
--- a table through `out:plain` is only its address. Anything else prints as itself.
local function detailText(out, d)
  if type(d) ~= "table" then return out:plain(d) end
  local keys, byKey = {}, {}
  for k, v in pairs(d) do
    local name = out:str(k)
    keys[#keys + 1], byKey[name] = name, v
  end
  table.sort(keys)
  for i, name in ipairs(keys) do keys[i] = name .. "=" .. out:str(byKey[name]) end
  return #keys > 0 and table.concat(keys, " ") or "-"
end

--- The stored loot context: what the next CHAT_MSG_LOOT would be attributed to. Its expiry is
--- printed as seconds left only when both it and the clock read as numbers.
local function context(out, ctx)
  if type(ctx) ~= "table" then return out:add(TAG, "attribution: context none") end
  local now = type(GetTime) == "function" and GetTime() or nil
  local left = "?"
  if out:readable(ctx.expires) and out:readable(now) then
    left = ("%.1f"):format(ctx.expires - now)
  end
  out:add(TAG, "attribution: context source=%s detail=%s confidence=%s expires in %s s",
    ctx.source, detailText(out, ctx.detail), ctx.confidence, left)
end

local function attribution(out)
  local S = NS.State
  context(out, S.lootContext)
  local e = S.encounter
  if type(e) == "table" then
    out:add(TAG, "attribution: encounter id=%s name=%s difficulty=%s", e.id, e.name, e.difficulty)
  else
    out:add(TAG, "attribution: encounter none")
  end
  -- The keystone line only where the keystone is a feature (C.FEATURE.mythicPlus; ruling R2).
  if not NS.Constants.FEATURE.mythicPlus then return end
  local k = S.keystone
  out:add(TAG, "attribution: keystone %s", type(k) == "table" and ("level " .. out:str(k.level)) or "none")
end

--- One pass over the stored history: every tally in TALLIES, the characters, the AH-priced count
--- and the oldest and newest timestamps.
---
--- KEPT AND READ ON (PL-R-LootHistory, MEASURE 13): the running tallies are kept against the store
--- and its revisions (core/Database.lua THE REVISIONS), so a second report reads only the rows
--- appended since; a write that changes rows already there (baseRev, amendRev) starts again. The
--- tallies count the raw value and turn it into its string once, at the end, not once a row.
local aggState

-- The kept tallies for `history`, or fresh ones when the store or a revision moved under them (or
-- the history shrank).
local function aggFor(history)
  local _, base, amend = NS.Database:Rev()
  local a = aggState
  if a and a.h == history and a.base == base and a.amend == amend and a.n <= #history then return a end
  a = { h = history, base = base, amend = amend, n = 0, raw = {}, chars = {}, nchars = 0, priced = 0 }
  for i = 1, #TALLIES do a.raw[i] = {} end
  aggState = a
  return a
end

-- One history row into the kept tallies: each tallied field, the character, a stored AH price.
local function aggRow(a, r)
  local raw, chars = a.raw, a.chars
  for i = 1, #TALLIES do
    local read = TALLIES[i][3]
    local v
    if read then v = NS.Util[read](r) else v = r[TALLIES[i][2]] end
    if v == nil then v = "none" end
    local t = raw[i]
    t[v] = (t[v] or 0) + 1
  end
  local c = r.char
  if c ~= nil and not chars[c] then
    chars[c] = true
    a.nchars = a.nchars + 1
  end
  if type(r.auctionPrice) == "table" and next(r.auctionPrice) then a.priced = a.priced + 1 end
end

local function aggregate(history)
  local a = aggFor(history)
  for j = a.n + 1, #history do aggRow(a, history[j]) end
  a.n = #history
  local raw, chars = a.raw, a.chars
  local agg = { tallies = {}, chars = chars, nchars = a.nchars, priced = a.priced }
  for i = 1, #TALLIES do
    local out = {}
    for v, n in pairs(raw[i]) do
      local key = tostring(v)
      out[key] = (out[key] or 0) + n
    end
    agg.tallies[i] = out
  end
  return agg
end

--- Rows the history tally has read (tests/test_browser_perf.lua).
function Dx._aggregateRowsRead() return aggState and aggState.n or 0 end

local function history(out)
  local g = store()
  local h = g and type(g.history) == "table" and g.history or {}
  local first, last = h[1], h[#h]
  out:add(TAG, "history: %s records, oldest ts %s, newest ts %s", #h, first and first.ts or "-",
    last and last.ts or "-")
  local agg = aggregate(h)
  for i, t in ipairs(TALLIES) do out:joined(TAG, t[1], tallyParts(agg.tallies[i])) end
  out:add(TAG, "history: %s distinct characters", agg.nchars)
  out:add(TAG, "history: AH-priced %s of %s", agg.priced, #h)
end

--- The newest TAIL records, newest first, stored fields only.
local function tail(out)
  local g = store()
  local h = g and type(g.history) == "table" and g.history or {}
  local stop = math.max(1, #h - TAIL + 1)
  local U = NS.Util
  out:add(TAG, "tail: newest %s of %s, newest first", math.max(0, #h - stop + 1), #h)
  for i = #h, stop, -1 do
    local r = h[i]
    out:add(TAG, "tail: #%s ts=%s %s %s %s id=%s x%s q=%s src=%s conf=%s bound=%s zone=%s char=%s holder=%s", i,
      r.ts, U.RowKind(r), U.RowDir(r), out:plain(r.itemName), r.itemID or r.currencyID, r.quantity, r.quality,
      r.source, r.confidence, r.bound or "none", r.zone, r.char, U.RowHolder(r))
  end
end

local function boundRepair(out)
  local g = store() or {}
  out:add(TAG, "bound repair: pending=%s attempts=%s revision=%s", yn(g.boundRepairPending),
    g.boundRepairAttempts or 0, g.boundRepairRevision or "-")
end

-- The ledger (DC-8): whether it is on, what its scan waits for and how many characters it holds.
local function ledgerScan(R)
  return R and next(R.dirty or {}) ~= nil, R and (R._deferredAt or R._holdSince or R._bankHeldAt or R.loginPending)
end

local function holderCounts(g)
  local n, partial = 0, 0
  for _, e in pairs(type(g.holdings) == "table" and g.holdings or {}) do
    n = n + 1
    if type(e) == "table" and e.meta and e.meta.partial then partial = partial + 1 end
  end
  return n, partial
end

local function ledger(out)
  local R = NS.Reconciler
  local waiting, held = ledgerScan(R)
  local n, partial = holderCounts(store() or {})
  local s = profile() and profile().settings or {}
  out:add(TAG, "ledger: %s, gold %s, scan waiting=%s, held=%s, bank=%s; %s holders, %s partial",
    s.trackLedger ~= false and "on" or "off", s.recordGold ~= false and "on" or "off", yn(waiting), yn(held),
    R and R.BankState and R:BankState() or "closed", n, partial)
end

-- The toast feeds (DC-8): which are on, unlocked, showing test toasts, and how many toasts wait.
local function wordsOrNone(list) return #list > 0 and table.concat(list, ",") or "none" end

local function toasts(out)
  local T, C = NS.Toasts, NS.Constants
  local on, unlocked, waiting = {}, {}, 0
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local feed = T and T.Feed and T:Feed(fid)
    if NS.Schema:Get("settings.toasts.feeds." .. fid .. ".enabled") == true then on[#on + 1] = fid end
    if NS.State.toastUnlocked and NS.State.toastUnlocked[fid] then unlocked[#unlocked + 1] = fid end
    if feed then waiting = waiting + (feed:Stats().waiting or 0) end
  end
  out:add(TAG, "toasts: %s of %s types on (%s), unlocked %s, test %s, waiting %s", #on, #C.TOAST_FEEDS,
    wordsOrNone(on), wordsOrNone(unlocked), T and T._testMode and "on" or "off", waiting)
end

-- The browser section is three line groups, one helper each (GI-LH-02: one function at CCN 18 once
-- lizard could see it); tests/test_diagnostics.lua pins every branch.
local function browserWindow(out)
  local B = NS.Browser
  local w = B and B.GetWindow and B:GetWindow()
  out:add(TAG, "browser: window built=%s shown=%s locked=%s", yn(w), yn(w and w:IsShown()),
    yn(B and B.IsLocked and B:IsLocked()))
end

local function browserTable(out)
  local BT = NS.BrowserTable
  if not BT then return end
  out:add(TAG, "browser: sort %s %s, groupBy %s, matched %s, test records %s", BT.sortKey,
    BT.sortAsc and "asc" or "desc", BT.groupBy, BT.matchCount or "-",
    type(NS.State.testRecords) == "table" and #NS.State.testRecords or "-")
end

-- A filter's value for the report: a set's keys, `set` for a text (what was typed is private), else as is.
local function filterText(word, value)
  if word == "search" then return "search set" end
  if type(value) ~= "table" then return word .. "=" .. tostring(value) end
  local keys = {}
  for k, v in pairs(value) do if v then keys[#keys + 1] = tostring(k) end end
  table.sort(keys)
  return word .. "=" .. table.concat(keys, "+")
end

-- The tab on show and the filters set on it (DC-9): what is left out of the rows a player is looking at.
local function browserFilters(out)
  local B = NS.Browser
  if not (B and B.FiltersOn and B.CurrentFilter) then return end
  local f, parts = B:CurrentFilter(), {}
  for _, pair in ipairs(B.FiltersOn(f)) do
    if pair[1] ~= "date" and pair[1] ~= "char" then parts[#parts + 1] = filterText(pair[1], pair[2]) end
  end
  local chars = 0
  for _, on in pairs(type(f.char) == "table" and f.char or {}) do if on then chars = chars + 1 end end
  out:add(TAG, "browser: tab %s, range %s, characters %s, filters %s", B:TabTitle(B:ActiveTab()), B:DateRange(),
    chars > 0 and chars or "all", #parts > 0 and out:plain(table.concat(parts, ", ")) or "none")
end

-- One line per tab with a saved view (P11: profile.savedViews[tab]), tabs in name order.
local function browserSavedViews(out)
  local p = profile()
  local views = p and type(p.savedViews) == "table" and p.savedViews or {}
  local tabs = {}
  for tab, view in pairs(views) do if type(view) == "table" then tabs[#tabs + 1] = tab end end
  table.sort(tabs, function(a, b) return tostring(a) < tostring(b) end)
  if #tabs == 0 then out:add(TAG, "browser: saved views none") return end
  for _, tab in ipairs(tabs) do
    local keys = {}
    for k in pairs(views[tab]) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    out:joined(TAG, "browser: saved view " .. tostring(tab) .. " keys", keys)
  end
end

local function browser(out)
  browserWindow(out)
  browserTable(out)
  browserFilters(out)
  browserSavedViews(out)
end

local function launcher(out)
  local g = store()
  local mm = g and g.minimap or {}
  out:add(TAG, "launcher: present=%s minimap hide=%s", yn(NS.Launcher), tostring(mm.hide == true))
end

local function pools(out)
  local BT, A, P = NS.BrowserTable, NS.Analytics, NS.Pool
  if BT and BT.rowPool and P and P.Counts then
    out:add(TAG, "pools: history rows free=%s active=%s", P.Counts(BT.rowPool))
  else
    out:add(TAG, "pools: history rows not built")
  end
  local n = 0
  for _ in pairs(A and type(A.pool) == "table" and A.pool or {}) do n = n + 1 end
  out:add(TAG, "pools: insights chart pools %s", n > 0 and n or "not built")
end

-- The simulator (LootHistory#37, LibKa0s-Sim-1.0's H8): the session as the library's Status() and
-- the host's fields say, the session stores' size, the last stop and the seam's classification.
-- Status() and Keys() are reads that build a fresh table each call; nothing is started or stopped.
local function simSession(out)
  local S, Host = NS.Sim, NS.SimHost or {}
  local st = S and S:Status() or { active = false }
  local counts = Host.counts or {}
  out:add(TAG, "sim: active=%s scenario=%s step %s/%s events=%s hooks=%s", yn(st.active), st.scenario or "-",
    st.pos or 0, st.total or 0, st.events or 0, counts.hooks or 0)
end

-- A session store's key count, or "-" while there is none.
local function keysOrDash(t)
  if not t then return "-" end
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n
end

local function simStores(out)
  local stores, Host = NS.SimStores or {}, NS.SimHost or {}
  local last = Host.lastStop
  out:add(TAG, "sim: session rows=%s holders=%s farm=%s gold=%s; last stop %s", stores.history and #stores.history or "-",
    keysOrDash(stores.holdings), keysOrDash(stores.farm), keysOrDash(stores.goldDaily), last and ("%s (%s events, %s hooks, %s rows)"):format(last.reason,
      last.events, last.hooks, last.rows) or "none")
end

local function simSeam(out)
  local seam, Host = NS.SimSeam, NS.SimHost or {}
  local keys = seam and seam.Keys and seam:Keys() or {}
  out:joined(TAG, "sim: seam wraps " .. #keys .. " keys; guarded", Host.GUARDED_KEYS or {})
end

local function sim(out)
  simSession(out)
  simStores(out)
  simSeam(out)
end

-- The farm session (#39, farm spec §11.5): whether it is registered, this character's open session
-- and its state, the saved sessions here and across characters, the open log's length, the saved
-- store's estimate and whether a logout intent is pending. NS.Farm:DiagnosticsInfo creates nothing.
local function farm(out)
  local F = NS.Farm
  if not (F and F.DiagnosticsInfo) then return out:add(TAG, "farm: not loaded") end
  local d = F:DiagnosticsInfo()
  out:add(TAG, "farm: live=%s active=%s state=%s sessions(this char)=%d chars=%d log=%d est=%s intent=%s",
    yn(d.live), yn(d.active), d.state, d.sessions, d.chars, d.log, NS.Util.FormatBytes and
      NS.Util.FormatBytes(d.bytes) or tostring(d.bytes), yn(d.intent))
end

-- The sections in report order (STD-10: identity, then settings, then domain state, then the
-- error record, which here is the rejected-event list inside `capture`).
local SECTIONS = {
  { "identity", identity }, { "patterns", patterns }, { "lifecycle", lifecycle },
  { "capture", capture }, { "settings", settings }, { "auction", auction },
  { "filters", filters }, { "attribution", attribution }, { "history", history },
  { "tail", tail }, { "bound repair", boundRepair }, { "browser", browser },
  { "ledger", ledger }, { "toasts", toasts },
  { "launcher", launcher }, { "pools", pools }, { "farm", farm }, { "sim", sim },
  -- Each timed open's count, first, last and largest ms (DebugLogTiming 1; PL-R-LootHistory).
  { "timing", function(out)
    local fn = NS.DebugLog and NS.DebugLog.TimingSection
    if type(fn) == "function" then return fn(out) end
  end },
}

--- The descriptor's `diagnostics` hook (core/DebugLogSetup.lua) answers this, at run time.
function Dx.Sections() return SECTIONS end
