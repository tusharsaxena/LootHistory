-- LibKa0s-Skin-1.0 — SkinPaintTitle: a header title bounded against the controls on its bar
-- (LibKa0s#140, IR-LK-140 of Ka0sAddonsCommonTasks docs/2026-12-21-IS_REDESIGN_LK140, the owner's R15).
--
-- ── WHY THIS EXISTS ──────────────────────────────────────────────────────────────────────────
--
-- Until SkinPaintExtras minor 20, S.Header and S.TitleBar's `opts.place` gave a title one anchor
-- point and no width. A LEFT or RIGHT title started clear of the controls on its own side and ran
-- on under the marks on the far side; a CENTER title ignored the controls altogether. Nothing turned
-- word wrap off, so nothing truncated: a long title in a narrow window ran under its close mark.
-- Character Ledger worked around it in its family windows (R8-CL1, `modules/Window.lua` `layTitle`).
-- This file is that workaround, moved into the library:
--
--   LEFT / RIGHT  anchored at its own edge, clear of the controls there, and bounded by a second
--                 anchor at the far side's controls, so it ends in an ellipsis before them.
--   CENTER        centered on the bar while the whole text fits between max(left, right) of the
--                 bar's edges (symmetric bounds, so it stays on the window's middle); otherwise it
--                 slides LEFT and ends in an ellipsis before the right controls.
--   ONE LINE      `SetWordWrap(false)` on every lay, so a title too long for its room truncates.
--   THE TAIL      room kept after the title's text for something anchored at its RIGHT, the fold's
--                 mode word (WidgetsHeader minor 8). While a tail is set the title is one point and
--                 sized to its own text, at most the room left, so the word follows the text and
--                 never sits against the controls.
--   AGAIN         re-laid on every S.Header / S.TitleBar call (a skin switch replays both), whenever
--                 the bar's size changes (one OnSizeChanged hook a bar), and at Skin:RelayTitle,
--                 which a host calls after it changes the title's text.
--
-- Before its bar has a width (built, not yet laid out; headless) the title takes the one point it
-- always had, and the bar's first OnSizeChanged lays it bounded.
--
-- A file of its own so SkinPaintExtras.lua (922 lines) stays out of layout-§1's 1000-line band. Part
-- of the same major, paired on the shell's minor (`__titleMinor` / `__titleShellMinor`), and it uses
-- SkinPaint.lua's helpers (`lib.__P`), so it attaches only when that file attached to the same shell.
-- Without it SkinPaintExtras falls back to the one-point anchor. Geometry only: draws nothing.

local lib = LibStub and LibStub("LibKa0s-Skin-1.0", true)
if not lib then return end   -- the shell refused (no Core, or below its floor): nothing to attach to
if lib.__paintShellMinor ~= lib.MINOR or not lib.__P then return end   -- no helpers from this copy

