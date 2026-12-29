local _, NS = ...
-- luacheck: ignore 212/self
NS.FarmPanel = NS.FarmPanel or {}
local FP = NS.FarmPanel
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above
local FarmHud = NS.FarmHud      -- load-time upvalue: modules/FarmHud.lua loads above
local C = NS.Constants
local L = NS.L

-- modules/FarmSessions.lua — the farm panel's docked sessions list, `LootHistoryFarmSessions` (§7.2,
-- M4.4; reworked in the feedback round, F9; peeled out of modules/FarmPanel.lua for #53, which added its
-- price switch, its groups and the blue star). It extends NS.FarmPanel rather than publishing a module
-- of its own: FP:ShowSessions, FP:RefreshSessions, FP:SessionsWindow and the rest are the panel's.
--
-- Under the title, a tool row: the zone filter (a library dropdown, "All zones" then every place this
-- character's saved sessions have) and the Group dropdown (No groups, By zone, By day, By week:
-- `settings.farm.sessionsGroup`) on the left; the Vendor / AH switch (`settings.farm.sessionsPrice`,
-- #53) and the Gross / Net switch (FarmHud.Switch, the same `settings.farm.hudBasis` row as the HUD's)
-- on the right. Then the list: Date, Zone (the flexible column, so it takes the spare width and cuts
-- with an ellipsis only when narrow), Active, the price's total and per hour, and the star column,
-- every second row striped (FarmList). Gold stars each place's best per hour; blue the one best of all
-- the sessions listed (FarmModel.BestOverall, #53), so the best row carries both. Three hint lines
-- close the window. The zone pick and the folded groups are the window's own state for the session
-- (not settings): a pick whose zone has no session left reads as All zones again.
--
-- Grouped (#53), the rows sit under collapsible header rows (FarmList's `arrange`), each carrying its
-- group's sessions, active time, total and per hour at the price and basis; the list's sort holds
-- within each group. By zone nests each subzone under its zone, a session with no subzone listed
-- straight under its zone; zones run A to Z. By day and by week run newest first, a week from Monday.

-- 520 wide since #46 F64 (was 440): the two money columns hold a full g/s/c value and Zone keeps
-- room for a full zone name; 534 since #53, the star column's 14 px more (both stars) taken from
-- nowhere else. 353 high since #53: a third hint line.
local SESSIONS_W, SESSIONS_H = 534, 353
local SESSION_KEYS = { "date", "zone", "active", "total", "rate", "star" }
-- The totals fit a full g/s/c value, 12,345g 67s 89c (#46 F64); the star column holds both stars (#53);
-- the date column an automatic session's mark, 12 px the zone column gave, which
-- keeps the 130 a full zone name needs (LH#61).
local SESSION_WIDTHS = { 64, nil, 44, 110, 110, 36 }
local PRICE_LABELS = { ah = { total = "AH total", rate = "AH /h" }, vendor = { total = "Vendor total", rate = "Vendor /h" } }
local PRICE_TIPS = {
  ah = "Money looted plus the items at their AH price. An item with no AH price counts at its vendor price. Net takes the session's costs off.",
  vendor = "Money looted plus the items at their vendor price. Net takes the session's costs off.",
}
local TOOL_H, HINT_H, ZONE_W, GROUP_W, TOOL_GAP = 22, 13, 150, 100, 6
local ALL_ZONES = "\0all"         -- the dropdown's All zones value: no zone name can be it
local PRICE_PATH, GROUP_PATH = "settings.farm.sessionsPrice", "settings.farm.sessionsGroup"
local GROUPS = { none = true, zone = true, day = true, week = true }
FP.SESSIONS_HINT = { "Click a row for its summary; double-click for its full record.",
  "Right-click to rename or delete. Click a group's header to fold or unfold it.",
  "%s best per hour in its zone and subzone. %s best per hour of all the sessions listed." }

FP.sessionsZone = nil       -- the zone filter's pick, nil for All zones
FP.sessionsCollapsed = {}   -- the folded group headers, by key (the mode is part of each key)

local sessions   -- the window, built on its first show

local function debug(fmt, ...)
  if NS.State.debug and NS.Debug then NS.Debug("UI", fmt, ...) end
end

local function farmSettings()
  local p = NS.db and NS.db.profile and NS.db.profile.settings
  return (p and p.farm) or {}
end

local function tint(fs, token)
  local r, g, b = NS.SkinColor(token)
  if r then fs:SetTextColor(r, g, b) end
end

-- ── the price and the groups (#53) ───────────────────────────────────────────────────────────

--- The sessions list's price, "vendor" or "ah" (`settings.farm.sessionsPrice`, AH by default).
function FP.SessionsPrice()
  return farmSettings().sessionsPrice == "vendor" and "vendor" or "ah"
end

--- The Vendor / AH switch's write: the row through the schema, whose onChange repaints.
function FP:SetSessionsPrice(v)
  if v ~= "vendor" and v ~= "ah" then return end
  if FP.SessionsPrice() == v then return end
  NS.Schema:Set(PRICE_PATH, v)
  self:RefreshSessions()
end

--- The sessions list's grouping: "none", "zone", "day" or "week" (`settings.farm.sessionsGroup`).
function FP.SessionsGroup()
  local g = farmSettings().sessionsGroup
  return GROUPS[g] and g or "none"
end

--- The Group dropdown's write: the row through the schema, then the list laid out again.
function FP:SetSessionsGroup(v)
  if not GROUPS[v] or FP.SessionsGroup() == v then return end
  NS.Schema:Set(GROUP_PATH, v)
  debug("farm sessions group -> %s", v)
  self:RefreshSessions()
end

-- A day's group label: the Date column's "26 Nov", with the year when it is not this one.
local function dayLabel(epoch)
  local label = FarmModel.DayLabel(epoch)
  if date("%Y", epoch) ~= date("%Y") then label = label .. " " .. date("%Y", epoch) end
  return label
end

-- The Monday that starts `epoch`'s week, at noon (a daylight-saving change never moves the day).
local function weekStart(epoch)
  local d = date("*t", epoch)
  local back = (d.wday + 5) % 7   -- wday 1 is Sunday: six days back to its Monday, Monday none
  return time({ year = d.year, month = d.month, day = d.day - back, hour = 12 })
end

-- Each date mode's group key (ISO, so newest first is the larger key) and label.
local DATE_GROUP = {
  day = function(s)
    local t = s.startedAt or 0
    return date("%Y-%m-%d", t), dayLabel(t)
  end,
  week = function(s)
    local w = weekStart(s.startedAt or 0)
    return date("%Y-%m-%d", w), L["Week of %s"]:format(dayLabel(w))
  end,
}

local function newGroup(key, label, depth, collapsed)
  return { group = true, key = key, label = label, depth = depth, count = 0, sec = 0, total = 0,
    collapsed = collapsed[key] == true, members = {} }
end

-- A group's totals from its rows: sessions, active time, the total at the list's price and basis
-- and its rate over that time (a dash under MIN_RATE_SEC, FarmModel.PerHour).
local function tally(g, e)
  g.count = g.count + 1
  g.sec = g.sec + (e.s.activeSec or 0)
  g.total = g.total + (e.total or 0)
end

local function finish(g) g.rate = FarmModel.PerHour(g.total, g.sec) end

local function emitRows(out, rows)
  for _, e in ipairs(rows) do out[#out + 1] = e end
end

local function byDateDesc(collapsed, rows, mode)
  local groups, order = {}, {}
  for _, e in ipairs(rows) do
    local raw, label = DATE_GROUP[mode](e.s)
    local key = mode .. ":" .. raw
    local g = groups[key]
    if not g then
      g = newGroup(key, label, 0, collapsed)
      g.sortKey = raw
      groups[key], order[#order + 1] = g, g
    end
    tally(g, e)
    g.members[#g.members + 1] = e
  end
  table.sort(order, function(a, b) return a.sortKey > b.sortKey end)
  local out = {}
  for _, g in ipairs(order) do
    finish(g)
    out[#out + 1] = g
    if not g.collapsed then emitRows(out, g.members) end
    g.members = nil
  end
  return out
end

local function zoneOf(s)
  local z = s.primaryZone
  return (z ~= nil and z ~= "") and z or L["Unknown"]
end

local function byZone(collapsed, rows)
  local zones, order = {}, {}
  for _, e in ipairs(rows) do
    local zone = zoneOf(e.s)
    local z = zones[zone]
    if not z then
      z = newGroup("zone:" .. zone, zone, 0, collapsed)
      z.subs, z.subOrder = {}, {}
      zones[zone], order[#order + 1] = z, z
    end
    tally(z, e)
    local sub = e.s.primarySubzone
    if sub and sub ~= "" and sub ~= zone then
      local g = z.subs[sub]
      if not g then
        g = newGroup("zone:" .. FarmModel.Place(e.s), sub, 1, collapsed)
        z.subs[sub], z.subOrder[#z.subOrder + 1] = g, g
      end
      tally(g, e)
      g.members[#g.members + 1] = e
    else
      z.members[#z.members + 1] = e
    end
  end
  table.sort(order, function(a, b) return a.label < b.label end)
  local out = {}
  for _, z in ipairs(order) do
    finish(z)
    out[#out + 1] = z
    table.sort(z.subOrder, function(a, b) return a.label < b.label end)
    if not z.collapsed then
      emitRows(out, z.members)
      for _, g in ipairs(z.subOrder) do
        finish(g)
        out[#out + 1] = g
        if not g.collapsed then emitRows(out, g.members) end
        g.members = nil
      end
    end
    z.members, z.subs, z.subOrder = nil, nil, nil
  end
  return out
end

--- The display list for `rows` (the list's sorted entries) under `mode` ("none" | "zone" | "day" |
--- "week"), each folded key in `collapsed` showing its header alone. Pure apart from the clock's year
--- (a day label names a year not this one). "none" answers the rows themselves.
function FP.GroupEntries(rows, mode, collapsed)
  collapsed = collapsed or {}
  if mode == "zone" then return byZone(collapsed, rows) end
  if DATE_GROUP[mode] then return byDateDesc(collapsed, rows, mode) end
  return rows
end

--- A header row's click: fold it, or unfold it.
function FP:ToggleSessionsGroup(key)
  FP.sessionsCollapsed[key] = (not FP.sessionsCollapsed[key]) or nil
  if sessions and sessions.list then sessions.list:Rearrange() end
end

-- ── the window ───────────────────────────────────────────────────────────────────────────────

local function sessionsBar(f)
  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(FP.TITLE_H)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  -- Docked: a drag on its title moves the panel it hangs from, under the same lock.
  bar:SetScript("OnDragStart", function()
    if FP.IsLocked() then return end
    FP:Window():StartMoving()
  end)
  bar:SetScript("OnDragStop", function()
    FP:Window():StopMovingOrSizing()
    FP._savePosition()
  end)
  f.titleBar = bar
  local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("CENTER")
  title:SetText(L["Farm sessions"])
  f.title = title
  NS.Skin.TitleBar(bar)
  -- A companion: close alone.
  local marks = NS.Browser:MakeTitleMarks(bar, f, function() FP:HideSessions() end, true, nil)
  NS.Skin.Header(f, { title = title, right = marks, bars = { bar } })
end

--- The zone filter's pick (nil: All zones).
function FP:SetSessionsZone(zone)
  FP.sessionsZone = (zone ~= nil and zone ~= ALL_ZONES) and zone or nil
  debug("farm sessions zone -> %s", tostring(FP.sessionsZone))
  self:RefreshSessions()
end

-- The Vendor / AH switch's two halves, each with its hover (#53).
local PRICE_CHOICES = {
  { value = "vendor", label = "Vendor", tip = function()
    return "text", L["Vendor"], L["Values the items at the vendor's price."] end },
  { value = "ah", label = "AH", tip = function()
    return "text", L["AH"], L["Values the items at their AH price. An item with no AH price counts at its vendor price."] end },
}

local function dropdown(tools, width, x, onSelect)
  local dd = NS.MakeDropdown(tools, width)
  if dd then
    dd:SetHeight(20)
    dd:ClearAllPoints()
    dd:SetPoint("LEFT", tools, "LEFT", x, 0)
    dd.onSelect = onSelect
  end
  return dd
end

-- The tool row: the zone filter and the Group dropdown left (none on an install without the library's
-- dropdown: the list then shows every zone, ungrouped), the two switches right.
local function sessionsTools(f)
  local tools = CreateFrame("Frame", nil, f)
  tools:SetHeight(TOOL_H)
  f.tools = tools
  f.zoneFilter = dropdown(tools, ZONE_W, 0, function(v) FP:SetSessionsZone(v) end)
  f.groupBy = dropdown(tools, GROUP_W, ZONE_W + TOOL_GAP, function(v) FP:SetSessionsGroup(v) end)
  f.seg = FarmHud.Switch(tools, function(v) FP:SetBasis(v) end, 0)
  f.price = FarmHud.Switch(tools, function(v) FP:SetSessionsPrice(v) end, 2 * FarmHud.SEG_W + 8, PRICE_CHOICES)
  f.hints = {}
  for i = 1, #FP.SESSIONS_HINT do
    local fs = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    NS.Skin.Font(fs)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 8 + (#FP.SESSIONS_HINT - i) * HINT_H)
    fs:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 8 + (#FP.SESSIONS_HINT - i) * HINT_H)
    f.hints[i] = fs
  end
end

local function paintHints(f)
  local FT = NS.FarmTab
  local gold, blue = FT.Star(FT.STAR_GOLD), FT.Star(FT.STAR_BLUE)
  for i, fs in ipairs(f.hints) do
    fs:SetText(L[FP.SESSIONS_HINT[i]]:format(gold, blue))
    tint(fs, "text.disabled")
  end
end

--- Place the tool row and the list under the title (and a mode strip, while one shows), the hint
--- lines under the list.
function FP:LayoutSessions()
  local f = sessions
  if not f then return end
  local top = FP.TITLE_H + 6
  for _, strip in ipairs({ f.simStrip, f.testStrip }) do
    if strip and strip:IsShown() and strip.BodyOffset then top = top + (strip:BodyOffset() or 0) end
  end
  f.tools:ClearAllPoints()
  f.tools:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -top)
  f.tools:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -top)
  f.host:ClearAllPoints()
  f.host:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -(top + TOOL_H + 6))
  f.host:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8 + #f.hints * HINT_H + 4)
  if f.list then f.list:Relayout() end
end

local function tooltipGroup()
  local Tip = LibStub and LibStub("LibKa0s-Tooltip-1.0", true)
  if Tip and Tip.SetGroup then Tip.SetGroup(FP:Window(), function() return { sessions } end) end
end

-- The columns: the shared row half's (modules/FarmTab.lua), each header row's totals in Active, the
-- total and the rate (#53).
local GROUP_TEXT = {
  active = function(g) return FarmModel.Short(g.sec) end,
  total = function(g) return FarmModel.GoldCoins(g.total) end,
  rate = function(g) return FarmModel.RateCoins(g.rate) end,
}

local function columns()
  local cols = NS.FarmTab.Columns(SESSION_KEYS, SESSION_WIDTHS, PRICE_LABELS.ah)
  for _, col in ipairs(cols) do col.groupText = GROUP_TEXT[col.key] end
  return cols
end

-- The total and rate headers name the price (#53): "AH total" / "Vendor total", and the total's hover
-- says how an item with no AH price counts.
local function paintPriceHeaders(list, price)
  for _, col in ipairs(list.spec.columns) do
    local label = PRICE_LABELS[price][col.key]
    if label then col.label = L[label] end
    if col.key == "total" then col.tip = L[PRICE_TIPS[price]] end
  end
  list:PaintHeader()
end

local function ensureSessions()
  if sessions then return sessions end
  local FT = NS.FarmTab
  -- Parented to UIParent, not the panel, so the master scale applies once (B:ApplyChrome on each).
  local f = CreateFrame("Frame", "LootHistoryFarmSessions", UIParent, "BackdropTemplate")
  sessions = f
  f:SetSize(SESSIONS_W, SESSIONS_H)
  -- The read tier (frame-layering-§1 T4 WINDOW, HIGH), one above the panel it docks to (§11.3).
  f:SetFrameStrata(C.LAYERS.STRATA.WINDOW)
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:SetPoint("TOPLEFT", FP:Window(), "TOPRIGHT", 2, 0)
  sessionsBar(f)
  f.simStrip = NS.Browser.MakeSimStrip(f, function() FP:LayoutSessions() end)
  -- The strip marks the farm part's sample (#51, F77), so its end stops that part.
  f.testStrip = NS.Browser.MakeTestModeStrip and NS.Browser.MakeTestModeStrip(f, function() FP:LayoutSessions() end,
    function() FP:SetTestMode(false) end)
  sessionsTools(f)
  f.host = CreateFrame("Frame", nil, f)
  f:HookScript("OnHide", function() debug("farm sessions hidden") end)
  NS.Browser:ApplySkin(f, nil, { noTopBar = true })
  NS.Browser:ApplyChrome(f)
  FP:LayoutSessions()
  f.list = NS.FarmList.New(f.host, {
    columns = columns(),
    sortKey = "date", sortAsc = false,
    -- The host is anchored, not sized: the list is handed the width it spans (the window less its
    -- 8 px sides), as the Details window's lists are (F8).
    width = function() return (f:GetWidth() or SESSIONS_W) - 16 end,
    empty = L["No saved farm sessions yet."],
    onClick = FT.RowClick, onDoubleClick = FT.RowDoubleClick, tip = FT.RowTip,
    arrange = function(rows) return FP.GroupEntries(rows, FP.SessionsGroup(), FP.sessionsCollapsed) end,
    groupSpan = "zone",
    onGroupClick = function(e, button) if button ~= "RightButton" then FP:ToggleSessionsGroup(e.key) end end,
  })
  f:Hide()
  tooltipGroup()
  return f
end

-- The sessions the list shows, each as { s, char }: this character's saved sessions in
-- Farm:ActiveStore(), or in test mode every sample session, whose characters are the History
-- sample's and never this one (#51, F77).
local function mySessions()
  local store, out = NS.Farm:ActiveStore(), {}
  local test = NS.FarmTab.StoreKind() == "test"
  for char, mine in pairs(store) do
    if test or char == NS.Util.PlayerKey() then
      for _, s in ipairs(mine.sessions or {}) do out[#out + 1] = { s = s, char = char } end
    end
  end
  return out
end

--- The zone filter's choices: the places (zone and subzone, FarmModel.Place, #51 F80) of the sessions
--- the list shows, sorted, each once.
function FP.SessionZones()
  local seen, out = {}, {}
  for _, e in ipairs(mySessions()) do
    local z = FarmModel.Place(e.s)
    if z ~= "" and not seen[z] then seen[z] = true; out[#out + 1] = z end
  end
  table.sort(out)
  return out
end

--- This character's saved sessions in Farm:ActiveStore() (every sample session in test mode, F77)
--- in the zone filter's zone (every zone when none is picked), as list entries at the list's price
--- (#53, AH by default) on the HUD's basis (F2), each place's best starred gold and the best of them
--- all blue. A pick no session has any more is dropped first.
function FP.SessionEntries()
  local FT = NS.FarmTab
  local kind = FT.StoreKind()
  local zone = FP.sessionsZone
  if zone then
    local found = false
    for _, z in ipairs(FP.SessionZones()) do found = found or z == zone end
    if not found then FP.sessionsZone, zone = nil, nil end
  end
  local basis, price = FP.Basis(), FP.SessionsPrice()
  local out = {}
  for _, m in ipairs(mySessions()) do
    if not zone or FarmModel.Place(m.s) == zone then out[#out + 1] = FT.Entry(m.s, kind, m.char, price, basis) end
  end
  return FT.MarkBest(out, price, basis)
end

local function paintZoneFilter(f)
  local dd = f.zoneFilter
  if not dd then return end
  local opts = { { value = ALL_ZONES, label = L["All zones"] } }
  for _, z in ipairs(FP.SessionZones()) do opts[#opts + 1] = { value = z, label = z } end
  dd:SetOptions(opts)
  dd:SelectValue(FP.sessionsZone or ALL_ZONES)
end

local function paintGroupBy(f)
  local dd = f.groupBy
  if not dd then return end
  local opts = {}
  for i, o in ipairs(NS.SchemaFarm.GROUP_OPTIONS) do opts[i] = { value = o.value, label = L[o.text] } end
  dd:SetOptions(opts)
  dd:SelectValue(FP.SessionsGroup())
end

--- Repaint the sessions list: its strips, the tool row and its rows.
function FP:RefreshSessions()
  local f = sessions
  if not f then return end
  local kind = NS.FarmTab.StoreKind()
  if f.simStrip then f.simStrip:SetShown(kind == "sim") end
  if f.testStrip then f.testStrip:SetShown(kind == "test") end
  self:LayoutSessions()
  local entries = FP.SessionEntries()
  paintZoneFilter(f)
  paintGroupBy(f)
  FarmHud.PaintSwitch(f.seg, FP.Basis())
  FarmHud.PaintSwitch(f.price, FP.SessionsPrice())
  paintHints(f)
  paintPriceHeaders(f.list, FP.SessionsPrice())
  f.list:SetData(entries)
end

--- Show the sessions list beside the panel (the panel must be up; it closes with it).
function FP:ShowSessions()
  if not self:IsShown() then return end
  NS.FadeShow(ensureSessions())   -- through the fader (FF-2, LibKa0s#98)
  self:RefreshSessions()
  debug("farm sessions shown")
end

function FP:HideSessions()
  if sessions then NS.FadeHide(sessions) end
end

-- The LOGICAL state (FF-2, C5): false from the start of a fade-out.
function FP:SessionsShown() return sessions ~= nil and NS.FadeShown(sessions) end

--- The panel's Sessions button.
function FP:ToggleSessions()
  if self:SessionsShown() then return self:HideSessions() end
  return self:ShowSessions()
end

--- The sessions list frame (a test seam), nil before its first show.
function FP:SessionsWindow() return sessions end
