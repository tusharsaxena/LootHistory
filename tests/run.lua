-- Headless test runner for Ka0s Loot History.
-- Run from the repo root:  lua tests/run.lua
--
-- The registry, the assertions, the `--list` renderer and the source loader all come from the
-- shared LibKa0s test kit, vendored byte-for-byte at tests/_kit/ (see docs/testing.md). What stays
-- here is only what is genuinely per-addon: the load list, the lifecycle kick and the suite list.

local Kit    = dofile("tests/_kit/framework.lua")
local Loader = dofile("tests/_kit/loader.lua")
local mocks  = dofile("tests/wow_mock.lua")()

Loader.addonName = "LootHistory"
local NS = {}

-- The vendored library first, every file of LibKa0s.xml in XML order -- DERIVED FROM THAT XML
-- rather than spelled out here. The TOC pulls them through the XML, which Loader.tocFiles cannot
-- see (it skips every `libs\` line), so this runner has to name them itself; naming them by hand
-- is the second maintained list the comment below warns about, and it drifted at LibKa0s v1.48.0,
-- which added WidgetsDragHandle.lua. Loader.xmlFiles returns XML order, directory-prefixed, and
-- raises on a missing XML.
Loader.loadAll(Loader.xmlFiles("libs/LibKa0s/LibKa0s.xml"), NS, mocks)

-- Derived from the TOC rather than hand-listed, so the runner's load order cannot drift from the
-- client's — the exact drift a second hand-maintained list invites. The derivation is captured into
-- a local and published through Kit.expose rather than fed straight in, because testing-§9 pins the
-- derivation itself: tests/test_harness.lua compares what the loader was ACTUALLY handed against a
-- fresh derivation, checks every path exists, and checks no `libs/` path leaked in.
local ADDON_FILES = Loader.tocFiles("LootHistory.toc")
Loader.loadAll(ADDON_FILES, NS, mocks)

-- The lifecycle kick the client's OnInitialize does. Register() only builds the canvas frames and
-- registers the Blizzard categories — every page BODY is still deferred to its first OnShow, which
-- tests/test_panel.lua drives explicitly through the mock's recorded script handlers.
--
-- Recorded as it runs and published through Kit.expose, because this is the fourth list in the repo
-- that has to agree with something else and was the only one nothing read. tests/test_harness.lua
-- derives what addon:OnInitialize ACTUALLY calls out of core/LootHistory.lua and compares the two,
-- so a step added there and forgotten here goes red instead of quietly leaving every suite below
-- measuring an addon the client never builds. The label is recorded by the same call that runs the
-- step, so the list cannot drift from the kick even by one line.
local LIFECYCLE = {}
local function kick(label, fn) LIFECYCLE[#LIFECYCLE + 1] = label; fn() end

kick("NS:InitDB",          function() NS:InitDB() end)
-- The profile's skin (core/SkinSetup.lua), right after the store exists, as in the client.
kick("NS.ApplySkinChoice", function() NS.ApplySkinChoice() end)
-- The fade's config (core/WidgetsSetup.lua), right after the skin, as in the client.
kick("NS.RegisterFade", function() NS.RegisterFade() end)
kick("NS.Schema:SyncRetention", function() NS.Schema:SyncRetention() end)
kick("NS.Schema:Register", function() NS.Schema:Register() end)
kick("NS.Slash:Register",  function() NS.Slash:Register() end)
kick("NS.Panel:Register",  function() NS.Panel:Register() end)
-- The launcher (launcher-§1). Last, as in the client, and after NS:InitDB for the same reason:
-- `Register()` hands LibDBIcon `db.global.minimap`, which InitDB is what creates. Nothing in the
-- headless environment registers LibDataBroker or LibDBIcon, so this resolves neither and returns
-- false -- which is the degraded path, and tests/test_launcher.lua registers its own fakes to
-- drive the wired one.
kick("NS.Launcher:Register", function() if NS.Launcher then NS.Launcher:Register() end end)
-- The latch's AceDB profile callbacks (slash-commands-§7). Last, as in the client, and after
-- NS:InitDB for the plainest of reasons: it registers callbacks on `NS.db`, which InitDB creates.
-- It does NOT bring the addon up -- `addon:OnEnable` is what does that, and no suite but
-- tests/test_disabled.lua wants the whole addon registered underneath it.
kick("NS.BindLifecycle", function() NS.BindLifecycle() end)

-- Automatic farm sessions ship on (LH#61; the owner, 2026-12-29), and the client's profile starts so. The
-- suites' profile starts with them off: most drive a session by hand, or count what is registered with
-- none open, and three loots of one suite would open a session under the next. A case about them turns
-- them on; the shipped state has its own cases in tests/test_farm_auto.lua and tests/test_farm_auto_rules.lua.
-- A suite that resets or switches the profile brings the shipped value back, so it is put off again after each.
local function autoFarmOff()
  local auto = NS.db.profile.settings.farm.auto
  if auto.enabled == false then return end
  auto.enabled = false
  NS.Farm:Reconcile(); NS.FarmOffer:Sync()
end
NS.db.profile.settings.farm.auto.enabled = false

-- The client keeps a settings canvas hidden until the player opens its category; the mock builds every
-- frame shown. Hidden here, as in the client, so a profile write in an early suite marks the pages
-- dirty instead of rendering them before tests/test_panel.lua opens them (panel_support.lua's show
-- Shows a page before firing its OnShow).
-- The library's link-color map (LibKa0s-Item-1.0's hex rung) is built on the first lookup and kept for
-- the life of the Lua state. The mock answers a white swatch for every quality (tests/wow_mock.lua),
-- so a map built from it answers nil for every real link. A serial run used to get the real map
-- only because tests/test_itemsetup.lua's palette cases ran first; a `--jobs N` shard that started
-- later built the white one and its uncached fixture links lost their quality. Built here, once,
-- from the Retail palette, so every shard reads the same map whatever its first suite.
local RETAIL_QUALITY_HEX = {
  [0] = "ff9d9d9d", [1] = "ffffffff", [2] = "ff1eff00", [3] = "ff0070dd",
  [4] = "ffa335ee", [5] = "ffff8000", [6] = "ffe6cc80", [7] = "ff00ccff", [8] = "ff00ccff",
}
do
  local saved, palette = mocks.ITEM_QUALITY_COLORS, {}
  for q, hex in pairs(RETAIL_QUALITY_HEX) do palette[q] = { r = 1, g = 1, b = 1, hex = hex } end
  mocks.ITEM_QUALITY_COLORS = palette
  NS.Item.QualityFromLink("|cffa335ee|Hitem:1|h[x]|h|r")
  mocks.ITEM_QUALITY_COLORS = saved
end

if mocks.__mainPanel then mocks.__mainPanel:Hide() end
for _, panel in pairs(mocks.__subcategories or {}) do panel:Hide() end

-- Load order is significant (later suites read state earlier ones seed); keep as-is. The list is a
-- named local so tests/test_harness.lua can hand it to Kit.assertSuiteInventory as a named case —
-- Kit.run applies the same gate implicitly, but an implicit gate contributes no row to
-- docs/test-cases.md and nobody reading the inventory can tell whether it ran.
local SUITES = {
  "test_constants", "test_mediasetup", "test_envsetup", "test_poolsetup", "test_itemsetup", "test_util",
  "test_ledger",
  "test_ledgerformat",
  "test_compat", "test_compat_routing", "test_compat_client", "test_compat_tooltip", "test_compat_progress", "test_compat_farm", "test_tooltip_place", "test_scanner", "test_holdings", "test_holdings_tally", "test_rollup", "test_gold_store", "test_gold_model", "test_attribution", "test_attribution_out",
  "test_filters", "test_auctionprice", "test_collector", "test_reputation", "test_appearance", "test_gain_feed", "test_progress", "test_toast_model", "test_toast_layout", "test_toast_content", "test_toast_elements", "test_toast_template", "test_toast_slot_string", "test_farm_model", "test_farm_insights", "test_reconciler", "test_reconciler_rows", "test_escrow", "test_database", "test_stats",
  "test_browser_master", "test_browser", "test_browser_headers", "test_browser_filterbar", "test_teststrip", "test_browser_footer", "test_browsertable",
  -- The History window's fold to its title bar (MIN-LH, standalone-windows *The minimize mark*):
  -- after the window's own suites; every case closes the window and leaves it expanded.
  "test_browser_fold",
  -- The fade (LibKa0s#98, FF-2): the General > Window tab, the fader's registration and the History
  -- window's fade, after the window's own suites; every case closes the window and puts the fade back.
  "test_fade",
  -- The History test mode's switch, peeled out of test_browsertable (LH-105): straight after it.
  "test_browsertable_testmode",
  -- Date format and Time format (settings review 2026-12-31): after the table and window suites it opens.
  "test_formats",
  "test_settings_words",
  "test_export", "test_export_step", "test_debuglog",
  -- Frame layering (frame-layering, item 030): the LAYERS table and where each own frame sits.
  -- Builds its own layer-recording instance, so its slot is free.
  "test_layers",
  -- BEFORE test_slash, deliberately: it leaves inert LibDataBroker / LibDBIcon fakes behind for the
  -- suites after it, which bring the launcher up on a registered button.
  "test_launcher",
  "test_gold_broker",
  "test_gold_tip",
  "test_launcher_skin_entry",
  -- The Show window key binding (launcher-§6): the root Bindings.xml and the button it clicks.
  -- After test_launcher, beside the rest of the launcher's surface; it builds no window.
  "test_keybinding",
  "test_slash", "test_slash_verbs", "test_slash_degraded", "test_resetprompt",
  -- The three independent locks and the Master controls lock-all row (#50, F67, F69). After the
  -- slash suites; it builds no window.
  "test_locks",
  -- The four independent test-mode parts and the Master controls test-all act (#50, F68, F69).
  -- After test_locks; it opens the History window and the farm panel and closes them again.
  "test_testmode",
  "test_schema", "test_schema_seam", "test_schema_stub", "test_analytics", "test_analytics_layout", "test_holdingstab", "test_gold_tab", "test_gold_income", "test_gold_history", "test_gold_insights", "test_holdings_tip", "test_holdings_tip_paint", "test_timeline", "test_timelinetab", "test_export_views", "test_autocomplete", "test_testdata", "test_testsim_data", "test_sample_you", "test_views", "test_browser_perf", "test_load_notices", "test_panel", "test_panel_ahtab", "test_panel_filters", "test_panel_auction",
  -- The General page's Keybindings tab (options-ui-§20). After the panel suites, which build the page.
  "test_panel_keybinds",
  -- The Tooltip page's segment editor and icon picker (#34b, D32). After the panel suites, which
  -- register and first show the page.
  "test_panel_tooltip", "test_refuse_combat",
  -- The skin seam (core/SkinSetup.lua, skinning-§3): the owner, the appearance rows, the Appearance
  -- tab's place and one pick's single repaint. After the panel suites, which build the page; before
  -- test_profiles, and it leaves the harness on `Default` and the skin on Ka0s Default.
  "test_skinsetup",
  -- The Skin tab's font and texture overrides on the seam (LibKa0s-Skin-1.0 minor 6): the keys, the
  -- write seam's media, one pick's single repaint, /lh set, the profile events. After
  -- test_skinsetup; leaves the harness on `Default` with no overrides.
  "test_skin_overrides",
  -- The Skin tab's Font outline on the seam (LibKa0s v1.82.0, Skin minor 9): the key, the row, the
  -- write seam's media.outline, /lh set, the profile events. After test_skin_overrides; leaves the
  -- outline on "hud", the default, stored and applied.
  "test_skin_outline",
  -- The first-run skin picker on the seam (LibKa0s OptionsSkinPicker 1): its spec, when it shows
  -- (login, the profile events, never stood down, held through combat) and what marks it seen.
  -- After test_skin_overrides; leaves the harness on `Default`, the picker down and unseen.
  "test_skin_picker",
  -- The reserved `/lh skin` verb (LibKa0s v1.82.0's O.SkinVerb): its row, a seen profile, combat,
  -- disabled. After test_skin_picker; leaves the picker down and unseen.
  "test_skin_verb",
  -- The History window's and the export modal's chrome on the skin (LH-02): Ka0s Default draws
  -- today's values, a switch repaints live. Builds fresh windows under the kit's paint recorder and
  -- puts the session's back; leaves the skin on Ka0s Default.
  "test_skin_chrome",
  -- The History table on the skin (LH-03): header, arrows, pooled rows, row menu, scroll bar and
  -- tooltips; Ka0s Default draws today's values, a switch repaints live. Attaches a fresh table
  -- under the kit's paint recorder and puts the session's back; leaves the skin on Ka0s Default.
  "test_skin_table",
  -- Insights, the Timeline, Holdings and the AH price table on the skin (LH-04): Ka0s Default draws
  -- today's values, a switch repaints live. Builds each surface fresh under the kit's paint recorder
  -- on the live module and puts its fields back; leaves the skin on Ka0s Default.
  "test_skin_insights",
  -- This addon's own settings widgets on the skin (LH-06): the panel's AceGUI acquisitions, the AH
  -- placeholder's chained release, the held AH check boxes and the Profiles tree, Ka0s Default too, and
  -- none of it while Ignore settings panel is on. Renders through the raw AceGUI fake and puts
  -- NS.AceGUI back; leaves Ka0s Default.
  "test_skin_settings",
  -- The tool surfaces on the skin (LH-05): the debug console, its copy window, the export copy
  -- window and the AH drag list painted for this owner, and the factory seams naming it. After
  -- test_skin_settings; leaves the skin on Ka0s Default.
  "test_skin_tools",
  -- The display-glyph guard (LH-02, ruling D-19): every display string in characters every shipped
  -- skin face draws (the kit's assertDisplayGlyphs), and the four sites that changed. Reads the
  -- checkout and the built General page; writes nothing.
  "test_glyphs",
  -- After the panel suites, which build the General page the adopt path refreshes; before
  -- test_disabled, which brings the whole addon up. Leaves the harness on `Default`.
  "test_profiles", "test_harness", "test_libka0s", "test_libka0s_releases",
  -- After test_libka0s and after test_debuglog, both deliberately. It shares the degraded
  -- environment with the first, and the second is what attaches the library's `_frameForTest`
  -- seams to the live DebugLog instance -- the ignore entries naming them describe the state this
  -- suite actually meets, and would be exempting nothing if it ran earlier.
  "test_surface_parity",
  -- slash-commands-§7's conformance suite. LATE, and after test_launcher deliberately: it is the
  -- only suite that brings the WHOLE addon up through addon:OnEnable, and step 8 drives the LDB
  -- object test_launcher leaves registered.
  "test_disabled",
  -- The public API, v1 (#34, modules/HoldingsAPI.lua). After test_disabled, which brings the whole
  -- addon up: availability reads the latch and the relay is a live bus receiver. Its live arm loads
  -- the real CallbackHandler onto the mock's LibStub and leaves it there; nothing else resolves it.
  "test_holdings_api",
  -- The LibKa0s-Perf wiring (core/PerfSetup.lua). After test_disabled, which leaves the whole addon
  -- brought up: its suspend case asserts on the live registration set.
  "test_perf",
  -- This addon's half of the diagnostics report (debug-logging-14): its sections, what they say
  -- and what they must not touch. After test_disabled, which leaves the addon brought up.
  "test_diagnostics",
  -- The WoW Forever port's probe verbs (ruling R4, modules/Probe.lua). After test_diagnostics, with
  -- the addon brought up; every case stops the probe and puts db.global.probe back.
  "test_probe",
  -- debug-logging-8's Diagnosis lines and 9's quiet steady state. After test_diagnostics, which
  -- leaves the addon brought up: its edge cases switch it off and on again through the stored switch.
  "test_debug_coverage",
  -- core/Dispatch.lua's row tables (LootHistory#37). After test_debug_coverage, which leaves the
  -- addon brought up: its cases read the live registration set and leave the addon up again.
  "test_dispatch",
  -- modules/Farm.lua (#39): the farm session's runtime. After test_dispatch, with the addon brought
  -- up; every case runs on scratch stores and leaves no session open and nothing registered.
  "test_farm",
  -- modules/FarmOffer.lua (D37): the farm session offer on entering instanced content. After
  -- test_farm, with the addon brought up; every case closes its session and puts the switches back.
  "test_farm_offer",
  -- modules/FarmAutoRules.lua (LH#61): the pure rules of automatic farm sessions, on plain tables, and
  -- the Auto start tab's defaults and gray rows; every case puts the settings it writes back.
  "test_farm_auto_rules",
  -- modules/FarmAuto.lua (LH#61): farm sessions that start by themselves, and the farm session's one
  -- writer of the gain feed. After test_farm, with the addon brought up; every case closes its session,
  -- puts the automatic settings back and leaves nothing registered.
  "test_farm_auto",
  -- modules/FarmAutoNotice.lua (LH#61): the notice and the chat line and link of an automatic session. After
  -- test_farm_auto, with the addon brought up; every case closes its session and takes the callback down.
  "test_farm_auto_notice",
  -- modules/FarmPanel.lua and modules/FarmList.lua (#39): the companion panel's views, marks,
  -- visibility, ticker and strip, and the list widget. After test_farm, with the addon brought up;
  -- every case closes its session and hides the panel.
  "test_farm_panel",
  -- modules/FarmDetails.lua (#39): the Details window's six tabs, resize and Log, and the summary's
  -- golden text. After test_farm_panel, with the addon brought up; every case hides both windows.
  "test_farm_details",
  -- The Details window's fold to its title bar (MIN-LH). After test_farm_details, with the addon
  -- brought up; every case hides the window and leaves it expanded.
  "test_farm_details_fold",
  -- modules/FarmKills.lua and modules/FarmKillsView.lua (LH-FK): the Kills record, its attribution,
  -- the experience line, the groups, the tab and its export. After test_farm_details, with the addon
  -- brought up; every case closes its session and hides the Details window.
  "test_farm_kills",
  -- modules/FarmTab.lua and the panel's sessions list (#39): the Farm tab's filters, rows, view and
  -- routes, the Rename and Delete popups, the test sample. After test_farm_details, with the addon
  -- brought up; every case closes the windows it opened.
  "test_farm_tab",
  -- modules/FarmSessions.lua's #53 half: the sessions list's Vendor / AH switch, the blue star, the
  -- groups and the Insights best tile. After test_farm_tab, with the addon brought up; every case
  -- closes the windows it opened and puts the list's rows back.
  "test_farm_sessions",
  -- What the retention leaves behind: the v27 step, the gold summaries and the farm sessions' detail.
  "test_retention",
  -- modules/FarmInsightsView.lua and the Farm tab's Sessions / Insights switch (#48). After
  -- test_farm_tab, with the addon brought up; every case closes the windows it opened.
  "test_farm_insights_view",
  -- modules/ToastFeed.lua (#38): the three LibKa0s-Feed-1.0 feeds, the GAIN routing, clicks, combat,
  -- unlock and drag. After test_dispatch, with the addon brought up (Toasts:Enable built the feeds);
  -- every case clears what it showed and leaves the addon up.
  "test_toast_feed",
  -- modules/ToastFeed.lua's test surfaces (#38, #43 F41): test mode, the Test act, its cap lift and the sim
  -- strip, peeled out of test_toast_feed. After it, with the addon brought up; every case clears what it
  -- showed.
  "test_toast_test",
  -- The item's own icon on item and appearance toasts (#57): the client fallback chain, the setting,
  -- the samples and the wait for an item not loaded yet. After test_toast_test, with the addon
  -- brought up; every case puts back what it swapped.
  "test_toast_item_icon",
  -- The toast presets (#46 F61, F63's slash half): the data, the apply in one batch, match, snapshot
  -- and restore, and `/lh toast preset` with its alias and confirm. After test_toast_test, with the
  -- addon brought up; every case runs on a copy of the feeds and puts the profile's own back.
  "test_toast_presets",
  -- The golden render (#52 F94): every type's default and every preset as before #52, apart from
  -- the arrow, the relabels and Held by container on WoW Forever. After test_toast_presets; it swaps the
  -- stored feeds and puts them back.
  "test_toast_render",
  -- The first-run toast preset picker (#46 F62): the latch, the order before the skin picker, the
  -- combat hold, preview, Not now, Apply, the hides, the gear and the profile events. After
  -- test_toast_presets, with the addon brought up; every case puts the feeds back and the window down.
  "test_toast_preset_picker",
  -- modules/ToastBlizz.lua and the Toasts page (#38): the alert hiding and its restore, then the
  -- page's banner, rows and acts. After test_toast_feed, with the addon brought up; every case puts
  -- back what it wrote and leaves the addon up.
  "test_toast_blizz", "test_panel_toasts", "test_panel_toast_layout",
  -- The Toasts page's Presets tab (#47): its place, contents, preview and every route that ends it,
  -- and one preview at a time against the picker and the slash verb. After the page's suites; every
  -- case puts the feeds, test mode, lock, profile and tab back.
  "test_panel_toast_presets",
  -- core/SimSeam.lua, LibKa0s-Sim-1.0's answer seam over NS.Compat (LootHistory#37). After
  -- test_dispatch, with the whole addon loaded and brought up: its Unwrapped()-empty case then also
  -- catches a suite before it that swapped a Compat member and never put the wrapper back.
  "test_sim_seam",
  -- modules/Sim.lua, the simulator's session host (LootHistory#37): refusals, start and stop, the
  -- automatic stops, the real-event split and the destructive-surface guards. After test_sim_seam,
  -- with the addon brought up; every case stops its session and leaves the addon up again.
  "test_sim_session",
  -- modules/SimWorld.lua, the simulator's seeded world and the seam's providers (LootHistory#37).
  -- After test_sim_session, with the addon brought up; every case stops the session it starts.
  "test_sim_world",
  -- modules/SimDrivers.lua, the event and hook drivers (LootHistory#37). After test_sim_world.
  "test_sim_drivers",
  -- modules/SimScenario.lua end to end (LootHistory#37): the seven scenarios through the real engine,
  -- by step and by run, against the mock's solo answers (the DW-90 regression). After
  -- test_sim_drivers, with the addon brought up; every case stops its session.
  "test_sim_e2e",
  -- The saved-data invariant: every scenario leaves db.global.history, .holdings and .daily
  -- byte-identical (LootHistory#37, H4). After test_sim_e2e.
  "test_sim_store",
  -- modules/SimPanel.lua and the History window's simulation marker (LootHistory#37): the panel
  -- descriptor, the library's panel driven through it, and the SIM badge, strip and footer.
  -- After test_sim_store, with the addon brought up; every case stops its session.
  "test_sim_panel",
  -- `/lh sim` (LootHistory#37): every verb, the host verb `loot [n]`, the disabled refusal and the
  -- library-absent stub. After test_sim_panel; every case stops its session.
  "test_sim_slash",
  -- The Master controls Sim mode checkbox (R6-SIM): the launcher's pair on the composed row, and
  -- the sim's listener refreshing it. After test_sim_slash; every case stops its session.
  "test_sim_checkbox",
  "test_doc_structure",
  -- The Retail · Forever shape (clients-§2, §4, §6; the WoW Forever port, LH-14): the TOC, the root
  -- docs, the Forever docs and the per-client table, read from disk, then each declared feature
  -- present where declared and absent elsewhere on whichever kit profile runs.
  "test_client_shape",
  -- The lint-suppression gate. Like test_doc_structure and test_eol it reads the repository
  -- from disk rather than the loaded addon, so it wants no particular slot; it sits beside
  -- the other two gates that answer for the repo rather than for the code.
  "test_lintconfig",
  -- The kit's US-English gate (localization-5), declared by the pair (basename, directory) as
  -- testing-9 prescribes. A bare "test_prose" here once ran a hand-written local copy and let the
  -- kit's own suite load nothing; the local copy is gone, and the one spelling it waived
  -- (the British-spelled flag on core/LifecycleSetup.lua's deferral handle) is now
  -- `h.canceled`, so there is no waiver file.
  { name = "test_prose", dir = "tests/_kit/" },
  "test_vendor_sync",
  -- The kit has shipped one suite of its own since revision 15: the working-tree line-ending
  -- gate, over every path `git ls-files` reports. It lives where the rest of the kit lives
  -- rather than being re-typed into nine repositories, so it is declared with its own `dir`.
  -- Kit.assertSuiteInventory fails the run until it is declared, so it cannot arrive with a
  -- re-vendor and then quietly run nothing. It shells out to git and reads no addon state, so
  -- it is safe anywhere in this list and does not want the last slot.
  { name = "test_eol", dir = "tests/_kit/" },
  -- The kit's layout-1 cap gate (revision 25): every authored, tracked .lua file against the
  -- `Files over the 1500-line cap` census in docs/ARCHITECTURE.md. Like test_eol it reads the
  -- checkout through git and no addon state, so it wants no particular slot.
  { name = "test_layout_cap", dir = "tests/_kit/" },
  -- Kit revision 68 (LibKa0s v1.123.0): the TOC-comment path gate (toc-file-§5).
  { name = "test_toc_paths", dir = "tests/_kit/" },
  -- The kit's typed-value gate and skin-switch test (revision 50, skinning-§1): Kit.skinValues and
  -- Kit.skinSwitch, below, are this addon's facts.
  { name = "test_skin_values", dir = "tests/_kit/" },
  { name = "test_skin_switch", dir = "tests/_kit/" },
  { name = "test_client_globals", dir = "tests/_kit/" },
  -- Kit revision 78 (LibKa0s v1.137.0): the ForeverDB load gate, no own LoadAddOn of ForeverDB
  -- outside the library's scheduler (performance-§14).
  { name = "test_foreverdb_loads", dir = "tests/_kit/" },
  -- Takes down the fixture the switch test's last surface left standing, and reads the declaration.
  "test_skin_surfaces",
  -- The kit's diagnostics contract (revision 34, debug-logging-14): the dispatcher half of the
  -- report, run against this addon's own dispatcher through Kit.diagnostics (set below), including
  -- the run turning logging on for the session.
  { name = "test_diagnostics_contract", dir = "tests/_kit/" },
  -- The kit's sighted-complexity gate (revision 35, automated-tests-3): pins lizard_sighted.lua,
  -- the sanitizer the runner's complexity suite measures through, so a blind spot in lizard's Lua
  -- reader cannot hide a function. It reads no addon state, so it wants no particular slot.
  { name = "test_lizard_sighted", dir = "tests/_kit/" },
  -- Last on purpose: its close-path cases build and show the History window, which attaches
  -- BrowserTable to a mock that has no FauxScrollFrame_* globals. Nothing after it may assume an
  -- unbuilt window.
  "test_widgets",
}

-- Where Kit.assertSurfaceParity's by-name form looks a live surface up, for the two seams that have
-- a major to name. It has to be said here: both stubs mirror an INSTANCE -- what `lib:New(descriptor)`
-- returned -- and not the library table LibStub answers for the same name. Under Kit.expose's
-- auto-wiring "LibKa0s-Options-1.0" resolves the library's own module table rather than the surface
-- settings/Panel.lua actually calls, and tests/test_surface_parity.lua goes red naming members no
-- stub was ever meant to carry.
--
-- Set BEFORE Kit.expose, which is what makes it stick: expose registers a source only when none is
-- registered yet, precisely so a runner like this one keeps its own.
Kit.setSurfaceSource{
  ["LibKa0s-Options-1.0"]  = NS.Options,
  ["LibKa0s-DebugLog-1.0"] = NS.DebugLog,
  -- The three v1.55.0 majors are LIBRARY tables, not instances, so these rows name what the
  -- auto-wiring would have: the mock's own LibStub answer. A table map answers only what it lists,
  -- so each adopted major needs its row or the by-name parity call cannot find the live half.
  ["LibKa0s-Bus-1.0"]      = mocks.LibStub("LibKa0s-Bus-1.0", true),
  ["LibKa0s-Compat-1.0"]   = mocks.LibStub("LibKa0s-Compat-1.0", true),
  ["LibKa0s-Schema-1.0"]   = mocks.LibStub("LibKa0s-Schema-1.0", true),
  -- Item and Pool are library tables as well: core/ItemSetup.lua and core/PoolSetup.lua publish the
  -- resolved major unchanged as NS.Item / NS.Pool, so each stub mirrors the library table itself.
  ["LibKa0s-Item-1.0"]     = mocks.LibStub("LibKa0s-Item-1.0", true),
  ["LibKa0s-Pool-1.0"]     = mocks.LibStub("LibKa0s-Pool-1.0", true),
  -- core/IconBrowserSetup.lua publishes the resolved library table as NS.IconBrowserLib (LH-68).
  ["LibKa0s-IconBrowser-1.0"] = mocks.LibStub("LibKa0s-IconBrowser-1.0", true),
}

-- The kit's diagnostics contract (tests/_kit/test_diagnostics_contract.lua) runs against THIS
-- addon's dispatcher through these facts. `dispatch` is the chat command's own entry, so both
-- forms and the long alias reach the report the way a player's line does. `setDisabled` writes the
-- stored switch through the single write seam, as the checkbox and `/lh disable` do, so a report
-- that runs while disabled is running against the real stand-down, not a flag the case set.
-- `setDebug` writes the session flag directly: the enable seam would print its [Init] line into
-- the very buffer the contract counts.
Kit.diagnostics = {
  brand       = NS.BRAND,
  dispatch    = function(line) NS.Slash:OnSlash(line) end,
  console     = function() return NS.DebugLog end,
  setDebug    = function(on) NS.State.debug = on and true or false end,
  setDisabled = function(off) NS.Schema:Set("settings.enabled", not off) end,
}

-- The typed-value gate's facts (kit revision 50): the host's own paint calls, name to color positions.
-- The rows are what kit revision 58's new shapes (a color kept in a table or a return) read that no
-- kit category takes: each a meaning color (skinning-§9, cause MC), never a look a skin can reach.
Kit.skinValues = {
  calls = { SkinBar = { 2, 3, 4 }, setCell = { 3, 4, 5 }, IconMarkup = { 4, 5, 6 } },
  rows = {
    { file = "modules/Browser.lua", substring = "local TEST_MARK =",
      why = "test mode's red title badge, drawn only on a degraded install with no W.TestStrip; the strip's meaning color, the same under every skin",
      cause = "MC" },
    { file = "modules/Browser.lua", substring = "local SIM_MARK =",
      why = "the simulation's cyan title badge, drawn only on a degraded install with no W.TestStrip; the strip's meaning color, the same under every skin",
      cause = "MC" },
    { file = "modules/BrowserTable.lua", substring = "return 1, 1, 1",
      why = "an item quality the client has no color for draws the common quality's white: an item quality color, the same under every skin",
      cause = "MC" },
    { file = "core/CompatFarm.lua", substring = 'g = "Interface\\\\MoneyFrame\\\\UI-GoldIcon"',
      why = "the client's gold coin, the money glyph Blizzard's own money strings draw: the denomination itself, the same under every skin",
      cause = "F7" },
    { file = "core/CompatFarm.lua", substring = 's = "Interface\\\\MoneyFrame\\\\UI-SilverIcon"',
      why = "the client's silver coin, the money glyph Blizzard's own money strings draw: the denomination itself, the same under every skin",
      cause = "F7" },
    { file = "core/CompatFarm.lua", substring = 'c = "Interface\\\\MoneyFrame\\\\UI-CopperIcon"',
      why = "the client's copper coin, the money glyph Blizzard's own money strings draw: the denomination itself, the same under every skin",
      cause = "F7" },
    { file = "core/CompatFarm.lua", substring = 'Alliance = "Interface\\\\PVPFrame\\\\PVP-Currency-Alliance"',
      why = "the client's Alliance badge: the faction itself, the same under every skin",
      cause = "LH-TIP" },
    { file = "core/CompatFarm.lua", substring = 'Horde = "Interface\\\\PVPFrame\\\\PVP-Currency-Horde"',
      why = "the client's Horde badge: the faction itself, the same under every skin",
      cause = "LH-TIP" },
    { file = "core/CompatFarm.lua", substring = 'local NO_ICON = "Interface\\\\Common\\\\spacer"',
      why = "the client's transparent texture, the room a missing badge leaves: it draws nothing",
      cause = "LH-TIP" },
  },
}
-- The painted surfaces the skin-switch test flips, one object each (tests/skin_surfaces.lua).
Kit.skinSwitch = dofile("tests/skin_surfaces.lua")(NS, mocks)

-- The per-profile helpers a fixture reads instead of a Retail literal (clients-§6). `forever` is
-- the kit profile the mock set was shaped as (tests/wow_mock.lua's `__client`); `bagIndex(name)` is
-- that client's Enum.BagIndex member, which Retail and WoW Forever number differently (the account
-- tabs are 12..16 on Retail and 15..23 on Forever). An unknown member raises rather than answering
-- nil, so a typo never reads as "no such container". `ME` is the mock player's character key on that
-- client (NS.Util.PlayerKey): `Name-Realm` on Retail, "First Surname" with no realm on Forever
-- (forever-quirks-§4), so a fixture that pins the player's own rows reads it instead of a literal.
local FOREVER = mocks.__client == "forever"
local ME = FOREVER and ("Mock " .. mocks.__surname) or "Mock-Realm"
-- `nameKey(name)` is another character's holder key on that client, as Util.QualifyName and
-- Compat.TradeTargetKey build it from a bare name: "Name-Realm" on Retail, the name alone on Forever.
local function nameKey(name) return FOREVER and name or (name .. "-Realm") end
local function bagIndex(name)
  local id = mocks.Enum.BagIndex[name]
  if id == nil then error("bagIndex: no Enum.BagIndex member " .. tostring(name), 2) end
  return id
end
-- `RETAIL_ONLY` is the declared-skip reason (the kit's `test(name, fn, reason)`) for a case of a
-- Retail-only feature (the warband bank, the WoW Forever port's ruling R1; the keystone and the
-- sources WoW Forever lacks, R2) on the forever profile,
-- where the feature is absent and its own per-client case asserts the absence (clients-§6); nil on
-- Retail, which runs it (DropWatcher's tests/run.lua precedent).
local RETAIL_ONLY = FOREVER and "Retail-only feature (the WoW Forever port, R1/R2): absent on WoW Forever, "
  .. "which its per-client case asserts" or nil
-- `rollWonLine(link, id)` is the client's own roll-won chat line (LOOT_ROLL_YOU_WON) for `link`.
-- Retail's global is "You won: %s"; WoW Forever's leads with a loot-history id,
-- "|HlootHistory:%d|h[Loot]|h: You won: %s" (forever-quirks), so a plain string.format(global, link)
-- raises there. Each %d takes `id` (7 by default), each %s the link, in the global's own order.
local function rollWonLine(link, id)
  return (mocks.LOOT_ROLL_YOU_WON:gsub("%%([sd%%])", function(c)
    if c == "s" then return link elseif c == "d" then return tostring(id or 7) end
    return "%"
  end))
end
-- `retailWords(fn)` wraps a case so it runs with Retail's words for the account (the WoW Forever
-- port's R2: "Warband" / "Warbound" on Retail, "Account" / "Account Bound" on WoW Forever), then puts
-- the client's back. The golden snapshots (tests/analytics_golden.txt, tests/export_golden.txt) were
-- cut under Retail's and characterize layout and order, not the client's words, so their cases name
-- the words they were cut under. It patches the three places a word is read: NS.Constants.ACCOUNT
-- (LedgerFormat.HolderLabel), Insights' bound labels and the CSV's. On Retail it moves nothing.
local function retailWords(fn)
  return function(...)
    local C = NS.Constants
    local words, retail = C.ACCOUNT, C.ACCOUNT_WORDS.retail
    local tables = { NS.Analytics._fmt.BOUND_LABEL, NS.Export._boundLabel }
    local saved = { words = {}, labels = {} }
    for k, v in pairs(words) do saved.words[k] = v end
    for i, t in ipairs(tables) do saved.labels[i] = { t.WARBAND, t.WARBAND_UE } end
    for k, v in pairs(retail) do words[k] = v end
    tables[1].WARBAND, tables[1].WARBAND_UE = retail.bound, retail.boundUEShort
    tables[2].WARBAND, tables[2].WARBAND_UE = retail.bound, retail.boundUE
    local ok, err = pcall(fn, ...)
    for k, v in pairs(saved.words) do words[k] = v end
    for i, t in ipairs(tables) do t.WARBAND, t.WARBAND_UE = saved.labels[i][1], saved.labels[i][2] end
    if not ok then error(err, 0) end
  end
end
-- `ka0sDefault(fn)` wraps a case so it runs on Ka0s Default and then puts the profile's stored and
-- applied skin back. A new profile, and every reset, wears the client's default skin
-- (NS.DEFAULT_SKIN, skinning-§2): Ka0s Default on Retail, WoW Forever on Forever. A case that pins
-- Ka0s Default's own pixels (a golden, a tooltip's gray) names the skin it was cut under. On Retail
-- it stores the default and moves nothing.
local function ka0sDefault(fn)
  return function(...)
    local appearance = NS.db.profile.settings.appearance
    local had = rawget(appearance, "skin")
    appearance.skin = "ka0s"
    NS.ApplySkinChoice()
    local ok, err = pcall(fn, ...)
    NS.db.profile.settings.appearance.skin = had
    NS.ApplySkinChoice()
    if not ok then error(err, 0) end
  end
end

-- The coin markup (F7, NS.Compat.CoinMarkup) read back as letters, so a farm or toast pin stays
-- readable: "763<gold icon> 45<silver icon>" is "763g 45s". Anything else passes through.
local COIN_LETTER = { Gold = "g", Silver = "s", Copper = "c" }
local function coinLetters(s)
  if type(s) ~= "string" then return s end
  return (s:gsub("|TInterface\\MoneyFrame\\UI%-(%a+)Icon[^|]*|t", COIN_LETTER))
end

-- A text's drawn width in a small template font (GameFontHighlightSmall, 10 px), estimated: the mock
-- measures nothing (GetStringWidth answers 0), so the money columns' fit (#46 F64) is checked against
-- this model rather than the client. Each coin icon (CoinMarkup's height 0: the font's height plus
-- its 2 px offset) is 12 px; a narrow glyph (space , . : ; ' / | ! i l t I) 3; another lowercase
-- letter 5; a digit, an upper-case letter or anything else 6. Color escapes draw nothing.
local NARROW = {}
for ch in (" ,.:;'/|!iltI"):gmatch(".") do NARROW[ch] = true end
local function textWidth(s)
  if type(s) ~= "string" then return 0 end
  local icons
  s, icons = s:gsub("|T[^|]*|t", "")
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  local w = icons * 12
  for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    if NARROW[ch] then w = w + 3 elseif ch:match("^%l$") then w = w + 5 else w = w + 6 end
  end
  return w
end
-- The full g/s/c value every money column must fit at its window's default and minimum size (#46 F64).
local FULL_MONEY = 123456789   -- 12,345g 67s 89c

_G.LH_TEST = Kit.expose{
  skinSwitch = Kit.skinSwitch,
  -- A suite that reads a running addon stands it up before its first case (tests/standup_support.lua).
  upFirst = dofile("tests/standup_support.lua")(NS),
  -- The kit's secret double (kit revision 38), for the tooltip readers' secret cases (#34).
  secret = Kit.secret, isSecret = Kit.isSecret,
  NS = NS, mocks = mocks, Loader = Loader,
  addonFiles = ADDON_FILES, suites = SUITES, lifecycle = LIFECYCLE,
  forever = FOREVER, bagIndex = bagIndex, ME = ME, nameKey = nameKey, ka0sDefault = ka0sDefault,
  RETAIL_ONLY = RETAIL_ONLY, retailWords = retailWords, rollWonLine = rollWonLine,
  coinLetters = coinLetters, textWidth = textWidth, FULL_MONEY = FULL_MONEY,
}

-- The kit's default leak budget, 256 MB. tests/suite_release.lua releases what each finished suite
-- leaves to the harness, so the run's live heap peaks about 64 MB over its start on Retail and 57 to 58
-- on WoW Forever (2026-12-07); before LootHistory#40 the retention reached 351 MB and needed an override.
-- The release is the kit's afterSuite hook (kit revision 71): it runs after each suite's last case and
-- before the leak gate measures.
local release = dofile("tests/suite_release.lua")(NS, mocks)
Kit.run{ dir = "tests/", suites = SUITES, afterSuite = function(suite) autoFarmOff(); release(suite) end }
