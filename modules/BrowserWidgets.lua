local _, NS = ...
NS.Browser = NS.Browser or {}
local B = NS.Browser

-- The filter bar's DROPDOWN-OPTION KIT, split out of modules/Browser.lua (which had passed its
-- 1400-line re-check; review 2026-10-07 F-002, LH-R-02). The dropdown widget itself is the library's
-- (core/WidgetsSetup.lua) and the bar's construction is modules/BrowserFilterBar.lua; what lives
-- here is everything that turns the current dataset into a dropdown's option list: the quality
-- tint, the Bound labels and order, `dataset`, `withAll` and the seven builders. None of it reads
-- browser state, so it loads directly ABOVE modules/Browser.lua, which binds these as file-scope
-- locals at load; modules/BrowserFilterBar.lua binds them from NS.Browser the same way.

-- Item-quality color as an {r, g, b} triple for tinting dropdown items, or nil if unavailable: the
-- skin's q.* override where it sets one, else the client's color (NS.QualityColor, core/SkinSetup.lua).
local function qualityColor(q)
  local r, g, b = NS.QualityColor(q)
  if r then return { r, g, b } end
  return nil
end

-- Binding-state filter labels + fixed display order. "NONE" matches unbound records (r.bound == nil);
-- the other tokens match their bound state. Labels mirror the Bound column's tooltip legend
-- (BrowserTable BOUND_LEGEND). Data-driven like the other value filters (see boundOptions): only the
-- states actually present in the dataset are offered, kept in this logical order (not data order).
local BOUND_LABEL = {
  NONE = "Not Bound", BOE = "Bind on Equip", BOP = "Bind on Pickup",
  WARBAND = NS.Constants.ACCOUNT.bound, WARBAND_UE = NS.Constants.ACCOUNT.boundUE,   -- per client (R2)
}
local BOUND_ORDER = { "NONE", "BOE", "BOP", "WARBAND", "WARBAND_UE" }
B._boundLabel, B._boundOrder = BOUND_LABEL, BOUND_ORDER   -- the filter bar measures every label

-- The dataset the filter bar reflects: the table's current records (test data in test mode,
-- otherwise the live history) so dropdown options + the footer match what the table shows.
local function dataset()
  if NS.BrowserTable and NS.BrowserTable.CurrentRecords then
    return NS.BrowserTable:CurrentRecords()
  end
  return NS.Database:History()
end

-- ── The distinct values (PL-R-LootHistory, the audit's CACHE 4) ──────────────────────────────
-- The seven builders below each walked the whole dataset, on every tab switch and every loot burst.
-- One walk now notes each field's distinct values, in first-seen order (the order the builders saw
-- them in, so their lists come out as before), and each holder's first row (its class is read from
-- it at build time, as before). Appended rows are read on as they come; a write that changes rows
-- already there (Database baseRev) or another dataset (test mode, a simulation) starts it again.
-- Gold rows' values are noted apart (#60): History and Insights: History show no gold, so their lists
-- leave out what only a gold row carries, and Holdings, which lists gold, reads both halves.
local FIELDS = { "source", "holder", "itemType", "itemSubType", "zone", "quality", "bound" }
local distinctState = { n = 0, scanned = 0 }

local function newValues()
  local d = { seen = {}, lists = {}, firstRow = {} }
  for _, f in ipairs(FIELDS) do d.seen[f], d.lists[f] = {}, {} end
  return d
end

-- The other dataset's values, parked as the History list is (BrowserTable's swapParked): test mode's
-- end finds the live history's values it left, read on from where they stopped.
local parkedDistinct

local function resetDistinct(ds, base)
  local back = parkedDistinct
  if distinctState.ds and distinctState.ds ~= ds then parkedDistinct = distinctState end
  if back and back.ds == ds and back.base == base and back.n <= #ds then
    back.scanned = distinctState.scanned
    distinctState = back
    return
  end
  local d = { ds = ds, base = base, n = 0, goldRows = 0, scanned = distinctState.scanned,
              loot = newValues(), gold = newValues() }
  distinctState = d
end

