# Skins

How the addon's windows wear a skin: the owner seam, the first-run pickers, the repaint flow, the providers, the gates, and the intentional exceptions. Moved out of [ARCHITECTURE.md](ARCHITECTURE.md#skins), which keeps a one-line summary and a link here.

LootHistory is the collection's first skin adopter (skinning-§3; Ka0sAddonsCommonTasks
`docs/2026-10-25-SKINNING/`, leg 1). Every visual element paints through the `LibKa0s-Skin-1.0`
facade with this addon as its **owner**.

- **The seam.** `core/SkinSetup.lua` registers the owner `"LootHistory"` (the folder name) at file
  load with its read and write seams (`NS.SkinChoice`, `NS.WriteSkinChoice`, both through
  `NS.Schema`), publishes `NS.Skin` (the owner's facade) and the call-site helpers `NS.SkinColor`,
  `NS.SkinRGB`, `NS.SkinEscape`, `NS.SkinBar` (a bar of data in the skin's bar texture),
  `NS.QualityColor`, `NS.SkinPaintAce` / `NS.SkinPaintAceTree` / `NS.SkinOnRelease`. Its degraded arm answers every facade name from `NS.SKIN_FALLBACK`, a host copy
  of the Ka0s Default tokens this addon reads, which `tests/test_surface_parity.lua` holds to the
  library's values. The choice is two profile keys, `settings.appearance.source` and `.skin`, and the
  tab's Scope two more, `.ignorePanel` (**Ignore settings panel**: this addon's settings pages stay
  the client's; on in a new profile) and `.ignoreFonts` (**Ignore fonts**: every string keeps its own
  face and size), applied through `NS.ApplySkinIgnore` (`Skin:SetIgnore`, live both ways), and the
  tab's Font and texture two more, `.font` and `.texture` (an LSM key each, `""` for the skin's own),
  applied through `NS.ApplySkinOverride` (`Skin:SetOverride`, live), and its Font outline one more,
  `.outline` (`all`, `hud` or `off`; LibKa0s v1.82.0), applied through `NS.ApplySkinOutline`
  (`Skin:SetOutline`, live) ([schema.md](schema.md)). All seven are drawn by the library's Skin tab
  (key `Appearance`) on the General page, just before Keybindings
  ([settings-panel.md](settings-panel.md)). An eighth key, `.pickerSeen`, is the first-run skin
  picker's memory, and `/lh skin` (`NS.RunSkinVerb`, the library's `O.SkinVerb`) opens the picker
  again on demand.
- **The first-run skin picker.** `NS.MaybeShowSkinPicker` shows the library's picker
  (`O.SkinPicker`, LibKa0s OptionsSkinPicker 2: titled "Choose a skin", with the brand on its own
  line above the dropdown, `frame.ownerLabel`, and the Skin tab's Font, Texture, Font outline and
  Scope rows under it, LibKa0s v1.83.0) while the profile's `pickerSeen` is false: two
  seconds after login on an addon that stands up, and after every profile event. Never while the
  addon stands down; in combat it waits for `PLAYER_REGEN_ENABLED`. A pick only previews (the skin
  is worn, not saved), and so does a change on its rows; **Apply** and the gear save what moved
  through `NS.WriteSkinChoice`, and the close control and Escape put back the old skin and whatever
  the rows previewed. Apply, the close, the gear and Escape set the key, and
  so does another Ka0s addon's **Apply to all Ka0s addons** for this picker while it is queued
  (one picker is up at a time across Ka0s addons; a queued call answers `nil, "queued"`).
  `NS.HideSkinPicker` (the stand-down, and first on every profile event, so the put-back lands
  before the new profile's skin) takes it down without setting it. Its preview is test mode (`spec.preview`, LibKa0s
  OptionsSkinPicker 11, R6-PV): opened with the History window hidden and test mode off, the picker
  turns test mode on through `BrowserTable:SetTestMode` (the start opens the window); the eye toggles
  it; every close puts back the mode it opened with, and hides the window again when the preview
  opened it.
