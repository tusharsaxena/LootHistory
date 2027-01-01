local _, NS = ...
NS.SchemaGeneral = NS.SchemaGeneral or {}
local SG = NS.SchemaGeneral
local C = NS.Constants
-- Load-time reads: defaults/ and core/SkinSetup.lua (NS.SKIN_OPTIONS, NS.SKIN_SOURCE_OPTIONS,
-- NS.SKIN_OUTLINE_OPTIONS) load above this file, and settings/Schema.lua below it appends SG.Rows()
-- straight after the Master controls block, before the Tooltip rows (LootHistory.toc).
local PD = NS.defaults.profile
local GD = NS.defaults.global

-- The General page's rows after Master controls: the Capture, AH price, Interface, History and
-- Appearance tabs, in strip order. Peeled verbatim out of settings/Schema.lua (LH-105, layout-§1:
-- that file sat 20 lines under the 1500-line cap), on the SchemaTooltip / SchemaToasts / SchemaFarm
-- pattern. The one change is `Keep history for`'s onChange, which reaches NS.Schema at call time
-- rather than through Schema.lua's file-scope `S`. Master controls stays in Schema.lua: its group
-- has to be the page's first, and its stamps are bound to Schema.lua's own helpers.

local function formatChanged()
  NS.Util.ResolveFormats()
  if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "format") end