-- Minor 1 (IR-LK-140, LibKa0s#140): P.layTitle, the bar watch and Skin:RelayTitle.
local TITLE_MINOR = 1
if lib.__titleMinor and lib.__titleMinor >= TITLE_MINOR
  and lib.__titleShellMinor == lib.MINOR then return end
lib.__titleMinor      = TITLE_MINOR
lib.__titleShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.SkinPaintTitle = TITLE_MINOR

local P = lib.__P
local max, min = math.max, math.min

-- A side's room when the caller names none: the library's title inset.
local TITLE_INSET = 8

-- Kept across a minor upgrade: each laid title's state, and the bars already watched (weak keys).
lib.__titleLays = lib.__titleLays or setmetatable({}, { __mode = "k" })
lib.__titleWatched = lib.__titleWatched or setmetatable({}, { __mode = "k" })
local lays, watched = lib.__titleLays, lib.__titleWatched

local function number(v)
  if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
  return type(v) == "number" and v or nil
end

--- The title's whole text width, unbounded (its width is cleared first), or nil when unreadable.
local function textWidth(fs)
  local get = fs.GetUnboundedStringWidth or fs.GetStringWidth
  return type(get) == "function" and number(get(fs)) or nil
end

--- The room kept after the text: a number, or fn(fs) -> one (a raise or a non-number is 0).
local function tailOf(st)
  local t = st.tail
  if type(t) == "function" then
    local ok, v = pcall(t, st.fs)
    t = ok and v or 0
  end
  t = number(t)
  return t and max(0, t) or 0
end

--- One point on the bar at `side` and the width `w` (sized to the text, so a tail follows it).
local function sized(fs, bar, side, x, w)
  fs:SetPoint(side, bar, side, x, 0)
  fs:SetWidth(max(1, w))
end

--- The bar's width, or nil when it has none yet (an unlaid frame).
local function barWidth(bar)
  local bw = type(bar.GetWidth) == "function" and number(bar:GetWidth()) or nil
  if bw and bw > 0 then return bw end
  return nil
end

--- A CENTER title's plan: "sized" when the text and its tail fit centered and a tail shows, else
--- the align and bounds to lay it with (CENTER between symmetric bounds, or LEFT when too long).
local function centerPlan(bw, tw, tail, l, r)
  local m = max(l, r)
  if not tw or (bw + tw) / 2 + tail <= bw - m then   -- the text (and its tail) fits centered
    if tail > 0 and tw then return "sized" end
    return "CENTER", m, m
  end
  return "LEFT", l, r   -- too long to center: it slides left and truncates before the right controls
end

--- Span the title between its bounds, or size it to its text when a tail (the mode word) follows.
local function span(fs, bar, align, l, r, bw, tw, tail)
  if tail > 0 and tw and align ~= "CENTER" then
    sized(fs, bar, align, align == "LEFT" and l or -(r + tail), min(tw, bw - l - r - tail))
  else
    fs:SetPoint("LEFT", bar, "LEFT", l, 0)
    fs:SetPoint("RIGHT", bar, "RIGHT", -r, 0)
  end
end

--- Lay `st`'s title. Answers the alignment it took and how: "center", "left" or "right" bounded,
--- or "point" (the bar has no width yet: the one point it always had).
local function lay(st)
  local fs, bar, align, l, r = st.fs, st.bar, st.align, st.left, st.right
  if type(fs.SetWordWrap) == "function" then fs:SetWordWrap(false) end
  fs:ClearAllPoints()
  fs:SetWidth(0)   -- measure the whole text, not the last lay's bound
  local bw = barWidth(bar)
  if not bw then
    fs:SetPoint(align, bar, align, align == "LEFT" and l or align == "RIGHT" and -r or 0, 0)
    return align, "point"
  end
  local tw, tail = textWidth(fs), tailOf(st)
  if align == "CENTER" then
    local plan, pl, pr = centerPlan(bw, tw, tail, l, r)
    if plan == "sized" then sized(fs, bar, "CENTER", 0, tw); return "CENTER", "center" end
    align, l, r = plan, pl, pr
  end
  span(fs, bar, align, l, r, bw, tw, tail)
  return align, align == "CENTER" and "center" or align:lower()
end

--- Lay `st`'s title and justify it to where it went (P.justify keeps the prior for P.unpaint).
local function relay(st)
  local align, how = lay(st)
  if st.rec and P.justify then P.justify(st.rec, st.fs, align) end
  st.how = how
  return align, how
end
lib.__relayTitle = function(fs)
  local st = type(fs) == "table" and lays[fs] or nil
  if st then return relay(st) end
end

--- Watch `bar`'s size once: a change re-lays the title last laid on it (read at fire time, so a
--- newer minor's code lays it).
local function watch(bar, fs)
  local first = watched[bar] == nil
  watched[bar] = fs
  if not first or type(bar.HookScript) ~= "function" then return end
  bar:HookScript("OnSizeChanged", function(b)
    local relayTitle = lib.__relayTitle
    local t = watched[b]
    if t and type(relayTitle) == "function" then relayTitle(t) end
  end)
end

--- P.layTitle(rec, bar, fs, align, left, right): `fs` on `bar` by `align`, clear of `left` and
--- `right` px of controls (TITLE_INSET with none), bounded as this file's header says; recorded, so
--- the bar's size changes and Skin:RelayTitle lay it again. Answers the alignment taken and how.
function P.layTitle(rec, bar, fs, align, left, right)
  local st = lays[fs] or { fs = fs }
  lays[fs] = st
  st.rec, st.bar, st.align = rec, bar, align or "CENTER"
  st.left, st.right = number(left) or TITLE_INSET, number(right) or TITLE_INSET
  watch(bar, fs)
  return relay(st)
end

--- Skin:RelayTitle(fs[, tail]) (SkinPaintTitle minor 1): lay a title S.Header or S.TitleBar's
--- `opts.place` laid again, after its text changed. `tail` is the room kept after the text for what
--- a host anchors at the title's RIGHT: a number of px or fn(fs) -> one, read on every lay; `false`
--- clears it and nil keeps the last. Answers "center", "left", "right" or "point" (the bar has no
--- width yet), or nil for a title neither laid.
function lib.RelayTitle(_, fs, tail)
  local st = type(fs) == "table" and lays[fs] or nil
  if not st then return nil end
  if tail == false then st.tail = nil elseif tail ~= nil then st.tail = tail end
  local _, how = relay(st)
  return how
end
