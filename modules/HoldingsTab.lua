local _, NS = ...
NS.HoldingsTab = NS.HoldingsTab or {}
local HT = NS.HoldingsTab

-- The Holdings tab (timeline-ledger spec §8.2; LH-56 laid it out around who holds how many, and
-- where): one line per thing with its per-location counts and total; expanding a thing shows each
-- holder with the same location columns and how stale the oldest contributing scan is.
-- BuildModel is pure and carries all the logic; the view is a pooled list of fixed-height rows.
--
-- It reads the browser's shared filter like the other tabs, but only the fields NS.Holdings:Search
-- understands (text, quality, itemType, itemSubType, char). Date / Source / Bound / Zone describe a
-- loot EVENT, not something held, so they are ignored here and grayed while this tab is active
-- (spec §8.0, docs/browser.md). The Group dropdown is live here over its own modes (HT.GROUPS).

-- The location columns (LH-56, owner ruling: one column per location). One per C.Container key, in
-- the order the issue's mockup reads them; the warband bank's tabs only where the warband bank is a
-- feature (C.FEATURE.warbandBank, clients-§4): on WoW Forever no holder has them. The stored split
-- has no Keyring or Reagent bank of its own: the scan folds the Keyring (Forever) and the reagent
-- bag (Retail) into Bags (C.BAG_IDS), so they count there.
local CONT = NS.Constants.Container
local LOCATIONS = { CONT.BAGS, CONT.BANK, CONT.MAIL, CONT.AUCTIONS, CONT.EQUIPPED }
if NS.Constants.FEATURE.warbandBank then table.insert(LOCATIONS, 3, CONT.TABS) end
HT.LOCATIONS = LOCATIONS
local ROW_H, INDENT, HEADER_H = 18, 16, 20
local PAD, GAP, NAME_MIN = 4, 8, 160
local DAY = 86400
local DASH = "\226\128\147"   -- an en dash: a thing held, but none of it in this location

