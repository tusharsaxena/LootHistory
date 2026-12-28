-- LibKa0s-Options-1.0 -- the Window tab: the rows every addon's General page carries for the library's
-- fades (LibKa0s#98) and, for a host that asks, the Tool window scale (LibKa0s#167).
--
-- lib.WINDOW_STRINGS, lib.FadeDefaults(spec) and lib.FadeRows(spec) moved here unchanged from
-- OptionsAppearance.lua (its minor 9), which had no room for another row under `layout-§1`; the fourth
-- row came after. O.FadeRows is still attached there, by lib.__AttachAppearance.
--
-- A file of its own guarded with the same multi-file idiom as OptionsDefaultLine.lua. A payload
-- without it loads whole and answers no rows.

local lib = LibStub and LibStub("LibKa0s-Options-1.0", true)
if not lib then return end

-- Minor 1 (LK-167 of Ka0sAddonsCommonTasks docs/2026-12-28-ISSUE_BATCH, LibKa0s#167): the peel, then the
-- `toolScale` row, its default and its two words.
local WINDOW_TAB_MINOR = 1
-- Paired on the SHELL's minor as well as this file's own -- see OptionsScroll.lua for why.
if lib.__windowTabMinor and lib.__windowTabMinor >= WINDOW_TAB_MINOR
  and lib.__windowTabShellMinor == lib.MINOR then return end
lib.__windowTabMinor      = WINDOW_TAB_MINOR
lib.__windowTabShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.OptionsWindowTab = WINDOW_TAB_MINOR

-- ── the fade rows (LK-FADE) ──────────────────────────────────────────────────────────────────
--
-- LibKa0s#98, calls C1 and C2 of Ka0sAddonsCommonTasks docs/2026-12-15-FADE_AND_FOLDED_MARKER: every
-- addon's General page carries a Window tab with three rows, "Fade windows and displays", "Fade-in
-- duration (s)" and "Fade-out duration (s)", on, 0.2 and 0.2 by default, the sliders 0 to 1 s in
-- 0.05 s steps (0 is no fade). Profile-scoped and additive: the host's `defaults/` gains the three
-- keys under its base path (lib.FadeDefaults()), so no schema step. The library reads them back
-- through LibKa0s-Widgets-1.0's RegisterFade, which the host points at the same table.
--
-- THE TOOL WINDOW SCALE. Under `toolScale = true` a fourth row, 1 by default, 0.5 to 2 in 0.05 steps, on
-- the same base path. It is opt-in because the host's defaults, its search and its settings audit have
-- to know the key: a library that added it by itself would hand every host a row over a path its
-- schema refuses. WidgetsToolScale.lua reads it back through the same RegisterFade source. Its
-- onChange resizes the windows first and then calls the host's.

--- The rows' words, keyed for `spec.strings` (a host with a locale passes its translations).
lib.WINDOW_STRINGS = {
  TAB          = "Window",
  FADE         = "Fade windows and displays",
  FADE_TIP     = "Fade this addon's windows and displays in when they open and out when they close, " ..
                 "instead of showing and hiding them at once.",
  FADE_IN      = "Fade-in duration (s)",
  FADE_IN_TIP  = "How long a window or display takes to fade in, in seconds. 0 shows it at once.",
  FADE_OUT     = "Fade-out duration (s)",
  FADE_OUT_TIP = "How long a window or display takes to fade out, in seconds. 0 hides it at once.",
  TOOL_SCALE     = "Tool window scale",
  TOOL_SCALE_TIP = "Scales this addon's debug console, copy, export, simulator, performance, icon and " ..
                   "skin picker windows. Separate from Master scale.",
}

-- The library defaults and the sliders' range (C1), the same figures as Widgets' FADE_DEFAULTS and
-- FADE: this file takes no floor on the Widgets major.
local FADE_ON, FADE_IN, FADE_OUT = true, 0.2, 0.2
local FADE_MIN, FADE_MAX, FADE_STEP = 0, 1, 0.05
-- The same figures as Widgets' TOOL_SCALE, for the same reason.
local SCALE_DEFAULT, SCALE_MIN, SCALE_MAX, SCALE_STEP = 1, 0.5, 2, 0.05

local function widgetsMajor() return LibStub and LibStub("LibKa0s-Widgets-1.0", true) end

--- A fresh `{ fade = true, fadeIn = 0.2, fadeOut = 0.2 }` for the host's `defaults/` table, under
--- the base path its FadeRows name. With `spec.toolScale`, `toolScale = 1` too.
function lib.FadeDefaults(spec)
  local d = { fade = FADE_ON, fadeIn = FADE_IN, fadeOut = FADE_OUT }
  if type(spec) == "table" and spec.toolScale then d.toolScale = SCALE_DEFAULT end
  return d
end

--- The Tool window scale row, laid by FadeRows' `row`. Its own onChange resizes the owner's open
--- windows, then calls the host's (which `row` put on it).
local function toolScaleRow(row, word, owner)
  local r = row("toolScale", { type = "number", default = SCALE_DEFAULT, min = SCALE_MIN, max = SCALE_MAX,
    step = SCALE_STEP, label = word("TOOL_SCALE"), desc = word("TOOL_SCALE_TIP") })
  local host = r.onChange
  r.onChange = function(v)
    local W = widgetsMajor()
    if W and type(W.RefreshToolScale) == "function" then W.RefreshToolScale(owner) end
    if host then return host(v) end
  end
  return r
end

--- The Window tab's schema rows, three of them, or four with `toolScale`, for the host's schema (the skin picker's rows precedent: the
--- host's paths, the library's words). `spec`:
---   base      string  required: the host's path prefix, e.g. "window" -> window.fade, window.fadeIn,
---                     window.fadeOut
---   page      string  default "general"
---   group     string  the tab's group key, default WINDOW_STRINGS.TAB ("Window")
---   subgroup  string  optional
---   owner     string  optional: the fader owner; with it the two sliders are disabled while the
---                     fade is off (read through LibKa0s-Widgets-1.0's FadeConfig)
---   strings   table   optional word overrides, keyed to WINDOW_STRINGS
---   onChange  fn      optional: onChange(key, value) after a write; key "fade", "fadeIn",
---                     "fadeOut" or "toolScale"
---   toolScale bool    optional: the Tool window scale row, last (`owner` is whose windows it resizes)
--- @return table  a fresh list of the rows, or an empty list without `base`
function lib.FadeRows(spec)
  spec = type(spec) == "table" and spec or {}
  local base = spec.base
  if type(base) ~= "string" or base == "" then return {} end
  local L = type(spec.strings) == "table" and spec.strings or {}
  local function word(k)
    local v = rawget(L, k)
    return type(v) == "string" and v or lib.WINDOW_STRINGS[k]
  end
  local page, group = spec.page or "general", spec.group or word("TAB")
  local owner, onChange = spec.owner, spec.onChange
  local function row(key, r)
    r.path, r.key, r.page, r.group, r.subgroup = base .. "." .. key, key, page, group, spec.subgroup
    r.defaultAfter = r.desc   -- the default sentence follows the library's words (LibKa0s#168)
    if type(onChange) == "function" then r.onChange = function(v) return onChange(key, v) end end
    return r
  end
  local function off()
    local W = widgetsMajor()
    if not (W and type(W.FadeConfig) == "function") then return false end
    return W.FadeConfig(owner) ~= true
  end
  local disabledIf = type(owner) == "string" and off or nil
  local rows = {
    row("fade", { type = "bool", default = FADE_ON, label = word("FADE"), desc = word("FADE_TIP") }),
    row("fadeIn", { type = "number", default = FADE_IN, min = FADE_MIN, max = FADE_MAX, step = FADE_STEP,
      label = word("FADE_IN"), desc = word("FADE_IN_TIP"), disabledIf = disabledIf }),
    row("fadeOut", { type = "number", default = FADE_OUT, min = FADE_MIN, max = FADE_MAX, step = FADE_STEP,
      label = word("FADE_OUT"), desc = word("FADE_OUT_TIP"), disabledIf = disabledIf }),
  }
  if spec.toolScale then rows[4] = toolScaleRow(row, word, owner) end
  return rows
end
