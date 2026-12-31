-- LibKa0s release pins: one case per vendored tag, pinning the minors that tag moved and the test
-- kit revision it paired with. Peeled out of tests/test_libka0s.lua on 2026-11-27 (the v1.118.0
-- re-vendor took that suite past layout-§1's 1500-line cap); the cases moved verbatim. When a later
-- tag moves a minor again, the older case's exact pin becomes a floor and the new case pins it.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue =
  T.test, T.assertEqual, T.assertTrue

-- v1.71.0 moves five minors and the kit, with no surface added: the chart clips its segments and
-- re-syncs the hover on every render, the autocomplete re-installs its hooks per call, a number
-- row refuses nan and the infinities, Env and OptionsIdList drop the bare-global addon-API rungs,
-- and kit revision 38's --list Totals leave declared skips out of Total.
test("v1.71.0: the vendored minors and the kit revision match the release", function()
  local W = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  assertTrue(W ~= nil and type(W.MODULES) == "table", "Widgets missing: re-vendor v1.71.0")
  assertTrue(W.MODULES.WidgetsLineChart >= 3) -- 4 since v1.78.0, pinned there
  assertTrue(W.MODULES.WidgetsAutocomplete >= 2) -- 3 since v1.77.0, pinned there
  local S = T.mocks.LibStub("LibKa0s-Slash-1.0", true)
  assertTrue(S.MODULES.Slash >= 20) -- 21 since v1.84.0, pinned there
  assertEqual(S.MODULES.SlashParse, 2)
  assertEqual(T.mocks.LibStub("LibKa0s-Env-1.0", true).MODULES.Env, 2)
  assertTrue(T.mocks.LibStub("LibKa0s-Options-1.0", true).MODULES.OptionsIdList >= 4) -- 5 since v1.75.0, pinned there
  assertTrue(T.KIT_VERSION >= 38) -- 41 since v1.75.0, pinned there
end)

-- v1.75.0 (from v1.71.0, the three releases between never vendored here): Widgets 13 (W.SearchBox,
-- W.TestStrip), Item 3 (Item.BonusIDsFromLink), the comment-only Core 11, DebugLog 20,
-- OptionsIdList 5 and PerfPanel 7, DebugLogDiagnostics 3, OptionsTabs 9 (O.__releaseChrome gone),
-- Options 29 with OptionsDrawer 1 (v1.73.0), Media 5 with MediaIcons 1 (v1.74.0), Perf 15
-- (v1.72.0), the new majors Glow 1 and Sim 1 (SimTimeline 1, SimPanel 1), and kit revision 41.
-- W.StepPanel was withdrawn before release, so no WidgetsStepPanel file ships.
test("v1.75.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.75.0")
    return lib.MODULES, lib
  end
  assertTrue(modules("LibKa0s-Core-1.0").Core >= 11) -- 12 since v1.77.0, pinned there
  assertEqual(modules("LibKa0s-Item-1.0").Item, 3)
  assertTrue(modules("LibKa0s-Glow-1.0").Glow >= 1) -- 2 since v1.85.0, pinned there
  local media = modules("LibKa0s-Media-1.0")
  assertTrue(media.Media >= 5) -- 8 since v1.78.0 (re-cut), pinned there
  assertEqual(media.MediaIcons, 1)
  local widgets = modules("LibKa0s-Widgets-1.0")
  assertTrue(widgets.Widgets >= 13) -- 14 since v1.76.0, pinned there
  assertTrue(widgets.WidgetsStepPanel == nil, "W.StepPanel was withdrawn before v1.75.0 shipped")
  local debugLog = modules("LibKa0s-DebugLog-1.0")
  assertTrue(debugLog.DebugLog >= 20) -- 21 since v1.77.0, pinned there
  assertTrue(debugLog.DebugLogDiagnostics >= 3) -- 4 since v1.78.0, pinned there
  local options = modules("LibKa0s-Options-1.0")
  assertTrue(options.Options >= 29) -- 30 since v1.77.0, pinned there
  assertTrue(options.OptionsIdList >= 5) -- 6 since v1.78.0, pinned there
  assertTrue(options.OptionsTabs >= 9) -- 10 since v1.78.0, pinned there
  assertTrue(options.OptionsDrawer >= 1) -- 2 since v1.78.0, pinned there
  -- O.Drawer attaches to each instance lib:New builds, not to the module table LibStub answers.
  assertTrue(type(NS.Options.Drawer) == "function", "O.Drawer missing: OptionsDrawer did not attach")
  local perf = modules("LibKa0s-Perf-1.0")
  assertTrue(perf.Perf >= 15) -- 16 since v1.92.0, pinned there
  assertTrue(perf.PerfPanel >= 7) -- 8 since v1.76.0 (LK-91), pinned there
  local sim, S = modules("LibKa0s-Sim-1.0")
  -- Sim 2 / SimTimeline 2: the local v1.75.0 tag moved to carry LK-26 (Start reads scenarios live).
  -- SimPanel 2: it moved again to carry LK-27 (the picker reads its scenario at use).
  assertTrue(sim.Sim >= 2) -- 3 since v1.105.0, pinned there
  assertTrue(sim.SimTimeline >= 2) -- 3 since v1.76.0, pinned there
  assertTrue(sim.SimPanel >= 2) -- 3 since v1.75.1, pinned there
  assertEqual(S.__timelineShellMinor, S.MINOR, "SimTimeline is not paired on the Sim shell's minor")
  assertEqual(S.__panelShellMinor, S.MINOR, "SimPanel is not paired on the Sim shell's minor")
  assertTrue(T.KIT_VERSION >= 41) -- 42 since v1.77.0, pinned there
end)

-- v1.75.1: SimPanel 3 (a disabled step row or control still shows its tip: the played steps' tips,
-- this addon's `/lh sim` loot step among them, drew nothing in game); nothing else moves.
test("v1.75.1: the vendored minors and the kit revision match the release", function()
  local S = T.mocks.LibStub("LibKa0s-Sim-1.0", true)
  assertTrue(S ~= nil and type(S.MODULES) == "table", "Sim missing: re-vendor v1.75.1")
  assertTrue(S.MODULES.SimPanel >= 3) -- 4 since v1.75.2, pinned there
  assertTrue(S.MODULES.Sim >= 2) -- 3 since v1.105.0, pinned there
  assertTrue(S.MODULES.SimTimeline >= 2) -- 3 since v1.76.0, pinned there
  assertTrue(T.KIT_VERSION >= 41) -- 42 since v1.77.0, pinned there
end)

-- v1.75.2: SimPanel 4 (the picker's scenario dropdown takes the width the bar leaves, so a long
-- scenario name no longer wraps); nothing else moves.
test("v1.75.2: the vendored minors and the kit revision match the release", function()
  local S = T.mocks.LibStub("LibKa0s-Sim-1.0", true)
  assertTrue(S ~= nil and type(S.MODULES) == "table", "Sim missing: re-vendor v1.75.2")
  assertTrue(S.MODULES.SimPanel >= 4) -- 5 since v1.76.0, pinned there
  assertTrue(S.MODULES.Sim >= 2) -- 3 since v1.105.0, pinned there
  assertTrue(S.MODULES.SimTimeline >= 2) -- 3 since v1.76.0, pinned there
  assertTrue(T.KIT_VERSION >= 41) -- 42 since v1.77.0, pinned there
end)

-- v1.76.0: SimTimeline 3 and SimPanel 5 (a typed or clicked start plays on its own; Run all is gone,
-- the controls are Pause/Resume, Restart and Stop), Widgets 14 (W.TestStrip's `kind = "sim"`
-- flavor, strip.kind); Sim 2 and every other file unchanged, kit revision 41 unchanged. The local
-- tag then moved for LK-91 (9949368 -> 7e81ff7): PerfPanel 8 and a same-minor SimPanel 5 bound a
-- step-panel label short of the command column, so a long label truncates instead of overlapping.
test("v1.76.0: the vendored minors and the kit revision match the release", function()
  local S = T.mocks.LibStub("LibKa0s-Sim-1.0", true)
  assertTrue(S ~= nil and type(S.MODULES) == "table", "Sim missing: re-vendor v1.76.0")
  assertTrue(S.MODULES.Sim >= 2) -- 3 since v1.105.0, pinned there
  assertEqual(S.MODULES.SimTimeline, 3)
  assertTrue(S.MODULES.SimPanel >= 5) -- 6 since v1.77.0, pinned there
  assertEqual(S.__timelineShellMinor, S.MINOR, "SimTimeline is not paired on the Sim shell's minor")
  assertEqual(S.__panelShellMinor, S.MINOR, "SimPanel is not paired on the Sim shell's minor")
  local W = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  assertTrue(W ~= nil and type(W.MODULES) == "table", "Widgets missing: re-vendor v1.76.0")
  assertTrue(W.MODULES.Widgets >= 14) -- 15 since v1.77.0, pinned there
  local P = T.mocks.LibStub("LibKa0s-Perf-1.0", true)
  assertTrue(P ~= nil and type(P.MODULES) == "table", "Perf missing: re-vendor v1.76.0")
  assertTrue(P.MODULES.PerfPanel >= 8) -- 9 since v1.77.0, pinned there
  assertTrue(T.KIT_VERSION >= 41) -- 42 since v1.77.0, pinned there
end)

-- v1.77.0: Core 12 (Core.RaiseStaticPopups), DebugLog 21, PerfPanel 9 and SimPanel 6 (the debug
-- console, perf panel and sim panel are toplevel and re-raise a shown StaticPopup), Widgets 15 and
-- WidgetsAutocomplete 3 (menus clamped to the screen), WidgetsDragHandle 5 (a level offset and
-- parent alpha), Options 30 with OptionsIds 3, OptionsCombat 2, OptionsCompose 11 (O.StrataTooltip at
-- 8; Master controls notes and the Master opacity label at 9, group tooltips at 10, O.ResetAllTooltip
-- at 11, when the tag moved for the settings layout)
-- and the new twelfth file OptionsKeybinds 4 (the Keybindings tab; one key button and Clear per row
-- at 4, when the tag moved again for the owner's follow-up), and kit revision 42 (binding mock,
-- frame-layer recorder, Bindings.xml check). Every other file unchanged.
test("v1.77.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.77.0")
    return lib.MODULES
  end
  assertTrue(modules("LibKa0s-Core-1.0").Core >= 12) -- 13 since v1.78.0, pinned there
  assertTrue(modules("LibKa0s-DebugLog-1.0").DebugLog >= 21) -- 22 since v1.78.0, pinned there
  assertTrue(modules("LibKa0s-Perf-1.0").PerfPanel >= 9) -- 10 since v1.78.0, pinned there
  local sim = modules("LibKa0s-Sim-1.0")
  assertTrue(sim.Sim >= 2) -- 3 since v1.105.0, pinned there
  assertEqual(sim.SimTimeline, 3)
  assertTrue(sim.SimPanel >= 6) -- 7 since v1.78.0, pinned there
  local widgets = modules("LibKa0s-Widgets-1.0")
  assertTrue(widgets.Widgets >= 15) -- 16 since v1.78.0, pinned there
  assertTrue(widgets.WidgetsDragHandle >= 5) -- 6 since v1.78.0, pinned there
  assertTrue(widgets.WidgetsAutocomplete >= 3) -- 4 since v1.78.0, pinned there
  local options = modules("LibKa0s-Options-1.0")
  assertTrue(options.Options >= 30) -- 33 since v1.78.0, pinned there
  assertTrue(options.OptionsIds >= 3) -- 4 since v1.78.0, pinned there
  assertTrue(options.OptionsCombat >= 2) -- 3 since v1.78.0, pinned there
  assertTrue(options.OptionsCompose >= 11) -- 12 since v1.78.0, pinned there
  assertTrue(options.OptionsKeybinds >= 4) -- 5 since v1.78.0, pinned there
  -- The tab's members and the strata tooltip attach to each instance lib:New builds.
  assertTrue(type(NS.Options.KeybindingsTab) == "function", "O.KeybindingsTab missing: OptionsKeybinds did not attach")
  assertTrue(type(NS.Options.StrataTooltip) == "function", "O.StrataTooltip missing: OptionsCompose 8 did not attach")
  assertTrue(type(NS.Options.ResetAllTooltip) == "function", "O.ResetAllTooltip missing: OptionsCompose 11 did not attach")
  assertTrue(T.KIT_VERSION >= 42) -- 43 since v1.78.0, pinned there
end)

