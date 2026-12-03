-- tests/test_toast_feed.lua — modules/ToastFeed.lua (toast spec
-- docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md §8, §13.2): the three feeds built through
-- the seam, the GAIN subscription and routing, the payload hand-back on a refused push, the click actions, the combat
-- rows, unlock and drag, the settings refresh, the stand-down and the library-absent stub path.
--
-- The feeds are LIVE LibKa0s-Feed-1.0 instances (the headless loader loads LibKa0s.xml). Their own
-- behavior (phases, geometry, the merge mechanics, the pin) is the library's suite's; these cases
-- assert only what the host decides and what it passes in. This slot runs after tests/test_dispatch.lua,
-- with the whole addon brought up; every case clears what it showed and puts back what it touched.
--
-- The routing cases HOLD every live feed, so a push waits (merging there) and is read back through
-- Get and Stats().waiting with no clock to step. The paint cases (below "the live paint") build a
-- fresh instance on the host's own descriptor and watch the rows it builds: a real Push presents
-- and paints a row, the unlock Preview paints its samples, and a Release drains held gains onto
-- the screen. tests/wow_mock.lua refuses SetText on a FontString with no font ("Font not set", as
-- the client does), so a first paint that set text before a font would raise there.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local C = NS.Constants
local Toasts = NS.Toasts
local function feed(fid) return Toasts:Feed(fid) end
local function feedRow(fid) return NS.db.profile.settings.toasts.feeds[fid] end

local function clearAll()
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local f = feed(fid)
    if f then f:Clear(); f:SetClickThrough(false); f:Release() end
  end
  for k in pairs(NS.State.toastUnlocked) do NS.State.toastUnlocked[k] = nil end
end

local function holdAll()
  for _, fid in ipairs(C.TOAST_FEEDS) do feed(fid):Hold() end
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
  holdAll()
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

