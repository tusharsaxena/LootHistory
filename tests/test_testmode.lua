-- tests/test_testmode.lua — the four independent test-mode parts and the Master controls "test all"
-- act (#50, F68 and the test half of F69).
--
-- History (the History table and Insights sample, BrowserTable:SetTestMode), the toasts
-- (NS.Toasts:SetTestMode), the farm panel's running sample (NS.FarmPanel:SetTestMode) and the
-- holdings tooltip's placeholder (NS.HoldingsTip:ShowPlaceholder) each turn on and off alone. The
-- Master controls Test mode box, `state.testMode`, reads ticked only while every part is on; its set,
-- the bare `/lh test` and the launcher entry turn every part on or off together, and combat ends all.
local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local BT = NS.BrowserTable
local NAMES = { "history", "toast", "farm", "tooltip" }

local function chat(fn)
  local cf = M.DEFAULT_CHAT_FRAME
  local old, out = cf.AddMessage, {}
  cf.AddMessage = function(_, line)
    out[#out + 1] = (tostring(line):gsub("^" .. NS.PREFIX:gsub("%p", "%%%0") .. " ", ""))
  end
  local ok, err = pcall(fn)
  cf.AddMessage = old
  if not ok then error(err, 0) end
  return out
end

--- Run `fn(state, calls)` with every part's read and switch replaced by a fake over `state` (name ->
--- bool), out of combat, and put the real ones back however it ends. `calls` records each switch as
--- "name:on|off" in order.
local function withParts(start, fn)
  local saved, state, calls = {}, {}, {}
  for _, part in ipairs(BT.TEST_PARTS) do
    saved[part.name] = { part.on, part.set }
    state[part.name] = start[part.name] == true
    part.on = function() return state[part.name] end
    part.set = function(on)
      calls[#calls + 1] = part.name .. ":" .. (on and "on" or "off")
      state[part.name] = on and true or false
      return true
    end
  end
  local savedC = NS.Compat.PlayerInCombat
  NS.Compat.PlayerInCombat = function() return false end
  local ok, err = pcall(fn, state, calls)
  NS.Compat.PlayerInCombat = savedC
  for _, part in ipairs(BT.TEST_PARTS) do part.on, part.set = saved[part.name][1], saved[part.name][2] end
  if not ok then error(err, 0) end
end

test("TestMode: the four parts, in order (F68)", function()
  local names = {}
  for i, part in ipairs(BT.TEST_PARTS) do names[i] = part.name end
  assertEqual(table.concat(names, ","), table.concat(NAMES, ","))
end)

test("TestMode: each part turns on and off alone (F68)", function()
  -- The real switches. red under: BrowserTable:SetTestMode still fanning out to the other three.
  local T2, FP, HT = NS.Toasts, NS.FarmPanel, NS.HoldingsTip
  local savedT, savedF, savedH = T2.SetTestMode, FP.SetTestMode, HT.ShowPlaceholder
  local touched = {}
  T2.SetTestMode = function() touched[#touched + 1] = "toast" end
  FP.SetTestMode = function() touched[#touched + 1] = "farm" end
  HT.ShowPlaceholder = function() touched[#touched + 1] = "tooltip" end
  local ok, err = pcall(function()
    chat(function() assertTrue(BT:SetTestMode(true), "the history part starts") end)
    assertTrue(BT.testMode == true)
    assertTrue(NS.State.testRecords ~= nil, "the History sample is published")
    chat(function() BT:SetTestMode(false) end)
    assertEqual(#touched, 0, "no other part moved: " .. table.concat(touched, ","))
  end)
  T2.SetTestMode, FP.SetTestMode, HT.ShowPlaceholder = savedT, savedF, savedH
  if BT.testMode then BT:SetTestMode(false) end
  if not ok then error(err, 0) end
  -- The toast part alone leaves History, the farm and the tooltip off.
  T2:SetTestMode(true)
  local ok2, err2 = pcall(function()
    assertTrue(T2._testMode == true)
    assertFalse(BT.testMode == true, "History stays off")
    assertFalse(FP.TestModeOn(), "the farm stays off")
    assertFalse(HT._placeholderUp == true, "the tooltip stays off")
  end)
  T2:SetTestMode(false)
  if not ok2 then error(err2, 0) end
end)

test("TestMode: the Test mode box reads ticked only while every part is on (F68)", function()
  -- red under: a box that reads History alone, or any one part.
  withParts({}, function(state)
    for mask = 0, 15 do
      local all = true
      for i, name in ipairs(NAMES) do
        state[name] = math.floor(mask / 2 ^ (i - 1)) % 2 == 1
        all = all and state[name]
      end
      assertEqual(NS.Schema:Get("state.testMode"), all, "mask " .. mask)
      assertEqual(BT:AllTestOn(), all)
    end
  end)
end)

test("TestMode: ticking the box turns every part on, unticking turns every part off (F68)", function()
  withParts({ farm = true }, function(state, calls)
    NS.Schema:Set("state.testMode", true)
    assertEqual(table.concat(calls, ","), "history:on,toast:on,tooltip:on", "the parts still off come on")
    assertTrue(NS.Schema:Get("state.testMode"))
    for k in pairs(calls) do calls[k] = nil end
    NS.Schema:Set("state.testMode", false)
    assertEqual(table.concat(calls, ","), "history:off,toast:off,farm:off,tooltip:off")
    for _, name in ipairs(NAMES) do assertFalse(state[name], name) end
  end)
end)

test("TestMode: bare /lh test turns all off when every part is on, otherwise all on (F68)", function()
  withParts({ history = true, tooltip = true }, function(state)
    local out = chat(function() NS.Slash:OnSlash("test") end)
    assertEqual(out[#out], "test mode on", "two parts on: the toggle turns the rest on")
    for _, name in ipairs(NAMES) do assertTrue(state[name], name) end
    out = chat(function() NS.Slash:OnSlash("test") end)
    assertEqual(out[#out], "test mode off", "every part on: the toggle turns all off")
    for _, name in ipairs(NAMES) do assertFalse(state[name], name) end
  end)
end)

test("TestMode: a part turned off after the master leaves the box unticked and the rest on (F68)", function()
  -- Review focus 3: /lh history test, then the master, then /lh farm test off.
  local FP, HT = NS.FarmPanel, NS.HoldingsTip
  local savedShow = FP.Show
  FP.Show = function() end   -- the farm part's sample is drawn without opening the panel here
  local ok, err = pcall(function()
    chat(function() NS.Slash:OnSlash("history test") end)
    assertTrue(BT.testMode == true, "/lh history test")
    assertFalse(BT:AllTestOn())
    chat(function() NS.Schema:Set("state.testMode", true) end)
    assertTrue(NS.Schema:Get("state.testMode"), "the master turned every part on")
    chat(function() NS.Slash:OnSlash("farm test") end)
    assertFalse(FP.TestModeOn(), "/lh farm test turned the farm part off")
    assertFalse(NS.Schema:Get("state.testMode"), "the box reads unticked")
    assertTrue(BT.testMode == true, "History stays on")
    assertTrue(NS.Toasts._testMode == true, "the toasts stay on")
    assertTrue(HT._placeholderUp == true, "the tooltip stays on")
  end)
  chat(function() BT:SetAllTestMode(false) end)
  FP.Show = savedShow
  if not ok then error(err, 0) end
  assertFalse(BT.testMode == true); assertEqual(NS.Toasts._testMode, nil); assertEqual(HT._placeholderUp, nil)
end)

test("TestMode: combat start ends every part, together or alone (F68)", function()
  withParts({ history = true, toast = true, farm = true, tooltip = true }, function(state)
    local out = chat(function() BT:EndTestModeForCombat() end)
    for _, name in ipairs(NAMES) do assertFalse(state[name], name) end
    assertEqual(out[#out], "test mode off \226\128\148 combat started")
    out = chat(function() BT:EndTestModeForCombat() end)
    assertEqual(#out, 0, "nothing on: no line")
  end)
  for _, name in ipairs(NAMES) do
    withParts({ [name] = true }, function(state)
      chat(function() BT:EndTestModeForCombat() end)
      assertFalse(state[name], name .. " alone ends with combat")
    end)
  end
end)

test("TestMode: a start in combat is refused, all or the history part (F68)", function()
  withParts({}, function(state, calls)
    NS.Compat.PlayerInCombat = function() return true end
    local out = chat(function() NS.Schema:Set("state.testMode", true) end)
    assertEqual(#calls, 0, "no part started: " .. table.concat(calls, ","))
    assertTrue(out[1] ~= nil and out[1]:find("cannot start in combat", 1, true) ~= nil, tostring(out[1]))
    out = chat(function() NS.Slash:OnSlash("test") end)
    assertEqual(#calls, 0, "the bare verb starts nothing either")
    assertEqual(#out, 1, "one refusal line: " .. table.concat(out, " | "))
    assertFalse(state.history)
  end)
  local savedC = NS.Compat.PlayerInCombat
  NS.Compat.PlayerInCombat = function() return true end
  local out = chat(function() NS.Slash:OnSlash("history test") end)
  NS.Compat.PlayerInCombat = savedC
  assertFalse(BT.testMode == true, "/lh history test refused in combat")
  assertTrue(out[1] ~= nil and out[1]:find("combat", 1, true) ~= nil, tostring(out[1]))
end)

test("TestMode: /lh history test and /lh test history toggle the history part alone (F69)", function()
  withParts({}, function(state, calls)
    local out = chat(function() NS.Slash:OnSlash("history test") end)
    assertEqual(table.concat(calls, ","), "history:on")
    assertEqual(out[#out], "history test on")
    out = chat(function() NS.Slash:OnSlash("test history") end)
    assertEqual(table.concat(calls, ","), "history:on,history:off", "/lh test history is the same verb")
    assertEqual(out[#out], "history test off")
    chat(function() NS.Slash:OnSlash("history TEST") end)
    assertTrue(state.history, "the word is case-blind")
    assertFalse(state.toast or state.farm or state.tooltip, "no other part moved")
  end)
end)

test("TestMode: the usage lines name the test verb and its four targets (F69)", function()
  local out = chat(function() NS.Slash:OnSlash("history nope") end)
  assertEqual(out[1], "Usage: /lh history [lock|unlock|test]")
  out = chat(function() NS.Slash:OnSlash("test nope") end)
  assertEqual(out[1], "Usage: /lh test [history | toast | farm | tooltip]")
end)

test("TestMode: the row's off-set ends a part left on alone, so a reset ends it (F68)", function()
  -- red under: an off-set gated on the box's read, which leaves a lone part on through Reset all.
  withParts({ farm = true }, function(state, calls)
    assertFalse(NS.Schema:Get("state.testMode"), "one part on: the box reads unticked")
    NS.Schema:Set("state.testMode", false)
    assertEqual(table.concat(calls, ","), "farm:off")
    assertFalse(state.farm)
    for k in pairs(calls) do calls[k] = nil end
    NS.Schema:Set("state.testMode", false)
    assertEqual(#calls, 0, "nothing on: nothing switched")
  end)
end)

test("TestMode: /lh toast test and /lh test toast toggle the toast part alone, after the master too (F68, F69)", function()
  -- red under: a toast verb that pushes the per-feed burst and never moves Toasts._testMode.
  local FP, Toasts = NS.FarmPanel, NS.Toasts
  local savedShow, path = FP.Show, "settings.toasts.feeds.main.enabled"
  local savedEnabled = NS.Schema:Get(path)
  FP.Show = function() end
  NS.Schema:Set(path, true)
  local ok, err = pcall(function()
    chat(function() NS.Slash:OnSlash("test") end)
    assertTrue(BT:AllTestOn(), "/lh test: every part on")
    local out = chat(function() NS.Slash:OnSlash("toast test") end)
    assertEqual(out[#out], "toast test off")
    assertEqual(Toasts._testMode, nil, "the toast part is off")
    assertFalse(NS.Schema:Get("state.testMode"), "the box reads unticked")
    assertTrue(BT.testMode == true and FP.TestModeOn(), "the other parts stay on")
    out = chat(function() NS.Slash:OnSlash("test toast") end)
    assertEqual(out[#out], "toast test on")
    assertTrue(Toasts._testMode == true, "the other order turns it back on")
    assertTrue(NS.Schema:Get("state.testMode"), "the box ticks again")
  end)
  chat(function() BT:SetAllTestMode(false) end)
  NS.Schema:Set(path, savedEnabled)
  FP.Show = savedShow
  if not ok then error(err, 0) end
end)

test("TestMode: the toast part's start needs an enabled feed and is refused in combat (F68)", function()
  local Toasts, paths, saved = NS.Toasts, {}, {}
  for _, fid in ipairs(NS.Constants.TOAST_FEEDS) do
    paths[#paths + 1] = "settings.toasts.feeds." .. fid .. ".enabled"
    saved[#paths] = NS.Schema:Get(paths[#paths])
    NS.Schema:Set(paths[#paths], false)
  end
  local savedC = NS.Compat.PlayerInCombat
  local ok, err = pcall(function()
    local out = chat(function() NS.Slash:OnSlash("toast test") end)
    assertEqual(Toasts._testMode, nil, "no feed on: nothing starts")
    assertEqual(out[1], "No toast feed is on. Turn one on in Settings > Toasts.")
    NS.Schema:Set(paths[1], true)
    NS.Compat.PlayerInCombat = function() return true end
    out = chat(function() NS.Slash:OnSlash("toast test") end)
    assertEqual(Toasts._testMode, nil, "in combat: nothing starts")
    assertEqual(out[1], "Test mode cannot start in combat.")
  end)
  NS.Compat.PlayerInCombat = savedC
  if Toasts._testMode then Toasts:SetTestMode(false) end
  for i, path in ipairs(paths) do NS.Schema:Set(path, saved[i]) end
  if not ok then error(err, 0) end
end)

test("TestMode: any part on alone refuses a simulation, and a part's start refuses while one runs (F68)", function()
  -- red under: Sim's check reading the history part alone.
  for _, name in ipairs(NAMES) do
    withParts({ [name] = true }, function()
      assertEqual(NS.SimHost.Refusal(), "Turn test mode off before starting a simulation.", name .. " alone")
    end)
  end
  local Sim, FP, HT, Toasts = NS.Sim, NS.FarmPanel, NS.HoldingsTip, NS.Toasts
  local path = "settings.toasts.feeds.main.enabled"
  local savedA, savedEnabled = Sim.IsActive, NS.Schema:Get(path)
  Sim.IsActive = function() return true end
  NS.Schema:Set(path, true)
  local ok, err = pcall(function()
    local line = "Test mode cannot start while a simulation is running (/lh sim stop ends it)."
    for _, verb in ipairs({ "farm test", "tooltip test", "toast test" }) do
      local out = chat(function() NS.Slash:OnSlash(verb) end)
      assertEqual(out[1], line, verb)
    end
    assertFalse(FP.TestModeOn(), "the farm part stays off")
    assertEqual(HT._placeholderUp, nil, "the tooltip part stays off")
    assertEqual(Toasts._testMode, nil, "the toast part stays off")
  end)
  Sim.IsActive = savedA
  NS.Schema:Set(path, savedEnabled)
  if not ok then error(err, 0) end
end)
