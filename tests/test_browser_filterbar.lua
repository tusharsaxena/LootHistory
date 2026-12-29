-- tests/test_browser_filterbar.lua — the History window's filter bar under the timeline ledger: per-tab
-- filters and holders, the one-line controls, the bar filling the window and the Character filter.
-- Moved out of tests/test_browser.lua, whose withFixture, withSettings and withGripWindow are copied below.
local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse =
  T.test, T.assertEqual, T.assertTrue, T.assertFalse

local B = NS.Browser

-- AD-92-LH (LibKa0s#92): a filter-bar button is CHROME, so B.MakeFlatButton attaches its tooltip
-- centered above the button, owned at ANCHOR_NONE. red under: the old ANCHOR_BOTTOM.
test("filter bar: a bar button's tooltip is attached above the button", function()
  local tipSpy = dofile("tests/tip_spy.lua")(NS, T.mocks)
  local b = B.MakeFlatButton(T.mocks.CreateFrame("Frame"), "Clear", 60, 20, function() end,
    { tooltip = "Clear every filter" })
  T.mocks.GameTooltip:Hide()
  tipSpy.assertChrome(tipSpy(function() b:GetScript("OnEnter")(b) end), b, "a bar button")
  b:GetScript("OnLeave")(b)
end)

-- R8-LH2: a flat button's mark and label are ONE centered group; with no mark, or the mark hidden
-- (the export modal's per-format mark), the label is plain CENTER. red under: the label always CENTER
-- with the mark pinned at LEFT +10, which touched the label on the Details window's 84 px Export.
test("flat button: the mark and its label center as one group, the label alone centered without it (R8-LH2)", function()
  local M = T.mocks
  local installPaint = dofile("tests/_kit/mock_paint.lua")
  local restore = installPaint(M)
  local ok, err = pcall(function()
    local function point(r)
      assertEqual(r:GetNumPoints(), 1, "one anchor")
      local p, rel, rp, x, y = r:GetPoint(1)
      return p, rel, rp, x or 0, y or 0
    end
    local plain = B.MakeFlatButton(M.CreateFrame("Frame"), "Clear", 60, 20, function() end)
    assertEqual(plain.icon, nil, "no mark asked, none built")
    local p, _, _, x = point(plain.text)
    assertEqual(p .. " " .. x, "CENTER 0", "no mark: the label is plain CENTER")

    local b = B.MakeFlatButton(M.CreateFrame("Frame"), "Export", 84, 22, function() end, { icon = "spreadsheet" })
    assertTrue(b.icon ~= nil and b.icon ~= b.text, "a mark of its own")
    local gap = B.FLAT_ICON_GAP
    assertTrue(gap >= 4 and gap <= 6, "a 4-6 px gap: " .. tostring(gap))
    local half = (14 + gap) / 2
    local rel, rp
    p, rel, rp, x = point(b.text)
    assertEqual(p .. " " .. rp .. " " .. x, "CENTER CENTER " .. half, "the label shifted right by half the mark and its gap")
    assertTrue(rel == b, "on the button")
    p, rel, rp, x = point(b.icon)
    assertEqual(p .. " " .. rp .. " " .. x, "RIGHT LEFT " .. -gap, "the mark hangs off the label's left")
    assertTrue(rel == b.text, "anchored to the label, so the pair moves together")
    assertEqual(b.icon:GetWidth(), 14)

    -- The export modal hides the mark for a format with none: the hook lays the label out again.
    b.icon:SetShown(false)
    assertTrue(M.__fireHooks({ target = b.icon, name = "SetShown" }, b.icon, false) >= 1, "SetShown is hooked")
    p, _, _, x = point(b.text)
    assertEqual(p .. " " .. x, "CENTER 0", "mark hidden: the label back to plain CENTER")
    b.icon:Show()
    assertTrue(M.__fireHooks({ target = b.icon, name = "Show" }, b.icon) >= 1, "Show is hooked")
    _, _, _, x = point(b.text)
    assertEqual(x, half, "mark shown again: the group again")
    b.icon:Hide()
    assertTrue(M.__fireHooks({ target = b.icon, name = "Hide" }, b.icon) >= 1, "Hide is hooked")
    _, _, _, x = point(b.text)
    assertEqual(x, 0)
  end)
  restore()
  if not ok then error(err, 0) end
end)

local function withFixture(records, fn)
  local savedTest, savedViews = NS.State.testRecords, NS.Util.DeepCopy(NS.db.profile.savedViews)
  local savedFilter, savedDd = B.activeFilter, B._dd
  NS.State.testRecords = records
  local ok, err = pcall(fn)
  NS.State.testRecords, NS.db.profile.savedViews = savedTest, savedViews
  B.activeFilter, B._dd = savedFilter, savedDd
  if not ok then error(err, 0) end
end

local function withSettings(patch, fn)
  local s = NS.db.profile.settings
  local saved = {}
  for k, v in pairs(patch) do saved[k] = s[k]; s[k] = v end
  local ok, err = pcall(fn)
  for k in pairs(patch) do s[k] = saved[k] end
  if not ok then error(err) end
end

local function withGripWindow(fn)
  withSettings({ visibility = "always", locked = false }, function()
    local s = NS.db.profile.settings
    local savedWindow = s.window
    B:Show()
    local f = B:GetWindow()
    local gw, gh = f:GetWidth(), f:GetHeight()
    local ok, err = pcall(fn, f)
    f:SetSize(gw, gh)
    s.window = savedWindow
    B:Hide()
    if not ok then error(err, 0) end
  end)
end

-- ── timeline ledger P3: date options, per-tab filters, holders, the remembered pick ────────────
-- Every case that opens the window does it under visibility "always" (withSettings) and leaves
-- History selected; savedView and global.holdings are parked and put back.

test("Browser: date options offer 90 days and 1 year after 30 days", function()
  local vals = {}
  for _, o in ipairs(NS.Browser._dateOptions) do vals[#vals + 1] = o.value end
  assertEqual(table.concat(vals, ","), "all,today,7d,30d,90d,1y")
end)

test("Browser: _filterHonored - no set honors everything, a set honors only its keys", function()
  local f = NS.Browser._filterHonored
  assertTrue(f(nil, "bound")); assertTrue(f({}, "bound"))
  assertTrue(f({ filters = { date = true } }, "date"))
  assertFalse(f({ filters = { date = true } }, "bound"))
  assertFalse(f({ filters = { date = true } }, "search"))
end)

test("Browser: a tab grays the controls it does not honor, and History restores them", function()
  NS.Browser:RegisterTab{ name = "ZGray", order = 98, filters = { date = true }, build = function() end }
  local ok, err = pcall(withSettings, { visibility = "always" }, function()
    NS.Browser:Show()
    NS.Browser:SelectTab("ZGray")
    local dd = NS.Browser._dd
    assertTrue(dd.date:IsEnabled())
    assertFalse(dd.bound:IsEnabled()); assertFalse(dd.char:IsEnabled()); assertFalse(dd.group:IsEnabled())
    assertFalse(NS.Browser._search:IsEnabled()); assertFalse(NS.Browser._exportBtn:IsEnabled())
    assertTrue(dd.bound:IsShown(), "grayed, never hidden: the bar does not reflow between tabs")
    NS.Browser:SelectTab("History")
    assertTrue(dd.bound:IsEnabled()); assertTrue(NS.Browser._search:IsEnabled())
    assertTrue(NS.Browser._exportBtn:IsEnabled())
  end)
  NS.Browser:SelectTab("History")
  NS.Browser:_UnregisterTabForTest("ZGray")
  NS.Browser:Hide()
  if not ok then error(err, 0) end
end)

test("Browser: the Holdings tab grays Date, Source, Bound and Zone, and keeps Group live", function()
  local ok, err = pcall(withSettings, { visibility = "always" }, function()
    NS.Browser:Show(); NS.Browser:SelectTab("Holdings")
    local dd = NS.Browser._dd
    for _, k in ipairs({ "date", "source", "bound", "zone", "dir" }) do
      assertFalse(dd[k]:IsEnabled(), k .. " is not a Holdings filter")
    end
    for _, k in ipairs({ "quality", "type", "subtype", "char", "group" }) do
      assertTrue(dd[k]:IsEnabled(), k .. " is a Holdings filter")
    end
  end)
  NS.Browser:SelectTab("History")
  NS.Browser:Hide()
  if not ok then error(err, 0) end
end)

test("Browser: a holders tab lists holders, with the warband as Warband", function()
  local savedHoldings = NS.db.global.holdings
  NS.db.global.holdings = {}
  local ok, err = pcall(function()
    local W = NS.Constants.WARBAND_HOLDER
    NS.Holdings:ApplyMoney(W, 5, 1)
    NS.Holdings:ApplyMoney("Alt-Realm", 5, 1)
    local labels = {}
    for _, o in ipairs(NS.Browser._options.char("holders")) do labels[o.value] = o.label end
    assertTrue(labels[W] ~= nil and labels[W]:find(NS.Constants.ACCOUNT.holder, 1, true) ~= nil)
    assertTrue(labels["Alt-Realm"] ~= nil)
    assertTrue(labels["current"] ~= nil, "the Current preset stays")
  end)
  NS.db.global.holdings = savedHoldings
  if not ok then error(err, 0) end
end)

test("Browser: a holder picked on Holdings stays on Holdings; History keeps its own Character scope", function()
  -- One Character control, two option sources. The warband is a holder and never a history row, so
  -- carried to History it would filter every row out under a raw-key label. Since P11 each tab keeps
  -- its own Character scope, so the pick never reaches History at all.
  local g = NS.db.global
  local savedHoldings, savedHistory = g.holdings, g.history
  local savedChar = B.activeFilter and B.activeFilter.char
  local W = NS.Constants.WARBAND_HOLDER
  g.holdings = {}
  g.history = {
    { ts = 100, itemID = 1, quality = 2, source = "KILL", char = "Alt-Realm" },
    { ts = 200, itemID = 2, quality = 2, source = "KILL", char = "Alt-Realm" },
  }
  local ok, err = pcall(withSettings, { visibility = "always" }, function()
    NS.Holdings:ApplyMoney(W, 5, 1)
    B:Show(); B:SelectTab("History")
    B:SetCharSet(nil)
    B:SelectTab("Holdings")
    B:SetCharSet({ [W] = true })
    assertTrue(B.activeFilter.char[W], "a Holdings pick")
    B:SelectTab("History")
    local char = B.activeFilter.char
    assertTrue(char == nil or not char[W], "History's own scope comes back, without the warband")
    assertFalse(NS.Browser._dd.char._selected[W], "and the dropdown follows")
    local rows = NS.Database:QueryList(NS.BrowserTable:CurrentRecords(), NS.BrowserTable.filter)
    assertEqual(#rows, 2, "the filter does not hide every row")
    B:SelectTab("Holdings")
    assertTrue(B.activeFilter.char and B.activeFilter.char[W], "Holdings keeps its pick")
    B:SetCharSet(nil)
  end)
  B:SelectTab("History")
  B:SetCharSet(savedChar)
  B:Hide()
  g.holdings, g.history = savedHoldings, savedHistory
  if not ok then error(err, 0) end
end)

test("Browser: SetViewField remembers a field with no Save, from a copy of the stock view", function()
  local p = NS.db.profile
  local saved = p.savedViews
  p.savedViews = nil
  local ok, err = pcall(function()
    NS.Browser:SetViewField("timelineThing", "c:3008", "Timeline")
    assertEqual(NS.Browser:ViewField("timelineThing", "Timeline"), "c:3008")
    local slot = p.savedViews.Timeline
    assertEqual(slot.groupBy, NS.Browser._stockView.groupBy, "everything else is stock")
    assertTrue(slot ~= NS.Browser._stockView, "a copy, never the stock table itself")
    assertEqual(NS.Browser._stockView.timelineThing, nil)
    assertEqual(p.savedViews.History, nil, "only the named tab's view is written")
  end)
  p.savedViews = saved
  if not ok then error(err, 0) end
end)

test("Browser: CaptureView on the Timeline keeps its remembered pick", function()
  local p = NS.db.profile
  local saved = NS.Util.DeepCopy(p.savedViews)
  p.savedViews = nil
  local ok, err = pcall(withSettings, { visibility = "always" }, function()
    NS.Browser:Show(); NS.Browser:SelectTab("Timeline")
    NS.Browser:SetViewField("timelineThing", "i:7", "Timeline")
    assertEqual(NS.Browser:CaptureView().timelineThing, "i:7")
    NS.Browser:SelectTab("History")
    assertEqual(NS.Browser:CaptureView().timelineThing, nil, "History's view carries no Timeline field")
  end)
  NS.Browser:SelectTab("History"); NS.Browser:Hide()
  p.savedViews = saved
  if not ok then error(err, 0) end
end)

test("Browser: DateRange reads the Date dropdown, all when there is none", function()
  local ok, err = pcall(withSettings, { visibility = "always" }, function()
    NS.Browser:Show()
    NS.Browser._dd.date:SelectValue("90d")
    assertEqual(NS.Browser:DateRange(), "90d")
    NS.Browser._dd.date:SelectValue("all")
    assertEqual(NS.Browser:DateRange(), "all")
  end)
  NS.Browser:Hide()
  if not ok then error(err, 0) end
end)

-- ── One-line filter controls (timeline-ledger P4 Task 1) ───────────────────────────────────────
-- Owner feedback: "Direction: 2 selected" and "Quality: Common+" wrapped onto a second line inside
-- their dropdowns. Each control is now as wide as the widest label it can show, its label never
-- wraps, Direction and Bound share one width, and the window floor is what the two rows need.

local FILTER_DD = { "group", "dir", "date", "bound", "quality", "type", "subtype", "source", "zone",
                    "char" }
local ROW2_DD = { "date", "bound", "quality", "type", "subtype", "source", "zone", "char" }

test("filter bar: every dropdown label is one non-wrapping line", function()
  -- red under: the library's collapsed label left at the client default, which wraps.
  withGripWindow(function()
    for _, k in ipairs(FILTER_DD) do
      local fs = B._dd[k].text
      assertEqual(fs:GetWordWrap(), false, k .. ": the label must not word-wrap")
      assertEqual(fs:GetMaxLines(), 1, k .. ": the label is one line")
    end
  end)
end)

test("filter bar: Direction and Bound are the same width", function()
  -- red under: the fixed 104 / 96 widths the bar was built with.
  withGripWindow(function()
    assertEqual(B._dd.dir:GetWidth(), B._dd.bound:GetWidth())
    -- The mock's CreateTexture hands back the frame itself, so the library's 12px arrow lands on the
    -- dropdown's own size; only a width set AFTER the build (the fit pass) reads back here.
    assertTrue(B._dd.dir:GetWidth() >= 104, "Direction keeps at least its shipped width")
  end)
end)

test("filter bar: each width covers the widest label that control can show", function()
  -- A 6px-per-character measurer stands in for the client's font metrics, which the mock answers 0.
  -- red under: widths that ignore the labels (the old fixed table).
  local function measure(_, text) return #text * 6 end
  local w, pad = B._filterWidths(measure), B._DD_PAD
  local function covers(key, label)
    assertTrue(w[key] >= #label * 6 + pad, key .. " must fit '" .. label .. "'")
  end
  covers("dir", "Direction: 3 selected")
  covers("bound", NS.Constants.ACCOUNT.boundUE)   -- "Account Bound Until Equipped", the longer, on WoW Forever
  covers("quality", "Quality: " .. NS.Item.QualityLabel(2) .. "+")
  covers("quality", "Quality: 9 selected")
  covers("char", "Character: Current")
  covers("group", "Group: Character")
  covers("source", "Source: All")
  assertEqual(w.dir, w.bound, "Direction and Bound share the larger width")
  assertEqual(w.group, w.date, "Group stays aligned over the Date dropdown below it")
  -- Never narrower than the widths the bar shipped with, even when the font measures nothing.
  local floor = B._filterWidths(function() return 0 end)
  for _, k in ipairs(FILTER_DD) do assertTrue(w[k] >= floor[k], k .. " never shrinks below its floor") end
end)

test("filter bar: the window floor fits both rows at the built widths", function()
  withGripWindow(function()
    local dd, gap, margins = B._dd, 8, 12
    local row2 = 0
    for _, k in ipairs(ROW2_DD) do row2 = row2 + dd[k]:GetWidth() end
    row2 = row2 + (#ROW2_DD - 1) * gap + gap + B._exportBtn:GetWidth()
    assertTrue(B._minW >= row2 + margins, "row 2 (eight dropdowns + Export) must fit the floor")
    local row1 = dd.group:GetWidth() + gap + dd.dir:GetWidth() + gap + B._SEARCH_MIN
      + gap + B._exportBtn:GetWidth()   -- the Save/Reset/Clear cluster spans Export's width
    assertTrue(B._minW >= row1 + margins, "row 1 (Group, Direction, Search, the cluster) must fit")
    assertEqual(B._minW, B:MinWidth(), "the frame floor is the measured toolbar floor")
  end)
end)

test("filter bar: a saved window narrower than the floor is widened on restore", function()
  -- An older build saved a smaller size; restoring it must clamp to the new minimum.
  withGripWindow(function(f)
    NS.db.profile.settings.window = { point = "CENTER", x = 0, y = 0, w = 600, h = 200 }
    B:AdoptProfile()
    assertEqual(f:GetWidth(), B._minW)
    assertEqual(f:GetHeight(), B.SKIN.minH)
  end)
end)

-- ── The filter bar fills the window (timeline-ledger P6 Task 3) ────────────────────────────────
-- Owner feedback: the controls stopped ~120px short of the right border while the left gap was
-- ~6px. Row 2 (eight dropdowns + Export) now spans the bar exactly: every control keeps its
-- measured base width b_i and is scaled by ONE ratio r = A / sum(b_i), A = the bar width less the
-- inter-control gaps, floored at 1; Export takes the rounding remainder. Row 1 sits on row 2's grid.

local LAYOUT_ROW2 = { "date", "bound", "quality", "type", "subtype", "source", "zone", "char",
                      "export" }
local function sixPx(_, text) return #text * 6 end

-- The bar width at which row 2 exactly fits its base widths (r == 1).
local function baseBarWidth(widths)
  local L = B._filterBarLayout(widths, 0)
  local sum = 0
  for _, k in ipairs(LAYOUT_ROW2) do sum = sum + L.base[k] end
  return sum + (#LAYOUT_ROW2 - 1) * B._FILTER_GAP
end

local function rightEdge(L) return L.x.export + L.w.export end

test("filter bar layout: at the base width r == 1 and row 2 ends at the bar's right edge", function()
  -- red under: the static Export that stopped short of the right border.
  local widths = B._filterWidths(sixPx)
  local barW = baseBarWidth(widths)
  local L = B._filterBarLayout(widths, barW)
  assertEqual(L.r, 1)
  for _, k in ipairs(LAYOUT_ROW2) do assertEqual(L.w[k], L.base[k], k .. " keeps its base width") end
  assertEqual(L.x.date, 0, "row 2 starts at the bar's left edge (the window's left margin)")
  assertEqual(rightEdge(L), barW, "row 2 ends at the bar's right edge: right gap == left gap")
  assertEqual(L.base.export, 120, "Export's base width is its 120px floor")
end)

test("filter bar layout: a wider window scales every control by the same ratio", function()
  local widths = B._filterWidths(sixPx)
  local barW = baseBarWidth(widths) + 300
  local L = B._filterBarLayout(widths, barW)
  local gaps, sum = (#LAYOUT_ROW2 - 1) * B._FILTER_GAP, 0
  for _, k in ipairs(LAYOUT_ROW2) do sum = sum + L.base[k] end
  local r = (barW - gaps) / sum
  assertTrue(math.abs(L.r - r) < 1e-9, "r = available / sum of base widths")
  assertTrue(L.r > 1, "the controls grow")
  for i, k in ipairs(LAYOUT_ROW2) do
    if i < #LAYOUT_ROW2 then
      assertEqual(L.w[k], math.floor(L.base[k] * r), k .. " is floor(b * r)")
    else
      assertTrue(L.w[k] >= math.floor(L.base[k] * r), "Export takes the rounding remainder")
      assertTrue(L.w[k] - L.base[k] * r < #LAYOUT_ROW2, "the remainder is only rounding")
    end
  end
  -- Each control starts one gap after the previous one ends; row 2 ends exactly at the right edge.
  for i = 2, #LAYOUT_ROW2 do
    local p, k = LAYOUT_ROW2[i - 1], LAYOUT_ROW2[i]
    assertEqual(L.x[k], L.x[p] + L.w[p] + B._FILTER_GAP, k .. " sits one gap after " .. p)
  end
  assertEqual(L.x.date, 0)
  assertEqual(rightEdge(L), barW, "right gap == left gap at any width")
end)

test("filter bar layout: row 1 sits on row 2's grid", function()
  local widths = B._filterWidths(sixPx)
  for _, extra in ipairs({ 0, 300, 457 }) do
    local L = B._filterBarLayout(widths, baseBarWidth(widths) + extra)
    local G = B._FILTER_GAP
    assertEqual(L.x.group, L.x.date); assertEqual(L.w.group, L.w.date)
    assertEqual(L.x.dir, L.x.bound); assertEqual(L.w.dir, L.w.bound)
    -- Save · Reset · Clear span exactly Export's x-range, gaps G, the three widths equal (the
    -- left-most absorbs at most 2px of rounding).
    assertEqual(L.x.save, L.x.export)
    assertEqual(L.x.reset, L.x.save + L.w.save + G)
    assertEqual(L.x.clear, L.x.reset + L.w.reset + G)
    assertEqual(L.x.clear + L.w.clear, rightEdge(L), "the cluster ends where Export ends")
    assertEqual(L.w.reset, L.w.clear)
    assertTrue(L.w.save - L.w.clear >= 0 and L.w.save - L.w.clear <= 2, "three equal buttons")
    -- The search box fills between Direction and the cluster.
    assertEqual(L.x.search, L.x.dir + L.w.dir + G)
    assertEqual(L.x.search + L.w.search, L.x.save - G)
    assertTrue(L.w.search >= B._SEARCH_MIN, "the search box keeps its minimum")
  end
end)

test("filter bar layout: a bar narrower than the base never shrinks a control", function()
  local widths = B._filterWidths(sixPx)
  local L = B._filterBarLayout(widths, baseBarWidth(widths) - 200)
  assertEqual(L.r, 1)
  for _, k in ipairs(LAYOUT_ROW2) do assertEqual(L.w[k], L.base[k], k .. " stays at its base") end
end)

-- A fresh bar built into a scratch host, with every FontString measuring 6px a character (the
-- mock's font measures 0), so the base widths are real measurements. The window's singleton bar
-- state is put back afterwards.
local function withMeasuredBar(fn)
  local saved = {}
  local KEYS = { "_dd", "_search", "_onSearchText", "_autocomplete", "_exportBtn", "_ddWidths", "_bar", "_barCtl",
                 "_barW", "_barKind", "_barHint", "_labelW" }
  for _, k in ipairs(KEYS) do saved[k] = B[k] end
  local mocks = T.mocks
  local realCreateFrame = mocks.CreateFrame
  mocks.CreateFrame = function(...)
    local f = realCreateFrame(...)
    local realCFS = f.CreateFontString
    f.CreateFontString = function(self, ...)
      local fs = realCFS(self, ...)
      fs.GetUnboundedStringWidth = function(s) return #(s:GetText() or "") * 6 end
      return fs
    end
    return f
  end
  local ok, err = pcall(function()
    local host = realCreateFrame("Frame")
    B:BuildFilterBar(host)
    mocks.CreateFrame = realCreateFrame
    fn(host)
  end)
  mocks.CreateFrame = realCreateFrame
  for _, k in ipairs(KEYS) do B[k] = saved[k] end
  if not ok then error(err, 0) end
end

local function placed(ctl)
  local p = ctl:__lastPoint()
  return p.x, ctl:GetWidth(), p
end

test("filter bar: the built bar fills the bar width at the base width and 300px wider", function()
  withMeasuredBar(function(host)
    local widths = B._ddWidths
    assertTrue(widths.char > 146, "the scratch build measured its labels (6px a character)")
    for _, extra in ipairs({ 0, 300 }) do
      local barW = baseBarWidth(widths) + extra
      B:LayoutFilterBar(barW)
      local L = B._filterBarLayout(widths, barW)
      local ctl = { group = B._dd.group, dir = B._dd.dir, search = B._search,
                    export = B._exportBtn }
      for _, k in ipairs(LAYOUT_ROW2) do ctl[k] = ctl[k] or B._dd[k] end
      for k, c in pairs(ctl) do
        local x, w, p = placed(c)
        assertEqual(p.point, "TOPLEFT", k .. " is anchored by its top-left corner")
        assertEqual(p.relativeTo, host, k .. " is anchored to the bar itself")
        assertEqual(x, L.x[k], k .. " x at +" .. extra)
        assertEqual(w, L.w[k], k .. " width at +" .. extra)
      end
      local ex, ew = placed(B._exportBtn)
      assertEqual(ex + ew, barW, "Export ends at the bar's right edge at +" .. extra)
      local dx = placed(B._dd.date)
      assertEqual(dx, 0, "Date starts at the bar's left edge")
      if extra == 0 then assertEqual(L.r, 1) end
    end
  end)
end)

test("filter bar: resizing the window re-lays the bar out to its new width", function()
  -- red under: a bar laid out once at build time, which leaves the gap on the right as it widens.
  withGripWindow(function(f)
    local w = B._minW + 300
    f:SetSize(w, B.SKIN.minH)
    f:__fire("OnSizeChanged", w, B.SKIN.minH)
    local ex, ew = placed(B._exportBtn)
    assertEqual(ex + ew, w - 12, "row 2 ends 6px in from the right border, as it starts on the left")
    assertEqual((placed(B._dd.date)), 0)
    local cx, cw = placed(B._barCtl.clear)
    assertEqual(cx + cw, w - 12, "the Save/Reset/Clear cluster ends there too")
  end)
end)

-- ── Timeline ledger Phase 7: the Character filter matches the row's holder (Review Focus 4) ──────
test("Browser: Character Current shows the character's half of a warband move, Warband the other", function()
  local W = NS.Constants.WARBAND_HOLDER
  local me = NS.Util.PlayerKey()
  local rows = {
    { ts = 100, char = me, holder = W, dir = "OUT", itemID = 9, itemName = "Bar", quality = 2, quantity = 5,
      source = "WARBAND_WITHDRAW", from = W .. "/tabs", to = me .. "/bags", pairId = "100:1" },
    { ts = 100, char = me, holder = me, dir = "IN", itemID = 9, itemName = "Bar", quality = 2, quantity = 5,
      source = "WARBAND_WITHDRAW", from = W .. "/tabs", to = me .. "/bags", pairId = "100:1" },
  }
  withFixture(rows, function()
    -- The list offers the Warband, under the name a player reads.
    local labels = {}
    for _, o in ipairs(NS.Browser._options.char(nil)) do labels[o.value] = o.label end
    assertEqual(labels[W], NS.Constants.ACCOUNT.holder)
    assertTrue(labels[me] ~= nil)
    -- "Character: Current" is the set { [me] = true }.
    local mine = NS.Database:Query({ char = { [me] = true } })
    assertEqual(#mine, 1); assertEqual(mine[1].holder, me); assertEqual(mine[1].dir, "IN")
    local wb = NS.Database:Query({ char = { [W] = true } })
    assertEqual(#wb, 1); assertEqual(wb[1].holder, W); assertEqual(wb[1].dir, "OUT")
    assertEqual(#NS.Database:Query({}), 2, "Character: All shows both halves")
  end)
end)

-- LH-18 (review F-002 / LH-R-02): the filter bar's dropdown-option kit (the seven option builders,
-- `withAll`, the Bound labels and `dataset`) lives in modules/BrowserWidgets.lua, which publishes
-- them on NS.Browser for modules/Browser.lua to bind as file-scope locals at load. So it must load
-- DIRECTLY before Browser.lua, and every member it moved must still be on NS.Browser.
test("Browser: BrowserWidgets.lua loads directly before Browser.lua, members intact", function()
  local files = {}
  for line in assert(io.open("LootHistory.toc", "r")):lines() do
    line = line:gsub("\r$", "")
    if line ~= "" and not line:find("^#") then files[#files + 1] = line end
  end
  local at
  for i, path in ipairs(files) do if path == "modules\\Browser.lua" then at = i end end
  assertTrue(at ~= nil, "the TOC loads modules\\Browser.lua")
  assertEqual(files[at - 1], "modules\\BrowserWidgets.lua", "the option kit loads right before Browser.lua")
  for _, k in ipairs({ "source", "char", "itemType", "itemSubType", "zone", "quality", "bound" }) do
    assertEqual(type(B._options[k]), "function", "NS.Browser._options." .. k)
  end
  assertEqual(type(B._withAll), "function", "NS.Browser._withAll")
  assertEqual(type(B._dataset), "function", "NS.Browser._dataset")
  assertEqual(#B._boundOrder, 5, "NS.Browser._boundOrder")
  assertEqual(B._boundLabel.BOE, "Bind on Equip", "NS.Browser._boundLabel")
end)

-- FU-LH-BROWSER (layout-§1): the per-tab view layer was peeled off modules/Browser.lua into
-- modules/BrowserViews.lua, which publishes the helpers modules/BrowserFilterBar.lua binds as
-- file-scope locals at ITS load. So the view layer loads directly after Browser.lua and directly
-- before the filter bar, and every helper the bar binds, plus the window state's accessors the view
-- layer reads, is on NS.Browser. red under: BrowserViews.lua listed below BrowserFilterBar.lua (the
-- bar would bind nil and every filter push would error).
test("Browser: BrowserViews.lua loads between Browser.lua and BrowserFilterBar.lua, helpers intact", function()
  local files = {}
  for line in assert(io.open("LootHistory.toc", "r")):lines() do
    line = line:gsub("\r$", "")
    if line ~= "" and not line:find("^#") then files[#files + 1] = line end
  end
  local at
  for i, path in ipairs(files) do if path == "modules\\BrowserViews.lua" then at = i end end
  assertTrue(at ~= nil, "the TOC loads modules\\BrowserViews.lua")
  assertEqual(files[at - 1], "modules\\BrowserChrome.lua", "the chrome loads between the window shell and the view layer (LH-01)")
  assertEqual(files[at - 2], "modules\\Browser.lua", "right after the window shell")
  assertEqual(files[at + 1], "modules\\BrowserFilterBar.lua", "the filter bar loads right after the view layer")
  for _, k in ipairs({ "_setToFilter", "_applyQualityFloor", "_applyFilter", "_currentKey",
                       "_savedViewOrStock", "_forgetLive", "_stashLive", "_restoreLive", "_tabSpec" }) do
    assertEqual(type(B[k]), "function", "NS.Browser." .. k)
  end
  assertEqual(B._tabSpec("History").name, "History", "B._tabSpec reads the registry modules/Browser.lua owns")
end)

-- ── the farm tabs' rows (R8-LH3, owner Option A) ─────────────────────────────────────────────

-- The farm rows at `barW`, from the measured widths (6 px a character) and the labels' floors.
local function farmLayout(withGroup, barW)
  local widths = B._filterWidths(sixPx)
  local labelW = { measureLabel = 50, basisLabel = 32 }
  return B._barLayoutFor({ barRows = B.FarmBarRows(withGroup) }, widths, barW, labelW), widths, labelW
end

-- Each row's keys left-packed with no holes, the right cluster ending at the bar's edge, every
-- control inside the bar and on its row.
local function assertRows(rows, L, barW, label)
  local G = B._FILTER_GAP
  for i, row in ipairs(rows) do
    local y = (i == 1) and 0 or -24
    local cursor = 0
    for _, k in ipairs(row.keys) do
      assertEqual(L.y[k], y, label .. ": " .. k .. " on row " .. i)
      assertEqual(L.x[k], cursor, label .. ": " .. k .. " packed from the left, no hole")
      cursor = cursor + L.w[k] + G
    end
    local right = row.right
    assertEqual(L.x[right[#right]] + L.w[right[#right]], barW, label .. ": row " .. i .. " ends at the bar's right edge")
    for j = 2, #right do assertEqual(L.x[right[j]], L.x[right[j - 1]] + L.w[right[j - 1]] + G, label .. ": " .. right[j]) end
    local lastLeft = row.keys[#row.keys]
    assertTrue(L.x[lastLeft] + L.w[lastLeft] + G <= L.x[right[1]], label .. ": row " .. i .. " left block clear of the right one")
    for _, k in ipairs(row.keys) do
      assertTrue(L.x[k] >= 0 and L.x[k] + L.w[k] <= barW, label .. ": " .. k .. " inside the bar")
    end
  end
end

test("farm bar layout: two rows, packed from the left, Save / Reset / Clear and Export at the right, at the floor and wide (R8-LH3)", function()
  -- red under: the farm tabs laid out on the grid (holes where the history filters hide), a control
  -- past the bar's edge at the window's floor, or a Search box that grows without bound.
  local minBar = B:MinWidth() - 12
  for _, barW in ipairs({ minBar, 1388 }) do
    for _, withGroup in ipairs({ true, false }) do
      local L = farmLayout(withGroup, barW)
      local rows = B.FarmBarRows(withGroup)
      local label = (withGroup and "Farm" or "Farm Insights") .. " at " .. barW
      assertRows(rows, L, barW, label)
      assertEqual(table.concat(rows[1].keys, ","), withGroup and "search,date,zone,char,group,mintime"
        or "search,date,zone,char,mintime", label .. ": row 1's order")
      assertEqual(table.concat(rows[2].keys, ","), "measureLabel,measure,basisLabel,basis,hint")
      assertEqual(L.keys.group == true, withGroup, label .. ": Group only on Farm")
      assertTrue(L.w.search >= B._SEARCH_MIN, label .. ": Search at least its floor")
      assertTrue(L.w.export >= B._EXPORT_MIN, label .. ": Export at least its floor")
      assertEqual(L.w.measure, 3 * B._SEG_W); assertEqual(L.w.basis, 2 * B._SEG_W)
      assertTrue(L.w.hint >= 40, label .. ": the hint has room")
    end
  end
  local wide = farmLayout(true, 1388)
  assertEqual(wide.x.hint + wide.w.hint + B._FILTER_GAP, wide.x.export, "the hint fills up to Export")
  assertTrue(B:ToolbarSpan() + 8 + B._EXPORT_MIN >= B._rowMin(B.FarmBarRows(true)[1], B._filterWidths(function() return 0 end), { measureLabel = 50, basisLabel = 32 }),
    "the window floor fits the farm row 1")
end)

test("farm bar: Save / Reset / Clear are three equal buttons over Export's span, the History grid's block (R8B-LH1)", function()
  -- red under: the farm tabs' buttons at a fixed 56 px each (wider than Export together, spaced
  -- apart), or an Export of another width than the History grid's at the same bar width.
  local G = B._FILTER_GAP
  for _, barW in ipairs({ B:MinWidth() - 12, 1388, 1660 }) do
    for _, withGroup in ipairs({ true, false }) do
      local L, widths = farmLayout(withGroup, barW)
      local label = (withGroup and "Farm" or "Farm Insights") .. " at " .. barW
      assertTrue(math.abs(L.w.save - L.w.reset) <= 2 and L.w.reset == L.w.clear, label .. ": three equal buttons")
      assertEqual(L.x.reset, L.x.save + L.w.save + G, label .. ": Reset one gap after Save")
      assertEqual(L.x.clear, L.x.reset + L.w.reset + G, label .. ": Clear one gap after Reset")
      assertEqual(L.x.export, L.x.save, label .. ": Export's left edge is Save's")
      assertEqual(L.x.export + L.w.export, L.x.clear + L.w.clear, label .. ": Export's right edge is Clear's")
      local grid = B._filterBarLayout(widths, barW)
      for _, k in ipairs({ "save", "reset", "clear", "export" }) do
        assertEqual(L.w[k], grid.w[k], label .. ": " .. k .. " as wide as on the History grid")
      end
    end
  end
end)

test("farm bar: row 1's Search takes the spare width, Min. time ending one gap before Save (R8B-LH2)", function()
  -- red under: Search capped (380 px), leaving a hole between Min. time and Save on a wide window.
  local G = B._FILTER_GAP
  for _, barW in ipairs({ B:MinWidth() - 12, 1388, 1660 }) do
    local farm = farmLayout(true, barW)
    local ins = farmLayout(false, barW)
    for _, c in ipairs({ { farm, "Farm" }, { ins, "Farm Insights" } }) do
      local L, label = c[1], c[2] .. " at " .. barW
      assertEqual(L.x.mintime + L.w.mintime + G, L.x.save, label .. ": Min. time ends one gap before Save")
      assertTrue(L.w.search >= B._SEARCH_MIN, label .. ": Search at least its floor")
      assertEqual(L.x.hint + L.w.hint + G, L.x.export, label .. ": the hint ends one gap before Export")
      for _, k in ipairs({ "search", "date", "zone", "char", "mintime", "save", "reset", "clear" }) do
        assertTrue(L.x[k] >= 0 and L.x[k] + L.w[k] <= barW, label .. ": " .. k .. " inside the bar")
      end
    end
    assertEqual(ins.w.search, farm.w.search + farm.w.group + G, "at " .. barW .. ": Farm Insights' Search takes Group's room too")
  end
end)

test("farm bar: History -> Farm -> History puts the grid back; the farm-only controls hide off the farm tabs (R8-LH3)", function()
  -- red under: the farm layout left on History (its controls moved), or Min. time and the switches
  -- showing on History.
  withMeasuredBar(function(host)
    local savedActive = B.ActiveTab
    local active = "History"
    B.ActiveTab = function() return active end
    local ok, err = pcall(function()
      local barW = 1388
      local function gridCheck(label)
        local L = B._filterBarLayout(B._ddWidths, barW)
        for _, k in ipairs({ "date", "bound", "zone", "char", "group", "dir" }) do
          local x, w = placed(B._dd[k])
          assertEqual(x, L.x[k], label .. ": " .. k .. " at its grid x")
          assertEqual(w, L.w[k], label .. ": " .. k .. " at its grid width")
          assertTrue(B._dd[k]:IsShown(), label .. ": " .. k .. " shown")
        end
        for _, k in ipairs({ "mintime", "measure", "basis", "measureLabel", "basisLabel", "hint" }) do
          assertFalse(B._barCtl[k]:IsShown(), label .. ": " .. k .. " hidden")
        end
      end
      B:LayoutFilterBar(barW)
      B:ApplyTabFilters("History")
      gridCheck("History")
      active = "Farm"
      B:ApplyTabFilters("Farm")
      local L = B._barLayoutFor(B._tabSpec("Farm"), B._ddWidths, barW, B._labelW)
      for _, k in ipairs({ "search", "date", "zone", "char", "group", "mintime", "measure", "basis", "hint", "export", "save" }) do
        local x, w, p = placed(B._barCtl[k])
        assertEqual(x, L.x[k], "Farm: " .. k .. " x"); assertEqual(w, L.w[k], "Farm: " .. k .. " width")
        assertEqual(p.relativeTo, host)
        assertTrue(B._barCtl[k]:IsShown(), "Farm: " .. k .. " shown")
      end
      for _, k in ipairs({ "dir", "bound", "quality", "type", "subtype", "source" }) do
        assertFalse(B._dd[k]:IsShown(), "Farm: " .. k .. " hidden")
      end
      active = "History"
      B:ApplyTabFilters("History")
      gridCheck("History again")
    end)
    B.ActiveTab = savedActive
    if not ok then error(err, 0) end
  end)
end)
