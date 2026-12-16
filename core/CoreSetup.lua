local addonName, NS = ...

-- LibKa0s-Core-1.0 seam: the secret-safe stringifier and the shared cyan-[LH] chat printer.
--
-- These two were this addon's own until now (core/Util.lua), and they were already the reference
-- implementation — the same `table.concat` probe and the same "<secret>" sentinel the library
-- ships. Adopting Core is therefore a pure refactor at the seam: every rendered byte is unchanged,
-- and what is gained is that one implementation now serves the whole collection.
--
-- The WINDOW CHROME half of Core is no longer a different design. As of Core minor 3 (LibKa0s
-- v1.3.0) `Core.SKIN` IS this addon's treatment — the flat 1px black edge, the 1px gray inner
-- highlight, the gold title and the gray divider — because the Ka0s WoW Addon Standard adopted
-- it normatively (standalone-windows) after five debug consoles side by side split into two
-- looks. `modules/Browser.lua`'s B:ApplySkin therefore DELEGATES to Core's rather than agreeing
-- with it by value — agreement by value is a copy, and a copy drifts a hex digit at a time — and
-- stays the addon's own re-skin seam for its own windows, published here as NS.ApplySkin so the
-- degraded branch owes the caller the same name (standalone-windows).
--
-- `Core.MakeCloseButton` USED TO BE DECLINED HERE, and closed issues #19 (LIBKA0S-02), #25
-- (LIBKA0S-18) and #26 (LIBKA0S-19) recorded why: the History browser closed with a 24x24
-- class-colored glyph and Core's was an 18x18 multiplication sign, so wearing Core's would have
-- traded a deliberate look for a thinner one. That reasoning expired with LibKa0s v1.10: Core's
-- close now draws this collection's own `close` mark out of LibKa0s-Media-1.0 when it is told
-- which addon folder is asking, and the multiplication sign is what a DEGRADED install gets. The
-- decline would now mean shipping, on purpose, the exact glyph that is the collection's
-- regression signature for a dropped folder name.
--
-- `Core.MakeResizable` is the History browser's corner grip (#33), adopted once Core minor 10
-- (LibKa0s#41) could say "not now"; `onResizeStop` saves the size once per release rather than on
-- every size step. Since Core minor 22 (R8B-GRIP, the owner's ruling of 2026-12-16) the window's
-- lock reaches it as `isLocked`: a locked grip is hidden and its press refused, and every lock
-- reaction calls NS.SyncResizeGrips. Published as NS.MakeResizable and NS.SyncResizeGrips on both
-- paths; the degraded grip is the one the browser drew itself, taught the same lock.
--
-- ── LOAD ORDER (all four constraints bind; see docs/module-map.md) ──────────────────────────────
--   AFTER  core/Namespace.lua   — NS.PREFIX is the tag, passed verbatim as a plain string.
--   AFTER  core/Util.lua        — that file publishes NS.Util, which this one writes `print` onto.
--   BEFORE core/LootHistory.lua — its AceConsole reclaim reads NS.Util.print back over NS.Print
--                                 (architecture-§2). Publishing to BOTH keys is what makes that
--                                 reclaim restore the library printer rather than undo this seam.
--   BEFORE every file taking the printer as a load-time upvalue — modules/Browser.lua,
--                                 settings/Schema.lua, settings/Slash.lua, settings/Panel.lua each
--                                 do `local print = NS.Print` at file scope, so a later seam would
--                                 leave them holding the old function while appearing to work.

local lib = LibStub and LibStub("LibKa0s-Core-1.0", true)

-- The shared cause clause, defined here because core/CoreSetup.lua is the first of the LibKa0s
-- seams the TOC loads and every later seam appends its own consequence to it. Set OUTSIDE the
-- `if not lib` branch on purpose: the other seams read it on BOTH paths, so a degraded install and
-- a healthy one give the same explanation of WHY and differ only in WHAT is unavailable.
NS.LIBKA0S_MISSING = "The LibKa0s library is missing from this installation of Ka0s Loot History " ..
  "(expected in libs/LibKa0s)"

-- The pre-library close control, kept here for the same reason the pre-library window edge below
-- is: a host copy on the path where the library IS present is the copy that drifts. This one runs
-- only when the library is absent, and it is byte-for-byte the button modules/Browser.lua built
-- before the seam existed -- a 24x24 multiplication sign, gray at rest, the player's class color
-- on hover -- so a degraded install's windows still close the way they always did. The rest gray is
-- the skin's `btn.icon` (Ka0s Default .85, the value it drew), read through NS.SkinColor at build
-- and hover time: core/SkinSetup.lua loads below this file, and every window is built after both.
-- On a degraded install that is the host copy of Ka0s Default (NS.SKIN_FALLBACK).
local function fallbackCloseButton(parent, onClick)
  if type(CreateFrame) ~= "function" then return nil end
  local close = CreateFrame("Button", nil, parent)
  close:SetSize(24, 24)
  local x = close:CreateFontString(nil, "OVERLAY")
  x:SetFont(STANDARD_TEXT_FONT, 24, "")
  x:SetPoint("CENTER", close, "CENTER", 0, 2)  -- the x sits low in its font box; nudge up
  x:SetText("\195\151")  -- multiplication sign (thin, ElvUI-like)
  x:SetTextColor(NS.SkinColor("btn.icon"))
  local _, class = UnitClass("player")
  local cc = (class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]) or { r = 1, g = 0.82, b = 0 }
  close:SetScript("OnEnter", function() x:SetTextColor(cc.r, cc.g, cc.b) end)
  close:SetScript("OnLeave", function() x:SetTextColor(NS.SkinColor("btn.icon")) end)
  close:SetScript("OnClick", onClick)
  return close
end

-- The pre-library resize grip, for the same reason as the close control above. It is the grip
-- modules/Browser.lua built before the seam existed, moved: a 16x16 button two pixels inside the
-- bottom-right corner, the client's chat size-grabber art (the art Core.MakeResizable draws too),
-- StartSizing on any button. It honors the subset of Core.MakeResizable's opts this addon passes --
-- minWidth / minHeight (default: the current size), isLocked (Core 22: hidden while locked, read at
-- build, on the frame's OnShow and at Sync; every press refused while locked), canResize (asked at
-- every mouse-down) and onResizeStop (once per release that ends a sizing it started) -- so a
-- degraded install keeps the floor, the lock and the save. Each lock-aware grip is kept (weak keys)
-- for the degraded NS.SyncResizeGrips. No fold exists without the library, so no `__folded` read.
local fallbackLockGrips = setmetatable({}, { __mode = "k" })

local function fallbackGripLocked(grip)
  local fn = rawget(grip, "__isLocked")
  return (fn ~= nil and fn(rawget(grip, "__sized"))) and true or false
end

local function fallbackSyncGrip(grip)
  if rawget(grip, "__isLocked") == nil then return end
  grip:SetShown(not fallbackGripLocked(grip))
end

local function fallbackMakeResizable(frame, opts)
  if type(CreateFrame) ~= "function" then return nil end
  if type(frame) ~= "table" or type(frame.SetResizable) ~= "function"
      or type(frame.StartSizing) ~= "function" then
    return nil
  end
  opts = type(opts) == "table" and opts or {}
  local minW, minH = opts.minWidth or frame:GetWidth(), opts.minHeight or frame:GetHeight()
  frame:SetResizable(true)
  if frame.SetResizeBounds then
    frame:SetResizeBounds(minW, minH)
  elseif frame.SetMinResize then
    frame:SetMinResize(minW, minH)
  end
  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -2, 2)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  local isLocked = type(opts.isLocked) == "function" and opts.isLocked or nil
  grip.__sized, grip.Sync, grip.IsLocked = frame, fallbackSyncGrip, fallbackGripLocked
  local sizing = false
  grip:SetScript("OnMouseDown", function()
    if isLocked and isLocked(frame) then return end
    if type(opts.canResize) == "function" and not opts.canResize(frame) then return end
    sizing = true
    frame:StartSizing("BOTTOMRIGHT")
  end)
  grip:SetScript("OnMouseUp", function()
    if not sizing then return end
    sizing = false
    frame:StopMovingOrSizing()
    if type(opts.onResizeStop) == "function" then
      opts.onResizeStop(frame:GetWidth(), frame:GetHeight())
    end
  end)
  frame.resizeGrip = grip
  if isLocked then
    grip.__isLocked = isLocked
    fallbackLockGrips[grip] = true
    if type(frame.HookScript) == "function" then
      frame:HookScript("OnShow", function() fallbackSyncGrip(grip) end)
    end
    fallbackSyncGrip(grip)
  end
  return grip
