local _, NS = ...
local B = NS.Browser

-- The addon-wide window chrome: the Master controls' scale, opacity and lock, lock all, the
-- `/lh history` verb and the General visibility rule, peeled off modules/Browser.lua at the
-- 1500-line cap (LH-01). The window frame is reached through B:GetWindow at call time, so
-- modules/Browser.lua stays its one writer. Loads directly after modules/Browser.lua.

-- ── Master controls: the addon-wide chrome (options-ui-§15) ────────────────────
--
-- `settings.scale`, `settings.alpha` and `settings.visibility` govern EVERY
-- frame this addon draws — the History window and the export modal — which is what makes them the
-- master rows rather than a second copy of `settings.windowScale`. That one is the History window's
-- OWN scale and MULTIPLIES on top of the master, exactly as a per-instance row is meant to: a
-- player who has sized this window relative to the rest of their UI keeps that relationship when
-- they scale the addon as a whole.
--
-- They live here, on the module that owns this addon's window chrome, and modules/Export.lua
-- borrows them the same way it already borrows MakeCloseButton and the browser anchor.

--- The addon-wide scale and alpha, with the shipped values as the floor.
function B:MasterChrome()
  local s = (NS.db and NS.db.profile and NS.db.profile.settings) or {}
  return s.scale or 1.0, s.alpha or 1.0
end

--- True while History's own lock is on and a drag of the History window or the export modal must
--- not start (#50, F67: `settings.windowLocked`, no longer the Master controls Lock frame row, which
--- is lock all and stores nothing).
function B:IsLocked()
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  return (s ~= nil and s.windowLocked == true) and true or false
end

-- ── Lock all (#50, F67) ──────────────────────────────────────────────────────────────────────────
-- Three locks stand alone: History's own (`settings.windowLocked`: the History window and the export
-- modal, B:IsLocked above), the farm's own (`settings.farm.panel.locked`: the farm panel and the
-- Session summary and details windows, FarmPanel.IsLocked) and the toasts' session-only unlock
-- (NS.State.toastUnlocked, re-locked by combat). The Master controls Lock frame row, `settings.locked`,
-- is "lock all" over them and stores nothing: its get is B.AllLocked, its set B.LockAll
-- (settings/Schema.lua stamps both). They live here, beside the History lock and the master chrome.

--- Whether all three parts are locked: History locked, the farm locked, no toast feed unlocked. The
--- Lock frame row's read, so the checkbox, `/lh get settings.locked` and the launcher's Locked entry
--- all answer it.
function B.AllLocked()
  local FP = NS.FarmPanel
  local farm = FP ~= nil and FP.IsLocked ~= nil and FP.IsLocked()
  return (B:IsLocked() and farm and next(NS.State.toastUnlocked) == nil) and true or false
end

--- Lock (`on`) or unlock all three parts: History and the farm in one batch through the seam, then
--- the toasts (the enabled feeds on an unlock, every unlocked feed on a lock), which print nothing.
--- The Lock frame row's set, so a bare `/lh lock` or `/lh unlock` is this too.
function B.LockAll(on)
  on = on and true or false
  NS.Schema:SetMany({ { path = "settings.windowLocked", value = on },
                      { path = "settings.farm.panel.locked", value = on } })
  local T = NS.Toasts
  if T and T.SetAllUnlocked then T:SetAllUnlocked(not on) end
end

--- A part's lock moved: redraw the settings panel, so the Lock frame box re-reads all three.
function B.RepaintLockAll()
  if NS.Panel and NS.Panel.Refresh then NS.Panel:Refresh() end
end

--- `/lh history lock | unlock` (#50, F69): History's own lock alone, through the seam, with the set
--- line, as `/lh farm lock` writes the farm's.
local function setHistoryLock(on)
  NS.Schema:Set("settings.windowLocked", on)
  NS.Format("settings.windowLocked = %s", tostring(B:IsLocked()))
end
local HISTORY_VERBS = { lock = function() setHistoryLock(true) end, unlock = function() setHistoryLock(false) end,
  test = function() NS.BrowserTable:ToggleHistoryTest() end }

--- The `history` verb's body (settings/Schema.lua's row, behind the feature-verb gate): bare toggles
--- the History window (as `/lh toggle`), `lock`, `unlock` and `test` act on History alone, and any
--- other word prints the usage. `/lh lock history` and `/lh test history` reach it through NS.RunTarget.
function B.RunVerb(rest)
  local word = tostring(rest or ""):match("^%s*(%S*)"):lower()
  if word == "" then return B:Toggle() end
  local act = HISTORY_VERBS[word]
  if not act then
    NS.Print(NS.L["Usage: /lh history [lock|unlock|test]"])
    return false
  end
  act()
  return true
end

