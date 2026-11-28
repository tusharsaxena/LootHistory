local addonName, NS = ...
NS.TooltipPage = NS.TooltipPage or {}
local TT = NS.TooltipPage
local O = NS.Options

-- The Tooltip page (#34b, spec docs/superpowers/specs/2026-11-28-34b-tooltip-config-design.md section 2;
-- D33, options-ui-§13): a settings page of its own, between General and Toasts, whose strip is
-- settings/SchemaTooltip.lua's two tabs, General first. Every row is an ordinary schema row, so the
-- generic tabbed renderer draws them; the three whole-value rows are skipRender, drawn by the
-- Containers tab's segment editor (spec 2.1, D32) at the top of that tab. Reset tooltip layout closes
-- the Containers tab (the Toasts page's Reset style to skin precedent; options-ui-§14's acts go last
-- on their tab).
--
-- The page Defaults is page-wide (options-ui-§13): every Tooltip row back to its default.

local L = NS.L
local C = NS.Constants
local CONT = C.Container

local function redraw()
  if TT.ctx then O.RefreshPanel(TT.ctx, true) end
end

--- Reset tooltip layout (spec 2.3): the container order, the hidden set, the icons, the icon size and
--- the layout back to their defaults, as one bulk reset (debug-logging-§10). Whether the block shows,
--- and what closes it, are left as they are.
function TT.ResetLayout()
  local S = NS.Schema
  local want = {}
  for _, path in ipairs(NS.SchemaTooltip.LAYOUT_PATHS) do want[path] = true end
  S.BulkBegin("reset", NS.SchemaTooltip.PAGE)
  local ok, err = pcall(function()
    for _, row in ipairs(S.Schema) do
      if want[row.path] then S:ApplyDefault(row) end
    end
  end)
  S.BulkEnd("reset", NS.SchemaTooltip.PAGE, not ok)
  redraw()
  if not ok then error(err, 0) end
  return true
end

if type(StaticPopupDialogs) == "table" then
  StaticPopupDialogs["KA0S_LOOTHISTORY_RESET_TIP_LAYOUT"] = {
    text = "Put the tooltip's container order, hidden containers, icons, icon size and layout back to their defaults?",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function() TT.ResetLayout() end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
    preferredIndex = 3,
  }
end

--- The Reset tooltip layout button's click: asks first, or resets at once where nothing can ask.
function TT.ConfirmReset()
  if type(StaticPopup_Show) == "function" then
    StaticPopup_Show("KA0S_LOOTHISTORY_RESET_TIP_LAYOUT")
  else
    TT.ResetLayout()
  end
end

-- ── the stored containers (the three whole-value rows, spec A5) ──────────────────────────────

local SEGMENTS, HIDDEN, ICONS = "settings.tooltip.segments", "settings.tooltip.hidden", "settings.tooltip.icons"

local function stored(path)
  local v = NS.Schema:Get(path)
  return type(v) == "table" and v or {}
end

-- The editor's repaint after one of its own writes (bound below, where the editor is built).
local repaint = function() end

local function copyOf(t)
  local out = {}
  for k, v in pairs(t) do out[k] = v end
  return out
end

--- The editor's order: all six containers, the player's order first (HoldingsTip.SegmentOrder). The
--- warband bank's row is in it on WoW Forever too, disabled, so one profile keeps one order.
function TT.Order()
  return NS.HoldingsTip.SegmentOrder(NS.Schema:Get(SEGMENTS))
end

--- Whether this client has the container (WoW Forever has no warband bank, clients-§4).
local function available(c)
  return c ~= CONT.TABS or C.FEATURE.warbandBank == true
end
TT._available = available   -- tests only

--- One drag (ReorderList's onMove): the container at display index `from` moves to `to`, written as
--- one splice of the whole order, one write and one SETTINGS_CHANGED (spec 2.1).
function TT.MoveSegment(from, to)
  local order = TT.Order()
  if not (order[from] and order[to]) or from == to then return false end
  local c = table.remove(order, from)
  table.insert(order, to, c)
  local ok = NS.Schema:Set(SEGMENTS, order) == true
  repaint()
  return ok
end

--- The shown checkbox: `hidden` written whole, stored inverted, so a new container defaults to shown.
function TT.SetShown(c, shown)
  local hidden = copyOf(stored(HIDDEN))
  hidden[c] = (not shown) or nil
  local ok = NS.Schema:Set(HIDDEN, hidden) == true
  repaint()
  return ok
end

--- A container's icon pick, or nil to put its D29 default back (the row's reset mark). A pick equal
--- to the default is stored as none, so the reset mark reads "default in use".
function TT.SetIcon(c, icon)
  local icons = copyOf(stored(ICONS))
  if icon == C.TIP_ICONS[c] then icon = nil end
  icons[c] = icon
  local ok = NS.Schema:Set(ICONS, icons) == true
  repaint()
  return ok
