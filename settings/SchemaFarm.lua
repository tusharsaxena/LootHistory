local _, NS = ...
NS.SchemaFarm = NS.SchemaFarm or {}
local SF = NS.SchemaFarm
local C = NS.Constants
-- Load-time reads: defaults/ loads above this file, and settings/Schema.lua below it appends SF.Rows()
-- beside the Toasts rows, before its runtime is built (LootHistory.toc).
local PD = NS.defaults.profile
local GD = NS.defaults.global

-- The Farm page's rows (#39, farm spec docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §9.2;
-- D23). Three tabs, General first (options-ui-§13/§14): how the session counts and keeps, and the farm
-- panel; then when a session starts by itself (LH#61) or is offered on entering an instance (D37); then
-- which activity lines the panel and the summary draw.
-- Every row's default READS defaults/Profile.lua, or defaults/Global.lua for the account-wide cap
-- (savedvariables-§2), and every write sends SETTINGS_CHANGED `farm`, which the companion panel, the
-- Details window, the Farm tab and the instance offer (modules/FarmOffer.lua) hear.
--
-- `settings.farm.keep` is ACCOUNT-WIDE (D18, the D6 reasoning): it deletes saved sessions every
-- profile shares, so its own get/set read and write `global.farmKeep`, S.RESET_EXEMPT names it, and no
-- profile event, profile reset or page Defaults moves it. Lowering it past what is saved asks first
-- (SF.OnKeepChanged, the `S:OnRetentionChanged` / `ConfirmRetention` shape).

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

-- General is two subjects, so each has its subsection heading (options-ui-§7): how a session counts
-- and how many are kept, then the farm panel (its auto-show, its lock and its HUD basis; settings rework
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
    tooltip = "Stops the clock while you are flagged AFK and starts it again when the flag clears." })
  r(SF.SESSION_SUBGROUP, "idleMinutes", { type = "number", widget = "Slider", min = 0, max = 30, step = 1,
    label = "Pause after idle (minutes, 0 = off)",
    tooltip = "Stops the clock after this many minutes without a gain, and takes those minutes off the "
      .. "clock. Your next gain or Resume starts it again." })
  r(SF.SESSION_SUBGROUP, "keep", { type = "number", widget = "Slider", min = 0, max = 500, step = 10, default = GD.farmKeep,
    label = "Sessions kept per character (0 = all)",
    tooltip = "Account-wide: shared by every profile. When a session finishes, the oldest sessions past "
      .. "this count are deleted, automatic ones first. Lowering it asks first.",
    get = function()
      local g = NS.db and NS.db.global
      return g and g.farmKeep
    end,
    set = function(v)
      local g = NS.db and NS.db.global
      if not g then return end
      if SF._confirmed == nil then SF._confirmed = g.farmKeep end
      g.farmKeep = v
    end,
    onChange = function(v) SF.OnKeepChanged(v) end })
  r(SF.PANEL_SUBGROUP, "showPanelOnStart", { type = "bool", widget = "CheckBox", label = "Show the panel when a session starts",
    tooltip = "Opens the farm panel when you start a session. Sessions that start by themselves follow Open "
      .. "the farm panel too on the Auto start tab. Default: on." })
  -- F30, #50 F67: the farm's own lock, alone over the farm panel and the Session summary and details
  -- windows. Its header's lock mark and `/lh farm lock | unlock` write it, and so does the Master
  -- controls Lock frame row (lock all), whose box redraws when this moves.
  r(SF.PANEL_SUBGROUP, "panel.locked", { type = "bool", widget = "CheckBox", default = PD.settings.farm.panel.locked,
    label = "Lock the farm panel",
    tooltip = "Keep the farm panel and the Session windows where they are. Lock frame (the General "
      .. "page > Master controls) locks every part of the addon at once.",
    onChange = function(v)
      if NS.FarmPanel and NS.FarmPanel.PaintLockMark then NS.FarmPanel:PaintLockMark() end
      if NS.SyncResizeGrips then NS.SyncResizeGrips() end   -- the Details grip hides while locked (R8B-GRIP)
      changed("panel.locked", v)
      if NS.Browser and NS.Browser.RepaintLockAll then NS.Browser.RepaintLockAll() end
    end })
  -- The HUD's Gross / Net switch (feedback round F2): the panel's switch writes this row through
  -- Schema:Set, and the HUD, the Sessions list and the summary all read it. The retired Headline
  -- value (F3) has no row: the HUD shows vendor and AH value side by side, the lists rank by AH value.
  r(SF.PANEL_SUBGROUP, "hudBasis", { type = "string", widget = "Dropdown", values = SF.BASIS_OPTIONS, label = "Show in the HUD",
    tooltip = "Whether the farm panel's Vendor value and Auction value boxes, the Sessions list and the "
      .. "summary take costs off (Net) or not (Gross). The panel's Gross / Net switch sets this too. Net "
      .. "needs Track holdings and losses and Record gold (the General page > Capture)." })
  -- The sessions list's price (#53): its Vendor / AH switch writes this row through Schema:Set, and
  -- its totals, rates, headers and stars read it. With no AH source loaded, an item's AH value is its
  -- vendor price (FarmModel.Totals, F8), so AH never reads lower than Vendor.
  r(SF.PANEL_SUBGROUP, "sessionsPrice", { type = "string", widget = "Dropdown", values = SF.PRICE_OPTIONS,
    label = "Sessions list price",
    tooltip = "Which price the Sessions list values items at: the vendor's, or the auction house's. An "
      .. "item with no AH price counts at its vendor price. The list's Vendor / AH switch sets this too." })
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
-- Farm sessions that start and end by themselves (modules/FarmAutoRules.lua), off as shipped, and the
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
local function kindsOff() return isOff("offer.enabled") and (autoOff() or isOff("auto.instances")) end
SF._autoOff, SF._kindsOff = autoOff, kindsOff   -- tests only

