-- LibKa0s adoption seam tests: the degradation stubs, the `L` trap guards, and the library
-- tripwires that stand in where a module cannot express the trap at all.
--
-- Everything here is ABOUT the adoption rather than about a feature, which is why it is one suite
-- rather than scattered through the per-module ones: a reader asking "is this addon a faithful
-- LibKa0s consumer?" has one file to read.
--
-- With ONE exception, and it is a deliberate one. The five stub-PARITY cases moved out to
-- tests/test_surface_parity.lua in M4-09, because that path is where all nine addons in the
-- collection keep the same gate and a reader looking for it should not have to know which suite a
-- given repo filed it under. What stays here is the degraded install itself -- that every file
-- loads, that the notice is said once, that a bare `/lh` still answers -- which is behavior rather
-- than surface. Both suites build the environment through tests/degraded_env.lua.

local T = _G.LH_TEST
local NS, Loader = T.NS, T.Loader
local test, assertEqual, assertTrue, assertFalse =
  T.test, T.assertEqual, T.assertTrue, T.assertFalse

local LIB_FILES = {
  "libs/LibKa0s/Core.lua",
  -- New in v1.91.0, the peels (FU-L2), each a pure move in XML order: the pixel edges out of Core.lua
  -- (CorePixel 1), the HUD looks and the AceConfig confirmation box out of SkinPaintExtras.lua
  -- (SkinPaintHud 1, SkinAceConfirm 1) and the dropdown and its shared menu out of Widgets.lua
  -- (WidgetsDropdown 1). No member moves; the client loads every file of the XML, so the suite must too.
  "libs/LibKa0s/CorePixel.lua",
  -- New in v1.138.0: the icon crop (CoreIcon 1, lib.ICON_CROP / CropIcon / SetIcon).
  "libs/LibKa0s/CoreIcon.lua",
  -- New in v1.105.0: LibKa0s-Tooltip-1.0 (Tooltip 1), the tooltip placers. This addon wires
  -- nothing from it at re-vendor (adoption is owed, LibKa0s#92); the client loads it, so the suite must too.
  "libs/LibKa0s/Tooltip.lua",
  -- New in v1.123.0: LibKa0s-TooltipBlock-1.0, content in a tooltip someone else owns (LibKa0s#124).
  "libs/LibKa0s/TooltipBlock.lua",
  -- New in v1.138.0: the tooltip role table (TooltipBlockRoles 1, LibKa0s#142).
  "libs/LibKa0s/TooltipBlockRoles.lua",
  "libs/LibKa0s/Env.lua",
  -- New in v1.55.0: LibKa0s-Compat-1.0. core/Compat.lua wires its GetSpellName.
  "libs/LibKa0s/Compat.lua",
  -- New in v1.95.0: LibKa0s-Role-1.0. Nothing here wires it; the client loads it.
  "libs/LibKa0s/Role.lua",
  -- New in v1.41.0 (shipped at v1.40.0): LibKa0s-Lifecycle-1.0, the ONE latch both
  -- "be inert" reasons hold (slash-commands-§7). core/LifecycleSetup.lua resolves it at file load.
  "libs/LibKa0s/Lifecycle.lua",
  -- New in v1.137.0: LibKa0s-Stepper-1.0 (Stepper 1), the frame stepper and idle runner (LibKa0s#149).
  "libs/LibKa0s/Stepper.lua",
  -- New in v1.148.0: Stepper.Index (StepperIndex 1, SearchMaster#19). Nothing here indexes through it.
  "libs/LibKa0s/StepperIndex.lua",
  -- New in v1.55.0, in XML order: LibKa0s-Bus-1.0 (core/Constants.lua takes its `Catalog`) and
  -- LibKa0s-Schema-1.0 (settings/Schema.lua's runtime).
  "libs/LibKa0s/Bus.lua",
  "libs/LibKa0s/Schema.lua",
  "libs/LibKa0s/Pool.lua",
  "libs/LibKa0s/Item.lua",
  -- v1.114.0 (ForeverDB), v1.127.0 (Recipes, RecipesForever, GatherNodes) and v1.136.0/v1.137.0
  -- (ForeverDBCreatures, ForeverDBLoad) left LibKa0s.xml at v1.138.0 for the opt-in LibKa0sForever.xml
  -- (LibKa0s#153). This addon declares `LibKa0s forever: no.`, so none of them ships here.
  -- New in v1.119.0 (master; carried here from v1.121.0): LibKa0s-Verdict-1.0 (the Verdict shell and
  -- its ten secondaries, in XML order), Drop Watcher's verdict engine. Nothing here wires it; the
  -- client loads every file of the XML, so the suite must too.
  "libs/LibKa0s/Verdict.lua",
  "libs/LibKa0s/VerdictConstants.lua",
  "libs/LibKa0s/VerdictClassData.lua",
  "libs/LibKa0s/VerdictTierTokens.lua",
  "libs/LibKa0s/VerdictEvaluate.lua",
  "libs/LibKa0s/VerdictReads.lua",
  "libs/LibKa0s/VerdictCollect.lua",
  "libs/LibKa0s/VerdictFacts.lua",
  "libs/LibKa0s/VerdictScore.lua",
  "libs/LibKa0s/VerdictGear.lua",
  "libs/LibKa0s/VerdictSettings.lua",
  -- New in v1.75.0: LibKa0s-Glow-1.0, the stateless LibCustomGlow driver. This addon draws no
  -- glow and wires nothing from it; the client loads every file of the XML, so the suite must too.
  "libs/LibKa0s/Glow.lua",
  -- New in v1.79.0 (unreleased): LibKa0s-Toast-1.0, the toast notifier. This addon raises no toast
  -- and wires nothing from it; the client loads every file of the XML, so the suite must too.
  "libs/LibKa0s/Toast.lua",
  -- New in v1.121.0 (vendored first from its branch as v1.119.0, unreleased): LibKa0s-Feed-1.0
  -- (Feed, FeedModel, FeedRow, FeedInput), in XML order: the gain-feed host behind #38's loot toasts.
  -- v1.123.0 (unreleased, feedback round 2) adds FeedRowFit (peeled from FeedRow) and FeedPreview.
  "libs/LibKa0s/Feed.lua",
  "libs/LibKa0s/FeedModel.lua",
  "libs/LibKa0s/FeedRow.lua",
  "libs/LibKa0s/FeedRowFit.lua",
  "libs/LibKa0s/FeedInput.lua",
  "libs/LibKa0s/FeedPreview.lua",
  -- New in v1.96.0 and v1.99.0: LibKa0s-Callout-1.0 (Callout, CalloutSettings) and
  -- LibKa0s-WaypointArrow-1.0 (WaypointArrow, WaypointArrowSettings), in XML order. Nothing here
  -- wires either; the client loads them, so the suite must too.
  "libs/LibKa0s/Callout.lua",
  -- New in v1.109.0: CalloutRoute and CalloutSound, peeled out of Callout.lua (Callout 6), in XML order.
  "libs/LibKa0s/CalloutRoute.lua",
  "libs/LibKa0s/CalloutSound.lua",
  "libs/LibKa0s/CalloutSettings.lua",
  "libs/LibKa0s/WaypointArrow.lua",
  "libs/LibKa0s/WaypointArrowSettings.lua",
  -- New in v1.138.0: the shared waypoint provider list (WaypointArrowProvider 1, LibKa0s#141).
  "libs/LibKa0s/WaypointArrowProvider.lua",
  -- New in v1.84.0: LibKa0s-Charts-1.0 (Charts 1, ChartsRender 1), the Insights chart renderers.
  "libs/LibKa0s/Charts.lua",
  "libs/LibKa0s/ChartsRender.lua",
  -- New in v1.148.0: ctx:renderHeatmap (ChartsHeatmap 1, LibKa0s#169).
  "libs/LibKa0s/ChartsHeatmap.lua",
  "libs/LibKa0s/Media.lua",
  -- New in v1.74.0: the generated icon catalog, a second file of LibKa0s-Media-1.0 (key 5.1).
  "libs/LibKa0s/MediaIcons.lua",
  -- New in v1.78.0: LibKa0s-Skin-1.0, the skin engine (Skin 5) and its seven paired files, in XML
  -- order: the nine skins (SkinDefs 9), the paint primitives (SkinPaint 8, SkinPaintExtras 3,
  -- SkinPaintControls 6), the EllesmereUI provider (SkinEUI 1) and the AceGUI rows (SkinAce 3).
  -- Loading them builds no frame, timer or event until a host calls Skin:RegisterOwner.
  "libs/LibKa0s/Skin.lua",
  -- New in v1.84.0, the peels (LK-M2-PEEL), each a pure move in XML order: the owner tokens, the eight
  -- other skins, the flow engine, the id suggestions, the tabbed page, the skin picker's rows and the
  -- sim step panel's renderer.
  "libs/LibKa0s/SkinOwnerTokens.lua",
  "libs/LibKa0s/SkinDefs.lua",
  "libs/LibKa0s/SkinDefsOthers.lua",
  "libs/LibKa0s/SkinPaint.lua",
  "libs/LibKa0s/SkinPaintExtras.lua",
  -- New in v1.138.0: the bounded centered title (SkinPaintTitle 1, LibKa0s#140).
  "libs/LibKa0s/SkinPaintTitle.lua",
  "libs/LibKa0s/SkinPaintHud.lua",
  "libs/LibKa0s/SkinAceConfirm.lua",
  "libs/LibKa0s/SkinPaintControls.lua",
  -- New in v1.109.0: SkinPaintNav, the nav rail's paint peeled out of SkinPaintControls (20).
  "libs/LibKa0s/SkinPaintNav.lua",
  "libs/LibKa0s/SkinEUI.lua",
  "libs/LibKa0s/SkinAce.lua",
  "libs/LibKa0s/Widgets.lua",
  "libs/LibKa0s/WidgetsDropdown.lua",
  -- New in v1.66.0: ReorderList PEELS out of Widgets.lua into its own file and its own minor
  -- (WidgetsReorder 1), with no member change. The seam is NS.MakeReorderPool -> W.ReorderPool today
  -- (core/WidgetsSetup.lua; W.ReorderList before LibKa0s#161).
  "libs/LibKa0s/WidgetsReorder.lua",
  -- New in v1.48.0: the drag handle PEELS out of Widgets.lua as its own file and its own
  -- LibStub minor. This addon adopts nothing from it -- ConsumableMaster and Aura Master are
  -- the hosts that do -- but the client loads every file of the XML, so the suite must too.
  "libs/LibKa0s/WidgetsDragHandle.lua",
  -- New in v1.105.0: the drag handle's tooltip peels out of WidgetsDragHandle.lua (WidgetsDragHandleTip 1).
  "libs/LibKa0s/WidgetsDragHandleTip.lua",
  -- New in v1.69.0: the line chart (WidgetsLineChart 1, Widgets key 12.1.4.1), a fourth file of
  -- LibKa0s-Widgets-1.0 that attaches lib.LineChart / lib.ChartMath / lib.LINE_CHART.
  "libs/LibKa0s/WidgetsLineChart.lua",
  -- New in v1.70.0: the search-box autocomplete (WidgetsAutocomplete 1), a fifth file of
  -- LibKa0s-Widgets-1.0 that attaches lib.Autocomplete.
  "libs/LibKa0s/WidgetsAutocomplete.lua",
  -- New in v1.78.0: lib.CopyWindow peels out of Widgets.lua (WidgetsCopyWindow 1), no member change.
  "libs/LibKa0s/WidgetsCopyWindow.lua",
  -- New in v1.105.0: the library windows' header marks (WidgetsHeader 1, LibKa0s#86) and the bar
  -- row (WidgetsBar 1, LibKa0s#80), in XML order.
  "libs/LibKa0s/WidgetsHeader.lua",
  "libs/LibKa0s/WidgetsBar.lua",
  -- New in v1.123.0: WidgetsDragPlace, the unlock anchor's place spec (LibKa0s#120).
  "libs/LibKa0s/WidgetsDragPlace.lua",
  -- New in v1.132.0: WidgetsFramePick, the frame picker peeled from Aura Master (LK-FP).
  "libs/LibKa0s/WidgetsFramePick.lua",
  -- New in v1.134.0: WidgetsFade, the window fade (LibKa0s#98, LK-FADE).
  "libs/LibKa0s/WidgetsFade.lua",
  -- New in v1.137.0: WidgetsSearchBox (the search box peeled out, clear mark and debounce), WidgetsLoading
  -- and WidgetsVirtualList (LibKa0s#148, #149, X-6), in XML order.
  "libs/LibKa0s/WidgetsSearchBox.lua",
  "libs/LibKa0s/WidgetsLoading.lua",
  "libs/LibKa0s/WidgetsVirtualList.lua",
  -- New in v1.138.0: the pooled reorder list (WidgetsReorderPool 1, LibKa0s#161) and W.VirtualBand
  -- (WidgetsVirtualBand 1, LibKa0s#162), in XML order.
  "libs/LibKa0s/WidgetsReorderPool.lua",
  "libs/LibKa0s/WidgetsVirtualBand.lua",
  -- New in v1.148.0: the export windows' mode strip (WidgetsMarker 1, LibKa0s#171) and the library windows'
  -- one scale (WidgetsToolScale 1, LibKa0s#167).
  "libs/LibKa0s/WidgetsMarker.lua",
  "libs/LibKa0s/WidgetsToolScale.lua",
  -- New in v1.151.0: the save box (WidgetsSaveBox 1, and OptionsSaveBox 1 below, which puts it on a
  -- settings page's text rows).
  "libs/LibKa0s/WidgetsSaveBox.lua",
  -- New in v1.129.0: LibKa0s-Export-1.0 (Export 1, ExportWindow 1), in XML order (LibKa0s#122).
  "libs/LibKa0s/Export.lua",
  "libs/LibKa0s/ExportWindow.lua",
  -- New in v1.139.0: ExportChat 1, the export window's Print to Chat send, after ExportWindow.lua (XML order).
  "libs/LibKa0s/ExportChat.lua",
  "libs/LibKa0s/DebugLog.lua",
  -- New in v1.60.0: the diagnostics report, a second file of LibKa0s-DebugLog-1.0 (key 14.1) that
  -- lib:New installs on each instance. Loaded after DebugLog.lua, as the XML orders it.
  "libs/LibKa0s/DebugLogDiagnostics.lua",
  -- New in v1.65.0: the change gates and the at-enable queue, a third file of LibKa0s-DebugLog-1.0
  -- (key 18.2.1) that lib:New attaches to each instance. Loaded after DebugLogDiagnostics.lua.
  "libs/LibKa0s/DebugLogGates.lua",
  -- New in v1.78.0: the console window peels out of DebugLog.lua (DebugLogWindow 1), no member change.
  "libs/LibKa0s/DebugLogWindow.lua",
  -- New in v1.137.0: DebugLogTiming, the open timer and the long-frame watch (LibKa0s#149).
  "libs/LibKa0s/DebugLogTiming.lua",
  "libs/LibKa0s/Slash.lua",
  -- New in v1.66.0: the value parsers peel out of Slash.lua (SlashParse 1), no member change.
  "libs/LibKa0s/SlashParse.lua",
  -- New in v1.39.0: LibKa0s-Launcher-1.0, the minimap button and the broker plugin as one
  -- object registered twice (launcher-§1). core/LauncherSetup.lua resolves it at file load.
  "libs/LibKa0s/Launcher.lua",
  "libs/LibKa0s/Options.lua",
  -- New in v1.62.0: four peels, each a move with its own minor and no member change -- the page
  -- registry out of Options.lua (OptionsRegistry), the id surface out of OptionsWidgets.lua
  -- (OptionsIds, OptionsIdList) and the combat lock's page chrome out of OptionsTabs.lua
  -- (OptionsCombat). Listed in XML order because the client loads them and the suite must too.
  "libs/LibKa0s/OptionsRegistry.lua",
  "libs/LibKa0s/OptionsWidgets.lua",
  "libs/LibKa0s/OptionsFlow.lua",
  "libs/LibKa0s/OptionsIds.lua",
  "libs/LibKa0s/OptionsIdSuggest.lua",
  "libs/LibKa0s/OptionsIdList.lua",
  -- New in v1.39.0: the tab-strip and page-chrome PEEL out of Options.lua. It adds, removes and
  -- renames no member -- O.TabStrip, O.PageBanner, O.PageHeader, O.SubTabStrip and the eight
  -- O.__ geometry seams all still attach to the same instance under the same names -- so no
  -- caller here changed. It is listed because the client loads it and the suite must too.
  "libs/LibKa0s/OptionsTabs.lua",
  "libs/LibKa0s/OptionsTabbed.lua",
  "libs/LibKa0s/OptionsHeader.lua",
  "libs/LibKa0s/OptionsCombat.lua",
  -- New in v1.24.0: the schema COMPOSERS, which settings/Schema.lua calls at file load for its
  -- Master controls block. A file listed in LibKa0s.xml and missing from tests/run.lua's explicit
  -- load list is a file the client loads and the suite does not, so the composers would be nil in
  -- every headless run and present in every real one.
  "libs/LibKa0s/OptionsCompose.lua",
  -- New in v1.109.0: OptionsComposeMaster, the Master controls composers peeled out of
  -- OptionsCompose.lua (OptionsCompose 21), a secondary file of LibKa0s-Options-1.0.
  "libs/LibKa0s/OptionsComposeMaster.lua",
  "libs/LibKa0s/OptionsScroll.lua",
  "libs/LibKa0s/OptionsNav.lua",
  -- New in v1.73.0: O.Drawer (OptionsDrawer 1), an eleventh file of LibKa0s-Options-1.0. No page
  -- here draws a drawer; settings/OptionsSetup.lua's stub carries it as a no-op for parity.
  "libs/LibKa0s/OptionsDrawer.lua",
  -- New in v1.77.0: the Keybindings tab (OptionsKeybinds 4), a twelfth file of LibKa0s-Options-1.0.
  -- The stub in settings/OptionsSetup.lua carries its three members for parity.
  "libs/LibKa0s/OptionsKeybinds.lua",
  -- New in v1.78.0: the Appearance tab (OptionsAppearance 1), a thirteenth file of
  -- LibKa0s-Options-1.0. The stub in settings/OptionsSetup.lua carries its two members for parity.
  "libs/LibKa0s/OptionsAppearance.lua",
  -- New in v1.79.0 (unreleased): the first-run skin picker (OptionsSkinPicker 1), a fourteenth file
  -- of LibKa0s-Options-1.0. The stub in settings/OptionsSetup.lua carries its two members for parity.
  "libs/LibKa0s/OptionsSkinPicker.lua",
  -- New in v1.105.0: the skin picker's queue peels out of OptionsSkinPicker.lua (OptionsSkinPickerQueue 1).
  "libs/LibKa0s/OptionsSkinPickerQueue.lua",
  "libs/LibKa0s/OptionsSkinPickerRows.lua",
  -- New in v1.82.0: the switched sections (OptionsSwitch 1, `shownWhen`) peeled out of
  -- OptionsWidgets.lua, a fifteenth file of LibKa0s-Options-1.0. It adds no instance member, and
  -- no page here switches a section.
  "libs/LibKa0s/OptionsSwitch.lua",
  -- New in v1.83.0: the media pickers (OptionsMedia 1, the Ka0sMedia_* AceGUI types), a sixteenth
  -- file of LibKa0s-Options-1.0.
  "libs/LibKa0s/OptionsMedia.lua",
  -- New in v1.123.0: O.IconChooser (LibKa0s#123).
  "libs/LibKa0s/OptionsIconChooser.lua",
  -- New in v1.148.0: the composed rows' default sentence (LibKa0s#168) and the Window tab's rows peeled out
  -- of OptionsAppearance.lua, with Tool window scale (OptionsWindowTab 1, LibKa0s#167).
  "libs/LibKa0s/OptionsDefaultLine.lua",
  "libs/LibKa0s/OptionsWindowTab.lua",
  "libs/LibKa0s/OptionsSaveBox.lua",
  -- New in v1.86.0: LibKa0s-IconBrowser-1.0 (IconBrowserSources 1, IconBrowserWindow 1, IconBrowser 1),
  -- in XML order. This addon offers no icon chooser and wires nothing from it; the client loads
  -- every file of the XML, so the suite must too.
  "libs/LibKa0s/IconBrowserSources.lua",
  "libs/LibKa0s/IconBrowserWindow.lua",
  "libs/LibKa0s/IconBrowser.lua",
  -- New in v1.129.0: the lease and the stored pick peel out of IconBrowser.lua (IconBrowserLease 1).
  "libs/LibKa0s/IconBrowserLease.lua",
  "libs/LibKa0s/Perf.lua",
  -- New in v1.66.0: the capture (PerfSampler 1) and the command surface (PerfCommands 1) peel
  -- out of Perf.lua, in that XML order. This addon wires no Perf module; the client loads them.
  "libs/LibKa0s/PerfSampler.lua",
  "libs/LibKa0s/PerfCommands.lua",
  "libs/LibKa0s/PerfPanel.lua",
  -- New in v1.75.0: LibKa0s-Sim-1.0, the Compat answer seam and session (Sim 2), its step machine
  -- and verbs (SimTimeline 2) and its panel (SimPanel 2), in XML order. Loading them builds no
  -- frame, timer or event until a host calls NewSeam or New.
  "libs/LibKa0s/Sim.lua",
  "libs/LibKa0s/SimTimeline.lua",
  "libs/LibKa0s/SimPanel.lua",
  "libs/LibKa0s/SimPanelRender.lua",
}

-- ── the shared cause clause ──────────────────────────────────────────────────────────────────
--
-- Every LibKa0s seam in this addon explains a missing library through ONE sentence and differs only
-- in the consequence it appends. The clause is asserted verbatim because the whole point of it is
-- that a user running several Ka0s addons on a broken install reads the same sentence from each.

test("NS.LIBKA0S_MISSING is the shared cause clause, verbatim", function()
  assertEqual(NS.LIBKA0S_MISSING,
    "The LibKa0s library is missing from this installation of Ka0s Loot History " ..
    "(expected in libs/LibKa0s)")
end)

test("the cause clause is published on the HEALTHY path too, not only when the lib is absent",
  function()
    -- The later seams read it on both paths, so a clause set inside the `if not lib` branch would
    -- be nil in every install that actually has the library — i.e. in every install anyone tests.
    assertTrue(T.mocks.LibStub("LibKa0s-Core-1.0", true) ~= nil, "this run has the library")
    assertTrue(type(NS.LIBKA0S_MISSING) == "string" and NS.LIBKA0S_MISSING ~= "",
      "NS.LIBKA0S_MISSING must be set whether or not the library resolved")
  end)

-- ── degradation, exercised by loading the addon WITHOUT the library ──────────────────────────
--
-- Hand-stubbing `lib = nil` would test a branch rather than an install. tests/degraded_env.lua loads
-- every addon file into a fresh namespace over a fresh mock set that has never seen libs/LibKa0s,
-- which is exactly the state a user gets when the folder failed to extract. It was a local here
-- until M4-09 moved the stub-parity cases into tests/test_surface_parity.lua; two suites need the
-- same environment, and one builder is one thing to keep true.

local loadDegraded = dofile("tests/degraded_env.lua")

test("degraded install: every addon file loads with LibKa0s absent, with no error", function()
  local ok, err = pcall(loadDegraded)
  assertTrue(ok, "loading without libs/LibKa0s must degrade, not raise: " .. tostring(err))
end)

test("degraded install: the Core stub still prints a tagged, secret-safe line", function()
  local ns, lines = loadDegraded()
  ns.Print("hello", "world")
  -- Two lines: the one-shot notice, then the line the caller asked for.
  assertEqual(#lines, 2, "expected the notice plus the caller's line")
  assertEqual(lines[2], ns.PREFIX .. " hello world")
end)

test("degraded install: the notice explains the absence through the shared cause clause, once",
  function()
    local ns, lines = loadDegraded()
    ns.Print("one")
    ns.Print("two")
    ns.Print("three")
    assertEqual(lines[1], ns.PREFIX .. " " .. ns.LIBKA0S_MISSING ..
      "; running on reduced built-in fallbacks.")
    -- Said ONCE. A notice on every line turns a broken install into chat spam, and the smoke test
    -- for the degraded path checks exactly this in game.
    local seen = 0
    for _, line in ipairs(lines) do
      if line:find("running on reduced built-in fallbacks", 1, true) then seen = seen + 1 end
    end
    assertEqual(seen, 1, "the degradation notice must be announced exactly once")
  end)

test("degraded install: the Core stub answers every member the addon calls", function()
  local ns = loadDegraded()
  assertEqual(ns.SafeToString(1234), "1234")
  assertEqual(ns.SafeToString(nil), "nil")
  assertEqual(ns.SafeToString(true), "true")
  -- A table is not concat-safe, which is how the probe models a combat-protected value headlessly.
  assertEqual(ns.SafeToString({}), "<secret>")
  assertTrue(ns.IsConcatSafe("hi") == true)
  assertFalse(ns.IsConcatSafe({}))
  assertTrue(type(ns.Format) == "function", "NS.Format must exist on the degraded path")
  assertTrue(ns.Print == ns.Util.print,
    "NS.Util.print is the name core/LootHistory.lua reclaims from; the stub must publish both")
end)

test("NS.MakeCloseButton hands the library this addon's FOLDER name as the third argument", function()
  -- ANTI-PATTERNS #64, and the one case in this repo that exists for a bug nobody can see. The
  -- target is lib.MakeCloseButton(parent, onClick, addonName) and the wrapper takes two arguments;
  -- a two-argument passthrough still runs, still returns a button, and still passes every other
  -- case here -- the button just draws a multiplication sign forever, because a nil folder name
  -- means no texture path, and a texture that does not load draws nothing and raises nothing.
  --
  -- The FOLDER name specifically: "LootHistory", not the "Ka0s Loot History" title and not the
  -- LootHistory* frame-name prefix. They are three different questions this addon answers with two
  -- strings, and only one of them is a path component.
  local lib = T.mocks.LibStub("LibKa0s-Core-1.0", true)
  assertTrue(lib ~= nil, "LibKa0s-Core-1.0 did not register")
  local stock = lib.MakeCloseButton
  local seenParent, seenClick, seenName
  lib.MakeCloseButton = function(parent, onClick, addonName)
    seenParent, seenClick, seenName = parent, onClick, addonName
    return "button"
  end
  local parent, click = {}, function() end
  local got = NS.MakeCloseButton(parent, click)
  lib.MakeCloseButton = stock

  assertEqual(seenName, "LootHistory")
  assertTrue(seenParent == parent, "the parent frame must be forwarded unchanged")
  assertTrue(seenClick == click, "the OnClick handler must be forwarded unchanged")
  assertEqual(got, "button", "the wrapper must RETURN what the library built; a call site anchors it")
end)

test("every window this addon owns closes through that one wrapper", function()
  -- One wrapper is the point: the History title bar, the export modal and the export copy window
  -- all reach it through B:MakeCloseButton, so the folder name is passed in one place instead of
  -- three call sites remembering. A private lookalike here -- a factory that builds its own button
  -- rather than delegating -- is how this addon shipped a multiplication sign for four releases.
  local src = T.Loader.readFile("modules/Browser.lua")
  assertTrue(src:find("NS.MakeCloseButton(parent, onClick)", 1, true) ~= nil,
    "modules/Browser.lua's B:MakeCloseButton must delegate to the core seam")
  assertTrue(src:find("\\195\\151", 1, true) == nil,
    "no multiplication sign may be drawn here any more; the degraded one lives in core/CoreSetup.lua")
end)

test("degraded install: NS.MakeLineChart answers nil rather than a dead frame", function()
  local ns = loadDegraded()
  assertTrue(type(ns.MakeLineChart) == "function", "the seam is published on the degraded path too")
  assertEqual(ns.MakeLineChart({}, {}), nil)
end)

test("degraded install: NS.MakeResizable keeps today's grip, the floor, the lock and the save", function()
  -- The library-absent arm of core/CoreSetup.lua is the grip modules/Browser.lua drew before #33,
  -- moved, honoring the opts the browser passes (design D3.2). red under: a degraded stub answering
  -- nil (no grip at all), or a fallback that ignores canResize or minHeight.
  local ns, _, mocks = loadDegraded()
  assertTrue(type(ns.MakeResizable) == "function", "the degraded path must publish NS.MakeResizable")
  local stock = mocks.CreateFrame
  mocks.CreateFrame = function(kind, ...)
    local made = stock(kind, ...)
    if kind == "Button" then
      rawset(made, "SetNormalTexture", function(self, p) self.__normalArt = p end)
      rawset(made, "SetPoint", function(self, ...) self.__point = { ... } end)
    end
    return made
  end
  local f = stock("Frame")
  f:SetSize(1116, 700)
  local locked, stops = true, {}
  local ok, grip = pcall(ns.MakeResizable, f, {
    minWidth = 1116, minHeight = 460,
    canResize = function() return not locked end,
    onResizeStop = function(w, h) stops[#stops + 1] = { w, h } end,
  })
  mocks.CreateFrame = stock
  if not ok then error(grip, 0) end

  assertTrue(grip ~= nil and f.resizeGrip == grip, "the fallback must build and keep a grip")
  assertTrue(f.__resizable, "the fallback must make the frame resizable")
  assertEqual(f.__resizeBounds[1], 1116)
  assertEqual(f.__resizeBounds[2], 460)
  assertEqual(grip.__normalArt, "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  assertEqual(grip.__point[1], "BOTTOMRIGHT")
  assertEqual(grip.__point[2], -2, "the degraded grip keeps its old 2px inset")

  grip:__fire("OnMouseDown", "LeftButton")
  grip:__fire("OnMouseUp", "LeftButton")
  assertEqual(f.__sizingCount, 0, "a locked press must not start sizing")
  assertEqual(#stops, 0, "a release after a refused press must not save")

  locked = false
  grip:__fire("OnMouseDown", "LeftButton")
  f:SetSize(1300, 520)
  grip:__fire("OnMouseUp", "LeftButton")
  assertEqual(f.__sizingCount, 1)
  assertEqual(f.__stopCount, 1)
  assertEqual(#stops, 1, "the release that ends a sizing saves once")
  assertEqual(stops[1][1], 1300)
  assertEqual(stops[1][2], 520)
end)

test("degraded install: a locked fallback grip is hidden, refuses its press, and syncs back (R8B-GRIP)", function()
  -- The library-absent arm honors Core 22's `isLocked` the way the library does: hidden at build
  -- while locked, a press refused, NS.SyncResizeGrips re-reading it, the frame's OnShow too.
  -- red under: a fallback that ignores isLocked (the grip drawn while locked, or its press sizing),
  -- or a degraded path that publishes no NS.SyncResizeGrips.
  local ns, _, mocks = loadDegraded()
  assertEqual(type(ns.SyncResizeGrips), "function", "the degraded path must publish NS.SyncResizeGrips")
  local f = mocks.CreateFrame("Frame")
  f:SetSize(900, 500)
  f:Show()
  local locked = true
  local grip = ns.MakeResizable(f, { minWidth = 900, minHeight = 400, isLocked = function() return locked end })
  assertTrue(grip ~= nil, "the fallback builds a grip")
  assertFalse(grip:IsShown(), "built locked: hidden")
  assertTrue(grip:IsLocked())
  grip:__fire("OnMouseDown", "LeftButton")
  assertEqual(f.__sizingCount or 0, 0, "a locked press starts no sizing")
  locked = false
  ns.SyncResizeGrips()
  assertTrue(grip:IsShown(), "unlocked and synced: shown")
  locked = true
  f:__fire("OnShow")   -- the mock's Show fires no script; the client's does
  assertFalse(grip:IsShown(), "the frame's OnShow re-reads the lock")
end)

test("degraded install: a bare /lh prints help listing the verbs that still work", function()
  -- slash-commands-§3. It used to fall through the verb walk to the "unavailable" line, which
  -- blacks out the whole command surface in the one install where a user most needs to be told
  -- which commands survived — and six of them do, because they never went through the library AND
  -- their handlers reach nothing that did. `config` is the one that reads like a seventh and is
  -- not: its handler is host-owned, but it calls NS.Panel:Open, which reaches O.OpenOptionsPanel,
  -- a stub on this path. It is asserted ABSENT below for that reason. With the library present a
  -- bare /lh opens the settings panel instead (slash-commands-§3); that is not possible here, so
  -- the stub falls back to this help (the next case pins the fallback).
  local ns, lines = loadDegraded()
  ns.Slash:OnSlash("")
  local body = table.concat(lines, "\n")
  assertTrue(body:find(ns.LIBKA0S_MISSING, 1, true) ~= nil,
    "the help header must still explain WHY through the shared cause clause")
  -- `resetall` among them: it is AceDB's profile reset, and AceDB is not part of LibKa0s.
  for _, verb in ipairs({ "show", "hide", "toggle", "debug", "test", "purge", "resetall" }) do
    assertTrue(body:find("/lh " .. verb, 1, true) ~= nil,
      "a bare /lh must list the host-owned verb " .. verb .. ", which still works: " .. body)
  end
  for _, verb in ipairs({ "list", "get", "set", "reset", "version", "config" }) do
    assertTrue(body:find("/lh " .. verb .. "|", 1, true) == nil,
      "a bare /lh must not offer " .. verb .. ", which answers \"unavailable\" on this path")
  end
end)

test("degraded install: bare /lh skips the config verb, which cannot answer here, for help", function()
  -- The stub mirrors Slash minor 11: bare runs the registered `config` verb, else help. But
  -- `config` is registered on this path and only declines (the Options stub), so the stub's
  -- UNAVAILABLE_WITHOUT_LIB set keeps it out of the bare dispatch as it keeps it out of the list.
  -- Whitespace-only input is bare too.
  -- red under: a stub that runs `config` on bare input, which prints the "unavailable" line alone.
  for _, input in ipairs({ "", "   \t " }) do
    local ns, lines = loadDegraded()
    local called = 0
    for i, entry in ipairs(ns.COMMANDS) do
      if entry[1] == "config" then
        ns.COMMANDS[i] = { entry[1], entry[2], function() called = called + 1 end }
      end
    end
    local before = #lines
    ns.Slash:OnSlash(input)
    assertEqual(called, 0, "bare /lh must not run config on this path (input '" .. input .. "')")
    -- The one-shot degradation notice may come first: it is said on the first Print, not at load.
    local header
    for i = before + 1, #lines do
      if lines[i]:find(ns.Slash.HelpHeader(), 1, true) then header = i end
    end
    assertTrue(header ~= nil, "bare /lh prints the degraded help header: " .. table.concat(lines, " | "))
  end
end)

test("degraded install: /lh help prints the same degraded help list", function()
  local ns, lines = loadDegraded()
  local before = #lines
  ns.Slash:OnSlash("help")
  -- The one-shot degradation notice may come first: it is said on the first Print, not at load.
  local header
  for i = before + 1, #lines do
    if lines[i]:find(ns.Slash.HelpHeader(), 1, true) then header = i end
  end
  assertTrue(header ~= nil, "/lh help prints the degraded help header: " .. table.concat(lines, " | "))
  assertEqual(#lines - header, #ns.Slash.HelpRows(), "one row per working verb after the header")
end)

-- ── the `L` trap: the source guard ───────────────────────────────────────────────────────────
--
-- A descriptor field is not observable after `lib:New` returns, so the only way to pin "no
-- descriptor was ever handed this addon's locale table" is to read the seam files. The matcher
-- below is what does it, and it gets its own case (below) because a matcher nothing tests can be
-- narrowed back to a single anchored spelling while still reporting green.

--- True when `expr` — the right-hand side of an `L =` in a descriptor — EVALUATES to the addon's
--- locale table. Matching on the value rather than on one spelling is the whole point:
---
---   L = NS.L                     the table itself                        OFFENDER
---   L = NS.L or { ... }          NS.L is always truthy, so: the table    OFFENDER
---   L = NS.L and { ... } or nil  evaluates to the plain table            fine
---
--- An end-of-line-anchored `L = NS.L` misses the second spelling entirely and never looks at the
--- third, which is the legitimate form.
local function evaluatesToLocaleTable(expr)
  local rest = expr:match("^%s*NS%.L%s*(.-)%s*$")
  if not rest then return false end
  return rest:match("^and[%s(]") == nil and rest ~= "and"
end

test("the L-trap matcher flags the value, not one spelling (all three forms)", function()
  assertTrue(evaluatesToLocaleTable("NS.L"), "the bare table is the shipped-broken case")
  assertTrue(evaluatesToLocaleTable(" NS.L or { FOO = 'bar' }"),
    "NS.L is always truthy, so `or` never reaches the plain table")
  assertFalse(evaluatesToLocaleTable("NS.L and { FOO = 'bar' } or nil"),
    "the `and` form evaluates to the plain table and is the legitimate spelling")
  assertFalse(evaluatesToLocaleTable("{ FOO = 'bar' }"), "a plain literal is never an offender")
end)

test("no descriptor in this addon is handed NS.L", function()
  local SEAMS = {
    "core/CoreSetup.lua", "core/DebugLogSetup.lua", "core/WidgetsSetup.lua",
    "core/EnvSetup.lua",
    "settings/Slash.lua", "settings/OptionsSetup.lua", "settings/Panel.lua",
    "settings/Schema.lua",
    "core/PerfSetup.lua",
  }
  local checked = 0
  for _, path in ipairs(SEAMS) do
    local f = io.open(path, "r")
    if f then
      checked = checked + 1
      local body = f:read("*a"); f:close()
      for line in body:gmatch("[^\r\n]+") do
        -- Only a descriptor field, never `local L = ...` or a longer identifier ending in L.
        local rhs = line:match("^%s*L%s*=%s*(.*)$") or line:match("[,{]%s*L%s*=%s*(.*)$")
        if rhs then
          assertFalse(evaluatesToLocaleTable(rhs),
            path .. " hands a descriptor the addon-wide locale table: " .. line)
        end
      end
    end
  end
  assertTrue(checked > 0, "the seam list must name at least one file that exists")
end)

-- ── the library tripwires ────────────────────────────────────────────────────────────────────
--
-- Only DebugLog, Slash and Perf take an `L`, so only those three can express the trap and only
-- those three can carry a RENDERED assertion that a library string resolved to prose. Core and
-- Options cannot: a rendered assertion there is a case that cannot fail, which is worse than no
-- case because it reads as coverage. What stands in is a tripwire on the LIBRARY — it passes today
-- and goes red the day that module grows an `L`, which is the moment a guard would be needed.

test("tripwire — LibKa0s-Core-1.0 ships no STRINGS table", function()
  local core = T.mocks.LibStub("LibKa0s-Core-1.0", true)
  assertTrue(core ~= nil, "Core must be loaded")
  assertEqual(core.STRINGS, nil,
    "Core grew a STRINGS table: it can now express the L trap and needs a rendered assertion")
end)

test("tripwire — Core.lua's source names neither STRINGS nor a descriptor L", function()
  local src = Loader.readFile("libs/LibKa0s/Core.lua")
  assertEqual(src:find("STRINGS", 1, true), nil,
    "Core.lua names STRINGS: add a rendered assertion for Core's user-visible strings")
  assertEqual(src:find("d.L", 1, true), nil,
    "Core.lua reads a descriptor L: this addon must now pass a plain table or omit it")
end)

test("tripwire — Options.lua reads no descriptor L", function()
  -- The lib.STRINGS half of the Core tripwire deliberately does NOT transfer: Options.lua DOES
  -- ship a STRINGS table (DEFAULTS_LABEL, COMBAT_REFUSED, ...), so asserting its absence would
  -- fail on a module that is behaving correctly. What is asserted is that no host can override
  -- them — the source half alone.
  local src = Loader.readFile("libs/LibKa0s/Options.lua")
  assertEqual(src:find("d.L", 1, true), nil,
    "Options.lua grew a descriptor L: the settings panel is where a raw SCREAMING_SNAKE key is " ..
    "most visible, so this addon must pass a plain table or omit it")
end)

test("no rendered LibKa0s string in this addon is an unresolved SCREAMING_SNAKE key", function()
  -- The generic form of the per-module rendered assertions: whatever the seams render, none of it
  -- may look like a key. A resolved string is prose; an unresolved one is the key itself.
  local rendered = {}
  local core = T.mocks.LibStub("LibKa0s-Core-1.0", true)
  rendered[#rendered + 1] = core.SECRET
  for _, s in ipairs(rendered) do
    assertFalse(tostring(s):match("^[A-Z][A-Z0-9_]+$") ~= nil,
      "rendered as a raw locale key: " .. tostring(s))
  end
  assertTrue(#rendered > 0, "the list must not be empty, or this case cannot fail")
end)

-- ── vendor fidelity ──────────────────────────────────────────────────────────────────────────

test("every file of LibKa0s.xml is vendored and loads", function()
  local xml = Loader.readFile("libs/LibKa0s/LibKa0s.xml")
  local n = 0
  for file in xml:gmatch('<Script file="([^"]+)"/>') do
    n = n + 1
    local f = io.open("libs/LibKa0s/" .. file, "r")
    assertTrue(f ~= nil, "LibKa0s.xml lists " .. file .. " but libs/LibKa0s/ does not carry it")
    if f then f:close() end
  end
  assertEqual(n, #LIB_FILES,
    "tests/run.lua's explicit lib load list and LibKa0s.xml disagree about how many files ship")
end)

test("the vendored copy carries the library's MIT license", function()
  -- LICENSE ships INSIDE the payload as of v1.1.1, so a whole-folder copy carries it. Its absence
  -- means someone vendored file-by-file, which is the maneuver cross-major skew comes from.
  local f = io.open("libs/LibKa0s/LICENSE", "r")
  assertTrue(f ~= nil, "libs/LibKa0s/LICENSE is missing: the folder was not copied whole")
  if f then f:close() end
end)

-- ── module coverage: which majors this addon actually wires ──────────────────────────────────
--
-- Presence, not depth — depth is what the per-module suites assert. This exists so that a seam
-- file quietly failing to resolve its major (a mis-typed name, a vendored copy that did not
-- register) is a red case rather than a silently degraded addon that still passes everything else.

local function isFn(v) return type(v) == "function" end
local SEAM_PUBLISHED = {
  { "Core", function() return NS.Print ~= nil and NS.SafeToString ~= nil end },
  { "Media", function() return isFn(NS.Icon) and isFn(NS.MediaFont) end },
  { "DebugLog", function() return NS.DebugLog ~= nil and NS.Debug ~= nil end },
  { "Slash", function() return NS.Slash.CliList ~= nil and NS.Slash.LandingRows ~= nil end },
  { "Options", function() return NS.Options ~= nil and NS.Options.RenderRows ~= nil end },
  { "Widgets", function() return isFn(NS.MakeDropdown) and isFn(NS.CloseMenu) and isFn(NS.MakeLineChart) end },
  { "Env", function() return isFn(NS.Meta) and isFn(NS.Version) and isFn(NS.Zone) and isFn(NS.PlayerMapID) end },
  { "Pool", function() return type(NS.Pool) == "table" and isFn(NS.Pool.Acquire) end },
  { "Item", function() return type(NS.Item) == "table" and isFn(NS.Item.QualityLabel) end },
  { "Feed", function()
    return isFn(NS.NewFeed) and type(NS.FeedStub) == "table" and NS.FeedLib == T.mocks.LibStub("LibKa0s-Feed-1.0", true)
  end },
  -- The Tooltip page's icon picker (#34b, D32): published unchanged, as Quick Comms' seam does.
  { "IconBrowser", function()
    return NS.IconBrowserLib == T.mocks.LibStub("LibKa0s-IconBrowser-1.0", true) and isFn(NS.IconBrowserLib.New)
  end },
}

test("the eleven adopted majors all resolved, and the seams are wired to them", function()
  for _, major in ipairs({ "LibKa0s-Core-1.0", "LibKa0s-Media-1.0", "LibKa0s-DebugLog-1.0",
                           "LibKa0s-Slash-1.0", "LibKa0s-Options-1.0",
                           "LibKa0s-Widgets-1.0", "LibKa0s-Env-1.0",
                           "LibKa0s-Pool-1.0", "LibKa0s-Item-1.0", "LibKa0s-Feed-1.0",
                           "LibKa0s-IconBrowser-1.0" }) do
    assertTrue(T.mocks.LibStub(major, true) ~= nil, major .. " did not register")
  end
  -- Reached through the addon's own keys rather than through LibStub, so a seam that resolved the
  -- library and then failed to publish it is caught too. One named check per seam (LH-87: the case
  -- body stays under CCN 15).
  for _, seam in ipairs(SEAM_PUBLISHED) do assertTrue(seam[2](), seam[1] .. " seam not published") end
end)

test("every seam file resolves its major with the silent flag", function()
  -- LibStub without `, true` RAISES on a missing library. A seam whose whole purpose is to degrade
  -- would then take the addon down in exactly the install its stub exists for — and headlessly it
  -- would look fine, because a lookup table that never raises resolves to nil and passes.
  for _, path in ipairs({ "core/CoreSetup.lua", "core/DebugLogSetup.lua", "core/WidgetsSetup.lua",
                          "core/EnvSetup.lua", "core/PoolSetup.lua", "core/ItemSetup.lua",
                          "core/FeedSetup.lua", "core/IconBrowserSetup.lua", "core/Constants.lua", "core/Compat.lua", "core/CompatClient.lua",
                          "settings/Slash.lua", "settings/OptionsSetup.lua",
                          "settings/Schema.lua" }) do
    local src = Loader.readFile(path)
    local found = false
    for call in src:gmatch('LibStub%("LibKa0s%-[A-Za-z]+%-1%.0"[^)]*%)') do
      found = true
      assertTrue(call:find(", true", 1, true) ~= nil,
        path .. " resolves a LibKa0s major without the silent flag: " .. call)
    end
    assertTrue(found, path .. " resolves no LibKa0s major at all")
  end
end)

test("the Options page registry built every page this addon declares", function()
  -- SIX sub-pages, General, Tooltip (#34b), Toasts (#38), Farm (#39), Gold (#60) and Profiles LAST (options-ui-§3). The Filters and AH price sub-pages
  -- are tabs on General's strip since R6, so their registrations are gone rather than failing.
  -- Profiles "builds" headless too: its builder answers nil without AceDBOptions, which the
  -- registry counts as a page that opted out, not one that failed. Asserted as an exact, ordered
  -- set rather than a presence check, because a page registered and never removed is invisible to
  -- the latter.
  local built = {}
  for _, page in ipairs(NS.Options.__pages()) do built[#built + 1] = page.key end
  assertEqual(table.concat(built, " | "), "General | Tooltip | Toasts | Farm | Gold | Profiles",
    "a raising builder is reported and skipped, and a leftover registration is a page nobody drew")
end)

test("the Options descriptor passes addonName, the FOLDER name, to the library", function()
  -- LibKa0s#42. OptionsIdList draws a help mark's art from Interface\AddOns\<addonName>\libs\
  -- LibKa0s\media\icons\info, and the Options descriptor carries no other field that names the
  -- folder: parentTitle is the brand and mainPanelName is a frame global. A descriptor field is not
  -- observable after lib:New returns, so the source is the only place to pin it. The value is the
  -- first vararg, not a typed string: "Ka0s Loot History" here would build a path to nothing, and
  -- the library's loaded-addon guard would quietly draw the client glyph instead.
  --
  -- No item list here carries `help` today, so nothing visible rides on this; it protects the first
  -- help line anyone adds.
  local src = T.Loader.readFile("settings/OptionsSetup.lua")
  assertTrue(src:find("^local addonName, NS = %.%.%.") ~= nil,
    "settings/OptionsSetup.lua must keep its first vararg as `addonName`, not discard it as `_`")
  local desc = src:match("NS%.Options = lib:New%((%b{})%)")
  assertTrue(desc ~= nil, "settings/OptionsSetup.lua must build NS.Options through lib:New({ ... })")
  assertTrue(desc:find("addonName%s*=%s*addonName%s*,") ~= nil,
    "the Options descriptor must carry `addonName = addonName,`")
end)

test("the Options descriptor's set answers whether the write was stored", function()
  -- red under: a wrapper that drops Schema:Set's answer, so a text row's save box cannot tell a refused
  -- save from a stored one (options-ui-§36, LibKa0s v1.151.0).
  local desc
  local env = setmetatable({
    LibStub = function() return { New = function(_, d) desc = d; return {} end } end,
  }, { __index = T.mocks })
  local ns = { Schema = { Set = function(_, path, v)
    if path == "good" then return true end
    return false, "invalid value: " .. tostring(v)
  end } }
  Loader.loadAll({ "settings/OptionsSetup.lua" }, ns, env)
  assertEqual(desc.set("good", 1), true)
  assertEqual(desc.set("bad", 1), false)
  assertEqual(select("#", desc.set("bad", 1)), 1, "the reason stays with the seam, which logs it")
end)

test("the Options descriptor's applyDefault answers whether the row was reset", function()
  -- red under: a wrapper that drops Schema:ApplyDefault's answer, so a page's Defaults cannot tell a row it
  -- left alone from one it wrote and forgets unsaved text it did not reset (LibKa0s v1.151.1, Options 45).
  local desc
  local env = setmetatable({
    LibStub = function() return { New = function(_, d) desc = d; return {} end } end,
  }, { __index = T.mocks })
  local ns = { Schema = { ApplyDefault = function(_, row)
    if row.default ~= nil then return true end
    return false, "no default"
  end } }
  Loader.loadAll({ "settings/OptionsSetup.lua" }, ns, env)
  assertEqual(desc.applyDefault({ default = 1 }), true)
  assertEqual(desc.applyDefault({}), false)
  assertEqual(select("#", desc.applyDefault({})), 1)
end)

test("the vendored info art the help mark points at is declared and on disk", function()
  -- The one residual the library's guard cannot catch: a correct folder name with the art missing
  -- (a partial vendor, or a payload outside libs/LibKa0s). The path would build and draw nothing.
  -- Since v1.75.0 the copy ships only the icons CLAUDE.md's `LibKa0s icons:` line declares, and
  -- the prune removes an undeclared `info` without a word, so the declaration is asserted first:
  -- the help mark is library-drawn (settings/Panel.lua's IdList passes no helpIcon).
  -- From feedback round F22 the line is `all` (the Tooltip page's icon browser), which ships it.
  local VendorSync = dofile("tests/_kit/vendor_sync.lua")
  local decl = VendorSync.iconDeclaration(Loader.readFile("CLAUDE.md"))
  assertTrue(type(decl) == "table" and (decl.mode == "list" or decl.mode == "all"),
    "CLAUDE.md carries no `LibKa0s icons:` line under its provenance line")
  local declared = decl.mode == "all"
  for _, name in ipairs(decl.names or {}) do if name == "info" then declared = true end end
  assertTrue(declared, "CLAUDE.md's `LibKa0s icons:` line does not declare `info`, so the prune "
    .. "removes the help mark's art and the mark draws blank")
  local f = io.open("libs/LibKa0s/media/icons/info.tga", "rb")
  assertTrue(f ~= nil, "libs/LibKa0s/media/icons/info.tga is missing: the folder was not copied whole")
  if f then f:close() end
end)

-- ── degraded Core stub: the minor-8 surface (LK-10, LK-11) ────────────────────────────────────
--
-- The stub mirrors Core minor 8 in one rung each. printer.Format pcalls string.format, so a secret
-- reaching a NUMERIC slot falls back to a joined line instead of raising; the SafeRegister family
-- pcalls the registration with no C_EventUtils front gate and appends a refused name once to the
-- caller's list.

test("degraded install: NS.Format with a secret in a %d slot prints a line and raises nothing",
  function()
    local ns, lines = loadDegraded()
    local ok, err = pcall(ns.Format, "%d rows", {})
    assertTrue(ok, "the degraded NS.Format raised on a secret in a %d slot: " .. tostring(err))
    assertEqual(lines[#lines], ns.PREFIX .. " %d rows <secret>")
    ns.Format("%d rows", 3)
    assertEqual(lines[#lines], ns.PREFIX .. " 3 rows", "a satisfiable format is untouched")
  end)

test("degraded install: the SafeRegister stubs isolate a refused name and record it once",
  function()
    local ns = loadDegraded()
    assertTrue(type(ns.RejectedEvents) == "table", "NS.RejectedEvents must exist on both paths")
    local got = {}
    local target = {
      RegisterEvent = function(_, event)
        if event == "GONE" then error("Attempt to register unknown event \"GONE\"") end
        got[#got + 1] = event
      end,
      RegisterUnitEvent = function(_, event, u1)
        if event == "GONE" then error("Attempt to register unknown event \"GONE\"") end
        got[#got + 1] = event .. ":" .. tostring(u1)
      end,
    }
    local rejected = {}
    assertTrue(ns.SafeRegisterEvent(target, "A", nil, rejected) == true)
    assertTrue(ns.SafeRegisterEvent(target, "GONE", nil, rejected) == false)
    assertTrue(ns.SafeRegisterUnitEvent(target, "GONE", rejected, "player") == false)
    assertTrue(ns.SafeRegisterUnitEvent(target, "U", rejected, "player") == true)
    assertEqual(ns.SafeRegisterEvents(target, { "B", "GONE", "C" }, nil, rejected), 2)
    assertEqual(table.concat(got, ","), "A,U:player,B,C")
    assertEqual(table.concat(rejected, ","), "GONE", "a refused name is appended once")
  end)

test("v1.69.0: the line chart is vendored and attached to the Widgets major", function()
  local W = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  assertTrue(W ~= nil and type(W.LineChart) == "function",
    "lib.LineChart missing: re-vendor v1.69.0")
  assertTrue(W.MODULES.WidgetsLineChart >= 1) -- 2 since v1.70.0, pinned there
  assertTrue(T.KIT_VERSION >= 37) -- 38 since v1.71.0, pinned there
end)

test("v1.70.0: the autocomplete is vendored; the line chart takes pxPerPoint", function()
  local W = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  assertTrue(W ~= nil and type(W.Autocomplete) == "function",
    "lib.Autocomplete missing: re-vendor v1.70.0")
  assertTrue(W.MODULES.WidgetsAutocomplete >= 1) -- 2 since v1.71.0, pinned there
  assertTrue(W.MODULES.WidgetsLineChart >= 2) -- 3 since v1.71.0, pinned there
  assertTrue(T.KIT_VERSION >= 37) -- 38 since v1.71.0, pinned there
end)
