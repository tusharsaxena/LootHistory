-- tests/test_farm_auto_notice.lua — what the player is told of a farm session that starts, splits or ends by
-- itself (LH#61): the notice on LibKa0s-Toast-1.0 and the chat line with its link (modules/FarmAutoNotice.lua).
--
-- After tests/test_farm_auto.lua, with the addon brought up. Every case runs on scratch stores with time() on a
-- test clock, and leaves no session, no card, no link callback and the automatic settings as it found them. It runs
-- on both kit profiles.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse, assertNil =
  T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse, T.assertNil

local F, FA, FN, FO, FP, FD = NS.Farm, NS.FarmAuto, NS.FarmAutoNotice, NS.FarmOffer, NS.FarmPanel, NS.FarmDetails
local toast = FN:Toast()
local T0 = 1795000000
local ROOKERY = { id = 2290, name = "The Rookery", kind = "party" }
local clock, place = { t = T0 }, nil

local function with(t, fields, fn)
  local saved = {}
  for k, v in pairs(fields) do saved[k] = { v = rawget(t, k) }; rawset(t, k, v) end
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do rawset(t, k, s.v) end
  if not ok then error(err, 0) end
end

local PLANTED = {
  time = function() return clock.t end,
  GetRealZoneText = function() return place.zone end,
  GetZoneText = function() return place.zone end,
  GetSubZoneText = function() return "" end,
  GetMinimapZoneText = function() return "" end,
  IsResting = function() return false end,
  IsInInstance = function() if place.instance then return true, place.instance.kind end return false, "none" end,
  GetInstanceInfo = function()
    local i = place.instance or { name = "Kalimdor", kind = "none", id = 1 }
    return i.name, i.kind, 1, "Normal", 5, 0, false, i.id
  end,
  GetItemInfo = function() return nil end,
}

local function set(leaf, v) NS.Schema:Set("settings.farm.auto." .. leaf, v) end

--- Run `body(said)` in Felwood at T0 with automatic sessions on (`off`: off, as tests/run.lua starts them), every chat line, its
--- prefix stripped, in `said`; then put everything back.
local function world(body, off)
  local g, cf, farm = NS.db.global, M.DEFAULT_CHAT_FRAME, NS.db.profile.settings.farm
  local saved = { g.farm, g.history, g.daily, cf.AddMessage, farm.auto }
  local said = {}
  g.farm, g.history, g.daily = {}, {}, {}
  farm.auto = {}
  for k, v in pairs(saved[5]) do farm.auto[k] = v end
  cf.AddMessage = function(_, line)
    said[#said + 1] = tostring(line):gsub("^" .. NS.PREFIX:gsub("%p", "%%%0") .. " ", "")
  end
  clock.t, place = T0, { zone = "Felwood" }
  FN._linked = nil
  local ok, err
  with(M, PLANTED, function()
    ok, err = pcall(function()
      if not off then set("enabled", true) end
      body(said)
    end)
    NS.SimStores.farm = nil
    if F:Active() then F:Finish("manual", clock.t) end
    farm.auto = saved[5]
    F:Reconcile()
    FO:Hide(); FO:Sync()
    NS.CancelDeferral(FO._pending)
    FO._pending, FO._current = nil, nil
    FN:Disable()
    FN._linked = nil
    FP:Hide(); FD:Hide()
  end)
  NS.GainFeed:ResetState()
  g.farm, g.history, g.daily, cf.AddMessage = saved[1], saved[2], saved[3], saved[4]
  if not ok then error(err, 0) end
end

local function loot(at)
  clock.t = at
  local g = NS.GainFeed:Begin("ITEM")
  g.id, g.link, g.qty, g.quality, g.source = 2589, "|cffffffff|Hitem:2589::::|h[Linen Cloth]|h|r", 2, 1, "KILL"
  g.record = { vendorPrice = 13 }
  NS.GainFeed:SendChat(g)
end

--- Three loots a minute apart from `at`: an automatic session dated from it.
local function begin(at)
  loot(at); loot(at + 60); loot(at + 120)
  return F:Active()
end

local function go(instance, zone, at)
  clock.t, place.instance, place.zone = at, instance, zone
  M.__fire("ZONE_CHANGED_NEW_AREA")
  FO._pending.timer.fn()
end

-- The card's frame, built on first use, with its point recorded: the kit's frames keep none.
local function frame()
  if not toast:Frame() then
    toast:Preview({ sample = true, s = { zone = "" }, info = { kind = "loot", n = 1, sec = 0 } })
    toast:Clear()
  end
  local f = toast:Frame()
  if not rawget(f, "__at") then
    f.__at = {}
    f.SetPoint = function(_, ...) f.__at = { ... } end
    f.GetPoint = function() return unpack(f.__at) end
  end
  return f
end

local function card(s) return toast:FrameFor(s) end
local function click(b) b:GetScript("OnClick")(b, "LeftButton") end
local function clickLink(link) M.EventRegistry:TriggerEvent("SetItemRef", link, "[x]", "LeftButton") end
local function linkIn(line) return line:match("|H(addon:.-)|h") end

--- A chat line as read: its link's escapes gone.
local function plain(line)
  return (line:gsub("|c%x%x%x%x%x%x%x%x(|H.-|h.-|h)|r", "%1"):gsub("|H.-|h(.-)|h", "%1"))
end

local function callbacks()
  local n = 0
  for _, r in ipairs(M.__registrations()) do
    if r.kind == "callback" and r.owner == FN then n = n + 1 end
  end
  return n
end

-- ── the shell ────────────────────────────────────────────────────────────────────────────────

test("Farm notice: no frame, callback or line while automatic sessions are off", function()
  -- red under: a shell or a sample built at load, or for a player who never turned this on.
  local built = toast:Stats().built   -- false when the suite runs on its own
  world(function(said)
    begin(T0)
    FP:SetTestMode(true); FP:SetTestMode(false)
    assertEqual(#said, 0)
    assertEqual(callbacks(), 0)
    assertEqual(toast:Stats().visible, 0); assertEqual(toast:Stats().built, built)
  end, true)
  local fresh = NS.NewToast({ build = function() end })
  assertFalse(fresh:Stats().built, "a new shell holds no frame")
end)

-- ── the card ─────────────────────────────────────────────────────────────────────────────────

test("Farm notice: the card names the place and the loots, for the seconds set", function()
  world(function()
    set("noticeSec", 12)
    frame()
    local s, wait
    local timer = M.C_Timer.NewTimer
    with(M.UIParent, { GetHeight = function() return 1000 end }, function()
      with(M.C_Timer, { NewTimer = function(sec, fn) wait = sec == 12 and sec or wait; return timer(sec, fn) end },
        function() s = begin(T0) end)
    end)
    assertEqual(wait, 12)
    local f = card(s)
    assertTrue(f ~= nil and f:IsShown())
    assertEqual(f.title:GetText(), "Farm session started"); assertEqual(f.place:GetText(), "Felwood")
    assertEqual(f.reason:GetText(), "3 loots in 2 minutes")
    assertEqual(f.open.text:GetText(), "Open panel"); assertEqual(f.stop.text:GetText(), "Stop")
    assertEqual(f:GetWidth(), 380); assertEqual(f:GetHeight(), 76)
    local p, rel, rp, x, y = f:GetPoint(1)
    assertTrue(rel == M.UIParent)
    assertEqual(table.concat({ p, rp, x, y }, " "), "CENTER BOTTOM 0 750", "where the offer opens")
    local text = f.title:GetWidth()
    assertTrue(T.textWidth("3 loots in 30 minutes") <= text, "the line fits beside the buttons")
  end)
end)

test("Farm notice: how it started, in words", function()
  local cases = {
    { function() set("loots", 1); loot(T0) end, "1 loot" },
    { function() loot(T0); loot(T0 + 20); loot(T0 + 40) end, "3 loots in 40 seconds" },
    { function() loot(T0); loot(T0 + 30); loot(T0 + 90) end, "3 loots in 1 minute" },
    { function() go(ROOKERY, "The Rookery", T0) end, "Dungeon" },
  }
  for _, c in ipairs(cases) do
    world(function()
      c[1]()
      assertEqual(card(F:Active()).reason:GetText(), c[2])
    end)
  end
end)

test("Farm notice: Sound channel reaches the card's sound and the one played with no card", function()
  -- red under: either path left on Master, or a stray stored word handed to the client.
  local function heard(leaves)
    local on = {}
    world(function()
      with(M, { SOUNDKIT = { UI_EPICLOOT_TOAST = 1 }, PlaySound = function(_, c) on[#on + 1] = c end }, function()
        for k, v in pairs(leaves) do NS.db.profile.settings.farm.auto[k] = v end
        begin(T0)
      end)
    end)
    return table.concat(on, ",")
  end
  assertEqual(heard({ sound = true }), "Master")
  assertEqual(heard({ sound = true, soundChannel = "SFX" }), "SFX", "the card's")
  assertEqual(heard({ sound = true, notice = false, soundChannel = "Dialog" }), "Dialog", "with no card")
  assertEqual(heard({ sound = true, notice = false, soundChannel = "Ambience" }), "Master")
end)

test("Farm notice: notice, chat, sound and panel each change their own output alone", function()
  local function outputs(leaves)
    local out
    world(function(said)
      local sounds = 0
      with(M, { SOUNDKIT = { UI_EPICLOOT_TOAST = 1 }, PlaySound = function() sounds = sounds + 1 end }, function()
        for k, v in pairs(leaves) do set(k, v) end
        local s = begin(T0)
        out = ("card %s, lines %d, sounds %d, panel %s"):format(tostring(card(s) ~= nil), #said, sounds,
          tostring(FP:IsShown()))
      end)
    end)
    return out
  end
  assertEqual(outputs({}), "card true, lines 1, sounds 0, panel false")
  assertEqual(outputs({ notice = false }), "card false, lines 1, sounds 0, panel false")
  assertEqual(outputs({ chat = false }), "card true, lines 0, sounds 0, panel false")
  assertEqual(outputs({ sound = true }), "card true, lines 1, sounds 1, panel false")
  assertEqual(outputs({ sound = true, notice = false }), "card false, lines 1, sounds 1, panel false")
  assertEqual(outputs({ panel = true }), "card true, lines 1, sounds 0, panel true")
end)

test("Farm notice: Stop throws the session away and keeps the place quiet", function()
  world(function()
    local s = begin(T0)
    click(card(s).stop)
    assertNil(F:Active()); assertNil(card(s)); assertEqual(FA:Quiet(), "z:Felwood")
  end)
end)

test("Farm notice: Open panel shows it and the session goes on; the close mark touches nothing", function()
  world(function()
    local s = begin(T0)
    click(card(s).open)
    assertTrue(FP:IsShown()); assertNil(card(s)); assertTrue(F:Active() == s and s.runningSince ~= nil)
    F:FinishVerb()
    place.zone = "Winterspring"
    go(nil, "Winterspring", T0 + 500)
    s = begin(T0 + 510)
    toast:Dismiss()
    assertNil(card(s)); assertTrue(F:Active() == s); assertNil(s.owned); assertNil(FA:Quiet())
  end)
end)

test("Farm notice: the card goes when its session ends, splits or becomes the player's", function()
  local acts = {
    finish = function() F:FinishVerb() end,
    idle = function() F:IdleTick(T0 + 5000) end,
    pause = function() F:PauseVerb() end,
    off = function() set("enabled", false) end,
    split = function() place.zone = "Winterspring"; loot(T0 + 130); loot(T0 + 140); loot(T0 + 150) end,
    ["stand-down"] = function() NS.Lifecycle:Hold(NS.HOLD_PERF) end,
  }
  for name, act in pairs(acts) do
    world(function()
      local s = begin(T0)
      assertTrue(card(s) ~= nil)
      act()
      assertEqual(toast:Stats().visible, 0, name); assertEqual(toast:Stats().waiting, 0, name)
      NS.Lifecycle:Release(NS.HOLD_PERF)
    end)
  end
end)

-- ── test mode ────────────────────────────────────────────────────────────────────────────────

test("Farm notice: farm test shows a sample tagged TEST that alone can be dragged, and its place is kept", function()
  world(function()
    local f = frame()
    FP:SetTestMode(true)
    assertTrue(f:IsShown()); assertTrue(f.title:GetText():find("TEST|r · Farm session started", 1, true) ~= nil)
    assertEqual(f.place:GetText(), "Felwood"); assertTrue(toast:Stats().sticky)
    f:GetScript("OnDragStart")(f)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", M.UIParent, "TOPLEFT", 30, -40)
    f:GetScript("OnDragStop")(f)
    local pt = NS.db.profile.settings.farm.auto.point
    assertEqual(table.concat(pt, " "), "TOPLEFT TOPLEFT 30 -40")
    FP:SetTestMode(false)
    assertFalse(f:IsShown())
    local s = begin(T0)
    f = card(s)
    local p, _, _, x, y = f:GetPoint(1)
    assertEqual(p .. x .. y, "TOPLEFT30-40", "a real one opens there")
    f:GetScript("OnDragStart")(f)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", M.UIParent, "TOPLEFT", 1, -1)
    f:GetScript("OnDragStop")(f)
    assertEqual(NS.db.profile.settings.farm.auto.point[3], 30, "not dragged outside test mode")
  end)
end)

test("Farm notice: a real start takes the sample's place; with the notice off there is no sample", function()
  world(function()
    FP:SetTestMode(true)
    local s = begin(T0)
    assertTrue(card(s) ~= nil); assertEqual(toast:Stats().visible, 1)
    FP:SetTestMode(false)
    assertTrue(card(s) ~= nil, "test mode's end takes only the sample")
    F:FinishVerb()
    set("notice", false)
    FP:SetTestMode(true)
    assertEqual(toast:Stats().visible, 0)
    FP:SetTestMode(false)
  end)
end)

-- ── the chat line ────────────────────────────────────────────────────────────────────────────

test("Farm chat: the start, split and end lines, each with its link", function()
  world(function(said)
    begin(T0)
    for i = 3, 7 do loot(T0 + i * 60) end
    place.zone = "Winterspring"
    loot(T0 + 480); loot(T0 + 490); loot(T0 + 500)
    for i = 1, 5 do loot(T0 + 500 + i * 60) end
    F:IdleTick(T0 + 3000)
    assertEqual(plain(said[1]), "farm session started in Felwood. [Open farm session]")
    assertEqual(plain(said[2]), "new farm session in Winterspring. [Open farm session]")
    assertEqual(plain(said[3]), "farm session ended after 15 idle minutes: 5 min, " .. NS.FarmModel.Coins(6 * 2 * 13)
      .. ". [Open farm session]")
    assertEqual(#said, 3)
    assertEqual(toast:Stats().visible, 0, "no card for the split")
  end)
end)

test("Farm chat: the split shows no second card", function()
  world(function(said)
    begin(T0)
    place.zone = "Winterspring"
    loot(T0 + 130); loot(T0 + 140)
    assertEqual(#said, 1, "nothing before the third")
    loot(T0 + 150)
    assertEqual(#said, 2); assertEqual(toast:Stats().visible, 0)
  end)
end)

test("Farm chat: one idle minute, and leaving an instance", function()
  world(function(said)
    set("endIdle", 1); set("shortest", 0)
    begin(T0)
    F:IdleTick(T0 + 200)
    assertTrue(plain(said[2]):find("farm session ended after 1 idle minute: 2 min, ", 1, true) == 1, said[2])
    go(ROOKERY, "The Rookery", T0 + 300)
    loot(T0 + 330)
    go(nil, "Dornogal", T0 + 340)
    F:IdleTick(T0 + 700)
    assertTrue(plain(said[4]):find("farm session ended, you left the instance: 40 sec, ", 1, true) == 1, said[4])
  end)
end)

test("Farm chat: when an instance's start ends another session, only the start is told", function()
  world(function(said)
    go(ROOKERY, "The Rookery", T0)
    loot(T0 + 30)
    go(nil, "Dornogal", T0 + 60)
    go({ id = 2657, name = "Nerub-ar Palace", kind = "raid" }, "Nerub-ar Palace", T0 + 100)
    assertEqual(#said, 2)
    assertEqual(plain(said[2]), "farm session started in Nerub-ar Palace. [Open farm session]")
    loot(T0 + 110)
    go(nil, "Dornogal", T0 + 200)
    go({ id = 2657, name = "Nerub-ar Palace", kind = "raid" }, "Nerub-ar Palace", T0 + 900)
    assertEqual(#said, 3, "back past the five minutes: over, and another started")
  end)
end)

-- ── the link ─────────────────────────────────────────────────────────────────────────────────

test("Farm link: the client's addon link, with the store, the id and the start", function()
  local s = { id = 7, startedAt = T0 }
  assertTrue(FN.Link(s, "live"):find("|Haddon:LootHistory:farm:live:7:1795000000|h[Open farm session]|h", 1, true) ~= nil)
  NS.SimStores.farm = {}
  local sim = FN.Link(s)
  NS.SimStores.farm = nil
  assertTrue(sim:find(":farm:sim:7:", 1, true) ~= nil)
end)

test("Farm link: a click opens the open session's panel, and never closes it", function()
  world(function(said)
    begin(T0)
    local link = linkIn(said[1])
    clickLink(link)
    assertTrue(FP:IsShown())
    clickLink(link)
    assertTrue(FP:IsShown(), "a second click is no toggle")
  end)
end)

test("Farm link: a click opens a saved session's summary, and says so when it is gone", function()
  world(function(said)
    set("shortest", 0)
    local s = begin(T0)
    local link = linkIn(said[1])
    F:IdleTick(T0 + 5000)
    assertTrue(NS.db.global.farm[NS.Util.PlayerKey()].sessions[1] == s)
    clickLink(link)
    local w = FD:SummaryWindow()
    assertTrue(w ~= nil and w:IsShown()); assertEqual(w.ref.id, s.id)
    FD:Hide()
    for _, bad in ipairs({ (link:gsub(":%d+$", ":5")), (link:gsub(":live:", ":sim:")) }) do
      assertEqual(FN.OpenLink(bad), "gone", bad)
      assertEqual(said[#said], "that farm session was not kept, or has been deleted.")
    end
    F:Delete({ store = "live", char = s.char, id = s.id })
    assertEqual(FN.OpenLink(link), "gone")
    assertFalse(NS.FadeShown(w))
  end)
end)

test("Farm link: any other link is left alone", function()
  world(function(said)
    begin(T0)
    local n = #said
    for _, link in ipairs({ "addon:LootHistoryX:farm:live:1:1", "addon:LootHistory:other", "item:2589",
                            "addon:LootHistory:farm:live", "" }) do
      assertNil(FN.OpenLink(link), link)
    end
    assertNil(FN.OpenLink(nil))
    assertEqual(#said, n); assertFalse(FP:IsShown())
  end)
end)

test("Farm link: heard from the first link printed, not while stood down, and again after", function()
  world(function()
    NS.Lifecycle:Hold(NS.HOLD_PERF); NS.Lifecycle:Release(NS.HOLD_PERF)
    assertEqual(callbacks(), 0, "none before the first link")
    begin(T0)
    assertEqual(callbacks(), 1)
    F:FinishVerb()
    NS.Lifecycle:Hold(NS.HOLD_PERF)
    assertEqual(callbacks(), 0)
    NS.Lifecycle:Release(NS.HOLD_PERF)
    assertEqual(callbacks(), 1, "the links in chat still work")
  end)
end)

test("Farm link: a client that hears no addon link gets the line without one", function()
  world(function(said)
    with(NS.Compat, { AddOnLinkType = function() return nil end }, function()
      begin(T0)
      assertEqual(said[1], "farm session started in Felwood."); assertEqual(callbacks(), 0)
    end)
  end)
  with(M, { LinkTypes = false }, function() assertNil(NS.Compat.AddOnLinkType()) end)
  with(M, { EventRegistry = false }, function() assertNil(NS.Compat.AddOnLinkType()) end)
  assertEqual(NS.Compat.AddOnLinkType(), "addon")
end)