-- The rows: { leaf, label, what it does, its default in words, the tail, disabledIf, slider range }.
SF.AUTO = {
  { SF.WORLD_SUBGROUP, {
    { "auto.enabled", "Start farm sessions automatically", "Starts a farm session when you loot a few times in "
      .. "a short while, and ends it when you stop.", "off" },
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
    { "auto.endIdle", "End after idle (minutes)", "Ends an automatic session after this many minutes without a "
      .. "gain, dated from the last one. 0 never ends it.", "15 minutes", SF.NEEDS_AUTO, autoOff, { 0, 60 } },
    { "auto.shortest", "Shortest automatic session kept (minutes)", "An automatic session in the open world "
      .. "with less time on its clock is not saved. 0 keeps them all. One you finish yourself is always kept.",
      "5 minutes", SF.NEEDS_AUTO, autoOff, { 0, 30 } },
    { "auto.split", "New session in each zone", "Three loots in a row in another zone end an automatic "
      .. "session and start a new one there. Travel alone does not.", "on", SF.NEEDS_AUTO, autoOff },
  } },
  { SF.NOTICE_SUBGROUP, {
    { "auto.notice", "Show a notice", "Shows a small notice when a session starts by itself, with Stop and "
      .. "Open panel on it.", "on", SF.NEEDS_AUTO, autoOff },
    { "auto.noticeSec", "Seconds on screen", "How long the notice stays. It waits while your mouse is over it.",
      "8 seconds", SF.NEEDS_AUTO .. " Needs Show a notice.", noticeOff, { 3, 30 } },
    { "auto.chat", "Say it in chat", "Prints a chat line when an automatic session starts, ends or moves to a "
      .. "new zone.", "on", SF.NEEDS_AUTO, autoOff },
    { "auto.sound", "Play a sound", "Plays a sound when a session starts by itself.", "off", SF.NEEDS_AUTO, autoOff },
    { "auto.panel", "Open the farm panel too", "Opens the farm panel when a session starts by itself.",
      "off", SF.NEEDS_AUTO, autoOff },
  } },
}

local function autoSpec(leaf, label, what, said, needs, disabledIf, range)
  local group, key = leaf:match("^(%a+)%.(%a+)$")
  local spec = { type = "bool", widget = "CheckBox", label = label, default = PD.settings.farm[group][key],
    tooltip = what .. " Default: " .. said .. "." .. (needs and " " .. needs or ""), disabledIf = disabledIf }
  if range then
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
  { "deaths", "Deaths", "Your own deaths." },
}

local function activityRows(out)
  local defaults = PD.settings.farm.activity
  for _, a in ipairs(SF.ACTIVITY) do
    out[#out + 1] = row("Activity", "activity." .. a[1], { type = "bool", widget = "CheckBox",
      default = defaults[a[1]], label = a[2], tooltip = a[3],
      clients = a[4] and C.FEATURE_CLIENTS.appearances or nil })
  end
  out[#out + 1] = row("Activity", "hideZero", { type = "bool", widget = "CheckBox",
    default = farmDefault("hideZero"), label = "Hide lines that read 0",
    tooltip = "The panel and the summary leave out an activity line while it reads 0. The Details window "
      .. "still lists it." })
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

