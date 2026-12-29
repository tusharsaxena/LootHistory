local _, NS = ...
NS.Browser = NS.Browser or {}
local B = NS.Browser

-- The History window's SHARED filter bar (issue #13): B:BuildFilterBar, the static option sets it
-- seeds its dropdowns from and the bar's four buttons. Split out of modules/Browser.lua, which
-- owns the window shell and the dataset-driven option builders, and modules/BrowserViews.lua, which
-- owns the view logic this bar reads through the B._ helpers below. Loads directly after
-- modules/BrowserViews.lua (TOC), so every helper is already published when these file-scope
-- locals capture it.
local WHITE = "Interface\\Buttons\\WHITE8X8"
local setToFilter       = B._setToFilter
local applyQualityFloor = B._applyQualityFloor
local ApplyFilter       = B._applyFilter
local currentKey        = B._currentKey
local boundOptions      = B._options.bound
local qualityOptions    = B._options.quality

-- Static option sets. "all" is the sentinel for "no filter"; onSelect maps it to nil.
-- (Quality is data-driven — see qualityOptions in modules/BrowserWidgets.lua — so any quality the history actually contains,
-- Heirloom / Poor / Artifact included, shows up and absent ones don't clutter.)
-- Ordered to mirror the table's column layout: Date, Quality, Type, Source, Zone, Character.
local GROUP_OPTIONS = {
  { value = "none", label = "Group: None" },
  { value = "day", label = "Group: Day" },
  { value = "quality", label = "Group: Quality" },
  { value = "type", label = "Group: Type" },
  { value = "typesub", label = "Group: Type & SubType" },
  { value = "source", label = "Group: Source" },
  { value = "zone", label = "Group: Zone" },
  { value = "char", label = "Group: Character" },
  { value = "dir", label = "Group: Direction" },
  { value = "holder", label = "Group: Holder" },
}
-- Modes only a tab's own `groups` list offers (Holdings' SubType); History's menu stays the set above.
local GROUP_EXTRA = {
  { value = "subtype", label = "Group: SubType" },
  { value = "week", label = "Group: Week" },   -- the Farm tab's (R8-LH3), as the sessions list groups
}

