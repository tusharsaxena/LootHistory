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
    OnAccept = function()
      if O.RefuseInCombat("reset", "tooltip layout") then return end   -- options-ui-§2
      TT.ResetLayout()
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
    preferredIndex = 3,
  }
end

--- The Reset tooltip layout button's click: asks first, or resets at once where nothing can ask.
--- Refused in combat through the library first (options-ui-§2, LibKa0s Options 41); the accept asks again.
function TT.ConfirmReset()
  if O.RefuseInCombat("reset", "tooltip layout") then return end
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

--- The stored order: all six containers, the player's order first (HoldingsTip.SegmentOrder). The
--- warband bank is in it on WoW Forever too, so one profile keeps one order on both clients.
function TT.Order()
  return NS.HoldingsTip.SegmentOrder(NS.Schema:Get(SEGMENTS))
end

--- Whether this client has the container (WoW Forever has no warband bank, clients-§4).
local function available(c)
  return c ~= CONT.TABS or C.FEATURE.warbandBank == true
end
TT._available = available   -- tests only

--- The editor's rows (#45, F53): the stored order (`order`, else TT.Order()) less the containers this
--- client lacks, so WoW Forever draws no Warband bank row.
function TT.ShownOrder(order)
  local out = {}
  for _, c in ipairs(order or TT.Order()) do
    if available(c) then out[#out + 1] = c end
  end
  return out
end

--- The nearest container to order[i] this client has, stepping by `step` (-1 before, 1 after).
local function shownNear(order, i, step)
  local j = i + step
  while order[j] and not available(order[j]) do j = j + step end
  return order[j]
end

local function indexOf(list, v)
  for i = 1, #list do if list[i] == v then return i end end
  return nil
end

--- Put each container this client lacks back into `shown`, the drawn rows' new order, beside the
--- neighbor it had in the stored `order`: after the shown one stored before it, or, when that is the
--- dragged `moved` or there is none, before the one stored after it; with neither, at its stored index.
local function keepUnavailable(order, shown, moved)
  for i, c in ipairs(order) do
    if not available(c) then
      local before, after = shownNear(order, i, -1), shownNear(order, i, 1)
      local at
      if before and before ~= moved then at = indexOf(shown, before) + 1
      elseif after and after ~= moved then at = indexOf(shown, after)
      else at = math.min(i, #shown + 1) end
      table.insert(shown, at, c)
    end
  end
  return shown
end

--- One drag (the reorder pool's onMove): the row at index `from` moves to `to`, both indices of the drawn
--- rows (TT.ShownOrder), written as one splice of the whole stored order, one write and one
--- SETTINGS_CHANGED (spec 2.1). A container this client lacks keeps its stored place (#45, F53).
function TT.MoveSegment(from, to)
  local order = TT.Order()
  local shown = TT.ShownOrder(order)
  if not (shown[from] and shown[to]) or from == to then return false end
  local c = table.remove(shown, from)
  table.insert(shown, to, c)
  local ok = NS.Schema:Set(SEGMENTS, keepUnavailable(order, shown, c)) == true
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

-- The seam's glyph test, read at call time and nil-safe: a seam that lost a member (the
-- library-less stub, a test's empty table) answers no glyph.
local function isGlyph(icon)
  local IB = NS.IconBrowserLib
  return type(IB) == "table" and type(IB.IsGlyph) == "function" and IB.IsGlyph(icon) ~= nil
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
    owner = addonName, title = NS.BRAND_SHORT, db = NS.db,   -- the bare name (standalone-windows, *Title text*)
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

--- The lease itself, or nil without the major: the addon's one icon browser, which the Toasts page's
--- Layout tab hosts its Icon picker on too (#43 F46), so its stand-down here covers that picker.
function TT.Lease() return leaseOf() end

-- THE COLOR PICKER OUTLIVES ITS SWATCH: the swatch is the library's (O.IconChooser, IC-LH), which
-- notes the click that left Blizzard's non-modal ColorPickerFrame shown and hides it when that
-- swatch is released, a render of the Containers tab. The picker is not modal, so the page also
-- closes one of its swatches left up when nothing is released: the settings window's hide and the
-- addon's stand-down (TT.CancelBrowser, TT.StandDown), and a drag or any repaint that hands the
-- swatch's slot to another container (paintRow below), so no tick writes a color from a page no one
-- sees or onto the container that moved into the slot (F22).

--- The editor's slot whose swatch left Blizzard's picker up (the library's note of it), or nil.
local function pickerSlot()
  local lib = LibStub and LibStub("LibKa0s-Options-1.0", true)
  local ownerOf = lib and lib.__iconChooserPickerOwner
  local swatch = type(ownerOf) == "function" and ownerOf() or nil
  local ctx = TT.ctx
  if not (swatch and ctx) then return nil end
  for _, r in ipairs(ctx._segRows or {}) do
    if r.chooser and r.chooser.swatch == swatch then return r end
  end
  return nil
end
TT._pickerSlot = pickerSlot   -- tests only

--- Hide Blizzard's picker when slot `r` (else any of the editor's slots) left it up.
local function closePicker(r)
  local owner = pickerSlot()
  if not owner or (r and owner ~= r) then return end
  local picker = ColorPickerFrame
  if picker and picker.IsShown and picker:IsShown() then picker:Hide() end
end

--- Close the browser without choosing (leaving the page or the Containers tab), and a color picker
--- one of the rows' swatches left up.
function TT.CancelBrowser()
  if lease then lease:Cancel() end
  closePicker()
end

-- The addon's stand-down and stand-up (core/LifecycleSetup.lua): a stand-down closes the browser and
-- a row's color picker, and refuses an Open until the stand-up. The icon buttons say so meanwhile
-- (iconState below).
function TT.StandDown()
  local l = leaseOf()
  if l then l:StandDown() end
  closePicker()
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

local chooserFor   -- the chooser drawn for a container now (the editor's, below)

--- Open the browser for container `c` (its icon, or its Choose icon... button), through the row's
--- O.IconChooser handle: the library opens the lease on the stored pick (refused in combat), a glyph
--- in its stored color, and its Choose writes through the row's spec (TT.SetIcon). The D29 defaults
--- are paths no tab owns (the Game icons tab owns only texture ids), so with nothing selected the
--- Game icons tab is shown, on its items (spec A7). Cancel writes nothing.
--- @return boolean opened
function TT.PickIcon(c)
  if not iconState(c) then return false end
  local h, r = chooserFor(c)
  if not h then return false end
  r.openFor = c   -- the request's container: its Choose writes only while the slot still holds it
  if not h.Open() then return false end
  local b = TT.Browser()
  local state = b and b:State()
  if state and state.selected == nil then
    b:SetTab("game")
    b:SetFilter("items")
  end
  return true
end

-- ── the segment editor (spec 2.1; the settings/PanelAuction.lua precedent) ───────────────────
--
-- `[handle] [shown] [name] [chooser]`, one row per container, where the chooser is the library's
-- icon chooser row (O.IconChooser, LibKa0s v1.123.0 OptionsIconChooser minor 1, promoted from the
-- row Quick Comms and this file each built by hand; IC-LH): the icon as it is drawn, Choose icon...
-- after a gap, the clear mark, then the Icon color swatch. The row frames are real frames, made once
-- per session on a host this file owns and re-parented to a fresh placeholder on every render of the
-- Containers tab, as the AH price table's are. Each render puts a fresh chooser on each row (AceGUI's
-- pool, so nothing is allocated twice) and the placeholder's release gives it back. The host draws no
-- row fill or border; the reorder list's boxes are the chrome (options-ui-§18). Without
-- LibKa0s-Widgets-1.0 there is no handle and no box, and the rows still show and hide.

-- The chooser's preview is 44 px tall (the library's PREVIEW_H), so a row is a little taller.
local ROW_H = 46
-- The columns from the handle's gutter: the box, the name, the chooser.
local COL = { check = 0, name = 30, icon = 140 }
TT._COL = COL   -- tests only
-- The chooser row's width: the preview (36) and its gap (8), Choose icon... and the swatch at 0.4
-- each, and the clear's 24 sum to 348 of it, so AceGUI's Flow layout never wraps the swatch.
local CHOOSER_W = 350
TT._CHOOSER_W = CHOOSER_W   -- tests only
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

local function paintText(fs, token)
  NS.Skin.Text(fs, token, PANEL)
  fs:SetTextColor(NS.SkinPanelColor(token))
end

local function handleGutter()
  local box = NS.ReorderRowBox and NS.ReorderRowBox()
  return (box and box.HANDLE_W) or 0
end

--- End a drag in flight on the container list and take it off the page: called at the top of every
--- render and at the stand-down. The pooled list itself (ctx._segPool) is kept for the session, so
--- the next draw binds its rows again and makes no frame (LibKa0s#161).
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

--- Why a row's controls are off, or nil while they are live: the parent rows (options-ui-§22). A
--- container this client lacks has no row (TT.ShownOrder, #45 F53), so it needs no reason here.
local function rowReason(_)
  if NS.SchemaTooltip._offBreakdown() then
    local ST = NS.SchemaTooltip
    if ST._offLedger() then return ST.NEEDS_LEDGER end
    return ST._offBlock() and ST.NEEDS_ENABLED_TAB or ST.NEEDS_BREAKDOWN_TAB
  end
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
    return C.TIP_CONTAINER_LABEL[c], COUNTS[c]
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

-- ── the row's chooser (O.IconChooser, IC-LH) ─────────────────────────────────────────────────

-- The chooser's words where this addon's differ from the library's (spec.L, read with rawget). The
-- hovers are this file's own (chooserTip), since each names the slot's container now and its reason.
local WORDS = { CHOOSE = L["Choose icon\226\128\166"], CLEAR = L["Clear icon"], COLOR = L["Icon color"] }

-- The library adds its "Icon" label and its row to `parent`; the row's name is this editor's label,
-- so the chooser is built into a parent that keeps nothing, its label released and its row placed.
local DISCARD = { AddChild = function() end }

--- A slot's chooser spec, made once with the slot: every member reads the slot's container at call
--- time, so a slot repainted for another container (a drag) reads and writes that one. A pick equal
--- to the default is stored as none (TT.SetIcon), so `get` answers nil while the default is drawn and
--- the library idles the clear.
local function chooserSpec(r)
  return {
    L = WORDS,
    get = function()
      local c = r._c
      if not c then return nil, nil end
      return stored(ICONS)[c], TT.ColorOf(c)
    end,
    default = function() return r._c and C.TIP_ICONS[r._c] or nil end,
    choose = function(icon, color) if r._c then TT.SetIcon(r._c, icon, color) end end,
    -- The picker's ticks write to the container the swatch was clicked for, and to no other: a
    -- slot repainted for another container since (paintRow closes the picker) writes nothing.
    setColor = function(color)
      local c = r._c
      if c and (r.pickFor == nil or r.pickFor == c) then TT.SetColor(c, color) end
    end,
    -- The browser's Choose writes only while the page is up and the slot still holds the container
    -- it was opened for (TT.PickIcon): a reorder by profile, slash or keybind while it is open
    -- closes it unwritten, as the browser's own valid() rule.
    valid = function() return stillOpen() and (r.openFor == nil or r.openFor == r._c) end,
  }
end

-- The container a swatch's click was for, noted on its slot (r.pickFor) whatever the library's
-- picker does; each pooled swatch frame is hooked once and pointed at the slot drawing it now.
local swatchSlot = setmetatable({}, { __mode = "k" })
local swatchHooked = setmetatable({}, { __mode = "k" })

local function noteSwatch(r, swatch)
  local f = swatch and swatch.frame
  if type(f) ~= "table" then return end
  swatchSlot[f] = r
  if swatchHooked[f] or type(f.HookScript) ~= "function" then return end
  swatchHooked[f] = true
  f:HookScript("OnClick", function(self)
    local slot = swatchSlot[self]
    if slot then slot.pickFor = slot._c end
  end)
end

local function pickBody(c) return (select(2, iconState(c))) end

local function clearBody(c)
  return rowReason(c) or (stored(ICONS)[c] and "Put back this container's default icon, the game's own, and drop its color."
    or "The default icon is in use.")
end

local function colorBody(c)
  return rowReason(c) or "The color this container's glyph is drawn in. Only a glyph takes a color; white is none."
end

-- A chooser control's hover, read on enter for the slot's container now, with the row's reason on
-- every control (options-ui-§22), through the Compat body placement.
local function chooserTip(w, r, title, body)
  w:SetCallback("OnEnter", function()
    local c = r._c
    if c then NS.Compat.ShowTextTooltip(w.frame, title(c), body(c)) end
  end)
  w:SetCallback("OnLeave", function() NS.Compat.HideTooltipFor(w.frame) end)
end

local function containerName(c) return C.TIP_CONTAINER_LABEL[c] end
local function chooseWord() return WORDS.CHOOSE end
local function clearWord() return WORDS.CLEAR end
local function colorWord() return WORDS.COLOR end

--- Put a fresh chooser on slot `r` for this render, on the page's IB lease. Without O.IconChooser
--- (an Options copy older than minor 39) the slot keeps its box and name, and no chooser.
local function buildChooser(ctx, r)
  if type(O.IconChooser) ~= "function" then return end
  r.spec.lease = leaseOf()
  local h = O.IconChooser(ctx, r.spec, DISCARD)
  if not h then return end
  h.label:Release()
  local row = h.row
  row.frame:SetParent(r.frame)
  row.frame:ClearAllPoints()
  row.frame:SetPoint("LEFT", r.frame, "LEFT", r.gutter + COL.icon, 0)
  row:SetWidth(CHOOSER_W)
  row:DoLayout()
  row.frame:Show()
  -- The openers go through TT.PickIcon (the row's gate, then the Game icons tab for a default); the
  -- clear repaints its slot after, so the row's state is put back over the library's paint.
  local function pick() if r._c then TT.PickIcon(r._c) end end
  h.preview:SetCallback("OnClick", pick)
  h.choose:SetCallback("OnClick", pick)
  h.clear:SetCallback("OnClick", function() if h.Clear() and r._c then r:paint() end end)
  -- The library's swatch write (h.SetColor, read at call time by its swatch callback) repaints the
  -- chooser from its own lock only, after a written or combat-refused tick; the slot repaints after
  -- it, so the stand-down's grays on the browser's openers are put back.
  local libSetColor = h.SetColor
  h.SetColor = function(...)
    local written = libSetColor(...)
    if r._c then r:paint() end
    return written
  end
  chooserTip(h.preview, r, containerName, pickBody)
  chooserTip(h.choose, r, chooseWord, pickBody)
  chooserTip(h.clear, r, clearWord, clearBody)
  if h.swatch then chooserTip(h.swatch, r, colorWord, colorBody) end
  r.pickFor = nil
  noteSwatch(r, h.swatch)
  r.chooser = h
end

--- Give back every slot's chooser (its release hides a color picker its swatch opened).
local function releaseChoosers(ctx)
  for _, r in ipairs(ctx._segRows or {}) do
    local h = r.chooser
    r.chooser, r.pickFor = nil, nil
    if h and h.swatch and type(h.swatch.frame) == "table" then swatchSlot[h.swatch.frame] = nil end
    if h then h.row:Release() end
  end
end
TT._releaseChoosers = releaseChoosers   -- tests only

chooserFor = function(c)
  local ctx = TT.ctx
  for _, r in ipairs(ctx and ctx._segRows or {}) do
    if r._c == c then return r.chooser, r end
  end
  return nil
end

--- One container row's cells, made once on the pooled list's row frame `rf` (its create): the tick,
--- the name and the chooser's spec. paintRow fills it for a container on every bind.
local function makeRow(rf)
  local gutter = handleGutter()
  local r = { frame = rf, gutter = gutter }
  checkCell(rf, r, gutter)
  nameCell(rf, r, gutter)
  r.spec = chooserSpec(r)
  r.paint = function(self) paintRow(self, self._c, stored(HIDDEN), previewSize()) end
  return r
end

--- Repaint a slot's chooser for container `c`: the library paints the pick (IB.Resolve: the stored
--- pick, else the D29 default; a glyph whole and in its color, a game icon cropped; the clear idle
--- at the default; the swatch live on a glyph), the preview takes the Icon size, then the row's
--- state grays what it must: the browser's openers while no pick can be made (iconState: the row
--- off, no library, the stand-down), the clear and the swatch while the row is off.
local function paintChooser(r, c, live, size)
  local h = r.chooser
  if not h then return end
  r.spec.owner = c
  h.Paint()
  h.preview:SetImageSize(size, size)
  if not iconState(c) then
    h.preview:SetDisabled(true)
    h.choose:SetDisabled(true)
  end
  if not live then
    h.clear:SetDisabled(true)
    if h.swatch then h.swatch:SetDisabled(true) end
  end
end

--- Repaint one slot for container `c`.
paintRow = function(r, c, hidden, size)
  -- A slot handed to another container (a drag, a profile's order) first closes a picker its swatch
  -- left up, while the slot still names the container the picker was for.
  if r._c ~= nil and r._c ~= c then closePicker(r) end
  r._c = c
  local live = rowReason(c) == nil
  r.check:SetValue(hidden[c] ~= true)
  r.check:SetDisabled(not live)
  r.name:SetText(C.TIP_CONTAINER_LABEL[c])
  paintText(r.name, live and "text.body" or "text.disabled")
  paintChooser(r, c, live, size)
  return live
end

-- What the container list binds from, set by paintSegments before each Refresh: the stored order,
-- the hidden set, the icon size and whether the breakdown is off (no drag then).
local SEG = { order = {}, hidden = {}, size = 0, off = false }
local function readSeg()
  SEG.order, SEG.hidden, SEG.size = TT.ShownOrder(), stored(HIDDEN), previewSize()
  SEG.off = NS.SchemaTooltip._offBreakdown() and true or false
end

--- The session's pooled container list on host `hf` (LibKa0s#161), made on the first draw: one row a
--- container this client has (#45, F53), made once and bound to a container on every repaint.
--- ctx._segRows holds each row's cells, by slot.
local function ensureSegments(ctx, hf)
  if ctx._segPool then return ctx._segPool end
  readSeg()   -- the pool binds as it is made, so its rows (and the choosers drawn on them) exist now
  local rows = {}
  ctx._segRows = rows
  ctx._segPool = NS.MakeReorderPool and NS.MakeReorderPool(hf, {
    stride = ROW_H,
    handleTooltip = L["Drag to reorder"],
    count = function() return #SEG.order end,
    create = function(row) row.r = makeRow(row); rows[row.slot] = row.r end,
    bind = function(row, i)
      local c = SEG.order[i]
      local live = paintRow(row.r, c, SEG.hidden, SEG.size)
      return { draggable = not SEG.off, dimmed = not live, ghostText = C.TIP_CONTAINER_LABEL[c] }
    end,
    onMove = function(from, to) TT.MoveSegment(from, to) end,
  }) or nil
  return ctx._segPool
end

--- Repaint every slot in the stored order: the pooled list binds its rows again and makes no frame
--- (LibKa0s#161), so it is safe outside a render.
local function paintSegments(ctx)
  local list = ctx._segPool
  if not list then return end
  readSeg()
  list:Refresh()
  ctx._segList = list
end
TT._paintSegments = paintSegments   -- tests only

-- Only while the editor is on screen: a parked host must not be handed a new controller.
repaint = function()
  local ctx = TT.ctx
  if ctx and ctx._segHost and ctx._segHost:IsShown() and ctx.activeTab == "Containers" then
    paintSegments(ctx)
  end
end

-- A skin switch: the parked or shown slots repainted in place, their held checkboxes and the
-- choosers' Choose icon... and swatch too.
local function repaintSkin()
  local ctx = TT.ctx
  if not (ctx and ctx._segRows) then return end
  local hidden, size = stored(HIDDEN), previewSize()
  for _, r in ipairs(ctx._segRows) do
    if r._c then paintRow(r, r._c, hidden, size) end
    NS.SkinPaintAce(r.check)
    local h = r.chooser
    if h then
      NS.SkinPaintAce(h.choose)
      if h.swatch then NS.SkinPaintAce(h.swatch) end
    end
  end
end
if NS.Skin and NS.Skin.OnLooksChanged then NS.Skin.OnLooksChanged(repaintSkin) end

--- Park the host on the panel (hidden) when its placeholder is released, unless a newer one has it,
--- and give back the rows' choosers drawn for it.
local function parkOnRelease(ctx, hf, placeholder)
  NS.SkinOnRelease(placeholder, function(w)
    if hf:GetParent() == w.frame then
      releaseChoosers(ctx)
      hf:Hide(); hf:SetParent(ctx.panel); hf:ClearAllPoints()
    end
  end)
end

--- The editor, drawn at the top of the Containers tab (the tab's beforeGroup seam): a line saying
--- what it does, then one row per container this client has, on the session's host.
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
  placeholder:SetHeight(ROW_H * #TT.ShownOrder(NS.HoldingsTip.ALL) + 8)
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
  ensureSegments(ctx, hf)
  releaseChoosers(ctx)
  for _, r in ipairs(ctx._segRows) do buildChooser(ctx, r) end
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

TT.DEFAULTS_TOOLTIP = "Restore every Tooltip setting on this profile to its default: the block's lines, its look "
  .. "and the containers. Other pages are not changed."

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
