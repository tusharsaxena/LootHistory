local _, NS = ...
NS.FarmList = NS.FarmList or {}
local FL = NS.FarmList

-- modules/FarmList.lua — the farm windows' one list widget (#39, farm spec §3.1, §7.2-§7.5). A
-- virtualized, sortable table in the BrowserTable shape (modules/BrowserTable.lua's Bind): a
-- FauxScrollFrame drives the offset, pooled rows (NS.Pool) sit in an overlay over its viewport, and
-- a bind touches only the visible slice, so a 2000-line session log costs one screen of rows.
--
--   FL.New(parent, spec)     a list filling `parent`; answers the list object
--   list:SetData(entries)    the rows (a plain array, kept by reference), sorted, then bound
--   list:SortBy(key, asc)    sort on a column (the header click's path); spec.onSort is told
--   list:Bind()              the visible slice onto pooled rows
--   list:Relayout()          the cheap half of a resize: column widths and the visible-row count
--   list:Visible()           the entries bound right now (a test seam and the hover's read)
--
-- `spec` = {
--   columns  = { { key, label, width (nil: the one flexible column), align ("LEFT"|"RIGHT"),
--                  text = fn(entry) -> string, color = fn(entry) -> r, g, b | nil,
--                  sort = fn(entry) -> comparable (default: text), defaultAsc = bool }, ... },
--   sortKey, sortAsc     the opening sort; sortable = false fixes the order the data came in
--   width                fn() -> px, the table's width (default: the parent's GetWidth); a host whose
--                        pane is anchored, not sized, hands in the width it knows (the Details window)
--   rowH                 row height (default FL.ROW_H)
--   empty                the line shown with no rows
--   onClick(entry, button, row), onDoubleClick(entry, row), onSort(key, asc)
--   tip(entry)           the row's hover (F23): answers a tooltip descriptor (FL.ShowTip's kind, a, b)
--   arrange(rows)        optional grouping (#53): the sorted rows in, the display list out, which may
--                        hold group header entries (`group = true`, with `label`, `depth`, `collapsed`)
--                        between the rows; nil keeps the display list the rows
--   groupSpan            the key of the last column a header's label spans (default: the flexible one)
--   onGroupClick(entry, button)   a header row's click (its collapse toggle)
-- }
-- A column's `tip` is its header's one-line explanation (`tipTitle` names a column with no label), and
-- its `groupText(header)` the header row's cell there (a group's totals), blank when it has none.
--
-- Binds nothing at load: NS.Pool, NS.Skin and the FauxScrollFrame globals are read at call time.

FL.ROW_H, FL.HEADER_H, FL.BAR_W, FL.FLEX_MIN = 18, 20, 24, 40
local CELL_PAD = 4

-- ── tooltips (feedback round F23) ────────────────────────────────────────────────────────────
--
-- Every farm window's hovers go through these three, so each is built on the Compat tooltip
-- helpers, placed beside its window (a body element, docs/tooltip-placement.md), hidden
-- on leave only while its element still owns the tooltip, and refused while the addon stands down.

--- Show the tooltip descriptor `kind`, `a`, `b` for `owner`: "item" (a = link), "currency" (a = id),
--- "text" (a = title, b = body) or "lines" (a = title, b = Compat.ShowLinesTooltip's rows). Answers
--- false, drawing nothing, while stood down or for an empty descriptor. While the farm sample is up a
--- sample item shows the sample tooltip (test-sim TS-1): its id is made up, so the client's tooltip
--- would name another item.
function FL.ShowTip(owner, kind, a, b)
  if NS.IsStoodDown() or a == nil then return false end
  local C = NS.Compat
  if kind == "item" then
    local id = NS.State.testFarm and tostring(a):match("item:(%d+)")
    if id and NS.TestData.ShowSampleTooltip(owner, "i:" .. id, "body", true) then return true end
    return C.ShowItemTooltip(owner, a, "body")
  end
  if kind == "currency" then return C.ShowCurrencyTooltip(owner, a, "body") end
  if kind == "text" then return C.ShowTextTooltip(owner, a, b, "body") end
  if kind == "lines" then return C.ShowLinesTooltip(owner, a, b, "body") end
  return false
end

--- Hide the tooltip while `owner` still owns it (another element's, or another addon's, stays).
function FL.HideTip(owner) return NS.Compat.HideTooltipFor(owner) end

--- Give `frame` a hover: `describe(frame)` answers the descriptor at hover time (nil: none), and a
--- leave hides it. Hooked, so a skin's own hover pair on the frame keeps running.
function FL.Hover(frame, describe)
  frame:EnableMouse(true)
  frame:HookScript("OnEnter", function(f) FL.ShowTip(f, describe(f)) end)
  frame:HookScript("OnLeave", function(f) FL.HideTip(f) end)
  return frame
end

-- A header's hover: its label (or `tipTitle`) and the column's explanation.
local function headerTip(col)
  return function()
    if not col.tip then return nil end
    return "text", (col.tipTitle or col.label or ""), col.tip
  end
end

local List = {}
List.__index = List

local function header(self)
  local h = CreateFrame("Frame", nil, self.parent)
  h:SetPoint("TOPLEFT", self.parent, "TOPLEFT", 0, 0)
  h:SetPoint("TOPRIGHT", self.parent, "TOPRIGHT", -self.gutter, 0)
  h:SetHeight(FL.HEADER_H)
  if NS.Skin and NS.Skin.SortHeaderBar then NS.Skin.SortHeaderBar(h) end
  self.header, self.headCells = h, {}
  for i, col in ipairs(self.spec.columns) do
    local b = CreateFrame("Button", nil, h)
    b:SetHeight(FL.HEADER_H)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetAllPoints(b)
    fs:SetJustifyH(col.align or "LEFT")
    NS.Skin.Font(fs)
    b.fs, b.col = fs, col
    b:SetScript("OnClick", function() self:HeaderClick(col.key) end)
    if col.tip then FL.Hover(b, headerTip(col)) end
    self.headCells[i] = b
  end
end

local function scrollFrame(self)
  local scroll = CreateFrame("ScrollFrame", nil, self.parent, "FauxScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", self.header, "BOTTOMLEFT", 0, -2)
  scroll:SetPoint("BOTTOMRIGHT", self.parent, "BOTTOMRIGHT", -self.gutter, 0)
  scroll:SetScript("OnVerticalScroll", function(f, offset)
    FauxScrollFrame_OnVerticalScroll(f, offset, self.rowH, function() self:Bind() end)
  end)
  local bar = rawget(scroll, "ScrollBar")
  if bar and NS.Skin and NS.Skin.ScrollBar then NS.Skin.ScrollBar(bar) end
  self.scroll = scroll
  local host = CreateFrame("Frame", nil, self.parent)
  host:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, 0)
  host:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 0, 0)
  self.rowHost = host
  local empty = self.parent:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  empty:SetPoint("CENTER", scroll, "CENTER", 0, 0)
  NS.Skin.Text(empty, "disabled")
  empty:Hide()
  self.emptyText = empty
