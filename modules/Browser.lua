local addonName, NS = ...
NS.Browser = NS.Browser or {}
local B = NS.Browser
local frame
local print = NS.Print   -- secret-safe, [LH]-prefixed shared printer (events-frames-taint-§8)
local L = NS.L           -- locales/enUS.lua: the test-mode badge and strip strings route through it

-- The window GEOMETRY this addon owns: every height the layout is measured from. No color is here.
-- The window's look is the player's skin (the Skin tab; core/SkinSetup.lua's NS.Skin, over
-- LibKa0s-Skin-1.0): the edge, the title bar, the close control, the tab labels and
-- underline, the bar's buttons and the footer all read its tokens and follow a skin switch with no
-- reload. Ka0s Default is the look this window always had.
local SKIN = {
  titleBarH   = 30,
  tabStripH   = 26,
  contentGap  = 14,    -- vertical spacing between the tab strip and the pane content
  defaultH    = 700,   -- opening height — shows the full Insights view without scrolling
  minH        = 460,   -- minimum height (content scrolls below this)
}
B.SKIN = SKIN

-- ── Toolbar geometry (single source of truth) ──────────────────────────────────
-- The filter bar's controls are MEASURED, not fixed: modules/BrowserFilterBar.lua sizes every
-- control from the widest label it can show, so no label wraps, and B:ToolbarSpan answers the span
-- those widths need (row 2's eight dropdowns, or row 1's Group + Direction + a minimum Search if
-- that is ever wider; the floor widths until the bar is built). The window floor adds an 8px gap,
-- Export's EXPORT_MIN and the 12px pane margins, so at the toolbar floor row 2 fits exactly at its
-- base widths. Wider than that, B:LayoutFilterBar scales every row-2 control by one ratio so the
-- bar always ends 6px in from the right border, as it starts on the left (P6 Task 3).
local EXPORT_MIN  = 120                                                    -- Export never narrower than this
B._EXPORT_MIN = EXPORT_MIN   -- Export's base width in the filter bar's layout
local BAR_INSET   = 6        -- the filter bar host's left and right inset (EnsureFrame)

-- Minimum (and default-open) window width: the wider of the column-derived table floor
-- (BrowserTable:MinFrameWidth) and the toolbar-fit floor (the dropdown span + an 8px gap + a
-- minimum Export + 12px pane margins), or the widest shared sub header row (#60). Shared by
-- EnsureFrame and the resize grip.
local sharedRowWidth   -- forward: the tab strip section below
function B:MinWidth()
  local colW = (NS.BrowserTable and NS.BrowserTable.MinFrameWidth and NS.BrowserTable:MinFrameWidth())
    or 822
  return math.max(colW, self:ToolbarSpan() + 8 + EXPORT_MIN + 2 * BAR_INSET, sharedRowWidth() + 2 * BAR_INSET)
end

-- Wear the shared Ka0s window edge. Every value this used to spell out — the WHITE8x8 backdrop at
-- edgeSize 1 with 1px insets, the {0.06,0.06,0.08,0.92} fill, the black border, the
-- {0.24,0.24,0.27,0.85} inner highlight and divider, the {1,0.82,0} title — is Core.SKIN, byte for
-- byte, and Core.ApplySkin makes the same calls in the same order, including building the
-- inner-border child exactly once. Delegated rather than restated so a re-skin lands on every Ka0s
-- window at once (standalone-windows).
--
-- NS.ApplySkin is core/CoreSetup.lua's seam: the library's on a working install, and that file's
-- own pre-library copy when libs/LibKa0s is missing, so the window wears the same edge either way.
-- Guarded anyway, because this is the only file that skins a frame this addon owns. The seam is
-- kept as a method because four windows reach the edge through it — EnsureFrame here, both export
-- copy windows (modules/Export.lua) and the debug console (core/DebugLogSetup.lua's applySkin).
-- `skin` is forwarded even though nothing in this addon passes one today. A forwarder must carry
-- every argument its target takes (anti-patterns #64): lib.ApplySkin(frame, skin) accepts an
-- override table, and a one-argument passthrough drops it silently -- the call still runs, the
-- window still gets an edge, and the override simply never arrives.
--
-- With no `skin` the frame goes to the skin's Shell (NS.Skin.Shell, LibKa0s-Skin-1.0): the same
-- Core.ApplySkin call on Ka0s Default, object for object, and the player's skin otherwise; the
-- frame is recorded for this addon's owner, so a skin switch repaints it live. `opts` is Shell's
-- (`noTopBar` for a window whose title bar paints its own fill). No window here asks for Shell's
-- `bottomBar`: the History footer is the library's W.Footer, which has no fill (AD-89-LH).
-- A caller's own `skin` table still reaches NS.ApplySkin, as before: it overrides the skin.
-- Degraded, NS.Skin.Shell is core/SkinSetup.lua's, which routes to NS.ApplySkin.
function B:ApplySkin(f, skin, opts)
  if skin ~= nil then
    if NS.ApplySkin then NS.ApplySkin(f, skin) end
    return
  end
  if NS.Skin then NS.Skin.Shell(f, opts) elseif NS.ApplySkin then NS.ApplySkin(f) end
end

-- The close control every window this addon owns wears -- the History browser, the export modal
-- and the export copy window. It is Core's, reached through core/CoreSetup.lua's NS.MakeCloseButton
-- so the addon folder name is passed and the shared `close` mark is what draws; on an install
-- missing LibKa0s the same seam answers with the 24x24 class-colored multiplication sign this
-- addon drew before, which is the degraded look and not a second design.
--
-- Kept as a method rather than retired because three call sites and docs/browser.md name it, and
-- because it is the one place to change if this addon ever wants a different control again.
function B:MakeCloseButton(parent, onClick)
  if not NS.MakeCloseButton then return nil end
  return NS.MakeCloseButton(parent, onClick)
end

-- The title-bar marks of every window this addon owns, the History browser and the export modal
-- (AD-86-LH, LibKa0s#86; standalone-windows *Title-bar controls*, standard v2.113.0): W.HeaderButtons
-- through core/WidgetsSetup.lua's NS.MakeHeaderButtons, left to right settings · close (the close alone on a companion), the close
-- still B:MakeCloseButton's (the one wrapper) and the settings mark opening this addon's settings
-- through the launcher's registered opener. `companion` true marks a companion window (the export
-- modal, which belongs to the History browser): W.HeaderButtons' `companion = true` (WidgetsHeader 2,
-- LibKa0s v1.112.0) builds the close alone, with no settings mark and no waiver reason
-- (standalone-windows, *Settings is on every window but a companion*, standard v2.119.0; FB-LH-01).
-- `extras` are W.HeaderButtons' own, left of the settings mark: the History window passes its lock
-- (AF-HDR-LH). On a degraded install (no HeaderButtons) the close alone, 6 px in from the bar's
-- right, as before. Sets `win.closeButton`, `win.settingsButton` (nil on a companion),
-- `win.lockButton` (the `lock` extra, if any), `win.farmButton` (the `farm` extra, if any) and answers the S.Header `right` list (outermost first).
-- `settings`, optional, is the gear's own opener for a window whose settings are its own page (the
-- farm windows open the Farm page, standalone-windows *Settings is on every window but a companion*);
-- nil keeps the launcher's registered opener (the History window).
-- `minimize`, optional, is W.HeaderButtons' stock minimize mark (`spec.minimize`, WidgetsHeader 5;
-- standalone-windows *The minimize mark*, standard v2.132.0, MIN-LH): `{ get, onClick }`, inward of
-- the settings mark, recorded as `win.minimizeButton`. The window's fold turns its face (B.FoldFace).
function B:MakeTitleMarks(bar, win, onClose, companion, extras, settings, minimize)
  local hb = NS.MakeHeaderButtons and NS.MakeHeaderButtons(bar, {
    close = onClose, frame = win, companion = companion == true or nil, extras = extras, settings = settings,
    minimize = minimize,
    makeClose = function(parent, onClick) return B:MakeCloseButton(parent, onClick) end,
  })
  if hb then
    win.closeButton, win.settingsButton = hb.close, hb.settings
    win.minimizeButton = hb.minimize
    win.lockButton = hb.extras and hb.extras.lock
    win.farmButton = hb.extras and hb.extras.farm
    return hb.right
  end
  local close = B:MakeCloseButton(bar, onClose)
  if close then close:SetPoint("RIGHT", bar, "RIGHT", -6, 0) end
  win.closeButton = close
  return { close }
end

