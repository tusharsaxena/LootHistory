local _, NS = ...
-- luacheck: ignore 212/self
NS.FarmKillsView = NS.FarmKillsView or {}
local FKV = NS.FarmKillsView
local L = NS.L

-- modules/FarmKillsView.lua — the Details window's Kills tab (LH-FK, the owner's layout C of
-- 2026-12-13: Ka0sAddonsCommonTasks docs/2026-12-13-ISSUE_BATCH/LH_FARM_KILLS.md and its Kills.dc.html
-- mockup). Between Activity and Log. modules/FarmKills.lua answers every number; this file draws them.
--
--   the strip      Kills (and per hour), Looted, Money, Items, XP (and per hour), Value, Per kill
--   Group by       a dropdown: None, Mob (the default), Subzone, Zone, 10-minute block. The pick is
--                  the skipRender row `settings.farm.killsGroup`, written through Schema:Set
--   the table      None: one row per kill (Time, Mob, Subzone, Items, Money, XP, Value), newest
--                  first. Grouped: one row per group (the group, Kills, Items, Money, XP, Value, Per
--                  kill), sortable; a click unfolds its kills under it, newest first
--   tooltips       a group row its top drops and its share of the session's value; a kill row what
--                  that corpse dropped, its money and its experience
--   the export     FKV.ExportTable: the tab as shown, one row per kill or per group
--
-- FarmDetails builds it through FKV.New(pane, width) and drives it as one of its lists: Relayout,
-- Bind and Show(s). Reaches NS.FarmKills, NS.FarmList, NS.FarmModel, NS.FarmDetails, NS.Export and
-- NS.MakeDropdown at call time only.

local TOOL_H, STRIP_H, GROUP_W, MONEY_W = 22, 18, 150, 110
local MEASURE = "ah"   -- the Details window's value measure (the Log's): AH, the vendor price standing in
local SWATCH_MAX = 3

local View = {}
View.__index = View

local function FK() return NS.FarmKills end
local function FM() return NS.FarmModel end

-- ── the Group by pick ────────────────────────────────────────────────────────────────────────

local VALID = {}
for _, m in ipairs(NS.FarmKills.GROUP_MODES) do VALID[m] = true end

local KILLS_GROUP_PATH = "settings.farm.killsGroup"

local function farmSettings()
  local p = NS.db and NS.db.profile and NS.db.profile.settings
  return (p and p.farm) or {}
end

--- The Group by pick: "none", "mob" (the default), "subzone", "zone" or "block" (the
--- `settings.farm.killsGroup` row: a control chooses it, so it is a row, architecture-§5).
function FKV.Mode()
  local v = farmSettings().killsGroup
  return VALID[v] and v or "mob"
end

-- ── cells ────────────────────────────────────────────────────────────────────────────────────

local function muted(text) return (NS.SkinEscape("text.disabled") or "") .. text .. "|r" end

local function swatch(q)
  local r, g, b = NS.QualityColor(q)
  if not r then return "" end
  local function byte(v) return math.floor(v * 255 + 0.5) end
  return ("|TInterface\\Buttons\\WHITE8X8:9:9:0:0:8:8:0:8:0:8:%d:%d:%d|t"):format(byte(r), byte(g), byte(b))
end

