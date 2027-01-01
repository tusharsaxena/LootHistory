-- tests/test_toast_test.lua — modules/ToastFeed.lua's test surfaces (toast spec
-- docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md §8.7, #43's F41): test mode's sticky
-- samples and its strip, the per-feed Test act (one toast per kind the feed shows, each the sample's own
-- copy on a test key), the lift of the Maximum toasts cap while the test toasts are up and its restore
-- once they leave, and the sim strip. Peeled out of tests/test_toast_feed.lua at the 1500-line cap
-- (layout-§1), along the test-surface seam.
--
-- Runs after tests/test_toast_feed.lua, with the whole addon brought up (Toasts:Enable built the
-- feeds); the cases on the live Main feed release it so a push presents, and every case clears what it
-- showed and puts back what it touched.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue = T.upFirst(T.test), T.assertEqual, T.assertTrue

local C = NS.Constants
local Toasts = NS.Toasts
local function feed(fid) return Toasts:Feed(fid) end

local function clearAll()
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local f = feed(fid)
    if f then f:Clear(); f:SetClickThrough(false); f:Release() end
  end
  for k in pairs(NS.State.toastUnlocked) do NS.State.toastUnlocked[k] = nil end
end

--- Run `fn` with the feeds' stored settings deep-copied (and patched per feed by `over`), every feed
--- cleared and held before, cleared and released after, and the profile and the snapshot put back.
local function withFeeds(over, fn)
  local feeds = NS.db.profile.settings.toasts.feeds
  local saved = {}
  for _, fid in ipairs(C.TOAST_FEEDS) do
    saved[fid] = feeds[fid]
    feeds[fid] = NS.Util.DeepCopy(saved[fid])
    for k, v in pairs((over or {})[fid] or {}) do feeds[fid][k] = v end
  end
  Toasts:RefreshConfig()
  clearAll()
  for _, fid in ipairs(C.TOAST_FEEDS) do feed(fid):Hold() end
  local ok, err = pcall(fn)
  clearAll()
  for fid, f in pairs(saved) do feeds[fid] = f end
  M.InCombatLockdown = function() return false end
  Toasts:RefreshConfig()
  if not ok then error(err, 0) end
end

local function gold(qty) return { kind = "GOLD", dir = "IN", qty = qty or 500 } end
local function item(id, qty, quality)
  return { kind = "ITEM", dir = "IN", id = id, qty = qty or 1, quality = quality or 1, name = "Item " .. id,
           link = "|cffffffff|Hitem:" .. id .. "::|h[Item " .. id .. "]|h|r" }
end

--- Drop the Test act's state on Main: the toasts it tracks and its lift (a stand-in feed never closes
--- what was pushed onto it).
local function dropTestState()
  Toasts._testUp.main = nil
  NS.ToastModel.LiftShown("main", nil)
  NS.ToastModel.LiftPreview("main", nil)
end

local function withFake(f, fn)
  local saved = Toasts._feeds.main
  Toasts._feeds.main = f
  local ok, err = pcall(fn)
  Toasts._feeds.main = saved
  dropTestState()
  if not ok then error(err, 0) end
end

-- ── test mode, the Test act and the strips (§8.7, M3.6) ──────────────────────────────────────

