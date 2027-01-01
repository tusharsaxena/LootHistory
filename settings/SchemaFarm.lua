local _, NS = ...
NS.SchemaFarm = NS.SchemaFarm or {}
local SF = NS.SchemaFarm
local C = NS.Constants
-- Load-time reads: defaults/ loads above this file, and settings/Schema.lua below it appends SF.Rows()
-- beside the Toasts rows, before its runtime is built (LootHistory.toc).
local PD = NS.defaults.profile

-- The Farm page's rows (#39, farm spec docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §9.2;
-- D23). Three tabs, General first (options-ui-§13/§14): how the session counts, and the farm
-- panel; then when a session starts by itself (LH#61) or is offered on entering an instance (D37); then
-- which activity lines the panel and the summary draw.
-- Every row's default READS defaults/Profile.lua (savedvariables-§2), and every write sends SETTINGS_CHANGED `farm`, which the companion panel, the
-- Details window, the Farm tab and the instance offer (modules/FarmOffer.lua) hear.

local PAGE = "Farm"
SF.PAGE = PAGE
SF.TABS = { "General", "Auto start", "Activity" }

local function farmDefault(key) return PD.settings.farm[key] end

--- The row's reaction: the session's own (Farm:OnSettingChanged re-arms the idle ticker, resumes an AFK
--- pause), then the one message the farm windows repaint on.
local function changed(leaf, v)
  if NS.Farm and NS.Farm.OnSettingChanged then NS.Farm:OnSettingChanged(leaf, v) end
  if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "farm") end
end

local function row(group, leaf, spec)
  spec.path = "settings.farm." .. leaf
  spec.page, spec.group = PAGE, group
  spec.onChange = spec.onChange or function(v) changed(leaf, v) end
  return spec
end

-- ── General ──────────────────────────────────────────────────────────────────────────────────

SF.BASIS_OPTIONS = { { value = "gross", text = "Gross" }, { value = "net", text = "Net" } }
-- The sessions list's price (#53): Money stays out, the issue's call (the list ranks loot as well as coin).
SF.PRICE_OPTIONS = { { value = "vendor", text = "Vendor" }, { value = "ah", text = "AH" } }
-- The sessions list's grouping (#53): none, by zone (its subzones nested), by day, by week.
SF.GROUP_OPTIONS = { { value = "none", text = "No groups" }, { value = "zone", text = "By zone" },
  { value = "day", text = "By day" }, { value = "week", text = "By week" } }
-- The Details window's Kills tab grouping (LH-FK): modules/FarmKills.lua's GROUP_MODES and labels.
SF.KILLS_GROUP_OPTIONS = { { value = "none", text = "None" }, { value = "mob", text = "Mob" },
  { value = "subzone", text = "Subzone" }, { value = "zone", text = "Zone" }, { value = "block", text = "10-minute block" } }

-- General is two subjects, so each has its subsection heading (options-ui-§7): how a session counts,
-- then the farm panel (its auto-show, its lock and its HUD basis; settings rework
-- 2026-12-09, D5). Each subgroup's rows are declared contiguous.
SF.SESSION_SUBGROUP = "Session"
SF.PANEL_SUBGROUP = "Farm panel"

