local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse

-- The Gold tab's Summary page and the parts its pages share (#60, spec 7.4; modules/GoldTab.lua). The
-- figures are the model's (tests/test_gold_model.lua); this suite pins what the page makes of them: the
-- rows, the cards, which columns stay in a narrow window, the row menu, the bar, the footer, the words
-- while recording is off, and when it repaints. Every case reads the shared fixture (Alpha and Beta).

local F = dofile("tests/gold_support.lua")
local A, B_, W, G = F.A, F.B, F.W, F.G
local B, GT, GM = NS.Browser, NS.GoldTab, NS.GoldModel
local WARBAND = NS.Constants.FEATURE.warbandBank

local function keys(list, field)
  local out = {}
  for i, e in ipairs(list) do out[i] = e[field or "key"] end
  return table.concat(out, ",")
end

-- `fn(f, model)` with the window open on `tab` over the fixture (`over` laid on it) as Alpha, the Gold
-- state, the settings and the window put back after.
local function withGold(fn, over, tab)
  local s, ctx = NS.db.profile.settings, NS.Util.PlayerKey
  local saved = { s.visibility, s.trackLedger, s.recordGold, GM.Live, GT.state.period, GT.state.char }
  local model = GM.New(F.src(over))
  s.visibility = "always"
  GM.Live = function() return model end
  NS.Util.PlayerKey = function() return A end
  GT.state.period, GT.state.char = "month", nil
  local ok, err = pcall(function()
    B:Show(); B:SelectTab(tab or "Gold Summary")
    fn(B:GetWindow(), model)
  end)
  s.visibility, s.trackLedger, s.recordGold = saved[1], saved[2], saved[3]
  GM.Live, GT.state.period, GT.state.char = saved[4], saved[5], saved[6]
  NS.Util.PlayerKey = ctx
  B:SelectTab("History"); B:Hide()
  if not ok then error(err, 0) end
end

-- Read as the file loads, before any case moves it.
local OPENED = { period = GT.state.period, char = GT.state.char }

test("Gold tab: it opens on All time and every character", function()
  -- red under: the opening pick back on This month (the owner, 2026-12-29).
  assertEqual(OPENED.period, "all"); assertEqual(OPENED.char, nil)
  assertEqual(GT.Period(OPENED, GM.LONG_PERIODS), "all", "Income & Expenses offers it")
  assertEqual(GT.Period(OPENED, NS.GoldHistory.PERIODS), "all", "and so does History")
end)

-- ── the rows and the cards ───────────────────────────────────────────────────────────────────

