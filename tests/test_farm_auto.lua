-- tests/test_farm_auto.lua — farm sessions that start by themselves (LH#61; the 2026-12-28 issue
-- batch's spec §8): the watcher (modules/FarmAuto.lua) and the runtime's half of it (modules/Farm.lua's
-- three states, StartAuto and Replay).
--
-- After tests/test_farm.lua, with the addon brought up. Every case runs on a scratch farm, history and
-- daily store with time() on a test clock, and leaves no session open, the automatic settings as it
-- found them and nothing registered. It runs on both kit profiles.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse, assertNil =
  T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse, T.assertNil

local F, FA, FM, FO, GF, C = NS.Farm, NS.FarmAuto, NS.FarmModel, NS.FarmOffer, NS.GainFeed, NS.Constants
local AUTO = "settings.farm.auto."
local LINEN = 2589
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

-- Where the player is: { zone, subzone, instance = {id, name, kind}|nil, resting }.
local place

local PLANTED = {
  time = function() return clock.t end,
  GetRealZoneText = function() return place.zone end,
  GetZoneText = function() return place.zone end,
  GetSubZoneText = function() return place.subzone or "" end,
  GetMinimapZoneText = function() return place.subzone or "" end,
  IsResting = function() return place.resting == true end,
  IsInInstance = function()
    local i = place.instance
    if not i then return false, "none" end
    return true, i.kind
  end,
  GetInstanceInfo = function()
    local i = place.instance
    if not i then return "Kalimdor", "none", 0, "", 0, 0, false, 1 end
    return i.name, i.kind, 1, "Normal", 5, 0, false, i.id
  end,
  GetItemInfo = function() return nil end,
}

local function set(leaf, v) NS.Schema:Set(AUTO .. leaf, v) end

--- Run `body(said)` outdoors in Felwood on scratch stores with time() at T0, automatic sessions on
--- (`off` true: off, as the suites' profile starts, tests/run.lua) and every chat line, its prefix and link stripped, in `said`; then close whatever is
--- open and put every store, setting and session flag back.
local function world(body, off)
  local g, cf, farm = NS.db.global, M.DEFAULT_CHAT_FRAME, NS.db.profile.settings.farm
  local saved = { g.farm, g.history, g.daily, cf.AddMessage, F._containerAt, farm.auto, M.__now }
  local said = {}
  g.farm, g.history, g.daily = {}, {}, {}
  farm.auto = {}
  for k, v in pairs(saved[6] or {}) do farm.auto[k] = v end
  cf.AddMessage = function(_, line)
    line = tostring(line):gsub("^" .. NS.PREFIX:gsub("%p", "%%%0") .. " ", "")
    said[#said + 1] = (line:gsub(" |c%x+|Haddon:.-|h.-|h|r$", ""))   -- the link is test_farm_auto_notice's
  end
  clock.t, place = T0, { zone = "Felwood", subzone = "" }
  local ok, err
  with(M, PLANTED, function()
    ok, err = pcall(function()
      if not off then set("enabled", true) end
      body(said)
    end)
    NS.SimStores.farm = nil
    if F:Active() then F:Finish("manual", clock.t) end
    farm.auto = saved[6]
    F:Reconcile()
    FO:Hide(); FO:Sync()
    NS.CancelDeferral(FO._pending)
    FO._pending, FO._current = nil, nil
    NS.FarmAutoNotice:Disable()   -- the cards and the link's callback its starts brought up
    NS.FarmAutoNotice._linked = nil
    NS.FarmPanel:Hide()
  end)
  GF:ResetState()
  g.farm, g.history, g.daily, cf.AddMessage, F._containerAt, M.__now =
    saved[1], saved[2], saved[3], saved[4], saved[5], saved[7]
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
  end, true)
end)

test("Farm auto: watching, starting and finishing keep the one farm set; off drops it", function()
  world(function()
    assertTrue(F._watch == true and GF._farm == C.FARM.GAIN_KINDS, "watching holds the farm set")
    assertEqual(setFarmCalls(function()
      F:Start(); F:Finish("manual", clock.t); F:Start(); F:Finish("manual", clock.t)
    end), "", "watch, live, watch, live, watch: the set never changes")
    assertTrue(F._watch == true)
    assertEqual(setFarmCalls(function() set("enabled", false) end), "none")
    assertNil(F._watch)
  end)
end)

-- ── the senders and the script's steps ───────────────────────────────────────────────────────

local function sendItem(id, qty, source)
  local g = GF:Begin("ITEM")
  g.id, g.link, g.qty, g.quality, g.source = id, "|cffffffff|Hitem:" .. id .. "::::|h[Thing " .. id .. "]|h|r",
    qty, 1, source
  g.record = { vendorPrice = 13 }
  GF:SendChat(g)
end

local function sendGold(copper, source)
  local g = GF:Begin("GOLD")
  g.qty, g.name, g.source = copper, "Gold", source
  GF:SendChat(g)
end

local function sendXP(qty)
  local g = GF:Begin("XP")
  g.qty, g.source = qty, "KILL"
  GF:SendEvent(g)
end

--- One loot at `at`: two Linen Cloth under `source` (a kill by default).
local function loot(at, source)
  clock.t = at
  sendItem(LINEN, 2, source or "KILL")
end

local function corpse(n) return ("Creature-0-1-2-3-%d-%010X"):format(1000 + n, n) end

--- A kill window of one slot at the clock's second: LINEN from each corpse numbered.
local function killWindow(...)
  local out = {}
  for _, n in ipairs({ ... }) do out[#out + 1] = corpse(n); out[#out + 1] = 2 end
  with(M, { GetNumLootItems = function() return 1 end,
            GetLootSourceInfo = function(slot) if slot == 1 then return unpack(out) end end,
            GetLootSlotType = function() return 1 end,
            GetLootSlotLink = function() return "|Hitem:" .. LINEN .. "::::|h[Linen Cloth]|h" end },
    function() NS.Attribution:OnLootOpened() end)
  NS.Attribution:ResetContexts()
end

local function windowOf(source) F:OnLootWindow(source, 1) end

--- The GAIN receivers of the session and of the watcher that are up.
local function farmReceivers()
  local n = 0
  for _, r in ipairs(M.__registrations()) do
    if r.kind == "message" and r.event == NS.MSG.GAIN and (r.target == F.__ev or r.target == FA.__ev) then n = n + 1 end
  end
  return n
end

local function heldCounts()
  local events, loots = FA:Held()
  return #events, #loots
end

--- `v` as text, keys sorted, so two sessions compare whole.
local function show(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys, out = {}, {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. show(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end

-- ── the start ────────────────────────────────────────────────────────────────────────────────

test("Farm auto: off registers nothing, and three loots start nothing", function()
  world(function(said)
    assertNil(GF._farm); assertFalse(F._watch == true); assertEqual(farmReceivers(), 0)
    killWindow(1)
    loot(T0); loot(T0 + 60); loot(T0 + 120)
    assertNil(F:Active()); assertEqual(#said, 0)
    assertEqual(table.concat({ heldCounts() }, ","), "0,0")
    set("enabled", true)
    assertEqual(farmReceivers(), 1, "ticked, the watcher's receiver comes up at once")
    set("enabled", false)
    assertEqual(farmReceivers(), 0)
  end, true)
end)

test("Farm auto: on the shipped settings the addon comes up watching, and three loots start a session", function()
  -- red under: the master switch shipping off, or a stand-up that waits for a settings write to listen.
  world(function()
    F:Disable()
    local shipped = {}
    for k, v in pairs(NS.defaults.profile.settings.farm.auto) do shipped[k] = v end
    NS.db.profile.settings.farm.auto = shipped
    F:Enable()
    assertTrue(F._watch == true); assertEqual(farmReceivers(), 1)
    loot(T0); loot(T0 + 60)
    assertNil(F:Active())
    loot(T0 + 120)
    assertEqual(F:Active().auto, "loot"); assertEqual(F:Active().startedAt, T0)
  end, true)
end)

test("Farm auto: the third loot starts a session dated from the first, with all three in it", function()
  -- red under: a start dated from the third loot, or Farm's own receiver hearing the third gain again.
  world(function(said)
    loot(T0); loot(T0 + 60)
    assertNil(F:Active())
    loot(T0 + 120)
    local s = F:Active()
    assertEqual(s.startedAt, T0); assertEqual(s.items[LINEN].qty, 6, "the third counted once")
    assertEqual(s.auto, "loot"); assertEqual(s.autoN, 3); assertEqual(s.autoSec, 120)
    assertEqual(s.lootZone, s.zone); assertEqual(s.zone, "Felwood")
    assertEqual(s.lastGainAt, T0 + 120); assertEqual(FM.Elapsed(s, clock.t), 120)
    assertEqual(farmReceivers(), 1, "the session's receiver took the watcher's place")
    assertNil(F._watch); assertEqual(table.concat({ heldCounts() }, ","), "0,0")
    assertEqual(table.concat(said, " | "), "farm session started in Felwood.")
    assertFalse(NS.FarmPanel:IsShown(), "the panel stays closed")
    loot(T0 + 130)
    assertEqual(s.items[LINEN].qty, 8, "and the live session counts on")
  end)
end)

test("Farm auto: Say it in chat off is silent; Open the farm panel too shows the panel", function()
  world(function(said)
    set("chat", false); set("panel", true)
    loot(T0); loot(T0 + 1); loot(T0 + 2)
    assertTrue(F:Active() ~= nil); assertEqual(#said, 0); assertTrue(NS.FarmPanel:IsShown())
  end)
end)

test("Farm auto: the session is dated from the first loot's window, ten seconds back at most", function()
  for _, case in ipairs({ { 10, 0 }, { 11, 11 } }) do
    world(function()
      windowOf("KILL")
      loot(T0 + case[1]); loot(T0 + 60); loot(T0 + 90)
      assertEqual(F:Active().startedAt, T0 + case[2], case[1] .. " s after the window")
    end)
  end
end)

test("Farm auto: a replayed start equals one made by hand at the first window", function()
  -- red under: any count the live path makes and the replay does not (or makes at the wrong second).
  local function script()
    killWindow(1, 2)
    loot(T0 + 1); sendGold(12345, "KILL"); sendXP(90)
    clock.t = T0 + 30
    windowOf("GATHERING"); sendItem(765, 1, "GATHERING")
    clock.t = T0 + 50
    F:OnContainerOpened()
    with(M, { GetLootSourceInfo = function() return "Item-0-0-0-0-0-0000000001", 1 end }, function() windowOf("CONTAINER") end)
    sendItem(4306, 1, "CONTAINER")
    clock.t = T0 + 55
    F:OnQuestTurnedIn(77)
    clock.t = T0 + 70
    killWindow(3); loot(T0 + 70)
    clock.t = T0 + 100
    F:OnFishingCatch(); sendItem(6291, 1, "FISHING")
  end
  local function run(byHand)
    local out
    world(function()
      if byHand then set("enabled", false); F:Start() else set("loots", 4) end
      script()
      local s = F:Active()
      assertTrue(s ~= nil, byHand and "by hand" or "the watcher started one")
      assertEqual(s.auto, not byHand and "loot" or nil)
      assertTrue(F:Finish("manual", T0 + 300) == s)
      out = {}
      for _, k in ipairs({ "startedAt", "endedAt", "items", "money", "activity", "kills", "killPlaces", "zoneSec",
                           "subSec", "totals", "activeSec", "log" }) do out[#out + 1] = k .. " " .. show(s[k]) end
    end)
    return out
  end
  local hand, auto = run(true), run(false)
  for i, line in ipairs(hand) do assertEqual(auto[i], line) end
  assertTrue(hand[5]:find("containers=1", 1, true) and hand[5]:find("mobs=3", 1, true)
    and hand[5]:find("fish=1", 1, true) and hand[5]:find("nodes=1", 1, true) and true or false, hand[5])
end)

test("Farm auto: idle minutes between the loots come off a replayed clock as the ticker takes them", function()
  world(function()
    set("within", 30)
    loot(T0); loot(T0 + 600); loot(T0 + 660)
    local s = F:Active()
    assertEqual(s.startedAt, T0); assertEqual(FM.Elapsed(s, clock.t), 60, "ten idle minutes off")
    assertTrue(s.runningSince ~= nil)
  end)
end)

test("Farm auto: experience, reputation and a skill-up are no loot, and are in the session that starts", function()
  world(function()
    for i = 0, 5 do clock.t = T0 + i * 5; sendXP(10) end
    assertNil(F:Active(), "six kills nobody looted")
    loot(T0 + 30); loot(T0 + 31); sendXP(7); loot(T0 + 32)
    assertEqual(F:Active().activity.xp, 7, "only what followed the first loot")
  end)
end)

-- ── where it never starts ────────────────────────────────────────────────────────────────────

test("Farm auto: never while resting, in an instance, in a simulation, with kinds unticked or from no loot", function()
  local cases = {
    { "resting", function() place.resting = true end },
    { "in an instance", function() place.instance = { id = 2290, name = "The Rookery", kind = "party" } end },
    { "kills unticked", function() set("kills", false) end },
    { "containers", function() end, "CONTAINER" },
    { "mail", function() end, "MAIL" },
    { "a simulation", function() NS.SimStores.farm = {}; F:OnStoreSwapped() end },
  }
  for _, case in ipairs(cases) do
    world(function()
      case[2]()
      for i = 0, 4 do loot(T0 + i * 10, case[3]) end
      assertNil(F:Active(), case[1])
    end)
  end
end)

test("Farm auto: a rest area and an instance empty what was held", function()
  world(function()
    loot(T0); loot(T0 + 10)
    place.resting = true
    loot(T0 + 20)
    place.resting = nil
    loot(T0 + 30); loot(T0 + 40)
    assertNil(F:Active(), "the count started over")
    loot(T0 + 50)
    assertEqual(F:Active().startedAt, T0 + 30)
  end)
end)

test("Farm auto: a session of the player's own is left as it is", function()
  world(function()
    local s = F:Start()
    loot(T0); loot(T0 + 10); loot(T0 + 20)
    assertTrue(F:Active() == s); assertNil(s.auto)
    F:PauseVerb(); F:ResumeVerb()
    assertNil(s.owned, "a hand pause marks only an automatic one")
  end)
end)

-- ── ownership ────────────────────────────────────────────────────────────────────────────────

test("Farm auto: a pause or a resume by hand, or the switch turned off, makes the session the player's", function()
  local acts = {
    pause = function() F:PauseVerb() end,
    resume = function(s) FM.Pause(s, "idle", clock.t); F:ResumeVerb() end,
    off = function() set("enabled", false) end,
  }
  for name, act in pairs(acts) do
    world(function()
      loot(T0); loot(T0 + 1); loot(T0 + 2)
      local s = F:Active()
      F:Reconcile()
      assertNil(s.owned)
      act(s)
      assertEqual(s.owned, true, name); assertEqual(s.auto, "loot", "the mark stays")
      assertTrue(F:Active() == s, "and it stays open")
    end)
  end
end)

-- ── the buffer ───────────────────────────────────────────────────────────────────────────────

test("Farm auto: the buffer keeps the newest 200 events, copies of the feed's one payload", function()
  world(function()
    set("loots", 20)
    for i = 1, 250 do sendItem(3000 + i, 1, "KILL") end
    local events, loots = FA:Held()
    assertEqual(#events, C.FARM.AUTO_EVENTS); assertEqual(#loots, 1, "one second is one loot")
    assertEqual(events[1].g.id, 3051); assertEqual(events[200].g.id, 3250)
    assertEqual(events[200].g.record.vendorPrice, 13, "the row it came with")
  end)
end)

test("Farm auto: gains the full buffer let go are not in the session, which is dated from the oldest left", function()
  -- red under: a session dated from a first loot it does not hold, its minutes in the take per hour.
  world(function()
    set("loots", 10); set("within", 30)
    for i = 0, 9 do
      clock.t = T0 + i * 60
      place.subzone = "Glen " .. i
      for k = 1, 25 do sendItem(3000 + k, 1, "KILL") end
    end
    local s, n = F:Active(), 0
    for _, it in pairs(s.items) do n = n + it.qty end
    assertEqual(n, 224, "the 200 held at the tenth loot's first gain, and its other 24")
    assertEqual(s.startedAt, T0 + 60); assertEqual(s.subzone, "Glen 9"); assertEqual(s.autoN, 10)
    assertEqual(FM.Elapsed(s, clock.t), 480)
  end)
end)

test("Farm auto: a clock set back starts the count over", function()
  -- red under: loots of the future kept, and a session dated from them: "3 loots in -600 seconds".
  world(function()
    F:OnQuestTurnedIn(1)
    loot(T0); loot(T0 + 60)
    loot(T0 - 600)
    assertNil(F:Active()); assertEqual(table.concat({ heldCounts() }, ","), "1,1")
    loot(T0 - 540); loot(T0 - 480)
    local s = F:Active()
    assertEqual(s.startedAt, T0 - 600); assertEqual(s.autoSec, 120); assertEqual(s.items[LINEN].qty, 6)
  end)
end)

test("Farm auto: what is older than the first loot left in the window goes", function()
  world(function()
    F:OnQuestTurnedIn(1)
    clock.t = T0 + 11
    F:OnQuestTurnedIn(2)
    assertEqual(heldCounts(), 1, "with no loot, a loot window's lead is all that is kept")
    loot(T0 + 20); loot(T0 + 200)
    assertEqual(table.concat({ heldCounts() }, ","), "2,2", "dated from the first loot, the quest is before it")
    loot(T0 + 400)
    assertEqual(table.concat({ heldCounts() }, ","), "2,2", "the first loot left the window, its gain with it")
  end)
end)

test("Farm auto: a loot in another zone counts toward a start, with New session in each zone on or off", function()
  -- red under: the count starting over at every step across a zone border, so nothing starts there.
  for _, split in ipairs({ true, false }) do
    world(function()
      set("split", split)
      loot(T0)
      place.zone = "Winterspring"
      clock.t = T0 + 58
      killWindow(5)
      loot(T0 + 60); loot(T0 + 120)
      local s = F:Active()
      assertEqual(table.concat(s.zoneOrder, ","), "Felwood,Winterspring")
      assertEqual(s.startedAt, T0); assertEqual(s.zone, "Winterspring"); assertEqual(s.items[LINEN].qty, 6)
      assertEqual(s.zoneSec.Felwood, 58); assertEqual(s.lootZone, "Winterspring", "two of the three")
    end)
  end
end)

test("Farm auto: an unread zone neither starts the count over nor stops a start", function()
  world(function(said)
    place.zone = ""
    loot(T0)
    place.zone = "Felwood"
    loot(T0 + 1)
    place.zone = ""
    loot(T0 + 2)
    assertEqual(F:Active().startedAt, T0)
    assertEqual(said[1], "farm session started in Felwood.")
  end)
end)

test("Farm auto: a stand-down and a simulation drop what was held; the watcher comes back empty", function()
  world(function()
    local function swap(on) NS.SimStores.farm = on and {} or nil; F:OnStoreSwapped() end
    local downs = {
      { function() NS.Lifecycle:Hold(NS.HOLD_PERF) end, function() NS.Lifecycle:Release(NS.HOLD_PERF) end },
      { function() swap(true) end, function() swap(false) end },
    }
    for i, d in ipairs(downs) do
      loot(T0 + i * 400); loot(T0 + i * 400 + 1)
      d[1]()
      assertNil(F._watch); assertNil(GF._farm); assertEqual(farmReceivers(), 0)
      d[2]()
      assertTrue(F._watch == true); assertEqual(farmReceivers(), 1)
      assertEqual(table.concat({ heldCounts() }, ","), "0,0")
    end
  end)
end)

-- ── instances ────────────────────────────────────────────────────────────────────────────────

local ROOKERY = { id = 2290, name = "The Rookery", kind = "party" }
local PALACE = { id = 2657, name = "Nerub-ar Palace", kind = "raid" }

--- Move to `instance` (nil: outdoors) at `at` and run the settled read C.FARM.OFFER_DELAY arms.
local function go(instance, at)
  clock.t, place.instance = at, instance
  place.zone = instance and instance.name or "Dornogal"
  M.__fire("ZONE_CHANGED_NEW_AREA")
  assertTrue(FO._pending ~= nil, "the zone event arms the settled read")
  FO._pending.timer.fn()
end

local function saved()
  local mine = NS.db.global.farm[NS.Util.PlayerKey()]
  return mine and mine.sessions or {}
end

test("Farm auto: entering a ticked instance starts a session at once, and nothing asks", function()
  world(function(said)
    go(ROOKERY, T0)
    local s = F:Active()
    assertEqual(s.auto, "instance"); assertEqual(s.instanceID, 2290); assertEqual(s.startedAt, T0)
    assertNil(s.autoN); assertNil(s.lootZone); assertNil(FO._shown, "no question")
    assertEqual(table.concat(said, " | "), "farm session started in The Rookery.")
    go(ROOKERY, T0 + 60)
    assertTrue(F:Active() == s and s.runningSince == T0, "another area of it changes nothing")
    loot(T0 + 70)
    assertEqual(s.items[LINEN].qty, 2, "loot in it counts")
    set("enabled", false)
    go(ROOKERY, T0 + 90)
    assertNil(FO._shown, "the start answered the offer, so the player's own now is not asked about either")
  end)
end)

test("Farm auto: Start in instances without asking off leaves the question to the offer", function()
  world(function()
    set("instances", false)
    go(ROOKERY, T0)
    assertNil(F:Active()); assertEqual(FO._shown.what, "start")
  end)
end)

test("Farm auto: with the offer off the settled read still reaches the automatic sessions", function()
  world(function()
    local offer = "settings.farm.offer.enabled"
    local ok, err = pcall(function()
      NS.Schema:Set(offer, false)
      go(ROOKERY, T0)
      assertEqual(F:Active().auto, "instance"); assertNil(FO._shown)
      F:Finish("manual", T0 + 1)
      set("instances", false)
      go(ROOKERY, T0 + 5)
      assertNil(F:Active()); assertNil(FO._shown, "the offer is off")
      NS.Schema:Set(offer, true)
      FO._pending.timer.fn()
      assertNil(FO._shown, "answered by the start before")
      set("enabled", false); NS.Schema:Set(offer, false)
      assertNil(FO._live, "neither on: nothing registered")
    end)
    NS.Schema:Set(offer, true)
    if not ok then error(err, 0) end
  end)
end)

test("Farm auto: ticking either switch inside an instance reads where the player is", function()
  world(function()
    place.instance = ROOKERY
    set("instances", false)
    NS.CancelDeferral(FO._pending); FO._pending = nil
    set("enabled", false)
    assertNil(FO._pending)
    set("instances", true); set("enabled", true)
    FO._pending.timer.fn()
    assertEqual(F:Active().auto, "instance")
  end)
end)

test("Farm auto: with a session of the player's own open the offer asks, and the session is untouched", function()
  world(function()
    local s = F:Start()
    go(ROOKERY, T0 + 50)
    assertEqual(FO._shown.what, "replace")
    assertTrue(F:Active() == s and s.runningSince == T0)
  end)
end)

test("Farm auto: an automatic session from outdoors ends at its last gain when an instance starts one", function()
  world(function(said)
    set("loots", 2); set("shortest", 0)
    loot(T0); loot(T0 + 50)
    go(ROOKERY, T0 + 90)
    local old, s = saved()[1], F:Active()
    assertEqual(old.auto, "loot"); assertEqual(old.endReason, "instance"); assertEqual(old.endedAt, T0 + 50)
    assertEqual(s.auto, "instance"); assertEqual(s.startedAt, T0 + 90); assertEqual(s.id, old.id + 1)
    assertEqual(#said, 2, "one line per start, none for the end")
  end)
end)

test("Farm auto: an unticked kind leaves an automatic session from outdoors running", function()
  world(function()
    local raid = "settings.farm.offer.raid"
    NS.Schema:Set(raid, false)
    local ok, err = pcall(function()
      set("loots", 1)
      loot(T0)
      local s = F:Active()
      go(PALACE, T0 + 20)
      assertTrue(F:Active() == s and s.runningSince ~= nil); assertNil(FO._shown)
    end)
    NS.Schema:Set(raid, true)
    if not ok then error(err, 0) end
  end)
end)

test("Farm auto: leaving pauses it, going back within five minutes runs it on", function()
  -- red under: a new session on the return, or the time outside on the clock.
  world(function()
    assertEqual(C.FARM.LEAVE_GRACE, 300, "the panel's hint says 5 minutes")
    go(ROOKERY, T0)
    local s = F:Active()
    loot(T0 + 590)
    go(nil, T0 + 600)
    assertEqual(s.pauseReason, "left"); assertEqual(s.leftAt, T0 + 600); assertNil(s.runningSince)
    go(nil, T0 + 700)
    assertEqual(s.leftAt, T0 + 600, "another zone out there is not another leaving")
    F:IdleTick(T0 + 890)
    go(ROOKERY, T0 + 900)
    assertTrue(F:Active() == s); assertEqual(s.runningSince, T0 + 900); assertEqual(s.activeSec, 600)
    assertNil(s.pauseReason); assertNil(s.leftAt)
  end)
end)

test("Farm auto: past five minutes outside it ends as of the leaving", function()
  world(function()
    go(ROOKERY, T0)
    loot(T0 + 10)
    go(nil, T0 + 600)
    F:IdleTick(T0 + 900)
    assertTrue(F:Active() ~= nil, "five minutes to the second: still waiting")
    F:IdleTick(T0 + 901)
    assertNil(F:Active())
    local old = saved()[1]
    assertEqual(old.endReason, "left"); assertEqual(old.endedAt, T0 + 600); assertEqual(old.activeSec, 600)
    assertNil(old.leftAt); assertNil(old.instanceID); assertTrue(F._watch == true)
    -- The settled read alone ends it too, and the return starts another.
    go(ROOKERY, T0 + 1000)
    loot(T0 + 1010)
    go(nil, T0 + 1100)
    go(ROOKERY, T0 + 1500)
    assertEqual(saved()[2].endedAt, T0 + 1100); assertEqual(saved()[2].endReason, "left")
    assertEqual(F:Active().startedAt, T0 + 1500)
  end)
end)

test("Farm auto: another instance ends it, whether it waits or runs, ticked or not", function()
  local raid = "settings.farm.offer.raid"
  for _, case in ipairs({ { waits = true, ticked = true }, { waits = true }, { ticked = true }, {} }) do
    local name = ("waits %s, ticked %s"):format(tostring(case.waits), tostring(case.ticked))
    world(function()
      NS.Schema:Set(raid, case.ticked == true)
      local ok, err = pcall(function()
        go(ROOKERY, T0)
        loot(T0 + 30)
        if case.waits then go(nil, T0 + 100) end
        go(PALACE, T0 + 200)
        local old, s = saved()[1], F:Active()
        local replaced = case.ticked and not case.waits
        assertEqual(old.endReason, replaced and "instance" or "left", name)
        assertEqual(old.endedAt, replaced and T0 + 30 or case.waits and T0 + 100 or T0 + 200, name)
        assertEqual(s and s.instanceID, case.ticked and 2657 or nil, name)
      end)
      NS.Schema:Set(raid, true)
      if not ok then error(err, 0) end
    end)
  end
end)

test("Farm auto: while out of the instance gains do not count, costs do, and AFK resumes nothing", function()
  world(function()
    go(ROOKERY, T0)
    local s = F:Active()
    sendGold(100, "KILL")
    go(nil, T0 + 60)
    sendGold(5000, "KILL"); loot(T0 + 70); F:OnQuestTurnedIn(9); windowOf("GATHERING")
    NS.Database:Add({ ts = clock.t, dir = "OUT", kind = "GOLD", holder = NS.Util.PlayerKey(), quantity = 900, source = "REPAIR" })
    assertEqual(s.money.KILL, 100); assertNil(s.items[LINEN]); assertEqual(s.activity.quests + s.activity.nodes, 0)
    assertEqual(s.costs.REPAIR, 900)
    for _, afk in ipairs({ true, false }) do
      with(M, { UnitIsAFK = function() return afk end }, function() F:OnFlags("player") end)
      assertEqual(s.pauseReason, "left")
    end
  end)
end)

test("Farm auto: an idle pause becomes the leaving's, and going back starts the clock", function()
  world(function()
    go(ROOKERY, T0)
    local s = F:Active()
    loot(T0 + 10)
    F:IdleTick(T0 + 400)
    assertEqual(s.pauseReason, "idle")
    go(nil, T0 + 500)
    assertEqual(s.pauseReason, "left"); assertEqual(s.activeSec, 10)
    go(ROOKERY, T0 + 600)
    assertEqual(s.runningSince, T0 + 600)
  end)
end)

test("Farm auto: a reload while out waits on within five minutes and ends it past them; a logout ends it", function()
  for _, case in ipairs({ { 200, open = true }, { 301 }, { 100, logout = true } }) do
    world(function()
      go(ROOKERY, T0)
      loot(T0 + 10)
      go(nil, T0 + 600)
      local s = F:Active()
      clock.t = T0 + 600 + case[1]
      if case.logout then F:OnLogoutIntent() end
      F:OnLogout()
      NS.State.farmLogoutIntent = nil
      if not case.logout then F:Restore(clock.t) end
      if case.open then
        assertTrue(F:Active() == s and s.pauseReason == "left" and s.runningSince == nil, "still waiting")
        F:Reconcile()
        go(ROOKERY, clock.t + 5)
        assertTrue(F:Active() == s and s.runningSince ~= nil, "and it runs on inside")
      else
        assertNil(F:Active()); assertEqual(saved()[1].endedAt, T0 + 600)
        assertEqual(saved()[1].endReason, case.logout and "logout" or "left")
      end
    end)
  end
end)

test("Farm auto: Resume, Pause or the switch off while out makes it the player's, and nothing waits", function()
  local acts = { resume = function() F:ResumeVerb() end, pause = function() F:PauseVerb() end,
                 off = function() set("enabled", false) end }
  for name, act in pairs(acts) do
    world(function()
      go(ROOKERY, T0)
      go(nil, T0 + 60)
      clock.t = T0 + 90
      act()
      local s = F:Active()
      assertEqual(s.owned, true, name); assertNil(s.leftAt, name)
      if name == "resume" then assertEqual(s.runningSince, T0 + 90) else assertEqual(s.pauseReason, "manual", name) end
      F:IdleTick(T0 + 100)
      go(nil, T0 + 1000)
      assertTrue(F:Active() == s, name .. ": never ended for being out")
    end)
  end
end)

test("Farm auto: an instance walked out of with nothing gained saves no session; finished by hand it does", function()
  world(function()
    go(ROOKERY, T0)
    go(nil, T0 + 20)
    F:IdleTick(T0 + 400)
    assertNil(F:Active()); assertEqual(#saved(), 0)
    go(ROOKERY, T0 + 500)
    go(nil, T0 + 520)
    F:FinishVerb()
    assertEqual(#saved(), 1, "the player's own finish follows the log alone (F6)")
  end)
end)

test("Farm auto: the panel says it left the instance and how to carry on, on one line", function()
  world(function()
    go(ROOKERY, T0)
    go(nil, T0 + 60)
    local s, HUD, FP = F:Active(), NS.FarmHud, NS.FarmPanel
    assertEqual(HUD.StateOf(s), "auto", "an automatic pause's color")
    assertEqual((HUD.BadgeFor(s, 5)):match("Paused: (.*)$"), "left the instance")
    local hint = FP.PausedHint(s)
    assertEqual(hint, "Go back within 5 minutes, or Resume to keep it as yours.")
    assertTrue(T.textWidth(hint) <= 320 - 2 * 12, T.textWidth(hint) .. " px")
    local _, title, tip = HUD.TipFor("left")
    assertEqual(title, "Paused"); assertTrue(tip:find("Going back within 5 minutes", 1, true) ~= nil)
    FP:Show(); FP:Refresh()
    assertEqual(FP.frame and FP.frame.hud.tipKey or "left", "left")
  end)
end)

-- ── the end ──────────────────────────────────────────────────────────────────────────────────

--- Three kill loots a minute apart from `at`: an automatic session dated from it.
local function begin(at)
  loot(at); loot(at + 60); loot(at + 120)
  return F:Active()
end

--- Go to `zone` outdoors, on the clock's second, with no settled read.
local function travel(zone)
  place.zone, place.subzone = zone, ""
  F:OnZone()
end

local function combat(on, fn) with(NS.Compat, { PlayerInCombat = function() return on end }, fn) end

test("Farm auto: fifteen idle minutes end it, dated from the last gain, and never in combat", function()
  -- red under: the idle minutes on the clock, or an end stamped at the tick.
  for _, fight in ipairs({ false, true }) do
    world(function()
      begin(T0); loot(T0 + 200); loot(T0 + 400)
      local s = F:Active()
      F:IdleTick(T0 + 1290)
      assertTrue(F:Active() == s, "14 minutes 50")
      if fight then
        combat(true, function() F:IdleTick(T0 + 1300) end)
        assertTrue(F:Active() == s, "in combat it waits")
      end
      F:IdleTick(fight and T0 + 1330 or T0 + 1300)
      assertNil(F:Active()); assertTrue(saved()[1] == s)
      assertEqual(s.endedAt, T0 + 400); assertEqual(s.endReason, "idle"); assertEqual(s.endMin, 15)
      assertEqual(s.activeSec, 400); assertTrue(F._watch == true)
      assertNil(FA:Quiet(), "an end of its own quiets nothing")
    end)
  end
end)

test("Farm auto: End after idle at 0 never ends it", function()
  world(function()
    set("endIdle", 0)
    local s = begin(T0)
    F:IdleTick(T0 + 9000)
    assertTrue(F:Active() == s); assertEqual(s.pauseReason, "idle")
  end)
end)

test("Farm auto: End after idle never cuts the five minutes to come back to an instance short", function()
  world(function()
    set("endIdle", 1)
    go(ROOKERY, T0)
    loot(T0 + 10)
    go(nil, T0 + 20)
    F:IdleTick(T0 + 140)
    assertEqual(F:Active().pauseReason, "left")
    F:IdleTick(T0 + 321)
    assertNil(F:Active()); assertEqual(saved()[1].endReason, "left"); assertEqual(saved()[1].endedAt, T0 + 20)
  end)
end)

test("Farm auto: the third loot in a row in another zone splits it once; travel alone does not", function()
  -- red under: a split on the zone event or an earlier loot, two splits for one window and its lines, or the
  -- loot in both.
  local ways = {
    window = function() killWindow(9); loot(T0 + 500) end,
    lines = function() loot(T0 + 500); sendGold(70, "KILL") end,
    catch = function() F:OnFishingCatch(); loot(T0 + 500, "FISHING") end,
  }
  for name, way in pairs(ways) do
    world(function()
      local old = begin(T0)
      loot(T0 + 240); loot(T0 + 360)
      clock.t = T0 + 400; travel("Moonglade")
      clock.t = T0 + 450; travel("Winterspring")
      assertTrue(F:Active() == old, "travel alone")
      loot(T0 + 460); loot(T0 + 480)
      assertTrue(F:Active() == old and #saved() == 0, name .. ": two loots are not a move yet")
      clock.t = T0 + 500
      assertEqual(setFarmCalls(way), "", name .. ": the registrations never went down")
      local s = F:Active()
      assertEqual(#saved(), 1, name); assertTrue(saved()[1] == old)
      assertEqual(old.endedAt, T0 + 480); assertEqual(old.endReason, "zone"); assertEqual(old.items[LINEN].qty, 14)
      assertEqual(old.primaryZone, "Felwood"); assertNil(old.awayZone); assertNil(old.awayN)
      assertEqual(old.activeSec, 480); assertEqual(old.activity.mobs + old.activity.fish, 0)
      assertEqual(s.startedAt, T0 + 500); assertEqual(s.autoFrom, "zone"); assertEqual(s.auto, "loot")
      assertEqual(s.zone, "Winterspring"); assertEqual(s.lootZone, "Winterspring"); assertEqual(s.items[LINEN].qty, 2)
      assertTrue(F._live == true and farmReceivers() == 1 and F._tick ~= nil, "live on")
      assertNil(FA:Quiet())
    end)
  end
end)

test("Farm auto: a start on a zone border belongs where most of its loots were, and goes on there", function()
  -- red under: the last loot's zone, which three more loots at home would then end as too short to save.
  world(function(said)
    loot(T0); loot(T0 + 30)
    place.zone = "Winterspring"; loot(T0 + 60)
    local s = F:Active()
    assertEqual(s.lootZone, "Felwood")
    travel("Felwood"); loot(T0 + 90); loot(T0 + 120); loot(T0 + 150)
    assertTrue(F:Active() == s); assertEqual(#saved(), 0); assertEqual(#said, 1, "the start alone")
  end)
end)

test("Farm auto: farming across a zone border stays one session", function()
  -- red under: a split at every loot in the other zone: nothing long enough to save, a chat line for each.
  world(function(said)
    local s, n = begin(T0), #said
    for i = 1, 20 do
      travel(i % 2 == 1 and "Winterspring" or "Felwood")
      loot(T0 + i * 30)
    end
    for i = 21, 40 do
      travel(i % 3 == 0 and "Felwood" or "Winterspring")
      loot(T0 + i * 30)
    end
    assertTrue(F:Active() == s); assertEqual(#saved(), 0); assertEqual(#said, n, "nothing said")
  end)
end)

test("Farm auto: a window and its lines are one loot of the three, and another zone starts the count over", function()
  world(function()
    local s = begin(T0)
    travel("Winterspring")
    for i = 1, 2 do
      clock.t = T0 + i * 60; killWindow(i)
      loot(clock.t + 1); loot(clock.t + 3)
    end
    assertTrue(F:Active() == s, "two windows, four lines: two loots")
    travel("Moonglade"); loot(T0 + 200); loot(T0 + 220)
    assertTrue(F:Active() == s, "two in a third zone")
    loot(T0 + 240)
    assertEqual(F:Active().zone, "Moonglade"); assertEqual(F:Active().startedAt, T0 + 240)
  end)
end)

test("Farm auto: the count toward a split outlasts a reload", function()
  world(function()
    local s = begin(T0)
    travel("Winterspring"); loot(T0 + 130); loot(T0 + 150)
    clock.t = T0 + 160; F:OnLogout()
    clock.t = T0 + 170; F:Restore(clock.t); F:Reconcile()
    assertTrue(F:Active() == s)
    loot(T0 + 190)
    assertEqual(F:Active().autoFrom, "zone"); assertEqual(F:Active().startedAt, T0 + 190)
  end)
end)

-- An AFK pause at `on`, cleared at `off`.
local function away(on, off)
  for _, p in ipairs({ { on, true }, { off, false } }) do
    clock.t = p[1]
    with(M, { UnitIsAFK = function() return p[2] end }, function() F:OnFlags("player") end)
  end
end

test("Farm auto: a split or an instance never ends a session before time its clock has counted", function()
  -- red under: an end at the last gain, with the minutes an AFK pause or a reload banked after it kept: nine
  -- active minutes in a session of five.
  local breaks = {
    afk = function() away(T0 + 590, T0 + 900) end,
    reload = function()
      clock.t = T0 + 590; F:OnLogout()
      clock.t = T0 + 900; F:Restore(clock.t); F:Reconcile()
    end,
  }
  local ends = {
    zone = function() travel("Winterspring"); loot(T0 + 1190); loot(T0 + 1200); loot(T0 + 1210) end,
    instance = function() go(ROOKERY, T0 + 1190) end,
  }
  for by, pause in pairs(breaks) do
    for reason, finish in pairs(ends) do
      world(function()
        local old = begin(T0)
        loot(T0 + 300)
        pause()
        assertTrue(F:Active() == old and old.activeSec == 590, by)
        finish()
        assertEqual(#saved(), 1, by); assertEqual(old.endReason, reason)
        -- The two loots before the split are the old session's, so its clock ran on to the second.
        local ran = reason == "zone" and 300 or 0
        assertEqual(old.endedAt, T0 + 900 + ran, by .. ", " .. reason .. ": when it last did anything")
        assertEqual(old.activeSec, 590 + ran); assertEqual(FM.PausedSec(old), 310)
      end)
    end
  end
end)

test("Farm auto: a loot of an unticked kind, or a window with nothing in it, splits nothing", function()
  world(function()
    local s = begin(T0)
    set("gathering", false)
    travel("Winterspring")
    windowOf("GATHERING"); loot(T0 + 130, "GATHERING"); F:OnLootWindow("KILL", 0); sendXP(5)
    assertTrue(F:Active() == s); assertEqual(s.lootZone, "Felwood")
    loot(T0 + 140); loot(T0 + 150); loot(T0 + 160)
    assertEqual(F:Active().autoFrom, "zone", "kills do")
  end)
end)

test("Farm auto: an unread zone and an instance split nothing, and going back is no new zone", function()
  world(function()
    local s = begin(T0)
    place.zone = ""
    loot(T0 + 130)
    place.zone, place.instance = "Nerub-ar Palace", PALACE
    loot(T0 + 140)
    place.zone, place.instance = "Felwood", nil
    loot(T0 + 150)
    assertTrue(F:Active() == s); assertEqual(#saved(), 0)
  end)
end)

test("Farm auto: with New session in each zone off, one session holds two zones", function()
  world(function()
    set("split", false)
    local s = begin(T0)
    travel("Winterspring")
    loot(T0 + 130)
    assertTrue(F:Active() == s); assertEqual(table.concat(s.zoneOrder, ","), "Felwood,Winterspring")
  end)
end)

test("Farm auto: a world session under the shortest kept is dropped without a word; an instance's is kept", function()
  for _, case in ipairs({ { 299, 0 }, { 300, 1 } }) do
    world(function(said)
      begin(T0); loot(T0 + case[1])
      local n = #said
      F:IdleTick(T0 + 2000)
      assertNil(F:Active()); assertEqual(#saved(), case[2], case[1] .. " active seconds")
      assertEqual(NS.db.global.farm[NS.Util.PlayerKey()].nextId, 2)
      if case[2] == 0 then assertEqual(#said, n, "no chat about a drop") end
    end)
  end
  world(function()
    go(ROOKERY, T0)
    loot(T0 + 40)
    F:IdleTick(T0 + 2000)
    assertEqual(saved()[1].activeSec, 40)
  end)
end)

test("Farm auto: the shortest kept holds at a logout and for one left open, which then says nothing", function()
  for _, reason in ipairs({ "logout", "stale" }) do
    world(function(said)
      begin(T0)
      local n = #said
      if reason == "logout" then
        F:OnLogoutIntent(); F:OnLogout()
        NS.State.farmLogoutIntent = nil
      else
        F:OnLogout()
        F:Restore(T0 + 9000)
      end
      assertNil(F:Active()); assertEqual(#saved(), 0, reason); assertEqual(#said, n, reason)
    end)
  end
end)

test("Farm auto: the player's session is never ended, split or dropped by a rule", function()
  local starts = {
    ["started by hand"] = function() F:Start(); loot(T0) end,
    ["paused and resumed by hand"] = function() begin(T0 - 120); F:PauseVerb(); F:ResumeVerb() end,
  }
  for name, start in pairs(starts) do
    world(function()
      start()
      local s = F:Active()
      clock.t = T0 + 36000
      F:IdleTick(clock.t)
      assertTrue(F:Active() == s, name)
      travel("Winterspring"); killWindow(4); loot(T0 + 36001)
      assertTrue(F:Active() == s and #saved() == 0, name)
      F:Finish("logout", clock.t)
      assertTrue(saved()[1] == s, name .. ": under five active minutes, saved")
      assertTrue(s.activeSec < 300)
    end)
  end
end)

-- ── quiet ────────────────────────────────────────────────────────────────────────────────────

--- Move outdoors to `zone` at `at` and run the settled read.
local function goZone(zone, at)
  clock.t, place.instance, place.zone = at, nil, zone
  M.__fire("ZONE_CHANGED_NEW_AREA")
  FO._pending.timer.fn()
end

test("Farm auto: Stop throws the session away and keeps this zone quiet until another", function()
  world(function(said)
    begin(T0)
    FA:Stop()
    assertNil(F:Active()); assertEqual(#saved(), 0); assertEqual(FA:Quiet(), "z:Felwood")
    assertEqual(said[#said], "farm session discarded. Automatic start is quiet until you change zone.")
    assertTrue(F._watch == true)
    begin(T0 + 200)
    assertNil(F:Active()); assertEqual(table.concat({ heldCounts() }, ","), "0,0", "nothing held for later")
    goZone("Felwood", T0 + 400)
    assertEqual(FA:Quiet(), "z:Felwood", "the same zone again")
    goZone("", T0 + 410)
    assertEqual(FA:Quiet(), "z:Felwood", "an unread zone is no other place")
    goZone("Winterspring", T0 + 420)
    assertNil(FA:Quiet())
    assertTrue(begin(T0 + 430) ~= nil)
  end)
end)

test("Farm auto: the quiet is this character's, in the saved store", function()
  world(function()
    begin(T0)
    FA:Stop()
    assertEqual(NS.db.global.farm[NS.Util.PlayerKey()].autoQuiet, "z:Felwood", "a reload reads it back")
    with(NS.Util, { PlayerKey = function() return "Beta" end }, function()
      assertNil(FA:Quiet())
      assertTrue(begin(T0 + 200) ~= nil, "another character starts")
      F:Finish("manual", clock.t)
    end)
  end)
end)

test("Farm auto: a finish by hand keeps the place quiet, an instance too; a start by hand ends it", function()
  world(function()
    begin(T0)
    F:FinishVerb()
    assertEqual(#saved(), 1, "kept however short"); assertEqual(FA:Quiet(), "z:Felwood")
    begin(T0 + 200)
    assertNil(F:Active())
    F:Start()
    assertNil(FA:Quiet(), "a start by hand")
    F:FinishVerb()
    goZone("Winterspring", T0 + 400)
    go(ROOKERY, T0 + 500)
    F:FinishVerb()
    assertEqual(FA:Quiet(), "i:2290")
    go(ROOKERY, T0 + 600)
    assertNil(F:Active(), "another area of it"); assertNil(FO._shown)
    go(nil, T0 + 700)
    go(ROOKERY, T0 + 800)
    assertEqual(F:Active().auto, "instance", "left and entered again")
  end)
end)

test("Farm auto: with automatic sessions off, or in a simulation, a finish by hand quiets nothing", function()
  world(function()
    F:Start(); F:FinishVerb()
    assertNil(FA:Quiet())
    set("enabled", true)
    NS.SimStores.farm = {}; F:OnStoreSwapped()
    F:Start(); loot(T0 + 1); F:FinishVerb()
    NS.SimStores.farm = nil; F:OnStoreSwapped()
    assertNil(FA:Quiet())
  end, true)
end)

test("Farm auto: Stop leaves a session of the player's alone", function()
  world(function()
    local s = F:Start()
    FA:Stop()
    assertTrue(F:Active() == s); assertNil(FA:Quiet())
  end)
end)

-- ── the cap ──────────────────────────────────────────────────────────────────────────────────

--- Run `body` with Sessions kept per character at `keep`.
local function keeping(keep, body)
  local g = NS.db.global
  local was = g.farmKeep
  g.farmKeep = keep
  local ok, err = pcall(body)
  g.farmKeep = was
  if not ok then error(err, 0) end
end

test("Farm auto: over the cap the oldest automatic session goes first", function()
  world(function()
    keeping(3, function()
      set("shortest", 0)
      F:Start(); loot(T0); F:FinishVerb()
      for i = 1, 3 do
        goZone("Zone " .. i, T0 + i * 2000)
        begin(T0 + i * 2000)
        F:IdleTick(T0 + i * 2000 + 1100)
      end
      local ids = {}
      for _, s in ipairs(saved()) do ids[#ids + 1] = s.id end
      assertEqual(table.concat(ids, ","), "1,3,4")
    end)
  end)
end)

test("Farm auto: a list full of the player's own keeps no automatic one, said once; one finished by hand stays", function()
  world(function(said)
    F._fullSaid = nil
    keeping(1, function()
      set("shortest", 0)
      F:Start(); loot(T0); F:FinishVerb()
      for i = 1, 2 do
        goZone("Zone " .. i, T0 + i * 2000)
        begin(T0 + i * 2000)
        F:IdleTick(T0 + i * 2000 + 1100)
      end
      assertEqual(#saved(), 1); assertEqual(saved()[1].id, 1)
      local n = 0
      for _, line in ipairs(said) do
        if line == "automatic farm session not saved: your list is full of sessions you started. Raise Sessions kept "
          .. "per character to keep more." then n = n + 1 end
      end
      assertEqual(n, 1, "one line per login")
      goZone("Zone 3", T0 + 9000)
      begin(T0 + 9000)
      F:FinishVerb()
      assertEqual(saved()[1].id, 4, "the player finished it, so it is theirs to keep")
    end)
    F._fullSaid = nil
  end)
end)
