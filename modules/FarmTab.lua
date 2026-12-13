local _, NS = ...
-- luacheck: ignore 212/self
NS.FarmTab = NS.FarmTab or {}
local FT = NS.FarmTab
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above
local FarmList = NS.FarmList    -- load-time upvalue: modules/FarmList.lua loads above
local L = NS.L

-- modules/FarmTab.lua — the History window's Farm tab (#39, farm spec
-- docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §7.5, §7.6; mockups #39 "Saved sessions"),
-- and the saved-session row half both session lists share:
--
--   the tab     every character's saved sessions in Farm:ActiveStore() (the test sample in test mode,
--               the simulation's store while one runs), filtered by Search (name or zone), Character
--               and Zone; Date, Character, Zone, Active, Total, Gross/h and the best-per-zone star.
--               A header band names it, switches Sessions / Insights (#48), cycles the Measure (both
--               part of the tab's saved view) and says what a click does. The open session is not
--               listed: it is on the panel. Insights is modules/FarmInsightsView.lua's pane, built
--               the first time it shows, over the same filter and Measure, on the HUD's Gross / Net
--               (the switch the band shows while Insights is up).
--   the rows    FT.Entry, the column builders, the click routes (summary, Details, the menu) and
--               the Rename and Delete popups, read at call time by the panel's sessions list
--               (modules/FarmPanel.lua) too.
--
-- A click opens the session's summary, a double-click its Details window and a right-click the
-- Rename / Delete menu (NS.BrowserTable:ShowMenu, the POPUP tier). Both edits go through
-- Farm:Rename / Farm:Delete, which write Store() (a simulation's row edits the simulation's store)
-- and refuse a test-mode sample row.

local BAR_H, GAP = 22, 4
local COALESCE = 0.25
local MEASURES = { "money", "vendor", "ah" }
local MEASURE_WORD = { money = "Money", vendor = "Vendor", ah = "AH" }
local VIEWS = { "sessions", "insights" }
local VIEW_WORD = { sessions = "Sessions", insights = "Insights" }
local VIEW_TIP = { sessions = "The saved sessions, one row each.",
  insights = "How farming went across the sessions listed: rates, zones, items and money." }
local VIEW_W = 66
local STAR_FALLBACK = "Interface\\Common\\FavoritesIcon"
local SAVED_REASONS = { finish = true, rename = true, delete = true, store = true }
FT.HINT = "Click a row for its summary. Double-click for its full record. Right-click to rename or delete."
FT.INSIGHTS_HINT = "Click a zone to list its sessions alone. Click the best tile for its summary."

FT.sortKey, FT.sortAsc, FT.measure, FT.view = "date", false, nil, nil

local function debug(fmt, ...)
  if NS.State.debug and NS.Debug then NS.Debug("UI", fmt, ...) end
end

-- ── the saved-session rows (shared with the sessions list) ───────────────────────────────────

--- Which store the session lists read now: "test" (the sample), "sim" or "live".
function FT.StoreKind()
  if NS.State and NS.State.testFarm then return "test" end
  if NS.SimStores and NS.SimStores.farm then return "sim" end
  return "live"
end

--- The measure the Farm tab shows: its own pick, else AH value (the feedback round's F3 retired the
--- Headline value setting it used to follow).
function FT.Measure()
  return FT.measure or "ah"
end

--- The view the Farm tab shows: "sessions" (the list) or "insights" (#48).
function FT.View()
  return FT.view == "insights" and "insights" or "sessions"
end

--- One list entry for saved session `s` of character `char` in store `kind`, at `measure` on `basis`
--- ("gross" when nil; the sessions list passes the HUD's, F2).
function FT.Entry(s, kind, char, measure, basis)
  local total = FarmModel.Value(s.totals or FarmModel.Totals(s), measure, basis or "gross")
  return { s = s, ref = { store = kind, char = char, id = s.id }, total = total,
    rate = FarmModel.PerHour(total, s.activeSec or 0), best = false, basis = basis or "gross" }
end

--- Mark each place's best entry (zone and subzone, #51 F80: FarmModel.BestPerZone over the sessions
--- listed, at `measure` on `basis`, gross when nil). A
--- session id is unique only within its character, and the tab lists every character, so the model
--- reads a proxy per entry whose id is the entry's index.
function FT.MarkBest(entries, measure, basis)
  local proxies = {}
  for i, e in ipairs(entries) do
    local s = e.s
    proxies[i] = { id = i, primaryZone = s.primaryZone, primarySubzone = s.primarySubzone,
      activeSec = s.activeSec, totals = s.totals,
      startedAt = s.startedAt, items = s.items, money = s.money, costs = s.costs }
  end
  local best = FarmModel.BestPerZone(proxies, measure, basis)
  for i, e in ipairs(entries) do e.best = best[i] == true end
  return entries
end

local function lower(v) return tostring(v or ""):lower() end

--- Whether saved session `s` of `char` passes the tab's filter: Search on name or place, Character,
--- Zone (the session's zone and subzone, FarmModel.Place, #51 F80).
function FT.Matches(s, char, f)
  local place = FarmModel.Place(s)
  if f.char and not f.char[char] then return false end
  if f.zone and not f.zone[place] then return false end
  local text = f.text and lower(f.text)
  if text and text ~= "" then
    return lower(s.name):find(text, 1, true) ~= nil or lower(place):find(text, 1, true) ~= nil
  end
  return true
end

--- The Farm tab's entries: every character's saved sessions in `store` that pass `f`, at `measure`.
function FT.Rows(store, kind, f, measure)
  local out = {}
  for char, mine in pairs(store or {}) do
    for _, s in ipairs(mine.sessions or {}) do
      if FT.Matches(s, char, f or {}) then out[#out + 1] = FT.Entry(s, kind, char, measure) end
    end
  end
  return FT.MarkBest(out, measure)
end

-- The totals in gold, silver and copper ("1,466<g> 12<s>", F7; #46 F64).
local function goldText(copper) return FarmModel.GoldCoins(copper) end

-- A character key's name part, as drawn: while a simulation runs the player's own key reads as the sample
-- "you" (NS.LedgerFormat.HolderLabel, LibKa0s#138); the key itself stays real.
local function charName(char)
  char = char ~= nil and NS.LedgerFormat.HolderLabel(char) or char
  return (tostring(char or ""):match("^(.-)%-") or tostring(char or ""))
end

local function starText(e)
  if not e.best then return "" end
  local r, g, b = NS.SkinColor("sem.gold")
  return NS.IconMarkup("star", STAR_FALLBACK, 0, r, g, b)
end

--- The list columns by key, as FarmList column specs (the two lists pick and size their own). Each
--- `tip` is its header's one-line explanation (F23).
FT.COLUMNS = {
  date = { key = "date", label = "Date", align = "LEFT", text = function(e) return FarmModel.DayLabel(e.s.startedAt) end,
    sort = function(e) return e.s.startedAt or 0 end, tip = "The day the session started." },
  char = { key = "char", label = "Character", align = "LEFT", text = function(e) return charName(e.ref.char) end,
    color = function(e) return NS.Compat.ClassColor(e.s.classFile) end, defaultAsc = true,
    tip = "The character who farmed it." },
  zone = { key = "zone", label = "Zone", align = "LEFT", text = function(e) return FarmModel.Place(e.s) end,
    defaultAsc = true, tip = "The zone the session spent the most time in, and its subzone with the most time there." },
  active = { key = "active", label = "Active", align = "RIGHT", text = function(e) return FarmModel.Short(e.s.activeSec) end,
    sort = function(e) return e.s.activeSec or 0 end,
    tip = "Hours and minutes the clock ran. Paused time is not counted." },
  total = { key = "total", label = "Total", align = "RIGHT", text = function(e) return goldText(e.total) end,
    sort = function(e) return e.total end,
    tip = "Money looted plus the items at the column's price. Net takes the session's costs off." },
  rate = { key = "rate", label = "Gross/h", align = "RIGHT", text = function(e) return FarmModel.RateCoins(e.rate) end,
    sort = function(e) return e.rate or -1 end, tip = "The total per active hour." },
  star = { key = "star", label = "", align = "LEFT", text = starText, sort = function(e) return e.best and 1 or 0 end,
    tipTitle = "Best", tip = "The best per hour of the sessions listed in this zone and subzone." },
}

-- ── export (LibKa0s#122) ──
-- Each list column's export cell is plain (no coin icons, no star glyph, the full Name-Realm), with
-- the machine value beside it where there is one: epoch, seconds, copper, a rate rounded to copper.

local function round(x) return x and math.floor(x + 0.5) or nil end
local function plainMoney(copper) return copper and NS.Export.Money(round(copper)) or "" end
FT.COLUMNS.date.export = function(e) return e.s.startedAt and date("%Y-%m-%d %H:%M", e.s.startedAt) or "" end
FT.COLUMNS.date.raw = function(e) return e.s.startedAt end
FT.COLUMNS.char.export = function(e) return e.ref.char end
FT.COLUMNS.active.export = function(e) return FarmModel.Short(e.s.activeSec) end
FT.COLUMNS.active.raw = function(e) return e.s.activeSec or 0 end
FT.COLUMNS.total.export = function(e) return plainMoney(e.total) end
FT.COLUMNS.total.raw = function(e) return round(e.total) end
FT.COLUMNS.rate.export = function(e) return plainMoney(e.rate) end
FT.COLUMNS.rate.raw = function(e) return round(e.rate) end
FT.COLUMNS.star.export = function(e) return e.best and "best" or "" end
-- The session's name is searched (FT.Matches) but not a list column; the export carries it.
local NAME_COLUMN = { key = "name", label = "Name", export = function(e) return e.s.name or "" end }
local EXPORT_KEYS = { "date", "name", "char", "zone", "active", "total", "rate", "star" }

--- The sessions list's export columns: the list's, in its order, the session name after Date, the
--- star column labeled Best and the Total and rate columns labeled as the list labels them.
function FT.ExportColumns(labels)
  local out = {}
  for i, key in ipairs(EXPORT_KEYS) do
    local src = key == "name" and NAME_COLUMN or FT.COLUMNS[key]
    local c = {}
    for k, v in pairs(src) do c[k] = v end
    if key == "star" then c.label = "Best" end
    if labels and labels[key] then c.label = labels[key] end
    out[i] = c
  end
  return out
end

--- The sessions export as a LibKa0s-Export-1.0 table over `rows` (FT.Entry entries, in display order).
function FT.ExportTable(rows)
  local labels = {}
  if FT.list then
    for _, c in ipairs(FT.list.spec and FT.list.spec.columns or {}) do labels[c.key] = c.label ~= "" and c.label or nil end
  end
  return { title = "Farm sessions", columns = FT.ExportColumns(labels), rows = rows or {} }
end

--- Copies of the columns `keys` names, each with its width (nil: the flexible one), label and tip.
function FT.Columns(keys, widths, labels)
  local out = {}
  for i, key in ipairs(keys) do
    local c = {}
    for k, v in pairs(FT.COLUMNS[key]) do c[k] = v end
    c.width = widths[i]
    c.label = L[(labels and labels[key]) or c.label]
    c.tip = c.tip and L[c.tip]
    c.tipTitle = c.tipTitle and L[c.tipTitle]
    out[i] = c
  end
  return out
end

-- ── the row routes and the two popups (§7.6) ─────────────────────────────────────────────────

local function refuseTest(ref)
  if ref and ref.store == "test" then
    NS.Print(NS.Farm.TEST_REFUSAL)
    return true
  end
  return false
end

--- The Rename popup on saved session `ref` (refused, with a line, on a test-mode sample row).
function FT.AskRename(ref)
  if refuseTest(ref) then return false end
  local s = NS.FarmDetails.Resolve(ref)
  if not (s and type(StaticPopup_Show) == "function") then return false end
  StaticPopup_Show("KA0S_LOOTHISTORY_FARM_RENAME", s.name, nil, { ref = ref, name = s.name })
  return true
end

--- The Delete confirm on saved session `ref` (refused, with a line, on a test-mode sample row). `discard`
--- asks in the summary's word instead (#51, owner 2026-12-06: the button and its confirm say the same).
function FT.AskDelete(ref, discard)
  if refuseTest(ref) then return false end
  local s = NS.FarmDetails.Resolve(ref)
  if not (s and type(StaticPopup_Show) == "function") then return false end
  local which = discard and "KA0S_LOOTHISTORY_FARM_DISCARD" or "KA0S_LOOTHISTORY_FARM_DELETE"
  StaticPopup_Show(which, s.name, FarmModel.DayLabel(s.startedAt), { ref = ref })
  return true
end

--- The right-click menu's items for an entry, as data (tests/test_farm_tab.lua reads them).
function FT.RowActions(e)
  local ref = e.ref
  return {
    { label = L["Rename\226\128\166"], enabled = true, fn = function() FT.AskRename(ref) end },
    { label = NS.BrowserTable.DangerLabel(L["Delete\226\128\166"]), icon = "clear", enabled = true,
      fn = function() FT.AskDelete(ref) end },
  }
end

--- A row click: the right button opens the menu at the row, any other the session's summary.
function FT.RowClick(e, button, row)
  if button == "RightButton" then
    NS.BrowserTable:ShowMenu(row, FT.RowActions(e))
    return "menu"
  end
  NS.FarmDetails:OpenSummary(e.ref)
  return "summary"
end

--- A row double-click: the session's full record.
function FT.RowDoubleClick(e)
  NS.FarmDetails:Open(e.ref)
end

local function clockOf(epoch) return epoch and date("%H:%M", epoch) or "" end

--- A row's hover (F23): the session's name over its zone, character, times and both rates (Vendor and
--- AH per hour, on the entry's basis), as FarmList.ShowTip's "lines" descriptor. The click hint is
--- each list's own (the sessions list's foot, the Farm tab's header band), so the tooltip leaves it out.
function FT.RowTip(e)
  local s = e.s
  local place = FarmModel.Place(s)
  local title = (s.name ~= "" and s.name) or (place ~= "" and place) or L["Unknown"]
  local t = s.totals or FarmModel.Totals(s)
  local active, basis = s.activeSec or 0, e.basis or "gross"
  local function rate(measure) return FarmModel.RateCoins(FarmModel.PerHour(FarmModel.Value(t, measure, basis), active)) end
  local r, g, b = NS.Compat.ClassColor(s.classFile)
  local word = L[basis == "net" and "Net" or "Gross"]
  return "lines", title, {
    { label = L["Zone"], text = place },
    { label = L["Character"], text = charName(e.ref.char), valueColor = r and { r, g, b } or nil },
    { label = L["Date"], text = FarmModel.DayLabel(s.startedAt) .. " " .. date("%Y", s.startedAt) },
    { label = L["Time"], text = clockOf(s.startedAt) .. " " .. L["to"] .. " " .. clockOf(s.endedAt or s.startedAt) },
    { label = L["Active"], text = FarmModel.Short(active) },
    { label = L["Vendor"] .. " /h (" .. word .. ")", text = rate("vendor") },
    { label = L["AH"] .. " /h (" .. word .. ")", text = rate("ah") },
  }
end

local function editBox(dialog)
  return dialog and (rawget(dialog, "EditBox") or rawget(dialog, "editBox"))
end

if type(StaticPopupDialogs) == "table" then
  -- Rename (an edit box, 48 characters): an empty answer restores the zone's name. The session
  -- reference arrives as the popup's data, never through a module-level variable.
  StaticPopupDialogs["KA0S_LOOTHISTORY_FARM_RENAME"] = {
    text = "Rename the farm session \"%s\". Leave it empty to use its zone and subzone.",
    button1 = L["Rename"],
    button2 = L["Cancel"],
    hasEditBox = true,
    maxLetters = FarmModel.NAME_MAX,
    OnShow = function(self, data)
      local eb = editBox(self)
      if eb and data then eb:SetText(data.name or ""); eb:HighlightText() end
    end,
    OnAccept = function(self, data)
      local eb = editBox(self)
      if data and eb then NS.Farm:Rename(data.ref, eb:GetText()) end
    end,
    EditBoxOnEnterPressed = function(eb, data)
      if data then NS.Farm:Rename(data.ref, eb:GetText()) end
      eb:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
    preferredIndex = 3,
  }
  StaticPopupDialogs["KA0S_LOOTHISTORY_FARM_DELETE"] = {
    text = "Delete the farm session \"%s\" from %s? This cannot be undone.",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(_, data) if data then NS.Farm:Delete(data.ref) end end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
    preferredIndex = 3,
  }
  -- The summary's Discard asks the same thing in its own word (#51).
  StaticPopupDialogs["KA0S_LOOTHISTORY_FARM_DISCARD"] = {
    text = "Discard the farm session \"%s\" from %s? This cannot be undone.",
    button1 = L["Discard"],
    button2 = L["Cancel"],
    OnAccept = function(_, data) if data then NS.Farm:Delete(data.ref) end end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
    preferredIndex = 3,
  }
end

-- ── the tab ──────────────────────────────────────────────────────────────────────────────────

local TAB_KEYS = { "date", "char", "zone", "active", "total", "rate", "star" }
-- Total and Gross/h fit a full g/s/c value ("12,345g 67s 89c") unscaled down to a 600 px pane (#46 F64).
local TAB_WIDTHS = { 60, 110, nil, 54, 110, 110, 24 }

local function measureLabel()
  return L["Measure"] .. ": " .. L[MEASURE_WORD[FT.Measure()] or "AH"]
end

--- The Measure button's click: Money, then Vendor, then AH, then Money again.
function FT:CycleMeasure()
  local cur = self.Measure()
  for i, m in ipairs(MEASURES) do
    if m == cur then FT.measure = MEASURES[i % #MEASURES + 1]; break end
  end
  if self.measureBtn then self.measureBtn.text:SetText(measureLabel()) end
  debug("farm tab measure -> %s", FT.measure)
  self:Refresh()
end

--- The Sessions / Insights switch's click (#48): the view, then a repaint.
function FT:SetView(v)
  v = v == "insights" and "insights" or nil
  if FT.view == v then return end
  FT.view = v
  debug("farm tab view -> %s", FT.View())
  self:Refresh()
end

local function buildViewSwitch(self, bar)
  self.viewSeg = {}
  local prev
  for _, v in ipairs(VIEWS) do
    local b = NS.Browser.MakeFlatButton(bar, L[VIEW_WORD[v]], VIEW_W, 18, function() FT:SetView(v) end,
      { tooltip = L[VIEW_TIP[v]] })
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 0, 0) else b:SetPoint("LEFT", self.title, "RIGHT", 10, 0) end
    self.viewSeg[v], prev = b, b
  end
  return prev
end

-- The Gross / Net switch at the band's right end, shown while Insights is up: the HUD's row, as the
-- panel's docked list's switch writes it (F9).
local function buildBasisSwitch(self, bar)
  local FH = NS.FarmHud
  local host = CreateFrame("Frame", nil, bar)
  host:SetSize(2 * FH.SEG_W, FH.SEG_H)
  host:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
  self.basisHost = host
  self.basisSeg = FH.Switch(host, function(v) NS.FarmPanel:SetBasis(v) end, 0)
end

local function buildHeader(self, pane)
  local bar = CreateFrame("Frame", nil, pane)
  bar:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
  bar:SetPoint("TOPRIGHT", pane, "TOPRIGHT", 0, 0)
  bar:SetHeight(BAR_H)
  self.title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  NS.Skin.Font(self.title)
  self.title:SetPoint("LEFT", 4, 0)
  self.title:SetText(L["Saved sessions"])
  self.title:SetTextColor(NS.SkinColor("text.heading"))
  -- A toolbar button on the tab's header band: CHROME, its tooltip centered above it (AD-92-LH).
  local switch = buildViewSwitch(self, bar)
  self.measureBtn = NS.Browser.MakeFlatButton(bar, measureLabel(), 96, 18, function() FT:CycleMeasure() end,
    { tooltip = L["Which value the Total and Gross/h columns and the Insights view show."] })
  self.measureBtn:SetPoint("LEFT", switch, "RIGHT", 10, 0)
  buildBasisSwitch(self, bar)
  self.hint = bar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  NS.Skin.Font(self.hint)
  self.hint:SetPoint("LEFT", self.measureBtn, "RIGHT", 10, 0)
  self.hint:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
  self.hint:SetJustifyH("LEFT")
  self.hint:SetWordWrap(false)
  self.hint:SetText(L[FT.HINT])
  self.hint:SetTextColor(NS.SkinColor("text.disabled"))
  self.bar = bar
end

function FT:Attach(pane)
  if self.pane then return end
  self.pane = pane
  buildHeader(self, pane)
  local host = CreateFrame("Frame", nil, pane)
  host:SetPoint("TOPLEFT", self.bar, "BOTTOMLEFT", 0, -GAP)
  host:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
  self.host = host
  -- The Insights pane's frame, filled by modules/FarmInsightsView.lua the first time it shows.
  local insights = CreateFrame("Frame", nil, pane)
  insights:SetPoint("TOPLEFT", self.bar, "BOTTOMLEFT", 0, -GAP)
  insights:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
  insights:Hide()
  self.insights = insights
  self.list = FarmList.New(host, {
    columns = FT.Columns(TAB_KEYS, TAB_WIDTHS),
    sortKey = FT.sortKey, sortAsc = FT.sortAsc,
    empty = L["No saved farm sessions match the filters."],
    onClick = FT.RowClick, onDoubleClick = FT.RowDoubleClick, tip = FT.RowTip,
    onSort = function(key, asc) FT.sortKey, FT.sortAsc = key, asc end,
  })
  pane:SetScript("OnSizeChanged", function() if FT.list then FT.list:Relayout(); FT.list:Bind() end end)
  self:Refresh()
end

-- The band and the panes for the view: the switch pressed, the Gross / Net switch and the hint, and
-- which pane shows.
local function paintView(self)
  local view = FT.View()
  local insights = view == "insights"
  for v, b in pairs(self.viewSeg) do NS.FarmHud.SetPressed(b, v == view) end
  self.basisHost:SetShown(insights)
  if insights then NS.FarmHud.PaintSwitch(self.basisSeg, NS.FarmPanel.Basis()) end
  self.hint:SetPoint("RIGHT", insights and self.basisHost or self.bar, insights and "LEFT" or "RIGHT", -4, 0)
  self.hint:SetText(L[insights and FT.INSIGHTS_HINT or FT.HINT])
  self.host:SetShown(not insights)
  self.insights:SetShown(insights)
end

--- Repaint the tab from the shared filter, the store the lists read and the measure: the list, or
--- the Insights pane (built here, the first time it shows).
function FT:Refresh()
  if not self.list then return end
  local measure = self.Measure()
  self.measureBtn.text:SetText(measureLabel())
  paintView(self)
  if FT.View() == "insights" then
    NS.FarmInsightsView:Attach(self.insights)
    NS.FarmInsightsView:Refresh()
    return
  end
  local rows = FT.Rows(NS.Farm:ActiveStore(), FT.StoreKind(), NS.Browser:CurrentFilter("Farm"), measure)
  local list = self.list
  list.sortKey, list.sortAsc = FT.sortKey, FT.sortAsc
  list:PaintHeader()
  list:SetData(rows)
end

function FT:RefreshIfShown()
  if self.pane and self.pane:IsVisible() then
    NS.Browser:RefreshFilterOptions()
    self:Refresh()
  end
end

-- ── the tab's view (P11), suggestions and lifecycle ──────────────────────────────────────────

-- The sort, the measure and the view (#48) ride in the Farm view, so Save, Reset and Clear reach
-- them. A stored column this tab does not have (a view migrated from History's) reads as Date,
-- newest first; a stored view other than Insights reads as Sessions.
local function captureView(v)
  v.sortKey, v.sortAsc, v.farmMeasure, v.farmView = FT.sortKey, FT.sortAsc, FT.measure, FT.view
end

local function applyView(view)
  if FT.COLUMNS[view.sortKey or ""] then
    FT.sortKey, FT.sortAsc = view.sortKey, view.sortAsc == true
  else
    FT.sortKey, FT.sortAsc = "date", false
  end
  FT.measure = MEASURE_WORD[view.farmMeasure or ""] and view.farmMeasure or nil
  FT.view = view.farmView == "insights" and "insights" or nil
end
FT._captureView, FT._applyView = captureView, applyView

--- The Search box's suggestions on this tab: the session names and zones matching the typed text.
function FT.Suggest(text)
  local t = lower((text or ""):match("^%s*(.-)%s*$"))
  if t == "" then return {} end
  local seen, items = {}, {}
  for _, mine in pairs(NS.Farm:ActiveStore()) do
    for _, s in ipairs(mine.sessions or {}) do
      for _, name in ipairs({ s.name or "", s.primaryZone or "", FarmModel.Place(s) }) do
        if name ~= "" and not seen[name] and lower(name):find(t, 1, true) then
          seen[name] = true
          items[#items + 1] = { text = name, value = name }
        end
      end
    end
  end
  return NS.Browser._rankSuggestions(items, text, NS.Browser._SUGGEST_MAX)
end

local function onChanged(_, reason)
  if SAVED_REASONS[reason] and FT._refresh then FT._refresh() end
end

--- Stand-up: the tab's own bus target; FARM_CHANGED (a saved list's reasons) and SETTINGS_CHANGED,
--- coalesced, repaint the tab while it is on screen.
function FT:Enable()
  if self.__ev or not NS.bus then return end
  self._refresh = NS.Coalesce(function() FT:RefreshIfShown() end, COALESCE)
  self.__ev = NS.NewBusTarget()
  self.__ev:RegisterMessage(NS.MSG.FARM_CHANGED, onChanged)
  self.__ev:RegisterMessage(NS.MSG.SETTINGS_CHANGED, function() if FT._refresh then FT._refresh() end end)
end

--- Stand-down: the bus target goes wholesale.
function FT:Disable()
  if not self.__ev then return end
  self.__ev:UnregisterAllMessages()
  self.__ev = nil
  self._refresh = nil
end

--- A skin switch: what this tab colored at build time, then a refresh while it is up.
function FT:Reskin()
  if not self.pane then return end
  self.title:SetTextColor(NS.SkinColor("text.heading"))
  self.hint:SetTextColor(NS.SkinColor("text.disabled"))
  if self.pane:IsVisible() then self:Refresh() end
end

if NS.Skin then NS.Skin.OnLooksChanged(function() FT:Reskin() end) end

NS.Browser:RegisterTab{ name = "Farm", order = 50,
  -- Saved sessions are records, not loot rows: Search, Character and Zone describe them, and Export
  -- copies them (LibKa0s#122); every other control (Group among them) is grayed, never hidden (spec §8.0).
  filters = { search = true, char = true, zone = true, export = true },
  charSource = "farm", zoneSource = "farm",
  stock = { sortKey = "date", sortAsc = false },
  captureView = captureView,
  applyView = applyView,
  suggest = function(text) return FT.Suggest(text) end,
  pick = function(item) NS.Browser.PickName(item) end,
  build = function(pane) FT:Attach(pane) end,
  refresh = function() FT:Refresh() end,
  -- Sessions: the list as shown (Current View) or every saved session in the same order (All
  -- Data). Insights: its four tables as one book. Every format (LibKa0s#122).
  export = function(title)
    if FT.View() == "insights" then
      return NS.Export:Open({ title = title, datasets = {
        { key = "currentView", label = "Current View", get = function() return NS.FarmInsightsView.ExportBook() end } } })
    end
    return NS.Export:Open({ title = title, datasets = {
      { key = "allData", label = "All Data", get = function()
        local rows = FT.Rows(NS.Farm:ActiveStore(), FT.StoreKind(), {}, FT.Measure())
        return FT.ExportTable(FT.list and FT.list:SortRows(rows) or rows)
      end },
      { key = "currentView", label = "Current View", get = function()
        return FT.ExportTable(FT.list and FT.list:Data() or {})
      end },
    } })
  end }