-- v1.78.0: skinning, leg 1. The new major LibKa0s-Skin-1.0 (Skin 4, SkinDefs 4, SkinPaint 2,
-- SkinPaintExtras 1, SkinPaintControls 1, SkinEUI 1, SkinAce 1); Core 13 and Widgets 16 (a skin
-- owner on the library's controls) with WidgetsReorder 2, WidgetsDragHandle 6, WidgetsLineChart 4,
-- WidgetsAutocomplete 4 and the new WidgetsCopyWindow 1; Media 6 (the five OFL skin faces and the
-- Glass art); DebugLog 22, DebugLogDiagnostics 4 and the new DebugLogWindow 1; Options 33 with
-- OptionsRegistry 3, OptionsWidgets 35, OptionsIds 4, OptionsIdList 6, OptionsTabs 10,
-- OptionsCombat 3, OptionsCompose 12 (fromSkin), OptionsScroll 6, OptionsNav 3, OptionsDrawer 2,
-- OptionsKeybinds 5 and the new thirteenth file OptionsAppearance 1 (the Appearance tab);
-- PerfPanel 10 and SimPanel 7 (the tool windows follow their owner); kit revision 43 (the paint
-- recorder). Every other file unchanged. The local tag was re-cut four times before it shipped
-- (fb7b7a3 -> a3790f4 -> 7ec0e0a -> 65a23cb -> 7bc3e9b): Media 7 skips a key LibSharedMedia
-- already holds (LK-A1), SkinDefs 5 adds the bind-state and danger Semantic tokens (LK-A2),
-- SkinDefs 6 adds eleven tokens for the rest of LootHistory's constants (LK-A3), and SkinPaint 3
-- puts an EditBox's face back by path, never its anonymous font object (LK-A4: the Forever ->
-- Midnight client crash). Re-cut a fifth time (-> fe7c3fc) for the owner's skin notes
-- (SF-01..SF-14 of Ka0sAddonsCommonTasks docs/2026-10-26-SKIN_FEEDBACK/): SkinDefs 7 retunes the
-- skins, SkinPaint 4 makes font sizes relative to Ka0s Default's, SkinPaintControls 2 dims a
-- disabled button and squares Ka0s Default's checkbox. Re-cut a sixth time (-> 8291ecc) for the
-- owner's second round (SF-16..SF-22): SkinPaint 5 and SkinPaintExtras 2 give every labeled string
-- the skin's face (dark labels shadowless), SkinPaintControls 3 draws one slider shape. Re-cut again
-- (-> 55883fa) for the owner's fifth round (R5-01..R5-04 of docs/2026-10-28-SKIN_ROUND5/): a scroll
-- corridor and one flat knob (SkinDefs 10, SkinPaintControls 7, OptionsScroll 8), the window edge
-- on a holder above its children (SkinPaint 9), a font family per skin (Media 8, SkinDefs 11), and
-- arrows in each skin's accent (SkinDefs 12, SkinPaint 10, SkinPaintControls 8); then (-> b2f6ec6)
-- Azeroth's window frame as thin as the others' (SkinDefs 13, R5-09). The kit stays at 43.
test("v1.78.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.78.0")
    return lib.MODULES
  end
  assertTrue(modules("LibKa0s-Core-1.0").Core >= 13) -- 14 since v1.81.0, pinned there
  local media = modules("LibKa0s-Media-1.0")
  assertTrue(media.Media >= 8) -- 9 since v1.79.0, pinned there
  assertEqual(media.MediaIcons, 1)
  local skin = modules("LibKa0s-Skin-1.0")
  assertTrue(skin.Skin >= 5) -- 6 since v1.79.0, pinned there
  assertTrue(skin.SkinDefs >= 13) -- 14 since v1.79.0, pinned there
  assertTrue(skin.SkinPaint >= 10) -- 11 since v1.80.0, 12 since v1.81.0, pinned there
  assertTrue(skin.SkinPaintExtras >= 3) -- 4 since v1.79.0, pinned there
  assertTrue(skin.SkinPaintControls >= 8) -- 9 since v1.80.0, 10 since v1.81.0, pinned there
  assertTrue(skin.SkinEUI >= 1) -- 2 since v1.80.0, pinned there
  assertTrue(skin.SkinAce >= 3) -- 4 since v1.80.0, pinned there
  local widgets = modules("LibKa0s-Widgets-1.0")
  assertTrue(widgets.Widgets >= 16) -- 17 since v1.81.0, pinned there
  assertTrue(widgets.WidgetsReorder >= 2) -- 3 since v1.81.0, pinned there
  assertTrue(widgets.WidgetsDragHandle >= 6) -- 7 since v1.81.0, pinned there
  assertTrue(widgets.WidgetsLineChart >= 4) -- 5 since v1.81.0, pinned there
  assertTrue(widgets.WidgetsAutocomplete >= 4) -- 5 since v1.81.0, pinned there
  assertTrue(widgets.WidgetsCopyWindow >= 1) -- 2 since v1.81.0, pinned there
  local debugLog = modules("LibKa0s-DebugLog-1.0")
  assertTrue(debugLog.DebugLog >= 22) -- 23 since v1.105.0, pinned there
  assertTrue(debugLog.DebugLogDiagnostics >= 4) -- 5 since v1.79.0, pinned there
  assertTrue(debugLog.DebugLogWindow >= 1) -- 2 since v1.81.0, pinned there
  local options = modules("LibKa0s-Options-1.0")
  assertTrue(options.Options >= 33) -- 34 since v1.79.0, pinned there
  assertTrue(options.OptionsRegistry >= 3) -- 4 since v1.79.0, pinned there
  assertTrue(options.OptionsWidgets >= 35) -- 36 since v1.81.0, pinned there
  assertTrue(options.OptionsIds >= 4) -- 5 since v1.81.0, pinned there
  assertTrue(options.OptionsIdList >= 6) -- 7 since v1.81.0, pinned there
  assertTrue(options.OptionsTabs >= 10) -- 11 since v1.81.0, pinned there
  assertTrue(options.OptionsCombat >= 3) -- 4 since v1.85.0, pinned there
  assertTrue(options.OptionsCompose >= 12) -- 13 since v1.80.0, pinned there
  assertTrue(options.OptionsScroll >= 8) -- 9 since v1.81.0, pinned there
  assertTrue(options.OptionsNav >= 3) -- 4 since v1.81.0, pinned there
  assertTrue(options.OptionsDrawer >= 2) -- 3 since v1.81.0, pinned there
  assertTrue(options.OptionsKeybinds >= 5) -- 6 since v1.81.0, pinned there
  assertTrue(options.OptionsAppearance >= 2) -- 3 since v1.79.0, pinned there
  -- The Appearance tab's two members attach to each instance lib:New builds.
  assertTrue(type(NS.Options.AppearanceTab) == "function", "O.AppearanceTab missing: OptionsAppearance did not attach")
  assertTrue(type(NS.Options.AppearanceRows) == "function", "O.AppearanceRows missing: OptionsAppearance did not attach")
  assertTrue(modules("LibKa0s-Perf-1.0").PerfPanel >= 10) -- 11 since v1.81.0, pinned there
  assertTrue(modules("LibKa0s-Sim-1.0").SimPanel >= 7) -- 8 since v1.81.0, pinned there
  assertTrue(T.KIT_VERSION >= 43) -- 44 since v1.79.0, pinned there
end)

