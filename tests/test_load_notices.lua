local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

-- The load-time indexing notice (LN-AD-LootHistory, Ka0sAddonsCommonTasks docs/2026-12-23-LOAD_NOTICES;
-- the owner, 2026-12-23: "whatever indexing is going on at load, give a start and end notification in
-- the chat frame ... also time taken"). LibKa0s-Stepper-1.0 minor 3's announcer prints the line; this
-- addon registers as its host "LootHistory" with no shared job (it loads no ForeverDB and no recipe
-- index), gates it on the "Announce load-time indexing in chat" setting (default on), the stand-down,
-- the perf hold and test mode, and names its one load-time job, the History window's idle warm-up
-- (`historyWarm`), "History".

local Stepper = M.LibStub("LibKa0s-Stepper-1.0", true)
local A = Stepper and Stepper.Announce
local PATH = "settings.announceIndexing"

local function host() return Stepper.__announce and Stepper.__announce.hosts.LootHistory end

--- Run `body` with the switch, the holds and test mode as found, put back after.
local function guarded(body)
  local saved = NS.Schema:Get(PATH)
  local BT = NS.BrowserTable
  local savedTest = BT.testMode
  local ok, err = pcall(body)
  BT.testMode = savedTest
  NS.Lifecycle:Release(NS.HOLD_PERF)
  NS.Schema:Set("settings.enabled", true)
  NS.Schema:Set(PATH, saved)
  NS.AnnounceHost()
  if not ok then error(err, 0) end
end

test("load notices: the library carries the announcer this addon hosts", function()
  assertTrue(A ~= nil, "Stepper.Announce missing: re-vendor LibKa0s v1.140.0")
  assertEqual(type(NS.AnnounceHost), "function")
  assertEqual(type(NS.AnnounceEnabled), "function")
end)

test("load notices: the setting is a General > Interface switch, default on", function()
  assertEqual(NS.defaults.profile.settings.announceIndexing, true)
  local row = NS.Schema:FindRow(PATH)
  assertTrue(row ~= nil, "no schema row for " .. PATH)
  assertEqual(row.type, "bool"); assertEqual(row.widget, "CheckBox"); assertEqual(row.default, true)
  assertEqual(row.page, "General"); assertEqual(row.group, "Interface"); assertEqual(row.subgroup, "Chat")
  assertEqual(row.label, "Announce load-time indexing in chat")
  assertTrue(row.tooltip:find("once", 1, true) ~= nil, "the tooltip says shared work is announced once")
  assertTrue(row.tooltip:find("ForeverDB", 1, true) ~= nil, "the tooltip names the shared work")
end)

test("load notices: the enable path registers the host, with no shared job and the addon's printer", function()
  guarded(function()
    A:Unhost("LootHistory")
    assertTrue(host() == nil)
    NS.addon:OnEnable()
    local h = host()
    assertTrue(h ~= nil, "OnEnable did not register the announcer host")
    assertEqual(next(h.shared), nil, "Loot History takes part in no shared job")
    assertTrue(h.L == NS.L, "the host's locale table is NS.L")
    assertEqual(h.label("historyWarm"), "History")
    assertTrue(h.enabled == NS.AnnounceEnabled, "enabled() is NS.AnnounceEnabled")
    local savedPrint, got = NS.Print, nil
    NS.Print = function(line) got = line end
    local ok, err = pcall(h.print, "Indexing done: History 0.42 s")
    NS.Print = savedPrint
    if not ok then error(err, 0) end
    assertEqual(got, "Indexing done: History 0.42 s", "print goes through NS.Print (the addon's chat prefix)")
  end)
end)

test("load notices: the stand-down unhosts the announcer and the stand-up hosts it again", function()
  guarded(function()
    NS.AnnounceHost()
    assertTrue(host() ~= nil)
    NS.Schema:Set("settings.enabled", false)
    assertTrue(host() == nil, "a disabled addon is still an announcer host")
    NS.Schema:Set("settings.enabled", true)
    assertTrue(host() ~= nil, "the stand-up did not host the announcer again")
  end)
end)

test("load notices: enabled() is the setting AND not stood down AND not perf-held AND not test mode", function()
  guarded(function()
    NS.BrowserTable.testMode = false   -- an earlier suite may leave History's preview on; put back after
    NS.Schema:Set(PATH, true)
    assertTrue(NS.AnnounceEnabled(), "on by default")
    NS.Schema:Set(PATH, false)
    assertFalse(NS.AnnounceEnabled(), "the setting off")
    NS.Schema:Set(PATH, true)
    NS.Lifecycle:Hold(NS.HOLD_PERF)
    assertFalse(NS.AnnounceEnabled(), "perf-held")
    NS.Lifecycle:Release(NS.HOLD_PERF)
    assertTrue(NS.AnnounceEnabled())
    NS.Schema:Set("settings.enabled", false)
    assertFalse(NS.AnnounceEnabled(), "stood down")
    NS.Schema:Set("settings.enabled", true)
    NS.BrowserTable.testMode = true
    assertFalse(NS.AnnounceEnabled(), "test mode")
    NS.BrowserTable.testMode = false
    assertTrue(NS.AnnounceEnabled())
  end)
end)

test("load notices: the History warm-up's stepper carries announce = historyWarm and host = LootHistory", function()
  local B = NS.Browser
  local savedNew, savedSt, desc = NS.NewStepper, B._warmStepper, nil
  NS.NewStepper = function(d) desc = d; return nil end
  B._warmStepper = nil
  local ok, err = pcall(function() B:StartWarm() end)
  NS.NewStepper, B._warmStepper = savedNew, savedSt
  if not ok then error(err, 0) end
  assertTrue(desc ~= nil, "StartWarm made no stepper")
  assertEqual(desc.name, "LootHistory.Warm")
  assertEqual(desc.announce, "historyWarm")
  assertEqual(desc.host, "LootHistory")
end)
