local _, NS = ...
NS.GoldTab = NS.GoldTab or {}
local GT = NS.GoldTab

-- The Gold tab (issue #60, spec 7.4): its Summary page, and the parts every gold page shares -- the
-- bar on the sub header row (GT.MakeBar), the table (GT.NewTable), the figure cards (GT.NewCards), the
-- words shown while recording is off (GT.Off, GT.Unavailable), the footer and the one live repaint.
-- Every figure is NS.GoldModel's; SummaryRows, SummaryCards, Widths and ColumnLayout are pure over a
-- model, so what the page says is pinned headless (tests/test_gold_tab.lua).
--
-- The three pages under the Gold header share GT.state, their period and character, for the session.
-- Summary shows every period at once, so it has no Period control: its Character moves the four change
-- cards and marks that row, and the table lists everyone.
--
-- Reaches NS.GoldModel, NS.HoldingsTab, NS.BrowserTable, NS.Export and NS.Analytics at call time.
-- LOAD-BEARING: registers its header and page with NS.Browser at file load.

local L, C = NS.L, NS.Constants
local WARBAND = C.WARBAND_HOLDER
local B = NS.Browser

GT.state = { period = "all", char = nil }   -- opens on All time, everyone (the owner, 2026-12-29)

local ROW_H, HEADER_H, PAD, GAP = 18, 20, 4, 8
local CELL_PAD, CHAR_MIN = 12, 140
local CARD_H, CTL_H = 52, 20

-- ── what is recorded ─────────────────────────────────────────────────────────────────────────

--- Why there are no gold figures, or nil while they are recorded.
function GT.Off()
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  if not s then return nil end
  if s.trackLedger == false then
    return L["Track holdings and losses is off, so there are no gold figures. Turn it on under General > Capture."]
  end
  if s.recordGold == false then
    return L["Record gold is off, so there are no gold figures. Turn it on under General > Capture."]
  end
  return nil
end

--- Show `text` over `pane` in place of its `body` (GT.NewBody), or with nil the body again. Answers
--- whether the page is unavailable.
function GT.Unavailable(pane, text)
  local fs = pane.offMsg
  if text and not fs then
    fs = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    NS.Skin.Font(fs)
    fs:SetPoint("LEFT", 24, 40); fs:SetPoint("RIGHT", -24, 40)
    fs:SetJustifyH("CENTER")
    pane.offMsg = fs
  end
  if fs then
    fs:SetText(text or ""); fs:SetTextColor(NS.SkinColor("text.muted")); fs:SetShown(text ~= nil)
  end
  if pane.body then pane.body:SetShown(text == nil) end
  return text ~= nil
end

--- Whether the page `name` ("gold history") cannot draw in `pane`: not built, or recording is off, which the
--- pane says and the log names (DC-5).
function GT.CannotDraw(name, pane)
  if not pane then return true end
  if not GT.Unavailable(pane, GT.Off()) then return false end
  NS.Browser.TracePage(name, "%s: empty (%s)", name,
    NS.db.profile.settings.trackLedger == false and "ledger tracking off" or "gold recording off")
  return true
end

--- The frame a gold page draws in, so GT.Unavailable can take the whole page down.
function GT.NewBody(pane)
  local body = CreateFrame("Frame", nil, pane)
  body:SetAllPoints(pane)
  pane.body = body
  return body
end

-- ── the shared period and character ──────────────────────────────────────────────────────────

--- `state`'s character if `model` knows it, else nil (everyone): a character forgotten since, or one
--- the sample does not have, or Account, whose figures are everyone's.
function GT.Char(state, model)
  if not state.char then return nil end
  for _, h in ipairs(model:Holders()) do if h == state.char then return h end end
  return nil
end

--- `state`'s period if `periods` offers it, else Today for a Session and This month for the rest.
function GT.Period(state, periods)
  for _, p in ipairs(periods) do if p == state.period then return p end end
  return state.period == "session" and "today" or "month"
end

--- A holder as the gold pages name it.
function GT.HolderLabel(holder)
  if holder == WARBAND then return L["Warband bank"] end
  return NS.LedgerFormat.HolderLabel(holder)
end

-- ── the bar on the sub header row ────────────────────────────────────────────────────────────

-- `account` offers Account too: everyone as one line, on the page that draws a line each for All.
local function charChoices(model, account)
  local out = { { value = "all", label = L["Character: All"] } }
  if account then out[2] = B._options.charItem(C.ACCOUNT_TOTAL) end
  for _, h in ipairs(model:Holders()) do
    if h ~= WARBAND then
      local e = model.holdings[h]
      out[#out + 1] = B._options.charItem(h, e and e.meta and e.meta.classFile)
    elseif C.FEATURE.warbandBank then
      out[#out + 1] = { value = h, label = GT.HolderLabel(h), color = NS.SkinRGB("sem.warbandAlt") }
    end
  end
  return out
end

local function syncChar(dd, state, model, account)
  local opts = charChoices(model, account)
  local now = account and state.char == C.ACCOUNT_TOTAL and state.char or GT.Char(state, model) or "all"
  dd:SetOptions(opts)
  for _, o in ipairs(opts) do if o.value == now then dd:SetValue(o.value, o.label) end end
end

local function syncPeriod(dd, state, model, periods)
  local opts = {}
  for i, p in ipairs(periods) do opts[i] = { value = p, label = model:Label(p) } end
  dd:SetOptions(opts)
  local now = GT.Period(state, periods)
  dd:SetValue(now, L["Period: %s"]:format(model:Label(now)))
end

--- A tab spec's `bar` over `state`: Export at the right, then the Character and, with `opts.period`,
--- the Period to its left. `opts` is `{ key, period, periods, account, onChange, export }`: `periods` the
--- ones offered (GM.LONG_PERIODS), `account` adds Account to the characters, `onChange` runs after a pick (the page's repaint by default) and
--- `export` on the button (the active tab's own by default). `controls` holds what was built.
function GT.MakeBar(state, opts)
  local bar = { key = opts.key, controls = {}, minWidth = 90 + GAP + 160 + (opts.period and GAP + 160 or 0) }
  local ctl, right = bar.controls, nil
  local onChange = opts.onChange or function() GT.RefreshPage() end
  local periods = opts.periods or NS.GoldModel.LONG_PERIODS

  local function place(w)
    if right then w:SetPoint("RIGHT", right, "LEFT", -GAP, 0) else w:SetPoint("RIGHT", 0, 0) end
    right = w
  end
  -- With no library there is no dropdown (NS.MakeDropdown), and the page stays on its opening pick.
  local function dropdown(host, pick)
    local dd = NS.MakeDropdown(host, 160)
    if not dd then return nil end
    dd.onSelect = function(v) pick(v); onChange() end
    place(dd)
    return dd
  end

  function bar.build(host)
    ctl.export = B.MakeFlatButton(host, L["Export"], 90, CTL_H, opts.export or function() B:OpenExport() end,
      { tooltip = L["Export this page."] })
    place(ctl.export)
    ctl.char = dropdown(host, function(v) state.char = v ~= "all" and v or nil end)
    ctl.period = opts.period and dropdown(host, function(v) state.period = v end) or nil
  end
  function bar.refresh()
    local model = NS.GoldModel.Live()
    if ctl.char then syncChar(ctl.char, state, model, opts.account) end
    if ctl.period then syncPeriod(ctl.period, state, model, periods) end
  end
  return bar
end

-- ── the figure cards ─────────────────────────────────────────────────────────────────────────

--- `n` figure cards along the top of `parent`: the figure over its caption, `num` and `caption`.
function GT.NewCards(parent, n)
  local cards = {}
  for i = 1, n do
    local card = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    NS.Skin.Card(card)
    card:EnableMouse(true)
    local num = card:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    NS.Skin.Font(num)
    num:SetPoint("LEFT", 4, 7); num:SetPoint("RIGHT", -4, 7)
    num:SetJustifyH("CENTER"); num:SetWordWrap(false)
    local caption = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    NS.Skin.Font(caption)
    caption:SetPoint("BOTTOMLEFT", 4, 7); caption:SetPoint("BOTTOMRIGHT", -4, 7)
    caption:SetJustifyH("CENTER"); caption:SetWordWrap(false)
    card.num, card.caption, card.font = num, caption, { num:GetFont() }
    card:SetScript("OnEnter", function(self)
      if self.tip then NS.Compat.ShowTextTooltip(self, self.tipTitle, self.tip) end
    end)
    card:SetScript("OnLeave", function() NS.Compat.HideTooltip() end)
    cards[i] = card
  end
  return cards
end

--- Fill one card: the figure (markup carries its own color, `token` colors the rest), the caption and
--- an optional hover.
function GT.Card(card, text, token, caption, tip)
  card.num:SetText(text); card.num:SetTextColor(NS.SkinColor(token or "text.highlight"))
  card.caption:SetText(caption); card.caption:SetTextColor(NS.SkinColor("text.muted"))
  card.tip, card.tipTitle = tip, tip and caption:gsub("^%l", string.upper) or nil
end

--- Lay the cards out across `w`, each figure shrunk until it fits its card.
function GT.LayoutCards(cards, w)
  local Charts = NS.Analytics and NS.Analytics._chartsLib
  local each = math.max(1, math.floor((w - 2 * PAD - GAP * (#cards - 1)) / #cards))
  for i, card in ipairs(cards) do
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", PAD + (i - 1) * (each + GAP), 0)
    card:SetSize(each, CARD_H)
    local file, size, flags = unpack(card.font, 1, 3)
    if Charts and file and size then
      -- Back to the skin's size first, so a card that got room again is not left small.
      if card.shrunk then card.num:SetFont(file, size, flags) end
      local fit = Charts.fitFontSize(card.num:GetUnboundedStringWidth(), each - 12, size, Charts.K.MIN_HEADLINE_SIZE)
      card.shrunk = fit < size
      if card.shrunk then card.num:SetFont(file, fit, flags) end
    end
  end
end

--- A skin switch gave the figures its own face and size: the shrink starts from those.
function GT.ReskinCards(cards)
  for _, card in ipairs(cards or {}) do card.font, card.shrunk = { card.num:GetFont() }, false end
end

-- ── the table ────────────────────────────────────────────────────────────────────────────────

-- A row's or band's wash; a skin may leave these tokens alone, and then nothing is drawn.
local function wash(tex, token)
  local r, g, b, a = NS.SkinColor(token)
  if r then tex:SetColorTexture(r, g, b, a or 1) else tex:SetTexture(nil) end
end

local function paintRow(row)
  wash(row.stripe, "list.stripe"); wash(row.hl, "list.hover")
  wash(row.sel, "list.sel"); wash(row.band, "list.header.bg")
end

local function cell(row, align)
  local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  NS.Skin.Font(fs)
  fs:SetJustifyH(align); fs:SetWordWrap(false); fs:SetHeight(ROW_H)
  return fs
end

local function makeRow(tbl)
  local row = CreateFrame("Button", nil, tbl.content)
  row:SetHeight(ROW_H)
  for _, key in ipairs({ "band", "stripe", "sel" }) do
    row[key] = row:CreateTexture(nil, "BACKGROUND")
    row[key]:SetAllPoints()
  end
  row.hl = row:CreateTexture(nil, "HIGHLIGHT")
  row.hl:SetAllPoints()
  row.cells = {}
  for _, col in ipairs(tbl.columns) do row.cells[col.key] = cell(row, col.align or "RIGHT") end
  paintRow(row)
  row:RegisterForClicks("RightButtonUp")
  row:SetScript("OnClick", function(self) if tbl.onClick then tbl.onClick(self, self.row) end end)
  row:SetScript("OnEnter", function(self) if tbl.onEnter then tbl.onEnter(self, self.row) end end)
  row:SetScript("OnLeave", function() NS.Compat.HideTooltip() end)
  if tbl.onMake then tbl.onMake(row) end
  return row
end

local Table = {}
Table.__index = Table

--- A header band over a scrolled list of pooled rows, `top` px below `parent`'s top. `opts` is
--- `{ columns = { { key, label, align } }, top, onSize, onClick(row, r), onEnter(row, r), onMake(row) }`;
--- a column with no `align` is a number, at the right. The caller works out where the columns go.
function GT.NewTable(parent, opts)
  local t = setmetatable({ columns = opts.columns, onClick = opts.onClick, onEnter = opts.onEnter,
    onMake = opts.onMake, rows = NS.Pool.New() }, Table)
  local top = opts.top or 0
  -- The header's right edge mirrors the scroll bar's 26 px, so its labels stand over the cells.
  t.header = CreateFrame("Frame", nil, parent)
  t.header:SetPoint("TOPLEFT", 0, -top); t.header:SetPoint("TOPRIGHT", -26, -top)
  t.header:SetHeight(HEADER_H)
  NS.Skin.SortHeaderBar(t.header)
  t.header.cells = {}
  for _, col in ipairs(opts.columns) do
    local fs = t.header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    NS.Skin.Font(fs)
    fs:SetJustifyH(col.align or "RIGHT"); fs:SetWordWrap(false); fs:SetHeight(HEADER_H)
    t.header.cells[col.key] = fs
  end
  t.meter = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  NS.Skin.Font(t.meter)
  t.meter:Hide()
  t.scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
  t.scroll:SetPoint("TOPLEFT", 0, -(top + HEADER_H)); t.scroll:SetPoint("BOTTOMRIGHT", -26, 4)
  t.content = CreateFrame("Frame", nil, t.scroll)
  t.content:SetSize(1, 1)
  t.scroll:SetScrollChild(t.content)
  if t.scroll.ScrollBar then NS.Skin.ScrollBar(t.scroll.ScrollBar) end
  if opts.onSize then t.scroll:SetScript("OnSizeChanged", opts.onSize) end
  return t
end

--- The list's width: what the columns share.
function Table:Width() return math.max(1, self.scroll:GetWidth() or 1) end

--- `text`'s drawn width in the table's own font.
function Table:Measure(text)
  self.meter:SetText(text)
  local w = self.meter:GetUnboundedStringWidth()
  return type(w) == "number" and w or 0
end

-- Put `cells` where `layout` says, on `host`; one the layout leaves out is emptied and hidden.
local function placeCells(host, cells, layout)
  for _, fs in pairs(cells) do fs:ClearAllPoints(); fs:SetText(""); fs:Hide() end
  for _, c in ipairs(layout) do
    local fs = cells[c.key]
    fs:SetPoint("LEFT", host, "LEFT", c.x + PAD, 0); fs:SetWidth(math.max(1, c.w - 2 * PAD)); fs:Show()
  end
end

--- Draw `rows` over `layout` (`{ { key, x, w } }`), `bind(row, r)` filling each row's cells. A row of kind
--- "total" stands on the header's band. Answers the height the rows take; the content is that tall and
--- `extra` px more, for what a page puts under them.
function Table:Draw(rows, layout, bind, extra)
  placeCells(self.header, self.header.cells, layout)
  for _, col in ipairs(self.columns) do
    local fs = self.header.cells[col.key]
    fs:SetText(col.label or ""); fs:SetTextColor(NS.SkinColor("list.header.text"))
  end
  NS.Pool.ReleaseAll(self.rows)
  local w = self:Width()
  for i, r in ipairs(rows) do
    local row = NS.Pool.Acquire(self.rows, function() return makeRow(self) end)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -(i - 1) * ROW_H)
    row:SetWidth(w)
    row.row = r
    row.band:SetShown(r.kind == "total"); row.stripe:SetShown(r.kind ~= "total" and i % 2 == 0); row.sel:Hide()
    placeCells(row, row.cells, layout)
    bind(row, r)
  end
  self.content:SetSize(w, math.max(1, #rows * ROW_H + (extra or 0)))
  return #rows * ROW_H
end

--- A skin switch: every pooled row, in use or parked, in the new skin's washes.
function Table:Reskin()
  for _, list in ipairs({ self.rows.active, self.rows.free }) do
    for _, row in ipairs(list) do paintRow(row) end
  end
end

--- One cell's text and color token (or an { r, g, b } triple).
function GT.SetCell(row, key, text, color)
  local fs = row.cells[key]
  fs:SetText(text or "")
  if type(color) == "table" then fs:SetTextColor(color[1], color[2], color[3])
  else fs:SetTextColor(NS.SkinColor(color or "text.highlight")) end
end

-- ── the Summary: pure ────────────────────────────────────────────────────────────────────────

local PERIOD_COLS = { "session", "today", "week", "month", "year" }
GT.COLUMNS = {
  { key = "char", label = L["Character"], align = "LEFT" }, { key = "gold", label = L["Gold"] },
  { key = "session", label = L["Session"] }, { key = "today", label = L["Today"] },
  { key = "week", label = L["This week"] }, { key = "month", label = L["This month"] },
  { key = "year", label = L["This year"] }, { key = "seen", label = L["Last seen"] },
}
-- What a narrow window gives up, in this order. Character, Gold and This year stay.
local DROP = { "session", "seen", "week", "today", "month" }

-- A holder's row, or everyone's: the balance and the profit of each period column.
local function summaryRow(model, kind, holder, label, now)
  local row = { kind = kind, holder = holder, label = label, gold = model:Balance(holder), now = now }
  for _, p in ipairs(PERIOD_COLS) do
    local change = model:Change(p, holder)
    row[p] = change and change.profit or 0
  end
  return row
end

--- The table's rows: the characters by gold, the warband bank where the client has one, the total. A
--- character's Gold is what it holds; gold in the mail between characters is in the total alone. `now` is
--- what Last seen counts from: the page's clock, because a model is kept while no figure changes.
function GT.SummaryRows(model, now)
  local rows = {}
  now = now or model.now
  for _, h in ipairs(model:Holders()) do
    if h ~= WARBAND or C.FEATURE.warbandBank then
      local row = summaryRow(model, h == WARBAND and "warband" or "char", h, GT.HolderLabel(h), now)
      local meta = model.holdings[h] and model.holdings[h].meta or {}
      row.classFile = meta.classFile
      -- The character the session is on is here now, whenever it was last scanned.
      row.seen = model.session and model.session.char == h and now or meta.lastSeen
      rows[#rows + 1] = row
    end
  end
  rows[#rows + 1] = summaryRow(model, "total", nil, L["Total"], now)
  return rows
end

--- The five cards: the account's gold, then the profit of four periods for `holder` (nil: everyone).
function GT.SummaryCards(model, holder)
  local cards = { { copper = model:Balance(), caption = L["account total"], total = true } }
  for _, p in ipairs({ "session", "today", "month", "year" }) do
    local change = model:Change(p, holder)
    cards[#cards + 1] = { copper = change and change.profit or 0, caption = model:Label(p, true, holder) }
  end
  return cards
end

--- A row's text in one column. Changes carry their sign and color; none is a dash.
function GT.CellText(row, key)
  if key == "char" then return row.label end
  if key == "gold" then return NS.Compat.CoinMarkup(row.gold) end
  if key == "seen" then return row.seen and NS.HoldingsTab.FormatAge(row.seen, row.now) or "" end
  return NS.LedgerFormat.SignedMoney(row[key])
end

--- Each column's width: its widest text, the header's included, and 12 px. `textOf(row, key)` answers a
--- cell's text and `measure(text)` px. Answers the texts too, `texts[row][key]`, so a draw writes each once.
function GT.WidthsOf(columns, rows, textOf, measure)
  local widths, texts = {}, {}
  for _, row in ipairs(rows) do texts[row] = {} end
  for _, col in ipairs(columns) do
    local w = measure(col.label)
    for _, row in ipairs(rows) do
      local text = textOf(row, col.key)
      texts[row][col.key] = text
      w = math.max(w, measure(text))
    end
    widths[col.key] = math.ceil(w) + CELL_PAD
  end
  return widths, texts
end

function GT.Widths(rows, measure) return GT.WidthsOf(GT.COLUMNS, rows, GT.CellText, measure) end

-- The columns `hidden` leaves and their width together, Character at its floor.
local function shownColumns(widths, hidden)
  local shown, sum = {}, 0
  for _, col in ipairs(GT.COLUMNS) do
    if not hidden[col.key] then
      local w = col.key == "char" and CHAR_MIN or widths[col.key]
      shown[#shown + 1] = { key = col.key, w = w }
      sum = sum + w
    end
  end
  return shown, sum
end

--- The columns that fit `width`, left to right, as `{ key, x, w }`: whole columns go in DROP's order until
--- the rest fits. What is left over first shows the names whole, then spreads over every column.
function GT.ColumnLayout(width, widths)
  local hidden, shown, sum = {}, shownColumns(widths, {})
  for _, key in ipairs(DROP) do
    if sum <= width then break end
    hidden[key] = true
    shown, sum = shownColumns(widths, hidden)
  end
  local spare = math.max(0, width - sum)
  local name = math.min(spare, math.max(0, widths.char - CHAR_MIN))
  shown[1].w = shown[1].w + name
  local each, x = math.floor((spare - name) / #shown), 0
  for _, c in ipairs(shown) do
    c.x, c.w = x, c.w + each
    x = x + c.w
  end
  return shown
end

--- The right-click menu of one row. Forget is never offered on the warband bank, and is off on the
--- character you are on and in test mode, whose sample can carry a real character's key.
function GT.RowActions(row)
  local h, items = row.holder, {}
  if not h then return items end
  items[1] = { label = L["Show gold timeline"], icon = "graph", enabled = B._tabSpec("Gold History") ~= nil,
    fn = function() B:ShowGold("timeline", h) end }
  if h == WARBAND then return items end
  items[2] = { label = NS.BrowserTable.DangerLabel(L["Forget this character"]), icon = "clear",
    enabled = not NS.State.testHoldings and h ~= NS.Util.PlayerKey(),
    fn = function()
      if type(StaticPopup_Show) == "function" then
        StaticPopup_Show("KA0S_LOOTHISTORY_FORGET_HOLDER", h, nil, { holder = h })
      end
    end }
  return items
end

-- ── the Summary: the page ────────────────────────────────────────────────────────────────────

local function accountTip(model)
  local text = C.FEATURE.warbandBank
    and L["The gold on all your characters and in the Warband bank, and gold in the mail between them."]
    or L["The gold on all your characters, and gold in the mail between them."]
  if model:Mail() > 0 then text = text .. "\n" .. L["In the mail: %s"]:format(NS.Compat.CoinMarkup(model:Mail())) end
  return text
end

function GT:Attach(pane)
  if self.pane then return end
  self.pane, self.body = pane, GT.NewBody(pane)
  self.cards = GT.NewCards(self.body, 5)
  self.table = GT.NewTable(self.body, { columns = GT.COLUMNS, top = CARD_H + GAP,
    onSize = function() GT:Refresh() end,
    onClick = function(row, r)
      local items = GT.RowActions(r)
      if #items > 0 then NS.BrowserTable:ShowMenu(row, items) end
    end,
    onEnter = function(row, r)
      if r.kind == "total" then NS.Compat.ShowTextTooltip(row, L["Account total"], accountTip(NS.GoldModel.Live())) end
    end })
end

local function bindSummary(row, r)
  local texts = GT.texts[r]
  for _, col in ipairs(GT.COLUMNS) do GT.SetCell(row, col.key, texts[col.key]) end
  local color = "list.header.text"
  if r.kind == "warband" then color = NS.SkinRGB("sem.warbandAlt")
  elseif r.kind == "char" then color = NS.Analytics._classColor(r.classFile) end
  GT.SetCell(row, "char", r.label, color)
  if r.kind == "total" then GT.SetCell(row, "gold", texts.gold, color) end
  row.sel:SetShown(r.holder ~= nil and r.holder == GT.marked)
end

function GT:Refresh()
  if GT.CannotDraw("gold summary", self.pane) then return end
  local model = NS.GoldModel.Live()
  local holder = GT.Char(GT.state, model)
  GT.marked = holder
  for i, c in ipairs(GT.SummaryCards(model, holder)) do
    if c.total then GT.Card(self.cards[i], NS.Compat.CoinMarkup(c.copper), "sem.gold", c.caption, accountTip(model))
    else GT.Card(self.cards[i], NS.LedgerFormat.SignedMoney(c.copper), nil, c.caption) end
  end
  GT.LayoutCards(self.cards, self.table:Width() + 26)
  local rows = GT.SummaryRows(model, time())
  local widths
  widths, GT.texts = GT.Widths(rows, function(text) return self.table:Measure(text) end)
  self.table:Draw(rows, GT.ColumnLayout(self.table:Width(), widths), bindSummary)
  GT.texts = nil
  NS.Browser.TracePage("gold summary", "gold summary: %d rows, character %s", #rows, holder or "all")
end

-- ── the footer, the export and the live repaint ──────────────────────────────────────────────

--- The right end of every gold page's footer.
function GT.FooterRight()
  if GT.Off() then return "" end
  return L["Account total %s"]:format(NS.Compat.CoinMarkup(NS.GoldModel.Live():Balance()))
end

--- A day key as the window writes dates ("28-Dec-2026").
function GT.DayText(day)
  local y, m, d = day:match("^(%d+)-(%d+)-(%d+)$")
  return NS.Util.FormatDate(time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 }))
end

--- How many days a page covers, for its footer.
function GT.DaysText(n)
  if n == 0 then return L["No days recorded"] end
  return n == 1 and L["1 day shown"] or L["%d days shown"]:format(n)
end

local function footer()
  local session = NS.GoldModel.Live().session
  local left = not GT.Off() and session and L["Session since login, %s"]:format(NS.Util.FormatClock(session.at)) or ""
  return left, GT.FooterRight()
end

--- A money column for an export table: letters, and the copper raw. `get(row)` answers copper.
function GT.MoneyColumn(key, label, get)
  return { key = key, label = label, align = "RIGHT",
    export = function(r) return NS.Export.Money(get(r)) end, raw = get }
end

--- Open the Export window on one gold table, or say in chat why there is nothing to export.
function GT.OpenExport(title, get)
  local off = GT.Off()
  if off then NS.Print(off); return false end
  return NS.Export:Open({ title = title, datasets = { { key = "currentView", label = "Current View", get = get } } })
end

--- The Summary as a LibKa0s-Export-1.0 table: every row and column, whatever the window has room for.
function GT.ExportTable()
  local cols = { { key = "char", label = L["Character"], export = function(r) return r.label end } }
  for i = 2, #GT.COLUMNS - 1 do
    local col = GT.COLUMNS[i]
    cols[i] = GT.MoneyColumn(col.key, col.label, function(r) return r[col.key] end)
  end
  cols[#cols + 1] = { key = "seen", label = L["Last seen"],
    export = function(r) return r.seen and date("%Y-%m-%d %H:%M", r.seen) or "" end,
    raw = function(r) return r.seen end }
  return { title = L["Gold summary"], columns = cols, rows = GT.SummaryRows(NS.GoldModel.Live(), time()) }
end

--- Repaint the gold page on screen, its bar and the footer; nothing on any other tab or in a closed or
--- folded window. A page says it is one with `gold = true` in its spec.
function GT.RefreshPage()
  local win, name = B:GetWindow(), B:ActiveTab()
  local spec = B._tabSpec(name)
  if not (win and spec and spec.gold and win.panes[name]:IsVisible()) then return end
  B:RefreshTab(name)
end

--- Whether a gold page is on screen: the launcher's Gold entry is ticked by it.
function GT.IsShown()
  local win, spec = B:GetWindow(), B._tabSpec(B:ActiveTab())
  return (win and NS.FadeShown(win) and spec and spec.gold) and true or false
end

--- Open Gold: Summary, or close the window while a gold page is up, so one key does both.
function GT.Toggle()
  if GT.IsShown() then return B:Hide() end
  B:ShowGold("summary")
end

--- `/lh gold [summary|income|timeline|insights]`: that page, or bare the toggle. Any other word, or a
--- page that is not there, prints the usage.
function GT.RunVerb(rest)
  local word = tostring(rest or ""):match("^%s*(%S*)"):lower()
  if word == "" then return GT.Toggle() end
  if not B.HasGoldPage(word) then
    return NS.Print(L["Usage: /lh %s [%s]"]:format("gold", "summary|income|timeline|insights"))
  end
  B:ShowGold(word)
end

--- The Reconciler sends HOLDINGS_CHANGED once per holder and a loot burst its own messages, so the three
--- share one coalesced repaint, for whichever gold page is up.
function GT:Enable()
  if self.__ev or not NS.bus then return end
  self.__ev = NS.NewBusTarget()
  local live = NS.Coalesce(function() GT.RefreshPage() end, C.RECORD_ADDED_COALESCE)
  self.__ev:RegisterMessage(NS.MSG.HOLDINGS_CHANGED, live)
  self.__ev:RegisterMessage(NS.MSG.HISTORY_CHANGED, live)
  self.__ev:RegisterMessage(NS.MSG.SETTINGS_CHANGED, live)
end

--- The stand-down half (slash-commands-§7): the private bus target goes wholesale, and a chart tooltip of
--- the History page with it.
function GT:Disable()
  if not self.__ev then return end
  self.__ev:UnregisterAllMessages()
  self.__ev:UnregisterAllEvents()
  self.__ev = nil
  if NS.GoldHistory then NS.GoldHistory:HideTips() end
end

--- A skin switch: the card figures' new face and the pooled rows' washes, then a repaint while the page is
--- up, which takes every text color again. A page off screen repaints when it is next selected.
function GT:Reskin()
  if not self.pane then return end
  GT.ReskinCards(self.cards)
  self.table:Reskin()
  if self.pane:IsVisible() then self:Refresh() end
end
if NS.Skin then NS.Skin.OnLooksChanged(function() GT:Reskin() end) end

B:RegisterHeader{ name = "GoldGroup", label = L["Gold"], order = 20 }
B:RegisterTab{ name = "Gold Summary", label = L["Summary"], parent = "GoldGroup", order = 10,
  gold = true, subInline = true, filters = {}, scope = "all", charSource = "holders",
  bar = GT.MakeBar(GT.state, { key = "goldSummary" }),
  build = function(pane) GT:Attach(pane) end,
  refresh = function() GT:Refresh() end,
  footer = footer,
  export = function(title) return GT.OpenExport(title, GT.ExportTable) end }