end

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
      "Every item is still tracked in the ledger; the Loot tab hides items below this quality until you " ..
      "pick qualities in its Quality filter. Default: Common.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "quality") end
    end },

  { path = "settings.excludeQuestItems", default = PD.settings.excludeQuestItems, type = "bool", widget = "CheckBox",
    page = "General", group = "Capture", subgroup = "Loot", label = "Exclude quest items",
    tooltip = "Record no items of the Quest type. Default: on.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "questfilter") end
    end },

  { path = "settings.excludeAmmo", default = PD.settings.excludeAmmo, type = "bool", widget = "CheckBox",
    page = "General", group = "Capture", subgroup = "Loot", label = "Ignore ammunition used up in combat",
    tooltip = "Write no Loss row for arrows, bullets and thrown weapons spent by shooting or throwing. " ..
      "Buying, selling, looting, mailing, trading and moving them to the bank are still recorded. " ..
      -- The default is the client's own: on where every shot spends one, WoW Forever.
      (PD.settings.excludeAmmo and "Default: on." or "Default: off."),
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "ammofilter") end
    end },

  { path = "settings.recordCurrency", default = PD.settings.recordCurrency, type = "bool", widget = "CheckBox",
    page = "General", group = "Capture", subgroup = "Loot", label = "Record currency",
    tooltip = "Record looted currency (Valorstones, crests and the like) on the Loot tab. " ..
      "Obeys Record data from; ignores Minimum quality. Default: on.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "currency") end
    end },

  -- Unticking it UNREGISTERS the Reputation owner's row (modules/Reputation.lua), never a draw gate.
  { path = "settings.recordReputation", default = PD.settings.recordReputation, type = "bool", widget = "CheckBox",
    page = "General", group = "Capture", subgroup = "Loot", label = "Record reputation",
    tooltip = "Record reputation gains and losses on the Loot tab, with the faction and its standing. " ..
      "Obeys Record data from. Losses are recorded only while Track holdings and losses is on. Default: on.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "reputation") end
    end },

  -- Retail only (C.FEATURE_CLIENTS.appearances, clients-§4): the registry drops the row on WoW
  -- Forever, which is not the same as hiding it. Unticking it UNREGISTERS the Appearance owner's two
  -- rows (modules/Appearance.lua), never a draw gate.
  { path = "settings.recordAppearances", default = PD.settings.recordAppearances, type = "bool", widget = "CheckBox",
    clients = C.FEATURE_CLIENTS.appearances,
    page = "General", group = "Capture", subgroup = "Loot", label = "Record appearances",
    tooltip = "Record each appearance you collect on the Loot tab, and its removal (a refund) as a loss. " ..
      "Obeys Record data from. Removals are recorded only while Track holdings and losses is on. Default: on.",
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
    tooltip = "The sources gains are recorded from. Default: every source ticked.",
    -- Each box's own tooltip (settings/Panel.lua makeMultiCheck).
    boxTooltip = "Record gains from this source. Unticking it leaves the other sources alone. Default: on.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "excludes") end
    end },

  { path = "settings.trackLedger", default = PD.settings.trackLedger, type = "bool", widget = "CheckBox",
    page = "General", group = "Capture", subgroup = "Ledger", label = "Track holdings and losses",
    tooltip = "Keep a ledger of what every character and your " .. C.ACCOUNT.holder:lower() ..
      " holds, and every gain, loss " ..
      "and transfer. While it is off, only loot gains are recorded. Default: on.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "ledger") end
    end },

  { path = "settings.recordGold", default = PD.settings.recordGold, type = "bool", widget = "CheckBox",
    page = "General", group = "Capture", subgroup = "Ledger", label = "Record gold",
    tooltip = "Record every gold gain and loss (loot, vendor, repairs, auction house, " ..
      "mail, guild bank) for the Gold tab. Holdings keep counting gold either way. Default: on. " ..
      "Needs Track holdings and losses.",
    -- Grayed, never hidden, while its parent beside it is off (options-ui-§22); the stored value is kept.
    disabledIf = function() return not (NS.Schema and NS.Schema:Get("settings.trackLedger") ~= false) end,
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
    tooltip = "Turn auction-house pricing on. While it is off, no price is gathered when you loot. Default: on." },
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
  -- export or copy window -- and the delay is `Simulator`. It lives here, a *Simulator* subsection of
  -- a schema-drawn General-page tab, rather than on a tab of its own: options-ui-§21 (v2.129.0) gives
  -- the pacing row its own one-row tab only where the General page has no schema-drawn tab to carry
  -- it, and "no tab holds fewer than two controls" holds everywhere else (options-ui-§13,
  -- tests/test_schema.lua).
  { path = "settings.windowScale", default = PD.settings.windowScale, type = "number",
    min = 0.6, max = 1.6, step = 0.05, widget = "Slider",
    -- `step` is not decoration. `SetSliderValues(min, max, row.step or 1)` means a row with no
    -- step declares a step of ONE — on a 0.6..1.6 range that is a slider a player can only drag
    -- to its two ends. Stored values are untouched: the commit path snaps against `row.step or 0`
    -- (no snap when absent), so every scale ever saved is still reachable and still legal.
    fmt = "%.2fx",  -- scale → "1.00x" in slash list/get (slash-commands-§5 value formatting)
    page = "General", group = "Interface", subgroup = "History window", label = "Window scale",
    tooltip = "Scales the History window. Default: 1. Multiplied by Master scale on the General page > Master controls.",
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
    page = "General", group = "Interface", subgroup = "History window", label = "Row height (px)",
    tooltip = "Height of one row in the Loot table, in pixels. Lower fits more on screen. Default: 18 px.",
    onChange = function()
      if NS.BrowserTable and NS.BrowserTable.Bind then NS.BrowserTable:Bind() end
    end },

  -- How the windows write a full date and a clock time. Both forms are cached in core/Util.lua
  -- (Util.ResolveFormats), which the onChange re-reads before it sends `format`; the open window, the
  -- farm windows and the gold pages repaint on that message.
  { path = "settings.dateFormat", default = PD.settings.dateFormat, type = "string", widget = "Dropdown",
    page = "General", group = "Interface", subgroup = "History window", label = "Date format",
    values = C.DATE_FORMATS,
    tooltip = "How full dates are written in Loot History's windows. The export keeps its own form. "
      .. "Default: 11-Jul-2026.",
    onChange = formatChanged },
  { path = "settings.timeFormat", default = PD.settings.timeFormat, type = "string", widget = "Dropdown",
    page = "General", group = "Interface", subgroup = "History window", label = "Time format",
    values = C.TIME_FORMATS,
    tooltip = "How clock times are written in Loot History's windows. The export keeps its own form. "
      .. "Default: 24-hour.",
    onChange = formatChanged },

  -- How many holders the Timeline draws besides its Total (spec §11). The richest holders of the
  -- charted thing win the slots; the Character filter narrows the field first.
  { path = "settings.timelineMaxLines", default = PD.settings.timelineMaxLines, type = "number",
    min = 2, max = 16, step = 1, widget = "Slider", fmt = "%d",
    page = "General", group = "Interface", subgroup = "History window", label = "Maximum Timeline lines",
    tooltip = "The most characters the Timeline and Gold > History draw as their own line, besides the Total. "
      .. "Those holding the most come first. Default: 8.",
    onChange = function()
      if NS.Timeline and NS.Timeline.RefreshIfShown then NS.Timeline:RefreshIfShown() end
      if NS.GoldTab and NS.GoldTab.RefreshPage then NS.GoldTab.RefreshPage() end
    end },

  -- The History window's Direction default (timeline-ledger spec §7): read when a view that never
  -- stored a `dir` is applied (modules/BrowserViews.lua defaultDirSet), so it lands on Clear or reopen.
  -- A view default for the window, so it sits with the window's rows, beside Maximum Timeline lines (item
  -- 020, LOO-L02); it was on History, which is otherwise about how long data is kept.
  { path = "settings.showTransfers", default = PD.settings.showTransfers, type = "bool", widget = "CheckBox",
    page = "General", group = "Interface", subgroup = "History window", label = "Show transfers by default",
    tooltip = "Include transfers (bank deposits, " .. (C.FEATURE.warbandBank and "warband moves, " or "") ..
      "mail to your alts) in the Loot tab's " ..
      "default Direction filter. Applies the next time the default view is loaded (Clear or reopen). Default: on.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "view") end
    end },

  -- History's own lock (#50, F67): the History window and the export modal, and nothing else. The
  -- window's header lock mark and `/lh history lock | unlock` write it; the Master controls Lock
  -- frame row writes it with the farm's and the toasts' locks.
  { path = "settings.windowLocked", default = PD.settings.windowLocked, type = "bool", widget = "CheckBox",
    page = "General", group = "Interface", subgroup = "History window", label = "Lock the History window",
    tooltip = "Stop the History window and the export window being dragged or resized. Lock frame on the General "
      .. "page > Master controls locks every part of the addon at once. Default: off.",
    onChange = function()
      if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "chrome") end
      if NS.SyncResizeGrips then NS.SyncResizeGrips() end   -- the grip hides while locked (R8B-GRIP)
      NS.Browser.RepaintLockAll()
    end },

  -- The History window folded to its title bar (MIN-LH; standalone-windows *The minimize mark*,
  -- standard v2.132.0). A control chooses it, so it is a row (architecture-§5): its control is the
  -- window's own minimize mark (B:ToggleFold), which writes it through Schema:Set; nothing on this
  -- page draws it, so it is skipRender. The onChange lays the window from it (B:ApplyFold).
  { path = "settings.windowFolded", default = PD.settings.windowFolded, type = "bool", widget = "CheckBox",
    page = "General", group = "Interface", subgroup = "History window", skipRender = true,
    label = "History window minimized",
    tooltip = "Whether the History window shows only its title bar. Its minimize mark sets it.",
    onChange = function() NS.Browser:ApplyFold() end },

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
      .. "A change takes effect from the next step. Default: 1 second." },

  -- The load-time indexing notice (LN-AD-LootHistory; the owner, 2026-12-23: a start and an end line
  -- in chat for whatever indexing runs at load, with the time it took). A third subject on the tab,
  -- so its own *Chat* heading. core/LifecycleSetup.lua's NS.AnnounceEnabled reads it at each line
  -- the library's announcer is about to print, so no onChange: nothing caches it.
  { path = "settings.announceIndexing", default = PD.settings.announceIndexing, type = "bool", widget = "CheckBox",
    page = "General", group = "Interface", subgroup = "Chat", label = "Announce load-time indexing in chat",
    tooltip = "Prints one line in chat when Loot History is done indexing at load (the History window's "
      .. "warm-up, a few seconds after the loading screen), with the time it took. Shared work (the ForeverDB load, the recipe index) is announced once, by one addon. "
      .. "Default: on." },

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
    tooltip = "Account-wide: shared by every profile. Drops loot records older than this, and clears the Log and "
      .. "Kills detail of older farm sessions. Gold and farm session totals are always kept. Always keeps "
      .. "everything. Switching, copying or resetting a profile never changes it. Default: 90 days.",
    get = function()
      local g = NS.db and NS.db.global
      return g and g.retentionDays
    end,
    set = function(days)
      local g = NS.db and NS.db.global
      if g then g.retentionDays = days end
    end,
    -- Confirm-gated when it would delete anything: S:OnRetentionChanged, below.
    onChange = function(value) NS.Schema:OnRetentionChanged(value) end },
  -- The Timeline's daily rollup (timeline ledger P3). ACCOUNT-WIDE for the reason retentionDays is
  -- (D6): it governs recorded data every profile shares. No confirm: nothing is deleted on change --
  -- the prune runs once per session from the login deferral (core/LootHistory.lua), so the new
  -- window takes effect at the next login, which the tooltip says.
  { path = "settings.rollupRetentionDays", default = GD.rollupRetentionDays, type = "number",
    widget = "Dropdown", page = "General", group = "History", label = "Keep Timeline history for",
    values = C.ROLLUP_RETENTION_OPTIONS,
    tooltip = "Account-wide: shared by every profile. How long the Timeline keeps its daily item and "
      .. "currency balances; gold is always kept. Always keeps every day. A shorter window is applied at your next login; each line still "
      .. "starts from its last known value. Default: Always.",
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

-- ── General ▸ Window ──
-- The fade (LibKa0s#98, standard v2.133.0 options-ui-§24; FF-2 of Ka0sAddonsCommonTasks
-- docs/2026-12-15-FADE_AND_FOLDED_MARKER, calls C1 and C2): Fade windows and displays, Fade-in
-- duration (s) and Fade-out duration (s), COMPOSED by the library (O.FadeRows) and never reworded:
-- the labels, tooltips, range and step are its own. The paths are this addon's,
-- `settings.windowFade.fade|fadeIn|fadeOut`, profile-scoped and additive (defaults\Profile.lua), and
-- core\WidgetsSetup.lua's NS.RegisterFade points the fader at the same table, so a write takes at
-- the next show or hide and the two sliders gray while the fade is off (the rows' `owner`, the
-- Options instance's addonName). The fourth row, Tool window scale (`.toolScale`, LibKa0s#167), sizes the
-- library's own windows for this addon; its onChange is the library's, so nothing is stamped over it. The
-- tab sits after History and before Appearance (the Skin tab), the options-ui-§24 place. Only the widget, the CLI readout and the default's one declaration site
-- are stamped here. A degraded install's Options stub composes no rows; the stored values remain.
local FADE_FMT = { fadeIn = "%.2fs", fadeOut = "%.2fs", toolScale = "%.2f" }
-- The library's windows this addon opens, which the scale row's tooltip names (LibKa0s#179): all seven it knows
-- (where each one opens: docs/revendor/2026-12-29-v1.149.0/03_DECISIONS.md). Master controls compose Master scale.
local TOOL_SCALE = {
  windows = { "debugConsole", "copy", "export", "simulator", "performance", "icon", "skinPicker" },
  masterScale = true,
}
local WINDOW_ROWS = NS.Options.FadeRows({ base = "settings.windowFade", page = "General", toolScale = TOOL_SCALE })
for _, row in ipairs(WINDOW_ROWS) do
  row.widget = row.type == "bool" and "CheckBox" or "Slider"
  row.fmt = FADE_FMT[row.key]
  row.default = PD.settings.windowFade[row.key]
end

--- The rows, in declaration order (declaration order IS the layout: options-ui-§7). The Window tab's
--- composed rows go in after History's, before Appearance's, the strip's order.
function SG.Rows()
  local out = {}
  local placed = false
  for _, row in ipairs(ROWS) do
    if not placed and row.group == "Appearance" then
      for _, w in ipairs(WINDOW_ROWS) do out[#out + 1] = w end
      placed = true
    end
    out[#out + 1] = row
  end
  if not placed then for _, w in ipairs(WINDOW_ROWS) do out[#out + 1] = w end end
  return out
end
