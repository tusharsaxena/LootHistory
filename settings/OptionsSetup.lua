local addonName, NS = ...

-- LibKa0s-Options-1.0 seam: the Blizzard settings-canvas shell, the page registry, the lazy
-- Defaults button, the five widget makers and the two-column flow engine.
--
-- The layout constants matched EXACTLY before this file existed — PADDING_X 16, HEADER_TOP 20,
-- HEADER_HEIGHT 54, DEFAULTS_W 110, ROW_VSPACER 8, the 10/6/26 section triple and the 0.492
-- button-pair inset are the same numbers settings/Panel.lua carried, and the breadcrumb separator
-- is byte-identical. So is the always-shown scrollbar patch's intent. That is what makes this a
-- migration rather than a redesign: nothing on screen is supposed to move.
--
-- ── WHAT THIS ADDON DECLINES, AND WHY ──────────────────────────────────────────────────────────
--
-- 1. The MultiCheck set picker (`settings.excludedSources`). The library has four widget makers and
--    an EditBox; an inverted set picker rendered as a wrapping InlineGroup of checkboxes is not one
--    of them. The row stays in the schema, so the CLI and every reset still see it, and
--    settings/Panel.lua draws it at the exact point in the flow it used to occupy — through
--    `afterGroup`, which fires after that group's last row is flushed. It draws nothing on the
--    generic path because it is `type = "table"` and `O.RenderField` returns nil for a type it does
--    not know — not because it carries `skipRender`, which it does not.
--
-- 2. NOTHING ANY MORE, on the renderer. The AH price page used to keep its own `OnShow` rather than
--    going through `SetRenderer`: the library's renderer contract is "re-run me and I redraw the
--    page", which means a `ClearScroll` releasing every AceGUI child back to the pool, and that page
--    parented eleven reusable row slots of raw FontStrings and Buttons to an AceGUI SimpleGroup's
--    frame. The ~213-frame version of it froze the client for ~1.7s on tab-transition and the
--    pooling is what fixed it (docs/settings-panel.md).
--
--    R6 merged that page into General as a TAB, which made "keep your own OnShow" unavailable —
--    there is one page and one renderer now. The pooling is preserved by a different move: the price
--    host is a RAW frame this addon owns for the session, parked on the panel while another tab is
--    on screen and re-parented to a fresh placeholder each time its own tab is drawn. It is never an
--    AceGUI child, so ClearScroll cannot reclaim it, and nothing is allocated twice. See
--    settings/PanelAuction.lua's buildAuctionTable.
--
-- 3. Core's window skin. See core/CoreSetup.lua and closed issue #19 (LIBKA0S-02).
--
-- ── LOAD ORDER ─────────────────────────────────────────────────────────────────────────────────
--   AFTER  core/CoreSetup.lua   — `print` routes through the shared printer.
--   BEFORE settings/Schema.lua  — LOAD-BEARING as of the Master controls adoption: that file calls
--                                 NS.Options.MasterControls at FILE LOAD to compose its first tab
--                                 (options-ui-§15), so NS.Options has to exist by then. Nothing here
--                                 resolves at load — every descriptor field below is a closure over
--                                 NS.Schema / NS.Panel — so the move costs nothing.
--   BEFORE settings/Panel.lua   — that file takes NS.Options as a file-scope upvalue.

local lib = LibStub and LibStub("LibKa0s-Options-1.0", true)

