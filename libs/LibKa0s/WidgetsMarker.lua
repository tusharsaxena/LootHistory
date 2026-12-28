-- LibKa0s-Widgets-1.0 — TitleMarker: a window's line under its title bar that says the rows in it are
-- a test mode's samples or a simulation's (LibKa0s#171).
--
-- ── WHY THIS EXISTS ──────────────────────────────────────────────────────────────────────────
--
-- An export made while test or simulation mode runs reads exactly like a real one. The export dialog
-- (ExportWindow.lua) and the copy window (WidgetsCopyWindow.lua) both have to say so, and they sit on
-- different majors, so the strip's keeping is here once: made on first need, one for each kind, and
-- the answer is what the window's body moves down by.
--
-- The strip is `lib.TestStrip` docked under the title bar (Widgets.lua's THE DOCKING), so its two
-- looks are the collection's own. It is given no `onEnd` and no `sim`: it states what the rows are,
-- it does not end the mode, so it has no right-click menu and takes no mouse.
--
-- A file of its own because of `layout-§1`, and paired on the shell as every Widgets file is. A
-- payload without it loads whole and has no `lib.TitleMarker`; both windows then look as they did.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end

local MARKER_MINOR = 1
if lib.__markerMinor and lib.__markerMinor >= MARKER_MINOR
  and lib.__markerShellMinor == lib.MINOR then return end
lib.__markerMinor      = MARKER_MINOR
lib.__markerShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsMarker = MARKER_MINOR

local KINDS = { test = true, sim = true }

--- Show `frame`'s marker strip for `spec.kind`, or hide it. Call it again with another kind, another
--- text or none; at most two strips are ever made for a frame, on `frame.__markers`. The caller moves
--- its own body.
--- @param frame table      the window
--- @param spec table|nil   { kind = "test"|"sim" (anything else is none), text, owner (a skin owner),
---                         titleBar (the bar the strip hangs under) }
--- @return number  TEST_STRIP.HEIGHT (18) while a strip shows, else 0
function lib.TitleMarker(frame, spec)
  spec = type(spec) == "table" and spec or {}
  local kind = KINDS[spec.kind] and spec.kind or nil
  local made = frame.__markers
  for k, strip in pairs(made or {}) do
    if k ~= kind then strip:Hide() end
  end
  if not kind then return 0 end
  if not made then
    made = {}
    frame.__markers = made
  end
  local text = type(spec.text) == "string" and spec.text or ""
  local strip = made[kind]
  if not strip then
    strip = lib.TestStrip(frame, { kind = kind, text = text, owner = spec.owner, dock = "title",
      titleBar = spec.titleBar, window = frame })
    made[kind] = strip
  end
  strip.text:SetText(text)
  strip:Show()
  return lib.TEST_STRIP.HEIGHT
end
