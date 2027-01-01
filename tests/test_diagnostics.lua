-- tests/test_diagnostics.lua — this addon's half of the diagnostics report (debug-logging-§14).
--
-- The dispatcher contract (both forms, while disabled, append, ungated, the markers, `diag` not
-- running it) is the kit's shared case, tests/_kit/test_diagnostics_contract.lua, wired through
-- Kit.diagnostics in tests/run.lua. What the library writes around the sections is LibKa0s's own
-- suite. What is left, and lives here, is what only this addon knows: which sections it writes,
-- what each one says, that none of them reaches an API the report must not touch, and that the
-- rules STD-19 names for a host (a raising section, an over-cap report, a secret value) hold
-- against THIS addon's sections rather than against a fixture.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local BRAND = "Ka0s Loot History"

--- The report as plain strings, built without writing anything (LIB-02).
local function build(spec)
  local report = NS.DebugLog:BuildDiagnostics(spec)
  local out = {}
  for i, line in ipairs(report.lines) do out[i] = line[2] end
  return out, report
end

--- The first line holding `needle` (plain find), or nil.
local function find(lines, needle)
  for _, line in ipairs(lines) do
    if line:find(needle, 1, true) then return line end
  end
  return nil
end

--- How many lines hold `needle`.
local function count(lines, needle)
  local n = 0
  for _, line in ipairs(lines) do
    if line:find(needle, 1, true) then n = n + 1 end
  end
  return n
end

--- Run `fn` with the account store swapped for `g`, then put the real one back however it ends.
local function withStore(g, fn)
  local real = NS.db.global
  NS.db.global = g
  local ok, err = pcall(fn)
  NS.db.global = real
  if not ok then error(err, 0) end
end

--- A store shaped like defaults/Global.lua's, deep-copied so a case can bend it freely.
local function freshStore()
  return NS.Util.DeepCopy(NS.defaults.global)
end

--- Run `fn` with the active profile swapped for `p`, then put the real one back however it ends.
local function withProfile(p, fn)
  local real = NS.db.profile
  NS.db.profile = p
  local ok, err = pcall(fn)
  NS.db.profile = real
  if not ok then error(err, 0) end
end

--- A profile shaped like defaults/Profile.lua's, deep-copied so a case can bend it freely.
local function freshProfile()
  return NS.Util.DeepCopy(NS.defaults.profile)
end

local function record(i, over)
  local r = {
    ts = 1700000000 + i, char = "Alt" .. (i % 3) .. "-Realm", classFile = "MAGE",
    itemID = 1000 + i, itemName = "Item " .. i,
    itemLink = "|cff0070dd|Hitem:" .. (1000 + i) .. "::::|h[Item " .. i .. "]|h|r",
    quality = 2 + (i % 3), itemType = "Armor", bound = (i % 2 == 0) and "BOE" or nil,
    quantity = 1, source = (i % 2 == 0) and "KILL" or "CONTAINER",
    confidence = (i % 2 == 0) and "high" or "low", zone = "Dornogal",
    auctionPrice = (i % 4 == 0) and { tsm = { dbmarket = 100 } } or nil,
  }
  for k, v in pairs(over or {}) do r[k] = v end
  return r
end

-- ── the shape ─────────────────────────────────────────────────────────────────────────────

