local _, NS = ...
NS.GoldIncome = NS.GoldIncome or {}
local GI = NS.GoldIncome

-- The Gold tab's Income & Expenses page (issue #60, spec 7.5): one row per source for the period and
-- character the Gold tab is on, losses to the left of a center line and gains to the right, all on one
-- scale, and the total. Gold that only moved between your own characters is listed under the table and
-- counted nowhere. The amounts are NS.GoldModel's (M:Sources); Rows, Total, OwnMoves, Note and
-- ColumnLayout are pure over them (tests/test_gold_income.lua). The table, the bar on the sub header row,
-- the footer's right half and the live repaint are modules/GoldTab.lua's.
--
-- LOAD-BEARING: registers its page with NS.Browser at file load, under the header modules/GoldTab.lua
-- registers, and binds NS.Analytics._ledger's bar at call time.

local L = NS.L
local GT, B = NS.GoldTab, NS.Browser

local LINE_H, NOTE_GAP, BAR_MIN, CHAR_MIN = 16, 8, 100, 120

GI.COLUMNS = {
  { key = "label", label = L["Source"], align = "LEFT" }, { key = "o", label = L["Expenses"] },
  { key = "bar", label = "" }, { key = "i", label = L["Income"] }, { key = "net", label = L["Net"] },
}
-- Sources that are not one: what is known about them is on the hover.
local MUTED = { untracked = true, other = true, unexplained = true }
GI.HINT = {
  unexplained = L["Gold that changed without a record: before details were kept, or while the addon was off."],
  untracked = L["Gold that changed while this character was not being watched."],
}

-- ── pure ─────────────────────────────────────────────────────────────────────────────────────

--- The sources as drawn: `{ key, label, o, i, net, leftFrac, rightFrac }`, the fractions of the largest
--- amount on either side. Empty for a session with no record.
function GI.Rows(sources)
  local rows, peak = {}, 0
  for _, s in ipairs(sources and sources.rows or {}) do peak = math.max(peak, s.i, s.o) end
  for n, s in ipairs(sources and sources.rows or {}) do
    rows[n] = { key = s.key, label = s.label, o = s.o, i = s.i, net = s.net,
      leftFrac = s.o / peak, rightFrac = s.i / peak }
  end
  return rows
end

function GI.Total(sources)
  return { kind = "total", key = "total", label = L["Total"], o = sources.o, i = sources.i, net = sources.net }
end

--- The moves between your own characters, by reason, in the addon's source words.
function GI.OwnMoves(sources)
  local out = {}
  for n, m in ipairs(sources and sources.own or {}) do
    out[n] = { label = NS.Constants.SourceLabel[m.reason] or m.reason, i = m.i or 0, o = m.o or 0 }
  end
  return out
end

