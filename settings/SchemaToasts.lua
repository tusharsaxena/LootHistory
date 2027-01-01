local _, NS = ...
NS.SchemaToasts = NS.SchemaToasts or {}
local ST = NS.SchemaToasts
local C = NS.Constants
-- Load-time reads: settings/OptionsSetup.lua (the composers) and defaults/ load above this file, and
-- settings/Schema.lua below it appends ST.Rows() before its runtime is built (LootHistory.toc).
local O = NS.Options
local PD = NS.defaults.profile

-- The Toasts page's rows (#38, toast spec docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md
-- §9.3). ONE ROW PER FEED AND SETTING: feedRows(fid) emits the same leaves, in the same order, for
-- each of the three fixed feeds (T15), stored at `settings.toasts.feeds.<fid>.<leaf>` and stamped
-- `feed = fid`. The page's banner picks a feed (session state, settings/PanelToasts.lua) and the
-- descriptor's rowsForPage keeps only that feed's rows (settings/OptionsSetup.lua), so the CLI, the
-- resets and the Defaults reach every feed as ordinary rows. One page-wide row (no `feed`) closes the
-- set: hiding Blizzard's alert toasts, drawn under every feed's General tab (F28, options-ui-§14).
--
-- `group` is the TAB (options-ui-§13): General, Layout, Style, Motion, Countdown, Behavior (F28; the Presets tab
-- between General and Layout draws no row of its own, settings/PanelToasts.lua). Behavior's four subsections
-- run Kinds on this feed, Details, Highlights and sounds, On screen. Every row's default
-- READS defaults/Profile.lua (savedvariables-§2), and every write sends SETTINGS_CHANGED `toasts`,
-- which the gain feed, the feeds and the alert hiding all hear.
--
-- COMPOSED BLOCKS (options-ui-§16/§17): the background swatch and the gradient end are O.ColorPair,
-- the border O.BorderGroup on the bar family, the text O.FontGroup with From skin flags. Each color
-- a skin describes carries its `<key>FromSkin` companion. The kind colors are a palette (one color
-- per kind, options-ui-§17's exemption): a swatch and a From skin companion, no class color. No
-- color swatch is ever disabled (anti-pattern #74).

local PAGE = "Toasts"
-- The library's icon crop, the Icon crop slider's floor (Core's ICON_CROP, 0.08; skinning-§11, R11).
local CoreLib = LibStub and LibStub("LibKa0s-Core-1.0", true)
local ICON_CROP = CoreLib and tonumber(CoreLib.ICON_CROP) or 0.08
ST.PAGE = PAGE
-- F28 (options-ui-§13/§14): General first, holding the switch, the placement and the acts; then the
-- Layout tab, its one row drawn by the page's layout editor (N3.3b, settings/PanelToastLayout.lua).
ST.TABS = { "General", "Layout", "Style", "Motion", "Countdown", "Behavior" }

-- One SETTINGS_CHANGED "toasts" per act: a write inside a bulk bracket (Reset feed, the page
-- Defaults, Reset style to skin, the slash resets) only marks it owed, and the outermost close sends
-- it once (ST.FlushChanged, after the Options and Slash descriptors' bulkEnd and the page's own acts), so a sweep of the rows costs one re-snapshot of the gain
-- feed and one Refresh() per feed rather than one per row.
local owed = false

local function send()
  if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "toasts") end
end

local function changed()
  local R = NS.SchemaRuntime
  if R and R.InBulk and R.InBulk() then owed = true; return end
  send()
end

--- The owed SETTINGS_CHANGED "toasts", sent once; nothing when none is owed or a bracket is still open.
function ST.FlushChanged()
  local R = NS.SchemaRuntime
  if not owed or (R and R.InBulk and R.InBulk()) then return end
  owed = false
  send()
end

local function prefix(fid) return "settings.toasts.feeds." .. fid .. "." end
ST.Prefix = prefix

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end

--- The shipped default of `leaf` (dotted) on feed `fid`, a copy for a table.
local function default(fid, leaf)
  local v = PD.settings.toasts.feeds[fid]
  for part in leaf:gmatch("[^%.]+") do
    if type(v) ~= "table" then return nil end
    v = v[part]
  end
  return copy(v)
end

-- The host's widget word, declarative (docs/schema.md): a media picker, a dropdown, else by type.
local WIDGET = { bool = "CheckBox", number = "Slider", string = "EditBox", color = "ColorPicker", table = "MultiCheck" }
local function widgetOf(row)
  if row.dialogControl and row.dialogControl ~= "EditBox" then return "MediaPicker" end
  if row.values then return "Dropdown" end
  return WIDGET[row.type]
end

--- Every field a Toasts row shares, stamped onto a hand-written or a composed row alike.
local function finish(row, fid)
  row.page = PAGE
  row.feed = fid
  row.onChange = row.onChange or changed
  row.widget = row.widget or widgetOf(row)
  return row
end

local function sounds()
  local lsm = O.LSMValues("sound")
  return function()
    local out = { [""] = "None" }
    for k, v in pairs(lsm() or {}) do out[k] = v end
    return out
  end
end

-- ── the per-feed builder ─────────────────────────────────────────────────────────────────────

-- The unit a label names in its last parenthesis ("Width (px)"), after its number in a sentence.
local UNITS = { px = " px", seconds = " seconds" }

--- `row`'s default as the panel shows it: on or off, the list's own label, a percent, or the number with
--- the label's unit. nil for a color (its swatch shows it) and a table.
local function defaultWord(row)
  local v = row.default
  if type(v) == "boolean" then return v and "on" or "off" end
  if type(row.values) == "table" then
    for _, o in ipairs(row.values) do
      -- "Poor and above", in the quality's color, is said as "Poor".
      if o.value == v then return (o.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub(" and above$", "")) end
    end
  end
  if type(v) == "string" then return v == "" and "None" or v end
  if type(v) ~= "number" then return nil end
  if row.isPercent then return ("%d%%"):format(v * 100 + 0.5) end
  return ("%g"):format(v) .. (UNITS[row.label:match("%((%a+)[^()]*%)$") or ""] or "")
end

--- `spec` with its tooltip finished (options-ui-§32): what the row does, "Default: <value>.", then `needs`,
--- the row's own tail. The default is read off the row, since each feed ships with its own.
local function described(spec)
  local word = spec.said or defaultWord(spec)
  spec.tooltip = spec.tooltip .. (word and " Default: " .. word .. "." or "") .. (spec.needs and " " .. spec.needs or "")
  spec.needs, spec.said = nil, nil
  return spec
end

--- One hand-written row of feed `fid`: `spec` carries the leaf and the row's own fields.
local function row(fid, group, subgroup, leaf, spec)
  spec.path = prefix(fid) .. leaf
  spec.default = default(fid, leaf)
  spec.group, spec.subgroup = group, subgroup
  return finish(described(spec), fid)
end

local function add(out, rows, fid)
  for _, r in ipairs(rows) do out[#out + 1] = finish(r, fid) end
end

local function generalRows(out, fid)
  local P = prefix(fid)
  local function r(sub, leaf, spec) out[#out + 1] = row(fid, "General", sub, leaf, spec) end
  r(nil, "enabled", { type = "bool", label = "Enable this feed",
    tooltip = "Show this feed. Off, it draws nothing, and gains it would show are not watched for it." })
  r("Placement", "slot", { type = "string", values = C.TOAST_SLOT_OPTIONS, solo = true, label = "Screen slot",
    tooltip = "One of nine places on screen; the X and Y offsets move it from there. Picking a slot sets its "
      .. "growth direction and clears both offsets.",
    onChange = function(v)
      local grow = C.TOAST_SLOT_GROW[v]
      -- A drag's drop writes the slot with its own nudge and keeps the grow (F11): no reset then.
      if grow and not ST.dropping and NS.Schema and NS.Schema.SetMany then
        NS.Schema:SetMany({ { path = P .. "grow", value = grow }, { path = P .. "x", value = 0 },
                            { path = P .. "y", value = 0 } })
      end
      changed()
    end })
  r("Placement", "x", { type = "number", min = -C.TOAST_NUDGE_MAX, max = C.TOAST_NUDGE_MAX, step = 1,
    label = "X offset (px)",
    tooltip = "Horizontal offset from the slot, in pixels. Dragging the unlocked feed writes this." })
  r("Placement", "y", { type = "number", min = -C.TOAST_NUDGE_MAX, max = C.TOAST_NUDGE_MAX, step = 1,
    label = "Y offset (px)",
    tooltip = "Vertical offset from the slot, in pixels. Dragging the unlocked feed writes this." })
  r("Placement", "grow", { type = "string", values = C.TOAST_GROW_OPTIONS, label = "Growth direction",
    tooltip = "Which way older toasts move as new ones arrive. The newest is always nearest the slot." })
  r("Placement", "align", { type = "string", values = C.TOAST_SIDE_OPTIONS, label = "Text alignment",
    tooltip = "The side each line of text sits on. Right flips each line." })
  r("Placement", "iconSide", { type = "string", values = C.TOAST_SIDE_OPTIONS, label = "Icon side",
    tooltip = "The side of the toast the icon sits on." })
  -- F28: the toast's width and the gap between toasts are placement, on General.
  r("Placement", "width", { type = "number", min = 200, max = 600, step = 1, label = "Width (px)",
    tooltip = "Width of each toast, in pixels." })
  r("Placement", "gap", { type = "number", min = 0, max = 24, step = 1, label = "Toast spacing (px)",
    tooltip = "Gap between the toasts, in pixels." })
end

-- The kind toggles, in the settings order (C.TOAST_KIND_KEYS' leaves), with their labels.
local KINDS = {
  { "item", "Items" }, { "money", "Money" }, { "currency", "Currencies" }, { "reputation", "Reputation" },
  { "appearance", "Appearances" }, { "xp", "Experience" }, { "skill", "Skill-ups" },
}
-- The same labels by leaf, for the Presets tab's What it sets lines (settings/PanelToastPresets.lua).
ST.KIND_LABEL = {}
for _, k in ipairs(KINDS) do ST.KIND_LABEL[k[1]] = k[2] end
-- The Appearances kind and the New appearances highlight rows serve the toasts' appearances, on
-- both clients (#43, F43).
local APPEARANCE_CLIENTS = C.FEATURE_CLIENTS.toastAppearances

-- The New appearances glow: an appearance toast for a look new to the collection on both clients, and
-- an item whose look is uncollected on Retail only, where the check reads the transmog collection
-- (Compat.IsUncollectedLook, C.FEATURE.appearances): the tooltip names what this client draws.
local APPEARANCE_TIP = C.FEATURE.appearances
  and "Glow on an item whose appearance you do not have yet, and on an appearance toast for a look new to "
    .. "your collection."
  or "Glow on an appearance toast for a look new to your collection."

-- The four highlights: leaf, label, tooltip, and whether the row is the appearances' (APPEARANCE_CLIENTS).
local HIGHLIGHTS = {
  { "mount", "Mounts", "Glow on a mount you loot." },
  { "legendary", "Legendaries", "Glow on a legendary item." },
  { "upgrade", "Upgrades", "Glow on an item above what you wear in its slot, of an armor type you wear." },
  { "appearance", "New appearances", APPEARANCE_TIP, true },
}

-- A row that matters only while the boolean at `path` is on (options-ui-§22: disabledIf, never
-- shownWhen, for a boolean parent).
local function off(path)
  return function() return not (NS.Schema and NS.Schema:Get(path) == true) end
end

local function contentRows(out, fid)
  local P = prefix(fid)
  -- F28: what a feed shows (kinds, details, highlights) is its Behavior tab's first part.
  local function r(sub, leaf, spec) out[#out + 1] = row(fid, "Behavior", sub, leaf, spec) end
  for _, k in ipairs(KINDS) do
    r("Kinds on this feed", "kinds." .. k[1], { type = "bool", label = k[2],
      tooltip = "Show " .. k[2]:lower() .. " on this feed.",
      clients = k[1] == "appearance" and APPEARANCE_CLIENTS or nil })
  end
  -- Dependent on a boolean, so disabledIf, never shownWhen (options-ui-§22).
  r("Details", "price", { type = "string", values = C.TOAST_PRICE_OPTIONS, solo = true, label = "Prices",
    tooltip = "The value line on item toasts. AH needs a pricing addon, and Enable AH pricing with a price "
      .. "source ticked (the General page > AH price). Highest is the larger of the two.", needs = "Needs Items.",
    disabledIf = off(P .. "kinds.item") })
  r("Details", "ilvl", { type = "bool", label = "Show item level",
    tooltip = "Draw the item level over the icon of gear." })
  r("Details", "counts", { type = "bool", label = "Show how many you hold",
    tooltip = "How many you now hold in your bags and bank"
      .. (C.FEATURE.warbandBank and ", and the warband bank" or "") .. "." })
  r("Details", "source", { type = "bool", label = "Show the source",
    tooltip = "Where the gain came from: a kill, a quest, a vendor." })
  r("Details", "minQuality", { type = "number", values = C.QUALITY_OPTIONS, label = "Minimum toast quality",
    tooltip = "Items below this never toast here. Recording is not changed." })
  -- Host-drawn (settings/PanelToasts.lua, the Details subsection's afterSubgroup hook), the same set
  -- picker as settings.excludedSources: type = "table" draws nothing on the generic path. LAST of
  -- its subsection, so the hook lands it where the row would sit.
  local hide = row(fid, "Behavior", "Details", "hideSources", { type = "table", widget = "MultiCheck",
    wide = true, invert = false, values = C.SOURCE_OPTIONS, label = "Hide sources", said = "none ticked",
    tooltip = "Gains from a ticked source never toast on this feed. Recording is not changed.",
    -- Each box's own tooltip (settings/Panel.lua makeMultiCheck).
    boxTooltip = "Gains from this source never toast on this feed. Recording is not changed. Default: off." })
  hide.default = {}
  out[#out + 1] = hide
  local snd = sounds()
  for _, h in ipairs(HIGHLIGHTS) do
    local clients = h[4] and APPEARANCE_CLIENTS or nil
    r("Highlights and sounds", "hl." .. h[1], { type = "bool", label = h[2], tooltip = h[3], clients = clients })
    r("Highlights and sounds", "hl." .. h[1] .. "Sound", { type = "string", dialogControl = "Ka0sMedia_Sound",
      values = snd, label = "Sound", clients = clients,
      tooltip = "Played when this highlight shows, at most once a second per feed. None plays nothing.",
      needs = "Needs " .. h[2] .. ".",
      disabledIf = off(P .. "hl." .. h[1]) })
  end
  r("Highlights and sounds", "soundChannel", { type = "string", values = C.SOUND_CHANNELS, solo = true,
    label = "Sound channel", tooltip = "The game's volume slider the sound follows." })
end

--- The leaf -> shipped default map the composers take, for the leaves named.
local function defaultsOf(fid, leaves)
  local d = {}
  for _, leaf in ipairs(leaves) do d[leaf] = default(fid, leaf) end
  return d
end

local function backgroundRows(out, fid)
  local P = prefix(fid)
  local base = { prefix = P, page = PAGE, group = "Style", subgroup = "Background" }
  local function spec(over)
    local s = {}
    for k, v in pairs(base) do s[k] = v end
    for k, v in pairs(over) do s[k] = v end
    return s
  end
  add(out, O.ColorPair(spec{ key = "bgColor", label = "Background color",
    defaults = defaultsOf(fid, { "bgColor", "useClassColorBgColor", "bgColorFromSkin" }),
    extra = { described{ path = P .. "bgType", type = "string", values = C.TOAST_BG_TYPE_OPTIONS, label = "Background type",
      default = default(fid, "bgType"), disabledIf = P .. "bgColorFromSkin",
      tooltip = "How the background is filled. Not read while Use the skin's color is on." } } }), fid)
  -- The gradient's second stop: a swatch of its own, so its own class companion (options-ui-§17).
  -- No From skin companion: the first one rules the whole fill (LibKa0s-Feed-1.0's style).
  local gradient = { path = P .. "bgType", equals = "gradient" }
  local second = O.ColorPair(spec{ key = "bgColor2", label = "Gradient end color", fromSkin = false,
    defaults = defaultsOf(fid, { "bgColor2", "useClassColorBgColor2" }) })
  for _, r in ipairs(second) do r.shownWhen = gradient end
  add(out, second, fid)
  out[#out + 1] = row(fid, "Style", "Background", "bgTexture", { type = "string",
    dialogControl = "Ka0sMedia_Background", values = O.LSMValues("background"), label = "Background texture",
    tooltip = "The picture the background is filled with.", shownWhen = { path = P .. "bgType", equals = "texture" } })
end

--- The layouts row's validate: kind -> a table (ToastLayout.Normalize cleans the inside on read).
function ST.ValidLayouts(v)
  if type(v) ~= "table" then return false end
  for k, l in pairs(v) do
    if type(k) ~= "string" or type(l) ~= "table" then return false end
  end
  return true
end

-- The Icon subsection (#43, F47), shared by every toast icon on the feed: Show icon, then Use the item's
-- icon (#57), Size, Icon crop and Icon opacity, grayed while it is off (options-ui-§22), then the canonical border block (options-ui-§16) on
-- the `icon…` leaves (`keys`), following the skin's icon border family (`fromSkin = "icon"`: the style
-- companion governs the thickness too), with Use the quality color after it. The block itself stays
-- live under Show icon off, as the Countdown tab's bar block does under its switch.
local function iconRows(out, fid)
  local P = prefix(fid)
  local function needsIcon(leaf, s)
    s.disabledIf = off(P .. "iconShow")
    s.needs = "Needs Show icon."
    out[#out + 1] = row(fid, "Style", "Icon", leaf, s)
  end
  out[#out + 1] = row(fid, "Style", "Icon", "iconShow", { type = "bool", label = "Show icon",
    tooltip = "Draw each toast's icon. Off, no icon is drawn and the text takes its width." })
  needsIcon("itemIcon", { type = "bool", label = "Use the item's icon",
    tooltip = "Item and appearance toasts show the item's own icon. Off, an item shows a bag and an appearance "
      .. "its kind's icon." })
  needsIcon("iconSize", { type = "number", min = 16, max = 64, step = 1, label = "Icon size (px)",
    tooltip = "Width and height of the icon, in pixels." })
  -- skinning-§11, R11: the slider's floor is the library's crop (8%), below which game icon art never
  -- draws (the Feed floors a stored lower value at draw time, Core.IconFloor), so the slider shows it.
  needsIcon("iconZoom", { type = "number", min = ICON_CROP, max = 0.3, step = 0.01, isPercent = true,
    label = "Icon crop (%)", tooltip = "How much of the icon's edge is cropped away, on every side. Never below 8%, "
      .. "so the game art's own edge never shows." })
  needsIcon("iconAlpha", { type = "number", min = 0, max = 1, step = 0.05, isPercent = true,
    label = "Icon opacity", tooltip = "How opaque the icon is." })
  -- `needs` (OptionsCompose 22, LibKa0s v1.130.0; options-ui-§21): every composed border row ends with
  -- " Needs Show icon.", like the rows above; the extra row writes its own fuller tail.
  add(out, O.BorderGroup{ prefix = P, fromSkin = "icon", page = PAGE, group = "Style", subgroup = "Icon",
    needs = "Show icon",
    keys = { borderStyle = "iconBorderStyle", borderSize = "iconBorderSize", borderColor = "iconBorderColor",
      useClassColorBorder = "useClassColorIconBorder", borderStyleFromSkin = "iconBorderStyleFromSkin",
      borderColorFromSkin = "iconBorderColorFromSkin" },
    defaults = { borderStyle = default(fid, "iconBorderStyle"), borderSize = default(fid, "iconBorderSize"),
      borderColor = default(fid, "iconBorderColor"), useClassColorBorder = default(fid, "useClassColorIconBorder"),
      borderStyleFromSkin = default(fid, "iconBorderStyleFromSkin"),
      borderColorFromSkin = default(fid, "iconBorderColorFromSkin") },
    extra = { described{ path = P .. "iconBorderByQuality", type = "bool", label = "Use the quality color",
      default = default(fid, "iconBorderByQuality"),
      -- Read only on the icon's own edge (options-ui-§22): grayed while the icon or the skin's border is.
      disabledIf = function()
        return off(P .. "iconShow")() or NS.Schema:Get(P .. "iconBorderStyleFromSkin") ~= false
      end,
      tooltip = "Item, currency and appearance toasts edge their icon in their quality's color; it wins over the "
        .. "class color.", needs = "Needs Show icon on and Use the skin's border off." } } }, fid)
end

local function styleRows(out, fid)
  local P = prefix(fid)
  backgroundRows(out, fid)
  add(out, O.BorderGroup{ prefix = P, fromSkin = "bar", page = PAGE, group = "Style", subgroup = "Border",
    defaults = defaultsOf(fid, { "borderStyle", "borderSize", "borderColor", "useClassColorBorder",
      "borderStyleFromSkin", "borderColorFromSkin" }),
    extra = { described{ path = P .. "borderByQuality", type = "bool", label = "Use the quality color",
      default = default(fid, "borderByQuality"),
      tooltip = "Item and currency toasts take their quality's color; it wins over the class color." } } }, fid)
  add(out, O.FontGroup{ prefix = P, fromSkin = true, flagsFromSkin = true, page = PAGE, group = "Style",
    subgroup = "Text",
    defaults = defaultsOf(fid, { "font", "fontSize", "fontColor", "useClassColorFont", "fontFlags", "fontShadow",
      "fontFromSkin", "fontColorFromSkin", "fontShadowFromSkin" }),
    extra = { described{ path = P .. "fontSize2", type = "number", min = 8, max = 24, step = 1, label = "Secondary font size",
      default = default(fid, "fontSize2"), tooltip = "Height of every line under the title, in points." } } }, fid)
  local function r(sub, leaf, s) out[#out + 1] = row(fid, "Style", sub, leaf, s) end
  iconRows(out, fid)
  r("Size", "rowHeight", { type = "number", min = 24, max = 96, step = 1, label = "Row height (px)",
    tooltip = "The least height of a toast, in pixels. One with more lines is taller." })
  r("Size", "padding", { type = "number", min = 0, max = 16, step = 1, label = "Padding (px)",
    tooltip = "Space inside each toast's edge, in pixels." })
  for _, k in ipairs({ { "xp", "Experience" }, { "rep", "Reputation" }, { "skill", "Skill-ups" } }) do
    r("Kind colors", "colors." .. k[1], { type = "color", hasAlpha = true, startsLine = true, label = k[2],
      tooltip = "The color of " .. k[2]:lower() .. " toasts' title. Not read while Use the skin's color is on." })
    r("Kind colors", "colors." .. k[1] .. "FromSkin", { type = "bool", label = "Use the skin's color",
      tooltip = "Draw this kind in the skin's color for it. The swatch beside it is not read while this is on." })
  end
end

local function motionRows(out, fid)
  local P = prefix(fid)
  local function r(leaf, s) out[#out + 1] = row(fid, "Motion", nil, leaf, s) end
  local entering = { path = P .. "enter", equals = { "fade", "right", "left", "up", "down" } }
  r("enter", { type = "string", values = C.TOAST_ENTER_OPTIONS, label = "Enter",
    tooltip = "How a new toast arrives." })
  r("enterTime", { type = "number", min = 0, max = 1, step = 0.05, label = "Enter duration (seconds)",
    tooltip = "How long the arrival takes.", shownWhen = entering })
  r("hold", { type = "number", min = 1, max = 30, step = 0.5, label = "Hold duration (seconds)",
    tooltip = "How long a toast stays before it fades. A repeat starts it again." })
  r("exit", { type = "string", values = C.TOAST_EXIT_OPTIONS, label = "Exit",
    tooltip = "How a toast leaves when its hold ends, or when it is dismissed." })
  r("fade", { type = "number", min = 0, max = 5, step = 0.1, label = "Exit duration (seconds)",
    tooltip = "How long the exit takes.", shownWhen = { path = P .. "exit", equals = { "fade", "right", "left", "up", "down" } } })
  r("pulse", { type = "bool", label = "Pulse when a count rises",
    tooltip = "A toast that takes a repeat pulses once." })
  r("smooth", { type = "bool", label = "Slide rows smoothly when they move",
    tooltip = "Older toasts glide to their new place instead of jumping." })
end

-- The Countdown tab (feedback round F25): the bar's switch (moved from Motion), the canonical bar
-- block (options-ui-§16: texture, opacity, color, class color, the skin's companions), the bar's
-- shape, and its track (O.ColorPair, options-ui-§17). The shape rows gray while the bar is off
-- (options-ui-§22); no swatch is ever disabled (anti-pattern #74).
local function countdownRows(out, fid)
  local P = prefix(fid)
  out[#out + 1] = row(fid, "Countdown", nil, "timerBar", { type = "bool", label = "Show the countdown bar",
    tooltip = "A bar on each toast that runs down until it fades." })
  -- `needs` (OptionsCompose 22; options-ui-§21): the bar block draws nothing without the bar, so each
  -- composed row ends with its tail, like the shape rows below.
  add(out, O.BarGroup{ prefix = P, page = PAGE, group = "Countdown", subgroup = "Bar", hasAlpha = true,
    needs = "Show the countdown bar",
    defaults = defaultsOf(fid, { "barTexture", "barAlpha", "barColor", "useClassColorBar", "barTextureFromSkin",
      "barColorFromSkin" }) }, fid)
  -- A predicate on the bar being OFF: a string disabledIf grays while its path is on (OptionsWidgets).
  local bar = P .. "timerBar"
  local function barOff() return NS.Schema:Get(bar) == false end
  local function r(sub, leaf, s)
    s.disabledIf = barOff
    s.needs = "Needs Show the countdown bar."
    out[#out + 1] = row(fid, "Countdown", sub, leaf, s)
  end
  r("Shape", "barHeight", { type = "number", min = 1, max = 12, step = 1, label = "Height (px)",
    tooltip = "How thick the bar is." })
  r("Shape", "barPosition", { type = "string", values = C.TOAST_BAR_POSITION_OPTIONS, label = "Edge",
    tooltip = "The toast's edge the bar runs along." })
  r("Shape", "barDirection", { type = "string", values = C.TOAST_BAR_DIRECTION_OPTIONS, label = "Direction",
    tooltip = "Whether the bar shrinks or grows while the toast holds." })
  r("Shape", "barFrom", { type = "string", values = C.TOAST_BAR_FROM_OPTIONS, label = "Side",
    tooltip = "The side the bar is anchored to." })
  r("Track", "barTrack", { type = "bool", label = "Show the background track",
    tooltip = "A dim strip behind the bar across the full width, so the time left reads against the whole." })
  add(out, O.ColorPair{ prefix = P, page = PAGE, group = "Countdown", subgroup = "Track", key = "barTrackColor",
    label = "Track color", hasAlpha = true, needs = "Show the background track",
    defaults = defaultsOf(fid, { "barTrackColor", "useClassColorBarTrackColor", "barTrackColorFromSkin" }) }, fid)
end

-- How the feed behaves on screen: the Behavior tab's fourth subsection, after Highlights and sounds. Each row
-- carries the subgroup, since a row with none would draw under the previous heading (settings rework
-- 2026-12-09, D1; options-ui-§7).
ST.ON_SCREEN_SUBGROUP = "On screen"
local function behaviorRows(out, fid)
  local function r(leaf, s) out[#out + 1] = row(fid, "Behavior", ST.ON_SCREEN_SUBGROUP, leaf, s) end
  r("shown", { type = "number", min = 1, max = C.TOAST_SHOWN_MAX, step = 1, label = "Maximum toasts",
    tooltip = "The most toasts on screen; a new one past it drops the oldest." })
  r("merge", { type = "number", min = 0, max = 10, step = 0.5, label = "Merge repeats within (seconds, 0 = off)",
    tooltip = "How long after a gain a repeat of it adds to its toast instead of showing a new one." })
  r("showInCombat", { type = "bool", label = "Show in combat",
    tooltip = "Show toasts while you are in combat. While it is off, they wait and show when combat ends." })
  r("clickThrough", { type = "bool", label = "Click-through in combat",
    tooltip = "Toasts take no clicks while you are in combat." })
  r("pin", { type = "bool", label = "Pin a row while hovered",
    tooltip = "The whole feed holds still while the pointer is over it." })
  r("hoverTip", { type = "bool", label = "Show tooltip on hover",
    tooltip = "Hovering a toast shows the gain's tooltip beside the feed: the item, the currency or the faction." })
end

-- The Layout tab (F20, F28): the toast layouts (feedback round F16-F19), one whole table per feed,
-- kind -> layout, written whole by the page's layout editor through Schema:Set; drawn by no widget
-- (skipRender, the editor is the tab's host render). Read through ToastModel.LayoutOf, which normalizes.
local function layoutRows(out, fid)
  out[#out + 1] = row(fid, "Layout", nil, "layouts", { type = "table", widget = "LayoutEditor", skipRender = true,
    label = "Toast layouts", tooltip = "Where each toast type draws each piece of text.", validate = ST.ValidLayouts })
end

--- Every row of feed `fid`, in the page's order (the order is the layout).
local function feedRows(fid)
  local out = {}
  generalRows(out, fid)
  layoutRows(out, fid)
  styleRows(out, fid)
  motionRows(out, fid)
  countdownRows(out, fid)
  contentRows(out, fid)
  behaviorRows(out, fid)
  return out
end

-- The one page-wide row: no `feed`, so every feed's General tab draws it (F28), under a heading that says
-- so (toast spec §15.2).
ST.ALERTS_SUBGROUP = "Hide Blizzard alerts (all feeds)"
local function alertRow()
  return described{ path = "settings.toasts.hideAlerts", default = PD.settings.toasts.hideAlerts, type = "bool",
    widget = "CheckBox", page = PAGE, group = "General", subgroup = ST.ALERTS_SUBGROUP,
    label = "Hide loot and money alerts",
    tooltip = "Hide the game's own loot and money pop-ups while a toast feed is enabled. Turned off, with "
      .. "every feed off, or with the addon disabled, they come back.",
    onChange = changed }
end

--- The paths of feed `fid`'s Style companions, `<key>FromSkin`, read off its emitted rows: the
--- set Reset style to skin turns on (D12).
function ST.StyleCompanions(fid)
  local out = {}
  for _, r in ipairs(NS.Schema and NS.Schema.Schema or {}) do
    if r.page == PAGE and r.feed == fid and r.group == "Style" and r.type == "bool"
       and r.path:sub(-8) == "FromSkin" then
      out[#out + 1] = r.path
    end
  end
  return out
end

--- Every Toasts row: the three feeds in C.TOAST_FEEDS order, then the page-wide row. A fresh array
--- (settings/Schema.lua appends it once, at its file load).
function ST.Rows()
  local out = {}
  for _, fid in ipairs(C.TOAST_FEEDS) do
    for _, r in ipairs(feedRows(fid)) do out[#out + 1] = r end
  end
  out[#out + 1] = alertRow()
  return out
end
