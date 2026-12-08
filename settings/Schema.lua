local _, NS = ...
NS.Schema = NS.Schema or {}
local S = NS.Schema
local C = NS.Constants
local print = NS.Print   -- secret-safe, [LH]-prefixed shared printer (events-frames-taint-§8)

-- The LibKa0s-Options-1.0 instance, for its SCHEMA COMPOSERS only -- no widget, no AceGUI, no
-- state: O.MasterControls is a pure function returning an array of ordinary rows (options-ui-§15).
-- settings/OptionsSetup.lua is listed ABOVE this file in LootHistory.toc precisely so it is here,
-- and on a degraded install it is the no-op stub, whose MasterControls answers no rows at all --
-- which is the same shape every other member of that stub takes (see settings/OptionsSetup.lua).
local O = NS.Options

-- ONE declaration site per shipped value (savedvariables-§2). A row's `default` READS the
-- profile declaration in defaults/Profile.lua rather than restating the literal — the same move
-- `settings.auction.capture` already makes against core/Constants.lua. Two literals for one value is
-- exactly how the AH cascade drifted (LH-R-01); tests/test_schema.lua's "shipped default equals the
-- schema's declared default" case can only catch a drift while two things exist to compare, and it
-- now has nothing to diverge from on these rows. defaults/Profile.lua loads before this file
-- (LootHistory.toc), and every value read here is a scalar, so no row aliases the shipped table.
local PD = NS.defaults.profile
-- The account-wide declarations (defaults/Global.lua, which loads before defaults/Profile.lua): read
-- for the two settings that live there, `retentionDays` (D6) and `rollupRetentionDays`.
local GD = NS.defaults.global