end

--- The degraded Core.SyncResizeGrips: re-read every lock-aware fallback grip.
local function fallbackSyncResizeGrips()
  for grip in pairs(fallbackLockGrips) do fallbackSyncGrip(grip) end
end

-- The addon-owned list of event names this client refused (events-frames-taint-§1). Core's
-- SafeRegister family appends a refused name to it once and keeps no state of its own, so the list
-- lives here, on NS, where `/lh debug events` reads it. Declared OUTSIDE the branch: every
-- registration site passes it on both paths, and a degraded install refuses names just the same.
NS.RejectedEvents = {}

-- One [Init] debug line per name, the first time it lands on the list: every name appended past
-- `before`, the list's length from before the attempt. A disable/enable cycle that meets the same
-- refusal again appends nothing and so says nothing new. A refused name is client STATE, and the
-- registrations run at load with the session-only flag off, so the line goes through the console's
-- at-enable queue (DebugLogGates 1): held until logging is turned on, written at once when it is
-- already on. NS.DebugAtEnable is read at call time, because core/DebugLogSetup.lua loads after
-- this file.
local function lengthOf(rejected)
  return type(rejected) == "table" and #rejected or 0
end
local function noteRefusals(rejected, before)
  if not NS.DebugAtEnable then return end
  for i = before + 1, lengthOf(rejected) do
    NS.DebugAtEnable("Init", "event %s refused by this client; skipped, the rest still register",
      tostring(rejected[i]))
  end