-- The Group menu for a tab spec: History's full set by default, or exactly the spec's `groups`, in
-- its order (Browser:SyncGroupControl).
local function groupOptionsFor(spec)
  if not (spec and spec.groups) then return GROUP_OPTIONS end
  local byValue, out = {}, {}
  for _, set in ipairs({ GROUP_OPTIONS, GROUP_EXTRA }) do
    for _, o in ipairs(set) do byValue[o.value] = o end
  end
  for _, v in ipairs(spec.groups) do out[#out + 1] = byValue[v] end
  return out
end

local DATE_OPTIONS = {
  { value = "all", label = "Date: All" },
  { value = "today", label = "Today" },
  { value = "7d", label = "Last 7 days" },
  { value = "30d", label = "Last 30 days" },
  { value = "90d", label = "Last 90 days" },
  { value = "1y", label = "Last year" },
}

-- The farm tabs' Min. time filter (R8-LH3): a session's active seconds at least the pick. The value is
-- the view's stored key; B.MinTimeSec turns it into seconds (nil for Any).
local MINTIME_OPTIONS = {
  { value = "any", label = "Min. time: Any", sec = nil },
  { value = "5m", label = "Min. time: 5 m", sec = 300 },
  { value = "15m", label = "Min. time: 15 m", sec = 900 },
  { value = "30m", label = "Min. time: 30 m", sec = 1800 },
  { value = "1h", label = "Min. time: 1 h", sec = 3600 },
}

--- The seconds a Min. time key stands for, nil for Any (or an unknown key).
function B.MinTimeSec(key)
  for _, o in ipairs(MINTIME_OPTIONS) do if o.value == key then return o.sec end end
  return nil
end

-- Direction filter (timeline-ledger spec §7). Values are the stored `dir` tokens; a legacy row with
-- no `dir` reads as IN everywhere (Util.RowDir, Database's dirSet match).
local DIR_OPTIONS = {
  { value = "all",  label = "Direction: All" },
  { value = "IN",   label = "Gains" },
  { value = "OUT",  label = "Losses" },
  { value = "MOVE", label = "Transfers" },
}

-- ── Search suggestions (P9) ──────────────────────────────────────────────────────────────────
-- The rows the Search box's autocomplete offers on History and Insights, and the pick both share
-- with Holdings. B:Suggest (modules/BrowserViews.lua) routes the list to the active tab's spec.
local SUGGEST_MAX = 8

local function trimLower(text)
  return ((text or ""):match("^%s*(.-)%s*$") or ""):lower()
end

local function qualityColor(q)
  if q == nil or not (NS.Analytics and NS.Analytics._qualityColor) then return nil end
  return NS.Analytics._qualityColor(q)
end

--- `items` ({ text, ... }) narrowed to the names containing `text`, names that START with it first,
--- then alphabetical, at most `max`. Pure; shared by every tab's provider.
function B._rankSuggestions(items, text, limit)
  local t, out, prefix = trimLower(text), {}, {}
  if t == "" then return out end
  for _, it in ipairs(items) do
    local at = it.text:lower():find(t, 1, true)
    if at then prefix[it] = (at == 1); out[#out + 1] = it end
  end
  table.sort(out, function(a, b)
    if prefix[a] ~= prefix[b] then return prefix[a] end
    local la, lb = a.text:lower(), b.text:lower()
    if la ~= lb then return la < lb end
    return a.text < b.text
  end)
  for i = #out, (limit or SUGGEST_MAX) + 1, -1 do out[i] = nil end
  return out
end

--- History's and Insights' suggestions: the distinct item and currency names among the rows the
--- shared filter shows with the typed text set aside, from the ACTIVE dataset (the sample in test
--- mode), each in its quality's color. Gold rows are not names a player searches for, so they are
--- left out. A name is offered once, colored by the first row that carries it.
---
--- KEPT AND NARROWED (PL-R-LootHistory, the audit's DEBOUNCE 8): the names are kept per (rows,
--- filter without its text), so a keystroke walks no row; and a text that adds to the last one ranks
--- only the names the last one matched.
local suggestState = {}

local function suggestKey(f)
  local records = NS.Database:ActiveHistory()
  return tostring(records) .. "#" .. #records .. "@" .. NS.Database:Rev() .. "|" .. NS.BrowserTable.FilterSig(f)
end

local function distinctNames(f)
  local seen, items = {}, {}
  for _, r in ipairs(NS.Database:QueryList(NS.Database:ActiveHistory(), f)) do
    local name = r.itemName
    if name and name ~= "" and r.kind ~= "GOLD" and not seen[name] then
      seen[name] = true
      items[#items + 1] = { text = name, value = name, color = qualityColor(r.quality) }
    end
  end
  return items
end

function B.SuggestNames(text)
  local t = trimLower(text)
  if t == "" then return {} end
  local f = B:CurrentFilter()
  f.text = nil
  local key, st = suggestKey(f), suggestState
  if st.key ~= key then
    st = { key = key, items = distinctNames(f) }
    suggestState = st
  end
  local pool = (st.lastText and st.lastHits and t:find(st.lastText, 1, true)) and st.lastHits or st.items
  local hits = {}
  for _, it in ipairs(pool) do
    if it.text:lower():find(t, 1, true) then hits[#hits + 1] = it end
  end
  st.lastText, st.lastHits = t, hits
  return B._rankSuggestions(hits, text, SUGGEST_MAX)
end

--- A name picked from History's, Insights' or Holdings' list: Search reads exactly that name and the
--- filter applies.
function B.PickName(item)
  B:SetSearchText(item and item.text or "")
end

--- Put `text` in the Search box and apply it, as typing it would. Answers whether the filter text
--- CHANGED (and so the shared filter re-applied and the active tab repainted). The client fires the
--- box's OnTextChanged from SetText; when it did not (the headless kit, or no box on a degraded
--- install) the filter is applied here instead, so it is applied exactly once either way.
function B:SetSearchText(text)
  text = text or ""
  local want = (text ~= "") and text or nil
  local before, hadThing = self.activeFilter.text, self.activeFilter.thing ~= nil
  if self._search then self._search:SetText(text) end
  -- A live id filter (#55) counts as a change too: the text replaces it.
  if self.activeFilter.text ~= want or self.activeFilter.thing then
    if self._onSearchText then
      self._onSearchText(text)
    else
      self._exactLabel, self.activeFilter.thing, self.activeFilter.text = nil, nil, want
      ApplyFilter()
    end
  end
  return before ~= want or hadThing
end

B._qualityColorOrNil = qualityColor
B._SUGGEST_MAX = SUGGEST_MAX

-- Published for the headless suite (tests/test_browser.lua), beside the pure helpers
-- modules/BrowserViews.lua publishes.
B._dateOptions  = DATE_OPTIONS
B._minTimeOptions = MINTIME_OPTIONS
B._groupOptions = GROUP_OPTIONS
B._groupOptionsFor = groupOptionsFor

-- ── Control widths: every label on one line ──────────────────────────────────────────────────
-- Owner feedback (P4): fixed widths let "Direction: 2 selected" and "Quality: Common+" wrap onto a
-- second line. Each dropdown is now as wide as the widest collapsed label it can show, measured
-- with its OWN label FontString (GetUnboundedStringWidth) at build time, and that label is pinned
-- to one non-wrapping line. What can be measured is every STATIC label: the static option sets,
-- the "All" sentinels, "Quality: <q>+" for every quality, every bound state and source, and the
-- library's "<Prefix>: N selected" summary (N up to the option count for a fixed list, two digits
-- for a data-driven one). A data-driven SINGLE pick (one zone, one item type, one character) can be
-- any length, so it is not widened for: it truncates on its one line instead of wrapping.
--
-- FLOOR is the width each control shipped with, so a control never narrows (and a headless font
-- that measures 0 builds the bar exactly as before). Direction and Bound share the larger of their
-- two widths (owner ask), and Group stays as wide as the Date dropdown directly below it.
local GAP, SEARCH_MIN = 8, 120   -- the gap between controls; the narrowest the Search box may get
local ROW1_Y, ROW2_Y = 0, -24    -- the two rows' y offsets inside the bar
-- The library's collapsed label sits 6 px in from the left and 16 px in from the right (the arrow),
-- plus 4 px so the longest label never touches the arrow.
local DD_PAD = 6 + 16 + 4
local FLOOR = { group = 120, dir = 104, date = 120, bound = 96, quality = 100, type = 112,
                subtype = 100, source = 100, zone = 146, char = 146, mintime = 110 }
local ROW2_KEYS = { "date", "bound", "quality", "type", "subtype", "source", "zone", "char" }
local MAX_QUALITY = 8      -- Poor (0) through WoW Token (8): every quality the Quality list can offer
local OPEN_COUNT  = 99     -- a data-driven list's "N selected" is measured at two digits

local function addLabels(out, opts)
  for _, o in ipairs(opts) do out[#out + 1] = o.label end
end

-- The library's multi-select summary, "<Prefix>: N selected", for every N from 2 to `maxN`.
local function addSummaries(out, prefix, maxN)
  for n = 2, maxN do out[#out + 1] = prefix .. ": " .. n .. " selected" end
end

-- Every static collapsed label each control can show, keyed like B._dd.
local function widthLabels()
  local L = { group = {}, date = {}, dir = {}, mintime = {}, bound = { "Bound: All" },
              quality = { "Quality: All" }, source = { "Source: All" },
              type = { "Type: All" }, subtype = { "SubType: All" }, zone = { "Zone: All" },
              char = { "Character: All", "Character: Current" } }
  addLabels(L.group, GROUP_OPTIONS)
  addLabels(L.group, GROUP_EXTRA)
  addLabels(L.date, DATE_OPTIONS)
  addLabels(L.mintime, MINTIME_OPTIONS)
  addLabels(L.dir, DIR_OPTIONS)
  addSummaries(L.dir, "Direction", #DIR_OPTIONS - 1)
  for _, k in ipairs(B._boundOrder) do L.bound[#L.bound + 1] = B._boundLabel[k] end
  addSummaries(L.bound, "Bound", #B._boundOrder)
  for q = 0, MAX_QUALITY do
    local name = NS.Item.QualityLabel(q)
    L.quality[#L.quality + 1] = name
    L.quality[#L.quality + 1] = "Quality: " .. name .. "+"   -- the minimum-quality "All" label
  end
  addSummaries(L.quality, "Quality", MAX_QUALITY + 1)
  for _, label in pairs(NS.Constants.SourceLabel) do L.source[#L.source + 1] = label end
  for key, prefix in pairs({ source = "Source", type = "Type", subtype = "SubType", zone = "Zone",
                             char = "Character" }) do
    L[key][#L[key] + 1] = prefix .. ": " .. OPEN_COUNT .. " selected"
  end
  return L
end

-- Each control's width from `measure(key, text)` (pixels): the widest label + DD_PAD, never under
-- FLOOR, with the two pairings applied. Pure given the measurer, so the suite drives it directly.
local function filterWidths(measure)
  local w = {}
  for key, labels in pairs(widthLabels()) do
    local widest = 0
    for _, text in ipairs(labels) do widest = math.max(widest, measure(key, text) or 0) end
    w[key] = math.max(FLOOR[key], math.ceil(widest) + DD_PAD)
  end
  w.dir = math.max(w.dir, w.bound); w.bound = w.dir
  w.group = math.max(w.group, w.date); w.date = w.group
  return w
end

-- A label's unbounded width in `fs`'s own font. The FontString's text is put back afterwards.
local function measureLabel(fs, text)
  local old = fs:GetText()
  fs:SetText(text)
  local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()
  fs:SetText(old or "")
  return type(w) == "number" and w or 0
end

-- The collapsed Character button's hover (owner ruling F2): when its label is cut off, the picked
-- characters by their whole names, one a line; a label drawn whole shows nothing. The button is
-- CHROME, so the tooltip is attached above it (Compat.PlaceTooltip "chrome").
function B._charButtonTip(dd)
  if not NS.Util.IsCutOff(dd.text) then return end
  local names = {}
  for k in pairs(dd._selected or {}) do names[#names + 1] = NS.LedgerFormat.HolderLabel(k) end
  if #names == 0 then return end
  table.sort(names)
  local tt = NS.Compat.OwnTooltip(dd)
  if not tt then return end
  local r, g, b = NS.SkinColor("gtip.title")
  for _, name in ipairs(names) do tt:AddLine(name, r, g, b) end
  tt:Show()
  NS.Compat.PlaceTooltip(dd, "chrome")
  dd.__nameTip = true
end

-- ── The farm tabs' two rows (R8-LH3, owner Option A) ─────────────────────────────────────────
-- Farm and Insights: Farm lay the bar out by rows of their own (a spec's `barRows`), every other tab
-- keeps the grid below. A row is `{ keys, flex, right }`: `keys` packed from the left with no holes
-- (the flexible one, `flex`, as wide as the row leaves, never under its floor), then `right` packed
-- against the bar's right edge, so each row's left block ends one gap before its right one (R8B-LH2:
-- row 1's Search takes all the spare, no cap, so Min. time ends one gap before Save). Row 1 is the
-- filters and Save / Reset / Clear, row 2 the Measure and Basis switches, the hint and Export. Farm
-- Insights has no list to group, so its row 1 leaves Group out.
-- Save / Reset / Clear and Export are one block (R8B-LH1, owner shot 35): three equal buttons side by
-- side over Export, which spans exactly their width. The block is the History grid's at the same bar
-- width (filterBarLayout below: Export's width, split three ways), so it is identical across tabs.
local SEG_W, HINT_MIN = 56, 40
local FARM_ROW2 = { keys = { "measureLabel", "measure", "basisLabel", "basis", "hint" }, flex = "hint",
                    right = { "export" } }
local function farmRows(withGroup)
  local row1 = { "search", "date", "zone", "char" }
  if withGroup then row1[#row1 + 1] = "group" end
  row1[#row1 + 1] = "mintime"
  return { { keys = row1, flex = "search", right = { "save", "reset", "clear" } },
           FARM_ROW2 }
end
--- A farm tab spec's `barRows`: Farm's with Group, Insights: Farm's without.
function B.FarmBarRows(withGroup) return farmRows(withGroup) end

-- The three buttons over an Export `blockW` wide: equal widths, two gaps, the left-most (Save)
-- absorbing the 0-2px rounding remainder. The grid and the farm rows both size them here.
local function blockButtons(blockW)
  local btn = math.floor((blockW - 2 * GAP) / 3)
  return blockW - 2 * GAP - 2 * btn, btn
end

-- The fixed widths of the farm rows' non-dropdown controls; the two labels as measured (B._labelW).
-- `blockW` is Export's width (the floor when nil), the buttons split from it.
local function rowWidth(w, labelW, k, blockW)
  blockW = blockW or B._EXPORT_MIN
  if k == "measure" then return 3 * SEG_W end
  if k == "basis" then return 2 * SEG_W end
  if k == "save" then return (blockButtons(blockW)) end
  if k == "reset" or k == "clear" then return select(2, blockButtons(blockW)) end
  if k == "export" then return blockW end
  if k == "search" then return SEARCH_MIN end
  if k == "hint" then return HINT_MIN end
  return (labelW and labelW[k]) or w[k] or 0
end

-- The narrowest a row can be: every control at its width, the flexible one at its floor (the
-- buttons and Export at a block `blockW` wide, the floor when nil).
local function rowMin(row, w, labelW, blockW)
  local n, sum = 0, 0
  for _, list in ipairs({ row.keys, row.right or {} }) do
    for _, k in ipairs(list) do n = n + 1; sum = sum + rowWidth(w, labelW, k, blockW) end
  end
  return sum + (n - 1) * GAP
end

local filterBarLayout   -- the History grid, defined below; the farm rows take its Export width

--- Lay `rows` out on a bar `barW` wide: { x, w, y, keys } (keys: the set placed). Pure given the
--- widths, so the suite drives it directly.
local function rowsLayout(widths, barW, rows, labelW)
  local x, w, y, keys = {}, {}, {}, {}
  local blockW = filterBarLayout(widths, barW).w.export
  for i, row in ipairs(rows) do
    local ry = (i == 1) and ROW1_Y or ROW2_Y
    local flexW = rowWidth(widths, labelW, row.flex)
    local spare = barW - rowMin(row, widths, labelW, blockW)
    if spare > 0 then flexW = flexW + spare end
    local cursor = 0
    for _, k in ipairs(row.keys) do
      w[k] = (k == row.flex) and flexW or rowWidth(widths, labelW, k)
      x[k], y[k], keys[k] = cursor, ry, true
      cursor = cursor + w[k] + GAP
    end
    local right = row.right or {}
    local edge = barW
    for j = #right, 1, -1 do
      local k = right[j]
      w[k] = rowWidth(widths, labelW, k, blockW)
      edge = edge - w[k]
      x[k], y[k], keys[k] = edge, ry, true
      edge = edge - GAP
    end
  end
  return { x = x, w = w, y = y, keys = keys }
end
B._rowsLayout, B._rowMin = rowsLayout, rowMin

-- The dropdown block's span left of the Export column: row 2's eight dropdowns and their gaps, or
-- row 1's Group + Direction + a minimum Search box if that is ever the wider, or the farm tabs' row 1
-- (R8-LH3) less the Export column MinWidth adds, so their row fits the window's floor too.
local function spanOf(w)
  local row2 = (#ROW2_KEYS - 1) * GAP
  for _, k in ipairs(ROW2_KEYS) do row2 = row2 + w[k] end
  local farm = 0
  if w.mintime then farm = rowMin(farmRows(true)[1], w, B._labelW) - GAP - B._EXPORT_MIN end
  return math.max(row2, w.group + GAP + w.dir + GAP + SEARCH_MIN, farm)
end

-- The span at the built bar's measured widths, or at the floor widths before the bar is built
-- (B:MinWidth in modules/Browser.lua reads it either way).
function B:ToolbarSpan()
  return spanOf(self._ddWidths or filterWidths(function() return 0 end))
end

-- ── Layout: the bar fills the window, scaled by one ratio (P6 Task 3) ─────────────────────────
-- Owner feedback: the controls stopped ~120px short of the right border while the left gap was the
-- 6px pane margin. Row 2 now spans the bar exactly, so the right gap always equals the left one:
--   * each row-2 control i (eight dropdowns + Export) has a base width b_i — its measured one-line
--     width (filterWidths), Export its EXPORT_MIN floor;
--   * A = barW - 8 gaps; r = A / sum(b_i), floored at 1 so nothing narrows below its base;
--   * w_i = floor(b_i * r), and Export takes the rounding remainder so the row ends exactly at
--     barW (when r == 1 the row is just the base widths, which the window floor guarantees fit).
-- One ratio for every control keeps their proportions — the widest label stays the widest box.
-- Row 1 sits on row 2's grid: Group over Date, Direction over Bound (same x and width), the
-- Save/Reset/Clear cluster over Export's x-range, and the search box fills between them.
-- Pure given the widths, so the suite drives it directly; B:LayoutFilterBar applies it.
local LAYOUT_ROW2 = { "date", "bound", "quality", "type", "subtype", "source", "zone", "char",
                      "export" }
local ON_ROW1 = { group = true, dir = true, search = true, save = true, reset = true, clear = true }
-- The grid's controls: every other control (the farm tabs' Min. time, switches, labels and hint) is
-- hidden on a tab that lays the bar out by the grid.
local GRID_KEYS = { group = true, dir = true, search = true, save = true, reset = true, clear = true,
  date = true, bound = true, quality = true, type = true, subtype = true, source = true, zone = true,
  char = true, export = true }

function filterBarLayout(widths, barW)
  local base = {}
  for _, k in ipairs(LAYOUT_ROW2) do base[k] = widths[k] end
  base.export = B._EXPORT_MIN
  local sum = 0
  for _, k in ipairs(LAYOUT_ROW2) do sum = sum + base[k] end
  local avail = barW - (#LAYOUT_ROW2 - 1) * GAP
  local r = math.max(1, avail / sum)
  local x, w, cursor, used = {}, {}, 0, 0
  for i, k in ipairs(LAYOUT_ROW2) do
    if i < #LAYOUT_ROW2 then
      w[k] = math.floor(base[k] * r)
      used = used + w[k]
    else
      w[k] = (r > 1) and (avail - used) or base[k]
    end
    x[k] = cursor
    cursor = cursor + w[k] + GAP
  end
  x.group, w.group = x.date, w.date
  x.dir, w.dir = x.bound, w.bound
  -- Three buttons, two gaps, exactly Export's width (blockButtons).
  w.save, w.reset = blockButtons(w.export)
  w.clear = w.reset
  x.save = x.export
  x.reset = x.save + w.save + GAP
  x.clear = x.reset + w.reset + GAP
  x.search = x.dir + w.dir + GAP
  w.search = math.max(0, x.save - GAP - x.search)
  return { r = r, base = base, x = x, w = w }
end

B._filterWidths, B._DD_PAD, B._SEARCH_MIN = filterWidths, DD_PAD, SEARCH_MIN
B._filterBarLayout, B._FILTER_GAP = filterBarLayout, GAP
B._SEG_W = SEG_W

--- The layout for `spec` on a bar `barW` wide, as { x, w, y, keys }: the spec's own `barRows`
--- (the farm tabs, R8-LH3), else the grid. Pure given the widths.
function B._barLayoutFor(spec, widths, barW, labelW)
  if spec and spec.barRows then return rowsLayout(widths, barW, spec.barRows, labelW) end
  local L = filterBarLayout(widths, barW)
  L.y, L.keys = {}, GRID_KEYS
  for k in pairs(GRID_KEYS) do L.y[k] = ON_ROW1[k] and ROW1_Y or ROW2_Y end
  return L
end

--- The controls the active tab's layout places (B:ApplyTabFilters hides the rest).
function B.BarKeysFor(spec)
  if spec and spec.barRows then
    local keys = {}
    for _, row in ipairs(spec.barRows) do
      for _, list in ipairs({ row.keys, row.right or {} }) do for _, k in ipairs(list) do keys[k] = true end end
    end
    return keys
  end
  return GRID_KEYS
end

-- Position and size every bar control for a bar `barW` wide (the last width when nil). Cheap —
-- anchors and widths only, no rebuild — and skipped when neither the width nor the layout (the
-- grid, or a farm tab's rows) has changed, because the window's OnSizeChanged (modules/Browser.lua)
-- calls it on every frame of a drag, height-only drags included; B:ApplyTabFilters re-runs it on a
-- tab switch. A menu left open would hang off a dropdown that just moved, so it is closed first.
-- No-op on a degraded install, where the bar was never built.
function B:LayoutFilterBar(barW)
  local ctl = self._barCtl
  barW = barW or self._barW
  if not (ctl and self._ddWidths and type(barW) == "number") then return end
  local spec = B._tabSpec and B._tabSpec(B:ActiveTab())
  local kind = (spec and spec.barRows) and spec.name or "grid"
  if barW == self._barW and kind == self._barKind then return end
  self._barW, self._barKind = barW, kind
  NS.CloseMenu()
  local L = B._barLayoutFor(spec, self._ddWidths, barW, self._labelW)
  for k, c in pairs(ctl) do
    if L.keys[k] and L.x[k] then
      c:ClearAllPoints()
      c:SetPoint("TOPLEFT", self._bar, "TOPLEFT", L.x[k], L.y[k])
      c:SetWidth(L.w[k])
    end
  end
end

-- A filter-bar button (Export / Clear / Save / Reset): the house flat button at the bar's 20px
-- height, built and skinned by B.MakeFlatButton (modules/BrowserWidgets.lua), which the export
-- modal's button shares. None of the four carries a mark (see "NO MARK ON EXPORT" below); the
-- `tooltip` explains the ACTION and is anchored to the whole button.
local function makeBarButton(parent, text, width, onClick, tooltip)
  return B.MakeFlatButton(parent, text, width, 20, onClick, { tooltip = tooltip })
end

-- The plain Search box, for a Widgets shell older than minor 13 (NS.MakeSearchBox answered nil):
-- the box this bar hand-built before LibKa0s#52, moved here unchanged, so it filters exactly as it
-- did. It has no gold focus line; `onFilter(text)` is the bar's filter body.
local function makePlainSearch(bar, onFilter)
  local search = CreateFrame("EditBox", nil, bar, "BackdropTemplate")
  search:SetHeight(20)
  search:SetAutoFocus(false)
  search:SetFontObject("GameFontHighlightSmall")
  search:SetTextInsets(6, 6, 0, 0)
  search:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1,
                       insets = { left = 1, right = 1, top = 1, bottom = 1 } })
  -- The skin's input colors (Ka0s Default: the .1/.1/.12/.9 fill and .24/.24/.27/.9 edge this box
  -- always wore), read at build: this box exists only beside a Widgets shell too old to skin.
  search:SetBackdropColor(NS.Skin.Color("input.bg"))
  search:SetBackdropBorderColor(NS.Skin.Color("input.border"))
  local ph = search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  NS.Skin.Font(ph)
  ph:SetPoint("LEFT", 6, 0)
  ph:SetText("Search items…")
  search.hint = ph
  search:SetScript("OnTextChanged", function(self2)
    local t = self2:GetText() or ""
    ph:SetShown(t == "")
    onFilter(t)
  end)
  search:SetScript("OnEscapePressed", function(self2) self2:ClearFocus() end)
  search:SetScript("OnEnterPressed", function(self2) self2:ClearFocus() end)
  return search
end

-- Build the SHARED, singleton filter bar (issue #13) into `bar` — a window-level host anchored
-- once in EnsureFrame, above every tab pane. One set of controls; each tab keeps its own state on
-- them (P11, BrowserViews.lua "Per-tab views"). The footer is shared window chrome too (built in EnsureFrame); this function
-- owns only the two rows of controls:
--   Row 1: Group by · Direction · [search…] · Save · Reset · Clear
--   Row 2: column filters in table order — Date · Bound · Quality · Type · SubType · Source ·
--          Zone · Character · Export
-- Nothing is anchored here: every control's position and width belong to B:LayoutFilterBar, which
-- the window re-runs whenever its width changes.
-- A row-2 text on the farm tabs (R8-LH3): one line in a 20 px host frame the layout places and
-- sizes (a frame, like every other bar control), vertically centered, cut with an ellipsis when the
-- host is narrower than the text. The FontString is `host.fs`.
local function barText(bar, text, template)
  local host = CreateFrame("Frame", nil, bar)
  host:SetSize(40, 20)
  local fs = host:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  NS.Skin.Font(fs)
  fs:SetAllPoints(host)
  fs:SetJustifyH("LEFT")
  if fs.SetJustifyV then fs:SetJustifyV("MIDDLE") end
  fs:SetWordWrap(false)
  if fs.SetMaxLines then fs:SetMaxLines(1) end
  fs:SetText(text)
  host.fs = fs
  return host
end

-- A segmented switch on the bar: one flat button per choice, side by side in a host as wide as they
-- are, `onPick(value)` each one's write. The host carries `buttons` keyed by value.
local function segmented(bar, choices, onPick)
  local host = CreateFrame("Frame", nil, bar)
  host:SetSize(#choices * SEG_W, 20)
  host.buttons = {}
  for i, c in ipairs(choices) do
    local v = c.value
    local b = B.MakeFlatButton(host, NS.L[c.label], SEG_W, 20, function() onPick(v) end, { tooltip = c.tip and NS.L[c.tip] })
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", host, "TOPLEFT", (i - 1) * SEG_W, 0)
    host.buttons[v] = b
  end
  return host
end

B.MEASURE_CHOICES = {
  { value = "money", label = "Money", tip = "The money looted alone." },
  { value = "vendor", label = "Vendor", tip = "Money looted plus the items at their vendor price." },
  { value = "ah", label = "AH", tip = "Money looted plus the items at their AH price, the vendor price where there is none." },
}
B.BASIS_CHOICES = {
  { value = "gross", label = "Gross", tip = "Before the session's costs." },
  { value = "net", label = "Net", tip = "With the session's costs (repairs and the like) taken off." },
}

--- The farm tabs' row-2 controls (R8-LH3), built once into the shared bar beside the rest: the
--- Measure and Basis labels and switches and the hint. The Measure writes the active tab's own pick
--- (its spec's `setMeasure`), the Basis the HUD's row (FarmPanel:SetBasis, which paints at once).
function B:BuildFarmBarControls(bar, ctl)
  ctl.measureLabel = barText(bar, NS.L["Measure"])
  ctl.measure = segmented(bar, B.MEASURE_CHOICES, function(v)
    local spec = B._tabSpec(B:ActiveTab())
    if spec and spec.setMeasure then spec.setMeasure(v) end
    B:PaintBarSwitches()
  end)
  ctl.basisLabel = barText(bar, NS.L["Basis"])
  ctl.basis = segmented(bar, B.BASIS_CHOICES, function(v)
    if NS.FarmPanel and NS.FarmPanel.SetBasis then NS.FarmPanel:SetBasis(v) end
    B:PaintBarSwitches()
  end)
  ctl.hint = barText(bar, "", "GameFontDisableSmall")
  ctl.hint.fs:SetTextColor(NS.SkinColor("text.disabled"))
  self._barHint = ctl.hint.fs
  self._labelW = { measureLabel = math.ceil(measureLabel(ctl.measureLabel.fs, NS.L["Measure"])),
                   basisLabel = math.ceil(measureLabel(ctl.basisLabel.fs, NS.L["Basis"])) }
  -- A headless font measures 0: the labels then take a sane floor.
  if self._labelW.measureLabel < 1 then self._labelW.measureLabel = 50 end
  if self._labelW.basisLabel < 1 then self._labelW.basisLabel = 32 end
  B._labelW = self._labelW
end

--- Press the active farm tab's Measure and the HUD's Basis on the bar's two switches.
function B:PaintBarSwitches()
  local ctl, FH = self._barCtl, NS.FarmHud
  if not (ctl and ctl.measure and FH and FH.SetPressed) then return end
  local spec = B._tabSpec(B:ActiveTab())
  local measure = spec and spec.measure and spec.measure()
  for v, b in pairs(ctl.measure.buttons) do FH.SetPressed(b, v == measure) end
  local basis = NS.FarmPanel and NS.FarmPanel.Basis and NS.FarmPanel.Basis()
  for v, b in pairs(ctl.basis.buttons) do FH.SetPressed(b, v == basis) end
end

--- The active tab's Search hint and row-2 hint (R8-LH3): a spec's `searchHint` and `barHint` (a
--- string or a function answering one), else the History window's "Search items…" and none.
function B:PaintBarTexts(spec)
  local box = self._search
  local hint = box and box.hint
  if hint and hint.SetText then hint:SetText(NS.L[(spec and spec.searchHint) or "Search items…"]) end
  if self._barHint then
    local h = spec and spec.barHint
    if type(h) == "function" then h = h() end
    self._barHint:SetText(h or "")
    self._barHint:SetTextColor(NS.SkinColor("text.disabled"))
  end
end

function B:BuildFilterBar(bar)
  -- REFUSE TO DRAW rather than build dead controls. The ten dropdowns below are the whole point
  -- of this bar, and NS.MakeDropdown answers nil on an install with no LibKa0s: a bar of buttons
  -- that open no menu is strictly worse than no bar. The FIRST dropdown is the probe -- one real
  -- control, not a throwaway -- and `self._dd` is published only once it exists, so it stays nil
  -- on a degraded install. That is the state every reader downstream (RefreshFilterOptions,
  -- CaptureView, ApplyView, SetCharSet) has always had to tolerate, because the filter paths run
  -- headlessly too.
  local dd = { group = NS.MakeDropdown(bar, FLOOR.group) }
  if not dd.group then return end
  self._dd = dd

  -- ── Row 1: Group by · Direction · Search · Save · Reset · Clear ──
  -- Group sits over the Date dropdown below it, Direction over Bound, and the Save/Reset/Clear
  -- cluster over Export (B:LayoutFilterBar).
  dd.group:SetOptions(GROUP_OPTIONS)
  dd.group:SetValue("none", "Group: None")
  -- The active tab's group (B:SetGroup): History's table, or a tab that owns its own (Holdings).
  dd.group.onSelect = function(v) B:SetGroup(v) end

  -- Direction (multi-select), between Group and Search: row 2's span is the toolbar's width floor
  -- (B:ToolbarSpan), so a ninth row-2 dropdown would widen the minimum window by its whole width;
  -- row 1's search box absorbs it instead. As wide as Bound (the fit pairs them).
  dd.dir = NS.MakeDropdown(bar, FLOOR.dir)
  dd.dir:SetMulti(true)
  dd.dir:SetOptions(DIR_OPTIONS)
  dd.dir.onMultiSelect = function(set)
    B.activeFilter.dir = setToFilter(set)
    ApplyFilter()
  end

  -- Item-name search box (row 1): it fills from Direction to the Save/Reset/Clear cluster, so its
  -- right edge lines up with the row-2 Character dropdown's at every window width. No width here:
  -- B:LayoutFilterBar sizes it. The library's SearchBox (LibKa0s#52) owns the hint and the gold
  -- focus line; onSearchText is only the filter. A Widgets shell without SearchBox gets the plain box.
  local function onSearchText(t)
    if B._applyingView then return end   -- ApplyView's own SetText echo (it applies the text itself)
    t = t or ""
    -- The Open in Loot History id filter (#55): the box echoing its own "<name> (exact)" label keeps
    -- it; any other text (a keystroke, a pick, an emptied box) drops it for the substring search.
    if B._exactLabel then
      if t == B._exactLabel then return end
      B._exactLabel = nil
      B.activeFilter.thing = nil
    end
    B.activeFilter.text = (t ~= "") and t or nil
    ApplyFilter()
  end
  local search = NS.MakeSearchBox(bar, nil, {
    hint = "Search items…",
    onChange = function(text) onSearchText(text) end,
  }) or makePlainSearch(bar, onSearchText)
  self._search, self._onSearchText = search, onSearchText
  -- The suggestion list under the box (P9), on every tab. AFTER the box's scripts, because the
  -- library HOOKS them: the box's own filter, Enter and Escape run first and keep running. nil on a
  -- degraded install, where the box stays a plain filter box.
  self._autocomplete = NS.MakeAutocomplete(search, {
    maxRows  = SUGGEST_MAX,
    provider = function(text) return B:Suggest(text) end,
    onPick   = function(item) B:PickSuggestion(item) end,
  })

  -- ── Row 2: column filters, left→right in the same order the columns appear in the table:
  --   Date · Bound · Quality · Type · SubType · Source · Zone · Character ──
  dd.date = NS.MakeDropdown(bar, FLOOR.date)
  dd.date:SetOptions(DATE_OPTIONS)
  dd.date:SetValue("all", "Date: All")
  dd.date.onSelect = function(v)
    if v == "all" then B.activeFilter.from = nil else B.activeFilter.from = NS.Util.RangeFrom(v) end
    ApplyFilter()
  end

  -- Bound (multi-select): binding-state filter. "NONE" matches unbound records.
  dd.bound = NS.MakeDropdown(bar, FLOOR.bound)
  dd.bound:SetMulti(true)
  dd.bound:SetOptions(boundOptions())
  dd.bound.onMultiSelect = function(set)
    B.activeFilter.bound = setToFilter(set)
    ApplyFilter()
  end

  -- Quality/Type/Source/Zone/Character are multi-select: their onMultiSelect receives the current
  -- selection set (empty = All), copied into the matching filter field. The "all" menu item clears.
  dd.quality = NS.MakeDropdown(bar, FLOOR.quality)
  dd.quality:SetMulti(true)
  dd.quality:SetOptions(qualityOptions())
  dd.quality.onMultiSelect = function(set)
    B.activeFilter.quality = setToFilter(set)
    applyQualityFloor(B.activeFilter)
    ApplyFilter()
  end

  dd.type = NS.MakeDropdown(bar, FLOOR.type)
  dd.type:SetMulti(true)
  dd.type.onMultiSelect = function(set)
    B.activeFilter.itemType = setToFilter(set)
    ApplyFilter()
  end

  dd.subtype = NS.MakeDropdown(bar, FLOOR.subtype)
  dd.subtype:SetMulti(true)
  dd.subtype.onMultiSelect = function(set)
    B.activeFilter.itemSubType = setToFilter(set)
    ApplyFilter()
  end

  dd.source = NS.MakeDropdown(bar, FLOOR.source)
  dd.source:SetMulti(true)
  dd.source.onMultiSelect = function(set)
    B.activeFilter.source = setToFilter(set)
    ApplyFilter()
  end

  dd.zone = NS.MakeDropdown(bar, FLOOR.zone)
  dd.zone:SetMulti(true)
  dd.zone.onMultiSelect = function(set)
    B.activeFilter.zone = setToFilter(set)
    ApplyFilter()
  end

  dd.char = NS.MakeDropdown(bar, FLOOR.char)
  dd.char:SetMulti(true)
  -- "Current" is a preset, not a toggle: it REPLACES the selection with just the current player's
  -- key (a one-click "only me"), nil-guarded so it's a no-op if PlayerKey() is unavailable.
  dd.char.presets = {
    current = function(ddSelf)
      local ck = currentKey()
      ddSelf._selected = ck and { [ck] = true } or {}
    end,
  }
  -- Min. time (R8-LH3): the farm tabs' only, a session's active time at least the pick. Every other
  -- tab lays the bar out by the grid, which hides it.
  dd.mintime = NS.MakeDropdown(bar, FLOOR.mintime)
  dd.mintime:SetOptions(MINTIME_OPTIONS)
  dd.mintime:SetValue("any", "Min. time: Any")
  dd.mintime.onSelect = function(v)
    B.activeFilter.minActive = B.MinTimeSec(v)
    ApplyFilter()
  end

  -- SetCharSet keeps the char filter in sync (the window opens scoped to the current player).
  dd.char.onMultiSelect = function(set) B:SetCharSet(set) end
  -- A single pick is a data-driven label the fit below cannot widen for, so a long name is cut off
  -- on the button; the hover then names the pick whole (owner ruling F2). Hooked, never set: the
  -- skin paints the button's own hover through the same script.
  dd.char:HookScript("OnEnter", function(ddSelf) B._charButtonTip(ddSelf) end)
  dd.char:HookScript("OnLeave", function(ddSelf)
    if ddSelf.__nameTip then ddSelf.__nameTip = nil; NS.Compat.HideTooltip() end
  end)

  -- ── Fit: each control as wide as its widest label, every label on one line ──
  -- See filterWidths above. Measured once, here: the label sets are static, so a later
  -- RefreshFilterOptions never needs a re-fit.
  local widths = filterWidths(function(key, text) return measureLabel(dd[key].text, text) end)
  for key, w in pairs(widths) do
    dd[key]:SetWidth(w)
    dd[key].text:SetWordWrap(false)
    dd[key].text:SetMaxLines(1)
  end
  self._ddWidths = widths

  -- Export (row 2) and the Save/Reset/Clear cluster above it. Their widths are not fixed:
  -- B:LayoutFilterBar scales Export with the rest of row 2 and splits its x-range three ways for
  -- the cluster, so they are built at Export's base width and sized there.
  --
  -- NO MARK ON EXPORT. The filter bar's Export button is one word in a row of four plain word
  -- buttons (Save/Reset/Clear beside it), and a download arrow on the widest of them made the row
  -- read as one decorated button among three bare ones. The mark stays where it explains
  -- something: the export window's "Export to CSV" (modules/Export.lua), where the spreadsheet
  -- says WHERE the result lands.
  --
  -- Tab-aware (issue #15): on History it exports loot rows (All Data / Current View → CSV); on
  -- Insights the analytics summary. Both respect the shared filter.
  local exportW = B._EXPORT_MIN
  local exportBtn = makeBarButton(bar, "Export", exportW, function() B:OpenExport() end,
    "Export the current tab — loot rows (History) or the analytics summary (Insights).")
  self._exportBtn = exportBtn
  -- All three act on the ACTIVE tab alone (P11): every tab keeps its own filters and saved view.
  local clear = makeBarButton(bar, "Clear", exportW, function() B:ClearFilters() end,
    "Clear filters and group/sort back to this tab's saved view.")
  local resetBtn = makeBarButton(bar, "Reset", exportW, function() B:ResetView() end,
    "Reset this tab's saved view to stock defaults.")
  local saveBtn = makeBarButton(bar, "Save", exportW, function() B:SaveView() end,
    "Save this tab's current group, sort and filters as its default view.")

  -- Every control B:LayoutFilterBar places, keyed like filterBarLayout's x / w tables.
  local ctl = { search = search, export = exportBtn, save = saveBtn, reset = resetBtn, clear = clear }
  for k, d in pairs(dd) do ctl[k] = d end
  self:BuildFarmBarControls(bar, ctl)
  self._bar, self._barCtl, self._barW = bar, ctl, nil
  self:LayoutFilterBar(bar:GetWidth())
end
