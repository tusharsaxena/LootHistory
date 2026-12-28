-- tests/test_farm_auto.lua — farm sessions that start by themselves (LH#61; the 2026-12-28 issue
-- batch's spec §8): the watcher (modules/FarmAuto.lua) and the runtime's half of it (modules/Farm.lua's
-- three states, StartAuto and Replay).
--
-- After tests/test_farm.lua, with the addon brought up. Every case runs on a scratch farm, history and
-- daily store with time() on a test clock, and leaves no session open, the automatic settings as they
-- ship and nothing registered. It runs on both kit profiles.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertNil = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertNil

local F, GF, C = NS.Farm, NS.GainFeed, NS.Constants
local T0 = 1795000000
local clock = { t = T0 }

--- rawset `fields` on `t` for the call, then put each back.
local function with(t, fields, fn)
  local saved = {}
  for k, v in pairs(fields) do saved[k] = { v = rawget(t, k) }; rawset(t, k, v) end
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do rawset(t, k, s.v) end
  if not ok then error(err, 0) end
end

--- Run `body()` on scratch stores with time() at T0 and chat quiet, then close whatever is open and put
--- every store and session flag back.
local function world(body)
  local g, cf = NS.db.global, M.DEFAULT_CHAT_FRAME
  local saved = { g.farm, g.history, g.daily, cf.AddMessage, F._containerAt }
  g.farm, g.history, g.daily, cf.AddMessage = {}, {}, {}, function() end
  clock.t = T0
  local ok, err
  with(M, { time = function() return clock.t end }, function()
    ok, err = pcall(body)
    NS.SimStores.farm = nil
    if F:Active() then F:Finish("manual", clock.t) end
    F:Reconcile()
    NS.FarmPanel:Hide()
  end)
  GF:ResetState()
  g.farm, g.history, g.daily, cf.AddMessage, F._containerAt = saved[1], saved[2], saved[3], saved[4], saved[5]
  if not ok then error(err, 0) end
end

--- Every GainFeed:SetFarm call `fn` makes, as "all" (the farm's kinds) or "none", joined.
local function setFarmCalls(fn)
  local real, calls = GF.SetFarm, {}
  GF.SetFarm = function(self, kinds)
    calls[#calls + 1] = kinds == C.FARM.GAIN_KINDS and "all" or tostring(kinds and "other" or "none")
    return real(self, kinds)
  end
  local ok, err = pcall(fn)
  GF.SetFarm = real
  if not ok then error(err, 0) end
  return table.concat(calls, ",")
end

-- ── one writer of the gain feed's farm entry ─────────────────────────────────────────────────

test("Farm auto: only modules/Farm.lua's one helper hands the gain feed its farm set", function()
  local text, calls = T.Loader.readFile("modules/Farm.lua"), 0
  for _ in text:gsub("%-%-[^\n]*", ""):gmatch(":SetFarm%(") do calls = calls + 1 end
  assertEqual(calls, 1, "one call, inside wantGains")
  for _, file in ipairs(T.addonFiles) do
    if file ~= "modules/Farm.lua" and file ~= "modules/GainFeed.lua" then
      local code = T.Loader.readFile(file):gsub("%-%-[^\n]*", "")
      assertNil(code:find(":SetFarm(", 1, true), file .. " writes the farm entry")
    end
  end
end)

test("Farm auto: the gain feed hears the farm set once per change, the stand-down's too", function()
  world(function()
    assertEqual(setFarmCalls(function()
      F:Start(); F:Reconcile(); F:PauseVerb(); F:ResumeVerb()
    end), "all", "one call for the whole session")
    assertEqual(setFarmCalls(function() F:Disable() end), "none", "the stand-down goes through Reconcile")
    assertNil(F._live); assertNil(GF._farm)
    assertEqual(setFarmCalls(function() F:Enable() end), "all")
    assertTrue(F._live == true)
  end)
end)
