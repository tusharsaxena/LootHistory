-- tests/test_skin_insights.lua — Insights, the Timeline, Holdings and the AH price table on the skin
-- (LH-04; core/SkinSetup.lua's NS.Skin over LibKa0s-Skin-1.0, skinning-§3).
--
-- What this pins: on Ka0s Default each of these surfaces draws the values it drew before the skin
-- engine (the KPI cards and list panels call for call through the skin's Card and Panel, the chart
-- chrome, the series palette, the signed escapes' bytes, the toggle, the Holdings rows, the AH
-- table's colors and ticks), with one exception since LibKa0s#63: the bars of data wear the skin's
-- bar texture (Ka0s Default's `bar.texture` is the "Ka0s Default" bar LibKa0s Media minor 9 ships
-- and registers, SkinDefs minor 14; pinned below against the vendored LibSharedMedia itself) in the
-- colors they had, a skin switch repaints them live with no reload (the pooled widgets on
-- the free list too, the palette and the meaning colors synced, the markup rebuilt, the parked AH
-- host repainted), and Ka0s Default puts them back. tests/analytics_golden.txt and
-- tests/panel_auction_golden.txt pin the Ka0s Default render itself.
--
-- THE PAINT RECORDER. As tests/test_skin_table.lua: the shared mock's CreateTexture answers the
-- frame itself, so each surface is built FRESH under the kit's opt-in recorder
-- (tests/_kit/mock_paint.lua) on the live module, whose build fields are put back afterwards, with
-- the recorder restored and the skin reset to Ka0s Default whatever the case raised.
--
-- After tests/test_skin_table.lua, whose reset this file repeats for the same reason.

local T = _G.LH_TEST
local NS, mocks = T.NS, T.mocks
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

local Skin = mocks.LibStub("LibKa0s-Skin-1.0")
local OptionsLib = mocks.LibStub("LibKa0s-Options-1.0")
local installPaint = dofile("tests/_kit/mock_paint.lua")
local PS = dofile("tests/panel_support.lua")
local OWNER = "LootHistory"
local SW = dofile("tests/skin_support.lua")

-- ── the skin back on Ka0s Default (tests/test_skin_chrome.lua's reset) ──────────────────────────
local WAS_SHOWN
local function reset()
  if not WAS_SHOWN then
    WAS_SHOWN = {}
    for ctx in pairs(OptionsLib.__shownPages or {}) do
      if ctx.panel and ctx.panel:IsShown() then WAS_SHOWN[ctx] = true end
    end
  end
  NS.WriteSkinChoice("ka0s", "ka0s")
  Skin:SetChoice(OWNER, "ka0s", "ka0s")
  mocks.__fireTimers()
  for ctx in pairs(WAS_SHOWN) do
    local panel = ctx.panel
    if rawequal(rawget(panel, "__ka0sSkinBg"), panel) then rawset(panel, "__ka0sSkinBg", nil) end
    if not (panel:IsShown() and OptionsLib.__shownPages[ctx]) then
      panel:Show()
      panel:__fire("OnShow")
    end
  end
  mocks.__fireTimers()
end

-- "r,g,b,a" at three decimals, alpha 1 when absent: one spelling for a recorded and a token color.
local function rgba(c)
  if type(c) ~= "table" then return tostring(c) end
  return ("%.3f,%.3f,%.3f,%.3f"):format(c[1], c[2], c[3], c[4] or 1)
end
local function tokenOf(name) return rgba({ Skin:Color(OWNER, name) }) end
local function textColor(fs) return rgba(rawget(fs, "__textColor")) end
local function texColor(t) return rgba(rawget(t, "__color")) end

local function recorded(frame, prim)
  local rec = Skin.painted[frame]
  return rec ~= nil and rec.owner == OWNER and rec.calls[prim] ~= nil
end

-- A "|cffrrggbb" escape of a token, rounded to the byte.
local function escapeOf(name)
  local r, g, b = Skin:Color(OWNER, name)
  local function byte(v) return ("%02x"):format(math.floor(v * 255 + 0.5)) end
  return "|cff" .. byte(r) .. byte(g) .. byte(b)
end

-- Every token a case compares must differ in the switch skin (tests/skin_support.lua), or the
-- switch proves nothing.
local function assertMoves(names, today)
  for _, name in ipairs(names) do
    assertTrue(tokenOf(name) ~= today(name), "the switch skin's " .. name .. " is today's value")
  end
end

-- Build `mod` afresh under the recorder: `keys` (its build fields) are cleared, `build(pane)` runs,
-- then `fn`; the fields, the recorder and the skin are put back whatever happened. A templated font
-- string is given the client's 12-point face, as tests/test_analytics_layout.lua does (Insights'
-- section dividers scale it by 1.5).
local function withFresh(mod, keys, build, fn)
  reset()
  local saved = {}
  for _, k in ipairs(keys) do saved[k] = mod[k]; mod[k] = nil end
  local restorePaint = installPaint(mocks)
  local painted = mocks.CreateFrame
  rawset(mocks, "CreateFrame", function(...)
    local f = painted(...)
    if (...) == "CheckButton" then SW.checkButton(f) end
    local createFS = rawget(f, "CreateFontString")
    if createFS then
      rawset(f, "CreateFontString", function(self, name, layer, template)
        local s = createFS(self, name, layer, template)
        if template then s:SetFont("Fonts\\FRIZQT__.TTF", 12, "") end
        return s
      end)
    end
    return f
  end)
  local ok, err = pcall(function()
    build(mocks.CreateFrame("Frame", nil, mocks.UIParent))
    fn()
  end)
  rawset(mocks, "CreateFrame", painted)
  restorePaint()
  for _, k in ipairs(keys) do mod[k] = saved[k] end
  reset()
  if not ok then error(err, 0) end
end

-- Today's values, the literals these surfaces drew before the skin engine.
local TODAY = {
  -- list.stripe and list.hover moved on purpose: LibKa0s SkinDefs minor 28 (v1.105.0, LibKa0s#84)
  -- raised Ka0s Default's stripe from .03 to .08 and its hover from .10 to .16, so its rows read apart.
  ["card.bg"] = { 0.1, 0.1, 0.12, 0.85 }, ["card.border"] = { 0.24, 0.24, 0.27, 0.9 },
  ["panel.bg"] = { 0.08, 0.08, 0.10, 0.6 }, ["panel.border"] = { 0.24, 0.24, 0.27, 0.7 },
  ["text.heading"] = { 1, 0.82, 0 }, ["text.disabled"] = { 0.5, 0.5, 0.5 },
  -- list.header.bg moved on purpose too: SkinDefs minor 28's SR-L4 (the re-cut v1.105.0, smoke round
  -- 1's ruling 5) made Ka0s Default's section band black .35 (was white .04), so it stands off a stripe.
  ["list.header.bg"] = { 0, 0, 0, 0.35 },
  ["section.rule"] = { 1, 0.82, 0, 0.35 }, ["chart.track"] = { 1, 1, 1, 0.06 },
  ["chart.bar"] = { 0.40, 0.60, 0.95, 0.9 }, ["text.muted"] = { 0.7, 0.7, 0.72 },
  ["text.value"] = { 0.8, 0.8, 0.82 }, ["chart.axis"] = { 0.45, 0.45, 0.5, 0.8 },
  ["chart.axisAlt"] = { 0.55, 0.55, 0.60, 0.9 }, ["text.accent"] = { 1, 0.82, 0 },
  -- The one value that moved on purpose: LibKa0s SkinDefs minor 7 made Ka0s Default's checkbox a
  -- square box in the control fill (the owner's note of 2026-10-26), where the toggle drew .24 gray.
  ["check.bg"] = { 0.1, 0.1, 0.12, 0.9 }, ["check.mark"] = { 1, 0.82, 0, 1 },
  ["btn.bg"] = { 0.1, 0.1, 0.12, 0.9 }, ["btn.border"] = { 0.24, 0.24, 0.27, 0.9 },
  ["list.header.text"] = { 1, 0.82, 0 }, ["list.stripe"] = { 1, 1, 1, 0.08 },
  ["list.hover"] = { 1, 0.82, 0, 0.16 }, ["text.highlight"] = { 1, 1, 1 },
  ["text.headingAlt"] = { 0.91, 0.77, 0.42 }, ["text.bodyAlt"] = { 0.86, 0.86, 0.86 },
  ["text.body"] = { 0.9, 0.9, 0.9 }, ["sem.statusOk"] = { 0.30, 0.95, 0.35 },
  ["sem.statusBad"] = { 1, 0.32, 0.32 }, ["sem.statusWarn"] = { 1, 0.82, 0.10 },
  ["icon.hot"] = { 1, 1, 1 }, ["icon.dim"] = { 0.55, 0.55, 0.55 },
  ["gtip.title"] = { 1, 0.82, 0 }, ["gtip.body"] = { 0.9, 0.9, 0.9 }, ["gtip.value"] = { 1, 1, 1 },
  ["gtip.muted"] = { 0.5, 0.5, 0.5 }, ["sem.warbandAlt"] = { 0.4, 0.78, 1 },
}
local function today(name) return rgba(TODAY[name]) end

-- ── Insights ────────────────────────────────────────────────────────────────────────────────────

local A = NS.Analytics
local A_KEYS = { "pane", "scroll", "content", "cards", "headers", "lootDivider", "currencyDivider",
                 "dayStrip", "valueStrip", "hourStrip", "zonePanel", "itemPanel", "itemValuePanel",
                 "currencyStrip", "emptyText", "pool", "ledgerUI", "progressUI", "stats", "charts" }

-- A small history with items, a loss (the GAINS & LOSSES half) and two days, laid out at 780 wide.
local FX = dofile("tests/fixture_insights.lua")
local function insightsStats()
  local h = FX.richHistory()
  h[#h + 1] = { ts = 1600000000, char = "Alpha-Realm", classFile = "WARRIOR", kind = "GOLD", itemName = "Gold",
                source = "REPAIR", dir = "OUT", quantity = 300 }
  return FX.statsFor(h)
end

-- The refresh a switch ends with redraws the fixture (the live one recomputes from the session's
-- history) and parks the bind-state bars again, so the walk's reach to the free list stays visible.
local function fixtureRefresh(self)
  self:LayoutCharts(-100, 780, 8)
  NS.Pool.ReleaseAll(self.pool.bound)
end

local function withInsights(fn)
  withFresh(A, A_KEYS, function(pane) A:Attach(pane) end, function()
    A.stats = insightsStats()
    local stock = rawget(A, "Refresh")
    A.Refresh = fixtureRefresh
    local ok, err = pcall(function()
      -- Park every bar of one section on its free list, so the walk has both lists to reach.
      fixtureRefresh(A)
      fn()
    end)
    A.Refresh = stock
    if not ok then error(err, 0) end
  end)
end

-- Every Insights surface colored at build time, against `want(name)`.
local function assertInsights(want, label)
  for key, c in pairs(A.cards) do
    assertTrue(recorded(c.frame, "Card"), label .. ": card " .. key .. " is the skin's Card")
    assertEqual(rgba(rawget(c.frame, "__backdropColor")), want("card.bg"), label .. ": card " .. key .. " fill")
    assertEqual(rgba(rawget(c.frame, "__backdropBorderColor")), want("card.border"), label .. ": card edge")
    assertEqual(textColor(c.num), want("text.highlight"), label .. ": card " .. key .. " figure")
    assertEqual(textColor(c.caption), want("text.muted"), label .. ": card " .. key .. " label")
  end
  for key, h in pairs(A.headers) do assertEqual(textColor(h), want("text.heading"), label .. ": heading " .. key) end
  for _, d in ipairs({ A.lootDivider, A.currencyDivider, A.ledgerUI.divider }) do
    for i, rule in ipairs(d.rules) do assertEqual(texColor(rule), want("section.rule"), label .. ": rule " .. i) end
    assertEqual(textColor(d.fs), want("text.heading"), label .. ": divider title")
  end
  for _, p in ipairs({ A.zonePanel, A.itemPanel, A.itemValuePanel }) do
    assertTrue(recorded(p, "Panel"), label .. ": a list panel is the skin's Panel")
    assertEqual(rgba(rawget(p, "__backdropColor")), want("panel.bg"), label .. ": panel fill")
    assertEqual(rgba(rawget(p, "__backdropBorderColor")), want("panel.border"), label .. ": panel edge")
    assertEqual(textColor(p.title), want("text.heading"), label .. ": panel title")
  end
  assertEqual(textColor(A.ledgerUI.caveat), want("text.accent"), label .. ": the caveat")
  local function each(pool, fn) for _, w in ipairs(pool.active) do fn(w) end for _, w in ipairs(pool.free) do fn(w) end end
  assertTrue(#A.pool.bound.free > 0, label .. ": no bar on a free list")
  each(A.pool.bound, function(b) assertEqual(texColor(b.track), want("chart.track"), label .. ": a parked bar's track") end)
  each(A.pool.chsource, function(b) assertEqual(texColor(b.track), want("chart.track"), label .. ": a stacked track") end)
  each(A.pool.day, function(f)
    assertEqual(texColor(f.fill), want("chart.bar"), label .. ": a strip bar")
    assertEqual(textColor(f.axis), want("text.muted"), label .. ": a strip label")
  end)
  each(A.pool.sourceleg, function(f) assertEqual(textColor(f.fs), want("text.value"), label .. ": a legend chip") end)
  each(A.ledgerUI.pools.reason, function(b)
    assertEqual(texColor(b.track), want("chart.track"), label .. ": a ledger track")
    assertEqual(texColor(b.axis), want("chart.axisAlt"), label .. ": the ledger's center axis")
  end)
  assertTrue(#A.pool.day.active > 0 and #A.pool.sourceleg.active > 0 and #A.ledgerUI.pools.reason.active > 0,
    label .. ": the fixture drew no strip, legend or ledger bar")
end

test("skin insights: on Ka0s Default the cards, panels and chart chrome draw today's values", function()
  withInsights(function()
    assertInsights(today, "Ka0s Default")
    local bd = rawget(A.cards.records.frame, "__backdrop")
    assertEqual(bd.bgFile, "Interface\\Buttons\\WHITE8X8"); assertEqual(bd.edgeSize, 1)
    assertEqual(bd.insets and bd.insets.left, 1, "the card's backdrop is inset by one, as before")
    local p = A.pool.source.active[1]
    assertEqual(rgba(rawget(p.value, "__textColor")), today("text.value"), "a bar's value column")
    assertEqual(texColor(A.dayStrip.axisLine), today("chart.axis"), "the strip's axis")
  end)
end)

-- The look of every figure box (modules/FarmHud.lua's Farm Session boxes): the label on top, the
-- figure under it. red under: the figure anchored to the card's top over its label, or a label at
-- the bottom.
test("skin insights: a card's label stands on top and its figure under it, as the farm boxes do", function()
  local function points(fs)
    local set = {}
    for _, p in ipairs(rawget(fs, "__points")) do set[p[1]] = { x = p[2], y = p[3] } end
    return set
  end
  withInsights(function()
    local n = 0
    for key, c in pairs(A.cards) do
      n = n + 1
      local label, fig = points(c.caption), points(c.num)
      assertTrue(label.TOP ~= nil and label.BOTTOM == nil, "card " .. key .. ": the label hangs from the top")
      assertTrue(fig.TOP == nil, "card " .. key .. ": the figure hangs from the top, over its label")
      assertTrue(fig.LEFT ~= nil and fig.RIGHT ~= nil, "card " .. key .. ": the figure spans the card")
      assertTrue(fig.LEFT.y < 0 and fig.LEFT.y == fig.RIGHT.y, "card " .. key .. ": the figure sits under the middle")
    end
    assertEqual(n, 14, "every card")
  end)
end)

-- #34 M1.1 characterization: the GAINS & LOSSES by-character label takes its holder's class color
-- (the fixture's Alpha-Realm is a WARRIOR), pinned before AnalyticsLedger's read moved from
-- RAID_CLASS_COLORS to NS.Compat.ClassColor.
test("skin insights: the ledger's by-character label is the holder's class color", function()
  withInsights(function()
    local cc, hit = mocks.RAID_CLASS_COLORS.WARRIOR, nil
    for _, b in ipairs(A.ledgerUI.pools.char.active) do if b._fullLabel == "Alpha" then hit = b end end
    assertTrue(hit ~= nil, "the fixture drew no Alpha bar in the by-character ledger")
    assertEqual(textColor(hit.label), rgba({ cc.r, cc.g, cc.b }), "the class color")
  end)
end)

test("skin insights: the palette, the Other gray and the bind colors are today's on Ka0s Default", function()
  local want = { { 0.90, 0.25, 0.25 }, { 0.95, 0.55, 0.15 }, { 0.50, 0.28, 0.62 } }
  for i, rank in ipairs({ 1, 2, 21 }) do
    assertEqual(rgba(A.paletteColor(rank)), rgba(want[i]), "palette rank " .. rank)
  end
  assertEqual(rgba(A.K.NEUTRAL), rgba({ 0.55, 0.62, 0.72 }), "the Other segment")
  local B = A._fmt.BOUND_COLOR
  assertEqual(rgba(B.BOP), rgba({ 0.85, 0.45, 0.45 }), "Insights' BoP")
  assertEqual(rgba(B.UNBOUND), rgba({ 0.60, 0.60, 0.65 }), "Insights' unbound")
  assertEqual(rgba(B.WARBAND), rgba({ 0.30, 0.58, 0.98 }), "Warbound, the table's blue")
  assertEqual(rgba(A._qualityColor(nil)), rgba({ mocks.ITEM_QUALITY_COLORS[1].r, mocks.ITEM_QUALITY_COLORS[1].g,
    mocks.ITEM_QUALITY_COLORS[1].b }), "a missing quality reads common")
end)

test("skin insights: a switch repaints Insights live, the free list too, and syncs the palette", function()
  withInsights(function()
    NS.ApplySkinChoice("ka0s", SW.key(Skin))
    assertMoves({ "card.bg", "card.border", "panel.bg", "text.heading", "text.highlight", "section.rule",
                  "chart.track", "chart.bar", "text.muted", "text.value", "chart.axisAlt" }, today)
    assertInsights(tokenOf, "the switch skin")
    local series = Skin:Token(OWNER, "chart.series")
    assertEqual(rgba(A.paletteColor(1)), rgba({ series[1][1], series[1][2], series[1][3] }), "the palette is the skin's")
    assertEqual(#A.paletteColor(1), 3, "still a triple")
    assertEqual(rgba(A.K.NEUTRAL), rgba({ Skin:Color(OWNER, "chart.other") }), "the Other segment follows")
    assertEqual(rgba(A._fmt.BOUND_COLOR.BOP), rgba({ Skin:Color(OWNER, "sem.boundBoPAlt") }), "the bind split follows")
    -- The refresh after the walk rebound the charts in the new skin.
    local bar = A.pool.source.active[1]
    assertEqual(rgba(rawget(bar.value, "__textColor")), tokenOf("text.value"), "a rebound bar's value")
    NS.ApplySkinChoice("ka0s", "ka0s")
    assertInsights(today, "back on Ka0s Default")
    assertEqual(rgba(A.paletteColor(1)), rgba({ 0.90, 0.25, 0.25 }), "the palette back")
  end)
end)

-- The headline cards shrink to fit in Layout from a saved base face. That base is read again after
-- every repaint (Analytics:Reskin), so a skin switch or a live Font outline change reaches the seven
-- numbers instead of Layout putting the build-time face and flags back (LH-01's review; SKIN-40,
-- SKIN-41). red under: Layout's SetFont from the face Attach saved.
test("skin insights: the headline cards follow a skin switch and a live Font outline change", function()
  withInsights(function()
    -- This suite loads no LibSharedMedia, so a face is answered at the engine's one media lookup
    -- (tests/test_skin_table.lua's way).
    local FACE = "Fonts\\OpenSans-Semibold.ttf"
    local P = Skin.__P
    local media = P.media
    P.media = function(kind, key)
      if kind == "font" and key == "Ka0s Open Sans Semibold" then return FACE end
      return media(kind, key)
    end
    local ok, err = pcall(function()
      local big = {}
      for key, c in pairs(A.cards) do if c.bigStr then big[#big + 1] = key end end
      assertEqual(#big, 7, "the bigStr headline cards")
      local function each(fn) for _, key in ipairs(big) do fn(key, A.cards[key].num:GetFont()) end end
      each(function(key, face) assertTrue(face ~= FACE, "card " .. key .. " starts on the skin's face") end)
      NS.ApplySkinChoice("ka0s", "azeroth")
      mocks.__fireTimers()
      A:Layout()
      each(function(key, face) assertEqual(face, FACE, "card " .. key .. " keeps the old skin's face") end)
      Skin:SetOutline(OWNER, "all")
      mocks.__fireTimers()
      local outlined = Skin:Token(OWNER, "font.outline")
      assertTrue(type(outlined) == "string" and outlined ~= "", "All text outlines Azeroth, or Off proves nothing")
      Skin:SetOutline(OWNER, "off")
      mocks.__fireTimers()
      A:Layout()
      each(function(key, face, _, flags)
        assertEqual(face, FACE, "card " .. key .. ": the face under Off")
        assertEqual(flags, "", "card " .. key .. " keeps its outline under Off")
      end)
      Skin:SetOutline(OWNER, "all")
      mocks.__fireTimers()
      A:Layout()
      each(function(key, _, _, flags) assertEqual(flags, outlined, "card " .. key .. " under All text") end)
    end)
    P.media = media
    Skin:SetOutline(OWNER, "hud")
    NS.ApplySkinChoice("ka0s", "ka0s")
    mocks.__fireTimers()
    if not ok then error(err, 0) end
  end)
end)

test("skin insights: the signed figures keep their bytes on Ka0s Default and follow a switch", function()
  local LF = NS.LedgerFormat
  assertEqual(LF.SignedCount(3), "|cff40ff40+3|r")
  assertEqual(LF.SignedCount(-2), "|cffff4040-2|r")
  assertEqual(LF.SignedCount(0), "|cff808080\226\128\148|r")
  local r, g, b = LF.Color("OUT")
  assertEqual(rgba({ r, g, b }), rgba({ 1, 0.33, 0.33 }), "a loss, BankLedger's red")
  NS.ApplySkinChoice("ka0s", SW.key(Skin))
  local ok, err = pcall(function()
    assertTrue(escapeOf("sem.goodAlt") ~= "|cff40ff40", "the switch skin's sem.goodAlt is today's")
    assertEqual(LF.SignedCount(3), escapeOf("sem.goodAlt") .. "+3|r")
    assertEqual(LF.SignedMoney(-5), escapeOf("sem.badAlt") .. "-" .. NS.Util.FormatMoney(5) .. "|r")
    assertEqual(rgba({ LF.Color("IN") }), rgba({ Skin:Color(OWNER, "sem.good") }), "a gain follows")
  end)
  reset()
  if not ok then error(err, 0) end
end)

-- ── the tooltip lines (core/Compat.lua) ─────────────────────────────────────────────────────────

-- Capture GameTooltip's AddLine / AddDoubleLine for the length of `fn`.
local function tipLines(fn)
  local tt, lines = mocks.GameTooltip, {}
  local stock = { AddLine = rawget(tt, "AddLine"), AddDoubleLine = rawget(tt, "AddDoubleLine") }
  rawset(tt, "AddLine", function(_, text, r, g, bl, wrap)
    lines[#lines + 1] = { text = text, c = rgba({ r, g, bl }), wrap = wrap }
  end)
  rawset(tt, "AddDoubleLine", function(_, l, v, lr, lg, lb, rr, rg, rb)
    lines[#lines + 1] = { text = l, value = v, c = rgba({ lr, lg, lb }), vc = rgba({ rr, rg, rb }) }
  end)
  local ok, err = pcall(fn)
  rawset(tt, "AddLine", stock.AddLine); rawset(tt, "AddDoubleLine", stock.AddDoubleLine)
  if not ok then error(err, 0) end
  return lines
end

local function assertTips(want, label)
  local C = NS.Compat
  local l = tipLines(function() C.ShowTextTooltip({}, "Title", "Body") end)
  assertEqual(l[1].c, want("gtip.title"), label .. ": a text tooltip's title")
  assertEqual(l[2].c, want("gtip.body"), label .. ": its body")
  assertTrue(l[2].wrap == true and l[1].wrap == nil, label .. ": the body wraps, the title does not")
  l = tipLines(function() C.ShowAmountTooltip({}, "Gold", nil, "Amount", "5g", "hint") end)
  assertEqual(l[1].c, want("gtip.title"), label .. ": an amount tooltip's default title")
  assertEqual(l[2].c, want("gtip.body"), label .. ": its label"); assertEqual(l[2].vc, want("gtip.value"), label .. ": its value")
  assertEqual(l[3].c, want("gtip.muted"), label .. ": its hint")
  assertTrue(l[1].wrap == nil and l[3].wrap == nil, label .. ": no alpha lands in the wrap flag")
  l = tipLines(function() C.ShowLinesTooltip({}, "Day", { { label = "Net", text = "0" } }) end)
  assertEqual(l[1].c, want("gtip.title"), label .. ": a lines tooltip's title")
  assertEqual(l[2].c, want("gtip.value"), label .. ": a row with no color")
  -- Re-pinned by AD-92-LH: the cursor-pinned helper (ShowCursorTooltip) is retired, and a chart
  -- bar's line in its own token now goes through ShowLineTooltip, placed beside the window.
  l = tipLines(function() C.ShowLineTooltip({}, "Sword: 3", "gtip.title") end)
  assertEqual(l[1].c, want("gtip.title"), label .. ": a chart bar's line in its own token")
  l = tipLines(function() C.ShowLineTooltip({}, "3 drops") end)
  assertEqual(l[1].c, want("gtip.value"), label .. ": a strip bar's line")
end

test("skin insights: the host's tooltip lines read gtip.* in core/Compat.lua and follow a switch", function()
  assertTips(today, "Ka0s Default")
  NS.ApplySkinChoice("ka0s", SW.key(Skin))
  local ok, err = pcall(function()
    assertMoves({ "gtip.title", "gtip.body" }, today)
    assertTips(tokenOf, "the switch skin")
  end)
  reset()
  if not ok then error(err, 0) end
end)

-- ── the Timeline ────────────────────────────────────────────────────────────────────────────────

local TL = NS.Timeline
local TL_KEYS = { "pane", "bar", "title", "hint", "totalOnlyBtn", "chart", "emptyMsg", "missing", "strip",
                  "stripAxis", "stripPool", "legend", "legendPool", "legendH", "legendButtons", "model",
                  "chartW", "flowTipOwner", "legendTipOwner", "thing" }

-- The tab's own filter, unfiltered: the shared bar's parked Character scope belongs to other suites.
local function unfiltered(tab, fn)
  local B, stock = NS.Browser, NS.Browser.CurrentFilter
  B.CurrentFilter = function(self, t) if t == tab then return {} end return stock(self, t) end
  local ok, err = pcall(fn)
  B.CurrentFilter = stock
  if not ok then error(err, 0) end
end

local function withTimeline(fn)
  local g = NS.db.global
  local holdings, daily = g.holdings, g.daily
  g.holdings, g.daily = {}, {}
  local now = os.time()
  NS.Holdings:ApplyMoney("Mock-Realm", 50000, now - 86400)
  NS.Holdings:ApplyMoney("Mock-Realm", 70000, now)
  NS.Holdings:ApplyMoney(NS.Constants.WARBAND_HOLDER, 10000, now)
  local hook = mocks.hooksecurefunc
  rawset(mocks, "hooksecurefunc", SW.hooksecurefunc)
  local ok, err = pcall(unfiltered, "Timeline", function()
    withFresh(TL, TL_KEYS, function(pane)
      TL.thing = "g"
      TL:Attach(pane)
      TL:Layout(640, 320)
    end, fn)
  end)
  rawset(mocks, "hooksecurefunc", hook)
  g.holdings, g.daily = holdings, daily
  if not ok then error(err, 0) end
end

local function seriesColor(holder)
  for _, s in ipairs(TL.model.series) do if s.holder == holder then return rgba(s.color) end end
end

local function assertTimeline(want, label)
  local b = TL.totalOnlyBtn
  assertTrue(recorded(b, "Button"), label .. ": the toggle is the skin's Button")
  assertEqual(rgba(rawget(b, "__backdropColor")), want("btn.bg"), label .. ": the toggle's fill")
  assertEqual(rgba(rawget(b, "__backdropBorderColor")), want("btn.border"), label .. ": the toggle's edge")
  assertTrue(recorded(b.box, "Checkbox"), label .. ": the toggle's box is the skin's Checkbox")
  local regions = Skin.painted[b.box].regions
  assertEqual(rgba(rawget(regions.box, "__vertex")), want("check.bg"), label .. ": the toggle's box")
  assertEqual(rgba(rawget(regions.mark, "__vertex")), want("check.mark"), label .. ": the toggle's tick")
  assertEqual(textColor(TL.title), want("text.heading"), label .. ": the title")
  assertEqual(textColor(TL.hint), want("text.disabled"), label .. ": the hint")
  assertEqual(texColor(TL.stripAxis), want("chart.axis"), label .. ": the strip's axis")
end

test("skin timeline: Ka0s Default draws today's toggle, header and strip; the series are the skin's", function()
  withTimeline(function()
    assertTimeline(today, "Ka0s Default")
    assertEqual(seriesColor(NS.TimelineModel.TOTAL), rgba({ 1, 0.82, 0, 1 }), "the Total's gold")
    assertEqual(seriesColor(NS.Constants.WARBAND_HOLDER), rgba({ 0.25, 0.75, 0.95, 1 }), "the Warband's blue")
    assertTrue(TL.chart.__opts.owner == OWNER, "the line chart is skinned for this addon")
  end)
end)

test("skin timeline: a switch repaints the toggle, header and strip and rebuilds the series", function()
  withTimeline(function()
    NS.ApplySkinChoice("ka0s", SW.key(Skin))
    assertMoves({ "btn.bg", "check.bg", "text.heading", "text.disabled", "chart.axis" }, today)
    assertTimeline(tokenOf, "the switch skin")
    assertEqual(seriesColor(NS.TimelineModel.TOTAL), tokenOf("chart.total"), "the Total follows the skin")
    assertEqual(seriesColor(NS.Constants.WARBAND_HOLDER), tokenOf("sem.warband"), "the Warband follows the skin")
    NS.ApplySkinChoice("ka0s", "ka0s")
    assertTimeline(today, "back on Ka0s Default")
  end)
end)

test("skin timeline: the toggle's tick follows the state, and its box leaves the mouse to the button", function()
  local profile = NS.db.profile
  local views = profile.savedViews
  profile.savedViews = nil
  local ok, err = pcall(withTimeline, function()
    local b = TL.totalOnlyBtn
    local mark = Skin.painted[b.box].regions.mark
    assertEqual(b.box:IsMouseEnabled(), false, "the 12px box would swallow the button's click and hover")
    assertEqual(b.box:GetChecked(), false)
    assertEqual(mark:IsShown(), false, "the tick shows while off")
    TL:SetTotalOnly(true)
    assertEqual(b.box:GetChecked(), true, "the box is told the state")
    assertEqual(mark:IsShown(), true, "the tick shows while on")
    TL:SetTotalOnly(false)
    assertEqual(b.box:GetChecked(), false)
    assertEqual(mark:IsShown(), false, "the tick hides again")
  end)
  profile.savedViews = views
  if not ok then error(err, 0) end
end)

-- ── Holdings ────────────────────────────────────────────────────────────────────────────────────

local HT = NS.HoldingsTab
local HT_KEYS = { "pane", "header", "scroll", "content", "rows", "_rowList", "_visible", "_headerText" }

local function withHoldings(fn)
  local g = NS.db.global
  local holdings, expanded = g.holdings, HT.expanded
  g.holdings = {}
  local now = os.time()
  NS.Holdings:ApplyMoney("Mock-Realm", 70000, now)
  NS.Holdings:ApplyMoney(NS.Constants.WARBAND_HOLDER, 10000, now - 3 * 86400)
  HT.expanded = { g = true }
  local ok, err = pcall(unfiltered, "Holdings", function()
    withFresh(HT, HT_KEYS, function(pane) HT:Attach(pane) end, fn)
  end)
  g.holdings, HT.expanded = holdings, expanded
  if not ok then error(err, 0) end
end

-- Collapse the thing: its two holder rows go back to the pool's free list, so a walk has both lists.
local function park()
  HT.expanded = {}
  HT:Refresh()
end

local function holderRow(holder)
  for _, row in ipairs(HT.rows.active) do
    if row.line and row.line.holder == holder then return row end
  end
end

local function assertHoldings(want, label)
  assertTrue(recorded(HT.header, "SortHeaderBar"), label .. ": the header is the skin's SortHeaderBar")
  -- The recorder gives every frame a backdrop, so the band lands there; the client's bare frame takes
  -- the same fill as a region.
  assertEqual(rgba(rawget(HT.header, "__backdropColor")), want("list.header.bg"), label .. ": the header band")
  for key, b in pairs(HT.header.cells) do
    assertEqual(textColor(b.fs), want("list.header.text"), label .. ": header " .. key)
  end
  local r, g, b = Skin:Color(OWNER, "list.header.arrow")
  local arrow = NS.IconMarkup("sort-up", "Interface\\Buttons\\Arrow-Up-Up", 0, r, g, b)
  assertTrue(rawget(HT.header.cells.name.fs, "__text"):find(arrow, 1, true) ~= nil, label .. ": the sort arrow")
  local all = {}
  for _, row in ipairs(HT.rows.active) do all[#all + 1] = row end
  for _, row in ipairs(HT.rows.free) do all[#all + 1] = row end
  assertTrue(#HT.rows.free >= 1 and #all >= 2, label .. ": the fixture parked no row")
  for i, row in ipairs(all) do
    assertEqual(texColor(row.stripe), want("list.stripe"), label .. ": row " .. i .. " stripe")
    assertEqual(texColor(row.hl), want("list.hover"), label .. ": row " .. i .. " hover")
  end
  local thing = HT.rows.active[1]
  assertEqual(textColor(thing.cells.total), want("text.highlight"), label .. ": a thing's default cell")
end

test("skin holdings: Ka0s Default draws today's header, arrows, rows and cells", function()
  withHoldings(function()
    local wb = holderRow(NS.Constants.WARBAND_HOLDER)
    assertTrue(wb ~= nil, "the Warband's holder line")
    assertEqual(textColor(wb.cells.name), today("sem.warbandAlt"), "the Warband's lighter blue")
    assertEqual(textColor(wb.cells.seen), today("text.disabled"), "a stale age")
    assertEqual(textColor(holderRow("Mock-Realm").cells.seen), rgba({ 0.85, 0.85, 0.85 }), "a fresh age")
    park()
    assertHoldings(today, "Ka0s Default")
  end)
end)

test("skin holdings: a switch rebuilds the arrows and repaints every pooled row live", function()
  withHoldings(function()
    park()
    NS.ApplySkinChoice("ka0s", SW.key(Skin))
    assertMoves({ "list.header.bg", "list.header.text", "list.stripe", "list.hover", "text.disabled",
                  "text.highlight" }, today)
    assertHoldings(tokenOf, "the switch skin")
    NS.ApplySkinChoice("ka0s", "ka0s")
    assertHoldings(today, "back on Ka0s Default")
  end)
end)

-- ── the AH price table (settings/Panel.lua) ─────────────────────────────────────────────────────

-- The table is on the settings panel, so it follows the skin only while the panel is skinned
-- (D-03): each case starts with Ignore settings panel off (a new profile has it on) and puts the
-- applied pair back after.
local function withAuctionTable(fn)
  reset()
  local ctx = NS.Panel.general
  local wasPanel, wasFonts = Skin:GetIgnore(OWNER)
  NS.ApplySkinIgnore(false, false)
  local savedAvail = NS.AuctionPrice.IsProviderAvailable
  local savedCapture = NS.Schema:Get("settings.auction.capture")
  NS.AuctionPrice.IsProviderAvailable = function(_, prov) return prov == "tsm" end
  NS.Schema:Set("settings.auction.capture", { ["tsm:dbmarket"] = true })
  local ok, err = pcall(function()
    PS.clickTab(mocks.__subcategories["General"], ctx, PS.tabAt("AH price"))
    for _, r in ipairs(ctx._priRows) do
      rawset(r.info.tex, "SetVertexColor", function(self, a, b, c) self.__vc = { a, b, c }; return self end)
    end
    -- Repaint with the recorders in place, as tests/test_panel_auction.lua does: the first paint ran
    -- before them, so on a fresh boot (a `--jobs N` shard that starts here) no mark has a tint yet.
    PS.homeTab(ctx)
    PS.clickTab(mocks.__subcategories["General"], ctx, PS.tabAt("AH price"))
    -- Parked: another tab is on screen when the skin moves (the host is repainted all the same).
    PS.homeTab(ctx)
    fn(ctx)
  end)
  NS.ApplySkinIgnore(wasPanel, wasFonts)
  NS.AuctionPrice.IsProviderAvailable = savedAvail
  NS.Schema:Set("settings.auction.capture", savedCapture)
  PS.homeTab(ctx)
  reset()
  if not ok then error(err, 0) end
end

local function rowFor(ctx, tag)
  for _, r in ipairs(ctx._priRows) do if r._tag == tag then return r end end
end

-- `tint`, the collecting tick's r, g, b: the owner's live sem.statusOk unless a case says otherwise.
local function assertAuction(ctx, want, label, tint)
  for i, fs in ipairs(ctx._priHeads) do
    assertEqual(rgba(rawget(fs, "__color")), want("text.headingAlt"), label .. ": header " .. i)
  end
  local live, idle, absent = rowFor(ctx, "tsm:dbmarket"), rowFor(ctx, "tsm:dbminbuyout"), rowFor(ctx, "oribos:market")
  assertEqual(rgba(rawget(live.addon, "__color")), want("text.bodyAlt"), label .. ": a live addon name")
  assertEqual(rgba(rawget(live.module, "__color")), want("text.body"), label .. ": a live module")
  assertEqual(rgba(rawget(idle.addon, "__color")), want("text.disabled"), label .. ": an idle row")
  assertEqual(rgba(rawget(live.status, "__color")), want("sem.statusOk"), label .. ": collecting")
  assertEqual(rgba(rawget(idle.status, "__color")), want("sem.statusWarn"), label .. ": not collecting")
  assertEqual(rgba(rawget(absent.status, "__color")), want("sem.statusBad"), label .. ": not installed")
  assertEqual(rgba(live.info.tex.__vc), want("icon.hot"), label .. ": a live info mark")
  assertEqual(rgba(idle.info.tex.__vc), want("icon.dim"), label .. ": an idle info mark")
  local r, g, b
  if tint then r, g, b = tint() else r, g, b = Skin:Color(OWNER, "sem.statusOk") end
  assertEqual(rawget(live.tick, "__text"), NS.IconMarkup("circle-check", "Interface\\RaidFrame\\ReadyCheck-Ready", 16, r, g, b),
    label .. ": the collecting tick's tint")
end

test("skin AH table: a switch repaints the parked host, ticks rebuilt, and Ka0s Default puts it back", function()
  withAuctionTable(function(ctx)
    assertAuction(ctx, today, "Ka0s Default")
    NS.ApplySkinChoice("ka0s", SW.key(Skin))
    assertMoves({ "text.headingAlt", "text.bodyAlt", "text.body", "text.disabled", "sem.statusOk" }, today)
    assertAuction(ctx, tokenOf, "Azeroth")
    NS.ApplySkinChoice("ka0s", "ka0s")
    assertAuction(ctx, today, "back on Ka0s Default")
  end)
end)

-- Every S.Text call the AH table makes while `fn` runs, as { fs = token .. opts.panel }. The shared
-- mock's FontString is the frame itself, so the library's Text cannot tell it is a string and the
-- face it would give back is not observable here: what is pinned is that each string asks for it.
local function textCalls(fn)
  local calls, real = {}, NS.Skin.Text
  NS.Skin.Text = function(fs, token, opts)
    calls[fs] = tostring(token) .. " panel=" .. tostring(type(opts) == "table" and opts.panel)
    return real(fs, token, opts)
  end
  local ok, err = pcall(fn)
  NS.Skin.Text = real
  if not ok then error(err, 0) end
  return calls
end

test("skin AH table: Ignore settings panel gives the table its pre-skin look, live", function()
  -- D-03 of Ka0sAddonsCommonTasks docs/2026-10-30-SKIN_LIBRARY_FOLLOWUPS/: the table is on the
  -- settings panel, so while this owner ignores its panel its own paints draw Ka0s Default's values
  -- (what it drew before skins) and its strings their template face, as the AceGUI rows and the
  -- drag list (WidgetsReorder minor 3) beside it go stock; turning it off gives the skin back.
  -- red under: a host paint that reads the live skin whatever the Scope says.
  withAuctionTable(function(ctx)
    NS.ApplySkinChoice("ka0s", SW.key(Skin))
    assertAuction(ctx, tokenOf, "the switch skin, panel skinned")
    local ok, err = pcall(function()
      local calls = textCalls(function() NS.ApplySkinIgnore(true, nil) end)
      local function todayTick() local c = TODAY["sem.statusOk"]; return c[1], c[2], c[3] end
      assertAuction(ctx, today, "the switch skin, panel ignored", todayTick)
      -- The face: every string is a panel-scoped S.Text, which the library gives back while ignored.
      assertEqual(calls[ctx._priHeads[1]], "text.headingAlt panel=true", "a header is on the settings panel")
      local live = rowFor(ctx, "tsm:dbmarket")
      assertEqual(calls[live.addon], "text.bodyAlt panel=true", "a row's addon name")
      assertEqual(calls[live.module], "text.body panel=true", "a row's module")
      assertEqual(calls[live.status], "sem.statusOk panel=true", "a row's status")
      NS.ApplySkinIgnore(false, nil)
      assertAuction(ctx, tokenOf, "the switch skin, panel skinned again")
    end)
    NS.ApplySkinIgnore(false, nil)
    if not ok then error(err, 0) end
  end)
end)

-- ── the degraded facade ─────────────────────────────────────────────────────────────────────────

test("skin insights: the degraded facade draws the KPI card and the list panel today's way", function()
  local dns, _, dm = dofile("tests/degraded_env.lua")()
  local function frame()
    local f = dm.CreateFrame("Frame", nil, dm.UIParent, "BackdropTemplate")
    local seen = {}
    rawset(f, "SetBackdrop", function(_, t) seen.bd = t end)
    rawset(f, "SetBackdropColor", function(_, ...) seen.fill = rgba({ ... }) end)
    rawset(f, "SetBackdropBorderColor", function(_, ...) seen.edge = rgba({ ... }) end)
    return f, seen
  end
  local card, c = frame()
  local num = { SetTextColor = function(self, ...) self.c = rgba({ ... }) end }
  dns.Skin.Card(card, { title = num })
  assertEqual(c.bd and c.bd.insets and c.bd.insets.left, 1, "the WHITE8X8 box, inset by one")
  assertEqual(c.fill, today("card.bg")); assertEqual(c.edge, today("card.border"))
  assertEqual(num.c, today("text.heading"), "the headline")
  local panel, p = frame()
  dns.Skin.Panel(panel)
  assertEqual(p.fill, today("panel.bg")); assertEqual(p.edge, today("panel.border"))
  assertEqual(dns.LedgerFormat.SignedCount(3), "|cff40ff40+3|r", "the signed bytes degraded too")
end)

-- ── the bar texture (LibKa0s SkinPaintExtras minor 4, LibKa0s#63) ──────────────────────────────

-- A LibSharedMedia stand-in that resolves the one status bar key, so an override has a file to
-- paint; this harness loads no LibSharedMedia. Put back whatever `fn` raised.
local PROBE_BAR = "Probe Bar"
local PROBE_PATH = "Interface\\AddOns\\Probe\\bar"
local function withProbeBar(fn)
  local libs = mocks.__libs
  local saved = libs["LibSharedMedia-3.0"]
  libs["LibSharedMedia-3.0"] = {
    Fetch = function(_, kind, key) if kind == "statusbar" and key == PROBE_BAR then return PROBE_PATH end end,
    List = function() return { PROBE_BAR } end,
  }
  local ok, err = pcall(fn)
  Skin:SetOverride(OWNER, nil, false)
  libs["LibSharedMedia-3.0"] = saved
  if not ok then error(err, 0) end
end

-- Every bar of data Insights draws, active and parked: the strip bars' fills, the ranked bars'
-- fills, the stacked bars' shown segments and the ledger's two halves.
local function insightsBars()
  local out = {}
  local function each(pool, fn) for _, w in ipairs(pool.active) do fn(w) end end
  each(A.pool.day, function(f) out[#out + 1] = f.fill end)
  each(A.pool.source, function(b) out[#out + 1] = b.fill end)
  each(A.pool.chsource, function(b)
    for _, seg in ipairs(b.segs) do if seg:IsShown() then out[#out + 1] = seg.tex end end
  end)
  each(A.ledgerUI.pools.reason, function(b)
    if b.left:IsShown() then out[#out + 1] = b.left end
    if b.right:IsShown() then out[#out + 1] = b.right end
  end)
  return out
end

test("skin bars: every Insights bar of data is the skin's BarTexture; tracks and rules are not", function()
  -- red under: a data bar still painted with SetColorTexture directly (no record: a skin switch or
  -- a Texture override would never reach it), or a track or rule moved onto the bar texture.
  withInsights(function()
    local bars = insightsBars()
    assertTrue(#bars >= 4, "the fixture drew too few bars to prove anything")
    for i, t in ipairs(bars) do assertTrue(recorded(t, "BarTexture"), "bar " .. i .. " is not the skin's BarTexture") end
    for _, b in ipairs(A.pool.source.active) do
      assertTrue(not recorded(b.track, "BarTexture"), "a track is a flat color, never the bar texture")
    end
    for _, rule in ipairs(A.lootDivider.rules) do assertTrue(not recorded(rule, "BarTexture"), "a rule stays flat") end
  end)
end)

-- Run `fn` with the vendored LibSharedMedia itself (libs/LibSharedMedia-3.0) as the owner's media
-- library, so a case sees the file the client resolves rather than a stand-in. Its chunk gets a
-- private LibStub (a fresh library and a CallbackHandler stub), so the shared mock's registry is
-- left alone; the file reads `bit.band` through getfenv(0), which plain Lua 5.1 lacks, so a stand-in
-- sits there for the load only. LibKa0s Media then registers its catalog into it, as
-- core/MediaSetup.lua's file-load call does in the client. Put back whatever `fn` raised.
local Media = mocks.LibStub("LibKa0s-Media-1.0")
local KA0S_BAR = Media.Texture(OWNER, "Ka0s Default")
local function withVendoredLSM(fn)
  local lsm = {}
  local stub = setmetatable({
    NewLibrary = function() return lsm end,
    GetLibrary = function(_, major)
      if major == "CallbackHandler-1.0" then return { New = function() return { Fire = function() end } end } end
    end,
  }, { __call = function(self, major) return self:GetLibrary(major) end })
  local chunk = assert(loadfile("libs/LibSharedMedia-3.0/LibSharedMedia-3.0.lua"))
  setfenv(chunk, setmetatable({ LibStub = stub, GetLocale = function() return "enUS" end }, { __index = _G }))
  local G = getfenv(0)
  local savedBit = rawget(G, "bit")
  if savedBit == nil then rawset(G, "bit", { band = function() return 0 end }) end
  local loaded, loadErr = pcall(chunk)
  rawset(G, "bit", savedBit)
  if not loaded then error(loadErr, 0) end
  local libs = mocks.__libs
  local saved = libs["LibSharedMedia-3.0"]
  libs["LibSharedMedia-3.0"] = lsm
  local ok, err = pcall(function()
    Media.RegisterLSM(OWNER)
    fn()
  end)
  libs["LibSharedMedia-3.0"] = saved
  if not ok then error(err, 0) end
end

test("skin bars: on Ka0s Default the client draws the Ka0s Default bar, tinted each bar's color", function()
  -- SO-06 (LibKa0s SkinDefs minor 14, Media minor 9) moved Ka0s Default's bar.texture from the
  -- client's "Blizzard" status bar to the generated "Ka0s Default" bar the library ships.
  -- red under: Ka0s Default's bar.texture no longer resolving through the vendored LibSharedMedia
  -- (the bars would go back to flat without SKIN-1 and SKIN-23 saying so), the old Blizzard bar
  -- (Interface\TargetingFrame\UI-StatusBar), or a tint lost to it.
  assertTrue(type(KA0S_BAR) == "string" and KA0S_BAR:find("ka0s%-default$") ~= nil,
    "the Ka0s Default bar's file: " .. tostring(KA0S_BAR))
  withInsights(function()
    withVendoredLSM(function()
      local f = A.pool.day.active[1]
      local want = today("chart.bar")
      Skin:Repaint(OWNER)   -- what the client's first paint draws, with its LibSharedMedia loaded
      assertEqual(rawget(f.fill, "__texture"), KA0S_BAR, "the strip bar's file")
      assertEqual(rgba(rawget(f.fill, "__vertex")), want, "tinted chart.bar")
      for i, t in ipairs(insightsBars()) do
        assertEqual(rawget(t, "__texture"), KA0S_BAR, "bar " .. i .. " is not the Ka0s Default bar")
      end
    end)
    Skin:Repaint(OWNER)   -- back to the harness's flat bars for the cases after this one
    assertEqual(rawget(A.pool.day.active[1].fill, "__texture"), nil, "the flat bar is back")
  end)
end)

test("skin bars: with no status bar resolved, a bar keeps its flat color", function()
  -- The harness's own media library resolves no status bar: the fallback a client takes when the
  -- skin's texture key is unknown to its LibSharedMedia.
  withInsights(function()
    local f = A.pool.day.active[1]
    assertEqual(texColor(f.fill), today("chart.bar"), "the strip bar's flat color")
    assertEqual(rawget(f.fill, "__texture"), nil, "and no file")
  end)
end)

test("skin bars: a Texture override paints every bar in that texture, tinted its own color", function()
  -- red under: a bar the primitive did not record, or a tint lost to the texture (every bar white).
  withInsights(function()
    withProbeBar(function()
      local f = A.pool.day.active[1]
      local want = today("chart.bar")
      Skin:SetOverride(OWNER, nil, PROBE_BAR)
      for i, t in ipairs(insightsBars()) do
        assertEqual(rawget(t, "__texture"), PROBE_PATH, "bar " .. i .. " did not take the override")
      end
      assertEqual(rgba(rawget(f.fill, "__vertex")), want, "the strip bar keeps chart.bar as its tint")
      Skin:SetOverride(OWNER, nil, false)
      assertEqual(rawget(f.fill, "__texture"), nil, "clearing the override puts the flat bar back")
      assertEqual(texColor(f.fill), want)
    end)
  end)
end)

test("skin bars: the Timeline's gain and loss columns are the skin's BarTexture", function()
  withTimeline(function()
    -- One day's gain and loss in the rollup (tests/test_timelinetab.lua's seedFlow), redrawn.
    local daily, day = NS.db.global.daily, NS.Ledger.DayKey(os.time())
    daily[day] = daily[day] or {}
    daily[day]["Mock-Realm"] = daily[day]["Mock-Realm"] or {}
    daily[day]["Mock-Realm"].g = { i = 20000, o = 5000 }
    TL:Refresh()
    TL:Layout(640, 320)
    local pool = TL.stripPool
    assertTrue(pool ~= nil and #pool.active > 0, "the fixture drew no flow column")
    for _, bar in ipairs(pool.active) do
      if bar.up:IsShown() then assertTrue(recorded(bar.up, "BarTexture"), "a gain column") end
      if bar.down:IsShown() then assertTrue(recorded(bar.down, "BarTexture"), "a loss column") end
    end
    assertTrue(not recorded(TL.stripAxis, "BarTexture"), "the strip's axis stays a flat rule")
  end)
end)

test("skin bars: NS.SkinBar paints flat when the target is not a Texture or the facade lacks it", function()
  local seen
  local target = { GetObjectType = function() return "Frame" end,
                   SetColorTexture = function(_, ...) seen = rgba({ ... }) end }
  NS.SkinBar(target, 0.1, 0.2, 0.3, 0.4)
  assertEqual(seen, "0.100,0.200,0.300,0.400", "a frame takes the flat color")
  local dns = dofile("tests/degraded_env.lua")()
  seen = nil
  target.GetObjectType = function() return "Texture" end
  dns.SkinBar(target, 0.5, 0.5, 0.5, 1)
  assertEqual(seen, "0.500,0.500,0.500,1.000", "the degraded facade draws the flat bar")
end)
