-- LibKa0s-IconBrowser-1.0 — IconBrowser.lua: the icon browser, a window over whatever opened it
-- where an icon is picked from every tab IconBrowserSources.lua offers the host, and a glyph's color
-- with it. Built by `IB:New(spec)`, once per host; each browser holds its own selection, search and
-- window.
--
--     window   IconBrowserWindow.lua's, titled `spec.title` (the host's brand)
--     header   Choose an icon, the gold rule under it
--     tabs     the host's own tabs first, then [ Markers ][ Game icons ][ Glyphs ] less the ones
--              `spec.hide` names (the host's Options instance's tab strip)
--     toolbar  Game icons: Show All / Spells / Items. Glyphs: Show All or one icon set (Open
--              Iconic / Phosphor / Game-icons, from the library), then the glyph color swatch (any
--              tab whose descriptor says `swatch`). Then the search box (LibKa0s-Widgets-1.0's
--              lib.SearchBox from minor 6: a magnifier, a hint, its own clear mark),
--              and at the right how many icons the tab holds, or "N of M icons" while a search
--              narrows it.
--     grid     COLS x ROWS icons and a scrollbar, GRID_GAP under the toolbar; the mouse wheel
--              scrolls too
--     hint     Game icons only: search by texture id, Wowhead for a name, and a button that shows
--              Wowhead's icon address in a copy window (the client cannot open a web page)
--     footer   the selected icon (a glyph in the color) and its name, then Choose and Cancel
--
-- Promoted from Ka0s Quick Comms (`settings/IconBrowser.lua`), because Outfitter Reborn wants the
-- same browser with the same semantics (library-stack-§7, *What earns promotion*). Every Quick
-- Comms dependency became a `spec` field: the title, the layers, the Options instance, the chat
-- line, the combat test, the timer, the copy window and the color picker's tracking. The library
-- registers no bus message: the host calls Cancel when its opener goes, and StandDown / StandUp
-- from its own lifecycle.
--
-- A click on an icon selects it, a double-click chooses it, and hovering one names it (its label,
-- or a game icon's texture id; a glyph's tooltip also names its set, and a Game-icons mark its
-- author, as CC BY 3.0 asks). Choose hands the opener the icon and, for a glyph, the color (none for
-- white), then closes. Cancel, the close X and Escape change nothing. The stored icon is preselected,
-- and the first tab that owns it (host tabs are asked first) opened and scrolled to it. An icon no
-- tab owns, or none, opens on the first tab with nothing selected: the footer asks for a click, and
-- Choose waits for one.
--
-- SEARCH filters the shown tab as it is typed (Sources.Search), from the top. The text is the
-- browser's for the session: a tab switch and a later open keep it and filter again. From minor 6 the
-- box is LibKa0s-Widgets-1.0's search box (X-10 of Ka0sAddonsCommonTasks
-- docs/2026-12-19-PERF_LOADS_WINDOWS/01_AUDIT.md, PL-LK-X2): one clear mark, the box's own (the
-- owner's ruling: one "x", never a second clear control), and the box's typing debounce, so the Game
-- icons tab's tens of thousands of ids are searched once a burst of keys, not once a key. Enter and
-- the mark apply at once; a tab switch or a redraw first applies a search still waiting
-- (lib.SearchFlush), so what was typed is never written back over. Its scope is the settings page's
-- (`panel`), with the mark kept (`clear = true`): the browser is a window over that page. And once a
-- tab with WARM_MIN icons or more shows (Game icons), its search text is built a step at a time
-- (Sources.WarmSearch through LibKa0s-Stepper-1.0, resolved at call time), so the first key typed
-- builds none in its frame; a close or a stand-down cancels the next step, a later show goes on.
--
-- THE GRID IS VIRTUALIZED: COLS x ROWS cell buttons are built once and re-dressed from the tab's
-- list at the scroll offset, so the Game icons tab's thousands of entries cost a few dozen frames.
--
-- ESCAPE hides every shown special frame, so while the browser is open the opener's own special
-- frames (`lift`) are taken out of UISpecialFrames and put back on the next frame after the browser
-- closes (`spec.schedule(0, fn)`, never while the client walks the list): Escape closes the browser
-- only. The swatch's color picker is not modal, so one the swatch opened is hidden when the browser
-- closes (`spec.releasePicker`, else the browser's own tracking).
--
-- IN COMBAT Choose is refused (`spec.inCombat`, else InCombatLockdown): nothing is handed out, the
-- browser stays open, and `spec.print` gets one gray line.
--
-- THE SKIN. Every color is a token read through the owner's facade (IconBrowserWindow.lua): the
-- selected cell `ib.selStrong`, the empty footer line `ib.note`, the hint box `drawer.boxBg` /
-- `drawer.boxBorder`, the search box the library's search box's own (`input.*`, its magnifier and
-- mark `icon.tint` / `icon.hot`; to minor 5 a hand-drawn magnifier in `log.tag` and a clear mark in
-- `ib.markGray`, which stays registered for a host that reads it), the texts their
-- roles in the skin's body face (the count `text.disabled`, the icon's name `text.heading`, the status
-- and the hint `text.highlight`), the tooltip's title `gtip.title`, its lines `gtip.value` and the
-- credit `gtip.subtle`. The scroller is the skin's ScrollBar. A cell's hover keeps the client's art,
-- tinted where a skin has a hover color. Host-drawn colors repaint on every looks change.
--
-- Depends on LibStub, the IconBrowser shell (IconBrowserSources.lua) and its window
-- (IconBrowserWindow.lua, read at call time), the host's LibKa0s Options instance (`spec.helpers`:
-- CreatePanel, TabStrip, __tipColor, AceGUI, CHROME_GAP) and LibKa0s-Core-1.0; reads
-- LibKa0s-Widgets-1.0's CopyWindow, LibKa0s-Media-1.0's Icon and LibKa0s-Tooltip-1.0 at call time.

local lib = LibStub and LibStub("LibKa0s-IconBrowser-1.0", true)
if not lib then return end   -- the shell refused (no Core or Media): nothing to attach to