-- v1.79.0 (unreleased, branch feat/2026-10-28-skin-overrides-picker): the font and texture
-- overrides and the first-run skin picker (LibKa0s#63, #64). Skin 6 (GetOverride, SetOverride, the
-- overrides laid over the tokens, WriteChoice's media), SkinPaintExtras 4 (S.BarTexture),
-- OptionsAppearance 3 (the tab labeled "Skin" and its Font and texture section), Options 34 with
-- the new fourteenth file OptionsSkinPicker 1 (O.SkinPicker, O.HideSkinPicker), DebugLogDiagnostics
-- 5 (Toast in the report's major list) and the new major LibKa0s-Toast-1.0 (Toast 1); kit revision
-- 44 (StatusBar fidelity in the paint mock). Then SO-06 and PK-02 on the same branch: Media 9 (the
-- Oxanium faces and the generated "Ka0s Default" bar), SkinDefs 14 (Ka0s Default draws them; every
-- other skin keeps Friz Quadrata and the Blizzard bar), OptionsRegistry 4 (O.OpenOptionsPanel takes
-- a page key), and OptionsAppearance 3 and OptionsSkinPicker 1 amended in place (the "Look" heading;
-- the picker previews, Apply saves, one window across addons). Every other file unchanged.
test("v1.79.0: the vendored minors and the kit revision match the branch", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.79.0")
    return lib.MODULES
  end
  local skin = modules("LibKa0s-Skin-1.0")
  assertTrue(skin.Skin >= 6) -- 7 since v1.80.0, 8 since v1.81.0, pinned there
  assertTrue(skin.SkinDefs >= 14) -- 15 since v1.80.0, 16 since v1.81.0, pinned there
  assertTrue(skin.SkinPaintExtras >= 4) -- 5 since v1.80.0, 6 since v1.81.0, pinned there
  assertTrue(modules("LibKa0s-Media-1.0").Media >= 9) -- 10 since v1.82.0, pinned there
  assertTrue(modules("LibKa0s-DebugLog-1.0").DebugLogDiagnostics >= 5) -- 6 since v1.84.0, pinned there
  assertTrue(modules("LibKa0s-Toast-1.0").Toast >= 1) -- 2 since v1.85.0, pinned there
  local options = modules("LibKa0s-Options-1.0")
  assertTrue(options.Options >= 34) -- 37 since v1.84.0, pinned there
  assertTrue(options.OptionsRegistry >= 4) -- 5 since v1.92.0, pinned there
  assertTrue(options.OptionsAppearance >= 3) -- 4 since v1.82.0, pinned there
  assertTrue(options.OptionsSkinPicker >= 1) -- 2 since v1.81.0, pinned there
  assertTrue(type(NS.Options.SkinPicker) == "function", "O.SkinPicker missing: OptionsSkinPicker did not attach")
  assertTrue(type(NS.Options.HideSkinPicker) == "function", "O.HideSkinPicker missing: OptionsSkinPicker did not attach")
  local Skin = T.mocks.LibStub("LibKa0s-Skin-1.0", true)
  assertTrue(type(Skin.GetOverride) == "function" and type(Skin.SetOverride) == "function",
    "Skin:GetOverride / Skin:SetOverride missing: re-vendor v1.79.0")
  assertTrue(T.KIT_VERSION >= 44) -- 45 since v1.82.0, pinned there
end)

-- v1.80.0 (the skinning rollout's library half; vendored here only as the step to v1.81.0, since
-- this addon went from v1.79.0 straight to v1.81.0): owner tokens, the slot remap and the icon-border
-- family (Skin 7, SkinDefs 15, SkinPaint 11, SkinPaintExtras 5, SkinPaintControls 9, SkinEUI 2,
-- OptionsCompose 13), Skin:AliasAceType at the library level, and TreeGroup painting (SkinAce 4).
-- All opt-in; this addon adopts none, so it draws what it drew. The kit stays at 44.
test("v1.80.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.81.0")
    return lib.MODULES
  end
  local skin = modules("LibKa0s-Skin-1.0")
  assertTrue(skin.Skin >= 7) -- 8 since v1.81.0, pinned there
  assertTrue(skin.SkinDefs >= 15) -- 16 since v1.81.0, pinned there
  assertTrue(skin.SkinPaint >= 11) -- 12 since v1.81.0, pinned there
  assertTrue(skin.SkinPaintExtras >= 5) -- 6 since v1.81.0, pinned there
  assertTrue(skin.SkinPaintControls >= 9) -- 10 since v1.81.0, pinned there
  assertTrue(skin.SkinEUI >= 2) -- 3 since v1.85.0, pinned there
  assertTrue(skin.SkinAce >= 4) -- 6 since v1.84.0, pinned there
  assertTrue(modules("LibKa0s-Options-1.0").OptionsCompose >= 13) -- 14 since v1.82.0, pinned there
  local Skin = T.mocks.LibStub("LibKa0s-Skin-1.0", true)
  assertTrue(type(Skin.AliasAceType) == "function", "Skin:AliasAceType missing: re-vendor v1.81.0")
  assertTrue(T.KIT_VERSION >= 44) -- 45 since v1.82.0, pinned there
end)

-- v1.81.0 (Ka0sAddonsCommonTasks docs/2026-10-30-SKIN_LIBRARY_FOLLOWUPS/, LH-RV): the skin library
-- follow-ups. Skin 8 (Ignore fonts reaches hud.font / hud.outline, ResetToSkin's absent companion,
-- the public Skin:DrawsKey), SkinDefs 16 (the client's exact q.* colors, a HUD face per skin, the
-- new tokens list.hoverArt, icon.grip, gtip.footer), SkinPaint 12, SkinPaintExtras 6 and
-- SkinPaintControls 10 (the stock look retired, S.Text's and the controls' panel scope, the close
-- button's own tint); the Widgets controls, the reorder list (panel-scoped by default), the drag
-- handle's tooltip, the copy window; the settings chrome (OptionsWidgets 36, OptionsIds 5,
-- OptionsIdList 7, OptionsTabs 11, OptionsScroll 9, OptionsNav 4, OptionsDrawer 3, OptionsKeybinds 6)
-- and the picker ("Choose a skin", OptionsSkinPicker 2); the tool windows (Core 14, DebugLogWindow 2,
-- PerfPanel 11, SimPanel 8). The kit stays at 44.
test("v1.81.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.81.0")
    return lib.MODULES
  end
  local skin = modules("LibKa0s-Skin-1.0")
  assertTrue(skin.Skin >= 8) -- 9 since v1.82.0, pinned there
  assertTrue(skin.SkinDefs >= 16) -- 17 since v1.82.0, pinned there
  assertTrue(skin.SkinPaint >= 12) -- 13 since v1.82.0, pinned there
  assertTrue(skin.SkinPaintExtras >= 6) -- 7 since v1.82.0, pinned there
  assertTrue(skin.SkinPaintControls >= 10) -- 11 since v1.82.0, pinned there
  local widgets = modules("LibKa0s-Widgets-1.0")
  assertTrue(widgets.Widgets >= 17) -- 20 since v1.85.0, pinned there
  assertTrue(widgets.WidgetsReorder >= 3) -- 5 since v1.85.0, pinned there
  assertTrue(widgets.WidgetsDragHandle >= 7) -- 8 since v1.82.0, pinned there
  assertTrue(widgets.WidgetsLineChart >= 5) -- 6 since v1.85.0, pinned there
  assertTrue(widgets.WidgetsAutocomplete >= 5) -- 6 since v1.85.0, pinned there
  assertTrue(widgets.WidgetsCopyWindow >= 2) -- 4 since v1.85.0, pinned there
  local options = modules("LibKa0s-Options-1.0")
  assertTrue(options.OptionsWidgets >= 36) -- 37 since v1.82.0, pinned there
  assertTrue(options.OptionsIds >= 5) -- 6 since v1.84.0, pinned there
  assertTrue(options.OptionsIdList >= 7) -- 8 since v1.85.0, pinned there
  assertTrue(options.OptionsTabs >= 11) -- 13 since v1.84.0, pinned there
  assertTrue(options.OptionsScroll >= 9) -- 10 since v1.84.0, pinned there
  assertTrue(options.OptionsNav >= 4) -- 5 since v1.85.0, pinned there
  assertTrue(options.OptionsDrawer >= 3) -- 4 since v1.84.0, pinned there
  assertTrue(options.OptionsKeybinds >= 6) -- 7 since v1.85.0, pinned there
  assertTrue(options.OptionsSkinPicker >= 2) -- 3 since v1.82.0, pinned there
  assertTrue(modules("LibKa0s-Core-1.0").Core >= 14) -- 15 since v1.85.0, pinned there
  assertTrue(modules("LibKa0s-DebugLog-1.0").DebugLogWindow >= 2) -- 3 since v1.85.0, pinned there
  assertTrue(modules("LibKa0s-Perf-1.0").PerfPanel >= 11) -- 12 since v1.85.0, pinned there
  assertTrue(modules("LibKa0s-Sim-1.0").SimPanel >= 8) -- 9 since v1.84.0, pinned there
  local Skin = T.mocks.LibStub("LibKa0s-Skin-1.0", true)
  assertTrue(type(Skin.DrawsKey) == "function", "Skin:DrawsKey missing: re-vendor v1.81.0")
  assertTrue(T.KIT_VERSION >= 44) -- 45 since v1.82.0, pinned there
end)
-- v1.82.0 (Ka0sAddonsCommonTasks docs/2026-10-30-SKIN_FONTS_AND_FEEDBACK, LH-01): the skin fonts
-- and feedback batch. Media 10 (Prototype, Expressway and Fira Sans Medium in; Inter, Oxanium and
-- Fira Sans Regular out), Skin 9 (the font outline: GetOutline, SetOutline, OUTLINE_MODES; VOCAB
-- gains FontFlags and HudFontSize), SkinDefs 17 (re-measured sizes, the per-skin HUD factor),
-- SkinPaint 13 and SkinPaintControls 11 (a label's alpha restored when enabled), SkinPaintExtras 7
-- (S.FontFlags, S.HudFontSize), WidgetsDragHandle 8 (the strip re-fits with 2 px slack), the
-- settings chrome (OptionsWidgets 37 with the new fifteenth file OptionsSwitch 1, OptionsCompose 14's
-- From skin flags, OptionsAppearance 4's Font outline and reset buttons, OptionsSkinPicker 3's
-- O.SkinVerb), and kit revision 45 (glyphs.lua's display-glyph guard).
test("v1.82.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.82.0")
    return lib.MODULES
  end
  assertTrue(modules("LibKa0s-Media-1.0").Media >= 10) -- 11 since v1.83.0, pinned there
  local skin = modules("LibKa0s-Skin-1.0")
  assertTrue(skin.Skin >= 9) -- 10 since v1.83.0, pinned there
  assertTrue(skin.SkinDefs >= 17) -- 18 since v1.83.0, pinned there
  assertTrue(skin.SkinPaint >= 13) -- 16 since v1.85.0, pinned there
  assertTrue(skin.SkinPaintExtras >= 7) -- 15 since v1.85.0, pinned there
  assertTrue(skin.SkinPaintControls >= 11) -- 14 since v1.85.0, pinned there
  assertTrue(modules("LibKa0s-Widgets-1.0").WidgetsDragHandle >= 8) -- 10 since v1.84.0, pinned there
  local options = modules("LibKa0s-Options-1.0")
  assertTrue(options.OptionsWidgets >= 37) -- 38 since v1.83.0, pinned there
  assertTrue(options.OptionsSwitch >= 1) -- 2 since v1.123.0, pinned there
  assertTrue(options.OptionsCompose >= 14) -- 16 since v1.84.0, pinned there
  assertTrue(options.OptionsAppearance >= 4) -- 5 since v1.83.0, pinned there
  assertTrue(options.OptionsSkinPicker >= 3) -- 4 since v1.83.0, pinned there
  assertTrue(type(NS.Options.SkinVerb) == "function", "O.SkinVerb missing: OptionsSkinPicker did not attach")
  local Skin = T.mocks.LibStub("LibKa0s-Skin-1.0", true)
  assertTrue(type(Skin.SetOutline) == "function" and type(Skin.GetOutline) == "function",
    "Skin:SetOutline / Skin:GetOutline missing: re-vendor v1.82.0")
  assertTrue(type(NS.Skin.FontFlags) == "function" and type(NS.Skin.HudFontSize) == "function",
    "S.FontFlags / S.HudFontSize missing: re-vendor v1.82.0")
  assertTrue(T.KIT_VERSION >= 45) -- 46 since v1.83.0, pinned there
end)
-- v1.83.0 (Ka0sAddonsCommonTasks docs/2026-10-31-FONT_PICKERS_AND_SKIN_FACES, LH-F01): the font
-- pickers and skin faces batch. Media 11 (fourteen more faces), Skin 10 (the outline default moves
-- to "hud"), SkinDefs 18 (the new faces, re-measured), OptionsWidgets 38, OptionsAppearance 5,
-- OptionsSkinPicker 4 ("Skin's default"), the new sixteenth file OptionsMedia 1 (the Ka0sMedia_*
-- AceGUI types) and kit revision 46.
test("v1.83.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.83.0")
    return lib.MODULES
  end
  assertTrue(modules("LibKa0s-Media-1.0").Media >= 11) -- 12 since v1.85.0, pinned there
  local skin = modules("LibKa0s-Skin-1.0")
  assertTrue(skin.Skin >= 10) -- 11 since v1.84.0, pinned there
  assertTrue(skin.SkinDefs >= 18) -- 19 since v1.84.0, pinned there
  local options = modules("LibKa0s-Options-1.0")
  assertTrue(options.OptionsWidgets >= 38) -- 41 since v1.84.0, pinned there
  assertTrue(options.OptionsAppearance >= 5) -- 6 since v1.85.0, pinned there
  assertTrue(options.OptionsSkinPicker >= 4) -- 5 since v1.84.0, pinned there
  assertTrue(options.OptionsMedia >= 1) -- 3 since v1.84.0, pinned there
  assertEqual(T.mocks.LibStub("LibKa0s-Skin-1.0", true).OUTLINE_DEFAULT, "hud")
  assertTrue(T.KIT_VERSION >= 46) -- 47 since v1.84.0, pinned there
end)
-- v1.84.0 (Ka0sAddonsCommonTasks docs/2026-10-31-FINDINGS_REMEDIATION/M2_LIBRARY_RELEASE.md): the
-- peels, the flow seams and note row (LibKa0s#59), the drag strip's fit (#68), the new major
-- LibKa0s-Charts-1.0 (#66, Charts 1, ChartsRender 1), and kit revision 47. The tag was re-cut for the
-- owner's one-picker ruling (LibKa0s#73): Options 37, OptionsWidgets 41, OptionsCompose 16,
-- OptionsScroll 10, OptionsMedia 3, OptionsDrawer 4 and SkinAce 6.
test("v1.84.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.84.0")
    return lib.MODULES
  end
  local skin = modules("LibKa0s-Skin-1.0")
  assertTrue(skin.Skin >= 11) -- 14 since v1.85.0, pinned there
  assertEqual(skin.SkinOwnerTokens, 1)
  assertTrue(skin.SkinDefs >= 19) -- 24 since v1.85.0, pinned there
  assertTrue(skin.SkinDefsOthers >= 1) -- 6 since v1.85.0, pinned there
  assertTrue(skin.SkinAce >= 6) -- 9 since v1.85.0, pinned there
  local options = modules("LibKa0s-Options-1.0")
  assertTrue(options.Options >= 37) -- 38 since v1.93.0, pinned there
  assertTrue(options.OptionsWidgets >= 41) -- 44 since v1.85.0, pinned there
  assertTrue(options.OptionsFlow >= 2) -- 3 since v1.92.0, pinned there
  assertTrue(options.OptionsIds >= 6) -- 7 since v1.85.0, pinned there
  assertTrue(options.OptionsIdSuggest >= 1) -- 2 since v1.85.0, pinned there
  assertTrue(options.OptionsTabs >= 13) -- 15 since v1.85.0, pinned there
  assertTrue(options.OptionsTabbed >= 2) -- 3 since v1.92.0, pinned there
  assertTrue(options.OptionsCompose >= 16) -- 17 since v1.85.0, pinned there
  assertTrue(options.OptionsScroll >= 10) -- 13 since v1.85.0, pinned there
  assertTrue(options.OptionsMedia >= 3) -- 4 since v1.85.0, pinned there
  assertTrue(options.OptionsDrawer >= 4) -- 5 since v1.85.0, pinned there
  assertTrue(options.OptionsSkinPicker >= 5) -- 7 since v1.85.0, pinned there
  assertEqual(options.OptionsSkinPickerRows, 1)
  assertTrue(modules("LibKa0s-Schema-1.0").Schema >= 3) -- Schema 4 since v1.129.0, pinned there
  assertTrue(modules("LibKa0s-Slash-1.0").Slash >= 21) -- 22 since v1.92.0, pinned there
  assertTrue(modules("LibKa0s-Widgets-1.0").WidgetsDragHandle >= 10) -- 12 since v1.85.0, pinned there
  assertTrue(modules("LibKa0s-DebugLog-1.0").DebugLogDiagnostics >= 6) -- 7 since v1.89.0, pinned there
  assertTrue(modules("LibKa0s-Sim-1.0").SimPanel >= 9) -- 10 since v1.85.0, pinned there
  assertTrue(modules("LibKa0s-Sim-1.0").SimPanelRender >= 1) -- 2 since v1.85.0, pinned there
  local charts = modules("LibKa0s-Charts-1.0")
  assertTrue(charts.Charts >= 1) -- 2 since v1.105.0, pinned there
  assertTrue(charts.ChartsRender >= 1) -- 2 since v1.108.0, pinned there
  assertTrue(T.KIT_VERSION >= 47) -- 49 since v1.85.0, pinned there
end)
-- v1.85.0 (Ka0sAddonsCommonTasks docs/2026-11-01-FULL_SKINNING/): the full skinning library release.
-- The tag is local until the owner's go-ahead. This addon takes its look from the copy (the tooltip
-- lines, the scroll step buttons, the 30 high title bands) and its host half in FS-LH-FIX.
test("v1.85.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.85.0")
    return lib.MODULES
  end
  assertTrue(modules("LibKa0s-Core-1.0").Core >= 15) -- 16 since v1.90.0 (pixel edges), pinned there
  local glow = modules("LibKa0s-Glow-1.0")
  assertEqual(glow.Glow, 2)
  local toast = modules("LibKa0s-Toast-1.0")
  assertTrue(toast.Toast >= 3) -- 4 since v1.89.0 (the stack), pinned there
  local skin = modules("LibKa0s-Skin-1.0")
  assertTrue(skin.Skin >= 16) -- 17 since v1.90.0 (keepScope), pinned there
  assertTrue(skin.SkinDefs >= 27) -- 27 since R5-L1 (a darker title band); 28 since v1.105.0, pinned there
  assertTrue(skin.SkinDefsOthers >= 8) -- 10 since v1.105.0, pinned there
  assertTrue(skin.SkinPaint >= 18) -- 19 since v1.90.0 (pixel edges), pinned there
  assertTrue(skin.SkinPaintExtras >= 17) -- 18 since v1.90.0 (P.pxEdge), pinned there
  assertTrue(skin.SkinPaintControls >= 17) -- 17 since R4-L4 (opts.hud); 18 since v1.105.0, pinned there
  assertTrue(skin.SkinEUI >= 4) -- 5 since v1.132.0, pinned there
  assertTrue(skin.SkinAce >= 9) -- SkinAce 10 since v1.129.0, pinned there
  local widgets = modules("LibKa0s-Widgets-1.0")
  assertTrue(widgets.Widgets >= 22) -- 23 since v1.89.0 (cascading menus), pinned there
  assertTrue(widgets.WidgetsReorder >= 5) -- 6 since v1.90.0 (pixel row boxes, SF2-L1), pinned there
  assertTrue(widgets.WidgetsDragHandle >= 12) -- 13 since v1.90.0 (pixel strips, SF2-L1), pinned there
  assertTrue(widgets.WidgetsLineChart >= 6) -- 7 since v1.91.0 (physical-pixel lines), pinned there
  assertTrue(widgets.WidgetsAutocomplete >= 7) -- 8 since v1.90.0 (pixel edges), pinned there
  assertTrue(widgets.WidgetsCopyWindow >= 5) -- 5 since R5-L3; 6 since v1.105.0, pinned there
  local debugLog = modules("LibKa0s-DebugLog-1.0")
  assertTrue(debugLog.DebugLogWindow >= 4) -- 4 since R5-L3; 5 since v1.105.0, pinned there
  local launcher = modules("LibKa0s-Launcher-1.0")
  assertTrue(launcher.Launcher >= 7) -- 8 since v1.92.0, pinned there
  local options = modules("LibKa0s-Options-1.0")
  assertTrue(options.OptionsWidgets >= 44) -- 45 since v1.92.0, pinned there
  assertEqual(options.OptionsIds, 7)
  assertTrue(options.OptionsIdList >= 9) -- 9 since R5-L5, 10 since v1.138.0, pinned there
  assertTrue(options.OptionsTabs >= 15) -- 16 since v1.92.0, pinned there
  assertTrue(options.OptionsCompose >= 19) -- 19 since R6-SIM-L (the Sim mode checkbox); 20 since v1.108.0, pinned there
  assertTrue(options.OptionsScroll >= 13) -- OptionsScroll 14 since v1.137.0, pinned there
  assertTrue(options.OptionsNav >= 5) -- 6 since v1.93.0, pinned there
  assertEqual(options.OptionsDrawer, 5)
  assertTrue(options.OptionsKeybinds >= 7) -- 8 since v1.92.0, pinned there
  assertTrue(options.OptionsAppearance >= 6) -- 7 since v1.90.0 (keepScope copy), pinned there
  assertTrue(options.OptionsSkinPicker >= 11) -- 11 since R6-L1 (spec.preview); 12 since v1.105.0, pinned there
  assertTrue(options.OptionsIdSuggest >= 2) -- 2 since R5-L5, 3 since v1.138.0, pinned there
  assertTrue(options.OptionsMedia >= 4) -- OptionsMedia 5 since v1.129.0, pinned there
  assertEqual(options.OptionsCombat, 4)
  local perf = modules("LibKa0s-Perf-1.0")
  assertTrue(perf.PerfPanel >= 13) -- 13 since R5-L3; 14 since v1.105.0, pinned there
  local sim = modules("LibKa0s-Sim-1.0")
  assertTrue(sim.SimPanel >= 10) -- 11 since v1.105.0, pinned there
  assertTrue(sim.SimPanelRender >= 3) -- 3 since R5-L3; 4 since v1.105.0, pinned there
  assertTrue(T.KIT_VERSION >= 50) -- 51 since v1.89.0, pinned there
end)
-- v1.89.0 (Ka0sAddonsCommonTasks docs/2026-11-06-REVENDOR_LIBKA0S_V1_89/, item V89-LH): from v1.85.0,
-- the new major LibKa0s-IconBrowser-1.0 (v1.86.0), DebugLogDiagnostics 7 (the report names
-- IconBrowser), Widgets 23 (cascading W.ContextMenu rows, v1.87.0), Toast 4 (the opt-in stack,
-- v1.88.0) and kit revision 51 (v1.89.0). This addon raises no toast, opens no W.ContextMenu of its
-- own and offers no icon chooser, so it takes all of it on the copy alone.
test("v1.89.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.89.0")
    return lib.MODULES
  end
  local browser = modules("LibKa0s-IconBrowser-1.0")
  assertTrue(browser.IconBrowserSources >= 1) -- IconBrowserSources 2 since v1.137.0, pinned there
  assertTrue(browser.IconBrowserWindow >= 1) -- 2 since v1.105.0, pinned there
  assertTrue(browser.IconBrowser >= 1) -- 2 since v1.105.0, pinned there
  assertTrue(modules("LibKa0s-DebugLog-1.0").DebugLogDiagnostics >= 7) -- 11 since v1.105.0, pinned there
  assertTrue(modules("LibKa0s-Widgets-1.0").Widgets >= 23) -- 25 since v1.90.0 (pixel edges, then SF2-L1's lines), pinned there
  assertTrue(modules("LibKa0s-Toast-1.0").Toast >= 4) -- Toast 5 since v1.129.0, pinned there
  assertTrue(T.KIT_VERSION >= 51) -- 52 since v1.92.0, pinned there
end)
-- v1.90.0 (Ka0sAddonsCommonTasks docs/2026-11-06-REVENDOR_LIBKA0S_V1_89/SF1_SMOKE_FEEDBACK.md, item
-- SF1-RV-LH): Core 16, Widgets 24 (25 after SF2-L1) and WidgetsAutocomplete 8 draw every library control edge in
-- physical pixels (SF1-L1); Skin 17 and OptionsAppearance 7 add RegisterOwner's keepScope (SF1-L2);
-- SkinPaint 19 and SkinPaintExtras 18 call Core's pixel mechanism. The refreshed tag (SF2-L1) moves Widgets
-- to 25, WidgetsReorder to 6 and WidgetsDragHandle to 13: the menu divider, the row boxes and the drag
-- strips in physical pixels too. This addon owes nothing: it takes
-- the pixel edges on the copy and does not opt into keepScope. The kit stays at revision 51.
test("v1.90.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.90.0")
    return lib.MODULES
  end
  assertTrue(modules("LibKa0s-Core-1.0").Core >= 16) -- 17 since v1.91.0 (the CorePixel peel), pinned there
  local widgets = modules("LibKa0s-Widgets-1.0")
  assertTrue(widgets.Widgets >= 25) -- 26 since v1.91.0 (the WidgetsDropdown peel), pinned there
  assertTrue(widgets.WidgetsReorder >= 6) -- 7 since v1.105.0, pinned there
  assertTrue(widgets.WidgetsDragHandle >= 13) -- 14 since v1.105.0, pinned there
  assertTrue(widgets.WidgetsAutocomplete >= 8) -- 9 since v1.138.0, pinned there
  local skin = modules("LibKa0s-Skin-1.0")
  assertTrue(skin.Skin >= 17) -- 18 since v1.105.0, pinned there
  assertTrue(skin.SkinPaint >= 19) -- 20 since v1.108.0, pinned there
  assertTrue(skin.SkinPaintExtras >= 18) -- 19 since v1.91.0 (the HUD and confirm peels), pinned there
  assertTrue(modules("LibKa0s-Options-1.0").OptionsAppearance >= 7) -- OptionsAppearance 8 since v1.129.0, pinned there
  assertTrue(T.KIT_VERSION >= 51) -- 52 since v1.92.0, pinned there