test("Gold Summary: characters by gold, the warband bank where there is one, then the total", function()
  local rows = GT.SummaryRows(GM.New(F.src()))
  assertEqual(rows[1].holder, A); assertEqual(rows[1].gold, 420 * G); assertEqual(rows[1].year, 380 * G)
  assertEqual(rows[1].session, 30 * G); assertEqual(rows[1].today, 80 * G)
  assertEqual(rows[1].week, 180 * G); assertEqual(rows[1].month, 280 * G)
  assertEqual(rows[2].holder, B_); assertEqual(rows[2].gold, 80 * G)
  assertEqual(rows[#rows].kind, "total"); assertEqual(rows[#rows].gold, 590 * G); assertEqual(rows[#rows].year, 410 * G)
  assertEqual(keys(rows, "kind"), WARBAND and "char,char,warband,total" or "char,char,total")
  if WARBAND then assertEqual(rows[3].holder, W); assertEqual(rows[3].label, "Warband bank") end
end)

test("Gold Summary: a character's own row is held gold and its cells say so", function()
  local rows = GT.SummaryRows(GM.New(F.src()))
  assertEqual(GT.CellText(rows[2], "gold"), NS.Compat.CoinMarkup(80 * G), "the 10 in the mail is not in Beta's row")
  assertEqual(GT.CellText(rows[2], "today"), NS.LedgerFormat.SignedMoney(0), "no change is a dash")
  assertEqual(GT.CellText(rows[1], "today"), NS.LedgerFormat.SignedMoney(80 * G))
  assertEqual(GT.CellText(rows[1], "seen"), "now"); assertEqual(GT.CellText(rows[2], "seen"), "8 d")
  assertEqual(GT.CellText(rows[#rows], "seen"), "")
end)

test("Gold Summary: Last seen counts from the clock, not from when the figures were worked out", function()
  local model = GM.New(F.src())
  model.holdings[B_].meta.lastSeen = F.at("2026-12-28", 11)
  assertEqual(GT.CellText(GT.SummaryRows(model)[2], "seen"), "1 h")
  local later = GT.SummaryRows(model, F.at("2026-12-28", 17))
  assertEqual(GT.CellText(later[2], "seen"), "6 h"); assertEqual(GT.CellText(later[1], "seen"), "now")
  -- the page hands the clock over: the same model, five hours on
  withGold(function(_, m)
    local saved = T.mocks.time
    m.holdings[B_].meta.lastSeen = F.at("2026-12-28", 11)
    T.mocks.time = function(t) if t then return os.time(t) end return F.at("2026-12-28", 17) end
    local ok, err = pcall(function() GT:Refresh() end)
    T.mocks.time = saved
    if not ok then error(err, 0) end
    assertEqual(GT.table.rows.active[2].row.now, F.at("2026-12-28", 17))
  end)
end)

test("Gold Summary: nobody's gold known is a total of nothing, not an error", function()
  local rows = GT.SummaryRows(GM.New({ now = F.at("2026-12-28") }))
  assertEqual(keys(rows, "kind"), "total")
  assertEqual(GT.CellText(rows[1], "gold"), NS.Compat.CoinMarkup(0))
  assertEqual(GT.CellText(rows[1], "session"), NS.LedgerFormat.SignedMoney(0), "no session record is a dash")
end)

test("Gold Summary: five cards, the account's and four changes that follow the picked character", function()
  local m = GM.New(F.src())
  local function golds(holder)
    local out = {}
    for i, c in ipairs(GT.SummaryCards(m, holder)) do out[i] = c.copper / G end
    return table.concat(out, ",")
  end
  assertEqual(golds(nil), "590,30,80,310,410")
  assertEqual(golds(B_), "590,0,0,30,30", "the first card is always the account")
  assertEqual(keys(GT.SummaryCards(m), "caption"), "account total,this session,today,this month,this year, since 6 Oct")
end)

-- ── the columns ──────────────────────────────────────────────────────────────────────────────

local W8 = { char = 100, gold = 100, session = 100, today = 100, week = 100, month = 100, year = 100, seen = 80 }

test("Gold Summary: a narrow window drops whole columns, Session first", function()
  assertEqual(keys(GT.ColumnLayout(1000, W8)), "char,gold,session,today,week,month,year,seen")
  local order = { "char,gold,today,week,month,year,seen", "char,gold,today,week,month,year",
    "char,gold,today,month,year", "char,gold,month,year", "char,gold,year" }
  local seen, at = {}, 0
  for w = 1000, 300, -1 do
    local k = keys(GT.ColumnLayout(w, W8))
    if k ~= seen[at] then at = at + 1; seen[at] = k end
  end
  for i, k in ipairs(order) do assertEqual(seen[i + 1], k) end
  assertEqual(seen[#order + 2], nil)
  assertEqual(keys(GT.ColumnLayout(400, W8)), "char,gold,year")
  assertEqual(keys(GT.ColumnLayout(50, W8)), "char,gold,year", "these three always stay")
end)

test("Gold Summary: columns sit side by side inside the width, Character at least 140", function()
  for _, w in ipairs({ 400, 700, 1000 }) do
    local x = 0
    for _, c in ipairs(GT.ColumnLayout(w, W8)) do
      assertTrue(c.x >= x, c.key .. " overlaps"); assertTrue(c.w >= (c.key == "char" and 140 or W8[c.key]))
      x = c.x + c.w
    end
    assertTrue(x <= w, "past the edge at " .. w)
  end
end)

test("Gold Summary: a money column fits its widest amount and 12 px", function()
  -- red under: fixed widths, or a width measured on the header alone.
  local src = F.src()
  src.holdings[A].money = T.FULL_MONEY * 100
  local rows = GT.SummaryRows(GM.New(src))
  local widths = GT.Widths(rows, T.textWidth)
  for _, row in ipairs(rows) do
    for _, key in ipairs({ "gold", "session", "today", "week", "month", "year", "seen" }) do
      assertTrue(widths[key] >= T.textWidth(GT.CellText(row, key)) + 12, key)
    end
  end
  assertEqual(widths.gold, T.textWidth(GT.CellText(rows[#rows], "gold")) + 12)
end)

-- ── the row menu ─────────────────────────────────────────────────────────────────────────────

test("Gold Summary: the row menu shows the history and forgets another character only", function()
  withGold(function()
    local function row(holder, kind) return GT.RowActions({ kind = kind or "char", holder = holder }) end
    local me, other = row(A), row(B_)
    assertEqual(me[1].label, "Show gold timeline")
    assertTrue(me[1].enabled)
    assertTrue(me[2].label:find("Forget this character", 1, true) ~= nil); assertFalse(me[2].enabled, "your own row")
    assertTrue(other[2].enabled)
    assertEqual(#row(W, "warband"), 1); assertEqual(#row(nil, "total"), 0)
    local real = NS.State.testHoldings
    NS.State.testHoldings = {}
    local off = row(B_)[2].enabled
    NS.State.testHoldings = real
    assertFalse(off, "a sample never forgets a real character")
    local asked
    local popup = _G.StaticPopup_Show
    rawset(T.mocks, "StaticPopup_Show", function(which, name, _, data) asked = { which, name, data.holder } end)
    other[2].fn()
    rawset(T.mocks, "StaticPopup_Show", popup)
    assertEqual(table.concat(asked, "|"), "KA0S_LOOTHISTORY_FORGET_HOLDER|" .. B_ .. "|" .. B_)
  end)
end)

-- ── the page ─────────────────────────────────────────────────────────────────────────────────

test("Gold tab: between Loot's pages and Farm's, its controls on the sub header row", function()
  local names = table.concat(B:Tabs(), ",")
  assertTrue(names:find("Insights,Gold Summary,", 1, true) ~= nil, names)
  assertTrue(names:find("Gold Insights,Farm,", 1, true) ~= nil, names)
  assertEqual(B:TabTitle("Gold Summary"), "Gold: Summary"); assertEqual(B:SubHeaderKind("Gold Summary"), "inline")
  withGold(function(f)
    assertFalse(f.filterHost:IsShown(), "no shared filters here")
    local ctl = B._tabSpec("Gold Summary").bar.controls
    assertEqual(ctl.period, nil, "Summary shows every period")
    assertEqual(ctl.char.text:GetText(), "Character: All")
    assertTrue(ctl.export ~= nil)
  end)
end)

test("Gold Summary: the page draws the cards and one row per holder, and reuses its rows", function()
  withGold(function()
    local n = WARBAND and 4 or 3
    assertEqual(#GT.table.rows.active, n)
    assertEqual(GT.cards[1].num:GetText(), NS.Compat.CoinMarkup(590 * G))
    assertEqual(GT.cards[5].caption:GetText(), "this year, since 6 Oct")
    assertTrue(GT.body:IsShown())
    -- An earlier suite may have drawn more holders, so what is counted is that a repaint makes no row.
    local free = NS.Pool.Counts(GT.table.rows)
    GT:Refresh()
    local freeAfter, active = NS.Pool.Counts(GT.table.rows)
    assertEqual(freeAfter, free); assertEqual(active, n)
  end)
end)

test("Gold Summary, Income: a draw makes each cell's text once", function()
  -- red under: texts made to measure the columns and made again to fill the cells.
  local function texts(page, columns)
    local real, n = page.CellText, 0
    page.CellText = function(...) n = n + 1; return real(...) end
    local ok, err = pcall(page.Refresh, page)
    page.CellText = real
    if not ok then error(err, 0) end
    assertEqual(n, #page.table.rows.active * #columns)
  end
  withGold(function() texts(GT, GT.COLUMNS) end)
  withGold(function() texts(NS.GoldIncome, NS.GoldIncome.COLUMNS) end, nil, "Gold Income")
end)

test("Gold Summary: picking a character moves the change cards and marks its row", function()
  withGold(function()
    local dd = B._tabSpec("Gold Summary").bar.controls.char
    assertEqual(keys(dd._options, "value"), WARBAND and table.concat({ "all", A, B_, W }, ",") or table.concat({ "all", A, B_ }, ","))
    dd.onSelect(B_)
    assertEqual(GT.state.char, B_)
    assertEqual(GT.cards[4].num:GetText(), NS.LedgerFormat.SignedMoney(30 * G))
    assertEqual(GT.cards[1].num:GetText(), NS.Compat.CoinMarkup(590 * G))
    assertFalse(GT.table.rows.active[1].sel:IsShown()); assertTrue(GT.table.rows.active[2].sel:IsShown())
    dd.onSelect("all")
    assertEqual(GT.state.char, nil); assertFalse(GT.table.rows.active[2].sel:IsShown())
  end)
end)

test("Gold Summary: a picked character that is gone reads as All", function()
  withGold(function()
    GT.state.char = T.nameKey("Gone")
    B:SelectTab("Gold Summary")
    assertEqual(B._tabSpec("Gold Summary").bar.controls.char.text:GetText(), "Character: All")
    assertEqual(GT.cards[4].num:GetText(), NS.LedgerFormat.SignedMoney(310 * G))
  end)
end)

test("Gold Summary: the footer says when the session began and the account total", function()
  withGold(function()
    assertEqual(B._footer:GetText(), "Session since login, 10:00")
    assertEqual(B._dbFooter:GetText(), "Account total " .. NS.Compat.CoinMarkup(590 * G))
    B:SelectTab("History")
    assertTrue(B._footer:GetText():find("Showing", 1, true) ~= nil, "every other tab keeps its count")
    assertTrue(B._dbFooter:GetText():find("Database", 1, true) ~= nil)
  end)
end)

test("Gold Summary: with recording off it says which setting, and shows no card", function()
  -- red under: zeros shown for figures nobody recorded.
  withGold(function(f)
    local s = NS.db.profile.settings
    s.recordGold = false
    B:SelectTab("Gold Summary")
    local msg = f.panes["Gold Summary"].offMsg
    assertEqual(msg:GetText(), "Record gold is off, so there are no gold figures. Turn it on under General > Capture.")
    assertTrue(msg:IsShown()); assertFalse(GT.body:IsShown()); assertEqual(B._dbFooter:GetText(), "")
    s.trackLedger = false
    B:SelectTab("Gold Summary")
    assertEqual(msg:GetText(),
      "Track holdings and losses is off, so there are no gold figures. Turn it on under General > Capture.")
    s.trackLedger, s.recordGold = true, true
    B:SelectTab("Gold Summary")
    assertFalse(msg:IsShown()); assertTrue(GT.body:IsShown())
  end)
end)

test("Gold tab: one repaint for a burst of changes, only while a Gold page is on screen", function()
  withGold(function()
    -- What an earlier suite's stand-up still has armed (the login scan it owes) is not this burst's.
    for _ = 1, 5 do if T.mocks.__fireTimers() == 0 then break end end
    local calls, real, visible = 0, GT.Refresh, GT.pane.IsVisible
    GT.Refresh = function(...) calls = calls + 1; return real(...) end
    local ok, err = pcall(function()
      NS.bus:SendMessage(NS.MSG.HOLDINGS_CHANGED, A)
      NS.bus:SendMessage(NS.MSG.HISTORY_CHANGED)
      T.mocks.__fireTimers()
      assertEqual(calls, 1, "one repaint")
      calls = 0
      NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "farm"); T.mocks.__fireTimers()   -- a reason the window itself skips
      assertEqual(calls, 1)
      B:SelectTab("History")
      NS.bus:SendMessage(NS.MSG.HOLDINGS_CHANGED, A); T.mocks.__fireTimers()
      assertEqual(calls, 1, "not on another tab")
      B:SelectTab("Gold Summary"); calls = 0
      -- The kit's IsVisible does not walk parents, so the pane is told what the client would answer.
      GT.pane.IsVisible = function() return false end
      NS.bus:SendMessage(NS.MSG.HOLDINGS_CHANGED, A); T.mocks.__fireTimers()
      assertEqual(calls, 0, "nor in a closed window")
    end)
    GT.Refresh, GT.pane.IsVisible = real, visible
    if not ok then error(err, 0) end
  end)
end)

test("Browser: ShowGold opens a page, on a character when given, and says when it could not", function()
  withGold(function()
    B:SelectTab("History")
    assertTrue(B:ShowGold("summary", B_))
    assertEqual(B:ActiveTab(), "Gold Summary"); assertEqual(GT.state.char, B_)
    assertFalse(B:ShowGold("nope"))
    B:Hide()
    local real, print_ = B.VisibilityAllows, NS.Print
    B.VisibilityAllows = function() return false end
    local ok = B:ShowGold("summary", A)
    B.VisibilityAllows, NS.Print = real, print_
    assertFalse(ok, "hidden by the visibility setting"); assertEqual(GT.state.char, B_, "and nothing moved")
  end)
end)

-- ── the export ───────────────────────────────────────────────────────────────────────────────

test("Gold Summary: the export is the whole table, money as letters with raw copper", function()
  withGold(function()
    local tbl = GT.ExportTable()
    assertEqual(tbl.title, "Gold summary")
    assertEqual(keys(tbl.columns, "label"), "Character,Gold,Session,Today,This week,This month,This year,Last seen")
    assertEqual(tbl.columns[2].export(tbl.rows[1]), NS.Export.Money(420 * G)); assertEqual(tbl.columns[2].raw(tbl.rows[1]), 420 * G)
    assertEqual(tbl.columns[7].raw(tbl.rows[#tbl.rows]), 410 * G)
    assertEqual(tbl.columns[1].export(tbl.rows[2]), B_)
    local open, got = NS.Export.Open, nil
    NS.Export.Open = function(_, cfg) got = cfg; return true end
    B:OpenExport()
    NS.Export.Open = open
    assertEqual(got.title, "Export Gold: Summary"); assertEqual(got.datasets[1].get().title, "Gold summary")
  end)
end)
