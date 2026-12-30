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