-- Minor 1: the browser, lifted from Quick Comms, a host-configured instance per `New`.
-- Minor 2 (LK-92B of Ka0sAddonsCommonTasks docs/2026-11-16-LIBKA0S_ISSUES_75_PLUS, LibKa0s#92): the
-- tooltips go through LibKa0s-Tooltip-1.0 (WowAddonStandards standalone-windows, *Tooltip
-- placement*): a cell's beside the browser window (the body rule), a toolbar control's attached
-- and centered above it (SR-L1: below only without room), where they owned at ANCHOR_RIGHT.
-- Minor 3 (LK-123 of Ka0sAddonsCommonTasks docs/2026-11-30-LIBKA0S_ISSUES_112_125, LibKa0s#123): a
-- FileDataID-only browser (`spec.fileIdOnly`: no Markers, no Glyphs, Choose hands out a plain FileDataID
-- or nothing), IB.ValidFileId, IB.Resolve (a stored pick to its texture, tint and whether it fell back)
-- and IB.Lease (the host seam: built on first ask, closed on stand-down, a profile change and the
-- settings window hiding). The stored pick and the lease now live in IconBrowserLease.lua (minor 4).
-- Minor 4 (LKA-7 of Ka0sAddonsCommonTasks docs/2026-12-08-COLLECTION_SWEEP): every unread receiver
-- is written `_`, no surface change. And LK-128 of the same plan (LibKa0s#128) peels IB.FALLBACK_ICON,
-- IB.Resolve and IB.Lease, unchanged, to IconBrowserLease.lua on layout-§1's size band; IB.ValidFileId
-- and the FileDataID-only tabs spec stay here, because New and Choose call them. And LIB-ORB-17 of
-- the same plan: `req.fileIdOnly` on Open makes one shared browser FileDataID-only for that request
-- alone (Outfitter Reborn's review U-002). And LIB-QCS-15: the swatch's picker tracking wraps the
-- frame's OnClick and puts it back from the swatch's own OnRelease, where it hooked the pooled frame
-- (options-ui-§19); `spec.onPickerOpen` / `spec.onPickerClose` tell a host, which then needs no hook.
-- Minor 5 (LK-FADE of Ka0sAddonsCommonTasks docs/2026-12-15-FADE_AND_FOLDED_MARKER, LibKa0s#98): the
-- browser fades IN through LibKa0s-Widgets-1.0's fader for its owner (resolved at call time, guarded).
-- Its close stays immediate: a close is a teardown of the request, the click-catcher, the swatch's
-- picker, the address window and the AceGUI panel in one pass, and a reopen re-dresses all of them,
-- so a fade-out of the frame alone would leave those out of step with it.
-- Minor 6 (PL-LK-X2 of Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS, X-10 of its
-- 01_AUDIT.md): the search box is LibKa0s-Widgets-1.0's lib.SearchBox (resolved at build time,
-- guarded), debounced, with its one clear mark; the AceGUI EditBox, its inset re-applier, the
-- hand-drawn magnifier and the hand-rolled clear button are gone. Widgets() answers the box as
-- `search`, its mark as `clear`, its magnifier as `magnifier` and the mark's art as `clearGlyph`.
-- And a large tab's search text is warmed a step at a time once it shows (Sources minor 2).
-- Minor 7 (LK-167 of Ka0sAddonsCommonTasks docs/2026-12-28-ISSUE_BATCH, LibKa0s#167): the browser takes
-- the player's Tool window scale as it opens; its full-screen click-catcher keeps scale 1.
local BROWSER_MINOR = 7
-- Paired on the SHELL's minor as well as this file's own, as WidgetsCopyWindow.lua is.
if lib.__browserMinor and lib.__browserMinor >= BROWSER_MINOR
  and lib.__browserShellMinor == lib.MINOR then return end
lib.__browserMinor      = BROWSER_MINOR
lib.__browserShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.IconBrowser = BROWSER_MINOR

local Src = lib.Sources

-- Every word the browser shows, beside the sources' own in lib.STRINGS (a host overrides any of
-- them with `spec.L`, read with rawget).
local WORDS = {
  HEADER          = "Choose an icon",
  ALL             = "All",
  SPELLS          = "Spells",
  ITEMS           = "Items",
  SHOW            = "Show",
  SHOW_GAME_TIP   = "All the game's icons, or only the spell or the item icons.",
  SHOW_SETS_TIP   = "Every glyph, or only one icon set's.",
  ICON_COLOR      = "Icon color",
  ICON_COLOR_TIP  = "The color a glyph is drawn in. White is none.",
  SEARCH          = "Search",
  SEARCH_TIP      = "Markers by name, glyphs by name, game icons by texture id. Not case-sensitive.",
  CLICK_TO_SELECT = "Click an icon to select it.",
  NOTHING         = "Nothing to show here.",
  NOT_LOADED      = "The game's icon list has not loaded yet. Open this tab again in a moment.",
  NO_MATCH        = "No icon matches your search.",
  COUNT           = "%d icons",
  COUNT_OF        = "%d of %d icons",
  CELL_TIP        = "Click to select it, double-click to choose it.",
  COPY_WOWHEAD    = "Copy wowhead.com/icons",
  COPY_WOWHEAD_TIP = "Shows Wowhead's icon search address in a box to copy it from (Ctrl+C). The game cannot open a web page.",
  HINT            = "Search by texture id. To find an icon by its name (e.g. ability_cheapshot), look it up on Wowhead and type its id here.",
  LINK_TITLE      = "%s: Wowhead icons",
  CHOOSE          = "Choose",
  CHOOSE_TIP      = "Use the selected icon and close.",
  CANCEL          = "Cancel",
  CANCEL_TIP      = "Close without choosing. Nothing changes.",
  COMBAT          = "cannot choose an icon during combat",
}
lib.STRINGS = lib.STRINGS or {}
for k, v in pairs(WORDS) do lib.STRINGS[k] = v end

lib.WOWHEAD_ICONS = "https://www.wowhead.com/icons"

local COLS, ROWS = 12, 7
local CELL, ICON = 40, 32           -- a cell's pitch, and the icon in it
local WIDTH, HEIGHT = 560, 594
-- The page's left inset and the gap under the body.
local CONTENT_X, BODY_BOTTOM = 12, 12
-- The toolbar's band over the grid, and the gap between them (the swatch's row would touch the
-- grid's first row). HEIGHT leaves the hint and the footer (34) their bands under the grid.
local TOOLBAR_H, GRID_GAP = 30, 10
local HINT_GAP, HINT_H = 8, 36
local GRID_TOP = TOOLBAR_H + GRID_GAP
-- The game filter is TOOL_W wide; the search box sits SEARCH_GAP after the tab's controls, SEARCH_W
-- wide. Glyphs carries two controls, the set filter (SET_W) and the swatch (SWATCH_W), so its search
-- box is narrower (SEARCH_W_GLYPHS) and the count keeps its room at the right.
local TOOL_W, SEARCH_GAP, SEARCH_W = 180, 10, 190
-- The search box's offset down the toolbar band: its 20 px sit where AceGUI's label-less EditBox
-- drew its input, level with the dropdowns' boxes beside it.
local SEARCH_Y = -6
local SET_W, SWATCH_W, SEARCH_W_GLYPHS = 130, 110, 160
local SELECTED, NOTE = "ib.selStrong", "ib.note"
local HINT_FILL, HINT_EDGE = "drawer.boxBg", "drawer.boxBorder"
-- The combat refusal's chat line: chat output, not a skinned surface.
local CHAT_GRAY = "|cffaaaaaa"
local FILTER_ORDER = { "all", "spells", "items" }

local Browser = {}
Browser.__index = Browser

local function W() return lib.__window end

--- One word: the host's override first (rawget: a Ka0s locale table answers an unknown key with
--- the key), else the library's.
local function text(b, key)
  local L = b.L
  local v = type(L) == "table" and rawget(L, key)
  if type(v) == "string" then return v end
  return lib.STRINGS[key]
end

local function color(b, token) return W().Color(b.owner, token) end
local function facade(b) return W().Facade(b.owner) end

-- ── Escape: the opener's special frames, out while the browser is open ──────────────────────

local function unlist(name)
  for i = #UISpecialFrames, 1, -1 do
    if UISpecialFrames[i] == name then
      table.remove(UISpecialFrames, i)
      return true
    end
  end
  return false
end

local function lift(b, names)
  if type(UISpecialFrames) ~= "table" then return end
  for _, name in ipairs(names or {}) do
    if b.pending[name] or unlist(name) then
      b.pending[name] = nil
      b.lifted[name] = true
    end
  end
end

-- `fn` on the next frame: the host's timer, else C_Timer, else now.
local function nextFrame(b, fn)
  local schedule = b.spec.schedule
  if type(schedule) == "function" then return schedule(0, fn) end
  if type(C_Timer) == "table" and type(C_Timer.After) == "function" then return C_Timer.After(0, fn) end
  fn()
end

-- On the next frame: an Escape that hid the browser is still walking the list now.
local function putBack(b)
  for name in pairs(b.lifted) do
    b.pending[name] = true
    b.lifted[name] = nil
  end
  if next(b.pending) == nil then return end
  nextFrame(b, function()
    if type(UISpecialFrames) ~= "table" then return end
    for name in pairs(b.pending) do
      b.pending[name] = nil
      unlist(name)
      table.insert(UISpecialFrames, name)
    end
  end)
end

-- ── the color picker the swatch opens ───────────────────────────────────────────────────────

-- The host's tracking when it passed one (`spec.trackPicker`, kept for hosts that have not moved
-- to onPickerOpen), else the browser's: a click that opens the picker on the swatch is noted, and the
-- picker's OnHide forgets. AceGUI pools the swatch's frame, so the browser never hooks it
-- (options-ui-§19, LIB-QCS-15): it wraps the frame's OnClick, the widget's own, and the swatch's
-- single OnRelease puts that one back, so nothing of the browser's rides the frame to its next owner.
-- `spec.onPickerOpen(swatch)` and `spec.onPickerClose(swatch)` tell the host each time, under pcall.
local function notify(b, key, swatch)
  local fn = b.spec[key]
  if type(fn) ~= "function" then return end
  local ok, err = pcall(fn, swatch)
  if not ok and type(geterrorhandler) == "function" then geterrorhandler()(err) end
end

-- Hide the picker when the swatch opened it (its OnHide forgets and tells the host).
local function releasePicker(b, swatch)
  if type(b.spec.releasePicker) == "function" then return b.spec.releasePicker(swatch) end
  if not b.pickerOpen then return end
  local picker = ColorPickerFrame
  if picker and picker:IsShown() then picker:Hide() end
  b.pickerOpen = false
end

local function trackPicker(b, swatch)
  if type(b.spec.trackPicker) == "function" then return b.spec.trackPicker(swatch) end
  local frame = swatch.frame
  if not (frame and frame.GetScript and frame.SetScript) then return end
  local own = frame:GetScript("OnClick")
  frame:SetScript("OnClick", function(...)
    if own then own(...) end
    local picker = ColorPickerFrame
    if not (picker and picker:IsShown()) then return end
    b.pickerOpen = true
    if not b.pickerHooked and picker.HookScript then
      b.pickerHooked = true   -- Blizzard's own frame, never pooled: hooked once
      picker:HookScript("OnHide", function()
        if not b.pickerOpen then return end
        b.pickerOpen = false
        notify(b, "onPickerClose", b.w.swatch)
      end)
    end
    notify(b, "onPickerOpen", swatch)
  end)
  swatch:SetCallback("OnRelease", function()
    frame:SetScript("OnClick", own)
    releasePicker(b, swatch)
  end)
end

-- ── drawing ─────────────────────────────────────────────────────────────────────────────────

local function maxOffset(b)
  return math.max(0, math.ceil(#b.list / COLS) - ROWS)
end

-- The tint `icon` is drawn with: the color for a glyph, white for anything else.
local function tint(b, icon)
  if b.color and lib.IsGlyph(icon) then return lib.Tint(b.color) end
  return 1, 1, 1
end

-- What `icon` is called: by the tab that owns it, else the shown tab.
local function label(b, icon)
  local home = b.byKey[Src.TabFor(icon, b.tabs) or ""] or b.byKey[b.tab]
  return Src.Label(home, icon)
end

local function dressCell(b, cell, v)
  cell.ibIcon = v
  if v == nil then
    cell:Hide()
    return
  end
  cell.icon:SetTexture(v)
  W().Icon(b.owner, cell, cell, cell.icon, v)
  cell.icon:SetVertexColor(tint(b, v))
  cell.selected:SetShown(v == b.selected)
  cell:Show()
end

local function drawFooter(b)
  local w = b.w
  if b.selected ~= nil then
    w.preview:SetTexture(b.selected)
    W().Icon(b.owner, b.footerIcon, w.area, w.preview, b.selected)
    w.preview:SetVertexColor(tint(b, b.selected))
    w.preview:Show()
    w.name:SetText(label(b, b.selected))
  else
    w.preview:Hide()
    W().Edge(b.owner, b.footerIcon, w.area, w.preview, false)
    w.name:SetText((W().Escape(b.owner, NOTE) or "") .. text(b, "CLICK_TO_SELECT") .. "|r")
  end
  w.choose:SetDisabled(b.selected == nil)
end

-- Whether the typed text narrows the tab (Search ignores a blank one).
local function searching(b)
  return b.search:match("%S") ~= nil
end

local function drawStatus(b)
  local status = b.w.status
  if #b.list > 0 then
    status:Hide()
    return
  end
  local key = "NOTHING"
  if not b.loaded then
    key = "NOT_LOADED"
  elseif searching(b) and b.total > 0 then
    key = "NO_MATCH"
  end
  status:SetText(text(b, key))
  status:Show()
end

-- THE TOOLTIPS (minor 2). Owned at ANCHOR_NONE, filled, shown, then placed by LibKa0s-Tooltip-1.0,
-- read at call time: a cell's beside the browser window, a toolbar control's above the control.
-- Unreadable geometry (or no Tooltip major) attaches the tooltip above its element instead, never
-- at the cursor.
local function placeTip(tip, el, group)
  local Tip = LibStub("LibKa0s-Tooltip-1.0", true)
  local side
  if Tip then
    if group then side = Tip.PlaceBeside(tip, el, group) else side = Tip.PlaceAttached(tip, el) end
  end
  if side then return end
  tip:ClearAllPoints()
  tip:SetPoint("BOTTOM", el, "TOP", 0, 2)
end

-- A cell's hover tooltip: its icon's name and what a click does.
local function tooltip(b, cell)
  if cell.ibIcon == nil or not GameTooltip then return end
  GameTooltip:SetOwner(cell, "ANCHOR_NONE")
  GameTooltip:SetText(label(b, cell.ibIcon), color(b, "gtip.title"))
  local credit = Src.Credit(cell.ibIcon, b.L)
  if credit then
    local r, g, bl = color(b, "gtip.subtle")
    GameTooltip:AddLine(credit, r, g, bl, true)
  end
  local r, g, bl = color(b, "gtip.value")
  GameTooltip:AddLine(text(b, "CELL_TIP"), r, g, bl, true)
  GameTooltip:Show()
  placeTip(GameTooltip, cell, b.frame)
end

-- The grid is virtualized: a scroll re-dresses the cell under the pointer without a new OnEnter,
-- so the tooltip a cell owns is re-said for its new icon, or hidden when the cell went empty.
local function refreshTooltip(b)
  if not GameTooltip or not GameTooltip:IsShown() then return end
  local owner = GameTooltip:GetOwner()
  for _, cell in ipairs(b.cells) do
    if cell == owner then
      if cell.ibIcon ~= nil and cell:IsShown() then tooltip(b, cell) else GameTooltip:Hide() end
      return
    end
  end
end

-- Re-dress every cell from the list at the offset, and the scrollbar, the count and the footer.
local function draw(b)
  local w = b.w
  b.drawing = true
  b.offset = math.max(0, math.min(b.offset, maxOffset(b)))
  for i, cell in ipairs(b.cells) do dressCell(b, cell, b.list[b.offset * COLS + i]) end
  w.slider:SetMinMaxValues(0, maxOffset(b))
  w.slider:SetValue(b.offset)
  w.slider:SetShown(maxOffset(b) > 0)
  w.count:SetText(searching(b) and text(b, "COUNT_OF"):format(#b.list, b.total) or text(b, "COUNT"):format(#b.list))
  drawStatus(b)
  drawFooter(b)
  refreshTooltip(b)
  b.drawing = false
end

local function setOffset(b, v)
  v = math.max(0, math.min(math.floor(v + 0.5), maxOffset(b)))
  if v == b.offset then return end
  b.offset = v
  draw(b)
end

local function isSwatchTab(b) return b.byKey[b.tab] ~= nil and b.byKey[b.tab].swatch == true end

-- Where the swatch and the search box sit on the shown tab: after the tab's own controls.
local function toolbarX(b)
  if b.tab == "game" then return nil, TOOL_W + SEARCH_GAP, SEARCH_W end
  if b.tab == "glyphs" then return SET_W + SEARCH_GAP, SET_W + SWATCH_W + 2 * SEARCH_GAP, SEARCH_W_GLYPHS end
  if isSwatchTab(b) then return 0, SWATCH_W + SEARCH_GAP, SEARCH_W end
  return nil, 0, SEARCH_W
end

-- The box placed for the tab, then its text made the browser's. A search still waiting on the
-- box's debounce is applied first (minor 6), so a tab switch never writes the old text over the new.
--- Apply a search still waiting on the box's debounce (minor 6); true when one was.
local function flushSearch(b)
  local box = b.w.search
  local Widgets = box and LibStub("LibKa0s-Widgets-1.0", true)
  return Widgets ~= nil and type(Widgets.SearchFlush) == "function" and Widgets.SearchFlush(box) == true
end

local function drawSearch(b)
  local box = b.w.search
  if not box then return end
  local _, x, width = toolbarX(b)
  box:SetWidth(width)
  box:ClearAllPoints()
  box:SetPoint("TOPLEFT", b.w.area, "TOPLEFT", x, SEARCH_Y)
  if flushSearch(b) then return end
  if box:GetText() ~= b.search then box:SetText(b.search) end
end

-- The toolbar's controls for the tab, the swatch's color, the search box and the hint row.
local function drawToolbar(b)
  local w = b.w
  w.filter.frame:SetShown(b.tab == "game")
  w.filter:SetValue(b.filter)
  w.sets.frame:SetShown(b.tab == "glyphs")
  w.sets:SetValue(b.glyphSet)
  local swatchX = toolbarX(b)
  w.swatch.frame:SetShown(swatchX ~= nil)
  if swatchX then
    w.swatch.frame:ClearAllPoints()
    w.swatch.frame:SetPoint("TOPLEFT", w.area, "TOPLEFT", swatchX, 0)
  end
  w.swatch:SetColor(lib.Tint(b.color))
  drawSearch(b)
  w.hint:SetShown(b.tab == "game")
end

-- The area under the band the strip reserved (a strip that wraps reserves more).
local function anchorArea(b)
  local area, ctx = b.w.area, b.ctx
  area:ClearAllPoints()
  area:SetPoint("TOPLEFT", ctx.body, "TOPLEFT", CONTENT_X, -((b.helpers.CHROME_GAP or 8) + (ctx.chromeHeight or 0)))
  area:SetPoint("BOTTOMRIGHT", ctx.body, "BOTTOMRIGHT", -CONTENT_X, BODY_BOTTOM)
end

-- The strip, then the area. On the first open the chrome has no width yet, so the strip wraps every
-- tab onto its own row; the library re-places it from the chrome's OnSizeChanged once the width
-- arrives, and the area follows from a hook on the same script. Hooked, not set, and only after the
-- first strip: the library installs its handler with SetScript, which would wipe a hook made before.
local function drawTabs(b)
  local h, ctx = b.helpers, b.ctx
  if h.TabStrip then
    h.TabStrip(ctx, { tabs = b.tabs, value = b.tab, onSelect = function(key) b:SetTab(key) end })
  end
  if not b.areaHooked and ctx.chrome and ctx.chrome.HookScript then
    b.areaHooked = true
    ctx.chrome:HookScript("OnSizeChanged", function() anchorArea(b) end)
  end
  anchorArea(b)
end

-- The filter a tab's list is read with: the game filter, the glyph set, or none.
local function filterFor(b)
  if b.tab == "game" then return b.filter end
  if b.tab == "glyphs" then return b.glyphSet end
  return nil
end

-- The tab's list, searched, from the top, or scrolled to `icon` when the list holds it.
local function fill(b, icon)
  local desc = b.byKey[b.tab]
  local all
  all, b.loaded = Src.List(desc, filterFor(b))
  b.all = all
  b.total = #all
  b.list = Src.Search(all, desc, b.search)
  b.offset = 0
  if icon == nil then return end
  for i, v in ipairs(b.list) do
    if v == icon then
      b.offset = math.floor((i - 1) / COLS)
      break
    end
  end
end

-- THE SEARCH TEXT WARM (minor 6). A tab list this long has its search text built a step at a time
-- once it shows, through LibKa0s-Stepper-1.0's budgeted steps (5 ms, one a frame, paused in combat);
-- shorter lists cost a search less than a step. Without the Stepper major, or a Sources copy with no
-- WarmSearch, nothing is warmed and the first search builds the text, as before.
local WARM_MIN = 2000

local function warmSearch(b, list, desc)
  if type(list) ~= "table" or #list < WARM_MIN or type(Src.WarmSearch) ~= "function" then return end
  local w = b.warm
  if w and w.list == list and w.tab == desc then
    if not w.done then w.st:Start() end
    return
  end
  local Stepper = LibStub("LibKa0s-Stepper-1.0", true)
  if not (Stepper and type(Stepper.New) == "function") then return end
  if w then w.st:Cancel() end
  w = { list = list, tab = desc }
  w.st = Stepper:New({ name = b.name .. " search warm", step = function(budget)
    w.done = Src.WarmSearch(list, desc, budget) == true
    return w.done
  end })
  b.warm = w
  w.st:Start()
end

local function showTab(b, key, icon)
  b.tab = key
  fill(b, icon)
  drawTabs(b)
  drawToolbar(b)
  draw(b)
  warmSearch(b, b.all, b.byKey[key])
end

-- ── the window's parts ──────────────────────────────────────────────────────────────────────

local function makeCell(b, i)
  local grid = b.w.grid
  local cell = CreateFrame("Button", nil, grid)
  cell:SetSize(CELL - 2, CELL - 2)
  cell:SetPoint("TOPLEFT", grid, "TOPLEFT", ((i - 1) % COLS) * CELL, -math.floor((i - 1) / COLS) * CELL)
  local sel = cell:CreateTexture(nil, "BACKGROUND")
  sel:SetAllPoints(cell)
  sel:SetColorTexture(color(b, SELECTED))
  sel:Hide()
  cell.selected = sel
  local icon = cell:CreateTexture(nil, "ARTWORK")
  icon:SetSize(ICON, ICON)
  icon:SetPoint("CENTER", cell, "CENTER", 0, 0)
  cell.icon = icon
  cell:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  -- Recorded once, so a skin change repaints it with no call here.
  facade(b).HoverArt(cell:GetHighlightTexture(), { panel = true })
  cell:SetScript("OnClick", function(self) b:Select(self.ibIcon) end)
  cell:SetScript("OnDoubleClick", function(self)
    b:Select(self.ibIcon)
    b:Choose()
  end)
  cell:SetScript("OnEnter", function(self) tooltip(b, self) end)
  cell:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  return cell
end

local function paintText(b, fs, token) facade(b).Text(fs, token) end

local function buildGrid(b)
  local w = b.w
  local area = w.area
  local grid = CreateFrame("Frame", nil, area)
  w.grid = grid
  grid:SetPoint("TOPLEFT", area, "TOPLEFT", 0, -GRID_TOP)
  grid:SetSize(COLS * CELL, ROWS * CELL)
  grid:EnableMouseWheel(true)
  grid:SetScript("OnMouseWheel", function(_, delta) setOffset(b, b.offset - delta) end)
  for i = 1, COLS * ROWS do b.cells[i] = makeCell(b, i) end
  w.status = grid:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  paintText(b, w.status, "text.highlight")
  w.status:SetPoint("CENTER", grid, "CENTER", 0, 0)
  w.status:Hide()
  local slider = CreateFrame("Slider", nil, area)
  w.slider = slider
  slider:SetPoint("TOPLEFT", grid, "TOPRIGHT", 6, 0)
  slider:SetPoint("BOTTOMLEFT", grid, "BOTTOMRIGHT", 6, 0)
  slider:SetWidth(16)
  slider:SetOrientation("VERTICAL")
  slider:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
  slider:SetValueStep(1)
  slider:SetObeyStepOnDrag(true)
  w.track = slider:CreateTexture(nil, "BACKGROUND")
  w.track:SetAllPoints(slider)
  facade(b).ScrollBar(slider, { track = w.track })
  slider:SetScript("OnValueChanged", function(_, v) if not b.drawing then setOffset(b, v) end end)
  -- The scrollbar sits beside the grid, not in it: it scrolls on the wheel too.
  slider:EnableMouseWheel(true)
  slider:SetScript("OnMouseWheel", function(_, delta) setOffset(b, b.offset - delta) end)
end

-- An AceGUI widget placed by hand in the area, kept for the browser's life (never released).
local function place(b, widget, point, x, y)
  local area = b.w.area
  widget.frame:SetParent(area)
  widget.frame:ClearAllPoints()
  widget.frame:SetPoint(point, area, point, x, y)
  widget.frame:Show()
  return widget
end

--- A toolbar control's tooltip (minor 2): AttachTooltip's lines in its colors (the host Options
--- instance's `__tipColor`), placed above the control (SR-L1; below only without room above).
local function tip(b, widget, titleKey, bodyKey)
  local anchor = widget.frame or widget
  local ace = widget.frame ~= nil   -- an AceGUI widget; a plain frame (the search box) is hooked
  local title, body = text(b, titleKey), text(b, bodyKey)
  local function tipColor(token, r, g, bl)
    local fn = b.helpers.__tipColor
    if type(fn) == "function" then return fn(token, r, g, bl) end
    return r, g, bl
  end
  local function show()
    local gt = GameTooltip
    if not gt then return end
    gt:SetOwner(anchor, "ANCHOR_NONE")
    if title and title ~= "" then gt:SetText(title, tipColor("gtip.value", 1, 1, 1)) end
    if body and body ~= "" then
      local lr, lg, lb = tipColor("gtip.line")
      gt:AddLine(body, lr, lg, lb, true)
    end
    gt:Show()
    placeTip(gt, anchor)
  end
  local function hide() if GameTooltip then GameTooltip:Hide() end end
  if ace and widget.SetCallback then
    widget:SetCallback("OnEnter", show)
    widget:SetCallback("OnLeave", hide)
  elseif widget.HookScript then
    widget:HookScript("OnEnter", show)
    widget:HookScript("OnLeave", hide)
  end
end

local function buildToolbar(b, AceGUI)
  local w = b.w
  w.filter = AceGUI:Create("Dropdown")
  w.filter:SetLabel("")
  w.filter:SetList({ all = text(b, "ALL"), spells = text(b, "SPELLS"), items = text(b, "ITEMS") }, FILTER_ORDER)
  w.filter:SetWidth(TOOL_W)
  w.filter:SetCallback("OnValueChanged", function(_, _, key) b:SetFilter(key) end)
  tip(b, w.filter, "SHOW", "SHOW_GAME_TIP")
  place(b, w.filter, "TOPLEFT", 0, 0)
  w.sets = AceGUI:Create("Dropdown")
  w.sets:SetLabel("")
  local sets, order = { all = text(b, "ALL") }, { "all" }
  for _, set in ipairs(Src.GlyphSets(b.L)) do
    sets[set.id] = set.label
    order[#order + 1] = set.id
  end
  w.sets:SetList(sets, order)
  w.sets:SetWidth(SET_W)
  w.sets:SetCallback("OnValueChanged", function(_, _, key) b:SetGlyphSet(key) end)
  tip(b, w.sets, "SHOW", "SHOW_SETS_TIP")
  place(b, w.sets, "TOPLEFT", 0, 0)
  w.swatch = AceGUI:Create("ColorPicker")
  w.swatch:SetLabel(text(b, "ICON_COLOR"))
  w.swatch:SetHasAlpha(false)
  w.swatch:SetWidth(SWATCH_W)
  local function pick(_, _, r, g, bl) b:SetColor(lib.ColorFrom(r, g, bl) or nil) end
  w.swatch:SetCallback("OnValueChanged", pick)
  w.swatch:SetCallback("OnValueConfirmed", pick)
  trackPicker(b, w.swatch)
  tip(b, w.swatch, "ICON_COLOR", "ICON_COLOR_TIP")
  place(b, w.swatch, "TOPLEFT", SET_W + SEARCH_GAP, 0)
  w.count = w.area:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  paintText(b, w.count, "text.disabled")
  w.count:SetPoint("TOPRIGHT", w.area, "TOPRIGHT", 0, -6)
end

-- The search box (minor 6): LibKa0s-Widgets-1.0's, owned by the host and scoped to the settings page
-- it opens over, keeping its clear mark, its magnifier the library's `search` art in the host's copy.
-- Typed text reaches SetSearch after the box's debounce; Enter and the mark at once. Without the
-- Widgets search box (an older copy won LibStub) the browser has no search box and still works.
local function buildSearch(b)
  local w = b.w
  local Widgets = LibStub("LibKa0s-Widgets-1.0", true)
  if not (Widgets and type(Widgets.SearchBox) == "function") then return end
  local Media = LibStub("LibKa0s-Media-1.0", true)
  local icon = Media and type(Media.Icon) == "function" and Media.Icon(b.owner, "search") or nil
  local box = Widgets.SearchBox(w.area, SEARCH_W, { owner = b.owner, panel = true, clear = true,
    icon = icon, hint = text(b, "SEARCH"), onChange = function(value) b:SetSearch(value) end })
  box:SetPoint("TOPLEFT", w.area, "TOPLEFT", TOOL_W + SEARCH_GAP, SEARCH_Y)
  w.search, w.clear, w.magnifier = box, box.clear, box.icon
  w.clearGlyph = box.clear and (box.clear.icon or box.clear.label) or nil
  tip(b, box, "SEARCH", "SEARCH_TIP")
end

-- The hint box's fill and its four edges in their tokens.
local function paintHint(b)
  local w = b.w
  if not w.hintFill then return end
  w.hintFill:SetColorTexture(color(b, HINT_FILL))
  for _, t in ipairs(w.hintEdges) do t:SetColorTexture(color(b, HINT_EDGE)) end
end

-- A 1px line along `side` of `f` (painted by paintHint).
local function edge(f, side)
  local t = f:CreateTexture(nil, "BORDER")
  if side == "TOP" or side == "BOTTOM" then
    t:SetPoint(side .. "LEFT", f, side .. "LEFT", 0, 0)
    t:SetPoint(side .. "RIGHT", f, side .. "RIGHT", 0, 0)
    t:SetHeight(1)
  else
    t:SetPoint("TOP" .. side, f, "TOP" .. side, 0, 0)
    t:SetPoint("BOTTOM" .. side, f, "BOTTOM" .. side, 0, 0)
    t:SetWidth(1)
  end
  return t
end

-- The hint row under the grid (Game icons only): the words, then the button, in a box.
local function buildHint(b, AceGUI)
  local w = b.w
  local hint = CreateFrame("Frame", nil, w.area)
  w.hint = hint
  hint:SetPoint("TOPLEFT", w.grid, "BOTTOMLEFT", 0, -HINT_GAP)
  hint:SetPoint("TOPRIGHT", w.slider, "BOTTOMRIGHT", 0, -HINT_GAP)
  hint:SetHeight(HINT_H)
  w.hintFill = hint:CreateTexture(nil, "BACKGROUND")
  w.hintFill:SetAllPoints(hint)
  w.hintEdges = {}
  for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do w.hintEdges[#w.hintEdges + 1] = edge(hint, side) end
  paintHint(b)
  w.link = AceGUI:Create("Button")
  w.link:SetText(text(b, "COPY_WOWHEAD"))
  w.link:SetWidth(170)
  w.link:SetCallback("OnClick", function()
    local win = b:LinkWindow()
    if win then win:Show(lib.WOWHEAD_ICONS) end
  end)
  tip(b, w.link, "COPY_WOWHEAD", "COPY_WOWHEAD_TIP")
  w.link.frame:SetParent(hint)
  w.link.frame:ClearAllPoints()
  w.link.frame:SetPoint("RIGHT", hint, "RIGHT", -6, 0)
  w.link.frame:Show()
  w.hintText = hint:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  paintText(b, w.hintText, "text.highlight")
  w.hintText:SetPoint("LEFT", hint, "LEFT", 10, 0)
  w.hintText:SetPoint("RIGHT", w.link.frame, "LEFT", -10, 0)
  w.hintText:SetJustifyH("LEFT")
  w.hintText:SetWordWrap(true)
  w.hintText:SetText(text(b, "HINT"))
  hint:Hide()
end

local function buildFooter(b, AceGUI)
  local w = b.w
  w.preview = w.area:CreateTexture(nil, "ARTWORK")
  w.preview:SetSize(ICON, ICON)
  w.preview:SetPoint("BOTTOMLEFT", w.area, "BOTTOMLEFT", 0, 0)
  w.name = w.area:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  paintText(b, w.name, "text.heading")
  w.name:SetPoint("LEFT", w.preview, "RIGHT", 8, 0)
  w.name:SetJustifyH("LEFT")
  w.name:SetWordWrap(false)
  w.choose = AceGUI:Create("Button")
  w.choose:SetText(text(b, "CHOOSE"))
  w.choose:SetWidth(110)
  w.choose:SetCallback("OnClick", function() b:Choose() end)
  tip(b, w.choose, "CHOOSE", "CHOOSE_TIP")
  place(b, w.choose, "BOTTOMRIGHT", -116, 0)
  -- A long name (a typed texture path has no label) is cut short before the buttons.
  w.name:SetPoint("RIGHT", w.choose.frame, "LEFT", -8, 0)
  w.cancel = AceGUI:Create("Button")
  w.cancel:SetText(text(b, "CANCEL"))
  w.cancel:SetWidth(110)
  w.cancel:SetCallback("OnClick", function() b:Cancel() end)
  tip(b, w.cancel, "CANCEL", "CANCEL_TIP")
  place(b, w.cancel, "BOTTOMRIGHT", 0, 0)
end

-- A skin switch: every host-drawn color in the new skin (the texts, the scroller and the window are
-- the library's recorded paint), and the footer's note line redrawn in its escape.
local function repaint(b)
  for _, cell in ipairs(b.cells) do cell.selected:SetColorTexture(color(b, SELECTED)) end
  paintHint(b)
  if b.request then drawFooter(b) end
end

local function build(b)
  local spec = b.spec
  W().EnsureTokens(b.owner)
  local made = W().Build({ owner = b.owner, name = b.name, pageName = b.name .. "Page",
    title = spec.title, header = text(b, "HEADER"), width = WIDTH, height = HEIGHT,
    layers = b.layers, helpers = b.helpers, onClose = function() b:Cancel() end })
  b.ctx = made.ctx
  b.catcher, b.frame, b.chrome = made.catcher, made.frame, made.chrome
  b.frame:Hide()   -- minor 5: built down, so the first Open fades in as every later one does
  b.w.area = CreateFrame("Frame", nil, b.ctx.body)
  local AceGUI = b.helpers.AceGUI
  buildGrid(b)
  buildToolbar(b, AceGUI)
  buildSearch(b)
  buildHint(b, AceGUI)
  buildFooter(b, AceGUI)
  -- Hidden while open (Escape) is a Cancel.
  b.frame:HookScript("OnHide", function() if b.request then b:Cancel() end end)
  facade(b).OnLooksChanged(function() repaint(b) end)
end

-- Hide the browser and drop the request. The request is cleared first, so the frame's own OnHide
-- finds nothing left to cancel.
local function close(b)
  b.request = nil
  putBack(b)
  if GameTooltip then GameTooltip:Hide() end
  if b.w.swatch then releasePicker(b, b.w.swatch) end   -- the picker goes with the browser
  if b.linkWin then b.linkWin:Hide() end                 -- and so does the address
  if b.warm then b.warm.st:Cancel() end                  -- and the search text warm's next step
  if b.ctx then b.ctx.panel:Hide() end
  if b.frame then b.frame:Hide() end
  if b.catcher then b.catcher:Hide() end
end

-- ── the surface ─────────────────────────────────────────────────────────────────────────────

local named = {}

-- The tabs a request is offered, keyed; the first one shown when none owns the pick.
local function useTabs(b, tabs)
  b.tabs = tabs
  b.byKey = {}
  for _, t in ipairs(tabs) do b.byKey[t.key] = t end
  b.tab = tabs[1] and tabs[1].key or nil
end

-- A FileDataID-only request on a full browser (minor 4, LIB-ORB-17): the spec's tabs less Markers
-- and Glyphs, built on the first such request and kept.
local function requestTabs(b, idOnly)
  if b.fileIdOnly or not idOnly then return b.fullTabs end
  b.idTabs = b.idTabs or Src.Tabs(lib.__fileIdTabSpec(b.spec))
  return b.idTabs
end

-- The browser's global frame name: `spec.name`, else the owner's folder and "IconBrowser", numbered
-- from the second browser an owner builds.
local function frameName(spec)
  if type(spec.name) == "string" and spec.name ~= "" then return spec.name end
  local n = (named[spec.owner] or 0) + 1
  named[spec.owner] = n
  return spec.owner .. "IconBrowser" .. (n > 1 and n or "")
end

--- A browser for one host, built on its first Open. `spec` = { owner (the host's folder: its skin
--- owner and its glyphs' path), title (the window's title: the host's brand), layers ({ strata,
--- level, over, popup? }), helpers (the host's LibKa0s Options instance), tabs (host tab
--- descriptors, shown first), hide ({ markers, game, glyphs } = true to hide), L (the host's
--- overrides of lib.STRINGS), name (the window's global name), print(line), inCombat() -> bool,
--- schedule(sec, fn), copyWindow(d) -> window, trackPicker(swatch) and releasePicker(swatch) (the
--- host's own tracking, in place of the browser's), onPickerOpen(swatch) and onPickerClose(swatch)
--- (minor 4: told when the swatch opens the picker and when that picker hides; the browser's own
--- tracking, pool-safe), fileIdOnly (minor 3: no Markers and no Glyphs whatever `hide` says, and
--- Choose hands out only a plain FileDataID, lib.ValidFileId; on every request, whatever the request
--- says) }. Only `owner` and `helpers` are required.
--- @return table browser
function lib.New(_, spec)
  if type(spec) ~= "table" or type(spec.owner) ~= "string" or spec.owner == "" then
    error("LibKa0s-IconBrowser-1.0 New: spec.owner, the host's folder, is required", 2)
  end
  if type(spec.helpers) ~= "table" then
    error("LibKa0s-IconBrowser-1.0 New: spec.helpers, the host's Options instance, is required", 2)
  end
  local layers = type(spec.layers) == "table" and spec.layers or {}
  local b = setmetatable({
    spec = spec, owner = spec.owner, L = spec.L, helpers = spec.helpers, name = frameName(spec),
    layers = { strata = layers.strata or "DIALOG", level = layers.level, over = layers.over,
      popup = layers.popup or W().Above(layers.strata or "DIALOG") },
    COLS = COLS, ROWS = ROWS, GRID_TOP = GRID_TOP,
    cells = {}, w = {}, footerIcon = {}, lifted = {}, pending = {},
    filter = "all", glyphSet = "all", search = "", list = {}, total = 0, loaded = true, offset = 0,
  }, Browser)
  b.fileIdOnly = spec.fileIdOnly == true
  b.idOnly = b.fileIdOnly
  b.fullTabs = Src.Tabs(b.fileIdOnly and lib.__fileIdTabSpec(spec) or spec)
  useTabs(b, b.fullTabs)
  return b
end

--- The stored glyph color a request carries, kept only for a glyph on a full-tab request.
local function requestColor(idOnly, selected, req)
  if not idOnly and lib.IsGlyph(selected) and req.color and lib.ValidColor(req.color) then
    return req.color
  end
  return nil
end

--- Show the window through the fader (minor 5: in only; close() hides at once), plain Show without it.
local function fadeOpen(self)
  local Widgets = LibStub("LibKa0s-Widgets-1.0", true)
  if Widgets and type(Widgets.ApplyToolScale) == "function" then Widgets.ApplyToolScale(self.frame, self.owner) end
  if Widgets and type(Widgets.FadeShow) == "function" then
    Widgets.Fader(self.frame, { owner = self.owner })
    Widgets.FadeShow(self.frame, self.owner)
  else
    self.frame:Show()
  end
end

--- Open the browser over its opener. `req` = { icon, color (the stored ones), onChoose(icon,
--- color|nil), owner (what Cancel(owner) closes it for), lift (the opener's special-frame names),
--- valid() (false once the opener's member is gone), fileIdOnly (minor 4: this request alone is
--- FileDataID-only, as a `spec.fileIdOnly` browser always is; the next request without it has every
--- tab back) }. Replaces an open request, as Cancel. Refused while stood down, without AceGUI or with
--- no tab to show.
--- @return boolean opened
function Browser:Open(req)
  if self.request then self:Cancel() end
  if self.down or not self.helpers.AceGUI or type(req) ~= "table" then return false end
  local idOnly = self.fileIdOnly or req.fileIdOnly == true
  useTabs(self, requestTabs(self, idOnly))
  if not self.tab then return false end
  self.idOnly = idOnly
  if not self.ctx then build(self) end
  self.request = req
  local homeKey = Src.TabFor(req.icon, self.tabs) -- nil for a nil icon
  -- An icon no tab owns is not selected: no cell could show it selected.
  self.selected = homeKey and req.icon or nil
  self.color = requestColor(idOnly, self.selected, req)
  self.filter, self.glyphSet = "all", "all"
  lift(self, req.lift)
  self.catcher:Show()
  fadeOpen(self)
  self.ctx.panel:Show()
  showTab(self, homeKey or self.tabs[1].key, self.selected)
  return true
end

--- Select `icon` (nil clears the selection). It is drawn highlighted and named in the footer.
function Browser:Select(icon)
  if not self.request then return end
  self.selected = icon
  draw(self)
end

--- Show tab `key`, scrolled to the selection when it holds it. A key the host is not offered
--- (a hidden built-in) is refused.
function Browser:SetTab(key)
  if not (self.request and self.byKey[key]) then return end
  showTab(self, key, self.selected)
end

--- The Game icons tab's filter: "all", "spells" or "items".
function Browser:SetFilter(key)
  if not self.request then return end
  if key ~= "all" and key ~= "spells" and key ~= "items" then return end
  self.filter = key
  if self.tab == "game" then showTab(self, "game", self.selected) end
end

--- The Glyphs tab's set filter: "all" or a set's id (Sources.GlyphSets). Kept across tab switches
--- while open; each open starts on "all", so a stored glyph of any set can be shown selected.
function Browser:SetGlyphSet(key)
  if not self.request then return end
  local known = key == "all"
  for _, set in ipairs(Src.GlyphSets(self.L)) do
    if set.id == key then known = true end
  end
  if not known then return end
  self.glyphSet = key
  if self.tab == "glyphs" then showTab(self, "glyphs", self.selected) end
end

--- Search the shown tab for `text` (nil or blank shows it whole), as the search box does as it is
--- typed; from the top. The text is kept for the session, across tabs and opens.
function Browser:SetSearch(value)
  if not self.request then return end
  -- What the player typed and the box still holds back lands first, so this call is the newer one.
  flushSearch(self)
  value = tostring(value or "")
  if value == self.search then return end
  self.search = value
  fill(self, nil)
  drawSearch(self)
  draw(self)
end

--- The glyph color ("rrggbb", or nil for white): every glyph in the grid and the footer is drawn in
--- it. A malformed color is refused.
function Browser:SetColor(hex)
  if not self.request then return end
  if hex ~= nil and not lib.ValidColor(hex) then return end
  self.color = hex or nil
  drawToolbar(self)
  draw(self)
end

--- Scroll the grid to row `row` (0 is the top), as the scrollbar and the mouse wheel do.
function Browser:ScrollTo(row)
  if self.request then setOffset(self, row) end
end

--- True while the browser's combat read (`spec.inCombat`, else the client's lockdown) says combat.
local function choosingInCombat(self)
  local inCombat = self.spec.inCombat
  if type(inCombat) == "function" then return inCombat() and true or false end
  return (InCombatLockdown and InCombatLockdown()) and true or false
end

--- Choose the selection: the opener gets the icon and, for a glyph, the color (nil for any other
--- icon, or white), and the browser closes. Refused in combat and with nothing selected, and on a
--- FileDataID-only browser (minor 3) or request (minor 4) when the selection is not a plain
--- FileDataID; an opener whose `valid` answers false closes the browser instead.
--- @return boolean ok, string|nil reason ("notOpen", "combat", "noSelection", "notFileId")
function Browser:Choose()
  local req = self.request
  if not req then return false, "notOpen" end
  if choosingInCombat(self) then
    if type(self.spec.print) == "function" then self.spec.print(CHAT_GRAY .. text(self, "COMBAT") .. "|r") end
    return false, "combat"
  end
  if self.selected == nil then return false, "noSelection" end
  -- A FileDataID-only browser or request hands out nothing else: a host tab may list a path.
  if self.idOnly and not lib.ValidFileId(self.selected) then return false, "notFileId" end
  if type(req.valid) == "function" and not req.valid() then
    close(self)
    return false, "notOpen"
  end
  local icon = self.selected
  local c = (not self.idOnly and lib.IsGlyph(icon)) and self.color or nil
  close(self)
  if type(req.onChoose) == "function" then req.onChoose(icon, c) end
  return true
end

--- Close without choosing. With `owner`, only a browser opened for that owner closes.
function Browser:Cancel(owner)
  if not self.request then return end
  if owner ~= nil and self.request.owner ~= owner then return end
  close(self)
end

--- Close the browser when its opener's `valid` answers false (the host calls this when what the
--- opener edits may have gone: a library change, a deletion).
function Browser:Revalidate()
  local req = self.request
  if req and type(req.valid) == "function" and not req.valid() then close(self) end
end

function Browser:IsOpen()
  return self.request ~= nil
end

--- The host's stand-down: the browser closes and refuses to open until StandUp.
function Browser:StandDown()
  self.down = true
  self:Cancel()
end

function Browser:StandUp()
  self.down = nil
end

--- The copy window the hint's button shows Wowhead's address in, over the browser (`layers.popup`).
--- `spec.copyWindow(d)` when the host passed one, else LibKa0s-Widgets-1.0's CopyWindow. Built on
--- first use; nil without either.
function Browser:LinkWindow()
  if self.linkWin then return self.linkWin end
  local d = { name = self.name .. "LinkWindow", scrollName = self.name .. "LinkScroll",
    title = text(self, "LINK_TITLE"):format(self.spec.title or self.owner), width = 420, height = 120,
    addonName = self.owner, anchorTo = function() return self.frame end }
  local win
  if type(self.spec.copyWindow) == "function" then
    win = self.spec.copyWindow(d)
  else
    local Widgets = LibStub("LibKa0s-Widgets-1.0", true)
    win = Widgets and type(Widgets.CopyWindow) == "function" and Widgets.CopyWindow(d) or nil
  end
  if win and type(win.GetFrame) == "function" then win:GetFrame():SetFrameStrata(self.layers.popup) end
  self.linkWin = win
  return win
end

--- What the browser shows (for tests and diagnostics), or nil while closed.
function Browser:State()
  if not self.request then return nil end
  return { tab = self.tab, filter = self.filter, glyphSet = self.glyphSet, selected = self.selected,
    color = self.color, offset = self.offset, count = #self.list, total = self.total, search = self.search,
    loaded = self.loaded, owner = self.request.owner, fileIdOnly = self.idOnly }
end

--- The toolbar's and the footer's widgets (for tests), nil before the first Open.
function Browser:Widgets()
  if not self.ctx then return nil end
  local w = self.w
  return { filter = w.filter, sets = w.sets, swatch = w.swatch, choose = w.choose, cancel = w.cancel,
    slider = w.slider, grid = w.grid, status = w.status, count = w.count, preview = w.preview,
    previewEdge = self.footerIcon.ibIconEdge, name = w.name, area = w.area, search = w.search,
    clear = w.clear, hint = w.hint, hintText = w.hintText, link = w.link, track = w.track,
    hintFill = w.hintFill, hintEdges = w.hintEdges, magnifier = w.magnifier, clearGlyph = w.clearGlyph }
end

-- ── a FileDataID-only browser (minor 3) ─────────────────────────────────────────────────────
--
-- What the browser itself calls for a FileDataID-only spec (New's tabs, Choose's refusal). The stored
-- pick and the lease that also read ValidFileId are IconBrowserLease.lua's, read at call time; this
-- file never needs that one.

--- Whether `v` is a plain FileDataID: a positive whole number (never NaN or infinite). A texture path,
--- a glyph or a marker is not one.
--- @return boolean
function lib.ValidFileId(v)
  return type(v) == "number" and v == v and v > 0 and v < math.huge and v == math.floor(v)
end

--- A FileDataID-only browser's tabs spec: `spec`'s tabs and words, Markers and Glyphs hidden whatever
--- `spec.hide` says. Internal (New).
function lib.__fileIdTabSpec(spec)
  local hide = { markers = true, glyphs = true }
  if type(spec.hide) == "table" then
    for k, v in pairs(spec.hide) do
      if v then hide[k] = true end
    end
  end
  return { owner = spec.owner, L = spec.L, tabs = spec.tabs, hide = hide }
end
