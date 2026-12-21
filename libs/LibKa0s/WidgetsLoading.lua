-- LibKa0s-Widgets-1.0 — WidgetsLoading: the loading state of a pane or a list (`lib.LoadingState`),
-- from minor 1 (PL-LK-149 of Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS/, LibKa0s#149).
--
-- ── WHY ──────────────────────────────────────────────────────────────────────────────────────
--
-- A view that waits on a load or a stepped build (LibKa0s-Stepper-1.0) shows what it knows at once
-- and repaints when the rest arrives. Meanwhile it says so: Ka0s Item Search's NPC Search wrote a
-- "Reading ForeverDB..." note into its own pane (NS-FIX-3), and the owner's ruling for LibKa0s#149
-- was that no window shows an empty view instead of a loading one. This is that note, once.
--
-- ── WHAT IT DRAWS ────────────────────────────────────────────────────────────────────────────
--
--   A frame over the parent (all points, a few levels above it, taking no mouse), holding one
--   line: STRINGS.LOADING ("Loading..."), or the host's own words. `anchor = "CENTER"` (the
--   default) centers it, for a pane; `anchor = "TOP"` puts it `y` px under the top edge (TOP_Y by
--   default), for a list whose first rows may already show. An owned state paints the line through
--   the owner's facade (`Text`, the "muted" role, followed on a skin switch); owner-less, the small
--   disabled face. ASCII only: test_prose ratifies a non-ASCII byte in Core.lua alone.
--
--   It is hidden when built. The host shows it while it waits and hides it in the repaint that has
--   the data (`ls:Hide()`): a state left showing over drawn rows is the host's bug, so the library
--   never guesses when a load ended.
--
-- Paired on the SHELL's minor, as WidgetsSearchBox.lua is. Depends on LibStub, the Widgets shell
-- and LibKa0s-Core-1.0.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end

local core = LibStub("LibKa0s-Core-1.0", true)
local NEEDS_CORE = 1
if not core or (core.MINOR or 0) < NEEDS_CORE or type(lib.__checkOwner) ~= "function" then return end

local LOADING_MINOR = 1
-- Minor 1 (PL-LK-149, LibKa0s#149): the loading state.
if lib.__loadingMinor and lib.__loadingMinor >= LOADING_MINOR
  and lib.__loadingShellMinor == lib.MINOR then return end
lib.__loadingMinor      = LOADING_MINOR
lib.__loadingShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsLoading = LOADING_MINOR

--- The state's own words, keyed for a host override (rawget, as every library string).
lib.LOADING_STRINGS = { LOADING = "Loading..." }

--- Read-only layout figures: the line's offset under the top edge with `anchor = "TOP"`, and how
--- many levels above its parent the state's frame sits.
lib.LOADING_STATE = { TOP_Y = 8, LEVELS = 5 }

local OWNERLESS_TINT = { 0.6, 0.6, 0.62 }

local function words(text)
  if type(text) == "string" and text ~= "" then return text end
  return rawget(lib.LOADING_STRINGS, "LOADING")
end

local function place(frame, label, opts)
  label:ClearAllPoints()
  if opts.anchor == "TOP" then
    local y = type(opts.y) == "number" and opts.y or lib.LOADING_STATE.TOP_Y
    label:SetPoint("TOP", frame, "TOP", 0, -y)
  else
    label:SetPoint("CENTER", frame, "CENTER", 0, 0)
  end
end

--- Build the loading state over `parent`, hidden.
--- @param parent table     the pane or list it covers
--- @param opts table|nil   { owner = string|nil, text = string|nil, anchor = "CENTER"|"TOP"|nil,
---                           y = number|nil }; `owner` is a registered skin owner, `text` the
---                           default words (else LOADING_STRINGS.LOADING)
--- @return table  the state: Show(text|nil), Hide(), IsShown(), SetText(text); `ls.frame`, `ls.label`
function lib.LoadingState(parent, opts)
  opts = opts or {}
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  local level = type(parent.GetFrameLevel) == "function" and parent:GetFrameLevel() or nil
  if type(level) == "number" and type(f.SetFrameLevel) == "function" then
    f:SetFrameLevel(level + lib.LOADING_STATE.LEVELS)
  end
  local label = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  place(f, label, opts)
  label:SetJustifyH("CENTER")
  local Skin = lib.__skinOf(opts.owner)
  if Skin then
    Skin:For(opts.owner).Text(label, "muted")
  else
    label:SetTextColor(OWNERLESS_TINT[1], OWNERLESS_TINT[2], OWNERLESS_TINT[3])
  end
  local base = words(opts.text)
  label:SetText(base)
  f:Hide()

  local ls = { frame = f, label = label }

  --- Show the state, with `text` for this wait (else the default words).
  function ls.Show(_, text)
    label:SetText(type(text) == "string" and text ~= "" and text or base)
    f:Show()
  end

  --- Hide it: the repaint that has the data calls this.
  function ls.Hide(_) f:Hide() end

  --- Whether it shows.
  function ls.IsShown(_) return f:IsShown() == true end

  --- Change the words while it shows (a count, a stage).
  function ls.SetText(_, text) label:SetText(type(text) == "string" and text ~= "" and text or base) end

  lib.__checkOwner(f, parent, opts.owner, "LoadingState")
  return ls
end