- **The first-run toast preset picker (#46 F62).** `settings/ToastPresetPicker.lua`'s own window,
  modeled on Ka0s Aura Master's preset picker, goes FIRST: while the profile's
  `settings.toasts.presetPickerSeen` is false `addon:OnEnterWorld` shows it at once and arms no skin
  start, and `NS.MaybeShowSkinPicker` answers `nil, "held"` while `NS.ToastPresetPickerHolding()` (the
  window up or its combat-held start). Every close the player makes sets the key through the Schema
  seam and then offers the skin picker, but the gear, which opens Settings on the Toasts page. A pick
  previews (one snapshot, the preset written in one batch, toast test mode on); Not now, the close mark,
  Escape and this addon's own hides restore it and put back the test mode and lock they found (on the
  first-run showing the close mark, Escape and the gear then write the simplest preset, Simple:
  PF-PR-LH). Those
  hides are the stand-down, every profile event (first, beside `NS.HideSkinPicker`) and AceDB's
  `OnProfileShutdown` / `OnDatabaseShutdown`, both bound in `NS.BindLifecycle`, so a switch restores
  into the profile the window opened on. The Toasts page's Presets tab (#47) previews through the same
  helpers (`NS.ToastPresets.PreviewPick` and its siblings) and ends on the same routes
  (`NS.EndToastPresetsPreview`), and the two never both hold a preview: the picker's showing ends the
  tab's, and a pick on the tab takes the picker down. See [settings-panel.md](settings-panel.md).
- **Repaint flow.** `NS.ApplySkinChoice` runs right after `NS:InitDB` and first on every profile
  event (`core/LootHistory.lua`), applying the stored Scope, overrides and Font outline with the stored skin, and
  from each Skin tab row with only its own half. It calls
  `Skin:SetChoice`, which resolves the skin, repaints every frame recorded for this owner (each
  primitive re-runs in repaint mode) and then fires `NS.Skin.OnLooksChanged`. Surfaces that cannot be
  repainted in place subscribe there: markup built once (sort arrows, AH ticks), pooled rows (both
  pool lists are walked), Insights' palette, the Timeline model, the AH price table. Nothing keys off
  `SETTINGS_CHANGED`. No reload, no OnUpdate, no events; `settings.alpha` stays whole-window opacity.
- **The EllesmereUI provider.** The library's (`SkinEUI.lua`). With source `eui` and its gate holding
  (EllesmereUI's `RegisterSkin` and `EllesmereUIBlizzardSkin` loaded, third-party skins on, this
  addon not switched off in its list), EllesmereUI's facade paints the vocabulary it has; otherwise
  the addon wears its Ka0s skin and the Skin tab names the failing condition. Ka0s to
  EllesmereUI applies live; EllesmereUI back to Ka0s asks for a reload. The read of `EllesmereUIDB`
  is the library's documented deviation, not this addon's.
- **Owners on every library surface.** Each LibKa0s factory is handed the owner in the form it reads:
  `opts.owner` for the dropdown (and the shared menu it opens), the search box, its autocomplete
  list, the mode strips, the History window's footer (`W.Footer`), the line chart and the AH drag
  list (`core/WidgetsSetup.lua`), and both windows' title-bar marks (`W.HeaderButtons` through
  `NS.MakeHeaderButtons`, AD-86-LH); the
  descriptor's `addonName` for the debug console and its copy window (`core/DebugLogSetup.lua`), the
  export copy window (`modules/Export.lua`), the perf panel (`core/PerfSetup.lua`) and every close
  mark (`NS.MakeCloseButton`); the Sim descriptor's `name` for the sim panel (`modules/Sim.lua`); the
  Options instance's `addonName` for the settings chrome. The console and both copy windows pass **no
  `applySkin`**, because a host hook owns the whole job and the library never paints over it.
  `tests/test_skin_tools.lua` pins each.