-- A stand-in instance on the stub's surface whose Push answers `res` (after `before(p)`), recording
-- each push.
local function fakeFeed(res, before)
  local f = { pushed = {} }
  for k, v in pairs(NS.FeedStub) do f[k] = v end
  f.Push = function(_, key, p) f.pushed[#f.pushed + 1] = { key, p }; if before then before(p) end; return res end
  return f
end

local function withFake(f, fn)
  local saved = Toasts._feeds.main
  Toasts._feeds.main = f
  local ok, err = pcall(fn)
  Toasts._feeds.main = saved
  if not ok then error(err, 0) end
end

-- ── the build (§8.2) ─────────────────────────────────────────────────────────────────────────

test("Toasts: the stand-up builds the three feeds through NS.NewFeed with the host's descriptor", function()
  local saved, savedNew = {}, NS.NewFeed
  for _, fid in ipairs(C.TOAST_FEEDS) do saved[fid] = Toasts._feeds[fid] end
  local seen = {}
  local ok, err = pcall(function()
    Toasts:Disable()
    for _, fid in ipairs(C.TOAST_FEEDS) do Toasts._feeds[fid] = nil end
    NS.NewFeed = function(d) seen[#seen + 1] = d; return savedNew(d) end
    Toasts:Enable()
    assertEqual(#seen, 3, "one NS.NewFeed per feed")
    for i, fid in ipairs(C.TOAST_FEEDS) do
      local d = seen[i]
      assertEqual(d.name, "LootHistoryToastFeed_" .. fid)
      assertEqual(d.owner, "LootHistory", "the seam stamps the skin owner, the folder name")
      for _, k in ipairs({ "content", "merge", "layout", "motion", "style", "onClick", "onEnter", "onLeave",
                           "onMoved", "onAnchorClick", "debug" }) do
        assertEqual(type(d[k]), "function", fid .. ": d." .. k)
      end
      assertTrue(d.merge == NS.ToastModel.Merge, "the merge reducer is the model's")
      assertEqual(d.strings.HANDLE, C.TOAST_FEED_LABEL[fid])
      assertEqual(type(d.strings.HANDLE_TIP), "string")
      assertTrue(d.layout() == NS.ToastModel.LayoutFor(fid), "the layout getter is the model's, per feed")
      assertTrue(d.motion() == NS.ToastModel.MotionFor(fid), "and so is the motion getter")
      assertTrue(d.style() == NS.ToastModel.StyleFor(fid), "and the style getter")
    end
    -- The Feed's onClick and onMoved are closures over their feed id, handing the host everything.
    local savedClick, savedMoved, calls = Toasts._Click, Toasts._Moved, {}
    Toasts._Click = function(_, fid, p, button, key) calls[#calls + 1] = { fid, p, button, key } end
    Toasts._Moved = function(_, fid, x, y, slot) calls[#calls + 1] = { fid, x, y, slot } end
    local savedOpen = Toasts.OpenFeedSettings
    Toasts.OpenFeedSettings = function(_, fid) calls[#calls + 1] = { "open", fid } end
    local p = item(7)
    seen[3].onClick(p, "LeftButton", "i:7")
    seen[2].onMoved(10, -20, "LEFT")
    seen[3].onAnchorClick("RightButton")
    Toasts._Click, Toasts._Moved, Toasts.OpenFeedSettings = savedClick, savedMoved, savedOpen
    assertEqual(table.concat(calls[3], ","), "open,extra", "the anchor's right-click opens its own feed's settings (F10)")
    assertEqual(calls[1][1], "extra"); assertTrue(calls[1][2] == p)
    assertEqual(calls[1][3], "LeftButton"); assertEqual(calls[1][4], "i:7")
    assertEqual(table.concat(calls[2], ","), "progress,10,-20,LEFT", "the drop's slot rides along (F11)")
    local spec = { lines = { {}, {}, {} } }
    assertEqual(seen[1].content(spec, gold(500), "g"), nil, "the content closure draws a known kind")
    assertEqual(spec.title, NS.Compat.CoinMarkup(500))
    Toasts:Disable(); Toasts:Enable()
    assertEqual(#seen, 3, "a second stand-up reuses the instances")
  end)
  NS.NewFeed = savedNew
  Toasts:Disable()
  for fid, f in pairs(saved) do Toasts._feeds[fid] = f end
  Toasts:Enable()
  if not ok then error(err, 0) end
end)

test("Toasts: an idle feed is asleep", function()
  withFeeds(nil, function()
    local s = feed("extra"):Stats()
    assertFalse(s.awake, "a feed at rest arms no clock")
    assertEqual(s.live, 0)
  end)
end)

-- ── the receiver (§8.3) ──────────────────────────────────────────────────────────────────────

test("Toasts: a bus GAIN reaches the feeds through the receiver, and none after the stand-down", function()
  withFeeds(nil, function()
    NS.bus:SendMessage(NS.MSG.GAIN, gold(500))
    assertTrue(feed("main"):Get("g") ~= nil, "the bus GAIN reached the Main feed")
    assertEqual(feed("main"):Stats().waiting, 1)
    Toasts:Disable()
    NS.bus:SendMessage(NS.MSG.GAIN, item(7))
    assertEqual(feed("main"):Get("i:7"), nil, "a stood-down receiver hears nothing")
    Toasts:Enable()
    holdAll()
    NS.bus:SendMessage(NS.MSG.GAIN, item(7))
    assertTrue(feed("main"):Get("i:7") ~= nil, "and the stand-up subscribes it again")
  end)
end)

test("Toasts: a gain reaches only the feeds that accept it", function()
  withFeeds({ extra = { enabled = true, kinds = { item = true, money = false, currency = false, reputation = false,
                                                   appearance = false, xp = false, skill = false } } }, function()
    Toasts:OnGain(gold(500))
    assertTrue(feed("main"):Get("g") ~= nil, "the Main feed takes money")
    assertEqual(feed("extra"):Get("g"), nil, "the third feed takes items only")
    assertEqual(feed("progress"):Get("g"), nil, "the disabled Progress feed takes nothing")
    Toasts:OnGain(item(7))
    assertEqual(feed("main"):Stats().waiting, 2)
    assertTrue(feed("extra"):Get("i:7") ~= nil)
    assertEqual(feed("extra"):Stats().waiting, 1)
  end)
end)

test("Toasts: each feed keeps its own payload copy, and a repeat merges into it", function()
  withFeeds({ extra = { enabled = true } }, function()
    Toasts:OnGain(item(7, 2))
    local a, b = feed("main"):Get("i:7"), feed("extra"):Get("i:7")
    assertTrue(a ~= nil and b ~= nil and a ~= b, "two feeds, two payloads")
    Toasts:OnGain(item(7, 3))
    assertEqual(feed("main"):Get("i:7").qty, 5, "the repeat inside the merge window summed")
    assertEqual(feed("main"):Stats().waiting, 1, "and took no entry of its own")
    assertEqual(feed("extra"):Get("i:7").qty, 5)
  end)
end)

test("Toasts: the minimum quality and hidden sources are the feed's own", function()
  withFeeds({ main = { minQuality = 3, hideSources = { VENDOR = true } } }, function()
    Toasts:OnGain(item(7, 1, 2))
    assertEqual(feed("main"):Get("i:7"), nil, "below the feed's minimum quality")
    local g = item(8, 1, 4); g.source = "VENDOR"
    Toasts:OnGain(g)
    assertEqual(feed("main"):Get("i:8"), nil, "a hidden source")
    Toasts:OnGain(item(9, 1, 4))
    assertTrue(feed("main"):Get("i:9") ~= nil)
  end)
end)

test("Toasts: a refused push hands its payload back to the spare list", function()
  withFeeds(nil, function()
    local f = fakeFeed(false)
    withFake(f, function()
      local spares = #NS.ToastModel._spares
      Toasts:OnGain(gold(500))
      local p = f.pushed[1][2]
      assertEqual(f.pushed[1][1], "g")
      assertEqual(next(p), nil, "the refused payload is wiped")
      assertEqual(#NS.ToastModel._spares, spares + 1, "and back on the spare list")
      NS.ToastModel.NewPayload(gold(1))   -- take it back off, so the list is as it was
    end)
  end)
end)

test("Toasts: a merged push the content then skips is not handed back twice", function()
  withFeeds(nil, function()
    -- The Feed's merge path: the reducer frees `new` onto the spare list, then the merged payload's
    -- content skips it and Push answers false. The host must not free the same table again.
    local old = NS.ToastModel.NewPayload(gold(1))
    local f = fakeFeed(false, function(p) NS.ToastModel.Merge(old, p) end)
    withFake(f, function()
      local spares = #NS.ToastModel._spares
      Toasts:OnGain(gold(500))
      assertEqual(#NS.ToastModel._spares, spares + 1, "the reducer's free, and no second one")
      local a, b = NS.ToastModel.NewPayload(gold(1)), NS.ToastModel.NewPayload(gold(2))
      assertFalse(a == b, "no table sits on the spare list twice")
      NS.ToastModel.FreePayload(b)
    end)
    NS.ToastModel.FreePayload(old)
  end)
end)

-- ── the highlight sounds (§8.3) ──────────────────────────────────────────────────────────────

--- Run `fn(played, setNow)` with Compat.PlayMediaSound recorded, the mock clock (M.__now) under the case's control and
--- the feeds' last-sound clock emptied before and after.
local function withSounds(fn)
  local Compat, played = NS.Compat, {}
  local savedPlay, savedNow = Compat.PlayMediaSound, M.__now
  local last = Toasts._lastSound
  for k in pairs(last) do last[k] = nil end
  Compat.PlayMediaSound = function(key) played[#played + 1] = key; return true end
  M.__now = 100
  local ok, err = pcall(fn, played, function(t) M.__now = t end)
  Compat.PlayMediaSound, M.__now = savedPlay, savedNow
  for k in pairs(last) do last[k] = nil end
  if not ok then error(err, 0) end
end

local function mountSound(key)
  local hl = NS.Util.DeepCopy(feedRow("main").hl)
  hl.mountSound = key
  return { main = { hl = hl } }
end

test("Toasts: a new highlighted toast plays its sound, at most once per C.TOAST_SOUND_GAP", function()
  withFeeds(mountSound("Ka0s Chime"), function()
    withSounds(function(played, setNow)
      local f = fakeFeed("new", function(p) p.highlight = "mount" end)
      withFake(f, function()
        Toasts:OnGain(item(7))
        assertEqual(table.concat(played, ","), "Ka0s Chime", "the content's highlight names the sound row")
        setNow(100 + C.TOAST_SOUND_GAP)
        Toasts:OnGain(item(8))
        assertEqual(#played, 1, "a second one inside the gap is quiet")
        setNow(100 + C.TOAST_SOUND_GAP + 0.01)
        Toasts:OnGain(item(9))
        assertEqual(#played, 2, "past the gap it plays again")
      end)
    end)
  end)
end)

test("Toasts: a merged, queued or plain toast plays no sound, nor one whose sound row is None", function()
  withFeeds(mountSound("Ka0s Chime"), function()
    withSounds(function(played)
      for _, res in ipairs({ "merged", "queued" }) do
        withFake(fakeFeed(res, function(p) p.highlight = "mount" end), function() Toasts:OnGain(item(7)) end)
      end
      withFake(fakeFeed("new"), function() Toasts:OnGain(item(7)) end)
      assertEqual(#played, 0)
    end)
  end)
  withFeeds(mountSound(""), function()
    withSounds(function(played)
      withFake(fakeFeed("new", function(p) p.highlight = "mount" end), function() Toasts:OnGain(item(7)) end)
      assertEqual(#played, 0, "the default None")
    end)
  end)
end)

local function look(itemID, newLook)
  return { kind = "APPEARANCE", dir = "IN", id = 900, itemID = itemID, qty = 1, name = "Look", newLook = newLook }
end

test("Toasts: appearance never folds into its item (F42)", function()
  -- red under: the absorb step still in pushInto, so the look marks the item's toast and no `a` toast
  -- is pushed. Both clients: the kind is toastAppearances' (F43).
  withFeeds(nil, function()
    Toasts:OnGain(item(7, 1, 3))
    local p = feed("main"):Get("i:7")
    Toasts:OnGain(look(7, true))
    local a = feed("main"):Get("a")
    assertTrue(a ~= nil and a.kind == "APPEARANCE", "the appearance has a toast of its own, keyed a")
    assertEqual(p.lookGot, nil, "the item's payload has no lookGot")
    assertEqual(p.newLook, nil, "nor the look's newLook")
    assertEqual(feed("main"):Stats().waiting, 2)
  end)
end)

test("Toasts: item after appearance keeps both toasts (F42)", function()
  -- red under: the item gain dismissing the one-look appearance toast and taking the look over
  withFeeds(nil, function()
    Toasts:OnGain(look(7, true))
    Toasts:OnGain(item(7, 1, 3))
    local a, p = feed("main"):Get("a"), feed("main"):Get("i:7")
    assertTrue(a ~= nil, "the appearance toast stays")
    assertTrue(p ~= nil, "beside the item's")
    assertEqual(p.lookGot, nil); assertEqual(p.newLook, nil)
    assertEqual(feed("main"):Stats().waiting, 2)
  end)
end)

test("Toasts: the descriptor's motion getter passes the counts settle through", function()
  local d = Toasts._descriptor("main")
  assertEqual(d.motion().settle, C.TOAST_COUNT_SETTLE)
end)

test("Toasts: the content closure is the toastPaint bracket around ToastContent", function()
  local P, notes = NS.Perf, {}
  local savedOn, savedNote = P.on, P.Note
  P.on = true
  P.Note = function(key) notes[#notes + 1] = key end
  local ok, err = pcall(function()
    local spec = { lines = { {}, {}, {} } }
    Toasts._descriptor("main").content(spec, gold(500), "g")
    assertEqual(spec.title, NS.Compat.CoinMarkup(500))
  end)
  P.on, P.Note = savedOn, savedNote
  if not ok then error(err, 0) end
  assertEqual(table.concat(notes, ","), "toastPaint")
end)

test("Toasts: toastPaint names gainSend as its parent inside a send, top level outside (performance-§3)", function()
  local P, notes = NS.Perf, {}
  local savedOn, savedNote = P.on, P.Note
  P.on = true
  P.Note = function(key, _, parent) notes[#notes + 1] = key .. "<" .. tostring(parent) end
  local ok, err = pcall(function()
    Toasts._descriptor("main").content({ lines = { {}, {}, {} } }, gold(500), "g")
    NS.GainFeed.sending = true
    Toasts._descriptor("main").content({ lines = { {}, {}, {} } }, gold(500), "g")
    NS.GainFeed.sending = nil
  end)
  NS.GainFeed.sending = nil
  P.on, P.Note = savedOn, savedNote
  if not ok then error(err, 0) end
  assertEqual(table.concat(notes, ","), "toastPaint<false,toastPaint<gainSend")
  assertEqual(NS.Perf.BUCKET_WITHIN.toastPaint, "gainSend", "declared within gainSend")
  assertEqual(NS.Perf.BUCKET_WITHIN.gainSend, nil, "gainSend has no one parent to declare")
end)

-- ── clicks (§8.5) ────────────────────────────────────────────────────────────────────────────

local function withClickSpies(fn)
  local Compat, B = NS.Compat, NS.Browser
  local saved = { Compat.ModifierDown, Compat.ModifiedLinkClick, Compat.CurrencyLink, B.ShowGain }
  local calls = { link = {}, show = {} }
  local mods = {}
  Compat.ModifierDown = function(k) return mods[k] == true end
  Compat.ModifiedLinkClick = function(link) calls.link[#calls.link + 1] = link; return true end
  Compat.CurrencyLink = function(id) return "currency-link-" .. tostring(id) end
  B.ShowGain = function(_, p) calls.show[#calls.show + 1] = p; return true end
  local ok, err = pcall(fn, calls, mods)
  Compat.ModifierDown, Compat.ModifiedLinkClick, Compat.CurrencyLink, B.ShowGain = saved[1], saved[2], saved[3], saved[4]
  if not ok then error(err, 0) end
end

test("Toasts: shift- and ctrl-click hand the link to the client; a currency builds its link", function()
  withClickSpies(function(calls, mods)
    local p = item(7)
    mods.shift = true
    Toasts:_Click("main", p, "LeftButton", "i:7")
    assertEqual(calls.link[1], p.link)
    mods.shift, mods.ctrl = nil, true
    Toasts:_Click("main", { kind = "CURRENCY", id = 3008 }, "LeftButton", "c:3008")
    assertEqual(calls.link[2], "currency-link-3008")
    assertEqual(#calls.show, 0, "a modified click opens nothing")
  end)
end)

test("Toasts: a plain left click opens History on the gain; other buttons do nothing", function()
  withClickSpies(function(calls)
    local p = item(7)
    Toasts:_Click("main", p, "LeftButton", "i:7")
    assertTrue(calls.show[1] == p, "B:ShowGain gets the payload")
    Toasts:_Click("main", p, "MiddleButton", "i:7")
    Toasts:_Click("main", p, "RightButton", "i:7")
    assertEqual(#calls.show, 1)
    assertEqual(#calls.link, 0)
  end)
end)

-- ── combat (§8.5) ────────────────────────────────────────────────────────────────────────────

test("Toasts: the combat rows are registered while any feed is enabled", function()
  local function registered()
    local n = 0
    for _, row in ipairs(NS.EVENT_ROWS) do if row.owner == "Toasts" and row.registered then n = n + 1 end end
    return n
  end
  withFeeds(nil, function()
    assertEqual(registered(), 2, "the Main feed is on by default")
    for _, fid in ipairs(C.TOAST_FEEDS) do feedRow(fid).enabled = false end
    NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "toasts")
    assertEqual(registered(), 0, "no feed on: the rows come down")
    feedRow("progress").enabled = true
    NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "toasts")
    assertEqual(registered(), 2, "any feed on brings them back")
  end)
end)

test("Toasts: combat locks every feed, and click-through and the hold follow each feed's settings", function()
  withFeeds({ main = { clickThrough = true, showInCombat = false } }, function()
    clearAll()   -- no case-wide hold here: the hold under test is the combat row's own
    Toasts:OnCombatStart()
    local s = feed("main"):Stats()
    assertTrue(s.locked); assertTrue(s.clickThrough); assertTrue(s.held)
    local e = feed("extra"):Stats()
    assertFalse(e.clickThrough, "the third feed keeps its mouse"); assertFalse(e.held, "and shows in combat")
    Toasts:OnGain(gold(500))
    assertEqual(feed("main"):Stats().waiting, 1, "a held feed queues the gain")
    Toasts:OnCombatEnd()
    s = feed("main"):Stats()
    assertFalse(s.clickThrough); assertFalse(s.held)
    assertEqual(s.waiting, 0, "the regen edge drained the held gain")
    assertEqual(s.live, 1, "onto the screen")
  end)
end)

test("Toasts: the combat rows deliver to the handlers", function()
  local saved, seen = { Toasts.OnCombatStart, Toasts.OnCombatEnd }, {}
  Toasts.OnCombatStart = function() seen[#seen + 1] = "start" end
  Toasts.OnCombatEnd = function() seen[#seen + 1] = "end" end
  local ok, err = pcall(function()
    for _, row in ipairs(NS.EVENT_ROWS) do
      if row.owner == "Toasts" then NS.Deliver(row, row.event) end
    end
  end)
  Toasts.OnCombatStart, Toasts.OnCombatEnd = saved[1], saved[2]
  if not ok then error(err, 0) end
  assertEqual(table.concat(seen, ","), "start,end", "PLAYER_REGEN_DISABLED then _ENABLED, in row order")
end)

-- ── unlock and drag (§8.6) ───────────────────────────────────────────────────────────────────

-- A recording stand-in for the unlock cases, which assert the host's calls and their order (the
-- live Preview's paint is a case of its own, under "the live paint").
local function lockFake(live, refuse)
  local f, log = {}, {}
  for k, v in pairs(NS.FeedStub) do f[k] = v end
  f.locked = true
  f.SetLocked = function(_, v)
    log[#log + 1] = "SetLocked:" .. tostring(v)
    if not v and refuse then return true end
    f.locked = v
    return v
  end
  f.Stats = function()
    local st = NS.FeedStub.Stats()
    st.live, st.locked = live or 0, f.locked
    return st
  end
  f.Preview = function(_, list) log[#log + 1] = "Preview:" .. #list; return #list end
  f.ClearPreview = function() log[#log + 1] = "ClearPreview" end
  return f, log
end

test("Toasts: an unlocked, empty feed previews its samples; a lock clears them", function()
  local f, log = lockFake(0)
  withFake(f, function()
    assertTrue(Toasts:SetUnlocked("main", true))
    assertTrue(NS.State.toastUnlocked.main)
    assertFalse(Toasts:SetUnlocked("main", false))
    assertEqual(NS.State.toastUnlocked.main, nil)
  end)
  assertEqual(table.concat(log, ","), "SetLocked:false,Preview:" .. #NS.ToastSample.ForFeed("main")
    .. ",SetLocked:true,ClearPreview", "one sample per kind the feed shows, cleared on the lock")
  assertEqual(#NS.ToastSample.ForFeed("main"), 6, "Loot shows its kinds' samples (F13, F19), appearances on both (F43)")
end)

test("Toasts: an unlock over live rows previews nothing", function()
  local f, log = lockFake(1)
  withFake(f, function() assertTrue(Toasts:SetUnlocked("main", true)) end)
  NS.State.toastUnlocked.main = nil
  assertEqual(table.concat(log, ","), "SetLocked:false")
end)

test("Toasts: a refused unlock reads as locked and previews nothing", function()
  local f, log = lockFake(0, true)
  withFake(f, function() assertFalse(Toasts:SetUnlocked("main", true)) end)
  assertEqual(NS.State.toastUnlocked.main, nil)
  assertEqual(table.concat(log, ","), "SetLocked:false,ClearPreview")
end)

test("Toasts: the live Feed refuses an unlock in combat", function()
  withFeeds(nil, function()
    M.InCombatLockdown = function() return true end
    assertFalse(Toasts:SetUnlocked("main", true), "the Feed refuses an unlock in combat")
    assertEqual(NS.State.toastUnlocked.main, nil)
    assertEqual(feed("main"):Stats().live, 0, "and a refused unlock previews nothing")
  end)
end)

test("Toasts: combat re-locks an unlocked feed and clears its preview", function()
  local f, log = lockFake(0)
  withFake(f, function()
    Toasts:SetUnlocked("main", true)
    Toasts:OnCombatStart()
    Toasts:OnCombatEnd()
  end)
  assertEqual(NS.State.toastUnlocked.main, nil, "the host re-locks at the pull")
  assertEqual(log[3], "SetLocked:true"); assertEqual(log[4], "ClearPreview")
end)

local ALL_OFF = { main = { enabled = false }, progress = { enabled = false }, extra = { enabled = false } }

local function toastRow(event)
  for _, row in ipairs(NS.EVENT_ROWS) do
    if row.owner == "Toasts" and row.event == event then return row end
  end
end

test("Toasts: with every feed off, an unlock puts the combat rows on and combat re-locks it", function()
  -- red under: SyncRows wanting the rows only while a feed is enabled, so nothing hears the pull and
  -- an unlocked disabled feed keeps its handle and samples through the fight.
  local f = lockFake(0)
  withFeeds(ALL_OFF, function()
    assertEqual(Toasts._rowsOn, nil, "precondition: no feed on, no combat rows")
    withFake(f, function()
      assertTrue(Toasts:SetUnlocked("main", true))
      assertTrue(Toasts._rowsOn, "the unlock registered the combat rows")
      NS.Deliver(toastRow("PLAYER_REGEN_DISABLED"), "PLAYER_REGEN_DISABLED")
      assertTrue(f.locked, "the pull locked it again")
      assertEqual(NS.State.toastUnlocked.main, nil)
      NS.Deliver(toastRow("PLAYER_REGEN_ENABLED"), "PLAYER_REGEN_ENABLED")
    end)
    Toasts:RefreshConfig()
    assertEqual(Toasts._rowsOn, nil, "with nothing on or unlocked, the next sync takes them off")
  end)
end)

test("Toasts: a real pull during a sim session still reaches the combat rows", function()
  -- red under: the simulator's real-event split absorbing PLAYER_REGEN_DISABLED for the Toasts rows,
  -- so whether the feeds lock and hold depends on the order AceEvent calls its targets in.
  local Host = NS.SimHost
  local savedFilter, savedActive = NS.RealEventFilter, NS.Sim.IsActive
  NS.RealEventFilter = Host.OnRealEvent
  NS.Sim.IsActive = function() return true end
  local ok, err = pcall(withFeeds, { main = { showInCombat = false, clickThrough = true } }, function()
    feed("main"):Release()
    NS.Deliver(toastRow("PLAYER_REGEN_DISABLED"), "PLAYER_REGEN_DISABLED")
    local s = feed("main"):Stats()
    assertTrue(s.locked); assertTrue(s.held, "held for the fight"); assertTrue(s.clickThrough)
    assertFalse(Host.OnRealEvent(toastRow("PLAYER_REGEN_DISABLED"), "PLAYER_REGEN_DISABLED"), "never absorbed")
    assertTrue(Host.OnRealEvent({ target = "bus" }, "PLAYER_REGEN_DISABLED"), "another row's still is")
  end)
  NS.RealEventFilter, NS.Sim.IsActive = savedFilter, savedActive
  if not ok then error(err, 0) end
end)

test("Toasts: a drag's nudge is written through the Schema seam as one batch", function()
  local saved, seen = NS.Schema.SetMany, nil
  NS.Schema.SetMany = function(_, entries) seen = entries; return true end
  local ok, err = pcall(function()
    assertTrue(Toasts:_Moved("progress", 40, -120))
    assertEqual(#seen, 2)
    assertEqual(seen[1].path, "settings.toasts.feeds.progress.x"); assertEqual(seen[1].value, 40)
    assertEqual(seen[2].path, "settings.toasts.feeds.progress.y"); assertEqual(seen[2].value, -120)
    -- F11: a drop re-slots the feed to the nearest slot, so the slot is written in the same batch.
    assertTrue(Toasts:_Moved("progress", 12, 30, "TOPLEFT"))
    assertEqual(#seen, 3)
    assertEqual(seen[3].path, "settings.toasts.feeds.progress.slot"); assertEqual(seen[3].value, "TOPLEFT")
    assertTrue(Toasts:_Moved("progress", 12, 30, "NOWHERE"))
    assertEqual(#seen, 2, "a slot the addon does not know is not written")
  end)
  NS.Schema.SetMany = saved
  if not ok then error(err, 0) end
end)

test("Toasts: NS.Schema:SetMany refuses a batch holding a path no row owns, and stores nothing", function()
  -- The Toasts rows exist since the settings page (M3.6): the nudge is a row, so a batch with one
  -- unknown path is still refused whole, by that entry's index, before anything is stored.
  local before = feedRow("main").x
  local ok, _, _, index = NS.Schema:SetMany({ { path = "settings.toasts.feeds.main.x", value = 1 },
                                              { path = "settings.toasts.feeds.main.nosuch", value = 1 } })
  assertFalse(ok == true)
  assertEqual(index, 2)
  assertEqual(feedRow("main").x, before, "the valid entry is not stored either")
end)

test("Toasts: a drop through the real seam keeps its nudge and the feed's grow (review of F11)", function()
  -- red under: the slot row's own reset (grow to the slot's, offsets to 0) firing on a drag's batch.
  withFeeds({ progress = { enabled = true, slot = "TOPRIGHT", grow = "up", x = 0, y = 0 } }, function()
    assertTrue(Toasts:_Moved("progress", 80, -40, "LEFT"))
    local f = feedRow("progress")
    assertEqual(f.slot, "LEFT"); assertEqual(f.x, 80); assertEqual(f.y, -40)
    assertEqual(f.grow, "up", "a drop keeps the grow the player set")
    assertTrue(Toasts:_Moved("progress", 12, 7, "LEFT"))
    assertEqual(feedRow("progress").x, 12, "a drop in the same slot keeps its nudge too")
    -- A slot picked on the page still resets, as it always has.
    NS.Schema:Set("settings.toasts.feeds.progress.slot", "TOP")
    f = feedRow("progress")
    assertEqual(f.x, 0); assertEqual(f.y, 0); assertEqual(f.grow, C.TOAST_SLOT_GROW.TOP)
  end)
end)

test("Toasts: /lh toasts lock frees every unlocked feed, an off one too (review of F12)", function()
  withFeeds({ main = { enabled = true }, progress = { enabled = false } }, function()
    local savedU, calls = Toasts.SetUnlocked, {}
    Toasts.SetUnlocked = function(_, fid, on) calls[#calls + 1] = (on and "u:" or "l:") .. fid; return on end
    NS.State.toastUnlocked.extra = true
    local ok, err = pcall(function()
      NS.Slash:OnSlash("toast lock")
      assertEqual(table.concat(calls, ","), "l:main,l:extra", "the enabled feed and the unlocked off one")
    end)
    Toasts.SetUnlocked = savedU
    NS.State.toastUnlocked.extra = nil
    if not ok then error(err, 0) end
  end)
end)

test("Toasts: OpenFeedSettings selects the feed and opens the Toasts page (F10)", function()
  local O, TP = NS.Options, NS.ToastsPage
  local savedOpen, opened = O.OpenOptionsPanel, nil
  O.OpenOptionsPanel = function(page) opened = page end
  local ok, err = pcall(function()
    Toasts:OpenFeedSettings("extra")
    assertEqual(opened, "Toasts")
    assertEqual(TP.Selected(), "extra")
  end)
  O.OpenOptionsPanel = savedOpen
  TP.Select("main")
  if not ok then error(err, 0) end
end)

test("Toasts: /lh toasts unlock | lock | test act on the enabled toast feeds only (F12)", function()
  withFeeds({ main = { enabled = true }, progress = { enabled = false }, extra = { enabled = true } }, function()
    local savedU, savedT, calls = Toasts.SetUnlocked, Toasts.Test, {}
    Toasts.SetUnlocked = function(_, fid, on) calls[#calls + 1] = (on and "u:" or "l:") .. fid; return on end
    Toasts.Test = function(_, fid) calls[#calls + 1] = "t:" .. fid; return 1 end
    local lockedBefore = NS.Schema:Get("settings.locked")
    local ok, err = pcall(function()
      NS.Slash:OnSlash("toast unlock")
      assertEqual(table.concat(calls, ","), "u:main,u:extra", "the enabled feeds, in feed order")
      assertEqual(NS.Schema:Get("settings.locked"), lockedBefore, "the windows' lock is not touched")
      calls = {}
      NS.Slash:OnSlash("toast lock")
      assertEqual(table.concat(calls, ","), "l:main,l:extra")
      calls = {}
      NS.Slash:OnSlash("toast TEST")
      assertEqual(table.concat(calls, ","), "t:main,t:extra", "the word is case-blind")
      calls = {}
      NS.Slash:OnSlash("toast wobble")
      assertEqual(#calls, 0, "an unknown word does nothing but print the usage")
    end)
    Toasts.SetUnlocked, Toasts.Test = savedU, savedT
    if not ok then error(err, 0) end
  end)
  local found
  for _, c in ipairs(NS.COMMANDS) do if c[1] == "toast" then found = c end end
  assertTrue(found ~= nil, "a toast row in NS.COMMANDS (F29: singular)")
  for _, c in ipairs(NS.COMMANDS) do assertTrue(c[1] ~= "toasts", "the plural row is gone") end
  assertTrue(found[2]:find("unlock", 1, true) ~= nil and found[2]:find("test", 1, true) ~= nil, found[2])
end)

test("ToastSample: test mode shows one toast of every type, routed by each feed's kinds (F13)", function()
  withFeeds({ main = { enabled = true, kinds = { item = true, money = true, currency = true, reputation = true,
                                                 appearance = true, xp = true, skill = true } },
              progress = { enabled = true, kinds = { item = false, money = false, currency = false, reputation = true,
                                                     appearance = false, xp = true, skill = true } } }, function()
    local names = {}
    for i, pair in ipairs(NS.ToastSample.ForFeed("main")) do names[i] = pair[2].sample end
    -- Presented in this order, so the newest, the one a feed's Shown at once never drops, comes last:
    -- the upgrade (F13's headline); the junk, least telling, first, so a default feed drops it (final review).
    local want = "junk,stack,money,currency,appearance,"
      .. "repGain,repLoss,xp,skill,upgrade"
    assertEqual(table.concat(names, ","), want, "every type, in order")
    local keys = {}
    for _, pair in ipairs(NS.ToastSample.ForFeed("main")) do
      assertTrue(keys[pair[1]] == nil, "a key of its own: " .. tostring(pair[1]))
      keys[pair[1]] = true
    end
    names = {}
    for i, pair in ipairs(NS.ToastSample.ForFeed("progress")) do names[i] = pair[2].sample end
    assertEqual(table.concat(names, ","), "repGain,repLoss,xp,skill", "routed by the feed's kinds")
    local byName = {}
    for _, pair in ipairs(NS.ToastSample.ForFeed("main")) do byName[pair[2].sample] = pair[2] end
    assertEqual(byName.junk.quality, 0, "junk is poor quality")
    assertTrue(byName.stack.qty > 1, "a stack")
    assertEqual(byName.repLoss.dir, "OUT", "a reputation loss")
    assertTrue(byName.upgrade.sampleUpgrade > 0 and byName.upgrade.ilvl ~= nil, "the upgrade's own numbers")
    assertTrue(byName.currency.sampleCap[1] / byName.currency.sampleCap[2] >= 0.9, "near its cap")
  end)
end)

-- ── settings and lifecycle (§10.1) ───────────────────────────────────────────────────────────

test("Toasts: SETTINGS_CHANGED (toasts, profile, enabled) re-snapshots and refreshes every feed", function()
  local counts, saved = {}, {}
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local f = feed(fid)
    saved[fid] = f.Refresh
    f.Refresh = function(self) counts[fid] = (counts[fid] or 0) + 1; return saved[fid](self) end
  end
  local ok, err = pcall(function()
    for _, reason in ipairs({ "toasts", "profile", "enabled", "auction" }) do
      NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, reason)
    end
    for _, fid in ipairs(C.TOAST_FEEDS) do assertEqual(counts[fid], 3, fid .. ": one Refresh per reason it hears") end
  end)
  for fid, fn in pairs(saved) do feed(fid).Refresh = fn end
  if not ok then error(err, 0) end
end)

test("Toasts: Reset feed, Reset style to skin and the page Defaults each refresh every feed once", function()
  -- red under: one SETTINGS_CHANGED per row inside the bulk bracket, a full Refresh() of all three
  -- feeds (and a gain-feed re-snapshot) for each of the ~60 rows a reset walks.
  local counts, saved = {}, {}
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local f = feed(fid)
    saved[fid] = f.Refresh
    f.Refresh = function(self) counts[fid] = (counts[fid] or 0) + 1; return saved[fid](self) end
  end
  local ok, err = pcall(withFeeds, nil, function()
    local function once(label, act)
      for _, fid in ipairs(C.TOAST_FEEDS) do counts[fid] = 0 end
      act()
      for _, fid in ipairs(C.TOAST_FEEDS) do assertEqual(counts[fid], 1, label .. ": " .. fid) end
    end
    once("Reset feed", function() NS.ToastsPage.ResetFeed("progress") end)
    once("Reset style to skin", function() NS.ToastsPage.ResetStyle("main") end)
    once("one plain write", function() NS.Schema:Set("settings.toasts.feeds.main.hold", 7) end)
  end)
  for fid, fn in pairs(saved) do feed(fid).Refresh = fn end
  if not ok then error(err, 0) end
end)

test("Toasts: a settings write reaches the next gain without a reload", function()
  withFeeds(nil, function()
    feedRow("main").kinds.money = false
    NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "toasts")
    Toasts:OnGain(gold(500))
    assertEqual(feed("main"):Get("g"), nil, "the snapshot was rebuilt")
  end)
end)

test("Toasts: Disable clears every feed and ends its hold; Enable reuses the instances", function()
  withFeeds(nil, function()
    Toasts:OnGain(gold(500))
    NS.State.toastUnlocked.extra = true
    local main = feed("main")
    Toasts:Disable()
    for _, fid in ipairs(C.TOAST_FEEDS) do
      local s = feed(fid):Stats()
      assertEqual(s.live + s.waiting + s.dropping, 0, fid)
      assertFalse(s.awake, fid .. ": the clock is disarmed")
      assertTrue(s.locked, fid .. ": locked again")
      assertFalse(s.held, fid .. ": no hold survives the stand-down")
    end
    assertEqual(next(NS.State.toastUnlocked), nil, "the unlock state is gone")
    Toasts:Enable()
    assertTrue(feed("main") == main)
  end)
end)

-- ── the live paint (§8.3, §8.6) ─────────────────────────────────────────────────────────────

--- Run `fn(f, strings, errors)` with a fresh Feed instance on the host's descriptor for `fid` in the
--- feed's place. `strings` collects every FontString a frame built during the case makes (the rows'),
--- `errors` every raise the library handed to the error handler. Everything is put back after.
local function withPaintedFeed(fid, fn)
  local saved, savedCF, savedEH = Toasts._feeds[fid], M.CreateFrame, M.geterrorhandler
  local strings, errors = {}, {}
  M.CreateFrame = function(...)
    local fr = savedCF(...)
    local make = fr.CreateFontString
    fr.CreateFontString = function(self, ...)
      local fs = make(self, ...)
      strings[#strings + 1] = fs
      return fs
    end
    return fr
  end
  M.geterrorhandler = function() return function(err) errors[#errors + 1] = tostring(err) end end
  local d = Toasts._descriptor(fid)
  d.name = d.name .. "_Paint"
  local f
  local ok, err = pcall(function()
    f = NS.NewFeed(d)
    Toasts._feeds[fid] = f
    fn(f, strings, errors)
  end)
  if f then f:ClearPreview(); f:Clear(); f:SetLocked(true) end
  for k in pairs(NS.State.toastUnlocked) do NS.State.toastUnlocked[k] = nil end
  Toasts._feeds[fid] = saved
  M.CreateFrame, M.geterrorhandler = savedCF, savedEH
  if not ok then error(err, 0) end
end

--- How many collected strings show `text` with a font set.
local function painted(strings, text)
  local n = 0
  for _, fs in ipairs(strings) do
    if fs:GetText() == text and fs:GetFont() ~= nil then n = n + 1 end
  end
  return n
end

test("Toasts: a bus GAIN presents a row on the live Feed and paints its title", function()
  withFeeds(nil, function()
    clearAll()
    withPaintedFeed("main", function(f, strings, errors)
      NS.bus:SendMessage(NS.MSG.GAIN, gold(500))
      local s = f:Stats()
      assertEqual(s.live, 1, "the push presented at once")
      assertEqual(s.waiting, 0)
      assertTrue(s.built, "the first push built the feed")
      assertTrue(#strings > 0, "the row built its strings")
      assertEqual(painted(strings, NS.Compat.CoinMarkup(500)), 1, "the row's title reads the money")
      assertEqual(#errors, 0, table.concat(errors, "; "))
      assertEqual(f:Push("i:7", NS.ToastModel.NewPayload(item(7, 2))), "new", "a direct Push presents too")
      assertEqual(painted(strings, "Item 7"), 1, "and paints the item's name")
      assertEqual(f:Stats().live, 2)
    end)
  end)
end)

test("Toasts: the unlock Preview paints a sample row per kind the feed shows, up to its cap", function()
  withFeeds(nil, function()
    clearAll()
    withPaintedFeed("main", function(f, strings, errors)
      assertTrue(Toasts:SetUnlocked("main", true), "the live Feed unlocks out of combat")
      local s, n = f:Stats(), #NS.ToastSample.ForFeed("main")
      assertTrue(s.shown > 0, "the built feed has a cap")
      assertEqual(s.live, math.min(n, s.shown), "the samples present, the feed's cap of them")
      local titled = 0
      for _, pair in ipairs(NS.ToastSample.ForFeed("main")) do
        local spec = { lines = { {}, {}, {} } }
        NS.ToastContent.Content("main", spec, pair[2], pair[1])
        if spec.title and spec.title ~= "" and painted(strings, spec.title) > 0 then titled = titled + 1 end
      end
      assertEqual(titled, n, "every sample went through the paint (the oldest past the cap then drop)")
      assertEqual(#errors, 0, table.concat(errors, "; "))
      assertFalse(Toasts:SetUnlocked("main", false))
      assertEqual(f:Stats().live, 0, "the lock frees the preview rows")
    end)
  end)
end)

test("Toasts: a Release drains the held gains onto painted rows", function()
  withFeeds(nil, function()
    clearAll()
    withPaintedFeed("main", function(f, strings, errors)
      f:Hold()
      NS.bus:SendMessage(NS.MSG.GAIN, gold(500))
      NS.bus:SendMessage(NS.MSG.GAIN, item(7))
      NS.bus:SendMessage(NS.MSG.GAIN, item(7, 2))
      local s = f:Stats()
      assertEqual(s.waiting, 2, "the repeat merged while waiting")
      assertEqual(s.live, 0, "nothing shows while held")
      assertEqual(painted(strings, NS.Compat.CoinMarkup(500)), 0)
      Toasts:OnCombatEnd()
      s = f:Stats()
      assertEqual(s.waiting, 0); assertEqual(s.live, 2, "the regen edge drained both")
      assertFalse(s.held)
      assertEqual(painted(strings, NS.Compat.CoinMarkup(500)), 1)
      assertEqual(painted(strings, "Item 7"), 1)
      assertEqual(f:Get("i:7").qty, 3, "the drained row carries the merged count")
      assertEqual(#errors, 0, table.concat(errors, "; "))
    end)
  end)
end)

--- The first collected string that shows `text`.
local function stringOf(strings, text)
  for _, fs in ipairs(strings) do
    if fs:GetText() == text then return fs end
  end
  return nil
end

local function near(a, b) return math.abs((tonumber(a) or -1) - b) < 0.002 end

--- A string's font size, through its font object when it draws from one (the Feed's HUD fonts).
local function sizeOf(fs)
  local font, size = fs:GetFont()
  if type(font) == "string" and type(_G[font]) == "table" then font = _G[font] end
  if type(font) == "table" and font.GetFont then size = select(2, font:GetFont()) end
  return size
end

test("Toasts: a feed's style override reaches its painted row, and a Refresh re-reads it", function()
  local FACE = "Fonts\\FRIZQT__.TTF"
  local over = { fontColorFromSkin = false, fontColor = { r = 0.25, g = 0.5, b = 0.75, a = 1 }, fontSize = 17,
                 fontFromSkin = false, font = FACE }
  withFeeds({ main = over }, function()
    clearAll()
    withPaintedFeed("main", function(f, strings, errors)
      NS.bus:SendMessage(NS.MSG.GAIN, gold(500))
      local fs = stringOf(strings, NS.Compat.CoinMarkup(500))
      assertTrue(fs ~= nil, "the money row painted")
      local r, g, b = fs:GetTextColor()
      assertTrue(near(r, 0.25) and near(g, 0.5) and near(b, 0.75),
        ("the stored font color draws while its FromSkin is off: %s %s %s"):format(tostring(r), tostring(g), tostring(b)))
      assertEqual(sizeOf(fs), 17, "the stored title size draws")
      local face = fs:GetFont()
      if type(face) == "table" then face = face:GetFont() end
      assertEqual(face, FACE, "the stored face draws while fontFromSkin is off")
      local row = feedRow("main")
      row.fontColor = { r = 0.5, g = 0.25, b = 0.125, a = 1 }
      row.fontSize = 19
      f:Refresh()
      r = fs:GetTextColor()
      assertTrue(near(r, 0.5), "Refresh re-read the style getter: " .. tostring(r))
      assertEqual(sizeOf(fs), 19, "and the new title size")
      assertEqual(#errors, 0, table.concat(errors, "; "))
    end)
  end)
end)

test("Toasts: a feed whose text color is from the skin draws the skin's HUD text color", function()
  withFeeds({ main = { fontColorFromSkin = true, fontColor = { r = 0.25, g = 0.5, b = 0.75, a = 1 } } }, function()
    clearAll()
    withPaintedFeed("main", function(f, strings, errors)
      NS.bus:SendMessage(NS.MSG.GAIN, gold(500))
      local fs = stringOf(strings, NS.Compat.CoinMarkup(500))
      assertTrue(fs ~= nil, "the money row painted")
      local r = fs:GetTextColor()
      assertFalse(near(r, 0.25), "the stored swatch does not draw while FromSkin is on")
      assertTrue(f:Stats().live == 1)
      assertEqual(#errors, 0, table.concat(errors, "; "))
    end)
  end)
end)

-- ── the degraded install (§8.1) ──────────────────────────────────────────────────────────────

test("Toasts: with NS.NewFeed answering the stub, every path runs and nothing raises", function()
  local saved, savedNew = {}, NS.NewFeed
  for _, fid in ipairs(C.TOAST_FEEDS) do saved[fid] = Toasts._feeds[fid] end
  local ok, err = pcall(function()
    Toasts:Disable()
    for _, fid in ipairs(C.TOAST_FEEDS) do Toasts._feeds[fid] = nil end
    NS.NewFeed = function() return NS.FeedStub end
    Toasts:Enable()
    assertTrue(feed("main") == NS.FeedStub)
    -- The spare list emptied first: a payload taken off it and handed back would leave its count
    -- unchanged (a merge earlier in this file leaves one there).
    local list, kept = NS.ToastModel._spares, {}
    while #list > 0 do kept[#kept + 1] = table.remove(list) end
    Toasts:OnGain(gold(500))
    local handedBack = #list
    NS.ToastModel.NewPayload(gold(1))
    for _, p in ipairs(kept) do list[#list + 1] = p end
    assertEqual(handedBack, 1, "the stub's refusal hands the payload back")
    assertFalse(Toasts:SetUnlocked("main", true), "the stub never unlocks")
    Toasts:OnCombatStart(); Toasts:OnCombatEnd()
    Toasts:RefreshConfig()
    Toasts:_Click("main", item(7), "RightButton", "i:7")
    Toasts:Disable()
  end)
  NS.NewFeed = savedNew
  for fid, f in pairs(saved) do Toasts._feeds[fid] = f end
  Toasts:Enable()
  if not ok then error(err, 0) end
end)

-- ── B:ShowGain (T12) ─────────────────────────────────────────────────────────────────────────

test("B:ShowGain opens History on the History tab with the gain's name in Search", function()
  local B = NS.Browser
  local seen = {}
  local saved = { B.Show, B.SelectTab, B.ActiveTab, B.SetSearchText }
  local tab = "Insights"
  B.Show = function() seen[#seen + 1] = "show" end
  B.SelectTab = function(_, name) seen[#seen + 1] = "tab:" .. name; tab = name end
  B.ActiveTab = function() return tab end
  B.SetSearchText = function(_, text) seen[#seen + 1] = "search:" .. text end
  local ok, err = pcall(function()
    assertTrue(B:ShowGain({ kind = "ITEM", name = "Apple" }))
    assertEqual(table.concat(seen, ","), "show,tab:History,search:Apple")
    seen = {}
    assertTrue(B:ShowGain({ kind = "GOLD", qty = 5 }))
    assertEqual(seen[3], "search:Gold", "money searches for Gold")
    seen = {}
    assertFalse(B:ShowGain({ kind = "XP", qty = 5 }))
    assertFalse(B:ShowGain({ kind = "SKILL", qty = 1 }))
    assertEqual(#seen, 0, "experience and skill-ups have no rows: nothing opens")
    tab = "Insights"
    B.SelectTab = function() end   -- the window refused (stood down or hidden): History never became active
    assertFalse(B:ShowGain({ kind = "ITEM", name = "Apple" }))
    assertFalse(seen[#seen] == "search:Apple", "no search is written into a tab that did not open")
  end)
  B.Show, B.SelectTab, B.ActiveTab, B.SetSearchText = saved[1], saved[2], saved[3], saved[4]
  if not ok then error(err, 0) end
end)

test("B:ShowGain on the real window opens History and searches it", function()
  local B = NS.Browser
  local ok, err = pcall(function()
    assertTrue(B:ShowGain({ kind = "ITEM", name = "Apple" }))
    assertEqual(B:ActiveTab(), "History")
  end)
  if B.SetSearchText then B:SetSearchText("") end
  B:Hide()
  if not ok then error(err, 0) end
end)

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

test("Toasts: test mode previews each enabled feed's samples under the test strip; off clears both", function()
  local f, log = stripFake()
  withFake(f, function()
    Toasts:SetTestMode(true)
    local n = #NS.ToastSample.ForFeed("main")
    assertTrue(has(log, "Preview:" .. n), "one sticky sample per kind the feed shows")
    assertTrue(has(log, "Strip:test:Test mode"), "the test strip")
    for i = #log, 1, -1 do log[i] = nil end
    Toasts:SetTestMode(false)
    assertTrue(has(log, "ClearPreview")); assertTrue(has(log, "Strip:nil:nil"), "the strip hidden")
  end)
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

test("Toasts: BrowserTable's test mode switch drives the feeds, and combat start ends both", function()
  local seen, saved = {}, Toasts.SetTestMode
  Toasts.SetTestMode = function(self, on) seen[#seen + 1] = tostring(on); return saved(self, on) end
  local ok, err = pcall(function()
    assertTrue(NS.BrowserTable:SetTestMode(true))
    assertTrue(Toasts._testMode == true)
    NS.BrowserTable:EndTestModeForCombat()
    assertEqual(Toasts._testMode, nil, "the existing end of test mode reaches the feeds")
  end)
  Toasts.SetTestMode = saved
  if NS.BrowserTable.testMode then NS.BrowserTable:SetTestMode(false) end
  clearAll()
  if not ok then error(err, 0) end
  assertEqual(table.concat(seen, ","), "true,false")
end)

test("Toasts: the Test act pushes each sample once with no key, works on a disabled feed, refused in combat", function()
  local f, log = stripFake()
  local saved = NS.db.profile.settings.toasts.feeds.main.enabled
  NS.db.profile.settings.toasts.feeds.main.enabled = false
  NS.ToastModel.Rebuild()
  local ok, err = pcall(withFake, f, function()
    local n = Toasts:Test("main")
    assertEqual(n, #NS.ToastSample.ForFeed("main"), "every sample pushed")
    assertTrue(has(log, "Push:nil:ITEM"), "with no key, so it never merges")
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

test("Toasts: the sim strip wins over the test strip while a session runs", function()
  local f, log = stripFake()
  local savedSim = NS.Sim.IsActive
  local ok, err = pcall(withFake, f, function()
    Toasts:SetTestMode(true)
    NS.Sim.IsActive = function() return true end
    Toasts.SyncStrips()
    assertEqual(log[#log], "Strip:sim:Sim mode")
    NS.Sim.IsActive = savedSim
    Toasts.SyncStrips()
    assertEqual(log[#log], "Strip:test:Test mode", "the test strip back when the session ends")
    Toasts:SetTestMode(false)
  end)
  NS.Sim.IsActive = savedSim
  Toasts._testMode = nil
  if not ok then error(err, 0) end
end)

-- ── the hover tooltip (D36) ──────────────────────────────────────────────────────────────────

local tipSpy = dofile("tests/tip_spy.lua")(NS, M)

-- GameTooltip recorded for the length of `fn(calls)`: SetOwner keeps its owner for GetOwner, Hide
-- drops it, and each fill names its method and first argument.
local TIP_METHODS = { "SetHyperlink", "SetCurrencyByID", "AddLine" }
local function withTip(fn)
  local tt, calls, saved = M.GameTooltip, {}, {}
  for _, m in ipairs({ "SetOwner", "GetOwner", "Hide", unpack(TIP_METHODS) }) do saved[m] = rawget(tt, m) end
  local owner
  tt.SetOwner = function(self, o, anchor)
    owner = o
    if saved.SetOwner then return saved.SetOwner(self, o, anchor) end
    return self
  end
  tt.GetOwner = function() return owner end
  tt.Hide = function(self)
    owner = nil
    calls[#calls + 1] = "Hide"
    if saved.Hide then return saved.Hide(self) end
    return self
  end
  for _, m in ipairs(TIP_METHODS) do
    tt[m] = function(_, a) calls[#calls + 1] = m .. "(" .. tostring(a) .. ")" end
  end
  local ok, err = pcall(fn, calls, function() return owner end)
  for m, v in pairs(saved) do rawset(tt, m, v) end
  for _, m in ipairs({ "SetOwner", "GetOwner", "Hide", unpack(TIP_METHODS) }) do
    if saved[m] == nil then rawset(tt, m, nil) end
  end
  if not ok then error(err, 0) end
  return table.concat(calls, " ")
end

test("Toasts: the Feed's onEnter and onLeave are closures over their feed id", function()
  local savedEnter, savedLeave, calls = Toasts._Enter, Toasts._Leave, {}
  Toasts._Enter = function(_, fid, row, p) calls[#calls + 1] = { "enter", fid, row, p } end
  Toasts._Leave = function(row) calls[#calls + 1] = { "leave", row } end
  local d, row, p = Toasts._descriptor("progress"), {}, item(7)
  local ok, err = pcall(function()
    d.onEnter(row, p, "i:7")
    d.onLeave(row, p, "i:7")
  end)
  Toasts._Enter, Toasts._Leave = savedEnter, savedLeave
  if not ok then error(err, 0) end
  assertEqual(calls[1][1], "enter"); assertEqual(calls[1][2], "progress")
  assertTrue(calls[1][3] == row and calls[1][4] == p, "the row frame and the payload handed on")
  assertEqual(calls[2][1], "leave"); assertTrue(calls[2][2] == row)
end)

test("Toasts: a hover shows each kind's tooltip beside the row, and nothing for gold, XP or a skill-up", function()
  withFeeds(nil, function()
    local row = {}
    local got
    local log = withTip(function()
      got = tipSpy(function()
        assertTrue(Toasts:_Enter("main", row, item(7)), "an item shows")
      end)
    end)
    tipSpy.assertBody(got, row, "an item toast")
    assertTrue(log:find("SetHyperlink(" .. item(7).link .. ")", 1, true) ~= nil, log)
    log = withTip(function()
      assertTrue(Toasts:_Enter("main", row, { kind = "CURRENCY", id = 1792, qty = 5 }))
    end)
    assertTrue(log:find("SetCurrencyByID(1792)", 1, true) ~= nil, log)
    log = withTip(function()
      assertTrue(Toasts:_Enter("main", row, { kind = "REPUTATION", name = "The Assembly", label = "Friendly",
                                              standing = 1200, threshold = 3000, qty = 50 }))
    end)
    assertTrue(log:find("AddLine(The Assembly)", 1, true) ~= nil, log)
    assertTrue(log:find("AddLine(Friendly", 1, true) ~= nil, log)
    for _, p in ipairs({ gold(500), { kind = "XP", qty = 10 }, { kind = "SKILL", name = "Mining", qty = 1 },
                         { kind = "APPEARANCE", name = "Look", qty = 1 } }) do
      log = withTip(function() assertFalse(Toasts:_Enter("main", row, p), p.kind .. " shows none") end)
      assertEqual(log, "", p.kind .. ": the tooltip untouched")
    end
  end)
end)

test("Toasts: with Show tooltip on hover off a hover shows nothing", function()
  withFeeds({ main = { hoverTip = false } }, function()
    assertFalse(NS.ToastModel.Config("main").hoverTip)
    local log = withTip(function() assertFalse(Toasts:_Enter("main", {}, item(7))) end)
    assertEqual(log, "")
  end)
  assertTrue(NS.ToastModel.Config("main").hoverTip, "on by default")
end)

test("Toasts: onLeave hides the tooltip only while the toast row still owns it", function()
  local row, other = {}, {}
  local log = withTip(function(_, ownerOf)
    M.GameTooltip:SetOwner(other, "ANCHOR_NONE")
    Toasts._Leave(row)
    assertTrue(ownerOf() == other, "another element's tooltip stays")
    M.GameTooltip:SetOwner(row, "ANCHOR_NONE")
    Toasts._Leave(row)
    assertEqual(ownerOf(), nil)
  end)
  assertEqual(log, "Hide", "one hide, for the row's own")
end)

--- The shown row frames with an OnEnter script that `make` built (the Feed's rows).
local function rowFrames(made)
  local out = {}
  for _, fr in ipairs(made) do
    if fr.GetScript and fr:GetScript("OnEnter") and fr:IsShown() then out[#out + 1] = fr end
  end
  return out
end

--- `fn(f, made)` on a fresh live feed on the host's descriptor, `made` every frame it built.
local function withLiveFeed(fn)
  local savedCF, made = M.CreateFrame, {}
  M.CreateFrame = function(...)
    local fr = savedCF(...)
    made[#made + 1] = fr
    return fr
  end
  local ok, err = pcall(withPaintedFeed, "main", function(f) fn(f, made) end)
  M.CreateFrame = savedCF
  if not ok then error(err, 0) end
end

test("Toasts: a live toast's hover shows its tooltip; a leave, a drop and a stand-down hide it", function()
  withFeeds(nil, function()
    clearAll()
    withLiveFeed(function(f, made)
      withTip(function(_, ownerOf)
        local function hover()
          local rows = rowFrames(made)
          assertEqual(#rows, 1, "one row shows")
          rows[1]:GetScript("OnEnter")(rows[1])
          assertTrue(ownerOf() == rows[1], "the row owns the tooltip")
          return rows[1]
        end
        assertEqual(f:Push("i:7", NS.ToastModel.NewPayload(item(7))), "new")
        local r = hover()
        r:GetScript("OnLeave")(r)
        assertEqual(ownerOf(), nil, "a leave hides it")
        hover()
        f:Dismiss("i:7")
        assertEqual(ownerOf(), nil, "the hovered row's drop hides it")
        assertEqual(f:Push("i:8", NS.ToastModel.NewPayload(item(8))), "new")
        local rows = rowFrames(made)
        local live = rows[#rows]
        live:GetScript("OnEnter")(live)
        assertTrue(ownerOf() == live)
        f:SetClickThrough(true)
        assertEqual(ownerOf(), nil, "click-through on hides it")
        f:SetClickThrough(false)
        live:GetScript("OnEnter")(live)
        assertTrue(ownerOf() == live)
        f:Clear()
        assertEqual(ownerOf(), nil, "a Clear (the stand-down's) hides it")
      end)
    end)
  end)
end)

test("ToastSample: a default Loot feed's Shown at once keeps the upgrade sample (final review of F13)", function()
  local list = NS.ToastSample.ForFeed("main")
  assertEqual(list[#list][2].sample, "upgrade", "the last presented, so never the one the cap drops")
  local shown = NS.defaults.profile.settings.toasts.feeds.main.shown
  local kept = {}
  for i = math.max(1, #list - shown + 1), #list do kept[list[i][2].sample] = true end
  assertTrue(kept.upgrade and kept.money and kept.currency, "the cap drops the junk first")
end)

test("Slash: a target works in either order, and the bare verbs keep their meaning (F29)", function()
  withFeeds({ main = { enabled = true }, progress = { enabled = false } }, function()
    local savedU, calls = Toasts.SetUnlocked, {}
    Toasts.SetUnlocked = function(_, fid, on) calls[#calls + 1] = (on and "u:" or "l:") .. fid; return on end
    local locked = NS.Schema:Get("settings.locked")
    local ok, err = pcall(function()
      NS.Slash:OnSlash("unlock toast")
      NS.Slash:OnSlash("lock toast")
      assertEqual(table.concat(calls, ","), "u:main,l:main", "/lh unlock toast is /lh toast unlock")
      assertEqual(NS.Schema:Get("settings.locked"), locked, "a targeted verb leaves the Lock frame alone")
      NS.Slash:OnSlash("unlock")
      assertEqual(NS.Schema:Get("settings.locked"), false, "bare /lh unlock still writes the Lock frame")
      NS.Slash:OnSlash("unlock farm")
      assertEqual(NS.Schema:Get("settings.farm.panel.locked"), false)
      NS.Slash:OnSlash("lock farm")
      assertEqual(NS.Schema:Get("settings.farm.panel.locked"), true, "/lh lock farm is /lh farm lock (F30)")
      NS.Slash:OnSlash("farm unlock")
      assertEqual(NS.Schema:Get("settings.farm.panel.locked"), false)
    end)
    Toasts.SetUnlocked = savedU
    NS.Schema:Set("settings.locked", locked)
    if not ok then error(err, 0) end
  end)
  local found
  for _, c in ipairs(NS.COMMANDS) do if c[1] == "tooltip" then found = c end end
  assertTrue(found ~= nil, "a tooltip row: /lh tooltip test")
end)

test("Slash: /lh test tooltip and /lh tooltip test show the placeholder alone, and combat ends it (F29)", function()
  local HT = NS.HoldingsTip
  local saved, shown = HT.ShowPlaceholder, nil
  HT.ShowPlaceholder = function(_, on) shown = on; HT._placeholderUp = on and true or nil end
  local ok, err = pcall(function()
    NS.Slash:OnSlash("test tooltip")
    assertEqual(shown, true, "on")
    assertFalse(NS.BrowserTable.testMode == true, "the rest of test mode stays off")
    NS.Slash:OnSlash("tooltip test")
    assertEqual(shown, false, "the same verb turns it off")
    NS.Slash:OnSlash("test tooltip")
    NS.BrowserTable:EndTestModeForCombat()
    assertEqual(shown, false, "combat ends a part of test mode too")
  end)
  HT.ShowPlaceholder = saved
  HT._placeholderUp = nil
  if not ok then error(err, 0) end
end)

test("Slash: /lh toast with no word names the singular verb in its usage (review of F29)", function()
  local lines, savedPrint = {}, NS.Print
  NS.Print = function(line) lines[#lines + 1] = line end
  local ok, err = pcall(function() Toasts:RunVerb("wobble") end)
  NS.Print = savedPrint
  if not ok then error(err, 0) end
  assertTrue(lines[1]:find("/lh toast unlock", 1, true) ~= nil and lines[1]:find("toasts", 1, true) == nil, lines[1])
end)

test("Slash: a part of test mode refuses to start in combat, as test mode does (review of F29)", function()
  local HT, FP = NS.HoldingsTip, NS.FarmPanel
  local savedHT, savedFP, savedC = HT.ShowPlaceholder, FP.SetTestMode, NS.Compat.PlayerInCombat
  local calls = {}
  HT.ShowPlaceholder = function(_, on) calls[#calls + 1] = "tip:" .. tostring(on) end
  FP.SetTestMode = function(_, on) calls[#calls + 1] = "farm:" .. tostring(on) end
  NS.Compat.PlayerInCombat = function() return true end
  local lines, savedPrint = {}, NS.Print
  NS.Print = function(line) lines[#lines + 1] = line end
  local ok, err = pcall(function()
    NS.Slash:OnSlash("test tooltip")
    NS.Slash:OnSlash("test farm")
  end)
  NS.Print = savedPrint
  HT.ShowPlaceholder, FP.SetTestMode, NS.Compat.PlayerInCombat = savedHT, savedFP, savedC
  HT._placeholderUp = nil
  if not ok then error(err, 0) end
  assertEqual(#calls, 0, "nothing shown: " .. table.concat(calls, ","))
  assertTrue(#lines >= 2 and lines[1]:find("combat", 1, true) ~= nil, tostring(lines[1]))
end)