end

if not lib then
  -- A missing vendored library must degrade, not error at load: recording loot does not need a
  -- shared printer. The stub therefore has to answer EVERY member the live half publishes — the
  -- set tests/test_surface_parity.lua derives from this file — because a partial stub fails later
  -- and further from the cause than a Lua error at load would.
  local function safeToString(v)
    if v == nil then return "nil" end
    if type(v) == "boolean" then return tostring(v) end
    if (pcall(function() return table.concat({ v }) end)) then return tostring(v) end
    return "<secret>"
  end

  -- Announced ONCE, on the first line the addon prints, rather than at load: a notice emitted
  -- during ADDON_LOADED lands before the chat frame is showing anything a user reads.
  local announced = false
  local function emit(line)
    if not announced then
      announced = true
      if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(NS.PREFIX .. " " .. NS.LIBKA0S_MISSING ..
          "; running on reduced built-in fallbacks.")
      end
    end
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(line) end
  end

  NS.IsConcatSafe = function(v) return (pcall(function() return table.concat({ v }) end)) end
  NS.SafeToString = safeToString
  NS.Print = function(...)
    local parts = { NS.PREFIX }
    for i = 1, select("#", ...) do parts[i + 1] = safeToString((select(i, ...))) end
    emit(table.concat(parts, " "))
  end
  -- pcall'd, mirroring Core minor 8's printer.Format (LK-10): safeToString answers a STRING, so a
  -- secret reaching a numeric slot hands "<secret>" to %d and string.format raises on it. On
  -- failure the line still lands -- the format verbatim, then the stringified arguments.
  NS.Format = function(fmt, ...)
    local n = select("#", ...)
    if n == 0 then return NS.Print(fmt) end
    local safeFmt = safeToString(fmt)
    local parts = {}
    for i = 1, n do parts[i] = safeToString((select(i, ...))) end
    local ok, out = pcall(string.format, safeFmt, unpack(parts))
    NS.Print(ok and out or (safeFmt .. " " .. table.concat(parts, " ")))
  end

  -- Core minor 8's SafeRegister family in one rung each (LK-11): a plain pcall of the registration,
  -- with no C_EventUtils front gate, and a refused name appended once to the caller's list.
  local function appendOnce(rejected, event)
    if type(rejected) ~= "table" then return end
    for i = 1, #rejected do
      if rejected[i] == event then return end
    end
    rejected[#rejected + 1] = event
  end
  local function register(method, target, event, rejected, ...)
    if pcall(method, target, event, ...) then return true end
    local before = lengthOf(rejected)
    appendOnce(rejected, event)
    noteRefusals(rejected, before)
    return false
  end
  NS.SafeRegisterEvent = function(target, event, handler, rejected)
    return register(target.RegisterEvent, target, event, rejected, handler)
  end
  NS.SafeRegisterUnitEvent = function(frame, event, rejected, ...)
    return register(frame.RegisterUnitEvent, frame, event, rejected, ...)
  end
  NS.SafeRegisterEvents = function(target, events, handler, rejected)
    local n = 0
    for _, event in ipairs(type(events) == "table" and events or {}) do
      if register(target.RegisterEvent, target, event, rejected, handler) then n = n + 1 end
    end
    return n
  end
  -- The pre-library window edge, kept in THIS branch rather than in modules/Browser.lua. The live
  -- definition is Core.SKIN applied by Core.ApplySkin, and a host copy on the path where the
  -- library IS present is exactly the copy that drifts (standalone-windows). This one runs only
  -- when the library is absent, and it is byte-for-byte the skin modules/Browser.lua applied
  -- before the seam existed, so a degraded install's windows look like a working one's.
  --
  -- Its values are the skin's Ka0s Default tokens, read from core/SkinSetup.lua's host copy
  -- (NS.SKIN_FALLBACK, which tests/test_surface_parity.lua holds to the library's values) at CALL
  -- time: that file loads after this one, and every window is built long after both. Each call
  -- keeps the arity it always had: four components for the backdrop, the edge and the inner rule,
  -- three for the title.
  local WHITE = "Interface\\Buttons\\WHITE8X8"
  local function tok(name)
    local c = NS.SKIN_FALLBACK[name]
    return c[1], c[2], c[3], c[4] or 1
  end
  function NS.ApplySkin(f)
    if not (f and f.SetBackdrop) then return end
    f:SetBackdrop({
      bgFile = WHITE, edgeFile = WHITE, edgeSize = 1,
      insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    f:SetBackdropColor(tok("win.bg"))
    f:SetBackdropBorderColor(tok("win.border"))
    if type(f.innerBorder) ~= "table" and type(CreateFrame) == "function" then
      local inner = CreateFrame("Frame", nil, f, "BackdropTemplate")
      inner:SetPoint("TOPLEFT", 1, -1)
      inner:SetPoint("BOTTOMRIGHT", -1, 1)
      inner:SetBackdrop({ edgeFile = WHITE, edgeSize = 1 })
      f.innerBorder = inner
    end
    if type(f.innerBorder) == "table" then
      f.innerBorder:SetBackdropBorderColor(tok("win.inner"))
    end
    if f.title then
      local r, g, b = tok("title.text")
      f.title:SetTextColor(r, g, b)
    end
    -- No line under a window's title (R4-SEP): hidden, never tinted, as Core.ApplySkin does.
    local d = f.divider
    if type(d) == "table" and type(d.Hide) == "function" then d:Hide() end
  end

  NS.MakeCloseButton = fallbackCloseButton
  NS.MakeResizable = fallbackMakeResizable
  NS.SyncResizeGrips = fallbackSyncResizeGrips

  NS.Util = NS.Util or {}
  NS.Util.print = NS.Print
  return
end

-- ── the live seam ──────────────────────────────────────────────────────────────────────────────

-- The shared Ka0s window edge (standalone-windows). modules/Browser.lua's B:ApplySkin — the seam
-- every window in this addon reaches the edge through (the History browser, both export copy
-- windows and the debug console) — delegates here rather than restating Core.SKIN's values, so a
-- re-skin lands on all of them at once. Published as a flat NS member for the same reason
-- NS.SafeToString is: the fallback branch above owes the caller the same name.
NS.ApplySkin = lib.ApplySkin

-- WRAPPED, TO SAY WHO IS ASKING, and the third argument is the whole point of this function.
-- lib.MakeCloseButton draws the catalog's `close` mark when it is told which addon FOLDER to build
-- a texture path from, and it cannot work that out for itself: LibKa0s is vendored, so there is no
-- one path to it and a copy cannot know which folder it was copied into. `addonName` is that
-- answer and this file has it as its first vararg.
--
-- A TWO-ARGUMENT PASSTHROUGH ONTO A THREE-ARGUMENT FUNCTION IS THE BUG (anti-patterns #64): it
-- runs, it returns a button, every suite stays green, and the button draws a multiplication sign
-- forever. tests/test_libka0s.lua asserts the third argument specifically for that reason.
--
-- One wrapper, so every close control this addon builds gets the same mark: the History window
-- title bar, the export modal and the export copy window all reach it through
-- modules/Browser.lua's B:MakeCloseButton, which delegates here.
NS.MakeCloseButton = function(parent, onClick)
  return lib.MakeCloseButton(parent, onClick, addonName)
end

-- The History browser's corner grip (#33). Lib-level and stateless, so published by reference: the
-- save on release (opts.onResizeStop) is Core minor 10's (LibKa0s#41) and the lock (opts.isLocked,
-- the grip hidden and its press refused while locked) Core minor 22's; modules/Browser.lua and
-- modules/FarmDetails.lua pass both. Never the save as opts.onResize, which also runs on every
-- OnSizeChanged.
NS.MakeResizable = lib.MakeResizable

--- Re-read this addon's lock-aware grips (R8B-GRIP): every lock reaction calls it -- History's and
--- the farm's lock rows (both onChange, so the header marks, the slash verbs, Lock frame and the
--- launcher's Locked entry), and the profile adopt path (a switch, copy or reset). Feature-detected:
--- an older Core winning LibStub has no SyncResizeGrips, and its grips carry no lock to re-read.
NS.SyncResizeGrips = function()
  if type(lib.SyncResizeGrips) == "function" then lib.SyncResizeGrips(addonName) end
end

-- Lib-level and stateless, so they are published by reference rather than wrapped. Identical in
-- behavior to the implementations they replace, down to the sentinel: `lib.SECRET` is "<secret>",
-- which is the string docs/common-tasks.md and ~6 test cases already name.
NS.IsConcatSafe = lib.IsConcatSafe
NS.SafeToString = lib.SafeToString

-- Core minor 8's per-event registration helpers (events-frames-taint-§1): IsEventValid front gate,
-- a pcall'd registration, and a refused name appended once to the list the caller passes --
-- NS.RejectedEvents at every site in this addon. The library prints nothing, so each is wrapped
-- only to add the one [Init] debug line a first refusal earns; the answer is the library's.
NS.SafeRegisterEvent = function(target, event, handler, rejected)
  local before = lengthOf(rejected)
  local ok = lib.SafeRegisterEvent(target, event, handler, rejected)
  noteRefusals(rejected, before)
  return ok
end
NS.SafeRegisterUnitEvent = function(frame, event, rejected, ...)
  local before = lengthOf(rejected)
  local ok = lib.SafeRegisterUnitEvent(frame, event, rejected, ...)
  noteRefusals(rejected, before)
  return ok
end
NS.SafeRegisterEvents = function(target, events, handler, rejected)
  local before = lengthOf(rejected)
  local n = lib.SafeRegisterEvents(target, events, handler, rejected)
  noteRefusals(rejected, before)
  return n
end

-- `prefix` is the plain string, not the function form: core/Namespace.lua defines NS.PREFIX two
-- files earlier, so there is no load-order window to survive. `sep` is left at its default single
-- space because the tag carries none of its own ("|cff00ffff[LH]|r").
local printer = lib:New({ prefix = NS.PREFIX })

-- Plain functions, never methods — every consumer does `local print = NS.Print` at file scope and
-- calls it bare, so neither may need a `self`.
NS.Print  = printer.Print
NS.Format = printer.Format

-- The real name. core/LootHistory.lua restores NS.Print from here after AceConsole's Embed
-- clobbers it, so this assignment is what makes the reclaim reach the library printer.
NS.Util = NS.Util or {}
NS.Util.print = NS.Print
