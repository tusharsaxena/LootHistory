local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse

-- The Gold tab's Income & Expenses page (#60, spec 7.5; modules/GoldIncome.lua). The amounts by source are
-- the model's (tests/test_gold_model.lua); this suite pins the rows and their bars, the total, what moved
-- between your own characters, the line on how far back the details go, the shared period and the export.

local F = dofile("tests/gold_support.lua")
local A, G = F.A, F.G
local B, GT, GI, GM = NS.Browser, NS.GoldTab, NS.GoldIncome, NS.GoldModel
local TAB = "Gold Income"

local function join(list, fn)
  local out = {}
  for i, e in ipairs(list) do out[i] = fn(e) end
  return table.concat(out, ",")
end

local function withPage(fn, period, char, over)
  local s, key = NS.db.profile.settings, NS.Util.PlayerKey
  local saved = { s.visibility, s.recordGold, GM.Live, GT.state.period, GT.state.char }
  local model = GM.New(F.src(over))
  s.visibility = "always"
  GM.Live = function() return model end
  NS.Util.PlayerKey = function() return A end
  GT.state.period, GT.state.char = period, char
  local ok, err = pcall(function() B:Show(); B:SelectTab(TAB); fn(B._tabSpec(TAB).bar.controls, model) end)
  s.visibility, s.recordGold = saved[1], saved[2]
  GM.Live, GT.state.period, GT.state.char = saved[3], saved[4], saved[5]
  NS.Util.PlayerKey = key
  B:SelectTab("History"); B:Hide()
  if not ok then error(err, 0) end
end

test("Gold Income: one row per source with an amount, on one scale of bars", function()
  local rows, by = GI.Rows(GM.New(F.src()):Sources("year")), {}
  assertEqual(join(rows, function(r) return r.key end), "quests,vendor,repairs,travel,unexplained")
  for _, r in ipairs(rows) do by[r.key] = r end
  assertEqual(by.vendor.rightFrac, 120 / 225); assertEqual(by.vendor.leftFrac, 0)
  assertEqual(by.unexplained.rightFrac, 1, "the largest amount fills its half")
  assertEqual(by.repairs.leftFrac, 20 / 225); assertEqual(by.repairs.rightFrac, 0)
  assertEqual(by.repairs.net, -20 * G)
end)

