-- LibKa0s-Tooltip-1.0 -- where a tooltip opens: beside the window group, attached to a chrome
-- element, or toward the screen's center from a minimap button.
--
-- -- WHY THIS EXISTS ---------------------------------------------------------------------------
--
-- WowAddonStandards v2.112.0 (standalone-windows, *Tooltip placement*; launcher-§7; anti-pattern
-- #119) rules where every tooltip of a Ka0s window, HUD display, library-drawn window, library menu
-- and minimap button opens, and names a library surface, "LibKa0s tooltip placement", that every
-- placement goes through from the re-vendor of the tag that ships it. This is that surface
-- (LibKa0s#92, LK-92A of Ka0sAddonsCommonTasks docs/2026-11-16-LIBKA0S_ISSUES_75_PLUS, design
-- section 3.6). Its own major and not a Widgets or Core file: the consumers span Widgets, Charts, Sim,
-- IconBrowser, the Launcher and every addon, and a leaf with no dependency adds no edge between
-- them (Charts and the Launcher do not need Widgets today).
--
-- -- THE THREE PLACERS ---------------------------------------------------------------------------
--
--   PlaceBeside(tip, el, group, opts)   the BODY rule. Beside the window group, outside its outer
--       edge: TOPLEFT at the group's right edge + TIP_GAP when the tooltip fits on the right, else
--       TOPRIGHT at its left edge - TIP_GAP; the top level with the element's top, clamped on
--       screen. A companion panel's own tooltips prefer its side away from the main window. When
--       neither side fits, the chrome rule above the element (flipping below at the top).
--   PlaceAttached(tip, el, opts)        the CHROME rule, one rule for every attached tooltip (top
--       chrome, footer, a HUD strip, a modal's controls). Centered on the element, ABOVE it: BOTTOM
--       on its TOP + TIP_GAP; flipped BELOW (TOP on its BOTTOM - TIP_GAP) only when the screen has
--       no room above; clamped sideways. The pointer hangs down from its hotspot, so above is the
--       side it never covers (smoke round 1 of LIBKA0S_ISSUES_75_PLUS, ruling 2, SR-L1, which
--       retired the third argument, the "top" / "bottom" zone that once chose the side).
--   PlaceLauncher(tip, button, opts)    the LAUNCHER rule. Toward the screen's center by the button
--       center's screen half (upper: below the button) and third (right: right edges level; left:
--       left edges; middle: centered), TIP_GAP off the button.
--
-- -- HOW A PLACEMENT IS APPLIED -------------------------------------------------------------------
--
-- On a tooltip that is ALREADY FILLED AND SHOWN, so its real width and height are known: own it
-- with `Own` (ANCHOR_NONE), add the lines, Show, then place. The body and chrome placers write ONE
-- absolute point against UIParent's BOTTOMLEFT, computed here. That is safe in a restricted layout
-- tree (a frame under DisableUntrustedLayoutScriptsTemplate refuses an anchor to it, so a HUD strip
-- there cannot be a relative target) and makes the clamp exact. The cost is that the tooltip does
-- not follow a window dragged while it shows, and the pointer leaves on a drag anyway. The launcher
-- placer is the one RELATIVE anchor: a minimap button is not restricted, and a relative point needs
-- no size.
--
-- Every edge is read in SCREEN units: a frame's GetLeft/GetBottom/GetRight/GetTop times its own
-- effective scale, and the screen is UIParent's size times UIParent's. A point is written back in
-- the tooltip's own units (divided by its effective scale), so a window at 0.8 and a tooltip at 1.0
-- measure true. The gap is TIP_GAP screen units under every skin and scale.
--
-- Comparison tooltips: before its point, the beside placer tells the tooltip the side it chose
-- through `SetAnchorType` (ANCHOR_RIGHT / ANCHOR_LEFT, 0, 0), which the client's comparison manager
-- reads to open ShoppingTooltip1/2 further out on the same side (rule 5). It is called BEFORE the
-- point, in the order the client's own bag uses (ContainerFrame's tooltip anchors), so the point it
-- writes is the last word. Those two literals are a comparison side, not a placement anchor.
--
-- -- THE RULES EVERY MEMBER OBEYS -----------------------------------------------------------------
--
--   1. A geometry read that is not a plain number (unplaced, or a secret value: `issecretvalue`,
--      read bare at call time) answers nil, and a placer whose geometry is unreadable places NOTHING
--      and answers nil, so the caller keeps its own anchor. No arithmetic ever touches a secret.
--      `opts.rect(frame) -> left, bottom, right, top` (screen units) lets a host supply guarded
--      reads for a frame the library cannot read (Aura Master's secret strip rect).
--   2. The solvers (`__solveBeside`, `__solveAttached`, `__solveLauncher`) are pure: numbers in,
--      the side and the point out, no frame touched. The placers read, solve and apply.
--   3. Globals (UIParent, issecretvalue) are read bare at call time, so a suite's fake screen moves
--      them after load.
--
-- -- THE TITLE-BAR TOOLTIP (still minor 1: SR-L2, the same bundle's smoke round 1, ruling 3) ------
--
-- Every control on a library window's title bar carries a tooltip, the close included (whose
-- docblock said "none, as it has always been"). `AttachTitleTip(btn, words, owner)` hooks one onto a
-- control: the game tooltip owned by it at ANCHOR_NONE, one line in the owner's `gtip.title`, placed
-- by PlaceAttached above it, hidden on leave. Core.MakeCloseButton gives every close one, with
-- `CloseTip(owner)`: CLOSE_STRINGS' "Close", or the owner's own words (SetCloseTip).
--
-- -- MINOR 2: THE WRAPPERS EVERY ADDON WROTE (LibKa0s#124 part 2, LK-124A) ----------------------
--
-- Twelve addons each wrapped the placers in a near-identical helper, and five hooked late growth
-- (the issue lists them). Those helpers are here now, with the behavior the wrappers agree on:
--
--   PlaceOr(tip, el, kind, group, opts)  a body element ("body" or nil): PlaceBeside, else
--       PlaceAttached; a chrome one ("chrome"): PlaceAttached; "launcher": PlaceLauncher; a function:
--       kind(tip, el). Whatever places nothing falls back to the attach-above every wrapper wrote,
--       BOTTOM on the element's TOP, 0, TIP_GAP, by a relative point (never the cursor), and answers
--       "attached". Remembered as one PlaceOr call, so Replace re-runs the whole chain.
--   FollowGrowth(tip, el)  Replace on each OnSizeChanged while `el` still owns the shown tooltip,
--       plus one pass on the next frame (ItemSearch's RowTooltip: the refill can land between Show
--       and the first size event). Two hooks per tooltip, ever (OnSizeChanged, OnHide), dispatching
--       through `lib` so a newer minor's handler runs; a repeat hover writes one table slot and arms
--       at most one shared timer callback, allocating nothing. OnHide, or another owner, ends it.
--   HideFor(tip, owner)    hides `tip` (GameTooltip by default) only while `owner` still owns it.
--   ShowLines(el, title, lines, kind, opts)  owns, fills (title in `gtip.title`, a string line
--       wrapped in `gtip.body`, a { left, right } pair in `gtip.body` / `gtip.value`, through Core's
--       skin facade for `opts.skin` when it is there, the tooltip's own colors otherwise), shows and
--       PlaceOr's it.
--
-- Ownership reads `GetOwner()` (compared by identity), else `IsOwned(el) == true`; a tooltip that
-- answers `IsForbidden() == true` is never hooked, hidden or filled.
--
-- Depends on LibStub only (C_Timer, a client global, is read bare and existence-checked). No frames
-- of its own, no events, no addon framework, no SavedVariables. A title-bar tooltip and ShowLines read
-- LibKa0s-Core-1.0's skin facade at hover time when it is there.

local MAJOR, MINOR = "LibKa0s-Tooltip-1.0", 2
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

lib.MAJOR, lib.MINOR = MAJOR, MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.Tooltip = MINOR

-- The gap, in screen units, between a tooltip and what it is placed against (standalone-windows'
-- *Terms*: 2 px, skin-invariant). The placers read this file-local, so a write to lib.TIP_GAP
-- moves no tooltip, as W.FOOTER's figures do not.
local TIP_GAP = 2
lib.TIP_GAP = TIP_GAP

-- The window groups `SetGroup` registered: window -> its companions (a list, or a function that
-- answers one on each hover). Weak-keyed, so a released window is not kept alive by its
-- registration, and kept across a minor upgrade, so a newer copy keeps the older copy's groups.
lib.__groups = lib.__groups or setmetatable({}, { __mode = "k" })

local MAX_DEPTH = 32   -- an ancestor walk stops here, so a parent cycle cannot hang a hover

-- -- geometry reads ------------------------------------------------------------------------------

--- `v` when it is a plain, non-secret number, else nil.
local function num(v)
  if type(v) ~= "number" then return nil end
  local isSecret = issecretvalue
  if isSecret and isSecret(v) then return nil end
  return v
end

--- `frame:<method>()` as a plain number, or nil (a missing method, an unplaced frame, a secret).
local function read(frame, method)
  local fn = type(frame) == "table" and frame[method]
  if type(fn) ~= "function" then return nil end
  return num(fn(frame))
end

local function scaleOf(frame) return read(frame, "GetEffectiveScale") or 1 end

--- The screen's width and height in screen units, or nil.
local function screenSize()
  local ui = UIParent
  local w, h, s = read(ui, "GetWidth"), read(ui, "GetHeight"), scaleOf(ui)
  if not (w and h) or w <= 0 or h <= 0 then return nil end
  return w * s, h * s
end

--- A frame's left, bottom, right and top in screen units, or nil. `opts.rect` answers first.
local function rectOf(frame, opts)
  if opts and opts.rect then
    local l, b, r, t = opts.rect(frame)
    l, b, r, t = num(l), num(b), num(r), num(t)
    if l and b and r and t then return l, b, r, t end
    return nil
  end
  local l, b = read(frame, "GetLeft"), read(frame, "GetBottom")
  local r, t = read(frame, "GetRight"), read(frame, "GetTop")
  if not (l and b and r and t) then return nil end
  local s = scaleOf(frame)
  return l * s, b * s, r * s, t * s
end

--- The tooltip's width and height in screen units, or nil.
local function tipSize(tip)
  local w, h = read(tip, "GetWidth"), read(tip, "GetHeight")
  if not (w and h) then return nil end
  local s = scaleOf(tip)
  return w * s, h * s
end

-- -- the solvers (pure) ----------------------------------------------------------------------------

--- `top` slid only as far as it must for a `h` tall box to stay on a `screenH` tall screen: the
--- box's top never above the screen's, its bottom never below 0. A box taller than the screen
--- keeps its top on the screen's.
local function clampTop(top, h, screenH)
  if top - h < 0 then top = h end
  if top > screenH then top = screenH end
  return top
end

--- The body rule's side and point. `gl`, `gr`: the group's outer edges; `elemTop`: the hovered
--- element's top; the tooltip's size; the screen's; the gap; `prefer` "right" (the default) or
--- "left". Answers `side, point, x, y` (x, y in screen units from the screen's bottom-left), or nil
--- when neither side fits (the caller falls back to the chrome rule, above the element).
function lib.__solveBeside(gl, gr, elemTop, tipW, tipH, screenW, screenH, gap, prefer)
  local fitsRight = gr + gap + tipW <= screenW
  local fitsLeft  = gl - gap - tipW >= 0
  local side
  if prefer == "left" then
    side = (fitsLeft and "left") or (fitsRight and "right") or nil
  else
    side = (fitsRight and "right") or (fitsLeft and "left") or nil
  end
  if not side then return nil end
  local y = clampTop(elemTop, tipH, screenH)
  if side == "right" then return "right", "TOPLEFT", gr + gap, y end
  return "left", "TOPRIGHT", gl - gap, y
end

--- The tooltip's center x on the element's center, slid only as far as it must to stay on screen
--- (a tooltip wider than the screen keeps its left edge on the screen's).
local function centerX(el, er, tipW, screenW)
  local left = (el + er) / 2 - tipW / 2
  if left + tipW > screenW then left = screenW - tipW end
  if left < 0 then left = 0 end
  return left + tipW / 2
end

--- The chrome rule's side and point. The element's left, bottom, right and top; the tooltip's size;
--- the screen's; the gap. Answers `side, point, x, y`: "above" with the tooltip's BOTTOM at the
--- element's top + gap, or "below" with its TOP at the element's bottom - gap. Above unless the
--- screen's top has no room and its bottom has; with room on neither, above. A tenth argument (the
--- retired zone) is ignored.
function lib.__solveAttached(el, eb, er, et, tipW, tipH, screenW, screenH, gap)
  local x = centerX(el, er, tipW, screenW)
  local belowY, aboveY = eb - gap, et + gap
  local roomBelow = belowY - tipH >= 0
  local roomAbove = aboveY + tipH <= screenH
  if roomBelow and not roomAbove then return "below", "TOP", x, belowY end
  return "above", "BOTTOM", x, aboveY
end

--- The launcher rule's points. The button's left, bottom, right and top; the screen's size; the
--- gap. Answers `point, relativePoint, dx, dy`: the tooltip's `<V><H>` on the button's
--- `<opposite V><H>`, `<V>` TOP in the upper half (dy -gap) and BOTTOM in the lower (dy +gap),
--- `<H>` RIGHT, LEFT or "" by the screen third of the button's center.
function lib.__solveLauncher(bl, bb, br, bt, screenW, screenH, gap)
  local cx, cy = (bl + br) / 2, (bb + bt) / 2
  local h = ""
  if cx > screenW * 2 / 3 then h = "RIGHT" elseif cx < screenW / 3 then h = "LEFT" end
  if cy > screenH / 2 then return "TOP" .. h, "BOTTOM" .. h, 0, -gap end
  return "BOTTOM" .. h, "TOP" .. h, 0, gap
end

-- -- window groups ---------------------------------------------------------------------------------

local function parentOf(frame)
  local fn = type(frame) == "table" and frame.GetParent
  if type(fn) ~= "function" then return nil end
  local p = fn(frame)
  if type(p) ~= "table" or p == frame or p == UIParent then return nil end
  return p
end

local function isShown(frame)
  local fn = frame.IsShown
  return type(fn) ~= "function" or fn(frame) and true or false
end

--- The companions registered for `window`, as a list (a function is re-read here, each hover).
local function companionsOf(window)
  local c = lib.__groups[window]
  if type(c) == "function" then c = c() end
  return type(c) == "table" and c or {}
end

--- Register `window` as a group's main frame, with `companions` (a list of frames docked to it, or
--- a function answering one, re-read on each hover so a hidden panel drops out). `nil` registers
--- the window alone; `false` removes the registration.
function lib.SetGroup(window, companions)
  if type(window) ~= "table" then return end
  if companions == false then lib.__groups[window] = nil; return end
  lib.__groups[window] = companions or {}
end

--- The registered window `frame` is the main frame or a companion of, or nil.
local function registeredMain(frame)
  if lib.__groups[frame] then return frame end
  for window in pairs(lib.__groups) do
    for _, c in ipairs(companionsOf(window)) do
      if c == frame then return window end
    end
  end
  return nil
end

--- The group a frame list makes: main first, then every shown companion.
local function membersOf(main)
  local frames = { main }
  for _, c in ipairs(companionsOf(main)) do
    if c ~= main and isShown(c) then frames[#frames + 1] = c end
  end
  return frames
end

--- The window group `element` sits in: `frames, main, host`. The nearest ancestor (or the element)
--- that a `SetGroup` registered, as its main frame or a companion, decides it (`host` the member the
--- element is in); else the outermost ancestor under UIParent is a group of one. Nil for a non-frame.
function lib.GroupOf(element)
  if type(element) ~= "table" then return nil end
  local f, outer = element, element
  for _ = 1, MAX_DEPTH do
    local main = registeredMain(f)
    if main then return membersOf(main), main, f end
    outer = f
    f = parentOf(f)
    if not f then break end
  end
  return { outer }, outer, outer
end

local function isFrame(v)
  return type(v) == "table" and type(v.GetLeft) == "function" and rawget(v, 1) == nil
end

--- `group` as `frames, main`: a frame, a list (main first), `{ main = f, panels = {...} }`, a
--- function answering one of those, or nil (the element's GroupOf).
local function normalizeGroup(group, element)
  if type(group) == "function" then group = group() end
  if group == nil then
    local frames, main = lib.GroupOf(element)
    return frames, main
  end
  if isFrame(group) then return { group }, group end
  if type(group) ~= "table" then return nil end
  if group.main then
    local frames = { group.main }
    for _, p in ipairs(group.panels or {}) do
      if isShown(p) then frames[#frames + 1] = p end
    end
    return frames, group.main
  end
  return group, group[1]
end

--- The member of `frames` that `element` sits in (the element or its nearest such ancestor).
local function hostIn(frames, element)
  local set = {}
  for _, f in ipairs(frames) do set[f] = true end
  local f = element
  for _ = 1, MAX_DEPTH do
    if set[f] then return f end
    f = parentOf(f)
    if not f then return nil end
  end
  return nil
end

--- The group's outer edges in screen units, or nil when no member can be read.
local function spanOf(frames, opts)
  local gl, gr
  for _, f in ipairs(frames) do
    local l, _, r = rectOf(f, opts)
    if l then
      if not gl or l < gl then gl = l end
      if not gr or r > gr then gr = r end
    end
  end
  return gl, gr
end

--- The side a body tooltip prefers: `opts.prefer`, else a companion's side away from the main
--- window (by the two frames' centers), else right.
local function preferredSide(main, host, opts)
  if opts and (opts.prefer == "left" or opts.prefer == "right") then return opts.prefer end
  if not (host and main) or host == main then return "right" end
  local ml, _, mr = rectOf(main, opts)
  local hl, _, hr = rectOf(host, opts)
  if not (ml and hl) then return "right" end
  return (hl + hr) / 2 < (ml + mr) / 2 and "left" or "right"
end

-- -- applying a placement ------------------------------------------------------------------------

--- One absolute point on UIParent's bottom-left: `x`, `y` in screen units, written in the
--- tooltip's own.
local function pin(tip, point, x, y)
  local s = scaleOf(tip)
  tip:ClearAllPoints()
  tip:SetPoint(point, UIParent, "BOTTOMLEFT", x / s, y / s)
end

--- Remember the call so `Replace` can run it again after late growth. One table per tooltip, reused.
local function remember(tip, kind, a, b, c, d)
  local last = rawget(tip, "__ka0sTip")
  if type(last) ~= "table" then last = {}; tip.__ka0sTip = last end
  last.kind, last.a, last.b, last.c, last.d = kind, a, b, c, d
end

-- -- the public surface ----------------------------------------------------------------------------

--- Own `tip` for a placement: `SetOwner(opts.owner or element, "ANCHOR_NONE")`. `opts.owner =
--- UIParent` for an element in a restricted layout tree, which refuses to be an owner. Answers `tip`.
function lib.Own(tip, element, opts)
  local owner = (opts and opts.owner) or element
  if type(tip) == "table" and type(tip.SetOwner) == "function" and owner then
    tip:SetOwner(owner, "ANCHOR_NONE")
  end
  return tip
end

--- The chrome rule on a shown tooltip: above `element`, below only when there is no room above.
--- `opts.rect` as PlaceBeside's. Answers "above" or "below", or nil with nothing placed when the
--- geometry cannot be read. The zone this slot once took is retired: a string here is no table, so
--- it is read as no opts and chooses nothing.
function lib.PlaceAttached(tip, element, opts)
  if type(tip) ~= "table" then return nil end
  if type(opts) ~= "table" then opts = nil end
  remember(tip, "PlaceAttached", element, opts)
  local sw, sh = screenSize()
  local tw, th = tipSize(tip)
  local el, eb, er, et = rectOf(element, opts)
  if not (sw and tw and el) then return nil end
  local side, point, x, y = lib.__solveAttached(el, eb, er, et, tw, th, sw, sh, TIP_GAP)
  pin(tip, point, x, y)
  return side
end

--- The body rule on a shown tooltip. `group`: a frame, a list of frames (main first), `{ main = f,
--- panels = {...} }`, a function answering one, or nil (`GroupOf(element)`). `opts`: `prefer`
--- ("right" | "left"), `comparisons` (false skips SetAnchorType), `rect`. Answers "right", "left",
--- or the fallback's "above" / "below"; nil with nothing placed when the geometry cannot be read.
function lib.PlaceBeside(tip, element, group, opts)
  if type(tip) ~= "table" then return nil end
  local sw, sh = screenSize()
  local tw, th = tipSize(tip)
  local _, _, _, et = rectOf(element, opts)
  if not (sw and tw and et) then remember(tip, "PlaceBeside", element, group, opts); return nil end
  local frames, main = normalizeGroup(group, element)
  local gl, gr
  if frames then gl, gr = spanOf(frames, opts) end
  local side, point, x, y
  if gl then
    local prefer = preferredSide(main, hostIn(frames, element) or main, opts)
    side, point, x, y = lib.__solveBeside(gl, gr, et, tw, th, sw, sh, TIP_GAP, prefer)
  end
  if not side then
    local result = lib.PlaceAttached(tip, element, opts)
    remember(tip, "PlaceBeside", element, group, opts)
    return result
  end
  remember(tip, "PlaceBeside", element, group, opts)
  if not (opts and opts.comparisons == false) and type(tip.SetAnchorType) == "function" then
    tip:SetAnchorType(side == "right" and "ANCHOR_RIGHT" or "ANCHOR_LEFT", 0, 0)
  end
  pin(tip, point, x, y)
  return side
end

--- The launcher rule: `tip`'s point on `button`, TIP_GAP off it, toward the screen's center.
--- Answers the tooltip's point ("TOPRIGHT", "BOTTOM", ...), or nil with nothing placed when the
--- geometry cannot be read.
function lib.PlaceLauncher(tip, button, opts)
  if type(tip) ~= "table" then return nil end
  remember(tip, "PlaceLauncher", button, opts)
  local sw, sh = screenSize()
  local bl, bb, br, bt = rectOf(button, opts)
  if not (sw and bl) then return nil end
  local point, rel, dx, dy = lib.__solveLauncher(bl, bb, br, bt, sw, sh, TIP_GAP)
  local s = scaleOf(tip)
  tip:ClearAllPoints()
  tip:SetPoint(point, button, rel, dx / s, dy / s)
  return point
end

--- Run `tip`'s last placement again, for a tooltip that grew after it was placed (item data
--- arriving after Show). Answers what that placer answers, or nil when nothing was placed yet.
function lib.Replace(tip)
  local last = type(tip) == "table" and rawget(tip, "__ka0sTip")
  if type(last) ~= "table" or not lib[last.kind] then return nil end
  return lib[last.kind](tip, last.a, last.b, last.c, last.d)
end

-- -- the wrappers (minor 2, LK-124A) -------------------------------------------------------------

--- True when `tip` says it is forbidden (a plain `true`; anything else, a mock's or a missing
--- method, is not).
local function forbidden(tip)
  local fn = tip.IsForbidden
  return type(fn) == "function" and fn(tip) == true
end

--- Whether `owner` owns `tip`: GetOwner() by identity, else IsOwned(owner) == true, else false.
local function owns(tip, owner)
  if owner == nil then return false end
  local get = tip.GetOwner
  if type(get) == "function" then return rawequal(get(tip), owner) end
  local is = tip.IsOwned
  return type(is) == "function" and is(tip, owner) == true
end

--- The attach-above fallback every addon wrapper wrote: BOTTOM on `el`'s TOP, TIP_GAP up.
local function attachAbove(tip, el)
  if type(el) ~= "table" or type(tip.ClearAllPoints) ~= "function" or type(tip.SetPoint) ~= "function" then
    return nil
  end
  tip:ClearAllPoints()
  tip:SetPoint("BOTTOM", el, "TOP", 0, TIP_GAP)
  return "attached"
end

--- Place a shown `tip` for `el` by its kind, never leaving it unplaced: `kind` nil or "body"
--- (PlaceBeside beside `group`, else PlaceAttached), "chrome" (PlaceAttached), "launcher"
--- (PlaceLauncher), or a function called as kind(tip, el); an unknown string is a body. What places
--- nothing falls back to BOTTOM on `el`'s TOP + TIP_GAP, a relative point. `opts` goes to the placer.
--- Remembered as one call, so Replace runs the whole chain again.
--- @return string|nil  the placer's side or point, "attached" for the fallback, nil for a non-table tip
function lib.PlaceOr(tip, el, kind, group, opts)
  if type(tip) ~= "table" then return nil end
  local side
  if type(kind) == "function" then
    side = kind(tip, el)
  elseif kind == "chrome" then
    side = lib.PlaceAttached(tip, el, opts)
  elseif kind == "launcher" then
    side = lib.PlaceLauncher(tip, el, opts)
  else
    side = lib.PlaceBeside(tip, el, group, opts) or lib.PlaceAttached(tip, el, opts)
  end
  remember(tip, "PlaceOr", el, kind, group, opts)
  if side then return side end
  return attachAbove(tip, el)
end

-- What FollowGrowth follows, kept across a minor upgrade: tooltip -> element (weak both ways, so
-- neither keeps the other alive), the tooltips already hooked, and the ones owed the next-frame pass.
lib.__follow = lib.__follow or setmetatable({}, { __mode = "kv" })
lib.__followHooked = lib.__followHooked or setmetatable({}, { __mode = "k" })
lib.__followDue = lib.__followDue or setmetatable({}, { __mode = "k" })
local busy = setmetatable({}, { __mode = "k" })   -- a tooltip being re-placed (no re-entry)

--- Re-place `tip` for the element it follows, or stop following when that element no longer owns
--- the shown tooltip. Answers what Replace answered, or nil.
function lib.__regrow(tip)
  local el = lib.__follow[tip]
  if el == nil or busy[tip] then return nil end
  local shown = tip.IsShown
  if forbidden(tip) or (type(shown) == "function" and not shown(tip)) or not owns(tip, el) then
    lib.__follow[tip] = nil
    return nil
  end
  busy[tip] = true
  local ok, result = pcall(lib.Replace, tip)
  busy[tip] = nil
  if not ok then error(result, 0) end
  return result
end

function lib.__unfollow(tip) lib.__follow[tip] = nil end

-- The hooks and the timer callback: one function each, for every tooltip, dispatching through lib.
local function onSizeChanged(tip) lib.__regrow(tip) end
local function onHide(tip) lib.__unfollow(tip) end
local armed = false
local function nextFrame()
  armed = false
  local due = lib.__followDue
  for tip in pairs(due) do
    due[tip] = nil
    lib.__regrow(tip)
  end
end

--- Keep `tip` placed for `el` as it grows: Replace on each OnSizeChanged while `el` owns the shown
--- tooltip, and once on the next frame. `el` nil stops following. Hooks a tooltip once, ever.
--- @return boolean  true when `tip` now follows `el`
function lib.FollowGrowth(tip, el)
  if type(tip) ~= "table" then return false end
  if el == nil then lib.__follow[tip] = nil; return false end
  if forbidden(tip) then return false end
  if not lib.__followHooked[tip] then
    if type(tip.HookScript) ~= "function" then return false end
    lib.__followHooked[tip] = true
    tip:HookScript("OnSizeChanged", onSizeChanged)
    tip:HookScript("OnHide", onHide)
  end
  lib.__follow[tip] = el
  local timer = C_Timer
  if type(timer) == "table" and type(timer.After) == "function" then
    lib.__followDue[tip] = true
    if not armed then armed = true; timer.After(0, nextFrame) end
  end
  return true
end

--- Hide `tip` (GameTooltip when nil) only while `owner` still owns it.
--- @return boolean  true when it was hidden
function lib.HideFor(tip, owner)
  tip = tip or GameTooltip
  if type(tip) ~= "table" or type(tip.Hide) ~= "function" or forbidden(tip) then return false end
  if not owns(tip, owner) then return false end
  tip:Hide()
  return true
end

--- `owner`'s skin token `token` as r, g, b through Core's facade, or nothing.
local function tokenRGB(owner, token)
  if owner == nil then return nil end
  local core = LibStub and LibStub("LibKa0s-Core-1.0", true)
  local S = core and type(core.__SkinFacade) == "function" and core.__SkinFacade(owner)
  local c = S and type(S.Token) == "function" and S.Token(token)
  if type(c) ~= "table" then return nil end
  return c[1], c[2], c[3]
end

--- A line's color: its own `{ r, g, b }`, else its token's (or `fallback`'s) through the skin.
local function lineRGB(color, token, skin, fallback)
  if type(color) == "table" then return color[1], color[2], color[3] end
  return tokenRGB(skin, type(token) == "string" and token or fallback)
end

local function addLine(tip, line, skin)
  if type(line) == "string" then
    local r, g, b = tokenRGB(skin, "gtip.body")
    tip:AddLine(line, r, g, b, true)
    return
  end
  if type(line) ~= "table" then return end
  local left, right = line[1] or line.left, line[2] or line.right
  local lr, lg, lb = lineRGB(line.color, line.token, skin, "gtip.body")
  if right ~= nil and type(tip.AddDoubleLine) == "function" then
    local rr, rg, rb = lineRGB(line.rightColor, line.rightToken, skin, "gtip.value")
    tip:AddDoubleLine(tostring(left or ""), tostring(right), lr, lg, lb, rr, rg, rb)
  elseif left ~= nil then
    tip:AddLine(tostring(left), lr, lg, lb, line.wrap ~= false)
  end
end

-- The title line, in `gtip.title`: SetText where the tooltip has it, else a first AddLine.
local function addTitle(tip, title, skin)
  local r, g, b = tokenRGB(skin, "gtip.title")
  if type(tip.SetText) == "function" then tip:SetText(tostring(title), r, g, b, 1, true)
  else tip:AddLine(tostring(title), r, g, b, true) end
end

-- The tooltip ShowLines may fill: opts.tip or GameTooltip, a table with AddLine, never forbidden.
local function linesTip(opts)
  local tip = opts.tip or GameTooltip
  if type(tip) ~= "table" or type(tip.AddLine) ~= "function" or forbidden(tip) then return nil end
  return tip
end

local NO_OPTS = {}

--- Show `title` and `lines` for `el` and place them by `kind` (PlaceOr). `lines`: a list whose
--- entries are a string (wrapped, `gtip.body`) or `{ left, right, color, token, rightColor,
--- rightToken, wrap }` (a pair through AddDoubleLine, left `gtip.body`, right `gtip.value`; a lone
--- left through AddLine). `opts`: `tip` (default GameTooltip), `owner` (the owning frame, Own's),
--- `skin` (a registered skin owner whose `gtip.*` colors the lines), `group` and `place` (PlaceOr's
--- group and opts), `follow` (FollowGrowth after placing, by `owner` when given, else `el`).
--- @return string|nil  what PlaceOr answered, or nil with nothing shown (no title and no line)
function lib.ShowLines(el, title, lines, kind, opts)
  if type(opts) ~= "table" then opts = NO_OPTS end
  local tip = linesTip(opts)
  if not tip then return nil end
  if type(lines) ~= "table" then lines = nil end
  local hasTitle = title ~= nil and title ~= ""
  if not hasTitle and not (lines and lines[1] ~= nil) then return nil end
  local skin = opts.skin
  lib.Own(tip, el, opts)
  if hasTitle then addTitle(tip, title, skin) end
  for i = 1, lines and #lines or 0 do addLine(tip, lines[i], skin) end
  if type(tip.Show) == "function" then tip:Show() end
  local side = lib.PlaceOr(tip, el, kind, opts.group, opts.place)
  -- follow by the frame that owns the tooltip (opts.owner when given): __regrow checks ownership,
  -- and Replace re-runs the remembered PlaceOr(el, ...) whatever is followed
  if opts.follow then lib.FollowGrowth(tip, opts.owner or el) end
  return side
end

-- -- the title-bar tooltip (SR-L2) ---------------------------------------------------------------

--- The close's words, keyed for a host override (rawget, as every library string).
lib.CLOSE_STRINGS = { CLOSE_TIP = "Close" }

-- An owner's own words for its close (SetCloseTip). Kept across a minor upgrade, as the groups are.
lib.__closeTips = lib.__closeTips or {}

--- Record `words` as what `owner`'s close controls say (a translation): every close built with that
--- owner reads it on each hover, so one call reaches the ones already built. nil or "" clears it.
--- @return boolean  whether it was recorded or cleared (a non-empty owner string)
function lib.SetCloseTip(owner, words)
  if type(owner) ~= "string" or owner == "" then return false end
  lib.__closeTips[owner] = type(words) == "string" and words ~= "" and words or nil
  return true
end

--- What `owner`'s close says: its own words (SetCloseTip), else CLOSE_STRINGS.CLOSE_TIP.
function lib.CloseTip(owner)
  local v = type(owner) == "string" and rawget(lib.__closeTips, owner)
  if type(v) == "string" then return v end
  return lib.CLOSE_STRINGS.CLOSE_TIP
end

local function titleWords(b)
  local w = rawget(b, "__titleTip")
  if type(w) == "function" then w = w(b) end
  return type(w) == "string" and w ~= "" and w or nil
end

--- `owner`'s `gtip.title`, through Core's facade (a registered skin owner only), or nil.
local function titleColor(owner)
  local core = LibStub and LibStub("LibKa0s-Core-1.0", true)
  local S = core and type(core.__SkinFacade) == "function" and core.__SkinFacade(owner)
  local c = S and type(S.Token) == "function" and S.Token("gtip.title")
  return type(c) == "table" and c or nil
end

local function showTitle(b)
  local tip, words = GameTooltip, titleWords(b)
  if not (words and tip and tip.SetOwner) then return end
  tip:SetOwner(b, "ANCHOR_NONE")
  local c = titleColor(rawget(b, "__titleTipOwner"))
  if c then tip:SetText(words, c[1], c[2], c[3], 1, true) else tip:SetText(words, nil, nil, nil, nil, true) end
  tip:Show()
  if lib.PlaceAttached(tip, b) then return end
  tip:ClearAllPoints()
  tip:SetPoint("BOTTOM", b, "TOP", 0, TIP_GAP)
end

local function hideTitle(b)
  local tip = GameTooltip
  if not (tip and tip.Hide) then return end
  if type(tip.IsOwned) == "function" and not tip:IsOwned(b) then return end
  tip:Hide()
end

--- Give title-bar control `btn` its tooltip: `words`, a string or a function(btn) read on each
--- hover, in `owner`'s `gtip.title` (a registered skin owner; else the tooltip's own color), above
--- the control (PlaceAttached; unreadable geometry, above by a relative point). Hooked
--- (HookScript), so the control's own hover pair keeps running; a second call replaces only the
--- words and the owner. For a control a window builds outside Widgets' HeaderButton, whose marks
--- show their own `tip` the same way.
--- @return table|nil  `btn`, or nil where it is not a frame that takes scripts
function lib.AttachTitleTip(btn, words, owner)
  if type(btn) ~= "table" or type(btn.HookScript) ~= "function" then return nil end
  local hooked = rawget(btn, "__titleTip") ~= nil
  rawset(btn, "__titleTip", words or false)
  rawset(btn, "__titleTipOwner", owner)
  if hooked then return btn end
  btn:HookScript("OnEnter", showTitle)
  btn:HookScript("OnLeave", hideTitle)
  return btn
end