local function note(d, f, v)
  local seen = d.seen[f]
  if seen[v] then return false end
  seen[v] = true
  local l = d.lists[f]
  l[#l + 1] = v
  return true
end

local function noteRow(state, r)
  local d = state.loot
  if r.kind == "GOLD" then d, state.goldRows = state.gold, state.goldRows + 1 end
  if r.source then note(d, "source", r.source) end
  local c = r.holder or r.char
  if c and note(d, "holder", c) then d.firstRow[c] = r end
  local ty, st = r.itemType, r.itemSubType
  if ty and ty ~= "" then note(d, "itemType", ty) end
  if st and st ~= "" then note(d, "itemSubType", st) end
  note(d, "zone", r.zone or "")
  if r.quality ~= nil then note(d, "quality", r.quality) end
  note(d, "bound", r.bound or "NONE")
end

-- The distinct values, read on from where the last call stopped: up to `rows` more rows (all of them
-- by default). Answers the state.
local function distinct(rows)
  local ds = dataset() or {}
  local _, base = NS.Database:Rev()
  local d = distinctState
  if d.ds ~= ds or d.base ~= base or d.n > #ds then resetDistinct(ds, base); d = distinctState end
  local last = rows and math.min(#ds, d.n + rows) or #ds
  for i = d.n + 1, last do noteRow(d, ds[i]) end
  d.scanned = d.scanned + math.max(0, last - d.n)
  d.n = math.max(d.n, last)
  return d
end

--- Read up to `rows` more rows into the distinct values (the idle warm-up's slice); answers whether
--- the whole dataset is read.
function B._warmDistinct(rows)
  local d = distinct(rows or 0)
  return d.n >= #(dataset() or {})
end

--- Rows the distinct values have read since load (tests/test_browser_perf.lua).
function B._distinctRowsRead() return distinctState.scanned end

--- How many of the dataset's rows are gold: what the footer's total leaves out.
function B._goldRows() return distinct().goldRows end

-- One field's distinct values as the active tab shows them: without the gold rows' own on a tab whose
-- spec says `noGold` (History, Insights: History).
local function values(field)
  local d, spec = distinct(), B._tabSpec(B:ActiveTab())
  local loot, gold = d.loot, d.gold
  if (spec and spec.noGold) or #gold.lists[field] == 0 then return loot.lists[field] end
  local out = {}
  for i, v in ipairs(loot.lists[field]) do out[i] = v end
  for _, v in ipairs(gold.lists[field]) do
    if not loot.seen[field][v] then out[#out + 1] = v end
  end
  return out
end

-- Sort distinct options by label and prefix the "All" sentinel (kept first regardless of sort).
--
-- `sortText` is an optional per-item sort key, and exactly one caller needs it: the Character rows
-- fold a class icon into their LABEL as inline markup, because LibKa0s-Widgets-1.0 has no `icon`
-- field on an option and measures markup in a label instead. Sorting those on the label would order
-- the menu by texture path rather than by character name.
local function withAll(allLabel, items, sortText)
  local keyOf = sortText or function(o) return o.label end
  table.sort(items, function(a, b) return keyOf(a) < keyOf(b) end)
  table.insert(items, 1, { value = "all", label = allLabel })
  return items
end

-- Distinct { value, label } option lists from the current dataset, each prefixed with "All".
local function sourceOptions()
  local items = {}
  for i, s in ipairs(values("source")) do
    items[i] = { value = s, label = (NS.Constants.SourceLabel[s] or s) }
  end
  return withAll("Source: All", items)
end
-- The class icon as inline markup, "" with no class (or before BrowserTable has loaded).
local function classIcon(cf)
  local BT = NS.BrowserTable
  if not (cf and BT and BT.ClassIconMarkup) then return "" end
  return BT:ClassIconMarkup(cf) or ""
end

-- The class color as an {r, g, b} triple, nil with no class or an unknown one.
local function classColor(cf)
  local r, g, b = NS.Compat.ClassColor(cf)
  if not r then return nil end
  return { r, g, b }
end

-- One Character option for holder `h` of class `cf` (nil for the Warband or an unclassed row).
-- The class icon is FOLDED INTO THE LABEL, not carried in a field of its own. The widget is
-- LibKa0s-Widgets-1.0's and it has no `icon` seam -- deliberately: inline |T...|t / |A...|a markup
-- in a label is measured by its menuWidth (a class icon plus a Name-Realm is the example in its own
-- comment), so a label is the supported way to put art on a row. The class color still rides in
-- `color`, matching the Character column.
-- `tooltip` is the widget's per-row renderer (fn(rowFrame, opt)): a menu caps its width at 320 px,
-- so a long name can be cut off on its row, and then the hover names it whole (owner ruling F2).
-- An entry drawn whole shows nothing. The library places a tooltip the row owns beside its menu.
local function charEntryTip(row, opt)
  if not NS.Util.IsCutOff(row and row.fs) then return end
  NS.Compat.ShowTextTooltip(row, NS.LedgerFormat.HolderLabel(opt.value))
end

local function charItem(h, cf)
  local icon, name = classIcon(cf), NS.LedgerFormat.HolderLabel(h)
  return { value = h, label = (icon ~= "" and (icon .. " " .. name) or name), color = classColor(cf),
           tooltip = charEntryTip }
end

-- The class of a history row's holder, through the same seam the Character column reads.
local function rowHolderClass(r)
  local BT = NS.BrowserTable
  return BT and BT.HolderClassFile and BT:HolderClassFile(r)
end

-- Keyed by each row's HOLDER (the Character column's value, timeline-ledger Phase 7): a legacy
-- row's holder is its char, and the Warband half of a holder move lists the Warband, under the name
-- a player reads and with no class art (BrowserTable:HolderClassFile, which the column reads too).
local function historyCharItems()
  local d, items = distinct(), {}
  for i, c in ipairs(values("holder")) do
    items[i] = charItem(c, rowHolderClass(d.loot.firstRow[c] or d.gold.firstRow[c]))
  end
  return items
end

-- The Character list for a tab whose rows are HOLDERS rather than history rows (Timeline, Holdings):
-- every holder the ledger knows, and the warband under the name a player reads, "Warband".
local function holderCharItems()
  local items = {}
  local H = NS.Holdings
  for _, h in ipairs(H and H:Holders() or {}) do
    local e = H:View(h)
    items[#items + 1] = charItem(h, e and e.meta and e.meta.classFile)
  end
  return items
end

-- The Character list for the Farm tab (#39, farm spec §7.5): every character with a saved session in
-- the farm store the session lists read (NS.Farm:Characters, the test sample in test mode), each with
-- the class of its latest session.
local function farmCharItems()
  local items = {}
  for _, c in ipairs(NS.Farm and NS.Farm:Characters() or {}) do items[#items + 1] = charItem(c.key, c.classFile) end
  return items
end

-- The Timeline's list: the holders, with "Account" (everyone's total) put in by charOptions. WoW Forever's own
-- account holder reads "Account" too and holds no gold, so there the total stands for it: it counts what that
-- holder has.
local function timelineCharItems()
  local items = {}
  for _, o in ipairs(holderCharItems()) do
    if o.value ~= NS.Constants.WARBAND_HOLDER or NS.Constants.FEATURE.warbandBank then items[#items + 1] = o end
  end
  return items
end

local CHAR_SOURCES = { holders = holderCharItems, timeline = timelineCharItems, farm = farmCharItems }

-- `mode` is the active tab's `charSource`: nil (History rows), "holders" (Holdings), "timeline" (the
-- holders and Account) or "farm" (the Farm tab).
local function charOptions(mode)
  local items = (CHAR_SOURCES[mode] or historyCharItems)()
  -- Sorted on the character name, not on the icon-prefixed label -- see withAll's `sortText`.
  local opts = withAll("Character: All", items, function(o) return o.value end)
  -- "Character: Current" is a one-click preset (see dd.char.presets below), not a real char value —
  -- inserted right after the "All" sentinel so the menu reads All / Current / <each character>. Its
  -- `isActive` lights it in the menu's selected color (W.SelectedColor: Ka0s Default's gold in every
  -- skin, and never a plain row's color in any skin; WidgetsDropdown 4) when the selection is exactly
  -- the current player.
  table.insert(opts, 2, {
    value = "current", label = "Character: Current",
    isActive = function(dd)
      local ck = NS.Util and NS.Util.PlayerKey and NS.Util.PlayerKey()
      local sel = dd._selected or {}
      if not (ck and sel[ck]) then return false end
      for k in pairs(sel) do if k ~= ck then return false end end   -- exactly {current}
      return true
    end,
  })
  if mode == "timeline" then table.insert(opts, 3, charItem(NS.Constants.ACCOUNT_TOTAL)) end
  return opts
end
local function typeOptions()
  local items = {}
  for i, ty in ipairs(values("itemType")) do items[i] = { value = ty, label = ty } end
  return withAll("Type: All", items)
end
local function subtypeOptions()
  local items = {}
  for i, st in ipairs(values("itemSubType")) do items[i] = { value = st, label = st } end
  return withAll("SubType: All", items)
end
-- Keyed by zone NAME, not mapID: a single named zone spans many UiMapIDs — every dungeon floor and
-- sub-map has its own — so keying by id listed "Halls of Atonement" once per floor, each entry
-- filtering only part of the zone. The name is also what the Zone column, group-by-zone and the
-- Insights "Top Zones" list already key on, so all four now agree. Records with no captured name
-- share one "Unknown" bucket (the empty string, which is what QueryList matches them on).
-- `mode` is the active tab's `zoneSource`: nil (History rows) or "farm" (the saved sessions' primary
-- zones, NS.Farm:Zones; farm spec §7.5).
local function zoneNames(mode)
  if mode == "farm" then return NS.Farm and NS.Farm:Zones() or {} end
  return values("zone")
end

local function zoneOptions(mode)
  local seen, items = {}, {}
  for _, z in ipairs(zoneNames(mode)) do
    if not seen[z] then
      seen[z] = true
      items[#items + 1] = { value = z, label = (z ~= "" and z) or "Unknown" }
    end
  end
  return withAll("Zone: All", items)
end
-- Distinct qualities present in the dataset, in quality order (Poor → … → Heirloom), each tinted
-- its quality color. Data-driven (not a fixed 1–5 list) so Heirloom/Poor/Artifact appear whenever
-- the history contains them. NB currency rows carry a quality too, so their tiers appear here as
-- well — unlike the Insights "Quality distribution", which stays item-only (excludes currency).
-- Quality filters an EXACT quality (not "that and above"). "all" (kept first) is the no-filter sentinel.
local function qualityOptions()
  local items = {}
  for i, q in ipairs(values("quality")) do
    items[i] = { value = q, label = NS.Item.QualityLabel(q), color = qualityColor(q) }
  end
  table.sort(items, function(a, b) return a.value < b.value end)
  -- With a minimum-quality setting above Poor, "all" is not all: the default view floors items at
  -- it (applyQualityFloor), so the sentinel names the floor rather than promising every row.
  local t = NS.db and NS.db.profile and NS.db.profile.settings and NS.db.profile.settings.qualityThreshold
  local allLabel = (type(t) == "number" and t > 0) and ("Quality: " .. NS.Item.QualityLabel(t) .. "+") or "Quality: All"
  table.insert(items, 1, { value = "all", label = allLabel })
  return items
end
-- Distinct binding states present in the dataset (nil → the "NONE" sentinel), kept in the fixed
-- BOUND_ORDER (not data order). Data-driven like the other value filters, so e.g. Warbound only
-- appears once some loot is warbound. "all" (kept first) is the no-filter sentinel.
local function boundOptions()
  local present = {}
  for _, k in ipairs(values("bound")) do present[k] = true end
  local items = { { value = "all", label = "Bound: All" } }
  for _, k in ipairs(BOUND_ORDER) do
    if present[k] then items[#items + 1] = { value = k, label = BOUND_LABEL[k] } end
  end
  return items
end

-- The quality options carry their tint, baked when the list is built, so a skin change rebuilds the
-- built bar's list (the refresh the minimum-quality setting makes, modules/Browser.lua) and a skin's
-- q.* override reaches it. Nothing to do before the bar exists.
if NS.Skin then
  NS.Skin.OnLooksChanged(function()
    if B._dd and B._dd.quality then B._dd.quality:SetOptions(qualityOptions()) end
  end)
end

-- Published for modules/Browser.lua and modules/BrowserFilterBar.lua (bound at their load) and for
-- the headless suite (tests/test_browser.lua). The UI binds through these exact functions.
B._dataset      = dataset
B._withAll      = withAll
B._options = {
  source = sourceOptions, char = charOptions, itemType = typeOptions,
  itemSubType = subtypeOptions, zone = zoneOptions, quality = qualityOptions, bound = boundOptions,
  charItem = charItem,   -- one Character row, for the gold pages' own dropdown (modules/GoldTab.lua)
}

-- ── The flat button (LH-02) ────────────────────────────────────────────────────────────────────
--
-- The one small text button this addon's windows wear: the filter bar's Export / Clear / Save /
-- Reset (modules/BrowserFilterBar.lua) and the export modal's Export to CSV (modules/Export.lua).
-- It was two copies of one function until the skin engine; both now build here and are painted by
-- the skin's Button primitive (NS.Skin.Button, LibKa0s-Skin-1.0), which draws the box, the label
-- and the mark from the `btn.*` tokens and follows a skin switch with no reload. On Ka0s Default
-- that is the box the two copies drew: the WHITE8X8 backdrop at edgeSize 1 with 1px insets, the
-- .1/.1/.12/.9 fill, the .24/.24/.27/.9 edge, a white label that turns gold under the pointer and
-- the mark at .85. The library pins that paint against the old makeBarButton
-- (LibKa0s tests/test_skin_paint_controls.lua).
--
-- `opts.icon` is a catalog name and OPTIONAL. With a mark, the mark and the label lay out as ONE
-- CENTERED GROUP (R8-LH2): the label sits (14 + FLAT_ICON_GAP) / 2 px right of center and the mark
-- FLAT_ICON_GAP px left of the label, so mark, gap and label center together whatever the label's
-- width. The old rule (the label always CENTER, the mark at LEFT +10) let the mark touch the label on
-- a narrow button, the session Details window's 84 px Export. With no mark (none asked, or a nil from
-- the seam) the label is plain CENTER, exactly as before. The export modal's button hides its mark for
-- a format that has none (LibKa0s ExportWindow's refreshButton), so the mark's Show, Hide and SetShown
-- are hooked to lay the group out again (B.LayoutFlatButton): a hidden mark leaves the label centered.
-- `opts.tooltip` explains the ACTION, anchored to the whole button.
local FLAT_ICON, FLAT_ICON_GAP = 14, 6
B.FLAT_ICON_GAP = FLAT_ICON_GAP

--- Lay a flat button's label out: shifted right by half the mark and its gap while the mark shows,
--- so the two center as one group, else plain CENTER (R8-LH2). The mark hangs off the label's left.
function B.LayoutFlatButton(b)
  local fs, icon = b.text, b.icon
  if not fs then return end
  local x = (icon and icon:IsShown()) and (FLAT_ICON + FLAT_ICON_GAP) / 2 or 0
  fs:ClearAllPoints()
  fs:SetPoint("CENTER", b, "CENTER", x, 0)
end

-- The scripts are set BEFORE the primitive runs: it HookScripts its hover pair, and a SetScript
-- after it would replace the hook. Its label is `b.text`, the field the primitive reads.
function B.MakeFlatButton(parent, text, width, height, onClick, opts)
  opts = opts or {}
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(width, height)
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  NS.Skin.Font(fs)
  fs:SetText(text)
  b.text = fs
  local path = opts.icon and NS.Icon and NS.Icon(opts.icon)
  if path then
    local tex = b:CreateTexture(nil, "OVERLAY")
    tex:SetSize(FLAT_ICON, FLAT_ICON)
    tex:SetPoint("RIGHT", fs, "LEFT", -FLAT_ICON_GAP, 0)
    tex:SetTexture(path)
    b.icon = tex
    fs:SetPoint("CENTER", b, "CENTER", (FLAT_ICON + FLAT_ICON_GAP) / 2, 0)
    -- The caller may hide or show the mark later (the export modal per format): lay out again then.
    local function relayout() B.LayoutFlatButton(b) end
    -- Layout only, so harmless while stood down (there is no un-hook).
    for _, m in ipairs({ "Show", "Hide", "SetShown" }) do NS.Compat.HookSecureMember(tex, m, relayout) end
  else
    fs:SetPoint("CENTER")
  end
  local tooltip = opts.tooltip
  if tooltip then
    -- A filter-bar button is CHROME: attached and centered above it (AD-92-LH). The export
    -- modal's buttons pass no tooltip (modules/Export.lua makeButton), so they have none to place.
    b:SetScript("OnEnter", function(self2)
      NS.Compat.OwnTooltip(self2)
      local r, g, bl = NS.SkinColor("gtip.body")
      GameTooltip:AddLine(tooltip, r, g, bl, true)
      GameTooltip:Show()
      NS.Compat.PlaceTooltip(self2, "chrome")
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  b:SetScript("OnClick", onClick)
  NS.Skin.Button(b)
  return b
end