if not lib then
  -- Degrade, not error. `/lh config` is registered unconditionally, and NS.Panel:Register runs from
  -- OnInitialize whatever the install looks like, so every member settings/Panel.lua reaches for has
  -- to answer. A no-op page registry plus an honest line is the right shape: there is no settings
  -- panel, and saying so beats a Lua error in exactly the install this branch exists for.
  local function noop() end
  NS.Options = {
    CreatePanel = function() return { refreshers = {}, rebuilders = {} } end,
    EnsureDefaultsButton = noop, EnsureScroll = function() return nil end, ClearScroll = noop,
    Section = noop, AddSpacer = noop, AttachTooltip = noop, InlineButtonPair = noop,
    RenderField = noop, SessionCheckbox = noop, RenderRows = noop, RenderSchema = noop,
    RenderGrid = noop, SetRenderer = noop,
    -- O.Drawer (LibKa0s v1.73.0, OptionsDrawer 1). No page here draws a drawer; a library-absent
    -- build draws no panel, so the no-op is all the surface owes.
    Drawer = noop,
    -- O.SideTabs (LibKa0s v1.100.0, OptionsNav 7), the nav rail's look inside a page: the Toasts
    -- page's Layout tab lists its toast types with it (round 2's F33). A library-absent build draws
    -- no panel, so the no-op is all the surface owes.
    SideTabs = noop,
    -- O.IconChooser and its lease pair (LibKa0s v1.123.0, OptionsIconChooser 1). This addon draws
    -- no chooser through it yet; a library-absent build draws no panel, so each answers what the
    -- live one answers with nothing drawn: no chooser, no lease, never stood down.
    IconChooser = function() return nil end, IconChooserLease = function() return nil end,
    IconChooserIsStoodDown = function() return false end, IconChooserStandDown = noop, IconChooserStandUp = noop,
    RegisterOptionsPage = noop, CreateOptionsPanel = noop,
    -- The live one takes an optional page key since OptionsRegistry minor 4 (LibKa0s v1.79.0);
    -- without the library there is no page to open either way.
    OpenOptionsPanel = function()
      NS.Print(NS.LIBKA0S_MISSING .. ", so the settings panel is unavailable.")
    end,
    RestoreDefaults = noop, RestoreAllDefaults = noop,
    -- O.RefuseInCombat (LibKa0s v1.130.0, Options 41): the combat refusal a host-confirmed settings
    -- act asks on its press and in its OnAccept (options-ui-§2). Without the library there is no
    -- settings page to confirm from and no lock, so it never refuses.
    RefuseInCombat = function() return false end,
    RefreshAllPanels = noop, RefreshScalars = noop, RefreshPanel = noop,
    -- O.ViewSwitch and O.ForgetTabs (LibKa0s v1.137.0, OptionsTabbed 4, kept tabs). No page draws
    -- without the library, so a view switch just runs its function and there is nothing kept to forget.
    ViewSwitch = function(ctx, fn) if type(fn) == "function" then return fn(ctx) end end,
    ForgetTabs = noop,
    -- O.KeepProbe (LibKa0s v1.138.0, OptionsTabbed 5, LibKa0s#160): a kept body's draw-time probe.
    -- Nothing is kept without the library, so there is nothing to probe.
    KeepProbe = noop,
    -- O.KeepOwn and O.KeepDefer (LibKa0s v1.139.0, OptionsTabbed 6): a kept body's host-owned objects and a
    -- host's later fill. Nothing is kept without the library: KeepOwn records nothing, and KeepDefer's part
    -- just runs its fill, as the live one does with no body recorded.
    KeepOwn = function() return false end,
    KeepDefer = function()
        return function(fn) if type(fn) == "function" then fn() end return true end, noop, false
    end,
    -- The save box (LibKa0s v1.151.0, OptionsSaveBox 1; options-ui-§36). Nothing is drawn without the
    -- library: no box made, no state, and no unsaved text to drop on a profile change.
    SaveBox = function() return nil end, SaveBoxState = function() return nil end, DropSaveDrafts = noop,
    PatchAlwaysShowScrollbar = noop,
    LSMValues = function() return function() return {} end end,
    __pages = function() return {} end,
    __panels = function() return {} end,
    __panelFor = function() return nil end,

    -- ── the page chrome: tab strip and banner (options-ui-§13/§14) ────────────────────────────
    -- Arrived with LibKa0s v1.23.0 and the General page draws its strip from RenderTabbedSchema,
    -- so the degraded path has to answer for all of it. Nothing here can be DRAWN — every maker
    -- in the library refuses without AceGUI and EnsureScroll already answers nil — so the two
    -- builders answer nil and RenderTabbedSchema reports an empty tab list, which is exactly what
    -- the live one does when AceGUI is missing.
    SetChromeHeight = noop,
    TabStrip = function() return nil end,
    PageBanner = function() return nil end,
    RenderTabbedSchema = function() return {} end,

    -- ── the chrome block and the secondary strip (options-ui-§13/§14) ─────────────────────────
    -- Arrived with LibKa0s v1.24.0. This addon calls SubTabStrip (the Filters tab's three id
    -- lists) and never PageHeader — but a stub that omits a member the live table has is how a
    -- degraded install finds a nil where the live one finds a function, so both answer, and both
    -- answer what the live pair answers with no AceGUI: nil, having drawn nothing. The two seams
    -- around them are the strip's measured row pitch and the sub-strip ledger drain ClearScroll
    -- calls; a page with no chrome measures the same pitch every time and has nothing to drain.
    PageHeader          = function() return nil end,
    SubTabStrip         = function() return nil end,
    __releaseSubTabs    = noop,
    __tabArtHeight      = function() return 0 end,
    __resetTabArtHeight = noop,

    -- ── the choice grid and the id-list makers (LibKa0s v1.35.0, OptionsWidgets minor 16) ─────
    -- Render-time makers, like every other maker above: nothing reaches them at file load, so a
    -- no-op keeps this stub load-completing (options-ui-§1). The Filters tab calls IdList; on this
    -- path EnsureScroll answers nil and the live IdList would draw nothing either. ResolveId is pure
    -- in the live library, but its only caller here is the widget that never draws, so it answers
    -- nil too -- the same "nothing resolved" a live call with no client APIs gives for a name.
    -- UnnamedCandidates is pure too, and answers what the live one answers with no client item
    -- loader: an empty list. ID_NAME_HINT is a TABLE on the live instance (the default hints a host
    -- reuses in a tooltip), so the stub carries an empty one rather than a function.
    ChoiceGrid        = noop,
    ResolveId         = noop,
    IdInput           = noop,
    IdList            = noop,
    UnnamedCandidates = function() return {} end,
    ID_NAME_HINT      = {},

    -- SelectTab, new at LibKa0s v1.36.0: reached only from a tab click on an already-rendered
    -- page. This addon does not adopt tab-scoped refresh, so the same inert no-op applies.
    SelectTab = noop,
    -- PositionBlock, new at LibKa0s v1.84.0 (OptionsCompose minor 15): a composer no row here calls.
    -- It answers `rows, hook` on the live table, so the stub answers an empty row list and no hook.
    PositionBlock = function() return {}, nil end,
    -- LabelFont, new at LibKa0s v1.85.0 (OptionsWidgets minor 43): no library, no widget to set it on.
    LabelFont = noop,
    -- NavRail, new at LibKa0s v1.61.0 (OptionsNav minor 1): drawn only by a page render, and no
    -- page here draws a rail, so the same inert no-op applies.
    NavRail = noop,
    -- The Keybindings tab (LibKa0s v1.77.0, OptionsKeybinds minor 2; options-ui-§20). On this path
    -- RenderTabbedSchema answers no tabs and EnsureScroll answers nil, so the entry is inert and
    -- KeybindRows answers nil, which is what the live one answers when it cannot draw.
    -- KEYBINDS_UNCHANGED is a STRING on the live instance (the Defaults tooltip's closing sentence).
    KeybindingsTab = function(spec)
      return { key = (spec and spec.key) or "Keybindings", label = "Keybindings", render = noop }
    end,
    KeybindRows = function() return nil end,
    KEYBINDS_UNCHANGED = "Key bindings are not changed.",
    -- O.StrataTooltip (LibKa0s v1.77.0, OptionsCompose minor 8): pure on the live instance and
    -- answers a string, so the stub answers an empty one; no panel row reads it on this path.
    StrataTooltip = function() return "" end,
    -- O.ResetAllTooltip (LibKa0s v1.77.0, OptionsCompose minor 11): the reset's tooltip for the
    -- General page's header Defaults. Pure on the live instance; the stub answers the tail alone
    -- (the library's suggested stub), and no panel reads it on this path.
    ResetAllTooltip = function(tail) return type(tail) == "string" and tail or "" end,
    -- The Skin tab (LibKa0s v1.78.0, OptionsAppearance minor 1; skinning-§3). Every Options
    -- stub owes both members, adopted or not. On this path RenderTabbedSchema answers no tabs and
    -- EnsureScroll answers nil, so the entry is inert and AppearanceRows answers nil, as the live
    -- one does when it cannot draw.
    -- Labeled "Skin" since OptionsAppearance minor 3 (LibKa0s v1.79.0); the key stays "Appearance".
    AppearanceTab = function()
      return { key = "Appearance", label = "Skin", render = noop }
    end,
    AppearanceRows = function() return nil end,
    -- The first-run skin picker (LibKa0s v1.79.0, OptionsSkinPicker minor 1). Without the library
    -- there is no skin to pick: SkinPicker draws nothing and answers nil (never the live one's
    -- second value, "queued": there is no queue), HideSkinPicker is a no-op.
    SkinPicker = function() return nil end,
    HideSkinPicker = noop,
    -- The reserved `/lh skin` verb's act (LibKa0s v1.82.0, OptionsSkinPicker minor 3, ruling D-16).
    -- Without the library it answers nil, "absent", and NS.RunSkinVerb prints the library-absent line.
    SkinVerb = function() return nil, "absent" end,
    SkinNotice = function() return nil, "unavailable" end,
    -- The notice's combat retry (LibKa0s v1.129.0, OptionsSkinPickerQueue minor 2, LIB-PCS-25):
    -- without the library nothing is asked and nothing is armed.
    SkinNoticeArm = function()
      return { Ask = function() return nil, "unavailable" end, Cancel = noop, Pending = function() return false end }
    end,

    -- ── the schema composers (options-ui-§15/§16/§17) ─────────────────────────────────────────
    -- PURE FUNCTIONS returning arrays of ordinary schema rows: no widget, no AceGUI, no state.
    -- They still answer NOTHING here, and that is the honest shape rather than a shortfall. The
    -- product of a composer is DECLARATION -- rows that only a settings panel and a slash CLI read,
    -- and on this path both of those come from the same absent library. settings/Schema.lua
    -- therefore ships its Master controls block empty on a degraded install; every stored value it
    -- declares still exists, because defaults/Profile.lua is what AceDB merges and modules read
    -- `NS.db.profile.settings` directly (modules/Collector.lua, modules/Browser.lua) rather than
    -- through Schema:Get.
    --
    -- MasterControls returns TWO values -- the rows and the afterGroup hook that draws the closing
    -- button pair -- so the stub does too, or a host unpacking both finds a nil where a function
    -- goes.
    MasterControls = function() return {}, noop end,
    ColorPair      = function() return {} end,
    FontGroup      = function() return {} end,
    BorderGroup    = function() return {} end,
    BarGroup       = function() return {} end,
    -- The Window tab's fade rows (LibKa0s v1.134.0, OptionsAppearance minor 9; options-ui-§24): a
    -- composer like the four above, so it answers no rows here. The four stored values still exist
    -- (defaults/Profile.lua's settings.windowFade), and without the library nothing fades.
    FadeRows       = function() return {} end,

    -- The composers' published constants. Read off the instance by a host that renders one of the
    -- canonical enums itself; this addon reads MASTER_GROUP (settings/Schema.lua) and nothing else,
    -- but a scalar that answers nil on one path and a table on the other is the same trap the
    -- layout scalars below are published to avoid.
    FONT_FLAGS = {}, FONT_FLAGS_SORT = {},
    VISIBILITY_VALUES = {}, VISIBILITY_SORT = {},
    MASTER_GROUP = "Master controls",
    CLASS_COLOR_NOTE =
      "Not read while Use class color is on, except for its opacity, which always applies.",

    -- The strip's pure arithmetic. No call site in this addon reaches any of them —
    -- `grep -rn "Options\.__\(layoutTabs\|tabPlacement\|bannerBand\|tabBand\|scrollTopInset\)" core settings modules`
    -- returns nothing — but they are surface all the same, and a stub that omits a member the
    -- live table has is how a degraded install finds a nil where the live one finds a function.
    -- Each answers the value a page with NO chrome produces rather than nil: zero rows, zero
    -- band, and a scroll inset of the bare gap. `__scrollTopInset` restates CHROME_GAP for the
    -- same reason ROW_VSPACER and BUTTON_PAIR_REL below it do — the scalars are published
    -- precisely so a host measuring its own chrome never reads nil off this table.
    __layoutTabs     = function() return {} end,
    __tabPlacement   = function() return {}, 0 end,
    __bannerBand     = function() return 0 end,
    __tabBand        = function() return 0 end,
    __scrollTopInset = function(ctx) return 8 + ((ctx and ctx.chromeHeight) or 0) end,

    ROW_VSPACER = 8, SECTION_HEADING_H = 26, BUTTON_PAIR_REL = 0.492,
    CHROME_GAP = 8, TAB_H = 37, BANNER_H = 44,
    AceGUI = nil,
  }
  return
end

NS.Options = lib:New({
  parentTitle   = "Ka0s Loot History",
  -- Named rather than anonymous so /framestack attributes the canvas to this addon and two addons
  -- cannot collide on it. The frame was anonymous before this adoption.
  mainPanelName = "LootHistorySettingsPanel",
  -- The FOLDER name (first vararg), not the parentTitle brand: OptionsIdList builds the help-mark
  -- art path from it (LibKa0s#42). The library checks it against the loaded-addon list.
  addonName     = addonName,

  print = function(line) NS.Print(line) end,
  debug = function(tag, fmt, ...) if NS.Debug then NS.Debug(tag, fmt, ...) end end,

  -- The single write seam. A panel click takes exactly the path a slash command does — validate,
  -- write, debug line, onChange — which is the whole reason Schema:Set exists.
  get          = function(path) return NS.Schema:Get(path) end,
  -- Its `true` or `false` is passed on, since a text row's save box reads it as stored or refused
  -- (options-ui-§36, LibKa0s v1.151.0); the reason stays here.
  set          = function(path, v) return (NS.Schema:Set(path, v)) end,
  -- ONE reset policy, shared with the Slash descriptor: Schema:ApplyDefault carries launcher-§3's
  -- one-row veto (keyed by the row path `minimap.shown`; the stored key stays `minimap.hide`), so
  -- a walk through this major cannot un-hide the minimap button either.
  -- Its answer is passed on, unlike the Slash descriptor's: exactly false says the row was left alone, and
  -- a page's Defaults then keeps that row's unsaved text (LibKa0s v1.151.1, Options 45).
  applyDefault = function(row) return (NS.Schema:ApplyDefault(row)) end,

  -- RESET ALL SETTINGS IS A PROFILE RESET (options-ui-§12). Sl:CliResetAll (settings/Slash.lua) --
  -- behind `/lh resetall`, the General page's Defaults button and the Master controls' Reset all
  -- settings -- calls O.RestoreAllDefaults, which restores the session-only rows, then calls this:
  -- AceDB empties the active profile, the defaults merge back, and OnProfileReset reaches the
  -- adopt path (NS.OnProfileEvent, core/LootHistory.lua), which re-applies everything. The loot
  -- history is account-wide and outside the profile.
  resetProfile = function() NS.Schema.ResetProfile() end,
  -- The Profiles sub-page ships (settings/Profiles.lua), so the Reset all settings tooltip names
  -- the equivalence options-ui-§12 asks for: the same thing Profiles -> Reset Profile does.
  profilesPage = true,
  -- The veto, named once in settings/Schema.lua and shared with the library-less `/lh resetall`.
  skipRestoreAll = function(row) return NS.Schema.VetoedFromResetAll(row) end,
  -- The bulk bracket (debug-logging-§10): the session rows the walk restores write through the seam
  -- muted, and a reset that reached the profile is logged ONCE, by the adopt path's [Set] line.
  bulkBegin = function(act, scope) NS.Schema.BulkBegin(act, scope) end,
  -- The outermost close also sends the Toasts page's one owed SETTINGS_CHANGED (SchemaToasts).
  bulkEnd   = function(...) NS.Schema.BulkEnd(...); NS.SchemaToasts.FlushChanged() end,

  -- `pageKey` matches the
  -- row's `page` — the canvas subcategory — and NOT its `group`, which is now the TAB within that
  -- page (options-ui-§13). It matched `group` while every page held exactly one section and the
  -- two were the same string; General spans three tabs now, and matching on group would hand
  -- RenderTabbedSchema one tab's rows and let it conclude the page has one section.
  --
  -- `unit` is the page ctx's filter, and only the Toasts page sets one: its banner's feed
  -- (settings/PanelToasts.lua). A row stamped with another `feed` is left out; a row with none (the
  -- page-wide alert row, every General row) always stays. The page's Defaults asks with no filter
  -- (O.RestoreDefaults), so it reaches all three feeds.
  rowsForPage = function(pageKey, unit)
    local out = {}
    for _, row in ipairs(NS.Schema.Schema) do
      if row.page == pageKey and (unit == nil or row.feed == nil or row.feed == unit) then
        out[#out + 1] = row
      end
    end
    return out
  end,
  allRows = function() return NS.Schema.Schema end,

  -- Backs the library's 50 ms slider and color-picker drag throttles. The return value is unused:
  -- since OptionsWidgets minor 31 the library keeps its own armed flag, so this nil-returning
  -- C_Timer.After wrapper throttles exactly as a handle-returning one would, and C_Timer.NewTimer
  -- would buy nothing (the LK-26 option). No schema row is a color today; the sliders reach it.
  scheduleTimer = function(fn, delay)
    if C_Timer and C_Timer.After then C_Timer.After(delay, fn) end
  end,

  -- For O.LSMValues and the font preload every panel show runs, which the Skin tab's Font and Texture
  -- pickers rely on to draw each row in its own face the first time they open (options-ui-§23).
  getLSM = function() return LibStub and LibStub("LibSharedMedia-3.0", true) end,

  -- library-stack-§4: one LibStub resolution, stashed for every page file to reuse.
  onAceGUI = function(AceGUI) NS.AceGUI = AceGUI end,

  -- The landing page's body — logo, tagline and the slash-command rows. Late-bound through NS.Panel
  -- because that file loads AFTER this one (it takes NS.Options as a file-scope upvalue, so the
  -- order cannot be the other way round). The library routes it through SetRenderer, which is what
  -- gives the main page the same lazy first-show render, combat guard and dirty-re-render every
  -- sub-page has — none of which it had before.
  buildMain = function(ctx)
    if NS.Panel and NS.Panel.BuildMain then NS.Panel.BuildMain(ctx) end
  end,

  -- Deliberately NOT handed the addon's locale table. This addon translates nothing, and the
  -- Options module reads no descriptor `L` at all today — tests/test_libka0s.lua carries the
  -- tripwire that goes red the day it grows one.
})
