local _, NS = ...
NS.Browser = NS.Browser or {}
local B = NS.Browser
local print = NS.Print   -- secret-safe, [LH]-prefixed shared printer (events-frames-taint-§8)

-- The History window's PER-TAB VIEW LAYER, split out of modules/Browser.lua on its recorded seam
-- (layout-§1, docs/ARCHITECTURE.md -> Documented deviations): what each tab honors on the shared
-- filter bar, its group mode and its Search suggestions; the saved and stock views and their pure
-- helpers; the live filter push (ApplyFilter); every tab's parked state (P11); capture, apply,
-- Save / Reset / Clear; and the Export button's routing. modules/Browser.lua owns the window shell
-- and its state -- the frame, the tab registry and the active tab -- and this file reads them only
-- through B:GetWindow, B._tabSpec and B:ActiveTab, so that state keeps one writer. The `switching`
-- flag and the parked `live` states are this layer's own. Loads directly after modules/Browser.lua
-- and before modules/BrowserFilterBar.lua (TOC), which binds B._setToFilter, B._applyQualityFloor,
-- B._applyFilter and B._currentKey from here as file-scope locals at its load.

-- Per-tab filters (spec §8.0). The bar is one window-wide singleton; a tab that does not honor a
-- control GRAYS it rather than hiding it, so the bar never reflows when the player switches tabs and
-- the filter it still holds is visible. A spec with no `filters` set honors every control (History,
-- Insights). Keys are B._dd's keys plus "search" and "export". A spec with `hideUnhonored` HIDES what
-- it does not honor instead (#54: Farm and Farm: Insights, where the history filters mean nothing).
--
-- THE ONE EXCEPTION to "the bar never reflows" (R8-LH3, owner Option A, round 8): a spec with
-- `barRows` (Farm and Farm: Insights) lays the bar out by its own two rows, its controls packed from the
-- left with no holes (modules/BrowserFilterBar.lua B._barLayoutFor), and the controls only those rows
-- place (Min. time, the Measure and Basis switches, their labels and the hint) are hidden on every
-- other tab. History, Loot: Insights, Timeline and Holdings keep the grid: their controls gray in
-- place and never move, and a switch back to one of them puts the grid back.
local GRAY_ALPHA = 0.4

function B._filterHonored(spec, key)
  if not (spec and spec.filters) then return true end
  return spec.filters[key] == true
end

-- SetEnabled where the widget has it (Buttons: the dropdowns, Export); Enable/Disable otherwise
-- (an EditBox), so a grayed control also stops taking input rather than only looking dim.
local function setHonored(ctl, on, hide)
  if not ctl then return end
  if ctl.SetEnabled then ctl:SetEnabled(on)
  elseif on and ctl.Enable then ctl:Enable()
  elseif not on and ctl.Disable then ctl:Disable() end
  if ctl.SetAlpha then ctl:SetAlpha((on or hide) and 1 or GRAY_ALPHA) end
  if ctl.SetShown then ctl:SetShown(on or not hide) end
end

-- The bar controls that are not filters: always honored where the layout places them.
local NOT_FILTERS = { save = true, reset = true, clear = true, measureLabel = true, measure = true,
  basisLabel = true, basis = true, hint = true }

function B:ApplyTabFilters(name)
  local spec = B._tabSpec(name)
  local hide = spec ~= nil and spec.hideUnhonored == true
  if self._barCtl then
    -- Every control the tab's layout places is honored, grayed or hidden by its filters; the rest
    -- (the other layout's own controls) are hidden. Then the bar is laid out for the tab (R8-LH3).
    local placed = B.BarKeysFor(spec)
    for key, ctl in pairs(self._barCtl) do
      if not placed[key] then
        if ctl.Hide then ctl:Hide() end
      else
        setHonored(ctl, NOT_FILTERS[key] or B._filterHonored(spec, key), hide)
      end
    end
    self:PaintBarTexts(spec)
    self:PaintBarSwitches()
    self:LayoutFilterBar()
  else
    for key, ctl in pairs(self._dd or {}) do setHonored(ctl, B._filterHonored(spec, key), hide) end
    setHonored(self._search, B._filterHonored(spec, "search"), hide)
    setHonored(self._exportBtn, B._filterHonored(spec, "export"), hide)
  end
  -- The Search box's suggestion list belongs to the tab that filled it: a switch closes it, and the
  -- next keystroke asks the new tab (B:Suggest).
  if self._autocomplete then self._autocomplete:Close() end
  self:SyncGroupControl()
  self:RefreshFilterOptions()
end

-- Per-tab grouping (P6). A spec may own its group mode: `groups` (the modes it offers, in menu
-- order), `group()` (its current mode) and `setGroup(mode)`. The one Group dropdown then offers
-- only those modes and shows that tab's value while the tab is active, and a pick goes to the tab.
-- A spec with none of that (History, Insights) drives the History table's groupBy, as always.
function B:SetGroup(mode)
  local spec = B._tabSpec(B:ActiveTab())
  if spec and spec.setGroup then return spec.setGroup(mode) end
  if NS.BrowserTable then NS.BrowserTable:SetGroupBy(mode) end
end

-- Repaint the Group dropdown for the active tab: its option set and its value. SelectValue does
-- not fire onSelect, so this never regroups anything.
function B:SyncGroupControl()
  local dd = self._dd and self._dd.group
  if not dd then return end
  local spec = B._tabSpec(B:ActiveTab())
  dd:SetOptions(B._groupOptionsFor(spec))
  local mode = (spec and spec.group) and spec.group() or (NS.BrowserTable and NS.BrowserTable.groupBy)
  dd:SelectValue(mode or "none")
end

-- Search autocomplete (P9). The Search box's suggestion list (NS.MakeAutocomplete, built in
-- modules/BrowserFilterBar.lua) is one widget for every tab; what it offers and what a pick does are
-- the ACTIVE tab's, through its spec's optional `suggest(text)` (an array of { text, value, color })
-- and `pick(item)`. A tab with no `suggest` offers nothing, and a tab whose Search is grayed offers
-- nothing either -- its box takes no input, so a list could only be stale.
function B:Suggest(text)
  local spec = B._tabSpec(B:ActiveTab())
  if not (spec and spec.suggest and B._filterHonored(spec, "search")) then return nil end
  return spec.suggest(text)
end

function B:PickSuggestion(item)
  local spec = B._tabSpec(B:ActiveTab())
  if spec and spec.pick and item then spec.pick(item) end
end

-- The saved "view" = group-by + sort + column filters (NOT the player scope, which is a
-- session-only default of "current player"). This is the stock/Clear baseline; the user's saved
-- views live in the profile, one per tab: NS.db.profile.savedViews[tab] (P11, schema v14). `date`
-- stores the range option (not an absolute `from`) so it recomputes correctly on each load. `dir` is
-- deliberately ABSENT: a view that never stored one takes the Direction default (defaultDirSet,
-- settings.showTransfers) at apply time, and the minimum-quality floor (applyQualityFloor) rides on
-- `quality` staying unselected.
local STOCK_VIEW = {
  groupBy = "none", sortKey = "date", sortAsc = false, groupAsc = true,
  quality = "all", source = "all", itemType = "all", itemSubType = "all", zone = "all",
  date = "all", bound = "all", search = "",
}

-- A tab's stock view: STOCK_VIEW itself, or a copy with the tab spec's `stock` fields laid over it
-- (Holdings sorts by name, not date).
local function stockView(tab)
  local spec = B._tabSpec(tab or B:ActiveTab())
  local extra = spec and spec.stock
  if not extra then return STOCK_VIEW end
  local v = {}
  for k, x in pairs(STOCK_VIEW) do v[k] = x end
  for k, x in pairs(extra) do v[k] = x end
  return v
end

-- Normalize a stored view field into a selection set. Tolerates the legacy scalar form (a single
-- value, or the "all" sentinel) alongside the current set form, so pre-multi-select saved views
-- still load.
local function asSet(v)
  local s = {}
  if type(v) == "table" then
    for k, on in pairs(v) do if on then s[k] = true end end
  elseif v ~= nil and v ~= "all" then
    s[v] = true
  end
  return s
end

-- Picks that match gold rows alone. History and Loot: Insights show no gold (#60), so a view saved
-- with one would open empty and name a value its list no longer offers.
local GOLD_PICKS = {
  source = { REPAIR = true, TRAINING = true, TRAVEL = true, AH_POST_FEE = true },
  itemType = { [NS.Constants.GOLD_TYPE] = true },
}

-- `view` as a tab with no gold loads it: itself, or a copy without those picks. A pick left empty shows
-- everything.
local function withoutGoldPicks(view)
  local out = view
  for field, gold in pairs(GOLD_PICKS) do
    local keep, dropped = {}, false
    for v in pairs(asSet(view[field])) do
      if gold[v] then dropped = true else keep[v] = true end
    end
    if dropped then
      if out == view then
        out = {}
        for k, v in pairs(view) do out[k] = v end
      end
      out[field] = keep
    end
  end
  return out
end

-- A tab's saved view (the active tab's by default), or its stock view when it has none.
local function savedViewOrStock(tab)
  tab = tab or B:ActiveTab()
  local all = NS.db and NS.db.profile and NS.db.profile.savedViews
  local v = type(all) == "table" and all[tab]
  if type(v) ~= "table" then return stockView(tab) end
  local spec = B._tabSpec(tab)
  return spec and spec.noGold and withoutGoldPicks(v) or v
end

-- Copy a multi-select set into a plain filter value: a fresh set when non-empty, else nil (no
-- filter). Copied — not aliased to the dropdown's live set — so a later toggle can't mutate the
-- filter behind the table's back.
local function setToFilter(set)
  local copy, n = {}, 0
  if type(set) == "table" then for k in pairs(set) do copy[k] = true; n = n + 1 end end
  return n > 0 and copy or nil
end

-- The Direction filter's default (spec §7): gains and losses; transfers only when the player asked
-- for them in settings. Applied to a view that never stored a `dir` (the stock view, and every view
-- saved before the ledger existed); a stored empty set means "All".
local function defaultDirSet()
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  return { IN = true, OUT = true, MOVE = (s and s.showTransfers) and true or nil }
end

-- The minimum-quality setting is also the default History view's floor (spec §5.3, F5): items
-- below it are captured now, but hidden until the player picks qualities explicitly. Whitelisted
-- ids are exempt, exactly as they were exempt from the capture gate.
local function applyQualityFloor(f)
  local p = NS.db and NS.db.profile
  local t = p and p.settings and p.settings.qualityThreshold
  if f.quality or type(t) ~= "number" or t <= 0 then
    f.minQuality, f.minQualityExempt = nil, nil
  else
    f.minQuality, f.minQualityExempt = t, p.whitelist
  end
end

local VIEW_DEFAULTS = { dir = defaultDirSet }

-- A view field as a selection set: the stored set, or the field's default when the view never
-- stored one.
local function viewSet(view, key)
  local v = view[key]
  if v == nil and VIEW_DEFAULTS[key] then return VIEW_DEFAULTS[key]() end
  return asSet(v)
end

-- Pure helpers published for the headless suite (tests/test_browser.lua). The UI binds through
-- these exact functions, so a test that pins their behavior pins the shipped behavior. Read-only
-- from outside the module — nothing here mutates browser state.
B._stockView    = STOCK_VIEW
B._savedViewOrStock = savedViewOrStock
B._setToFilter  = setToFilter
B._asSet        = asSet
B._applyQualityFloor = applyQualityFloor

-- ── The footer's two lines ──────────────────────────────────────────────────────────────────────
-- A spec's `footer() -> left, right` words both for its own tab (the gold pages, #60). Every other tab
-- has the History count at the left and the size of the stored history at the right.

--- Give the History table the filter of `tab`, another tab, for when History is shown again: with its count
--- for the footer, unless the tab words its own (20,000 rows read for a figure nobody sees).
function B._tellTable(tab)
  local BT, spec = NS.BrowserTable, B._tabSpec(tab)
  if spec and spec.footer then BT.filter = B.activeFilter or {} else BT:SetFilterQuiet(B.activeFilter) end
end

local function ownFooter()
  local spec = B._tabSpec(B:ActiveTab())
  if spec and spec.footer then return spec.footer() end
  return nil
end

-- While a simulation runs the footer leads with where it stands (preview-mode's footer marker):
-- `Simulating: loot · step 2/3`, ahead of the usual words.
function B:UpdateFooter()
  if not self._footer then return end
  local text = ownFooter()
  if not text then
    local shown = (NS.BrowserTable and NS.BrowserTable.matchCount) or 0
    text = ("Showing %d of %d"):format(shown, #B._dataset() - B._goldRows())   -- History lists no gold
  end
  if NS.Sim and NS.Sim:IsActive() then
    local st = NS.Sim:Status()
    text = NS.L["Simulating: %s \194\183 step %d/%d"]:format(tostring(st.scenario), st.pos or 0, st.total or 0)
      .. "  \194\183  " .. text
  end
  self._footer:SetText(text)
end

-- Estimated SavedVariables size of the stored history (the same estimate the settings panel
-- shows, Database:StorageStats). Recomputed only when history changes or the window (re)opens —
-- never on a filter keystroke, since filtering can't change what's stored. "~" marks the estimate:
-- U+2248 is missing from Expressway and Philosopher, which drew it as a box (the owner's image-19;
-- ruling D-19 of the skin fonts and feedback run, tests/test_glyphs.lua).
function B:UpdateDbSize()
  if not self._dbFooter then return end
  local _, right = ownFooter()
  if not right then
    local bytes = (NS.Database and NS.Database.StorageStats and NS.Database:StorageStats().bytes) or 0
    right = ("Database ~%s"):format(NS.Util.FormatBytes(bytes))
  end
  self._dbFooter:SetText(right)
end

--- Refresh a tab: its own controls on the sub header row, the view against the shared filter, then the
--- footer's two lines (issue #13).
function B:RefreshTab(name)
  local spec = B._tabSpec(name)
  local bar = B:SubHeaderKind(name) == "inline" and spec.bar
  if bar and bar.refresh then bar.refresh() end
  if spec.refresh then spec.refresh() end
  self:UpdateFooter()
  self:UpdateDbSize()
end

-- Push the current filter to the table and refresh the footer count. B.activeFilter is the ACTIVE
-- tab's filter (P11: each tab keeps its own). On History it rebuilds the table. On any other tab the
-- table only learns it (BrowserTable:SetFilterQuiet: the footer's count of the rows it keeps, no
-- filter, sort and group pass over a table nobody sees; PL-R-LootHistory, the audit's ranks 1, 3
-- and 7), and the tab itself live-refreshes while it is on screen. While SelectTab is putting a
-- tab's state on the bar (`switching`) the tab is not repainted here: SelectTab refreshes it once,
-- after.
-- One pipeline run per transition (PL-R-LootHistory, the audit's ranks 2, 5 and 9): while switching,
-- the table only takes the filter (History's own refresh, which SelectTab runs once after, builds
-- the list; another tab's count is taken here) and the footer waits for SelectTab's.
local switching = false
local function ApplyFilter()
  local BT = NS.BrowserTable
  local tab, win = B:ActiveTab(), B:GetWindow()
  if BT then
    if tab ~= "History" then B._tellTable(tab)
    elseif switching then BT.filter = B.activeFilter or {}
    else BT:SetFilter(B.activeFilter) end
  end
  if switching then return end
  B:UpdateFooter()
  local s = B._tabSpec(tab)
  if tab == "History" then return end
  if s and s.refresh and win and win.panes[tab]._built then s.refresh() end
end
B._applyFilter = ApplyFilter   -- the filter bar's controls (modules/BrowserFilterBar.lua) push through it

-- ── Per-tab views (P11, owner decision 2026-10-07) ─────────────────────────────────────────────
-- Each tab keeps its OWN live filter state on the one shared bar: group, sort, date, search, every
-- multi-select filter, the Character scope and its own fields (spec hooks). `live[tab]` parks a
-- tab's state while another tab is on the bar: { view = CaptureView(), char = selection set }. A tab
-- not yet shown this session opens on its saved view (or its stock view) scoped to the current
-- player (every character on Holdings, whose spec says `scope = "all"`, R9-LH1), or on the stock
-- view over every character in test mode. Session only: a profile adopt or a
-- dataset swap (test mode in or out) forgets every parked state.
local function currentKey()
  return NS.Util and NS.Util.PlayerKey and NS.Util.PlayerKey() or nil
end
B._currentKey = currentKey   -- the Character dropdown's "Current" preset (modules/BrowserFilterBar.lua)

local live = {}

-- The tabs that read the farm store (#39, #54): the Farm tab's sessions and Farm: Insights.
local FARM_TABS = { Farm = true, ["Farm Insights"] = true }
B.FARM_TABS = FARM_TABS

-- Whether `tab` shows a test-mode sample: every tab under the history part, and the farm tabs under
-- the farm part too (#51, F77), whose sample sessions belong to the sample's characters.
local function previewing(tab)
  if NS.BrowserTable and NS.BrowserTable.testMode then return true end
  return FARM_TABS[tab] == true and NS.State ~= nil and NS.State.testFarm ~= nil
end

-- A tab's own Character scope outside test mode: its spec's `scope` ("all" on Holdings, R9-LH1,
-- the owner's ruling of 2026-12-16), "current" for every other tab. Session-only, like any scope.
local function scopeFor(tab)
  if previewing(tab) then return "all" end
  local s = B._tabSpec(tab)
  return (s and s.scope) or "current"
end

local function initialFor(tab)
  if previewing(tab) then return stockView(tab), "all" end
  return savedViewOrStock(tab), scopeFor(tab)
end

--- The farm part of test mode published or cleared its sample (#51, F77): the farm tabs' parked
--- states go, and a farm tab on the bar opens again on its opening state (every character while the
--- sample shows, so no sample session hides behind "Current").
function B:OnFarmSampleChanged()
  for tab in pairs(FARM_TABS) do live[tab] = nil end
  -- The farm tabs' Test mark follows the farm part (#51, F77 review).
  self:UpdateTestStrip()
  local active = B:ActiveTab()
  if not (B:GetWindow() and FARM_TABS[active]) then return end
  self:RefreshFilterOptions()
  self:ApplyView(initialFor(active))
end

function B._forgetLive(tab)
  if tab then live[tab] = nil else live = {} end
end

-- Park `tab`'s state as the bar holds it now (the tab is still the active one).
function B._stashLive(tab)
  if not (B:GetWindow() and B._tabSpec(tab)) then return end
  live[tab] = { view = B:CaptureView(), char = setToFilter(B.activeFilter and B.activeFilter.char) or {} }
end

-- Put `tab`'s parked state (or its opening state) on the bar. `tab` is already the active tab.
function B._restoreLive(tab)
  local e = live[tab]
  switching = true
  local ok, err
  if e then ok, err = pcall(B.ApplyView, B, e.view, e.char)
  else ok, err = pcall(B.ApplyView, B, initialFor(tab)) end
  switching = false
  if not ok then error(err, 0) end
end

-- The filter a parked (or never shown) tab would apply, built without touching the bar.
local resolveInto   -- defined with ApplyView below
local function parkedFilter(tab)
  local e, view, char = live[tab]
  if e then
    view, char = e.view, e.char
  else
    local scope
    view, scope = initialFor(tab)
    local ck = currentKey()
    char = (scope == "current" and ck) and { [ck] = true } or nil
  end
  local f = {}
  resolveInto(f, view)
  f.char = setToFilter(char)
  return f
end

-- A tab's filter as a plain copy (issue #13; per tab since P11): the active tab's live filter, or,
-- for `tab` naming another tab, that tab's own parked state. Shares the exact field shape
-- Database:QueryList consumes (quality/source/itemType/itemSubType/zone/bound/char/from/text), with
-- `noGold` on a tab whose spec says so (History, Loot: Insights; #60).
function B:CurrentFilter(tab)
  tab = tab or B:ActiveTab()
  local out
  if tab ~= B:ActiveTab() then
    out = parkedFilter(tab)
  else
    out = {}
    for k, v in pairs(self.activeFilter or {}) do out[k] = v end
  end
  local spec = B._tabSpec(tab)
  if spec and spec.noGold then out.noGold = true end
  return out
end

-- ── what the log and the diagnostics report say about a page (DC-5, DC-9) ───────────────────────

-- The filter fields a player sets, in the words of the toolbar.
local FILTER_WORDS = { quality = "quality", itemType = "type", itemSubType = "subtype", source = "source", zone = "zone",
  bound = "bound", dir = "direction", from = "date", minActive = "minimum time", text = "search", thing = "item",
  char = "char" }

local function sameSet(a, b)
  for k, v in pairs(a) do if (v or nil) ~= (b[k] or nil) then return false end end
  for k, v in pairs(b) do if (v or nil) ~= (a[k] or nil) then return false end end
  return true
end

-- A field the player set: not the Direction default nor the character this session is on, which are what a
-- fresh view shows.
local function isSet(field, value)
  if field == "dir" then return type(value) ~= "table" or not sameSet(value, defaultDirSet()) end
  if field == "char" then
    local me = currentKey()
    return not (type(value) == "table" and me and sameSet(value, { [me] = true }))
  end
  return true
end

--- The filters of `f` that narrow the page beyond a fresh view, as { word, value } pairs in word order.
function B.FiltersOn(f)
  local out = {}
  for field, word in pairs(FILTER_WORDS) do
    if f[field] ~= nil and isSet(field, f[field]) then out[#out + 1] = { word, f[field] } end
  end
  table.sort(out, function(a, b) return a[1] < b[1] end)
  return out
end

--- Their words alone, "search,source", or "none". Never a value: the log carries no search text.
function B.FilterWords(f)
  local out = B.FiltersOn(f or {})
  if #out == 0 then return "none" end
  for i, pair in ipairs(out) do out[i] = pair[1] end
  return table.concat(out, ",")
end

-- The change-gated [UI] summary of a page (debug-logging-§9), under one key a page: a repaint that changes
-- nothing is silent. Forgotten when the window opens, so each open writes its page once.
local tracedPages = {}
function B.TracePage(page, fmt, ...)
  if not (NS.State.debug and NS.DebugChanged) then return end
  tracedPages[page] = "Page." .. page
  NS.DebugChanged(tracedPages[page], "UI", fmt, ...)
end

function B.ResetPageTraces()
  for _, key in pairs(tracedPages) do NS.DebugForget(key) end
end

-- The Date dropdown's range KEY ("today", "7d", ...), not its resolved `from`: the Timeline draws
-- intraday points for Today / 7d only, which a timestamp cannot tell it.
function B:DateRange()
  local dd = self._dd
  return (dd and dd.date and dd.date._value) or "all"
end

-- One field of a tab's saved view (the active tab's by default), written without a Save (the
-- Timeline's last pick, spec §8.1). With no saved view yet, the tab's view is materialized as a COPY
-- of its stock one, which applies exactly as stock does, so remembering a pick never changes anything
-- else a later Reset or Save would see.
function B:SetViewField(k, v, tab)
  local p = NS.db and NS.db.profile
  if not p then return end
  tab = tab or B:ActiveTab()
  if type(p.savedViews) ~= "table" then p.savedViews = {} end
  if type(p.savedViews[tab]) ~= "table" then
    local copy = {}
    for kk, vv in pairs(stockView(tab)) do copy[kk] = vv end
    p.savedViews[tab] = copy
  end
  p.savedViews[tab][k] = v
end

function B:ViewField(k, tab) return savedViewOrStock(tab)[k] end

-- "Show in Timeline" from a History or Holdings row (spec §8.2).
-- The Timeline keeps its own Search text (P11), so the thing's name is put there, as a pick would.
function B:ShowTimeline(key)
  if NS.Timeline and NS.Timeline.SetThing then NS.Timeline:SetThing(key, true) end
  self:Show()
  self:SelectTab("Timeline")
  local d = key and NS.Holdings and NS.Holdings.Describe and NS.Holdings:Describe(key)
  if B:ActiveTab() == "Timeline" and d and d.name then self:SetSearchText(d.name) end
end

-- A toast's plain click (#38 T12): History opened on the History tab with the gain's name in Search,
-- whether or not the gain wrote a row; the tab's other filters are left alone. Money opens the Gold
-- tab's Summary instead: History lists no gold (#60). Experience and
-- skill-ups have no rows, so they open nothing. Show refuses while stood down or hidden by the
-- visibility setting.
function B:ShowGain(p)
  if type(p) ~= "table" or p.kind == "XP" or p.kind == "SKILL" then return false end
  if p.kind == "GOLD" then return self:ShowGold("summary") end
  self:Show()
  self:SelectTab("History")
  if B:ActiveTab() ~= "History" then return false end
  if p.name then self:SetSearchText(p.name) end
  return true
end

-- The gold pages by the words `/lh gold` and the menus use (#60).
local GOLD_PAGES = { summary = "Gold Summary", income = "Gold Income", timeline = "Gold History", insights = "Gold Insights",
  history = "Gold History" }   -- the Timeline page's word until 2027-01-01, still answered

--- Whether `child` names a gold page that is registered.
function B.HasGoldPage(child) return GOLD_PAGES[child] ~= nil and B._tabSpec(GOLD_PAGES[child]) ~= nil end

--- Open a gold page: `child` is "summary", "income", "timeline" or "insights", `holder` (optional) the
--- character to show there. False, with nothing changed, when there is no such page or the window may
--- not show (stood down, or the visibility setting).
function B:ShowGold(child, holder)
  local tab = GOLD_PAGES[child]
  if not B.HasGoldPage(child) then return false end
  self:Show()
  local win = B:GetWindow()
  if not (win and NS.FadeShown(win)) then return false end
  if holder then NS.GoldTab.state.char = holder end
  self:SelectTab(tab)
  return B:ActiveTab() == tab
end

-- The table's dataset changed (entering/leaving test mode): rebuild the dropdowns from the new
-- dataset. In test mode show everything (stock view, all players, since test chars differ);
-- leaving it, return to the saved view + current player. Every tab's parked state is forgotten, so
-- each opens the same way when next shown (B._restoreLive).
function B:OnDatasetChanged()
  self:RefreshFilterOptions()
  live = {}
  self:ApplyView(initialFor(B:ActiveTab()))
  self:UpdateFooter()
  self:UpdateDbSize()
  self:UpdateTestStrip()
  -- The Insights tab reads the same dataset; refresh it so a live Insights view reflects the swap.
  if NS.Analytics and NS.Analytics.Refresh then NS.Analytics:Refresh() end
end

-- The char filter is surfaced by two controls — the player toggle (Current/All) and the
-- multi-select Character dropdown — so both funnel through here and stay in sync. `set` is a
-- { [char] = true } selection set; nil/empty = all players.
function B:SetCharSet(set)
  local filter = setToFilter(set)   -- fresh copy or nil (empty = no char filter = all players)
  self.activeFilter.char = filter
  local dd = self._dd
  if dd and dd.char then dd.char:SetSelected(filter or {}) end
  ApplyFilter()
end

-- The Zone filter set from code (the Farm tab's Insights By zone row, #48), the same way the dropdown
-- sets it: `set` a { [zone] = true } selection set, nil or empty for every zone.
function B:SetZoneSet(set)
  local filter = setToFilter(set)
  self.activeFilter.zone = filter
  local dd = self._dd
  if dd and dd.zone then dd.zone:SetSelected(filter or {}) end
  ApplyFilter()
end

-- A pick the shown option list does not offer (the warband or an alt with no history rows, carried
-- from Holdings to History) would filter to nothing under a raw-key label; it goes through SetCharSet.
-- The current player stays: "Character: Current" is a preset even before they have a history row.
function B:PruneCharSet(opts)
  local cur = self.activeFilter and self.activeFilter.char
  if not cur then return end
  local listed, keep, dropped, me = {}, {}, false, currentKey()
  for _, o in ipairs(opts) do listed[o.value] = true end
  for k in pairs(cur) do
    if listed[k] or k == me then keep[k] = true else dropped = true end
  end
  if dropped then self:SetCharSet(keep) end
end

-- The seven multi-select filters (six column filters plus Direction), as { view key, dropdown key }
-- in the order the widgets are laid out. One ordered descriptor drives all three passes — capture,
-- the dropdown push and the filter resolution — so another filter is one entry here rather than
-- three edits. The activeFilter key IS the view key for all seven, which is why one list serves
-- them all. A field with a VIEW_DEFAULTS entry (Direction) takes that default when a view never
-- stored it.
local VIEW_FILTERS = {
  { "quality", "quality" }, { "itemType", "type" }, { "itemSubType", "subtype" },
  { "source", "source" }, { "zone", "zone" }, { "bound", "bound" }, { "dir", "dir" },
}

-- The table's own group/sort state. With no table yet (headless, pre-UI) every field reads its
-- stock value.
local function captureTableState(BT)
  return {
    groupBy  = BT and BT.groupBy or "none",
    sortKey  = BT and BT.sortKey or "date",
    sortAsc  = BT and BT.sortAsc == true,
    groupAsc = not (BT and BT.groupAsc == false),
  }
end

-- Multi-select column filters are stored as selection sets (copies, so the saved view isn't
-- aliased to the live dropdown state). An empty {} means "All" — never nil.
local function captureFilters(dd, out)
  for i = 1, #VIEW_FILTERS do
    local f = VIEW_FILTERS[i]
    out[f[1]] = setToFilter(dd and dd[f[2]]._selected) or {}
  end
end

-- Capture the active tab's group/sort/column-filters as a view table (excludes the player scope).
-- Character scope is NOT part of the view (it's the session-only Current/All default). A tab spec's
-- `captureView(v)` then writes the tab's own fields over it (Holdings' group and sort, the
-- Timeline's remembered pick).
function B:CaptureView()
  local dd = self._dd
  local v = captureTableState(NS.BrowserTable)
  captureFilters(dd, v)
  v.date   = (dd and dd.date._value) or "all"
  local spec0 = B._tabSpec(B:ActiveTab())
  -- Min. time (R8-LH3) rides only in the views of the tabs that honor it (the farm tabs).
  if spec0 and spec0.filters and spec0.filters.mintime and dd and dd.mintime then
    v.minTime = dd.mintime._value or "any"
  end
  v.search = (self._search and self._search:GetText()) or ""
  -- The Open in Loot History id filter (#55) rides along while it is on the bar, so a tab switch
  -- parks and restores it; Search then holds its "<name> (exact)" label. SaveView strips it.
  local thing = self.activeFilter and self.activeFilter.thing
  if thing then v.thingKey = thing end
  local spec = B._tabSpec(B:ActiveTab())
  if spec and spec.captureView then spec.captureView(v) end
  return v
end

-- Apply a saved/stock view: set the table's group + sort, the column-filter dropdowns, and the
-- resolved filter. The player scope is NOT part of the view — it resets to `scope` (default
-- "current"), keeping "current player" the per-session default. Calls ApplyFilter (refreshes).
-- Push the view's group + sort onto the table, if there is one yet.
local function applyTableState(view)
  local BT = NS.BrowserTable
  if BT then
    BT.groupBy  = view.groupBy or "none"
    BT.sortKey  = view.sortKey or "date"
    BT.sortAsc  = view.sortAsc == true
    BT.groupAsc = view.groupAsc ~= false
  end
end

-- Push the view onto the widgets so the toolbar reads what the filter does.
local function applyDropdowns(dd, view)
  dd.group:SelectValue(view.groupBy or "none")
  for i = 1, #VIEW_FILTERS do
    local f = VIEW_FILTERS[i]
    dd[f[2]]:SetSelected(viewSet(view, f[1]))
  end
  dd.date:SelectValue(view.date or "all")
  if dd.mintime then dd.mintime:SelectValue(view.minTime or "any") end
end

-- Resolve the view's stored fields into the query filter `f`. Tolerates the legacy scalar form via
-- asSet; an unselected column applies no filter at all (nil, not an empty set).
function resolveInto(f, view)
  for i = 1, #VIEW_FILTERS do
    local vk = VIEW_FILTERS[i][1]
    f[vk] = setToFilter(viewSet(view, vk))
  end
  applyQualityFloor(f)
  if view.date and view.date ~= "all" then f.from = NS.Util.RangeFrom(view.date) end
  f.minActive = B.MinTimeSec and B.MinTimeSec(view.minTime) or nil
  -- A view carrying the id filter (#55) narrows to exactly that thing; its Search text is only the
  -- readable label, never a substring filter.
  if type(view.thingKey) == "string" then
    f.thing, f.text = view.thingKey, nil
  elseif view.search and view.search ~= "" then
    f.text = view.search
  end
end

-- Apply a view to the ACTIVE tab. A tab spec with `applyView` owns its group and sort (Holdings);
-- every other tab's go onto the History table, as they always did.
function B:ApplyView(view, scope)
  view = view or stockView(B:ActiveTab())
  self.activeFilter = {}
  local spec = B._tabSpec(B:ActiveTab())
  if spec and spec.applyView then spec.applyView(view) else applyTableState(view) end
  local dd = self._dd
  if dd then applyDropdowns(dd, view); self:SyncGroupControl() end   -- a tab with its own group keeps it
  -- The id filter's label (#55) is set BEFORE the box's text, so the box's own OnTextChanged echo of
  -- it is recognized (modules/BrowserFilterBar.lua onSearchText) and does not drop the filter.
  self._exactLabel = (type(view.thingKey) == "string" and view.search ~= "") and view.search or nil
  -- The client's SetText fires the box's OnTextChanged, whose onChange would apply the filter on its
  -- own, half-built (PL-R-LootHistory, the audit's T1a): the view's text is resolveInto's, below, and
  -- the SetCharSet after it is the one refresh, so the echo is ignored while the view goes on.
  self._applyingView = true
  if self._search then self._search:SetText(view.search or "") end
  self._applyingView = nil
  resolveInto(self.activeFilter, view)
  -- Character scope resets to `scope`: "all", an explicit selection set (a parked tab's, P11), or
  -- by default "current". SetCharSet also calls ApplyFilter, so it is the single refresh that
  -- paints all the filter fields set just above.
  if scope == "all" then
    self:SetCharSet(nil)
  elseif type(scope) == "table" then
    self:SetCharSet(scope)
  else
    local ck = currentKey()
    self:SetCharSet(ck and { [ck] = true } or nil)
  end
end

-- ── The idle warm-up (PL-R-LootHistory, the audit's IDLE + STEP 9) ──────────────────────────────
-- A few seconds after the loading screen, out of combat, once a session (the library's idle queue,
-- NS.WhenIdle, queued at OnEnable), a stepper reads WARM_ROWS rows a step into the storage estimate,
-- then into the option sets, then, while the window has never been built, into History's opening
-- list (BrowserTable:BeginWarmList / WarmList, under the opening view's sort and group). The first
-- open then finds all three and binds. Paused in combat, latched to the addon, never in the frame of
-- the login, the loading screen or the fight's end.
B.WARM_ROWS = 2000
local warmStage = 0

local function warmStep()
  local DB, BT = NS.Database, NS.BrowserTable
  if warmStage == 1 then
    if DB:WarmStorage(B.WARM_ROWS) then warmStage = 2 end
    return false
  end
  if warmStage == 2 then
    if B._warmDistinct(B.WARM_ROWS) then warmStage = 3 end
    return false
  end
  if B:GetWindow() or not BT then return true end   -- a built window keeps its own list
  return BT:WarmList(B.WARM_ROWS)
end

--- One warm-up step, by hand (tests/perf_budget_scenarios.lua's `browserWarm` check drives it).
B._WarmStep = warmStep

--- Start the warm-up (NS.WhenIdle's job). Answers whether a stepper took it; without the library
--- there is none, and the first open does the work as it always did.
function B:StartWarm()
  if NS.IsStoodDown and NS.IsStoodDown() then return false end
  warmStage = 1
  local BT = NS.BrowserTable
  if BT and not B:GetWindow() then
    local view = initialFor("History")
    applyTableState(view)
    BT:BeginWarmList(parkedFilter("History"))
  end
  -- `announce` / `host` (LibKa0s-Stepper-1.0 minor 2, LN-AD-LootHistory): the warm-up is load-time
  -- work, so the library's announcer prints its start and end lines under this addon's host
  -- (core/LifecycleSetup.lua NS.AnnounceHost, which names the job "History").
  B._warmStepper = B._warmStepper or NS.NewStepper({ name = "LootHistory.Warm", step = warmStep,
    announce = "historyWarm", host = NS.ANNOUNCE_HOST })
  return B._warmStepper ~= nil and B._warmStepper:Start() or false
end

-- The filter bar's Save / Reset / Clear (P11): each acts on the ACTIVE tab alone.
--   Save  stores the tab's current state as its saved view (profile.savedViews[tab]).
--   Reset deletes the tab's saved view and applies its stock view.
--   Clear returns the tab's filters/group/sort to its saved view, or its stock view when it has
--         none; the saved slot is kept. The Timeline's remembered thing and Total only are not
--         filters and are untouched by Clear (it never applies them from a view).
-- Test mode is session-only and never writes a saved view (Save refuses), and its Reset and Clear
-- both land on the stock view over every character without writing.
function B:SaveView()
  if not (NS.db and NS.db.profile) then return end
  if previewing(B:ActiveTab()) then
    print("test mode is a preview: the view was not saved.")
    return
  end
  local p = NS.db.profile
  if type(p.savedViews) ~= "table" then p.savedViews = {} end
  local v = self:CaptureView()
  -- The Open in Loot History id filter is transient (#55): a saved view keeps the item's plain name
  -- as an ordinary substring search instead of the "(exact)" label and the key.
  if v.thingKey then
    local d = NS.Holdings and NS.Holdings.Describe and NS.Holdings:Describe(v.thingKey)
    v.thingKey, v.search = nil, (d and d.name) or ""
  end
  p.savedViews[B:ActiveTab()] = v
  NS.Format("%s view saved as default.", B:TabTitle(B:ActiveTab()))
end

-- `silent` suppresses the chat line when called programmatically; the filter-bar Reset button
-- calls it with no argument and keeps the message.
function B:ResetView(silent)
  local p = NS.db and NS.db.profile
  local testMode = previewing(B:ActiveTab())
  if p and not testMode and type(p.savedViews) == "table" then
    p.savedViews[B:ActiveTab()] = nil
    if next(p.savedViews) == nil then p.savedViews = nil end
  end
  self:ApplyView(stockView(B:ActiveTab()), scopeFor(B:ActiveTab()))
  if not silent then
    NS.Format("%s view reset to stock defaults.", B:TabTitle(B:ActiveTab()))
  end
end

-- Clear returns the active tab's filters/group/sort to its saved view (its stock view when it has
-- none; the saved slot is kept), and the player scope to the tab's opening scope: the current
-- player, every character on Holdings (R9-LH1) and in test mode. See SaveView above.
function B:ClearFilters()
  self:ApplyView(initialFor(B:ActiveTab()))
end

-- The Open in Loot History binding's press (#34, D28): History opened on the Holdings tab. Given an
-- item id, the tab narrows to exactly that item by its id (#55: a name in Search would also list
-- every item whose name contains it, Thick Leather Ammo Pouch under Thick Leather), Search reads
-- "<name> (exact)", and typing in Search, Clear or Reset go back to the ordinary substring search.
-- Its row is opened (every holder's copy under a holder group mode), never toggled, so a row already
-- open stays open. The tab's other filters could hide
-- the item (a quality or type pick, or the Current character scope when only an alt or the warband
-- holds it), so they are cleared and the scope widened to every character; its group and sort stay.
-- With no id the tab opens as it was. Show refuses while stood down or hidden by the visibility
-- setting; answers whether the tab opened.
B.EXACT_SUFFIX = " (exact)"

function B:ShowHolding(itemID)
  self:Show()
  self:SelectTab("Holdings")
  if B:ActiveTab() ~= "Holdings" then return false end
  if type(itemID) ~= "number" then return true end
  local key = "i:" .. itemID
  local d = NS.Holdings and NS.Holdings.Describe and NS.Holdings:Describe(key)
  if d and d.name then
    local view = self:CaptureView()
    for i = 1, #VIEW_FILTERS do view[VIEW_FILTERS[i][1]] = {} end
    view.date, view.search, view.thingKey = "all", d.name .. B.EXACT_SUFFIX, key
    self:ApplyView(view, "all")
  end
  if NS.HoldingsTab and NS.HoldingsTab.ExpandThing then NS.HoldingsTab:ExpandThing(key) end
  return true
end

-- Route the Export button to the active tab's modal (issue #15), titled after the tab ("Export
-- Loot: Insights", #60). Every exporting tab's spec carries `export(title)` (History its loot rows, Insights
-- the analytics summary off the SAME shared filter, LibKa0s#122); a tab without one exports nothing.
function B:OpenExport()
  local title = "Export " .. B:TabTitle(B:ActiveTab())
  local s = B._tabSpec(B:ActiveTab())
  if s and s.export then return s.export(title) end
end
