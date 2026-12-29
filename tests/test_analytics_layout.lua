local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

-- Characterization of the Insights render path: Analytics:LayoutCharts and the LibKa0s-Charts-1.0
-- renderers and widget factories behind it, driven headless over fixture histories and snapshotted.
-- LibKa0s#66 moved the renderers there and rewrote the golden file once: level strip labels in a
-- shorter band, wider strip columns, labels cut with "..." inside the cap.
--
-- Written before modules/Analytics.lua was split three ways and LayoutCharts brought under CCN 15
-- (GI-LH-01 / GI-LH-02, LootHistory#32). Nothing else in the suite drew a chart: Analytics:Attach
-- never ran headless, so a section dropped or reordered by the refactor would have passed every
-- case. The golden file, tests/analytics_golden.txt (read by tests/golden.lua), was generated from the pre-split code and is
-- never regenerated to make a refactor pass; a deliberate render change rewrites it in its own
-- commit and says so.
--
-- What is observable through the kit's mock and therefore pinned: every pooled widget's texts,
-- text colors, hover strings, anchor and size (CreateTexture answers the frame itself, so a bar's
-- final size is its fill's, which is how each fraction shows), the last SetColorTexture each frame
-- received (recorded by the wrapper below), every header / divider / strip / panel's shown state
-- and anchor, the empty-state text, and the y cursor LayoutCharts returns.

local A = NS.Analytics
local mocks = T.mocks   -- addon chunks resolve WoW globals here, not in _G (tests/_kit/loader.lua)

-- ── fixtures ──────────────────────────────────────────────────────────────────────────────────
--
-- The histories live in tests/fixture_insights.lua, shared with tests/test_export.lua.

local FX = dofile("tests/fixture_insights.lua")
local richHistory, plainHistory, statsFor = FX.richHistory, FX.plainHistory, FX.statsFor

-- ── the harness: a private Insights instance on a recording mock ──────────────────────────────

local function recordingCreateFrame()
  local base = mocks.CreateFrame
  return function(...)
    local f = base(...)
    rawset(f, "SetColorTexture", function(self, r, g, b, a) self.__ct = { r, g, b, a }; return self end)
    -- A template face has a size in the client (sectionDivider scales it by 1.5); the mock's
    -- FontString answers nil for it, so a templated one is given the client's 12 here.
    local createFS = f.CreateFontString
    rawset(f, "CreateFontString", function(self, name, layer, template)
      local s = createFS(self, name, layer, template)
      if template then s.__fontSize = s.__fontSize or 12 end
      return s
    end)
    return f
  end
end

-- An instance that inherits every method from NS.Analytics but owns its own pane, so the live
-- module (and whatever other suites left on it) is untouched. Enable is stubbed for the build:
-- BuildCharts subscribes the real module to the bus, which is NS.StandUp's job, not this suite's.
local function newInstance()
  local inst = setmetatable({}, { __index = A })
  local savedCF, savedEnable = mocks.CreateFrame, A.Enable
  mocks.CreateFrame = recordingCreateFrame()
  A.Enable = function() end
  local ok, err = pcall(function()
    inst.content = mocks.CreateFrame("Frame")
    inst:BuildCharts(inst.content)
  end)
  mocks.CreateFrame, A.Enable = savedCF, savedEnable
  if not ok then error(err, 0) end
  return inst
end

local function layout(inst, stats, frames)
  local savedCF = mocks.CreateFrame
  local g = NS.db.global
  local savedRP = g.resetPrompt
  g.resetPrompt = nil                       -- the pre-ledger caveat is pinned by its own case
  mocks.CreateFrame = (frames or recordingCreateFrame)()
  inst.stats = stats
  local ok, y = pcall(inst.LayoutCharts, inst, -100, 780, 8)
  mocks.CreateFrame = savedCF
  g.resetPrompt = savedRP
  if not ok then error(y, 0) end
  return y
end

-- ── the snapshot ──────────────────────────────────────────────────────────────────────────────

local function num(v)
  if type(v) ~= "number" then return tostring(v) end
  local s = ("%.3f"):format(v)
  if s == "-0.000" then s = "0.000" end
  return s
end

local function color(c)
  if type(c) ~= "table" then return "-" end
  return num(c[1]) .. "," .. num(c[2]) .. "," .. num(c[3]) .. (c[4] and ("," .. num(c[4])) or "")
end

local function frameNames(inst)
  local names = { [inst.content] = "content" }
  for _, k in ipairs({ "dayStrip", "valueStrip", "hourStrip", "zonePanel", "itemPanel",
                       "itemValuePanel", "currencyStrip", "lootDivider", "currencyDivider" }) do
    names[inst[k]] = k
  end
  return names
end

local function point(f, names)
  local p = f.__lastPoint and f:__lastPoint()
  if not p then return "pt=-" end
  local rel = p.relativeTo
  local relName
  if type(rel) ~= "table" then relName = num(rel)       -- SetPoint(point, x, y): x lands here
  else relName = names[rel] or (rel == f and "self") or "frame" end
  return ("pt=%s>%s.%s(%s,%s)"):format(tostring(p.point), relName, tostring(p.relativePoint),
    num(p.x), num(p.y))
end

local function fs(label, f)
  if type(f) ~= "table" or not f.__isFontString then return "" end
  return (" %s=%q/%s%s"):format(label, tostring(f.__text), color(f.__color),
    f.__shown and "" or "(hidden)")
end

-- A hover as text: the heatmap's cells carry two lines, its labels a function asked at the hover.
local function tipText(v)
  if type(v) == "table" then return table.concat(v, "|") end
  if type(v) == "function" then return "function" end
  return tostring(v)
end

local function describe(o, names)
  local parts = { (o.__shown and "shown" or "hidden"), point(o, names),
    "w=" .. num(o:GetWidth()), "h=" .. num(o:GetHeight()), "ct=" .. color(o.__ct) }
  for _, k in ipairs({ "_tip" }) do
    if o[k] ~= nil then parts[#parts + 1] = k .. "=" .. ("%q"):format(tipText(o[k])) end
  end
  local s = table.concat(parts, " ")
  s = s .. fs("label", o.label) .. fs("value", o.value) .. fs("name", o.name)
    .. fs("count", o.count) .. fs("fs", o.fs) .. fs("axis", o.axis) .. fs("text", o.text)
  if o.segs then
    for i, seg in ipairs(o.segs) do
      if seg.__shown then
        s = s .. ("\n    seg%d %s w=%s h=%s ct=%s info=%q"):format(i, point(seg, names),
          num(seg:GetWidth()), num(seg:GetHeight()), color(seg.__ct), tostring(seg._tip))
      end
    end
  end
  return s
end

local function sortedKeys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys)
  return keys
end

local function snapshot(inst, y)
  local names = frameNames(inst)
  local out = { "y=" .. num(y) }
  for _, k in ipairs(sortedKeys(inst.headers)) do
    local h = inst.headers[k]
    out[#out + 1] = ("header %s %s %s%s"):format(k, h.__shown and "shown" or "hidden", point(h, names),
      fs("text", h))
  end
  for _, k in ipairs({ "lootDivider", "currencyDivider", "dayStrip", "valueStrip", "hourStrip",
                       "zonePanel", "itemPanel", "itemValuePanel", "currencyStrip" }) do
    out[#out + 1] = ("frame %s %s"):format(k, describe(inst[k], names))
  end
  local e = inst.emptyText
  out[#out + 1] = ("emptyText %s %s"):format(e.__shown and "shown" or "hidden", point(e, names))
  for _, k in ipairs(sortedKeys(inst.pool)) do
    local pool = inst.pool[k]
    out[#out + 1] = ("pool %s active=%d free=%d"):format(k, #pool.active, #pool.free)
    for i, o in ipairs(pool.active) do
      out[#out + 1] = ("  %s#%d %s"):format(k, i, describe(o, names))
    end
  end
  return table.concat(out, "\n")
end

local function counts(inst)
  local c = {}
  for k, pool in pairs(inst.pool) do c[k] = { NS.Pool.Counts(pool) } end
  return c
end

-- ── the golden master ─────────────────────────────────────────────────────────────────────────
--
-- tests/golden.lua reads and compares; the snapshots run to some 700 lines.

local assertGolden = dofile("tests/golden.lua").file("tests/analytics_golden.txt")

-- ── cases ─────────────────────────────────────────────────────────────────────────────────────

local rich = statsFor(richHistory())
local plain = statsFor(plainHistory())
local empty = statsFor({})

test("Insights layout: the fixtures exercise the branches they are meant to", function()
  assertTrue(rich.totals.records > 0 and rich.currencyTotals.events > 0, "rich has items and currency")
  local srcCount = 0
  for _ in pairs(rich.bySource) do srcCount = srcCount + 1 end
  assertTrue(srcCount > 9, "rich has more sources than a stacked bar has segments")
  local perChar = 0
  for _ in pairs(rich.charBySource["Alpha-Realm"]) do perChar = perChar + 1 end
  assertTrue(perChar > 9, "one character alone has more than nine sources (the Other collapse)")
  assertEqual(plain.currencyTotals.events, 0, "plain has no currency")
  assertEqual(plain.totals.totalValue, 0, "plain has no value")
  assertEqual(empty.totals.records, 0, "empty is empty")
end)

-- Cut under Retail's account words (T.retailWords): on WoW Forever the Warbound bar reads "Account Bound".
test("Insights layout: a full pass over items and currency matches the golden snapshot", T.ka0sDefault(T.retailWords(function()
  local inst = newInstance()
  local y = layout(inst, rich)
  assertGolden("rich", snapshot(inst, y))
end)))

test("Insights layout: a second pass re-acquires the same widgets and draws the same thing", function()
  local inst = newInstance()
  local y1 = layout(inst, rich)
  local first, c1 = snapshot(inst, y1), counts(inst)
  local y2 = layout(inst, rich)
  assertEqual(y2, y1, "the y cursor is stable")
  local c2 = counts(inst)
  for k, v in pairs(c1) do
    assertEqual(c2[k][1], v[1], k .. ": free count after the second pass")
    assertEqual(c2[k][2], v[2], k .. ": active count after the second pass")
  end
  assertEqual(snapshot(inst, y2), first, "the second pass draws byte-for-byte what the first did")
end)

test("Insights layout: items with no value and no currency, over a trimmed day range", T.ka0sDefault(function()
  local inst = newInstance()
  layout(inst, rich)                       -- dirty every pool first, so this pass recycles
  local y = layout(inst, plain)
  assertGolden("plain", snapshot(inst, y))
end))

test("Insights layout: an empty range hides every chart and shows the empty text", T.ka0sDefault(function()
  local inst = newInstance()
  layout(inst, rich)
  local y = layout(inst, empty)
  assertGolden("empty", snapshot(inst, y))
  assertEqual(y, -150, "the empty state reserves 50px under the cursor")
  assertTrue(inst.emptyText.__shown, "the empty text is shown")
end))

test("Insights layout: with no totals yet nothing is drawn, the empty text neither", function()
  local inst = newInstance()
  local y = layout(inst, nil)
  assertEqual(y, -100)
  -- red under: "No loot in this range." over the reading words (the owner, 2026-12-27)
  assertTrue(not inst.emptyText.__shown, "the empty text is hidden")
end)


test("Insights layout: a range with losses draws the gains-vs-losses section first", function()
  local T1 = 1600000000
  local stats = statsFor({
    { ts = T1, char = "A-Realm", classFile = "MAGE", itemID = 10, itemName = "Sword", quality = 4, source = "KILL", quantity = 1, vendorPrice = 100 },
    { ts = T1, char = "A-Realm", classFile = "MAGE", itemID = 11, itemName = "Potion", quality = 1, source = "CONSUME",
      dir = "OUT", kind = "ITEM", quantity = 5, vendorPrice = 10 },
    { ts = T1, char = "A-Realm", classFile = "MAGE", kind = "GOLD", itemName = "Gold", source = "REPAIR", dir = "OUT", quantity = 300 },
  })
  local inst = newInstance()
  local y = layout(inst, stats)
  local ui = inst.ledgerUI
  assertTrue(ui.divider.__shown, "the GAINS & LOSSES divider is shown")
  assertTrue(ui.headers.reason.__shown)
  assertEqual(#ui.pools.reason.active, 3)                 -- KILL, CONSUME, REPAIR
  assertTrue(inst.lootDivider.__shown, "the LOOT sections still draw for the gain")
  assertTrue(y < -100)
  -- Drawn above LOOT: the divider's anchor y is above the loot divider's.
  assertTrue(ui.divider:__lastPoint().y > inst.lootDivider:__lastPoint().y)
end)

-- LibKa0s#178 (R2-LH): a sum of gold with its silver and copper is drawn whole. The kit measures nothing, so each
-- value answers T.textWidth here; the count sections keep the library's own column.
local function measuredCreateFrame()
  local base = recordingCreateFrame()
  return function(...)
    local f = base(...)
    local createFS = f.CreateFontString
    rawset(f, "CreateFontString", function(...)
      local s = createFS(...)
      rawset(s, "GetUnboundedStringWidth", function(fontString) return T.textWidth(fontString.__text) end)
      return s
    end)
    return f
  end
end

test("Insights layout: the money sections draw a large sum whole, the count sections as before (LibKa0s#178)", function()
  -- red under: a money section without `valueW` (cut at the library's 92), or the by-character losses at 110.
  local big = 99999999 * 10000 + 9999
  local stats = statsFor({
    { ts = 1600000000, char = "A-Realm", holder = "A-Realm", classFile = "MAGE", itemID = 10, itemName = "Sword", quality = 4,
      source = "KILL", quantity = 1, vendorPrice = big },
    { ts = 1600000000, char = "B-Realm", holder = "B-Realm", classFile = "MAGE", itemID = 10, itemName = "Sword", quality = 4,
      source = "CONSUME", dir = "OUT", kind = "ITEM", quantity = 1, vendorPrice = big },
  })
  local inst = newInstance()
  layout(inst, stats, measuredCreateFrame)
  local function whole(what, bar)
    local text = bar.value.__text
    assertTrue(T.textWidth(text) > 110, what .. ": the case draws a sum that long: " .. T.coinLetters(text))
    assertTrue(bar.value:GetWidth() >= T.textWidth(text), ("%s: %d px in %d px"):format(what, T.textWidth(text), bar.value:GetWidth()))
    assertTrue(bar.value:GetWidth() <= A.K.MONEY_BARS.valueW, what .. ": no wider than asked")
  end
  whole("Value By Source", inst.pool.vsource.active[1])
  whole("Value By Character × Source", inst.pool.chvsource.active[1])
  for i, bar in ipairs(inst.ledgerUI.pools.char.active) do whole("Gains Vs Losses By Character " .. i, bar) end
  assertEqual(#inst.ledgerUI.pools.char.active, 2)
  for _, bar in ipairs(inst.ledgerUI.pools.reason.active) do assertEqual(bar.value:GetWidth(), 110, "a count keeps its column") end
  for _, key in ipairs({ "source", "char", "chsource" }) do
    local bar = inst.pool[key].active[1]
    assertEqual(bar.value:GetWidth(), T.textWidth(bar.value.__text) + 2, key .. ": a count's column fits its count")
  end
end)

test("Insights layout: only the money sections ask for a wider value column (LibKa0s#178)", function()
  local inst, asked = newInstance(), {}
  local ctx = inst.charts
  for name, at in pairs({ renderBarSection = 8, renderStackedBarSection = 7 }) do
    local real = ctx[name]
    rawset(ctx, name, function(self, pool, ...)
      local opts = select(at - 1, ...)
      if opts then
        for key, p in pairs(inst.pool) do if p == pool then asked[#asked + 1] = key .. " " .. opts.valueW end end
      end
      return real(self, pool, ...)
    end)
  end
  layout(inst, rich)
  table.sort(asked)
  assertEqual(table.concat(asked, ","), "chvsource 150,vsource 150")
end)

test("Insights layout: losses only — no empty text, no LOOT divider", function()
  local stats = statsFor({
    { ts = 1600000000, char = "A-Realm", classFile = "MAGE", kind = "GOLD", itemName = "Gold", source = "REPAIR", dir = "OUT", quantity = 300 },
  })
  local inst = newInstance()
  layout(inst, stats)
  assertTrue(not inst.emptyText.__shown)
  assertTrue(not inst.lootDivider.__shown)
  assertTrue(inst.ledgerUI.divider.__shown)
end)

-- The PROGRESS block (rep-appearance spec §6.1): drawn last, only when the range holds a reputation
-- or appearance row; its chrome is inst.progressUI, so the golden snapshot above does not move.
local function progressRows()
  local T1 = 1600000000
  return {
    { ts = T1, char = "A-Realm", classFile = "MAGE", holder = "A-Realm", kind = "REPUTATION", dir = "IN",
      factionID = 72, itemName = "Stormwind", itemType = "Reputation", quantity = 250, source = "QUEST" },
    { ts = T1, char = "A-Realm", classFile = "MAGE", holder = "A-Realm", kind = "REPUTATION", dir = "IN",
      factionID = 21, itemName = "Booty Bay", itemType = "Reputation", quantity = 40, source = "KILL" },
    { ts = T1, char = "A-Realm", classFile = "MAGE", holder = "A-Realm", kind = "APPEARANCE", dir = "IN",
      sourceID = 77, itemID = 2589, itemName = "Linen Robe", itemType = "Appearance", quantity = 1, newLook = true,
      source = "KILL" },
  }
end

test("Insights layout: a reputation-only range draws the PROGRESS block alone, not the empty text", function()
  local inst = newInstance()
  layout(inst, statsFor(progressRows()))
  local ui = inst.progressUI
  assertTrue(not inst.emptyText.__shown, "a progress range is not empty")
  assertTrue(not inst.lootDivider.__shown, "no loot in the range")
  assertTrue(ui.divider.__shown and ui.headers.faction.__shown and ui.headers.looks.__shown)
  assertEqual(#ui.pools.faction.active, 2, "one back-to-back bar per faction")
  local ir, ig, ib = NS.SkinColor("sem.info")
  local bar = ui.pools.faction.active[1]
  assertEqual(bar._fullLabel, "Stormwind", "the bigger total first")
  local lr, lg, lb = bar.label:GetTextColor()
  assertEqual(lr, ir); assertEqual(lg, ig); assertEqual(lb, ib)
  assertEqual(#ui.looksPool.active, 1, "one appearances bar for the one character")
end)

test("Insights layout: PROGRESS is laid out after LOOT, and is hidden for an item-only range", function()
  local inst = newInstance()
  local h = richHistory()
  for _, r in ipairs(progressRows()) do h[#h + 1] = r end
  layout(inst, statsFor(h))
  assertTrue(inst.progressUI.divider.__shown)
  assertTrue(inst.progressUI.divider:__lastPoint().y < inst.lootDivider:__lastPoint().y, "drawn below LOOT")
  layout(inst, rich)
  assertTrue(not inst.progressUI.divider.__shown, "no progress rows, no PROGRESS block")
  assertTrue(not inst.progressUI.headers.faction.__shown and not inst.progressUI.headers.looks.__shown)
  assertEqual(#inst.progressUI.pools.faction.active, 0)
end)

-- ── the heatmap (LH-12; LibKa0s#169, ChartsHeatmap minor 1) ──────────────────────────────────

test("Insights heatmap: the week grid reads Monday first, by hour, with its hovers", function()
  -- red under: no Analytics._weekGrid, a Sunday-first week, or hours counted from 1.
  local grid = A._weekGrid({ cells = { [1] = { [18] = 2 }, [0] = { [0] = 1 } }, what = "Gains",
    few = "Fewer", many = "More", tip = "tip" })
  assertEqual(#grid.rows, 7); assertEqual(grid.rows[1], "Mon"); assertEqual(grid.rows[7], "Sun")
  assertEqual(grid.cols, 24); assertEqual(grid.max, 2)
  assertEqual(grid.count(1, 19), 2); assertEqual(grid.count(7, 1), 1); assertEqual(grid.count(3, 5), 0)
  assertEqual(grid.colLabel(1), "00"); assertEqual(grid.colLabel(7), "06"); assertEqual(grid.colLabel(8), nil)
  local info = grid.info(1, 19, 2)
  assertEqual(info[1], "Monday 18:00 to 18:59"); assertEqual(info[2], "Gains: 2")
  assertEqual(table.concat(grid.rowTip(7), "|"), "Sunday|Gains: 1")
  assertEqual(table.concat(grid.colTip(19), "|"), "18:00 to 18:59|Gains: 2")
  assertEqual(grid.legend.few .. grid.legend.many .. grid.legend.tip, "FewerMoretip")
  local coins = A._weekGrid({ cells = {}, max = 5, what = "Gold", format = function(n) return n .. "g" end })
  assertEqual(coins.max, 5, "a max given is kept"); assertEqual(coins.info(1, 1, 3)[2], "Gold: 3g")
end)

test("Insights heatmap: When you loot follows Loot By Weekday, 168 cells, and hides with nothing to draw", function()
  -- red under: the section missing or out of place, an empty heading left up, or an old library raising.
  local inst = newInstance()
  local y = layout(inst, rich)
  local heat, weekday = inst.headers.heat, inst.headers.weekday
  assertTrue(heat.__shown, "the heading is shown"); assertEqual(heat:GetText(), "When you loot")
  assertEqual(#inst.pool.heat.active, 168)
  assertTrue(heat:__lastPoint().y < weekday:__lastPoint().y, "under Loot By Weekday")
  assertTrue(heat:__lastPoint().y > inst.itemPanel:__lastPoint().y, "over the ranked lists")
  layout(inst, empty)
  assertTrue(not heat.__shown, "an empty range draws no heading"); assertEqual(#inst.pool.heat.active, 0)
  inst.charts.renderHeatmap = false
  local without = layout(inst, rich)
  assertTrue(not heat.__shown, "a library without the heatmap hides the section")
  assertTrue(without > y, "and takes no room")
end)

test("Insights heatmap: a two-line hover gives when, then how much", function()
  -- red under: showTip passing the first line alone.
  local inst = newInstance()
  layout(inst, rich)
  local cell
  for _, f in ipairs(inst.pool.heat.active) do if f._level > 0 then cell = f; break end end
  local got = {}
  local C = NS.Compat
  local saved = C.ShowTextTooltip
  C.ShowTextTooltip = function(_, title, body) got = { title, body } end
  local ok, err = pcall(cell.__scripts.OnEnter, cell)
  C.ShowTextTooltip = saved
  assertTrue(ok, tostring(err))
  assertEqual(got[1], "Tuesday 07:00 to 07:59"); assertEqual(got[2], "Gains: 4")
end)

-- Smoke LED-9, the Insights half: the same class of leak the Timeline case looks for. Every region
-- the chart chrome and a full layout make (cards' strips, legends, panels, the gains-vs-losses
-- section) is traced to its owner, and with the instance's root hidden none may still read visible.
local RT = dofile("tests/region_trace.lua")

test("Insights layout: nothing it draws stays visible once its pane is hidden (LED-9)", function()
  local T1 = 1600000000
  local history = richHistory()
  history[#history + 1] = { ts = T1, char = "Alpha-Realm", classFile = "WARRIOR", itemID = 11, itemName = "Potion",
    quality = 1, source = "CONSUME", dir = "OUT", kind = "ITEM", quantity = 5, vendorPrice = 10 }
  history[#history + 1] = { ts = T1, char = "Beta-Realm", classFile = "MAGE", kind = "GOLD", itemName = "Gold",
    source = "REPAIR", dir = "OUT", quantity = 300 }
  local stats = statsFor(history)
  local inst = setmetatable({}, { __index = A })
  local root
  local savedEnable, savedCF, g = A.Enable, mocks.CreateFrame, NS.db.global
  local savedRP = g.resetPrompt
  -- The recording mock first, as newInstance builds on it (a templated face has the client's size).
  A.Enable, g.resetPrompt, mocks.CreateFrame = function() end, nil, recordingCreateFrame()
  local ok, err = pcall(function()
    local made = RT.Trace(function()
      root = mocks.CreateFrame("Frame")
      inst.content = mocks.CreateFrame("Frame", nil, root)
      inst:BuildCharts(inst.content)
      inst.stats = stats
      inst:LayoutCharts(-100, 780, 8)
    end)
    assertTrue(inst.ledgerUI.divider.__shown, "the gains-vs-losses section drew")
    assertTrue(RT.ShownText(made) > 0, "Insights drew labels while its pane was shown")
    root:Hide()
    local leaks = RT.Leaks(made)
    assertEqual(#leaks, 0, "pane hidden, still visible: " .. table.concat(leaks, ", "))
  end)
  A.Enable, g.resetPrompt, mocks.CreateFrame = savedEnable, savedRP, savedCF
  if not ok then error(err, 0) end
end)

-- The hover lines stay core/Compat.lua's, in the token each widget always used. red under: the
-- library's default tooltip, or one token for every widget. Re-pinned by AD-92-LH (LibKa0s#92):
-- every mark, the strip column included, is a body element whose line goes through ShowLineTooltip
-- and is placed by the Charts context (a function place, ctx:PlaceTip), where it was pinned beside
-- the cursor (the retired ShowCursorTooltip) and a strip column sat above itself.
-- The next case hovers the same instance's marks again, through the real placer: one instance for
-- both, because every instance this suite builds stays on the heap until the run ends (the leak gate).
local hoverInst

test("Insights layout: each widget's hover goes through Compat in its own token", function()
  local inst = newInstance()
  hoverInst = inst
  layout(inst, rich)
  local C, seen = NS.Compat, {}
  local line = C.ShowLineTooltip
  C.ShowLineTooltip = function(_, text, token, place) seen[#seen + 1] = { place, text, token } end
  local bar = inst.pool.source.active[1]
  local seg = inst.pool.chsource.active[1].segs[1]
  local row = inst.pool.zone.active[1]
  local chip = inst.pool.sourceleg.active[1]
  local col = inst.pool.day.active[1]
  local ok, err = pcall(function()
    for _, w in ipairs({ bar, seg, row, chip, col }) do w:GetScript("OnEnter")(w) end
  end)
  C.ShowLineTooltip = line
  if not ok then error(err, 0) end
  assertEqual(#seen, 5, "every widget hovered through ShowLineTooltip")
  assertEqual(seen[1][3], "gtip.title", "a bar's label")
  assertEqual(seen[2][3], "gtip.value", "a segment")
  assertEqual(seen[3][3], "gtip.value", "a list row")
  assertEqual(seen[4][3], "gtip.body", "a legend chip")
  assertEqual(seen[5][3], "gtip.value", "a strip column")
  for i, s in ipairs(seen) do
    assertEqual(type(s[1]), "function", "widget " .. i .. " is placed by the Charts context's PlaceTip")
  end
  assertTrue(seen[1][2]:find(":  ", 1, true) ~= nil, "the hover states the value")
end)

-- AD-92-LH: a chart mark's tooltip is placed by ctx:PlaceTip (beside the window group), and a
-- gains-vs-losses bar's beside the window, never at the cursor. red under: ShowCursorTooltip, or the
-- ledger bars' old ANCHOR_CURSOR.
test("Insights layout: a chart mark and a gains-vs-losses bar open their tooltips beside the window", function()
  local tipSpy = dofile("tests/tip_spy.lua")(NS, mocks)
  local inst = hoverInst or newInstance()
  hoverInst = nil
  layout(inst, rich)
  local ctx, placed = inst.charts, {}
  local real = ctx.PlaceTip
  ctx.PlaceTip = function(self, tt, owner) placed[#placed + 1] = owner; return real(self, tt, owner) end
  local bar = inst.pool.source.active[1]
  local col = inst.pool.day.active[1]
  local ok, err = pcall(function()
    for _, w in ipairs({ bar, col }) do
      mocks.GameTooltip:Hide()
      tipSpy.assertBody(tipSpy(function() w:GetScript("OnEnter")(w) end), w, "a chart mark")
      assertTrue(placed[#placed] == w, "ctx:PlaceTip placed the mark's tooltip")
    end
  end)
  ctx.PlaceTip = real
  if not ok then error(err, 0) end
  local T1 = 1600000000
  local stats = statsFor({
    { ts = T1, char = "A-Realm", classFile = "MAGE", kind = "GOLD", itemName = "Gold", source = "REPAIR", dir = "OUT", quantity = 300 },
  })
  layout(inst, stats)                       -- a second pass on the same instance draws the ledger
  local lb = inst.ledgerUI.pools.reason.active[1]
  assertTrue(lb ~= nil, "a gains-vs-losses bar drew")
  mocks.GameTooltip:Hide()
  tipSpy.assertBody(tipSpy(function() lb:GetScript("OnEnter")(lb) end), lb, "a gains-vs-losses bar")
  mocks.GameTooltip:Hide()
end)

-- A library-absent install: Attach says so and every later call does nothing. red under: Attach
-- reaching Charts:New, or a content frame left for Refresh to walk.
test("Insights layout: without LibKa0s-Charts-1.0 the tab says so and draws nothing", function()
  local inst = setmetatable({}, { __index = A })
  local lib = A._chartsLib
  local pane = mocks.CreateFrame("Frame")
  A._chartsLib = nil
  local ok, err = pcall(function()
    inst:Attach(pane)
    inst:Refresh(); inst:Layout(); inst:Reskin()
  end)
  A._chartsLib = lib
  if not ok then error(err, 0) end
  assertTrue(rawget(inst, "content") == nil, "no content frame")
  assertTrue(rawget(inst, "cards") == nil, "no cards")
end)