-- One row per setting. Drives AceDB defaults, panel widgets, and slash get/set/list/reset.
-- Paths resolve against the ACTIVE PROFILE, NS.db.profile. Four stored rows live outside it, in
-- the global store, and each owns its storage through its own get/set: the Master controls'
-- `minimap.shown` (the LibDBIcon table, launcher-§3) and the History tab's `settings.retentionDays`
-- (`global.retentionDays`, owner decision D6: the setting that governs recorded data stays
-- account-wide, so no profile event can change what the prune deletes),
-- `settings.rollupRetentionDays` (`global.rollupRetentionDays`, the Timeline's rollup, same reason)
-- and the Farm page's `settings.farm.keep` (`global.farmKeep`, D18, settings/SchemaFarm.lua).
--
-- ── page, group, path: three different questions (options-ui-§13) ──────────────────────────────
-- `page`  names the canvas SUBCATEGORY the row is edited on. There are FOUR: "General" (R6
--         deprecated the Filters and AH price sub-pages into it), "Tooltip" (#34b, its rows in
--         settings/SchemaTooltip.lua), "Toasts" (#38, its rows built per feed in
--         settings/SchemaToasts.lua and stamped `feed`) and "Farm" (#39, settings/SchemaFarm.lua).
--         It is what the descriptor's `rowsForPage` matches on (settings/OptionsSetup.lua), with the
--         Toasts banner's feed.
-- `group` names the TAB within that page. settings/Panel.lua partitions the page's rows by group
--         IN DECLARATION ORDER, so the order of this array is the order of the strip and a group's
--         rows MUST be contiguous — a row filed under a group the page has already left would draw
--         its tab a second time.
-- `subgroup` names a SUBSECTION heading inside a tab, for a tab that mixes control types
--         (options-ui-§7). Unlike a group heading it is NOT suppressed under a strip.
-- `path`  is where the value is STORED, and it is allowed to disagree with both. Nothing below
--         moved paths when the tabs were designed: renaming a stored key migrates every saved
--         profile for something nobody can see.
-- Row order within a group drives the two-column pairing (consecutive rows pair two per line), and
-- `solo` breaks a row onto its own line. `wide` forces a full-width row (see settings/Panel.lua).
--
-- ── The row vocabulary is LibKa0s's ────────────────────────────────────────────────────────────
-- `LibKa0s-Slash-1.0` and `LibKa0s-Options-1.0` read a FIXED set of row fields, and an unmapped one
-- is not an error — it is a row that silently vanishes from a page, or a `set` that answers
-- ERR_TYPE. Four names moved when this addon adopted them, and none of the four would have failed
-- loudly:
--   type = "boolean" -> "bool"       the makers and the parser dispatch on "bool"
--   options          -> values       and each entry's `label` is now `text` (core/Constants.lua)
--   soloRow          -> solo         render alone in the left half of its own line
--   panelSkip        -> skipRender   keep the row in the schema, let the host draw it bespoke
-- `tooltip` deliberately did NOT move: the library reads `tooltip` first and its own `desc` second.
-- `widget`, `wide`, `invert`, `sessionOnly`, `fmt`, `get`, `set` and `onChange` stay this addon's.
-- ── The Master controls tab (options-ui-§15) ───────────────────────────────────────────────────
--
-- COMPOSED, never hand-written. `O.MasterControls` emits the canonical rows (nine here) in the
-- canonical order from one declaration, which is what stops nine addons drifting into nine orders; the tab
-- name is the literal `Master controls` and it is simultaneously the rows' `group`, the strip's
-- first label and the `afterGroup` key the closing button pair hangs off (settings/Panel.lua).
--
-- NOT `frameless`. `grep -rn "SetMovable(true)" core modules` finds two frames -- the History
-- window (modules/Browser.lua) and the export modal (modules/Export.lua) -- so every frame-only
-- row applies and none may be omitted.
--
-- `defaults` is passed for the same reason every row below reads `PD.<path>`: ONE declaration site
-- per shipped value (savedvariables-§2). Without it the composer's own literals would be a second
-- copy of five defaults, and tests/test_schema.lua's shipped-equals-declared case would have
-- nothing left to compare.
local MASTER_ROWS, MASTER_AFTER_GROUP = O.MasterControls{
  prefix           = "settings.",
  page             = "General",
  addonName        = "Loot History",
  debugConsolePath = "state.debugConsole",
  -- The History window is a positionable display, so it ships a test mode and this is its switch:
  -- a session-only `Test mode` checkbox on its own line below Lock frame / Debug console
  -- (options-ui-§15, preview-mode; LibKa0s compose minor 6). Verbatim, like the console path.
  testModePath     = "state.testMode",
  -- SIM MODE (LibKa0s compose minor 19, R6-SIM; options-ui-§15). This addon has a simulation, so the
  -- composer draws a session-only `Sim mode` box at `state.sim`, opening the line after Test mode.
  -- The SAME pair the launcher's Sim mode entry carries (core/LauncherSetup.lua), so the box, the
  -- menu entry and `/lh sim` are one act. The row's own get/set are the library's; the seam honors
  -- them as it does the console's. Since R7-SIM the pair reads "sim window shown or sim running", so
  -- the box stays ticked after a tick (the window is open) and an untick stops the sim and closes the
  -- window. modules/Sim.lua's listener refreshes the box when the sim starts or ends from anywhere
  -- else, and NS.WatchSimWindow (core/LauncherSetup.lua) when the window shows or hides.
  isSimMode        = NS.IsSimMode,
  toggleSim        = NS.ToggleSim,
  -- THE HOST'S ONE SENTENCE AFTER THE COMPOSED WORDS (compose minor 9, options-ui-§15; item 020,
  -- LOO-L19). The composer is the only writer of a Master controls row's label and tooltip; the
  -- canonical Test mode text is generic, and `notes` is how this addon says what its test mode
  -- fills. It replaced a host `tooltip` stamped over the composed one, which is the drift XC-04
  -- names.
  notes = {
    locked   = "Locks or unlocks every part at once: the History and export windows, the farm panel with its Session windows, and the toast feeds. It is ticked only while all of them are locked; each part also locks on its own.",
    testMode = "Turns test mode on or off for every part at once: the History window's tabs, the toast feeds, the farm panel and the holdings tooltip. It is ticked only while all of them are on; each part also turns on alone.",
    simMode  = "Ticked while the sim panel is open or a simulation runs. Ticking it is a bare /lh sim: the status line and the sim panel, where you pick a scenario; unticking it stops a running simulation and closes the panel.",
  },
  -- THE MINIMAP BUTTON (launcher-§3, LibKa0s compose minor 7). VERBATIM and unprefixed, like the
  -- two session paths above -- but for a different reason: those live outside the store entirely,
  -- and this one lives in the GLOBAL store, which is where launcher-§3 fixes LibDBIcon's own table.
  -- Every other row lives in the profile under `settings.`; this one sits beside that prefix rather
  -- than under it, and the prefix above must not reach it, because a profile switch must not move
  -- or hide a player's minimap button.
  --
  -- THE ROW PATH IS `minimap.shown`; THE ONE STORED KEY IS `minimap.hide` (launcher-§3, standard
  -- v2.65.0). The CLI path reads in the row's own sense -- `/lh get minimap.shown` answers whether
  -- the button is shown -- while LibDBIcon owns the `hide` boolean underneath, and no `shown` key is
  -- ever stored (anti-pattern #81). The composer emits a bool defaulting to `true` labeled
  -- "Minimap button". The two accessors stamped below are the whole of that inversion, and they are
  -- the only ones: Schema:Get and Schema:Set are this addon's single write seam (options-ui-§1) and
  -- both honor a row's own get/set, so the panel checkbox, `/lh set`, `/lh reset` and `/lh resetall`
  -- all invert once. A row that owns its storage this way is skipped by Register's defaults check.
  --
  -- It REPLACES the "Hide minimap button" checkbox that used to sit on General > Interface under a
  -- `Minimap` subheading. Same stored key, same table, opposite sense, canonical position.
  minimapPath      = "minimap.shown",
  defaults = {
    enabled    = PD.settings.enabled,
    visibility = PD.settings.visibility,
    scale      = PD.settings.scale,
    alpha      = PD.settings.alpha,
    -- The Lock frame row stores nothing (#50, F67): its value is read from the three parts' own
    -- locks, so the composer's default is the literal a fresh profile reads, everything unlocked.
    locked     = false,
    -- Session-only, so there is nothing in defaults/Profile.lua to read it from: the console is
    -- closed at every load and "closed" is `false`. Declared all the same, because a row with no
    -- default is a row `/lh reset` cannot restore and a `Schema:Default` that answers nil.
    debugConsole = false,
    -- Session-only too, and off at every load. `false` is what lets a reset end it: the row walk
    -- behind `/lh resetall` restores each row to this value (options-ui-§15).
    testMode = false,
    -- Session-only as well, and the composer's own default: a reset stops a running sim and never
    -- starts one.
    simMode = false,
  },
  -- Its own button now, over the window geometry carve-out. It used to be folded into the General
  -- page's Defaults handler, where a player asking for "defaults" also got their window recentered
  -- and a player who only wanted it recentered had no way to say so.
  onResetPosition = function()
    if NS.Browser and NS.Browser.ResetWindow then NS.Browser:ResetWindow() end
  end,
  -- options-ui-§12's global reset: confirm first, then the ONE reset act the Defaults button and
  -- `/lh resetall` reach too (Sl:CliResetAll, settings/Slash.lua) -- the active profile back to its
  -- defaults. The loot history is account-wide and outside it; `/lh purge` is its own act.
  onResetAll = function()
    if type(StaticPopup_Show) == "function" then
      StaticPopup_Show("KA0S_LOOTHISTORY_RESETALL")
    elseif NS.Slash and NS.Slash.CliResetAll then
      NS.Slash:CliResetAll()
    end
  end,
}

--- The composer emits DECLARATION; behavior is still the host's.
---
--- Stamped onto the emitted rows by path rather than typed into a second hand-written copy of the
--- block, which is the whole point of composing it: `onChange` (this addon's side-effect hook),
--- `widget` (declarative, read by docs and the row inventory), `fmt` (how the slash CLI prints a
--- value) and the two session-only accessors are fields the library's composer knows nothing
--- about. A path the composer did not emit -- because a future `omit` dropped it -- simply finds
--- no row and stamps nothing.
local function stamp(rows, extras)
  for _, row in ipairs(rows) do
    local add = extras[row.path]
    if add then for k, v in pairs(add) do row[k] = v end end
  end
  return rows
end

--- The reaction to a written `settings.enabled`: the latch first, then the bus. The Master controls
--- row's onChange calls it, and so does the library-less Slash stub's CliSet (settings/Slash.lua),
--- because there the write lands through the seam's writeThrough list, which runs no onChange.
function S.OnEnabledWritten()
  NS.OnEnabledChanged()
  if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "enabled") end
end

stamp(MASTER_ROWS, {
  -- THE ADDON-WIDE SWITCH, and its onChange is where "disabled" stops being a flag somebody reads
  -- and becomes the addon actually standing down (slash-commands-§7). `/lh enable`, `/lh disable`,
  -- `/lh set settings.enabled <bool>` and this checkbox are one write through one seam, so they all
  -- arrive here and there is no second route that skips the latch.
  --
  -- THE LATCH, NOT A BARE STAND-UP: NS.OnEnabledChanged takes or releases the `disabled` HOLD and
  -- lets the latch decide whether that was an edge. A direct StandUp here would resurrect the addon
  -- mid-capture the moment a second hold existed, which is the trap the latch was built for.
  --
  -- The bus message still goes out, and it is not redundant: it is how the hot-path upvalues in
  -- modules/Collector.lua and the Browser's chrome follow a settings write, and `enabled` is a
  -- settings write like any other. It fires SECOND, so a stand-up has rebuilt the subscriptions
  -- before the fan-out reaches them.
  ["settings.enabled"] = {
    widget = "CheckBox",
    onChange = function() S.OnEnabledWritten() end,
  },
  ["settings.visibility"] = {
    widget = "Dropdown",
    onChange = function()
      if NS.Browser and NS.Browser.ApplyVisibility then NS.Browser:ApplyVisibility() end
    end,
  },
  ["settings.scale"] = {
    widget = "Slider", fmt = "%.2fx",   -- scale → "1.00x" in slash list/get (slash-commands-§5)
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "chrome") end
    end,
  },
  ["settings.alpha"] = {
    widget = "Slider",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "chrome") end
    end,
  },
  -- LOCK ALL (#50, F67; owner ruling 2026-12-05). The row owns no storage: its get reads the three
  -- parts and its set writes them, so Register's defaults check skips it and nothing is stored at
  -- `settings.locked` (migration v21 moved a stored value onto History's and the farm's own locks).
  ["settings.locked"] = {
    widget = "CheckBox",
    get = function() return NS.Browser.AllLocked() end,
    set = function(v) NS.Browser.LockAll(v) end,
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "chrome") end
    end,
  },
  -- Session-only (never persisted): its value is the debug console WINDOW's visibility, not the
  -- NS.State.debug logging flag. get/set route to NS.DebugLog (Show/Hide/IsShown); Schema:Set skips
  -- the store write for sessionOnly rows. Mirrors `/lh debug` (no-arg), which toggles the
  -- window too. The composer declares the row and marks it sessionOnly; WHERE the value lives is
  -- this addon's, so the two accessors are stamped here.
  ["state.debugConsole"] = {
    widget = "CheckBox",
    get = function() return NS.DebugLog ~= nil and NS.DebugLog:IsShown() end,
    set = function(v)
      if not NS.DebugLog then return end
      if v then NS.DebugLog:Show() else NS.DebugLog:Hide() end
    end,
  },
  -- THE INVERSION, and it lives HERE rather than as a branch inside Schema:Set, because that is
  -- where every other row's behavior is bound and because a path literal compared inside the seam
  -- is a second place to remember this row exists. The seam (LibKa0s-Schema-1.0, and the host stub
  -- below) reads a path row's own `get`, and hands a path row's own `set` the value instead of
  -- writing it at the path, so the inversion happens once for every entry into the seam.
  --
  -- The row's path and boolean are SHOWN (`minimap.shown`). LibDBIcon's key is HIDDEN. ONE boolean
  -- is stored -- `minimap.hide`, the library's own, which it writes too when the player uses the
  -- button's menu -- and no `shown` key is ever stored beside it: the row path names the sense, not
  -- a key, and a stored copy would be free to disagree (launcher-§3, anti-pattern #81).
  --
  -- `SetShown` writes `hide` a second time with the same value. That is the library's documented
  -- shape and it is deliberate: a caller that drives the button from somewhere else does not have
  -- to remember the inversion. The write above it is what keeps the store right on an install with
  -- no LibKa0s at all, where `NS.Launcher` is nil and there is nothing to call.
  ["minimap.shown"] = {
    widget = "CheckBox",
    get = function()
      local mm = NS.db and NS.db.global and NS.db.global.minimap
      return not (mm and mm.hide)
    end,
    set = function(shown)
      local mm = NS.db and NS.db.global and NS.db.global.minimap
      if mm then mm.hide = not shown end
      if NS.Launcher then NS.Launcher:SetShown(shown) end
    end,
  },
  -- Session-only as well, and "test all" (#50, F68): its value IS BrowserTable:AllTestOn (every part
  -- on: history, toasts, farm, tooltip), never a stored key. The set switches only when the value
  -- differs and goes through BrowserTable:SetAllTestMode, the master act the box, the bare `/lh test`
  -- and the launcher share; that refreshes the panel on every start and stop, so a refused start
  -- (window not allowed on screen, or in combat) redraws the box unticked.
  -- Session-only too (R6-SIM): its value IS NS.IsSimMode(), and its get/set are the composer's own,
  -- built over the launcher's pair (compose minor 19), so only the widget is stamped here.
  ["state.sim"] = { widget = "CheckBox" },
  ["state.testMode"] = {
    widget = "CheckBox",
    -- No `tooltip` here: the words are the composer's, with the host note passed above.
    get = function() return NS.BrowserTable ~= nil and NS.BrowserTable.AllTestOn() end,
    set = function(v)
      local BT = NS.BrowserTable
      if not (BT and BT.SetAllTestMode) then return end
      -- On: only when some part is still off. Off: whenever any part is on, so a reset (whose row walk
      -- writes `false` while the box may already read unticked) ends a part left on alone too.
      if v then
        if not BT.AllTestOn() then BT:SetAllTestMode(true) end
      elseif BT.AnyTestOn() then
        BT:SetAllTestMode(false)
      end
    end,
  },
})

--- The closing button pair's `afterGroup` hook, handed to settings/Panel.lua under the group name
--- the composer used. The GROUP NAME IS THE HOOK KEY: renaming the group detaches the hook and
--- nothing errors, which is why neither end spells the literal twice.
S.MASTER_GROUP     = O.MASTER_GROUP or "Master controls"
S.MasterAfterGroup = MASTER_AFTER_GROUP

local ROWS = {
  -- ── General ▸ Capture ──
  -- What gets recorded. The addon-wide master switch over all of it is NOT here any more: it is
  -- `settings.enabled`, and it moved to the Master controls tab where options-ui-§15 puts it.
  --
  -- CALLED Capture, AND IT WAS CALLED Collection. Ka0s Bank Ledger names the same subject Capture
  -- and its retention tab History; the two addons keep the same shape of record and a player
  -- compares their panels directly, so one subject now carries one name across both. A tab name is
  -- a `group` and never a stored path, so this was a rename and owed no migration
  -- (options-ui-§15).
  --
  -- TWO SUBJECTS, SO TWO SUBSECTION HEADINGS (options-ui-§7; item 020, LOO-L04): `Loot` is what a
  -- loot record keeps, `Ledger` is the holdings ledger. Row order drives the two-column pairing, so
  -- declaration order IS the layout: under Loot, Minimum quality pairs with Exclude quest items (the
  -- two item-level gates) on the first line, Ignore ammunition pairs with Record currency on the
  -- second, Record reputation pairs with Record appearances on the third (Retail; on WoW Forever
  -- the appearances row is dropped by the registry, its `clients`, and Record reputation stands
  -- alone), and the wide source picker lands under them -- every record row obeys that picker, so
  -- they sit together. Under Ledger, Track holdings and
  -- losses pairs with Record gold, the parent left of its dependant. The picker is host-drawn, so
  -- settings/Panel.lua renders this tab in one O.RenderRows call, with Loot's afterSubgroup hook
  -- drawing the picker (RENDER_OPTS there).
  { path = "settings.qualityThreshold", default = PD.settings.qualityThreshold, type = "number", widget = "Dropdown",
    page = "General", group = "Capture", subgroup = "Loot", label = "Minimum quality", values = C.QUALITY_OPTIONS,
    tooltip = "Items at or above this quality get a detailed loot record (source, zone, encounter). " ..
      "Every item is still tracked in the ledger; History hides items below this quality until you " ..
      "pick qualities in its Quality filter.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "quality") end
    end },

  { path = "settings.excludeQuestItems", default = PD.settings.excludeQuestItems, type = "bool", widget = "CheckBox",
    page = "General", group = "Capture", subgroup = "Loot", label = "Exclude quest items",
    tooltip = "Skip items of the Quest type (transient quest objects).",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "questfilter") end
    end },

  { path = "settings.excludeAmmo", default = PD.settings.excludeAmmo, type = "bool", widget = "CheckBox",
    page = "General", group = "Capture", subgroup = "Loot", label = "Ignore ammunition and thrown weapons",
    tooltip = "Skip arrows, bullets and thrown weapons: no loot record and no ledger row for them. " ..
      "On by default on WoW Forever, where every shot spends one.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "ammofilter") end
    end },

  { path = "settings.recordCurrency", default = PD.settings.recordCurrency, type = "bool", widget = "CheckBox",
    page = "General", group = "Capture", subgroup = "Loot", label = "Record currency",
    tooltip = "Record looted currency (Valorstones, crests, etc.) as Type=Currency rows. " ..
      "Obeys Record data from; ignores Minimum quality.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "currency") end
    end },

  -- Unticking it UNREGISTERS the Reputation owner's row (modules/Reputation.lua), never a draw gate.
  { path = "settings.recordReputation", default = PD.settings.recordReputation, type = "bool", widget = "CheckBox",
    page = "General", group = "Capture", subgroup = "Loot", label = "Record reputation",
    tooltip = "Record reputation gains and losses as Type=Reputation rows, with the faction and its standing. " ..
      "Obeys Record data from; losses need Track holdings and losses.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "reputation") end
    end },

  -- Retail only (C.FEATURE_CLIENTS.appearances, clients-§4): the registry drops the row on WoW
  -- Forever, which is not the same as hiding it. Unticking it UNREGISTERS the Appearance owner's two
  -- rows (modules/Appearance.lua), never a draw gate.
  { path = "settings.recordAppearances", default = PD.settings.recordAppearances, type = "bool", widget = "CheckBox",
    clients = C.FEATURE_CLIENTS.appearances,
    page = "General", group = "Capture", subgroup = "Loot", label = "Record appearances",
    tooltip = "Record each appearance you collect as a Type=Appearance row, and its removal (a refund) as a loss. " ..
      "Obeys Record data from; removals need Track holdings and losses.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "appearance") end
    end },

  -- Stored as a set of MUTED sources (excludedSources); the panel renders it inverted
  -- (invert=true) as "Record data from" so a checked box means "record this source". It is the
  -- LAST row of Loot on purpose: it is full-width and host-drawn from the afterSubgroup hook, which
  -- fires after the subgroup's last row is flushed (settings/Panel.lua, RENDER_OPTS).
  { path = "settings.excludedSources", default = {}, type = "table", widget = "MultiCheck",
    wide = true, invert = true,
    page = "General", group = "Capture", subgroup = "Loot", label = "Record data from", values = C.SOURCE_OPTIONS,
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "excludes") end
    end },

  { path = "settings.trackLedger", default = PD.settings.trackLedger, type = "bool", widget = "CheckBox",
    page = "General", group = "Capture", subgroup = "Ledger", label = "Track holdings and losses",
    tooltip = "Keep a ledger of what every character and your " .. C.ACCOUNT.holder:lower() ..
      " holds, and every gain, loss " ..
      "and transfer. Off = record loot gains only, as before.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "ledger") end
    end },

  { path = "settings.recordGold", default = PD.settings.recordGold, type = "bool", widget = "CheckBox",
    page = "General", group = "Capture", subgroup = "Ledger", label = "Record gold",
    tooltip = "Write a History row for every gold gain and loss (loot, vendor, repairs, auction house, " ..
      "mail, guild bank). Holdings keep counting gold either way. Needs Track holdings and losses.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "ledger") end
    end },

  -- ── General ▸ AH price ──
  -- Was its own canvas sub-page until R6 deprecated it into General (options-ui-§13: a Ka0s page
  -- is a strip, and three sub-pages of two tabs each is three strips a player has to find). It is
  -- a TAB now, and the tab body is still the pooled price table settings/PanelAuction.lua draws.
  --
  -- The tab mixes a plain toggle with an eleven-row reorder table. The toggle is the tab's LEADING
  -- MASTER SWITCH and sits unheaded above the one subsection (options-ui-§7, U-05(b); item 020,
  -- LOO-L10): its old one-row "Pricing" heading restated the tab by its stem. "Price sources" is
  -- declared by a row, never drawn by the builder, which keeps the tab list derivable from `group`.
  { path = "settings.auction.enabled", default = PD.settings.auction.enabled, type = "bool",
    widget = "CheckBox",
    page = "General", group = "AH price", label = "Enable AH pricing",
    tooltip = "Gather auction-house prices at loot time from installed pricing addons." },
  -- skipRender: the tab renders this as the unified price table's per-row Enabled checkboxes
  -- (settings/PanelAuction.lua buildAuctionTable) — `capture` is now the single collect+rank flag, not
  -- just "record". The row stays schema-backed so its default resolves and the slash CLI can still
  -- read/write it. widget/options are retained so the CLI can present it as a checklist.
  --
  -- It is also the row that DECLARES the "Price sources" heading. `startSubgroup` runs before the
  -- `skipRender` check, so a row that draws no widget still opens its subsection — which is how
  -- the table below it gets a heading without a builder drawing one (options-ui-§7).
  { path = "settings.auction.capture", default = NS.Constants.AUCTION_CAPTURE_DEFAULT, type = "table",
    widget = "MultiCheck", wide = true, skipRender = true,
    page = "General", group = "AH price", subgroup = "Price sources",
    label = "Collect & rank these prices",
    values = NS.Constants.AUCTION_CAPTURE_OPTIONS },

  -- ── General ▸ Interface ──
  -- How much room the History window's own furniture takes. The addon-WIDE size and opacity are
  -- the Master controls tab's `settings.scale` and `settings.alpha`; `settings.windowScale` below
  -- is the History window's own scale and multiplies on top of them (options-ui-§15). The two size
  -- sliders pair on one line so a reader compares them across rather than down.
  --
  -- TWO SUBJECTS, SO TWO SUBSECTION HEADINGS (options-ui-§7). The tab carried `Window` and
  -- `Minimap` while the minimap row lived here, and dropped both when that row moved to Master
  -- controls (launcher-§3, options-ui-§15): a lone `Window` heading over a tab whose every row is
  -- about the window repeats the tab's own name. The simulator's step delay (the owner's simulator
  -- feedback, 2026-10-23) is a second subject again, so the window rows are `History window` --
  -- named after the window they shape (item 020, LOO-L03), so the heading cannot be read as the
  -- export or copy window -- and the delay is `Simulator`. It lives here rather than on a tab of its own because a one-row tab is what
  -- "no tab holds fewer than two controls" forbids (tests/test_schema.lua).
  { path = "settings.windowScale", default = PD.settings.windowScale, type = "number",
    min = 0.6, max = 1.6, step = 0.05, widget = "Slider",
    -- `step` is not decoration. `SetSliderValues(min, max, row.step or 1)` means a row with no
    -- step declares a step of ONE — on a 0.6..1.6 range that is a slider a player can only drag
    -- to its two ends. Stored values are untouched: the commit path snaps against `row.step or 0`
    -- (no snap when absent), so every scale ever saved is still reachable and still legal.
    fmt = "%.2fx",  -- scale → "1.00x" in slash list/get (slash-commands-§5 value formatting)
    page = "General", group = "Interface", subgroup = "History window", label = "Window scale",
    tooltip = "Scale of the History window. Multiplied by Master scale on General > Master controls.",
    onChange = function(v)
      if NS.Browser and NS.Browser.SetScale then NS.Browser:SetScale(v) end
    end },

  -- Promoted from `local ROW_H = 18` in modules/BrowserTable.lua. The default IS the literal it
  -- replaced, so a player who never touches it sees the table drawn exactly as it always was.
  -- Clamped on read (BrowserTable.rowHeight), because this arrives from SavedVariables and a
  -- hand-edited 400 is a table with one row on it rather than an error.
  { path = "settings.rowHeight", default = PD.settings.rowHeight, type = "number",
    min = 14, max = 28, step = 1, widget = "Slider",
    fmt = "%dpx",
    page = "General", group = "Interface", subgroup = "History window", label = "Row height",
    tooltip = "Height of one row in the History table, in pixels. Lower fits more on screen.",
    onChange = function()
      if NS.BrowserTable and NS.BrowserTable.Bind then NS.BrowserTable:Bind() end
    end },

  -- How many holders the Timeline draws besides its Total (spec §11). The richest holders of the
  -- charted thing win the slots; the Character filter narrows the field first.
  { path = "settings.timelineMaxLines", default = PD.settings.timelineMaxLines, type = "number",
    min = 2, max = 16, step = 1, widget = "Slider", fmt = "%d",
    page = "General", group = "Interface", subgroup = "History window", label = "Timeline lines",
    tooltip = "How many characters the Timeline draws as their own line, besides the Total. "
      .. "The ones holding the most of the charted item, currency or gold are shown first.",
    onChange = function()
      if NS.Timeline and NS.Timeline.RefreshIfShown then NS.Timeline:RefreshIfShown() end
    end },

  -- The History window's Direction default (timeline-ledger spec §7): read when a view that never
  -- stored a `dir` is applied (modules/BrowserViews.lua defaultDirSet), so it lands on Clear or reopen.
  -- A view default for the window, so it sits with the window's rows, beside Timeline lines (item
  -- 020, LOO-L02); it was on History, which is otherwise about how long data is kept.
  { path = "settings.showTransfers", default = PD.settings.showTransfers, type = "bool", widget = "CheckBox",
    page = "General", group = "Interface", subgroup = "History window", label = "Show transfers by default",
    tooltip = "Include transfers (bank deposits, " .. (C.FEATURE.warbandBank and "warband moves, " or "") ..
      "mail to your alts) in History's " ..
      "default Direction filter. Applies the next time the default view is loaded (Clear or reopen).",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "view") end
    end },

  -- History's own lock (#50, F67): the History window and the export modal, and nothing else. The
  -- window's header lock mark and `/lh history lock | unlock` write it; the Master controls Lock
  -- frame row writes it with the farm's and the toasts' locks.
  { path = "settings.windowLocked", default = PD.settings.windowLocked, type = "bool", widget = "CheckBox",
    page = "General", group = "Interface", subgroup = "History window", label = "Lock the History window",
    tooltip = "Keep the History window and the export window where they are. Lock frame on the Master "
      .. "controls tab locks every part of the addon at once.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "chrome") end
      NS.Browser.RepaintLockAll()
    end },

  -- The pace of a playing simulation: the seconds between two steps.
  -- The range and the validator are the simulator host's (modules/Sim.lua, which loads before this
  -- file); the descriptor's `stepDelay` reads the stored value at use, falling back to the default
  -- when it is not one this row takes, so a change applies from the next step. No onChange: nothing
  -- else caches it.
  { path = "settings.sim.stepDelay", default = PD.settings.sim.stepDelay, type = "number",
    min = NS.SimHost.STEP_DELAY_MIN, max = NS.SimHost.STEP_DELAY_MAX, step = NS.SimHost.STEP_DELAY_STEP,
    widget = "Slider", fmt = "%.1fs",
    validate = function(v) return NS.SimHost.ValidStepDelay(v) end,
    page = "General", group = "Interface", subgroup = "Simulator", label = "Simulation step delay (seconds)",
    tooltip = "Paces /lh sim: how many seconds the simulator waits between steps as it plays. "
      .. "A change takes effect from the next step." },

  -- ── General ▸ History ──
  -- What is kept and how to get rid of it. Late on the strip because it is the one a player sets
  -- once and leaves; only the Appearance and Keybindings tabs follow it. Filters, which declares
  -- no rows at all, sits third, after Capture (item 020, LOO-L08). Called
  -- History to match Ka0s Bank Ledger's tab of the same name and the same job — it was
  -- Maintenance, which named the chore rather than the subject. It held ONE stored row until the
  -- ledger added "Show transfers by default", and was the sanctioned exemption from the
  -- two-controls-per-tab rule. The Timeline's rollup retention row made it three stored rows, and
  -- item 020 (LOO-L02) moved Show transfers to Interface, leaving the two keep-for rows: still two,
  -- so tests/test_schema.lua binds every tab by the same rule with no exemption. The rest of the
  -- tab is bespoke -- the live storage readout and "Purge history…" -- controls with no path,
  -- which no partition test can count.
  -- ("Reset Everything" used to be the third; it is the Master controls tab's "Reset all settings"
  -- button now, which is where options-ui-§15 puts the global reset.)
  --
  -- ACCOUNT-WIDE, NOT PER PROFILE (owner decision D6). The history this prunes is shared by every
  -- profile, so the window it is kept for is too: the row's own get/set read and write
  -- `NS.db.global.retentionDays`, and a profile switch, copy or reset never moves it. The CLI path
  -- keeps its `settings.` name, so `/lh set settings.retentionDays <n>` reads as it always did;
  -- S.RESET_EXEMPT maps it to the stored key, and Register's defaults check skips it (it owns its
  -- storage, like `minimap.shown`).
  { path = "settings.retentionDays", default = GD.retentionDays, type = "number", widget = "Dropdown",
    page = "General", group = "History", label = "Keep history for", values = C.RETENTION_OPTIONS,
    tooltip = "Account-wide: shared by every profile. Automatically drop records older than this. "
      .. "'Always' keeps everything. Switching, copying or resetting a profile never changes it.",
    get = function()
      local g = NS.db and NS.db.global
      return g and g.retentionDays
    end,
    set = function(days)
      local g = NS.db and NS.db.global
      if g then g.retentionDays = days end
    end,
    -- Confirm-gated when it would delete anything: S:OnRetentionChanged, below.
    onChange = function(value) S:OnRetentionChanged(value) end },
  -- The Timeline's daily rollup (timeline ledger P3). ACCOUNT-WIDE for the reason retentionDays is
  -- (D6): it governs recorded data every profile shares. No confirm: nothing is deleted on change --
  -- the prune runs once per session from the login deferral (core/LootHistory.lua), so the new
  -- window takes effect at the next login, which the tooltip says.
  { path = "settings.rollupRetentionDays", default = GD.rollupRetentionDays, type = "number",
    widget = "Dropdown", page = "General", group = "History", label = "Keep Timeline history for",
    values = C.ROLLUP_RETENTION_OPTIONS,
    tooltip = "Account-wide: shared by every profile. How long the Timeline keeps its daily balances. "
      .. "'Always' keeps every day. A shorter window is applied at your next login; each line still "
      .. "starts from its last known value.",
    get = function()
      local g = NS.db and NS.db.global
      return g and g.rollupRetentionDays
    end,
    set = function(days)
      local g = NS.db and NS.db.global
      if g then g.rollupRetentionDays = days end
    end },

  -- ── General ▸ Appearance ──
  -- The skin this addon wears (skinning-§3, owner ruling R1: per addon, per profile). The tab is
  -- the library's O.AppearanceTab, which draws both rows as its choice grids, so both carry
  -- `skipRender`; they stay schema rows so the defaults resolve, every reset reaches them, and
  -- `/lh get|set settings.appearance.skin` validates against `values`. Declared after History so
  -- the schema's group order matches the strip: ... Interface, History, Appearance, then the
  -- library's Keybindings, which stays last (options-ui-§20).
  --
  -- Each onChange applies ONLY its own half (core/SkinSetup.lua says why): the tab and another
  -- addon's "Copy to every Ka0s addon" call Skin:SetChoice before they write, so the write is a
  -- no-op, and a bare `/lh set` still repaints. Nothing here sends SETTINGS_CHANGED.
  { path = "settings.appearance.source", default = PD.settings.appearance.source, type = "string",
    widget = "Dropdown", skipRender = true, values = NS.SKIN_SOURCE_OPTIONS,
    page = "General", group = "Appearance", label = "Skin source",
    tooltip = "Where this addon's look comes from: the Ka0s skin chosen below, or EllesmereUI.",
    onChange = function(v) NS.ApplySkinChoice(v, nil) end },
  { path = "settings.appearance.skin", default = PD.settings.appearance.skin, type = "string",
    widget = "Dropdown", skipRender = true, values = NS.SKIN_OPTIONS,
    page = "General", group = "Appearance", label = "Skin",
    tooltip = "The Ka0s skin this addon wears. Changes every window and panel right away.",
    onChange = function(v) NS.ApplySkinChoice(nil, v) end },
  -- The Scope's two exceptions (LibKa0s-Skin-1.0 minor 5), drawn by the same tab as check boxes, so
  -- `skipRender` as well; each onChange applies only its own half, for the reason above.
  { path = "settings.appearance.ignorePanel", default = PD.settings.appearance.ignorePanel, type = "bool",
    widget = "CheckBox", skipRender = true,
    page = "General", group = "Appearance", label = "Ignore settings panel",
    tooltip = "Keep this addon's settings panel in the game's own look. Its windows still wear the skin.",
    onChange = function(v) NS.ApplySkinIgnore(v, nil) end },
  { path = "settings.appearance.ignoreFonts", default = PD.settings.appearance.ignoreFonts, type = "bool",
    widget = "CheckBox", skipRender = true,
    page = "General", group = "Appearance", label = "Ignore fonts",
    tooltip = "Keep every font in this addon as the game draws it. The skin still colors the text.",
    onChange = function(v) NS.ApplySkinIgnore(nil, v) end },
  -- The Font and texture section's two overrides (LibKa0s-Skin-1.0 minor 6), drawn by the same tab
  -- as dropdowns of LibSharedMedia keys, so `skipRender` as well; "" is the skin's own. Declared as
  -- free text, not a Dropdown with `values`: a media pack may register its keys after this file
  -- loads, and `/lh set` takes any key. Each onChange applies its own half.
  { path = "settings.appearance.font", default = PD.settings.appearance.font, type = "string",
    widget = "EditBox", dialogControl = "EditBox", skipRender = true,
    page = "General", group = "Appearance", label = "Font",
    tooltip = "The font this addon's text uses, over the skin's own. Empty keeps the skin's.",
    onChange = function(v) NS.ApplySkinOverride(v, nil) end },
  { path = "settings.appearance.texture", default = PD.settings.appearance.texture, type = "string",
    widget = "EditBox", dialogControl = "EditBox", skipRender = true,
    page = "General", group = "Appearance", label = "Texture",
    tooltip = "The texture this addon's bars use, over the skin's own. Empty keeps the skin's.",
    onChange = function(v) NS.ApplySkinOverride(nil, v) end },
  -- The Font outline (LibKa0s-Skin-1.0 minor 9, ruling D-06), drawn by the same tab as its "Font
  -- outline" dropdown, so `skipRender` as well: where the skin outlines this addon's text. The
  -- library's three modes, in its order; `/lh set` validates against them. Its onChange applies
  -- only its own half.
  { path = "settings.appearance.outline", default = PD.settings.appearance.outline, type = "string",
    widget = "Dropdown", skipRender = true, values = NS.SKIN_OUTLINE_OPTIONS,
    page = "General", group = "Appearance", label = "Font outline",
    tooltip = "Where the skin outlines this addon's text: all of it, its HUD text only, or nowhere.",
    onChange = function(v) NS.ApplySkinOutline(v) end },
  -- The first-run skin picker's memory (NS.MaybeShowSkinPicker, core/SkinSetup.lua): set when the
  -- picker closes, so it shows once per profile. Drawn by nothing; a reset puts it back to false.
  { path = "settings.appearance.pickerSeen", default = PD.settings.appearance.pickerSeen, type = "bool",
    widget = "CheckBox", skipRender = true,
    page = "General", group = "Appearance", label = "Skin picker seen",
    tooltip = "Whether the first-run skin picker was closed on this profile." },
  -- The first-run toast preset picker's memory (#46 F62), the skin picker's twin: set when the picker
  -- closes, so it shows once per profile; schema v20 sets it on every profile stored before it. Drawn
  -- by nothing, and declared on General rather than Toasts so only a profile reset (General's
  -- Defaults, /lh resetall) puts it back to false, never the Toasts page's own Defaults.
  { path = "settings.toasts.presetPickerSeen", default = PD.settings.toasts.presetPickerSeen, type = "bool",
    widget = "CheckBox", skipRender = true,
    page = "General", group = "Appearance", label = "Toast preset picker seen",
    tooltip = "Whether the first-run toast preset picker was closed on this profile." },
}

