local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

-- What the retention leaves behind (docs/superpowers/specs/2026-12-30-permanent-gold-farm-design.md):
-- the v27 step. Every case runs on scratch stores and puts back what it changed.

--- The schema steps over `global` at `version` as AceDB hands it over: the defaults already copied into
--- the raw table. Answers that table.
local function migrated(global, version)
  global.schemaVersion = version or 26
  local real = NS.db
  NS.db = M.LibStub("AceDB-3.0"):New({ global = global }, NS.defaults, true)
  local g = NS.db.global
  local ok, err = pcall(NS.RunMigrations, NS)
  NS.db = real
  if not ok then error(err, 0) end
  return g
end

-- ── v26 -> v27: the default retention is 90 days ─────────────────────────────────────────────

test("Migrate v26->v27: with nothing stored the retention is 90 days, on an old store and a fresh one", function()
  assertEqual(NS.defaults.global.retentionDays, 90)
  assertEqual(migrated({}).retentionDays, 90)
  assertEqual(migrated({}, 0).retentionDays, 90)
end)

test("Migrate v26->v27: a stored 30, the old default, becomes 90; any other value is the player's", function()
  -- red under: a nil written for the new default, which reads as no value until the next load
  assertEqual(migrated({ retentionDays = 30 }).retentionDays, 90)
  for _, days in ipairs({ 14, 60, 0, 7, 90, 180, 365 }) do
    assertEqual(migrated({ retentionDays = days }).retentionDays, days, days .. " stays")
  end
end)

test("Migrate v26->v27: a 30 the v10 step lifts out of a profile becomes 90 too", function()
  local sv = { global = { schemaVersion = 9 }, profiles = { Default = { settings = { retentionDays = 30 } } } }
  local real = NS.db
  NS.db = { global = sv.global, sv = sv }
  local ok, err = pcall(NS.RunMigrations, NS)
  NS.db = real
  if not ok then error(err, 0) end
  assertEqual(sv.global.retentionDays, 90)
end)

test("Migrate v26->v27: a 30 chosen after the step stays, and the step run again changes nothing else", function()
  local g = migrated({ retentionDays = 30 })
  g.retentionDays = 30
  assertEqual(migrated(g, 27).retentionDays, 30, "the player's own 30")
  g = migrated({ retentionDays = 30 })
  assertEqual(migrated(g, 26).retentionDays, 90, "twice is safe")
end)

test("Migrate v26->v27: the confirmed retention is seeded from what the step wrote", function()
  -- red under: SyncRetention before the steps, so a declined confirm writes the old 30 back
  local S, g = NS.Schema, NS.db.global
  local saved = { g.retentionDays, g.schemaVersion, g.history, M.StaticPopup_Show }
  g.retentionDays, g.schemaVersion, g.history = 30, 26, {}
  local ok, err = pcall(function()
    NS:RunMigrations(); S:SyncRetention()
    g.history = { { ts = M.time() - 40 * 86400, itemID = 1 } }
    local shown
    M.StaticPopup_Show = function(_, _, _, data) shown = data end
    S:Set("settings.retentionDays", 7)
    assertTrue(shown ~= nil, "it asks")
    S:ConfirmRetention(7, false)
    assertEqual(g.retentionDays, 90)
  end)
  g.retentionDays, g.schemaVersion, g.history, M.StaticPopup_Show = saved[1], saved[2], saved[3], saved[4]
  S:SyncRetention()
  if not ok then error(err, 0) end
end)

