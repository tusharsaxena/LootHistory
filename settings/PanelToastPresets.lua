local _, NS = ...

-- settings/PanelToastPresets.lua -- the Toasts page's Presets tab (#47;
-- docs/superpowers/specs/2026-12-05-47-presets-tab-design.md). Modeled on Ka0s Aura Master's General >
-- Presets tab (AuraMaster/settings/GeneralPresets.lua); where the two differ, the spec wins. It took the
-- place of #46 F63's "Presets (all feeds)" row at the end of the General tab.
--
--     [ General ][ Presets ][ Layout ] ...                   <- second, right after General
--     A preset is a ready-made set of toast feeds ...
--     [Preset v                      ]
--     Pick a preset ... / Previewing ...                     <- the status line
--     -- What it sets --
--     Loot: Items, Money, Currencies - bottom right - 4 shown
--     Progress: Off
--     [Apply preset...] [Stop preview]
--
-- WHAT A PICK DOES. The first pick snapshots the feeds and records the test mode and lock it found;
-- every pick writes its preset (one batch, one SETTINGS_CHANGED) and turns toast test mode on, so the
-- real feeds show samples where they will sit. The mechanics are NS.ToastPresets' preview helpers
-- (modules/ToastPresets.lua), shared with the first-run picker. Apply preset... raises the preset
-- confirm (NS.ToastPresets.Confirm): Accept keeps the preset, drops the snapshot, turns test mode off
-- and locks every feed; Cancel leaves the preview up. With no preview up it applies the preset the
-- feeds match behind the same confirm.
--
-- LEAVING RESTORES. Stop preview, a render that finds the page moved off this tab and the page's
-- OnHide (settings/PanelToasts.lua: closing Settings or going to another page) restore the snapshot
-- and put back the test mode and lock found. The other routes copy the picker's: AceDB's
-- OnProfileShutdown and OnDatabaseShutdown restore while the old profile is still active
-- (NS.OnProfileShutdown), a reset or a copy drops the snapshot (NS.OnProfileEvent), and the
-- stand-down restores without unlocking (STAND_DOWN_STEPS).
--
-- ONE PREVIEW AT A TIME (P5). A pick here takes the picker down first (NS.HideToastPresetPicker,
-- unmarked, its preview restored), and the picker's showing ends this tab's (NS.EndToastPresetsPreview).
-- A preset confirmed anywhere else while this tab previews ends the preview keeping that preset: the
-- snapshot dropped, the test mode and lock found put back (NS.ToastPresetsTabAdopt, from
-- NS.ToastPresets.ApplyAndSay).
--
-- WHAT IT PUBLISHES
--
--   NS.ToastPresetsTab                 { KEY, state, Draw(ctx), Leave(), Lines(id), Status() }
--   NS.EndToastPresetsPreview(r)       this addon's own end: the preview restored (or, `r` true, its
--                                      snapshot dropped: the profile was replaced), what it found put back.
--   NS.ToastPresetsTabAdopt(from)      a preset confirmed while the preview is up; `from` "tab" is this
--                                      tab's own Apply preset..., which keeps the preview.
--
-- The acts refuse with the addon's one refusal line while it stands down (NS.RefusalLine), as the
-- page's banner acts do.

local L = NS.L
local O = NS.Options
local C = NS.Constants
local TPr = NS.ToastPresets   -- modules\ToastPresets.lua, above by section order

NS.ToastPresetsTab = NS.ToastPresetsTab or {}
local Tab = NS.ToastPresetsTab
Tab.KEY = NS.ToastsPage.PRESETS_TAB

-- The tab's session state: `sel` the preset previewed (nil while none is), and the preview helpers'
-- `snap`, `testAtOpen` and `unlockedAtOpen`.
local state = { sel = nil, snap = nil, testAtOpen = false, unlockedAtOpen = {} }
Tab.state = state

local INTRO = "A preset is a ready-made set of toast feeds: where each feed sits, what it shows and how it "
  .. "looks. Applying one replaces the whole setup of all three feeds in this profile, look (style, motion, "
  .. "countdown, layouts) included."
Tab.INTRO = INTRO   -- tests only
local IDLE = "Pick a preset to see it on your screen."
local LIVE = "Previewing %s on your screen in test mode. Nothing is saved until Apply; leaving this tab or "
  .. "closing Settings puts your feeds back."

local function previewing() return state.snap ~= nil end

--- The preset the dropdown shows: the one previewed, else the one the feeds match, else none.
local function shownPreset() return state.sel or TPr.Match() end

local function redraw()
  local TP = NS.ToastsPage
  if TP and TP.Refresh then TP.Refresh() end
end

--- True, after printing the refusal line, while the addon stands down.
local function refused()
  local line = NS.RefusalLine and NS.RefusalLine()
  if not line then return false end
  NS.Print(line)
  return true
end

--- The preview ended: restored (or its snapshot dropped), and the test mode and lock found put back.
local function finish(replaced)
  if not previewing() then return false end
  if replaced then state.snap = nil else TPr.PreviewRestore(state) end
  TPr.PutBackFound(state)
  state.sel = nil
  return true
