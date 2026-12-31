-- tests/test_formats.lua -- Date format and Time format (settings review 2026-12-31, D-15): the two
-- rows' defaults and choices, what core/Util.lua writes under each, where the form reaches (the History
-- table, its day headings and Time column, the farm windows, the Timeline) and where it must not (the
-- exports). Every case puts both settings and the resolved forms back.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local U, C, B, BT = NS.Util, NS.Constants, NS.Browser, NS.BrowserTable

-- 27 November 2026, 15:04 by the machine's own clock, so no time zone moves it.
local TS = os.time({ year = 2026, month = 11, day = 27, hour = 15, min = 4, sec = 0 })
local DAY, CLOCK = "settings.dateFormat", "settings.timeFormat"

local function pick(day, clock)
  assertTrue(NS.Schema:Set(DAY, day)); assertTrue(NS.Schema:Set(CLOCK, clock))
end

--- `fn()` with the forms as shipped before and after.
local function forms(fn)
  local s = NS.db.profile.settings
  local day, clock = s.dateFormat, s.timeFormat
  pick("dd-mmm-yyyy", "24h")
  local ok, err = pcall(fn)
  s.dateFormat, s.timeFormat = day, clock
  U.ResolveFormats()
  if not ok then error(err, 0) end
end

test("Formats: the two rows default to the first of each list, today's forms", function()
  -- red under: a default that is not what every window drew before the rows, or a list out of step.
  local day, clock = NS.Schema:FindRow(DAY), NS.Schema:FindRow(CLOCK)
  assertEqual(day.default, C.DATE_FORMATS[1].value); assertEqual(clock.default, C.TIME_FORMATS[1].value)
  assertEqual(NS.defaults.profile.settings.dateFormat, day.default)
  assertEqual(NS.defaults.profile.settings.timeFormat, clock.default)
  assertEqual(day.group .. "/" .. day.subgroup, "Interface/History window"); assertEqual(clock.subgroup, day.subgroup)
  forms(function()
    assertEqual(U.FormatDate(TS), "27-Nov-2026"); assertEqual(U.FormatClock(TS), "15:04")
  end)
end)

test("Formats: each choice writes its own form", function()
  -- red under: a choice whose pattern swaps day and month, or that leaves the last form in place.
  forms(function()
    local want = { ["dd-mmm-yyyy"] = "27-Nov-2026", ["yyyy-mm-dd"] = "2026-11-27",
      ["dd/mm/yyyy"] = "27/11/2026", ["mm/dd/yyyy"] = "11/27/2026" }
    for _, o in ipairs(C.DATE_FORMATS) do
      NS.Schema:Set(DAY, o.value)
      assertEqual(U.FormatDate(TS), want[o.value], o.value)
    end
    NS.Schema:Set(CLOCK, "12h")
    assertEqual(U.FormatClock(TS), "03:04 PM")
  end)
end)

test("Formats: a stored word the list does not have falls back to the first", function()
  -- red under: ResolveFormats indexing a nil entry. The profile change is tests/test_profiles.lua's.
  forms(function()
    pick("yyyy-mm-dd", "12h")
    local s = NS.db.profile.settings
    s.dateFormat, s.timeFormat = "roman", nil
    assertTrue(U.ResolveFormats())
    assertEqual(U.FormatDate(TS), "27-Nov-2026"); assertEqual(U.FormatClock(TS), "15:04")
  end)
end)

test("Formats: a full date written its own way keeps it until another form is picked", function()
  -- red under: the farm windows and the Timeline moved off "27 Nov 2026" at the default.
  forms(function()
    assertEqual(NS.FarmModel.FullDay(TS), "27 Nov 2026")
    pick("dd/mm/yyyy", "24h")
    assertEqual(NS.FarmModel.FullDay(TS), "27/11/2026")
    assertEqual(NS.FarmModel.DayLabel(TS), "27 Nov", "a short day label keeps its own form")
  end)
end)

test("Formats: the exports keep their own forms", function()
  -- red under: an export built on FormatDate or FormatClock, which a setting now moves.
  forms(function()
    local rows = { { ts = TS, itemID = 1, quality = 4, quantity = 1, source = "KILL", char = "A", itemName = "X" } }
    local stock = NS.Export:CSV(rows)
    assertTrue(stock:find("27-Nov-2026,15:04", 1, true) ~= nil, stock)
    pick("mm/dd/yyyy", "12h")
    assertEqual(NS.Export:CSV(rows), stock)
  end)
end)

test("Formats: the open History window follows both, with its Time column and its narrowest width", function()
  -- red under: the display list kept (a day heading in the old form), or a column too narrow for the
  -- 12-hour clock, whose text would wrap onto a second line.
  local s, savedHist = NS.db.profile.settings, NS.db.global.history
  local vis, group, filter = s.visibility, BT.groupBy, BT.filter
  forms(function()
    s.visibility = "always"
    NS.db.global.history = { { ts = TS, itemID = 1, quality = 4, quantity = 1, source = "KILL", char = "A", itemName = "X" } }
    NS.Database:FireHistoryChanged()
    local ok, err = pcall(function()
      B:Enable()
      B:Show(); B:SelectTab("History")
      BT.filter = {}
      BT:SetGroupBy("day"); BT:Refresh()
      local f, narrow = B:GetWindow(), B:MinWidth()
      f:SetSize(narrow, 500)
      assertEqual(f.__resizeBounds[1], narrow)
      pick("yyyy-mm-dd", "12h")
      BT.filter = {}; BT:Refresh()
      local head = BT.displayList[1]
      assertTrue(tostring(head.label or head.text):find("2026%-11%-27") ~= nil, "the day heading: " .. tostring(head.label or head.text))
      assertEqual(B:MinWidth(), narrow + 18); assertEqual(f.__resizeBounds[1], narrow + 18)
      assertEqual(f:GetWidth(), narrow + 18, "a window at the old floor grows to the new one")
      pick("yyyy-mm-dd", "24h")
      assertEqual(B:MinWidth(), narrow); assertEqual(f.__resizeBounds[1], narrow)
    end)
    BT:SetGroupBy(group); BT.filter = filter
    B:Hide()
    s.visibility = vis
    NS.db.global.history = savedHist
    NS.Database:FireHistoryChanged()
    if not ok then error(err, 0) end
  end)
end)

test("Formats: a pick sends one settings message, `format`, and no farm or gold reason", function()
  -- red under: a row with no message, so the farm windows and the gold pages keep the old form.
  forms(function()
    local sent, real = {}, NS.bus.SendMessage
    NS.bus.SendMessage = function(self, msg, reason, ...)
      if msg == NS.MSG.SETTINGS_CHANGED then sent[#sent + 1] = tostring(reason) end
      return real(self, msg, reason, ...)
    end
    local ok, err = pcall(NS.Schema.Set, NS.Schema, DAY, "yyyy-mm-dd")
    NS.bus.SendMessage = real
    assertTrue(ok, err)
    assertEqual(table.concat(sent, ","), "format")
    assertFalse(U.ResolveFormats(), "nothing left to resolve after the row's own onChange")
  end)
end)