test("Migrate v26->v27: the retired Sessions kept per character goes, and no session with it", function()
  local farm = { ["A-R"] = { sessions = { { id = 1 }, { id = 2 } }, nextId = 3 } }
  local g = migrated({ farmKeep = 1, farm = farm })
  assertEqual(rawget(g, "farmKeep"), nil)
  assertEqual(#g.farm["A-R"].sessions, 2)
end)

-- ── farm sessions: the retention clears the detail, never the session ────────────────────────

local DAY = 86400
local FD, FKV, FM = NS.FarmDetails, NS.FarmKillsView, NS.FarmModel
local CLEARED = "Cleared with old history (Keep history for). The session's totals are kept."

--- A finished session of character `char` that ended `days` ago: 800 copper and one kill.
local function ended(char, id, days, now)
  local at = now - days * DAY
  local s = FM.New(at - 600, id, char, "MAGE", "Duskwood", "")
  FM.Log(s, at - 300, "m", 800, "KILL")
  s.money.KILL = 800
  s.kills = { NS.FarmKills.Pack({ t = 300, npc = 7, name = "Boar", place = 1, copper = 800, xp = 0, looted = true, items = {} }) }
  FM.Bank(s, at)
  FM.Close(s, "manual", at)
  return s
end

--- Run `fn(g, shown, now)` with two characters' saved sessions, ended 2, 40 and 100 days ago (A) and 100
--- days ago (B, whose session from then is open too), no loot rows and a confirmed retention of 90 days.
local function withFarm(fn)
  local S, g = NS.Schema, NS.db.global
  local saved = { g.farm, g.history, g.retentionDays, M.StaticPopup_Show }
  local now = M.time()
  local open = ended("B-R", 2, 100, now)
  open.endedAt, open.endReason = nil, nil
  g.farm = {
    ["A-R"] = { sessions = { ended("A-R", 1, 100, now), ended("A-R", 2, 40, now), ended("A-R", 3, 2, now) }, nextId = 4 },
    ["B-R"] = { sessions = { ended("B-R", 1, 100, now) }, active = open, nextId = 3 },
  }
  g.history, g.retentionDays = {}, 90
  S:SyncRetention()
  local shown = {}
  M.StaticPopup_Show = function(which, a, b, data) shown[#shown + 1] = { which, a, b, data } end
  local cf = M.DEFAULT_CHAT_FRAME
  local add = cf.AddMessage
  cf.AddMessage = function() end
  local ok, err = pcall(fn, g, shown, now)
  FD:Hide()
  cf.AddMessage = add
  g.farm, g.history, g.retentionDays, M.StaticPopup_Show = saved[1], saved[2], saved[3], saved[4]
  NS.SimStores.farm = nil
  S:SyncRetention()
  if not ok then error(err, 0) end
end

local function trimmedIds(g)
  local out = {}
  for _, char in ipairs({ "A-R", "B-R" }) do
    for _, s in ipairs(g.farm[char].sessions) do
      if s.trimmed then out[#out + 1] = char .. s.id end
    end
  end
  return table.concat(out, " ")
end

test("Retention farm: the prune clears an old session's log and kills on every character, once, and nothing else", function()
  withFarm(function(g)
    local old = g.farm["A-R"].sessions[1]
    local totals = NS.Util.DeepCopy(old.totals)
    NS.Database:PruneOld()   -- with no loot row to drop
    assertEqual(trimmedIds(g), "A-R1 B-R1")
    assertEqual(#old.log, 0); assertEqual(old.kills, nil)
    assertEqual(old.totals.money, totals.money); assertEqual(old.money.KILL, 800)
    assertEqual(old.activeSec, 600); assertEqual(old.name, "Duskwood")
    assertEqual(#g.farm["A-R"].sessions, 3, "no session is deleted")
    assertEqual(#g.farm["B-R"].active.log, 1, "never the open one")
    assertEqual(#g.farm["A-R"].sessions[2].log, 1, "nor one inside the retention")
    assertEqual(NS.Farm:CountExpired(90), 0, "and nothing is left to clear")
  end)
end)

test("Retention farm: Always clears nothing, and a simulation's sessions are never touched", function()
  withFarm(function(g, _, now)
    g.retentionDays = 0
    NS.Database:PruneOld()
    assertEqual(trimmedIds(g), "")
    assertEqual(NS.Farm:CountExpired(0), 0)
    local sim = { ["A-R"] = { sessions = { ended("A-R", 9, 100, now) }, nextId = 10 } }
    NS.SimStores.farm, g.retentionDays = sim, 90
    NS.Database:PruneOld()
    assertEqual(sim["A-R"].sessions[1].trimmed, nil)
    assertEqual(trimmedIds(g), "A-R1 B-R1", "the saved store alone")
  end)
end)

test("Retention farm: a shorter value that would only clear sessions asks, and Yes clears them", function()
  -- red under: a confirm that counts loot rows alone
  withFarm(function(g, shown)
    NS.Database:PruneOld()
    NS.Schema:Set("settings.retentionDays", 30)
    assertEqual(#shown, 1)
    assertEqual(shown[1][2], "30 days")
    assertEqual(shown[1][3], "1 farm session will lose its Log and Kills detail; its totals are kept.")
    assertEqual(trimmedIds(g), "A-R1 B-R1", "nothing before the answer")
    M.StaticPopupDialogs.KA0S_LOOTHISTORY_PRUNE.OnAccept(nil, shown[1][4])
    assertEqual(trimmedIds(g), "A-R1 A-R2 B-R1")
  end)
end)

test("Retention farm: the confirm names both kinds; No clears neither", function()
  withFarm(function(g, shown, now)
    g.history = { { ts = now - 50 * DAY, itemID = 1 }, { ts = now - 45 * DAY, itemID = 2 } }
    NS.Schema:Set("settings.retentionDays", 30)
    assertEqual(shown[1][3], "2 older records will be deleted. 3 farm sessions will lose their Log and Kills detail; "
      .. "their totals are kept.")
    M.StaticPopupDialogs.KA0S_LOOTHISTORY_PRUNE.OnCancel(nil, shown[1][4], "clicked")
    assertEqual(g.retentionDays, 90); assertEqual(#g.history, 2); assertEqual(trimmedIds(g), "")
  end)
end)

test("Retention farm: a cleared session's row, Insights and star are what they were", function()
  withFarm(function(g)
    local function picture()
      local list, star = g.farm["A-R"].sessions, {}
      for id, v in pairs(FM.BestPerZone(list, "ah", "net")) do star[#star + 1] = tostring(id) .. tostring(v) end
      table.sort(star)
      local s = list[1]
      return table.concat({ s.name, FM.Value(s.totals, "ah", "net"), FM.Value(s.totals, "vendor", "gross"), s.activeSec,
        FM.PausedSec(s), s.primaryZone, table.concat(star, ","), table.concat(FD.MetaLines(s), "|") }, "~")
    end
    local before = picture()
    NS.Database:PruneOld()
    assertEqual(g.farm["A-R"].sessions[1].trimmed, true)
    assertEqual(picture(), before)
  end)
end)

test("Retention farm: Details' Log and Kills say the detail was cleared, and still export", function()
  withFarm(function(g)
    NS.Database:PruneOld()
    local s = g.farm["A-R"].sessions[1]
    FD:Open({ store = "live", char = "A-R", id = 1 })
    for _, tab in ipairs({ "Log", "Kills" }) do
      FD:SelectTab(tab)
      local f = FD:DetailsWindow()
      assertEqual(f.note:GetText(), CLEARED, tab)
      local list = tab == "Kills" and f.lists.Kills:Current() or f.lists.Log
      assertEqual(list.emptyText:GetText(), "Cleared with old history.", tab)
      assertEqual(#FD.ExportTable(s, tab).rows, 0, tab)
    end
    assertEqual(FD:DetailsWindow().lists.Kills.strip:GetText(), "", "no totals read as zero")
    assertEqual(FKV.Note(s), CLEARED)
    FD:SelectTab("Items")
    assertTrue(FD:DetailsWindow().note:GetText() ~= CLEARED, "the other tabs are whole")
    FD:Open({ store = "live", char = "A-R", id = 3 })
    FD:SelectTab("Kills")
    assertTrue(FD:DetailsWindow().note:GetText() ~= CLEARED, "a session inside the retention")
    assertTrue(FD:DetailsWindow().lists.Kills.strip:GetText() ~= "")
  end)
end)

test("Retention farm: a session with no detail to lose is neither counted nor marked", function()
  withFarm(function(g)
    local s = g.farm["A-R"].sessions[1]
    s.log, s.kills = {}, nil
    assertEqual(NS.Farm:CountExpired(90), 1, "the other character's")
    NS.Database:PruneOld()
    assertEqual(s.trimmed, nil, "so an old one still says it was saved before kills were recorded")
  end)
end)

test("Retention: the settings say what goes and what is always kept", function()
  local function tip(path) return NS.Schema:FindRow(path).tooltip end
  local history, timeline = tip("settings.retentionDays"), tip("settings.rollupRetentionDays")
  assertTrue(history:find("clears the Log and Kills detail of older farm sessions", 1, true) ~= nil, history)
  assertTrue(history:find("Gold and farm session totals are always kept", 1, true) ~= nil, history)
  assertTrue(timeline:find("daily item and currency balances; gold is always kept", 1, true) ~= nil, timeline)
end)
