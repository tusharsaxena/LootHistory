local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse

-- Insights: Gold (#60, spec 7.5; NS.GoldModel's Insights and EarnGrid, modules/GoldInsights.lua): the five
-- figures, what the gold came from and went to, the profit by character and by weekday, the week grid over
-- single gold rows, the page's own period and character, and the export.

local F = dofile("tests/gold_support.lua")
local A, B_, W, G = F.A, F.B, F.W, F.G
local B, GT, GN, GM = NS.Browser, NS.GoldTab, NS.GoldInsights, NS.GoldModel
local TAB = "Gold Insights"
local coins, signed = NS.Compat.CoinMarkup, NS.LedgerFormat.SignedMoney

local function join(list, fn)
  local out = {}
  for i, e in ipairs(list) do out[i] = fn(e) end
  return table.concat(out, ",")
end
-- "vendor 120": a ranked list in gold.
local function ranked(list) return join(list, function(r) return ("%s %d"):format(r.key, r.copper / G) end) end

local function gold(reason, dir, qty, ts, holder)
  return { kind = "GOLD", dir = dir, source = reason, quantity = qty * G, holder = holder or A, char = A, ts = ts }
end
local ROWS = {
  gold("SELL", "IN", 5, F.at("2026-11-02", 9)),
  gold("QUEST", "IN", 90, F.at("2026-12-28", 11)),
  gold("ALT_MAIL", "IN", 10, F.at("2026-12-28", 11), B_),
  gold("TRAVEL", "OUT", 5, F.at("2026-12-28", 11)),
  { itemID = 5, quantity = 3, char = A, ts = F.at("2026-12-28", 11) },
}

-- `fn(controls, model)` on the page over the fixture and ROWS, everything put back after.
local function withPage(fn, period, char, over, rows)
  local s, DB, key = NS.db.profile.settings, NS.Database, NS.Util.PlayerKey
  local saved = { s.visibility, s.recordGold, GM.Live, GN.state.period, GN.state.char, DB.ActiveHistory }
  local src = F.src(over)
  NS.Ledger.FillGoldHours(src.gold, rows or ROWS)
  local model = GM.New(src)
  s.visibility = "always"
  GM.Live = function() return model end
  DB.ActiveHistory = function() return rows or ROWS end
  NS.Util.PlayerKey = function() return A end
  GN.state.period, GN.state.char = period or "month", char
  local ok, err = pcall(function() B:Show(); B:SelectTab(TAB); fn(B._tabSpec(TAB).bar.controls, model) end)
  s.visibility, s.recordGold, GM.Live = saved[1], saved[2], saved[3]
  GN.state.period, GN.state.char, DB.ActiveHistory = saved[4], saved[5], saved[6]
  NS.Util.PlayerKey = key
  B:SelectTab("History"); B:Hide()
  if not ok then error(err, 0) end
end

-- ── the model ────────────────────────────────────────────────────────────────────────────────

test("Gold Insights: the month's five figures", function()
  local v = GM.New(F.src()):Insights("month")
  assertEqual(v.profit, 310 * G); assertEqual(v.days, 28)
  assertEqual(v.perDay, 110714, "whole copper, rounded down")
  assertEqual(v.best.day, "2026-12-20"); assertEqual(v.best.profit, 130 * G)
  assertEqual(v.earned.label, "Vendor"); assertEqual(v.earned.copper, 120 * G)
  assertEqual(v.spent.label, "Repairs"); assertEqual(v.spent.copper, 20 * G)
end)

test("Gold Insights: what it came from and went to, ranked, Unexplained last, with shares", function()
  local v = GM.New(F.src()):Insights("month")
  -- red under: Unexplained ranked by its amount, which would head the list
  assertEqual(ranked(v.from), "vendor 120,quests 90,unexplained 125")
  assertEqual(v.from[1].share, 120 / 335); assertEqual(v.from[3].share, 125 / 335)
  assertEqual(ranked(v.to), "repairs 20,travel 5"); assertEqual(v.to[2].share, 5 / 25)
end)

test("Gold Insights: Unexplained is the headline only when there is nothing else", function()
  local v = GM.New(F.src()):Insights("lastweek")
  assertEqual(ranked(v.from), "unexplained 130"); assertEqual(v.earned.label, "Unexplained")
  assertEqual(v.spent, nil); assertEqual(#v.to, 0)
end)

test("Gold Insights: profit by character leaves out who had none, and is no list for one", function()
  local m = GM.New(F.src())
  local v = m:Insights("month")
  assertEqual(#v.byChar, 2, "the warband bank made nothing of its own")
  assertEqual(v.byChar[1].key, A); assertEqual(v.byChar[1].copper, 280 * G)
  assertEqual(v.byChar[2].key, B_); assertEqual(v.byChar[2].copper, 30 * G)
  local one = m:Insights("month", A)
  assertEqual(#one.byChar, 0); assertEqual(one.profit, 280 * G)
end)

test("Gold Insights: a weekday's average is over how often it came, from seven days on", function()
  local src = F.src()
  src.weekStart = "monday"
  local m = GM.New(src)
  local v = m:Insights("month")
  assertEqual(v.weekdays[0], 575000, "Sundays 6, 13, 20 and 27"); assertEqual(v.weekdays[1], 200000)
  assertEqual(v.weekdays[2], 0)
  local week = m:Insights("week")
  assertEqual(week.days, 1); assertEqual(week.weekdays, nil)
end)

test("Gold Insights: came from less went to is the profit, for every period and holder", function()
  local m = GM.New(F.src())
  for _, p in ipairs(GM.LONG_PERIODS) do
    for _, h in ipairs({ "", A, B_, W }) do
      local v, sum = m:Insights(p, h ~= "" and h or nil), 0
      for _, r in ipairs(v.from) do sum = sum + r.copper end
      for _, r in ipairs(v.to) do sum = sum - r.copper end
      assertEqual(sum, v.profit, p .. " " .. h)
      assertEqual(v.profit, m:Change(p, h ~= "" and h or nil).profit)
    end
  end
end)

test("Gold Insights: a session is its own record; without one there is nothing", function()
  local v = GM.New(F.src()):Insights("session")
  assertEqual(v.profit, 30 * G); assertEqual(v.perDay, 30 * G)
  -- red under: the whole day's profit shown as the session's best day
  assertEqual(v.best.profit, 30 * G); assertEqual(v.best.day, "2026-12-28")
  local src = F.src(); src.session = nil
  assertEqual(GM.New(src):Insights("session"), nil)
  src = F.src(); src.session.at = F.at("2026-12-27", 23)
  assertEqual(GM.New(src):Insights("session").best, nil, "over midnight its days cannot be told apart")
end)

test("Gold Insights: no best day without a gain, and an empty record is zeros", function()
  local v = GM.New(F.src()):Insights("month", W)
  assertEqual(v.profit, 0); assertEqual(v.best, nil)
  v = GM.New({}):Insights("year")
  assertEqual(v.days, 0); assertEqual(v.perDay, 0); assertEqual(#v.from + #v.to + #v.byChar, 0)
end)

test("Gold Insights: the week grid sums the copper earned in each hour, own moves left out", function()
  local from, to = F.at("2026-12-01", 0), F.at("2026-12-29", 0)
  local g = GM.EarnGrid(ROWS, from, to)
  assertEqual(g.cells[1][11], 900000); assertEqual(g.max, 900000)
  local n = 0
  for _, hours in pairs(g.cells) do for _ in pairs(hours) do n = n + 1 end end
  assertEqual(n, 1, "the mail from an alt, the flight and the item are in no cell")
  assertEqual(GM.EarnGrid(ROWS, nil, nil).cells[1][9], 5 * G, "all time")
  assertEqual(next(GM.EarnGrid(ROWS, nil, nil, B_).cells), nil, "one character's alone")
end)

local function flat(grid)
  local out = {}
  for d = 0, 6 do
    for h = 0, 23 do out[#out + 1] = grid.cells[d] and grid.cells[d][h] or "-" end
  end
  return grid.max .. ":" .. table.concat(out, ",")
end

test("Gold Insights: the summary's week grid is the rows' in every period but a session", function()
  local rows = { gold("KILL", "IN", 3, F.at("2026-12-28", 0), B_), gold("KILL", "IN", 4, F.at("2026-12-27", 23)),
    gold("KILL", "IN", 6, F.at("2026-11-30", 23)), gold("SELL", "IN", 8, F.at("2026-12-21", 11)) }
  for _, r in ipairs(ROWS) do rows[#rows + 1] = r end
  local src = F.src()
  NS.Ledger.FillGoldHours(src.gold, rows)
  local m, TM = GM.New(src), NS.TimelineModel
  for _, p in ipairs(GM.LONG_PERIODS) do
    for _, h in ipairs({ "", A, B_ }) do
      local r, holder = m:Range(p), h ~= "" and h or nil
      local from, to = TM.DayStart(r.from), TM.DayStart(TM.NextDay(r.to))
      if p == "all" then from, to = nil, nil end
      if p ~= "session" then assertEqual(flat(m:EarnGrid(p, holder)), flat(GM.EarnGrid(rows, from, to, holder)), p .. " " .. h) end
    end
  end
  assertEqual(m:EarnGrid("today").first, "2026-11-02", "the first day on record, inside the period or not")
  assertEqual(m:EarnGrid("all", B_).first, "2026-12-28", "one character's own")
  assertEqual(GM.New({}):EarnGrid("all").first, nil)
end)

test("Gold Insights: a session's grid is read from its rows, from the minute it began", function()
  -- red under: the session read from the summary, which holds the whole hour (and the whole day)
  local at = F.at("2026-12-28", 10) + 1800
  local rows = { gold("KILL", "IN", 3, at - 60), gold("KILL", "IN", 4, at + 60) }
  local src = F.src(); src.session.at = at
  withPage(function()
    assertEqual(GN.week.cells[1][10], 4 * G); assertEqual(GN.week.max, 4 * G)
    assertEqual(GN.week.first, "2026-12-28")
  end, "session", nil, src, rows)
end)

-- ── the page ─────────────────────────────────────────────────────────────────────────────────

test("Gold Insights: a sub header of Insights with its controls beside it", function()
  assertEqual(B:HeaderOf(TAB), "InsightsGroup"); assertEqual(B:TabTitle(TAB), "Insights: Gold")
  assertEqual(B:SubHeaderKind(TAB), "inline"); assertTrue(B.HasGoldPage("insights"))
end)

test("Gold Insights: the five cards and the four lists", function()
  withPage(function()
    local c = GN.cards
    assertEqual(c[1].num:GetText(), signed(310 * G)); assertEqual(c[1].caption:GetText(), "profit")
    assertEqual(c[2].num:GetText(), signed(110714)); assertEqual(c[2].caption:GetText(), "average per day")
    assertEqual(c[3].num:GetText(), signed(130 * G)); assertEqual(c[3].caption:GetText(), "best day, 20 Dec")
    assertEqual(c[4].num:GetText(), coins(120 * G)); assertEqual(c[4].caption:GetText(), "most earned: Vendor")
    assertEqual(c[5].num:GetText(), coins(20 * G)); assertEqual(c[5].caption:GetText(), "most spent: Repairs")
    local bars = GN.bars.active
    assertEqual(#bars, 3 + 2 + 2 + 7)
    assertEqual(bars[1].label:GetText(), "Vendor"); assertEqual(bars[1].value:GetText(), coins(120 * G))
    assertEqual(bars[1].share:GetText(), "36%")
    assertEqual(bars[6].label:GetText(), (A:match("^[^-]+"))); assertEqual(bars[6].value:GetText(), signed(280 * G))
    assertEqual(bars[6].share:GetText(), "")
    assertEqual(join({ bars[8], bars[9], bars[10], bars[11], bars[12], bars[13], bars[14] },
      function(b) return b.label:GetText() end), "Mon,Tue,Wed,Thu,Fri,Sat,Sun")
    assertTrue(GN.note:IsShown())
    assertEqual(GN.note:GetText(), "Details by source since 27-Dec-2026; what came before is in Unexplained.")
    assertEqual(B._footer:GetText(), "Profit leaves out gold moved between your characters")
    assertEqual(B._dbFooter:GetText(), "Account total " .. coins(590 * G))
  end)
end)

test("Gold Insights: This year says where the record starts", function()
  withPage(function()
    assertEqual(GN.cards[1].caption:GetText(), "profit, since 6 Oct")
  end, "year")
end)

test("Gold Insights: Today has no weekdays, one character no list of characters", function()
  withPage(function()
    assertFalse(GN.heads.weekday:IsShown()); assertTrue(GN.heads.char:IsShown())
  end, "today")
  withPage(function()
    assertFalse(GN.heads.char:IsShown()); assertTrue(GN.heads.weekday:IsShown())
    assertEqual(GN.cards[1].num:GetText(), signed(280 * G))
  end, "month", A)
end)

test("Gold Insights: the bars of a list are on one scale and no list runs into the next", function()
  withPage(function()
    GN:Layout(1000)
    local bars = GN.bars.active
    assertEqual(bars[1].fill:GetWidth() / bars[3].fill:GetWidth(), 120 / 125, "Unexplained is the longest")
    -- A bar's texture shares its frame's anchors in the mock, so the headings tell where the lists stand.
    local function at(f)
      local p = f.__points[1]
      return type(p.relativeTo) == "number" and p.relativeTo or p.x, type(p.relativeTo) == "number" and p.relativePoint or p.y
    end
    local h = GN.heads
    local x1, y1 = at(h.from); local x2, y2 = at(h.to)
    assertEqual(y1, y2, "side by side"); assertTrue(x2 > x1 + 400 and x2 < 600)
    local _, y3 = at(h.char)
    assertTrue(y3 <= y1 - 3 * 19 - 16, "the second pair stands under the longer of the first")
  end)
end)

test("Gold Insights: a large sum with its silver and copper is drawn whole (LibKa0s#178)", function()
  -- The page draws its own bars, so it has no library column to widen: each list's column is its widest amount.
  -- red under: a cap on the value column.
  withPage(function()
    local big = 999999999 * G + 9999
    GN.lists = { { key = "from", rows = { { label = "Vendor", copper = big, text = coins(big), share = "100%", frac = 1,
      token = "sem.good" } } } }
    for _, bar in ipairs(GN.bars.active) do
      rawset(bar.value, "GetUnboundedStringWidth", function(fs) return T.textWidth(fs:GetText()) end)
    end
    GN:Layout(1000)
    local value = GN.bars.active[1].value
    local need = T.textWidth(coins(big))
    assertTrue(need > 110, "the case draws a sum that long")
    assertTrue(value:GetWidth() >= need, ("%d px in %d px"):format(need, value:GetWidth()))
    for _, fs in ipairs(GN.bars.active) do rawset(fs.value, "GetUnboundedStringWidth", nil) end
    for _, fs in ipairs(GN.bars.free) do rawset(fs.value, "GetUnboundedStringWidth", nil) end
  end)
end)

test("Gold Insights: When you earn gold is the week grid in coins, and says how far back it goes", function()
  withPage(function()
    if not GN.charts.renderHeatmap then return end
    assertTrue(GN.heads.heat:IsShown()); assertEqual(GN.heads.heat:GetText(), "When you earn gold")
    assertEqual(#GN.charts:Pool("heat").active, 168)
    assertEqual(GN.reach:GetText(), "Gold earned by the hour goes back to 02-Nov-2026.")
    assertEqual(GN.charts:Pool("heat").active[12]._tip[2], "Earned: " .. coins(90 * G), "Monday at 11")
  end)
  withPage(function()
    assertFalse(GN.heads.heat:IsShown()); assertFalse(GN.reach:IsShown())
    assertEqual(#GN.charts:Pool("heat").active, 0)
  end, "month", nil, nil, {})
end)

test("Gold Insights: a session's rows are read once until the history or the character moves, no other period's", function()
  withPage(function(ctl, model)
    local n, real = 0, GM.EarnGrid
    GM.EarnGrid = function(...) n = n + 1; return real(...) end
    local ok, err = pcall(function()
      ctl.period.onSelect("today"); GN:Refresh()
      assertEqual(n, 0, "the summary")
      assertTrue(GN.week == model:EarnGrid("today"), "worked out once per model")
      ctl.period.onSelect("session"); assertEqual(n, 1)
      GN:Refresh(); assertEqual(n, 1, "kept")
      ctl.char.onSelect(A); assertEqual(n, 2)
      local rev = NS.Database.Rev
      NS.Database.Rev = function() return -1, 0, 0 end
      GN:Refresh()
      NS.Database.Rev = rev
      assertEqual(n, 3)
    end)
    GM.EarnGrid = real
    if not ok then error(err, 0) end
  end)
end)

test("Gold Insights: its period and character are its own", function()
  withPage(function(ctl)
    local period, char = GT.state.period, GT.state.char
    assertEqual(ctl.period.text:GetText(), "Period: This month")
    assertEqual(join(ctl.period._options, function(o) return o.value end), table.concat(GM.LONG_PERIODS, ","))
    ctl.period.onSelect("today"); ctl.char.onSelect(B_)
    assertEqual(GN.state.period, "today"); assertEqual(GN.state.char, B_)
    -- red under: a page that shares the Gold tab's pick
    assertEqual(GT.state.period, period); assertEqual(GT.state.char, char)
    assertEqual(GN.cards[1].num:GetText(), signed(0))
  end)
end)

test("Gold Insights: nothing recorded says so, and recording off takes the page down", function()
  withPage(function()
    assertTrue(GN.empty:IsShown()); assertEqual(GN.empty:GetText(), "No gold was recorded in this period.")
    assertEqual(#GN.bars.active, 0); assertEqual(GN.cards[1].num:GetText(), signed(0))
    assertEqual(GN.cards[4].caption:GetText(), "most earned")
  end, "session", nil, { daily = {}, gold = {}, holdings = {}, session = false }, {})
  withPage(function()
    assertFalse(GN.empty:IsShown())
    NS.db.profile.settings.recordGold = false
    B:SelectTab(TAB)
    assertTrue(GN.pane.offMsg:IsShown()); assertFalse(GN.pane.body:IsShown())
    assertEqual(B._footer:GetText(), "")
  end)
end)

test("Gold Insights: without the chart library the cards stay and a line says why", function()
  withPage(function()
    local charts = GN.charts
    GN.charts = nil
    GN:Refresh()
    local said, shown = GN.empty:GetText(), GN.empty:IsShown()
    GN.charts = charts
    assertTrue(shown); assertTrue(said:find(NS.LIBKA0S_MISSING, 1, true) ~= nil)
    assertEqual(GN.cards[1].num:GetText(), signed(310 * G))
  end)
end)

test("Gold Insights: the export is one table by section", function()
  withPage(function()
    local tbl = GN.ExportTable()
    assertEqual(tbl.title, "Gold insights")
    assertEqual(join(tbl.columns, function(c) return c.label end), "Section,Label,Amount,Share")
    local sections, seen = {}, {}
    for _, r in ipairs(tbl.rows) do
      if not seen[r.section] then seen[r.section] = true; sections[#sections + 1] = r.section end
    end
    assertEqual(table.concat(sections, ","), "Summary,Where gold comes from,Where gold goes,"
      .. "Profit by character,Average profit by weekday,When you earn gold")
    assertEqual(tbl.columns[2].export(tbl.rows[6]), "Vendor"); assertEqual(tbl.columns[3].raw(tbl.rows[6]), 120 * G)
    assertEqual(tbl.columns[3].export(tbl.rows[6]), NS.Export.Money(120 * G))
    assertEqual(tbl.columns[4].export(tbl.rows[6]), "36%"); assertEqual(tbl.columns[4].export(tbl.rows[1]), "")
    assertEqual(tbl.rows[#tbl.rows].label, "Mon 11:00"); assertEqual(tbl.rows[#tbl.rows].copper, 90 * G)
    assertEqual(tbl.columns[2].export(tbl.rows[11]), A, "a character by its full name")
  end)
end)