-- ── Sessions kept per character: confirm before a lower cap deletes (§9.2) ───────────────────
--
-- The write still goes through Schema:Set first (architecture-§5); the row's onChange counts what
-- the new cap would drop over every character in the saved store (Farm:CountOverCap) and, when that
-- is anything, raises KA0S_LOOTHISTORY_FARM_TRIM naming the count. Accept trims every character
-- (Farm:OnKeepChanged). Cancel writes the last CONFIRMED cap back, quietly, and says so. With no
-- StaticPopup_Show (headless) it trims at once. `SF._confirmed` is the cap the player last agreed
-- to, seeded by the row's own `set` from the store it is about to overwrite; `restoring` keeps the
-- write-back from raising a second confirm.
local restoring = false
local TRIM_REFUSED = "Trim farm sessions"

local function keepLabel(v)
  if v == 0 then return "all" end
  return tostring(v)
end

local function kept()
  if SF._confirmed == nil then return GD.farmKeep end
  return SF._confirmed
end

--- Write `v` through the seam without re-entering OnKeepChanged, then redraw the settings panel.
local function writeQuietly(v)
  restoring = true
  local ok, err = pcall(NS.Schema.Set, NS.Schema, "settings.farm.keep", v)
  restoring = false
  if not ok then error(err, 0) end
  if NS.Panel and NS.Panel.Refresh then NS.Panel:Refresh() end
end
SF._writeQuietly = writeQuietly   -- tests only

local function sendChanged()
  if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "farm") end
end

--- The keep row's onChange. Trims only once the player has confirmed, or when nothing can ask.
function SF.OnKeepChanged(v)
  if restoring then return end
  local Farm = NS.Farm
  local n = (Farm and v and v > 0) and Farm:CountOverCap(v) or 0
  if n == 0 then SF._confirmed = v; return sendChanged() end
  if NS.SimBlocks(TRIM_REFUSED) then return writeQuietly(kept()) end
  if type(StaticPopup_Show) ~= "function" then
    Farm:OnKeepChanged(v)
    SF._confirmed = v
    return sendChanged()
  end
  StaticPopup_Show("KA0S_LOOTHISTORY_FARM_TRIM", v, n, { keep = v })
end

--- KA0S_LOOTHISTORY_FARM_TRIM's two answers. Accept stores the cap the player agreed to (the store may
--- have moved while the popup was open) and trims to it; cancel restores the last confirmed cap.
function SF.ConfirmKeep(v, accepted)
  if accepted and NS.SimBlocks(TRIM_REFUSED) then return writeQuietly(kept()) end
  if accepted then
    local g = NS.db and NS.db.global
    if g and g.farmKeep ~= v then writeQuietly(v) end
    if NS.Farm then NS.Farm:OnKeepChanged(v) end
    SF._confirmed = v
    return sendChanged()
  end
  local keep = kept()
  writeQuietly(keep)
  NS.Format("sessions kept at %s; no sessions were deleted.", keepLabel(keep))
end

if type(StaticPopupDialogs) == "table" then
  -- %d = the new cap, %d = the saved sessions it deletes. Cancel is not a mere dismissal: it writes
  -- the previous cap back, so the next finish trims nothing either.
  StaticPopupDialogs["KA0S_LOOTHISTORY_FARM_TRIM"] = {
    text = "Keep %d sessions per character? This deletes %d saved sessions.",
    button1 = NS.L["Delete"],
    button2 = NS.L["Cancel"],
    -- The confirm of a settings row's change: an accept that lands in combat is refused through the
    -- library (options-ui-§2) and takes the Cancel path, so the last confirmed cap is back and no
    -- session is deleted.
    OnAccept = function(_, data)
      SF.ConfirmKeep(data.keep, not NS.Options.RefuseInCombat("trim", "farm sessions"))
    end,
    -- A newer value re-shows this popup with reason "override": not the player's Cancel.
    OnCancel = function(_, data, reason)
      if reason == "override" then return end
      SF.ConfirmKeep(data.keep, false)
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
    preferredIndex = 3,
  }
end