--- The v20 -> v21 migration's body (#50, F67): the Master controls Lock frame row stores nothing
--- any more. A stored `settings.locked = true` held the History window, the export modal, the farm panel and the Session
--- windows, so it becomes History's own lock and the farm's own lock, both on (what the player saw).
--- Any stored master value, true or false, is then cleared. The row count is the profiles changed.
--- Idempotent: a second pass finds no `locked` key.
--- core/Database.lua's v21 step calls it with the raw saved variable (`db.sv`).
function B.SplitLockFrame(sv)
  local n = 0
  local profiles = type(sv) == "table" and sv.profiles
  if type(profiles) ~= "table" then return 0 end
  for _, prof in pairs(profiles) do
    local s = type(prof) == "table" and prof.settings
    if type(s) == "table" and s.locked ~= nil then
      if s.locked == true then
        s.windowLocked = true
        s.farm = type(s.farm) == "table" and s.farm or {}
        s.farm.panel = type(s.farm.panel) == "table" and s.farm.panel or {}
        s.farm.panel.locked = true
      end
      s.locked = nil
      n = n + 1
    end
  end
  return n
end

--- Apply the addon-wide scale and opacity to one of this addon's top-level frames.
--- `windowScale` and `windowAlpha` are that frame's OWN scale and opacity, nil for a frame that has none.
function B:ApplyChrome(f, windowScale, windowAlpha)
  if not f then return end
  local scale, alpha = B:MasterChrome()
  f:SetScale(scale * (windowScale or 1.0))
  -- The opacity is the window's resting alpha (FF-2): its fader's, so a fade ends at it.
  NS.FadeRest(f, alpha * (windowAlpha or 1.0))
end

--- Re-read the window's smallest width, which the 12-hour clock's wider Time column raises: the resize
--- bounds follow, and a window narrower than the new floor grows to it. Nothing before it is built.
function B:SyncMinWidth()
  local f = B:GetWindow()
  if not f then return end
  local minW = B:MinWidth()
  if minW == B._minW then return end
  B._minW = minW
  if type(f.SetResizeBounds) == "function" then
    local minH, maxW, maxH
    if type(f.GetResizeBounds) == "function" then minH, maxW, maxH = select(2, f:GetResizeBounds()) end
    if type(maxW) == "number" and type(maxH) == "number" then
      f:SetResizeBounds(minW, minH or B._minH, math.max(maxW, minW), maxH)
    else
      f:SetResizeBounds(minW, B._minH)
    end
  end
  if f:GetWidth() < minW then f:SetWidth(minW) end
end

--- The stored General visibility mode, "always" when nothing is stored yet.
local function visibilityMode()
  return (NS.db and NS.db.profile and NS.db.profile.settings
          and NS.db.profile.settings.visibility) or "always"
end
B._visibilityMode = visibilityMode   -- B:Show logs it (modules/Browser.lua)

--- Whether the History window is allowed on screen right now (the General visibility dropdown).
---
--- The window is opened on demand — a slash verb, the minimap button, a keybind — so honoring the
--- setting means REFUSING to show and hiding a window the setting has stopped allowing. It never
--- opens the window by itself: "Only in combat" is a permission, not an instruction to pop a
--- 1100px browser over a pull.
---
--- `inCombat` is the combat edge when a transition calls in (true from PLAYER_REGEN_DISABLED, false
--- from PLAYER_REGEN_ENABLED); nil everywhere else, and the player's combat flag answers.
function B:VisibilityAllows(inCombat)
  -- THE FIRST RUNG, and it is the whole of slash-commands-§7's "hidden AT THE SOURCE". A window
  -- taken down imperatively comes back: the next combat transition, the next settings change or
  -- the next `ApplyVisibility` re-shows it behind the switch's back, and the addon is then visibly
  -- running while it claims to be off. Refusing here means every route into the window -- the verb,
  -- the minimap click, the tab restore, the visibility dropdown -- answers no from one place.
  if NS.IsStoodDown and NS.IsStoodDown() then return false end
  local mode = visibilityMode()
  if mode == "never"  then return false end
  if mode == "always" then return true end
  -- A display decision, so never the combat-lockdown flag (events-frames-taint-§2):
  -- PLAYER_REGEN_DISABLED fires BEFORE lockdown engages, so at the pull the lockdown still reads
  -- false and "Only out of combat" would leave the window up for the whole fight. The edge itself
  -- is the state; off an edge, Compat.PlayerInCombat() is the display-side read.
  if inCombat == nil then
    inCombat = NS.Compat.PlayerInCombat()
  end
  if mode == "inCombat" then return inCombat end
  return not inCombat   -- "outOfCombat"
end

--- Hide the window if the visibility setting no longer allows it. Called on every combat
--- transition (which passes the edge through as `inCombat`) and whenever the dropdown is written.
---
--- The one [UI] line names the setting that took the window down, so a window that "vanished at
--- the pull" reads as the choice it was (debug-logging-§8, state edges). An edge that changes
--- nothing logs nothing.
function B:ApplyVisibility(inCombat)
  local frame = B:GetWindow()
  if frame and NS.FadeShown(frame) and not B:VisibilityAllows(inCombat) then
    if NS.State.debug and NS.Debug then
      NS.Debug("UI", "window hidden by visibility=%s (%s)", tostring(visibilityMode()),
        inCombat == nil and "setting changed" or ("combat=" .. tostring(inCombat)))
    end
    NS.FadeHide(frame)
  end
end
