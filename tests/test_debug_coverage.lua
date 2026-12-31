local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

-- ── debug-logging-§8 (Diagnosis) and §9 (quiet steady state) ─────────────────────────────────
--
-- The lines a support read of a pasted log needs beyond the flows, and the repeating paths that
-- must stay quiet when nothing changed. docs/debug.md -> ## Coverage lists every tag; this suite
-- pins the lines that were added for it and the two change gates.
--
-- Every case records through a stand-in NS.Debug. Each call site gates on NS.State.debug and then
-- calls NS.Debug by name at call time (the Schema, Options, Slash, Lifecycle and Launcher
-- descriptors late-bind it the same way), so the stand-in sees exactly what the library's sink
-- would, without the 3000-line buffer deciding whether a count moved. The console's own writers --
-- the DebugOnce / DebugChanged gates and the at-enable queue (DebugLogGates 1) -- append through
-- NS.DebugLog:Add rather than the sink, so the console's Add is recorded into the same list for the
-- call. The two never overlap: the stand-in never reaches Add, so no line is counted twice.

--- Run `fn` with logging on and NS.Debug recording. Returns the lines, "[Tag] message".
local function capture(fn)
  local D = NS.DebugLog
  local lines, saved, savedAdd, savedFlag = {}, NS.Debug, D.Add, NS.State.debug
  -- The sink stringifies every argument (the library's safeToString), so a raw nil or boolean is fine.
  NS.Debug = function(tag, fmt, ...)
    local args, n = { ... }, select("#", ...)
    for i = 1, n do if type(args[i]) ~= "number" then args[i] = tostring(args[i]) end end
    lines[#lines + 1] = "[" .. tag .. "] " .. fmt:format(unpack(args, 1, n))
  end
  D.Add = function(_, tag, msg) lines[#lines + 1] = "[" .. tostring(tag) .. "] " .. tostring(msg) end
  NS.State.debug = true
  local ok, err = pcall(fn)
  NS.Debug, D.Add, NS.State.debug = saved, savedAdd, savedFlag
  if not ok then error(err, 0) end
  return lines
end

local function count(lines, needle)
  local n = 0
  for _, l in ipairs(lines) do if l:find(needle, 1, true) then n = n + 1 end end
  return n
end

local function first(lines, needle)
  for _, l in ipairs(lines) do if l:find(needle, 1, true) then return l end end
  return nil
end

--- Chat swallowed for the call: the refusals under test also print, and the suite list does not
--- want the noise.
local function quietChat(fn)
  local cf = M.DEFAULT_CHAT_FRAME
  local oldAdd = cf.AddMessage
  cf.AddMessage = function() end
  local ok, err = pcall(fn)
  cf.AddMessage = oldAdd
  if not ok then error(err, 0) end
end

--- Run `fn` with the addon switched off through the stored switch (the latch takes `disabled`),
--- then switch it back on. Returns everything logged across both edges and `fn`.
local function whileDisabled(fn)
  return capture(function()
    quietChat(function()
      NS.Schema:Set("settings.enabled", false)
      local ok, err = pcall(fn)
      NS.Schema:Set("settings.enabled", true)
      if not ok then error(err, 0) end
    end)
  end)
end

-- ── state edges ──────────────────────────────────────────────────────────────────────────────

test("coverage: each latch edge is the library's one [Lifecycle] line plus the host's one [State] line", function()
  -- red under: dropping `debug` from the Lifecycle descriptor (core/LifecycleSetup.lua), which
  -- leaves the edge and its holds unlogged; dropping either host line from NS.StandDown /
  -- NS.StandUp, which leaves what this addon took down unsaid; or a host line that names the holds
  -- again, which logs the one edge twice (debug-logging-§4, "The library's own lines").
  local lines = whileDisabled(function() end)
  local all = table.concat(lines, "\n")
  assertEqual(count(lines, "[Lifecycle] stood down: added disabled (holds: disabled)"), 1, all)
  assertEqual(count(lines, "[Lifecycle] stood up: released disabled (holds: none)"), 1, all)
  assertEqual(count(lines, "[Lifecycle]"), 2, all)
  assertEqual(count(lines, "[State] stand-down"), 1, all)
  assertEqual(count(lines, "[State] stand-up"), 1, all)
  assertEqual(count(lines, "holds:"), 2, "only the library's lines name the holds:\n" .. all)
  local down = first(lines, "[State] stand-down")
  assertTrue(down:match("%d+ deferral%(s%) canceled") ~= nil, down)
  -- With logging on, the stand-up's dependency line goes through the at-enable queue and so lands
  -- at once, right after the edge.
  assertEqual(count(lines, "[State] dependencies: "), 1, all)
  local deps = first(lines, "[State] dependencies: ")
  assertTrue(deps:find("price providers: none", 1, true) ~= nil, deps)
  assertTrue(deps:find("latch: LibKa0s-Lifecycle-1.0", 1, true) ~= nil, deps)
end)

-- ── state at enable: the console's at-enable queue (DebugLogGates 1) ─────────────────────────

--- Turn logging on through the console's one seam, as `/lh debug on` does, and return the lines it
--- wrote, from the enable bracket on. Chat is swallowed; the flag is put back afterwards.
local function enableAndRead(D)
  local before = #D.buffer
  quietChat(function() D:SetEnabled(true) end)
  local lines = {}
  for i = before + 1, #D.buffer do lines[#lines + 1] = D.buffer[i] end
  quietChat(function() D:SetEnabled(false) end)
  return lines
end

test("coverage: a stand-up with logging off holds its dependency line, and `debug on` writes it after [Init]", function()
  -- red under: the dependency line on the gated sink (the load-time stand-up runs from OnEnable
  -- with the session-only flag off, so the line never landed: debug-logging-§8, Dependencies).
  local D, savedFlag = NS.DebugLog, NS.State.debug
  NS.State.debug = false
  quietChat(function()
    NS.Schema:Set("settings.enabled", false)
    NS.Schema:Set("settings.enabled", true)
  end)
  local lines = enableAndRead(D)
  NS.State.debug = savedFlag
  local all = table.concat(lines, "\n")
  local initAt, depsAt
  for i, l in ipairs(lines) do
    if not initAt and l:find("[Init] ", 1, true) then initAt = i end
    if l:find("[State] dependencies: price providers: none; latch: LibKa0s-Lifecycle-1.0", 1, true) then
      assertTrue(depsAt == nil, "the held line was written twice:\n" .. all)
      depsAt = i
    end
  end
  assertTrue(depsAt ~= nil, "the held dependency line did not land:\n" .. all)
  assertTrue(initAt ~= nil and initAt < depsAt, "held lines follow the [Init] summary:\n" .. all)
  -- One-shot: a second `debug on` has nothing held to write.
  assertEqual(count(enableAndRead(D), "[State] dependencies: "), 0, "the queue is one-shot")
end)

test("coverage: an event name this client refuses is held for `debug on`, once per name", function()
  -- red under: the [Init] refusal line on the gated sink, which the load-time registrations meet
  -- with logging off. The name is client state, so it waits in the at-enable queue.
  local D, savedFlag = NS.DebugLog, NS.State.debug
  NS.State.debug = false
  local rejected = {}
  local target = { RegisterEvent = function() error("refused", 0) end }
  NS.SafeRegisterEvent(target, "LH_COVERAGE_NO_SUCH_EVENT", function() end, rejected)
  NS.SafeRegisterEvent(target, "LH_COVERAGE_NO_SUCH_EVENT", function() end, rejected)
  local lines = enableAndRead(D)
  NS.State.debug = savedFlag
  assertEqual(count(lines, "[Init] event LH_COVERAGE_NO_SUCH_EVENT refused by this client"), 1,
    table.concat(lines, "\n"))
end)

test("coverage: with logging off, an edge builds nothing of the host's and writes nothing", function()
  -- The library builds its own [Lifecycle] line and hands it to the sink, which drops it at the
  -- gate; everything else is the host's, and none of it may reach the sink with logging off.
  local saved, tags = NS.Debug, {}
  NS.Debug = function(tag) tags[#tags + 1] = tostring(tag) end
  NS.State.debug = false
  quietChat(function()
    NS.Schema:Set("settings.enabled", false)
    NS.Schema:Set("settings.enabled", true)
  end)
  NS.Debug = saved
  for _, tag in ipairs(tags) do
    assertEqual(tag, "Lifecycle", "a host line reached the sink with logging off")
  end
  local D, before = NS.DebugLog, #NS.DebugLog.buffer
  quietChat(function()
    NS.Schema:Set("settings.enabled", false)
    NS.Schema:Set("settings.enabled", true)
  end)
  assertEqual(#D.buffer, before, "the real sink wrote a line with logging off")
end)

-- ── refusals, each naming its guard ──────────────────────────────────────────────────────────

test("coverage: while stood down, a hook's stamp, an open and a feature verb each name the guard", function()
  -- red under: dropping the gated line from Attribution:Stamp's stood-down return or from B:Show's
  -- stood-down return, or dropping `debug` from the Slash descriptor (settings/Slash.lua), whose
  -- disabled gate then refuses in chat only. The report is "nothing happened"; each line is the
  -- answer. The [Cmd] line is the library's (Slash minor 18); a host copy would be a second one.
  local live = {}
  for _, v in ipairs(M.LibStub("LibKa0s-Slash-1.0").LIVE_VERBS) do live[v:lower()] = true end
  live.profile = true
  local verb
  for _, entry in ipairs(NS.COMMANDS) do
    if not live[entry[1]] then verb = entry[1]; break end
  end
  assertTrue(verb ~= nil, "NS.COMMANDS carries no feature verb to refuse")
  local lines = whileDisabled(function()
    NS.Attribution:Stamp("VENDOR", nil, "CERTAIN", "vendor-buy")
    NS.Browser:Show()
    NS.Slash:OnSlash(verb)
  end)
  assertEqual(count(lines, "[Attr] stamp VENDOR ignored: stood down"), 1, table.concat(lines, "\n"))
  assertEqual(count(lines, "[UI] open refused: stood down"), 1, table.concat(lines, "\n"))
  assertEqual(count(lines, "[Cmd] refused " .. verb .. ": disabled"), 1, table.concat(lines, "\n"))
  assertEqual(count(lines, "[Cmd]"), 1, "one refusal, one line:\n" .. table.concat(lines, "\n"))
end)

test("coverage: while disabled, a live verb logs no refusal and a typo is the unknown-verb line", function()
  -- A live verb runs; a typo is not the disabled gate's refusal (slash-commands-§3) but the
  -- dispatcher's unknown-verb refusal, its own one line.
  local lines = whileDisabled(function()
    NS.Slash:OnSlash("version")
    NS.Slash:OnSlash("nosuchverb")
  end)
  local all = table.concat(lines, "\n")
  assertEqual(count(lines, "[Cmd] refused nosuchverb: unknown verb"), 1, all)
  assertEqual(count(lines, "[Cmd]"), 1, all)
  assertEqual(count(lines, "[Cmd] refused version"), 0, all)
end)

test("coverage: the library's own lines land in this addon's console, once each", function()
  -- Through the REAL sink and the real buffer, not a stand-in: what a player copies out. A Slash
  -- refusal (Slash minor 18) and a Lifecycle edge (Lifecycle minor 3) each land as exactly one line.
  local D, savedFlag = NS.DebugLog, NS.State.debug
  NS.State.debug = true
  local before = #D.buffer
  local ok, err = pcall(quietChat, function()
    NS.Slash:OnSlash("get")
    NS.Schema:Set("settings.enabled", false)
    NS.Schema:Set("settings.enabled", true)
  end)
  NS.State.debug = savedFlag
  if not ok then error(err, 0) end
  local lines = {}
  for i = before + 1, #D.buffer do lines[#lines + 1] = D.buffer[i] end
  local all = table.concat(lines, "\n")
  assertEqual(count(lines, "[Cmd] refused get: usage"), 1, all)
  assertEqual(count(lines, "[Lifecycle] stood down: added disabled (holds: disabled)"), 1, all)
  assertEqual(count(lines, "[Lifecycle] stood up: released disabled (holds: none)"), 1, all)
  assertEqual(count(lines, "[Cmd]"), 1, all)
end)

test("coverage: an Options combat-lock refusal is the library's one [Cfg] line in this console", function()
  -- red under: dropping `debug` from the Options descriptor (settings/OptionsSetup.lua), which
  -- leaves the combat lock's refusals (Options minor 27) unlogged; or a host line beside it, which
  -- logs the one refusal twice (debug-logging-§4, "The library's own lines"). Through the REAL sink
  -- and buffer, as the Slash and Lifecycle case above. The mock's InCombatLockdown answers true for
  -- the call, so the page's Defaults (O.RestoreDefaults) is refused at the lock and writes nothing.
  local O, D, savedFlag = NS.Options, NS.DebugLog, NS.State.debug
  local pages = O.__pages()
  assertTrue(pages[1] ~= nil and pages[1].key ~= nil, "no Options page to refuse on")
  local pageKey = pages[1].key
  local realCombat = M.InCombatLockdown
  M.InCombatLockdown = function() return true end
  NS.State.debug = true
  local before = #D.buffer
  local ok, err = pcall(quietChat, function() O.RestoreDefaults(pageKey) end)
  M.InCombatLockdown, NS.State.debug = realCombat, savedFlag
  if not ok then error(err, 0) end
  local lines = {}
  for i = before + 1, #D.buffer do lines[#lines + 1] = D.buffer[i] end
  local all = table.concat(lines, "\n")
  assertEqual(count(lines, "[Cfg] defaults " .. tostring(pageKey) .. " refused (in combat)"), 1, all)
  assertEqual(count(lines, "[Cfg]"), 1, "one refusal, one line, no host copy:\n" .. all)
end)

test("coverage: the visibility refusal and the visibility hide name the mode", function()
  -- red under: dropping the [UI] line from B:Show's visibility refusal or from B:ApplyVisibility.
  local s = NS.db.profile.settings
  local saved = s.visibility
  local lines = capture(function()
    quietChat(function()
      s.visibility = "never"
      NS.Browser:Show()
      s.visibility = "always"
      NS.Browser:Show()
      s.visibility = "outOfCombat"
      NS.Browser:ApplyVisibility(true)
    end)
  end)
  s.visibility = saved
  NS.Browser:Hide()
  assertEqual(count(lines, "[UI] open refused: visibility=never"), 1, table.concat(lines, "\n"))
  assertEqual(count(lines, "[UI] window hidden by visibility=outOfCombat (combat=true)"), 1,
    table.concat(lines, "\n"))
end)

test("coverage: a refused schema write is one [Set] line with the seam's reason", function()
  -- red under: dropping traceRefusal from S:Set (settings/Schema.lua). The library prints the
  -- refusal to chat and logs only accepted writes.
  local lines = capture(function() NS.Schema:Set("settings.nosuchthing", 1) end)
  assertEqual(#lines, 1, table.concat(lines, "\n"))
  assertEqual(lines[1], "[Set] settings.nosuchthing rejected: unknown path: settings.nosuchthing")
end)

test("coverage: a currency line refused before it names a currency says why", function()
  -- red under: bare returns for the recordCurrency and unresolved-link guards in
  -- Collector:OnChatMsgCurrency, or running the recordCurrency check before the self-parse (the
  -- first call below is not a self line and must log nothing even with capture off). Since the gain
  -- feed (#38, T10) the record switch is read after the line resolves to a listed currency, so the
  -- switch's case carries a real one.
  local C, U, Cp = NS.Collector, NS.Util, NS.Compat
  local realParse, realInfo = U.ParseSelfCurrency, Cp.GetCurrencyInfoFromLink
  local lines = capture(function()
    NS.db.profile.settings.recordCurrency = false
    C:RefreshUpvalues()
    C:OnChatMsgCurrency(nil, "not a currency line")
    U.ParseSelfCurrency = function() return "|cffffffff|Hcurrency:3008::|h[Valorstones]|h|r", 1 end
    C:OnChatMsgCurrency(nil, "anything")
    NS.db.profile.settings.recordCurrency = true
    C:RefreshUpvalues()
    Cp.GetCurrencyInfoFromLink = function() return nil end
    C:OnChatMsgCurrency(nil, "anything")
  end)
  U.ParseSelfCurrency, Cp.GetCurrencyInfoFromLink = realParse, realInfo
  assertEqual(count(lines, "[Drop] currency line reason=recordCurrency-off"), 1, table.concat(lines, "\n"))
  assertEqual(count(lines, "[Drop] currency line reason=unresolved-link"), 1, table.concat(lines, "\n"))
end)

test("coverage: a reputation change not written says why, only while logging", function()
  -- red under: a bare return for a guard in modules/Reputation.lua's repEvent, or a [Drop] line
  -- written with logging off. tests/test_reputation.lua walks every reason; this pins the gate.
  local R = NS.Reputation
  local savedFlag = NS.State.debug
  NS.State.debug = false
  local quiet = {}
  local saved = NS.Debug
  NS.Debug = function(tag) quiet[#quiet + 1] = tag end
  R:OnStandingChanged(nil, nil)
  R:OnStandingChanged(nil, 987654)
  NS.Debug, NS.State.debug = saved, savedFlag
  assertEqual(#quiet, 0, "a [Drop] line was built with logging off")
  local lines = capture(function()
    R:OnStandingChanged(nil, nil)
    R:OnStandingChanged(nil, 987654)
  end)
  assertEqual(table.concat(lines, "\n"), "[Drop] rep reason=no-id\n[Drop] rep 987654 reason=unreadable")
end)

test("coverage: an appearance change not written says why, only while logging", function()
  -- red under: a bare return for a guard in modules/Appearance.lua's appearanceEvent, or a [Drop]
  -- line written with logging off. tests/test_appearance.lua walks every reason; this pins the gate.
  local A = NS.Appearance
  local savedFlag = NS.State.debug
  NS.State.debug = false
  local quiet = {}
  local saved = NS.Debug
  NS.Debug = function(tag) quiet[#quiet + 1] = tag end
  A:OnSourceAdded(nil, nil)
  A:OnSourceRemoved(nil, "77")
  NS.Debug, NS.State.debug = saved, savedFlag
  assertEqual(#quiet, 0, "a [Drop] line was built with logging off")
  local lines = capture(function()
    A:OnSourceAdded(nil, nil)
    A:OnSourceRemoved(nil, "77")
  end)
  assertEqual(table.concat(lines, "\n"), "[Drop] appearance reason=no-id\n[Drop] appearance reason=no-id")
end)

test("coverage: a container use logs only the spell-targeting refusal, never a non-loot item", function()
  -- red under: restoring the per-use [Open] line (a merchant sale or a bag addon's bulk action is
  -- one UseContainerItem per item, debug-logging-§9), or dropping the targeting refusal.
  local Cp = NS.Compat
  local origHas, origTgt = Cp.ContainerItemHasLoot, Cp.IsSpellTargeting
  local lines = capture(function()
    Cp.ContainerItemHasLoot = function() return false end
    for slot = 1, 10 do NS.Attribution:OnContainerItemUse(0, slot) end
    Cp.ContainerItemHasLoot = function() return true end
    Cp.IsSpellTargeting = function() return true end
    NS.Attribution:OnContainerItemUse(0, 1)
  end)
  Cp.ContainerItemHasLoot, Cp.IsSpellTargeting = origHas, origTgt
  assertEqual(#lines, 1, table.concat(lines, "\n"))
  assertEqual(lines[1], "[Open] container use bag=0 slot=1 ignored: spell targeting")
end)

-- ── errors caught, deferred work, data mutations ─────────────────────────────────────────────

test("coverage: a price provider that raises is one [AHPrice] line per distinct error", function()
  -- red under: dropping traceFetchError (the pcall then costs nothing visible at all), or its
  -- DebugOnce gate (the same fault repeats on every kept loot line).
  -- Planted and restored through a table walk, as tests/test_auctionprice.lua's withGlobals does.
  local plant = { Auctionator = { API = { v1 = {
    GetAuctionPriceByItemID = function() error("coverage-boom", 0) end } } } }
  local saved = {}
  for k, v in pairs(plant) do saved[k] = _G[k]; _G[k] = v end
  local ok, lines = pcall(capture, function()
    for _ = 1, 5 do NS.AuctionPrice:GatherAll("|Hitem:1|h[x]|h", 1) end
  end)
  for k in pairs(plant) do _G[k] = saved[k] end
  if not ok then error(lines, 0) end
  assertEqual(count(lines, "[AHPrice] auctionator fetch failed: coverage-boom"), 1, table.concat(lines, "\n"))
end)

test("coverage: the deferred bound repair's end names done or gave up, with the real attempt", function()
  -- red under: the old line, which read the attempt AFTER the clear and so ended every job on
  -- "attempt 0" with no word for whether it finished or gave up.
  local g = NS.db.global
  local savedHistory, savedPending, savedAttempts = g.history, g.boundRepairPending, g.boundRepairAttempts
  local Cp, I = NS.Compat, NS.Item
  local realBind, realLoad = Cp.ItemBindState, I.LoadItem
  local lines = capture(function()
    g.history, g.boundRepairPending, g.boundRepairAttempts = {}, true, nil
    NS.Database:RepairBoundStates()
    Cp.ItemBindState = function() return nil, false end
    I.LoadItem = function() end
    g.history = { { itemID = 1, bound = "BOE" } }
    g.boundRepairPending, g.boundRepairAttempts = true, 9
    NS.Database:RepairBoundStates()
  end)
  Cp.ItemBindState, I.LoadItem = realBind, realLoad
  g.history, g.boundRepairPending, g.boundRepairAttempts = savedHistory, savedPending, savedAttempts
  assertEqual(count(lines, "(attempt 1, done)"), 1, table.concat(lines, "\n"))
  assertEqual(count(lines, "1 pending, 1 candidates (attempt 10, gave up)"), 1, table.concat(lines, "\n"))
end)

test("coverage: a prune with retention Always says it skipped", function()
  local g = NS.db.global
  local saved = g.retentionDays
  local lines = capture(function()
    g.retentionDays = 0
    NS.Database:PruneOld()
  end)
  g.retentionDays = saved
  assertEqual(lines[1], "[Prune] skipped: retention is Always")
end)

test("coverage: a filter-list edit names the act and all three list sizes", function()
  -- red under: the old _notify, which printed two sizes and no act, so an add and a remove
  -- read the same.
  local lines = capture(function()
    NS.Filters:AddBlacklist(987654)
    NS.Filters:RemoveBlacklist(987654)
  end)
  local add, remove = first(lines, "[Filters] add blacklist 987654:"),
    first(lines, "[Filters] remove blacklist 987654:")
  assertTrue(add ~= nil and add:match("blacklist=%d+ whitelist=%d+ currency=%d+$") ~= nil, tostring(add))
  assertTrue(remove ~= nil, table.concat(lines, "\n"))
end)

-- ── quiet steady state (debug-logging-§9) ────────────────────────────────────────────────────

test("coverage: N table repaints with nothing changed log one [Table] line, and a real change logs", function()
  -- red under: dropping the change gate from BrowserTable:Refresh. A coalesced RecordAdded in test
  -- mode, a resize and a no-op HistoryChanged all repaint an identical summary.
  local B, BT = NS.Browser, NS.BrowserTable
  quietChat(function() B:Show() end)
  assertTrue(BT.frame ~= nil, "the History table did not attach")
  local savedSort, savedAsc = BT.sortKey, BT.sortAsc
  local lines = capture(function()
    BT.ResetRenderTrace()
    for _ = 1, 10 do BT:Refresh() end
  end)
  assertEqual(count(lines, "[Table]"), 1, table.concat(lines, "\n"))
  local changed = capture(function() BT:SetSort(BT.sortKey) end)   -- flips the direction
  assertEqual(count(changed, "[Table]"), 1, "a real change must still log: " .. table.concat(changed, "\n"))
  BT.sortKey, BT.sortAsc = savedSort, savedAsc
  BT:Refresh()
  B:Hide()
end)

test("coverage: each open of the History window logs its render once, even when unchanged", function()
  -- red under: dropping ResetRenderTrace from the window's OnShow, which would leave an open that
  -- matches the last summary with no [Table] line at all. The mock's Show does not run OnShow, so
  -- each open fires it first, as the client does from inside f:Show().
  local B = NS.Browser
  quietChat(function() B:Show(); B:Hide() end)   -- the window exists before the first counted open
  local function open()
    B:GetWindow():__fire("OnShow")
    B:Show()
    B:Hide()
  end
  local lines = capture(function() quietChat(function() open(); open() end) end)
  assertEqual(count(lines, "[Table]"), 2, table.concat(lines, "\n"))
end)

test("coverage: N Insights recomputes with nothing changed log one [Insights] line", function()
  -- red under: dropping the change gate from Analytics:Refresh. The live refresh rides every
  -- coalesced RecordAdded while the tab is up, and a loot the filter does not match changes nothing.
  local A = NS.Analytics
  local savedContent, savedCards, savedLayout = A.content, A.UpdateCards, A.Layout
  A.content, A.UpdateCards, A.Layout = A.content or {}, function() end, function() end
  local lines = capture(function()
    A.ResetRenderTrace()
    for _ = 1, 10 do A:Refresh() end
  end)
  A.content, A.UpdateCards, A.Layout = savedContent, savedCards, savedLayout
  assertEqual(count(lines, "[Insights]"), 1, table.concat(lines, "\n"))
end)

test("coverage: a console Clear re-arms the change gates, so the next pass logs over an empty console", function()
  -- red under: a hand-rolled memo in place of the console's DebugOnce / DebugChanged (a file-local
  -- seen-set or last-line string survives a Clear, so the first pass after it writes nothing and
  -- the player copies an empty console). The gates are the console's (DebugLogGates 1), and Clear
  -- re-arms them.
  local plant = { Auctionator = { API = { v1 = {
    GetAuctionPriceByItemID = function() error("rearm-boom", 0) end } } } }
  local saved = {}
  for k, v in pairs(plant) do saved[k] = _G[k]; _G[k] = v end
  local A = NS.Analytics
  local savedContent, savedCards, savedLayout = A.content, A.UpdateCards, A.Layout
  A.content, A.UpdateCards, A.Layout = A.content or {}, function() end, function() end
  local function pass()
    return capture(function()
      NS.AuctionPrice:GatherAll("|Hitem:1|h[x]|h", 1)
      A:Refresh()
    end)
  end
  local ok, err = pcall(function()
    pass()                               -- arms both keys
    local quiet = pass()
    assertEqual(count(quiet, "[AHPrice] auctionator fetch failed: rearm-boom"), 0, table.concat(quiet, "\n"))
    assertEqual(count(quiet, "[Insights]"), 0, table.concat(quiet, "\n"))
    NS.DebugLog:Clear()
    local again = pass()
    assertEqual(count(again, "[AHPrice] auctionator fetch failed: rearm-boom"), 1, table.concat(again, "\n"))
    assertEqual(count(again, "[Insights]"), 1, table.concat(again, "\n"))
  end)
  for k in pairs(plant) do _G[k] = saved[k] end
  A.content, A.UpdateCards, A.Layout = savedContent, savedCards, savedLayout
  if not ok then error(err, 0) end
end)

-- ── the test-mode material effect ────────────────────────────────────────────────────────────

test("coverage: test mode's start, combat stop and refusal are one [Table] line each", function()
  -- red under: dropping traceTestMode (nothing else in the log says the rows are samples) or the
  -- refusal line.
  local BT = NS.BrowserTable
  local savedCombat = M.__inCombat
  local lines = capture(function()
    quietChat(function()
      BT:SetTestMode(true)
      BT:EndTestModeForCombat()
      M.__inCombat = true
      BT:SetTestMode(true)
    end)
  end)
  M.__inCombat = savedCombat
  if BT.testMode then BT:SetTestMode(false) end
  NS.Browser:Hide()
  assertTrue(first(lines, "[Table] test mode on: ") ~= nil, table.concat(lines, "\n"))
  assertEqual(count(lines, "[Table] test mode off (combat started)"), 1, table.concat(lines, "\n"))
  assertEqual(count(lines, "[Table] test mode refused: "), 1, table.concat(lines, "\n"))
end)

-- ── the simulator's [Sim] lines ──────────────────────────────────────────────────────────────

test("coverage: a refused simulation start is one [Sim] line with logging on, and none with it off", function()
  -- red under: an ungated debug() in modules/Sim.lua (a [Sim] line built with logging off), or
  -- dropping the refusal line, which leaves a start that never happened unexplained in the log.
  local saved = NS.State.loginSettled
  NS.State.loginSettled = false
  local lines = capture(function() quietChat(function() NS.Sim:Start({ scenario = "loot" }) end) end)
  local savedDebug, tags = NS.Debug, {}
  NS.Debug = function(tag) tags[#tags + 1] = tostring(tag) end
  NS.State.debug = false
  quietChat(function() NS.Sim:Start({ scenario = "loot" }) end)
  NS.Debug = savedDebug
  NS.State.loginSettled = saved
  assertTrue(not NS.Sim:IsActive(), "the start was refused")
  assertEqual(count(lines, "[Sim] refused: A simulation cannot start until login has settled"), 1,
    table.concat(lines, "\n"))
  assertEqual(#tags, 0, "a [Sim] line reached the sink with logging off: " .. table.concat(tags, ", "))
end)

test("coverage: the farm session logs one [Farm] line per edge and none per gain", function()
  -- debug-logging-§8/§9 (farm spec §11.4): start, pause (reason), resume, finish (reason, lines,
  -- value), discard and a refusal each once; a tallied gain is the per-gain stream and logs nothing.
  local F, g = NS.Farm, NS.db.global
  local saved = g.farm
  g.farm = {}
  local lines
  local ok, err = pcall(function()
    quietChat(function()
      lines = capture(function()
        F:Start()
        F:Start()
        local gain = NS.GainFeed:Begin("GOLD")
        gain.qty, gain.source = 100, "KILL"
        NS.GainFeed:SendChat(gain)
        F:PauseVerb()
        F:ResumeVerb()
        F:FinishVerb()
        F:Start()
        F:FinishVerb()
        F:PauseVerb()
      end)
    end)
  end)
  if F:Active() then F:Finish("manual", os.time()) end
  NS.GainFeed:ResetState()
  g.farm = saved
  if not ok then error(err, 0) end
  local all = table.concat(lines, "\n")
  assertEqual(count(lines, "[Farm] start #1"), 1, all)
  assertEqual(count(lines, "[Farm] refused start: session #1 is open"), 1, all)
  assertEqual(count(lines, "[Farm] pause #1 (manual)"), 1, all)
  assertEqual(count(lines, "[Farm] resume #1"), 1, all)
  assertEqual(count(lines, "[Farm] finish #1 (manual): "), 1, all)
  assertEqual(count(lines, "[Farm] discard #2 (manual)"), 1, all)
  assertEqual(count(lines, "[Farm] refused: no session is open"), 1, all)
  assertEqual(count(lines, "[Farm]"), 8, "and nothing else, not one line for the gain: " .. all)
end)

-- ── the 2026-12-31 rows (docs/debug-coverage/2026-12-31/) ────────────────────────────────────

local S = dofile("tests/ledger_support.lua")

--- How many times addon file `file` calls string.format or table.concat during `fn`, with logging off:
--- what a trace would build for a line nobody reads.
local function built(file, fn)
  local n, saved, flag = 0, {}, NS.State.debug
  local function hook(tbl, name)
    local real = tbl[name]
    saved[#saved + 1] = { tbl, name, real }
    tbl[name] = function(...)
      local info = debug.getinfo(2, "S")
      if info and (info.source or ""):find(file, 1, true) then n = n + 1 end
      return real(...)
    end
  end
  hook(string, "format"); hook(table, "concat")
  NS.State.debug = false
  local ok, err = pcall(fn)
  NS.State.debug = flag
  for _, h in ipairs(saved) do h[1][h[2]] = h[3] end
  if not ok then error(err, 0) end
  return n
end

local function inCombat(on) M.InCombatLockdown = function() return on end end

test("coverage DC-1: a player's mail subject is never written; auction house mail's is", function()
  -- red under: the old line, which wrote every subject whole.
  local C = NS.Compat
  local get, is = C.GetMailHeader, C.IsAuctionHouseMail
  local function take(sender, subject, isAH)
    C.GetMailHeader = function() return sender, subject end
    C.IsAuctionHouseMail = function() return isAH end
    return capture(function() NS.Attribution:StampMail(1); NS.Attribution:Consume() end)
  end
  local ok, err = pcall(function()
    local own = table.concat(take("Friend", "private words", false), "\n")
    assertTrue(own:find("[Mail] mail-take idx=1 sender=Friend -> MAIL", 1, true), own)
    assertEqual(own:find("private words", 1, true), nil, own)
    local ah = table.concat(take("Auction House", "Auction won: Ore", true), "\n")
    assertTrue(ah:find("subject=Auction won: Ore -> AH", 1, true), ah)
  end)
  C.GetMailHeader, C.IsAuctionHouseMail = get, is
  if not ok then error(err, 0) end
end)

test("coverage DC-2: the farm lines hand their arguments over raw, so logging off builds no text", function()
  -- red under: tostring(...) around a debug argument, or the value total worked out before the gate.
  local dc2 = { "Farm", "FarmAuto", "FarmAutoNotice", "FarmDetails", "FarmOffer", "FarmSessions", "Sim" }
  for _, name in ipairs(dc2) do
    local f = assert(io.open("modules/" .. name .. ".lua", "rb"))
    local src = f:read("*a"); f:close()
    local n = 0
    for line in src:gmatch("[^\n]+") do
      if line:match("^%s*debug%(") then
        n = n + 1
        assertEqual(line:find("tostring(", 1, true), nil, name .. ": " .. line)
      end
    end
    assertTrue(n > 0, name .. " has no debug line to check")
  end
  local asked, real = 0, NS.FarmModel.Value
  local g, F = NS.db.global, NS.Farm
  local savedFarm = g.farm
  NS.FarmModel.Value = function(...) asked = asked + 1; return real(...) end
  g.farm = { nextId = 1, sessions = {} }
  local ok, err = pcall(quietChat, function()
    NS.State.debug = false
    F:Start()
    local before = asked
    F:PauseVerb()
    assertEqual(asked, before, "a pause works out no value")
    F:Finish("manual", os.time())
  end)
  if F:Active() then F:Finish("manual", os.time()) end
  NS.FarmModel.Value, g.farm = real, savedFarm
  if not ok then error(err, 0) end
end)

S.case("coverage DC-3: the flush line names the rows, the refusals with their setting, and stays one line", function()
  -- red under: `flush: N holder(s) changed` alone, which left "why did this loss write no row" open.
  S.reset()
  S.setBag(0, { [1] = { itemID = 501, link = "L501", count = 9 } }); M.__money = 10000
  S.genesis()
  local settings = NS.db.profile.settings
  local lines = capture(function()
    NS.db.profile.blacklist = { [502] = true }
    settings.recordGold = false
    S.setBag(0, { [1] = { itemID = 501, link = "L501", count = 7 }, [2] = { itemID = 502, link = "L502", count = 1 } })
    M.__money = 5000
    for _, p in ipairs({ "bags", "money" }) do S.R():MarkDirty(p) end
    S.R():Flush()
    if S.R()._holdSince then M.__now = M.__now + 60; S.R():Flush() end
  end)
  settings.recordGold, NS.db.profile.blacklist = true, {}
  local all = table.concat(lines, "\n")
  local flush = first(lines, "[Holdings] flush: 1 holder(s) changed; ")
  assertTrue(flush, all)
  assertEqual(count(lines, "[Holdings] flush:"), 1, all)
  assertTrue(flush:find("OUT 501 x2 ", 1, true), flush)
  assertTrue(flush:find("gold -5000 (recordGold off)", 1, true), flush)
  assertTrue(flush:find("502 +1 (blacklist)", 1, true), flush)
  local quiet = capture(function() for _ = 1, 50 do S.R():MarkDirty("bags"); S.R():Flush() end end)
  assertEqual(count(quiet, "[Holdings]"), 0, "50 unchanged scans write nothing: " .. table.concat(quiet, "\n"))
end)

S.case("coverage DC-3: a long flush names ten rows and counts the rest, and logging off builds nothing", function()
  -- red under: an uncut list, or a list built before the gate.
  S.reset()
  S.genesis()
  local function fill(from)
    local bag = {}
    for i = 1, 14 do bag[i] = { itemID = from + i, link = "L" .. (from + i), count = 1 } end
    S.setBag(0, bag)
    S.R():MarkDirty("bags"); S.R():Flush()
    if S.R()._holdSince then M.__now = M.__now + 60; S.R():Flush() end
  end
  local lines = capture(function() fill(700) end)
  local flush = first(lines, "[Holdings] flush:")
  assertTrue(flush and flush:find("+4 more", 1, true), table.concat(lines, "\n"))
  assertEqual(built("modules/Reconciler.lua", function() fill(730) end), 0, "a scan that writes 28 rows, logging off")
end)

S.case("coverage DC-4: Forget this character says what it did, or why it refused", function()
  -- red under: the silent NS.Reconciler:ForgetHolder.
  S.reset(); S.genesis()
  local alt = T.nameKey("Dcalt")
  NS.Holdings:ApplyContainer(alt, "bags", { [5] = 1 }, {}, 1)
  local lines = capture(function()
    assertTrue(NS.Reconciler:ForgetHolder(alt))
    NS.Reconciler:ForgetHolder(alt)
    NS.Reconciler:ForgetHolder(S.me())
    NS.Reconciler:ForgetHolder(NS.Constants.WARBAND_HOLDER)
  end)
  local all = table.concat(lines, "\n")
  assertEqual(count(lines, "[Data] forgot " .. alt .. ": holdings yes, "), 1, all)
  assertEqual(count(lines, "[Data] forget " .. alt .. " refused: nothing stored"), 1, all)
  assertEqual(count(lines, "refused: current"), 1, all)
  assertEqual(count(lines, "refused: warband"), 1, all)
end)

S.case("coverage DC-6: a scan held by combat says so once, and once when it ran", function()
  -- red under: the silent combat hold; or a line per held event, or per pull that moved nothing.
  S.reset()
  S.setBag(0, { [1] = { itemID = 601, link = "L601", count = 3 } })
  S.genesis()
  local R = S.R()
  NS.DebugForget("Holdings.held.combat")
  local lines = capture(function()
    inCombat(true)
    for _ = 1, 5 do R:MarkDirty("bags"); R:Flush() end
    M.__now = M.__now + 31
    S.setBag(0, { [1] = { itemID = 601, link = "L601", count = 1 } })
    inCombat(false)
    R:Flush()
  end)
  local all = table.concat(lines, "\n")
  assertEqual(count(lines, "[Holdings] scan held: combat"), 1, all)
  assertEqual(count(lines, "[Holdings] held scan ran after 31 s (combat)"), 1, all)
  local quiet = capture(function()
    for _ = 1, 30 do
      inCombat(true); R:MarkDirty("bags"); R:Flush()
      inCombat(false); R:Flush()
    end
  end)
  assertTrue(count(quiet, "[Holdings]") <= 2, "30 pulls that change nothing: " .. table.concat(quiet, "\n"))
end)

S.case("coverage DC-6: a scan held by a loading bank, and a login scan held by combat, each say when they end", function()
  -- red under: either hold without its pair of lines.
  S.reset()
  local TAB2 = T.bagIndex("CharacterBankTab_2")
  S.setBag(0, { [1] = { itemID = 191, link = "L191", count = 3 } })
  S.genesis()
  S.setBag(6, { [1] = { itemID = 7, link = "L7", count = 5 } })
  S.setBag(TAB2, { [1] = { itemID = 8, link = "L8", count = 2 } })
  local R = S.R()
  local function closeBank() R:OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", NS.Compat.InteractionType("Banker")) end
  S.show("Banker"); R:Flush(); closeBank()
  local lines = capture(function()
    M.__now = 200
    M.__bags[TAB2], M.__bagSlots[TAB2] = nil, 0
    S.show("Banker"); R:Flush(); R:Flush()
    M.__now = 202
    S.setBag(TAB2, { [1] = { itemID = 8, link = "L8", count = 2 } })
    R:OnEvent("BAG_CONTAINER_UPDATE"); R:Flush()
  end)
  closeBank()
  local all = table.concat(lines, "\n")
  assertEqual(count(lines, "[Holdings] scan held: bank loading"), 1, all)
  assertEqual(count(lines, "[Holdings] held scan ran after 2 s (bank loading)"), 1, all)
  local started = R._sessionStarted
  local login = capture(function()
    inCombat(true); R:LoginScan(); R:LoginScan()
    inCombat(false); R:LoginScan()
  end)
  R._sessionStarted = started
  local text = table.concat(login, "\n")
  assertEqual(count(login, "[Holdings] login scan held: combat"), 1, text)
  assertEqual(count(login, "[Holdings] held login scan runs now, combat is over"), 1, text)
end)

S.case("coverage DC-6: a change held for its other half names it, and the pass that ends it says how long", function()
  -- red under: the silent settle hold (R:DecideHold).
  S.reset()
  S.setBag(0, { [1] = { itemID = 801, link = "L801", count = 5 } })
  S.genesis()
  local R = S.R()
  local lines = capture(function()
    R.readable.mail = true
    S.setBag(0, {})
    R:MarkDirty("bags"); R:Flush(); R:Flush()
    M.__now = M.__now + 30
    R:Flush()
  end)
  R.readable.mail = nil
  local all = table.concat(lines, "\n")
  assertEqual(count(lines, "[Holdings] change held for its other half: 801 -5"), 1, all)
  local flush = first(lines, "[Holdings] flush:")
  assertTrue(flush and flush:find("; held 30.0 s", 1, true), all)
end)

test("coverage DC-6: login work and the key binding check held by combat say so once and when they end", function()
  -- red under: NS.AfterOutOfCombat or the binding repair waiting without a word.
  local real, after, frame = M.InCombatLockdown, NS.After, {}
  NS.After = function(_, fn) frame[#frame + 1] = fn; return {} end
  local ran = 0
  local ok, err = pcall(function()
    -- End whatever hold an earlier suite left behind, so the first line below is a new one.
    inCombat(true); NS.AfterOutOfCombat(1, function() end); frame[1]()
    inCombat(false); frame[1](); frame = {}
    local lines = capture(function()
      inCombat(true)
      NS.AfterOutOfCombat(1, function() ran = ran + 1 end)
      NS.AfterOutOfCombat(1, function() ran = ran + 1 end)
      for _ = 1, 3 do local now = frame; frame = {}; for _, fn in ipairs(now) do fn() end end
      inCombat(false)
      local now = frame; frame = {}
      for _, fn in ipairs(now) do fn() end
    end)
    local all = table.concat(lines, "\n")
    assertEqual(ran, 2, all)
    assertEqual(count(lines, "[State] login work held: combat"), 1, all)
    assertEqual(count(lines, "[State] held login work runs now, combat is over"), 1, all)
    NS.__bindingRepairDone = nil   -- once per session: an earlier suite's world entry took it
    local keys = capture(function()
      inCombat(true); NS.RepairBindingChords()
      inCombat(false); M.__fireEvent("PLAYER_REGEN_ENABLED")
    end)
    assertEqual(count(keys, "[State] key binding check held: combat"), 1, table.concat(keys, "\n"))
    assertEqual(count(keys, "[State] held key binding check ran: no key to move"), 1, table.concat(keys, "\n"))
  end)
  M.InCombatLockdown, NS.After = real, after
  if not ok then error(err, 0) end
end)

-- ── the pages' summaries (DC-5, DC-12) and the filters by name (DC-9) ─────────────────────────

local up = T.upFirst(test)

--- Run `fn(B)` with the History window open and put its tab and the settings under test back.
local function withWindow(fn)
  local B, s = NS.Browser, NS.db.profile.settings
  local tab, track, gold = nil, s.trackLedger, s.recordGold
  local ok, err = pcall(function()
    B:Show()
    tab = B:ActiveTab()
    fn(B, s)
  end)
  s.trackLedger, s.recordGold = track, gold
  if tab then B:SelectTab(tab) end
  B:Hide()
  if not ok then error(err, 0) end
end

up("coverage DC-5: the Timeline, Gold and Farm pages each write one summary, and none for an unchanged repaint", function()
  -- red under: a page that opens on "tab -> Timeline" alone; or an ungated line per repaint.
  local pages = {
    { "timeline", function() NS.Timeline:Refresh() end },
    { "gold summary", function() NS.GoldTab:Refresh() end },
    { "gold income", function() NS.GoldIncome:Refresh() end },
    { "gold history", function() NS.GoldHistory:Refresh() end },
    { "gold insights", function() NS.GoldInsights:Refresh() end },
    { "farm tab", function() NS.FarmTab:Refresh() end },
    { "holdings", function() NS.HoldingsTab:Refresh() end },
  }
  withWindow(function(B, s)
    for _, name in ipairs({ "Timeline", "Gold Summary", "Gold Income", "Gold History", "Gold Insights", "Farm", "Holdings" }) do
      if B._tabSpec(name) then B:SelectTab(name) end
    end
    for _, page in ipairs(pages) do
      B.ResetPageTraces()
      local lines = capture(function() for _ = 1, 100 do page[2]() end end)
      assertEqual(count(lines, "[UI] " .. page[1] .. ": "), 1, page[1] .. ": " .. table.concat(lines, "\n"))
    end
    s.recordGold = false
    for i = 2, 5 do
      local lines = capture(pages[i][2])
      assertEqual(count(lines, "[UI] " .. pages[i][1] .. ": empty (gold recording off)"), 1, table.concat(lines, "\n"))
    end
    s.trackLedger = false
    local off = capture(pages[1][2])
    assertEqual(count(off, "[UI] timeline: empty (ledger tracking off)"), 1, table.concat(off, "\n"))
    B.ResetPageTraces()
    assertEqual(#capture(function() NS.State.debug = false; for _, page in ipairs(pages) do page[2]() end end), 0,
      "nothing with logging off")
  end)
end)

test("coverage DC-12: an unreadable skill list writes one line until a read answers", function()
  -- red under: a [Drop] line per loading screen.
  local P, C = NS.Progress, NS.Compat
  local list, prof, combat = C.ListSkillLines, C.ProfessionSkills, C.PlayerInCombat
  local function answers(v) C.ListSkillLines = function() return v end; C.ProfessionSkills = C.ListSkillLines end
  C.PlayerInCombat = function() return false end
  local ok, err = pcall(function()
    NS.DebugForget("Progress.skillUnreadable")
    answers(nil)
    local lines = capture(function() for _ = 1, 100 do P._scan() end end)
    assertEqual(count(lines, "[Drop] skill reason=unreadable"), 1, table.concat(lines, "\n"))
    answers(true); capture(P._scan)
    answers(nil)
    assertEqual(count(capture(P._scan), "[Drop] skill reason=unreadable"), 1, "after a read that answered")
  end)
  C.ListSkillLines, C.ProfessionSkills, C.PlayerInCombat = list, prof, combat
  if not ok then error(err, 0) end
end)

test("coverage DC-9: the filters are named, never counted, and the defaults are not among them", function()
  -- red under: "filters=4" for a view nobody filtered, or the search text in the log.
  local B = NS.Browser
  local stock = B:CurrentFilter("Holdings")
  stock.text, stock.source, stock.from = nil, nil, nil
  assertEqual(B.FilterWords({}), "none")
  assertEqual(B.FilterWords({ dir = { IN = true, OUT = true, MOVE = NS.db.profile.settings.showTransfers and true or nil },
    minQuality = 2, noGold = true, char = { [NS.Util.PlayerKey()] = true } }), "none", "a fresh view")
  assertEqual(B.FilterWords({ source = { VENDOR = true }, text = "secret words", char = { Other = true } }),
    "char,search,source")
end)

-- ── list settings (DC-7), the pickers (DC-10) and the toasts (DC-11) ──────────────────────────

test("coverage DC-7: a list setting's [Set] line shows its value, cut at 200 characters, never an address", function()
  -- red under: "settings.excludedSources = table: 0x5c18...".
  local s = NS.db.profile.settings
  local sources, capd = s.excludedSources, NS.Util.DeepCopy(s.auction and s.auction.capture)
  local long = {}
  for i = 1, 60 do long["SOURCE" .. i] = true end
  local lines = capture(function()
    NS.Schema:Set("settings.excludedSources", { MAIL = true, KILL = true })
    NS.Schema:Set("settings.excludedSources", {})
    NS.Schema:Set("settings.excludedSources", long)
  end)
  NS.Schema:Set("settings.excludedSources", sources or {})
  if s.auction then s.auction.capture = capd end
  local all = table.concat(lines, "\n")
  assertEqual(count(lines, "[Set] settings.excludedSources = {KILL, MAIL}"), 1, all)
  assertEqual(count(lines, "table: 0x"), 0, all)
  for _, l in ipairs(lines) do
    if l:find("SOURCE1", 1, true) then assertTrue(#l < 260 and l:find("...", 1, true) ~= nil, l) end
  end
  for _, row in ipairs(NS.Schema.Schema) do
    if row.type == "table" and row.path then
      local v = NS.Schema:Get(row.path)
      if type(v) == "table" then
        local one = capture(function() NS.Schema:Set(row.path, NS.Util.DeepCopy(v)) end)
        assertEqual(count(one, "table: 0x"), 0, row.path .. ": " .. table.concat(one, "\n"))
      end
    end
  end
end)

up("coverage DC-10: the skin picker says when it is held, shown and closed, once each", function()
  -- red under: test mode switched on by a picker no line names.
  local O, combat = NS.Options, M.InCombatLockdown
  local realPicker = O.SkinPicker
  local seen = NS.Schema:Get("settings.appearance.pickerSeen")
  local spec
  O.SkinPicker = function(s) spec = s; return {} end
  local ok, err = pcall(function()
    NS.HideSkinPicker()
    NS.SkinPickerSpec().onClose()   -- an earlier suite's stand-in picker never closed
    NS.Schema:Set("settings.appearance.pickerSeen", false)
    local lines = capture(function()
      inCombat(true)
      NS.MaybeShowSkinPicker(); NS.MaybeShowSkinPicker()
      inCombat(false)
      M.__fireEvent("PLAYER_REGEN_ENABLED")
      NS.MaybeShowSkinPicker()
      spec.onClose()
    end)
    local all = table.concat(lines, "\n")
    assertEqual(count(lines, "[UI] skin picker held: combat"), 1, all)
    assertEqual(count(lines, "[UI] skin picker shown (first run)"), 1, all)
    assertEqual(count(lines, "[UI] skin picker closed"), 1, all)
  end)
  O.SkinPicker, M.InCombatLockdown = realPicker, combat
  NS.Schema:Set("settings.appearance.pickerSeen", seen)
  if not ok then error(err, 0) end
end)

up("coverage DC-10: the toast preset picker says when it is held, shown and closed, once each", function()
  -- red under: a picker over the game with no line in the log.
  local combat, path = M.InCombatLockdown, "settings.toasts.presetPickerSeen"
  local seen = NS.Schema:Get(path)
  local ok, err = pcall(function()
    NS.Schema:Set(path, false)
    local lines = capture(function()
      inCombat(true)
      NS.MaybeShowToastPresetPicker(); NS.MaybeShowToastPresetPicker()
      inCombat(false)
      M.__fireEvent("PLAYER_REGEN_ENABLED")
      NS.HideToastPresetPicker()
      NS.HideToastPresetPicker()
    end)
    local all = table.concat(lines, "\n")
    assertEqual(count(lines, "[UI] toast preset picker held: combat"), 1, all)
    assertEqual(count(lines, "[UI] toast preset picker shown (first run)"), 1, all)
    assertEqual(count(lines, "[UI] toast preset picker closed"), 1, all)
  end)
  M.InCombatLockdown = combat
  NS.HideToastPresetPicker()
  NS.Schema:Set(path, seen)
  if not ok then error(err, 0) end
end)

up("coverage DC-11: a gain no toast type takes says why, once; a shown one says nothing", function()
  -- red under: "[Gain] ITEM IN" and then silence.
  local TF, C, combat = NS.Toasts, NS.Constants, NS.Compat.PlayerInCombat
  local feeds = NS.db.profile.settings.toasts.feeds
  local saved = NS.Util.DeepCopy(feeds)
  local ok, err = pcall(quietChat, function()
    for _, fid in ipairs(C.TOAST_FEEDS) do feeds[fid].enabled = false end
    TF:RefreshConfig()
    local item = { kind = "ITEM", dir = "IN", id = 171276, qty = 1, quality = 1, source = "KILL", name = "Flask" }
    assertEqual(count(capture(function() TF:OnGain(item) end), "[Feed]"), 0, "no type is on")
    feeds.main.enabled, feeds.progress.enabled = true, true
    feeds.main.minQuality, feeds.main.showInCombat = 4, false
    TF:RefreshConfig()
    local lines = capture(function() TF:OnGain(item) end)
    assertEqual(count(lines, "[Feed] no toast for ITEM 171276: loot quality, progress type off"), 1, table.concat(lines, "\n"))
    feeds.main.minQuality, feeds.main.hideSources = 0, { KILL = true }
    TF:RefreshConfig()
    lines = capture(function() TF:OnGain(item) end)
    assertEqual(count(lines, "loot source hidden"), 1, table.concat(lines, "\n"))
    feeds.main.hideSources = {}
    TF:RefreshConfig()
    lines = capture(function()
      TF:OnGain(item)
      TF:OnCombatStart(); TF:OnCombatEnd()
      TF:OnCombatStart()
      for _ = 1, 40 do TF:OnGain(item) end
      TF:OnCombatEnd()
      NS.Compat.PlayerInCombat = function() return true end
      TF:Test("main")
    end)
    local all = table.concat(lines, "\n")
    assertEqual(count(lines, "[Feed] no toast"), 0, all)
    assertEqual(count(lines, "[Feed] held: combat"), 1, all)
    assertEqual(count(lines, "[Feed] released"), 1, all)
    assertEqual(count(lines, "[Feed] test refused: combat"), 1, all)
  end)
  NS.Compat.PlayerInCombat = combat
  for _, fid in ipairs(C.TOAST_FEEDS) do
    if TF:Feed(fid) then TF:Feed(fid):Clear() end
    feeds[fid] = saved[fid]
  end
  TF:RefreshConfig()
  if not ok then error(err, 0) end
end)

-- ── the documented silences (DC-13) ───────────────────────────────────────────────────────────

test("coverage DC-13: docs/debug.md lists what is not traced on purpose, each with a reason and the ruling's date", function()
  -- red under: the old heading, or a row with no date.
  local f = assert(io.open("docs/debug.md", "rb"))
  local text = f:read("*a"):gsub("\r", ""); f:close()
  local body = text:match("\n### Not traced on purpose\n(.-)\n## ")
  assertTrue(body ~= nil, "the heading")
  local rows = 0
  for row in ("\n" .. body):gmatch("\n(| [^\n]+)") do
    if not row:find("What is not traced", 1, true) then
      rows = rows + 1
      local what, why, ruled = row:match("^| (.-) | (.-) | (%d%d%d%d%-%d%d%-%d%d) |$")
      assertTrue(what ~= nil and #what > 5 and #why > 20 and ruled ~= nil, row)
    end
  end
  assertTrue(rows >= 8, "rows found: " .. rows)
end)
