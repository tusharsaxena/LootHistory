local _, NS = ...
NS.SchemaTooltip = NS.SchemaTooltip or {}
local ST = NS.SchemaTooltip
local C = NS.Constants
-- Load-time reads: defaults/ loads above this file, and settings/Schema.lua below it appends ST.Rows()
-- after General's rows and before the Toasts rows, before its runtime is built (LootHistory.toc).
local PD = NS.defaults.profile

-- The Tooltip page's rows (#34b, spec docs/superpowers/specs/2026-11-28-34b-tooltip-config-design.md
-- section 2; D33): the holdings block in item and currency tooltips (modules/HoldingsTip.lua). Two
-- tabs, General first (options-ui-§13): the lead switch, then Lines (which lines the block lists) and
-- Display (when it shows and how it looks), then how each holder's containers are drawn. The six rows that lived under General > Interface > Holdings in
-- tooltips moved here unchanged in path, so no profile migrates. Every row's default READS
-- defaults/Profile.lua (savedvariables-§2), and every write sends the one reason, SETTINGS_CHANGED
-- `tooltip`, which HoldingsTip's hot-path cache re-reads.
--
-- `segments`, `hidden`, `icons` and `iconColors` (feedback round F22) are WHOLE-VALUE rows (spec A5): `type = "table"`, `skipRender`,
-- written whole through Schema:Set, like settings.excludedSources. The Containers tab's segment
-- editor (M5.3; its Choose icon..., clear mark and color swatch from F22) draws them; the page Defaults, Reset tooltip layout and `/lh reset` reach them as rows.

local PAGE = "Tooltip"
ST.PAGE = PAGE
ST.TABS = { "General", "Containers" }
-- The General tab's two subsections under its unheaded lead switch (options-ui-§7): which lines the
-- block lists, then when and how it shows.
local LINES, DISPLAY = "Lines", "Display"
ST.LINES_SUBGROUP, ST.DISPLAY_SUBGROUP = LINES, DISPLAY

-- The location clauses (options-ui-§21): the ledger switch is on the General PAGE (this page has a
-- General tab of its own), and the Containers rows' parents are on this page's General tab.
local NEEDS_LEDGER = "Needs Track holdings and losses (the General page > Capture)."
local NEEDS_ENABLED = "Needs Show holdings in tooltips."
local NEEDS_ENABLED_TAB = "Needs Show holdings in tooltips (Tooltip > General)."
local NEEDS_BREAKDOWN_TAB = "Needs Show the per-container breakdown (Tooltip > General)."
ST.NEEDS_LEDGER, ST.NEEDS_ENABLED, ST.NEEDS_BREAKDOWN_TAB = NEEDS_LEDGER, NEEDS_ENABLED, NEEDS_BREAKDOWN_TAB
ST.NEEDS_ENABLED_TAB = NEEDS_ENABLED_TAB   -- the segment editor's, on the Containers tab

local function tipDefault(key) return PD.settings.tooltip[key] end

--- The rows' shared onChange: one reason, `tooltip`, re-read by modules/HoldingsTip.lua's cache.
local function changed()
  if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "tooltip") end
end
ST.Changed = changed

local function isOff(path)
  return not (NS.Schema and NS.Schema:Get(path) ~= false)
end

-- Dependent rows gray out (options-ui-§22: disabledIf for a boolean parent): the lead switch needs the
-- ledger, every other row needs the block itself, and the Containers rows need the breakdown too.
local function offLedger() return isOff("settings.trackLedger") end
local function offBlock() return offLedger() or isOff("settings.tooltip.enabled") end
local function offBreakdown() return offBlock() or isOff("settings.tooltip.containers") end
-- The segment editor's (settings/PanelTooltip.lua), and the tests'.
ST._offLedger, ST._offBlock, ST._offBreakdown = offLedger, offBlock, offBreakdown

local function row(group, leaf, spec)
  spec.path = "settings.tooltip." .. leaf
  spec.page, spec.group = PAGE, group
  if spec.default == nil then spec.default = tipDefault(leaf) end
  spec.onChange = spec.onChange or changed
  return spec
end

-- ── General ──────────────────────────────────────────────────────────────────────────────────

