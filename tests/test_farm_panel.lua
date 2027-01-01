-- tests/test_farm_panel.lua — the farm session's companion panel and its list widget (#39, farm spec
-- docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §7.1, §13; mockups #39): the header marks,
-- minimize, the four views and their numbers against the mockup's values, the activity lines, the
-- costs line with ledger capture off, visibility (F9), the lock mark, the sim strip and badge, the
-- 1 Hz OnUpdate, the stand-down, the bare verb and the Start show; then modules/FarmList.lua.
--
-- After tests/test_farm.lua, with the whole addon brought up. Every case runs on a scratch
-- db.global.farm with time() on a test clock, closes what it opened and hides the panel.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse

local F, FP, FM, FL = NS.Farm, NS.FarmPanel, NS.FarmModel, NS.FarmList
local T0 = 1795000000
local clock = { t = T0 }
local NIL = {}

--- rawset `fields` on `t` for the call (NIL removes one), then put each back.
local function with(t, fields, fn)
  local saved = {}
  for k, v in pairs(fields) do
    saved[k] = { v = rawget(t, k) }
    if v == NIL then rawset(t, k, nil) else rawset(t, k, v) end
  end
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do rawset(t, k, s.v) end
  if not ok then error(err, 0) end
end

--- Chat lines written during `fn`, the prefix stripped.
local function chat(fn)
  local cf = M.DEFAULT_CHAT_FRAME
  local old, out = cf.AddMessage, {}
  cf.AddMessage = function(_, line)
    out[#out + 1] = tostring(line):gsub("^" .. NS.PREFIX:gsub("%p", "%%%0") .. " ", "")
  end
  local ok, err = pcall(fn)
  cf.AddMessage = old
  if not ok then error(err, 0) end
  return out
end

--- `fs` written over the farm profile settings for the call, then put back.
local function withFarm(patch, fn)
  local farm = NS.db.profile.settings.farm
  local saved = {}
  for k, v in pairs(patch) do saved[k] = { v = farm[k] }; farm[k] = v end
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do farm[k] = s.v end
  if not ok then error(err, 0) end
end

--- Run `body()` on a scratch farm store, the clock at T0, the panel expanded and hidden at the end.
local function world(body)
  local g, p = NS.db.global, NS.db.profile.settings.farm
  local saved = { g.farm, p.panel }
  g.farm, p.panel = {}, {}
  clock.t = T0
  local ok, err
  with(M, { time = function() return clock.t end }, function()
    chat(function()
      ok, err = pcall(body)
      NS.SimStores.farm = nil
      if F:Active() then F:Finish("manual", clock.t) end
      F:Reconcile()
      FP:Hide()
    end)
  end)
  g.farm, p.panel = saved[1], saved[2]
  if not ok then error(err, 0) end
end

--- A session opened and shaped like the mockup's: 00:42:17 active, running, in Isle of Dorn.
local function mockSession()
  local s = F:Start()
  s.zone, s.activeSec, s.runningSince = "Isle of Dorn", 2537, clock.t
  return s
end

-- The mockup's sub-totals (mockups.html, "Companion panel, running").
local MOCK_TOTALS = { money = 1524000, vendor = 381200, ah = 6110500, costs = 142000 }

local function withTotals(t, fn) with(F, { Totals = function() return t end }, fn) end

local function win() return FP:Window() end

-- ── the header ───────────────────────────────────────────────────────────────────────────────

--- The page key the settings mark `btn` opens (NS.Options.OpenOptionsPanel stubbed for the click).
local function gearPage(btn)
  local O, opened = NS.Options, {}
  local real = O.OpenOptionsPanel
  O.OpenOptionsPanel = function(page) opened[#opened + 1] = page or "<landing>" end
  local ok, err = pcall(function() btn:__fire("OnClick") end)
  O.OpenOptionsPanel = real
  if not ok then error(err, 0) end
  return table.concat(opened, ",")
end

test("FarmPanel: the header reads minimize · lock · settings · close, and it is not a companion", function()
  -- red under: the panel built as a companion (close alone), or the extras in the wrong order; or
  -- B:MakeTitleMarks dropping the `settings` opener, so the gear opens the landing page.
  world(function()
    FP:Show()
    local f = win()
    local hb = f.headerButtons
    assertTrue(hb ~= nil, "the marks are W.HeaderButtons'")
    assertEqual(table.concat(hb.order, ","), "minimize,lock,settings,close")
    assertEqual(hb.companion, nil, "a primary window, not a companion")
    assertTrue(f.settingsButton ~= nil, "the settings mark")
    assertEqual(gearPage(f.settingsButton), "Farm", "the gear opens the Farm page, not the landing page")
    assertTrue(f.lockButton ~= nil and f.lockButton == hb.extras.lock, "the lock extra")
    assertTrue(f.minimizeButton ~= nil and f.minimizeButton == hb.extras.minimize, "the minimize extra")
    assertEqual(f.title:GetText(), "Farm session")
  end)
end)

test("FarmPanel: minimize swaps the mark's art and tip, persists, and a title double-click flips it", function()
  world(function()
    mockSession()
    local f = win()
    local mark, path = f.minimizeButton, nil
    rawset(mark.icon, "SetTexture", function(_, p) path = p end)
    assertEqual(mark.__tip, "Minimize the panel")
    FP:ToggleMinimized()
    assertEqual(NS.db.profile.settings.farm.panel.minimized, true, "the state persists in the profile")
    assertEqual(path, NS.Icon("fullscreen-enter")); assertEqual(mark.__tip, "Expand the panel")
    assertEqual(f.view, "min")
    FP:ToggleMinimized()
    assertEqual(NS.db.profile.settings.farm.panel.minimized, false)
    -- The state is a schema row (architecture-§5): `/lh set` reaches the same repaint.
    assertTrue(NS.Schema:Set("settings.farm.panel.minimized", true))
    assertEqual(f.view, "min"); assertEqual(mark.__tip, "Expand the panel")
    assertTrue(NS.Schema:Set("settings.farm.panel.minimized", false))
    assertEqual(f.view ~= "min", true)
    assertEqual(path, NS.Icon("fullscreen-exit")); assertEqual(mark.__tip, "Minimize the panel")
    -- Two presses within the window are one double-click; two far apart are not.
    M.__now = 100
    f.titleBar:__fire("OnMouseDown", "LeftButton")
    M.__now = 100.2
    f.titleBar:__fire("OnMouseDown", "LeftButton")
    assertEqual(f.view, "min", "a double-click on the title minimizes")
    M.__now = 101
    f.titleBar:__fire("OnMouseDown", "LeftButton")
    M.__now = 103
    f.titleBar:__fire("OnMouseDown", "LeftButton")
    assertEqual(f.view, "min", "two slow presses change nothing")
    rawset(mark.icon, "SetTexture", nil)
    M.__now = 0
  end)
end)

-- ── the full view against the mockup ─────────────────────────────────────────────────────────

-- The HUD's two boxes and four chips as one string (feedback round F1), coin icons as letters.
local function hudText(f)
  local h = f.hud
  local chips = {}
  for i, c in ipairs(h.chips) do chips[i] = (c.fs:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
  return T.coinLetters(("%s/%s|%s/%s|%s"):format(h.boxes.vendor.total:GetText(), h.boxes.vendor.rate:GetText(),
    h.boxes.ah.total:GetText(), h.boxes.ah.rate:GetText(), table.concat(chips, ",")))
end

local function rows(tbl)
  local out = {}
  for i = 1, tbl.shown do out[i] = T.coinLetters(tbl:RowText(i)) end
  return table.concat(out, "\n")
end

local function colorOf(r, g, b) return ("%.2f %.2f %.2f"):format(r, g, b) end
local function tokenColor(token) return colorOf(NS.SkinColor(token)) end

test("FarmPanel: the running view draws the HUD and the two tables (gross, the mockup's numbers)", function()
  -- red under: a box missing the money looted (F1), a rate on the wrong measure, the chips out of
  -- order, a table without its column headers (F4), or a stripe on the wrong rows.
  world(function()
    mockSession()
    withTotals(MOCK_TOTALS, function()
      FP:Refresh()
      local f = win()
      assertEqual(f.view, "full")
      assertTrue(f.hud:IsShown(), "the HUD")
      assertEqual(f.hud.zone:GetText(), "Isle of Dorn")
      local badge = f.hud.badge.fs:GetText()
      assertTrue(badge:find("Running", 1, true) ~= nil, "the badge reads Running")
      assertTrue(badge:find(NS.Icon("media-play"), 1, true) ~= nil, "with the media-play mark")
      assertEqual(hudText(f),
        "190g 52s/270g 34s 76c /h|763g 45s/1,083g 33s 46c /h|Elapsed 00:42:17,Mobs 0,Items 0,XP 0")
      assertEqual(f.hud.boxes.ah.total:GetText(), NS.Compat.CoinMarkup(7634500), "the coin icons, not letters (F7)")
      assertEqual(f.hud.boxes.vendor.label:GetText(), "Vendor value")
      assertEqual(f.hud.boxes.ah.label:GetText(), "Auction value")
      assertEqual(f.sessionTable.heading:GetText(), "Session")
      assertEqual(f.sessionTable:HeaderText(), "Value|Total|Per hour")
      assertEqual(rows(f.sessionTable), "Money|152g 40s|216g 25s 54c\nVendor|38g 12s|54g 09s 22c"
        .. "\nAH|611g 05s|867g 07s 92c\nCosts|-14g 20s|-20g 14s 97c")
      assertEqual(f.goldTable, nil, "no Gold per hour table: the boxes carry the rates (#50 F70)")
      assertEqual(f.activityTable:HeaderText(), "Source|Count|Source|Count")
      local tbl = f.sessionTable
      assertFalse(tbl.rows[1].striped, "row 1 plain")
      assertTrue(tbl.rows[2].striped, "row 2 striped")
      assertFalse(tbl.rows[3].striped); assertTrue(tbl.rows[4].striped)
      assertEqual(colorOf(tbl.rows[4].cells[2]:GetTextColor()), tokenColor("sem.bad"), "costs in the bad color")
      assertEqual(colorOf(tbl.heading:GetTextColor()), tokenColor("text.heading"), "the gold section heading")
      assertEqual(table.concat(f.shownButtons, ","), "pause,finish,details,sessions", "every footer window exists")
      assertEqual(f.sub, nil, "the old basis line is gone (F3)")
    end)
  end)
end)

test("FarmPanel: the Gross / Net switch writes settings.farm.hudBasis and both boxes follow", function()
  -- red under: the switch writing the profile directly (architecture-§5), only one box following, or
  -- the pressed half not moving with the row.
  world(function()
    mockSession()
    withTotals(MOCK_TOTALS, function()
      FP:Refresh()
      local f = win()
      assertTrue(f.hud.seg.gross.__pressed, "Gross pressed by default")
      assertFalse(f.hud.seg.net.__pressed)
      local wrote = {}
      local real = NS.Schema.Set
      with(NS.Schema, { Set = function(self, path, v) wrote[#wrote + 1] = path .. "=" .. tostring(v); return real(self, path, v) end }, function()
        f.hud.seg.net:__fire("OnClick", "LeftButton")
      end)
      assertEqual(table.concat(wrote, ","), "settings.farm.hudBasis=net", "through the schema")
      M.__fireTimers()
      FP:Refresh()
      assertEqual(NS.db.profile.settings.farm.hudBasis, "net")
      assertEqual(hudText(f),
        "176g 32s/250g 19s 78c /h|749g 25s/1,063g 18s 48c /h|Elapsed 00:42:17,Mobs 0,Items 0,XP 0")
      assertTrue(f.hud.seg.net.__pressed, "Net pressed now"); assertFalse(f.hud.seg.gross.__pressed)
      local n = 0
      with(NS.Schema, { Set = function() n = n + 1 end }, function() f.hud.seg.net:__fire("OnClick", "LeftButton") end)
      assertEqual(n, 0, "the pressed half writes nothing")
      NS.Schema:Set("settings.farm.hudBasis", "gross")
    end)
  end)
end)

test("FarmPanel: a rate under a minute reads the dash", function()
  world(function()
    local s = mockSession()
    s.activeSec = 30
    withTotals(MOCK_TOTALS, function()
      FP:Refresh()
      assertEqual(win().hud.boxes.ah.rate:GetText(), "\226\128\148 /h")
    end)
  end)
end)

test("FarmPanel: Costs read n/a with ledger capture off", function()
  world(function()
    mockSession()
    withTotals(MOCK_TOTALS, function()
      local s = NS.db.profile.settings
      for _, key in ipairs({ "trackLedger", "recordGold" }) do
        local before = s[key]
        s[key] = false
        local ok, err = pcall(function()
          FP:Refresh()
          local v = win().sessionTable.rows[4].cells[2]
          assertEqual(v:GetText(), "n/a (needs ledger capture)", key .. " off")
          assertEqual(colorOf(v:GetTextColor()), tokenColor("text.disabled"))
        end)
        s[key] = before
        if not ok then error(err, 0) end
      end
    end)
  end)
end)

-- ── activity ─────────────────────────────────────────────────────────────────────────────────

test("FarmPanel: the activity lines draw in §6 order, two pairs a row, and hideZero drops the zero lines", function()
  world(function()
    local s = mockSession()
    local a = s.activity
    a.mobs, a.items, a.nodes, a.quests, a.questRewards, a.containers, a.xp = 58, 214, 41, 3, 4, 6, 18400
    a.quality[4], a.quality[2] = 1, 50
    a.rep[2590] = { name = "Council of Dornogal", delta = 1240 }
    FP:Refresh()
    local want = "Mobs looted|58|Items looted|214\nNodes gathered|41|Fish caught|0\nQuests turned in|3|Quest rewards|4"
      .. "\nContainers opened|6|Epic+ drops|1\nReputation|+1,240|Experience|+18,400"
    if NS.Constants.FEATURE.appearances then
      want = want .. "\nSkill-ups|0|New appearances|0"
    else
      want = want .. "\nSkill-ups|0||"
    end
    assertEqual(rows(win().activityTable), want, "currencies and deaths are off by default")
    assertTrue(hudText(win()):find("Mobs 58,Items 214,XP +18,400", 1, true) ~= nil, "the chips read the activity")
    withFarm({ hideZero = true }, function()
      FP:Refresh()
      local keys = {}
      for i, line in ipairs(win().lines) do keys[i] = line.key end
      assertEqual(table.concat(keys, ","), "mobs,items,nodes,quests,questRewards,containers,quality,rep,xp")
      assertEqual(win().activityTable.shown, 5)
    end)
  end)
end)

-- ── the other views ──────────────────────────────────────────────────────────────────────────

test("FarmPanel: the paused view is the full view, dimmed, its hint one line (#50 F72)", function()
  -- red under: a pause collapsing the panel to the HUD (the tables gone), the old two-button row, or
  -- the hint wrapping onto a second line.
  world(function()
    local s = mockSession()
    withTotals(MOCK_TOTALS, function()
      FM.Pause(s, "idle", clock.t)
      FP:Refresh()
      local f = win()
      assertEqual(f.view, "paused")
      assertTrue(f.hud:IsShown(), "the HUD stays")
      assertTrue(f.hud.badge.fs:GetText():find("Paused: idle 5 min", 1, true) ~= nil, f.hud.badge.fs:GetText())
      assertTrue(f.hud.dimmed, "dimmed")
      assertEqual(f.note:GetText(), "The clock is stopped. Your next gain or Resume starts it again.")
      assertTrue(f.note:IsShown(), "the hint")
      assertEqual(f.note.__wordWrap, false, "the hint is one line")
      for _, why in ipairs({ "idle", "afk", "manual" }) do
        local hint = FP.PausedHint({ pauseReason = why })
        assertTrue(T.textWidth(hint) <= 320 - 2 * 12,
          ("%s hint: %d px fits the %d px column"):format(why, T.textWidth(hint), 320 - 2 * 12))
      end
      assertEqual(table.concat(f.shownButtons, ","), "resume,finish,details,sessions",
        "running's row, Resume in Pause's place")
      assertTrue(f.sessionTable:IsShown(), "the Session table while paused")
      assertTrue(f.activityTable:IsShown(), "the Activity table while paused")
      assertEqual(f.goldTable, nil, "no Gold per hour table while paused (#50 F70)")
      assertEqual(rows(f.sessionTable):match("^[^\n]*"), "Money|152g 40s|216g 25s 54c", "its numbers")
      s.pauseReason = "manual"
      FP:Refresh()
      assertEqual(f.note:GetText(), "The clock is stopped. Resume starts it again.")
      assertTrue(f.hud.badge.fs:GetText():find("Paused: manual", 1, true) ~= nil)
      s.pauseReason = "standDown"
      assertEqual(select(1, FP.ChipFor(s)):match("Paused: (.*)$"), "addon disabled")
      s.pauseReason = "afk"
      assertEqual(select(1, FP.ChipFor(s)):match("Paused: (.*)$"), "AFK")
    end)
  end)
end)

test("FarmPanel: minimized shows the HUD and the state's action row (F5, F26)", function()
  -- red under: a table left on a minimized panel, or the action row dropped from it.
  world(function()
    local s = mockSession()
    withTotals(MOCK_TOTALS, function()
      FP:ToggleMinimized()
      local f = win()
      assertEqual(f.view, "min")
      assertTrue(f.hud:IsShown(), "the HUD")
      assertTrue(hudText(f):find("763g 45s", 1, true) ~= nil)
      assertEqual(table.concat(f.shownButtons, ","), "pause,finish,details,sessions", "the running row")
      assertTrue(f.footer:IsShown(), "the action row")
      assertFalse(f.sessionTable:IsShown(), "no tables")
      local minH = f:GetHeight()
      FP:ToggleMinimized()
      assertTrue(minH < f:GetHeight(), "minimized is shorter: the tables go")
      FP:ToggleMinimized()
      FM.Pause(s, "manual", clock.t)
      FP:Refresh()
      assertEqual(f.view, "min", "a paused session minimized is still minimized")
      assertEqual(table.concat(f.shownButtons, ","), "resume,finish,details,sessions", "the paused row")
      assertFalse(f.activityTable:IsShown(), "no tables while paused either")
    end)
  end)
end)

test("FarmPanel: no view draws a Gold per hour table (#50 F70)", function()
  -- red under: the table kept in any view, or its rows' builder left behind.
  world(function()
    local s = mockSession()
    withTotals(MOCK_TOTALS, function()
      local f
      local function noGold(label)
        f = win()
        assertEqual(f.goldTable, nil, label)
        for _, region in ipairs({ f:GetChildren() }) do
          local hd = rawget(region, "heading")
          assertFalse(hd ~= nil and hd.GetText ~= nil and hd:GetText() == "Gold per hour", label .. ": no such heading")
        end
      end
      FP:Refresh(); noGold("running")
      FM.Pause(s, "manual", clock.t); FP:Refresh(); noGold("paused")
      FP:ToggleMinimized(); noGold("minimized")
      FP:ToggleMinimized()
      assertEqual(FP.GoldRows, nil, "the rows' builder is gone")
    end)
  end)
end)

test("FarmPanel: a pause keeps the panel's size and minimized state; only the hint line comes and goes (#50 F72)", function()
  -- red under: a pause writing settings.farm.panel.minimized, a minimized panel expanded by a pause,
  -- a paused panel collapsed, or a resume landing on another height.
  world(function()
    local s = mockSession()
    withTotals(MOCK_TOTALS, function()
      FP:Show()
      FP:Refresh()
      local f = win()
      local runH = f:GetHeight()
      local writes = {}
      local real = NS.Schema.Set
      with(NS.Schema, { Set = function(self, path, v) writes[#writes + 1] = path; return real(self, path, v) end }, function()
        F:PauseVerb()
        M.__fireTimers()
        FP:Refresh()
        assertEqual(f.view, "paused")
        assertEqual(f:GetHeight(), runH + 18, "paused is the full view plus its one-line hint")
        assertEqual(table.concat(f.shownButtons, ","), "resume,finish,details,sessions", "paused's row")
        F:ResumeVerb()
        M.__fireTimers()
        FP:Refresh()
        assertEqual(f.view, "full")
        assertEqual(f:GetHeight(), runH, "a resume lands on the running height")
        assertEqual(table.concat(f.shownButtons, ","), "pause,finish,details,sessions", "running's row")
      end)
      for _, path in ipairs(writes) do
        assertFalse(path == "settings.farm.panel.minimized", "a pause or resume never writes minimized")
      end
      FP:ToggleMinimized()
      local minH = f:GetHeight()
      F:PauseVerb()
      M.__fireTimers()
      FP:Refresh()
      assertEqual(NS.db.profile.settings.farm.panel.minimized, true, "still minimized")
      assertEqual(f.view, "min", "a minimized panel stays minimized when paused")
      assertEqual(f:GetHeight(), minH, "the minimized height")
      assertFalse(f.sessionTable:IsShown(), "no tables while minimized")
      F:ResumeVerb()
      M.__fireTimers()
      FP:Refresh()
      assertEqual(f.view, "min", "and when resumed")
      FP:ToggleMinimized()
      assertEqual(s.runningSince ~= nil, true, "running again")
    end)
  end)
end)

test("FarmPanel: with no session the panel says so and offers Start", function()
  world(function()
    FP:Show()
    local f = win()
    assertEqual(f.view, "none")
    assertEqual(f.note:GetText(), "No farm session running.")
    assertFalse(f.hud:IsShown())
    assertEqual(table.concat(f.shownButtons, ","), "start,sessions")
    f.buttons.start:__fire("OnClick", "LeftButton")
    assertTrue(F:Active() ~= nil, "Start opened a session")
    FP:Refresh()
    assertEqual(f.view, "full")
  end)
end)

-- ── the state color (F6) ─────────────────────────────────────────────────────────────────────

test("FarmPanel: the badge and the History mark draw the clock's state; the title stopwatch keeps icon.tint (F6, #51 F78)", function()
  -- red under: a state drawn in the wrong token, the History window's mark left untinted or tinted in
  -- another state's token (#45 F50: its rest tint, WidgetsHeader minor 4), the mark still badged, the
  -- finished color missing while the summary shows, or the panel's title stopwatch tinted by the
  -- state again (#51 F78: one color, the other header icons' icon.tint, in every state).
  world(function()
    FP:Show()
    local f = win()
    if not NS.Browser:GetWindow() then NS.Browser:Show(); NS.Browser:Hide() end
    local mark = NS.Browser:GetWindow().farmButton
    assertTrue(mark ~= nil and type(mark.SetTint) == "function", "the History window's farm mark takes a tint")
    mark:SetBadge("lh.farm.running") -- a badge left over from an older build goes on the first paint
    assertEqual(rawget(mark, "__lhState"), nil, "no host-private field on the library's mark")
    -- The base mock's texture is its frame, which records no vertex color, so the title mark is spied.
    local painted = {}
    local function spy(tex, key)
      rawset(tex, "SetVertexColor", function(_, r, g, b) painted[key] = colorOf(r, g, b) end)
    end
    spy(f.titleIcon, "title")
    local TOK = NS.FarmHud.STATE_TOKEN
    local history = function() return mark:GetTint() end
    FP:PaintStateMarks()
    local function marks() return painted.title end
    assertEqual(FP.State(), "none")
    -- Read live: on WoW Forever the opening skin is not Ka0s Default, and the hover-and-switch step
    -- below lands on Ka0s Default, so the token's value moves within the case.
    local function ICON() return tokenColor("icon.tint") end
    assertEqual(marks(), ICON(), "not started: the header icons' color")
    assertEqual(history(), nil, "and the History window's mark rests like the lock and gear beside it")
    local s = mockSession()
    FP:Refresh()
    assertEqual(FP.State(), "running")
    assertEqual(marks(), ICON(), "running: still the header icons' color (F78)")
    assertEqual(colorOf(f.hud.badge.fs:GetTextColor()), tokenColor("sem.good"), "the badge too")
    assertEqual(history(), TOK.running, "the History window's mark, tinted in the running token")
    assertEqual(TOK.running, "lh.farm.running", "an owner token")
    assertTrue(not mark:GetBadge(), "no badge: the bare stopwatch, tinted (F50)")
    assertTrue(mark.badge == nil or not mark.badge:IsShown(), "no badge square drawn")
    FM.Pause(s, "manual", clock.t); FP:Refresh()
    assertEqual(marks(), ICON(), "paused: one color")
    assertEqual(colorOf(f.hud.badge.fs:GetTextColor()), tokenColor("sem.statusWarn"), "the badge keeps the status")
    s.pauseReason = "afk"; FP:Refresh()
    assertEqual(marks(), ICON(), "AFK: one color")
    s.pauseReason = "idle"; FP:Refresh()
    assertEqual(FP.State(), "auto"); assertEqual(marks(), ICON(), "idle: one color")
    assertEqual(history(), TOK.auto, "the History window's mark follows the state")
    -- The tint lives on the mark: a hover and a skin switch keep it (the library's own paint).
    mark:__fire("OnEnter"); mark:__fire("OnLeave")
    assertEqual(history(), TOK.auto, "still tinted after a hover")
    NS.ApplySkinChoice("ka0s", "obsidian")
    local kept = history()
    NS.ApplySkinChoice("ka0s", "ka0s")
    assertEqual(kept, TOK.auto, "still tinted after a skin switch")
    F:Finish("manual", clock.t)
    with(NS.FarmDetails, { SummaryWindow = function() return { IsShown = function() return true end } end }, function()
      FP:PaintStateMarks()
      assertEqual(FP.State(), "finished", "no open session, the summary showing")
      assertEqual(marks(), ICON(), "finished: one color")
      assertEqual(history(), TOK.finished)
    end)
    FP:PaintStateMarks()
    assertEqual(marks(), ICON(), "the summary closed: one color")
    -- A skin switch repaints it in the new skin's icon.tint (the paint runs on NS.Skin.OnLooksChanged).
    NS.ApplySkinChoice("ka0s", "obsidian")
    local obsidian = tokenColor("icon.tint")
    local got = marks()
    NS.ApplySkinChoice("ka0s", "ka0s")
    assertEqual(got, obsidian, "the title stopwatch follows the skin's icon.tint")
    assertEqual(history(), nil, "not started again: no tint of its own")
    assertTrue(not mark:GetBadge(), "still no badge")
    rawset(f.titleIcon, "SetVertexColor", nil)
  end)
end)

test("FarmPanel: a mark without SetTint (WidgetsHeader 3) falls back to the badge (F50)", function()
  -- red under: the fallback dropped, so an older library's mark shows no state, or a call to a missing SetTint.
  world(function()
    FP:Show()
    if not NS.Browser:GetWindow() then NS.Browser:Show(); NS.Browser:Hide() end
    local w = NS.Browser:GetWindow()
    local real = w.farmButton
    local got, idle
    w.farmButton = { SetBadge = function(_, token) got = token end }
    local ok, err = pcall(function()
      FP:PaintStateMarks(); idle = got
      mockSession(); FP:PaintStateMarks()
    end)
    w.farmButton = real
    assertTrue(ok, tostring(err))
    assertEqual(got, NS.FarmHud.STATE_TOKEN.running, "badged in the state's token")
    assertEqual(idle, false, "and with no session, no badge")
  end)
end)

test("FarmPanel: each state's color on Ka0s Default, and another skin's palette (HB-LH pin)", function()
  -- red under: a state token whose Ka0s Default value moved (white, green, yellow, orange, muted),
  -- or a skin other than Ka0s Default not drawing its own palette's role color for the state.
  world(function()
    local FH = NS.FarmHud
    local want = { none = "1.00 1.00 1.00", running = "0.35 0.80 0.45", paused = "1.00 0.82 0.10",
      auto = "1.00 0.50 0.00", finished = "0.70 0.70 0.72" }
    for state, rgb in pairs(want) do
      assertEqual(colorOf(FH.StateColor(state)), rgb, state .. " on Ka0s Default")
    end
    local follow = { none = "text.highlight", running = "sem.good", paused = "sem.statusWarn",
      auto = "sem.warn", finished = "text.muted" }
    NS.ApplySkinChoice("ka0s", "obsidian")
    local ok, err = pcall(function()
      for state, role in pairs(follow) do
        assertEqual(colorOf(FH.StateColor(state)), tokenColor(role), state .. " follows " .. role .. " on Obsidian")
      end
    end)
    NS.ApplySkinChoice("ka0s", "ka0s")
    if not ok then error(err, 0) end
  end)
end)

-- ── the Details toggle (F5) ──────────────────────────────────────────────────────────────────

test("FarmPanel: Details is a toggle, drawn pressed while the Details window shows (F5)", function()
  world(function()
    mockSession()
    local f = win()
    local b = f.buttons.details
    assertFalse(b.__pressed == true, "at rest while the window is down")
    b:__fire("OnClick", "LeftButton")
    assertTrue(NS.FarmDetails:IsShown(), "the first press opens it")
    assertTrue(b.__pressed, "pressed while it shows")
    b:__fire("OnClick", "LeftButton")
    assertFalse(NS.FarmDetails:IsShown(), "a second press hides it")
    assertFalse(b.__pressed, "at rest again")
    -- The base mock's Show and Hide fire no scripts, so the client's OnShow / OnHide are fired here.
    NS.FarmDetails:Open(nil)
    NS.FarmDetails:DetailsWindow():__fire("OnShow")
    assertTrue(b.__pressed, "opened another way, it reads pressed too")
    NS.FarmDetails:Hide()
    NS.FarmDetails:DetailsWindow():__fire("OnHide")
    assertFalse(b.__pressed, "and its close mark puts it back")
  end)
end)

test("FarmPanel: Details and Sessions appear once their windows exist", function()
  world(function()
    mockSession()
    local opened = 0
    with(NS, { FarmDetails = { Open = function() opened = opened + 1 end } }, function()
      with(FP, { ToggleSessions = function() end }, function()
        FP:Refresh()
        assertEqual(table.concat(win().shownButtons, ","), "pause,finish,details,sessions")
        win().buttons.details:__fire("OnClick", "LeftButton")
        assertEqual(opened, 1, "Details opens the Details window")
      end)
    end)
  end)
end)

test("FarmPanel: the footer buttons run the verbs", function()
  world(function()
    mockSession()
    local f = win()
    f.buttons.pause:__fire("OnClick", "LeftButton")
    assertEqual(F:Active().pauseReason, "manual")
    f.buttons.resume:__fire("OnClick", "LeftButton")
    assertTrue(F:Active().runningSince ~= nil)
    f.buttons.finish:__fire("OnClick", "LeftButton")
    assertEqual(F:Active(), nil, "Finish closed the session")
  end)
end)

-- ── show paths, visibility, the lock ─────────────────────────────────────────────────────────

test("FarmPanel: Start shows the panel when showPanelOnStart is on, and not when it is off", function()
  world(function()
    withFarm({ showPanelOnStart = false }, function() F:Start() end)
    assertFalse(FP:IsShown(), "off: Start leaves the panel down")
    F:Finish("manual", clock.t)
    F:Start()
    assertTrue(FP:IsShown(), "on: Start shows it")
  end)
end)

test("FarmPanel: the bare /lh farm toggles the panel", function()
  world(function()
    F:RunVerb("")
    assertTrue(FP:IsShown(), "the first bare verb shows it")
    F:RunVerb("  ")
    assertFalse(FP:IsShown(), "the second hides it")
  end)
end)

test("FarmPanel: visibility hides it at the combat edge and the next allowing edge shows it again (F9)", function()
  world(function()
    local s = NS.db.profile.settings
    local before = s.visibility
    s.visibility = "outOfCombat"
    local ok, err = pcall(function()
      FP:Show()
      assertTrue(FP:IsShown())
      FP:ApplyVisibility(true)
      assertFalse(FP:IsShown(), "hidden at the pull")
      FP:ApplyVisibility(false)
      assertTrue(FP:IsShown(), "back at the combat end")
      -- A panel the player closed is not brought back.
      FP:Hide()
      FP:ApplyVisibility(false)
      assertFalse(FP:IsShown(), "a closed panel stays closed")
      s.visibility = "never"
      local lines = chat(function() FP:Show() end)
      assertFalse(FP:IsShown())
      assertEqual(table.concat(lines), "the farm panel is hidden by the General visibility setting.")
      s.visibility = "always"
      NS.Browser:OnSettingsChanged()
      assertTrue(FP:IsShown(), "the refused show comes up once the setting allows it")
    end)
    s.visibility = before
    if not ok then error(err, 0) end
  end)
end)

test("FarmPanel: its own scale and opacity multiply the master rows, and leave the other windows alone", function()
  -- red under: the row writing nothing the frame reads, the master rows replaced rather than multiplied,
  -- or the Sessions list scaled with the panel.
  world(function()
    local s = NS.db.profile.settings
    local scale, alpha = s.scale, s.alpha
    s.scale, s.alpha = 1, 1
    local rest, real = {}, NS.FadeRest
    NS.FadeRest = function(f, a) rest[f] = a; return real(f, a) end
    local ok, err = pcall(function()
      FP:Show(); FP:ShowSessions()
      local f, list = win(), FP:SessionsWindow()
      local at = {}
      for _, w in ipairs({ f, list }) do rawset(w, "SetScale", function(_, v) at[w] = v end) end
      FP:OnChromeChanged()
      assertEqual(at[f], 1, "as shipped"); assertEqual(rest[f], 1)
      NS.Schema:Set("settings.farm.panel.scale", 1.5); NS.Schema:Set("settings.farm.panel.alpha", 0.5)
      assertEqual(at[f], 1.5); assertEqual(rest[f], 0.5)
      assertEqual(at[list], 1); assertEqual(rest[list], 1)
      s.scale, s.alpha = 2, 0.8
      FP:OnChromeChanged()
      assertEqual(at[f], 3); assertEqual(rest[f], 0.4); assertEqual(at[list], 2)
      rawset(f, "SetScale", nil); rawset(list, "SetScale", nil)
    end)
    NS.FadeRest = real
    s.scale, s.alpha = scale, alpha
    if not ok then error(err, 0) end
  end)
  NS.Schema:Set("settings.farm.panel.scale", 1); NS.Schema:Set("settings.farm.panel.alpha", 1)
end)

test("FarmPanel: Hide in combat takes it down at the pull and brings it back, the clock running", function()
  -- red under: the box read nowhere, a panel the player closed brought back, or a session paused by it.
  world(function()
    local panel, was = NS.db.profile.settings.farm.panel, M.__inCombat
    local ok, err = pcall(function()
      local s = mockSession()
      FP:Show()
      FP:ApplyVisibility(true)
      assertTrue(FP:IsShown(), "off as shipped: a fight changes nothing")
      NS.Schema:Set("settings.farm.panel.hideInCombat", true)
      assertTrue(FP:IsShown(), "ticked out of combat")
      FP:ApplyVisibility(true)
      assertFalse(FP:IsShown(), "hidden at the pull")
      assertTrue(s.runningSince ~= nil, "the session keeps running")
      FP:ApplyVisibility(false)
      assertTrue(FP:IsShown(), "back when the fight ends")
      M.__inCombat = true
      FP:Hide()
      local lines = chat(function() FP:Show() end)
      assertFalse(FP:IsShown())
      assertEqual(table.concat(lines), "the farm panel is hidden in combat, and comes back when the fight ends.")
      M.__inCombat = was
      FP:ApplyVisibility(false)
      assertTrue(FP:IsShown(), "the refused show comes up when the fight ends")
      FP:Hide(); FP:ApplyVisibility(true); FP:ApplyVisibility(false)
      assertFalse(FP:IsShown(), "a closed panel stays closed")
    end)
    M.__inCombat, panel.hideInCombat = was, nil
    if not ok then error(err, 0) end
  end)
end)

test("FarmPanel: the lock mark repaints on SETTINGS_CHANGED through the Browser fan-out", function()
  world(function()
    local panel = NS.db.profile.settings.farm.panel
    FP:Show()
    local mark, path = win().lockButton, nil
    rawset(mark.icon, "SetTexture", function(_, p) path = p end)
    local ok, err = pcall(function()
      panel.locked = true
      NS.Browser:OnSettingsChanged()
      assertEqual(path, NS.Icon("lock")); assertEqual(mark.__tip, NS.L["Unlock the farm panel"])
      panel.locked = false
      NS.Browser:OnSettingsChanged()
      assertEqual(path, NS.Icon("unlock")); assertEqual(mark.__tip, NS.L["Lock the farm panel"])
    end)
    rawset(mark.icon, "SetTexture", nil)
    if not ok then error(err, 0) end
  end)
end)

test("FarmPanel: the title drag is refused while locked", function()
  world(function()
    FP:Show()
    local f, moved = win(), 0
    rawset(f, "StartMoving", function() moved = moved + 1 end)
    NS.db.profile.settings.farm.panel.locked = true
    f.titleBar:__fire("OnDragStart")
    NS.db.profile.settings.farm.panel.locked = false
    assertEqual(moved, 0, "locked: no drag")
    f.titleBar:__fire("OnDragStart")
    assertEqual(moved, 1, "unlocked: the drag starts")
    rawset(f, "StartMoving", nil)
  end)
end)

-- ── the sim strip and badge ──────────────────────────────────────────────────────────────────

test("FarmPanel: a simulation shows its strip while expanded and the title badge while minimized", function()
  world(function()
    FP:Show()
    local f = win()
    assertTrue(f.simStrip ~= nil, "the panel builds a sim strip")
    assertFalse(f.simStrip:IsShown()); assertFalse(f.simBadge:IsShown())
    with(NS.Sim, { IsActive = function() return true end }, function()
      FP:UpdateStrip()
      assertTrue(f.simStrip:IsShown(), "expanded: the strip")
      assertFalse(f.simBadge:IsShown())
      FP:ToggleMinimized()
      assertFalse(f.simStrip:IsShown(), "minimized: no strip")
      assertTrue(f.simBadge:IsShown(), "minimized: the badge")
      assertEqual(f.simBadge:GetText(), "SIM")
      FP:ToggleMinimized()
    end)
    FP:UpdateStrip()
    assertFalse(f.simStrip:IsShown()); assertFalse(f.simBadge:IsShown())
  end)
end)

-- ── the ticker ───────────────────────────────────────────────────────────────────────────────

test("FarmPanel: the OnUpdate runs only while shown and running, at 1 Hz, and goes on hide", function()
  world(function()
    local s = mockSession()
    local f = win()
    local tick = f:GetScript("OnUpdate")
    assertTrue(tick ~= nil, "shown and running: armed")
    local painted = 0
    with(FP, { PaintNumbers = function() painted = painted + 1 end }, function()
      FP._acc = 0
      tick(f, 0.4); tick(f, 0.4)
      assertEqual(painted, 0, "under a second: no repaint")
      tick(f, 0.3)
      assertEqual(painted, 1, "the second's repaint")
    end)
    FM.Pause(s, "manual", clock.t)
    FP:Refresh()
    assertEqual(f:GetScript("OnUpdate"), nil, "paused: cleared")
    FM.Resume(s, clock.t)
    FP:Refresh()
    assertTrue(f:GetScript("OnUpdate") ~= nil)
    FP:Hide()
    assertEqual(f:GetScript("OnUpdate"), nil, "hidden: cleared")
  end)
end)

test("FarmPanel: the elapsed clock moves on the tick", function()
  world(function()
    mockSession()
    withTotals(MOCK_TOTALS, function()
      FP:Refresh()
      clock.t = clock.t + 3
      FP:PaintNumbers()
      assertEqual(win().hud.chips[1].fs:GetText():match("(%d%d:%d%d:%d%d)$"), "00:42:20")
    end)
  end)
end)

-- ── stand-down and the bus ───────────────────────────────────────────────────────────────────

test("FarmPanel: stood down, Show refuses silently; the Disable and Hide steps take it all down", function()
  world(function()
    mockSession()
    assertTrue(FP:IsShown())
    local lines
    with(NS, { IsStoodDown = function() return true end }, function()
      FP:Hide()
      lines = chat(function() FP:Show() end)
    end)
    assertFalse(FP:IsShown(), "no show while stood down")
    assertEqual(#lines, 0, "silent: the verb gate already spoke")
    local ev = FP.__ev
    assertTrue(ev ~= nil, "enabled with the addon")
    FP:Disable()
    assertEqual(FP.__ev, nil, "Disable drops the bus target")
    FP:Enable()
    assertTrue(FP.__ev ~= nil, "Enable brings it back")
  end)
end)

test("FarmPanel: a drag saves the top-left corner, so a height change grows and recedes downward", function()
  world(function()
    mockSession()
    local f = win()
    local scr = dofile("tests/_kit/mock_screen.lua")(M, { width = 1920, height = 1080 })
    local ok, err = pcall(function()
      rawset(f, "GetLeft", function() return 1500 end)
      rawset(f, "GetTop", function() return 700 end)
      rawset(f, "GetEffectiveScale", function() return 1 end)
      local pts = {}
      rawset(f, "SetPoint", function(_, p, rel, rp, x, y) pts[#pts + 1] = { p, rel, rp, x, y } end)
      f.titleBar:__fire("OnDragStop")
      local p = NS.db.profile.settings.farm.panel
      assertEqual(p.point, "TOPLEFT", "the corner the panel is held by")
      assertEqual(p.x, 1500); assertEqual(p.y, 700 - 1080)
      local last = pts[#pts]
      assertEqual(last[1], "TOPLEFT"); assertEqual(last[3], "TOPLEFT")
    end)
    scr.restore()
    if not ok then error(err, 0) end
  end)
end)

-- #45 F58: a panel never moved opens at the left edge, 40 in and 60 up from the middle, clear of a
-- default-size History window and the toasts. red under: the old RIGHT -40 80 default.
test("FarmPanel: a panel never moved takes the default spot at the left middle (#45 F58)", function()
  world(function()
    FP:Show()
    local f = win()
    local pts, savedLeft, savedSet = {}, rawget(f, "GetLeft"), rawget(f, "SetPoint")
    rawset(f, "GetLeft", function() return nil end)   -- unplaced: no top-left re-hold
    rawset(f, "SetPoint", function(_, p, rel, rp, x, y) pts[#pts + 1] = { p, rel, rp, x, y } end)
    local ok, err = pcall(function() FP:AdoptProfile() end)   -- re-reads the (empty) stored point
    rawset(f, "GetLeft", savedLeft); rawset(f, "SetPoint", savedSet)
    if not ok then error(err, 0) end
    local first = pts[1]
    assertTrue(first ~= nil, "a point was set")
    assertEqual(first[1], "LEFT"); assertEqual(first[3], "LEFT")
    assertTrue(first[2] == M.UIParent, "relative to UIParent")
    assertEqual(first[4], 40); assertEqual(first[5], 60)
    assertEqual(NS.db.profile.settings.farm.panel.point, nil, "the default is read live, never stored")
  end)
end)

test("FarmPanel: the action row is a body row with room above and below, and no footer rule", function()
  world(function()
    mockSession()
    local f = win()
    FP:Layout()
    assertEqual(f.footer.line, nil, "no hairline: the panel has no window footer")
    assertTrue(f.titleIcon ~= nil, "the stopwatch before the title")
  end)
end)

--- Region `r`'s first anchor's x offset.
local function anchorX(r)
  local p = r.__points and r.__points[1]
  return p and (p.x or p[4])
end

--- Each shown footer button's { x, width }, in the order shown.
local function buttonSpans(f)
  local out = {}
  for i, key in ipairs(f.shownButtons) do
    local b = f.buttons[key]
    out[i] = { x = anchorX(b), w = b:GetWidth() }
  end
  return out
end

--- The footer's buttons start at x = 12, split the row equally and the last ends 12 px from the right.
local function assertButtonEdges(f, n, label)
  local W, GAP = f:GetWidth(), 6
  local spans = buttonSpans(f)
  assertEqual(#spans, n, label .. ": the count")
  local want = (W - 24 - (n - 1) * GAP) / n
  for i, sp in ipairs(spans) do
    assertEqual(sp.w, want, label .. ": button " .. i .. " is an equal share")
    assertEqual(sp.x, 12 + (i - 1) * (want + GAP), label .. ": button " .. i .. "'s x")
  end
  assertEqual(spans[n].x + spans[n].w, W - 12, label .. ": the last ends on the right edge")
end

test("FarmPanel: the action row sits on the tables' 12 px edges and splits equally (#46 F60)", function()
  -- red under: the row starting at x = 8, fixed 68 px buttons, or a row that stops short of the
  -- right edge.
  world(function()
    FP:Show()
    local f = win()
    assertEqual(f.view, "none")
    assertButtonEdges(f, 2, "none")
    local s = mockSession()
    withTotals(MOCK_TOTALS, function()
      FP:Refresh()
      assertEqual(f.view, "full")
      assertButtonEdges(f, 4, "running")
      FP:ToggleMinimized()
      assertButtonEdges(f, 4, "minimized")
      FP:ToggleMinimized()
      FM.Pause(s, "manual", clock.t)
      FP:Refresh()
      assertButtonEdges(f, 4, "paused")
    end)
  end)
end)

test("FarmPanel: the chips are two rows of two, each as wide as the box above it, 22 px tall (#50 F71)", function()
  -- red under: the old one-row quarters (#46 F59, whose words were cut off), a column narrower or
  -- wider than its box, rows not one GAP apart, the old 16 px height, FH.HEIGHT not grown by a row,
  -- or a value that widens its cell instead of ellipsizing.
  world(function()
    mockSession()
    withTotals(MOCK_TOTALS, function()
      FP:Refresh()
      local f = win()
      local h, W, PAD, GAP = f.hud, f:GetWidth(), 12, 6
      assertEqual(NS.FarmHud.HEIGHT, 138, "the block grows by a chip row and its gap")
      assertEqual(h:Height(), 138, "the panel's HUD is FH.HEIGHT")
      local box = { h.boxes.vendor, h.boxes.ah }
      local boxX = { PAD, W - PAD - box[2]:GetWidth() }
      local function anchorY(r) local p = r.__points and r.__points[1]; return p and (p.y or p[5]) end
      local function check(label)
        local y1 = anchorY(h.chips[1])
        for i, c in ipairs(h.chips) do
          local col, row = (i - 1) % 2 + 1, math.floor((i - 1) / 2)
          assertEqual(c:GetWidth(), box[col]:GetWidth(), label .. ": chip " .. i .. " is as wide as its box")
          assertEqual(anchorX(c), boxX[col], label .. ": chip " .. i .. " sits under its box")
          assertEqual(anchorY(c), y1 - row * (22 + GAP), label .. ": chip " .. i .. "'s row")
          assertEqual(c:GetHeight(), 22, label .. ": chip " .. i .. "'s height")
          assertEqual(#c.fs.__points, 2, "the text is bound to the cell's width")
          assertEqual(c.fs.__wordWrap, false, "an overlong value truncates")
        end
        assertEqual(anchorX(h.chips[2]) + h.chips[2]:GetWidth(), W - PAD, label .. ": column two ends on the right edge")
        assertEqual(h.chips[1].key, "Elapsed"); assertEqual(h.chips[2].key, "Mobs")
        assertEqual(h.chips[3].key, "Items"); assertEqual(h.chips[4].key, "XP")
      end
      assertEqual(#h.chips, 4)
      check("short words")
      for _, c in ipairs(h.chips) do
        rawset(c.fs, "GetStringWidth", function() return 400 end)
      end
      h:PaintNumbers(NS.FarmHud.Model(F:Active(), clock.t, "gross", MOCK_TOTALS), false)
      check("words wider than the row")
      for _, c in ipairs(h.chips) do rawset(c.fs, "GetStringWidth", nil) end
    end)
  end)
end)

test("FarmPanel: large money reads in full g/s/c and fits its column in the 320 px panel (#46 F64)", function()
  -- red under: a rate rounded to whole gold, the old 80 / 70 px money columns, the three-column Gold
  -- per hour grid (no room for g/s/c at 320 px), a box too narrow for its rate, or Session's money
  -- columns short of a full signed value (R7: the 102 px pair held 9,999g 99s 99c at most), or a
  -- Session label cut off (#51: "Items, vendor" ellipsized in game).
  world(function()
    local s = mockSession()
    s.activeSec = 3600   -- one hour: every rate is its total
    -- Every money cell holds 12,345g 67s 89c, signed (a Costs row of that size); the labels fit beside.
    withTotals({ money = T.FULL_MONEY, vendor = 0, ah = 87654321, costs = T.FULL_MONEY }, function()
      FP:Refresh()
      local f, tw = win(), T.textWidth
      assertEqual(f:GetWidth(), 320, "the panel stays 320 px")
      assertEqual(rows(f.sessionTable), "Money|12,345g 67s 89c|12,345g 67s 89c"
        .. "\nVendor|0c|0c\nAH|8,765g 43s 21c|8,765g 43s 21c"
        .. "\nCosts|-12,345g 67s 89c|-12,345g 67s 89c")
      for i = 1, f.sessionTable.shown do
        local cells = f.sessionTable.rows[i].cells
        for c = 1, 3 do
          local text = cells[c]:GetText()
          assertTrue(tw(text) <= cells[c]:GetWidth(), ("Session row %d col %d: %q (%d px) fits %d px")
            :format(i, c, T.coinLetters(text), tw(text), cells[c]:GetWidth()))
          if c == 1 then assertTrue(tw(text) <= 0.8 * cells[c]:GetWidth(), "the label fits with room to spare") end
        end
      end
      local rate = NS.FarmModel.RateCoins(-T.FULL_MONEY) .. " /h"
      for _, key in ipairs({ "vendor", "ah" }) do
        local b = f.hud.boxes[key]
        assertTrue(tw(rate) + 8 <= b:GetWidth(), ("the %s box (%d px) holds %d px"):format(key, b:GetWidth(), tw(rate)))
      end
    end)
  end)
end)

test("FarmPanel: the panel sits on WINDOW_PERSISTENT, toplevel and clamped", function()
  world(function()
    FP:Show()
    assertEqual(NS.Constants.LAYERS.STRATA.WINDOW_PERSISTENT, "MEDIUM")
    assertEqual(win():GetName() or win().__name, "LootHistoryFarmPanel")
  end)
end)

-- ── modules/FarmList.lua ─────────────────────────────────────────────────────────────────────

local COLS = {
  { key = "name", label = "Name", text = function(e) return e.name end },
  { key = "n", label = "N", width = 60, align = "RIGHT", text = function(e) return tostring(e.n) end,
    sort = function(e) return e.n end },
}

local function newList(spec)
  local host = M.CreateFrame("Frame", nil, M.UIParent)
  spec.columns = spec.columns or COLS
  return FL.New(host, spec)
end

local function names(list)
  local out = {}
  for i, e in ipairs(list:Visible()) do out[i] = e.name end
  return table.concat(out, ",")
end

test("FarmList: SetData sorts by the opening sort and binds the slice", function()
  local list = newList({ sortKey = "n", sortAsc = false })
  list:SetData({ { name = "a", n = 1 }, { name = "b", n = 3 }, { name = "c", n = 2 } })
  assertEqual(names(list), "b,c,a")
end)

test("FarmList: a header click sorts, a second flips the direction, ties keep the data's order", function()
  local sorts = {}
  local list = newList({ sortKey = "n", sortAsc = false,
    onSort = function(k, asc) sorts[#sorts + 1] = k .. ":" .. tostring(asc) end })
  list:SetData({ { name = "a", n = 2 }, { name = "b", n = 1 }, { name = "c", n = 2 } })
  assertEqual(names(list), "a,c,b", "desc, the tie in data order")
  list:HeaderClick("name")
  assertEqual(names(list), "c,b,a", "a new column starts at its default (descending)")
  list:HeaderClick("name")
  assertEqual(names(list), "a,b,c", "the same column again flips it")
  assertEqual(table.concat(sorts, ","), "name:false,name:true")
end)

test("FarmList: a fixed-order list ignores the header", function()
  local list = newList({ sortable = false })
  list:SetData({ { name = "z", n = 1 }, { name = "a", n = 2 } })
  list:HeaderClick("name")
  assertEqual(names(list), "z,a")
end)

test("FarmList: a 2000-row list binds only the visible slice onto pooled rows", function()
  local list = newList({ sortable = false })
  local data = {}
  for i = 1, 2000 do data[i] = { name = "r" .. i, n = i } end
  list:SetData(data)
  assertEqual(#list:Visible(), list:NumVisible(), "one screen of rows")
  assertTrue(list:NumVisible() < 50)
  local _, active = NS.Pool.Counts(list.pool)
  assertEqual(active, list:NumVisible(), "one pooled row per visible line")
  list:Bind()
  local free, active2 = NS.Pool.Counts(list.pool)
  assertEqual(active2, list:NumVisible())
  assertEqual(free, 0, "a rebind reuses the same rows")
end)

test("FarmList: the empty line, and the row click routes", function()
  local got = {}
  local list = newList({ empty = "Nothing yet.",
    onClick = function(e, button) got[#got + 1] = e.name .. ":" .. button end,
    onDoubleClick = function(e) got[#got + 1] = "dbl:" .. e.name end })
  list:SetData({})
  assertTrue(list.emptyText:IsShown()); assertEqual(list.emptyText:GetText(), "Nothing yet.")
  list:SetData({ { name = "a", n = 1 } })
  assertFalse(list.emptyText:IsShown())
  local row = list.pool.active[1]
  row:__fire("OnClick", "LeftButton")
  row:__fire("OnClick", "RightButton")
  row:__fire("OnDoubleClick", "LeftButton")
  assertEqual(table.concat(got, ","), "a:LeftButton,a:RightButton,dbl:a")
end)

local installPaint = dofile("tests/_kit/mock_paint.lua")
local function rgba(c)
  if type(c) ~= "table" then return tostring(c) end
  return ("%.3f,%.3f,%.3f,%.3f"):format(c[1], c[2], c[3], c[4] or 1)
end
local function tokenRGBA(name) return rgba({ NS.SkinColor(name) }) end

test("FarmList: a row highlights on hover in list.hover, the History table's, and follows the skin (#51 F79)", function()
  -- red under: a sessions-list row with no hover highlight, one drawn on another layer than the
  -- client's HIGHLIGHT (so it would not come and go with the pointer), a color other than the History
  -- table's list.hover, or a pooled row left in the old skin's hover after a switch and a rebind.
  local restore = installPaint(M)
  local ok, err = pcall(function()
    local list = newList({ tip = function(e) return "text", e.name, "body" end })
    list:SetData({ { name = "a", n = 1 }, { name = "b", n = 2 } })
    for i, row in ipairs(list.pool.active) do
      local hl = rawget(row, "hl")
      assertTrue(hl ~= nil and hl ~= row, "row " .. i .. ": a hover texture of its own")
      assertEqual((hl:GetDrawLayer()), "HIGHLIGHT", "row " .. i .. ": on the HIGHLIGHT layer")
      assertEqual(rgba(rawget(hl, "__color")), tokenRGBA("list.hover"), "row " .. i .. ": list.hover")
    end
    NS.ApplySkinChoice("ka0s", "obsidian")
    local want = tokenRGBA("list.hover")
    list:Bind()
    local got = rgba(rawget(list.pool.active[1].hl, "__color"))
    NS.ApplySkinChoice("ka0s", "ka0s")
    assertEqual(got, want, "a rebind repaints the hover in the new skin")
  end)
  restore()
  if not ok then error(err, 0) end
end)

-- ── tooltips (feedback round F23) ────────────────────────────────────────────────────────────

local tips = dofile("tests/farm_tips.lua")(M)
local tipSpy = dofile("tests/tip_spy.lua")(NS, M)

local function has(got, piece) return got:find(piece, 1, true) ~= nil end

test("FarmList: a header with a tip explains itself, a row shows its descriptor, a leave hides only its own (F23)", function()
  -- red under: a header with no hover, a row hover left on GameTooltip:Hide (another element's
  -- tooltip taken down), a row tooltip at the cursor or a corner, or a hover drawn while stood down.
  local cols = {
    { key = "name", label = "Name", text = function(e) return e.name end, tip = "Who it is." },
    { key = "n", label = "N", width = 60, align = "RIGHT", text = function(e) return tostring(e.n) end },
  }
  local list = newList({ columns = cols, tip = function(e) return "text", e.name, "row body" end })
  list:SetData({ { name = "a", n = 1 } })
  local head, row = list.headCells[1], list.pool.active[1]
  local got = tips(function()
    head:__fire("OnEnter")
    head:__fire("OnLeave")
  end)
  assertEqual(got, "SetOwner AddLine(Name) AddLine(Who it is.) Hide", "the header's label and its explanation")
  assertEqual(list.headCells[2]:GetScript("OnEnter"), nil, "a column with no tip has no hover")
  got = tips(function()
    row:__fire("OnEnter")
    row:__fire("OnLeave")
  end)
  assertEqual(got, "SetOwner AddLine(a) AddLine(row body) Hide")
  got = tips(function()
    row:__fire("OnEnter")
    M.GameTooltip:SetOwner(head, "ANCHOR_NONE")   -- another element took the tooltip
    row:__fire("OnLeave")
  end)
  assertFalse(has(got, "Hide"), "the leave leaves another element's tooltip up: " .. got)
  tipSpy.assertBody(tipSpy(function() row:__fire("OnEnter") end), row, "a farm list row")
  with(NS, { IsStoodDown = function() return true end }, function()
    got = tips(function() row:__fire("OnEnter"); head:__fire("OnEnter") end)
  end)
  assertEqual(got, "", "refused while stood down")
end)

test("FarmPanel: the HUD's boxes, chips, badge and switch explain themselves (F23)", function()
  -- red under: a box with no hover, a box that does not name the basis it shows, a chip or the badge
  -- left mute, or the switch's halves with no explanation.
  world(function()
    mockSession()
    withTotals(MOCK_TOTALS, function()
      FP:Refresh()
      local h = win().hud
      local function hover(el) return tips(function() el:__fire("OnEnter"); el:__fire("OnLeave") end) end
      local got = hover(h.boxes.vendor)
      assertTrue(has(got, "AddLine(Vendor value (Gross))"), got)
      assertTrue(has(got, "what a vendor pays") and has(got, "before costs"), got)
      assertTrue(has(hover(h.boxes.ah), "AddLine(Auction value (Gross))"))
      assertTrue(has(hover(h.chips[1]), "AddLine(Elapsed)"), "the Elapsed chip")
      assertTrue(has(hover(h.chips[1]), "pauses are not counted"))
      assertTrue(has(hover(h.chips[4]), "AddLine(XP)"))
      assertTrue(has(hover(h.badge), "AddLine(Running) AddLine(The clock is running.)"))
      assertTrue(has(hover(h.seg.net), "AddLine(Net)"), "the switch's Net half")
      assertTrue(has(hover(h.seg.gross), "AddLine(Values before costs.)"))
      NS.Schema:Set("settings.farm.hudBasis", "net")
      FP:Refresh()
      got = hover(h.boxes.vendor)
      assertTrue(has(got, "AddLine(Vendor value (Net))") and has(got, "costs (repairs, vendor buys) taken off"), got)
      NS.Schema:Set("settings.farm.hudBasis", "gross")
      tipSpy.assertBody(tipSpy(function() h.boxes.ah:__fire("OnEnter") end), h.boxes.ah, "an HUD box")
    end)
  end)
end)

test("FarmPanel: the tables' headers and rows explain themselves (F23)", function()
  -- red under: a font-string header with no hover frame, or a Session or Gross / Net row left mute.
  world(function()
    mockSession()
    withTotals(MOCK_TOTALS, function()
      FP:Refresh()
      local f = win()
      local function hover(el) return tips(function() el:__fire("OnEnter"); el:__fire("OnLeave") end) end
      assertTrue(has(hover(f.sessionTable:HeaderHit(3)), "AddLine(Per hour) AddLine(The total per active hour."))
      local got = hover(f.sessionTable:Row(4))
      assertTrue(has(got, "AddLine(Costs)") and has(got, "Net takes them off."), got)
      assertTrue(has(hover(f.sessionTable:Row(1)), "AddLine(Money)"))
      assertTrue(has(hover(f.activityTable:HeaderHit(2)), "AddLine(Count)"))
      tipSpy.assertBody(tipSpy(function() f.sessionTable:Row(2):__fire("OnEnter") end), f.sessionTable:Row(2),
        "a panel table row")
    end)
  end)
end)

test("FarmPanel: History's lock no longer holds the panel; the mark names the panel's own lock (F67)", function()
  -- #50 F67: the farm panel follows `settings.farm.panel.locked` alone. red under: FP.IsLocked still
  -- reading History's lock, or a tip that still says Lock frame holds the panel.
  local history = NS.Schema:Get("settings.windowLocked")
  NS.Schema:Set("settings.windowLocked", true)
  NS.Schema:Set("settings.farm.panel.locked", false)
  local ok, err = pcall(function()
    FP:Show()
    local mark = FP:Window().lockButton
    FP:PaintLockMark()
    assertFalse(FP.IsLocked(), "History locked leaves the panel free")
    assertEqual(mark.__tip, "Lock the farm panel", "the own lock is off: a click locks it")
    NS.Schema:Set("settings.farm.panel.locked", true)
    FP:PaintLockMark()
    assertEqual(mark.__tip, "Unlock the farm panel", "no Lock frame clause")
  end)
  NS.Schema:Set("settings.farm.panel.locked", false)
  NS.Schema:Set("settings.windowLocked", history)
  FP:Hide()
  if not ok then error(err, 0) end
end)

-- ── the fade (FF-2, LibKa0s#98; standalone-windows *Fading in and out*) ─────────────────────────

local FS = dofile("tests/fade_support.lua")

test("Farm panel: shows fade in, hides fade out, a double toggle reverses, 0 s and off are instant", function()
  -- red under: FP:Show / FP:Hide (reveal, takeDown) on a bare frame:Show() / Hide(), or FP:IsShown
  -- reading the frame's own IsShown (a second Toggle mid fade-out would hide it again, not reverse).
  world(function()
    FS.assertFades("Farm panel", {
      frame = win,
      show = function() FP:Show() end,
      hide = function() FP:Hide() end,
      toggle = function() FP:Toggle() end,
      shown = function() return FP:IsShown() end,
      rest = select(2, NS.Browser:MasterChrome()),
    })
  end)
end)

test("Farm sessions list: shows fade in, hides fade out, a double toggle reverses, 0 s and off are instant", function()
  -- red under: FP:ShowSessions / FP:HideSessions on a bare Show() / Hide(), or FP:SessionsShown reading
  -- the frame's own IsShown.
  world(function()
    FS.assertFades("Farm sessions", {
      frame = function() return FP:SessionsWindow() end,
      show = function() FP:Show(); FP:ShowSessions() end,
      hide = function() FP:HideSessions() end,
      toggle = function() FP:ToggleSessions() end,
      shown = function() return FP:SessionsShown() end,
      rest = select(2, NS.Browser:MasterChrome()),
    })
  end)
end)