end

local function pick(id)
  if not TPr.Find(id) then return end
  if refused() then return redraw() end
  if not previewing() then
    if NS.HideToastPresetPicker then NS.HideToastPresetPicker() end
    TPr.RecordFound(state)
  end
  state.sel = id
  TPr.PreviewPick(state, id)   -- the write refreshes the page
end

local function apply()
  if refused() then return end
  local id = shownPreset()
  if not id then return NS.Print(L["Pick a toast preset first."]) end
  -- Refused in combat through the library (options-ui-§2, LibKa0s Options 41); `true` tells the
  -- confirm's accept the settings page raised it, so it asks again (modules/ToastPresets.lua).
  if O.RefuseInCombat("preset", id) then return end
  return TPr.Confirm(id, previewing() and "tab" or nil, true)
end

local function stop()
  if refused() then return end
  if finish(false) then redraw() end
end

-- ── what it sets ─────────────────────────────────────────────────────────────────────────────

local function kindsText(kinds)
  local out, label = {}, NS.SchemaToasts.KIND_LABEL
  for _, k in ipairs(NS.ToastPresetData.KINDS) do
    -- The Appearances kind only where this client draws it (C.FEATURE.toastAppearances).
    if type(kinds) == "table" and kinds[k] and (k ~= "appearance" or C.FEATURE.toastAppearances) then
      out[#out + 1] = L[label[k]]
    end
  end
  return #out > 0 and table.concat(out, ", ") or L["nothing"]
end

--- Preset `id`'s lines, one per feed in the feeds' order: "Loot: Items, Money - bottom right - 4
--- shown", or "Third feed: Off" for a feed it turns off. Empty for an unknown preset.
function Tab.Lines(id)
  local fields = NS.ToastPresetData.Fields(id) or {}
  local out = {}
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local f, name = fields[fid], L[C.TOAST_FEED_LABEL[fid]]
    if f and f.enabled then
      out[#out + 1] = L["%s: %s - %s - %d shown"]:format(name, kindsText(f.kinds),
        L[C.TOAST_SLOT_LABEL[f.slot] or tostring(f.slot)]:lower(), f.shown or 0)
    elseif f then
      out[#out + 1] = L["%s: Off"]:format(name)
    end
  end
  return out
end

--- The status line: what is on screen now.
function Tab.Status()
  if previewing() and state.sel then return L[LIVE]:format(L[TPr.Label(state.sel)]) end
  return L[IDLE]
end

-- ── the tab ──────────────────────────────────────────────────────────────────────────────────

local function presetValues()
  local out = {}
  for i, id in ipairs(TPr.Names()) do out[i] = { value = id, text = TPr.ChoiceLabel(id) } end
  return out
end

--- The tab's body (TAB_OPTS.tabs in settings/PanelToasts.lua). A preset is an act over many rows, not
--- a stored setting, so the dropdown is a path-less row bound to the pick (the library's record-backed
--- arm) and the buttons the library's InlineButtonPair.
function Tab.Draw(ctx)
  O.TextRow(ctx, L[INTRO], { gapBelow = true })   -- LibKa0s#127: not flush on the dropdown's row
  O.RenderRows(ctx, { { field = "toastPreset", type = "string", label = L["Preset"], values = presetValues,
    tooltip = L["Picking a preset shows it on your screen in test mode, in place of your feeds. Nothing is "
      .. "saved until Apply preset..."],
    get = function() return shownPreset() end, set = function(v) pick(v) end } })
  O.TextRow(ctx, Tab.Status(), { fontObject = "GameFontHighlightSmall" })
  O.Section(ctx, L["What it sets"])
  local id = shownPreset()
  local lines = id and Tab.Lines(id) or { L["Pick a preset to see what it sets."] }
  -- The last line takes the row gap above the button pair (LibKa0s#127); the lines above it stack.
  for i, line in ipairs(lines) do O.TextRow(ctx, line, i == #lines and { gapBelow = true } or nil) end
  O.InlineButtonPair(ctx,
    { text = L["Apply preset\226\128\166"],
      tooltip = L["Keep the preset: it replaces your toast feeds' whole setup, look included. Asks first."],
      onClick = apply },
    { text = L["Stop preview"],
      tooltip = L["Put your own feeds back, with the test mode and lock you had."],
      onClick = stop })
end

--- The page moved off this tab, or hid: the preview restored. A render calls it, so it redraws only
--- when the page is not drawing already (settings/PanelToasts.lua's guard).
function Tab.Leave()
  if finish(false) then redraw() end
end

function NS.EndToastPresetsPreview(replaced)
  if finish(replaced) then redraw() end
end

function NS.ToastPresetsTabAdopt(from)
  if not previewing() then return end
  if from == "tab" then
    TPr.PreviewKeep(state)
  else
    state.snap = nil
    TPr.PutBackFound(state)
  end
  state.sel = nil
  redraw()
end