end

--- A new list over `parent` (see the header for `spec`).
function FL.New(parent, spec)
  local self = setmetatable({ parent = parent, spec = spec, rowH = spec.rowH or FL.ROW_H,
    data = {}, visible = {}, pool = NS.Pool.New(), widths = {}, gutter = 0 }, List)
  self.sortKey, self.sortAsc = spec.sortKey, spec.sortAsc and true or false
  header(self)
  scrollFrame(self)
  self:Relayout()
  return self
end

local function column(self, key)
  for _, col in ipairs(self.spec.columns) do
    if col.key == key then return col end
  end
  return nil
end

--- The header's labels, with the sort column's arrow (the catalog's sort-down / sort-up).
function List:PaintHeader()
  for _, b in ipairs(self.headCells) do
    local label = b.col.label or ""
    if self.spec.sortable ~= false and b.col.key == self.sortKey then
      local arrow = self.sortAsc and "sort-up" or "sort-down"
      label = label .. " " .. NS.IconMarkup(arrow, "Interface\\Buttons\\UI-SortArrow", 10)
    end
    b.fs:SetText(label)
  end
end

--- The columns across `total` px (feedback round F8): every fixed width as given and the flexible
--- column the rest, never under FL.FLEX_MIN. Where the fixed widths leave it less, they shrink in
--- proportion so the columns still sum to `total` and no header or cell runs past the right edge.
--- A table with no measured width (0) keeps the given widths and the floor. Pure; answers `out`.
function FL.FitWidths(columns, total, out)
  out = out or {}
  local fixed, nFlex = 0, 0
  for _, col in ipairs(columns) do
    if col.width then fixed = fixed + col.width else nFlex = nFlex + 1 end
  end
  local floor = nFlex * FL.FLEX_MIN
  local scale = 1
  if total > 0 and fixed > 0 and fixed + floor > total then scale = math.max(0, total - floor) / fixed end
  local used = 0
  for i, col in ipairs(columns) do
    if col.width then
      out[i] = math.floor(col.width * scale)
      used = used + out[i]
    end
  end
  local share = nFlex > 0 and math.max(FL.FLEX_MIN, math.floor((total - used) / nFlex)) or 0
  for i, col in ipairs(columns) do
    if not col.width then out[i] = share end
  end
  return out
end

--- The table's width: the host's measure where it gave one, else the parent's.
function List:TableWidth()
  if self.spec.width then return self.spec.width() or 0 end
  return self.parent.GetWidth and self.parent:GetWidth() or 0
end

--- The column widths across the table (FL.FitWidths), the header cells placed on them.
function List:Relayout()
  local total = self:TableWidth() - self.gutter
  local flex = nil
  for _, col in ipairs(self.spec.columns) do
    if not col.width then flex = flex or col.key end
  end
  FL.FitWidths(self.spec.columns, total, self.widths)
  local x = 0
  for i in ipairs(self.spec.columns) do
    local w = self.widths[i]
    local b = self.headCells[i]
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", self.header, "TOPLEFT", x + CELL_PAD, 0)
    b:SetWidth(w - 2 * CELL_PAD)
    x = x + w
  end
  self.flexKey = flex
  self:PaintHeader()
end

local function sortValue(col, e)
  if col.sort then return col.sort(e) end
  return col.text and col.text(e) or ""
end

-- Compare two decorated entries: the column's value, then the original index, so equal values keep
-- the order the data came in (a stable sort over table.sort).
local function before(asc)
  return function(a, b)
    if a.v ~= b.v then
      if type(a.v) ~= type(b.v) then return tostring(a.v) < tostring(b.v) end
      if asc then return a.v < b.v end
      return a.v > b.v
    end
    return a.i < b.i
  end
end

-- Sort `rows` in place on the current sort column (no-op for a fixed-order list or an unknown column).
local function sortRows(self, rows)
  local col = self.sortKey and column(self, self.sortKey)
  if self.spec.sortable == false or not col then return end
  local dec = {}
  for i, e in ipairs(rows) do dec[i] = { e = e, v = sortValue(col, e), i = i } end
  table.sort(dec, before(self.sortAsc))
  for i, d in ipairs(dec) do rows[i] = d.e end
end

--- Sort the rows on the current sort column, then lay out the display list: the rows themselves, or
--- with spec.arrange (#53) the rows under their group headers, sorted within each group.
function List:Sort()
  self.rows = self.rows or self.data
  sortRows(self, self.rows)
  self.data = self.spec.arrange and self.spec.arrange(self.rows) or self.rows
end

--- Every row the list holds, sorted, not just the visible slice List:Visible answers (an export
--- carries the data, not the viewport; LibKa0s#122), and never a group header. The list's own table:
--- read, never written.
function List:Data() return self.rows or self.data or {} end

--- Sort `entries` in place on this list's sort column and direction, leaving the list's own rows
--- alone, and answer them: the Farm tab's All Data export reads in the order Current View does.
function List:SortRows(entries)
  entries = entries or {}
  sortRows(self, entries)
  return entries
end

--- Replace the rows: sorted, arranged, then the visible slice bound.
function List:SetData(entries)
  self.rows = entries or {}
  self:Sort()
  self:Bind()
end

--- Lay the display list out again from the rows it holds (a group collapsed or expanded) and bind.
function List:Rearrange()
  self:Sort()
  self:Bind()
end

--- Sort on `key` (asc), repaint, and tell spec.onSort (a host that saves the sort with its view).
function List:SortBy(key, asc)
  if not column(self, key) then return end
  self.sortKey, self.sortAsc = key, asc and true or false
  self:Sort()
  self:PaintHeader()
  self:Bind()
  if self.spec.onSort then self.spec.onSort(self.sortKey, self.sortAsc) end
end

--- A header click: the same column flips the direction, another starts at its default.
function List:HeaderClick(key)
  if self.spec.sortable == false then return end
  local col = column(self, key)
  if not col then return end
  if key == self.sortKey then return self:SortBy(key, not self.sortAsc) end
  self:SortBy(key, col.defaultAsc == true)
end

local function rowScripts(self, row)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(r, button)
    local e = r.entry
    if e and e.group then
      if self.spec.onGroupClick then self.spec.onGroupClick(e, button, r) end
      return
    end
    if e and self.spec.onClick then self.spec.onClick(e, button, r) end
  end)
  row:SetScript("OnDoubleClick", function(r)
    if r.entry and not r.entry.group and self.spec.onDoubleClick then self.spec.onDoubleClick(r.entry, r) end
  end)
  row:SetScript("OnEnter", function(r)
    if r.entry and not r.entry.group and self.spec.tip then FL.ShowTip(r, self.spec.tip(r.entry)) end
  end)
  row:SetScript("OnLeave", function(r) FL.HideTip(r) end)
end

local function buildRow(self)
  local row = CreateFrame("Button", nil, self.rowHost)
  row:SetPoint("LEFT", self.rowHost, "LEFT", 0, 0)
  row:SetPoint("RIGHT", self.rowHost, "RIGHT", 0, 0)
  -- Every second row on the list.stripe background (F8), as on the History window's table; the
  -- color is set at each bind, so a skin switch reaches a pooled row on the next one.
  row.stripe = row:CreateTexture(nil, "BACKGROUND")
  row.stripe:SetAllPoints(row)
  -- The hover (#51 F79): the History table's row highlight, list.hover on the client's HIGHLIGHT
  -- layer, so it shows while the pointer is over the row and goes with it. Recolored at each bind,
  -- as the stripe is. The list keeps no selected row, so there is no selected look for it to cover.
  row.hl = row:CreateTexture(nil, "HIGHLIGHT")
  row.hl:SetAllPoints(row)
  row.cells = {}
  for i, col in ipairs(self.spec.columns) do
    local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetJustifyH(col.align or "LEFT")
    fs:SetWordWrap(false)
    NS.Skin.Font(fs)
    row.cells[i] = fs
  end
  rowScripts(self, row)
  return row
end

-- The column index a group header's label runs through: spec.groupSpan's, else the flexible column's.
local function spanIndex(self)
  local want = self.spec.groupSpan or self.flexKey
  for i, col in ipairs(self.spec.columns) do
    if col.key == want then return i end
  end
  return 1
end

FL.GROUP_INDENT = 12   -- a nested header's label, per depth

-- A group header row (#53): the chevron (right collapsed, down expanded, in the header color), the
-- label and its count across the columns up to groupSpan, then each later column's groupText.
local function bindGroup(self, row, entry)
  local span, x = spanIndex(self), 0
  local hr, hg, hb = NS.SkinColor("list.header.text")
  for i, col in ipairs(self.spec.columns) do
    local fs, w = row.cells[i], self.widths[i]
    fs:ClearAllPoints()
    if i == 1 then
      local indent = (entry.depth or 0) * FL.GROUP_INDENT
      local spanW = 0
      for j = 1, span do spanW = spanW + (self.widths[j] or 0) end
      fs:SetPoint("LEFT", row, "LEFT", CELL_PAD + indent, 0)
      fs:SetWidth(math.max(1, spanW - 2 * CELL_PAD - indent))
      local arrow = entry.collapsed
        and NS.IconMarkup("chevron-right", "Interface\\Buttons\\UI-PlusButton-Up", 0, hr, hg, hb)
        or NS.IconMarkup("chevron-down", "Interface\\Buttons\\UI-MinusButton-Up", 0, hr, hg, hb)
      fs:SetText(arrow .. "  " .. (entry.label or "") .. "  " .. (NS.SkinEscape("text.disabled") or "")
        .. "(" .. (entry.count or 0) .. ")|r")
      fs:SetTextColor(hr, hg, hb)
    elseif i <= span then
      fs:SetText("")
    else
      fs:SetPoint("LEFT", row, "LEFT", x + CELL_PAD, 0)
      fs:SetWidth(w - 2 * CELL_PAD)
      fs:SetText(col.groupText and col.groupText(entry) or "")
      fs:SetTextColor(hr, hg, hb)
    end
    x = x + w
  end
end

local function bindCells(self, row, entry)
  if entry.group then return bindGroup(self, row, entry) end
  local x = 0
  for i, col in ipairs(self.spec.columns) do
    local fs, w = row.cells[i], self.widths[i]
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", row, "LEFT", x + CELL_PAD, 0)
    fs:SetWidth(w - 2 * CELL_PAD)
    fs:SetText(col.text and col.text(entry) or "")
    local r, g, b = nil, nil, nil
    if col.color then r, g, b = col.color(entry) end
    if r then fs:SetTextColor(r, g, b) else NS.Skin.Text(fs, "body") end
    x = x + w
  end
end

--- How many rows the viewport shows (twenty while it has no measured height, as BrowserTable).
function List:NumVisible()
  local h = self.scroll:GetHeight()
  if not h or h <= 0 then h = self.rowH * 20 end
  return math.max(1, math.floor(h / self.rowH))
end

-- Keep FL.BAR_W at the right for the scroll bar only while the rows overflow the viewport (`scrolls`):
-- the client hides the bar of a list that fits, and the table then runs to its parent's right edge.
local function setGutter(self, scrolls)
  local want = scrolls and FL.BAR_W or 0
  if want == self.gutter then return end
  self.gutter = want
  self.header:SetPoint("TOPRIGHT", self.parent, "TOPRIGHT", -want, 0)
  self.scroll:SetPoint("BOTTOMRIGHT", self.parent, "BOTTOMRIGHT", -want, 0)
  self:Relayout()
end

--- Bind the visible slice of the data onto pooled rows.
function List:Bind()
  local data, n = self.data, self:NumVisible()
  setGutter(self, #data > n)
  FauxScrollFrame_Update(self.scroll, #data, n, self.rowH)
  local offset = FauxScrollFrame_GetOffset(self.scroll) or 0
  NS.Pool.ReleaseAll(self.pool, function(r) r.entry = nil end)
  for i = #self.visible, 1, -1 do self.visible[i] = nil end
  self.emptyText:SetShown(#data == 0)
  if #data == 0 then
    self.emptyText:SetText(self.spec.empty or "")
    return
  end
  for i = 1, n do
    local entry = data[offset + i]
    if not entry then break end
    local row = NS.Pool.Acquire(self.pool, function() return buildRow(self) end)
    row:SetHeight(self.rowH)
    row:SetPoint("TOP", self.rowHost, "TOP", 0, -(i - 1) * self.rowH)
    row.entry = entry
    -- Striped by the entry's place in the data, not on screen, so a scroll keeps each row's band.
    -- A group header (#53) sits on the header band's color, every one, so it reads as a heading.
    row.striped = entry.group ~= true and (offset + i) % 2 == 0
    row.stripe:SetColorTexture(NS.SkinColor(entry.group and "list.header.bg" or "list.stripe"))
    row.stripe:SetShown(row.striped or entry.group == true)
    row.hl:SetColorTexture(NS.SkinColor("list.hover"))
    bindCells(self, row, entry)
    self.visible[i] = entry
  end
end

--- The entries bound right now, in screen order.
function List:Visible() return self.visible end

-- ── the static table (feedback round F4) ─────────────────────────────────────────────────────
--
-- The farm panel's sections and the summary's (F4, F9): a few fixed rows, never scrolled, so
-- no FauxScrollFrame and no virtualization. A gold section heading with its rule, a column-header
-- band in the list header's skin, then the rows, every second one on the `list.stripe` background.
--
--   FL.Table(parent, spec)   the table, hidden, built once; answers the table object
--   tbl:SetRows(rows)        the rows to draw (an array of cell arrays; a cell is text, { text, token },
--                            or { text, rgb = { r, g, b } } for a hue no token names: an item's
--                            quality, a source's color), each column's `token` when a cell names none;
--                            a row's `tip` field, { kind, a, b }, is its hover (FL.ShowTip, F23), and
--                            its `onClick` field, fn(button), its click (the Insights By zone row, #48)
--   tbl:Place(y)             anchor it `y` px under the parent's top and show it; answers the y under it
--   tbl:Hide()               hide it and every row
--
-- `spec` = { title, inset (px from each side, default 12), rowH (default 15),
--            columns = { { label, width (nil: shares the rest), align, pad, token, tip }, ... } }
-- A column's `tip` is its header's one-line explanation (F23).

FL.SECTION_H, FL.TABLE_HEAD_H, FL.TABLE_ROW_H = 18, 16, 15

local Table = {}
Table.__index = Table

local function tableTint(fs, token)
  local r, g, b = NS.SkinColor(token)
  if r then fs:SetTextColor(r, g, b) end
end

local function tableText(parent, justify, template)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  NS.Skin.Font(fs)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

local function tableHead(self)
  local parent = self.parent
  self.heading = tableText(parent, "LEFT", "GameFontNormal")
  self.heading:SetText(self.spec.title or "")
  -- The rule is a one-pixel frame holding its texture, so showing and hiding it is a frame's.
  self.rule = CreateFrame("Frame", nil, parent)
  self.rule:SetHeight(1)
  self.rule.tex = self.rule:CreateTexture(nil, "ARTWORK")
  self.rule.tex:SetAllPoints(self.rule)
  local band = CreateFrame("Frame", nil, parent)
  band:SetHeight(FL.TABLE_HEAD_H)
  if NS.Skin and NS.Skin.SortHeaderBar then NS.Skin.SortHeaderBar(band) end
  self.band, self.headCells = band, {}
  self.headHits = {}
  for i, col in ipairs(self.spec.columns) do
    local fs = tableText(band, col.align)
    fs:SetText(col.label or "")
    self.headCells[i] = fs
    -- A font string takes no mouse: a header with a tip gets a hover frame over its cell.
    if col.tip then
      local hit = CreateFrame("Frame", nil, band)
      hit:SetAllPoints(fs)
      self.headHits[i] = FL.Hover(hit, headerTip(col))
    end
  end
end

--- A new static table over `parent` (see above), hidden.
function FL.Table(parent, spec)
  local self = setmetatable({ parent = parent, spec = spec, rowH = spec.rowH or FL.TABLE_ROW_H,
    inset = spec.inset or 12, rows = {}, shown = 0, widths = {}, xs = {} }, Table)
  tableHead(self)
  self:Hide()
  return self
end

--- The column widths across `total` px: every fixed width as given, the flexible columns share the rest.
function Table:Widths(total)
  local fixed, flex = 0, 0
  for _, col in ipairs(self.spec.columns) do
    if col.width then fixed = fixed + col.width else flex = flex + 1 end
  end
  local share = flex > 0 and math.max(30, (total - fixed) / flex) or 0
  local x = 0
  for i, col in ipairs(self.spec.columns) do
    self.widths[i], self.xs[i] = col.width or share, x
    x = x + self.widths[i]
  end
  return self.widths
end

local function placeCells(self, cells, host)
  for i, col in ipairs(self.spec.columns) do
    local fs, pad = cells[i], (col.pad or 0) + CELL_PAD
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", host, "LEFT", self.xs[i] + pad, 0)
    fs:SetWidth(math.max(1, self.widths[i] - pad - CELL_PAD))
  end
end

local function tableRow(self, i)
  local row = self.rows[i]
  if row then return row end
  row = CreateFrame("Frame", nil, self.parent)
  row:SetHeight(self.rowH)
  row.stripe = row:CreateTexture(nil, "BACKGROUND")
  row.stripe:SetAllPoints(row)
  row.cells = {}
  for c, col in ipairs(self.spec.columns) do row.cells[c] = tableText(row, col.align) end
  FL.Hover(row, function(r)
    local t = r.tip
    if t then return t[1], t[2], t[3] end
    return nil
  end)
  row:SetScript("OnMouseUp", function(r, button) if r.onClick then r.onClick(button) end end)
  self.rows[i] = row
  return row
end

local function paintCell(fs, cell, col)
  local text, token = cell, col.token or "text.body"
  if type(cell) == "table" then text, token = cell[1], cell[2] or token end
  fs:SetText(text or "")
  local rgb = type(cell) == "table" and cell.rgb
  if rgb and rgb[1] then fs:SetTextColor(rgb[1], rgb[2], rgb[3]) else tableTint(fs, token) end
end

--- The rows to draw: `rows[i]` is an array of cells, one per column.
function Table:SetRows(rows)
  self.shown = #rows
  for i, cells in ipairs(rows) do
    local row = tableRow(self, i)
    row.tip, row.onClick = cells.tip, cells.onClick
    for c, col in ipairs(self.spec.columns) do paintCell(row.cells[c], cells[c] or "", col) end
    -- Every second row striped; the others' stripe drawn clear, so the texture is never hidden.
    local r, g, b, a = NS.SkinColor("list.stripe")
    row.striped = i % 2 == 0
    row.stripe:SetColorTexture(r, g, b, row.striped and (a or 1) or 0)
  end
  for i = #rows + 1, #self.rows do self.rows[i]:Hide() end
end

--- The table's height for the rows it holds.
function Table:Height() return FL.SECTION_H + FL.TABLE_HEAD_H + self.shown * self.rowH end

--- Anchor the table `y` px under the parent's top and show it; answers the y under its last row.
function Table:Place(y)
  local parent, inset = self.parent, self.inset
  local total = (parent.GetWidth and parent:GetWidth() or 0) - 2 * inset
  self:Widths(total)
  self.heading:ClearAllPoints()
  self.heading:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -y)
  tableTint(self.heading, "text.heading")
  self.heading:Show()
  self.rule:ClearAllPoints()
  self.rule:SetPoint("LEFT", self.heading, "RIGHT", 6, 0)
  self.rule:SetPoint("RIGHT", parent, "RIGHT", -inset, 0)
  self.rule.tex:SetColorTexture(NS.SkinColor("section.rule"))
  self.rule:Show()
  y = y + FL.SECTION_H
  self.band:ClearAllPoints()
  self.band:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -y)
  self.band:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset, -y)
  placeCells(self, self.headCells, self.band)
  for _, fs in ipairs(self.headCells) do tableTint(fs, "list.header.text") end
  self.band:Show()
  y = y + FL.TABLE_HEAD_H
  for i = 1, self.shown do
    local row = self.rows[i]
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -y)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -inset, -y)
    placeCells(self, row.cells, row)
    row:Show()
    y = y + self.rowH
  end
  return y
end

function Table:Hide()
  self.heading:Hide()
  self.rule:Hide()
  self.band:Hide()
  for _, row in ipairs(self.rows) do row:Hide() end
end

--- Whether the table is drawn (its heading shows).
function Table:IsShown() return self.heading:IsShown() == true end

--- Row `i`'s cell texts joined by "|" (a test seam).
function Table:RowText(i)
  local row, out = self.rows[i], {}
  if not row or i > self.shown then return nil end
  for c, fs in ipairs(row.cells) do out[c] = fs:GetText() or "" end
  return table.concat(out, "|")
end

--- Row `i`'s frame, nil past the rows drawn (a test seam: its hover).
function Table:Row(i)
  if i > self.shown then return nil end
  return self.rows[i]
end

--- Column `c`'s header hover frame, nil for a column with no tip (a test seam).
function Table:HeaderHit(c) return self.headHits[c] end

--- The header labels joined by "|" (a test seam).
function Table:HeaderText()
  local out = {}
  for c, fs in ipairs(self.headCells) do out[c] = fs:GetText() or "" end
  return table.concat(out, "|")
end