--- One move's line: what left, what arrived.
function GI.OwnText(m)
  local parts = {}
  if m.o > 0 then parts[#parts + 1] = L["%s out"]:format(NS.Compat.CoinMarkup(m.o)) end
  if m.i > 0 then parts[#parts + 1] = L["%s in"]:format(NS.Compat.CoinMarkup(m.i)) end
  return m.label .. ": " .. table.concat(parts, ", ")
end

local function sinceText(sources)
  local day = sources and sources.sourceSince
  return day and L["Details by source since %s"]:format(GT.DayText(day)) or nil
end

--- What a period older than the record says about itself, or nil. One character's own moves cannot be told
--- from gains and losses that far back.
function GI.Note(sources, holder)
  local since = sinceText(sources)
  if not since then return nil end
  local text = L["%s; what came before is in Unexplained."]:format(since)
  if holder then text = text .. " " .. L["Moves to your other characters before then cannot be told apart."] end
  return text
end

local TOKEN = { o = "sem.badAlt", i = "sem.goodAlt" }

--- A row's text in one column. The bar column is drawn, not written. Net carries its sign; Expenses and
--- Income say theirs in the header and the color.
function GI.CellText(row, key)
  if key == "label" then return row.label end
  if key == "bar" then return "" end
  local token = row[key] ~= 0 and TOKEN[key]
  if token then return NS.SkinEscape(token) .. NS.Compat.CoinMarkup(row[key]) .. "|r" end
  return NS.LedgerFormat.SignedMoney(row[key])
end

--- The columns over `width`: the texts at their own width, the bar over the rest.
function GI.ColumnLayout(width, widths)
  local label = math.max(CHAR_MIN, widths.label)
  local bar = math.max(BAR_MIN, width - label - widths.o - widths.i - widths.net)
  local out, x = {}, 0
  for _, c in ipairs({ { "label", label }, { "o", widths.o }, { "bar", bar }, { "i", widths.i }, { "net", widths.net } }) do
    out[#out + 1] = { key = c[1], x = x, w = c[2] }
    x = x + c[2]
  end
  return out
end

-- ── the page ─────────────────────────────────────────────────────────────────────────────────

local function line(parent, template)
  local fs = parent:CreateFontString(nil, "OVERLAY", template)
  NS.Skin.Font(fs)
  fs:SetJustifyH("LEFT")
  return fs
end

--- The Insights bars, on the row's own stripe: no track behind them (the owner, 2026-12-29), and the
--- hover is the row's.
function GI.NewBar(row)
  local bar = NS.Analytics._ledger.MakeBar(row)
  bar.track:Hide()
  bar:EnableMouse(false)
  return bar
end

function GI:Attach(pane)
  if self.pane then return end
  self.pane = pane
  self.table = GT.NewTable(GT.NewBody(pane), { columns = GI.COLUMNS,
    onSize = function() GI:Refresh() end,
    onMake = function(row)
      row.bar = GI.NewBar(row)
    end,
    onEnter = function(row, r)
      if GI.HINT[r.key] then NS.Compat.ShowTextTooltip(row, r.label, GI.HINT[r.key]) end
    end })
  local content = self.table.content
  self.note = line(content, "GameFontHighlightSmall")
  self.ownTitle = line(content, "GameFontNormal")
  self.ownTitle:SetText(L["Between your characters (not counted)"])
  self.ownLines = NS.Pool.New()
  self.empty = line(content, "GameFontNormal")
  self.empty:SetText(L["No gold came in or went out."])
end

local function bindRow(row, r)
  for _, col in ipairs(GI.COLUMNS) do GT.SetCell(row, col.key, GI.texts[r][col.key]) end
  GT.SetCell(row, "label", r.label, r.kind and "list.header.text" or MUTED[r.key] and "text.muted" or "text.highlight")
  local at = GI.layout[3]
  row.bar:SetShown(r.kind == nil)
  if r.kind == nil then NS.Analytics._ledger.PlaceBar(row.bar, row, at.x, -1, at.w, r, 0, 0) end
end

-- Under the table: the note, then the moves. Answers how much height they take.
local function layoutBelow(self, top, w)
  local y = top
  local function put(fs, token)
    fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", self.table.content, "TOPLEFT", 4, -y)
    fs:SetWidth(math.max(1, w - 8)); fs:SetTextColor(NS.SkinColor(token)); fs:Show()
  end
  local note, own = GI.Note(self.sources, self.holder), GI.OwnMoves(self.sources)
  self.note:Hide(); self.ownTitle:Hide()
  NS.Pool.ReleaseAll(self.ownLines)
  if note then
    y = y + NOTE_GAP
    self.note:SetText(note); put(self.note, "text.muted")
    local h = self.note:GetStringHeight()   -- it wraps in a narrow window
    y = y + math.max(LINE_H, type(h) == "number" and h or 0)
  end
  if #own > 0 then
    y = y + 2 * NOTE_GAP
    put(self.ownTitle, "text.heading")
    y = y + LINE_H + 4
    for _, m in ipairs(own) do
      local fs = NS.Pool.Acquire(self.ownLines, function() return line(self.table.content, "GameFontHighlightSmall") end)
      fs:SetText(GI.OwnText(m)); put(fs, "text.body")
      y = y + LINE_H
    end
  end
  return y - top
end

function GI:Refresh()
  if GT.CannotDraw("gold income", self.pane) then return end
  local model, t = NS.GoldModel.Live(), self.table
  local period = GT.Period(GT.state, NS.GoldModel.LONG_PERIODS)
  self.holder = GT.Char(GT.state, model)
  self.sources = model:Sources(period, self.holder)
  local rows = GI.Rows(self.sources)
  NS.Browser.TracePage("gold income", "gold income: %d sources, period %s, character %s", #rows, period, self.holder or "all")
  self.empty:SetShown(#rows == 0)
  if #rows > 0 then rows[#rows + 1] = GI.Total(self.sources) end
  local w = t:Width()
  local widths
  widths, GI.texts = GT.WidthsOf(GI.COLUMNS, rows, GI.CellText, function(text) return t:Measure(text) end)
  GI.layout = GI.ColumnLayout(w, widths)
  local h = t:Draw(rows, GI.layout, bindRow)
  GI.texts = nil
  if #rows == 0 then
    self.empty:ClearAllPoints(); self.empty:SetPoint("TOPLEFT", t.content, "TOPLEFT", 4, -6)
    self.empty:SetTextColor(NS.SkinColor("text.muted"))
    h = 24
  end
  t.content:SetHeight(h + layoutBelow(self, h, w))
end

-- ── the footer and the export ────────────────────────────────────────────────────────────────

local function footer()
  local model, period = NS.GoldModel.Live(), GT.Period(GT.state, NS.GoldModel.LONG_PERIODS)
  if GT.Off() then return "", "" end
  local left = sinceText(model:Sources(period, GT.Char(GT.state, model)))
  return left or GT.DaysText(model:DayCount(period, GT.Char(GT.state, model))), GT.FooterRight()
end

--- The page as a LibKa0s-Export-1.0 table: the sources, the total, then what moved between your characters.
function GI.ExportTable()
  local model = NS.GoldModel.Live()
  local sources = model:Sources(GT.Period(GT.state, NS.GoldModel.LONG_PERIODS), GT.Char(GT.state, model))
  local rows = GI.Rows(sources)
  if sources then rows[#rows + 1] = GI.Total(sources) end
  for _, m in ipairs(GI.OwnMoves(sources)) do
    rows[#rows + 1] = { label = L["Moved: %s"]:format(m.label), i = m.i, o = m.o, net = m.i - m.o }
  end
  return { title = L["Gold income and expenses"], rows = rows, columns = {
    { key = "label", label = L["Source"], export = function(r) return r.label end },
    GT.MoneyColumn("o", L["Expenses"], function(r) return r.o end),
    GT.MoneyColumn("i", L["Income"], function(r) return r.i end),
    GT.MoneyColumn("net", L["Net"], function(r) return r.net end),
  } }
end

--- A skin switch: the pooled rows and their bars' center lines, then a repaint while the page is up, which takes
--- every text color and bar fill again.
function GI:Reskin()
  if not self.pane then return end
  self.table:Reskin()
  for _, list in ipairs({ self.table.rows.active, self.table.rows.free }) do
    for _, row in ipairs(list) do row.bar._reskin(row.bar) end
  end
  if self.pane:IsVisible() then self:Refresh() end
end
if NS.Skin then NS.Skin.OnLooksChanged(function() GI:Reskin() end) end

B:RegisterTab{ name = "Gold Income", label = L["Income & Expenses"], parent = "GoldGroup", order = 20,
  gold = true, subInline = true, filters = {}, scope = "all", charSource = "holders",
  bar = GT.MakeBar(GT.state, { key = "goldIncome", period = true }),
  build = function(pane) GI:Attach(pane) end,
  refresh = function() GI:Refresh() end,
  footer = footer,
  export = function(title) return GT.OpenExport(title, GI.ExportTable) end }