local function generalRows(out)
  local function r(sub, leaf, spec)
    if spec.default == nil then spec.default = farmDefault(leaf) end
    spec.subgroup = sub
    out[#out + 1] = row("General", leaf, spec)
  end
  r(SF.SESSION_SUBGROUP, "pauseOnAFK", { type = "bool", widget = "CheckBox", label = "Pause when AFK",
    tooltip = "Stops the clock while you are flagged AFK and starts it again when the flag clears. Default: on." })
  r(SF.SESSION_SUBGROUP, "idleMinutes", { type = "number", widget = "Slider", min = 0, max = 30, step = 1,
    label = "Pause after idle (minutes, 0 = off)",
    tooltip = "Stops the clock after this many minutes without a gain, and takes those minutes off the "
      .. "clock. Your next gain or Resume starts it again. Default: 5 minutes." })
  r(SF.PANEL_SUBGROUP, "showPanelOnStart", { type = "bool", widget = "CheckBox", label = "Show the panel when a session starts",
    tooltip = "Opens the farm panel when you start a session. Sessions that start by themselves follow Open "
      .. "the farm panel too on the Auto start tab. Default: on." })
  -- F30, #50 F67: the farm's own lock, alone over the farm panel and the Session summary and details
  -- windows. Its header's lock mark and `/lh farm lock | unlock` write it, and so does the Master
  -- controls Lock frame row (lock all), whose box redraws when this moves.
  r(SF.PANEL_SUBGROUP, "panel.locked", { type = "bool", widget = "CheckBox", default = PD.settings.farm.panel.locked,
    label = "Lock the farm panel",
    tooltip = "Stop the farm panel and the Session windows being dragged or resized. Lock frame on the General "
      .. "page > Master controls locks every part of the addon at once. Default: off.",
    onChange = function(v)
      if NS.FarmPanel and NS.FarmPanel.PaintLockMark then NS.FarmPanel:PaintLockMark() end
      if NS.SyncResizeGrips then NS.SyncResizeGrips() end   -- the Details grip hides while locked (R8B-GRIP)
      changed("panel.locked", v)
      if NS.Browser and NS.Browser.RepaintLockAll then NS.Browser.RepaintLockAll() end
    end })
  -- The HUD's Gross / Net switch (feedback round F2): the panel's switch writes this row through
  -- Schema:Set, and the HUD, the Sessions list and the summary all read it. The retired Headline
  -- value (F3) has no row: the HUD shows vendor and AH value side by side, the lists rank by AH value.
  r(SF.PANEL_SUBGROUP, "hudBasis", { type = "string", widget = "Dropdown", values = SF.BASIS_OPTIONS, label = "Gross or net values",
    tooltip = "Whether the farm panel's Vendor value and Auction value boxes, the Sessions list and the "
      .. "summary take costs off (Net) or not (Gross). The panel's Gross / Net switch sets this too. Net "
      .. "needs Track holdings and losses and Record gold (the General page > Capture). Default: Gross." })
  -- The sessions list's price (#53): its Vendor / AH switch writes this row through Schema:Set, and
  -- its totals, rates, headers and stars read it. With no AH source loaded, an item's AH value is its
  -- vendor price (FarmModel.Totals, F8), so AH never reads lower than Vendor.
  r(SF.PANEL_SUBGROUP, "sessionsPrice", { type = "string", widget = "Dropdown", values = SF.PRICE_OPTIONS,
    label = "Sessions list price",
    tooltip = "Which price the Sessions list values items at: the vendor's, or the auction house's. An "
      .. "item with no AH price counts at its vendor price. The list's Vendor / AH switch sets this too. "
      .. "Default: AH." })
  -- The panel's own display (settings review 2026-12-31): it is the one window that stays up while you
  -- play, so it takes a scale, an opacity and a combat rule of its own. FP:OnChromeChanged applies all three.
  local function display(leaf, spec)
    spec.default = PD.settings.farm.panel[leaf]
    spec.onChange = function(v)
      if NS.FarmPanel and NS.FarmPanel.OnChromeChanged then NS.FarmPanel:OnChromeChanged() end
      changed("panel." .. leaf, v)
    end
    r(SF.PANEL_SUBGROUP, "panel." .. leaf, spec)
  end
  display("scale", { type = "number", widget = "Slider", min = 0.5, max = 2, step = 0.05, label = "Farm panel scale",
    tooltip = "Scales the farm panel. Default: 1. Multiplied by Master scale on the General page > Master controls." })
  display("alpha", { type = "number", widget = "Slider", min = 0.1, max = 1, step = 0.05, isPercent = true,
    label = "Farm panel opacity",
    tooltip = "Opacity of the farm panel. Default: 100%. Multiplied by Master opacity on the General page > "
      .. "Master controls." })
  display("hideInCombat", { type = "bool", widget = "CheckBox", label = "Hide in combat",
    tooltip = "Hide the farm panel in combat. The session keeps running. Default: off." })
  -- The sessions list's grouping (#53): its Group dropdown writes it, so it is a row (architecture-§5),
  -- drawn on the list rather than here.
  r(SF.PANEL_SUBGROUP, "sessionsGroup", { type = "string", widget = "Dropdown", values = SF.GROUP_OPTIONS,
    skipRender = true, label = "Sessions list groups",
    tooltip = "How the Sessions list groups its rows: not at all, by zone with its subzones nested, by day or by week." })
  -- The Details window's Kills tab grouping (LH-FK): its Group by dropdown writes it, so it is a row
  -- (architecture-§5), drawn on the tab rather than here.
  r(SF.PANEL_SUBGROUP, "killsGroup", { type = "string", widget = "Dropdown", values = SF.KILLS_GROUP_OPTIONS,
    skipRender = true, label = "Kills tab groups",
    tooltip = "How the session Details window's Kills tab groups its kills: not at all, by mob, subzone, zone or 10-minute block." })
  -- The farm panel's minimized state (architecture-§5: a control chooses it, so it is a row). Its
  -- control is the panel's own minimize mark and a title-bar double-click (FP:ToggleMinimized), which
  -- write it through Schema:Set; nothing on this page draws it, so it is skipRender.
  r(SF.PANEL_SUBGROUP, "panel.minimized", { type = "bool", widget = "CheckBox", skipRender = true,
    default = PD.settings.farm.panel.minimized, label = "Farm panel minimized",
    tooltip = "Whether the farm panel shows only the headline, the clock and its buttons.",
    onChange = function(v)
      if NS.FarmPanel and NS.FarmPanel.OnMinimizedChanged then NS.FarmPanel:OnMinimizedChanged() end
      changed("panel.minimized", v)
    end })
  -- The session Details window folded to its title bar (MIN-LH; standalone-windows *The minimize
  -- mark*, standard v2.132.0): a row for the same reason, its control the window's own minimize mark
  -- (FD:ToggleFold). The onChange lays the window from it (FD:ApplyFold), then the farm's one message.
  r(SF.PANEL_SUBGROUP, "detailsFolded", { type = "bool", widget = "CheckBox", skipRender = true,
    label = "Session details minimized",
    tooltip = "Whether the session Details window shows only its title bar. Its minimize mark sets it.",
    onChange = function(v)
      if NS.FarmDetails and NS.FarmDetails.ApplyFold then NS.FarmDetails:ApplyFold() end
      changed("detailsFolded", v)
    end })
end

-- ── Auto start (LH#61; the approved board FarmAuto) ──────────────────────────────────────────
--
-- Farm sessions that start and end by themselves (modules/FarmAutoRules.lua), on as shipped, and the
-- instance offer (D37, modules/FarmOffer.lua), which asks in the same four kinds of instance. The
-- offer's rows keep their stored paths; only the tab they draw on moved. Rows draw two to a line, so
-- each list is in the board's reading order. modules/FarmOffer.lua hears the SETTINGS_CHANGED `farm`
-- every write sends and registers or unregisters its two events to match.
--
-- A row that matters only while another is on grays out under it and says so (options-ui-§21, §22). The
-- four kinds serve both features, so they gray only while neither would read them.
SF.AUTO_GROUP = "Auto start"
SF.WORLD_SUBGROUP, SF.OFFER_SUBGROUP = "Out in the world", "Instances"
SF.ENDING_SUBGROUP, SF.NOTICE_SUBGROUP = "Ending", "Notice"
SF.NEEDS_AUTO = "Needs Start farm sessions automatically."
SF.NEEDS_KINDS = "Needs Offer a farm session in instances or Start in instances without asking."

local function isOff(leaf)
  return not (NS.Schema and NS.Schema:Get("settings.farm." .. leaf) == true)
end
local function autoOff() return isOff("auto.enabled") end
local function noticeOff() return autoOff() or isOff("auto.notice") end
local function soundOff() return autoOff() or isOff("auto.sound") end
local function kindsOff() return isOff("offer.enabled") and (autoOff() or isOff("auto.instances")) end
SF._autoOff, SF._kindsOff = autoOff, kindsOff   -- tests only

-- The rows: { leaf, label, what it does, its default in words, the tail, disabledIf, slider range or choices }.
SF.AUTO = {
  { SF.WORLD_SUBGROUP, {
    { "auto.enabled", "Start farm sessions automatically", "Starts a farm session when you loot a few times in "
      .. "a short while, and ends it when you stop.", "on" },
    { "auto.kills", "Kills", "Loot from corpses and Mythic+ chests counts toward starting a session.",
      "on", SF.NEEDS_AUTO, autoOff },
    { "auto.loots", "Loots before starting", "How many loots start a session. Everything you loot in the same "
      .. "second is one loot. The session dates from the first of them.", "3", SF.NEEDS_AUTO, autoOff, { 1, 20 } },
    { "auto.gathering", "Gathering", "Herbs, ore and other gathering nodes count toward starting a session.",
      "on", SF.NEEDS_AUTO, autoOff },
    { "auto.within", "Within (minutes)", "How close together those loots must be.",
      "5 minutes", SF.NEEDS_AUTO, autoOff, { 1, 30 } },
    { "auto.fishing", "Fishing", "Catches count toward starting a session.", "on", SF.NEEDS_AUTO, autoOff },
  } },
  { SF.OFFER_SUBGROUP, {
    { "auto.instances", "Start in instances without asking", "Starts a farm session when you enter an instance "
      .. "of a kind ticked below. A session you started yourself is left alone.", "on", SF.NEEDS_AUTO, autoOff },
    { "offer.enabled", "Offer a farm session in instances", "When you enter a dungeon, raid, delve, scenario, "
      .. "battleground or arena, asks whether to start a farm session, or to end the open one and start a "
      .. "new one. It asks once per instance until you enter another.", "on" },
    { "offer.party", "Dungeons", "Offers or starts sessions in dungeons, Mythic+ and Timewalking included.",
      "on", SF.NEEDS_KINDS, kindsOff },
    { "offer.raid", "Raids", "Offers or starts sessions in raids.", "on", SF.NEEDS_KINDS, kindsOff },
    { "offer.scenario", "Delves and scenarios", "Offers or starts sessions in delves and other scenarios.",
      "on", SF.NEEDS_KINDS, kindsOff },
    { "offer.pvp", "Battlegrounds and arenas", "Offers or starts sessions in battlegrounds and arenas.",
      "on", SF.NEEDS_KINDS, kindsOff },
  } },
  { SF.ENDING_SUBGROUP, {
    { "auto.endIdle", "End after idle (minutes, 0 = never)", "Ends an automatic session after this many minutes without a "
      .. "gain, dated from the last one. 0 never ends it.", "15 minutes", SF.NEEDS_AUTO, autoOff, { 0, 60 } },
    { "auto.shortest", "Minimum session kept (minutes, 0 = all)", "An automatic session in the open world "
      .. "with less time on its clock is not saved. 0 keeps them all. One you finish yourself is always kept.",
      "5 minutes", SF.NEEDS_AUTO, autoOff, { 0, 30 } },
    { "auto.split", "New session in each zone", "Three loots in a row in another zone end an automatic "
      .. "session and start a new one there. Travel alone does not.", "on", SF.NEEDS_AUTO, autoOff },
  } },
  { SF.NOTICE_SUBGROUP, {
    { "auto.notice", "Show a notice", "Shows a small notice when a session starts by itself, with Stop and "
      .. "Open panel on it.", "on", SF.NEEDS_AUTO, autoOff },
    { "auto.noticeSec", "Notice duration (seconds)", "How long the notice stays. It waits while your mouse is over it.",
      "8 seconds", SF.NEEDS_AUTO .. " Needs Show a notice.", noticeOff, { 3, 30 } },
    { "auto.chat", "Say it in chat", "Prints a chat line when an automatic session starts, ends or moves to a "
      .. "new zone.", "on", SF.NEEDS_AUTO, autoOff },
    { "auto.sound", "Play a sound", "Plays a sound when a session starts by itself.", "off", SF.NEEDS_AUTO, autoOff },
    { "auto.soundChannel", "Sound channel", "The game's volume slider the sound follows.", "Master",
      SF.NEEDS_AUTO .. " Needs Play a sound.", soundOff, C.SOUND_CHANNELS },
    { "auto.panel", "Open the farm panel too", "Opens the farm panel when a session starts by itself.",
      "off", SF.NEEDS_AUTO, autoOff },
  } },
}

local function autoSpec(leaf, label, what, said, needs, disabledIf, range)
  local group, key = leaf:match("^(%a+)%.(%a+)$")
  local spec = { type = "bool", widget = "CheckBox", label = label, default = PD.settings.farm[group][key],
    tooltip = what .. " Default: " .. said .. "." .. (needs and " " .. needs or ""), disabledIf = disabledIf }
  if range and type(range[1]) == "table" then
    spec.type, spec.widget, spec.values = "string", "Dropdown", range
  elseif range then
    spec.type, spec.widget = "number", "Slider"
    spec.min, spec.max, spec.step = range[1], range[2], 1
  end
  return spec
end

local function autoRows(out)
  for _, sub in ipairs(SF.AUTO) do
    for _, r in ipairs(sub[2]) do
      local spec = row(SF.AUTO_GROUP, r[1], autoSpec(unpack(r, 1, 7)))
      spec.subgroup = sub[1]
      out[#out + 1] = spec
    end
  end
end

-- ── Activity (§6, D22) ───────────────────────────────────────────────────────────────────────

-- The fourteen lines in the panel's order (modules/FarmModel.lua M.ACTIVITY): key, label, tooltip.
SF.ACTIVITY = {
  { "mobs", "Mobs looted", "Shows the distinct corpses you looted, taken from the loot window. Retail 12.x "
    .. "gives addons no reliable kill count." },
  { "items", "Items looted", "Shows how many items you looted, each stack counted by its size." },
  { "nodes", "Nodes gathered", "Shows the herb, ore and other gathering nodes you looted." },
  { "fish", "Fish caught", "Shows the catches you looted while fishing." },
  { "quests", "Quests turned in", "Shows the quests you turned in." },
  { "questRewards", "Quest rewards", "Shows the rewards quests gave you: items, money and currencies." },
  { "containers", "Containers opened", "Shows the chests, lockboxes and bag items you opened." },
  { "quality", "Drops by quality", "Shows your epic and better drops on the panel. The Details window "
    .. "lists every quality." },
  { "rep", "Reputation gained", "Shows the reputation you gained, less any you lost." },
  { "xp", "Experience gained", "Shows the experience you gained." },
  { "skill", "Skill-ups", "Shows the profession skill-ups you gained." },
  { "looks", "New appearances", "Shows the appearances you collected for the first time.", true },
  { "currency", "Currencies gained", "Shows how much currency you gained, every currency together." },
  { "deaths", "Deaths", "Shows how many times you died." },
}

local function activityRows(out)
  local defaults = PD.settings.farm.activity
  for _, a in ipairs(SF.ACTIVITY) do
    out[#out + 1] = row("Activity", "activity." .. a[1], { type = "bool", widget = "CheckBox",
      default = defaults[a[1]], label = a[2],
      tooltip = a[3] .. " Default: " .. (defaults[a[1]] and "on." or "off."),
      clients = a[4] and C.FEATURE_CLIENTS.appearances or nil })
  end
  out[#out + 1] = row("Activity", "hideZero", { type = "bool", widget = "CheckBox",
    default = farmDefault("hideZero"), label = "Hide lines that read 0",
    tooltip = "The panel and the summary leave out an activity line while it reads 0. The Details window "
      .. "still lists it. Default: off." })
end

--- Every Farm row, General, Auto start, then Activity. A fresh array (settings/Schema.lua appends it once, at its
--- file load).
function SF.Rows()
  local out = {}
  generalRows(out)
  autoRows(out)
  activityRows(out)
  return out
end