--- A stand-in on the stub's surface that records Preview, ClearPreview, SetStrip and Push.
local function stripFake()
  local f, log = {}, {}
  for k, v in pairs(NS.FeedStub) do f[k] = v end
  f.Preview = function(_, list) log[#log + 1] = "Preview:" .. #list; return #list end
  f.ClearPreview = function() log[#log + 1] = "ClearPreview" end
  f.SetStrip = function(_, kind, text) log[#log + 1] = "Strip:" .. tostring(kind) .. ":" .. tostring(text) end
  f.Push = function(_, key, p) log[#log + 1] = "Push:" .. tostring(key) .. ":" .. tostring(p and p.kind); return "new" end
  return f, log
end

local function has(log, entry)
  for _, e in ipairs(log) do if e == entry then return true end end
  return false
end

test("Toasts: test mode previews each enabled feed's samples with no feed strip; off clears them", function()
  -- red under: the feed strip (LibKa0s#135 RV130-SF-1: a toast carries its tag in its own text, never a strip).
  local f, log = stripFake()
  withFake(f, function()
    Toasts:SetTestMode(true)
    local n = #NS.ToastSample.ForFeed("main")
    assertTrue(has(log, "Preview:" .. n), "one sticky sample per kind the feed shows")
    for i = #log, 1, -1 do log[i] = nil end
    Toasts:SetTestMode(false)
    assertTrue(has(log, "ClearPreview"))
  end)
  for _, e in ipairs(log) do assertTrue(not e:find("^Strip:"), "no feed strip: " .. e) end
  assertEqual(Toasts._testMode, nil)
end)

test("Toasts: test mode leaves a disabled feed alone", function()
  withFeeds({ extra = { enabled = false } }, function()
    Toasts:SetTestMode(true)
    local ok, err = pcall(function()
      assertEqual(feed("extra"):Stats().live, 0, "no samples on a feed that is off")
      assertTrue(feed("main"):Stats().live > 0, "the enabled Main feed shows them")
    end)
    Toasts:SetTestMode(false)
    assertEqual(feed("main"):Stats().live, 0, "test mode off clears the samples")
    if not ok then error(err, 0) end
  end)
end)

test("Toasts: the master test act drives the feeds, and combat start ends both (#50, F68)", function()
  local seen, saved = {}, Toasts.SetTestMode
  Toasts.SetTestMode = function(self, on) seen[#seen + 1] = tostring(on); return saved(self, on) end
  local ok, err = pcall(function()
    assertTrue(NS.BrowserTable:SetAllTestMode(true))
    assertTrue(Toasts._testMode == true)
    NS.BrowserTable:EndTestModeForCombat()
    assertEqual(Toasts._testMode, nil, "the existing end of test mode reaches the feeds")
  end)
  Toasts.SetTestMode = saved
  NS.BrowserTable:SetAllTestMode(false)
  clearAll()
  if not ok then error(err, 0) end
  assertEqual(table.concat(seen, ","), "true,false")
end)

test("Toasts: the Test act pushes each sample once on a test key, works on a disabled feed, refused in combat", function()
  local f, log = stripFake()
  local saved = NS.db.profile.settings.toasts.feeds.main.enabled
  NS.db.profile.settings.toasts.feeds.main.enabled = false
  NS.ToastModel.Rebuild()
  local ok, err = pcall(withFake, f, function()
    local n = Toasts:Test("main")
    assertEqual(n, #NS.ToastSample.ForFeed("main"), "every sample pushed")
    assertTrue(has(log, "Push:t:upgrade:ITEM"), "on a test key of its own, never a gain's (so no gain merges in)")
    for i = #log, 1, -1 do log[i] = nil end
    local lines, savedPrint = {}, NS.Print
    NS.Print = function(l) lines[#lines + 1] = l end
    local savedCombat = rawget(M, "UnitAffectingCombat")
    M.UnitAffectingCombat = function() return true end
    local refused = Toasts:Test("main")
    M.UnitAffectingCombat = savedCombat
    NS.Print = savedPrint
    assertEqual(refused, 0); assertEqual(#log, 0, "nothing pushed in combat")
    assertEqual(lines[1], "Test toasts cannot show in combat.")
  end)
  NS.db.profile.settings.toasts.feeds.main.enabled = saved
  NS.ToastModel.Rebuild()
  if not ok then error(err, 0) end
end)

-- ── one test toast per kind, all at once (#43, F41) ──────────────────────────────────────────

local ALL_KINDS = { item = true, money = true, currency = true, reputation = true, appearance = true, xp = true,
                    skill = true }

--- Run every timer queued since `mark` (the restore NS.After defers), earliest first.
local function runTimersFrom(mark)
  while #M.__timers > mark do
    -- NS.After's own body skips a handle the stand-down canceled.
    table.remove(M.__timers, mark + 1).fn()
  end
end

--- Run `fn(f)` on the live Main feed with every kind on and Maximum toasts `shown`, released (so a push
--- presents), and the lift and the test state cleared after.
local function withTestFeed(shown, fn)
  withFeeds({ main = { enabled = true, kinds = ALL_KINDS, shown = shown } }, function()
    local f = feed("main")
    f:Release()
    dropTestState()
    local mark = #M.__timers
    local ok, err = pcall(fn, f, mark)
    f:Clear()
    runTimersFrom(mark)
    dropTestState()
    if not ok then error(err, 0) end
  end)
end

test("Toasts: Test feed pushes one toast per enabled kind (F41)", function()
  withTestFeed(10, function(f)
    assertEqual(Toasts:Test("main"), 7, "every kind on: seven toasts, on both clients (appearances, F43)")
    local seen = {}
    for _, key in ipairs(f:Visible()) do
      local p = f:Get(key)
      assertTrue(seen[p.kind] == nil, "one toast of kind " .. tostring(p.kind))
      seen[p.kind] = true
    end
    assertEqual(f:Stats().live, 7)
  end)
  withFeeds({ main = { enabled = true, shown = 10, kinds = { item = false, money = false, currency = true,
                       reputation = true, appearance = true, xp = true, skill = true } } }, function()
    feed("main"):Release()
    dropTestState()
    local mark = #M.__timers
    local n = Toasts:Test("main")
    feed("main"):Clear()
    runTimersFrom(mark)
    dropTestState()
    assertEqual(n, 5, "item and money off: five")
  end)
end)

test("Toasts: test push lifts and restores the cap (F41)", function()
  withTestFeed(1, function(f, mark)
    assertEqual(Toasts:Test("main"), 7)
    local s = f:Stats()
    assertEqual(s.live, 7, "every kind at once, past a Maximum toasts of 1")
    assertEqual(s.shown, 8, "the Feed's cap lifted by the test's count")
    assertEqual(NS.ToastModel.Config("main").shown, 8)
    NS.bus:SendMessage(NS.MSG.GAIN, gold(500))
    NS.bus:SendMessage(NS.MSG.GAIN, item(7))
    NS.bus:SendMessage(NS.MSG.GAIN, item(8))
    s = f:Stats()
    assertEqual(s.live, 8, "live gains beside the test toasts keep the stored cap of 1")
    f:Clear()   -- every test toast closes (onClose "clear")
    runTimersFrom(mark)
    assertEqual(NS.ToastModel.Config("main").shown, 1, "the cap returns once the test toasts leave")
    NS.bus:SendMessage(NS.MSG.GAIN, gold(500))
    NS.bus:SendMessage(NS.MSG.GAIN, item(7))
    s = f:Stats()
    assertEqual(s.shown, 1, "the Feed re-read it")
    assertEqual(s.live, 1, "live gains keep the cap")
  end)
end)

test("Toasts: Test feed pressed twice keeps one per kind (F41)", function()
  withTestFeed(1, function(f)
    Toasts:Test("main")
    local first = f:Get("t:money")
    assertTrue(first ~= nil, "the first press's money toast is up")
    assertEqual(Toasts:Test("main"), 7, "the second press pushes them again")
    local money = f:Get("t:money")
    assertTrue(money ~= nil and money ~= first, "the second press replaced the first press's toast")
    assertEqual(money.qty, NS.ToastSample.ForKind("GOLD").qty, "the sample's own amount, not merged into twice")
    assertEqual(f:Stats().dropping, 7, "the first press's toasts dismissed, fading out")
    local s = f:Stats()
    assertEqual(s.live, 7, "onto the same keys: seven live, not fourteen")
    assertEqual(s.shown, C.TOAST_SHOWN_MAX, "lifted by both presses' toasts while the first press's fade")
    local keys = {}
    for _, key in ipairs(f:Visible()) do
      assertTrue(keys[key] == nil, "a key once: " .. tostring(key))
      keys[key] = true
    end
  end)
end)

test("Toasts: a test toast freed unseen is let go, so the next press's close restores the cap (F41)", function()
  -- red under: dismissTests kept a tracked payload whose key no longer answered it (a waiting entry
  -- freed past maxQueue, with no onClose), so the lift stayed on for good.
  withTestFeed(1, function(f, mark)
    f:Hold()
    assertEqual(Toasts:Test("main"), 7)
    assertEqual(f:Stats().waiting, 7, "held: the test toasts wait")
    for id = 1, NS.FeedLib.MAX_QUEUE do NS.bus:SendMessage(NS.MSG.GAIN, item(100 + id)) end
    assertTrue(f:Get("t:money") == nil, "the overflow freed the waiting test toasts, unseen")
    f:Clear()
    f:Release()
    runTimersFrom(mark)
    assertEqual(Toasts:Test("main"), 7, "the next press")
    f:Clear()   -- every test toast it put up closes
    runTimersFrom(mark)
    assertEqual(NS.ToastModel.Config("main").shown, 1, "the cap returns: no stale test toast holds the lift")
    local up = Toasts._testUp.main
    assertTrue(up == nil or next(up) == nil, "nothing left tracked")
  end)
end)

test("Toasts: the test lift waits for the last test toast, a live gain's close leaves it", function()
  withTestFeed(1, function(f, mark)
    Toasts:Test("main")
    assertEqual(f:Stats().live, 7)
    -- The Feed's onClose, as it calls it when a row's fade ends (the clock does not run headless).
    local onClose = Toasts._descriptor("main").onClose
    local live = NS.ToastModel.NewPayload(gold(500))
    onClose(nil, "fade", live, "g")
    runTimersFrom(mark)
    assertEqual(NS.ToastModel.Config("main").shown, 8, "a live gain closing keeps the lift")
    onClose(nil, "fade", f:Get("t:upgrade"), "t:upgrade")
    runTimersFrom(mark)
    assertEqual(NS.ToastModel.Config("main").shown, 7, "one test toast gone, six still up: 1 + 6")
    for _, key in ipairs(f:Visible()) do
      if key ~= "t:upgrade" then onClose(nil, "fade", f:Get(key), key) end
    end
    runTimersFrom(mark)
    assertEqual(NS.ToastModel.Config("main").shown, 1, "the last one gone: the cap returns")
  end)
end)

test("Toasts: the preview shows one sample per kind (F41)", function()
  local f, log = stripFake()
  withFeeds({ main = { enabled = true, kinds = ALL_KINDS } }, function()
    NS.State.toastUnlocked.main = true
    withFake(f, function() Toasts:SyncPreview("main") end)
  end)
  NS.State.toastUnlocked.main = nil
  assertTrue(has(log, "Preview:7"), "seven samples, one per kind: " .. table.concat(log, ","))
end)

test("Toasts: test mode shows every kind at once above Maximum toasts; a live gain keeps the cap; off restores it", function()
  withTestFeed(1, function(f)
    Toasts:SetTestMode(true)
    local ok, err = pcall(function()
      assertEqual(f:Stats().live, 7, "seven samples on a feed capped at one")
      assertEqual(NS.ToastModel.Config("main").shown, 8, "the stored cap kept beside the samples")
      NS.bus:SendMessage(NS.MSG.GAIN, gold(500))
      assertEqual(f:Stats().live, 8, "a live gain takes the stored cap's one slot")
    end)
    Toasts:SetTestMode(false)
    if not ok then error(err, 0) end
    assertEqual(NS.ToastModel.Config("main").shown, 1, "test mode off: the stored cap again")
    assertEqual(f:Stats().live, 1, "the samples gone, the live gain left")
  end)
end)

test("Toasts: the unlock preview shows every kind at once above Maximum toasts; the lock restores it", function()
  withTestFeed(1, function(f)
    assertTrue(Toasts:SetUnlocked("main", true))
    local ok, err = pcall(function()
      assertEqual(f:Stats().live, 7, "seven samples on a feed capped at one")
    end)
    Toasts:SetUnlocked("main", false)
    if not ok then error(err, 0) end
    assertEqual(f:Stats().live, 0)
    assertEqual(NS.ToastModel.Config("main").shown, 1, "locked: the stored cap again")
  end)
end)

test("Toasts: Disable drops the test lift", function()
  withTestFeed(1, function()
    Toasts:Test("main")
    Toasts:Disable()
    local ok, err = pcall(function()
      assertEqual(NS.ToastModel.Config("main").shown, 1, "the stand-down clears the lift")
    end)
    Toasts:Enable()
    if not ok then error(err, 0) end
  end)
end)

test("Toasts: a Test push is a copy, never the shared sample", function()
  local pushed
  local f = stripFake()
  f.Push = function(_, _, p) pushed = pushed or p; return "new" end
  withFake(f, function() Toasts:Test("main") end)
  local sample = NS.ToastSample.ForFeed("main")[1][2]
  assertTrue(pushed ~= nil and pushed ~= sample, "the Feed gets its own payload")
  assertEqual(pushed.kind, sample.kind)
end)

test("Toasts: a Test push carries the sample's own values, so it draws what the preview does (F37)", function()
  -- red under: the push copying the gain's fields alone (ToastModel.NewPayload), which dropped the
  -- sample's cap, AH price, counts and upgrade, so the pushed toast read the client for them.
  local pushed = {}
  local f = stripFake()
  f.Push = function(_, _, p) pushed[#pushed + 1] = p; return "new" end
  withFake(f, function() Toasts:Test("main") end)
  local by = {}
  for _, p in ipairs(pushed) do if p.sample then by[p.sample] = p end end
  assertTrue(by.upgrade ~= nil, "the upgrade pushed, named")
  assertEqual(by.upgrade.sampleUpgrade, NS.ToastSample.ForKind("ITEM").sampleUpgrade)
  assertTrue(by.upgrade.sampleAH ~= nil and by.upgrade.ilvl ~= nil and by.upgrade.extrasRead, "its prices and level")
  assertTrue(by.currency and by.currency.sampleCap ~= nil, "the currency's cap")
end)

--- What feed `fid`'s content call paints into a fresh row spec for payload `p`: the title line.
local function paintedTitle(fid, p)
  local spec = { lines = { {}, {}, {} } }
  Toasts._descriptor(fid).content(spec, p, "k")
  return spec.title or ""
end

local function plain(t) return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

test("Toasts: every sample toast carries TEST in its title line (LibKa0s#135 RV130-SF-1)", function()
  -- red under: a sample toast with no tag of its own (preview-mode, the toast bullet, v2.129.0).
  for _, pair in ipairs(NS.ToastSample.ForFeed("main")) do
    local t = plain(paintedTitle("main", pair[2]))
    assertTrue(t:find("^TEST") ~= nil, "the preview's " .. tostring(pair[2].sample) .. ": " .. t)
  end
  local f = stripFake()
  local pushed = {}
  f.Push = function(_, _, p) pushed[#pushed + 1] = p; return "new" end
  withFake(f, function() Toasts:Test("main") end)
  assertTrue(#pushed > 0, "the Test act pushed")
  for _, p in ipairs(pushed) do
    assertTrue(plain(paintedTitle("main", p)):find("^TEST") ~= nil, "the Test act's " .. tostring(p.sample))
  end
end)

test("Toasts: a gain pushed while a simulation runs carries SIM; a real one, even in test mode, none", function()
  local savedSim = NS.Sim.IsActive
  withFeeds({ main = { enabled = true, kinds = ALL_KINDS } }, function()
    local ok, err = pcall(function()
      Toasts:SetTestMode(true)
      NS.bus:SendMessage(NS.MSG.GAIN, item(900778, 1, 3))
      NS.Sim.IsActive = function() return true end
      NS.bus:SendMessage(NS.MSG.GAIN, item(900777, 1, 3))
      NS.Sim.IsActive = savedSim
      local real = feed("main"):Get(NS.ToastModel.Key(item(900778, 1, 3)))
      local sim = feed("main"):Get(NS.ToastModel.Key(item(900777, 1, 3)))
      assertTrue(real ~= nil and sim ~= nil, "both gains reached Main")
      assertEqual(sim.simTag, true, "the simulated gain's payload is stamped")
      assertEqual(real.simTag, nil, "the real one is not")
      assertTrue(plain(paintedTitle("main", sim)):find("^SIM") ~= nil, "SIM on the simulated gain")
      local rt = plain(paintedTitle("main", real))
      assertTrue(not rt:find("TEST") and not rt:find("SIM"), "no tag on a real gain in test mode: " .. rt)
    end)
    NS.Sim.IsActive = savedSim
    Toasts:SetTestMode(false)
    if not ok then error(err, 0) end
  end)
end)
