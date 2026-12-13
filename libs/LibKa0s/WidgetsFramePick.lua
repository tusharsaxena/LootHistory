-- LibKa0s-Widgets-1.0 -- the frame picker: point at any frame on screen and click it, to name the
-- frame a host attaches something to (`LK-FP` of Ka0sAddonsCommonTasks docs/2026-12-13-ISSUE_BATCH,
-- for AbsorbTracker#6 and PanelMaster#13). Peeled out of Aura Master's modules/FramePicker.lua, which
-- attaches a container to the picked frame; its behavior is kept and its host ties are cut.
--
-- WHY A FILE OF ITS OWN, AND NOT A MAJOR. Some 300 lines that no other Widgets file needs, and a host
-- that wants the picker already loads this major for its drag handle; a major of its own would be one
-- more `core/<Name>Setup.lua` seam in every consumer for one overlay (WidgetsDragHandle.lua's reason).
-- Paired on the SHELL's minor with the multi-file idiom, as every Widgets secondary is.
--
-- ── WHAT A PICK DOES ────────────────────────────────────────────────────────────────────────
--
-- While picking, an overlay tracks the frame under the cursor (`GetMouseFoci`, both clients), walks
-- up to the nearest NAMED ancestor (a host stores the target by its global name, and an unnamed frame
-- cannot be found again after a /reload), and outlines it with its name beside the cursor. Left-click
-- takes it, right-click or Escape cancels, and combat cancels.
--
-- The overlay never takes the mouse itself: if it did, it would be the frame under the cursor. Clicks
-- are read with `IsMouseButtonDown`, and the picker only arms once both buttons are up, so the click
-- on the host's "Pick a frame" button that started it cannot pick the frame behind that button.
--
-- ── WHAT IT NEVER PICKS ─────────────────────────────────────────────────────────────────────
--
-- A forbidden frame (it raises on any other method call, so it is asked first and ends the walk);
-- the screen itself (`FRAME_PICK.REJECT`: UIParent, WorldFrame); the picker's own overlay and outline;
-- a name that starts with any of the host's `rejectPrefix` (default: the host's `owner`, so an addon
-- never attaches to its own frames); and whatever the host's `reject(frame, name)` refuses. A rejected
-- frame does not end the walk: its named parent is offered instead, as Aura Master's walk did for the
-- screen.
--
-- ── THE ONE OVERLAY ─────────────────────────────────────────────────────────────────────────
--
-- One overlay for the whole client, as one popup menu serves every dropdown: one pick at a time. A
-- pick started while another is in progress cancels the first (its `onCancel` runs) before it starts.
-- It is built on the first pick, by the copy of this file that won, and painted for each pick's
-- owner when that pick starts (the outline's edge in `spec.edge`, default `sem.info`; the frame name
-- in `text.accent` and the skin's body face; the hint lines in `cover.text`). An owner-less pick, or a
-- client without the Skin major, paints Ka0s Default's values.
--
-- The outline anchors to arbitrary frames, another addon's aura container among them, which only
-- accepts anchors from a frame carrying DisableUntrustedLayoutScriptsTemplate. Covering one makes the
-- outline's own size read secret, so the outline is a plain frame with its edge drawn as four strips
-- hung from its corners (no size is read), never a BackdropTemplate, whose OnSizeChanged does
-- arithmetic on the size. A client without the template gets a plain frame.
--
-- ── WHAT THE HOST STILL OWNS ────────────────────────────────────────────────────────────────
--
-- Everything after the name: where it is stored, the anchor points and offsets, re-resolving the name
-- on ADDON_LOADED and PLAYER_ENTERING_WORLD (`ResolveFrame` is the safe read), and the fallback while
-- the target does not exist. The settings row (a typed name and a "Pick a frame" button) is the
-- host's. Combat: a pick refuses to start under lockdown and ends when lockdown begins, because the
-- overlay toggles keyboard propagation, which is protected; the host decides what a refusal says.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end

-- Minor 1 (LK-FP): the picker, its target walk, the frame resolver and the nine anchor points.
local FRAMEPICK_MINOR = 1
-- Paired on the SHELL's minor as well as this file's own: see WidgetsDragHandle.lua.
if lib.__framePickMinor and lib.__framePickMinor >= FRAMEPICK_MINOR
  and lib.__framePickShellMinor == lib.MINOR then return end
lib.__framePickMinor      = FRAMEPICK_MINOR
lib.__framePickShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsFramePick = FRAMEPICK_MINOR

--- Read-only figures. REJECT: names never picked. HOPS: how far up the walk goes. EDGE: the outline's
--- thickness in UI units. STRATA: the overlay's (over the frame under the cursor, whose own GameTooltip
--- would cover a lower one). OFFSET: the label's distance from the cursor. Writing to it moves nothing
--- a pick already read.
lib.FRAME_PICK = {
  REJECT = { UIParent = true, WorldFrame = true },
  HOPS = 32, EDGE = 2, STRATA = "TOOLTIP", OFFSET = 16, EDGE_TOKEN = "sem.info",
}

--- The words a pick shows; `spec.L` overrides any of them by key.
lib.FRAME_PICK_STRINGS = {
  PICK   = "Left-click to pick, right-click to cancel",
  POINT  = "Point at a named frame. Right-click to cancel.",
  COMBAT = "Can't pick a frame in combat.",
}

--- The nine anchor points in reading order, for an anchor-point dropdown, and their labels.
lib.ANCHOR_POINTS = {
  "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT",
}
lib.ANCHOR_POINT_LABELS = {
  TOPLEFT = "Top left", TOP = "Top", TOPRIGHT = "Top right",
  LEFT = "Left", CENTER = "Center", RIGHT = "Right",
  BOTTOMLEFT = "Bottom left", BOTTOM = "Bottom", BOTTOMRIGHT = "Bottom right",
}

-- Ka0s Default's values for an owner-less pick: sem.info, GameFontNormalLarge's gold, cover.text.
local DEFAULT = {
  edge = { 0.3, 0.8, 1, 1 }, name = { 1, 0.82, 0, 1 }, hint = { 0.667, 0.667, 0.667, 1 },
}
local TEMPLATE = "GameFontNormalLarge"

-- The overlay, the outline and its strips, the label, and the pick in progress. Kept on the lib
-- table so a test reaches it (`lib.__framePick`, internal) and a newer minor's code finds the frames.
local P = lib.__framePick or {}
lib.__framePick = P

-- ── the reads ───────────────────────────────────────────────────────────────────────────────

local function call(f, method, ...)
  local fn = type(f) == "table" and f[method]
  if type(fn) ~= "function" then return nil end
  local ok, v = pcall(fn, f, ...)
  if ok then return v end
  return nil
end

local function forbidden(f) return call(f, "IsForbidden") == true end

local function inCombat() return type(InCombatLockdown) == "function" and InCombatLockdown() == true end

--- The frame under the cursor: the first of `GetMouseFoci()`, the topmost; nil without one.
function lib.MouseFocus()
  if type(GetMouseFoci) ~= "function" then return nil end
  local ok, foci = pcall(GetMouseFoci)
  if not ok or type(foci) ~= "table" then return nil end
  local f = foci[1]
  return type(f) == "table" and f or nil
end

--- The prefixes a spec rejects: `rejectPrefix` (a string or a list), else the owner.
local function prefixes(spec)
  local p = spec and spec.rejectPrefix
  if p == nil and spec then p = spec.owner end
  if type(p) == "string" then return p ~= "" and { p } or {} end
  return type(p) == "table" and p or {}
end

local function rejected(f, name, spec)
  if lib.FRAME_PICK.REJECT[name] then return true end
  for _, pre in ipairs(prefixes(spec)) do
    if type(pre) == "string" and pre ~= "" and name:sub(1, #pre) == pre then return true end
  end
  local fn = spec and spec.reject
  if type(fn) == "function" then
    local ok, v = pcall(fn, f, name)
    return ok and v and true or false
  end
  return false
end

--- The nearest named ancestor of `f` (itself included) that a pick may take, and its name. `spec`
--- carries the host's `owner`, `rejectPrefix` and `reject`; nil rejects only the fixed set.
--- @return table|nil frame, string|nil name
function lib.FramePickTarget(f, spec)
  local hops = 0
  while type(f) == "table" and hops < lib.FRAME_PICK.HOPS do
    if forbidden(f) then return nil end
    if f == P.overlay or f == P.outline then return nil end
    local name = call(f, "GetName")
    if type(name) == "string" and name ~= "" and not rejected(f, name, spec) then return f, name end
    local parent = call(f, "GetParent")
    if parent == f then return nil end
    f = parent
    hops = hops + 1
  end
  return nil
end

--- The frame a stored name names now, or nil: a table global with GetObjectType that is not forbidden.
--- What a host calls on ADDON_LOADED and PLAYER_ENTERING_WORLD to re-resolve its target.
function lib.ResolveFrame(name)
  if type(name) ~= "string" or name == "" then return nil end
  local f = _G[name]
  if type(f) ~= "table" or type(f.GetObjectType) ~= "function" or forbidden(f) then return nil end
  return f
end

-- ── the paint ──────────────────────────────────────────────────────────────────────────────

local function hex(c)
  local function b(v) return math.floor(math.max(0, math.min(1, tonumber(v) or 0)) * 255 + 0.5) end
  return ("|cff%02x%02x%02x"):format(b(c[1]), b(c[2]), b(c[3]))
end

--- `name` of `owner`'s skin, as a list, or Ka0s Default's `fallback`.
local function color(Skin, owner, name, fallback)
  if Skin then
    local ok, c = pcall(Skin.Token, Skin, owner, name)
    if ok and type(c) == "table" and c[1] then return c end
  end
  return fallback
end

local function text(spec, key)
  local L = spec and spec.L
  local v = type(L) == "table" and L[key]
  if type(v) == "string" then return v end
  return lib.FRAME_PICK_STRINGS[key]
end

--- Paint the outline, the label and the two hint lines for `spec`'s owner. Run at each pick's start.
local function paint(spec)
  local owner = spec.owner
  local Skin = lib.__skinOf and lib.__skinOf(owner) or nil
  local e = color(Skin, owner, type(spec.edge) == "string" and spec.edge or lib.FRAME_PICK.EDGE_TOKEN, DEFAULT.edge)
  for _, s in ipairs(P.strips) do s:SetColorTexture(e[1], e[2], e[3], e[4] or 1) end
  if lib.__skinFont then lib.__skinFont(P.label, owner, Skin, TEMPLATE) end
  local n = color(Skin, owner, "text.accent", DEFAULT.name)
  P.label:SetTextColor(n[1], n[2], n[3], n[4] or 1)
  local h = hex(color(Skin, owner, "cover.text", DEFAULT.hint))
  -- Built here, so the per-frame update concatenates cached strings and reads no token.
  P.hintPick = "\n" .. h .. text(spec, "PICK") .. "|r"
  P.hintPoint = h .. text(spec, "POINT") .. "|r"
end

-- ── the pick ───────────────────────────────────────────────────────────────────────────────

local function stop()
  P.armed = false
  if P.overlay then
    P.overlay:SetScript("OnUpdate", nil)
    P.overlay:Hide()
  end
  local spec = P.spec
  P.spec = nil
  return spec
end

--- End the pick and run its `which` callback ("onCancel" or "onPick") under pcall.
local function finish(which, ...)
  local spec = stop()
  local fn = spec and spec[which]
  if type(fn) ~= "function" then return end
  local ok, err = pcall(fn, ...)
  if not ok and type(geterrorhandler) == "function" then geterrorhandler()(err) end
end

local function down(button) return type(IsMouseButtonDown) == "function" and IsMouseButtonDown(button) == true end

local function placeLabel()
  if type(GetCursorPosition) ~= "function" then return end
  local x, y = GetCursorPosition()
  local scale = call(UIParent, "GetEffectiveScale")
  if type(x) ~= "number" or type(y) ~= "number" or type(scale) ~= "number" or scale <= 0 then return end
  local o = lib.FRAME_PICK.OFFSET
  P.label:ClearAllPoints()
  P.label:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / scale + o, y / scale + o)
end

local function onUpdate()
  if not P.spec then return stop() end
  if inCombat() then return finish("onCancel") end
  local anyDown = down("LeftButton") or down("RightButton")
  if not P.armed then
    if not anyDown then P.armed = true end
    return
  end
  local target, name = lib.FramePickTarget(lib.MouseFocus(), P.spec)
  local outline = P.outline
  if target then
    outline:ClearAllPoints()
    if pcall(outline.SetAllPoints, outline, target) then outline:Show() else outline:Hide() end
    P.label:SetText(name .. (P.hintPick or ""))
  else
    outline:Hide()
    P.label:SetText(P.hintPoint or "")
  end
  placeLabel()
  if down("RightButton") then
    finish("onCancel")
  elseif down("LeftButton") and name then
    finish("onPick", name, target)
  end
end

local function onKeyDown(self, key)
  if key ~= "ESCAPE" then return end
  -- Swallow this one Escape (it would close a window too), then hand the keyboard back next frame.
  call(self, "SetPropagateKeyboardInput", false)
  finish("onCancel")
  if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
    C_Timer.After(0, function() call(self, "SetPropagateKeyboardInput", true) end)
  else
    call(self, "SetPropagateKeyboardInput", true)
  end
end

local function strip(outline, a, b, horizontal)
  local t = outline:CreateTexture(nil, "OVERLAY")
  t:SetPoint(a, outline, a)
  t:SetPoint(b, outline, b)
  local edge = lib.FRAME_PICK.EDGE
  if horizontal then t:SetHeight(edge) else t:SetWidth(edge) end
  return t
end

local function build()
  local overlay = CreateFrame("Frame", nil, UIParent)
  overlay:SetAllPoints(UIParent)
  overlay:SetFrameStrata(lib.FRAME_PICK.STRATA)
  overlay:EnableMouse(false)
  overlay:EnableKeyboard(true)
  call(overlay, "SetPropagateKeyboardInput", true)
  overlay:SetScript("OnKeyDown", onKeyDown)
  overlay:Hide()

  local ok, outline = pcall(CreateFrame, "Frame", nil, overlay, "DisableUntrustedLayoutScriptsTemplate")
  if not ok or type(outline) ~= "table" then outline = CreateFrame("Frame", nil, overlay) end
  outline:Hide()
  P.strips = {
    strip(outline, "TOPLEFT", "TOPRIGHT", true), strip(outline, "BOTTOMLEFT", "BOTTOMRIGHT", true),
    strip(outline, "TOPLEFT", "BOTTOMLEFT", false), strip(outline, "TOPRIGHT", "BOTTOMRIGHT", false),
  }

  local label = overlay:CreateFontString(nil, "OVERLAY", TEMPLATE)
  label:SetJustifyH("LEFT")
  P.overlay, P.outline, P.label = overlay, outline, label
end

--- Say the combat refusal: the host's `onRefuse(words)`, else the client's error line.
local function refuse(spec)
  local words = text(spec, "COMBAT")
  if type(spec.onRefuse) == "function" then
    local ok, err = pcall(spec.onRefuse, words)
    if not ok and type(geterrorhandler) == "function" then geterrorhandler()(err) end
    return
  end
  local ui = UIErrorsFrame
  if type(ui) == "table" and type(ui.AddMessage) == "function" then ui:AddMessage(words, 1, 0.1, 0.1) end
end

--- Start a pick. `spec`:
---   onPick(name, frame)   the picked frame's global name and the frame (required)
---   onCancel()            right-click, Escape, combat, or another pick taking over
---   onRefuse(words)       a start refused under combat lockdown (default: UIErrorsFrame)
---   owner                 the skin owner the overlay is painted for, and the default rejectPrefix
---   rejectPrefix          a name prefix, or a list of them, never picked (default: owner)
---   reject(frame, name)   truthy: skip this frame and offer its named parent
---   edge                  the outline's skin token (default FRAME_PICK.EDGE_TOKEN, `sem.info`)
---   L                     word overrides by key (PICK, POINT, COMBAT)
--- Answers true when the pick started, false when refused (no onPick, or combat).
function lib.FramePick(spec)
  if type(spec) ~= "table" or type(spec.onPick) ~= "function" then return false end
  if inCombat() then
    refuse(spec)
    return false
  end
  if P.spec then finish("onCancel") end
  if not P.overlay then build() end
  P.spec, P.armed = spec, false
  -- Hand the keyboard on at every start, not only at build: an Escape's deferred hand-back that
  -- never ran (blocked by combat in that one frame) would otherwise leave this pick swallowing keys.
  call(P.overlay, "SetPropagateKeyboardInput", true)
  paint(spec)
  P.outline:Hide()
  P.overlay:Show()
  P.overlay:SetScript("OnUpdate", onUpdate)
  return true
end

--- Stop a pick in progress with no callback (a host's stand-down, slash-commands-§7): the overlay's
--- OnUpdate goes with it.
function lib.FramePickStop()
  stop()
end

--- Whether a pick is in progress.
function lib.FramePickActive()
  return P.spec ~= nil and P.overlay ~= nil and P.overlay:IsShown() == true
end