- **The Scope's settings-panel half (LibKa0s v1.81.0; D-01 to D-03 of the skin library
  follow-ups).** *Ignore settings panel* covers the settings panel and nothing else: every window
  (History, Export, the debug console, the copy windows, the perf and sim panels, the strips, the
  first-run picker) wears the skin whatever it says. On the panel, the AceGUI rows and the Options
  chrome are the library's; the AH drag list is panel-scoped by default (WidgetsReorder minor 3, so
  the seam passes no `panel`); and the AH price table's own paints go through `NS.SkinPanelColor`
  (Ka0s Default's value while the panel is ignored, `NS.SkinPanelIgnored()` being the public
  `Skin:GetIgnore` panel half) and its strings through `S.Text(fs, token, { panel = true })`, so one
  page never mixes stock and skinned. No dropdown, search box, strip, chart or autocomplete of this
  addon sits on the settings panel, so none passes `panel = true`. *Ignore fonts* reaches every string
  the library paints; this addon has no HUD.
- **The typed-value gate.** The kit's `test_skin_values` (revision 50, `Kit.skinValues` in
  `tests/run.lua`) fails on a typed color or a client texture path in every tracked file under
  `core/`, `modules/` and `settings/`, outside the kit's shared categories and a host's allow rows. It
  reads the kit's color calls and this addon's three paint helpers, `NS.SkinBar`, `setCell` and
  `NS.IconMarkup`. A row that matches nothing fails.
- **The switch test.** The kit's `test_skin_switch` (`Kit.skinSwitch`) flips each surface
  `tests/skin_surfaces.lua` declares to a probe skin and fails one that draws the same. A surface is
  one painted object, because the kit counts a change anywhere under what `build` answers. From kit
  revision 58 each setter family moves on its own, and the bars of data (a strip bar, a ranked source
  bar, a per-character segment, a ledger half, a Timeline flow column) say `expect = "texture"`, so a
  fill whose texture stopped following fails even while its tint moves; the two source-colored ones
  hold their color (`hold = "color"`, the per-source meaning table). The harness loads no
  LibSharedMedia, so while a fixture stands `tests/skin_surfaces.lua` installs a fake that answers each
  skin's statusbar key with a path of its own. Font keys are left out of it: resolving them took the run to
  259 MB above its start, past the kit's 256 MB leak budget (measured 2026-11-20, SD-SK-LH.1).

## Intentional exceptions

**Three allow rows, each a meaning color (cause MC).** The five rows the addon's own color gate carried
went when the kit's check replaced it, because a kit category takes each of them: the item quality's
client color (`qualityHex`), chat output (`NS.PREFIX` and the get/set echo) and the simulator's fixture
hyperlinks. The fifth, the ledger reset prompt's gold headings, is gone: they read `gtip.title` through
`NS.LedgerResetText()` (`settings/Slash.lua`), built again on every offer (the owner's U-7, SD-SK-LH.3). Test kit revision 58 (LibKa0s v1.108.0) reads colors kept in a table or a `return` as well,
and three of those no kit category takes: the degraded title badges' red and cyan (`TEST_MARK` and
`SIM_MARK` in `modules/Browser.lua`, drawn only with no `W.TestStrip`) and the common quality's white
that `qualityColor` (`modules/BrowserTable.lua`) answers for a quality the client has no color for.
The Insights per-source palette is named `SOURCE_CATEGORY_COLOR` in `modules/AnalyticsFormat.lua`, so
the kit's meaning-table category takes it as a named meaning table (skinning-§9).

Outside the gate's reach, also on purpose:

- **Alpha literals** over token components (`SetColorTexture(r, g, b, 0.95)` in the Insights bars,
  the ledger half and the Timeline strip) are the surface's opacity, the same under every skin.