end

--- The icon a container is drawn with: the player's pick, else the D29 default.
function TT.IconOf(c)
  return stored(ICONS)[c] or C.TIP_ICONS[c]
end

-- ── the icon browser (spec 2.2; LibKa0s-IconBrowser-1.0 through core/IconBrowserSetup.lua) ───

local iconState   -- whether a container's icon can be picked now (the editor's, below)

local browser
local stoodDown = false

local function schedule(sec, fn)
  local timer = C_Timer
  if timer and timer.After then return timer.After(sec, fn) end
  fn()
end

--- The one browser, built on the first ask, or nil without the major or the Options instance. The
--- Glyphs tab and its swatch are hidden (spec A6): this addon prunes the catalog, so its cells would
--- be blank, and these marks are full-color art that takes no tint (D29).
function TT.Browser()
  if browser then return browser end
  local IB = NS.IconBrowserLib
  if not (IB and IB.New and type(O) == "table") then return nil end
  browser = IB:New({
    owner = addonName, helpers = O, title = NS.BRAND,
    print = function(line) NS.Print(line) end,
    schedule = schedule, copyWindow = NS.CopyWindow,
    hide = { glyphs = true },
    layers = { strata = C.LAYERS.STRATA.MODAL, popup = C.LAYERS.STRATA.POPUP },
  })
  if stoodDown then browser:StandDown() end
  return browser
end

--- Close the browser without choosing (leaving the page or the Containers tab).
function TT.CancelBrowser()
  if browser then browser:Cancel() end
end

-- The addon's stand-down and stand-up (core/LifecycleSetup.lua): a stand-down closes the browser and
-- refuses an Open until the stand-up. The icon buttons say so meanwhile (iconState below).
function TT.StandDown()
  stoodDown = true
  if browser then browser:StandDown() end
end

function TT.StandUp()
  stoodDown = false
  if browser then browser:StandUp() end
end

--- Whether the request a container's button opened is still live: the page shown, on Containers.
local function stillOpen()
  local ctx = TT.ctx
  return ctx ~= nil and ctx.panel:IsShown() and ctx.activeTab == "Containers"
end

--- Open the browser for container `c`. A stored pick opens on the tab that owns it. The D29 defaults
--- are paths no tab owns (the Game icons tab owns only texture ids), so with nothing selected the
--- Game icons tab is shown, on its items (spec A7). Choose writes the pick; Cancel writes nothing.
--- @return boolean opened
function TT.PickIcon(c)
  if not iconState(c) then return false end
  local b = TT.Browser()
  if not b then return false end
  local opened = b:Open({
    icon = TT.IconOf(c), owner = c, valid = stillOpen,
    onChoose = function(icon) TT.SetIcon(c, icon) end,
  })
  if not opened then return false end
  local state = b:State()
  if state and state.selected == nil then
    b:SetTab("game")
    b:SetFilter("items")
  end
  return true
end

-- ── the segment editor (spec 2.1; the settings/PanelAuction.lua precedent) ───────────────────
--
-- `[handle] [shown] [icon] [name] [reset]`, one row per container. The rows are real frames, made
-- once per session on a host this file owns and re-parented to a fresh placeholder on every render
-- of the Containers tab, as the AH price table's are: nothing is allocated twice. The host draws no
-- row fill or border; the reorder list's boxes are the chrome (options-ui-§18). Without
-- LibKa0s-Widgets-1.0 there is no handle and no box, and the rows still show and hide.

local ROW_H = 26
local COL = { check = 0, icon = 30, name = 58, reset = 170 }
local PREVIEW_MIN, PREVIEW_MAX = 12, 24
local PANEL = { panel = true }

