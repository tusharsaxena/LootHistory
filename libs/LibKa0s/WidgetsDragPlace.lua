-- LibKa0s-Widgets-1.0 -- the drag handle's opt-in placement: where an unlock anchor sits, how wide it
-- is, where its test strip docks, and what a drop records (LibKa0s#120, `LK-120` of
-- Ka0sAddonsCommonTasks docs/2026-11-30-LIBKA0S_ISSUES_112_125, the owner's 2026-12-01 rulings).
--
-- WHY A FILE OF ITS OWN. WidgetsDragHandle.lua and Widgets.lua both stood at 998 lines, under
-- `layout-§1`'s 1000-line band, and this surface is some 300 lines; it is not a major of its own, for
-- the reason WidgetsDragHandle.lua gives (one more `core/<Name>Setup.lua` seam in every consumer).
-- Paired on the shell's minor with the same multi-file idiom. WidgetsDragHandle.lua reads
-- `lib.__dragPlaceKit` at build (a handle with `spec.place`) and at each drag; Widgets.lua reads it
-- on each placement of a strip docked `dock = "anchor"`. Never cached, so the newest copy wins.
--
-- ── OPT-IN, AND ONLY FOR A HANDLE THAT ASKS ──────────────────────────────────────────────────
--
-- A DragHandle built WITHOUT `spec.place` is exactly what it was: the host owns every SetPoint, Show
-- and width (WidgetsDragHandle.lua, WHAT THE HOST STILL OWNS). A handle built WITH one hands its
-- PLACEMENT and WIDTH to the library, and nothing else: the host still says when it shows, whether a
-- drag is allowed and where the position is saved. The look is unchanged (the owner's ruling Q1): the
-- same 18px strip, the same solid skin edge, the same `DRAG_HANDLE.GAP` (2px) from the display; the
-- label is the host's name, unchanged (Q2), and the tagged-handle marker is the host's, unchanged (Q3).
--
-- THE PLACE SPEC, `spec.place`:
--
--   extent   frame | function() -> frame   the frame whose WIDTH the anchor matches and whose edge it
--            sits on: the whole visible block, not one element (AuraMaster's single anchor element,
--            KickCD's empty grid). Default `spec.moveFrame`.
--   grow     string | function() -> string  "UP", "DOWN", "LEFT", "RIGHT", "CENTER" or a compound
--            ("right_down", "rightUp", "UP_LEFT", ...); read again on every placement.
--   side     "TOP" | "BOTTOM" | nil         an explicit override of the side `grow` picks.
--   width    number | function() -> number  the width the host states, in the handle's UI units, read
--            again on every placement (minor 3, LibKa0s#131); it REPLACES the extent read (THE WIDTH).
--   onDrop   function(rec, hit) | nil       opt-in FREE DROP (below).
--   snap     table | nil                    opt-in SNAP (below); read only with `onDrop`.
--
-- THE SIDE (rulings Q4 and Shape). The anchor sits on the edge the display grows AWAY from: growing
-- up (UP, or any compound whose vertical part is up) it sits UNDER the display; everything else
-- (DOWN, LEFT, RIGHT, CENTER, a compound whose vertical part is down, nothing at all) puts it ON TOP.
-- `lib.AnchorSide(grow, side)` is that rule, pure.
--
-- THE WIDTH. `max(floor, the handle's own Measure())`, through the handle's ApplyWidth: the anchor is
-- never narrower than its display, and never narrower than its own label and marks. The floor is
-- `place.width` where it reads a finite number >= 0 (a getter that raises, a secret, a negative or
-- non-finite value counts as none), and then the extent's width is NOT read; else the extent's width.
-- An extent whose width does not read (a secret, a refused read) gives the natural width.
-- A docked strip takes, in order: the engine's read of the handle's width; the width ApplyWidth last
-- gave the handle (`__appliedWidth`, WidgetsDragHandle minor 19); `place.width`; the extent's width.
-- On a secret anchor (every read secret) the second gives the handle's true width, an overhang
-- included, and the third a handle never fitted, so a strip is never left at zero width.
--
-- THE STACK AND THE FLIP. A strip docked to the handle (`DockTestStrip`, `dock = "anchor"`) stacks
-- BEYOND the handle on the same side, GAP apart, so it never covers the display (ruling 2): growing up
-- the display, then the anchor, then the strip, downward; growing down the strip, the anchor, then the
-- display. While the handle is hidden (locked, test mode on) the strip takes the handle's slot. When
-- the whole stack on that side would leave the screen, the handle and every strip move to the other
-- side TOGETHER (`handle:IsFlipped()`, `strip:IsFlipped()`). A measurement the client refuses or calls
-- secret answers nil, read as "no flip", as the HUD dock's are (Widgets minor 28 and 29).
--
-- THE MOUSE ON THE STRIP (ruling Q8). While the handle shows (unlocked) the docked strip takes the
-- mouse, and its right-click is the handle's own right-click: the host's single `openSettings` where
-- it passed one (WidgetsDragHandle minor 18), so the gear, a right-click on the handle and a
-- right-click on the strip open the same page. While the handle is hidden the strip takes no mouse.
-- The handle's show and hide turn the mouse on and off, with or without a place spec.
--
-- WHEN IT PLACES. `handle:Place()` is the host's call and runs whenever it is called (after a
-- programmatic move: a move fires no script). The library also places on the handle's show and
-- hide, on a frame extent's size change, on a docked strip's show and hide (the stack closes up
-- over a hidden strip) and after a free drop. A placement in combat anchors but
-- does not re-measure the width (the handle is not a protected frame, but its re-fit follows THE SHOW
-- rule of WidgetsDragHandle.lua).
--
-- ── THE DROP (ruling Q7) ─────────────────────────────────────────────────────────────────────
--
-- FREE DROP. With `place.onDrop`, a drag stop reads the moved frame's rect in UIParent units, keeps it
-- on the screen (the only clamp), records it with `lib.DropRecord` as `{ point, relPoint, x, y }`
-- relative to UIParent (the point chosen by the grow origin, so a later growth never moves the saved
-- corner), re-anchors the moved frame to exactly that record (SetUserPlaced(false) first: the record
-- is the save), places the handle, then calls `onDrop(rec, hit)` under pcall, before the host's own
-- `onDragStop`. Nothing re-slots it and nothing pulls it back: it is saved where it was released.
--
-- SNAP, OPT-IN ONLY. `place.snap = { targets = function() -> { { key, frame | rect }, ... },
-- radius = DRAG_PLACE.SNAP_RADIUS, exclude = key | set }`. The nearest target side within `radius`
-- (`lib.SnapNearest`, a port of Character Ledger's GroupsSnap.Nearest, after AuraMaster's) is measured
-- on the EXTENT's rect, never on the handle or the strip, so a wider anchor never widens the reach.
-- While the drag is on the target side is highlighted (a GLOW-thick bar in the handle's `handle.edge`
-- color); on the drop the extent is moved flush to that side (`lib.SnapRect`) and the record taken
-- from there, and `hit` reaches `onDrop`. Without `snap`, a drop beside another frame never moves.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end

-- Minor 1 (LK-120, LibKa0s#120): the place spec, the anchor dock, the free drop and the opt-in snap.
-- Minor 2: a secret number is asked about before it is compared (Aura Master, 2026-12-02).
-- Minor 3 (LibKa0s#131): `place.width`, the floor and the docked strip's width order (THE WIDTH).
local PLACE_MINOR = 3
-- Paired on the SHELL's minor as well as this file's own: see WidgetsDragHandle.lua.
if lib.__placeMinor and lib.__placeMinor >= PLACE_MINOR
  and lib.__placeShellMinor == lib.MINOR then return end
lib.__placeMinor      = PLACE_MINOR
lib.__placeShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsDragPlace = PLACE_MINOR

--- Read-only figures (the DRAG_HANDLE precedent): the snap reach in UIParent units (Character
--- Ledger's and AuraMaster's 24), the seconds between two measures while a snap drag is on, and the
--- highlight bar's thickness. Writing to this table moves nothing a drag already read.
lib.DRAG_PLACE = { SNAP_RADIUS = 24, THROTTLE = 0.05, GLOW = 3 }

local STRIP_LEVEL = 5   -- the display's chrome band, as the HUD dock's (Widgets.lua STRIP_HUD_LEVEL)
local HUGE = math.huge

-- ── the pure core ────────────────────────────────────────────────────────────────────────────

--- A plain, finite number. The secret test comes FIRST: in the client `type()` of a secret number
--- answers "number" and any comparison of it raises ("attempt to compare ... a secret number value"),
--- so `v ~= v` ahead of it raised on Aura Master's secret-anchored extents (minor 1's order).
local function finite(v)
  local secret = issecretvalue
  if secret and secret(v) then return false end
  return type(v) == "number" and v == v and v ~= HUGE and v ~= -HUGE
end

--- A value or a getter's answer; a getter that raises answers nil.
local function read(v)
  if type(v) ~= "function" then return v end
  local ok, out = pcall(v)
  return ok and out or nil
end

--- The side an unlock anchor sits on: "TOP" or "BOTTOM". `side` ("TOP" / "BOTTOM", any case) wins;
--- else growing up (the vertical part of a compound included) puts it at the BOTTOM, and every
--- other growth, or none, at the TOP (the owner's ruling Q4). `grow` may be a getter.
function lib.AnchorSide(grow, side)
  if type(side) == "string" then
    local s = side:upper()
    if s == "TOP" or s == "BOTTOM" then return s end
  end
  grow = read(grow)
  if type(grow) == "string" and grow:upper():find("UP", 1, true) then return "BOTTOM" end
  return "TOP"
end

--- The horizontal part of the saved point: a display growing rightward keeps its LEFT edge, one
--- growing leftward its RIGHT, anything else its center.
local function hpart(g)
  if g:find("RIGHT", 1, true) then return "LEFT" end
  if g:find("LEFT", 1, true) then return "RIGHT" end
  return ""
end

--- Shift [lo, hi] onto [0, size]: the screen clamp, and the only one.
local function onScreen(lo, hi, size)
  local w = hi - lo
  if w >= size or lo < 0 then return 0, w end
  if hi > size then return size - w, size end
  return lo, hi
end

-- The horizontal origin of a drop: the rect's edge (or center) and UIParent's same point, by the
-- grow's horizontal part `h` ("LEFT", "RIGHT" or "" for centered).
local function hOrigin(h, l, r, W)
  if h == "LEFT" then return l, 0 end
  if h == "RIGHT" then return r, W end
  return (l + r) / 2, W / 2
end

--- A drop's save record, pure: `rect` left, bottom, right, top in UIParent units on a screen `W` x
--- `H`, kept on the screen, as `{ point, relPoint, x, y }` relative to UIParent. The point is the grow
--- origin: BOTTOM for a display growing up, TOP otherwise, LEFT / RIGHT / centered by the horizontal
--- part (a display growing right keeps its left edge). `relPoint` is the same point of UIParent, so
--- `x`, `y` are UIParent units from it. nil when an argument is not a finite number.
function lib.DropRecord(left, bottom, right, top, W, H, grow)
  local args = { left, bottom, right, top, W, H }
  for i = 1, 6 do if not finite(args[i]) then return nil end end
  local g = type(read(grow)) == "string" and read(grow):upper() or ""
  local l, r = onScreen(left, right, W)
  local b, t = onScreen(bottom, top, H)
  local up = g:find("UP", 1, true) ~= nil
  local v = up and "BOTTOM" or "TOP"
  local h = hpart(g)
  local point = v .. h
  local ox, ax = hOrigin(h, l, r, W)
  local oy, ay = t, H
  if up then oy, ay = b, 0 end
  return { point = point, relPoint = point, x = ox - ax, y = oy - ay }
end

-- The gap between the dragged rect `r`'s facing edge and target rect `t`'s side, and whether the two
-- overlap (strictly) along the other axis. Rects are { left, top, right, bottom }.
local GAP = {
  top    = function(r, t) return math.abs(r.bottom - t.top), r.right > t.left and r.left < t.right end,
  bottom = function(r, t) return math.abs(r.top - t.bottom), r.right > t.left and r.left < t.right end,
  left   = function(r, t) return math.abs(r.right - t.left), r.top > t.bottom and r.bottom < t.top end,
  right  = function(r, t) return math.abs(r.left - t.right), r.top > t.bottom and r.bottom < t.top end,
}
local SIDE_ORDER = { "top", "bottom", "left", "right" }

local function excluded(exclude, key)
  if type(exclude) == "table" then return exclude[key] == true end
  return exclude ~= nil and exclude == key
end

local function goodRect(r)
  return type(r) == "table" and finite(r.left) and finite(r.top) and finite(r.right) and finite(r.bottom)
end

--- The nearest target side the dragged `rect` would snap to, or nil, pure. `rect` and every
--- `targets[i].rect` are { left, top, right, bottom } in UIParent units. A side is a candidate when
--- the rect's facing edge is within `radius` (default DRAG_PLACE.SNAP_RADIUS) and the two overlap
--- along the other axis; the nearest wins, a tie keeping the earlier target, then the side order top,
--- bottom, left, right. `exclude` (a key, or a set of keys) is never a target. Answers
--- { key, side, dist, rect }.
function lib.SnapNearest(rect, targets, radius, exclude)
  if not goodRect(rect) or type(targets) ~= "table" then return nil end
  radius = finite(radius) and radius or lib.DRAG_PLACE.SNAP_RADIUS
  local best
  for _, tg in ipairs(targets) do
    local t = type(tg) == "table" and tg.rect
    if goodRect(t) and tg.key ~= nil and not excluded(exclude, tg.key) then
      for _, side in ipairs(SIDE_ORDER) do
        local d, overlap = GAP[side](rect, t)
        if overlap and d <= radius and (not best or d < best.dist) then
          best = { key = tg.key, side = side, dist = d, rect = t }
        end
      end
    end
  end
  return best
end

--- `rect` moved flush against `hit`'s side of its target (the other axis kept), pure: on "top" its
--- bottom meets the target's top, on "bottom" its top the target's bottom, on "left" its right the
--- target's left, on "right" its left the target's right. A copy; `rect` itself is not touched.
function lib.SnapRect(rect, hit)
  if not (goodRect(rect) and type(hit) == "table" and goodRect(hit.rect)) then return rect end
  local t, dx, dy = hit.rect, 0, 0
  if hit.side == "top" then dy = t.top - rect.bottom
  elseif hit.side == "bottom" then dy = t.bottom - rect.top
  elseif hit.side == "left" then dx = t.left - rect.right
  elseif hit.side == "right" then dx = t.right - rect.left end
  return { left = rect.left + dx, right = rect.right + dx, top = rect.top + dy, bottom = rect.bottom + dy }
end

-- ── reading frames ───────────────────────────────────────────────────────────────────────────

--- `f:method()` as a finite, non-secret number, or nil (a refused read raises: Widgets minor 28).
local function measure(f, method)
  local fn = type(f) == "table" and f[method]
  if type(fn) ~= "function" then return nil end
  local ok, v = pcall(fn, f)
  return ok and finite(v) and v or nil
end

local function shown(f) return type(f) == "table" and type(f.IsShown) == "function" and f:IsShown() == true end

local function call(f, method, ...)
  local fn = type(f) == "table" and f[method]
  if type(fn) == "function" then return fn(f, ...) end
  return nil
end

--- UIParent's effective scale, 1 where it does not read.
local function uiScale() return measure(UIParent, "GetEffectiveScale") or 1 end

--- `f`'s rect in UIParent units as { left, top, right, bottom }, or nil.
local function rectOf(f)
  local k = (measure(f, "GetEffectiveScale") or 1) / uiScale()
  local l, b = measure(f, "GetLeft"), measure(f, "GetBottom")
  local r, t = measure(f, "GetRight"), measure(f, "GetTop")
  if not (l and b and r and t) then return nil end
  return { left = l * k, bottom = b * k, right = r * k, top = t * k }
end

--- Anchor `frame` to `rec` (a DropRecord) on UIParent: the offsets are UIParent units, so a frame at
--- another scale is given them over its own. Answers true when it anchored.
function lib.ApplyDropRecord(frame, rec)
  if type(frame) ~= "table" or type(rec) ~= "table" or not (finite(rec.x) and finite(rec.y)) then return false end
  if type(frame.SetPoint) ~= "function" then return false end
  local es = measure(frame, "GetEffectiveScale")
  local k = es and es > 0 and es / uiScale() or 1
  if type(frame.SetUserPlaced) == "function" then pcall(frame.SetUserPlaced, frame, false) end
  call(frame, "ClearAllPoints")
  frame:SetPoint(rec.point, UIParent, rec.relPoint or rec.point, rec.x / k, rec.y / k)
  return true
end

-- ── the placement ────────────────────────────────────────────────────────────────────────────

--- The handle's extent frame, or nil.
local function extentOf(h)
  local p = h.__place
  local ext = p and read(p.extent)
  if type(ext) ~= "table" then ext = h.__placeMove end
  return type(ext) == "table" and ext or nil
end

--- Every docked strip of `h`, in docking order.
local function stripsOf(h)
  return h.__placeStrips or {}
end

local function stripHeight(s) return measure(s, "GetHeight") or (lib.TEST_STRIP and lib.TEST_STRIP.HEIGHT) or 18 end

--- How far the stack on one side reaches from the display's edge (UI units of the handle): the gap,
--- the handle while it shows, every shown strip and the gaps between.
local function stackReach(h, gap)
  local reach = shown(h) and lib.DRAG_HANDLE.HEIGHT or 0
  for _, s in ipairs(stripsOf(h)) do
    if shown(s) then reach = reach + (reach > 0 and gap or 0) + stripHeight(s) end
  end
  return reach > 0 and gap + reach or 0
end

--- True while a stack reaching `reach` past `ext`'s `side` edge would leave the screen.
local function wouldClip(h, ext, side, reach)
  if reach <= 0 then return false end
  local es = measure(ext, "GetEffectiveScale") or 1
  local hs = measure(h, "GetEffectiveScale") or es
  local us = uiScale()
  if side == "TOP" then
    local top, sTop = measure(ext, "GetTop"), measure(UIParent, "GetTop")
    return top ~= nil and sTop ~= nil and top * es + reach * hs > sTop * us + 0.5
  end
  local bottom = measure(ext, "GetBottom")
  local sBottom = measure(UIParent, "GetBottom") or 0
  return bottom ~= nil and bottom * es - reach * hs < sBottom * us - 0.5
end

--- Anchor `f` centered on `ext`'s `side` edge, `off` UI units out.
local function anchorOut(f, ext, side, off)
  f:ClearAllPoints()
  if side == "TOP" then f:SetPoint("BOTTOM", ext, "TOP", 0, off) else f:SetPoint("TOP", ext, "BOTTOM", 0, -off) end
end

--- `place.width` as a finite number >= 0, or nil (none given, a raising getter, a secret, a negative
--- or non-finite value). The secret test runs first, inside `finite`, before any comparison.
local function validWidth(p)
  local v = p and read(p.width)
  if finite(v) and v >= 0 then return v end
  return nil
end

--- One docked strip at `off`: the handle's width, the display's strata, its chrome band, the mouse
--- only while the handle shows.
local function placeOneStrip(h, s, ext, side, off, flip)
  anchorOut(s, ext, side, off)
  local applied = finite(h.__appliedWidth) and h.__appliedWidth or nil
  local w = measure(h, "GetWidth") or applied or validWidth(h.__place) or measure(ext, "GetWidth")
  if w then s:SetWidth(w) end
  s.__flipped = flip
  local strata = call(ext, "GetFrameStrata")
  if type(strata) == "string" then call(s, "SetFrameStrata", strata) end
  local level = measure(ext, "GetFrameLevel")
  if level then call(s, "SetFrameLevel", level + STRIP_LEVEL) end
  call(s, "EnableMouse", shown(h))
end

--- Place `h` and its docked strips (the header's THE SIDE, THE WIDTH, THE STACK AND THE FLIP). `fit`
--- false skips the width (an automatic placement in combat). Answers the side, or nil with no extent.
local function layout(h, fit)
  local p, ext = h.__place, extentOf(h)
  if not (p and ext) then return nil end
  local D = lib.DRAG_HANDLE
  if fit and type(h.ApplyWidth) == "function" then h:ApplyWidth(validWidth(p) or measure(ext, "GetWidth")) end
  local gap = D.GAP
  local want = lib.AnchorSide(p.grow, p.side)
  local flip = wouldClip(h, ext, want, stackReach(h, gap))
  local side = flip and (want == "TOP" and "BOTTOM" or "TOP") or want
  h.__side, h.__flipped = side, flip
  anchorOut(h, ext, side, gap)
  local off = gap + (shown(h) and D.HEIGHT + gap or 0)
  for _, s in ipairs(stripsOf(h)) do
    placeOneStrip(h, s, ext, side, off, flip)
    if shown(s) then off = off + stripHeight(s) + gap end
  end
  return side
end

local function inCombat() return type(InCombatLockdown) == "function" and InCombatLockdown() == true end

local function autoPlace(h) layout(h, not inCombat()) end

-- ── the drag: highlight while on, record on the drop ─────────────────────────────────────────

--- The snap targets now, measured: { key, rect } for each a host named by `rect` or by `frame`.
local function snapTargets(snap)
  local list = read(snap.targets)
  local out = {}
  if type(list) ~= "table" then return out end
  for _, tg in ipairs(list) do
    if type(tg) == "table" and tg.key ~= nil then
      local r = goodRect(tg.rect) and tg.rect or (type(tg.frame) == "table" and rectOf(tg.frame)) or nil
      if r then out[#out + 1] = { key = tg.key, rect = r } end
    end
  end
  return out
end

--- The nearest snap hit for `h`'s extent right now, or nil.
local function snapHit(h)
  local p = h.__place
  local snap = p and type(p.snap) == "table" and p.snap or nil
  if not (snap and type(p.onDrop) == "function") then return nil end
  local ext = extentOf(h)
  local r = ext and rectOf(ext)
  if not r then return nil end
  return lib.SnapNearest(r, snapTargets(snap), snap.radius, snap.exclude)
end

local highlight   -- one bar for every handle: one drag at a time

--- The highlight bar on `hit`'s side of its target, in the handle's edge color; hidden for nil.
local function showHighlight(h, hit)
  if not hit then
    if highlight then highlight:Hide() end
    return
  end
  if not highlight then
    if not CreateFrame then return end
    highlight = CreateFrame("Frame", nil, UIParent)
    call(highlight, "SetFrameStrata", "TOOLTIP")
    highlight.tex = call(highlight, "CreateTexture", nil, "OVERLAY")
    if highlight.tex then call(highlight.tex, "SetAllPoints", highlight) end
  end
  local t, g = hit.rect, lib.DRAG_PLACE.GLOW
  local x, y, w, ht = t.left, t.top - g / 2, t.right - t.left, g
  if hit.side == "bottom" then y = t.bottom - g / 2
  elseif hit.side == "left" then x, y, w, ht = t.left - g / 2, t.bottom, g, t.top - t.bottom
  elseif hit.side == "right" then x, y, w, ht = t.right - g / 2, t.bottom, g, t.top - t.bottom end
  highlight:ClearAllPoints()
  highlight:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
  call(highlight, "SetSize", w, ht)
  local e = h.__pal and h.__pal.edge or { 1, 0.82, 0, 0.6 }
  if highlight.tex then call(highlight.tex, "SetColorTexture", e[1], e[2], e[3], 1) end
  highlight.__hit = hit
  highlight:Show()
end

--- One measure of a snap drag: the hit, highlighted. Published on the kit for the suites.
local function tick(h)
  local hit = snapHit(h)
  h.__snapHit = hit
  showHighlight(h, hit)
  return hit
end

local driver   -- the throttled OnUpdate, armed only while a snap drag is on

local function stopDriver()
  if driver then driver:SetScript("OnUpdate", nil); driver.__handle = nil end
  showHighlight(nil, nil)
end

local function startDriver(h)
  local p = h.__place
  if not (p and type(p.snap) == "table" and type(p.onDrop) == "function" and CreateFrame) then return end
  driver = driver or CreateFrame("Frame", nil, UIParent)
  driver.__handle, driver.__acc = h, 0
  driver:SetScript("OnUpdate", function(self, dt)
    self.__acc = (self.__acc or 0) + (finite(dt) and dt or 0)
    if self.__acc < lib.DRAG_PLACE.THROTTLE then return end
    self.__acc = 0
    if self.__handle then tick(self.__handle) end
  end)
end

--- A drag stop on a free-drop handle (the header's THE DROP). Answers the record, or nil when the
--- handle does not record or the moved frame does not read.
local function drop(h)
  local p = h.__place
  stopDriver()
  if not (p and type(p.onDrop) == "function") then return nil end
  local mf = h.__placeMove
  local r = mf and rectOf(mf)
  local W, H = measure(UIParent, "GetWidth"), measure(UIParent, "GetHeight")
  if not (r and W and H) then return nil end
  local hit = snapHit(h)
  if hit then
    local ext = extentOf(h)
    local er = ext and rectOf(ext)
    local to = er and lib.SnapRect(er, hit)
    if to then
      local dx, dy = to.left - er.left, to.bottom - er.bottom
      r = { left = r.left + dx, right = r.right + dx, top = r.top + dy, bottom = r.bottom + dy }
    end
  end
  local rec = lib.DropRecord(r.left, r.bottom, r.right, r.top, W, H, p.grow)
  if not rec then return nil end
  lib.ApplyDropRecord(mf, rec)
  layout(h, not inCombat())
  local ok, err = pcall(p.onDrop, rec, hit)
  if not ok and type(geterrorhandler) == "function" then geterrorhandler()(err) end
  return rec
end

-- ── attaching ────────────────────────────────────────────────────────────────────────────────

--- Hook `frame`'s `scripts` once per handle, each re-placing it.
local function watch(h, frame, scripts)
  if type(frame) ~= "table" or type(frame.HookScript) ~= "function" then return end
  h.__placeHooked = h.__placeHooked or setmetatable({}, { __mode = "k" })
  if h.__placeHooked[frame] then return end
  h.__placeHooked[frame] = true
  for _, name in ipairs(scripts) do frame:HookScript(name, function() autoPlace(h) end) end
end

--- Give a DragHandle built with `spec.place` its placement (called by lib.DragHandle).
local function attach(h, spec)
  local p = spec.place
  h.__place, h.__placeMove = p, spec.moveFrame
  --- Place the handle and its docked strips now; answers the side ("TOP" / "BOTTOM") or nil.
  function h:Place() return layout(self, true) end
  --- The side the handle sits on after the last placement, flip included.
  function h:Side() return self.__side end
  --- True while the last placement flipped the stack off the side its growth picked.
  function h:IsFlipped() return self.__flipped == true end
  --- The extent frame the handle measures and sits on.
  function h:Extent() return extentOf(self) end
  watch(h, h, { "OnShow", "OnHide" })
  local ext = read(p.extent)
  if type(ext) == "table" then watch(h, ext, { "OnSizeChanged" }) end
  h.__placeDragStart = startDriver
  h.__placeDragStop = drop
end

--- Every strip still docked to `h` takes the mouse while `h` shows, and only then.
local function refreshMouse(h)
  for _, s in ipairs(stripsOf(h)) do
    if s.__dock and s.__dock.handle == h then call(s, "EnableMouse", shown(h)) end
  end
end

--- Dock `strip` to `d.handle` (Widgets.lua's DockTestStrip, `dock = "anchor"`): registered on the
--- handle, its right-click the handle's while the handle shows. The handle's show and hide (the
--- unlock and the lock) turn the mouse of its strips on and off, place spec or none.
local function dockStrip(strip, d)
  local h = d.handle
  if not h.__placeMouseHooked and type(h.HookScript) == "function" then
    h.__placeMouseHooked = true
    h:HookScript("OnShow", refreshMouse)
    h:HookScript("OnHide", refreshMouse)
  end
  local was = strip.__placeHandle
  if type(was) == "table" and was ~= h and was.__placeStrips then
    for i = #was.__placeStrips, 1, -1 do
      if was.__placeStrips[i] == strip then table.remove(was.__placeStrips, i) end
    end
  end
  strip.__placeHandle = h
  h.__placeStrips = h.__placeStrips or {}
  local known = false
  for _, s in ipairs(h.__placeStrips) do if s == strip then known = true end end
  if not known then h.__placeStrips[#h.__placeStrips + 1] = strip end
  if type(strip.SetScript) == "function" then
    strip:SetScript("OnMouseUp", function(_, button)
      if button ~= "RightButton" or not shown(h) then return end
      local rc = h.__rightClick
      if type(rc) == "function" then rc() end
    end)
  end
  call(strip, "EnableMouse", shown(h))
end

--- Place a strip docked `dock = "anchor"`: through its handle's placement where the handle has a
--- place spec, else directly above the handle, the gap apart.
local function placeStrip(strip, d)
  local h = d.handle
  if type(h) ~= "table" then return end
  if h.__place then
    layout(h, false)
    return
  end
  strip:ClearAllPoints()
  strip:SetPoint("BOTTOMLEFT", h, "TOPLEFT", 0, lib.DRAG_HANDLE.GAP)
  strip:SetPoint("BOTTOMRIGHT", h, "TOPRIGHT", 0, lib.DRAG_HANDLE.GAP)
  strip.__flipped = false
  call(strip, "EnableMouse", shown(h))
end

lib.__dragPlaceKit = { attach = attach, dockStrip = dockStrip, placeStrip = placeStrip, tick = tick,
                       drop = drop, layout = layout }
