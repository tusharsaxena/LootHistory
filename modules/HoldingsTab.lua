local _, NS = ...
NS.HoldingsTab = NS.HoldingsTab or {}
local HT = NS.HoldingsTab

-- The Holdings tab (timeline-ledger spec §8.2): one line per thing with its total; expanding a thing
-- shows each holder with the container split and how stale the oldest contributing scan is.
-- BuildModel is pure and carries all the logic; the view is a pooled list of fixed-height rows.
--
-- It reads the browser's shared filter like the other tabs, but only the fields NS.Holdings:Search
-- understands (text, quality, itemType, itemSubType, char). Date / Source / Bound / Zone describe a
-- loot EVENT, not something held, so they are ignored here and grayed while this tab is active
-- (spec §8.0, docs/browser.md). The Group dropdown is live here over its own modes (HT.GROUPS).

-- The container split. The Warband's tabs are a split only where the warband bank is a feature
-- (C.FEATURE.warbandBank, clients-§4): on WoW Forever no holder has them.
local ORDER = { "bags", "equipped", "bank", "mail", "auctions" }
if NS.Constants.FEATURE.warbandBank then ORDER[#ORDER + 1] = "tabs" end
local LABEL = { bags = "Bags", equipped = "Equipped", bank = "Bank", mail = "Mail", auctions = "AH", tabs = "Warband" }
local ROW_H, INDENT, HEADER_H = 18, 16, 20
local PAD, GAP, NAME_MIN, HOLDER_MIN = 4, 8, 160, 120
local DAY = 86400

-- THE SKIN (LH-04). Every color here is a token read where the literal stood: the header, the sort
-- arrows, the group-header row and its chevron list.header.text (History's header gold, LH-03), the
-- rows' stripe and hover list.stripe / list.hover, a cell's default text.highlight (the white it
-- always drew), a holder's total and fresh age text.subtle and a stale age text.disabled, the
-- Warband's label sem.warbandAlt (a lighter blue than the Timeline's sem.warband, kept apart), the
-- group count text.disabled, the container split text.disabled, the quality and class colors through
-- Insights' helpers. HT:Reskin (the end of this file) repaints what is colored at build time.
local function headerRGB() return NS.SkinColor("list.header.text") end

-- Column model (owner feedback, P4): Name flexes, the rest are History's widths for the same
-- columns (modules/BrowserTable.lua) so the two tables share one rhythm. `drop` orders the optional
-- columns for a narrow pane: the highest goes first, so they hide right to left and Name, Total and
-- Value (no `drop`) always stay.
HT.COLUMNS = {
  { key = "name", label = "Name", flex = true, align = "LEFT",
    desc = "Item, currency or gold. Hover for its tooltip; click to list who holds it." },
  { key = "ilvl", label = "iLvl", width = 34, align = "RIGHT", drop = 1,
    desc = "Item level (equippable gear only)." },
  { key = "quality", label = "Quality", width = 64, align = "LEFT", drop = 2,
    desc = "Item quality (Poor to Legendary)." },
  { key = "type", label = "Type", width = 76, align = "LEFT", drop = 3,
    desc = "Item type; Currency or Gold for those." },
  { key = "subtype", label = "SubType", width = 100, align = "LEFT", drop = 4,
    desc = "Item subtype; a currency's category." },
  { key = "ah", label = "AH price", width = 80, align = "RIGHT", drop = 5,
    desc = "Auction-house price per unit, chosen by your price-priority order." },
  { key = "total", label = "Total", width = 110, align = "RIGHT",
    desc = "How many you hold across the shown characters; a holder line shows that holder's count." },
  { key = "value", label = "Value", width = 130, align = "RIGHT",
    desc = "What the whole stack is worth; a holder line shows how old its oldest scan is." },
}
local META = { ilvl = true, quality = true, type = true, subtype = true, ah = true }

-- ── pure ──────────────────────────────────────────────────────────────────────────────────────

function HT.FormatContainers(containers)
  local parts = {}
  for _, c in ipairs(ORDER) do
    if containers and containers[c] then parts[#parts + 1] = LABEL[c] .. " " .. containers[c] end
  end
  return table.concat(parts, " · ")
end

function HT.FormatAge(scannedAt, now)
  if not scannedAt then return "never" end
  local s = (now or time()) - scannedAt
  if s < 60 then return "now" end
  if s < 3600 then return math.floor(s / 60) .. " m" end
  if s < DAY then return math.floor(s / 3600) .. " h" end
  return math.floor(s / DAY) .. " d"
end

-- The visible columns for a row `width` px wide, left to right, as { key, x, w, col }. Optional
-- columns drop (highest `drop` first) until Name keeps NAME_MIN.
function HT.ColumnLayout(width)
  local hidden = {}
  while true do
    local fixed, n, top = 0, 0, nil
    for _, c in ipairs(HT.COLUMNS) do
      if not hidden[c.key] then
        n = n + 1
        if not c.flex then fixed = fixed + c.width end
        if c.drop and (not top or c.drop > top.drop) then top = c end
      end
    end
    local nameW = (width or 0) - 2 * PAD - fixed - (n - 1) * GAP
    if nameW >= NAME_MIN or not top then
      local out, x = {}, PAD
      for _, c in ipairs(HT.COLUMNS) do
        if not hidden[c.key] then
          local w = c.flex and math.max(nameW, 1) or c.width
          out[#out + 1] = { key = c.key, x = x, w = w, col = c }
          x = x + w + GAP
        end
      end
      return out
    end
    hidden[top.key] = true
  end
end

-- An item's metadata and worth, in copper. The AH price is History's: the picked unit price over
-- every configured source (NS.AuctionPrice:Pick over GatherAll). Value is priced the way a loot
-- record is (NS.Util.RecordValue: the higher of that and the vendor price) times the held count,
-- from a record-shaped table built off the live sources, since a held stack has no stored capture.
-- Gold is its own value; a currency has none.
local function enrich(t)
  t.qualityLabel = t.quality ~= nil and NS.Item.QualityLabel(t.quality) or nil
  if t.kind == "GOLD" then t.value = t.total; return end
  if t.kind ~= "ITEM" then t.value = 0; return end
  local ref = t.link or ("item:" .. t.id)
  local ah = NS.AuctionPrice and NS.AuctionPrice:GatherAll(ref, t.id) or nil
  t.ahUnit = ah and (NS.AuctionPrice:Pick(ah)) or nil
  t.ilvl = NS.Compat.GearItemLevel(ref)
  local unit = NS.Util.RecordValue({ auctionPrice = ah, vendorPrice = NS.Compat.GetItemSellPrice(ref) })
  t.value = (unit or 0) * t.total
end

-- Sort keys per column. Numeric columns start descending on a first click, text ones ascending,
-- as History's headers do; ties fall back to the name so the order is stable.
local SORT_VAL = {
  name    = function(t) return t.name:lower() end,
  ilvl    = function(t) return t.ilvl or 0 end,
  quality = function(t) return t.quality or -1 end,
  type    = function(t) return (t.itemType or ""):lower() end,
  subtype = function(t) return (t.itemSubType or ""):lower() end,
  ah      = function(t) return t.ahUnit or 0 end,
  total   = function(t) return t.total end,
  value   = function(t) return t.value end,
}
local NUMERIC = { ilvl = true, quality = true, ah = true, total = true, value = true }

local function sorter(key, asc)
  local val = SORT_VAL[key]
  return function(a, b)
    local va, vb = val(a), val(b)
    if va ~= vb then if asc then return va < vb end return va > vb end
    local na, nb = a.name:lower(), b.name:lower()
    if na ~= nb then return na < nb end
    return a.key < b.key
  end
end

-- Group-by (P6). Holdings keeps its OWN group value (HT.groupBy; since P11 it rides in this tab's
-- own saved view, see the tab spec below): the window's Group dropdown is shared, but a pick made
-- here never moves History's BrowserTable.groupBy, and History's pick never regroups this view. GROUPS is the set this tab
-- offers, in menu order; any other mode (Day, Source, Zone, Direction, Holder) reads as None.
HT.GROUPS = { "none", "quality", "type", "subtype", "typesub", "char" }
local GROUP_PREFIX = { quality = "Quality", type = "Type", subtype = "SubType", typesub = "Type", char = "Character" }
local NO_QUALITY = "\226\128\148"   -- History's label for a group with no quality (an em dash)

-- One handler per mode: (raw key part, display label, order value) for a thing, or for a holder
-- under Character. Quality orders by rank DESCENDING (the negated rank; no quality last), the text
-- modes alphabetically, holders alphabetically with the warband last -- the order History's
-- groups read in.
local GROUP_OF = {
  quality = function(t)
    if t.quality == nil then return "-", NO_QUALITY, 1 end
    return tostring(t.quality), NS.Item.QualityLabel(t.quality), -t.quality
  end,
  type = function(t)
    local v = t.itemType or "Unknown"
    return v, v, v:lower()
  end,
  subtype = function(t)
    local v = t.itemSubType or "Unknown"
    return v, v, v:lower()
  end,
  -- "Type & SubType" (P9): History's labels and order (LedgerFormat.TypeSub).
  typesub = function(t) return NS.LedgerFormat.TypeSub(t.itemType, t.itemSubType) end,
  char = function(_, h)
    if h == NS.Constants.WARBAND_HOLDER then return h, NS.LedgerFormat.HolderLabel(h), "\255" end
    return h, NS.LedgerFormat.HolderLabel(h), h:lower()
  end,
}

function HT.GroupMode(groupBy) return GROUP_OF[groupBy] and groupBy or "none" end

-- The group a thing (or, under Character, one holder's share of it) belongs in, made on first use.
-- Keys are namespaced by mode, as History's are, so one collapsed-state map serves every mode.
local function groupFor(groups, byKey, mode, t, h)
  local raw, label, order = GROUP_OF[mode](t, h)
  local key = mode .. "\001" .. raw
  local g = byKey[key]
  if not g then
    g = { key = key, label = GROUP_PREFIX[mode] .. ": " .. label, order = order, things = {} }
    byKey[key] = g; groups[#groups + 1] = g
  end
  return g
end

-- Under Character a thing is listed once per holder, carrying that holder's count as its total and
-- its value scaled to that count; every other mode keeps the all-holders total.
local function holderShare(t, h)
  local share = {}
  for k, v in pairs(t) do share[k] = v end
  share.total, share.holders, share.holder = h.count, { h }, h.holder
  share.value = (t.total ~= 0) and (t.value * h.count / t.total) or 0
  return share
end

local function partition(things, mode)
  local groups, byKey = {}, {}
  for _, t in ipairs(things) do
    if mode == "char" then
      for _, h in ipairs(t.holders) do
        local g = groupFor(groups, byKey, mode, t, h.holder)
        g.things[#g.things + 1] = holderShare(t, h)
      end
    else
      local g = groupFor(groups, byKey, mode, t)
      g.things[#g.things + 1] = t
    end
  end
  table.sort(groups, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.key < b.key
  end)
  return groups
end

-- A thing line, then (when it is open) one line per holder repeating its stripe. Under Character
-- the expand key names the holder too, so opening a thing in one holder's group leaves its other
-- copies closed.
local function emitThing(lines, t, expanded, stripe)
  local expandKey = t.holder and (t.holder .. "\001" .. t.key) or t.key
  local open = expanded and expanded[expandKey] or false
  lines[#lines + 1] = { kind = "thing", key = t.key, name = t.name, quality = t.quality,
    total = t.total, value = t.value, expanded = open, thingKind = t.kind, id = t.id, link = t.link,
    ilvl = t.ilvl, qualityLabel = t.qualityLabel, itemType = t.itemType, itemSubType = t.itemSubType,
    ahUnit = t.ahUnit, stripe = stripe, holder = t.holder, expandKey = expandKey }
  if open then
    for _, h in ipairs(t.holders) do
      lines[#lines + 1] = { kind = "holder", key = t.key, holder = h.holder, count = h.count,
        containers = h.containers, scannedAt = h.scannedAt, stripe = stripe }
    end
  end
end

-- `sortAsc` nil means the column's own first-click direction. Each thing line carries its stripe
-- index (one per THING, counted down the whole list rather than restarting per group); its holder
-- lines repeat it, so an expanded thing reads as one band. A group header carries none. With a
-- group mode the sort holds within each group, and a collapsed group (`collapsed[header key]`)
-- emits only its header, still counting its things.
function HT.BuildModel(filter, expanded, sortKey, sortAsc, groupBy, collapsed)
  local things = NS.Holdings:Search(filter or {})
  for _, t in ipairs(things) do enrich(t) end
  local key = SORT_VAL[sortKey or "name"] and (sortKey or "name") or "name"
  if sortAsc == nil then sortAsc = not NUMERIC[key] end
  local cmp = sorter(key, sortAsc)
  local lines, stripe = {}, 0
  local mode = HT.GroupMode(groupBy)
  if mode == "none" then
    table.sort(things, cmp)
    for _, t in ipairs(things) do stripe = stripe + 1; emitThing(lines, t, expanded, stripe) end
    return lines
  end
  for _, g in ipairs(partition(things, mode)) do
    local shut = collapsed and collapsed[g.key] or false
    lines[#lines + 1] = { kind = "header", key = g.key, label = g.label, count = #g.things, collapsed = shut }
    if not shut then
      table.sort(g.things, cmp)
      for _, t in ipairs(g.things) do stripe = stripe + 1; emitThing(lines, t, expanded, stripe) end
    end
  end
  return lines
end

-- ── export (LibKa0s#122) ──

local function round(x) return x and math.floor(x + 0.5) or nil end
local function exportMoney(c) return c and NS.Export.Money(round(c)) or "" end
local function exportCount(key, n)
  if key == "g" then return exportMoney(n) end
  return n ~= nil and tostring(n) or ""
end
local function exportHolder(h)
  if h == NS.Constants.WARBAND_HOLDER then return NS.Constants.ACCOUNT.holder end
  return h
end
-- Every thing open, whatever the pane has expanded: an export carries the data, not the viewport.
local ALL_OPEN = setmetatable({}, { __index = function() return true end })

--- The Holdings view as a LibKa0s-Export-1.0 table: the lines HT.BuildModel answers for the filter,
--- sort and group, with every group and every thing open (a collapsed group is exported too). One
--- row per thing; `perHolder` one row per thing x holder, with Holder, Count, Containers and Scanned.
--- A Group column leads only when the view is grouped. Money is plain, its raw copper beside it.
function HT.ExportTable(filter, sortKey, sortAsc, groupBy, perHolder)
  local lines = HT.BuildModel(filter, ALL_OPEN, sortKey, sortAsc, groupBy, nil)
  local rows, group, thing = {}, nil, nil
  for _, l in ipairs(lines) do
    if l.kind == "header" then group = l.label
    elseif l.kind == "thing" then
      thing = l
      if not perHolder then rows[#rows + 1] = { group = group, t = l } end
    elseif perHolder and thing then
      rows[#rows + 1] = { group = group, t = thing, h = l }
    end
  end
  local cols = {}
  if HT.GroupMode(groupBy) ~= "none" then
    cols[#cols + 1] = { key = "group", label = "Group", export = function(r) return r.group end }
  end
  local function add(c) cols[#cols + 1] = c end
  add({ key = "name", label = "Name", export = function(r) return r.t.name end })
  add({ key = "ilvl", label = "iLvl", align = "RIGHT", export = function(r) return r.t.ilvl end })
  add({ key = "quality", label = "Quality", export = function(r) return r.t.qualityLabel end })
  add({ key = "type", label = "Type", export = function(r) return r.t.itemType end })
  add({ key = "subtype", label = "SubType", export = function(r) return r.t.itemSubType end })
  add({ key = "ah", label = "AH price", align = "RIGHT", export = function(r) return exportMoney(r.t.ahUnit) end,
    raw = function(r) return round(r.t.ahUnit) end })
  add({ key = "total", label = "Total", align = "RIGHT", export = function(r) return exportCount(r.t.key, r.t.total) end,
    raw = function(r) return r.t.total end })
  add({ key = "value", label = "Value", align = "RIGHT", export = function(r) return exportMoney(r.t.value) end,
    raw = function(r) return round(r.t.value) end })
  if perHolder then
    add({ key = "holder", label = "Holder", export = function(r) return exportHolder(r.h.holder) end })
    add({ key = "count", label = "Count", align = "RIGHT", export = function(r) return exportCount(r.t.key, r.h.count) end,
      raw = function(r) return r.h.count end })
    add({ key = "containers", label = "Containers", export = function(r) return HT.FormatContainers(r.h.containers) end })
    add({ key = "scanned", label = "Scanned",
      export = function(r) return r.h.scannedAt and date("%Y-%m-%d %H:%M", r.h.scannedAt) or "" end,
      raw = function(r) return r.h.scannedAt end })
  end
  return { title = perHolder and "Holdings per character" or "Holdings", columns = cols, rows = rows }
end

--- The export for the pane's current filter, sort and group (`perHolder` as HT.ExportTable).
function HT:CurrentExport(perHolder)
  local filter = NS.Browser and NS.Browser.CurrentFilter and NS.Browser:CurrentFilter("Holdings") or {}
  return HT.ExportTable(filter, self.sortKey, self.sortAsc, self.groupBy, perHolder)
end

-- The tooltip a thing line shows on hover: the item's own (its stored link, else a bare item
-- string), the currency's, or a plain title with the formatted amount for gold. A holder line
-- shows none. Every call goes through core/Compat.lua, presence-gated. While the sample is the
-- active store a sample item shows the sample tooltip (test-sim TS-1): its id is made up.
function HT.ShowTooltip(owner, l)
  if not (l and l.kind == "thing") then return false end
  if l.thingKind == "ITEM" then
    if NS.State.testHoldings and NS.TestData.ShowSampleTooltip(owner, "i:" .. tostring(l.id)) then return true end
    return NS.Compat.ShowItemTooltip(owner, l.link or ("item:" .. l.id))
  end
  if l.thingKind == "CURRENCY" then return NS.Compat.ShowCurrencyTooltip(owner, l.id) end
  return NS.Compat.ShowTextTooltip(owner, l.name or "Gold", NS.Util.FormatMoney(l.total))
end

-- Right-click actions for one Holdings line, as data (tests/test_holdingstab.lua reads them). A thing
-- line charts the thing; a holder line also offers to forget the character (spec §8.2), never the
-- warband and never the character you are logged in on (its next scan would put it straight back).
-- Never in test mode either: a sample holder can share a real character's key, and Forget acts on the
-- LIVE stores, so a preview screen must not be able to delete real holdings.
function HT.RowActions(line)
  local items = {
    { label = "Show in Timeline", icon = "graph", enabled = NS.Timeline ~= nil,
      fn = function() NS.Browser:ShowTimeline(line.key) end },
  }
  if line.kind == "holder" then
    local h = line.holder
    local forgettable = not NS.State.testHoldings
      and h ~= NS.Constants.WARBAND_HOLDER and h ~= NS.Util.PlayerKey()
    items[#items + 1] = { label = NS.BrowserTable.DangerLabel("Forget this character"), icon = "clear",
      enabled = forgettable,
      fn = function()
        if type(StaticPopup_Show) == "function" then
          StaticPopup_Show("KA0S_LOOTHISTORY_FORGET_HOLDER", h, nil, { holder = h })
        end
      end }
  end
  return items
end

-- ── view ──────────────────────────────────────────────────────────────────────────────────────

HT.expanded, HT.sortKey, HT.sortAsc = {}, "name", true
HT.groupBy, HT.collapsed = "none", {}   -- this tab's own group mode (in its view) and collapsed groups

-- The two color helpers Insights already publishes from modules/AnalyticsFormat.lua (loaded first):
-- one answer for "what color is this quality / class" across both tabs.
local function rgb(c) return c[1], c[2], c[3] end

-- History's sort arrows (modules/BrowserTable.lua), tinted to the same header color. Markup is
-- baked, so the pair is REBUILT on a skin change (HT:Reskin) before the header is laid out again.
local ARROW_ASC, ARROW_DESC
local function buildArrows()
  local r, g, b = NS.SkinColor("list.header.arrow")
  ARROW_ASC  = " " .. NS.IconMarkup("sort-up", "Interface\\Buttons\\Arrow-Up-Up", 0, r, g, b)
  ARROW_DESC = " " .. NS.IconMarkup("sort-down", "Interface\\Buttons\\Arrow-Down-Up", 0, r, g, b)
end
buildArrows()

local function holderLabel(holder)
  if holder == NS.Constants.WARBAND_HOLDER then return NS.Constants.ACCOUNT.holder, NS.SkinRGB("sem.warbandAlt") end
  local e = NS.Holdings:View(holder)
  -- The drawn name: the sample "you" for the player's own key while a simulation runs (LibKa0s#138).
  return NS.LedgerFormat.HolderLabel(holder), NS.Analytics._classColor(e and e.meta and e.meta.classFile)
end

-- Gold counts are copper and read as coins; everything else is a plain count.
local function countText(key, n) if key == "g" then return NS.Util.FormatMoney(n) end return tostring(n) end

local function cellFont(row, col)
  local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  NS.Skin.Font(fs)
  fs:SetJustifyH(col.align); fs:SetWordWrap(false); fs:SetHeight(ROW_H)
  return fs
end

-- What a row colors at build time, and what HT:Reskin repaints on every pooled row (active and
-- free): the stripe, the hover, the container split and the group-header label.
local function paintRowChrome(row)
  row.stripe:SetColorTexture(NS.SkinColor("list.stripe"))
  row.hl:SetColorTexture(NS.SkinColor("list.hover"))
  row.detail:SetTextColor(NS.SkinColor("text.disabled"))
  row.header:SetTextColor(headerRGB())
end

-- One pooled row: History's skin (BrowserTable:BuildRow) -- the same stripe and hover -- and one
-- FontString per column, plus the holder line's container split.
local function makeRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row:SetHeight(ROW_H)
  row.stripe = row:CreateTexture(nil, "BACKGROUND")
  row.stripe:SetAllPoints()
  row.hl = row:CreateTexture(nil, "HIGHLIGHT")
  row.hl:SetAllPoints()
  row.cells = {}
  for _, col in ipairs(HT.COLUMNS) do row.cells[col.key] = cellFont(row, col) end
  row.detail = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  NS.Skin.Font(row.detail)
  row.detail:SetJustifyH("RIGHT"); row.detail:SetWordWrap(false)
  -- A group header's one label: History's (BrowserTable:BuildRow), font, inset and color alike.
  row.header = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  NS.Skin.Font(row.header)
  row.header:SetPoint("LEFT", 4, 0); row.header:Hide()
  paintRowChrome(row)
  -- Left click toggles a thing line or collapses a group header; right click opens the row
  -- actions (HT.RowActions) in the History table's own menu, so the collection has one row-menu
  -- look. A header has no actions.
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(self, button)
    local line = self.line
    if button == "RightButton" then
      if line and line.kind ~= "header" and NS.BrowserTable and NS.BrowserTable.ShowMenu then
        NS.BrowserTable:ShowMenu(self, HT.RowActions(line))
      end
    elseif line and line.kind == "header" then
      HT:ToggleCollapse(line.key)
    elseif self.thingKey then
      HT:Toggle(self.thingKey)
    end
  end)
  row:SetScript("OnEnter", function(self) HT.ShowTooltip(self, self.line) end)
  row:SetScript("OnLeave", function() NS.Compat.HideTooltip() end)
  return row
end

-- Place every cell for this refresh's layout. A dropped column's cell is emptied and hidden. A
-- holder line's container split spans the visible metadata columns (it has none of its own); with
-- none visible it takes the right part of the Name column instead.
local function placeCells(row, layout, holder)
  for _, fs in pairs(row.cells) do fs:ClearAllPoints(); fs:SetText(""); fs:Hide() end
  local metaL, metaR, name
  for _, c in ipairs(layout) do
    local fs = row.cells[c.key]
    local x, w = c.x, c.w
    if c.key == "name" then
      name = c
      if holder then x, w = x + INDENT, math.max(1, w - INDENT) end
    end
    fs:SetPoint("LEFT", row, "LEFT", x, 0); fs:SetWidth(w); fs:Show()
    if META[c.key] then metaL = metaL or c.x; metaR = c.x + c.w end
  end
  row.detail:ClearAllPoints()
  if not holder then row.detail:SetText(""); row.detail:Hide(); return end
  row.detail:Show()
  if metaL then
    row.detail:SetPoint("LEFT", row, "LEFT", metaL, 0); row.detail:SetWidth(metaR - metaL)
  else
    local nameW = math.min(name.w - INDENT, HOLDER_MIN)
    row.cells.name:SetWidth(math.max(1, nameW))
    row.detail:SetPoint("LEFT", row, "LEFT", name.x + INDENT + nameW + GAP, 0)
    row.detail:SetWidth(math.max(1, name.w - INDENT - nameW - GAP))
  end
end

local function setCell(row, key, text, r, g, b)
  local fs = row.cells[key]
  fs:SetText(text or "")
  if r then fs:SetTextColor(r, g, b) else fs:SetTextColor(NS.SkinColor("text.highlight")) end
end

local function bindThing(row, l)
  row.thingKey = l.expandKey or l.key
  setCell(row, "name", (l.expanded and "- " or "+ ") .. l.name, rgb(NS.Analytics._qualityColor(l.quality or 1)))
  setCell(row, "ilvl", l.ilvl and tostring(l.ilvl) or "")
  if l.qualityLabel then
    setCell(row, "quality", l.qualityLabel, rgb(NS.Analytics._qualityColor(l.quality)))
  else
    setCell(row, "quality", "")
  end
  setCell(row, "type", l.itemType); setCell(row, "subtype", l.itemSubType)
  setCell(row, "ah", l.ahUnit and NS.Util.FormatMoney(l.ahUnit) or "")
  setCell(row, "total", countText(l.key, l.total))
  setCell(row, "value", NS.Util.FormatMoney(l.value))
end

-- Indented under its thing; the age goes gray once the oldest scan feeding it is a day old, the
-- point past which the count is a memory of the container rather than a reading of it.
local function bindHolder(row, l, now)
  row.thingKey = nil
  local label, color = holderLabel(l.holder)
  setCell(row, "name", label, rgb(color))
  row.detail:SetText(HT.FormatContainers(l.containers))
  setCell(row, "total", countText(l.key, l.count), NS.SkinColor("text.subtle"))
  local stale = l.scannedAt and (now - l.scannedAt) >= DAY
  setCell(row, "value", HT.FormatAge(l.scannedAt, now), NS.SkinColor(stale and "text.disabled" or "text.subtle"))
end

-- A group header: History's (BrowserTable:BindRow) -- the header-colored chevron (right when
-- collapsed, down when open), "<Prefix>: <Value>" and the "(N)" in text.disabled -- over a row with
-- every cell emptied.
local function bindHeader(row, l)
  row.thingKey = nil
  for _, fs in pairs(row.cells) do fs:SetText(""); fs:Hide() end
  row.detail:SetText(""); row.detail:Hide()
  local r, g, b = headerRGB()
  local arrow = l.collapsed
    and NS.IconMarkup("chevron-right", "Interface\\Buttons\\UI-PlusButton-Up", 0, r, g, b)
    or NS.IconMarkup("chevron-down", "Interface\\Buttons\\UI-MinusButton-Up", 0, r, g, b)
  row.header:SetText(arrow .. "  " .. l.label .. "  " .. NS.SkinEscape("text.disabled") .. "(" .. l.count .. ")|r")
  row.header:Show()
end

-- A header cell: History's header style (GameFontNormalSmall in the header color, a sort arrow on
-- the active column, a tooltip describing the column), sorting on click.
local function makeHeaderCell(header, col)
  local b = CreateFrame("Button", nil, header)
  b:SetHeight(HEADER_H)
  b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  NS.Skin.Font(b.fs)
  b.fs:SetAllPoints(); b.fs:SetJustifyH(col.align); b.fs:SetWordWrap(false)
  b.fs:SetTextColor(headerRGB())
  b:SetScript("OnClick", function() HT:SetSort(col.key) end)
  -- A column header is a BODY element: beside the window, as a row's (AD-92-LH).
  b:SetScript("OnEnter", function(self) NS.Compat.ShowTextTooltip(self, col.label, col.desc) end)
  b:SetScript("OnLeave", function() NS.Compat.HideTooltip() end)
  return b
end

-- Lay the header out over the same columns as the rows, with the arrow on the sorted one.
function HT:LayoutHeader(layout)
  local header = self.header
  for _, b in pairs(header.cells) do b:Hide() end
  self._headerText = {}
  for _, c in ipairs(layout) do
    local b = header.cells[c.key]
    local text = c.col.label
    if c.key == self.sortKey then text = text .. (self.sortAsc and ARROW_ASC or ARROW_DESC) end
    b:ClearAllPoints(); b:SetPoint("LEFT", header, "LEFT", c.x, 0); b:SetWidth(c.w); b:Show()
    b.fs:SetText(text)
    self._headerText[#self._headerText + 1] = text
  end
end

-- Re-clicking the active column flips it; a new column starts descending when numeric, ascending
-- when text (History's rule, BrowserTable:SetSort).
function HT:SetSort(key)
  if not SORT_VAL[key] then return end
  if self.sortKey == key then self.sortAsc = not self.sortAsc
  else self.sortKey, self.sortAsc = key, not NUMERIC[key] end
  self:Refresh()
end

function HT:Attach(pane)
  if self.pane then return end
  self.pane = pane
  -- The column header is its own frame holding exactly one cell per column and nothing else. Its
  -- right edge mirrors the scroll frame's 26 px scrollbar gutter, so the cells sit over the rows.
  local header = CreateFrame("Frame", nil, pane)
  header:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
  header:SetPoint("TOPRIGHT", pane, "TOPRIGHT", -26, 0)
  header:SetHeight(HEADER_H)
  header.cells = {}
  for _, col in ipairs(HT.COLUMNS) do header.cells[col.key] = makeHeaderCell(header, col) end
  self.header = header
  -- The same band the History table's header wears (modules/BrowserTable.lua), list.header.bg.
  NS.Skin.SortHeaderBar(header)

  -- Same scroll skin and anchors as the Insights pane (modules/Analytics.lua), below the header.
  local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, -HEADER_H)
  scroll:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -26, 4)
  self.scroll = scroll
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(1, 1)
  scroll:SetScrollChild(content)
  self.content = content
  scroll:SetScript("OnSizeChanged", function() HT:Refresh() end)
  -- The template's bar is the skin's, under every skin; a recorded frame the library repaints.
  if scroll.ScrollBar then NS.Skin.ScrollBar(scroll.ScrollBar) end
  self.rows = NS.Pool.New()
  self:Refresh()
end

-- Rebuild the visible list off the shared filter. Every row goes back to the pool first and comes
-- out again per line, so a refresh reuses the frames the last one made instead of adding to them.
function HT:Refresh()
  if not self.pane then return end
  local filter = NS.Browser and NS.Browser.CurrentFilter and NS.Browser:CurrentFilter("Holdings") or {}
  local lines = HT.BuildModel(filter, self.expanded, self.sortKey, self.sortAsc, self.groupBy, self.collapsed)
  NS.Pool.ReleaseAll(self.rows)
  local w = math.max(1, (self.scroll.GetWidth and self.scroll:GetWidth()) or 1)
  local layout = HT.ColumnLayout(w)
  self:LayoutHeader(layout)
  local now = time()
  self._rowList = {}
  for i, l in ipairs(lines) do
    local row = NS.Pool.Acquire(self.rows, function() return makeRow(self.content) end)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -(i - 1) * ROW_H)
    row:SetWidth(w)
    row.line = l
    row.stripe:SetShown(l.stripe ~= nil and l.stripe % 2 == 0)
    if l.kind == "header" then
      bindHeader(row, l)
    else
      row.header:Hide()
      placeCells(row, layout, l.kind == "holder")
      if l.kind == "thing" then bindThing(row, l) else bindHolder(row, l, now) end
    end
    self._rowList[i] = row
  end
  self.content:SetSize(w, math.max(1, #lines * ROW_H))
  self._visible = #lines
  if NS.State.debug and NS.Debug then NS.Debug("UI", "holdings: %d line(s), sort=%s", #lines, self.sortKey) end
end

function HT:Toggle(key)
  self.expanded[key] = (not self.expanded[key]) or nil
  self:Refresh()
end

--- Open thing `key`'s row, and under a holder group mode every holder's copy of it (the expand key
--- names the holder there, emitThing), then repaint. Opens only, never closes: B:ShowHolding's
--- press leaves an open row open (#34, D28).
function HT:ExpandThing(key)
  if type(key) ~= "string" then return end
  self.expanded[key] = true
  local _, rows = NS.Holdings:Total(key)
  for _, r in ipairs(rows) do self.expanded[r.holder .. "\001" .. key] = true end
  self:Refresh()
end

-- The Group dropdown's pick while Holdings is the active tab (Browser:SetGroup routes it here). A
-- mode this tab does not offer is stored as None, so History's choice never leaks in.
function HT:SetGroupBy(mode)
  self.groupBy = HT.GroupMode(mode)
  self:Refresh()
end

function HT:ToggleCollapse(key)
  self.collapsed[key] = (not self.collapsed[key]) or nil
  self:Refresh()
end

--- Test seams: how many rows the last Refresh acquired, those rows in line order, and the text
--- each visible header cell was given.
function HT:VisibleRowCount() return self._visible or 0 end
function HT:Rows() return self._rowList or {} end
function HT:HeaderLabels() return self._headerText or {} end

--- HOLDINGS_CHANGED repaints the pane while it is on screen. The Reconciler sends it from Flush,
--- which never runs in combat (spec §5.2), so this handler never lands mid-pull. IsVisible, not
--- IsShown, as Analytics' live handler does: closing the browser with Holdings as the last tab
--- leaves the pane SHOWN inside a hidden window, and every flush (any bag, gold or currency change)
--- would then rebuild the whole model off screen, AH-price lookups and pool churn included.
function HT:Enable()
  if not NS.bus or self.__ev then return end
  self.__ev = NS.NewBusTarget()
  self.__ev:RegisterMessage(NS.MSG.HOLDINGS_CHANGED, function()
    if self.pane and self.pane:IsVisible() then self:Refresh() end
  end)
end

--- The stand-down half (slash-commands-§7): the private bus target goes wholesale.
function HT:Disable()
  if not self.__ev then return end
  self.__ev:UnregisterAllMessages()
  self.__ev:UnregisterAllEvents()
  self.__ev = nil
end

-- The Search box's suggestions on this tab (P9): the names Holdings:Search answers for the typed
-- text under the tab's own filters (quality, type, subtype, character), so every name offered has a
-- row here. Gold is a thing this tab lists, so it is offered too. A pick puts the name in Search.
function HT.Suggest(text)
  local f = NS.Browser:CurrentFilter("Holdings")
  -- Typed text replaces the Open in Loot History id filter (#55), so it never narrows the offer.
  f.text, f.thing = (text or ""):match("^%s*(.-)%s*$"), nil
  local items = {}
  for _, t in ipairs(NS.Holdings:Search(f)) do
    items[#items + 1] = { text = t.name, value = t.key, color = NS.Browser._qualityColorOrNil(t.quality) }
  end
  return NS.Browser._rankSuggestions(items, text, NS.Browser._SUGGEST_MAX)
end

-- This tab's own view fields (P11): its group and sort ride in the Holdings view, so Save, Reset and
-- Clear on this tab reach them (they were outside every view before, which is why the three buttons
-- did nothing here). A stored mode or column this tab does not have (a view migrated from History's,
-- schema v14) reads as None, and as Name in that column's own first-click direction.
local function captureView(v)
  v.groupBy, v.sortKey, v.sortAsc = HT.groupBy, HT.sortKey, HT.sortAsc
end

local function applyView(view)
  HT.groupBy = HT.GroupMode(view.groupBy)
  local key = SORT_VAL[view.sortKey] and view.sortKey or nil
  if not key then
    HT.sortKey, HT.sortAsc = "name", true
  elseif view.sortAsc == nil then
    HT.sortKey, HT.sortAsc = key, not NUMERIC[key]
  else
    HT.sortKey, HT.sortAsc = key, view.sortAsc == true
  end
end

-- ── the skin (LH-04) ──

--- A skin switch: the sort arrows rebuilt, the header cells recolored, every pooled row's chrome
--- repainted on the active AND the free list (a parked row comes back in the new skin), then a
--- refresh while the pane is up rebinds the cells, the chevrons and the counts. A hidden pane
--- refreshes when its tab is next selected.
function HT:Reskin()
  buildArrows()
  if not self.pane then return end
  for _, b in pairs(self.header.cells) do b.fs:SetTextColor(headerRGB()) end
  for _, row in ipairs(self.rows.active) do paintRowChrome(row) end
  for _, row in ipairs(self.rows.free) do paintRowChrome(row) end
  if self.pane:IsVisible() then self:Refresh() end
end

if NS.Skin then NS.Skin.OnLooksChanged(function() HT:Reskin() end) end

NS.Browser:RegisterTab{ name = "Holdings", order = 40,
  suggest = function(text) return HT.Suggest(text) end,
  pick = function(item) NS.Browser.PickName(item) end,
  -- Holdings are current state: no Date, Source, Bound or Zone applies (spec §8.2). Group is live,
  -- over this tab's own modes and its own value (P6; see HT.GROUPS).
  filters = { search = true, quality = true, type = true, subtype = true, char = true, group = true, export = true },
  groups = HT.GROUPS,
  group = function() return HT.groupBy end,
  setGroup = function(mode) HT:SetGroupBy(mode) end,
  stock = { sortKey = "name", sortAsc = true },
  captureView = captureView,
  applyView = applyView,
  charSource = "holders",
  build = function(pane) HT:Attach(pane) end,
  refresh = function() HT:Refresh() end,
  -- What the pane lists, every group and thing open, as one row per thing or one per thing and
  -- holder, in every format (LibKa0s#122).
  export = function(title)
    return NS.Export:Open({ title = title, datasets = {
      { key = "currentView", label = "Current View", get = function() return HT:CurrentExport(false) end },
      { key = "byHolder", label = "Current View, per character", get = function() return HT:CurrentExport(true) end },
    } })
  end }
