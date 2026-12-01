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

-- ── the stored containers (the four whole-value rows, spec A5) ───────────────────────────────

local SEGMENTS, HIDDEN, ICONS = "settings.tooltip.segments", "settings.tooltip.hidden", "settings.tooltip.icons"
local COLORS = "settings.tooltip.iconColors"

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

-- The seam's glyph helpers, read at call time and nil-safe: a seam that lost a member (the
-- library-less stub, a test's empty table) answers no glyph and no tint.
local function isGlyph(icon)
  local IB = NS.IconBrowserLib
  return type(IB) == "table" and type(IB.IsGlyph) == "function" and IB.IsGlyph(icon) ~= nil
end

local function tintOf(color)
  local IB = NS.IconBrowserLib
  if not (type(IB) == "table" and type(IB.Tint) == "function") then return nil end
  return IB.Tint(color)
end

-- Write container `c`'s glyph color (nil: none) when it moved; answers whether the row took it.
local function writeColor(c, color)
  local colors = stored(COLORS)
  if colors[c] == color then return true end
  colors = copyOf(colors)
  colors[c] = color
  return NS.Schema:Set(COLORS, colors) == true
end

--- A container's icon pick, or nil to put its D29 default back (the row's clear mark), with the
--- glyph color the browser handed back (F22). A pick equal to the default is stored as none, so the
--- clear mark reads "default in use"; a color is kept only with a glyph (an item icon takes none),
--- so a clear or a game icon drops it. Each row is written only when it moved.
function TT.SetIcon(c, icon, color)
  local icons = copyOf(stored(ICONS))
  if icon == C.TIP_ICONS[c] then icon = nil end
  if not (color and isGlyph(icon)) then color = nil end
  local ok = true
  if icons[c] ~= icon then
    icons[c] = icon
    ok = NS.Schema:Set(ICONS, icons) == true
  end
  ok = writeColor(c, color) and ok
  repaint()
  return ok
end

--- A container's glyph color from the swatch (F22): "rrggbb", or nil for white (none). Refused
--- while the container's icon is no glyph, since only a glyph takes a color.
function TT.SetColor(c, color)
  if not isGlyph(TT.IconOf(c)) then return false end
  return writeColor(c, color or nil)
end

--- A container's stored glyph color, or nil.
function TT.ColorOf(c)
  return stored(COLORS)[c]
end

--- The icon a container is drawn with: the player's pick, else the D29 default.
function TT.IconOf(c)
  return stored(ICONS)[c] or C.TIP_ICONS[c]
end

-- ── the icon browser (spec 2.2; LibKa0s-IconBrowser-1.0 through core/IconBrowserSetup.lua) ───

local iconState   -- whether a container's icon can be picked now (the editor's, below)

-- THE LEASE (IconBrowser minor 3, RV124A-LH): IB.Lease is the seam this page carried by hand, the
-- one browser built on the first ask, closed on the addon's stand-down (and an Open refused until the
-- stand-up), on an AceDB profile change, copy or reset, and when the settings window hides. The lease
-- is made on the first call, never at load: this file loads before OnInitialize makes NS.db, and the
-- lease registers its profile callbacks on the db it is given. The degraded stub has no Lease (and
-- no New), so there is no lease, no browser, and the icon buttons say why (iconState below).
local lease

local function schedule(sec, fn)
  local timer = C_Timer
  if timer and timer.After then return timer.After(sec, fn) end
  fn()
end

--- The one browser, built on the first ask, or nil without the major or the Options instance. Every
--- tab is offered, the Glyphs tab with its set filter, color swatch and search (feedback round F22,
--- which retired spec A6's hidden tab): the addon ships the whole catalog (`LibKa0s icons: all` in
--- CLAUDE.md), and a glyph is drawn in its container's color.
local function leaseOf()
  if lease then return lease end
  local IB = NS.IconBrowserLib
  if not (IB and type(IB.Lease) == "function") then return nil end
  lease = IB.Lease({
    owner = addonName, title = NS.BRAND, db = NS.db,
    helpers = function() return type(O) == "table" and O or nil end,
    print = function(line) NS.Print(line) end,
    schedule = schedule, copyWindow = NS.CopyWindow,
    layers = { strata = C.LAYERS.STRATA.MODAL, popup = C.LAYERS.STRATA.POPUP },
  })
  return lease
end

function TT.Browser()
  local l = leaseOf()
  return l and l:Browser() or nil
end

-- THE COLOR PICKER OUTLIVES ITS SWATCH (Quick Comms' settings/Editors.lua). Blizzard's
-- ColorPickerFrame is not modal, and a row's swatch opened it; left up when the page goes, it would
-- go on writing a container's color from a page no one sees. So the row whose swatch opened it is
-- noted (a click that leaves the picker shown), the container it opened for kept with it, and the
-- picker is hidden where the browser is canceled.
local pickerRow

local function releasePicker()
  local r = pickerRow
  pickerRow = nil
  if r then r.pickFor = nil end
  local picker = ColorPickerFrame
  if r and picker and picker:IsShown() then picker:Hide() end
end
TT._releasePicker = releasePicker   -- tests only

--- Close the browser without choosing, and the swatch's color picker (leaving the page or the
--- Containers tab).
function TT.CancelBrowser()
  if lease then lease:Cancel() end
  releasePicker()