-- What each container counts (the row's tooltip): where the holdings ledger reads it.
local COUNTS = {
  [CONT.BAGS] = "What each character carries in their bags.",
  [CONT.EQUIPPED] = "What each character is wearing.",
  [CONT.BANK] = "What each character keeps in their bank.",
  [CONT.TABS] = "What the warband bank holds, under the " .. C.ACCOUNT.holder .. " line.",
  [CONT.MAIL] = "What waits in each character's mailbox.",
  [CONT.AUCTIONS] = "What each character has up for auction.",
}
TT.COUNTS = COUNTS

local NO_WARBAND = "This client has no warband bank, so this container is never drawn. Its place in "
  .. "the order is kept for the profile's other client."

local function paintText(fs, token)
  NS.Skin.Text(fs, token, PANEL)
  fs:SetTextColor(NS.SkinPanelColor(token))
end

local function handleGutter()
  local box = NS.ReorderRowBox and NS.ReorderRowBox()
  return (box and box.HANDLE_W) or 0
end

--- Release the live reorder controller, if there is one. Called at the top of every render of the
--- page, before any widget is made, and before each repaint (options-ui-§18).
local function cancelSegments(ctx)
  local list = ctx._segList
  ctx._segList = nil
  if list then list:Cancel() end
end
TT._cancelSegments = cancelSegments   -- tests only

-- A frame's tooltip, its lines read on enter so a reused slot shows its current container. Through
-- the Compat body placement (beside the frame, never a corner or the cursor), hidden on leave only
-- while this frame still owns it.
local function tipScripts(frame, lines)
  frame:SetScript("OnEnter", function()
    local title, body = lines()
    if title then NS.Compat.ShowTextTooltip(frame, title, body) end
  end)
  frame:SetScript("OnLeave", function() NS.Compat.HideTooltipFor(frame) end)
end

--- Why a row's controls are off, or nil while they are live: the parent rows first (options-ui-§22),
--- then the client's missing container.
local function rowReason(c)
  if NS.SchemaTooltip._offBreakdown() then
    local ST = NS.SchemaTooltip
    return ST._offBlock() and ST.NEEDS_ENABLED or ST.NEEDS_BREAKDOWN_TAB
  end
  if not available(c) then return NO_WARBAND end
  return nil
end
TT._rowReason = rowReason   -- tests only

--- The icon button's state: enabled, and the tooltip body that says what a click does or why not.
iconState = function(c)
  local reason = rowReason(c)
  if reason then return false, reason end
  if not (NS.IconBrowserLib and NS.IconBrowserLib.New) then return false, NS.LIBKA0S_MISSING end
  if stoodDown then return false, NS.RefusalLine and NS.RefusalLine() or nil end
  return true, "Click to pick this container's icon."
end
TT._iconState = iconState   -- tests only

local function previewSize()
  local v = tonumber(NS.Schema:Get("settings.tooltip.iconSize")) or C.TIP_ICON_SIZE
  return math.max(PREVIEW_MIN, math.min(PREVIEW_MAX, v))
end

local function iconButton(rf, r, gutter)
  local b = CreateFrame("Button", nil, rf)
  b:SetSize(PREVIEW_MAX, PREVIEW_MAX)
  b:SetPoint("LEFT", rf, "LEFT", gutter + COL.icon, 0)
  local tex = b:CreateTexture(nil, "ARTWORK")
  tex:SetAllPoints()
  tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.tex = tex
  b:SetScript("OnClick", function() if r._c then TT.PickIcon(r._c) end end)
  tipScripts(b, function()
    local c = r._c
    if not c then return nil end
    return C.TIP_CONTAINER_LABEL[c], select(2, iconState(c))
  end)
  return b
end

local function resetButton(rf, r, gutter)
  local b = CreateFrame("Button", nil, rf)
  b:SetSize(16, 16)
  b:SetPoint("LEFT", rf, "LEFT", gutter + COL.reset, 0)
  local tex = b:CreateTexture(nil, "ARTWORK")
  tex:SetAllPoints()
  -- The catalog's `reset` mark. Without the library there is no art, and no browser to pick with
  -- either, so the mark is not drawn; Reset tooltip layout and the page Defaults still restore.
  local art = NS.Icon and NS.Icon("reset")
  if art then tex:SetTexture(art) else b:Hide() end
  b.tex, b.art = tex, art
  b:SetScript("OnClick", function() if r._c then TT.SetIcon(r._c, nil) end end)
  tipScripts(b, function()
    local c = r._c
    if not c then return nil end
    local body = stored(ICONS)[c] and "Put back this container's default icon."
      or "The default icon is in use."
    return L["Default icon"], rowReason(c) or body
  end)
  return b
end

local function nameCell(rf, r, gutter)
  local fs = rf:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  fs:SetPoint("LEFT", rf, "LEFT", gutter + COL.name, 0)
  fs:SetJustifyH("LEFT")
  -- The name's hover: a plain frame over the cell, naming the container and what it counts.
  local hit = CreateFrame("Frame", nil, rf)
  hit:SetPoint("LEFT", rf, "LEFT", gutter + COL.name, 0)
  hit:SetSize(COL.reset - COL.name - 8, ROW_H)
  hit:EnableMouse(true)
  tipScripts(hit, function()
    local c = r._c
    if not c then return nil end
    return C.TIP_CONTAINER_LABEL[c], available(c) and COUNTS[c] or NO_WARBAND
  end)
  r.name, r.hit = fs, hit
end

local function checkCell(rf, r, gutter)
  local cb = NS.Panel._acquire("CheckBox")
  cb:SetLabel("")
  cb.frame:SetParent(rf)
  cb.frame:ClearAllPoints()
  cb.frame:SetPoint("LEFT", rf, "LEFT", gutter + COL.check, 0)
  cb.frame:SetWidth(26)
  cb.frame:Show()
  cb:SetCallback("OnValueChanged", function(_, _, val)
    if r._c then TT.SetShown(r._c, val and true or false) end
  end)
  r.check = cb
end

--- The six row slots, made once on the host.
local function buildRows(hf)
  local gutter = handleGutter()
  local rows = {}
  for i = 1, #NS.HoldingsTip.ALL do
    local rf = CreateFrame("Frame", nil, hf)
    rf:SetPoint("TOPLEFT", hf, "TOPLEFT", 0, -((i - 1) * ROW_H))
    rf:SetPoint("TOPRIGHT", hf, "TOPRIGHT", 0, -((i - 1) * ROW_H))
    rf:SetHeight(ROW_H)
    local r = { frame = rf }
    checkCell(rf, r, gutter)
    r.icon = iconButton(rf, r, gutter)
    nameCell(rf, r, gutter)
    r.reset = resetButton(rf, r, gutter)
    rows[i] = r
  end
  return rows
end

--- Repaint one slot for container `c`.
local function paintRow(r, c, hidden, picks, size)
  r._c = c
  local live = rowReason(c) == nil
  r.check:SetValue(hidden[c] ~= true)
  r.check:SetDisabled(not live)
  r.icon:SetSize(size, size)
  r.icon.tex:SetTexture(picks[c] or C.TIP_ICONS[c])
  r.icon:SetEnabled((iconState(c)))
  r.icon:SetAlpha(live and 1 or 0.45)
  r.name:SetText(C.TIP_CONTAINER_LABEL[c])
  paintText(r.name, live and "text.body" or "text.disabled")
  local custom = picks[c] ~= nil
  r.reset:SetEnabled(live and custom)
  r.reset:SetShown(r.reset.art ~= nil)
  r.reset.tex:SetVertexColor(NS.SkinPanelColor((live and custom) and "icon.hot" or "icon.dim"))
  return live
end

--- Repaint every slot in the stored order and hand the rows to a new reorder controller. A repaint
--- is a new controller (it holds the rows of the pass that built it); it makes and releases no AceGUI
--- widget, so it is safe outside a render.
local function paintSegments(ctx)
  local rows = ctx._segRows
  if not rows then return end
  local order, hidden, picks, size = TT.Order(), stored(HIDDEN), stored(ICONS), previewSize()
  local off = NS.SchemaTooltip._offBreakdown()
  cancelSegments(ctx)
  local list = NS.MakeReorderList{
    stride = ROW_H,
    handleTooltip = L["Drag to reorder"],
    onMove = function(from, to) TT.MoveSegment(from, to) end,
  }
  ctx._segList = list
  for i, c in ipairs(order) do
    local live = paintRow(rows[i], c, hidden, picks, size)
    if list then
      list:AddRow(rows[i].frame, { draggable = not off, dimmed = not live,
        ghostText = C.TIP_CONTAINER_LABEL[c] })
    end
  end
  if list then list:Finish(ctx._segHost) end
end
TT._paintSegments = paintSegments   -- tests only

-- Only while the editor is on screen: a parked host must not be handed a new controller.
repaint = function()
  local ctx = TT.ctx
  if ctx and ctx._segHost and ctx._segHost:IsShown() and ctx.activeTab == "Containers" then
    paintSegments(ctx)
  end
end

-- A skin switch: the parked or shown slots repainted in place, their held checkboxes too.
local function repaintSkin()
  local ctx = TT.ctx
  if not (ctx and ctx._segRows) then return end
  local hidden, picks, size = stored(HIDDEN), stored(ICONS), previewSize()
  for _, r in ipairs(ctx._segRows) do
    if r._c then paintRow(r, r._c, hidden, picks, size) end
    NS.SkinPaintAce(r.check)
  end
end
if NS.Skin and NS.Skin.OnLooksChanged then NS.Skin.OnLooksChanged(repaintSkin) end

--- Park the host on the panel (hidden) when its placeholder is released, unless a newer one has it.
local function parkOnRelease(ctx, hf, placeholder)
  NS.SkinOnRelease(placeholder, function(w)
    if hf:GetParent() == w.frame then
      hf:Hide(); hf:SetParent(ctx.panel); hf:ClearAllPoints()
    end
  end)
end

--- The editor, drawn at the top of the Containers tab (the tab's beforeGroup seam): a line saying
--- what it does, then the six rows on the session's host.
local function drawSegments(ctx)
  local scroll = O.EnsureScroll(ctx)
  if not scroll then return end
  O.TextRow(ctx, L["Tick a container to show it, drag it by the handle to reorder, and click its "
    .. "icon to pick another."], { fontObject = "GameFontHighlightSmall" })
  local placeholder = NS.Panel._acquire("SimpleGroup")
  placeholder:SetLayout(nil)
  placeholder:SetFullWidth(true)
  placeholder:SetHeight(ROW_H * #NS.HoldingsTip.ALL + 8)
  scroll:AddChild(placeholder)
  local hf = ctx._segHost
  if not hf then
    hf = CreateFrame("Frame", nil, ctx.panel)
    ctx._segHost = hf
  end
  hf:SetParent(placeholder.frame)
  hf:ClearAllPoints()
  hf:SetAllPoints(placeholder.frame)
  hf:Show()
  parkOnRelease(ctx, hf, placeholder)
  if not ctx._segRows then ctx._segRows = buildRows(hf) end
  -- Registered on every render: ClearScroll reassigns the refreshers, and a slash write or a
  -- profile switch reaches the page through them.
  ctx.refreshers[#ctx.refreshers + 1] = function() paintSegments(ctx) end
  paintSegments(ctx)
end
TT._drawSegments = drawSegments   -- tests only

-- ── the host-drawn blocks ────────────────────────────────────────────────────────────────────

local function containerActs(ctx)
  O.InlineButtonPair(ctx,
    { text = L["Reset tooltip layout\226\128\166"],
      tooltip = L["Put the container order, the hidden containers, the icons, the icon size and the layout back to their defaults. Asks first."],
      onClick = function() TT.ConfirmReset() end }, nil)
end

TT.AFTER_GROUP = { Containers = containerActs }

local TAB_OPTS = {
  beforeGroup = { Containers = drawSegments },
  rerender = function(ctx) O.RefreshPanel(ctx, true) end,
}

local function render(ctx)
  -- The reorder controller first, before any widget is made (options-ui-§18), and the browser
  -- closed when the Containers tab is not the one being drawn.
  cancelSegments(ctx)
  if ctx.activeTab ~= "Containers" then TT.CancelBrowser() end
  O.ClearScroll(ctx)
  O.RenderTabbedSchema(ctx, NS.SchemaTooltip.PAGE, TT.AFTER_GROUP, nil, TAB_OPTS)
  if ctx.scroll and ctx.scroll.DoLayout then ctx.scroll:DoLayout() end
end
TT._render = render   -- tests only

TT.DEFAULTS_TOOLTIP = "Restores every setting on the Tooltip page to its default. Other pages are not changed."

--- The page builder (settings/Panel.lua P:Register, between General and Toasts).
function TT.Build(mainCategory)
  local ctx = O.CreatePanel(nil, "Tooltip", {
    pageKey = NS.SchemaTooltip.PAGE, defaultsButton = true,
    defaultsTooltip = TT.DEFAULTS_TOOLTIP .. " " .. O.KEYBINDS_UNCHANGED,
  })
  TT.ctx = ctx
  ctx.panel.defaultsOnClick = function() O.RestoreDefaults(NS.SchemaTooltip.PAGE, ctx); redraw() end
  O.SetRenderer(ctx, render)
  -- Leaving the page closes the browser, as Cancel (the browser is the page's companion window).
  if ctx.panel.HookScript then ctx.panel:HookScript("OnHide", TT.CancelBrowser) end
  Settings.RegisterCanvasLayoutSubcategory(mainCategory, ctx.panel, "Tooltip")
end