-- The History window's lock mark (AF-HDR-LH; standalone-windows *Which marks a window owes*, standard
-- v2.115.0: a primary window's header carries close, settings and lock). The catalog's `lock` while
-- locked and `unlock` while not, its tooltip what a click does. The click runs `/lh history unlock`
-- or `/lh history lock` (#50, F67: History's own lock, not the Master controls lock-all row), and they
-- write `settings.windowLocked` through the single seam; that row's onChange (SETTINGS_CHANGED) repaints the mark through
-- B:OnSettingsChanged, as B:AdoptProfile does on a profile switch. W.HeaderButtons evaluates `icon`
-- and `tip` once, at build, so the repaint is the host's.
local function lockFace()
  if B:IsLocked() then return "lock", NS.L["Unlock the window"] end
  return "unlock", NS.L["Lock the window"]
end

--- The History window's `lock` extra, painted for the lock as it stands now.
local function lockExtra()
  local icon, tip = lockFace()
  return { key = "lock", icon = icon, tip = tip, onClick = function() B:ToggleLock() end }
end

--- The farm windows' settings mark (the panel, Details and Summary, #39): the Farm page, every row
--- those windows read (OptionsRegistry minor 4 opens a page by its key, settings/Panel.lua).
function B.OpenFarmSettings()
  local O = NS.Options
  if O and O.OpenOptionsPanel then O.OpenOptionsPanel("Farm") end
end

-- The History window's farm session mark (#39, farm spec §8, D21): the Phosphor `ph:timer` stopwatch (owner, 2026-11-28), left of
-- the lock. A click runs the bare `/lh farm` verb through NS.RunVerb, so the feature-verb gate and the
-- companion panel's toggle are the verb's own. The icon and the tip never change; its rest tint is
-- the farm clock's state (feedback round F6; #45 F50), which NS.FarmPanel:PaintStateMarks sets.
local function farmExtra()
  return { key = "farm", icon = "ph:timer", tip = NS.L["Farm session: shows or hides the panel."],
    onClick = function() if NS.RunVerb then NS.RunVerb("farm") end end }
end

--- Flip History's own lock through its verb: `/lh history unlock` while locked, `/lh history lock`
--- while not (#50, F67).
function B:ToggleLock()
  if NS.RunVerb then NS.RunVerb("history", B:IsLocked() and "unlock" or "lock") end
end

--- Repaint one header mark's art (catalog `icon`) and tooltip; a no-op with no mark. W.HeaderButtons
--- evaluates both once, at build, so a mark whose face follows a state is repainted by its host.
--- The art goes through the mark's own SetArt (WidgetsHeader minor 3, RV124A-LH), which owns the
--- texture and keeps GetArt truthful; a WidgetsHeader 2 mark, which has none, gets the texture.
function B:PaintMark(mark, icon, tip)
  if not mark then return end
  if type(mark.SetArt) == "function" then
    mark:SetArt(icon)
  else
    local path = NS.Icon and NS.Icon(icon)
    if mark.icon and path then mark.icon:SetTexture(path) end
  end
  mark.__tip = tip
  -- The library reads __tip only on hover, so a tooltip already open on this mark is rewritten now.
  local gt = GameTooltip
  if gt and type(gt.IsOwned) == "function" and gt:IsOwned(mark) then
    local enter = mark:GetScript("OnEnter")
    if enter then enter(mark) end
  end
end

--- Repaint `mark` (any window's lock extra) for the lock as it stands.
function B:PaintLockMarkOn(mark)
  local icon, tip = lockFace()
  B:PaintMark(mark, icon, tip)
end

--- Repaint the History window's lock mark for the lock as it stands; a no-op with no mark.
function B:PaintLockMark()
  local f = B:GetWindow()
  B:PaintLockMarkOn(f and f.lockButton)
end

-- ── Window position/size persistence ──────────────────────────────────────────
-- settings.window = { point, x, y, w, h } relative to UIParent.
--
-- NOTE: settings.window and savedViews (see savedViewOrStock, modules/BrowserViews.lua) are named non-setting state
-- (architecture-§5): no control chooses them and no row addresses them, so this module owns them and
-- writes them directly rather than through Schema:Set. Every writer and the act that reaches it are
-- named in docs/ARCHITECTURE.md → Settings schema; a new writer goes on that list too.

-- Forward: the fold's state and its expanded height (the fold section below).
local folded, expandedHeight

-- `rel` is the UIParent point the window is anchored to, when it is not `point` itself: a fold pins
-- the window by its top edge (B.PinTop) without moving it, so a CENTER window reads TOP to CENTER. A
-- folded window saves the height it expands to, never its title bar's (MIN-LH: a fold never
-- changes the saved size).
local function SaveWindow()
  if not frame then return end
  -- A drag's release re-anchors the window to the screen point nearest it (BOTTOMRIGHT low on the
  -- screen), measured on the folded bar; pinned by its top first, the saved point is the expanded
  -- window's own, so a /reload does not open it a body's height higher (LH-M6REV).
  if folded() then B.PinTop(frame) end
  local point, _, rel, x, y = frame:GetPoint(1)
  NS.db.profile.settings.window = {
    point = point, rel = rel ~= point and rel or nil, x = x, y = y,
    w = frame:GetWidth(), h = folded() and expandedHeight() or frame:GetHeight(),
  }
end

local function RestoreWindow()
  local w = NS.db and NS.db.profile.settings.window
  frame:ClearAllPoints()
  if w and w.point then
    frame:SetPoint(w.point, UIParent, w.rel or w.point, w.x or 0, w.y or 0)
    if w.w and w.h then
      frame:SetSize(math.max(B._minW or 0, w.w), math.max(B._minH or 0, w.h))
    end
  else
    -- Default (fresh install / after a settings reset): dead-center of the screen, H and V.
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
  -- The client's OnSizeChanged re-lays the filter bar out too; this covers a size that did not
  -- change (and is a no-op then).
  B:LayoutFilterBar(frame:GetWidth() - 2 * BAR_INSET)
end

-- ── Tabs ──────────────────────────────────────────────────────────────────────
-- A registry, not a hard-coded pair (timeline-ledger spec §8.0): each tab is a spec its owning
-- module registers -- { name, order, build(pane), refresh(), export(title), filters, suggest(text),
-- pick(item) }, plus the optional view hooks `stock` (fields laid over the stock view),
-- `captureView(v)` and `applyView(view)` (the tab's own fields, P11). The filter bar and footer are
-- shared window chrome (EnsureFrame, issue #13); a pane holds only its view, and each tab keeps its
-- own filter state on that one bar (see "Per-tab views" in modules/BrowserViews.lua).
--
-- SUB HEADERS (#60, docs/browser.md *Headers and sub headers*). Tabs can share one header button:
-- B:RegisterHeader declares it and a spec's `parent` names it. `headers` (modules/BrowserHeaders.lua,
-- pure) knows which tab sits under which button. `lastTab` is always a real tab, never a header's key.
local tabSpecs, tabOrder = {}, {}
local headers = NS.BrowserHeaders.New()
local lastTab = "History"   -- remembered within a session
-- Shared chrome heights; panes sit between the filter bar and the footer. The footer's is the
-- library's FOOTER.HEIGHT (24, NS.FooterHeight), read where it is published, never copied here
-- (standalone-windows' *Window chrome geometry*, AD-89-LH).
local FILTERBAR_H, FILTER_GAP = 46, 8
-- The sub header row: its height and the gap to the filter bar under it.
local SUB_H, SUB_GAP = 20, 6

function B:Tabs() local out = {}; for i, n in ipairs(tabOrder) do out[i] = n end; return out end
function B:ActiveTab() return lastTab end
-- What a tab's button, its Export title and its debug line call it: the spec's `label`, else its
-- name. The name is the tab's stable key (saved views, SelectTab, CurrentFilter), so a renamed tab
-- keeps its key and nobody's saved view moves (#60: "Insights" reads History, under Insights).
function B:TabLabel(name)
  local spec = tabSpecs[name]
  return (spec and spec.label) or headers:Label(name) or tostring(name)
end
--- The header `name` sits under, nil for a tab with a header button of its own.
function B:HeaderOf(name) return headers:Parent(name) end
--- `name` where its header is not in view (Export's title, the Save and Reset lines, the debug line):
--- "Insights: History", or the label alone for a tab under no header.
function B:TabTitle(name)
  local parent = headers:Parent(name)
  return (parent and B:TabLabel(parent) .. ": " or "") .. B:TabLabel(name)
end
--- How `name` shows its sub headers: "row" (their own row above the filter bar), "inline" (a spec's
--- `subInline`: in the filter bar's place, which is hidden), nil for a tab under no header.
function B:SubHeaderKind(name)
  if not headers:Parent(name) then return nil end
  return tabSpecs[name].subInline and "inline" or "row"
end
-- A registered tab's spec (nil for none): how modules/BrowserViews.lua reads the registry this file owns.
function B._tabSpec(name) return tabSpecs[name] end

-- Lazily let the owning module build its pane content the first time it's shown.
local function BuildPane(name)
  local pane = frame.panes[name]
  if not pane._built then pane._built = true; tabSpecs[name].build(pane) end
end

-- THE BODY OFFSET (AD-88-LH; preview-mode's *Where the strip sits*, standard v2.110.0). The mode
-- strip (test or simulation) is docked by the library directly under the title bar, and while one
-- shows everything below the title bar moves down by that strip's `BodyOffset()` (its own height):
-- the 1px divider the tab strip hangs from, the filter bar and every pane. 0 while none shows, and
-- always 0 on a degraded install, which builds no strip.
local function bodyOffset()
  for _, strip in ipairs({ frame.testStrip, frame.simStrip }) do
    if strip and strip:IsShown() and strip.BodyOffset then return strip:BodyOffset() end
  end
  return 0
end

-- Where the bands under the tab strip start for a tab of this sub header `kind` (B:SubHeaderKind),
-- `bodyOffset()` lower while a mode strip shows (LootHistory#36): the sub header row, the filter bar
-- and the pane. An own row pushes the last two down; a shared row stands where the filter bar was.
local function bodyTop(kind)
  local row = SKIN.titleBarH + SKIN.tabStripH + SKIN.contentGap + bodyOffset()
  if kind == "inline" then return row, row, row + SUB_H + FILTER_GAP end
  local bar = row + (kind == "row" and SUB_H + SUB_GAP or 0)
  return row, bar, bar + FILTERBAR_H + FILTER_GAP
end

-- Where the pane of the tab `name` sits: under its own bands and above the shared footer. Re-run on
-- every pane by relayBody.
local function anchorPane(name, pane)
  local _, _, top = bodyTop(B:SubHeaderKind(name))
  pane:ClearAllPoints()
  pane:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -top)
  pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, NS.FooterHeight())
end

-- A band across the window, `top` below its top edge.
local function anchorBand(host, top)
  if not host then return end
  host:ClearAllPoints()
  host:SetPoint("TOPLEFT",  frame, "TOPLEFT",   BAR_INSET, -top)
  host:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -BAR_INSET, -top)
end

-- Lay every band below the title bar out again at the current body offset: the divider (and the
-- tab strip under it), the sub header row, the filter bar and the panes. The strips' `onOffset` and
-- B:UpdateTestStrip call it, so a show or hide of a strip by either path moves the body.
local function relayBody()
  if not frame then return end
  local off = bodyOffset()
  local divider, titleBar = frame.dividerBar, frame.titleBar
  if divider and titleBar then
    divider:ClearAllPoints()
    divider:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", 0, -off)
    divider:SetPoint("TOPRIGHT", titleBar, "BOTTOMRIGHT", 0, -off)
  end
  local rowTop, barTop = bodyTop(B:SubHeaderKind(lastTab))
  anchorBand(frame.subHost, rowTop)
  anchorBand(frame.filterHost, barTop)
  for name, pane in pairs(frame.panes or {}) do anchorPane(name, pane) end
end

-- One content pane, filling between the shared filter bar and the shared footer.
local function CreatePane(name)
  local pane = CreateFrame("Frame", nil, frame)
  anchorPane(name, pane)
  pane:Hide(); frame.panes[name] = pane
end

-- The controls the active tab puts on a shared row (a spec's `bar`: `key`, `build(host)`,
-- `refresh()`, `minWidth`), right of its sub header buttons. Tabs with one `key` share one host, built
-- the first time one of them is opened; every other host hides.
local function showSubBar()
  local bar = B:SubHeaderKind(lastTab) == "inline" and tabSpecs[lastTab].bar or nil
  if bar and not frame.subBars[bar.key] then
    local host = CreateFrame("Frame", nil, frame.subHost)
    frame.subBars[bar.key] = host
    bar.build(host)
  end
  for key, host in pairs(frame.subBars) do host:SetShown(bar ~= nil and key == bar.key) end
  if not bar then return end
  local host = frame.subBars[bar.key]
  host:ClearAllPoints()
  host:SetPoint("TOPLEFT", frame.subHost, "TOPLEFT", frame.subUsed[headers:Parent(lastTab)] + NS.BrowserHeaders.BAR_GAP, 0)
  host:SetPoint("BOTTOMRIGHT", frame.subHost, "BOTTOMRIGHT", 0, 0)
end

-- The sub header row and the filter bar as the active tab wants them: the row with its header's
-- buttons on a child, the filter bar unless the row stands in its place; folded, neither (MIN-LH).
local function showSubRow()
  local kind, open = B:SubHeaderKind(lastTab), not folded()
  frame.subHost:SetShown(open and kind ~= nil)
  frame.filterHost:SetShown(open and kind ~= "inline")
  for header, set in pairs(frame.subTabs) do
    for name, tab in pairs(set) do
      tab:SetShown(header == headers:Parent(lastTab))
      if tab.on ~= (name == lastTab) then tab.on = name == lastTab; NS.Skin.SetTabSelection(tab, tab.on) end
    end
  end
  showSubBar()
end

--- Open a tab. `key` is a tab's name, or a header's key, which opens the child used last, else its first.
function B:SelectTab(key)
  local name = headers:Resolve(key)
  if not (frame and name) then return end
  -- Per-tab views (P11): the outgoing tab's live state is parked and the incoming tab's put on the
  -- shared bar before the tab's controls are grayed and its options rebuilt. A re-select of the
  -- active tab (Show) keeps what is on the bar.
  local timer = name ~= lastTab and NS.OpenTimer and NS.OpenTimer("tab " .. name, "transition")
  local kind = B:SubHeaderKind(lastTab)
  if name ~= lastTab then
    B._stashLive(lastTab)
    lastTab = name
    B._restoreLive(name)
  end
  headers:Used(name)
  B:ApplyTabFilters(name)
  for _, t in ipairs(tabOrder) do
    local active = (t == name)
    frame.panes[t]:SetShown(active and not folded())   -- a folded window shows no pane (MIN-LH)
  end
  for button, tab in pairs(frame.tabs) do NS.Skin.SetTabSelection(tab, button == (headers:Parent(name) or name)) end
  showSubRow()
  if B:SubHeaderKind(name) ~= kind then anchorBand(frame.filterHost, select(2, bodyTop(B:SubHeaderKind(name)))) end
  BuildPane(name)
  -- The Farm tab carries the farm part's Test mark, the others do not (#51, F77 review).
  B:UpdateTestStrip()
  -- Refresh the shown view against the shared filter, then the shared footer/DB size (issue #13).
  local bar = B:SubHeaderKind(name) == "inline" and tabSpecs[name].bar
  if bar and bar.refresh then bar.refresh() end
  if tabSpecs[name].refresh then tabSpecs[name].refresh() end
  B:UpdateFooter()
  B:UpdateDbSize()
  if timer then timer:Done() end
  if NS.State.debug and NS.Debug then NS.Debug("UI", "tab -> %s", B:TabTitle(name)) end
end

-- A tab button's width: TAB_W, or its label's own width and TAB_PAD when that is wider (#54: the
-- strip fits the minimum window in every skin's font; TabStripWidth pins it).
local TAB_W, TAB_PAD, TAB_GAP = NS.BrowserHeaders.BUTTON_MIN, 24, NS.BrowserHeaders.BUTTON_GAP
local function tabWidth(tab)
  local fs = tab.label
  local w = fs and ((fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or fs:GetStringWidth()) or 0
  return math.max(TAB_W, math.ceil(tonumber(w) or 0) + TAB_PAD)
end

-- One tab button for `key`, a header's or a tab's. The skin's Tab: backing, edge, underline and
-- label, repainted by the library on a switch; SelectTab moves the selection. The tokens are tab.*,
-- drawn for this backing, so tab.text reads on it in every skin (cause A1 of the full skinning run;
-- the look moves a little on Ka0s Default, which gains the backing).
local function makeTabButton(host, key, height, selected)
  local tab = CreateFrame("Button", nil, host); tab:SetSize(TAB_W, height)
  tab.label = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  tab.label:SetPoint("CENTER"); tab.label:SetText(B:TabLabel(key))
  tab:SetScript("OnClick", function() B:SelectTab(key) end)
  NS.Skin.Tab(tab, { text = tab.label, selected = selected })
  tab.on = selected   -- what showSubRow last painted a sub header as
  return tab
end

-- Lay `buttons` (by key) out left to right in `keys`' order on `host`: a missing one is built, one
-- whose key is gone is dropped. Answers the row's drawn width.
local function layoutRow(host, buttons, keys, height, selected)
  local x, kept = 0, {}
  for _, key in ipairs(keys) do
    kept[key] = true
    local tab = buttons[key] or makeTabButton(host, key, height, key == selected)
    buttons[key] = tab
    local w = tabWidth(tab)
    tab:SetWidth(w)
    tab:ClearAllPoints(); tab:SetPoint("LEFT", x, 0)
    x = x + w + TAB_GAP
  end
  for key, tab in pairs(buttons) do if not kept[key] then tab:Hide(); buttons[key] = nil end end
  return math.max(0, x - TAB_GAP)
end

-- The tab strip and the sub header row on the first call, then every header button and every header's
-- sub header buttons (a late tab re-flows them). Which sub headers show is showSubRow's.
local function LayoutTabButtons()
  local strip = frame.tabStrip
  if not strip then
    strip = CreateFrame("Frame", nil, frame)
    strip:SetPoint("TOPLEFT", frame.dividerBar, "BOTTOMLEFT", 6, -2)
    strip:SetPoint("TOPRIGHT", frame.dividerBar, "BOTTOMRIGHT", -6, -2)
    strip:SetHeight(SKIN.tabStripH)
    frame.tabStrip, frame.tabs = strip, {}
    frame.subHost = CreateFrame("Frame", nil, frame)
    frame.subHost:SetHeight(SUB_H); frame.subHost:Hide()
    frame.subTabs, frame.subUsed, frame.subBars = {}, {}, {}
  end
  strip.used = layoutRow(strip, frame.tabs, headers:Order(), SKIN.tabStripH, headers:Parent(lastTab) or lastTab)
  for _, name in ipairs(tabOrder) do
    local parent = headers:Parent(name)
    if parent then frame.subTabs[parent] = frame.subTabs[parent] or {} end
  end
  for header, set in pairs(frame.subTabs) do
    frame.subUsed[header] = layoutRow(frame.subHost, set, headers:Children(header), SUB_H, lastTab)
  end
end

sharedRowWidth = function() return headers:SharedRowWidth(tabSpecs, frame and frame.subUsed) end

--- The tab strip's drawn width (every button and the gaps between them), 0 before the window is built.
function B:TabStripWidth()
  return frame and frame.tabStrip and frame.tabStrip.used or 0
end

--- Lay the tab buttons out again at their labels' current widths: a skin's font moves them, so a
--- skin switch re-runs it.
function B:RelayoutTabs()
  if frame and frame.tabStrip then LayoutTabButtons(); showSubRow() end
end
if NS.Skin and NS.Skin.OnLooksChanged then NS.Skin.OnLooksChanged(function() B:RelayoutTabs() end) end

--- Declare a header button that owns no pane: `{ name, label, order }`. The tabs whose spec names it as
--- `parent` are its sub headers; it is drawn once it has one. Declared before its first child.
function B:RegisterHeader(spec) headers:AddHeader(spec) end

-- The tab names in header order, then in each header's own order.
local function reorder()
  tabOrder = {}
  for _, header in ipairs(headers:Order()) do
    for _, name in ipairs(headers:Children(header)) do tabOrder[#tabOrder + 1] = name end
  end
end

-- Meant for file load, before the window is built; a later call creates the pane + button on the spot.
-- `parent` puts the tab under a header (B:RegisterHeader), its `order` then among that header's tabs;
-- `subInline` and `bar` are its shared row (B:SubHeaderKind, showSubBar).
function B:RegisterTab(spec)
  headers:AddTab(spec.name, spec.parent, spec.order)
  tabSpecs[spec.name] = spec
  reorder()
  if frame then if not frame.panes[spec.name] then CreatePane(spec.name) end; B:RelayoutTabs() end
end

-- Test-only: drop a tab, its pane and its button; an active one falls back to History.
function B:_UnregisterTabForTest(name)
  headers:Remove(name)
  tabSpecs[name] = nil
  reorder()
  if lastTab == name then lastTab = "History" end
  B._forgetLive(name)
  if not frame then return end
  local pane = frame.panes[name]
  if pane then pane:Hide(); frame.panes[name] = nil end
  B:RelayoutTabs()
end

-- ── Filter bar ──────────────────────────────────────────────────────────────────
-- Compact custom dropdowns + search box matching the flat skin (no Blizzard UIDropDownMenu,
-- so the look stays consistent and there's no protected-call taint surface). All filter
-- changes write B.activeFilter and push it to BrowserTable:SetFilter; group-by drives
-- BrowserTable:SetGroupBy. A footer reports "Showing X of Y".

B.activeFilter = {}

-- THE DROPDOWNS ARE THE LIBRARY'S. Everything that used to stand here -- a MakeDropdown factory,
-- a FULLSCREEN_DIALOG singleton popup with pooled rows, a full-screen click-catcher and six
-- helpers, about two hundred lines -- is now LibKa0s-Widgets-1.0, reached through
-- core/WidgetsSetup.lua's NS.MakeDropdown / NS.CloseMenu. This file was where the widget was
-- written, and it was the third copy of it in the collection; the library carries the two seams
-- this addon's Character filter needs (`opt.isActive` and `dd.presets`, both new at Widgets minor
-- 4 and both ported upstream from here), so the adoption lost nothing. The one behavior that
-- lived here and has no library equivalent is `opt.icon`: a class icon is now folded into the
-- option's LABEL as inline markup, which the library measures (see charOptions in BrowserWidgets.lua).
--
-- NS.MakeDropdown answers nil on an install with no library, and BuildFilterBar
-- (modules/BrowserFilterBar.lua) refuses to draw rather than building dead controls -- see the
-- guard at the top of it.

-- The dropdown-option kit lives in modules/BrowserWidgets.lua, loaded directly above this file:
-- the quality tint, the Bound labels, `dataset`, `withAll` and the seven option builders. Bound here
-- as file-scope locals so the footer, RefreshFilterOptions and OnSettingsChanged call them as before.
local dataset = B._dataset
local sourceOptions, charOptions = B._options.source, B._options.char
local typeOptions, subtypeOptions = B._options.itemType, B._options.itemSubType
local zoneOptions, qualityOptions, boundOptions = B._options.zone, B._options.quality, B._options.bound

-- True while a simulation runs (modules/Sim.lua's NS.Sim, or its inert stub without the library).
local function simulating() return NS.Sim ~= nil and NS.Sim:IsActive() end

-- While a simulation runs the footer leads with where it stands (preview-mode's footer marker):
-- `Simulating: loot · step 2/3`, ahead of the usual count.
function B:UpdateFooter()
  if not self._footer then return end
  local shown = (NS.BrowserTable and NS.BrowserTable.matchCount) or 0
  local total = #dataset()
  local text = ("Showing %d of %d"):format(shown, total)
  if simulating() then
    local st = NS.Sim:Status()
    text = L["Simulating: %s \194\183 step %d/%d"]:format(tostring(st.scenario), st.pos or 0, st.total or 0)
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
  local bytes = (NS.Database and NS.Database.StorageStats and NS.Database:StorageStats().bytes) or 0
  self._dbFooter:SetText(("Database ~%s"):format(NS.Util.FormatBytes(bytes)))
end

-- Recompute the data-driven dropdowns (source/type/char/zone) from the current dataset.
function B:RefreshFilterOptions()
  local dd = self._dd
  if not dd then return end
  dd.bound:SetOptions(boundOptions())
  dd.quality:SetOptions(qualityOptions())
  dd.source:SetOptions(sourceOptions())
  dd.type:SetOptions(typeOptions())
  dd.subtype:SetOptions(subtypeOptions())
  -- The tab spec's option sources: `charSource` nil (History rows), "holders" (Timeline, Holdings)
  -- or "farm" (the Farm tab's saved sessions), and `zoneSource` nil or "farm" (farm spec §7.5).
  local spec = tabSpecs[lastTab]
  local mode = spec and spec.charSource or "history"
  local charOpts = charOptions(spec and spec.charSource)
  dd.char:SetOptions(charOpts)
  -- One Character control, three option sources: on a source switch, drop picks the new list lacks.
  if self._charMode ~= nil and self._charMode ~= mode then self:PruneCharSet(charOpts) end
  self._charMode = mode
  dd.zone:SetOptions(zoneOptions(spec and spec.zoneSource))
end

-- The two marks' words, colors and strip flavors: test mode's bright red badge and amber strip, and
-- the simulation's own cyan for both.
local TEST_MARK = { badge = "TEST MODE", color = { 1, 0.15, 0.15 }, kind = "test",
  strip = "TEST MODE: a sample loot history, not yours. Combat ends it." }
local SIM_MARK = { badge = "SIM", color = { 0.3, 0.8, 1 }, kind = "sim",
  strip = "SIM: an invented world drives the real capture. Nothing is saved. /lh sim stop ends it." }

-- The strip that marks a mode: the simulation's own strip, or test mode's. nil on a degraded install.
local function modeStripFor(sim)
  if sim then return frame.simStrip end
  return frame.testStrip
end

-- The preview marks (preview-mode): one strip per mode docked directly under the title bar
-- (LootHistory#36, AD-88-LH), the library's amber test flavor or its cyan simulation flavor
-- (LootHistory#37), and the badge beside the window title, which is drawn only when the mode's strip
-- does not exist (a degraded install; the header-word rule, standard v2.87.0). Folded (MIN-LH), the
-- mode's word in the title bar is the fold's own marker (FF-3: W.Fold's `spec.marker`, LibKa0s
-- v1.134.0 WidgetsHeader 6), never this badge. The modes exclude each
-- other (modules/Sim.lua refuses a start in test mode; BrowserTable refuses test mode while one
-- runs), so at most one strip shows. A strip takes room, so the body below the title bar moves down
-- by its BodyOffset while it shows and back up when it goes (relayBody).
-- A Sim listener (modules/SimPanel.lua) calls this on every simulation transition. The farm tabs
-- show the farm part's sample (#51, F77), so on them the farm part alone turns the strip on
-- too; B:SelectTab and B:OnFarmSampleChanged call this, so the mark follows the tab and the part.
local function testShown()
  if NS.BrowserTable and NS.BrowserTable.testMode then return true end
  return B.FARM_TABS[lastTab] == true and NS.State ~= nil and NS.State.testFarm ~= nil
end

-- Show the test strip and the sim strip (whichever are built): `on` the window marks a mode, `sim` a
-- simulation runs, `down` the window is folded (no strip then).
local function showModeStrips(on, sim, down)
  if frame.testStrip then frame.testStrip:SetShown(on and not sim and not down) end
  if frame.simStrip then frame.simStrip:SetShown(on and sim and not down) end
end

function B:UpdateTestStrip()
  if not (frame and frame.testBadge) then return end
  local sim = simulating()
  local on = sim or testShown()
  local mark = sim and SIM_MARK or TEST_MARK
  local strip = modeStripFor(sim)
  -- Folded (MIN-LH), the strip goes with the body and the fold's marker says the mode in the title
  -- bar (preview-mode, *A minimized window keeps a marker*; FF-3). The badge is the degraded word
  -- alone: no strip for the mode, and never beside the fold's word.
  local down = folded()
  frame.testBadge:SetText(L[mark.badge])
  frame.testBadge:SetTextColor(mark.color[1], mark.color[2], mark.color[3])
  frame.testBadge:SetShown(on and strip == nil and not down)
  showModeStrips(on, sim, down)
  if frame.fold and frame.fold.RefreshMarker then frame.fold:RefreshMarker() end
  relayBody()
end

-- Reset the persisted window geometry (named non-setting state, see the NOTE above SaveWindow) and recenter the
-- live frame. Reached from the Master controls "Reset position" button. "Reset all settings" does not
-- call it: the geometry lives in the profile, and the profile reset brings it back (options-ui-§12).
function B:ResetWindow()
  if NS.db and NS.db.profile and NS.db.profile.settings then
    NS.db.profile.settings.window = {}
  end
  if frame then
    frame:ClearAllPoints()
    RestoreWindow()   -- empty geometry → RestoreWindow centers the frame
    B:ApplyFold(true) -- a folded window stays folded, pinned by its top where it now sits
  end
end

--- The History window's half of the profile adopt path (NS.OnProfileEvent, core/LootHistory.lua).
--- Everything the window draws from the profile is re-read from the NEW one: its geometry, the
--- active tab's saved view (or its stock view when the profile has none; every other tab's parked
--- state is forgotten, so each opens on the new profile's view when next shown), its row height and
--- its chrome. A
--- window that was never built has nothing to re-read; its first build reads the new profile.
--- Test mode keeps its stock view: the preview is session state, not the profile's.
function B:AdoptProfile()
  -- The farm panel (#39) first, built or not: it re-reads its geometry, minimized state, lock mark,
  -- chrome and visibility from the new profile (it answers at once when it was never built).
  if NS.FarmPanel and NS.FarmPanel.AdoptProfile then NS.FarmPanel:AdoptProfile() end
  if NS.FarmDetails and NS.FarmDetails.AdoptProfile then NS.FarmDetails:AdoptProfile() end
  -- The new profile's locks onto both corner grips, built or shown or not (R8B-GRIP).
  if NS.SyncResizeGrips then NS.SyncResizeGrips() end
  if not frame then return end
  frame:ClearAllPoints()
  RestoreWindow()
  -- The new profile's folded state, laid over the geometry just restored (MIN-LH).
  B:ApplyFold(true)
  if not (NS.BrowserTable and NS.BrowserTable.testMode) then
    B._forgetLive()
    self:ApplyView(B._savedViewOrStock(), "current")
  end
  if NS.BrowserTable and NS.BrowserTable.Bind then NS.BrowserTable:Bind() end
  B:ApplyChrome(frame, NS.db.profile.settings.windowScale)
  B:PaintLockMark()
  B:ApplyVisibility()
end
-- Attach the virtualized History table to its pane (issue #13: the pane now holds only the table;
-- the filter bar + footer are shared chrome). The table reads B.activeFilter through
-- BrowserTable.filter, already set by the shared bar's ApplyView.
function B:BuildTable(pane)
  local host = CreateFrame("Frame", nil, pane)
  host:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
  host:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
  if NS.BrowserTable and NS.BrowserTable.Attach then
    NS.BrowserTable:Attach(host)
  end
end

-- The built-in tabs. History's filter push stays ApplyFilter's unconditional half (the footer needs it).
-- Both offer the item and currency names their rows hold, and a pick puts the name in Search
-- (B.SuggestNames / B.PickName, modules/BrowserFilterBar.lua, which loads after this file).
B:RegisterTab{ name = "History", order = 10,
  suggest = function(text) return B.SuggestNames(text) end,
  pick = function(item) B.PickName(item) end,
  build = function(pane) B:BuildTable(pane) end,
  -- The table alone: SelectTab's ApplyTabFilters has rebuilt the options (PL-R-LootHistory).
  refresh = function() if NS.BrowserTable and NS.BrowserTable.Refresh then NS.BrowserTable:Refresh() end end,
  -- The loot rows, every column; CSV and TSV only, since some 60 columns read as nothing in Markdown
  -- or a padded text table (LibKa0s#122). All Data is gathered in steps (Database ExportBegin /
  -- ExportStep through E.Prepared) behind the modal's Preparing state, and its text is written a step
  -- a frame by the library's job (LibKa0s#159); Current View hands the rows the table already holds.
  export = function(title) return NS.Export:Open({ title = title, formats = { "csv", "tsv" },
    prepare = { allData = NS.Export.HistoryPrepared() },
    providers = { currentView = function()
        return (NS.BrowserTable and NS.BrowserTable.OrderedFilteredRecords
          and NS.BrowserTable:OrderedFilteredRecords()) or {}
      end } }) end }
-- One Insights tab (#60) over History (this pane, key still "Insights", so its saved views, every
-- CurrentFilter("Insights") and the [Insights] debug lines need no migration) and Farm
-- (modules/FarmInsightsView.lua). The header's own key is not a tab's.
B:RegisterHeader{ name = "InsightsGroup", label = L["Insights"], order = 20 }
B:RegisterTab{ name = "Insights", label = L["History"], parent = "InsightsGroup", order = 10,
  suggest = function(text) return B.SuggestNames(text) end,
  pick = function(item) B.PickName(item) end,
  build = function(pane) if NS.Analytics and NS.Analytics.Attach then NS.Analytics:Attach(pane) end end,
  refresh = function() if NS.Analytics and NS.Analytics.Refresh then NS.Analytics:Refresh() end end,
  -- The analytics summary off the same filter, in all four formats (LibKa0s#122). Both data sets read
  -- the whole history, so both are gathered in steps (Database StatsBegin / StatsStep / StatsResult
  -- through E.Prepared, LibKa0s#159) behind the modal's Preparing state.
  export = function(title) return NS.Export:Open({ title = title,
    prepare = { allData = NS.Export.StatsPrepared(function() return {} end),
                currentView = NS.Export.StatsPrepared(function() return B:CurrentFilter("Insights") end) },
    table = function(stats) return NS.Export:InsightsTable(stats) end }) end }

-- ── The fold: the window collapses to its title bar (MIN-LH) ──────────────────────────────────
--
-- standalone-windows *The minimize mark* (standard v2.132.0; LibKa0s#137 and #139; the owner's
-- rulings D1 to D9 of 2026-12-14, Ka0sAddonsCommonTasks docs/2026-12-13-ISSUE_BATCH/
-- M6_MINIMIZE_ROLLOUT.md). The title bar carries W.HeaderButtons' stock minimize mark, inward of
-- the settings mark (farm · lock · minimize · settings · close), and ONE LibKa0s fold
-- (NS.MakeFold, W.Fold) collapses the window to its title bar and back: the tab strip, the filter bar
-- and the footer are its `body`, the grip (in the footer) its `grip`, and `onFold` below lays what is
-- this window's alone, the panes, the mode strip and the height.
--
--   * THE STATE IS THE PROFILE'S, like the lock: `settings.windowFolded`, a skipRender row the mark
--     writes through Schema:Set (B:SetFolded). Its onChange re-lays the window (B:ApplyFold), so
--     `/lh set settings.windowFolded true` folds it too; a profile switch re-lays it from the new
--     profile (B:AdoptProfile). A profile stored before the row reads nil, expanded.
--   * A FOLD NEVER CHANGES THE SAVED SIZE OR POSITION. `resize = false`: the fold sets no height, so
--     `onFold` does, pinning the window by its top edge first (B.PinTop), so the title bar stays
--     where it is. Nothing is saved: a title-bar drag while folded saves the height the window
--     expands to (SaveWindow), the grip is hidden, and its release saves nothing while folded.
--   * THE MARK IS NOT ATTACHED TO THE FOLD (Multi Meters' lesson, modules/Window_Placement.lua):
--     the mark is built from `get` and `onClick`, and `onFold` turns its face only when the state
--     changed, so a re-lay paints nothing.
--   * No secure children: the window folds in combat (`secure` is left unset).

--- Pin `f` by its top edge where it already is: its one anchor becomes the TOP point of the same
--- side (CENTER becomes TOP, LEFT becomes TOPLEFT, BOTTOMRIGHT becomes TOPRIGHT) on the same UIParent
--- point, the offset moved by the part of its height above the old point. Nothing moves on screen; a
--- height set after it grows or shrinks the window under its title bar. Anchors nothing where the
--- frame cannot say where it is.
function B.PinTop(f)
  if not (f and f.GetPoint) then return end
  local point, rel, relPoint, x, y = f:GetPoint(1)
  local h = f:GetHeight()
  if type(point) ~= "string" or type(x) ~= "number" or type(y) ~= "number" or type(h) ~= "number" then return end
  local v = point:match("^TOP") or point:match("^BOTTOM")
  if v == "TOP" then return end
  local side = point:sub(#(v or "") + 1)
  if side == "CENTER" then side = "" end
  local above = (v == "BOTTOM") and h or h / 2
  f:ClearAllPoints()
  f:SetPoint("TOP" .. side, rel, type(relPoint) == "string" and relPoint or point, x, y + above)
end

--- Turn a window's minimize mark to `down` (its face and tip); a no-op with no mark.
function B.FoldFace(mark, down)
  if mark and type(mark.SetMinimized) == "function" then mark:SetMinimized(down and true or false) end
end

--- The History window's folded height: its title bar and the 1 px edge above and below it.
local function foldHeight() return SKIN.titleBarH + 2 end

folded = function() return frame ~= nil and frame.foldLaid == true end

--- The height the window expands to: the saved one, else the height the last fold left, else the
--- default; never under the floor.
expandedHeight = function()
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  local w = s and s.window
  local h = type(w) == "table" and tonumber(w.h) or nil
  h = h or (frame and frame.expandedH) or SKIN.defaultH
  return math.max(B._minH or 0, h)
end

--- Whether the profile has the History window folded (`settings.windowFolded`).
function B:IsFolded()
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  return (s ~= nil and s.windowFolded == true) and true or false
end

-- The fold's height: folding keeps the expanded height (when taller than the fold) and pins the top
-- at the fold height; expanding from a laid fold (`was`) pins the top at the expanded height.
local function foldResize(f, down, was)
  if down then
    local h = tonumber(f:GetHeight())
    if h and h > foldHeight() + 0.5 then f.expandedH = h end
    B.PinTop(f)
    f:SetHeight(foldHeight())
  elseif was then
    B.PinTop(f)
    f:SetHeight(expandedHeight())
  end
end

-- A fold change's after-effects: the mark's face, the debug line, and expanding a shown window, the
-- shown tab's refresh and the footer.
local function foldChanged(f, down)
  B.FoldFace(f.minimizeButton, down)
  if NS.State.debug and NS.Debug then NS.Debug("UI", down and "window folded" or "window expanded") end
  if not down and f:IsShown() then
    local spec = tabSpecs[lastTab]
    if spec and spec.refresh then spec.refresh() end
    B:UpdateFooter()
  end
end

--- What the fold leaves to this window, after every lay-out: the height, the panes, the mode strip,
--- and on a change the mark's face and, expanding, the shown tab's refresh at its height.
local function onFold(f, down)
  local was = f.foldLaid == true
  foldResize(f, down, was)
  f.foldLaid = down
  for name, pane in pairs(f.panes) do pane:SetShown(not down and name == lastTab) end
  showSubRow()   -- the fold shows its whole body expanded; the active tab may want less of it
  B:UpdateTestStrip()
  if was == down then return end
  foldChanged(f, down)
end

--- The mode the window marks: "sim" while a simulation runs, "test" while test mode (or the farm
--- tabs' farm sample) shows, else nil.
local function markedMode()
  if simulating() then return "sim" end
  if testShown() then return "test" end
  return nil
end

--- The mode strips that exist (a degraded install has none), for the fold to keep hidden folded.
local function modeStrips(f)
  local out = {}
  if f.testStrip then out[#out + 1] = f.testStrip end
  if f.simStrip then out[#out + 1] = f.simStrip end
  return out
end

--- Build the window's fold once its body and grip exist (EnsureFrame); nil without W.Fold.
---
--- THE FOLDED MODE WORD IS THE FOLD'S (FF-3; LibKa0s v1.134.0 WidgetsHeader 6, `spec.marker`; call
--- C6 of Ka0sAddonsCommonTasks docs/2026-12-15-FADE_AND_FOLDED_MARKER). Folded with a mode live, the
--- fold shows TEST MODE or SIM after the title, in the skin's own strip color (amber or cyan), and keeps
--- both strips hidden; expanded the word goes and B:UpdateTestStrip's strip is the marker. The words
--- are this window's own (TEST_MARK / SIM_MARK through NS.L); B:UpdateTestStrip tells the fold when
--- the mode changes (fold:RefreshMarker), and every lay-out refreshes it too.
local function buildFold(f)
  f.fold = NS.MakeFold and NS.MakeFold(f, {
    header = foldHeight,
    body = { f.tabStrip, f.subHost, f.filterHost, f.footer },
    grip = f.resizeGrip,
    get = function() return B:IsFolded() end,
    set = function(_, down) NS.Schema:Set("settings.windowFolded", down) end,
    resize = false,
    onFold = onFold,
    marker = {
      mode = markedMode,
      word = function(_, kind) return L[(kind == "sim" and SIM_MARK or TEST_MARK).badge] end,
      strips = modeStrips(f),
      gap = 10,
    },
  })
end

local applying = false

--- Lay the window out from `settings.windowFolded`: the row's onChange, a profile switch and a reset
--- (`force`, after a geometry restore). A no-op with no window or no fold, and while the mark's own
--- write is laying it.
function B:ApplyFold(force)
  local fold = frame and frame.fold
  if not fold or applying then return end
  if not force and B:IsFolded() == folded() then return end
  fold:Apply()
end

--- Fold (`down`) or expand the History window through its fold, which writes the row. With no window
--- built, the row alone; the build lays it.
function B:SetFolded(down)
  down = down and true or false
  local fold = frame and frame.fold
  if not fold then
    NS.Schema:Set("settings.windowFolded", down)
    return true
  end
  applying = true
  local ok, res = pcall(fold.Set, fold, down)
  applying = false
  if not ok then error(res, 0) end
  return res
end

--- The minimize mark's click.
function B:ToggleFold() return B:SetFolded(not B:IsFolded()) end

--- The History window's minimize mark: W.HeaderButtons' `spec.minimize`, its first face the profile's.
local function minimizeSpec()
  return { get = function() return B:IsFolded() end, onClick = function() B:ToggleFold() end }
end

-- ── Frame construction ─────────────────────────────────────────────────────────

-- Each mode strip's tooltip: what the rows under it are and what ends the mode.
-- The lines are in the skin's `gtip.body`, the color every skin keeps legible on Blizzard's own dark
-- GameTooltip (which no skin restyles). Read at each hover, so a switch needs no repaint.
local function tipLine(text)
  local r, g, b = NS.SkinColor("gtip.body")
  GameTooltip:AddLine(text, r, g, b)
end

local function testTip()
  GameTooltip:SetText(L["Test mode"])
  tipLine(L["Shows: sample loot, holdings and timeline"])
  tipLine(L["Ended by: combat, /lh test, the launcher menu"])
end

local function simTip()
  GameTooltip:SetText(L["SIM"])
  tipLine(L["Shows: what the real capture recorded from an invented world, this session only"])
  tipLine(L["Ended by: /lh sim stop, real loot, a group, an instance, combat"])
end

-- One mode strip of `mark`'s kind and text, docked by the library directly under the title bar
-- (`dock = "title"`, Widgets minor 27; never anchored here), with `tip` on hover; its show and hide
-- relay the body (`onOffset`). `onEnd` (optional) is a test strip's end, its right-click; with none
-- it ends the history part (#50, F68). nil on a degraded install (no Widgets library).
local function buildModeStrip(mark, tip, win, onOffset, onEnd)
  win = win or frame
  local dock = { titleBar = win.titleBar, window = win, onOffset = onOffset or function() relayBody() end,
    onEnd = onEnd }
  local strip = NS.MakeTestStrip(win, L[mark.strip], mark.kind, dock)
  if not strip then return nil end
  strip:EnableMouse(true)
  -- The strip is CHROME: its tooltip attached and centered above it (AD-92-LH).
  strip:HookScript("OnEnter", function(self)
    NS.Compat.OwnTooltip(self)
    tip()
    GameTooltip:Show()
    NS.Compat.PlaceTooltip(self, "chrome")
  end)
  strip:HookScript("OnLeave", function() GameTooltip:Hide() end)
  return strip
end

--- The simulation's strip for another window of this addon (the farm panel, #39): the same cyan band,
--- words and tooltip as the History window's, docked under `win.titleBar`, `onOffset` its relayout.
--- nil on a degraded install. B.SIM_MARK is its badge's word and color for the same window.
function B.MakeSimStrip(win, onOffset) return buildModeStrip(SIM_MARK, simTip, win, onOffset) end
B.SIM_MARK, B.TEST_MARK = SIM_MARK, TEST_MARK

--- The test-mode strip for another window of this addon (the farm Details and summary windows, #39,
--- showing a test-mode sample session): the History window's amber band, words and tooltip, docked
--- under `win.titleBar`. `onEnd` (optional) ends the part the window shows (#50, F68; #51, F77: the
--- farm panel, its docked list and the summary and Details windows pass the farm part's end); with
--- none the strip ends the history part. nil on a degraded install.
function B.MakeTestModeStrip(win, onOffset, onEnd) return buildModeStrip(TEST_MARK, testTip, win, onOffset, onEnd) end

-- The History window's Test strip end (#51, F77 review): the history part while it is on; with it
-- off the strip shows only for the farm part's sample on the Farm tab, so the end stops that part.
local function endHistoryTest()
  local BT, FP = NS.BrowserTable, NS.FarmPanel
  if not BT.testMode and FP and FP.TestModeOn() then return FP:SetTestMode(false) end
  return BT:SetTestMode(false)
end

local function EnsureFrame()
  if frame then return frame end

  frame = CreateFrame("Frame", "LootHistoryWindow", UIParent, "BackdropTemplate")
  -- Default size == minimum size: wide enough for every column, so it can grow but never
  -- shrink into horizontal overflow. B:MinWidth() is the single source of truth — the wider of
  -- the column-derived table floor (BrowserTable:MinFrameWidth) and the toolbar-fit floor (the
  -- measured dropdown span + an 8px gap + a min Export 120 + 12px pane margins). The filter bar
  -- scales to fill whatever width the window has (B:LayoutFilterBar), so the window may shrink to
  -- whichever floor is larger. The floor is taken here from the bar's floor widths and taken AGAIN
  -- once BuildFilterBar has measured its labels (below).
  local minW = B:MinWidth()
  local minH = SKIN.minH
  B._minW, B._minH = minW, minH
  frame:SetSize(minW, SKIN.defaultH)  -- open at the (taller) default; can shrink to minH
  -- The on-demand window tier (frame-layering-§1, NS.Constants.LAYERS): HIGH, the Settings panel's
  -- strata. Toplevel, so it is raised when shown and when clicked, and comes up over Settings when
  -- Test mode or the key binding opens it with Settings already up (frame-layering-§4).
  frame:SetFrameStrata(NS.Constants.LAYERS.STRATA.WINDOW)
  frame:SetToplevel(true)
  frame:EnableMouse(true)   -- capture clicks over the whole window; no click-through to the world
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  -- Resizable, and its bounds, come from the corner grip below (NS.MakeResizable).

  -- Title bar (also the drag handle), flat, with no line beneath it (R4-SEP).
  local titleBar = CreateFrame("Frame", nil, frame)
  titleBar:SetPoint("TOPLEFT", 1, -1)
  titleBar:SetPoint("TOPRIGHT", -1, -1)
  titleBar:SetHeight(SKIN.titleBarH)
  titleBar:EnableMouse(true)
  titleBar:RegisterForDrag("LeftButton")
  -- Lock frame (options-ui-§15) gates the DRAG, not the frame's movability: SetMovable(false) would
  -- also break StopMovingOrSizing on a drag already in flight, and the setting says "stop the frame
  -- being dragged", which is a gesture rather than a capability.
  titleBar:SetScript("OnDragStart", function()
    if B:IsLocked() then return end
    frame:StartMoving()
  end)
  titleBar:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    SaveWindow()
  end)
  frame.titleBar = titleBar

  local title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("CENTER")
  title:SetText(NS.BRAND_SHORT)
  frame.title = title

  -- The badge beside the title: bright-red TEST MODE or cyan SIM, shown only while that mode
  -- is on and its strip does not exist (a degraded install); otherwise the strip is the marker.
  local testBadge = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  testBadge:SetPoint("LEFT", title, "RIGHT", 10, 0)
  testBadge:SetText(L[TEST_MARK.badge])
  testBadge:SetTextColor(TEST_MARK.color[1], TEST_MARK.color[2], TEST_MARK.color[3])
  testBadge:Hide()
  frame.testBadge = testBadge

  -- The title bar's fill (none on Ka0s Default) through the skin's TitleBar. The title text is
  -- not handed over: it is the window's `frame.title`, which the Shell below already paints in the
  -- title color and font, and painting it twice would be a second call for one color.
  NS.Skin.TitleBar(titleBar)

  -- No line under the title bar (R4-SEP of Ka0sAddonsCommonTasks docs/2026-11-03-SMOKE_ROUND4,
  -- the owner's "no separator line below header" in every window, like the Skin Tester's
  -- showroom). The 1px frame stays, empty, because the tab strip anchors under it
  -- (LayoutTabButtons), so the layout does not move. Held as `dividerBar` rather than the edge's
  -- `divider` field, which names a texture to tint.
  local divider = CreateFrame("Frame", nil, frame)
  divider:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", 0, 0)
  divider:SetPoint("TOPRIGHT", titleBar, "BOTTOMRIGHT", 0, 0)
  divider:SetHeight(1)
  frame.dividerBar = divider

  -- The title-bar marks, farm · lock · minimize · settings · close (AD-86-LH, AF-HDR-LH, #39, MIN-LH): B:MakeTitleMarks
  -- above. The History window is HIGH strata, the settings panel's own, so it stays up when settings
  -- opens.
  local marks = B:MakeTitleMarks(titleBar, frame, function() B:Hide() end, nil, { farmExtra(), lockExtra() },
    nil, minimizeSpec())
  -- The farm mark is tinted in the farm clock's state color (feedback round F6, #45 F50), by the panel.
  if NS.FarmPanel and NS.FarmPanel.PaintStateMarks then NS.FarmPanel:PaintStateMarks() end

  -- The header on the window's title band (R5-WIN of Ka0sAddonsCommonTasks
  -- docs/2026-11-03-SMOKE_ROUND5, items 2 and 5): S.Band is the band at Shell's own inset and
  -- title.height in every skin, and S.Header gives the title bar its rect and anchors the title by
  -- title.align and the marks at W.HeaderButtons' offsets (the close 6 px in from the right,
  -- settings the close's width and 6 px further in), each at the band's vertical middle. Recorded, so a skin switch places them again.
  -- The anchors HeaderButtons laid are the degraded install's, whose facade Header does nothing.
  NS.Skin.Header(frame, { title = title, right = marks, bars = { titleBar } })

  -- Shared window chrome (issue #13): one singleton filter bar above both panes, and one shared
  -- footer below them. Layout from the top: title bar · mode strip (while one shows) · tab strip ·
  -- content gap · sub headers (a tab under a header, #60) · FILTER BAR · panes · FOOTER. The panes
  -- now hold only their view (table / charts).
  frame.panes = {}
  for _, name in ipairs(tabOrder) do CreatePane(name) end   -- one content pane per registered tab
  LayoutTabButtons()   -- builds the tab strip on its first call

  -- Shared singleton filter bar host, anchored below the tab strip and above the panes.
  local filterHost = CreateFrame("Frame", nil, frame)
  filterHost:SetHeight(FILTERBAR_H)
  frame.filterHost = filterHost
  relayBody()   -- places it and the sub header row

  -- The mode strips (LootHistory#36 #37, LibKa0s#48): one per mode, the library's amber test band
  -- and its cyan simulation band, each docked directly under the title bar (AD-88-LH) and shown by
  -- B:UpdateTestStrip while its mode is on. nil on a degraded install, where the title badge alone
  -- marks the mode. The library draws no tooltip, so each strip's is hooked here.
  frame.testStrip = buildModeStrip(TEST_MARK, testTip, nil, nil, endHistoryTest)
  frame.simStrip = buildModeStrip(SIM_MARK, simTip)

  -- Shared footer (AD-89-LH; standalone-windows' *The footer*, standard v2.110.0): the library's
  -- W.Footer through NS.MakeFooter, FOOTER.HEIGHT (24) tall, no fill under a hairline in the skin's
  -- `divider`, both lines in its `text.muted`. "Showing X of Y" is the left line and the estimated
  -- DB size the right one; both track the shared filter, so they read the same on either tab.
  -- `grip`: the resize grip below is built on the footer's corner, and the right line starts
  -- FOOTER.GRIP in, clear of it. Degraded, NS.MakeFooter's bare footer keeps both lines.
  local foot = NS.MakeFooter(frame, { grip = true })
  frame.footer = foot
  B._footer = foot.left
  B._dbFooter = foot.right

  -- Build the shared filter controls, populate their options, and apply the saved view (opens
  -- scoped to the current player). The table/charts attach lazily per tab and pick up this filter.
  B:BuildFilterBar(filterHost)
  -- The bar has measured its labels, so the toolbar floor is final only now. The grip below and
  -- RestoreWindow both clamp to it, which widens a size saved by a build with narrower controls.
  -- The table's Qty column is measured here too (gold amounts at the row font), since the column
  -- floor is summed from the column widths.
  if NS.BrowserTable and NS.BrowserTable.MeasureColumns then NS.BrowserTable:MeasureColumns(frame) end
  minW = B:MinWidth()
  B._minW = minW
  frame:SetWidth(minW)
  B:RefreshFilterOptions()
  B:ApplyView(B._savedViewOrStock(), "current")
  B:UpdateDbSize()

  -- Resize grip, bottom-right: Core.MakeResizable through the seam (#33). The library draws the
  -- client's chat size grabber, the same corner every window in the collection wears, tinted by
  -- `icon.grip` for the owner named here (false in Ka0s Default, so the art stays the client's).
  --   * minHeight is passed on purpose: the library's default floor is the CURRENT size, and the
  --     window opens at SKIN.defaultH, so leaving it out would raise the floor from minH to 700.
  --   * History's lock gates the resize as well as the title-bar drag (isLocked, Core minor 22;
  --     R8B-GRIP, the owner's ruling of 2026-12-16): while locked the library hides the grip and
  --     refuses every press, and a refused press saves nothing. The lock row's onChange and the
  --     profile adopt path re-sync it (NS.SyncResizeGrips); W.Fold keeps it hidden on expand.
  --   * The save and the table refresh run once per release (onResizeStop). Never onResize, which
  --     also runs on every OnSizeChanged -- every frame of a drag, and RestoreWindow's SetSize. The
  --     live relayout during a drag is the scroll frames' own OnSizeChanged.
  local grip = NS.MakeResizable(frame, {
    owner = addonName,
    gripParent = foot,   -- in the footer's bottom-right corner, which is the window's (W.Footer)
    minWidth = minW,
    minHeight = minH,
    isLocked = function() return B:IsLocked() end,
    onResizeStop = function()
      if folded() then return end   -- the grip is hidden folded; a stray release saves nothing (MIN-LH)
      SaveWindow()
      -- A new size moves no row: the visible slice is bound again (PL-R-LootHistory, the audit's T5).
      if NS.BrowserTable and NS.BrowserTable.Bind then NS.BrowserTable:Bind() end
    end,
  })
  -- The footer learns its grip (R9-LH2): it was built with `grip = true` before the grip existed, so
  -- W.Footer kept FOOTER.GRIP on its right edge even while a locked window hid the grip, a 22 px gap.
  -- As W.Footer's own `resize` path does: `foot.grip`, a re-lay on the grip's OnShow and OnHide (the
  -- lock, the fold), and one now. The degraded bare footer has no Relayout and keeps its fixed inset.
  grip = grip or frame.resizeGrip
  if grip and type(foot.Relayout) == "function" then
    foot.grip = grip
    local function relay() foot:Relayout() end
    grip:HookScript("OnShow", relay)
    grip:HookScript("OnHide", relay)
    foot:Relayout()
  end
  -- The filter bar follows the window's width live, every frame of a drag (P6 Task 3): anchors and
  -- widths only, skipped when the width did not change. Its own hook rather than MakeResizable's
  -- opts.onResize (which the library also runs off a hooked OnSizeChanged): onResize stays unused,
  -- per the note above, and this relayout is cheap enough for every size tick.
  frame:HookScript("OnSizeChanged", function(_, w) B:LayoutFilterBar(w - 2 * BAR_INSET) end)
  -- The fold to the title bar (MIN-LH), once the body and the grip exist; laid after RestoreWindow.
  buildFold(frame)

  -- Close any open dropdown menu whenever the window hides (covers the ESC/UISpecialFrames
  -- path, which calls frame:Hide() directly instead of B:Hide()). Also the single seam for the
  -- [UI] show/hide trace — fires once per visibility change regardless of call path (B:Show/
  -- B:Hide, ESC, or a raw frame:Hide()).
  frame:HookScript("OnShow", function()
    if NS.State.debug and NS.Debug then NS.Debug("UI", "window shown") end
    -- An open is a view open (debug-logging-§8): the first [Table] / [Insights] summary after it
    -- lands even when it matches the last one logged, which the change gate would otherwise hold.
    if NS.BrowserTable and NS.BrowserTable.ResetRenderTrace then NS.BrowserTable.ResetRenderTrace() end
    if NS.Analytics and NS.Analytics.ResetRenderTrace then NS.Analytics.ResetRenderTrace() end
    -- Give the pending bound-state repair another pass here. By the time the user opens the
    -- window the item cache is warm, which is exactly what the login passes may have lacked —
    -- and this is the moment the wrong lock color would be looked at. No-op once it completes.
    if NS.Database and NS.Database.RepairBoundStates then NS.Database:RepairBoundStates() end
  end)
  frame:HookScript("OnHide", function()
    -- The popup is a process-wide singleton parented to UIParent; this frame's own Hide cannot
    -- reach it. This is also the Escape / UISpecialFrames path. The row context menu is the same
    -- shape (a UIParent child) and closes here too, so neither popup outlives its window.
    NS.CloseMenu()
    if NS.BrowserTable and NS.BrowserTable.HideMenu then NS.BrowserTable:HideMenu() end
    if NS.State.debug and NS.Debug then NS.Debug("UI", "window hidden") end
  end)

  -- The window edge through the skin's Shell. `noTopBar`: the title bar paints its own fill
  -- (TitleBar, above). No `bottomBar`: the footer has no fill of its own (W.Footer, AD-89-LH).
  B:ApplySkin(frame, nil, { noTopBar = true })
  RestoreWindow()
  B:ApplyChrome(frame, NS.db and NS.db.profile.settings.windowScale)
  if frame.fold then frame.fold:Apply() end
  frame:Hide()

  if type(UISpecialFrames) == "table" then
    table.insert(UISpecialFrames, "LootHistoryWindow")
  end
  return frame
end

function B:Show()
  -- Silently, and only here: a stood-down addon's refusal is the DISPATCHER's one line, and a
  -- second line from the show ladder underneath it would be the two-line lecture §7 forbids. The
  -- visibility refusal below still speaks, because that one is about a setting the player chose.
  -- Both refusals still leave one gated [UI] line naming the guard (debug-logging-§8): the chat
  -- rule above is about the player's chat, and the log is where "nothing opened" gets its answer.
  if NS.IsStoodDown and NS.IsStoodDown() then
    if NS.State.debug and NS.Debug then NS.Debug("UI", "open refused: stood down") end
    return
  end
  if not B:VisibilityAllows() then
    if NS.State.debug and NS.Debug then
      NS.Debug("UI", "open refused: visibility=%s", tostring(B._visibilityMode()))
    end
    print("the window is hidden by the General visibility setting.")
    return
  end
  local timer = NS.OpenTimer and NS.OpenTimer(frame and "History window show" or "History window open", frame and "transition" or "open")
  local f = EnsureFrame()
  -- Through the fader (FF-2, LibKa0s#98): a fade-in, or the reversal of a fade-out under way.
  NS.FadeShow(f)
  -- Eager-build the History pane so the table attaches and matchCount is fresh — the shared footer
  -- (issue #13) then reads correctly even when the window opens straight onto the Insights tab.
  BuildPane("History")
  B:SelectTab(lastTab)
  B:UpdateTestStrip()
  if timer then timer:Done() end
end

function B:Hide()
  -- Belt and braces, and the braces are the load-bearing half: the frame's own OnHide hook (in
  -- BuildWindow, beside the RepairBoundStates kick) already calls NS.CloseMenu, so `frame:Hide()`
  -- below reaches the popup through it. That hook is what covers Escape and every other close
  -- path; this call only covers the case where the frame was never built.
  NS.CloseMenu()
  if NS.BrowserTable and NS.BrowserTable.HideMenu then NS.BrowserTable:HideMenu() end
  -- A fade-out (FF-2); the real Hide, and the OnHide hook above, run when it ends.
  if frame then NS.FadeHide(frame) end
end

function B:Toggle()
  -- Routed through B:Show rather than f:Show, so the visibility refusal covers the toggle and the
  -- minimap click too. Only the frame that already exists can be hidden, so a refused open never
  -- builds one. The LOGICAL state (FF-2, C5): a press during a fade-out reverses it.
  if frame and NS.FadeShown(frame) then B:Hide() else B:Show() end
end

-- The History window frame (or nil if never built). Lets sibling modules (e.g. Export) anchor
-- their own popups to the browser window rather than the screen.
function B:GetWindow() return frame end

--- Test-only: put `f` in the window's place (nil: none built yet) and answer the one it replaced, so
--- tests/test_skin_chrome.lua can build a fresh window under the kit's paint recorder and put the
--- session's window back afterwards.
function B:_SwapWindowForTest(f)
  local old = frame
  frame = f
  return old
end

--- The per-window scale row's onChange. Goes through ApplyChrome so the master scale is applied in
--- the same breath — a per-window scale set on its own would otherwise discard it.
function B:SetScale(v)
  B:ApplyChrome(frame, v)
end

-- The farm panel (#39) and Details follow the master rows: chrome, lock mark, visibility (F9).
local function chromeFarm()
  local FP = NS.FarmPanel
  if FP and FP.OnChromeChanged then FP:OnChromeChanged() end
  local FD = NS.FarmDetails
  if FD and FD.OnChromeChanged then FD:OnChromeChanged() end
end

local function reapplyShownFilter()
  -- The Auction column's sort reads the preferred price source, which this change may have moved.
  local BT = NS.BrowserTable
  if BT and BT.sortKey == "auction" and BT.DropList then BT:DropList() end
  -- The Insights totals value every row through the same source.
  if NS.Analytics and NS.Analytics.DropStats then NS.Analytics:DropStats() end
  B._applyQualityFloor(B.activeFilter)
  if B._dd and B._dd.quality then B._dd.quality:SetOptions(qualityOptions()) end
  B._applyFilter()
end

-- React to settings changes (master chrome + window scale + visibility) while the window
-- exists. The export modal is reached from here rather than from a bus target of its own: it is
-- built lazily and may not exist, and E:Open re-applies on every open regardless.
--
-- `reason` is the message's (nil from a direct call, which repaints everything). A `farm` write
-- returns at once (R8-LH1): no farm row feeds this window's chrome, visibility or filter, and the
-- filter apply below is a full query, sort and group plus a history scan for the quality options,
-- paid on every Gross / Net click whatever tab was up. The farm rows that touch shared chrome repaint
-- it themselves: the farm lock's onChange paints the panel's mark and RepaintLockAll
-- (settings/SchemaFarm.lua), the minimized and folded rows lay their windows out, and the farm
-- windows' chrome reads only the master rows, which send their own reasons.
function B:OnSettingsChanged(reason)
  if reason == "farm" then return end
  B:ApplyChrome(frame, NS.db.profile.settings.windowScale)
  B:PaintLockMark()
  if NS.Export and NS.Export.ApplyChrome then NS.Export:ApplyChrome() end
  B:ApplyVisibility()
  chromeFarm()
  -- The MINIMAP BUTTON is deliberately not re-applied here any more. It is the Master controls
  -- "Minimap button" row, and that row's set drives NS.Launcher:SetShown through this addon's
  -- single write seam (settings/Schema.lua) the instant it is flipped -- so re-asserting it on
  -- every unrelated chrome message would be a second writer of one state (launcher-§3).
  -- The minimum-quality floor follows the setting live while the window is up.
  if frame and frame:IsShown() and B.activeFilter then reapplyShownFilter() end
end

-- Keep the browser current when the underlying history changes (new loot, a row delete, retention
-- prune, or a blacklist/whitelist edit — issue #14). The shared filter bar + footer (issue #13)
-- refresh on either tab; the table repaints only when it's the visible tab. Insights live-refreshes
-- itself through its own bus subscription.
--
-- IN COMBAT (PL-R-LootHistory, the audit's CACHE 7) the window can be open through a boss kill: the
-- new rows still go into the History list in hand (BrowserTable:CanAppend, a slice of the burst),
-- and the option sets and the storage estimate read only them, but anything that would read the
-- whole history again (another sort, a delete, another tab's count) is marked and done once the
-- fight ends, a frame after PLAYER_REGEN_ENABLED, never in it.
-- `fromLoot` marks the coalesced RECORD_ADDED burst: only that is put off in a fight (when it cannot
-- go into the list in hand). HISTORY_CHANGED is the player's own delete, blacklist edit or purge,
-- and repaints at once, in combat too, so a deleted row never stays listed.
function B:OnHistoryChanged(fromLoot)
  if not (frame and frame:IsShown()) then return end
  local BT = NS.BrowserTable
  if fromLoot and InCombatLockdown()
      and not (lastTab == "History" and BT and BT.CanAppend and BT:CanAppend()) then
    B._liveDirty = true
    return
  end
  B._liveDirty = nil
  if BT then
    if lastTab == "History" then BT:Refresh() else BT:SetFilterQuiet(B.activeFilter) end
  end
  self:RefreshFilterOptions()
  self:UpdateFooter()
  self:UpdateDbSize()
end

--- The repaint a fight put off (OnHistoryChanged), a frame after it ended.
function B:FlushLive()
  if B._liveDirty and not InCombatLockdown() then B:OnHistoryChanged(true) end
end

-- Subscribe once the addon (bus) is available.
function B:Enable()
  if NS.bus and not self._enabled then
    self._enabled = true
    -- Private bus target (never the shared bus-as-self) so these don't clobber the Collector's
    -- SettingsChanged or Analytics' RecordAdded/HistoryChanged handlers. See NS.NewBusTarget.
    -- No `or NS.bus` tail: NS.NewBusTarget returns nil ONLY when AceEvent-3.0 is unresolvable, and
    -- core/LootHistory.lua:4's NewAddon(NS, addonName, "AceEvent-3.0", …) errors first in exactly
    -- that case, so NS.bus never exists and the `if NS.bus` guard above never opens.
    B.__ev = NS.NewBusTarget()
    B.__ev:RegisterMessage(NS.MSG.SETTINGS_CHANGED, function(_, reason) B:OnSettingsChanged(reason) end)
    B.__ev:RegisterMessage(NS.MSG.HISTORY_CHANGED, function() B:OnHistoryChanged() end)
    -- COALESCED, and only this one (issue #27). `OnHistoryChanged` is nine full-history passes —
    -- a BrowserTable rebuild, seven dropdown builders each scanning the whole dataset, and a
    -- StorageStats byte estimate — and RecordAdded fires once per LOOTED ITEM, mid-pull, on a
    -- frame that can be open through a boss kill. A multi-drop kill with a long history paid that
    -- price once per drop.
    --
    -- `HistoryChanged` above stays immediate on purpose: it is a delete, a prune or a
    -- blacklist edit — a deliberate user action that arrives one at a time and should repaint at
    -- once. Only the automatic, bursty message needs collapsing.
    B.__ev:RegisterMessage(NS.MSG.RECORD_ADDED,
      NS.Coalesce(function() B:OnHistoryChanged(true) end, NS.Constants.RECORD_ADDED_COALESCE))
    -- The two transitions the General visibility dropdown is about. Only ever HIDES: a window the
    -- setting stops allowing goes away, and one it starts allowing is still the player's to open.
    -- The combat start also ends test mode (preview-mode, options-ui-§15): no sample row may sit
    -- over real loot in a fight. EndTestModeForCombat never opens the window.
    -- Per event through Core's helper (events-frames-taint-§1): a refused name costs only itself.
    NS.SafeRegisterEvent(B.__ev, "PLAYER_REGEN_DISABLED", function()
      B:ApplyVisibility(true)
      if NS.FarmPanel and NS.FarmPanel.ApplyVisibility then NS.FarmPanel:ApplyVisibility(true) end
      if NS.FarmDetails and NS.FarmDetails.ApplyVisibility then NS.FarmDetails:ApplyVisibility(true) end
      if NS.BrowserTable and NS.BrowserTable.EndTestModeForCombat then
        NS.BrowserTable:EndTestModeForCombat()
      end
    end, NS.RejectedEvents)
    NS.SafeRegisterEvent(B.__ev, "PLAYER_REGEN_ENABLED", function()
      if B._liveDirty then NS.After(0.1, function() B:FlushLive() end) end
      B:ApplyVisibility(false)
      if NS.FarmPanel and NS.FarmPanel.ApplyVisibility then NS.FarmPanel:ApplyVisibility(false) end
      if NS.FarmDetails and NS.FarmDetails.ApplyVisibility then NS.FarmDetails:ApplyVisibility(false) end
    end, NS.RejectedEvents)
  end
end

--- The stand-down half of Enable (slash-commands-§7). The private bus target carries all five
--- registrations -- three messages and the two combat transitions -- so it goes wholesale, and the
--- coalescing RecordAdded trigger goes with it: an armed repaint timer that wakes to find nothing
--- to paint is the shape §7 singles out as the most expensive one.
---
--- The window itself is taken down by NS.StandDown, and kept down by the first rung of
--- B:VisibilityAllows. This function only stops the subscriptions.
function B:Disable()
  if not self._enabled then return end
  -- Nothing to unregister for the suggestion list (it holds no event, message or OnUpdate), but an
  -- open one goes, and its pending debounce with it.
  if self._autocomplete then self._autocomplete:Close() end
  if B.__ev then
    B.__ev:UnregisterAllMessages()
    B.__ev:UnregisterAllEvents()
    B.__ev = nil
  end
  self._enabled = nil
end