-- ONE array, Master controls first. The composed block is spliced at the HEAD rather than declared
-- among the rows below because its group has to be the page's FIRST — the strip's order IS this
-- array's order (options-ui-§13/§15).
S.Schema = {}
for _, row in ipairs(MASTER_ROWS) do S.Schema[#S.Schema + 1] = row end
for _, row in ipairs(ROWS)        do S.Schema[#S.Schema + 1] = row end
-- The Tooltip page (#34b, settings/SchemaTooltip.lua, loaded above this file): General then
-- Containers, after General's rows and before the Toasts rows, so `/lh list` follows the sidebar.
for _, row in ipairs(NS.SchemaTooltip.Rows()) do S.Schema[#S.Schema + 1] = row end
-- The Toasts page (#38, settings/SchemaToasts.lua, loaded above this file): one row per feed and
-- setting plus the page-wide alert row, after General's, so General's strip order is untouched.
for _, row in ipairs(NS.SchemaToasts.Rows()) do S.Schema[#S.Schema + 1] = row end
-- The Farm page (#39, settings/SchemaFarm.lua, loaded above this file): General then Activity, after
-- the Toasts rows, so neither earlier page's strip order moves.
for _, row in ipairs(NS.SchemaFarm.Rows()) do S.Schema[#S.Schema + 1] = row end

-- NOTE: `settings.auction.priority` (the ordered cascade selection list) is a carve-out array —
-- NOT a schema row — managed directly by the settings panel UI (R6). See docs/schema.md.
-- NOTE: the debug LOGGING flag (NS.State.debug) is NOT a schema setting — session-only, set via
-- `/lh debug on|off`, always off after a reload. The debug CONSOLE WINDOW's visibility IS the
-- `state.debugConsole` row above: a session-only schema row (rendered in the panel, driven through
-- Schema:Get/Set) whose value lives in the DebugLog window state and is never written to the profile.

-- ── The seam: LibKa0s-Schema-1.0 (architecture-§5, debug-logging-§10) ──────────────────────────
--
-- The runtime behind these rows is the library's: the row registry, the path walks, the single
-- write seam, the bulk bracket and the boot check. What stays here is the DESCRIPTOR -- where a
-- stored row lives, how a line is logged, which row a sweep spares, this addon's refusal words --
-- and the host's own public names, each a one-line delegate, so no call site moved. The panel, the
-- CLI, both descriptors (settings/OptionsSetup.lua, settings/Slash.lua) and the suites all still
-- call NS.Schema:Set / :Get / :FindRow / :Default / :ApplyDefault / .BulkBegin / .BulkEnd.
--
-- THE ORDER OF ONE WRITE is the library's contract, and it is the order this seam always had:
-- refuse an unknown path; validate; store (a row's own `set` with the value as given; nothing for
-- a bare sessionOnly row; otherwise a deep COPY at the path under db.profile, so a reset can never
-- alias the shared default table); inside a bracket, tally; outside one, the `[Set] <path> =
-- <value>` line; then the row's onChange. No `format` is handed over, so the line prints
-- `tostring(value)` exactly as it did, and no `announce`: each row's onChange sends its own
-- SettingsChanged reason.
--
-- A BULK RESET IS ONE LINE (§10): the Defaults button and `/lh resetall` reach the Slash major's
-- bracketed CliResetAll, the per-row line is muted inside the bracket, and the outermost BulkEnd
-- logs `[Set] <act> <scope>: N rows`, N being the rows whose READ-BACK value moved -- never the
-- library's `count`, which includes rows already at their default. A walk that raised part-way
-- still logs its line, marked ` (stopped by an error)`.

--- The rows NO BULK RESET may reach (launcher-§3, standard v2.54.0). Named ONCE, as data.
---
--- The minimap button's visibility is a PER-INSTALLATION DISPLAY PREFERENCE, in the same class
--- as the button POSITION LibDBIcon keeps in the very same table -- not a configuration value a
--- reset is meant to walk back. Nobody has ever wanted *reset my settings* to mean *and put the button back on my
--- minimap*. Its table is GLOBAL (defaults/Global.lua), so *Reset all settings* -- a profile reset
--- -- cannot reach it by construction. The exemption is still stated as a PROPERTY rather than left
--- to that derivation, because a reset that is not the profile reset can reach the row: the seam's
--- ApplyDefault skips it while any bulk bracket is open (the descriptor's `resetExempt` below), and
--- S.ResetProfile leaves it out of the reset's row count. A single `/lh reset minimap.shown` opens
--- no bracket, so the player naming the row still resets it.
---
--- A MAP FROM ROW PATH TO STORED PATH (launcher-§3, standard v2.65.0). The row is `minimap.shown`
--- and the one stored key is `minimap.hide`: the KEYS are what the library's `resetExempt` veto and
--- S.ResetProfile's count test a row's path against, and the VALUE names the one key LibDBIcon
--- stores. No `shown` key is ever stored.
---
--- `settings.retentionDays` is the second entry, for the same structural reason (owner decision
--- D6): it is stored at `global.retentionDays`, outside every profile, so the profile reset cannot
--- reach it, no sweep may either, and S.ResetProfile's count leaves it out. A reset that changed
--- it would change what the prune deletes from the shared history. `/lh reset
--- settings.retentionDays` still resets it, through the same confirm as any change.
---
--- `settings.rollupRetentionDays` is the third, for the same reason as the second.
---
--- `settings.farm.keep` is the fourth (#39, D18): the saved farm sessions' cap, stored at
--- `global.farmKeep`, outside every profile, because lowering it deletes sessions every profile
--- shares. Neither the profile reset nor the Farm page's Defaults moves it; `/lh reset
--- settings.farm.keep` still does, through its confirm (settings/SchemaFarm.lua).
S.RESET_EXEMPT = {
  ["minimap.shown"]               = "minimap.hide",
  ["settings.retentionDays"]       = "retentionDays",
  ["settings.rollupRetentionDays"] = "rollupRetentionDays",
  ["settings.farm.keep"]           = "farmKeep",
}

-- ── The degradation stub ───────────────────────────────────────────────────────────────────────
--
-- WRITE-COMPLETING AND LOG-SILENT (LibKa0s docs/api/Schema/version-2-docs.md, "The degradation
-- stub"; this stub mirrors Schema minor 2). This major is reached by the feature runtime (core/LifecycleSetup.lua's enable switch,
-- BrowserTable's row height) and by host writers that need no other major (the library-less
-- `/lh resetall`, which runs S.ResetProfile below). So without the library, reads, writes, the
-- row's reaction and the sweep veto all still work. The [Set] line and the bracket's tally are not reproduced, because
-- the degraded DebugLog stub discards every line they would feed.
--
-- Minor 2's three additions, as the library has them:
--   * `writeThrough`: the descriptor's list of paths stored WITHOUT a row. The stub reads the same
--     list at `New`, once, into one synthetic `{ path = , writeThrough = true }` per path. A listed
--     path with no row resolves the root (refusing "nowhere to store" without one) and is stored as
--     a copy, with no validate and no onChange; a path that HAS a row always takes the row, and any
--     other row-less path is still "unknown path". This is what lets `settings.enabled` land on this
--     very load, where the Options stub's MasterControls composer is hollow and emits no row.
--   * `SetMany`: the all-or-nothing batch. Every entry is prepared (row or writeThrough path, then
--     validate, then the root) before anything is stored, and the first refusal answers
--     `false, err, nil, index`; then every store, then every onChange. `opts.act` brackets the
--     stores and reactions, so ApplyDefault's sweep veto sees the batch as a sweep.
--   * The instance id: `Get(path, instanceId)` hands it to `row.get`, and `ApplyDefault(row,
--     instanceId)` forwards it to `Set`. Every row in this addon ignores it.
--
-- THIS IS A DELIBERATE, DOCUMENTED DUPLICATION of the library's seam, trimmed from its reference
-- stub (LibKa0s tests/test_schema.lua, `referenceStub`), with refusals in this addon's own words.
-- It runs only when the payload is missing. One difference from the reference, on purpose:
-- `Validate` is the real resolution walk, silent on a healthy schema, rather than "0, 0, 0 and one
-- line". Before the adoption the degraded boot ran this addon's own check and printed nothing, and
-- a new chat line on every degraded login would be a change the player sees.
-- tests/test_surface_parity.lua pins this stub against a live instance and by name.
local function hostSchemaStub()
  local stubLib = {}
  local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
  end
  function stubLib.SplitPath(path)
    local parts = {}
    if path ~= nil then
      for seg in tostring(path):gmatch("[^%.]+") do parts[#parts + 1] = seg end
    end
    return parts
  end
  local function partsOf(p) return type(p) == "table" and p or stubLib.SplitPath(p) end
  function stubLib.Read(root, p, first)
    local parts, node = partsOf(p), root
    first = first or 1
    if type(root) ~= "table" or #parts < first then return nil end
    for i = first, #parts do
      if type(node) ~= "table" then return nil end
      node = node[parts[i]]
    end
    return node
  end
  function stubLib.Write(root, p, value, first)
    local parts, node = partsOf(p), root
    first = first or 1
    if type(root) ~= "table" or #parts < first then return end
    for i = first, #parts - 1 do
      if type(node[parts[i]]) ~= "table" then node[parts[i]] = {} end
      node = node[parts[i]]
    end
    node[parts[#parts]] = value
  end
  function stubLib.SameValue(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do if not stubLib.SameValue(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
  end

  function stubLib:New(d)
    local R, depth = {}, 0
    local rows = d.rows
    -- writeThrough, read once: a later edit to the descriptor's list changes nothing, as in the
    -- library. The synthetic row has no set, validate or onChange, so `prepare` below needs no
    -- branch of its own for it: it is a stored row that nothing validates and nothing reacts to.
    local through = {}
    for _, p in ipairs(type(d.writeThrough) == "table" and d.writeThrough or {}) do
      if type(p) == "string" and p ~= "" then through[p] = { path = p, writeThrough = true } end
    end
    local function say(line) if type(d.print) == "function" then d.print(line) end end
    function R.AllRows() return rows end
    function R.FindRow(path)
      if type(path) ~= "string" then return nil end
      for _, row in ipairs(rows) do
        if type(row) == "table" and row.path == path then return row end
      end
    end
    function R.AddRows(list, at)
      if type(list) ~= "table" then return 0 end
      at = type(at) == "number" and math.floor(at) or #rows + 1
      if at > #rows + 1 then at = #rows + 1 elseif at < 1 then at = 1 end
      for i, row in ipairs(list) do table.insert(rows, at + i - 1, row) end
      return #list
    end
    function R.Reindex() end
    function R.Get(path, instanceId)
      local row = R.FindRow(path)
      if row and type(row.get) == "function" then return row.get(instanceId) end
      if type(path) ~= "string" or (row and row.sessionOnly) then return nil end
      local root, first = d.resolveRoot()
      if type(root) ~= "table" then return nil end
      return stubLib.Read(root, path, first)
    end
    -- The seam's order without its log and tally: refuse, validate, store, react. `prepare` is
    -- every check before the store, shared with SetMany so a batch refuses on exactly the rules a
    -- single write does (the library's own prepareWrite split). It answers `true, plan` or
    -- `false, err` with nothing called but the row's validate.
    local function prepare(path, value)
      local row = R.FindRow(path) or (type(path) == "string" and through[path]) or nil
      if not row then return false, "unknown path: " .. tostring(path) end
      local stored = type(row.set) ~= "function" and not row.sessionOnly
      local root, first
      if stored then root, first = d.resolveRoot() end
      if type(row.validate) == "function" and not row.validate(value) then
        return false, "invalid value"
      end
      if stored and type(root) ~= "table" then return false, "nowhere to store " .. path end
      return true, { row = row, path = path, value = value, stored = stored, root = root, first = first }
    end
    local function store(p)
      if type(p.row.set) == "function" then
        p.row.set(p.value)
      elseif p.stored then
        stubLib.Write(p.root, p.path, copy(p.value), p.first)
      end
    end
    local function react(p)
      if type(p.row.onChange) == "function" then p.row.onChange(p.value) end
    end
    -- The library's third argument, `instanceId`, is dropped: no row in this addon reads one.
    function R.Set(path, value)
      local ok, plan = prepare(path, value)
      if not ok then return false, plan end
      store(plan)
      react(plan)
      return true
    end
    -- Schema minor 2's all-or-nothing batch, log-silent (LibKa0s docs/api/Schema/version-2-docs.md, "The batch: SetMany").
    -- Phase 1 prepares every entry and refuses with `false, err, nil, index` before any store;
    -- then every store, then every onChange, so a reaction reading a sibling row sees the whole
    -- batch. `opts.act` brackets both, so the sweep veto sees the bracket.
    function R.SetMany(entries, opts)
      if type(entries) ~= "table" then entries = {} end
      if type(opts) ~= "table" then opts = {} end
      local plans = {}
      for i, e in ipairs(entries) do
        local ok, plan = false, "unknown path: " .. tostring(e)
        if type(e) == "table" then ok, plan = prepare(e.path, e.value) end
        if not ok then return false, plan, nil, i end
        plans[i] = plan
      end
      local function commit()
        for _, p in ipairs(plans) do store(p) end
        for _, p in ipairs(plans) do react(p) end
      end
      if opts.act ~= nil then R.BulkRun(opts.act, opts.scope, commit) else commit() end
      return true
    end
    function R.Default(path)
      local row = R.FindRow(path)
      return row and copy(row.default)
    end
    function R.ApplyDefault(row, instanceId)
      if type(row) ~= "table" or type(row.path) ~= "string" or row.default == nil then return false end
      if depth > 0 and d.resetExempt[row.path] then return false end
      return R.Set(row.path, copy(row.default), instanceId)
    end
    -- The bracket keeps its depth, because the sweep veto above reads it; it counts nothing.
    function R.BulkBegin() depth = depth + 1 end
    function R.BulkEnd() if depth > 0 then depth = depth - 1 end end
    function R.BulkRun(act, scope, fn)
      R.BulkBegin(act, scope)
      local ok, err = pcall(fn, { profileReset = false })
      R.BulkEnd(act, scope)
      if not ok then error(err, 0) end
    end
    function R.BulkAdd() end
    function R.InBulk() return depth > 0 end
    function R.CountOffDefault() return 0 end
    function R.ResetCounted(fn) fn() end
    function R.ConsumeResetCount() return nil end
    -- The resolution walk only, in this addon's words (see the header for why it is not silent-0).
    -- A root that is not a table skips the row, as the library's resolvesInDefaults does: that is
    -- defaultsRoot saying the row owns its storage (the Minimap button row, see S:Register).
    function R.Validate(spec)
      local resolved, missing = 0, 0
      for _, row in ipairs(rows) do
        local root, first
        if type(row) == "table" and type(row.path) == "string" and not row.sessionOnly then
          root, first = spec.defaultsRoot(nil, row)
        end
        if type(root) == "table" then
          if stubLib.Read(root, row.path, first) ~= nil then
            resolved = resolved + 1
          else
            missing = missing + 1
            say("schema path does not resolve against defaults/Profile.lua: " .. row.path)
          end
        end
      end
      return 0, resolved, missing
    end
    return R
  end
  return stubLib
end

-- The silent flag: a seam whose purpose is to degrade must not raise on the install it degrades on.
local SchemaLib = LibStub and LibStub("LibKa0s-Schema-1.0", true) or hostSchemaStub()
NS.SchemaLib = SchemaLib

--- The runtime instance. Dot-called closures; the host names below are what the addon calls.
local R = SchemaLib:New{
  -- Held by reference, never copied: the Options and Slash descriptors walk this same array.
  rows         = S.Schema,
  -- Every stored row resolves against the ACTIVE PROFILE, read at call time so a switch retargets
  -- the next read and write. Answers `nil, 1` before InitDB, which the seam reads as "nowhere, now"
  -- and refuses rather than raising.
  resolveRoot  = function() return NS.db and NS.db.profile, 1 end,
  -- Late-bound, so the sink core/DebugLogSetup.lua publishes (and a suite's stand-in) is the one
  -- called, and asked BEFORE a line is formatted, exactly as the old seam's guard was.
  debug        = function(tag, fmt, ...) if NS.Debug then NS.Debug(tag, fmt, ...) end end,
  debugEnabled = function() return NS.State ~= nil and NS.State.debug and NS.Debug ~= nil end,
  -- Validate's line sink. Late-bound, so it survives core/LootHistory.lua's AceConsole reclaim.
  print        = function(line) NS.Print(line) end,
  resetExempt  = S.RESET_EXEMPT,
  -- Paths the seam stores WITHOUT a row (Schema minor 2; options-ui-§1 route (a)). Data only: no
  -- row, label, default or validate. On a full load the Master controls composer declares
  -- `settings.enabled` and a write takes that row (validate, onChange, the latch). On a load where
  -- the Options stub's composer is hollow there is no row, and this list is what lets the host's
  -- enable/disable write still land, raw and with no reaction, instead of "unknown path".
  writeThrough = { "settings.enabled" },
  -- This addon's refusal words, which callers and tests/test_schema.lua read back. A plain table:
  -- the library reads it with rawget, and NS.L here would mask nothing but is still the wrong table.
  L            = { NOT_FOUND = "unknown path: %s", INVALID = "invalid value" },
}
NS.SchemaRuntime = R

-- ── The host's names, bound to the runtime ─────────────────────────────────────────────────────

function S:FindRow(path) return R.FindRow(path) end
function S:Get(path) return R.Get(path) end
function S:Default(path) return R.Default(path) end
-- Single write seam. Panel widgets and slash `set` both route through here.
--
-- A refused write leaves one [Set] line naming the reason (debug-logging-§8, refusals). The
-- library logs the accepted write and prints the refusal to chat; the log is where a support read
-- looks, and without this line a rejected value is simply absent from it.
-- Passes every answer through untouched, arity included: `true` stays one value.
local function traceRefusal(path, ...)
  local ok, err = ...
  if ok ~= true and NS.State.debug and NS.Debug then
    NS.Debug("Set", "%s rejected: %s", tostring(path), tostring(err))
  end
  return ...
end
function S:Set(path, value) return traceRefusal(path, R.Set(path, value)) end
--- The all-or-nothing batch through the same seam (Schema minor 2's SetMany): `entries` is
--- `{ { path =, value = }, ... }`. A refusal leaves its [Set] line under the first refused path.
function S:SetMany(entries, opts)
  local ok, err, extra, index = R.SetMany(entries, opts)
  local e = type(entries) == "table" and index and entries[index]
  traceRefusal(type(e) == "table" and e.path or "batch", ok, err)
  return ok, err, extra, index
end
--- The descriptor's `applyDefault(row)` for BOTH majors. The sweep veto is the runtime's, reading
--- S.RESET_EXEMPT through `resetExempt`, so the two reset walks share one policy.
function S:ApplyDefault(row) return R.ApplyDefault(row) end
--- The descriptors' `bulkBegin(act, scope)` / `bulkEnd(act, scope, count, err, info)`.
S.BulkBegin = R.BulkBegin
S.BulkEnd   = R.BulkEnd

--- The global reset's row veto (options-ui-§3, §12), named ONCE and shared by the Options
--- descriptor's `skipRestoreAll` (settings/OptionsSetup.lua) and the library-less `/lh resetall`'s
--- own loop (settings/Slash.lua). The profile reset below takes every stored row whole, so the row
--- walk keeps only the session-only rows, whose storage is their own `set()`; and nothing on the
--- Profiles page is ever a reset's to touch, because resetting it deletes profiles.
function S.VetoedFromResetAll(row)
  return not row.sessionOnly or row.page == "Profiles"
end

--- options-ui-§12's global reset, the act itself: the ACTIVE PROFILE back to its defaults, through
--- `db:ResetProfile()` and never a second walk of the schema. The Options descriptor's
--- `resetProfile` (settings/OptionsSetup.lua) and the library-less `/lh resetall`
--- (settings/Slash.lua) both call it. Counted through the runtime's ResetCounted, so the profile
--- event's one `[Set]` line carries N: the stored rows off their default just before the reset.
--- The RESET_EXEMPT rows are not counted -- the Minimap button (launcher-§3), the two
--- retentions (D6) and Sessions kept per character (D18) -- because their storage is global and
--- the reset cannot move them.
function S.ResetProfile()
  local db = NS.db
  if not (db and db.ResetProfile) then return end
  R.ResetCounted(function() db:ResetProfile() end,
    function(row) return not S.RESET_EXEMPT[row.path] end)
end

-- ── Keep history for: confirm before a shorter retention deletes (LootHistory-R-04) ──────────
--
-- The write still goes through Schema:Set first (architecture-§5); what the row's onChange no
-- longer does is prune on the spot. It counts what the new value would drop and, when that is
-- anything, raises KA0S_LOOTHISTORY_PRUNE (settings/Slash.lua) naming the count. Yes prunes. No
-- writes the last CONFIRMED value back through Schema:Set, so the stored retention -- which the
-- login prune (core/LootHistory.lua) reads -- never holds a value the player refused. With no
-- StaticPopup_Show (headless) it prunes at once, as it always did.
--
-- `confirmedRetention` is the stored value the player last agreed to: seeded from the store by
-- SyncRetention (addon:OnInitialize), and moved only by a change that deleted nothing or a confirm
-- that was accepted. The store is `global.retentionDays`, outside every profile (D6), so a profile
-- the addon adopts (a switch, a copy or a reset) brings no retention of its own: the adopt path has
-- nothing to confirm and never prunes. `restoring` keeps the decline's own write-back from raising
-- a second confirm.
local confirmedRetention, restoring = nil, false
local writeRetentionQuietly   -- defined below; the simulation's refusal writes back through it too

local function retentionLabel(days)
  for _, opt in ipairs(C.RETENTION_OPTIONS) do
    if opt.value == days then return opt.text end
  end
  return tostring(days) .. " days"
end

--- The stored retention: account-wide, outside every profile (D6).
local function storedRetention()
  local g = NS.db and NS.db.global
  return g and g.retentionDays
end

--- Seed the confirmed retention from the store. Call after anything that writes the row raw.
function S:SyncRetention()
  confirmedRetention = storedRetention()
end

--- The settings half of the profile adopt path (NS.OnProfileEvent, core/LootHistory.lua): ONE
--- SettingsChanged("profile") for every reactor that already follows a settings write -- the
--- Collector's gates and id lists, the Browser's chrome and visibility. Sent from HERE because this
--- module is the message's one sender (architecture-§4).
---
--- NO RETENTION STEP, and that is D6 rather than an omission: the retention is account-wide, so a
--- switch, a copy or a reset leaves it exactly where it was, and nothing on this path counts,
--- confirms or prunes the history.
function S:AdoptProfile()
  if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "profile") end
end

-- The last confirmed retention, else the shipped default: what a refused change writes back.
local function keptRetention()
  if confirmedRetention == nil then return GD.retentionDays end
  return confirmedRetention
end

-- While a simulation runs (modules/Sim.lua), a change that would prune is refused with its one line
-- and the kept value written back, so the stored retention never holds a value nobody confirmed.
local PRUNE_REFUSED = "Shortening 'Keep history for'"

--- The row's onChange. Prunes only once the player has confirmed, or when nothing can ask.
function S:OnRetentionChanged(value)
  if restoring then return end
  local n = NS.Database and NS.Database.CountOlderThan and NS.Database:CountOlderThan(value) or 0
  if n == 0 then confirmedRetention = value; return end
  if NS.SimBlocks(PRUNE_REFUSED) then writeRetentionQuietly(keptRetention()); return end
  if type(StaticPopup_Show) ~= "function" then
    if NS.Database.PruneOld then NS.Database:PruneOld() end
    confirmedRetention = value
    return
  end
  StaticPopup_Show("KA0S_LOOTHISTORY_PRUNE", retentionLabel(value), n, { days = value })
end

--- Write `days` through the seam without re-entering OnRetentionChanged, then redraw the panel.
function writeRetentionQuietly(days)
  restoring = true
  local ok, err = pcall(S.Set, S, "settings.retentionDays", days)
  restoring = false
  if not ok then error(err, 0) end
  if NS.Panel and NS.Panel.Refresh then NS.Panel:Refresh() end
end

--- KA0S_LOOTHISTORY_PRUNE's two answers. Accept stores the value the player agreed to (the store
--- may have moved while the popup was open) and prunes to it; decline restores the last confirmed
--- one through the write seam and says so in one line.
function S:ConfirmRetention(days, accepted)
  if accepted and NS.SimBlocks(PRUNE_REFUSED) then writeRetentionQuietly(keptRetention()); return end
  if accepted then
    local stored = storedRetention()
    if stored ~= nil and stored ~= days then writeRetentionQuietly(days) end
    if NS.Database and NS.Database.PruneOld then NS.Database:PruneOld() end
    confirmedRetention = days
    return
  end
  local keep = keptRetention()
  writeRetentionQuietly(keep)
  NS.Format("retention kept at %s; no records were deleted.", retentionLabel(keep))
end

--- The row shapes this addon ships. The library's default set is the four Options widget types;
--- `table` is this addon's own set-valued type (the two MultiCheck rows).
local VALIDATE_TYPES = { bool = true, number = true, string = true, color = true, table = true }

-- Boot validation (architecture-§5): every row well-formed (options-ui-§13's `group`, a known
-- `type`, no path declared twice) and every persisted path resolving against the shipped defaults.
-- Returns the number of problems -- 0 on a healthy load -- so a caller, and tests/test_schema.lua,
-- can assert on the result instead of reading chat. A row's own `default` is not evidence that its
-- PATH resolves; only the path is what AceDB and the seam walk, so a typo'd path is reported whether
-- or not the row carries a default.
function S:Register()
  local g = NS.defaults and NS.defaults.profile
  -- defaults/Profile.lua loads before this file (LootHistory.toc), so `g` is present in any loaded
  -- client; there is nothing to validate against when it is not.
  if not g then return 0 end
  -- A row carrying BOTH its own get and set owns its storage, so there is no defaults entry at its
  -- path to find: `minimap.shown` reads and writes LibDBIcon's `minimap.hide`, and no `shown` key is
  -- declared or stored (launcher-§3, anti-pattern #81); `settings.retentionDays` reads and writes
  -- `global.retentionDays`, declared in defaults/Global.lua (D6), and `settings.rollupRetentionDays`
  -- `global.rollupRetentionDays` beside it. Answering nil makes the library's
  -- resolvesInDefaults answer nil too -- neither resolved nor missing -- and the stub skips it alike.
  local errors, _, missing = R.Validate{
    types = VALIDATE_TYPES,
    defaultsRoot = function(_, row)
      if row and type(row.get) == "function" and type(row.set) == "function" then return nil end
      return g, 1
    end,
  }
  return errors + missing
end

-- Slash command table. Dispatch lives in Slash.lua; the chat help and the settings landing page are
-- both generated from this one table.
--
-- POSITIONAL triples — { name, description, handler } — because that is the shape
-- `LibKa0s-Slash-1.0` reads. The table stays the HOST's and is passed in rather than owned, which is
-- the load-bearing decision in that module: the settings landing page renders these same rows, and
-- if the library owned the table the options major would have to resolve the slash major to read
-- it, which is a real dependency cycle between two majors at load time. Crossing between them as
-- plain data is what keeps them independent.
--
-- The handler takes the rest of the line verbatim (never a `self`), so the verbs that are
-- genuinely this addon's — show/hide/toggle/config/debug/test/purge among them — never leave the host and
-- adopting the library cannot break them.
--
-- ── THE DISABLED ADDON REFUSES A FEATURE VERB (slash-commands-§2, restored at v2.57.0) ─────────
--
-- THE SURFACE IS NOT NARROWED, and that is the ruling rather than an omission. The standard cut the
-- disabled surface to `enable` and `help` at v2.56.0 and REVERSED it at v2.57.0 (LibKa0s v1.41.0,
-- Slash minor 13): while disabled every reserved verb answers normally -- `config` and the bare
-- `/lh` open the panel, `version` prints, `debug` runs, and the whole schema CLI reads and repairs
-- settings, which is precisely when a player most needs it. The case that settled it was the
-- smallest one: `/lh` on a disabled addon returned a refusal instead of the settings panel, which
-- is the one surface a player uses to switch it back on by hand.
--
-- So the ONLY refusal is §2's feature-verb SHOULD, which this addon already adopted and keeps.
--
-- ONE GATE, AT THE ONE SEAM EVERY VERB PASSES THROUGH, and that seam is the TABLE rather than the
-- dispatcher. A guard pasted into each handler is a dozen places to forget and the next verb added
-- forgets it by default; a guard inside `Sl:OnSlash` would be one place but the WRONG one, because
-- this addon has two dispatchers — the library's, and the positional walk settings/Slash.lua falls
-- back to with no LibKa0s — and only the entries here are common to both. Wrapping the handlers as
-- the table is built gates every route into a verb, including the settings landing page's rows and
-- the suite's direct `byName.show("")` calls, and a verb declared tomorrow is gated by default.
--
-- The LIVE SET is named once, as data, and it is §2's list verbatim. It is the list from the other
-- side: a player must be able to READ AND REPAIR SETTINGS and REACH THE PANEL while the addon is
-- off — which is exactly when they are most likely to need to — and `enable` above all, or the
-- pair is one-way. `debug` and `perf` are diagnostics rather than features: the usual reason to
-- reach for either is that the addon is misbehaving. `perf` is registered since the timeline ledger
-- (spec §13 F2) retired the performance-§12 exemption: the verb was kept reserved here throughout,
-- so arming the harness was a registration and not a rename. A capture is usually started on an
-- addon that is behaving oddly, and LibKa0s-Perf's own `perf` hold is what stands it down.
-- `diagnostics` (debug-logging-§14) is listed for the same reason, and because a disabled addon is
-- exactly the one a player is most likely to be reporting.
--
-- `profile` is the one HOST verb on the set (LibKa0s Slash minor 17). It is not reserved and not in
-- `lib.LIVE_VERBS`, so the descriptor passes `lib.LIVE_VERBS` plus `profile` as its `liveVerbs`
-- (settings/Slash.lua) and this set names it beside the thirteen. It reads and switches settings
-- rather than driving a feature, and `settings.enabled` is profile-scoped: the profile a disabled
-- player switches to may be the one where the addon is on. `probe` (slash-commands-§2, LH-91) is the
-- second host verb on it: reserved, but not on `lib.LIVE_VERBS`, and a diagnostic the standard lets a
-- host keep live, as its `debug probe` alias always was through the live `debug` row.
--
-- Everything NOT in the set is a feature verb — show/hide/toggle/test/purge, which draw, preview
-- and destroy — and answers one tagged line naming `/lh enable`, having done nothing else.
--
-- THE SET IS THE LIBRARY'S OWN PLUS `profile`: `lib.LIVE_VERBS` at Slash minor 17 is the thirteen.
-- It is restated here rather than read off the library because this table is built at FILE LOAD,
-- before settings/Slash.lua has resolved anything, and because the wrapper below has to gate the
-- LIBRARY-LESS dispatcher too — the one install where there is no `lib.LIVE_VERBS` to ask.
-- tests/test_disabled.lua asserts the two agree and that `profile` answers while disabled, so the
-- restatement cannot drift.
local LIVE_WHILE_DISABLED = {
  help = true, config = true, version = true, enable = true, disable = true,
  debug = true, perf = true, diagnostics = true,
  get = true, set = true, list = true, reset = true, resetall = true,
  profile = true, probe = true,
}

--- The STORED enable path, and deliberately not `NS.IsStoodDown` — a perf capture is a reason to be
--- inert and never a reason to refuse a verb, so the slash gate asks the switch the player threw.
--- core/LifecycleSetup.lua owns the read; this is the one name the table below calls it by.
local function addonIsOff()
  return NS.AddonIsOff()
end

--- Wrap every feature verb's handler once, as the table is built. The triple keeps its `name` and
--- `description`, so the help index, the landing page and every count over NS.COMMANDS are
--- untouched — only what the handler DOES changes, and only while the addon is off.
local function gateFeatureVerbs(commands)
  for _, entry in ipairs(commands) do
    local verb, run = entry[1], entry[3]
    if not LIVE_WHILE_DISABLED[verb] then
      entry[3] = function(rest)
        -- One line, and `return` before anything else: no partial work, no side effect, no second
        -- line. A case that only checks the message would pass over a verb that printed and acted.
        --
        -- The WORDING is the collection's and not this addon's (slash-commands-§7): one shape,
        -- built by the library from the brand name and the slash, so eleven addons do not each
        -- spell "disabled" their own way. It is fetched at call time rather than captured, because
        -- this table is built before settings/Slash.lua exists.
        if addonIsOff() then return print(NS.Slash.DisabledLine()) end
        return run(rest)
      end
    end
  end
  return commands
end

-- ── Verb targets (feedback round 2, F29) ──────────────────────────────────────────────────────
-- `/lh <verb> <target>` runs the target's sub-tree act: `/lh unlock toast` is `/lh toast unlock`.
-- Targets and their verbs: history (unlock, lock, test; #50 F69), toast (unlock, lock, test, preset), farm
-- (unlock, lock, test), tooltip (test).
-- `preset` (#46 F63) takes the rest of the line as the preset's name: `/lh preset toast expert` is
-- `/lh toast preset expert` (NS.ToastPresets.RunSlash, modules/ToastPresets.lua).

--- The tooltip's sub-tree: `test` toggles test mode's placeholder holdings tooltip alone.
function NS.RunTooltipVerb(rest)
  local word = tostring(rest or ""):match("^%s*(%S*)"):lower()
  local HT = NS.HoldingsTip
  if word ~= "test" or not (HT and HT.ShowPlaceholder) then
    NS.Print(NS.L["Usage: /lh tooltip test"])
    return false
  end
  local on = not HT._placeholderUp
  -- Test mode cannot start in combat (combat ends it) or while a simulation runs; a part of it alone
  -- refuses the same way (BrowserTable.PartStartRefusal).
  local BT = NS.BrowserTable
  local why = on and BT and BT.PartStartRefusal and BT.PartStartRefusal()
  if why then
    NS.Print(why)
    return false
  end
  HT:ShowPlaceholder(on)
  NS.Format("tooltip test %s", on and "on" or "off")
  return true
end

--- The toast sub-tree: `preset [name]` is the presets' verb, every other word the feeds' own.
local function runToast(verb, more)
  if verb == "preset" then return NS.ToastPresets.RunSlash(more) end
  return NS.Toasts:RunVerb(verb)
end

local TARGETS = {
  history = { unlock = true, lock = true, test = true, run = function(verb) NS.Browser.RunVerb(verb) end },
  toast   = { unlock = true, lock = true, test = true, preset = true, run = runToast },
  farm    = { unlock = true, lock = true, test = true, run = function(verb) NS.Farm:RunVerb(verb) end },
  tooltip = { test = true, run = function(verb) NS.RunTooltipVerb(verb) end },
}
local TARGET_ORDER = { "history", "toast", "farm", "tooltip" }

--- Run `verb` on the target `rest` names, handing it the rest of the line after the target. No
--- target: `bare()` runs (when given) and the answer is false; a target that does not take the verb
--- prints the usage. Answers whether a target ran.
function NS.RunTarget(verb, rest, bare)
  local word, more = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
  word = word:lower()
  if word == "" then
    if bare then bare() end
    return false
  end
  local t = TARGETS[word]
  if not (t and t[verb]) then
    -- The targets that take this verb, in a fixed order: "history | toast | farm" for lock, "toast" for preset.
    local takes = {}
    for _, name in ipairs(TARGET_ORDER) do
      if TARGETS[name][verb] then takes[#takes + 1] = name end
    end
    NS.Print(NS.L["Usage: /lh %s [%s]"]:format(verb, table.concat(takes, " | ")))
    return true
  end
  t.run(verb, more)
  return true
end

NS.COMMANDS = gateFeatureVerbs{
  { "show",     "Open the window",       function() NS.Browser:Show() end },
  { "hide",     "Close the window",      function() NS.Browser:Hide() end },
  { "toggle",   "Toggle the window",     function() NS.Browser:Toggle() end },
  { "config",   "Open settings",         function() if NS.Panel then NS.Panel:Open() end end },
  -- The reserved `skin` verb (LibKa0s v1.82.0's O.SkinVerb, OptionsSkinPicker minor 3, ruling D-16):
  -- the first-run skin picker on demand, whatever `pickerSeen` says (core/SkinSetup.lua
  -- NS.RunSkinVerb). A feature verb, so the gate above refuses it while the addon is disabled. The
  -- help text is the library's VERB_HELP, one wording for every Ka0s addon.
  { "skin",     NS.L["Choose a skin: open the skin picker"], function() NS.RunSkinVerb() end },
  -- THE LOCK PAIR (slash-commands-§8, AF-HDR-LH): aliases of one `set` of the Master controls
  -- "Lock frame" row, exactly as enable / disable are of theirs, so the checkbox, the verbs and the
  -- launcher's Locked entry show one value. That row is "lock all" (#50, F67): History, the farm and
  -- the toasts. Feature verbs, so a disabled addon refuses them with the line naming `/lh enable`.
  -- Bare, the Lock frame checkbox's setting (slash-commands' lock rule). With a target (history, toast,
  -- farm) the target's own lock, the sub-tree form's act (F29, F69; owner rulings 2026-11-30 and
  -- 2026-12-05, the deviations register).
  { "lock",     NS.L["Lock every part (History, toasts, farm); lock history | toast | farm locks that alone"],
    function(rest) NS.RunTarget("lock", rest, function() NS.Slash:CliSet("settings.locked true") end) end },
  { "unlock",   NS.L["Unlock every part so it can be dragged; unlock history | toast | farm unlocks that alone"],
    function(rest) NS.RunTarget("unlock", rest, function() NS.Slash:CliSet("settings.locked false") end) end },
  -- THE TWO RESERVED VERBS (slash-commands-§2). ALIASES, never a second switch: each is literally
  -- `/lh set settings.enabled <bool>` with the path filled in -- the same stored path the Master
  -- controls "Enable Loot History" checkbox writes, through the same single write seam
  -- (Schema:Set), so the row's onChange fires and the SettingsChanged fan-out reaches the Collector
  -- whichever surface was used. They hold NO state of their own: no second key, no session flag,
  -- no NS.enabled local, so the checkbox and the verbs can never show the player two answers.
  --
  -- Delegated to CliSet rather than calling Schema:Set with a hand-written acknowledgment, and that
  -- is the point rather than a shortcut. §2 sanctions the long form as "the same write by its long
  -- name"; routing the short form through it means the confirmation line is slash-commands-§5's
  -- `set` shape by construction, re-read from the store rather than echoed back, and there is no
  -- second spelling of this write anywhere in the addon to drift from.
  --
  -- THE DISPATCHER SURVIVES THE DISABLED STATE, which is what stops the pair being one-way. Nothing
  -- in this addon gates dispatch on `settings.enabled`: Sl:Register runs from OnInitialize
  -- unconditionally, the chat command is never unregistered, and the flag's only reader is
  -- NS.AddonIsOff (core/LifecycleSetup.lua): it feeds the stand-down latch, the launcher's disabled
  -- gate and the feature-verb refusal, never dispatch itself. So `/lh`, `/lh enable`, `/lh help`,
  -- `/lh config` and `/lh version` all answer with the addon off. tests/test_slash_verbs.lua pins it.
  { "enable",   "Enable the addon",      function() NS.Slash:CliSet("settings.enabled true") end },
  { "disable",  "Disable the addon",     function() NS.Slash:CliSet("settings.enabled false") end },
  { "version",  "Print addon version",   function() NS.Slash:CliVersion() end },
  { "get",      "Get a setting value",   function(a) NS.Slash:CliGet(a) end },
  { "set",      "Set a setting value",   function(a) NS.Slash:CliSet(a) end },
  { "list",     "List all settings",     function() NS.Slash:CliList() end },
  { "reset",    "Reset one setting",     function(a) NS.Slash:CliReset(a) end },
  { "resetall", "Reset all settings",    function() NS.Slash:CliResetAll() end },
  -- The profile verb (LibKa0s Slash minor 17): bare lists the profiles, current marked; a name
  -- switches to an existing profile and never creates one. The behavior is the library's; the
  -- store is NS.db (the descriptor's `profiles`), and the switch's one log line is the adopt path's
  -- (NS.OnProfileEvent, core/LootHistory.lua). Live while disabled, per LIVE_WHILE_DISABLED above.
  { "profile",  NS.L["List profiles, or switch to one: profile <name>"],
    function(rest) NS.Slash:CliProfile(rest) end },
  { "holdings", "Search what your characters and " .. C.ACCOUNT.holder:lower() .. " hold: holdings <query>",
    function(rest) NS.Slash:Holdings(rest) end },
  -- The History part's verb (#50, F69): `history lock | unlock` is History's own lock, `history test`
  -- its own test mode, bare toggles the window. A feature verb, so the gate above refuses it while the
  -- addon is disabled.
  { "history",  NS.L["History window: history lock | unlock | test acts on it alone; bare toggles the window"],
    function(rest) NS.Browser.RunVerb(rest) end },
  -- Farm mode (#39, farm spec §8): start, pause, resume and finish a farm session (modules/Farm.lua).
  -- A feature verb, so the gate above refuses it while the addon is disabled. Bare toggles the
  -- companion panel (modules/FarmPanel.lua).
  { "toast",    NS.L["Toast feeds: toast unlock | lock | test (the enabled feeds only); toast preset [name]"],
    function(rest)
      local word, more = tostring(rest or ""):match("^%s*(%S*)%s*(.-)%s*$")
      if word:lower() == "preset" then return runToast("preset", more) end
      if NS.Toasts then NS.Toasts:RunVerb(rest) end
    end },
  -- The toast presets' verb-first alias (#46 F63): `/lh preset toast [name]` is `/lh toast preset [name]`,
  -- through the target table above, as `/lh unlock toast` is `/lh toast unlock`. `toast` is its only
  -- target. A feature verb, so the gate refuses it while the addon is disabled.
  { "preset",   NS.L["Toast presets: preset toast [name], the same as toast preset [name]"],
    function(rest)
      if not NS.RunTarget("preset", rest) then
        NS.Print(NS.L["Usage: /lh preset toast [name]"])
      end
    end },
  { "tooltip",  NS.L["Holdings tooltip: tooltip test shows test mode's placeholder tooltip alone"],
    function(rest) NS.RunTooltipVerb(rest) end },
  { "farm",     NS.L["Farm session: farm [start|pause|resume|finish|lock|unlock|test]; bare toggles the panel"],
    function(rest) NS.Farm:RunVerb(rest) end },
  { "debug",    "Toggle window; 'on'/'off' set logging; 'events' lists rejected events; 'probe' is /lh probe",
    function(rest)
      -- `/lh debug diagnostics` is tested FIRST (debug-logging-§14): the same report as the
      -- `diagnostics` row below, through the same call, so the two forms cannot diverge. It is
      -- matched in any case, and no shorter word (`diag`, `dump`) reaches it: those fall through to
      -- the toggle like any word this verb does not know.
      -- `/lh debug` toggles the window only (state untouched); `/lh debug on|off` sets the
      -- session-only logging flag via the DebugLog seam. Logging runs even with the window closed.
      -- `/lh debug events` prints the event names this client refused (events-frames-taint-§1):
      -- the list core/CoreSetup.lua owns, "none" on a healthy client. It needs no console, and the
      -- report carries the same list, so a bug report does not need it run separately.
      -- `/lh debug probe start|stop|status|clear` is the alias of the top-level `probe` row below
      -- (slash-commands-§2, LH-91): the same NS.Probe.OnVerb call.
      local arg = rest and tostring(rest):lower():match("^%s*(%S*)") or ""
      if arg == "diagnostics" then return NS.DebugLog:RunDiagnostics() end
      if arg == "probe" then
        return NS.Probe.OnVerb(tostring(rest):match("^%s*%S+%s*(%S*)"))
      end
      if arg == "events" then
        local names = NS.RejectedEvents or {}
        return NS.Format("rejected events: %s", #names > 0 and table.concat(names, ", ") or "none")
      end
      if not NS.DebugLog then return end
      if arg == "on" then NS.DebugLog:SetEnabled(true)
      elseif arg == "off" then NS.DebugLog:SetEnabled(false)
      else NS.DebugLog:Toggle() end
    end },
  -- The diagnostics report (debug-logging-§14): appended to the debug console after whatever trace
  -- is already there, with logging on or off, while the addon is disabled too (it is on
  -- LIVE_WHILE_DISABLED above). The sections are modules/Diagnostics.lua's. With no LibKa0s the
  -- DebugLog stub answers with the collection's library-absent line and writes nothing.
  { "diagnostics", NS.L["Write the diagnostics report to the debug console"],
    function() NS.DebugLog:RunDiagnostics() end },
  -- The client probe (slash-commands-§2, reserved; LH-91): the WoW Forever port's probe (ruling R4,
  -- modules/Probe.lua), recording client facts into db.global.probe until stopped; its status goes
  -- to the debug console through D:Report. `/lh debug probe` is its alias. Live while disabled
  -- (LIVE_WHILE_DISABLED).
  { "probe", NS.L["Record client facts: probe start | stop | status | clear"],
    function(rest) NS.Probe.OnVerb(tostring(rest or ""):match("^%s*(%S*)")) end },
  -- The A/B performance capture (performance-§4). The verb is the host's; the library returns
  -- lines and this prints them. Live while disabled (LIVE_WHILE_DISABLED). With no LibKa0s the
  -- core/PerfSetup.lua stub answers "perf capture unavailable.".
  { "perf", NS.L["A/B performance capture \226\128\148 /lh perf opens the step panel"], function(rest)
      for _, line in ipairs(NS.Perf.OnCommand(rest or "")) do print(line) end
    end },
  { "test", "Toggle test mode on every part (History, toasts, farm, tooltip); test history | toast | farm | tooltip tests that part alone", function(rest)
      -- With a target, that part of test mode alone (F29, #50 F69). Bare, the master act the Master
      -- controls `Test mode` box runs (#50, F68): every part off when every part is on, otherwise
      -- every part on. A refused start prints its own line, so this prints only on a switch.
      if NS.RunTarget("test", rest, nil) then return end
      local BT = NS.BrowserTable
      if not (BT and BT.ToggleTestMode) then return end
      local on, switched = BT:ToggleTestMode()
      if switched then NS.Format("test mode %s", on and "on" or "off") end
    end },
  -- The in-game simulator (LootHistory#37, LibKa0s-Sim-1.0's H7): one feature-verb row, so the gate
  -- above refuses it while the addon is disabled (it is NOT on LIVE_WHILE_DISABLED). The grammar is
  -- the library's (start, run, step, pause, resume, restart, stop, status, panel; no help verb) plus
  -- the host verb `loot [n]` (modules/Sim.lua). No key binding; the launcher menu's Sim mode entry and
  -- the Master controls Sim mode box (R6-SIM) reach this verb through NS.ToggleSim, which from on
  -- (the sim window shown or a sim running, R7-SIM) stops the sim and closes the window. With
  -- no LibKa0s the session stub answers "The simulator needs LibKa0s-Sim-1.0.".
  { "sim", NS.L["In-game simulator: /lh sim start <scenario>"], function(rest)
      NS.Sim:RunVerb(rest or "")
    end },
  { "purge", "Delete ALL loot history (asks to confirm)", function()
      if NS.SimBlocks("Purge") then return end
      if type(StaticPopup_Show) == "function" then
        StaticPopup_Show("KA0S_LOOTHISTORY_PURGE")
      elseif NS.Database and NS.Database.Purge then
        NS.Database:Purge()
      end
    end },
  { "help",     "Show this help",        function() NS.Slash:PrintHelp() end },
}