end

-- The addon's stand-down and stand-up (core/LifecycleSetup.lua): a stand-down closes the browser and
-- refuses an Open until the stand-up. The icon buttons say so meanwhile (iconState below).
function TT.StandDown()
  local l = leaseOf()
  if l then l:StandDown() end
  releasePicker()
end

function TT.StandUp()
  local l = leaseOf()
  if l then l:StandUp() end
end

--- Whether the request a container's button opened is still live: the page shown, on Containers.
local function stillOpen()
  local ctx = TT.ctx
  return ctx ~= nil and ctx.panel:IsShown() and ctx.activeTab == "Containers"
end

--- Open the browser for container `c` (its icon, or its Choose icon... button). A stored pick opens
--- on the tab that owns it, a glyph in its stored color. The D29 defaults are paths no tab owns (the
--- Game icons tab owns only texture ids), so with nothing selected the Game icons tab is shown, on
--- its items (spec A7). Choose writes the pick and a glyph's color; Cancel writes nothing.
--- @return boolean opened
function TT.PickIcon(c)
  if not iconState(c) then return false end
  local b = TT.Browser()
  if not b then return false end
  local opened = b:Open({
    icon = TT.IconOf(c), color = TT.ColorOf(c), owner = c, valid = stillOpen,
    onChoose = function(icon, color) TT.SetIcon(c, icon, color) end,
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
-- `[handle] [shown] [name] [icon] [Choose icon...] [clear] [swatch]`, one row per container (the
-- chooser run from the icon on is Quick Comms' settings/Editors.lua IconChooser, feedback round F22:
-- the icon, Choose icon... after a gap, the clear mark right after it, then the Icon color swatch). The rows are real frames, made
-- once per session on a host this file owns and re-parented to a fresh placeholder on every render
-- of the Containers tab, as the AH price table's are: nothing is allocated twice. The host draws no
-- row fill or border; the reorder list's boxes are the chrome (options-ui-§18). Without
-- LibKa0s-Widgets-1.0 there is no handle and no box, and the rows still show and hide.

local ROW_H = 26
-- The columns from the handle's gutter: the box, the name, the icon (PREVIEW_MAX wide), Choose
-- icon... CHOOSER_GAP after it, the clear mark's CLEAR_W cell, the swatch.
local CHOOSER_GAP, CHOOSE_W, CLEAR_W, CLEAR_GLYPH, SWATCH_W = 8, 110, 24, 16, 120
local COL = { check = 0, name = 30, icon = 140 }
COL.choose = COL.icon + 24 + CHOOSER_GAP
COL.clear = COL.choose + CHOOSE_W
COL.swatch = COL.clear + CLEAR_W
TT._COL = COL   -- tests only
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
  if lease and lease:IsStoodDown() then return false, NS.RefusalLine and NS.RefusalLine() or nil end
  return true, "Click to pick this container's icon: the game's icons, the raid markers or the LibKa0s glyphs."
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

-- Choose icon... (F22): the same browser the icon opens, a held AceGUI Button as the box is.
local function chooseCell(rf, r, gutter)
  local btn = NS.Panel._acquire("Button")
  btn:SetText(L["Choose icon\226\128\166"])
  btn:SetWidth(CHOOSE_W)
  btn.frame:SetParent(rf)
  btn.frame:ClearAllPoints()
  btn.frame:SetPoint("LEFT", rf, "LEFT", gutter + COL.choose, 0)
  btn.frame:Show()
  btn:SetCallback("OnClick", function() if r._c then TT.PickIcon(r._c) end end)
  btn:SetCallback("OnEnter", function()
    local c = r._c
    if c then NS.Compat.ShowTextTooltip(btn.frame, L["Choose icon\226\128\166"], select(2, iconState(c))) end
  end)
  btn:SetCallback("OnLeave", function() NS.Compat.HideTooltipFor(btn.frame) end)
  r.choose = btn
end

-- The swatch's write: the picked color as stored (white is none), for the container it opened on.
local function swatchWrite(r, red, green, blue)
  local c = r.pickFor or r._c
  if not c then return end
  local IB = NS.IconBrowserLib
  local picked = type(IB.ColorFrom) == "function" and IB.ColorFrom(red, green, blue) or nil
  if TT.ColorOf(c) ~= picked and TT.SetColor(c, picked) and r._c == c then
    local hidden, picks = stored(HIDDEN), stored(ICONS)
    r:paint(hidden, picks)
  end
end

-- The Icon color swatch (F22): an AceGUI ColorPicker held per row, live only while the container's
-- icon is a glyph. AceGUI's ColorPicker sends OnValueChanged on every drag tick and OnValueConfirmed
-- on OK or Cancel (Cancel with the old color), so it writes on both, only when the color moved.
local function swatchCell(rf, r, gutter)
  local sw = NS.Panel._acquire("ColorPicker")
  sw:SetLabel(L["Icon color"])
  sw:SetHasAlpha(false)
  sw:SetWidth(SWATCH_W)
  sw.frame:SetParent(rf)
  sw.frame:ClearAllPoints()
  sw.frame:SetPoint("LEFT", rf, "LEFT", gutter + COL.swatch, 0)
  sw.frame:Show()
  local function pick(_, _, red, green, blue) swatchWrite(r, red, green, blue) end
  sw:SetCallback("OnValueChanged", pick)
  sw:SetCallback("OnValueConfirmed", pick)
  -- The row that opened the picker, and for which container (a repaint may move the slot on).
  if sw.frame.HookScript then
    sw.frame:HookScript("OnClick", function()
      local picker = ColorPickerFrame
      if picker and picker:IsShown() then pickerRow, r.pickFor = r, r._c end
    end)
  end
  sw:SetCallback("OnEnter", function()
    if r._c then
      NS.Compat.ShowTextTooltip(sw.frame, L["Icon color"],
        rowReason(r._c) or "The color this container's glyph is drawn in. Only a glyph takes a color; white is none.")
    end
  end)
  sw:SetCallback("OnLeave", function() NS.Compat.HideTooltipFor(sw.frame) end)
  r.swatch = sw
end

-- The clear mark (F22, the row's default-icon reset mark moved after Choose icon...): the
-- container back to its default Blizzard icon, and its glyph color with it.
local function clearButton(rf, r, gutter)
  local b = CreateFrame("Button", nil, rf)
  b:SetSize(CLEAR_GLYPH, CLEAR_GLYPH)
  b:SetPoint("LEFT", rf, "LEFT", gutter + COL.clear + (CLEAR_W - CLEAR_GLYPH) / 2, 0)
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
    local body = stored(ICONS)[c] and "Put back this container's default icon, the game's own, and drop its color."
      or "The default icon is in use."
    return L["Clear icon"], rowReason(c) or body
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
  hit:SetSize(COL.icon - COL.name - 8, ROW_H)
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

local paintRow   -- a slot's repaint, below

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
    nameCell(rf, r, gutter)
    r.icon = iconButton(rf, r, gutter)
    chooseCell(rf, r, gutter)
    r.reset = clearButton(rf, r, gutter)
    swatchCell(rf, r, gutter)
    r.paint = function(self, hidden, picks) paintRow(self, self._c, hidden, picks, previewSize()) end
    rows[i] = r
  end
  return rows
end

-- The icon's preview: a glyph whole and in its color (white, untinted, without one), anything else
-- trimmed and untinted. A pooled texture keeps the last tint it was given, so every paint sets one.
local function paintPreview(tex, icon, color)
  tex:SetTexture(icon)
  local glyph = isGlyph(icon)
  if glyph then tex:SetTexCoord(0, 1, 0, 1) else tex:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
  local red, green, blue = tintOf(glyph and color or nil)
  if red then tex:SetVertexColor(red, green, blue) end
end

--- Repaint one slot for container `c`.
paintRow = function(r, c, hidden, picks, size)
  r._c = c
  local live = rowReason(c) == nil
  local icon, color = picks[c] or C.TIP_ICONS[c], TT.ColorOf(c)
  local pickable = (iconState(c))
  r.check:SetValue(hidden[c] ~= true)
  r.check:SetDisabled(not live)
  r.icon:SetSize(size, size)
  paintPreview(r.icon.tex, icon, color)
  r.icon:SetEnabled(pickable)
  r.icon:SetAlpha(live and 1 or 0.45)
  r.choose:SetDisabled(not pickable)
  r.name:SetText(C.TIP_CONTAINER_LABEL[c])
  paintText(r.name, live and "text.body" or "text.disabled")
  local custom = picks[c] ~= nil
  r.reset:SetEnabled(live and custom)
  r.reset:SetShown(r.reset.art ~= nil)
  r.reset.tex:SetVertexColor(NS.SkinPanelColor((live and custom) and "icon.hot" or "icon.dim"))
  local glyph = isGlyph(icon)
  local red, green, blue = tintOf(color)
  if red then r.swatch:SetColor(red, green, blue, 1) end
  r.swatch:SetDisabled(not (live and glyph))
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
    NS.SkinPaintAce(r.choose)
    NS.SkinPaintAce(r.swatch)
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
    .. "icon or Choose icon\226\128\166 to pick another. A glyph takes the Icon color; the game's icons keep "
    .. "their own."], { fontObject = "GameFontHighlightSmall" })
  O.AddSpacer(scroll, O.ROW_VSPACER)   -- F35: a note never sits flush on the control below it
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