--- A kill's Items cell: the count with a swatch per quality it dropped (highest first, at most three),
--- "none" for a looted corpse that dropped no item, "not looted" for a kill only the experience line saw.
function FKV.ItemsText(k)
  if not k.looted then return muted(L["not looted"]) end
  if k.count == 0 then return muted(L["none"]) end
  local parts = { FM().Grouped(k.count), " " }
  for i = 1, math.min(SWATCH_MAX, #k.qualities) do parts[#parts + 1] = swatch(k.qualities[i]) end
  return table.concat(parts)
end

local function coins(v) if v and v > 0 then return FM().Coins(v) end return "" end
local function xpText(v) if v and v > 0 then return FM().Grouped(v) end return muted("-") end

local function placeText(k)
  if k.subzone ~= "" then return k.subzone end
  return k.zone
end

local function chevron(open)
  local r, g, b = NS.SkinColor("list.header.text")
  if open then return NS.IconMarkup("chevron-down", "Interface\\Buttons\\UI-MinusButton-Up", 0, r, g, b) end
  return NS.IconMarkup("chevron-right", "Interface\\Buttons\\UI-PlusButton-Up", 0, r, g, b)
end

-- ── tooltips ─────────────────────────────────────────────────────────────────────────────────

local function itemLine(s, id, qty)
  local it = s.items and s.items[id]
  local name = (it and it.link and it.link:match("%[(.-)%]")) or ("item " .. tostring(id))
  local unit = it and (it.au or it.vu) or 0
  local r, g, b = nil, nil, nil
  if it and it.q then r, g, b = NS.QualityColor(it.q) end
  return { label = name .. " x" .. FM().Grouped(qty), text = coins(qty * unit), color = r and { r, g, b } or nil }
end

--- A kill row's tooltip: "Mob · 41:52" over its place, then each item, its money and its experience
--- ("Not looted" for a kill only the experience line saw).
function FKV.KillTip(s, k)
  local rows = {}
  local place = k.subzone ~= "" and (k.subzone .. ", " .. k.zone) or k.zone
  if place ~= "" then rows[#rows + 1] = { label = place, text = "" } end
  if not k.looted then rows[#rows + 1] = { label = L["Not looted"], text = "" } end
  for _, e in ipairs(k.items) do rows[#rows + 1] = itemLine(s, e[1], e[2]) end
  if k.copper > 0 then rows[#rows + 1] = { label = L["Money"], text = FM().Coins(k.copper) } end
  if k.xp > 0 then rows[#rows + 1] = { label = L["Experience"], text = FM().Grouped(k.xp) } end
  return "lines", k.label .. " \194\183 " .. FM().Clock(k.t), rows
end

--- A group row's tooltip: "<group> · n kills", its five top drops and its share of the session's value.
function FKV.GroupTip(s, g, sessionValue)
  local rows = { { label = L["Top drops"], text = "" } }
  for _, d in ipairs(FK().TopDrops(s, g.members, MEASURE, 5)) do rows[#rows + 1] = itemLine(s, d.id, d.qty) end
  if #rows == 1 then rows[1] = { label = L["No item drops"], text = "" } end
  local share = (sessionValue and sessionValue > 0) and math.floor(g.value * 100 / sessionValue + 0.5) or 0
  rows[#rows + 1] = { label = L["Share of session value"], text = share .. "%" }
  return "lines", (L["%s \194\183 %d kills"]):format(g.label, g.kills), rows
end

-- ── the two tables ───────────────────────────────────────────────────────────────────────────

local FLAT = {
  { key = "t", label = "Time", width = 64, text = function(k) return FM().Clock(k.t) end,
    sort = function(k) return k.t end, tip = "Time since the session started." },
  { key = "label", label = "Mob", text = function(k) return k.label end, defaultAsc = true,
    tip = "The creature, from the experience line or the corpse. Hover a row for what it dropped." },
  { key = "place", label = "Subzone", width = 130, text = placeText, defaultAsc = true,
    tip = "Where it died (the zone where there is no subzone)." },
  { key = "count", label = "Items", width = 80, text = FKV.ItemsText,
    sort = function(k) return k.looted and k.count or -1 end,
    tip = "Items looted from the corpse, a swatch per quality. Not looted: only the experience line saw it." },
  { key = "copper", label = "Money", width = MONEY_W, align = "RIGHT", text = function(k) return coins(k.copper) end,
    sort = function(k) return k.copper end, tip = "Money looted from the corpse." },
  { key = "xp", label = "XP", width = 70, align = "RIGHT", text = function(k) return xpText(k.xp) end,
    sort = function(k) return k.xp end, tip = "Experience the kill gave." },
  { key = "value", label = "Value", width = MONEY_W, align = "RIGHT", text = function(k) return coins(k.value) end,
    sort = function(k) return k.value end, tip = "Its items at the AH price, the vendor price standing in, plus its money." },
}

-- A grouped table's cell: the group's own value, or the kill's (blank where a kill has none).
local function either(groupFn, killFn)
  return function(e)
    if e.kind == "group" then return groupFn(e) end
    return killFn and killFn(e) or ""
  end
end

local GROUPED = {
  { key = "label", label = "Mob", defaultAsc = true, sort = function(g) return g.order end,
    tip = "The group. Click a row to show or hide its kills; hover it for its top drops." },
  { key = "kills", label = "Kills", width = 50, align = "RIGHT",
    text = either(function(g) return FM().Grouped(g.kills) end), sort = function(g) return g.kills end,
    tip = "How many kills the group holds." },
  { key = "count", label = "Items", width = 80, text = either(function(g) return FM().Grouped(g.items) end, FKV.ItemsText),
    sort = function(g) return g.items end, tip = "Items looted." },
  { key = "copper", label = "Money", width = MONEY_W, align = "RIGHT",
    text = either(function(g) return coins(g.money) end, function(k) return coins(k.copper) end),
    sort = function(g) return g.money end, tip = "Money looted." },
  { key = "xp", label = "XP", width = 70, align = "RIGHT",
    text = either(function(g) return xpText(g.xp) end, function(k) return xpText(k.xp) end),
    sort = function(g) return g.xp end, tip = "Experience gained." },
  { key = "value", label = "Value", width = MONEY_W, align = "RIGHT",
    text = either(function(g) return coins(g.value) end, function(k) return coins(k.value) end),
    sort = function(g) return g.value end,
    tip = "Items at the AH price, the vendor price standing in, plus money." },
  { key = "perKill", label = "Per kill", width = MONEY_W, align = "RIGHT",
    text = either(function(g) return coins(g.perKill) end), sort = function(g) return g.perKill end,
    tip = "The group's value over its kills: which mob pays." },
}

local function localized(cols)
  local out = {}
  for i, col in ipairs(cols) do
    local c = {}
    for k, v in pairs(col) do c[k] = v end
    c.label, c.tip = L[col.label], col.tip and L[col.tip]
    out[i] = c
  end
  return out
end

-- ── the view ─────────────────────────────────────────────────────────────────────────────────

--- The grouped table's first cell: a group's chevron and label, or under it a kill's time and what
--- tells it apart (its subzone under a mob, its mob under anything else).
function View:LabelText(e)
  if e.kind == "group" then return chevron(self.expanded[e.key]) .. "  " .. e.label end
  local other = self.mode == "mob" and placeText(e) or e.label
  return "        " .. FM().Clock(e.t) .. " \194\183 " .. other
end

-- The display list under grouping: each group, then its kills when unfolded.
function View:Arrange(groups)
  local out = {}
  for _, g in ipairs(groups) do
    out[#out + 1] = g
    if self.expanded[g.key] then
      for _, k in ipairs(g.members) do out[#out + 1] = k end
    end
  end
  return out
end

function View:Toggle(g)
  self.expanded[g.key] = not self.expanded[g.key] or nil
  self.grouped:Rearrange()
end

local function makeList(view, host, cols, opts)
  local spec = { columns = localized(cols), width = view.width, empty = L["No kills yet."],
    tip = function(e)
      local s = view.s
      if not s then return nil end
      if e.kind == "group" then return FKV.GroupTip(s, e, view.sessionValue) end
      return FKV.KillTip(s, e)
    end }
  for k, v in pairs(opts) do spec[k] = v end
  return NS.FarmList.New(host, spec)
end

local function makeText(parent)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  NS.Skin.Font(fs)
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  return fs
end

--- The Kills tab over `pane`, its lists `width()` wide (the Details window's content width).
function FKV.New(pane, width)
  local self = setmetatable({ pane = pane, width = width, expanded = {}, mode = FKV.Mode() }, View)
  self.strip = makeText(pane)
  self.strip:SetPoint("TOPLEFT", pane, "TOPLEFT", 2, 0)
  self.strip:SetPoint("TOPRIGHT", pane, "TOPRIGHT", -2, 0)
  self.strip:SetHeight(STRIP_H)
  self.groupLabel = makeText(pane)
  self.groupLabel:SetPoint("TOPLEFT", pane, "TOPLEFT", 2, -(STRIP_H + 4))
  self.groupLabel:SetHeight(TOOL_H)
  self.groupLabel:SetText(L["Group by:"])
  NS.Skin.Text(self.groupLabel, "disabled")
  self.groupBy = NS.MakeDropdown(pane, GROUP_W)
  if self.groupBy then
    self.groupBy:SetHeight(20)
    self.groupBy:ClearAllPoints()
    self.groupBy:SetPoint("LEFT", self.groupLabel, "RIGHT", 6, 0)
    self.groupBy.onSelect = function(v) self:SetMode(v) end
    local opts = {}
    for i, m in ipairs(NS.FarmKills.GROUP_MODES) do opts[i] = { value = m, label = L[NS.FarmKills.GROUP_LABELS[m]] } end
    self.groupBy:SetOptions(opts)
  end
  local top = STRIP_H + TOOL_H + 10
  self.flatHost, self.groupHost = CreateFrame("Frame", nil, pane), CreateFrame("Frame", nil, pane)
  for _, host in ipairs({ self.flatHost, self.groupHost }) do
    host:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -top)
    host:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
  end
  self.flat = makeList(self, self.flatHost, FLAT, { sortKey = "t", sortAsc = false })
  local groupCols = {}
  for i, col in ipairs(GROUPED) do groupCols[i] = col end
  local first = {}
  for k, v in pairs(GROUPED[1]) do first[k] = v end
  first.text = function(e) return self:LabelText(e) end
  groupCols[1] = first
  self.grouped = makeList(self, self.groupHost, groupCols, { sortKey = "perKill", sortAsc = false,
    arrange = function(groups) return self:Arrange(groups) end,
    onClick = function(e) if e.kind == "group" then self:Toggle(e) end end })
  return self
end

--- The list the pick shows.
function View:Current() return self.mode == "none" and self.flat or self.grouped end

--- Switch Group by to `v` (written through the schema), then draw the session again.
function View:SetMode(v)
  if not VALID[v] then return end
  if FKV.Mode() ~= v then NS.Schema:Set(KILLS_GROUP_PATH, v) end
  self.mode, self.expanded = v, {}
  if self.s then self:Show(self.s) end
end

function View:Relayout() self:Current():Relayout() end
function View:Bind() self:Current():Bind() end

--- The strip's text for `sum` (FarmKills.Summary): each figure after its muted label.
function FKV.StripText(sum)
  local fm = FM()
  local function pair(label, value) return muted(L[label]) .. " " .. value end
  local function rate(v) return v and (" (" .. fm.Grouped(math.floor(v)) .. "/h)") or "" end
  return table.concat({
    pair("Kills", fm.Grouped(sum.kills) .. rate(sum.killsPerHour)),
    pair("Looted", fm.Grouped(sum.looted)),
    pair("Money", fm.Coins(sum.money)),
    pair("Items", fm.Grouped(sum.items)),
    pair("XP", fm.Grouped(sum.xp) .. rate(sum.xpPerHour)),
    pair("Value", fm.Coins(sum.value)),
    pair("Per kill", sum.perKill and fm.Coins(sum.perKill) or "-"),
  }, "    ")
end

local function activeSec(s)
  if s.endedAt then return s.activeSec or 0 end
  return FM().Elapsed(s, time())
end

--- The tab's model for session `s`: its kill rows, the strip's totals and the session's value.
function FKV.Model(s)
  local entries = FK().Entries(s, MEASURE)
  local t = NS.Farm:Totals(s)
  return { entries = entries, summary = FK().Summary(entries, activeSec(s)),
    sessionValue = FM().Value(t, MEASURE, "gross") }
end

--- Draw session `s`: the strip, the pick, and the list it picks.
function View:Show(s)
  if self.s ~= s then self.expanded = {} end
  self.s, self.mode = s, FKV.Mode()
  local m = FKV.Model(s)
  self.sessionValue = m.sessionValue
  self.strip:SetText(s.trimmed and "" or FKV.StripText(m.summary))   -- a cleared session's kills are not 0
  if self.groupBy then self.groupBy:SelectValue(self.mode) end
  self.flatHost:SetShown(self.mode == "none")
  self.groupHost:SetShown(self.mode ~= "none")
  local list = self:Current()
  list.spec.empty = select(2, FKV.Cleared(s)) or L["No kills yet."]
  if self.mode == "none" then
    list:Relayout()
    list:SetData(m.entries)
  else
    list.spec.columns[1].label = L[NS.FarmKills.GROUP_LABELS[self.mode]]
    list:Relayout()
    list:SetData(FK().Group(m.entries, self.mode))
  end
end

--- The rows the shown list holds, in its sort (never the unfolded kills).
function View:Rows() return self:Current():Data() end

--- What the Log and Kills tabs say of a session whose detail the retention cleared, and the line where
--- their rows were; nil for any other. It names no day count: the setting may have changed since.
function FKV.Cleared(s)
  if not s.trimmed then return nil end
  return L["Cleared with old history (Keep history for). The session's totals are kept."], L["Cleared with old history."]
end

--- The note under the tab: a cleared session says so; a session saved before kills were recorded says so; a trimmed record says
--- how many it shows; otherwise what cannot be seen.
function FKV.Note(s)
  local cleared = FKV.Cleared(s)
  if cleared then return cleared end
  if s.kills == nil then return L["This session was saved before kills were recorded."] end
  if (s.killsDropped or 0) > 0 then
    return (L["Showing the most recent %s kills."]):format(FM().Grouped(NS.Constants.FARM.KILL_CAP))
  end
  if NS.Compat.ClientKey() == "forever" then
    return L["Lists the kills you looted or gained experience from; a kill with neither is not listed."]
  end
  return L["Lists the kills you looted or gained experience from. A kill with neither cannot be seen: the combat log is closed to addons."]
end

-- ── export ───────────────────────────────────────────────────────────────────────────────────

local function plainMoney(c) return (c and c > 0) and NS.Export.Money(math.floor(c + 0.5)) or "" end
local function moneyCol(get)
  return function(e) return plainMoney(get(e)) end, function(e) local v = get(e); return v and math.floor(v + 0.5) or nil end
end
local function plainItems(k)
  if not k.looted then return L["not looted"] end
  return k.count
end

local function exportCols(cols, fields)
  local out = {}
  for i, col in ipairs(cols) do
    local c = { key = col.key, label = L[col.label], align = col.align }
    local f = fields[col.key]
    if f then c.export, c.raw = f[1], f[2] end
    out[i] = c
  end
  return out
end

local FLAT_EXPORT = {
  t = { function(k) return NS.FarmModel.Clock(k.t) end },
  label = { function(k) return k.label end },
  place = { placeText },
  count = { plainItems },
  copper = { moneyCol(function(k) return k.copper end) },
  xp = { function(k) return k.xp end },
  value = { moneyCol(function(k) return k.value end) },
}

local GROUPED_EXPORT = {
  label = { function(g) return g.label end },
  kills = { function(g) return g.kills end },
  count = { function(g) return g.items end },
  copper = { moneyCol(function(g) return g.money end) },
  xp = { function(g) return g.xp end },
  value = { moneyCol(function(g) return g.value end) },
  perKill = { moneyCol(function(g) return g.perKill end) },
}

--- The Kills tab of session `s` as an Export table, as shown: one row per kill (None) or per group
--- (the pick's), in `view`'s sort when the tab was built, else newest first or by value per kill.
function FKV.ExportTable(s, view)
  local mode = FKV.Mode()
  local entries = FK().Entries(s, MEASURE)
  if mode == "none" then
    local rows = view and view.flat:SortRows(entries)
    if not rows then
      rows = {}
      for i = #entries, 1, -1 do rows[#rows + 1] = entries[i] end
    end
    return { title = L["Kills"], columns = exportCols(FLAT, FLAT_EXPORT), rows = rows }
  end
  local groups = FK().Group(entries, mode)
  local rows = view and view.grouped:SortRows(groups)
  if not rows then
    table.sort(groups, function(a, b)
      if a.perKill ~= b.perKill then return a.perKill > b.perKill end
      return tostring(a.order) < tostring(b.order)
    end)
    rows = groups
  end
  local cols = exportCols(GROUPED, GROUPED_EXPORT)
  cols[1].label = L[NS.FarmKills.GROUP_LABELS[mode]]
  return { title = L["Kills"], columns = cols, rows = rows }
end
