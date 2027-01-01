-- tests/test_farm_auto_rules.lua — modules/FarmAutoRules.lua, the pure rules of automatic farm sessions
-- (LH#61, LH-20): which gains are loots, when enough of them start a session, when one ends, splits, is
-- kept, and what entering an instance does; FarmModel's last activity and pause stamp, which they read;
-- and the Auto start tab's defaults and gray rows (LH-21). Plain tables only but for that last part.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse, assertNil = T.test, T.assertEqual, T.assertTrue, T.assertFalse, T.assertNil

local R, FM = NS.FarmAutoRules, NS.FarmModel
local T0 = 1795000000

-- An open session running since T0; `fields` are laid over it.
local function session(fields)
  local s = FM.New(T0, 1, "Alpha-Realm", "MAGE", "Felwood", "")
  for k, v in pairs(fields or {}) do s[k] = v end
  return s
end

-- One loot in Felwood at each of `times` (seconds past T0), `within` minutes kept.
local function loots(times, within)
  local l = {}
  for _, at in ipairs(times) do R.AddLoot(l, T0 + at, T0 + at, "Felwood", "", within or 5) end
  return l
end

test("FarmAuto KindOf: corpses and Mythic+ are kills; containers and quests are nothing", function()
  assertEqual(R.KindOf("KILL"), "kills"); assertEqual(R.KindOf("MPLUS"), "kills")
  assertEqual(R.KindOf("GATHERING"), "gathering"); assertEqual(R.KindOf("FISHING"), "fishing")
  for _, src in ipairs({ "CONTAINER", "QUEST", "VENDOR", "MAIL", "ROLL", "OTHER" }) do assertNil(R.KindOf(src)) end
  assertNil(R.KindOf(nil))
end)

test("FarmAuto start: gains in one second are one loot; the third loot starts, backdated", function()
  local l = loots({ 0, 0, 60, 60 })
  assertNil(R.StartFrom(l, 3, 5), "four gains, two loots")
  R.AddLoot(l, T0 + 120, T0 + 120, "Felwood", "", 5)
  local st = R.StartFrom(l, 3, 5)
  assertEqual(st.from, T0); assertEqual(st.n, 3); assertEqual(st.sec, 120)
  assertEqual(st.zone, "Felwood"); assertEqual(st.subzone, "")
end)

test("FarmAuto start: the window is inclusive at 5:00 and closed at 5:01", function()
  local a, b = loots({ 0, 100, 300 }), loots({ 0, 100, 301 })
  assertEqual(R.StartFrom(a, 3, 5).from, T0)
  assertNil(R.StartFrom(b, 3, 5)); assertEqual(#b, 2, "the first loot is pruned")
end)

test("FarmAuto start: a loot before the last one, the clock set back, is the first again", function()
  local l = loots({ 0, 60, -600 })
  assertEqual(#l, 1); assertEqual(l[1].t, T0 - 600)
  assertNil(R.StartFrom(l, 3, 5))
  assertEqual(R.StartFrom(loots({ 0, 60, -600, -590, -580 }), 3, 5).sec, 20)
end)

test("FarmAuto start: one loot is enough when one is asked for", function()
  local st = R.StartFrom(loots({ 40 }), 1, 5)
  assertEqual(st.from, T0 + 40); assertEqual(st.n, 1); assertEqual(st.sec, 0)
  assertNil(R.StartFrom({}, 1, 5), "no loot, no start")
end)

test("FarmAuto start: the session dates from the window's opening, the earliest of one second's gains", function()
  -- red under: a start at the loot line, which leaves the corpse window just before it outside.
  local l = {}
  R.AddLoot(l, T0 + 10, T0 + 10, "Felwood", "Jadefire Glen", 5)
  R.AddLoot(l, T0 + 10, T0 + 7, "Felwood", "Jadefire Glen", 5)
  assertEqual(#l, 1)
  local st = R.StartFrom(l, 1, 5)
  assertEqual(st.from, T0 + 7); assertEqual(st.sec, 0, "the length runs from loot to loot")
  assertEqual(st.subzone, "Jadefire Glen")
end)

test("FarmAuto start: its zone is the one most of its loots were in, the latest of equals", function()
  local function home(...)
    local l = {}
    for i, zone in ipairs({ ... }) do R.AddLoot(l, T0 + i, T0 + i, zone, "", 5) end
    return R.StartFrom(l, 1, 5).home
  end
  assertEqual(home("Felwood", "Felwood", "Winterspring"), "Felwood")
  assertEqual(home("Felwood", "Winterspring", "Felwood"), "Felwood")
  assertEqual(home("Felwood", "Winterspring"), "Winterspring")
  assertEqual(home("Felwood", "", ""), "Felwood", "an unread zone is no zone"); assertNil(home("", ""))
end)

test("FarmAuto start: a shorter window set later counts only the loots still inside it", function()
  -- red under: a start on loots kept under the old, longer setting.
  local l = loots({ 0, 250, 290 }, 5)
  assertNil(R.StartFrom(l, 3, 1))
  local st = R.StartFrom(l, 2, 1)
  assertEqual(st.from, T0 + 250); assertEqual(st.n, 2); assertEqual(st.sec, 40)
end)

test("FarmModel LastActivity: the last gain, the clock's start, or the open pause", function()
  local s = session()
  assertEqual(FM.LastActivity(s), T0, "running, nothing gained")
  s.lastGainAt = T0 + 100
  assertEqual(FM.LastActivity(s), T0 + 100)
  FM.Pause(s, "afk", T0 + 400)
  assertEqual(s.pausedAt, T0 + 400); assertEqual(FM.LastActivity(s), T0 + 400)
  FM.Pause(s, "manual", T0 + 900)
  assertEqual(s.pausedAt, T0 + 400, "a second pause does not move the first one's stamp")
  FM.Resume(s, T0 + 1000)
  assertNil(s.pausedAt); assertEqual(FM.LastActivity(s), T0 + 1000, "a resume is activity")
  FM.Pause(s, "idle", T0 + 500)
  assertEqual(s.pausedAt, T0 + 1000, "never before the clock started")
  assertEqual(FM.LastActivity(session({ runningSince = false })), T0, "no gain and no stamp: the start")
end)

test("FarmModel Close: the open-only fields of an automatic session go, its record stays", function()
  local s = session({ auto = "loot", autoN = 3, autoSec = 120, autoFrom = "zone", owned = true, endMin = 15,
    pausedAt = T0, lootZone = "Felwood", instanceID = 2290, leftAt = T0,
    awayZone = "Winterspring", awayN = 2, awayAt = T0, awayWindow = T0 })
  FM.Log(s, T0 + 5, "d")
  assertTrue(FM.Close(s, "idle", T0 + 60))
  for _, k in ipairs({ "pausedAt", "lootZone", "instanceID", "leftAt", "awayZone", "awayN", "awayAt",
    "awayWindow" }) do assertNil(s[k], k) end
  assertEqual(s.auto, "loot"); assertEqual(s.autoN, 3); assertEqual(s.autoSec, 120)
  assertEqual(s.autoFrom, "zone"); assertEqual(s.owned, true); assertEqual(s.endMin, 15)
  assertEqual(s.endReason, "idle")
end)

test("FarmAuto words: how an automatic session started; nil for a player's", function()
  -- red under: seconds rounded away under a minute, a plural of one, or words on a hand-started session.
  local function started(f) return R.StartedText(session(f)) end
  assertEqual(started({ auto = "loot", autoN = 3, autoSec = 120 }), "Automatically, 3 loots in 2 min")
  assertEqual(started({ auto = "loot", autoN = 3, autoSec = 40 }), "Automatically, 3 loots in 40 sec")
  assertEqual(started({ auto = "loot", autoN = 1, autoSec = 0 }), "Automatically, 1 loot")
  assertEqual(started({ auto = "loot", autoFrom = "zone" }), "Automatically, 3 loots in a new zone")
  assertEqual(started({ auto = "instance" }), "Automatically, on entering")
  assertEqual(started({ auto = "instance", owned = true }), "Automatically, on entering", "taken over, it still says so")
  assertNil(started())
end)

test("FarmAuto words: why it ended; nil for a player's and for an open one", function()
  local function ended(reason, f)
    f = f or { auto = "loot" }
    f.endReason = reason
    return R.EndedText(session(f))
  end
  assertEqual(ended("idle", { auto = "loot", endMin = 15 }), "15 idle minutes")
  assertEqual(ended("idle", { auto = "loot", endMin = 1 }), "1 idle minute")
  assertEqual(ended("left"), "You left the instance"); assertEqual(ended("zone"), "You looted in a new zone")
  assertEqual(ended("instance"), "You entered an instance"); assertEqual(ended("manual"), "By you")
  assertEqual(ended("logout"), "You logged out"); assertEqual(ended("stale"), "Left open, closed later")
  assertNil(ended(nil), "still open"); assertNil(ended("manual", {}), "the player's own")
end)

test("FarmAuto words: the tooltip rows are both texts, or the start alone while it is open", function()
  local s = session({ auto = "loot", autoN = 3, autoSec = 120 })
  local rows = R.TipRows(s)
  assertEqual(#rows, 1); assertEqual(rows[1].label, "Started")
  s.endReason, s.endMin = "idle", 15
  rows = R.TipRows(s)
  assertEqual(#rows, 2); assertEqual(rows[2].label .. ": " .. rows[2].text, "Ended: 15 idle minutes")
  assertNil(R.TipRows(session()))
end)

test("FarmAuto end: idle minutes run from the last activity; 0 never ends", function()
  local s = session({ auto = "loot", lastGainAt = T0 + 100 })
  assertNil(R.IdleEnd(s, T0 + 999, 15)); assertEqual(R.IdleEnd(s, T0 + 1000, 15), T0 + 100)
  assertNil(R.IdleEnd(s, T0 + 90000, 0)); assertNil(R.IdleEnd(s, T0 + 90000, nil))
  FM.Pause(s, "afk", T0 + 400)
  assertNil(R.IdleEnd(s, T0 + 1299, 15)); assertEqual(R.IdleEnd(s, T0 + 1300, 15), T0 + 400)
end)

test("FarmAuto end: a session the player started, or took over, never ends by itself", function()
  assertNil(R.IdleEnd(session(), T0 + 90000, 15))
  assertNil(R.IdleEnd(session({ auto = "loot", owned = true }), T0 + 90000, 15))
end)

test("FarmAuto keep: only a short open-world session nobody touched is dropped", function()
  local function keeps(fields, reason, shortest)
    fields.auto, fields.activeSec = fields.auto or "loot", fields.activeSec or 299
    return R.Keeps(session(fields), reason or "idle", shortest or 5)
  end
  assertFalse(keeps({})); assertTrue(keeps({ activeSec = 300 }))
  assertTrue(keeps({}, "manual"), "finished by hand"); assertTrue(keeps({ owned = true }))
  assertTrue(keeps({ auto = "instance" })); assertTrue(keeps({}, "idle", 0), "0 keeps all")
  assertTrue(R.Keeps(session({ activeSec = 1 }), "logout", 5), "the player's own")
end)

test("FarmAuto split: a loot in another zone, for an open-world automatic session only", function()
  local function splits(fields, zone, inInstance, on)
    local s = session({ auto = "loot", lootZone = "Felwood" })
    for k, v in pairs(fields) do s[k] = v end
    return R.Splits(s, zone, inInstance, on)
  end
  assertTrue(splits({}, "Winterspring", false, true))
  assertFalse(splits({}, "Felwood", false, true)); assertFalse(splits({}, "", false, true))
  assertFalse(splits({}, nil, false, true), "a zone not read"); assertFalse(splits({}, "Winterspring", true, true))
  assertFalse(splits({}, "Winterspring", false, false))
  assertFalse(splits({ auto = "instance" }, "Winterspring", false, true))
  assertFalse(splits({ owned = true }, "Winterspring", false, true))
  assertFalse(splits({ lootZone = "" }, "Winterspring", false, true))
  local s = session({ auto = "loot" })
  assertFalse(R.Splits(s, "Winterspring", false, true), "nothing looted yet")
  assertFalse(R.Splits(session({ lootZone = "Felwood" }), "Winterspring", false, true), "the player's own")
end)

test("FarmAuto split: three loots in a row in one other zone, a window and its lines counted once", function()
  local s = session({ auto = "loot", lootZone = "Felwood" })
  local function away(zone, at, window) return R.CountAway(s, zone, T0 + at, window) end
  assertFalse(away("Winterspring", 0, true)); assertFalse(away("Winterspring", 10), "its lines, to the lead's edge")
  assertEqual(s.awayN, 1)
  assertFalse(away("Winterspring", 11)); assertFalse(away("Winterspring", 11), "one second is one loot")
  assertEqual(s.awayN, 2)
  assertTrue(away("Winterspring", 900), "however long between them")
  assertFalse(away("Moonglade", 910), "another zone counts from one"); assertEqual(s.awayN, 1)
  assertFalse(away("Moonglade", 5), "a clock set back too"); assertEqual(s.awayN, 1)
  R.ClearAway(s)
  assertNil(s.awayZone); assertNil(s.awayN); assertNil(s.awayAt); assertNil(s.awayWindow)
end)

test("FarmAuto place: the instance, else the zone, else nothing", function()
  assertEqual(R.PlaceKey(2290, "Mists of Tirna Scithe"), "i:2290"); assertEqual(R.PlaceKey(nil, "Felwood"), "z:Felwood")
  assertNil(R.PlaceKey(nil, "")); assertNil(R.PlaceKey(nil, nil))
end)

test("FarmAuto instance: starts, replaces an automatic session, and leaves the player's to the question", function()
  local function opts(over)
    local o = { enabled = true, instances = true, party = true, raid = true, scenario = true, pvp = true }
    for k, v in pairs(over or {}) do o[k] = v end
    return o
  end
  assertEqual(R.InstanceAction(2290, "party", nil, opts()), "start")
  assertEqual(R.InstanceAction(2290, "party", session({ auto = "loot" }), opts()), "replace")
  assertNil(R.InstanceAction(2290, "party", session(), opts()))
  assertNil(R.InstanceAction(2290, "party", session({ auto = "loot", owned = true }), opts()))
  assertNil(R.InstanceAction(2290, "party", session({ auto = "instance", instanceID = 2290 }), opts()), "its own")
  assertEqual(R.InstanceAction(2291, "party", session({ auto = "instance", instanceID = 2290 }), opts()), "replace")
  assertNil(R.InstanceAction(2290, "party", nil, opts({ party = false })))
  assertNil(R.InstanceAction(2290, "party", nil, opts({ instances = false })))
  assertNil(R.InstanceAction(2290, "party", nil, opts({ enabled = false })))
  assertNil(R.InstanceAction(nil, nil, nil, opts())); assertNil(R.InstanceAction(2290, "none", nil, opts()))
  assertEqual(R.InstanceAction(1505, "arena", nil, opts()), "start")
  assertNil(R.InstanceAction(1505, "arena", nil, opts({ pvp = false })), "an arena reads the pvp switch")
end)

-- ── the Auto start tab (LH-21, settings/SchemaFarm.lua) ──────────────────────────────────────────

local F, SF = NS.Farm, NS.SchemaFarm
local AUTO, OFFER = "settings.farm.auto.", "settings.farm.offer."

-- The tab's rows in the approved board's order, two to a line.
local TAB = {
  { "Out in the world", { "auto.enabled", "auto.kills", "auto.loots", "auto.gathering", "auto.within", "auto.fishing" } },
  { "Instances", { "auto.instances", "offer.enabled", "offer.party", "offer.raid", "offer.scenario", "offer.pvp" } },
  { "Ending", { "auto.endIdle", "auto.shortest", "auto.split" } },
  { "Notice", { "auto.notice", "auto.noticeSec", "auto.chat", "auto.sound", "auto.soundChannel", "auto.panel" } },
}
local DEFAULTS = { enabled = true, kills = true, gathering = true, fishing = true, loots = 3, within = 5,
  instances = true, endIdle = 15, shortest = 5, split = true,
  notice = true, noticeSec = 8, chat = true, sound = false, soundChannel = "Master", panel = false }
local KINDS = { "party", "raid", "scenario", "pvp" }

local function autoRow(leaf) return NS.Schema:FindRow(AUTO .. leaf) end

--- Run `body` with chat quiet, then put every switch a case writes back as it was.
local function settings(body)
  local cf = T.mocks.DEFAULT_CHAT_FRAME
  local say = cf.AddMessage
  cf.AddMessage = function() end
  local paths, was = { AUTO .. "enabled", AUTO .. "instances", AUTO .. "notice", AUTO .. "sound", OFFER .. "enabled" }, {}
  for i, path in ipairs(paths) do was[i] = NS.Schema:Get(path) end
  local ok, err = pcall(body)
  for i, path in ipairs(paths) do NS.Schema:Set(path, was[i]) end
  cf.AddMessage = say
  if not ok then error(err, 0) end
end

test("Farm page: Auto start holds the twenty-one rows in order, under four subsections", function()
  local want, got = {}, {}
  for _, sub in ipairs(TAB) do
    for _, leaf in ipairs(sub[2]) do want[#want + 1] = sub[1] .. ":" .. leaf end
  end
  for _, row in ipairs(NS.Schema.Schema) do
    local leaf = row.path:match("^settings%.farm%.(.+)$")
    if row.page == "Farm" and row.group == "Auto start" then got[#got + 1] = row.subgroup .. ":" .. leaf end
    if row.page == "Farm" and row.group == "General" then assertNil(leaf:match("^offer%."), leaf .. " left General") end
  end
  assertEqual(#got, 21); assertEqual(table.concat(got, ","), table.concat(want, ","))
  assertEqual(table.concat(SF.TABS, "|"), "General|Auto start|Activity")
end)

test("Farm page: automatic sessions ship on, with every other choice made; the offer's defaults stay on", function()
  local shipped, n = NS.defaults.profile.settings.farm.auto, 0
  for leaf, v in pairs(DEFAULTS) do
    n = n + 1
    assertEqual(shipped[leaf], v, leaf); assertEqual(autoRow(leaf).default, v, leaf .. "'s row")
  end
  for leaf in pairs(shipped) do n = n - 1; assertTrue(DEFAULTS[leaf] ~= nil, leaf .. " has a row") end
  assertEqual(n, 0)
  assertTrue(NS.defaults.profile.settings.farm.offer.enabled)
  for _, kind in ipairs(KINDS) do assertTrue(NS.defaults.profile.settings.farm.offer[kind], kind) end
end)

test("Farm page: the Auto start sliders cover the approved ranges", function()
  for leaf, r in pairs({ loots = { 1, 20 }, within = { 1, 30 }, endIdle = { 0, 60 }, shortest = { 0, 30 },
                         noticeSec = { 3, 30 } }) do
    local row = autoRow(leaf)
    assertEqual(row.min, r[1], leaf); assertEqual(row.max, r[2], leaf); assertEqual(row.step, 1, leaf)
  end
end)

test("Farm page: every Auto start row says its default, then what it needs", function()
  -- red under: a row with no default sentence, a tail naming a label no row carries, or words after it.
  local master = autoRow("enabled")
  assertTrue(master.tooltip:find("Default: on.", 1, true) ~= nil)
  assertNil(master.tooltip:find("Needs", 1, true), "the master needs nothing")
  for _, row in ipairs(NS.Schema.Schema) do
    if row.page == "Farm" and row.group == "Auto start" then
      local said = row.tooltip:match("Default: ([^.]+)%.")
      if row.type == "bool" then
        assertEqual(said, row.default and "on" or "off", row.path)
      elseif row.type == "string" then
        assertEqual(said, row.values[1].text, row.path); assertEqual(row.default, row.values[1].value)
      else
        assertEqual(said:match("^%d+"), tostring(row.default), row.path)
      end
      if row ~= master and row.path ~= OFFER .. "enabled" then
        assertTrue(row.tooltip:find("Needs [^.]+%.$") ~= nil, row.path .. " ends on what it needs")
      end
    end
  end
  local needs = "Needs " .. master.label .. "."
  for leaf in pairs(DEFAULTS) do
    if leaf ~= "enabled" then assertTrue(autoRow(leaf).tooltip:find(needs, 1, true) ~= nil, leaf) end
  end
  assertTrue(autoRow("noticeSec").tooltip:find("Needs " .. autoRow("notice").label .. ".", 1, true) ~= nil)
  assertTrue(autoRow("soundChannel").tooltip:find("Needs " .. autoRow("sound").label .. ".", 1, true) ~= nil)
  local kinds = "Needs " .. NS.Schema:FindRow(OFFER .. "enabled").label .. " or " .. autoRow("instances").label .. "."
  assertEqual(SF.NEEDS_KINDS, kinds)
end)

test("Farm page: with the master off every automatic row is gray but the master", function()
  settings(function()
    local function gray(leaf) return autoRow(leaf).disabledIf() end
    assertNil(autoRow("enabled").disabledIf); assertEqual(SF._autoOff(), true)
    for leaf in pairs(DEFAULTS) do if leaf ~= "enabled" then assertEqual(gray(leaf), true, leaf) end end
    NS.Schema:Set(AUTO .. "enabled", true)
    assertEqual(SF._autoOff(), false)
    for leaf in pairs(DEFAULTS) do
      if leaf ~= "enabled" then assertEqual(gray(leaf), leaf == "soundChannel", leaf .. ", with Play a sound off") end
    end
    NS.Schema:Set(AUTO .. "sound", true)
    assertEqual(gray("soundChannel"), false)
    NS.Schema:Set(AUTO .. "notice", false)
    assertEqual(gray("noticeSec"), true, "no notice, no seconds"); assertEqual(gray("chat"), false)
  end)
end)

test("Farm page: the four instance kinds gray only with neither the offer nor an automatic start in force", function()
  settings(function()
    for _, case in ipairs({ { true, true, false }, { true, false, false }, { false, true, false }, { false, false, true } }) do
      local offer, auto, want = case[1], case[2], case[3]
      NS.Schema:Set(OFFER .. "enabled", offer)
      NS.Schema:Set(AUTO .. "enabled", true); NS.Schema:Set(AUTO .. "instances", auto)
      for _, kind in ipairs(KINDS) do
        assertEqual(NS.Schema:FindRow(OFFER .. kind).disabledIf(), want, ("%s: offer %s, instances %s"):format(
          kind, tostring(offer), tostring(auto)))
      end
    end
    NS.Schema:Set(AUTO .. "instances", true); NS.Schema:Set(AUTO .. "enabled", false)
    assertEqual(SF._kindsOff(), true, "Start in instances counts only under the master")
  end)
end)

test("Farm AutoOpts: the live profile's choices, a missing one read from the defaults", function()
  settings(function()
    local opts = F.AutoOpts()
    assertEqual(opts.enabled, false); assertEqual(opts.loots, 3)
    NS.Schema:Set(AUTO .. "enabled", true)
    assertEqual(opts.enabled, true, "a table kept since before the write is live")
    local farm = NS.db.profile.settings.farm
    local stored = farm.auto
    farm.auto = { loots = 7 }
    local need, within = opts.loots, opts.within
    farm.auto = nil
    local bare = opts.endIdle
    farm.auto = stored
    assertEqual(need, 7); assertEqual(within, 5); assertEqual(bare, 15)
  end)
end)