-- THE SKIN (LH-04). Every color here is a token read where the literal stood: the header, the sort
-- arrows, the group-header row and its chevron list.header.text (History's header gold, LH-03), the
-- rows' stripe and hover list.stripe / list.hover, a cell's default text.highlight (the white it
-- always drew), a holder's counts and fresh age text.subtle and a stale age text.disabled, an empty
-- location's dash text.disabled, the Warband's label sem.warbandAlt (a lighter blue than the
-- Timeline's sem.warband, kept apart), the group count text.disabled, the quality and class colors
-- through Insights' helpers. HT:Reskin (the end of this file) repaints what is colored at build time.
local function headerRGB() return NS.SkinColor("list.header.text") end

-- Column model (LH-56, LootHistory#56, owner ruling option B): the tab is about who holds how many
-- and where. Name flexes; then iLvl (only while a shown thing is gear), one column per location
-- (only the locations someone holds for the shown things), Total, Value and Last seen. Quality,
-- Type and SubType left the table (the filters and the group modes still reach them, and the export
-- keeps them); the AH price moved to an item row's tooltip. `cond` marks a column that shows only
-- when the listed things need it (HT.PresentColumns). `drop` orders the columns a narrow pane
-- gives up: the highest goes first, so iLvl, Last seen and Value go before the rarest location,
-- and Name and Total (no `drop`) always stay.
local LOCATION_COL = {
  [CONT.BAGS]     = { label = "Bags", width = 48, drop = 1, desc = "How many are in the holder's bags (the Keyring and reagent bag included)." },
  [CONT.BANK]     = { label = "Bank", width = 48, drop = 2, desc = "How many are in the holder's bank." },
  [CONT.TABS]     = { label = "Warband bank", width = 86, drop = 3, desc = "How many are in the warband bank." },
  [CONT.MAIL]     = { label = "Mail", width = 44, drop = 5, desc = "How many wait in the holder's mailbox." },
  [CONT.AUCTIONS] = { label = "Auctions", width = 60, drop = 6, desc = "How many the holder has posted on the auction house." },
  [CONT.EQUIPPED] = { label = "Equipped", width = 60, drop = 4, desc = "How many the holder wears." },
}

HT.COLUMNS = {
  { key = "name", label = "Name", flex = true, align = "LEFT",
    desc = "Item, currency or gold, then each holder. Hover an item for its tooltip and AH price; click to list who holds it." },
  { key = "ilvl", label = "iLvl", width = 34, align = "RIGHT", drop = 10, cond = true,
    desc = "Item level (equippable gear only)." },
}
for _, c in ipairs(LOCATIONS) do
  local spec = LOCATION_COL[c]
  HT.COLUMNS[#HT.COLUMNS + 1] = { key = c, label = spec.label, width = spec.width, align = "RIGHT",
    drop = spec.drop, cond = true, location = true, desc = spec.desc }
end
HT.COLUMNS[#HT.COLUMNS + 1] = { key = "total", label = "Total", width = 110, align = "RIGHT",
  desc = "How many are held across the shown characters; a holder line shows that holder's count." }
HT.COLUMNS[#HT.COLUMNS + 1] = { key = "value", label = "Value", width = 130, align = "RIGHT", drop = 7,
  desc = "What the stack is worth (the higher of its AH and vendor price); a holder line shows that holder's share." }
HT.COLUMNS[#HT.COLUMNS + 1] = { key = "seen", label = "Last seen", width = 64, align = "RIGHT", drop = 8,
  desc = "How long ago the holder's oldest scan feeding this count was taken. Gray once it is a day old." }

-- ── pure ──────────────────────────────────────────────────────────────────────────────────────

function HT.FormatAge(scannedAt, now)
  if not scannedAt then return "never" end
  local s = (now or time()) - scannedAt
  if s < 60 then return "now" end
  if s < 3600 then return math.floor(s / 60) .. " m" end
  if s < DAY then return math.floor(s / 3600) .. " h" end
  return math.floor(s / DAY) .. " d"
end

-- The per-location sum of every holder's split: an item row's location cells. Nil for a thing with
-- no split (gold, a currency), so its location cells read blank rather than dashed.
local function sumContainers(holders)
  local sum
  for _, h in ipairs(holders or {}) do
    if h.containers then
      sum = sum or {}
      for c, n in pairs(h.containers) do sum[c] = (sum[c] or 0) + n end
    end
  end
  return sum
end

--- The conditional columns the listed things need, as a set of keys: `ilvl` when any thing is gear,
--- and each location some holder holds any of. `lines` is BuildModel's answer; collapsed groups
--- count too (BuildModel adds their things' needs), so folding a group never reflows the table.
function HT.PresentColumns(lines)
  return lines and lines.present or {}
end

-- The shown columns' fixed width total, their count, and the droppable one to go first (highest
-- `drop`, nil when none is left).
local function measureColumns(hidden)
  local fixed, n, top = 0, 0, nil
  for _, c in ipairs(HT.COLUMNS) do
    if not hidden[c.key] then
      n = n + 1
      if not c.flex then fixed = fixed + c.width end
      if c.drop and (not top or c.drop > top.drop) then top = c end
    end
  end
  return fixed, n, top
end

-- The shown columns placed left to right, the flex column `nameW` px wide (at least 1).
local function placeColumns(hidden, nameW)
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

-- The visible columns for a row `width` px wide, left to right, as { key, x, w, col }. A `cond`
-- column shows only when `present` names it (nil = every column, the suites' full set). Then the
-- droppable columns go (highest `drop` first) until Name keeps NAME_MIN.
function HT.ColumnLayout(width, present)
  local hidden = {}
  for _, c in ipairs(HT.COLUMNS) do
    if c.cond and present and not present[c.key] then hidden[c.key] = true end
  end
  while true do
    local fixed, n, top = measureColumns(hidden)
    local nameW = (width or 0) - 2 * PAD - fixed - (n - 1) * GAP
    if nameW >= NAME_MIN or not top then return placeColumns(hidden, nameW) end
    hidden[top.key] = true
  end
end

-- An item's metadata and worth, in copper. The AH price is History's: the picked unit price over
-- every configured source (NS.AuctionPrice:Pick over GatherAll). Value is priced the way a loot
-- record is (NS.Util.RecordValue: the higher of that and the vendor price) times the held count,
-- from a record-shaped table built off the live sources, since a held stack has no stored capture.
-- Gold is its own value; a currency has none. Every thing also gets its per-location sum
-- (`containers`, nil without a split) and the oldest scan feeding any holder's count (`scannedAt`,
-- the Last seen sort key).
local function oldestScan(holders)
  local oldest
  for _, h in ipairs(holders or {}) do
    if h.scannedAt and (not oldest or h.scannedAt < oldest) then oldest = h.scannedAt end
  end
  return oldest
end

local function enrich(t)
  t.qualityLabel = t.quality ~= nil and NS.Item.QualityLabel(t.quality) or nil
  t.containers, t.scannedAt = sumContainers(t.holders), oldestScan(t.holders)
  if t.kind == "GOLD" then t.value = t.total; return end
  if t.kind ~= "ITEM" then t.value = 0; return end
  local ilvl, vendor, ah
  if NS.State.testHoldings then
    -- Test mode's sample (test-sim 2026-12-14 TS-1): its ids are made up, so its figures are its own.
    ilvl, vendor, ah = NS.TestData.Worth(t.id)
  else
    local ref = t.link or ("item:" .. t.id)
    ah = NS.AuctionPrice and NS.AuctionPrice:GatherAll(ref, t.id) or nil
    ilvl, vendor = NS.Compat.GearItemLevel(ref), NS.Compat.GetItemSellPrice(ref)
  end
  t.ahUnit = ah and (NS.AuctionPrice:Pick(ah)) or nil
  t.ilvl = ilvl
  local unit = NS.Util.RecordValue({ auctionPrice = ah, vendorPrice = vendor })
  t.value = (unit or 0) * t.total
end

-- Sort keys per column. Numeric columns start descending on a first click, text ones ascending,
-- as History's headers do; ties fall back to the name so the order is stable.
-- A location column sorts by the thing's count there; Last seen by its oldest scan, so the first
-- (descending) click puts the freshest counts on top.
local SORT_VAL = {
  name  = function(t) return t.name:lower() end,
  ilvl  = function(t) return t.ilvl or 0 end,
  total = function(t) return t.total end,
  value = function(t) return t.value end,
  seen  = function(t) return t.scannedAt or 0 end,
}
local NUMERIC = { ilvl = true, total = true, value = true, seen = true }
for _, c in ipairs(LOCATIONS) do
  SORT_VAL[c] = function(t) return t.containers and t.containers[c] or 0 end
  NUMERIC[c] = true
end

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
  share.containers, share.scannedAt = h.containers, h.scannedAt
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
-- copies closed, and the thing line is that holder's share, so it shows that holder's Last seen
-- (`seenAt`); elsewhere a thing line spans holders and leaves Last seen to its holder lines. A
-- holder line's Value is the thing's value scaled to that holder's count.
local function emitThing(lines, t, expanded, stripe)
  local expandKey = t.holder and (t.holder .. "\001" .. t.key) or t.key
  local open = expanded and expanded[expandKey] or false
  lines[#lines + 1] = { kind = "thing", key = t.key, name = t.name, quality = t.quality,
    total = t.total, value = t.value, expanded = open, thingKind = t.kind, id = t.id, link = t.link,
    ilvl = t.ilvl, qualityLabel = t.qualityLabel, itemType = t.itemType, itemSubType = t.itemSubType,
    ahUnit = t.ahUnit, stripe = stripe, holder = t.holder, expandKey = expandKey,
    containers = t.containers, seenAt = t.holder and t.scannedAt or nil }
  if open then
    for _, h in ipairs(t.holders) do
      lines[#lines + 1] = { kind = "holder", key = t.key, holder = h.holder, count = h.count,
        containers = h.containers, scannedAt = h.scannedAt, stripe = stripe, thingKind = t.kind,
        value = (t.total ~= 0) and (t.value * h.count / t.total) or 0 }
    end
  end
end

-- What the conditional columns need over every listed thing (HT.PresentColumns): iLvl for gear,
-- and each location some holder holds any of.
local function presentOf(things)
  local present = {}
  for _, t in ipairs(things) do
    if t.ilvl then present.ilvl = true end
    for c, n in pairs(t.containers or {}) do
      if n ~= 0 and SORT_VAL[c] then present[c] = true end
    end
  end
  return present
end

-- `sortAsc` nil means the column's own first-click direction. Each thing line carries its stripe
-- index (one per THING, counted down the whole list rather than restarting per group); its holder
-- lines repeat it, so an expanded thing reads as one band. A group header carries none. With a
-- group mode the sort holds within each group, and a collapsed group (`collapsed[header key]`)
-- emits only its header, still counting its things. `lines.present` is the conditional column set
-- (HT.PresentColumns), taken over every thing found, collapsed or not.
function HT.BuildModel(filter, expanded, sortKey, sortAsc, groupBy, collapsed)
  local things = NS.Holdings:Search(filter or {})
  for _, t in ipairs(things) do enrich(t) end
  local key = SORT_VAL[sortKey or "name"] and (sortKey or "name") or "name"
  if sortAsc == nil then sortAsc = not NUMERIC[key] end
  local cmp = sorter(key, sortAsc)
  local lines, stripe = { present = presentOf(things) }, 0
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

-- A location's count for an export row: the count, 0 for an item none of which is there, blank for
-- a thing with no split (gold, a currency).
local function exportLocation(containers, c)
  if not containers then return "" end
  return tostring(containers[c] or 0)
end

--- The Holdings view as a LibKa0s-Export-1.0 table: the lines HT.BuildModel answers for the filter,
--- sort and group, with every group and every thing open (a collapsed group is exported too). One
--- row per thing; `perHolder` one row per thing x holder. It keeps a FULL FLAT FORM whatever the
--- pane shows (LH-56): Quality, Type, SubType and AH price, and every location this client has as
--- its own column, held or not. A thing row's locations are its sums; a holder row's are that
--- holder's, beside Holder, Count and Scanned. A Group column leads only when the view is grouped.
--- Money is plain, its raw copper beside it.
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
  local function addLocations()
    for _, c in ipairs(LOCATIONS) do
      add({ key = c, label = LOCATION_COL[c].label, align = "RIGHT",
        export = function(r) return exportLocation((r.h or r.t).containers, c) end })
    end
  end
  add({ key = "name", label = "Name", export = function(r) return r.t.name end })
  add({ key = "ilvl", label = "iLvl", align = "RIGHT", export = function(r) return r.t.ilvl end })
  add({ key = "quality", label = "Quality", export = function(r) return r.t.qualityLabel end })
  add({ key = "type", label = "Type", export = function(r) return r.t.itemType end })
  add({ key = "subtype", label = "SubType", export = function(r) return r.t.itemSubType end })
  add({ key = "ah", label = "AH price", align = "RIGHT", export = function(r) return exportMoney(r.t.ahUnit) end,
    raw = function(r) return round(r.t.ahUnit) end })
  if not perHolder then addLocations() end
  add({ key = "total", label = "Total", align = "RIGHT", export = function(r) return exportCount(r.t.key, r.t.total) end,
    raw = function(r) return r.t.total end })
  add({ key = "value", label = "Value", align = "RIGHT", export = function(r) return exportMoney(r.t.value) end,
    raw = function(r) return round(r.t.value) end })
  if perHolder then
    add({ key = "holder", label = "Holder", export = function(r) return exportHolder(r.h.holder) end })
    addLocations()
    add({ key = "count", label = "Count", align = "RIGHT", export = function(r) return exportCount(r.t.key, r.h.count) end,
      raw = function(r) return r.h.count end })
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
-- active store a sample item shows the sample tooltip (test-sim TS-1): its id is made up. An item's
-- tooltip ends with its AH price per unit (LH-56: the column left the table), when there is one.
local function appendAH(l)
  if l.ahUnit then NS.Compat.AppendTooltipLine("AH price", NS.Util.FormatMoney(l.ahUnit)) end
  return true
end

function HT.ShowTooltip(owner, l)
  if not (l and l.kind == "thing") then return false end
  if l.thingKind == "ITEM" then
    if NS.State.testHoldings and NS.TestData.ShowSampleTooltip(owner, "i:" .. tostring(l.id)) then return appendAH(l) end
    return NS.Compat.ShowItemTooltip(owner, l.link or ("item:" .. l.id)) and appendAH(l)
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
-- free): the stripe, the hover and the group-header label.
local function paintRowChrome(row)
  row.stripe:SetColorTexture(NS.SkinColor("list.stripe"))
  row.hl:SetColorTexture(NS.SkinColor("list.hover"))
  row.header:SetTextColor(headerRGB())
end

-- One pooled row: History's skin (BrowserTable:BuildRow) -- the same stripe and hover -- and one
-- FontString per column.
local function makeRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row:SetHeight(ROW_H)
  row.stripe = row:CreateTexture(nil, "BACKGROUND")
  row.stripe:SetAllPoints()
  row.hl = row:CreateTexture(nil, "HIGHLIGHT")
  row.hl:SetAllPoints()
  row.cells = {}
  for _, col in ipairs(HT.COLUMNS) do row.cells[col.key] = cellFont(row, col) end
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

-- Place every cell for this refresh's layout. A dropped column's cell is emptied and hidden; a
-- holder line's name is indented under its thing.
local function placeCells(row, layout, holder)
  for _, fs in pairs(row.cells) do fs:ClearAllPoints(); fs:SetText(""); fs:Hide() end
  for _, c in ipairs(layout) do
    local fs = row.cells[c.key]
    local x, w = c.x, c.w
    if c.key == "name" and holder then x, w = x + INDENT, math.max(1, w - INDENT) end
    fs:SetPoint("LEFT", row, "LEFT", x, 0); fs:SetWidth(w); fs:Show()
  end
end

local function setCell(row, key, text, r, g, b)
  local fs = row.cells[key]
  fs:SetText(text or "")
  if r then fs:SetTextColor(r, g, b) else fs:SetTextColor(NS.SkinColor("text.highlight")) end
end

-- One cell per location: the count there, a dim dash where the thing is held but none of it is
-- there, blank for a thing with no split (gold, a currency). `token` colors a count (nil = the
-- cell default).
local function setLocations(row, containers, token)
  for _, c in ipairs(LOCATIONS) do
    local n = containers and containers[c]
    if not containers then setCell(row, c, "")
    elseif n and n ~= 0 then
      if token then setCell(row, c, tostring(n), NS.SkinColor(token)) else setCell(row, c, tostring(n)) end
    else setCell(row, c, DASH, NS.SkinColor("text.disabled")) end
  end
end

-- The age goes gray once the oldest scan feeding it is a day old, the point past which the count is
-- a memory of the container rather than a reading of it.
local function setSeen(row, scannedAt, now)
  local stale = scannedAt and (now - scannedAt) >= DAY
  setCell(row, "seen", HT.FormatAge(scannedAt, now), NS.SkinColor(stale and "text.disabled" or "text.subtle"))
end

local function bindThing(row, l, now)
  row.thingKey = l.expandKey or l.key
  setCell(row, "name", (l.expanded and "- " or "+ ") .. l.name, rgb(NS.Analytics._qualityColor(l.quality or 1)))
  setCell(row, "ilvl", l.ilvl and tostring(l.ilvl) or "")
  setLocations(row, l.containers)
  setCell(row, "total", countText(l.key, l.total))
  setCell(row, "value", NS.Util.FormatMoney(l.value))
  if l.seenAt then setSeen(row, l.seenAt, now) else setCell(row, "seen", "") end
end

-- Indented under its thing, class-colored, with that holder's own locations, count, value share and
-- Last seen.
local function bindHolder(row, l, now)
  row.thingKey = nil
  local label, color = holderLabel(l.holder)
  setCell(row, "name", label, rgb(color))
  setCell(row, "ilvl", "")
  setLocations(row, l.containers, "text.subtle")
  setCell(row, "total", countText(l.key, l.count), NS.SkinColor("text.subtle"))
  setCell(row, "value", NS.Util.FormatMoney(l.value or 0), NS.SkinColor("text.subtle"))
  setSeen(row, l.scannedAt, now)
end

-- A group header: History's (BrowserTable:BindRow) -- the header-colored chevron (right when
-- collapsed, down when open), "<Prefix>: <Value>" and the "(N)" in text.disabled -- over a row with
-- every cell emptied.
local function bindHeader(row, l)
  row.thingKey = nil
  for _, fs in pairs(row.cells) do fs:SetText(""); fs:Hide() end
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
  -- A scroll binds the slice it brings into view (HT:BindSlice); the template's own handler runs first.
  scroll:HookScript("OnVerticalScroll", function() HT:BindSlice() end)
  -- The template's bar is the skin's, under every skin; a recorded frame the library repaints.
  if scroll.ScrollBar then NS.Skin.ScrollBar(scroll.ScrollBar) end
  self.rows = NS.Pool.New()
  self:Refresh()
end

-- Rebuild the list off the shared filter: the model, the columns and the content's height for every
-- line, and then rows for the lines in view alone (HT:BindSlice).
function HT:Refresh()
  if not self.pane then return end
  local filter = NS.Browser and NS.Browser.CurrentFilter and NS.Browser:CurrentFilter("Holdings") or {}
  local lines = HT.BuildModel(filter, self.expanded, self.sortKey, self.sortAsc, self.groupBy, self.collapsed)
  local w = math.max(1, (self.scroll.GetWidth and self.scroll:GetWidth()) or 1)
  local layout = HT.ColumnLayout(w, HT.PresentColumns(lines))
  self:LayoutHeader(layout)
  self._lines, self._layout, self._w, self._now = lines, layout, w, time()
  self.content:SetSize(w, math.max(1, #lines * ROW_H))
  self._visible = #lines
  self:BindSlice(true)
  NS.Browser.TracePage("holdings", "holdings: %d line(s), sort=%s", #lines, self.sortKey)   -- change-gated (DC-12)
end

-- ── Rows for the lines in view (PL-R-LootHistory, the audit's VIRT 11) ────────────────────────
-- The content stays as tall as every line, so the scroll bar and the wheel move as they did, but a
-- row is bound only for the lines the scroll frame shows, SLICE_PAD lines either side; a scroll that
-- brings another slice into view rebinds through the same pool. Before the client has laid the frame
-- out (no height yet), the first SLICE_FALLBACK lines are bound, more than a window ever shows.
HT.SLICE_PAD, HT.SLICE_FALLBACK = 4, 60

--- The first and last line indices to bind for `n` lines.
function HT:SliceRange(n)
  local h = self.scroll.GetHeight and self.scroll:GetHeight()
  if type(h) ~= "number" or h <= 0 then h = HT.SLICE_FALLBACK * ROW_H end
  local off = self.scroll.GetVerticalScroll and self.scroll:GetVerticalScroll()
  if type(off) ~= "number" or off < 0 then off = 0 end
  local first = math.max(1, math.floor(off / ROW_H) + 1 - HT.SLICE_PAD)
  local last = math.min(n, math.floor(off / ROW_H) + math.ceil(h / ROW_H) + HT.SLICE_PAD)
  return first, last
end

--- Bind rows for the slice in view; nothing when the slice is the one bound (unless `force`). Every
--- row goes back to the pool first and comes out again per line, so a rebind makes no new frame.
function HT:BindSlice(force)
  local lines = self._lines
  if not lines then return end
  local first, last = self:SliceRange(#lines)
  if not force and self._sliceFirst == first and self._sliceLast == last then return end
  self._sliceFirst, self._sliceLast = first, last
  NS.Pool.ReleaseAll(self.rows)
  local w, layout, now = self._w, self._layout, self._now
  self._rowList = {}
  for i = first, last do
    local l = lines[i]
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
      if l.kind == "thing" then bindThing(row, l, now) else bindHolder(row, l, now) end
    end
    self._rowList[i] = row
  end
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

--- Test seams: how many lines the last Refresh listed, the rows bound for them keyed by line index
--- (the slice in view, from its first line), and the text each visible header cell was given.
function HT:VisibleRowCount() return self._visible or 0 end
function HT:BoundSlice() return self._sliceFirst, self._sliceLast end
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

NS.Browser:RegisterTab{ name = "Holdings", label = NS.L["Holdings"], parent = "LootGroup", order = 30,
  suggest = function(text) return HT.Suggest(text) end,
  pick = function(item) NS.Browser.PickName(item) end,
  -- Holdings are current state: no Date, Source, Bound or Zone applies (spec §8.2). Group is live,
  -- over this tab's own modes and its own value (P6; see HT.GROUPS).
  filters = { search = true, quality = true, type = true, subtype = true, char = true, group = true, export = true },
  groups = HT.GROUPS,
  group = function() return HT.groupBy end,
  setGroup = function(mode) HT:SetGroupBy(mode) end,
  stock = { sortKey = "name", sortAsc = true },
  -- Holdings opens, clears and resets on Character: All (R9-LH1, the owner's ruling of 2026-12-16):
  -- what the warband holds, not one character's share. Session-only, never part of a saved view.
  scope = "all",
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