local function generalRows(out)
  local function r(leaf, spec, sub)
    spec.subgroup = sub
    out[#out + 1] = row("General", leaf, spec)
  end
  -- The lead switch draws unheaded (options-ui-§7); every other row sits under Lines or Display
  -- (settings rework 2026-12-09, D4). Each subgroup's rows stay contiguous, so no heading draws twice,
  -- and the Total line sits beside the 2-or-more rule that qualifies it.
  r("enabled", { type = "bool", widget = "CheckBox", label = "Show holdings in tooltips",
    tooltip = "List who on your account holds the item or currency under the mouse, and how many. Default: on. "
      .. NEEDS_LEDGER,
    disabledIf = offLedger })
  r("containers", { type = "bool", widget = "CheckBox", label = "Show the per-container breakdown",
    tooltip = "Split each holder's count into bags, equipped, bank, mail and auction house"
      .. (C.FEATURE.warbandBank and ", and the warband bank" or "")
      .. ", each shown as an icon and a count. Default: on. " .. NEEDS_LEDGER .. " " .. NEEDS_ENABLED,
    disabledIf = offBlock }, LINES)
  r("warband", { type = "bool", widget = "CheckBox", label = "Show the " .. C.ACCOUNT.holder,
    tooltip = "Add a line for what your " .. C.ACCOUNT.holder:lower() .. " holds"
      .. (C.FEATURE.warbandBank and ": the warband bank and account-wide currencies" or ": account-wide currencies")
      .. ". Default: on. " .. NEEDS_LEDGER .. " " .. NEEDS_ENABLED,
    disabledIf = offBlock }, LINES)
  r("showTotal", { type = "bool", widget = "CheckBox", label = "Show the Total line",
    tooltip = "Close the block with the count over every holder. Show a Total only for 2 or more "
      .. "holders still applies. Default: on. " .. NEEDS_LEDGER .. " " .. NEEDS_ENABLED,
    disabledIf = offBlock }, LINES)
  r("totalMin2", { type = "bool", widget = "CheckBox", label = "Show a Total only for 2 or more holders",
    tooltip = "Off: a Total line closes every block, even with one holder. Default: on. " .. NEEDS_LEDGER .. " "
      .. NEEDS_ENABLED,
    disabledIf = offBlock }, LINES)
  -- A player with many characters gets a line for each on every tooltip (settings review 2026-12-31).
  r("maxCharacters", { type = "number", widget = "Slider", min = 0, max = 30, step = 1,
    label = "Maximum characters (0 = no limit)",
    tooltip = "The most characters the block lists; the rest are counted on one line. The Total still counts "
      .. "them all. Default: 0. " .. NEEDS_LEDGER .. " " .. NEEDS_ENABLED,
    disabledIf = offBlock }, LINES)
  -- The Open in Loot History hint (#34, D28).
  r("showHint", { type = "bool", widget = "CheckBox", label = "Show the \"open in Loot History\" hint",
    tooltip = "End an item's block with the key that opens it in Loot History. "
      .. "Shows nothing while Open in Loot History has no key (Ctrl-Alt-L by default; the General page > Keybindings). Default: on. "
      .. NEEDS_LEDGER .. " " .. NEEDS_ENABLED,
    disabledIf = offBlock }, LINES)
  r("modifier", { type = "string", widget = "Dropdown", values = C.TOOLTIP_MODIFIER_OPTIONS,
    label = "Only while holding",
    tooltip = "Show the block only while this key is held. None: always. Default: None. " .. NEEDS_LEDGER .. " "
      .. NEEDS_ENABLED,
    disabledIf = offBlock }, DISPLAY)
  -- The separator and the header's size (#34b, D34, D35; modules/HoldingsTip.lua).
  r("separator", { type = "bool", widget = "CheckBox", label = "Show the separator line",
    tooltip = "Draw a thin line above the Loot History header, between the tooltip's own text and the "
      .. "block. Default: on. " .. NEEDS_LEDGER .. " " .. NEEDS_ENABLED,
    disabledIf = offBlock }, DISPLAY)
  r("headerSize", { type = "number", widget = "Slider", min = C.TIP_HEADER_SIZE_MIN, max = C.TIP_HEADER_SIZE_MAX,
    step = 1, label = "Header size increase (px, 0 = same)",
    tooltip = "How many pixels larger than the tooltip's text the Loot History header is drawn. "
      .. "0: the same size. Default: 2 px. " .. NEEDS_LEDGER .. " " .. NEEDS_ENABLED,
    disabledIf = offBlock }, DISPLAY)
end

-- ── Containers ───────────────────────────────────────────────────────────────────────────────

-- The six containers this addon knows, in C.Container's spelling.
local KNOWN = {}
for _, c in pairs(C.Container) do KNOWN[c] = true end
ST.KNOWN = KNOWN

--- The segments row's validate: an array of known containers, each at most once (a missing one is
--- appended on read, HoldingsTip.SegmentOrder).
function ST.ValidSegments(v)
  if type(v) ~= "table" then return false end
  local seen, n = {}, 0
  for k in pairs(v) do
    if type(k) ~= "number" then return false end
    n = n + 1
  end
  for i = 1, n do
    local c = v[i]
    if not KNOWN[c] or seen[c] then return false end
    seen[c] = true
  end
  return true
end

--- The hidden row's validate: container -> true.
function ST.ValidHidden(v)
  if type(v) ~= "table" then return false end
  for k, x in pairs(v) do
    if not KNOWN[k] or x ~= true then return false end
  end
  return true
end

--- The icons row's validate: container -> a texture id (a positive number) or a path (a string).
function ST.ValidIcons(v)
  if type(v) ~= "table" then return false end
  for k, x in pairs(v) do
    if not KNOWN[k] then return false end
    local t = type(x)
    if not ((t == "number" and x > 0) or (t == "string" and x ~= "")) then return false end
  end
  return true
end

--- The iconColors row's validate: container -> a glyph color as the icon browser stores it, six
--- lowercase hex digits ("rrggbb"; white is stored as none), the library's ValidColor shape spelled
--- here so the check holds without the library. Quick Comms' storage shape.
function ST.ValidIconColors(v)
  if type(v) ~= "table" then return false end
  for k, x in pairs(v) do
    if not KNOWN[k] or type(x) ~= "string" or not (x:match("^%x%x%x%x%x%x$") and x == x:lower()) then
      return false
    end
  end
  return true
end

local function containerRows(out)
  local function r(leaf, spec) out[#out + 1] = row("Containers", leaf, spec) end
  -- `widget` names what draws each: the segment editor's reorder list, its checkboxes, its icon
  -- buttons (M5.3). skipRender keeps the generic renderer off all three.
  r("segments", { type = "table", widget = "ReorderList", skipRender = true, label = "Container order",
    tooltip = "The order the containers are drawn in.", validate = ST.ValidSegments })
  r("hidden", { type = "table", widget = "ReorderList", skipRender = true, label = "Hidden containers",
    tooltip = "The containers left out of the breakdown.", validate = ST.ValidHidden })
  r("icons", { type = "table", widget = "IconBrowser", skipRender = true, label = "Container icons",
    tooltip = "The icon each container is drawn with, where you picked one.", validate = ST.ValidIcons })
  r("iconColors", { type = "table", widget = "ColorPicker", skipRender = true, label = "Container icon colors",
    tooltip = "The color a container's glyph is drawn in, where you picked one. Only a glyph takes a color.",
    validate = ST.ValidIconColors })
  r("iconSize", { type = "number", widget = "Slider", min = C.TIP_ICON_SIZE_MIN, max = C.TIP_ICON_SIZE_MAX,
    step = 1, label = "Icon size (px)",
    tooltip = "Width and height of the container icons, in pixels. Default: 12 px. " .. NEEDS_BREAKDOWN_TAB,
    disabledIf = offBreakdown })
  r("layout", { type = "string", widget = "Dropdown", values = C.TIP_LAYOUT_OPTIONS, label = "Layout",
    tooltip = "One line per holder; or each holder's total with the breakdown on a second line; or the "
      .. "line plus a key line naming the icons; or the line with the holder's total at its end. "
      .. "Default: One line per holder. "
      .. NEEDS_BREAKDOWN_TAB,
    disabledIf = offBreakdown })
  r("showAge", { type = "bool", widget = "CheckBox", label = "Show the age of old counts",
    tooltip = "A container count from a scan at least a day old is drawn gray, with its age after it. "
      .. "Off: an old count draws like any other. Default: off. " .. NEEDS_BREAKDOWN_TAB,
    disabledIf = offBreakdown })
end

--- Every Tooltip row, General then Containers. A fresh array (settings/Schema.lua appends it once, at
--- its file load).
function ST.Rows()
  local out = {}
  generalRows(out)
  containerRows(out)
  return out
end

-- The paths Reset tooltip layout restores (spec 2.3): the Containers tab's look, not whether the
-- block shows.
ST.LAYOUT_PATHS = { "settings.tooltip.segments", "settings.tooltip.hidden", "settings.tooltip.icons",
  "settings.tooltip.iconColors", "settings.tooltip.iconSize", "settings.tooltip.layout" }