test("Gold Income: the total adds up to the period's profit", function()
  local total = GI.Total(GM.New(F.src()):Sources("year"))
  assertEqual(total.i, 435 * G); assertEqual(total.o, 25 * G); assertEqual(total.net, 410 * G)
  local rows = GI.Rows(GM.New(F.src()):Sources("today"))
  assertEqual(rows[#rows].key, "unexplained"); assertEqual(rows[#rows].o, 5 * G)
  assertEqual(#GI.Rows(nil), 0, "a session with no record has no rows")
end)

test("Gold Income: what moved between your characters is listed apart, with the addon's words", function()
  local own = GI.OwnMoves(GM.New(F.src()):Sources("month", A))
  assertEqual(join(own, function(m) return m.label end),
    NS.Constants.SourceLabel.WARBAND_DEPOSIT .. "," .. NS.Constants.SourceLabel.ALT_MAIL)
  assertEqual(own[1].o, 50 * G); assertEqual(own[1].i, 0); assertEqual(own[2].o, 10 * G)
  assertEqual(GI.OwnText(own[2]), own[2].label .. ": " .. NS.Compat.CoinMarkup(10 * G) .. " out")
  assertEqual(GI.OwnText({ label = "X", i = 2, o = 1 }),
    "X: " .. NS.Compat.CoinMarkup(1) .. " out, " .. NS.Compat.CoinMarkup(2) .. " in")
end)

test("Gold Income: a period older than the record says since when, and for one character what that hides", function()
  local m = GM.New(F.src())
  local since = "Details by source since 27-Dec-2026"
  assertEqual(GI.Note(m:Sources("year")), since .. "; what came before is in Unexplained.")
  assertEqual(GI.Note(m:Sources("month", A), A), since .. "; what came before is in Unexplained. "
    .. "Moves to your other characters before then cannot be told apart.")
  assertEqual(GI.Note(m:Sources("today")), nil)
end)

test("Gold Income: the columns never overlap and the bar takes the room that is left", function()
  local widths = { label = 90, o = 110, i = 120, net = 130 }
  for _, w in ipairs({ 700, 1100 }) do
    local x, layout = 0, GI.ColumnLayout(w, widths)
    assertEqual(join(layout, function(c) return c.key end), "label,o,bar,i,net")
    for _, c in ipairs(layout) do assertEqual(c.x, x); x = x + c.w end
    assertEqual(x, w)
    assertTrue(layout[3].w >= 100)
  end
end)

test("Gold Income: the page draws a row a source with its bar, the total and the moves", function()
  withPage(function()
    local rows = GI.table.rows.active
    assertEqual(#rows, 6)
    assertEqual(rows[1].cells.label:GetText(), "Quests")
    -- red under: a plus and a minus on columns that say Income and Expenses; the board signs Net alone
    assertEqual(rows[1].cells.i:GetText(), NS.SkinEscape("sem.goodAlt") .. NS.Compat.CoinMarkup(90 * G) .. "|r")
    assertEqual(rows[3].cells.o:GetText(), NS.SkinEscape("sem.badAlt") .. NS.Compat.CoinMarkup(20 * G) .. "|r")
    assertEqual(rows[1].cells.o:GetText(), NS.LedgerFormat.SignedMoney(0), "none is a dash")
    assertTrue(rows[1].bar:IsShown())
    assertEqual(rows[6].cells.label:GetText(), "Total"); assertFalse(rows[6].bar:IsShown(), "the total has no bar")
    assertEqual(rows[6].cells.net:GetText(), NS.LedgerFormat.SignedMoney(410 * G))
    assertTrue(GI.ownTitle:IsShown()); assertEqual(GI.ownTitle:GetText(), "Between your characters (not counted)")
    assertEqual(#GI.ownLines.active, 2); assertTrue(GI.note:IsShown())
    assertEqual(B._footer:GetText(), "Details by source since 27-Dec-2026")
  end, "year")
end)

test("Gold Income: with no moves there is no heading, and an empty period says so", function()
  withPage(function()
    assertFalse(GI.ownTitle:IsShown()); assertFalse(GI.note:IsShown())
    assertEqual(#GI.table.rows.active, 0); assertTrue(GI.empty:IsShown())
    assertEqual(B._footer:GetText(), "No days recorded")
  end, "today", nil, { gold = {}, daily = {}, holdings = {} })
end)

test("Gold Income: the row hover explains Unexplained and Untracked alone", function()
  assertEqual(GI.HINT.unexplained, "Gold that changed without a record: before details were kept, or while the addon was off.")
  assertEqual(GI.HINT.untracked, "Gold that changed while this character was not being watched.")
  assertEqual(GI.HINT.vendor, nil)
end)

test("Gold Income: its period and character are the Gold tab's", function()
  -- red under: a page with its own pick, so Summary's footer and this page speak of two periods.
  withPage(function(ctl)
    local offered = join(ctl.period._options, function(o) return o.value end)
    assertEqual(offered, table.concat(GM.LONG_PERIODS, ","))
    assertEqual(ctl.period.text:GetText(), "Period: This month")
    ctl.period.onSelect("today"); assertEqual(GT.state.period, "today")
    assertEqual(#GI.table.rows.active, 4); assertEqual(GI.table.rows.active[1].cells.label:GetText(), "Quests")
    ctl.char.onSelect(A); assertEqual(GT.state.char, A)
    B:SelectTab("Gold Summary")
    assertEqual(B._tabSpec("Gold Summary").bar.controls.char.text:GetText(), ctl.char.text:GetText())
  end, "month")
end)

test("Gold Income: the bars have no track behind them", function()
  -- red under: the Insights bars' track left on, a gray band across every row (the owner, 2026-12-29).
  -- The mock's texture is its frame, so the shared bar is stood in for.
  local AL, calls = NS.Analytics._ledger, {}
  local make = AL.MakeBar
  AL.MakeBar = function()
    return { track = { Hide = function() calls[#calls + 1] = "track hidden" end },
      EnableMouse = function(_, on) calls[#calls + 1] = "mouse " .. tostring(on) end }
  end
  local ok, err = pcall(GI.NewBar, {})
  AL.MakeBar = make
  assertTrue(ok, tostring(err))
  assertEqual(table.concat(calls, ","), "track hidden,mouse false")
end)

test("Gold Income: Record gold off takes the page down", function()
  withPage(function()
    NS.db.profile.settings.recordGold = false
    B:SelectTab(TAB)
    assertTrue(GI.pane.offMsg:IsShown()); assertFalse(GI.pane.body:IsShown())
  end, "year")
end)

test("Gold Income: the export lists the sources, the moves and the total", function()
  withPage(function()
    local tbl = GI.ExportTable()
    assertEqual(tbl.title, "Gold income and expenses")
    assertEqual(join(tbl.columns, function(c) return c.label end), "Source,Expenses,Income,Net")
    assertEqual(join(tbl.rows, tbl.columns[1].export), "Quests,Vendor,Repairs,Travel,Unexplained,Total,Moved: "
      .. NS.Constants.SourceLabel.WARBAND_DEPOSIT .. ",Moved: " .. NS.Constants.SourceLabel.ALT_MAIL)
    assertEqual(tbl.columns[3].raw(tbl.rows[6]), 435 * G)
    assertEqual(tbl.columns[2].export(tbl.rows[3]), NS.Export.Money(20 * G))
  end, "year")
end)