test("diagnostics: the report is bracketed by this addon's brand, and no section fails", function()
  local lines = build()
  assertEqual(lines[1], "==== " .. BRAND .. " diagnostics begin ====")
  assertTrue(lines[#lines]:find("^==== " .. BRAND:gsub("%p", "%%%0") .. " diagnostics end: %d+ line%(s%) ====$") ~= nil,
    "the end marker carries the brand: " .. tostring(lines[#lines]))
  assertEqual(count(lines, "failed:"), 0, "a section raised: " .. tostring(find(lines, "failed:")))
end)

test("diagnostics: every DX-LH section writes its own lead line, in the report's order", function()
  local lines = build()
  local want = {
    "identity:", "patterns:", "lifecycle:", "capture:", "settings:", "auction:", "filters:",
    "attribution:", "history:", "tail:", "bound repair:", "browser:", "ledger:", "toasts:",
    "launcher:", "pools:", "farm:", "sim:",
  }
  local last = 0
  for _, lead in ipairs(want) do
    local at
    for i, line in ipairs(lines) do
      if line:sub(1, #lead) == lead then at = i; break end
    end
    assertTrue(at ~= nil, "no line leads with `" .. lead .. "`")
    assertTrue(at > last, "`" .. lead .. "` is out of order")
    last = at
  end
end)

test("diagnostics: the identity section names the stored and code schema, and the active profile", function()
  local lines = build()
  assertTrue(find(lines, "code v" .. tostring(NS.SCHEMA_VERSION)) ~= nil,
    "the code schema version is printed")
  assertTrue(find(lines, "profile: '" .. NS.db:GetCurrentProfile() .. "'") ~= nil,
    "the active profile is named (STD-10)")
  assertTrue(find(lines, "history account-wide") ~= nil,
    "and the line says the history is not per profile")
end)

-- ── settings ──────────────────────────────────────────────────────────────────────────────

test("diagnostics: a changed setting prints as path = value (default); the always rows print anyway", function()
  local p = freshProfile()
  p.settings.qualityThreshold = 4
  withProfile(p, function()
    local lines = build()
    assertTrue(find(lines, "settings.qualityThreshold = 4 (1)") ~= nil,
      "a non-default row prints with its default")
    -- The three rows DX-LH names print at their defaults too.
    assertTrue(find(lines, "settings.enabled = true (true)") ~= nil, "enabled is always printed")
    assertTrue(find(lines, "settings.retentionDays = 90 (90)") ~= nil, "retention is always printed")
    assertTrue(find(lines, "settings.auction.enabled = true (true)") ~= nil,
      "the AH switch is always printed")
    -- red under: a walk that prints every row, which buries the one a player changed.
    assertTrue(find(lines, "settings.rowHeight") == nil, "a row at its default is not printed")
  end)
end)

test("diagnostics: the AH section prints the priority cascade and which providers are loaded", function()
  local lines = build()
  local line = find(lines, "auction: priority")
  assertTrue(line ~= nil, "the cascade is printed")
  assertTrue(line:find(NS.Constants.AUCTION_PRIORITY_DEFAULT[1], 1, true) ~= nil,
    "the cascade names its tags: " .. tostring(line))
  assertTrue(find(lines, "auction: providers auctionator=no tsm=no oribos=no") ~= nil,
    "no pricing addon is loaded headless")
end)

-- ── filters ───────────────────────────────────────────────────────────────────────────────

test("diagnostics: a filter list past 40 ids prints the first 40 and says how many more", function()
  local p = freshProfile()
  for id = 1, 45 do p.blacklist[id] = true end
  p.whitelist[7] = true
  withProfile(p, function()
    local lines, report = build()
    local line = find(lines, "filters: blacklist (45)")
    assertTrue(line ~= nil, "the blacklist is counted")
    assertTrue(table.concat(lines, "\n"):find("(+5 more)", 1, true) ~= nil,
      "the ids past the cap are counted, not printed")
    assertTrue(report.capsHit, "the per-list flag is raised, so the truncated line says so")
    assertTrue(find(lines, "filters: whitelist (1) 7") ~= nil, "a short list prints whole")
    assertTrue(find(lines, "filters: currency blacklist (0) -") ~= nil, "an empty list reads -")
  end)
end)

-- ── history ───────────────────────────────────────────────────────────────────────────────

test("diagnostics: the history summary is aggregate: counts by source, quality, bound, characters", function()
  local g = freshStore()
  for i = 1, 8 do g.history[i] = record(i) end
  withStore(g, function()
    local lines = build()
    assertTrue(find(lines, "history: 8 records") ~= nil, "the total")
    assertTrue(find(lines, "history: by source CONTAINER=4, KILL=4") ~= nil,
      tostring(find(lines, "by source")))
    assertTrue(find(lines, "history: by bound BOE=4, none=4") ~= nil, tostring(find(lines, "by bound")))
    assertTrue(find(lines, "history: 3 distinct characters") ~= nil,
      tostring(find(lines, "distinct characters")))
    assertTrue(find(lines, "history: AH-priced 2 of 8") ~= nil, tostring(find(lines, "AH-priced")))
  end)
end)

test("diagnostics: the tail is the newest 25 records, stored fields only, with no link escapes", function()
  local g = freshStore()
  for i = 1, 30 do g.history[i] = record(i) end
  withStore(g, function()
    local lines = build()
    assertEqual(count(lines, "tail: #"), 25, "exactly the newest 25")
    assertTrue(find(lines, "tail: #30 ") ~= nil, "the newest record is in it")
    assertTrue(find(lines, "tail: #5 ") == nil, "an old one is not")
    assertTrue(find(lines, "Item 30") ~= nil, "a row names its item by its stored name")
    for _, line in ipairs(lines) do
      assertTrue(not line:find("|H", 1, true) and not line:find("|c", 1, true),
        "an escape reached the report: " .. line)
    end
  end)
end)

-- ── capture, rejected events, stood down ──────────────────────────────────────────────────

test("diagnostics: the rejected events `/lh debug events` prints are folded into the report", function()
  local saved = NS.RejectedEvents
  NS.RejectedEvents = { "SOME_RETIRED_EVENT" }
  local ok, err = pcall(function()
    assertTrue(find(build(), "rejected events: SOME_RETIRED_EVENT") ~= nil, "the rejected event is named")
  end)
  NS.RejectedEvents = saved
  if not ok then error(err, 0) end
  NS.RejectedEvents = {}
  assertTrue(find(build(), "rejected events: none") ~= nil, "a healthy client says none")
  NS.RejectedEvents = saved
end)

test("diagnostics: while stood down, the capture section says so instead of printing empty wiring", function()
  NS.Schema:Set("settings.enabled", false)
  local ok, err = pcall(function()
    local lines = build()
    assertTrue(find(lines, "capture: stood down") ~= nil, tostring(find(lines, "capture:")))
    assertTrue(find(lines, "enabled=false") ~= nil, "the stored switch reads false")
    assertTrue(find(lines, "stoodDown=true") ~= nil, "the latch reads down")
  end)
  NS.Schema:Set("settings.enabled", true)
  if not ok then error(err, 0) end
end)

test("diagnostics: the identity line reads the Test mode box and names the parts on (#50, F68)", function()
  local Toasts = NS.Toasts
  local lines = build()
  assertTrue(find(lines, "testMode=false testParts=none") ~= nil, tostring(find(lines, "testMode=")))
  Toasts:SetTestMode(true)
  local ok, err = pcall(function()
    lines = build()
    assertTrue(find(lines, "testMode=false testParts=toast") ~= nil,
      "one part on alone: the box reads off, the part is named; " .. tostring(find(lines, "testMode=")))
  end)
  Toasts:SetTestMode(false)
  if not ok then error(err, 0) end
end)

-- ── what the report must not touch (STD-05, DX-LH "Never") ────────────────────────────────

test("diagnostics: the report calls no item, tooltip or keystone API; the sections leave the debug flag alone and the run turns it on", function()
  local C = NS.Compat
  local saved = { gi = C.GetItemInfo, sb = C.ScanBound, cm = _G.C_ChallengeMode,
                  clear = NS.DebugLog.Clear, debug = NS.State.debug }
  local touched = {}
  C.GetItemInfo = function() touched[#touched + 1] = "GetItemInfo" end
  C.ScanBound = function() touched[#touched + 1] = "ScanBound" end
  _G.C_ChallengeMode = setmetatable({}, { __index = function(_, k)
    touched[#touched + 1] = "C_ChallengeMode." .. tostring(k)
    return function() end
  end })
  NS.DebugLog.Clear = function() touched[#touched + 1] = "Clear" end
  local regsBefore = #M.__registrations()
  local holdsBefore = table.concat(NS.Lifecycle:Holds(), ",")
  -- Set the flag off explicitly: an earlier suite may leave it on, and then the run's enable
  -- would be a no-op and this case could not tell a run that turns logging on from one that doesn't.
  NS.State.debug = false
  local debugAfterSections, debugAfterRun
  local ok, err = pcall(function()
    -- The sections alone (BuildDiagnostics runs every one of them and writes nothing): only the
    -- run may set the flag (debug-logging-14), so a section that flipped it is caught here.
    build()
    debugAfterSections = NS.State.debug
    NS.DebugLog:RunDiagnostics()
    debugAfterRun = NS.State.debug
  end)
  C.GetItemInfo, C.ScanBound, _G.C_ChallengeMode = saved.gi, saved.sb, saved.cm
  NS.DebugLog.Clear = saved.clear
  NS.State.debug = saved.debug
  if not ok then error(err, 0) end
  -- red under: a history section that resolved names through GetItemInfo, a bound readout that
  -- rebuilt a tooltip, or a keystone line read live instead of from the stored context.
  assertEqual(table.concat(touched, ", "), "", "the report reached an API it must not")
  assertEqual(#M.__registrations(), regsBefore, "the report registered or unregistered something")
  assertEqual(table.concat(NS.Lifecycle:Holds(), ","), holdsBefore, "the report moved a hold")
  assertEqual(debugAfterSections, false, "a section changed the debug flag")
  -- red under: a run that left logging off (debug-logging-14: the run turns it on for the session).
  assertEqual(debugAfterRun, true, "the run did not turn logging on")
end)

-- ── STD-19's host cases, against this addon's own sections ────────────────────────────────

test("diagnostics: a raising section costs exactly one line and the sections after it still land", function()
  local F = NS.Filters
  local real = F.SortedIDs
  F.SortedIDs = function() error("boom") end
  local ok, err = pcall(function()
    local lines = build()
    assertEqual(count(lines, "failed:"), 1, "exactly one failure line")
    assertTrue(find(lines, "section filters failed:") ~= nil, tostring(find(lines, "failed:")))
    assertTrue(find(lines, "history:") ~= nil, "a later section still ran")
  end)
  F.SortedIDs = real
  if not ok then error(err, 0) end
end)

test("diagnostics: an over-cap report ends with the truncated line, then the end marker", function()
  local g = freshStore()
  for i = 1, 30 do g.history[i] = record(i) end
  withStore(g, function()
    local lines, report = build({ maxLines = 40 })
    assertTrue(report.capped, "the cap bit")
    assertEqual(#lines, 40, "the report stops at its cap")
    assertTrue(lines[#lines - 1]:find("^truncated: %d+ line%(s%) omitted") ~= nil,
      "the truncated line precedes the end: " .. tostring(lines[#lines - 1]))
    assertTrue(lines[#lines]:find(BRAND .. " diagnostics end:", 1, true) ~= nil, "then the end marker")
  end)
end)

test("diagnostics: a secret value in the stored loot context does not raise the report", function()
  -- Modeled as tests/test_debuglog.lua models one: a table string.format rejects.
  local secret = setmetatable({}, { __concat = function() return "secret-propagated" end })
  local saved = NS.State.lootContext
  NS.State.lootContext = { source = secret, confidence = secret, expires = secret }
  local ok, err = pcall(function()
    local lines = build()
    assertEqual(count(lines, "failed:"), 0, "a section raised on a secret: " .. tostring(find(lines, "failed:")))
    assertTrue(find(lines, "attribution: context") ~= nil, "the context line still lands")
  end)
  NS.State.lootContext = saved
  if not ok then error(err, 0) end
end)

-- The keystone line is the keystone's (C.FEATURE.mythicPlus, R2): Retail prints it, WoW Forever,
-- which has no Mythic+, does not.
test("diagnostics: the attribution keystone line is printed on Retail, absent on WoW Forever", function()
  local saved = NS.State.keystone
  NS.State.keystone = { level = 7 }
  local ok, err = pcall(function()
    local line = find(build(), "attribution: keystone")
    if T.forever then
      assertEqual(line, nil, "WoW Forever prints no keystone line")
    else
      assertTrue(line ~= nil and line:find("level 7", 1, true) ~= nil, "Retail prints the level: " .. tostring(line))
    end
  end)
  NS.State.keystone = saved
  if not ok then error(err, 0) end
end)

test("diagnostics: the stored context's detail prints its fields, not a table address", function()
  -- Attribution:Stamp stores `detail` as a table ({ npcID, encounterID, difficulty, ... }) for a
  -- kill, a boss or a quest. red under: `out:plain(ctx.detail)`, which prints `table: 0x...`.
  local saved = NS.State.lootContext
  NS.State.lootContext = { source = "KILL", confidence = "CERTAIN", expires = 0,
    detail = { npcID = 12345, encounterID = 2902, difficulty = 16 } }
  local ok, err = pcall(function()
    local line = find(build(), "attribution: context") or ""
    assertTrue(line:find("detail=difficulty=16 encounterID=2902 npcID=12345", 1, true) ~= nil,
      "the detail's fields, sorted: " .. line)
    assertFalse(line:find("table:", 1, true) ~= nil, "no table address: " .. line)
  end)
  NS.State.lootContext = saved
  if not ok then error(err, 0) end
end)

-- ── the dispatcher (the contract suite covers the rest) ───────────────────────────────────

test("diagnostics: the COMMANDS row sits directly after debug", function()
  local at = {}
  for i, entry in ipairs(NS.COMMANDS) do at[entry[1]] = i end
  assertTrue(at.diagnostics ~= nil, "/lh diagnostics is a COMMANDS row")
  assertEqual(at.diagnostics, at.debug + 1, "the report follows the debug verb in help")
end)

test("diagnostics: `/lh debug diagnostics` runs before `/lh debug events` could claim the word", function()
  NS.DebugLog:Clear()
  NS.Slash:OnSlash("debug diagnostics")
  assertTrue(find(NS.DebugLog.buffer, "==== " .. BRAND .. " diagnostics begin ====") ~= nil,
    "the debug word wrote a report")
  -- The topic word stays a topic (debug-logging-§4 MAY): it prints to chat and writes no report.
  NS.DebugLog:Clear()
  NS.Slash:OnSlash("debug events")
  assertFalse(find(NS.DebugLog.buffer, "diagnostics begin") ~= nil, "`debug events` is not the report")
end)

-- ── the ledger and the toasts (DC-8) ──────────────────────────────────────────────────────────

test("diagnostics: the ledger and toast sections say what waits, what is held and what is off (DC-8)", function()
  -- red under: a report that says nothing of the holdings, the scans or the toasts, and a capture line
  -- that names two of the six recorders.
  local R, g = NS.Reconciler, NS.db.global
  local saved = { g.holdings, R.dirty, R._deferredAt, g.history }
  local feeds = NS.db.profile.settings.toasts.feeds
  local main = feeds.main.enabled
  g.holdings = { ["A-R"] = { meta = { partial = true } }, ["B-R"] = { meta = {} } }
  R.dirty, R._deferredAt = { bags = true }, 5
  g.history = {
    { ts = 1, itemID = 5, source = "KILL", char = "A-R" },
    { ts = 2, kind = "GOLD", dir = "OUT", quantity = 50, source = "REPAIR", holder = "B-R" },
  }
  feeds.main.enabled = false
  local ok, err = pcall(function()
    local lines = build()
    assertTrue(find(lines, "ledger: on, gold on, scan waiting=yes, held=yes, bank=closed; 2 holders, 1 partial") ~= nil,
      tostring(find(lines, "ledger: ")))
    assertTrue((find(lines, "toasts: ") or ""):find("unlocked none, test off, waiting 0", 1, true) ~= nil,
      tostring(find(lines, "toasts: ")))
    assertTrue((find(lines, "toasts: ") or ""):find("main", 1, true) == nil, "a type switched off is not named")
    assertTrue(find(lines, "history: by kind GOLD=1, ITEM=1") ~= nil, tostring(find(lines, "by kind")))
    assertTrue(find(lines, "history: by direction IN=1, OUT=1") ~= nil, tostring(find(lines, "by direction")))
    local row = find(lines, "tail: #2 ") or ""
    assertTrue(row:find("GOLD OUT", 1, true) ~= nil and row:find("holder=B-R", 1, true) ~= nil, row)
    assertTrue(R._deferredAt == 5 and R.dirty.bags == true, "the report starts nothing")
  end)
  g.holdings, R.dirty, R._deferredAt, g.history = saved[1], saved[2], saved[3], saved[4]
  feeds.main.enabled = main
  if not ok then error(err, 0) end
end)

-- ── the browser section, every branch (characterization) ──────────────────────────────────────
--
-- Pinned before the section, CCN 18 once lizard could see it, was split into one helper per line
-- group (GI-LH-02). Driven directly through Dx.Sections() with a recording `out`, over the states
-- the report can meet: no window and no table module, a built and shown window with an ascending
-- sort, test records and a saved view, and a hidden window with a descending sort, no match count
-- and no saved view.

local function browserSection()
  for _, sec in ipairs(NS.Diagnostics.Sections()) do
    if sec[1] == "browser" then return sec[2] end
  end
end

local function runBrowser(B, BT, testRecords, savedViews)
  local lines = {}
  local out = {}
  out.add = function(_, _, fmt, ...)
    local args = { ... }
    for i = 1, select("#", ...) do args[i] = tostring(args[i]) end
    lines[#lines + 1] = fmt:format(unpack(args))
  end
  out.joined = function(_, _, lead, parts) lines[#lines + 1] = lead .. " " .. table.concat(parts, ", ") end
  out.plain = function(_, v) return tostring(v) end
  local savedB, savedBT, savedRecords = NS.Browser, NS.BrowserTable, NS.State.testRecords
  local p = freshProfile()
  p.savedViews = savedViews
  NS.Browser, NS.BrowserTable, NS.State.testRecords = B, BT, testRecords
  local ok, err = pcall(withProfile, p, function() browserSection()(out) end)
  NS.Browser, NS.BrowserTable, NS.State.testRecords = savedB, savedBT, savedRecords
  if not ok then error(err, 0) end
  return table.concat(lines, "\n")
end

local function fakeWindow(shown) return { IsShown = function() return shown end } end

test("diagnostics: the browser section with no window and no table module", function()
  assertEqual(runBrowser(nil, nil, nil, nil), table.concat({
    "browser: window built=no shown=no locked=no",
    "browser: saved views none",
  }, "\n"))
end)

test("diagnostics: the browser section with a shown window, test records and saved views", function()
  local B = { GetWindow = function() return fakeWindow(true) end, IsLocked = function() return true end }
  local BT = { sortKey = "ts", sortAsc = true, groupBy = "none", matchCount = 42 }
  local views = { Timeline = { zeta = 1, alpha = true, [3] = "x" }, History = { groupBy = "zone" },
                  Insights = "not a table" }
  assertEqual(runBrowser(B, BT, { {}, {}, {} }, views), table.concat({
    "browser: window built=yes shown=yes locked=yes",
    "browser: sort ts asc, groupBy none, matched 42, test records 3",
    "browser: saved view History keys groupBy",
    "browser: saved view Timeline keys 3, alpha, zeta",
  }, "\n"))
end)

test("diagnostics: the browser section names the tab, the range and the filters set, never the search text (DC-9)", function()
  -- red under: a report that gives the matched count and no reason for it.
  local f = { source = { VENDOR = true, MAIL = true }, text = "private", from = 1, char = { ["A-B"] = true } }
  local real = NS.Browser   -- runBrowser puts the stand-in below in its place
  local B = { GetWindow = function() return fakeWindow(true) end, FiltersOn = real.FiltersOn,
              CurrentFilter = function() return f end, ActiveTab = function() return "History" end,
              TabTitle = function(_, name) return real:TabTitle(name) end,
              DateRange = function() return "30d" end }
  local text = runBrowser(B, nil, nil, nil)
  assertTrue(text:find("browser: tab Loot: Browser, range 30d, characters 1, filters search set, source=MAIL+VENDOR", 1, true) ~= nil, text)
  assertEqual(text:find("private", 1, true), nil, text)
  f = {}
  text = runBrowser(B, nil, nil, nil)
  assertTrue(text:find("browser: tab Loot: Browser, range 30d, characters all, filters none", 1, true) ~= nil, text)
end)

test("diagnostics: the browser section with a hidden window, a descending sort and no view", function()
  local B = { GetWindow = function() return fakeWindow(false) end }
  local BT = { sortKey = "quality", sortAsc = false, groupBy = "item" }
  assertEqual(runBrowser(B, BT, nil, "not a table"), table.concat({
    "browser: window built=yes shown=no locked=no",
    "browser: sort quality desc, groupBy item, matched -, test records -",
    "browser: saved views none",
  }, "\n"))
end)

-- ── the sim section (LootHistory#37, LibKa0s-Sim-1.0's H8) ────────────────────────────────────
--
-- Driven directly through Dx.Sections() with a recording `out`, over the library's Status(), the
-- host's fields and the session stores, each swapped for the case: idle with no stop yet, and a
-- session running with rows and holders in its stores and an earlier stop on record.

local function runSim(sim, host, stores, seam)
  local lines = {}
  local out = {}
  out.add = function(_, _, fmt, ...)
    local args = { ... }
    for i = 1, select("#", ...) do args[i] = tostring(args[i]) end
    lines[#lines + 1] = fmt:format(unpack(args))
  end
  out.joined = function(_, _, lead, parts) lines[#lines + 1] = lead .. " " .. table.concat(parts, ", ") end
  local section
  for _, sec in ipairs(NS.Diagnostics.Sections()) do if sec[1] == "sim" then section = sec[2] end end
  local saved = { NS.Sim, NS.SimHost, NS.SimStores, NS.SimSeam }
  NS.Sim, NS.SimHost, NS.SimStores, NS.SimSeam = sim, host, stores, seam
  local ok, err = pcall(section, out)
  NS.Sim, NS.SimHost, NS.SimStores, NS.SimSeam = saved[1], saved[2], saved[3], saved[4]
  if not ok then error(err, 0) end
  return table.concat(lines, "\n")
end

local function fakeSim(status) return { Status = function() return status end } end
local function fakeSeam(n)
  return { Keys = function() local k = {}; for i = 1, n do k[i] = "K" .. i end; return k end }
end

test("diagnostics: the sim section while idle, with no stop on record", function()
  assertEqual(runSim(fakeSim({ active = false, pos = 0, total = 0 }), { GUARDED_KEYS = { "ListCurrencies" } },
    {}, fakeSeam(3)), table.concat({
    "sim: active=no scenario=- step 0/0 events=0 hooks=0",
    "sim: session rows=- holders=- farm=- gold=-; last stop none",
    "sim: seam wraps 3 keys; guarded ListCurrencies",
  }, "\n"))
end)

test("diagnostics: the sim section while a session runs, with its stores and the last stop", function()
  local host = { counts = { hooks = 4 }, GUARDED_KEYS = { "ListCurrencies" },
    lastStop = { reason = "world", events = 12, hooks = 2, rows = 5 } }
  local stores = { history = { {}, {}, {} }, holdings = { ["Mock-Realm"] = {}, ["\194\167warband"] = {} },
    farm = { ["Mock-Realm"] = {} } }
  assertEqual(runSim(fakeSim({ active = true, scenario = "vendor", pos = 2, total = 7, events = 30 }), host,
    stores, fakeSeam(40)), table.concat({
    "sim: active=yes scenario=vendor step 2/7 events=30 hooks=4",
    "sim: session rows=3 holders=2 farm=1 gold=-; last stop world (12 events, 2 hooks, 5 rows)",
    "sim: seam wraps 40 keys; guarded ListCurrencies",
  }, "\n"))
end)

test("diagnostics: the live sim section names the real seam's wrapped count and guarded keys", function()
  local lines = build()
  local line = find(lines, "sim: seam wraps ")
  assertTrue(line ~= nil, "the sim section writes its seam line")
  assertTrue(line:find("sim: seam wraps " .. #NS.SimSeam:Keys() .. " keys; guarded ListCurrencies", 1, true) ~= nil,
    line)
  assertTrue(find(lines, "sim: active=no") ~= nil, "no session runs while the report is built")
end)