end)
-- v1.91.0 (Ka0sAddonsCommonTasks docs/2026-11-06-FOLLOWUPS_V1_91/, item FU-RV-LH): WidgetsLineChart 7 draws
-- the chart's axis, grid, markers and crosshair one physical pixel, and reads a series thickness
-- (this addon's C.TIMELINE.TOTAL_W and LINE_W) as physical pixels (FU-L1). Four peels, each a pure
-- move (FU-L2): Core 17 with CorePixel 1, Widgets 26 with WidgetsDropdown 1, and SkinPaintExtras 19
-- with SkinPaintHud 1 and SkinAceConfirm 1. This addon owes nothing beyond loading the new files. The
-- kit stays at revision 51.
test("v1.91.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.91.0")
    return lib.MODULES
  end
  local core = modules("LibKa0s-Core-1.0")
  assertTrue(core.Core >= 17) -- 18 since v1.105.0, pinned there
  assertTrue(core.CorePixel >= 1) -- 2 since v1.123.0, pinned there
  local widgets = modules("LibKa0s-Widgets-1.0")
  assertTrue(widgets.Widgets >= 26) -- 27 since v1.105.0, pinned there
  assertTrue(widgets.WidgetsDropdown >= 1) -- 2 since v1.105.0, pinned there
  assertTrue(widgets.WidgetsLineChart >= 7) -- 8 since v1.108.0, pinned there
  local skin = modules("LibKa0s-Skin-1.0")
  assertTrue(skin.SkinPaintExtras >= 19) -- 20 since v1.138.0, pinned there
  assertTrue(skin.SkinPaintHud >= 1) -- 2 since v1.108.0, pinned there
  assertEqual(skin.SkinAceConfirm, 1)
  assertTrue(T.KIT_VERSION >= 51) -- 52 since v1.92.0, pinned there
end)

test("v1.92.0: the vendored minors and the kit revision match the release", function()
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.92.0")
    return lib.MODULES
  end
  assertTrue(modules("LibKa0s-Compat-1.0").Compat >= 2) -- 3 since v1.93.0, pinned there
  local slash = modules("LibKa0s-Slash-1.0")
  assertTrue(slash.Slash >= 22) -- 23 since v1.93.0, pinned there
  assertEqual(slash.SlashParse, 2)
  assertTrue(modules("LibKa0s-Launcher-1.0").Launcher >= 8) -- 9 since v1.93.0, pinned there
  local perf = modules("LibKa0s-Perf-1.0")
  assertTrue(perf.Perf >= 16) -- Perf 17 since v1.129.0; 18 since v1.131.0, pinned there
  assertEqual(perf.PerfSampler, 1)
  assertEqual(perf.PerfCommands, 1)
  assertTrue(perf.PerfPanel >= 13) -- 14 since v1.105.0, pinned there
  local options = modules("LibKa0s-Options-1.0")
  assertEqual(options.OptionsRegistry, 5)
  assertTrue(options.OptionsWidgets >= 45) -- 46 since v1.105.0, pinned there
  assertTrue(options.OptionsFlow >= 3) -- 4 since v1.130.0, pinned there
  assertTrue(options.OptionsTabs >= 16) -- 17 since v1.93.0, pinned there
  assertTrue(options.OptionsTabbed >= 3) -- OptionsTabbed 4 since v1.137.0, pinned there
  assertEqual(options.OptionsKeybinds, 8)
  assertTrue(T.KIT_VERSION >= 52) -- 53 since v1.93.0, pinned there
end)

test("v1.93.0: the vendored minors and the kit revision match the release", function()
  local lib = T.mocks.LibStub("LibKa0s-Options-1.0", true)
  assertTrue(lib ~= nil and type(lib.MODULES) == "table", "LibKa0s-Options-1.0 missing: re-vendor v1.93.0")
  assertTrue(lib.MODULES.Options >= 38) -- 39 since v1.123.0, pinned there
  assertTrue(lib.MODULES.OptionsNav >= 6) -- 7 since v1.105.0, pinned there
  assertTrue(lib.MODULES.OptionsTabs >= 17) -- 18 since v1.124.0, pinned there
  assertTrue(lib.MODULES.OptionsHeader >= 1) -- 2 since v1.130.0, pinned there
  assertTrue(T.mocks.LibStub("LibKa0s-Compat-1.0", true).MODULES.Compat >= 3) -- 4 since v1.105.0, pinned there
  assertTrue(T.mocks.LibStub("LibKa0s-Slash-1.0", true).MODULES.Slash >= 23) -- Slash 24 since v1.129.0, pinned there
  assertTrue(T.mocks.LibStub("LibKa0s-Launcher-1.0", true).MODULES.Launcher >= 9) -- 11 since v1.105.0, pinned there
  assertTrue(T.KIT_VERSION >= 53) -- 57 since v1.105.0, pinned there
end)

