-- LibKa0s-Widgets-1.0 — the tool window scale: one player setting for the windows this library draws
-- for an addon, the debug console, copy, export, simulator, performance, icon and skin picker windows
-- (LibKa0s#167; LK-167 of Ka0sAddonsCommonTasks docs/2026-12-28-ISSUE_BATCH).
--
-- ── WHAT IT IS ───────────────────────────────────────────────────────────────────────────────
--
--   THE SETTING  `toolScale`, a fourth key on the table (or function) the host already hands
--                `lib.RegisterFade(owner, source)` for its fades, written by the row
--                `LibKa0s-Options-1.0`'s FadeRows adds under `toolScale = true`. Read at every call,
--                so a profile switch needs nothing: each window applies it again on its next show.
--   OPT-IN       With no `toolScale`, no factor and no scale applied before, SetScale is never called.
--                A host that scales its own windows and took nothing new keeps them as they are.
--   THE CENTER   A window grows around its own center: its point becomes CENTER on UIParent's
--                BOTTOMLEFT, in its new units. A window with no readable center (not laid out yet)
--                changes scale and keeps its points, so a caller that places its window does so AFTER
--                the apply, with each offset it means in screen units divided by the answered scale.
--   THE FACTOR   An optional function whose number multiplies the setting: the export dialog's, for a
--                host whose own Master scale reaches it. It is kept with the window and read again on
--                each refresh.
--   A LIVE       `lib.RefreshToolScale(owner)`, which the row's onChange calls, applies to every
--   CHANGE       window built for that owner, shown or not. A frame that carries `__onToolScale(frame,
--                scale)` hears it after its scale moved there: the sim panel keeps a dragged point
--                that way.
--
-- A file of its own because of `layout-§1`, and paired on the shell as every Widgets file is. A
-- payload without it loads whole, and every window opens at scale 1 as it did.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end

local TOOL_SCALE_MINOR = 1
if lib.__toolScaleMinor and lib.__toolScaleMinor >= TOOL_SCALE_MINOR
  and lib.__toolScaleShellMinor == lib.MINOR then return end
lib.__toolScaleMinor      = TOOL_SCALE_MINOR
lib.__toolScaleShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsToolScale = TOOL_SCALE_MINOR

--- The row's range, step and default. Read-only: a host's own row reads them rather than copying.
lib.TOOL_SCALE = { MIN = 0.5, MAX = 2, STEP = 0.05, DEFAULT = 1 }

-- GetScale answers a 32-bit float, so SetScale(1.2) reads back as 1.2000000477. Two scales this close
-- are the same one; the smallest step a player can take is 500 times it.
local SAME_SCALE = 1e-4

-- frame -> { owner, factor }: every window the scale was applied to, shared by every copy of this
-- file in the client, so an upgrade keeps them.
lib.__toolWindows = lib.__toolWindows or setmetatable({}, { __mode = "k" })

--- `v` as a plain number, else nil (a secret, NaN, an infinity, a non-number).
local function number(v)
  if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
  if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
  return v
end

--- `fn()` under pcall; a raise goes to the client's handler and answers nil.
local function call(fn)
  local ok, a = pcall(fn)
  if ok then return a end
  if type(geterrorhandler) == "function" then geterrorhandler()(a) end
  return nil
end

--- `owner`'s tool window scale, from its RegisterFade source, clamped to TOOL_SCALE's range; 1 with
--- no source, no key or a value that is not a plain number.
--- @return number
function lib.ToolScale(owner)
  local src = type(owner) == "string" and (lib.__fadeOwners or {})[owner] or nil
  if type(src) == "function" then src = call(src) end
  local v = type(src) == "table" and number(src.toolScale) or nil
  if v == nil then return lib.TOOL_SCALE.DEFAULT end
  return math.min(lib.TOOL_SCALE.MAX, math.max(lib.TOOL_SCALE.MIN, v))
end

--- The factor's number, or 1 for none, a raise, or an answer that is not a plain number above 0.
local function factorOf(factor)
  local v = type(factor) == "function" and number(call(factor)) or nil
  return v and v > 0 and v or 1
end

--- `frame` at `want`, around its own center. Answers whether the scale moved. At 1 with no factor, a
--- frame this file never scaled is left alone: whatever scale it has is its host's.
local function rescale(frame, want, factor)
  if want == 1 and factor == nil and rawget(frame, "__toolScale") == nil then return false end
  local was = type(frame.GetScale) == "function" and number(frame:GetScale()) or nil
  was = was or rawget(frame, "__toolScale") or 1
  if math.abs(was - want) < SAME_SCALE or type(frame.SetScale) ~= "function" then return false end
  local cx, cy
  if type(frame.GetCenter) == "function" then cx, cy = frame:GetCenter() end
  cx, cy = number(cx), number(cy)
  frame:SetScale(want)
  frame.__toolScale = want
  if cx and cy then
    -- The center in the frame's own units, before and after: the parent's scale cancels out.
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx * was / want, cy * was / want)
  end
  return true
end

--- Give `frame` its owner's tool window scale, times `factor`'s number when there is one, and keep it
--- for RefreshToolScale. Call it on every show, before placing the window.
--- @param frame table        the window
--- @param owner string|nil   the host's folder name, as RegisterFade's
--- @param factor function|nil  fn() -> number, a scale of the host's own
--- @return number  the scale the window has
function lib.ApplyToolScale(frame, owner, factor)
  local want = lib.ToolScale(owner) * factorOf(factor)
  if type(frame) ~= "table" then return want end
  lib.__toolWindows[frame] = { owner = owner, factor = factor }
  rescale(frame, want, factor)
  return want
end

--- Apply `owner`'s scale to every window built for it: after a write to `toolScale`, or to whatever
--- a factor reads.
--- @return number  how many windows it has
function lib.RefreshToolScale(owner)
  if type(owner) ~= "string" then return 0 end
  local list = {}
  for frame, rec in pairs(lib.__toolWindows) do
    if rec.owner == owner then list[#list + 1] = frame end
  end
  for _, frame in ipairs(list) do
    local factor = lib.__toolWindows[frame].factor
    local want = lib.ToolScale(owner) * factorOf(factor)
    if rescale(frame, want, factor) then
      local heard = rawget(frame, "__onToolScale")
      if type(heard) == "function" then heard(frame, want) end
    end
  end
  return #list
end