- **`SOURCE_COLOR`** in `modules/AnalyticsFormat.lua`: a loot source's identity across skins; no token
  names it (LH-04).
- **The TEST MODE / SIM badge colors** in `modules/Browser.lua`: drawn only on a degraded
  install, where no skin exists and the badge stands in for the strip.
- **Fonts.** The skin's face reaches every text the addon shows. The facade's primitives draw their
  own (title bars, buttons, edit boxes, dropdowns, `S.Text`, the AceGUI controls), and the addon's own
  FontStrings built from `GameFont*` templates (table cells, Insights, the Timeline, Holdings, Gold, the AH
  table, the filter bar's hint) take the skin's face through `S.Font`, face only, their colors still
  the addon's. Sizes are relative to Ka0s Default's (LibKa0s SkinPaint minor 4), so each keeps its
  template's size scaled by the skin's, and the layouts measured against it hold. Every skin names
  a face of its own (Ka0s Default's is Prototype, LibKa0s SkinDefs minor 18; WoW Default's is the
  client's Friz Quadrata), so outside WoW Default the addon's strings no longer read in the
  `GameFont*` templates' Friz Quadrata; with **Ignore fonts** on,
  every string keeps its own face and size and the skin still colors it. Two strings stay on their own face: the row's
  direction glyph (the mono font, for its arrows) and the close button's mark. The browser's top tabs
  are the skin's `S.Tab`, so their labels read `tab.text` / `tab.onText` on the backing it draws
  ([browser.md](browser.md#tabs)). The sub header row under them wears the same look
  ([browser.md](browser.md#headers-and-sub-headers)).
- **The minimap button and the broker tooltip's frame** stay stock: LibDBIcon gives every addon's button
  one look, and the LDB tooltip's frame and backdrop are the client's. The lines follow the skin: the
  library paints its title, status and hint lines from `gtip.title`, `gtip.line`, `gtip.on` and
  `gtip.off` (`libs/LibKa0s/Launcher.lua`), and the host's one line, the record count
  (`core/LauncherSetup.lua`), takes `gtip.subtle` (the .7 gray it drew).
- **`GameTooltip`'s backdrop is never restyled.** Host tooltip lines take `gtip.*` tokens through
  `core/Compat.lua`'s Show* helpers; the frame is Blizzard's.
- **The holdings tooltip's container icons** (#34b, D29) are Blizzard item icons
  (`C.TIP_ICONS`, `Interface\Icons\...`, or the player's pick), drawn full color and cropped 8% a side (the library's `ICON_CROP`, through `W.IconText`) by
  `NS.IconTextureMarkup` and never tinted by the skin; the toasts' container counts draw the six defaults.
  The separator above the block's header is one physical pixel of the owner token `lh.tipRule`
  (`core/SkinSetup.lua`), painted again on a skin switch by the LibKa0s-TooltipBlock-1.0 block's own looks listener
  (`modules/HoldingsTip.lua`, TB-LH). The gold broker's tooltip (`modules/GoldBroker.lua`) hangs the same
  hairline under the current character and over the totals. Its change arrows are tinted `sem.goodAlt` and
  `sem.badAlt` like their amounts, and its faction badges (`Compat.FactionIcon`) are the client's own, never tinted.
  The broker's hover window (`modules/GoldTip.lua`) is a frame of ours in the look of Character Ledger's feed window (the
  owner, 2027-01-01): `Skin.Shell` with its title band, `list.header.bg` behind each section's header, `list.stripe` on every
  second row, the `title.text` and `text.*` colors, `chart.track` bars, and a skin switch redraws it while it is open.
- **Stock Blizzard dialogs and pickers**: the reset and purge `StaticPopup`s and `ColorPickerFrame`.
- **Constants' semantic tables** need no entry: the tables LH-04 kept are values, not paint calls,
  and the meaning colors that moved became `sem.*` tokens.