test("v1.105.0: the vendored minors and the kit revision match the release", function()
  -- Every file whose minor moved between v1.93.0 and v1.105.0 (LibKa0s#75 to #92), pinned exactly;
  -- the earlier releases' pins of the same files became floors in the same commit.
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.105.0")
    return lib.MODULES
  end
  local widgets, skin = modules("LibKa0s-Widgets-1.0"), modules("LibKa0s-Skin-1.0")
  local debugLog, options = modules("LibKa0s-DebugLog-1.0"), modules("LibKa0s-Options-1.0")
  local sim, browser = modules("LibKa0s-Sim-1.0"), modules("LibKa0s-IconBrowser-1.0")
  assertTrue(modules("LibKa0s-Core-1.0").Core >= 18) -- 19 since v1.108.0, pinned there
  assertTrue(modules("LibKa0s-Compat-1.0").Compat >= 5) -- 6 since v1.110.0, pinned there
  assertTrue(modules("LibKa0s-Charts-1.0").Charts >= 2) -- 3 since v1.108.0, pinned there
  assertTrue(modules("LibKa0s-Media-1.0").Media >= 13) -- 14 since v1.118.0, pinned there
  assertTrue(modules("LibKa0s-Launcher-1.0").Launcher >= 11) -- Launcher 12 since v1.129.0, pinned there
  assertTrue(modules("LibKa0s-Perf-1.0").PerfPanel >= 14) -- PerfPanel 15 since v1.134.0, pinned there
  assertTrue(skin.Skin >= 18) -- Skin 19 since v1.129.0, pinned there
  assertEqual(skin.SkinDefs, 28)
  assertTrue(skin.SkinDefsOthers >= 10) -- 11 since v1.112.0, pinned there
  assertTrue(skin.SkinPaintControls >= 18) -- 19 since v1.108.0, pinned there
  assertTrue(widgets.Widgets >= 28)   -- v1.106.0: the HUD dock guards its measurements; 29 since v1.107.0, pinned there
  assertTrue(widgets.WidgetsDropdown >= 2) -- 3 since v1.108.0, pinned there
  assertTrue(widgets.WidgetsReorder >= 7) -- 8 since v1.138.0, pinned there
  assertTrue(widgets.WidgetsDragHandle >= 14) -- 15 since v1.107.0, pinned there
  assertTrue(widgets.WidgetsDragHandleTip >= 1) -- 2 since v1.107.0, pinned there
  assertTrue(widgets.WidgetsCopyWindow >= 6) -- 7 since v1.112.0, pinned there
  assertTrue(widgets.WidgetsHeader >= 1) -- 2 since v1.112.0, pinned there
  assertTrue(widgets.WidgetsBar >= 1) -- 2 since v1.108.0, pinned there
  assertTrue(debugLog.DebugLog >= 23) -- DebugLog 24 since v1.129.0, pinned there
  assertTrue(debugLog.DebugLogDiagnostics >= 11) -- 12 since v1.114.0, pinned there
  assertTrue(debugLog.DebugLogWindow >= 5) -- 6 since v1.133.0, pinned there
  assertTrue(options.OptionsWidgets >= 46) -- OptionsWidgets 47 since v1.129.0, pinned there
  assertTrue(options.OptionsNav >= 7) -- 8 since v1.138.0, pinned there
  assertTrue(options.OptionsSkinPicker >= 12) -- 13 since v1.131.0, pinned there
  assertTrue(options.OptionsSkinPickerQueue >= 1) -- OptionsSkinPickerQueue 2 since v1.129.0, pinned there
  assertTrue(browser.IconBrowserWindow >= 2) -- 3 since v1.112.0, pinned there
  assertTrue(browser.IconBrowser >= 2) -- 3 since v1.123.0, pinned there
  assertTrue(sim.Sim >= 4) -- 5 since v1.113.0, pinned there
  assertTrue(sim.SimPanel >= 11) -- SimPanel 12 since v1.129.0, pinned there
  assertTrue(sim.SimPanelRender >= 4) -- SimPanelRender 5 since v1.129.0, pinned there
  assertTrue(T.KIT_VERSION >= 57) -- 58 since v1.108.0, pinned there
end)

test("v1.107.0: the vendored minors and the kit revision match the release", function()
  -- The drag strip's marks and tooltip (AF-LK-01, AF-LK-02, LibKa0s#96): WidgetsDragHandle 15 reads
  -- the marks [?][settings][close] with the settings mark on by default, WidgetsDragHandleTip 2 opens
  -- the strip's tooltip above it. This addon builds no strip; the pins say which payload it carries.
  local lib = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  assertTrue(lib ~= nil and type(lib.MODULES) == "table", "LibKa0s-Widgets-1.0 missing: re-vendor v1.107.0")
  assertTrue(lib.MODULES.WidgetsDragHandle >= 15) -- 16 since v1.108.0, pinned there
  assertTrue(lib.MODULES.WidgetsDragHandleTip >= 2) -- 3 since v1.108.0, pinned there
  assertTrue(lib.MODULES.Widgets >= 29) -- LibKa0s#95: secret dock geometry reads as none; 30 since v1.108.0, pinned there
  assertTrue(T.KIT_VERSION >= 57) -- 58 since v1.108.0, pinned there
end)
test("v1.108.0: the vendored minors and the kit revision match the release", function()
  -- LibKa0s#94, #97, #99, #100 (Ka0sAddonsCommonTasks docs/2026-11-20-LIBKA0S_94_97_99_100): the
  -- footer lays only its shown marks (Widgets 30), library defaults follow the skin (WidgetsBar 2,
  -- Charts 3, ChartsRender 2, SkinPaintHud 2, SkinPaintControls 19, OptionsCompose 20, the Callout
  -- and WaypointArrow pairs), the shared menu measures no secret label (WidgetsDropdown 3), host
  -- bands and owner warnings (Core 19, SkinPaint 20, WidgetsDragHandle 16, WidgetsLineChart 8), the
  -- strip tooltip's readable ancestor (WidgetsDragHandleTip 3), and test kit revision 58.
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.108.0")
    return lib.MODULES
  end
  local widgets, skin = modules("LibKa0s-Widgets-1.0"), modules("LibKa0s-Skin-1.0")
  local charts, callout = modules("LibKa0s-Charts-1.0"), modules("LibKa0s-Callout-1.0")
  local arrow = modules("LibKa0s-WaypointArrow-1.0")
  assertTrue(modules("LibKa0s-Core-1.0").Core >= 19) -- 20 since v1.112.0, pinned there
  assertTrue(callout.Callout >= 5) -- 6 since v1.109.0, pinned there
  assertTrue(callout.CalloutSettings >= 6) -- CalloutSettings 7 since v1.129.0, pinned there
  assertTrue(arrow.WaypointArrow >= 3) -- 4 since v1.130.0, pinned there
  assertTrue(arrow.WaypointArrowSettings >= 3) -- WaypointArrowSettings 4 since v1.142.0, pinned there
  assertTrue(charts.Charts >= 3) -- Charts 4 since v1.129.0, pinned there
  assertTrue(charts.ChartsRender >= 2) -- 3 since v1.143.0, pinned there
  assertEqual(skin.SkinPaint, 20)
  assertEqual(skin.SkinPaintHud, 2)
  assertTrue(skin.SkinPaintControls >= 19) -- 20 since v1.109.0, pinned there
  assertTrue(widgets.Widgets >= 30) -- 31 since v1.123.0, pinned there
  assertTrue(widgets.WidgetsDropdown >= 3) -- 4 since v1.113.0, pinned there
  assertTrue(widgets.WidgetsDragHandle >= 16) -- 17 since v1.111.0, pinned in v1.112.0's case
  assertEqual(widgets.WidgetsDragHandleTip, 3)
  assertEqual(widgets.WidgetsLineChart, 8)
  assertEqual(widgets.WidgetsBar, 2)
  assertTrue(modules("LibKa0s-Options-1.0").OptionsCompose >= 20) -- 21 since v1.109.0, pinned there
  assertTrue(T.KIT_VERSION >= 58) -- 59 since v1.109.0, pinned there
end)

test("v1.109.0: the vendored minors and the kit revision match the release", function()
  -- The layout-§1 peels (Ka0sAddonsCommonTasks docs/2026-11-21-SYNC_FOLLOWUPS): CalloutRoute and
  -- CalloutSound out of Callout.lua (Callout 6), SkinPaintNav out of SkinPaintControls.lua
  -- (SkinPaintControls 20), OptionsComposeMaster out of OptionsCompose.lua (OptionsCompose 21), and
  -- test kit revision 59. This addon calls none of the peeled members directly; the pins say which
  -- payload it carries.
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.109.0")
    return lib.MODULES
  end
  local callout, skin = modules("LibKa0s-Callout-1.0"), modules("LibKa0s-Skin-1.0")
  local options = modules("LibKa0s-Options-1.0")
  assertTrue(callout.Callout >= 6) -- 7 since v1.124.1, pinned there
  assertEqual(callout.CalloutRoute, 1)
  assertEqual(callout.CalloutSound, 1)
  assertTrue(skin.SkinPaintControls >= 20) -- 21 since v1.112.0, pinned there
  assertEqual(skin.SkinPaintNav, 1)
  assertTrue(options.OptionsCompose >= 21); assertTrue(options.OptionsComposeMaster >= 1) -- 22 and 2 since v1.130.0, pinned there
  assertTrue(T.KIT_VERSION >= 59) -- 60 since v1.110.0, pinned there
end)

test("v1.110.0: the vendored minors and the kit revision match the release", function()
  -- LibKa0s#101 (Ka0sAddonsCommonTasks docs/2026-11-22-LIBKA0S_101_CONTAINER_READER): Compat 6 adds
  -- the shared container groups and bank readers, and test kit revision 60 gives the Forever profile
  -- its 27-member Enum.BagIndex and C_Bank.CanViewBank. This addon adopts the readers in K101-LH-02;
  -- the pins say which payload it carries.
  local lib = T.mocks.LibStub("LibKa0s-Compat-1.0", true)
  assertTrue(lib ~= nil and type(lib.MODULES) == "table", "LibKa0s-Compat-1.0 missing: re-vendor v1.110.0")
  assertEqual(lib.MODULES.Compat, 6)
  assertTrue(T.KIT_VERSION >= 60) -- 62 since v1.114.0, pinned there
end)

test("v1.112.0: the vendored minors and the kit revision match the release", function()
  -- The 2026-11-24 feedback batch (Ka0sAddonsCommonTasks docs/2026-11-24-FEEDBACK_BATCH): Core 20
  -- (the preview stand-in and FollowColor), SkinDefsOthers 11 (High Contrast's HUD shadow 1, -1),
  -- SkinPaintControls 21 (a disabled primary looks disabled), WidgetsHeader 2 (companion = true),
  -- WidgetsCopyWindow 7 and IconBrowserWindow 3 (both companions), with WidgetsDragHandle 17 from
  -- v1.111.0. The kit stays at revision 60.
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.112.0")
    return lib.MODULES
  end
  local widgets, skin = modules("LibKa0s-Widgets-1.0"), modules("LibKa0s-Skin-1.0")
  assertTrue(modules("LibKa0s-Core-1.0").Core >= 20) -- Core 21 since v1.129.0, pinned there
  assertEqual(skin.SkinDefsOthers, 11)
  assertTrue(skin.SkinPaintControls >= 21) -- 22 since v1.138.0, pinned there
  assertTrue(widgets.WidgetsHeader >= 2) -- 3 since v1.123.0, pinned there
  assertTrue(widgets.WidgetsCopyWindow >= 7) -- WidgetsCopyWindow 8 since v1.129.0, pinned there
  assertTrue(widgets.WidgetsDragHandle >= 17) -- 18 since v1.123.0, pinned there
  assertTrue(modules("LibKa0s-IconBrowser-1.0").IconBrowserWindow >= 3) -- 4 since v1.138.0, pinned there
  assertTrue(T.KIT_VERSION >= 60) -- 62 since v1.114.0, pinned there
end)

test("v1.113.0: the vendored minors and the kit revision match the release", function()
  -- Round 2 of the 2026-11-24 feedback batch (Ka0sAddonsCommonTasks docs/2026-11-24-FEEDBACK_BATCH/
  -- R2_SMOKE_FEEDBACK.md): Sim 5 (every start shows the step panel, and SampleCrowd, LibKa0s#104)
  -- and WidgetsDropdown 4 (a selected row stands off a plain row). The kit stays at revision 60.
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.113.0")
    return lib.MODULES
  end
  assertTrue(modules("LibKa0s-Sim-1.0").Sim >= 5) -- 6 since v1.121.0, pinned there
  assertEqual(modules("LibKa0s-Widgets-1.0").WidgetsDropdown, 4)
  assertTrue(T.KIT_VERSION >= 60) -- 62 since v1.114.0, pinned there
end)

test("v1.114.0: the vendored minors and the kit revision match the release", function()
  -- Ka0sAddonsCommonTasks docs/2026-11-25-SEEDS_AND_FOREVERDB: the new major LibKa0s-ForeverDB-1.0
  -- (ForeverDB 1, LibKa0s#105), DebugLogDiagnostics 12 (the report's ForeverDB line), and test kit
  -- revision 62 (kit 61's mock_foreverdb.lua and kit 62's regenerated Forever name set).
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.114.0")
    return lib.MODULES
  end
  -- ForeverDB: not vendored since v1.138.0 (LibKa0s forever: no., LibKa0s#153)
  assertTrue(modules("LibKa0s-DebugLog-1.0").DebugLogDiagnostics >= 12) -- 14 since v1.121.0, pinned there
  assertTrue(T.KIT_VERSION >= 62) -- 65 since v1.118.0, pinned there
end)

test("v1.118.0: the vendored minors and the kit revision match the release", function()
  -- The re-vendor ahead of #34, #38 and #39 (docs/superpowers/plans/2026-11-27-tooltip-toasts-farm.md,
  -- M0.2): ForeverDB 4 (Item Search's lookups, objects, spawn spots), Media 14 (the `dash` icon) and
  -- test kit revision 65 (the extended mock_foreverdb.lua).
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.118.0")
    return lib.MODULES
  end
  -- ForeverDB: not vendored since v1.138.0 (LibKa0s forever: no., LibKa0s#153)
  assertEqual(modules("LibKa0s-Media-1.0").Media, 14)
  assertTrue(T.KIT_VERSION >= 65) -- 67 since v1.121.0, pinned there
end)

test("v1.121.0: the vendored minors and the kit revision match the release", function()
  -- The Feed branch this addon vendored for #38 as v1.119.0 (unreleased, plan M3.0), released as
  -- v1.121.0 after master shipped v1.119.0 (LibKa0s-Verdict-1.0) and v1.120.0 first (plan M6.1):
  -- LibKa0s-Feed-1.0 key 1.1.1.1 (the gain-feed host behind the loot toasts), DebugLogDiagnostics 14
  -- (the report names Verdict and Feed), Sim 6 (Sim:Cover), the Verdict shell 3, and kit revision 67.
  local function modules(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.121.0")
    return lib.MODULES
  end
  local feed = modules("LibKa0s-Feed-1.0")
  assertTrue(feed.Feed >= 1) -- 3 since v1.124.0, pinned there
  assertTrue(feed.FeedModel >= 1) -- 3 since v1.122.0, pinned there
  assertTrue(feed.FeedRow >= 1) -- 3 since v1.122.0, pinned there
  assertTrue(feed.FeedInput >= 1) -- 2 since v1.122.0, pinned there
  assertTrue(modules("LibKa0s-DebugLog-1.0").DebugLogDiagnostics >= 14) -- 15 since v1.123.0, pinned there
  assertTrue(modules("LibKa0s-Sim-1.0").Sim >= 6) -- Sim 7 since v1.129.0, pinned there
  assertTrue(modules("LibKa0s-Verdict-1.0").Verdict >= 3) -- Verdict 4 since v1.129.0, pinned there
  assertTrue(T.KIT_VERSION >= 67) -- 68 since v1.123.0, pinned there
end)

-- v1.122.0 (2026-11-30, release record docs/automated-tests/20261130-154323/ in LibKa0s; the feedback
-- round's F10, F11, F17, F25): LibKa0s-Feed-1.0 key 1.3.3.2. FeedModel 3 (PlaceFromRect: a drop goes to the
-- nearest slot, so a dragged feed lands where it is let go; the countdown bar's style keys), FeedRow 3 (the
-- bar's height, edge, side, direction and track; a part's own text style; parts that fit their line) and
-- FeedInput 2 (onMoved(x, y, slot), the handle docked on the side the feed grows away from at the toasts'
-- width, d.onAnchorClick); the shell unmoved, the kit unmoved at 67.
test("v1.122.0: the vendored minors and the kit revision match the release", function()
  local feed = T.mocks.LibStub("LibKa0s-Feed-1.0", true)
  assertTrue(feed ~= nil and type(feed.MODULES) == "table", "Feed missing: re-vendor v1.122.0")
  assertTrue(feed.MODULES.Feed >= 1) -- 3 since v1.124.0, pinned there
  assertTrue(feed.MODULES.FeedModel >= 3) -- 5 since v1.124.0, pinned there
  assertTrue(feed.MODULES.FeedRow >= 3) -- 4 since v1.124.0, pinned there
  assertTrue(feed.MODULES.FeedInput >= 2) -- 3 since v1.124.1, pinned there
  assertTrue(T.KIT_VERSION >= 67) -- 68 since v1.123.0, pinned there
end)

-- v1.123.0 (2026-12-01, another session's release, issues #112-#120 and #123-#125): CorePixel 2, DebugLogDiagnostics 15,
-- Feed 2 (onClose) and FeedModel 4 (the unclamped drop), IconBrowser 3, Options 39, OptionsSwitch 2, OptionsIconChooser 1,
-- Tooltip 2, TooltipBlock 1 (a new major), Widgets 31, WidgetsDragHandle 18, WidgetsHeader 3, WidgetsDragPlace 1, kit 68.
test("v1.123.0: the vendored minors and the kit revision match the release", function()
  local function mods(major) return T.mocks.LibStub(major, true).MODULES end
  assertTrue(mods("LibKa0s-Core-1.0").CorePixel >= 2) -- CorePixel 3 since v1.129.0, pinned there
  assertTrue(mods("LibKa0s-DebugLog-1.0").DebugLogDiagnostics >= 15) -- 16 since v1.127.0, pinned at v1.128.0
  assertTrue(mods("LibKa0s-IconBrowser-1.0").IconBrowser >= 3) -- IconBrowser 4 since v1.129.0, pinned there
  local o = mods("LibKa0s-Options-1.0")
  assertTrue(o.Options >= 39); assertEqual(o.OptionsSwitch, 2); assertTrue(o.OptionsIconChooser >= 1) -- Options 40, OptionsIconChooser 2 since v1.129.0, pinned there
  local w = mods("LibKa0s-Widgets-1.0")
  assertTrue(w.Widgets >= 31); assertTrue(w.WidgetsDragHandle >= 18) -- Widgets 32, WidgetsDragHandle 19 since v1.129.0, pinned there
  assertTrue(w.WidgetsHeader >= 3) -- 4 since v1.126.0, pinned there
  assertTrue(w.WidgetsDragPlace >= 1) -- 2 since v1.124.1, pinned there
  assertTrue(T.mocks.LibStub("LibKa0s-TooltipBlock-1.0", true) ~= nil, "the TooltipBlock major ships")
  assertTrue(mods("LibKa0s-Feed-1.0").Feed >= 2) -- 3 since v1.124.0, pinned there
  assertTrue(mods("LibKa0s-Feed-1.0").FeedModel >= 4) -- 5 since v1.124.0, pinned there
  assertTrue(T.KIT_VERSION >= 68) -- 71 since v1.128.0, pinned there
end)

-- v1.124.0 (2026-12-01; Loot History feedback round 2, rebased onto v1.123.0 by the owner's ruling F40): LibKa0s-Feed-1.0
-- key 3.5.4.1.2.1 (Feed 3; FeedModel 5: exit animations, a drop re-slotted and unclamped; FeedRow 4: the bar in UI units
-- snapped to whole pixels; FeedRowFit 1; FeedInput 2; FeedPreview 1: Feed.PreviewRow) and OptionsTabs 18 (four banner acts).
test("v1.124.0: the vendored minors and the kit revision match the release", function()
  local feed = T.mocks.LibStub("LibKa0s-Feed-1.0", true)
  assertTrue(feed ~= nil and type(feed.MODULES) == "table", "Feed missing: re-vendor v1.124.0")
  -- Every Feed file moved one minor in v1.124.1, pinned there.
  assertTrue(feed.MODULES.Feed >= 3); assertTrue(feed.MODULES.FeedModel >= 5); assertTrue(feed.MODULES.FeedRow >= 4)
  assertTrue(feed.MODULES.FeedRowFit >= 1); assertTrue(feed.MODULES.FeedInput >= 2); assertTrue(feed.MODULES.FeedPreview >= 1)
  assertTrue(type(feed.PreviewRow) == "function", "Feed.PreviewRow")
  -- OptionsTabs 19 since v1.132.0, pinned there
  assertTrue(T.mocks.LibStub("LibKa0s-Options-1.0", true).MODULES.OptionsTabs >= 18)
  assertTrue(T.KIT_VERSION >= 68) -- 71 since v1.128.0, pinned there
end)

-- v1.124.1 (2026-12-02, the hotfix of Ka0sAddonsCommonTasks docs/2026-12-02-LIBKA0S_V1_124_1_HOTFIX): every payload
-- number reader asks issecretvalue before it compares. WidgetsDragPlace 2 (Widgets key 31.4.7.18.3.8.8.7.3.2.2), every
-- Feed file one minor (key 4.6.5.2.3.2) and Callout 7 (key 7.1.1.6); no member moved, the kit unmoved at 68.
test("v1.124.1: the vendored minors and the kit revision match the release", function()
  local function mods(major) return T.mocks.LibStub(major, true).MODULES end
  assertTrue(mods("LibKa0s-Widgets-1.0").WidgetsDragPlace >= 2) -- WidgetsDragPlace 3 since v1.129.0, pinned there
  local feed = mods("LibKa0s-Feed-1.0")
  assertTrue(feed.Feed >= 4) -- 5 since v1.126.0, pinned there
  assertTrue(feed.FeedInput >= 3) -- FeedInput 4 since v1.142.0, pinned there
  -- FeedModel, FeedRow, FeedRowFit and FeedPreview moved one minor in v1.125.0, pinned there.
  assertTrue(feed.FeedModel >= 6); assertTrue(feed.FeedRow >= 5)
  assertTrue(feed.FeedRowFit >= 2); assertTrue(feed.FeedPreview >= 2)
  assertTrue(mods("LibKa0s-Callout-1.0").Callout >= 7) -- 8 since v1.130.0, pinned there
  assertTrue(T.KIT_VERSION >= 68) -- 71 since v1.128.0, pinned there
end)

-- v1.125.0 (unreleased, branch feat/2026-12-03-lh-toast-feedback-43; Loot History feedback round 3, #43 F45, F47,
-- F48): LibKa0s-Feed-1.0 key 4.7.6.3.3.3. FeedModel 7 and FeedRow 6 (layout.countEdge; style.iconZoom, iconAlpha,
-- iconBorderFromSkin and the icon's own edge; style.barAlpha in every color mode), FeedRowFit 3 (the corner count
-- fitted first) and FeedPreview 3 (its rect at the corner); Feed 4 and FeedInput 3 unchanged, the kit unmoved at 68.
test("v1.125.0: the vendored minors and the kit revision match the release", function()
  local feed = T.mocks.LibStub("LibKa0s-Feed-1.0", true)
  assertTrue(feed ~= nil and type(feed.MODULES) == "table", "Feed missing: re-vendor v1.125.0")
  assertTrue(feed.MODULES.Feed >= 4) -- 5 since v1.126.0, pinned there
  assertTrue(feed.MODULES.FeedModel >= 7); assertTrue(feed.MODULES.FeedRow >= 6) -- 8 and 7 since v1.128.0, pinned there
  assertEqual(feed.MODULES.FeedRowFit, 3); assertTrue(feed.MODULES.FeedInput >= 3) -- FeedInput 4 since v1.142.0, pinned there
  assertTrue(feed.MODULES.FeedPreview >= 3) -- FeedPreview 4 since v1.137.0, pinned there
  assertTrue(T.KIT_VERSION >= 68) -- 71 since v1.128.0, pinned there
end)

-- v1.126.0 (unreleased, branch feat/2026-12-04-lh-feedback-45; Loot History feedback round 4, #45 F50): WidgetsHeader 4
-- (`btn:SetTint(token)` / `GetTint()`, a mark's rest tint), Widgets key 31.4.7.18.3.8.8.7.4.2.2; and (#45 F57)
-- Feed 5 (`descriptor.strata`, a feed's own strata), Feed key 5.7.6.3.3.3, its five secondaries unmoved; nothing
-- else moved, the kit unmoved at 68.
test("v1.126.0: the vendored minors and the kit revision match the release", function()
  local W = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  assertTrue(W ~= nil and type(W.MODULES) == "table", "Widgets missing: re-vendor v1.126.0")
  assertTrue(W.MODULES.WidgetsHeader >= 4) -- 5 since v1.132.0, pinned there
  assertTrue(W.MODULES.Widgets >= 31) -- Widgets 32 since v1.129.0, pinned there
  local feed = T.mocks.LibStub("LibKa0s-Feed-1.0", true)
  assertTrue(feed ~= nil and type(feed.MODULES) == "table", "Feed missing: re-vendor v1.126.0")
  assertTrue(feed.MODULES.Feed >= 5) -- Feed 6 since v1.142.0, pinned there
  assertTrue(feed.MODULES.FeedModel >= 7); assertTrue(feed.MODULES.FeedRow >= 6) -- 8 and 7 since v1.128.0, pinned there
  assertEqual(feed.MODULES.FeedRowFit, 3); assertTrue(feed.MODULES.FeedInput >= 3) -- FeedInput 4 since v1.142.0, pinned there
  assertTrue(feed.MODULES.FeedPreview >= 3) -- FeedPreview 4 since v1.137.0, pinned there
  assertTrue(T.KIT_VERSION >= 68) -- 71 since v1.128.0, pinned there
end)

-- v1.128.0 (vendored first from branch feat/2026-12-07-lh-suite-hook, then from the tag; this addon's open items, plan
-- docs/superpowers/plans/2026-12-07-open-items.md, K1), carrying v1.127.0, which this addon never vendored on its
-- own: v1.127.0 moved ForeverDB to 5, added LibKa0s-Recipes-1.0 (key 1.1.1: Recipes, RecipesForever, GatherNodes),
-- DebugLogDiagnostics to 16 and the kit to 70 (mock_recipes.lua); v1.128.0 moves FeedModel to 8 and FeedRow to 7
-- (style.glowThickness, style.glowIntensity; Feed key 5.8.7.3.3.3) and the kit to 71 (Kit.run afterSuite).
test("v1.128.0: the vendored minors and the kit revision match the release", function()
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.128.0")
    return lib.MODULES
  end
  -- ForeverDB and Recipes: not vendored since v1.138.0 (LibKa0s forever: no., LibKa0s#153)
  assertTrue(mods("LibKa0s-DebugLog-1.0").DebugLogDiagnostics >= 16) -- DebugLogDiagnostics 17 since v1.129.0, pinned there
  local feed = mods("LibKa0s-Feed-1.0")
  assertTrue(feed.Feed >= 5); assertTrue(feed.FeedModel >= 8) -- Feed 6 since v1.142.0, FeedModel 9 since v1.138.0, pinned there
  assertTrue(feed.FeedRow >= 7) -- FeedRow 8 since v1.129.0, pinned there
  assertEqual(feed.FeedRowFit, 3); assertTrue(feed.FeedInput >= 3); assertTrue(feed.FeedPreview >= 3) -- FeedInput 4 since v1.142.0, FeedPreview 4 since v1.137.0, pinned there
  assertTrue(T.KIT_VERSION >= 71) -- KIT_VERSION 72 since v1.129.0, pinned there
end)

-- v1.129.0 (2026-12-08, the collection sweep's library release): Core 21 / CorePixel 3 (the opt-in pixel stop, #132),
-- WidgetsDragPlace 3 (place.width, #131), Widgets 32, WidgetsDragHandle 19, WidgetsCopyWindow 8, Options 40 with
-- OptionsWidgets 47 (TextRow gapBelow, #127; function tooltips, #133), OptionsSkinPickerQueue 2 (O.SkinNoticeArm),
-- OptionsIconChooser 2, IconBrowser 4 and IconBrowserLease 1 (new, #128), Slash 24, Sim 7 / SimPanel 12 /
-- SimPanelRender 5, DebugLogGates 2, TooltipBlock 2, ForeverDB 6, Recipes 2, FeedRow 8, Toast 5, and the new
-- LibKa0s-Export-1.0 (Export 1, ExportWindow 1, #122); the kit to 72 (M.__hooks, M.__fireHooks, Kit.flushNotes).
test("v1.129.0: the vendored minors and the kit revision match the release", function()
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.129.0")
    return lib.MODULES
  end
  local core = mods("LibKa0s-Core-1.0")
  assertTrue(core.Core >= 21); assertEqual(core.CorePixel, 3) -- Core 22 since v1.135.0, pinned there
  local w = mods("LibKa0s-Widgets-1.0")
  assertTrue(w.Widgets >= 32); assertEqual(w.WidgetsDragHandle, 19) -- Widgets 33 since v1.135.0, pinned there
  assertTrue(w.WidgetsCopyWindow >= 8); assertEqual(w.WidgetsDragPlace, 3) -- WidgetsCopyWindow 9 since v1.134.0, pinned there
  local o = mods("LibKa0s-Options-1.0")
  assertTrue(o.Options >= 40); assertTrue(o.OptionsWidgets >= 47) -- 41 and 48 since v1.130.0, pinned there
  assertTrue(o.OptionsAppearance >= 8) -- OptionsAppearance 9 since v1.134.0, pinned there
  assertTrue(o.OptionsMedia >= 5); assertTrue(o.OptionsIconChooser >= 2) -- OptionsMedia 6 since v1.137.0, OptionsIconChooser 3 since v1.138.0, pinned there
  assertTrue(o.OptionsSkinPickerQueue >= 2) -- 3 since v1.131.0, pinned there
  local ib = mods("LibKa0s-IconBrowser-1.0")
  assertTrue(ib.IconBrowser >= 4); assertEqual(ib.IconBrowserLease, 1) -- IconBrowser 5 since v1.134.0, pinned there
  assertEqual(mods("LibKa0s-Slash-1.0").Slash, 24)
  local sim = mods("LibKa0s-Sim-1.0")
  assertTrue(sim.Sim >= 7); assertTrue(sim.SimPanel >= 12); assertTrue(sim.SimPanelRender >= 5) -- 8, 13 and 6 since v1.130.0, pinned there
  local dl = mods("LibKa0s-DebugLog-1.0")
  assertTrue(dl.DebugLog >= 24); assertTrue(dl.DebugLogDiagnostics >= 17); assertEqual(dl.DebugLogGates, 2) -- DebugLog 25 since v1.134.0, pinned there; DebugLogDiagnostics 18 since v1.137.0, pinned there
  assertTrue(mods("LibKa0s-TooltipBlock-1.0").TooltipBlock >= 2) -- 3 since v1.131.0, pinned there
  -- ForeverDB and Recipes: not vendored since v1.138.0 (LibKa0s forever: no., LibKa0s#153)
  assertTrue(mods("LibKa0s-Feed-1.0").FeedRow >= 8) -- 9 since v1.138.0, pinned there
  assertTrue(mods("LibKa0s-Toast-1.0").Toast >= 5) -- Toast 6 since v1.142.0, pinned there
  local ex = mods("LibKa0s-Export-1.0")
  assertTrue(ex.Export >= 1); assertTrue(ex.ExportWindow >= 1) -- Export 2 since v1.138.0, ExportWindow 2 since v1.134.0, pinned there
  assertTrue(T.KIT_VERSION >= 72) -- KIT_VERSION 73 since v1.130.0, pinned there
end)

-- v1.130.0 (2026-12-09, the addon polish's library release, Ka0sAddonsCommonTasks docs/2026-12-09-ADDON_POLISH
-- LG list): Options 41 (O.RefuseInCombat), OptionsWidgets 48 (O.Section opts.parent), OptionsFlow 4 (a stray
-- no-subgroup row is reported), OptionsHeader 2 (PageHeader layout), OptionsCompose 22 (`needs`, the skin
-- tooltips' location), OptionsComposeMaster 2 (the Test mode row's default = false); Sim 8 / SimPanel 13 /
-- SimPanelRender 6 (panel.close = "session"); Callout 8 (tag); WaypointArrow 4 (sampleStrip); the kit to 73
-- (the secret installers, the prose gate's three skipped stores). No file added, no NEEDS_* floor raised.
test("v1.130.0: the vendored minors and the kit revision match the release", function()
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.130.0")
    return lib.MODULES
  end
  local o = mods("LibKa0s-Options-1.0")
  assertTrue(o.Options >= 41); assertTrue(o.OptionsWidgets >= 48); assertTrue(o.OptionsFlow >= 4) -- Options 42 since v1.137.0, OptionsFlow 5 since v1.138.0, pinned there; OptionsWidgets 49 since v1.148.0, pinned there
  assertEqual(o.OptionsHeader, 2); assertTrue(o.OptionsCompose >= 22) -- OptionsCompose 23 since v1.148.0, pinned there
  assertTrue(o.OptionsComposeMaster >= 2) -- 3 since v1.132.0, pinned there
  local sim = mods("LibKa0s-Sim-1.0")
  assertTrue(sim.Sim >= 8); assertTrue(sim.SimPanel >= 13) -- Sim 9 since v1.132.0, pinned there; SimPanel 14 since v1.148.0, pinned there
  assertTrue(sim.SimPanelRender >= 6) -- 7 since v1.131.1, pinned there
  assertTrue(mods("LibKa0s-Callout-1.0").Callout >= 8) -- Callout 9 since v1.142.0, pinned there
  assertTrue(mods("LibKa0s-WaypointArrow-1.0").WaypointArrow >= 4) -- WaypointArrow 5 since v1.134.0, pinned there
  assertTrue(T.KIT_VERSION >= 73) -- KIT_VERSION 74 since v1.130.1, pinned there
end)

-- v1.130.1 (2026-12-10, KC-AT-1 fixed upstream): the kit to 74 (run-automated-tests.sh reads perf rows wider
-- than five columns). No LibStub minor moved, so every file stays at its v1.130.0 minor; the Options and Sim
-- composites the v1.130.0 case pins are re-read here so a minor that moved unannounced fails this case too.
test("v1.130.1: no vendored minor moved, and the kit is revision 74", function()
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.130.1")
    return lib.MODULES
  end
  local o = mods("LibKa0s-Options-1.0")
  assertTrue(o.Options >= 41); assertTrue(o.OptionsWidgets >= 48); assertTrue(o.OptionsFlow >= 4) -- Options 42 since v1.137.0, OptionsFlow 5 since v1.138.0, pinned there; OptionsWidgets 49 since v1.148.0, pinned there
  local sim = mods("LibKa0s-Sim-1.0")
  assertTrue(sim.Sim >= 8); assertTrue(sim.SimPanel >= 13) -- Sim 9 since v1.132.0, pinned there; SimPanel 14 since v1.148.0, pinned there
  assertTrue(sim.SimPanelRender >= 6) -- 7 since v1.131.1, pinned there
  assertTrue(T.KIT_VERSION >= 74) -- the v1.131.0 case pins the kit, still 74
end)

-- v1.131.0 (2026-12-10, the perf findings remediation, Ka0sAddonsCommonTasks
-- docs/2026-12-10-PERF_FINDINGS_REMEDIATION): Perf 18 (an empty bucket table reports "(no bucket fired)",
-- PF-LK-01), TooltipBlock 3 (block:Guard passes perf.Note a parent, false = observed at top level,
-- PF-LK-02), OptionsSkinPicker 13 / OptionsSkinPickerQueue 3 (a skin picker closed with no choice leaves the
-- client's default skin, PF-LK-04). The kit stays at 74; no file added, no NEEDS_* floor raised.
test("v1.131.0: the vendored minors and the kit revision match the release", function()
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.131.0")
    return lib.MODULES
  end
  assertTrue(mods("LibKa0s-Perf-1.0").Perf >= 18) -- 19 since v1.132.0, pinned there
  assertTrue(mods("LibKa0s-TooltipBlock-1.0").TooltipBlock >= 3) -- 4 since v1.138.0, pinned there
  local o = mods("LibKa0s-Options-1.0")
  assertTrue(o.OptionsSkinPicker >= 13); assertTrue(o.OptionsSkinPickerQueue >= 3) -- OptionsSkinPicker 14 since v1.134.0, pinned there; OptionsSkinPickerQueue 4 since v1.137.0, pinned there
  assertTrue(T.KIT_VERSION >= 74) -- 75 since v1.132.0, pinned there
end)

-- v1.131.1 (2026-12-12, the owner's KickCD report): SimPanelRender 7 (under close = "session" the stop's
-- unpin gives the step panel's close mark its header slot back, so settings no longer sits over it once a
-- session has run). No other minor moved; the kit stays at 74.
test("v1.131.1: SimPanelRender is 7 and no other Sim minor moved", function()
  local lib = T.mocks.LibStub("LibKa0s-Sim-1.0", true)
  assertTrue(lib ~= nil and type(lib.MODULES) == "table", "LibKa0s-Sim-1.0 missing: re-vendor v1.131.1")
  local sim = lib.MODULES
  assertTrue(sim.Sim >= 8) -- Sim 9 since v1.132.0, pinned there
  assertEqual(sim.SimTimeline, 3); assertTrue(sim.SimPanel >= 13) -- SimPanel 14 since v1.148.0, pinned there
  assertTrue(sim.SimPanelRender >= 7) -- SimPanelRender 8 since v1.134.0, pinned there
  assertTrue(T.KIT_VERSION >= 74) -- 75 since v1.132.0, pinned there
end)

-- v1.132.0 (2026-12-13, the library half of Ka0sAddonsCommonTasks docs/2026-12-13-ISSUE_BATCH): OptionsTabs 19
-- (a muted tab), OptionsComposeMaster 3 (the Lock frame preview sentence), WidgetsHeader 5 (the minimize mark
-- and W.Fold), the new WidgetsFramePick 1 (the frame picker), SkinEUI 5, Sim 9 (the sample "you",
-- SampleYou / SampleYouAs, LibKa0s#138), Perf 19 (a capture names its client); the kit to 75 (the real-name
-- check, T.assertNoRealName). One file added, no NEEDS_* floor raised.
test("v1.132.0: the vendored minors and the kit revision match the release", function()
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.132.0")
    return lib.MODULES
  end
  local o = mods("LibKa0s-Options-1.0")
  assertEqual(o.OptionsTabs, 19); assertTrue(o.OptionsComposeMaster >= 3) -- 4 since v1.135.0, pinned there
  local w = mods("LibKa0s-Widgets-1.0")
  assertTrue(w.WidgetsHeader >= 5); assertEqual(w.WidgetsFramePick, 1) -- WidgetsHeader 6 since v1.134.0, pinned there
  assertTrue(mods("LibKa0s-Skin-1.0").SkinEUI >= 5) -- 6 since v1.138.0, pinned there
  assertEqual(mods("LibKa0s-Sim-1.0").Sim, 9)
  assertEqual(mods("LibKa0s-Perf-1.0").Perf, 19)
  assertTrue(T.KIT_VERSION >= 75) -- kit 76 since v1.134.0, pinned there
  assertEqual(type(T.assertNoRealName), "function")
end)

-- v1.133.0 (2026-12-14, the library half of the M6 minimize rollout, Ka0sAddonsCommonTasks
-- docs/2026-12-13-ISSUE_BATCH/M6_MINIMIZE_ROLLOUT.md, ruling D9): DebugLogWindow 6 (the debug console takes the
-- stock minimize mark and one W.Fold, LK-139, LibKa0s#139). The kit stays at 75; no file added, no floor raised.
test("v1.133.0: the vendored minors and the kit revision match the release", function()
  local lib = T.mocks.LibStub("LibKa0s-DebugLog-1.0", true)
  assertTrue(lib ~= nil and type(lib.MODULES) == "table", "LibKa0s-DebugLog-1.0 missing: re-vendor v1.133.0")
  assertTrue(lib.MODULES.DebugLogWindow >= 6) -- DebugLogWindow 7 since v1.148.0, pinned there
  assertTrue(T.KIT_VERSION >= 75) -- kit 76 since v1.134.0, pinned there
end)

-- v1.134.0 (2026-12-15, the library half of Ka0sAddonsCommonTasks docs/2026-12-15-FADE_AND_FOLDED_MARKER):
-- the new WidgetsFade 1 (the window fade, LibKa0s#98), WidgetsHeader 6 (the fold's mode marker),
-- WidgetsCopyWindow 9, OptionsAppearance 9 (the Window tab's FadeRows), OptionsSkinPicker 14, DebugLog 25,
-- ExportWindow 2, PerfPanel 15, SimPanelRender 8, IconBrowser 5 and WaypointArrow 5 (each library window
-- routed through the fader); the kit to 76 (LIBKA0S_FADE_MODE "instant"). One file added, no floor raised.
test("v1.134.0: the vendored minors and the kit revision match the release", function()
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.134.0")
    return lib.MODULES
  end
  local w = mods("LibKa0s-Widgets-1.0")
  assertEqual(w.WidgetsFade, 1); assertTrue(w.WidgetsCopyWindow >= 9) -- WidgetsCopyWindow 10 since v1.148.0, pinned there
  assertTrue(w.WidgetsHeader >= 6) -- WidgetsHeader 7 since v1.135.0, pinned there
  local o = mods("LibKa0s-Options-1.0")
  assertTrue(o.OptionsAppearance >= 9); assertTrue(o.OptionsSkinPicker >= 14) -- OptionsSkinPicker 15 since v1.137.0, pinned there; OptionsAppearance 10 since v1.148.0, pinned there
  assertTrue(mods("LibKa0s-DebugLog-1.0").DebugLog >= 25) -- DebugLog 26 since v1.137.0, pinned there
  assertTrue(mods("LibKa0s-Export-1.0").ExportWindow >= 2) -- 3 since v1.138.0, pinned there
  assertTrue(mods("LibKa0s-Perf-1.0").PerfPanel >= 15) -- PerfPanel 16 since v1.148.0, pinned there
  assertTrue(mods("LibKa0s-Sim-1.0").SimPanelRender >= 8) -- SimPanelRender 9 since v1.148.0, pinned there
  assertTrue(mods("LibKa0s-IconBrowser-1.0").IconBrowser >= 5) -- IconBrowser 6 since v1.137.0, pinned there
  assertTrue(mods("LibKa0s-WaypointArrow-1.0").WaypointArrow >= 5) -- WaypointArrow 6 since v1.142.0, pinned there
  assertTrue(T.KIT_VERSION >= 76) -- the kit revision 78 since v1.137.0, pinned there
end)

-- v1.135.0 (2026-12-16, the library half of Ka0sAddonsCommonTasks docs/2026-12-15-OWNER_FEEDBACK_ROUND8, R8B-LK1:
-- a locked window hides its resize grip): Core 22 (MakeResizable opts.isLocked, grip:Sync, grip:IsLocked and the
-- lib-level SyncResizeGrips), Widgets 33 (a Footer's right inset follows its grip), WidgetsHeader 7 (W.Fold keeps a
-- locked grip hidden on expand) and OptionsComposeMaster 4 (Lock frame's plain tooltip). No file added, the kit stays
-- at 76, no floor raised.
test("v1.135.0: the vendored minors and the kit revision match the release", function()
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.135.0")
    return lib, lib.MODULES
  end
  local core, cm = mods("LibKa0s-Core-1.0")
  assertEqual(cm.Core, 22)
  assertEqual(type(core.SyncResizeGrips), "function")
  local _, w = mods("LibKa0s-Widgets-1.0")
  assertTrue(w.Widgets >= 33); assertTrue(w.WidgetsHeader >= 7) -- Widgets 34 since v1.137.0; WidgetsHeader 8 since v1.138.0, pinned there
  local _, o = mods("LibKa0s-Options-1.0")
  assertTrue(o.OptionsComposeMaster >= 4) -- OptionsComposeMaster 5 since v1.148.0, pinned there
  assertTrue(T.KIT_VERSION >= 76) -- the kit revision 78 since v1.137.0, pinned there
end)

-- v1.137.0 (2026-12-19, the library half of Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS, PL-RV-LootHistory;
-- carried with v1.136.0, which was never vendored here): the new major LibKa0s-Stepper-1.0 (Stepper 1), ForeverDB 8 with
-- ForeverDBCreatures 2 and the new ForeverDBLoad 1 (the load scheduler), VerdictScore 3 and VerdictGear 4 (the kept scorer),
-- FeedPreview 4 and Skin 20 (a skin change paints what is shown), Widgets 34 with the new WidgetsSearchBox 1 (clear mark,
-- typing debounce), WidgetsLoading 1 and WidgetsVirtualList 1, DebugLog 26, DebugLogDiagnostics 18 and the new
-- DebugLogTiming 1, Options 42 with OptionsTabbed 4 (kept tabs), OptionsScroll 14 and OptionsMedia 6 (idle font preload),
-- OptionsSkinPicker 15 and OptionsSkinPickerQueue 4, IconBrowserSources 2 and IconBrowser 6, and kit revision 78.
test("v1.137.0: the vendored minors and the kit revision match the release", function()
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.137.0")
    return lib.MODULES
  end
  assertTrue(mods("LibKa0s-Stepper-1.0").Stepper >= 1) -- 2 since v1.140.0, pinned there
  -- ForeverDB 8, ForeverDBCreatures 2, ForeverDBLoad 1: not vendored since v1.138.0 (LibKa0s forever: no., LibKa0s#153)
  local v = mods("LibKa0s-Verdict-1.0")
  assertTrue(v.VerdictScore >= 3); assertEqual(v.VerdictGear, 4) -- VerdictScore 4 since v1.149.0, pinned there
  assertEqual(mods("LibKa0s-Feed-1.0").FeedPreview, 4)
  assertEqual(mods("LibKa0s-Skin-1.0").Skin, 20)
  local w = mods("LibKa0s-Widgets-1.0")
  assertTrue(w.Widgets >= 34) -- 35 since v1.138.0, pinned there
  assertTrue(w.WidgetsSearchBox >= 1) -- 2 since v1.139.1, pinned there
  assertEqual(w.WidgetsLoading, 1); assertEqual(w.WidgetsVirtualList, 1)
  local dl = mods("LibKa0s-DebugLog-1.0")
  assertTrue(dl.DebugLog >= 26); assertTrue(dl.DebugLogDiagnostics >= 18) -- 27 and 19 since v1.138.0, pinned there
  assertEqual(dl.DebugLogTiming, 1)
  local o = mods("LibKa0s-Options-1.0")
  assertTrue(o.Options >= 42); assertTrue(o.OptionsTabbed >= 4); assertTrue(o.OptionsScroll >= 14) -- 43, 5 and 15 since v1.138.0, pinned there
  assertEqual(o.OptionsMedia, 6); assertTrue(o.OptionsSkinPicker >= 15); assertEqual(o.OptionsSkinPickerQueue, 4) -- OptionsSkinPicker 16 since v1.148.0, pinned there
  local ib = mods("LibKa0s-IconBrowser-1.0")
  assertEqual(ib.IconBrowserSources, 2); assertTrue(ib.IconBrowser >= 6) -- IconBrowser 7 since v1.148.0, pinned there
  assertTrue(T.KIT_VERSION >= 78) -- 81 since v1.138.0, pinned there
end)
-- v1.138.0 (2026-12-21, the library half of Ka0sAddonsCommonTasks docs/2026-12-21-IS_REDESIGN_LK140, IR-RV-LootHistory):
-- the icon crop (CoreIcon 1), the tooltip roles (TooltipBlock 4, TooltipBlockRoles 1), the shared waypoint providers
-- (WaypointArrowProvider 1), the bounded centered title (SkinPaintTitle 1, SkinPaintExtras 20, SkinPaintControls 22,
-- SkinEUI 6), the pooled reorder list and the virtual band (Widgets 35, WidgetsReorder 8, WidgetsReorderPool 1,
-- WidgetsVirtualBand 1, WidgetsAutocomplete 9, WidgetsHeader 8), the stepped export job (Export 2, ExportWindow 3),
-- kept bodies (Options 43, OptionsFlow 5, OptionsTabbed 5, OptionsScroll 15, OptionsNav 8, OptionsIdList 10,
-- OptionsIdSuggest 3, OptionsIconChooser 3), FeedModel 9, FeedRow 9, DebugLog 27, DebugLogDiagnostics 19,
-- IconBrowserWindow 4, and kit revision 81. The Forever data files moved to the opt-in LibKa0sForever.xml; this
-- addon declares `LibKa0s forever: no.`, so LibKa0s-ForeverDB-1.0 and LibKa0s-Recipes-1.0 are not vendored.
test("v1.138.0: the vendored minors and the kit revision match the release", function()
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.138.0")
    return lib.MODULES
  end
  assertEqual(mods("LibKa0s-Core-1.0").CoreIcon, 1)
  local tb = mods("LibKa0s-TooltipBlock-1.0")
  assertTrue(tb.TooltipBlock >= 4); assertTrue(tb.TooltipBlockRoles >= 1) -- 5 and 2 since v1.139.0, pinned there
  assertEqual(mods("LibKa0s-WaypointArrow-1.0").WaypointArrowProvider, 1)
  local sk = mods("LibKa0s-Skin-1.0")
  assertEqual(sk.SkinPaintTitle, 1); assertEqual(sk.SkinPaintExtras, 20)
  assertEqual(sk.SkinPaintControls, 22); assertEqual(sk.SkinEUI, 6)
  local w = mods("LibKa0s-Widgets-1.0")
  assertEqual(w.Widgets, 35); assertTrue(w.WidgetsReorder >= 8); assertTrue(w.WidgetsReorderPool >= 1) -- 9 and 2 since v1.139.0
  assertTrue(w.WidgetsVirtualBand >= 1) -- 2 since v1.139.0, pinned there
  assertEqual(w.WidgetsAutocomplete, 9); assertEqual(w.WidgetsHeader, 8)
  local ex = mods("LibKa0s-Export-1.0")
  assertEqual(ex.Export, 2); assertTrue(ex.ExportWindow >= 3) -- 4 since v1.139.0, pinned there
  local o = mods("LibKa0s-Options-1.0")
  assertTrue(o.Options >= 43); assertEqual(o.OptionsFlow, 5); assertTrue(o.OptionsTabbed >= 5) -- 44 since v1.151.0 and 6 since v1.139.0, pinned there
  assertEqual(o.OptionsScroll, 15); assertEqual(o.OptionsNav, 8); assertEqual(o.OptionsIdList, 10)
  assertEqual(o.OptionsIdSuggest, 3); assertEqual(o.OptionsIconChooser, 3)
  local feed = mods("LibKa0s-Feed-1.0")
  assertTrue(feed.FeedModel >= 9); assertEqual(feed.FeedRow, 9) -- FeedModel 10 since v1.142.0, pinned there
  local dl = mods("LibKa0s-DebugLog-1.0")
  assertTrue(dl.DebugLog >= 27); assertEqual(dl.DebugLogDiagnostics, 19) -- DebugLog 28 since v1.148.0, pinned there
  assertEqual(mods("LibKa0s-IconBrowser-1.0").IconBrowserWindow, 4)
  assertEqual(T.mocks.LibStub("LibKa0s-ForeverDB-1.0", true), nil, "LibKa0s forever: no. ships no ForeverDB")
  assertEqual(T.mocks.LibStub("LibKa0s-Recipes-1.0", true), nil, "LibKa0s forever: no. ships no Recipes")
  assertTrue(T.KIT_VERSION >= 81) -- 82 since v1.144.0, pinned there
end)
-- v1.139.0 (2026-12-22, the library half of Ka0sAddonsCommonTasks docs/2026-12-22-IR_FOLLOWUPS, FU-RV-LootHistory):
-- a tooltip's role fonts survive another addon's show (TooltipBlock 5, TooltipBlockRoles 2), the band never redraws
-- inside its own pass (WidgetsVirtualBand 2), the pooled reorder list's kinds, heights and stepped build (WidgetsReorder 9,
-- WidgetsReorderPool 2), kept bodies with host-owned objects (OptionsTabbed 6), and the export window's chat, host rows
-- and memory (ExportWindow 4, the new ExportChat 1), all opt-in. The kit stays at revision 81. This addon's export
-- descriptor passes none of the new fields, so its modal is minor 3's frame for frame.
test("v1.139.0: the vendored minors and the kit revision match the release", function()
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.139.0")
    return lib.MODULES
  end
  local tb = mods("LibKa0s-TooltipBlock-1.0")
  assertEqual(tb.TooltipBlock, 5); assertTrue(tb.TooltipBlockRoles >= 2) -- 3 since v1.146.0, pinned there
  local w = mods("LibKa0s-Widgets-1.0")
  assertEqual(w.WidgetsReorder, 9); assertEqual(w.WidgetsReorderPool, 2); assertEqual(w.WidgetsVirtualBand, 2)
  local ex = mods("LibKa0s-Export-1.0")
  assertEqual(ex.Export, 2); assertTrue(ex.ExportWindow >= 4); assertEqual(ex.ExportChat, 1) -- ExportWindow 5 since v1.148.0, pinned there
  assertEqual(mods("LibKa0s-Options-1.0").OptionsTabbed, 6)
  assertTrue(T.KIT_VERSION >= 81) -- 82 since v1.144.0, pinned there
end)
-- v1.139.1 (2026-12-22, Ka0sAddonsCommonTasks docs/2026-12-22-IR_FOLLOWUPS, FU-RV2-LootHistory): the search box never
-- re-fires itself (WidgetsSearchBox 2, FU-LK-SBLOOP): it sets its insets only when they move, and a change that is not
-- typed and carries the text it already held is inert. B:SetSearchText applies the filter itself when the box's echo
-- did not, so nothing here depends on the re-fire. No other file moved; the kit stays at revision 81.
test("v1.139.1: the vendored minors and the kit revision match the release", function()
  local w = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  assertTrue(w ~= nil and type(w.MODULES) == "table", "LibKa0s-Widgets-1.0 missing: re-vendor v1.139.1")
  assertEqual(w.MODULES.WidgetsSearchBox, 2)
  assertTrue(T.KIT_VERSION >= 81) -- 82 since v1.144.0, pinned there
end)
-- v1.140.0 (2026-12-23, the library half of Ka0sAddonsCommonTasks docs/2026-12-23-LOAD_NOTICES, LN-RV-LootHistory):
-- the load-time announcer (Stepper 2: Stepper.Announce, ANNOUNCE_LINGER, ANNOUNCE_JOBS, ANNOUNCE_STRINGS, and the
-- descriptor's announce/host fields). ForeverDBLoad 3, ForeverDBCreatures 4 and Recipes 4 moved too, but this addon
-- declares `LibKa0s forever: no.`, so neither major is vendored. Nothing prints until a host registers; the kit stays
-- at revision 81.
test("v1.140.0: the vendored minors and the kit revision match the release", function()
  local st = T.mocks.LibStub("LibKa0s-Stepper-1.0", true)
  assertTrue(st ~= nil and type(st.MODULES) == "table", "LibKa0s-Stepper-1.0 missing: re-vendor v1.140.0")
  assertTrue(st.MODULES.Stepper >= 2) -- 3 since v1.140.1, pinned there
  assertEqual(type(st.Announce), "table")
  assertEqual(T.mocks.LibStub("LibKa0s-ForeverDB-1.0", true), nil, "LibKa0s forever: no. ships no ForeverDB")
  assertEqual(T.mocks.LibStub("LibKa0s-Recipes-1.0", true), nil, "LibKa0s forever: no. ships no Recipes")
  assertTrue(T.KIT_VERSION >= 81) -- 82 since v1.144.0, pinned there
end)
-- v1.140.1 (2026-12-23, Ka0sAddonsCommonTasks docs/2026-12-23-LOAD_NOTICES, LN-RV2-LootHistory): the load-time
-- notice is the end line alone (Stepper 3): the announcer prints only "Indexing done: ...", never "Indexing: ...";
-- ANNOUNCE_STRINGS.ANNOUNCE_START is gone. The member list is unchanged and no other file moved; the kit stays at
-- revision 81.
test("v1.140.1: the vendored minors and the kit revision match the release", function()
  local st = T.mocks.LibStub("LibKa0s-Stepper-1.0", true)
  assertTrue(st ~= nil and type(st.MODULES) == "table", "LibKa0s-Stepper-1.0 missing: re-vendor v1.140.1")
  assertEqual(st.MODULES.Stepper, 3)
  assertEqual(st.ANNOUNCE_STRINGS.ANNOUNCE_START, nil, "the start line is gone")
  assertEqual(type(st.ANNOUNCE_STRINGS.ANNOUNCE_DONE), "string")
  assertTrue(T.KIT_VERSION >= 81) -- 82 since v1.144.0, pinned there
end)
-- v1.141.0 (2026-12-24, the pre-release remediation run feat/2026-12-24-pre-release-remediation, PRR-LK):
-- ForeverDB 11 (IsToy) and the new ForeverDBSpots 1 (WorldToMap and Spots peeled out of ForeverDB.lua), both
-- loaded only by LibKa0sForever.xml. This addon declares `LibKa0s forever: no.`, so neither ships here and no
-- file it loads moved; the kit stays at revision 81.
test("v1.141.0: the vendored minors and the kit revision match the release", function()
  assertEqual(T.mocks.LibStub("LibKa0s-ForeverDB-1.0", true), nil, "LibKa0s forever: no. ships no ForeverDB")
  local st = T.mocks.LibStub("LibKa0s-Stepper-1.0", true)
  assertTrue(st ~= nil and type(st.MODULES) == "table", "LibKa0s-Stepper-1.0 missing: re-vendor v1.141.0")
  assertEqual(st.MODULES.Stepper, 3)
  assertTrue(T.KIT_VERSION >= 81) -- 82 since v1.144.0, pinned there
end)
-- v1.142.0 (2026-12-25, Ka0sAddonsCommonTasks pre-release remediation round 2, PRR2-LK): the library's settings
-- coverage pass. Callout 9 and CalloutSettings 8 (alpha, tagScale, fade), WaypointArrow 6 and WaypointArrowSettings 4
-- (alpha), Toast 6 (d.alpha, d.channel, SetAlpha) and LibKa0s-Feed-1.0 key 6.10.9.3.4.4 (Feed 6, FeedModel 10,
-- FeedInput 4: layout.alpha, the whole feed's opacity, default 1 = today's draw). No new major, no file it loads added
-- or removed; this addon adopts none of the new settings yet. The kit stays at revision 81.
test("v1.142.0: the vendored minors and the kit revision match the release", function()
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.142.0")
    return lib.MODULES
  end
  local feed = mods("LibKa0s-Feed-1.0")
  assertEqual(feed.Feed, 6); assertEqual(feed.FeedModel, 10); assertEqual(feed.FeedInput, 4)
  assertEqual(feed.FeedRow, 9); assertEqual(feed.FeedRowFit, 3)
  local callout = mods("LibKa0s-Callout-1.0")
  assertEqual(callout.Callout, 9); assertTrue(callout.CalloutSettings >= 8) -- CalloutSettings 9 since v1.148.0, pinned there
  local arrow = mods("LibKa0s-WaypointArrow-1.0")
  assertEqual(arrow.WaypointArrow, 6); assertTrue(arrow.WaypointArrowSettings >= 4) -- WaypointArrowSettings 5 since v1.148.0, pinned there
  assertEqual(mods("LibKa0s-Toast-1.0").Toast, 6)
  assertEqual(T.mocks.LibStub("LibKa0s-ForeverDB-1.0", true), nil, "LibKa0s forever: no. ships no ForeverDB")
  assertTrue(T.KIT_VERSION >= 81) -- 82 since v1.144.0, pinned there
end)

test("v1.143.0: the vendored minors and the kit revision match the release", function()
  -- Figure boxes have one look (WowAddonStandards skinning-§12): Charts 5 and ChartsRender 3 draw a
  -- stat card as the skin's Card, its caption over a white figure. The kit stays at revision 81.
  local lib = T.mocks.LibStub("LibKa0s-Charts-1.0", true)
  assertTrue(lib ~= nil and type(lib.MODULES) == "table", "LibKa0s-Charts-1.0 missing: re-vendor v1.143.0")
  assertTrue(lib.MODULES.Charts >= 5) -- 6 since v1.145.0, pinned there
  assertTrue(lib.MODULES.ChartsRender >= 3) -- 4 since v1.145.0, pinned there
  assertTrue(T.KIT_VERSION >= 81) -- 82 since v1.144.0, pinned there
end)

test("v1.144.0: the kit revision matches the release", function()
  -- The canonical .gitattributes marks WebP binary (WowAddonStandards#32). The test kit alone moves; no minor does.
  assertTrue(T.KIT_VERSION >= 82) -- 83 since v1.148.0, pinned there
end)

test("v1.145.0: the vendored minors match the release", function()
  -- A chart section's name and number columns are as wide as their longest text.
  -- red under: the v1.144.0 payload.
  local lib = T.mocks.LibStub("LibKa0s-Charts-1.0", true)
  assertTrue(lib ~= nil and type(lib.MODULES) == "table", "LibKa0s-Charts-1.0 missing: re-vendor v1.145.0")
  assertTrue(lib.MODULES.Charts >= 6) -- 7 since v1.149.0, pinned there
  assertTrue(lib.MODULES.ChartsRender >= 4) -- 5 since v1.149.0, pinned there
end)

test("v1.146.0: the vendored minors match the release", function()
  -- block:Header, the shared opening of a block in the game's tooltips (modules/HoldingsTip.lua takes it).
  -- red under: the v1.145.0 payload.
  local lib = T.mocks.LibStub("LibKa0s-TooltipBlock-1.0", true)
  assertTrue(lib ~= nil and type(lib.MODULES) == "table", "LibKa0s-TooltipBlock-1.0 missing: re-vendor v1.146.0")
  assertTrue(lib.MODULES.TooltipBlockRoles >= 3) -- 4 since v1.147.0, pinned there
  assertEqual(type(lib.HEADER), "table")
end)

test("v1.147.0: the vendored minors match the release", function()
  -- The small gap under block:Header's title, and block:Hint (modules/HoldingsTip.lua takes both).
  -- red under: the v1.146.0 payload.
  local lib = T.mocks.LibStub("LibKa0s-TooltipBlock-1.0", true)
  assertTrue(lib ~= nil and type(lib.MODULES) == "table", "LibKa0s-TooltipBlock-1.0 missing: re-vendor v1.147.0")
  assertEqual(lib.MODULES.TooltipBlockRoles, 4)
  assertEqual(lib.GAP, 1)
end)

test("v1.148.0: the vendored minors and the kit revision match the release", function()
  -- Ka0sAddonsCommonTasks docs/2026-12-28-ISSUE_BATCH: the Insights heatmap (ChartsHeatmap 1, LibKa0s#169), the mode
  -- strip on the export and copy windows (WidgetsMarker 1, #171), the composed rows' default sentence
  -- (OptionsDefaultLine 1, #168), Tool window scale (WidgetsToolScale 1 and OptionsWindowTab, #167) and
  -- StepperIndex 1. This addon takes the four numbered ones; it reads neither StepperIndex nor the Verdict,
  -- Callout and WaypointArrow files that moved with them. OptionsWindowTab, Verdict and VerdictFacts moved at
  -- v1.149.0 and OptionsWidgets at v1.151.0, and are pinned below.
  -- red under: the v1.147.0 payload.
  local function mods(major)
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.148.0")
    return lib.MODULES
  end
  local WANT = {
    ["LibKa0s-Charts-1.0"] = { ChartsHeatmap = 1 },
    ["LibKa0s-Export-1.0"] = { ExportWindow = 5 },
    ["LibKa0s-Widgets-1.0"] = { WidgetsMarker = 1, WidgetsToolScale = 1, WidgetsCopyWindow = 10 },
    ["LibKa0s-Options-1.0"] = { OptionsDefaultLine = 1, OptionsSkinPicker = 16,
      OptionsCompose = 23, OptionsComposeMaster = 5, OptionsAppearance = 10 },
    ["LibKa0s-DebugLog-1.0"] = { DebugLog = 28, DebugLogWindow = 7 },
    ["LibKa0s-Perf-1.0"] = { PerfPanel = 16 },
    ["LibKa0s-Sim-1.0"] = { SimPanel = 14, SimPanelRender = 9 },
    ["LibKa0s-IconBrowser-1.0"] = { IconBrowser = 7 },
    ["LibKa0s-Stepper-1.0"] = { StepperIndex = 1 },
    ["LibKa0s-Callout-1.0"] = { CalloutSettings = 9 },
    ["LibKa0s-WaypointArrow-1.0"] = { WaypointArrowSettings = 5 },
    ["LibKa0s-Verdict-1.0"] = { VerdictConstants = 2, VerdictCollect = 2, VerdictSettings = 4 },
  }
  for major, files in pairs(WANT) do
    local got = mods(major)
    for file, minor in pairs(files) do assertEqual(got[file], minor, major .. " " .. file) end
  end
  assertTrue(T.KIT_VERSION >= 83) -- 84 since v1.150.0, pinned there
end)

test("v1.149.0: the vendored minors and the kit revision match the release", function()
  -- Ka0sAddonsCommonTasks docs/2026-12-29-ISSUE_BATCH_2: a bar section may ask for a wider value column (Charts 7,
  -- ChartsRender 5, LibKa0s#178) and the scale tooltip names the windows the host names (OptionsWindowTab 2, #179).
  -- This addon takes both. The three Verdict files moved too and are not used here; the kit stays at 83.
  -- red under: the v1.148.0 payload.
  local WANT = {
    ["LibKa0s-Charts-1.0"] = { Charts = 7, ChartsRender = 5, ChartsHeatmap = 1 },
    ["LibKa0s-Options-1.0"] = { OptionsWindowTab = 2 },
    ["LibKa0s-Verdict-1.0"] = { Verdict = 6, VerdictFacts = 3, VerdictScore = 4 },
  }
  for major, files in pairs(WANT) do
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.149.0")
    for file, minor in pairs(files) do assertEqual(lib.MODULES[file], minor, major .. " " .. file) end
  end
  assertTrue(T.KIT_VERSION >= 83) -- 84 since v1.150.0, pinned there
end)

test("v1.150.0: the kit revision matches the release", function()
  -- ForeverDBCreatures 6 (RecipeTaught, TradeCraft#8) is a WoW Forever file this addon does not ship, so the test kit
  -- alone moves here. No minor this addon carries does.
  -- red under: the v1.149.0 payload.
  assertEqual(T.KIT_VERSION, 84)
end)

test("v1.151.0: the vendored minors match the release", function()
  -- The save box (Ka0sAddonsCommonTasks docs/2026-12-31-SAVE_BOXES): a text row of a settings page stores on Enter
  -- or its Save button, shows whether its text is stored, and keeps unsaved text (options-ui-§36).
  -- v1.151.1 moved all four, and pins them below.
  -- red under: the v1.150.0 payload.
  local WANT = {
    ["LibKa0s-Options-1.0"] = { Options = 44, OptionsWidgets = 50, OptionsSaveBox = 1 },
    ["LibKa0s-Widgets-1.0"] = { WidgetsSaveBox = 1 },
  }
  for major, files in pairs(WANT) do
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.151.0")
    for file, minor in pairs(files) do
      assertTrue((lib.MODULES[file] or 0) >= minor, major .. " " .. file)
    end
  end
end)

test("v1.151.1: the vendored minors match the release", function()
  -- Four faults of the save box: the green seconds outlive a redraw, a page's Defaults forgets only the text of
  -- the rows it wrote, a draft editor's row may keep the plain box, and an idle refresh makes no garbage.
  -- red under: the v1.151.0 payload.
  local WANT = {
    ["LibKa0s-Options-1.0"] = { Options = 45, OptionsWidgets = 51, OptionsSaveBox = 2 },
    ["LibKa0s-Widgets-1.0"] = { WidgetsSaveBox = 2 },
  }
  for major, files in pairs(WANT) do
    local lib = T.mocks.LibStub(major, true)
    assertTrue(lib ~= nil and type(lib.MODULES) == "table", major .. " missing: re-vendor v1.151.1")
    for file, minor in pairs(files) do assertEqual(lib.MODULES[file], minor, major .. " " .. file) end
  end
  assertEqual(T.KIT_VERSION, 84)
end)
