-- LibKa0s-Options-1.0 — the Blizzard settings-canvas shell: the panel factory, the lazy Defaults
-- button, and the reset/refresh trio every Ka0s addon's options UI runs on. The page registry it
-- attaches is OptionsRegistry.lua's.
--
-- Thirteen files, one major. This one is the shell; OptionsRegistry.lua the page registry, the
-- category it registers and its combat park; OptionsWidgets.lua is the schema-row -> AceGUI
-- translation and the flow engine; OptionsIds.lua / OptionsIdList.lua the id input and list;
-- OptionsCombat.lua the combat lock's event frame, dispatcher and cover; OptionsTabs.lua the page's
-- chrome (tab strip, banner, header block, secondary strip); OptionsCompose.lua the composers;
-- OptionsScroll.lua the always-shown scrollbar patch and the font preload; OptionsNav.lua the nav
-- rail a page may lead with (minor 25 reads its inset); OptionsDrawer.lua the drawer (minor 29
-- attaches it); OptionsKeybinds.lua the Keybindings tab (minor 30 attaches it); OptionsAppearance.lua the Appearance tab (minor 33 attaches it). They are one major because they are one feature: a host that ended up with a shell
-- from one vendored copy and a flow engine from another would build panels that lay out wrong, and
-- there is no version negotiation that would catch it.
--
-- The basenames are namespaced (OptionsWidgets, not Widgets) because tests/test_versioning.lua
-- searches one shared CHANGELOG.md for "<FileBasename> minor <N>". Two majors owning a file called
-- Widgets.lua would satisfy each other's assertion, silently.
--
-- What the host keeps: which pages exist, what each one draws, and where a value lives. All of
-- that arrives as descriptor callbacks, so the library never learns a path, a page name or a
-- database. Depends on LibStub and LibKa0s-Core-1.0, and on no addon framework — AceGUI-3.0 is
-- resolved through LibStub at panel-build time and its absence is survivable, which is not the
-- same thing as a dependency.

local core = LibStub and LibStub("LibKa0s-Core-1.0", true)
local NEEDS_CORE = 1
if not core or (core.MINOR or 0) < NEEDS_CORE then return end   -- no NewLibrary; module absent

-- Minor 27: each combat-lock refusal writes one Cfg line naming what it refused, through the
-- descriptor's `debug` (gap G3 of the 2026-09-30 debug-gaps run); nothing moves without one.
-- Minor 28: docblock only -- the descriptor's `addonName` is read by OptionsIdList.lua, is the
-- host's FOLDER name, and is checked against the client's loaded addons there (LibKa0s#42).
-- Minor 29: lib:New attaches OptionsDrawer.lua, and RefreshPanel takes a drawer's body ctx back to
-- the page it is drawn on.
-- Minor 30: lib:New attaches OptionsKeybinds.lua, the Keybindings tab (options-ui-§20).
-- Minor 31: a page wears its skin owner's skin (`addonName`, once registered with LibKa0s-Skin-1.0;
-- OptionsScroll.lua's helpers): the header and backdrop at CreatePanel, the thumb at EnsureScroll.
-- Minor 32: lib:New hands the instance to the AceGUI rows' skin (OptionsScroll.lua's
-- `__AttachSkinAce`, LibKa0s-Skin-1.0's SkinAce.lua): every widget made through `O.AceGUI` is
-- painted for a registered owner and given back stock on release. One attach line, no member.
-- Minor 33: lib:New attaches OptionsAppearance.lua, the Appearance tab (skinning-§3). One attach
-- line, no member: the tab's members are that file's.
-- Minor 35 (LibKa0s#59): a reset walk skips a `note` row, and O.ClearScroll keeps the banner's own
-- refresher (OptionsTabs minor 13).
-- Minor 36 (the owner's ruling of 2026-11-01): lib.__PatchLSM30Border retired to a no-op, since
-- Ka0sMedia_* is the only media picker and no row draws LSM30_Border.
-- Minor 37 (the owner's ruling of 2026-11-01): that member deleted, no stub. An addon still on an
-- older copy whose call to it is unguarded raises at load under this copy, until it re-vendors.
-- Minor 34: lib:New attaches OptionsSkinPicker.lua, the first-run skin picker (LibKa0s#64). One
-- attach line, no member: O.SkinPicker and O.HideSkinPicker are that file's.
-- Minor 39 (LibKa0s#123, LK-123): lib:New attaches OptionsIconChooser.lua, the icon chooser row. One
-- attach line, no member: O.IconChooser is that file's.
-- Minor 41 (LG-07, G-37 of Ka0sAddonsCommonTasks docs/2026-12-09-ADDON_POLISH): O.RefuseInCombat, the
-- combat refusal published for a host-owned act the library cannot see (a confirmation's press and
-- its OnAccept, options-ui-§2). The same function as O.__combatRefused, which stays.
-- Minor 42 (PL-LK-X1, X-1 of Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS): O.ClearScroll
-- asks the tabbed page (OptionsTabbed minor 4) first, which takes the body a tab click leaves off the
-- scroll and keeps it, or lets every kept body go when the clear is not a tab click. One line, no member.
-- Still minor 42 (PL-LK-X7, X-7 of the same bundle): a panel's show starts the font preload stepped
-- (OptionsScroll minor 14) instead of loading every face in its frame, and a descriptor's
-- `fontPreload = "idle"` queues it on the idle queue after login. No member.
-- Still minor 42 (PL-LK-X8): a descriptor's `skinPickerWarm = "idle"` queues the skin picker's warm
-- (OptionsSkinPickerQueue minor 4) on the same queue. No member.
-- Minor 43 (LibKa0s#160, IR-LK-160 of Ka0sAddonsCommonTasks docs/2026-12-21-IS_REDESIGN_LK140): a hidden
-- page flagged only inside a view switch (OptionsTabbed minor 5) draws as one on its next show or at
-- combat's end, so its kept bodies survive; a refresh outside any switch still flags it hard. A
-- structural refresh hands the tabbed page the scroll offset it carries (`ctx.__carryOffset`), and
-- O.SelectTab runs as a view switch. No member.
-- Minor 44 (SB-LK, Ka0sAddonsCommonTasks docs/2026-12-31-SAVE_BOXES): O.RestoreDefaults and
-- O.RestoreAllDefaults forget the unsaved text of the boxes they reset (O.DropSaveDrafts,
-- OptionsSaveBox.lua). No member of its own.
-- Minor 45 (SB-LK, the same bundle): a page's Defaults forgets the unsaved text of the rows it wrote alone,
-- for the thing they were showing. A row `applyDefault` answered false for was not written. No member.
local MAJOR, MINOR = "LibKa0s-Options-1.0", 45
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

lib.MAJOR, lib.MINOR = MAJOR, MINOR

-- Which version of each FILE in this major is actually live, so version skew is discoverable at
-- runtime rather than by reading source. See docs/releasing.md.
lib.MODULES = lib.MODULES or {}
lib.MODULES.Options = MINOR

-- ── layout ─────────────────────────────────────────────────────────────────────────────────
--
-- One table for the whole module rather than a split between the shell's metrics and the flow
-- engine's spacing. The two halves are not independent: HEADER_HEIGHT decides where the body
-- starts and ROW_VSPACER decides how it fills, and a page whose header moved without its rows
-- following looks broken in exactly the way nobody files a bug about. OptionsWidgets.lua reads
-- this table rather than keeping its own copy.
--
-- PUBLISHED VS INTERNAL. `lib.LAYOUT` itself is never handed to a host — not as `O.LAYOUT = L`,
-- because one host's mutation of a shared table would retune every other host's panels, which is a
-- worse failure than the copying that publishing fixes. Individual scalars are published on the
-- instance instead, and a key is published on a DEMONSTRATED NEED: a host that has to align a
-- bespoke widget with the library's own header, divider or body has no other way to read the
-- number, and options-ui-§8's MUST NOT against host copies cannot be complied with for a constant
-- the library keeps to itself.
--
-- Every other key carries an `INTERNAL:` line saying why it is not published, and
-- tests/test_options.lua fails if a key is neither published nor annotated. That is the durable
-- half: publishing on repetition rather than on a demonstrated need is anti-pattern #55
-- (library-stack-§7) — under the additive-only rule a wrong shared abstraction is surface the
-- library keeps forever — and an annotation is what keeps "not yet" a visible decision rather than
-- a forgotten one. Each internal key is published the day a host demonstrates it needs it.

lib.LAYOUT = {
  -- Horizontal padding from the panel's edges to its header, divider and body. One value for both
  -- edges so the layout stays symmetric. PUBLISHED as O.PADDING_X: a host aligning its own widget
  -- with the header or the divider has to know this number, and one that could not read it
  -- restated it as its own constant.
  PADDING_X     = 16,
  -- Vertical inset of the title (and the Defaults button beside it) from the top of the panel.
  -- INTERNAL: HEADER_TOP — the header block is drawn entirely by buildHeader; no host in the
  -- collection reads or re-declares it.
  HEADER_TOP    = 20,
  -- Top of the panel to the divider under the title. In lockstep with HEADER_TOP so the
  -- title-to-divider and divider-to-body gaps survive the header block being moved.
  -- INTERNAL: HEADER_HEIGHT — same reason as HEADER_TOP, and it moves with it.
  HEADER_HEIGHT = 54,
  -- Width of the per-page "Defaults" button.
  -- INTERNAL: DEFAULTS_W — the button is created by the library and by nobody else.
  DEFAULTS_W    = 110,

  -- Inter-row spacing inside the two-column flow.
  -- INTERNAL: SECTION_TOP_SPACER — emitted by O.Section, and reached through O.Section's
  -- opts.gapAbove on a hand-drawn page (OptionsWidgets minor 47); a host draws sections through
  -- that function rather than measuring them.
  -- INTERNAL: SECTION_BOTTOM_SPACER — same, and it is pinned equal to LANDING_GAP_HEAD below.
  ROW_VSPACER           = 8,
  SECTION_TOP_SPACER    = 10,
  SECTION_BOTTOM_SPACER = 6,
  SECTION_HEADING_H     = 26,

  -- The landing page's block sizing, promoted from three hosts that each declared these four
  -- verbatim and agreed on every value. They lived host-side only because the BODY did; the body
  -- is O.BuildLandingPage now, so the constants follow it — which is exactly why none of the four
  -- is published: the function that consumes them is the library's.
  --
  -- LANDING_GAP_HEAD is the gap under a landing heading. O.Section already emits exactly that as
  -- SECTION_BOTTOM_SPACER, so BuildLandingPage does not draw a second one — the two values must
  -- stay equal, which tests/test_options.lua pins.
  --
  -- INTERNAL: LANDING_LOGO — consumed by O.BuildLandingPage, which every host now calls.
  -- INTERNAL: LANDING_GAP_LOGO — consumed by O.BuildLandingPage; no host draws that gap itself.
  -- INTERNAL: LANDING_GAP_DESC — consumed by O.BuildLandingPage; no host draws that gap itself.
  -- INTERNAL: LANDING_GAP_HEAD — same, and pinned equal to SECTION_BOTTOM_SPACER.
  LANDING_LOGO          = 300,
  LANDING_GAP_LOGO      = 8,
  LANDING_GAP_DESC      = 12,
  LANDING_GAP_HEAD      = 6,

  -- Relative width of each button in a cell-filling paired-button row (options-ui-§8). A flat
  -- 0.5/0.5 lets AceGUI's Flow layout push the right button's border into the ScrollFrame's clip
  -- rectangle, shaving it; the 0.492 inset clears the clip while staying visually a 50/50 split.
  BUTTON_PAIR_REL       = 0.492,

  -- The gap between the bottom of the pinned chrome band (options-ui-§13/§14) and the top of
  -- the scroll. Equal to the literal 8 EnsureScroll used before the band existed, so a page
  -- that reserves nothing anchors its scroll exactly where it always did. PUBLISHED as
  -- O.CHROME_GAP: a host drawing bespoke chrome of its own has to know where its band ends.
  CHROME_GAP    = 8,
  -- Height of one row of tabs. PUBLISHED as O.TAB_H: a host that measures its own strip -- to
  -- reserve the band before drawing into it -- has no other way to read the number.
  --
  -- Taller than the art it carries, on purpose. The bottom of a tab is a FOOT that overlaps the
  -- content panel's top edge, which is what makes the selected tab merge into the page instead of
  -- floating above it; the label is therefore anchored to the tab's bottom rather than centered.
  -- OPie's number, from the reference implementation named in OptionsWidgets.lua's art section.
  TAB_H         = 37,
  -- Floor and fallback for the page banner's height. PUBLISHED as O.BANNER_H, same reason as
  -- TAB_H. PageBanner measures the dropdown's own frame and uses that when it is a taller
  -- number than this; this is what a headless harness (GetHeight answers 0) and any real
  -- measurement below the floor fall back to. Roughly an AceGUI Dropdown WITH a label, whose
  -- label renders above the control and pushes the whole widget past a bare control's height.
  BANNER_H      = 44,
  -- INTERNAL: TAB_PAD_X — horizontal padding inside one tab, consumed by O.TabStrip when it
  -- sizes a button around its measured label; no host draws a tab itself. 20 a side is OPie's
  -- `GetStringWidth() + 40`, and it is the number that stops a label sitting on the atlas's end
  -- cap. It has been too small twice: at 12 the text sat on the cap outright, at 18 it cleared it
  -- but left the tabs looking cramped next to every other tab strip in the client.
  TAB_PAD_X     = 20,
  -- INTERNAL: TAB_GAP — horizontal gap between two tabs on one row, consumed by O.TabStrip and
  -- by O.__layoutTabs; a host that needed it would be laying out its own strip.
  TAB_GAP       = 4,
  -- INTERNAL: TAB_MIN_W — floor width of one tab, and the width every tab takes when the label
  -- cannot be measured (a headless harness, a font not yet loaded); never read by a host.
  TAB_MIN_W     = 60,

  -- The gap below the banner, the hairline rule under it, and the gap below THAT before the tab
  -- strip begins (options-ui-§14). Three numbers rather than one, because the rule wants to sit
  -- clear of the banner's own art on one side and the first tab's border on the other.
  -- INTERNAL: CHROME_DIVIDER_GAP_TOP — consumed by O.PageBanner alone, which draws the rule
  -- immediately under its own measured height; no host draws a banner divider itself.
  -- INTERNAL: CHROME_DIVIDER_H — same reason, and it is also the rule TEXTURE's height, not
  -- just a spacing number.
  -- INTERNAL: CHROME_DIVIDER_GAP_BOTTOM — same reason as CHROME_DIVIDER_GAP_TOP.
  CHROME_DIVIDER_GAP_TOP    = 6,
  CHROME_DIVIDER_H          = 1,
  CHROME_DIVIDER_GAP_BOTTOM = 6,
  -- The scroll's bottom inset within the body.
  -- INTERNAL: CONTENT_BOTTOM — anchorScroll is the only consumer; no host anchors its own scroll.
  CONTENT_BOTTOM = 8,

  -- The content box's own insets within the body (options-ui-§13), and they are deliberately
  -- SMALLER than the content column's. The box has to sit OUTSIDE everything it contains: the
  -- page's widgets start at CONTENT_LEFT, and AceGUI's always-shown scrollbar sits outboard of
  -- CONTENT_RIGHT, so a box drawn on the content column's own edges is a box the scrollbar is
  -- painted on top of and the left-hand labels butt against. That is what shipped at 12.11.3.
  --
  -- The tab strip stays on the content column, which puts the leftmost tab a few pixels inside
  -- the box's left edge -- OPie's arrangement, and the reason its tabs read as sitting ON the
  -- panel rather than as being the panel's top row.
  -- INTERNAL: PANEL_LEFT — drawContentPanel in OptionsWidgets.lua is the only consumer; no host
  -- draws its own content box.
  -- INTERNAL: PANEL_RIGHT — same reason as PANEL_LEFT.
  -- INTERNAL: PANEL_BOTTOM — same reason as PANEL_LEFT.
  PANEL_LEFT    = 4,
  PANEL_RIGHT   = 4,
  PANEL_BOTTOM  = 2,
}

local L = lib.LAYOUT

-- The chrome band's and the scroll's shared horizontal insets, so the banner and the tab strip
-- span exactly the content column beneath them rather than a wider guess restated at
-- CreatePanel's chrome anchor AND at anchorScroll. CONTENT_RIGHT is wider than PADDING_X because
-- anchorScroll's right inset leaves room for AceGUI's always-shown scrollbar (which AceGUI nudges
-- 20px right of the scrollframe when visible); CONTENT_LEFT is narrower than PADDING_X for the
-- same reason __scrollTopInset exists -- one seam, computed once here and read at both anchor
-- sites, so the two cannot drift the way they had.
-- INTERNAL: CONTENT_LEFT — no host draws its own chrome or scroll; both consumers (CreatePanel's
-- chrome anchor and anchorScroll) are in this file.
-- INTERNAL: CONTENT_RIGHT — same reason as CONTENT_LEFT.
L.CONTENT_LEFT  = L.PADDING_X - 4
L.CONTENT_RIGHT = L.PADDING_X + 12

-- ── strings ────────────────────────────────────────────────────────────────────────────────

lib.STRINGS = {
  DEFAULTS_LABEL = "Defaults",
  NO_ACEGUI      = "AceGUI-3.0 not available; settings panel unavailable.",
  -- Gray, because a refusal is not an error the user caused. The em dash is a byte escape: a
  -- literal would depend on the file's encoding surviving every editor between here and a client.
  COMBAT_REFUSED = "|cffaaaaaacannot open settings during combat \226\128\148 Blizzard's " ..
                   "category-switch is protected|r",
  -- The combat lock (minor 22, options-ui-§2). COMBAT_LOCKED is the line the cover over a page
  -- shown in combat draws, centered and gray; the words are the standard's. COMBAT_LOCKED_NOTICE
  -- is the chat line, printed at most once per combat per host, the first time a locked page is
  -- shown or refuses a write.
  COMBAT_LOCKED  = "Settings are locked during combat.",
  COMBAT_LOCKED_NOTICE = "|cffaaaaaasettings are locked during combat \226\128\148 changes are " ..
                         "refused until it ends|r",
  BUTTON_FAILED  = "button onClick failed: %s",
  HEADER_FAILED  = "page header failed to build: %s",
  PAGE_FAILED    = "settings page '%s' failed to build: %s",
  RENDER_FAILED  = "settings page '%s' failed to render: %s",
  ROW_FAILED     = "settings row '%s' failed to render: %s",
  -- Every row on every page carries a `group` (options-ui-§13). A page whose rows do not cannot
  -- draw a strip, and that is an authoring defect (anti-patterns #69) rather than a shape the
  -- library absorbs -- but it is REPORTED and the page still renders, because a blank page under
  -- an empty strip is a worse failure than a strip-less one.
  NO_GROUPS      = "settings page '%s' has no grouped rows; rendering untabbed",
  -- A `string` row with neither `values` nor `dialogControl` reaches the dropdown maker and opens
  -- on nothing. The opt-in stays (see makeEditBox's note on why free text is not inferred); this
  -- line is what makes forgetting it visible the first time the page is opened, instead of
  -- shipping as a control that does nothing.
  EMPTY_DROPDOWN = "settings row '%s' is a string with no values and no dialogControl; it renders "
                   .. "as an empty dropdown",
  -- The button half of the same bargain. OptionsCompose builds the master group's two resets
  -- unconditionally, so a host spec that never supplied `onResetAll` or `onResetPosition` ships
  -- a button that looks live, absorbs the click and does nothing. REPORTED at build time and
  -- drawn anyway, for the reason EMPTY_DROPDOWN is: the missing handler is the author's bug and
  -- naming it is how it gets fixed, whereas quietly dropping the button leaves a lopsided pair
  -- that reads as a deliberate layout. Never an error -- options-ui-§12's reset is a
  -- convenience, and taking the whole page down over it would be the worse trade.
  DEAD_BUTTON    = "settings button '%s' has no onClick handler; it renders but does nothing",
  -- The only option a media dropdown can offer when the media library is absent or has nothing
  -- registered yet. A literal rather than a locale key: it is also the STORED value, so a
  -- translated one would be written into the host's SavedVariables.
  LSM_NONE       = "None",
  -- The sub-page breadcrumb separator. An inline atlas escape rather than a font glyph, so it
  -- renders identically regardless of the FontString's font or any locale fallback.
  BREADCRUMB_SEP = " |A:common-icon-forwardarrow:16:16|a ",
  -- The "Reset all settings" button's tooltip (OptionsCompose.lua's MasterControls), in the three
  -- wordings its act can have. Chosen from the descriptor rather than written by the host, so the
  -- composer stays the only writer of the reset's text (options-ui-§15). RESET_ALL_TIP is the
  -- wording every host had through minor 17, and a host that supplies no `resetProfile` keeps it:
  -- there the reset really is a walk of every setting. With `resetProfile` the act is a PROFILE
  -- reset (options-ui-§12) and the tooltip says so, and says which profiles it leaves alone; with
  -- `profilesPage` as well it names the equivalence §12 asks for. The em dash is a byte escape,
  -- for the reason COMBAT_REFUSED's is; the arrow is plain ASCII `->` (localization-§5: the owner's
  -- font draws U+2192 as an empty box, and `->` reads the same without the risk).
  RESET_ALL_TIP               = "Restore every setting in this addon to its default.",
  RESET_ALL_TIP_PROFILE       = "Reset the current profile to its defaults. Your other profiles " ..
                                "are not affected.",
  RESET_ALL_TIP_PROFILES_PAGE = "Reset the current profile to its defaults \226\128\148 the same " ..
                                "thing Profiles -> Reset Profile does. Your other " ..
                                "profiles are not affected.",
}

-- ── the AceGUI widget registry ─────────────────────────────────────────────────────────────
--
-- AceGUI's widget registry is PROCESS-GLOBAL. `AceGUI:RegisterWidgetType(name, ctor, version)`
-- writes into one table shared by every addon loaded in the client, Ka0s or not, and the highest
-- version registered for a name wins for the rest of the session. So a re-registration is never
-- one addon's private business: it restyles that widget for everything in the process, including
-- addons that never heard of this collection.
--
-- That is why library-stack-§9 puts a re-registration of a type the addon did not itself define
-- HERE, in the library, published as a member of the major that declares the widget. The library
-- re-registers no such type today: its media pickers are types of its own (OptionsMedia.lua).
-- Registering a NEW name an addon defines for itself is untouched by that rule and stays
-- library-stack-§5's business.

-- ── the combat lock (minor 22) ─────────────────────────────────────────────────────────────
--
-- options-ui-§2 as of the Ka0s WoW Addon Standard v2.60.0, and anti-pattern #88. Gating
-- O.OpenOptionsPanel does not keep a page from being shown in combat: Blizzard's AddOns sidebar
-- reaches a page's OnShow from inside its own DisplayCategory -> DisplayLayout -> Show. Through
-- minor 21 that OnShow CLOSED the settings window, running Blizzard's close-and-commit path from
-- addon code, tainted (SaveBindings blocked, then ToggleGameMenu re-entering until C stack
-- overflow), and a page left open in combat still took writes. Now nothing touches SettingsPanel,
-- HideUIPanel, ToggleGameMenu or Settings.OpenToCategory in combat: a page shown in combat, or open
-- when it starts, is COVERED, every write through the options surface is refused, and
-- PLAYER_REGEN_ENABLED draws the page on screen from current state. Nothing is re-opened.
--
-- LIBRARY-LEVEL, because every vendored copy in the session is handed the same `lib`. Each
-- instance registers one `hook(locked)` in a weak-keyed set and holds it itself (`O.__combatHook`);
-- the signature is part of the upgrade contract, since a later minor calls hooks an older one
-- registered. The one event frame, its dispatcher and the cover's geometry are OptionsCombat.lua's
-- (the cover is page chrome; OptionsTabs.lua carried them until its minor 6).

lib.__combatHooks = lib.__combatHooks or setmetatable({}, { __mode = "k" })
lib.__combatLocked = lib.__combatLocked and true or false

--- The one predicate every refusal asks: PLAYER_REGEN_DISABLED's flag, or the client's lockdown --
--- the second covers a page shown after a /reload in combat, when no REGEN_DISABLED fired.
function lib.__IsCombatLocked()
  if lib.__combatLocked then return true end
  return (InCombatLockdown ~= nil and InCombatLockdown()) and true or false
end

-- The dispatcher, lib.__OnCombatEvent, is OptionsCombat.lua's (OptionsTabs.lua's from minor 23
-- until OptionsTabs minor 6), beside the page-scoped registration it depends on.

-- ── the registration park (minor 24) ────────────────────────────────────────────────────────
--
-- Parking a combat-time CreateOptionsPanel for the end of combat -- lib.__parkedPanels,
-- lib.__OnParkEvent, lib.__parkRegistration and the private lib.__parkFrame -- is
-- OptionsRegistry.lua's from Options minor 26, beside CreateOptionsPanel, its one caller.

-- ── the instance ───────────────────────────────────────────────────────────────────────────

--- Build one host's options surface.
---
--- Descriptor (`d`):
---   parentTitle     string     brand shown on the main page and in every sub-page breadcrumb.
---   mainPanelName   string     frame name for the main canvas, so /framestack attributes it.
---   addonName       string     RECOMMENDED for every host, read by OptionsIdList.lua. The host's
---                              own addon FOLDER name, passed as its first vararg
---                              (`local addonName, NS = ...`) -- the same field
---                              LibKa0s-DebugLog-1.0 takes and for the same reason: `Media.Icon`
---                              builds an absolute `Interface\AddOns\<addon>\...` path, and a
---                              VENDORED copy cannot know which addon folder it sits in (Media.lua's
---                              WHY THIS TAKES AN ADDON NAME). Supply it and the library draws the
---                              collection's own art where it has some -- today, O.IdList's
---                              per-entry help mark. The name is checked against the client's
---                              loaded addons (OptionsIdList minor 3), so a wrong one draws the
---                              Blizzard glyph and writes one Cfg line through `debug` rather than
---                              a path to nothing. Omit it, or ship no Media major, and those
---                              controls fall back to the Blizzard texture. NOT the MasterControls
---                              compose spec's `addonName`, which is a DISPLAY label ("Aura
---                              Master"): same field name, a different question. Since minor
---                              31 it is also the pages' SKIN OWNER: once that addon called
---                              LibKa0s-Skin-1.0's RegisterOwner, every page wears its skin.
---   print(line)                where a user-facing line goes. Pass the host's tagged printer.
---   get(path)                  read a stored value.
---   set(path, value)           write one. Route it through the host's single write seam, so a
---                              panel change takes the same path a slash command does.
---   applyDefault(row)          reset one row. Same reasoning. Answer exactly false for a row it left
---                              alone (minor 45): a page's Defaults then keeps that row's unsaved text.
---   rowsForPage(pageKey, filter)  the rows of one page, in render order.
---   allRows()                  every row, for RestoreAllDefaults.
---   resetProfile()             optional, and the one a host on AceDB wants. Supply it and a global
---                              reset becomes what the house standard calls for (options-ui-§12):
---                              the session-only rows are swept row by row, then THIS is called to
---                              reset the active profile, then every panel refreshes. Pass
---                              `function() NS.db:ResetProfile() end` and stop restating the policy.
---                              With it supplied, the library skips every row that is not
---                              `sessionOnly` on its own — a profile reset covers them, and writing
---                              each one's default first would refresh the panel once per row for
---                              values about to be discarded whole. Since minor 18 it also picks
---                              the wording of O.MasterControls' "Reset all settings" tooltip: the
---                              current profile, and that other profiles are not affected.
---   profilesPage               optional, minor 18 (compose minor 5). `true` when the host ships an
---                              AceDBOptions Profiles sub-page (options-ui-§3). Read by
---                              O.MasterControls alone, and only with `resetProfile` supplied: the
---                              "Reset all settings" tooltip then names the equivalence
---                              options-ui-§12 asks for — the same thing Profiles → Reset Profile
---                              does. The library cannot see which pages a host registers, so the
---                              host says so here. Ignored without `resetProfile`, and changes
---                              nothing but that tooltip.
---   skipRestoreAll(row)        optional. Return true to exclude a row from a global reset. With
---                              `resetProfile` supplied this is only needed for a row that is
---                              sessionOnly AND must still be left alone; the profiles-page veto
---                              the field was invented for is implied, because an AceDBOptions row
---                              is not sessionOnly. Without it, the host owns the whole policy.
---   afterRestoreAll()          optional. Runs after the rows are reset and after `resetProfile`,
---                              and BEFORE the panels are refreshed, for state that is in neither
---                              the schema nor the profile. Ordering matters: a refresh first would
---                              paint the pre-hook values. A dragged frame's position is NOT an
---                              example — a position lives in the profile and comes back with it.
---   bulkBegin(act, scope)      optional, minor 16. Called before RestoreDefaults writes its first
---                              row (act "reset", scope the pageKey) and before RestoreAllDefaults
---                              starts (act "reset", scope "all"). Mute the host seam's per-row
---                              `[Set]` line here: debug-logging-§10 makes a bulk reset ONE line.
---   bulkEnd(act, scope, count, err, info)  optional, minor 16. Called once when the act ends —
---                              ALWAYS, when the bracket was begun, even if a row, the profile reset
---                              or the after-hook raised. `count` is the rows the walk called
---                              applyDefault for and that returned, INCLUDING rows already at their
---                              default — so it is NOT debug-logging-§10's N; `err` is the raised
---                              value, re-raised after this returns; `info.profileReset` is true
---                              when RestoreAllDefaults called `resetProfile` and it returned.
---                              Unmute here, then: with profileReset true emit NOTHING — the host's
---                              profile-event handler logs a profile reset once
---                              (debug-logging-§10) — otherwise emit `[Set] reset <scope>: N rows`,
---                              with N the host's OWN tally of writes that changed a stored value,
---                              never `count`. A host that supplies neither field gets minor 15's
---                              walk exactly, with no pcall.
---   scheduleTimer(fn, delay)   optional. Backs the color picker's 50 ms drag throttle and the
---                              slider's live commit. A descriptor field rather than an AceTimer
---                              embed, because embedding would be this library's second
---                              dependency-budget breach. Its return value is unused: the library
---                              keeps its own armed flag (OptionsWidgets minor 31), so a
---                              C_Timer.After wrapper that answers nil is throttled like any other.
---   getLSM()                   optional. Returns LibSharedMedia-3.0, for LSMValues and, since
---                              minor 17, for the font preload (see lib.__PreloadFonts): since
---                              minor 42 a panel's show starts it stepped, a few faces a frame,
---                              rather than loading every face in the show's frame.
---   fontPreload                optional (minor 42). "idle": queue the font preload on
---                              LibKa0s-Stepper-1.0's idle queue, a few seconds after login, once a
---                              session for every host, so it is done before a page is opened.
---                              Anything else: the first show starts it.
---   skinPickerWarm             optional (minor 42, PL-LK-X8). "idle": queue the skin picker's warm
---                              (every skin's body face loaded a step at a time) on the same idle
---                              queue, once a session for every host; a picker shown before then
---                              starts it. Anything else, with no host opted in: the picker's show
---                              loads the faces itself (OptionsSkinPickerQueue.lua, THE FIRST OPEN).
---   validate()                 optional. Runs once, before the page builders.
---   onAceGUI(AceGUI)           optional. Handed the resolved AceGUI so the host can stash it
---                              (library-stack-§4) for its own page files.
---   buildMain(ctx)             optional. Draws the main page's body on its first OnShow. A host
---                              that wants the shared landing page writes
---                              `buildMain = function(ctx) O.BuildLandingPage(ctx, spec) end`
---                              itself — the shell reads no other field and installs no renderer of
---                              its own, so what draws the main page is answerable from the host's
---                              own source.
---   colorDecode(stored)        optional. -> r, g, b, a. Defaults to the {r=,g=,b=,a=} shape.
---   colorEncode(r, g, b, a)    optional. -> stored. Defaults to the same.
---   debug(tag, fmt, ...)       optional. Developer log line.
function lib.New(_, d)
  -- The one field validated here, deliberately and alone. The rest of the descriptor surfaces a
  -- page-build away with a stack that names the missing callback, whereas a nil mainPanelName just
  -- yields CreateFrame("Frame", nil): an anonymous canvas that /framestack cannot attribute to the
  -- host and that two addons can collide on, with no error and nothing visible in game. Silence is
  -- what makes it worth a raise; the README documents the rest of the gap as intentional.
  d = type(d) == "table" and d or {}
  if type(d.mainPanelName) ~= "string" then
    error(MAJOR .. ":New requires descriptor.mainPanelName (a string)", 2)
  end

  local O = {}
  -- Defaulted to the chat frame, like Core, DebugLog and Slash, because the two lines that reach
  -- this sink — the combat refusal (options-ui-§2) and the missing-AceGUI notice — are the whole
  -- explanation for a panel that will not open, and discarding them leaves nothing to grep for.
  -- The library cannot supply the host's cyan tag (that is the host's PREFIX, not ours), so the
  -- descriptor's `print` stays the intended path: this fallback exists to make the line VISIBLE,
  -- not to make it tagged.
  local print = type(d.print) == "function" and d.print or function(line)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(line) end
  end

  -- THE instance sink, published so the other halves of this major stop building their own.
  -- OptionsWidgets.lua ran `local print = d.print or function() end`: no type guard, so a
  -- descriptor carrying a `print` that is not a function raised at the report instead of at the
  -- defect, and no chat-frame fallback, so a host that supplies no printer had NO_GROUPS,
  -- EMPTY_DROPDOWN, DEAD_BUTTON and BUTTON_FAILED discarded — the four lines whose entire job is
  -- to name an authoring defect out loud. Two sinks built from one descriptor is one sink too
  -- many, and this is the one.
  --
  -- `__`-prefixed because it is internal rather than surface: a degradation stub does not mirror
  -- it (`Kit.assertSurfaceParity` skips this prefix), and a host that wants to print has its own
  -- printer already — this is the library talking to itself across a file boundary.
  O.__print = print

  -- Every ctx CreatePanel hands out. Per INSTANCE, never per library: a lib-level registry would
  -- have one addon's Defaults button run another addon's refreshers.
  local renderedPanels = {}

  -- Resolved once and re-read at CreateOptionsPanel time. Held on the instance rather than in an
  -- upvalue because the widget makers and the host's own page files both need it, and a second
  -- LibStub call per builder is exactly what library-stack-§4 exists to stop.
  O.AceGUI = LibStub and LibStub("AceGUI-3.0", true) or nil

  -- Individual scalars, deliberately not `O.LAYOUT = L`: the lib-level table is shared by every
  -- instance, so handing it out lets one host's mutation retune every other host's panels. Which
  -- keys belong here and why is at the lib.LAYOUT declaration above.
  O.PADDING_X         = L.PADDING_X
  O.ROW_VSPACER       = L.ROW_VSPACER
  O.SECTION_HEADING_H = L.SECTION_HEADING_H
  O.BUTTON_PAIR_REL   = L.BUTTON_PAIR_REL
  O.CHROME_GAP        = L.CHROME_GAP
  O.TAB_H             = L.TAB_H
  O.BANNER_H          = L.BANNER_H

  -- ── the font preload's trigger (minor 17) ────────────────────────────────────────────────

  --- The body of preloadFonts, kept apart so a show allocates no closure. Before the idle pass
  --- finished, the show starts the stepped preload and loads nothing itself (lib.__KickFontPreload,
  --- PL-LK-X7); after it, or where nothing can step, the one-go walk, which loads only what is new.
  local function runPreload()
    if type(d.getLSM) ~= "function" then return end
    local kick = lib.__KickFontPreload
    if type(kick) == "function" and kick(d.getLSM) then return end
    local preload = lib.__PreloadFonts
    if type(preload) ~= "function" then return end
    preload(d.getLSM())
  end

  --- Have every LSM face loaded by a panel's show (OptionsScroll.lua; absent in a partial copy,
  --- which is no preload). pcall'd whole:
  --- a raising getLSM, a missing CreateFrame or a face the client refuses must never cost the page,
  --- and none of them is the page's fault, so nothing is reported either.
  local function preloadFonts()
    pcall(runPreload)
  end

  -- The idle slot (PL-LK-X7): a host with a getLSM and `fontPreload = "idle"` queues the preload on
  -- LibKa0s-Stepper-1.0's idle queue, a few seconds after login and once a session for every host,
  -- so the faces are loaded before any settings page is opened. Nothing loads here. Opt-in, because
  -- the idle timer and the preload frame are the library's and a host suite that fires
  -- PLAYER_ENTERING_WORLD and counts armed timers or shown frames sees them (MultiMeters',
  -- OutfitterReborn's): a host adopts it with its suite. Without it the first show starts the
  -- stepped preload, which is what keeps every settings frame free of it either way.
  if d.fontPreload == "idle" and type(d.getLSM) == "function"
    and type(lib.__QueueFontPreload) == "function" then
    pcall(lib.__QueueFontPreload, d.getLSM)
  end
  -- The same slot for the skin picker's warm (PL-LK-X8), opt-in for the same reason.
  if d.skinPickerWarm == "idle" and type(lib.__QueuePickerWarm) == "function" then pcall(lib.__QueuePickerWarm) end

  -- ── the combat lock's instance half (minor 22) ───────────────────────────────────────────

  -- Reset at each edge of combat, so a host prints at most one notice per combat.
  local combatNoticed = false
  -- The refusal lines this combat has written, keyed by their text: each is written once per
  -- combat, so a drag's throttled commits (a color, a live slider) are one line, not one a tick
  -- (debug-logging-§9). Re-armed at each edge of combat, with combatNoticed.
  local refusalLogged = {}

  --- The refusal every write seam asks, here and in the files that attach to it: true, having
  --- printed the gray notice if this combat has not had it yet, when locked; false otherwise.
  --- `__`-prefixed: the library talking to itself across a file boundary, as `O.__print` is.
  --- `kind` and up to two subjects (minor 27) name the refused act: a refusal writes one `Cfg`
  --- line through the descriptor's `debug`, "<kind> <subject>[/<subject2>] refused (in combat)",
  --- once per combat for each such text. The parts are joined only here, under the lock and with
  --- a `debug` to write to, so an unlocked call builds nothing (debug-logging-§4). No `debug`, no line.
  function O.__combatRefused(kind, ...)
    if not lib.__IsCombatLocked() then return false end
    if type(d.debug) == "function" then
      local n, subject, subject2 = select("#", ...), ...
      local what = tostring(kind or "change")
      if n >= 1 then what = what .. " " .. tostring(subject) end
      if n >= 2 then what = what .. "/" .. tostring(subject2) end
      if not refusalLogged[what] then
        refusalLogged[what] = true
        d.debug("Cfg", what .. " refused (in combat)")
      end
    end
    if not combatNoticed then
      combatNoticed = true
      print(lib.STRINGS.COMBAT_LOCKED_NOTICE)
    end
    return true
  end

  --- The same refusal, PUBLISHED (minor 41) for an act the host owns and the library cannot see: a
  --- StaticPopup a settings-page control opens sits at DIALOG above the page's cover and can be
  --- accepted mid-pull, past the write seam. The host asks on the press, before StaticPopup_Show, and
  --- again at the top of OnAccept, and a true answer returns having written nothing:
  ---   if O.RefuseInCombat("defaults", "macros") then return end
  --- One gray notice per combat and one `Cfg` line per refused text, as the library's own refusals.
  --- An alias, not a wrapper, so `O.__combatRefused` and every probe of it stay as they are.
  O.RefuseInCombat = O.__combatRefused

  --- Put the cover up over one page. Raised above everything the page draws only while the page is
  --- on screen: a hidden page raises its own on the show that reaches coverOnShow below.
  local function coverPage(ctx, raise)
    local cover = ctx.__combatCover
    if not cover then return end
    if raise and cover.SetFrameLevel and lib.__coverLevel then
      cover:SetFrameLevel(lib.__coverLevel(ctx.panel, cover))
    end
    cover:Show()
  end

  local function uncoverPage(ctx)
    if ctx.__combatCover then ctx.__combatCover:Hide() end
  end

  --- A page's OnShow, asked first: locked, the page is covered and marked owed a render, the
  --- notice is printed once, and the caller draws nothing. Unlocked, a cover left up is taken down.
  --- @return boolean  true when the show was locked
  local function coverOnShow(ctx)
    -- A shown page is what the library watches combat for (minor 23): registered from here, let
    -- go of when the last page hides (OptionsCombat.lua's lib.__pageShown / __pageHidden).
    if lib.__pageShown then lib.__pageShown(ctx) end
    if not lib.__IsCombatLocked() then
      uncoverPage(ctx)
      return false
    end
    coverPage(ctx, true)
    if not ctx._rendered then ctx._dirty = true end
    O.__combatRefused("show", ctx.pageKey or ctx.panel.name or "?")
    return true
  end

  -- ── panel factory ────────────────────────────────────────────────────────────────────────

  local function buildHeader(panel, title, opts)
    -- Sub-pages render with a "<Brand> > <Page>" breadcrumb. The main page opts out via
    -- opts.isMain, or it would read "<Brand> > <Brand>". The Blizzard left-tree label is driven by
    -- panel.name below and stays unprefixed, so the tree indents under the parent without visual
    -- repetition.
    local displayTitle = title
    if not opts.isMain then
      displayTitle = (d.parentTitle or "") .. lib.STRINGS.BREADCRUMB_SEP .. title
    end

    local titleFS = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    titleFS:SetPoint("TOPLEFT", panel, "TOPLEFT", L.PADDING_X, -L.HEADER_TOP)
    titleFS:SetText(displayTitle)
    -- Recorded as a plain field as well, and not only for the harness: a headless mock's
    -- CreateFontString cannot be read back, so without this the rendered breadcrumb is
    -- unassertable and a regression in it ships green. Same seam DebugLog's title uses.
    panel.titleText = displayTitle

    local divider = panel:CreateTexture(nil, "ARTWORK")
    divider:SetAtlas("Options_HorizontalDivider", true)
    divider:SetPoint("TOPLEFT",  panel, "TOPLEFT",   L.PADDING_X, -L.HEADER_HEIGHT)
    divider:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -L.PADDING_X, -L.HEADER_HEIGHT)
    -- Tint to the title's own font color rather than a hardcoded gold, so a future theme retune
    -- carries the divider with it.
    divider:SetVertexColor(titleFS:GetTextColor())

    -- The Defaults button is DECLARED here and never created; EnsureDefaultsButton builds it on
    -- the panel's first OnShow. Read that function's comment before "simplifying" this.
    panel.wantsDefaultsButton = opts.defaultsButton and true or false
    panel.defaultsTooltip     = opts.defaultsTooltip

    return titleFS, divider
  end

  --- A canvas Frame compatible with RegisterCanvasLayoutSubcategory, with the unified header
  --- stamped on top. Returns the `ctx` the caller threads through every render call.
  function O.CreatePanel(name, title, opts)
    opts = opts or {}

    local panel = CreateFrame("Frame", name)
    panel.name = title
    panel:Hide()

    -- The Blizzard canvas contract. The Settings window calls all three on a frame handed to
    -- RegisterCanvasLayout(Sub)category: OnCommit when the user applies, OnDefault from the
    -- window's own FOOTER defaults control, OnRefresh on re-show. This library declared none of
    -- them until minor 5, so every host on it shipped a canvas whose footer Defaults control did
    -- nothing — and three did, without noticing, because the header Defaults button this library
    -- DOES build kept working and looks equivalent to the user.
    --
    -- OnCommit and OnRefresh are inert BY DESIGN rather than by omission. A host's writes land
    -- immediately through its own single write seam (options-ui-§1), so there is no staged state
    -- to apply; and SetRenderer already owns re-show, so a second refresh path would race the
    -- renderer it duplicates.
    panel.OnCommit  = function() end
    panel.OnRefresh = function() end

    -- A FORWARDER, not `panel.OnDefault = panel.defaultsOnClick`, and the ordering is the whole
    -- reason: every host parks its click handler on the panel AFTER this function returns, because
    -- the Defaults button does not exist yet (EnsureDefaultsButton builds it on first OnShow). An
    -- assignment here would capture nil forever while looking perfectly correct.
    --
    -- Resolving through the panel at call time also keeps the footer control and the header button
    -- ONE implementation — which is what matters — rather than two that can drift. A page with no
    -- defaults action (a landing page) gets a callable no-op, which is the point: the footer
    -- control is not per-page and can be clicked while such a page is open.
    panel.OnDefault = function()
      -- Refused in combat (minor 22, options-ui-§2): the footer control is the page's Defaults.
      if O.__combatRefused("defaults", title) then return end
      if panel.defaultsOnClick then panel.defaultsOnClick() end
    end

    local titleFS, divider = buildHeader(panel, title, opts)
    panel.title   = titleFS
    panel.divider = divider
    if O.__skinPage then O.__skinPage(panel) end   -- the owner's skin (minor 31), none without one

    local body = CreateFrame("Frame", nil, panel)
    body:SetPoint("TOPLEFT",     panel, "TOPLEFT",     0, -(L.HEADER_HEIGHT + 8))
    body:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
    panel.body = body

    -- The chrome slot (options-ui-§13, §14): pinned page furniture between the header and the
    -- scroll. A frame rather than a bare number because a banner and a strip need something to
    -- parent to that a page-wide release can empty; the NUMBER is what moves the scroll, and it
    -- starts at zero so a page that reserves nothing is byte-identical to one built before the
    -- slot existed.
    local chrome = CreateFrame("Frame", nil, body)
    chrome:SetPoint("TOPLEFT",  body, "TOPLEFT",   L.CONTENT_LEFT, 0)
    chrome:SetPoint("TOPRIGHT", body, "TOPRIGHT", -L.CONTENT_RIGHT, 0)
    panel.chrome = chrome

    local ctx = {
      panel        = panel,
      body         = body,
      scroll       = nil,          -- lazy AceGUI ScrollFrame
      refreshers   = {},
      lastGroup    = nil,
      lastSubgroup = nil,
      pageKey      = opts.pageKey,
      chrome       = chrome,
      chromeHeight = 0,
    }
    renderedPanels[#renderedPanels + 1] = ctx

    -- The combat cover (minor 22), built now, out of combat, and hidden until a combat edge or a
    -- show in combat puts it up. OptionsCombat.lua builds it: it is page chrome.
    if O.__buildCover then ctx.__combatCover = O.__buildCover(panel) end

    -- The show hook for a page with NO renderer. A ctx that never goes through SetRenderer is still
    -- a supported shape — the refresh tiers below keep a migration seam for it — and RenderRows /
    -- RenderField are public, so such a page CAN hold a font picker row the library never sees
    -- drawn. This is the one call every page passes through, so the hook goes here. It covers the
    -- main page without a `buildMain` too. In combat it covers the page (minor 22) and skips the
    -- font preload, as SetRenderer's own OnShow does; otherwise it runs the preload (minor 17).
    --
    -- SetRenderer's SetScript replaces this hook, in the kit as in the client, which is why its own
    -- OnShow makes both calls itself. A host that SetScripts its own OnShow onto a renderer-less
    -- page replaces the hook as well; no consumer does.
    panel:HookScript("OnShow", function()
      if coverOnShow(ctx) then return end
      preloadFonts()
    end)
    -- Off screen (minor 23): the cover comes down with the page -- a cover left up under a hidden
    -- page is a frame "on screen" to every caller that asks -- and the last page off screen lets
    -- go of the combat events. SetRenderer replaces OnShow only, so this hook stays.
    panel:HookScript("OnHide", function()
      uncoverPage(ctx)
      if lib.__pageHidden then lib.__pageHidden(ctx) end
    end)
    return ctx
  end

  -- WHY the Defaults button is lazy, and why it must stay that way (options-ui-§5,
  -- anti-patterns #42):
  --
  -- AceGUI-3.0 is a SHARED library — whichever copy loads first serves every addon in the session.
  -- UI-skinning addons (ElvUI, AddOnSkins, Masque-likes) restyle AceGUI widgets by hooking
  -- `AceGUI:RegisterAsWidget`. A widget created BEFORE that hook is installed never passes through
  -- it, so it keeps Blizzard's stock UI-Panel-Button-Up art — the red stone button — for the rest
  -- of the session, while every widget created afterwards comes out skinned.
  --
  -- Page builders run at enable time, i.e. still inside the load window. Creating the button there
  -- is a straight race against every other addon's load order: a host wins it only because it
  -- happens to sort after the skinner today. Rename the folder, or add a skin, and the identical
  -- code renders red.
  --
  -- First OnShow is after every addon has loaded, so the race is gone. It is also the same
  -- deferral the panel BODY uses, for the separate reason that ctx.body has zero width at enable
  -- time — two unrelated causes with the same fix. Do not collapse the reasoning.
  function O.EnsureDefaultsButton(panel)
    if not panel then return end
    if panel.defaultsBtn or not panel.wantsDefaultsButton then return end

    local AceGUI = O.AceGUI
    if not AceGUI then return end

    local btn = AceGUI:Create("Button")
    if not (btn and btn.frame) then return end
    btn:SetText(lib.STRINGS.DEFAULTS_LABEL)
    btn:SetWidth(L.DEFAULTS_W)
    btn.frame:SetParent(panel)
    btn.frame:ClearAllPoints()
    btn.frame:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -L.PADDING_X, -L.HEADER_TOP)
    btn.frame:Show()
    -- Guarded like the scroll patch below, and for the same reason: AttachTooltip arrives from
    -- OptionsWidgets.lua, and a copy vendored without that file must degrade (a button with no
    -- tooltip) rather than raise from inside the library's own shell on the first panel OnShow.
    if O.AttachTooltip then
      O.AttachTooltip(btn, lib.STRINGS.DEFAULTS_LABEL, panel.defaultsTooltip)
    end

    panel.defaultsBtn = btn

    -- The page builder parks its click handler on the panel (the button did not exist when the
    -- builder ran), so it is wired up here.
    -- Refused in combat (minor 22, options-ui-§2) here, at the control, rather than inside the
    -- host's handler: a host's handler may be its own batch reset rather than RestoreDefaults.
    if panel.defaultsOnClick then
      local onClick = panel.defaultsOnClick
      btn:SetCallback("OnClick", function(...)
        if O.__combatRefused("defaults", panel.name) then return end
        return onClick(...)
      end)
    end
  end

  --- Where the scroll's top edge sits: the fixed gap plus whatever the page reserved.
  ---
  --- A named seam rather than the sum written out at both call sites, because the two sites are
  --- EnsureScroll (first render) and SetChromeHeight (every render after a strip wrapped), and
  --- a page whose two answers disagreed would move its own first row on the second render.
  function O.__scrollTopInset(ctx)
    return L.CHROME_GAP + ((ctx and ctx.chromeHeight) or 0)
  end

  --- Anchor a page's scroll under whatever chrome the page reserved.
  ---
  --- BOTH anchors in one place, not just the top one. EnsureScroll and SetChromeHeight each need
  --- the full pair -- the second re-anchors a live scroll -- and a bottom inset restated at two
  --- sites is the same drift __scrollTopInset exists to prevent, one edge over.
  ---
  --- The horizontal insets are L.CONTENT_LEFT / L.CONTENT_RIGHT -- the SAME two numbers
  --- CreatePanel's chrome anchor uses -- so the chrome band and the scroll beneath it can never
  --- drift apart the way they once did (the chrome ran 12px wider than the content on the
  --- right).
  local function anchorScroll(ctx)
    local f = ctx.scroll and ctx.scroll.frame
    if not f then return end
    f:ClearAllPoints()
    -- Right of a nav rail (minor 25): OptionsNav.lua's one inset, zero with no rail or no such file,
    -- so a page without a rail is anchored exactly as before. placeTabs and drawContentPanel read it too.
    local inset = lib.__railInset and lib.__railInset(ctx) or 0
    f:SetPoint("TOPLEFT",     ctx.body, "TOPLEFT",     L.CONTENT_LEFT + inset, -O.__scrollTopInset(ctx))
    f:SetPoint("BOTTOMRIGHT", ctx.body, "BOTTOMRIGHT", -L.CONTENT_RIGHT, L.CONTENT_BOTTOM)
  end

  --- Reserve `height` pixels of pinned furniture above the scroll, and move a live scroll to
  --- match. Idempotent: reserving the same height twice reserves it once.
  function O.SetChromeHeight(ctx, height)
    if not ctx then return end
    ctx.chromeHeight = tonumber(height) or 0
    if ctx.chrome and ctx.chrome.SetHeight then
      -- Zero is not a height a frame can hold, and a slot with nothing in it has nothing to
      -- show anyway, so the frame is hidden rather than sized to nothing.
      if ctx.chromeHeight > 0 then
        ctx.chrome:SetHeight(ctx.chromeHeight)
        ctx.chrome:Show()
      else
        ctx.chrome:Hide()
      end
    end
    anchorScroll(ctx)
  end

  --- Lazy AceGUI ScrollFrame parented to ctx.body, patched for an always-visible scrollbar.
  function O.EnsureScroll(ctx)
    if ctx.scroll then return ctx.scroll end
    local AceGUI = O.AceGUI
    if not AceGUI then return nil end

    local scroll = AceGUI:Create("ScrollFrame")
    scroll:SetLayout("List")
    scroll.frame:SetParent(ctx.body)
    ctx.scroll = scroll
    -- The right-edge inset of L.CONTENT_RIGHT leaves room for the scrollbar (which AceGUI nudges
    -- 20px right of the scrollframe when visible) without it sitting flush against the panel
    -- border.
    anchorScroll(ctx)
    scroll.frame:Show()

    -- AceGUI normally has a parent AceGUI container set a ScrollFrame's size during DoLayout; this
    -- one is parented to a Blizzard frame instead, so OnWidthSet/OnHeightSet never fire. Forward
    -- the real size in and re-run DoLayout + FixScroll, so the scrollbar tracks a body resize.
    scroll.frame:SetScript("OnSizeChanged", function(_, w, h)
      if scroll.OnWidthSet  then scroll:OnWidthSet(w)  end
      if scroll.OnHeightSet then scroll:OnHeightSet(h) end
      if scroll.DoLayout    then scroll:DoLayout()     end
      if scroll.FixScroll   then scroll:FixScroll()    end
    end)

    if O.PatchAlwaysShowScrollbar then O.PatchAlwaysShowScrollbar(scroll, d.addonName) end

    return scroll
  end

  --- Release every AceGUI child out of ctx.scroll and reset the section-heading tracker, so the
  --- next Section call starts a fresh group instead of treating the first re-rendered row as a
  --- continuation of whatever was last drawn. The SAME ScrollFrame is reused — AceGUI's
  --- ReleaseChildren tears down children, not the container.
  function O.ClearScroll(ctx)
    -- BEFORE ReleaseChildren, not after: a secondary tab strip's buttons are parented to a frame
    -- the host added as an AceGUI child, and ReleaseChildren returns that frame to the pool. Drain
    -- the ledger while those buttons still have a parent to be unparented FROM, or the next page to
    -- take that pooled frame inherits a stack of live buttons on top of its own content.
    -- Guarded because __AttachWidgets runs after this file and a ctx may be built before it.
    if O.__releaseSubTabs then O.__releaseSubTabs(ctx) end
    -- Minor 42: also before ReleaseChildren. A tab click's body leaves the scroll here, kept for the
    -- click back; any other clear lets every kept body go (OptionsTabbed.lua's KEPT TABS).
    if O.__keepOnClear then O.__keepOnClear(ctx) end
    if ctx.scroll and ctx.scroll.ReleaseChildren then
      ctx.scroll:ReleaseChildren()
    end
    ctx.lastGroup = nil
    -- BOTH trackers, because they are one family (options-ui-§7). startGroup clears the subgroup
    -- whenever the group changes, which covers every page whose rows carry a `group` -- but a page
    -- that uses `subgroup` alone has no group boundary to ride on, and its first subsection heading
    -- would be swallowed on every render after the first.
    ctx.lastSubgroup = nil
    -- Every RenderField call appends a refresher closure capturing widgets just released above.
    -- Without this reset a released widget's refresher survives forever, so every write and every
    -- profile change pcalls an ever-growing pile of dead closures. REASSIGNED, not wiped in place:
    -- renderedPanels holds this ctx table, not a separate reference to ctx.refreshers, so a fresh
    -- table is observed by RefreshAllPanels immediately and nothing else can still be holding the
    -- old one.
    ctx.refreshers = {}
    -- Minor 35: the band's own refresher (OptionsTabs minor 13) stays, because chrome outlives this.
    if ctx.__bannerRefresh then ctx.refreshers[1] = ctx.__bannerRefresh end
  end

  -- ── reset / refresh ──────────────────────────────────────────────────────────────────────

  --- Run one bulk act — a reset walk — inside the host's optional bracket (minor 16).
  ---
  --- debug-logging-§10 makes a bulk copy or reset through the settings helper ONE flow line with a
  --- row count, never a `[Set]` per row. The host's write seam cannot tell a Defaults press from N
  --- single writes, so the library says when an act starts and ends and the host mutes its per-row
  --- line in between. `walk(write)` does the act; `write(row)` is `d.applyDefault(row)`, counted.
  ---
  --- UNBRACKETED — neither field a function — the walk runs bare: no pcall, the same calls in the
  --- same order, and a raising row escapes with its own stack, exactly as at minor 15.
  ---
  --- BRACKETED, the guarantee is that a begun bracket always closes, so a host's mute cannot stick:
  --- bulkBegin and the walk run inside one pcall; bulkEnd then runs exactly once with `count` (the
  --- rows handed to applyDefault that returned, a row already at its default included — the host
  --- tallies §10's N itself) and, if anything raised, the raised value; and only then is that value
  --- re-raised, unchanged. The walk still stops at the first raising row, as it always did. A
  --- bulkEnd that raises propagates its own error — it was handed the original one first.
  ---
  --- `info` is bulkEnd's fifth argument, filled in by the walk. `info.profileReset` is true only
  --- when the act called the host's `resetProfile` AND it returned: debug-logging-§10 gives a
  --- whole-profile reset exactly one line, the host's profile-event handler's, so a host seeing
  --- the flag emits no bulk line of its own. A reset that raised may never have reached that
  --- handler, so the flag stays false and the host still logs.
  local function runBulk(act, scope, walk)
    local begin, finish = d.bulkBegin, d.bulkEnd
    local count = 0
    local info = { profileReset = false }
    local function write(row)
      if row.type == "note" then return false end  -- minor 35: text, with no value and no path to reset
      local answer = d.applyDefault(row)
      count = count + 1
      return answer
    end
    if type(begin) ~= "function" and type(finish) ~= "function" then
      walk(write, info)
      return
    end
    local ok, err = pcall(function()
      if type(begin) == "function" then begin(act, scope) end
      walk(write, info)
    end)
    if type(finish) == "function" then finish(act, scope, count, err, info) end
    if not ok then error(err, 0) end
  end

  --- `write` for a page's Defaults (minor 45): notes in `places` where the row's unsaved text is kept, if
  --- the row was written. Exactly false is a refusal, as in LibKa0s-Slash-1.0, and so is no answer over a
  --- row with no `default` whose value did not move: a host may drop its schema's answer on the way.
  local function writeNoting(write, row, places)
    local at = O.__draftAt and O.__draftAt(row)
    if not at then
      write(row)
      return
    end
    local before = row.path and d.get(row.path)
    local answer = write(row)
    if answer == false then return end
    if answer ~= nil or row.default ~= nil or (row.path and d.get(row.path)) ~= before then
      places[#places + 1] = at
    end
  end

  --- Reset every row on `pageKey` to its default. The per-page Defaults button. Deliberately
  --- refreshes only the ctx it was given: a page-scoped button that swept every open panel would
  --- re-read values the user never asked about.
  ---
  --- Bracketed as act "reset", scope `pageKey` (minor 16). The refresh is outside the bracket: it
  --- writes nothing.
  function O.RestoreDefaults(pageKey, ctx)
    -- The page filter (ctx.unit) is omitted ON PURPOSE, and this is the asymmetry with
    -- O.RenderSchema, which passes it. A Defaults button resets the whole PAGE — every filter
    -- value — while rendering shows one filter value at a time. Pass ctx.unit through here and a
    -- host's page reset silently narrows to the unit that happens to be on screen: AbsorbTracker
    -- pins the current behavior across all three units in its tests/test_helpers.lua, and it is
    -- where /at reset <page> went when the CLI form was removed. Pinned here too.
    --
    -- Refused in combat (minor 22, options-ui-§2): this is the page's Defaults, which only the
    -- settings window reaches. RestoreAllDefaults is NOT refused here, because a host's slash reset
    -- verb calls it too, and the lock covers the settings window only; its button on the Master
    -- controls tab is refused at the button, like every library-drawn button.
    if O.__combatRefused("defaults", pageKey) then return end
    local places = {}
    runBulk("reset", pageKey, function(write)
      -- Minor 38: only the rows this client draws. A row gated out is never created, so its
      -- set/onChange never runs here, which is also what the CLI's resetall does.
      for _, row in ipairs(lib.__GateClients(d.rowsForPage(pageKey) or {})) do
        writeNoting(write, row, places)
      end
    end)
    if O.__dropDraftsAt then O.__dropDraftsAt(places) end   -- minor 45
    if ctx and ctx.refreshers then
      for _, fn in ipairs(ctx.refreshers) do pcall(fn) end
    end
  end

  --- Reset every schema row the host does not veto, run the host's own after-hook, then refresh
  --- every open panel. The single "reset all" implementation: a host's popup and its slash verb
  --- both call this, so the two can never diverge (in one consumer they historically did).
  ---
  --- WITH `resetProfile` SUPPLIED THIS IS A PROFILE RESET, which is what the house standard makes
  --- it (options-ui-§12) and what every AceDB host wants. Two things follow, and both used to be
  --- restated in every consumer's own descriptor:
  ---
  ---   * the row walk narrows to the `sessionOnly` rows. They are the only settings a profile reset
  ---     cannot reach — their storage is their own `set()` rather than the db — and writing every
  ---     OTHER row's default first would refresh the panel once per row for values that are about
  ---     to be discarded whole. It also would not help: a row-by-row sweep cannot reach a stored
  ---     ARRAY (a column list, a spell list, a category list) at all, because an array is
  ---     addressable as a whole and its members deliberately are not.
  ---   * `skipRestoreAll` stops being load-bearing for the profiles page. An AceDBOptions row is
  ---     not `sessionOnly`, so it is already outside the narrowed walk. A host may still supply the
  ---     veto and it is still honored — belt and braces, and it is what a host with no
  ---     `resetProfile` relies on entirely.
  ---
  --- Without `resetProfile` the behavior is exactly what it always was: every unvetoed row, then
  --- the hook, then the refresh. A host that owns its own reset keeps owning it.
  ---
  --- Bracketed as act "reset", scope "all" (minor 16), and the bracket spans the WHOLE act — the
  --- row walk, `resetProfile` and `afterRestoreAll` — because a write any of them makes through the
  --- host's seam is part of the reset. `count` is the rows the walk called `applyDefault` for and
  --- that returned, a row already at its default included, so it is not §10's N: with
  --- `resetProfile` supplied that is the sessionOnly rows alone, the profile being reset whole. The
  --- refresh runs after the bracket closes; it writes nothing.
  ---
  --- When `resetProfile` returns, bulkEnd's `info.profileReset` is true. debug-logging-§10 logs a
  --- whole-profile reset once, by the host's profile-event handler, and forbids a bracket from
  --- adding a second line, so the flag is how the host knows to stay silent. The bracket still
  --- spans the act, so the session rows' per-row `[Set]` lines stay muted.
  function O.RestoreAllDefaults()
    local veto        = d.skipRestoreAll
    local resetProfile = d.resetProfile
    local profileReset = type(resetProfile) == "function"

    runBulk("reset", "all", function(write, info)
      for _, row in ipairs(lib.__GateClients(d.allRows() or {})) do
        local skip = false
        -- The narrowing comes FIRST, so a host that supplies both does not have to make its veto
        -- agree with a rule the library is already applying.
        if profileReset and not row.sessionOnly then skip = true end
        if not skip and type(veto) == "function" then skip = veto(row) and true or false end
        if not skip then write(row) end
      end

      -- THE RESET ITSELF, and before the after-hook: the hook is for state in neither the schema
      -- nor the profile, so it must see the profile already reset. AceDB empties the ACTIVE
      -- profile in place, the defaults merge back, and the host's own profile-changed handler runs
      -- off `OnProfileReset` — migrations, re-seeding, and the host's config-changed message, off
      -- which its windows rebuild. The library neither knows nor needs to know any of that.
      -- The flag is set only once the reset RETURNS: a reset that raised may never have reached
      -- the host's profile-event handler, and then the host's own bulk line is the only record.
      if profileReset then
        resetProfile()
        info.profileReset = true
      end

      -- Before the refresh, not after: the hook exists to clear state neither the schema nor the
      -- profile owns, and a refresh that ran first would paint the panel from the pre-hook values.
      if type(d.afterRestoreAll) == "function" then d.afterRestoreAll() end
    end)
    if O.DropSaveDrafts then O.DropSaveDrafts() end   -- minor 44
    -- STRUCTURAL: a global reset can change which rows a page draws (a category re-enabled, a
    -- list emptied), so re-running the renderer is the honest refresh here.
    O.RefreshAllPanels()
  end

  --- Re-run every registered panel's refreshers. Called after a slash write so an open panel
  --- reflects it immediately, and after a profile change so widgets re-read the new profile.
  ---
  --- TWO TIERS, and the distinction is the whole reason SetRenderer exists:
  ---
  ---   RefreshAllPanels  STRUCTURAL. Re-runs the page's renderer, so rows that appeared or
  ---                     disappeared are drawn. What a mutation that changes the SHAPE of a page
  ---                     needs (an item added to a list, a category enabled).
  ---   RefreshScalars    IN PLACE. Runs the refreshers only, so widgets re-read their values
  ---                     without a rebuild. What a plain value write needs, and what every
  ---                     widget maker's own `set()` calls.
  ---
  --- A page that is not on screen is not refreshed either way — it is flagged dirty and re-renders
  --- on its next OnShow, once however many refreshes it missed. Rebuilding fifteen hidden pages on
  --- every keystroke is the cost that motivated the split. A host owes no shown-pages-only branch
  --- of its own around either sweep (PL-LK-X13). "On screen" is the panel's own IsShown: host
  --- suites drive it by overriding IsShown, so a probe that asked IsVisible would read past them.
  ---
  --- A ctx that never went through SetRenderer has no renderer to re-run, so BOTH tiers fall back
  --- to running its refreshers ungated. That is the migration seam: a host adopting the registry
  --- one page at a time keeps working, and so does one that never adopts it at all.

  local function isShown(ctx)
    local panel = ctx.panel
    if not (panel and panel.IsShown) then return true end
    return panel:IsShown() and true or false
  end

  local function runRefreshers(ctx)
    for _, fn in ipairs(ctx.refreshers) do pcall(fn) end
  end

  --- Flag `ctx` owed a render. HARD unless a view switch holds (minor 43, OptionsTabbed minor 5):
  --- a page flagged only inside switches draws as one, so its kept tab bodies survive the render.
  local function markDirty(ctx)
    ctx._dirty = true
    if not (O.__inViewSwitch and O.__inViewSwitch(ctx)) then ctx._dirtyHard = true end
  end

  --- Re-render one ctx through its declared renderer, reporting rather than propagating a failure:
  --- a raising renderer inside AceGUI's own dispatch would take the click handling of every widget
  --- on the frame down with it.
  local function renderCtx(ctx)
    if type(ctx._renderFn) ~= "function" then return end
    -- Structural, so refused in combat (minor 22): the page is owed the render, and gets it when
    -- combat ends if it is on screen, or on its next show if not.
    if lib.__IsCombatLocked() then
      markDirty(ctx)
      return
    end
    local soft = ctx._rendered and ctx._dirty and not ctx._dirtyHard and O.ViewSwitch
    ctx._rendered = true
    ctx._dirty    = false
    ctx._dirtyHard = nil
    local ok, err
    if soft then ok, err = pcall(O.ViewSwitch, ctx, ctx._renderFn) else ok, err = pcall(ctx._renderFn, ctx) end
    if not ok then
      print(lib.STRINGS.RENDER_FAILED:format(tostring(ctx.pageKey or "?"), tostring(err)))
    end
  end

  --- Declare how a page draws itself. The library owns WHEN — first show, and again after a
  --- refresh marked it dirty while it was hidden — because those are the two moments only the
  --- registry can see. It also builds the Defaults button here rather than at registration time,
  --- for the AceGUI skinning reason above, and locks the page in combat.
  function O.SetRenderer(ctx, fn)
    ctx._renderFn = fn
    ctx.panel:SetScript("OnShow", function()
      O.EnsureDefaultsButton(ctx.panel)
      -- The Blizzard AddOns sidebar reaches a panel without going through OpenOptionsPanel, so
      -- its combat guard is bypassed on exactly the path a user is most likely to take mid-fight.
      -- Through minor 21 this closed the settings window, and that close ran Blizzard's
      -- close-and-commit path from addon code, tainted (anti-pattern #88). From minor 22 the page is
      -- COVERED instead and nothing of Blizzard's is touched; PLAYER_REGEN_ENABLED draws it.
      if coverOnShow(ctx) then return end
      -- The font preload (minor 17), AFTER the combat lock on purpose. Creating FontStrings is
      -- not protected, so this is a cost decision, not a taint one: the cover is up, so no dropdown
      -- can open on this show; loading every face is a disk hitch the middle
      -- of a fight should not pay for; and the end of combat, or the next show outside it — the
      -- first moment a dropdown can be opened — loads them before anything is drawn. On every show, not only the
      -- first: after the first it walks LSM's table and loads nothing, and it heals a show that
      -- found no LSM or no CreateFrame. Every page with a renderer comes through here, and so does
      -- the main page when `buildMain` is set.
      preloadFonts()
      if ctx._rendered and not ctx._dirty then return end
      renderCtx(ctx)
    end)
  end

  --- Run `fn`, a structural re-render of a page on screen, with the page's scroll offset carried
  --- across it (minor 29). ClearScroll releases the page's rows, and the render's first AddChild
  --- runs the ScrollFrame's LayoutFinished -> FixScroll synchronously while the content is one row
  --- tall, which sets the offset to 0 (OptionsScroll.lua's FixScroll, the "content fits" branch).
  --- A refresh redraws what the player is already looking at -- a write inside an open drawer, a
  --- row appearing -- so they stay where they were; FixScroll clamps an offset past the new end.
  --- Only here: a page drawn on its show and a tab click (OptionsTabs.lua) are a change of
  --- subject, and start at the top.
  local function keepScroll(ctx, fn)
    local sc = ctx.scroll
    local st = sc and (sc.status or sc.localstatus)
    local off = st and st.offset
    -- Minor 43: the tabbed page draws a first visit down to this offset before it steps the rest.
    ctx.__carryOffset = off
    local ok, err = pcall(fn)
    ctx.__carryOffset = nil
    if not ok then error(err, 0) end
    if st and off then
      st.offset = off
      if sc.FixScroll then sc:FixScroll() end
    end
  end

  local function refreshCtx(ctx, structural)
    -- No renderer declared: the legacy shape, refreshed ungated exactly as it always was. In
    -- combat too: refreshers only put widgets back to stored values, which is what a refused write
    -- needs from them.
    if type(ctx._renderFn) ~= "function" then return runRefreshers(ctx) end
    if not isShown(ctx) then
      markDirty(ctx)
      return
    end
    if structural then keepScroll(ctx, function() renderCtx(ctx) end) else runRefreshers(ctx) end
  end

  function O.RefreshAllPanels()
    for _, ctx in ipairs(renderedPanels) do refreshCtx(ctx, true) end
  end

  function O.RefreshScalars()
    for _, ctx in ipairs(renderedPanels) do refreshCtx(ctx, false) end
  end

  --- Refresh ONE ctx — the per-page half of the two sweeps above.
  ---
  --- PUBLISHED ON A DEMONSTRATED NEED (see the PUBLISHED VS INTERNAL note at the top of this file).
  --- A host whose page repaints off its OWN message bus rather than off a library widget's `set()`
  --- has a page the library never hears about: the two sweeps are wrong for it (they repaint every
  --- registered page to service one), and the only alternative left was to hand-roll the
  --- shown/hidden branch against `ctx._dirty` — a private field, under a name the host has to guess.
  --- PanelMaster guessed `ctx.dirty`, so its Panels page marked a flag nothing read and never
  --- re-rendered after a profile switch. That is the failure this exists to make unavailable: the
  --- dirty flag is the library's, the timing decision is the library's, and a host that needs to say
  --- "this page's contents changed" now has a way to say exactly that.
  ---
  --- `structural` true means the page's shape changed (a row appeared or vanished, a list's contents
  --- differ) and it re-renders; false means only widget VALUES are stale and the refreshers run in
  --- place. Same distinction, and the same code, as RefreshAllPanels vs RefreshScalars.
  ---
  --- A hidden page is marked dirty and repaints on its next OnShow — the caller does not have to
  --- know whether it is on screen, which is the whole point.
  function O.RefreshPanel(ctx, structural)
    if type(ctx) ~= "table" then return end
    -- A drawer's body ctx (OptionsDrawer.lua, minor 29) is a view of its page: refreshing the view
    -- itself would render the whole page into one drawer's box.
    ctx = rawget(ctx, "__drawerPage") or ctx
    refreshCtx(ctx, structural)
  end

  -- ── the combat edges (minor 22) ──────────────────────────────────────────────────────────

  --- The end of combat, for one page. The cover comes down; a page on screen is drawn from current
  --- state -- rendered if it is owed one (first shown in combat, or a structural refresh waited),
  --- else its refreshers run, so a value a slash verb or a profile switch changed shows up. A
  --- hidden page is left for its next show.
  local function unlockPage(ctx)
    uncoverPage(ctx)
    if not isShown(ctx) then return end
    if type(ctx._renderFn) ~= "function" then return runRefreshers(ctx) end
    O.EnsureDefaultsButton(ctx.panel)
    preloadFonts()
    if ctx._rendered and not ctx._dirty then return runRefreshers(ctx) end
    renderCtx(ctx)
  end

  --- This host's hook on the library's combat frame (lib.__OnCombatEvent).
  local function onCombat(locked)
    combatNoticed = false
    if next(refusalLogged) then refusalLogged = {} end
    if locked and O.__releaseOwnedFocus then O.__releaseOwnedFocus(renderedPanels) end
    for _, ctx in ipairs(renderedPanels) do
      -- Only a page on screen is covered (minor 23): v1.46.0 covered every registered page, so a
      -- hidden page carried a shown cover; a hidden page is covered by its own next show instead.
      if not locked then
        unlockPage(ctx)
      elseif isShown(ctx) then
        coverPage(ctx, true)
      end
    end
  end
  -- Held by the instance, so the weak-keyed set lets it go with the instance.
  O.__combatHook = onCombat
  lib.__combatHooks[onCombat] = true

  -- ── LibSharedMedia ───────────────────────────────────────────────────────────────────────

  --- A DEFERRED closure that pulls the live LSM hash at dropdown-render time.
  ---
  --- Deferred and not a snapshot, and this is load-bearing: every LSM-backed row evaluates this
  --- inside a schema-row literal at FILE LOAD, long before the addons that register media have
  --- run. A table here would freeze the list at whatever happened to be registered first.
  function O.LSMValues(mediaType)
    return function()
      local LSM = type(d.getLSM) == "function" and d.getLSM() or nil
      local list = (LSM and LSM.HashTable) and LSM:HashTable(mediaType) or {}
      local out, any = {}, false
      for k in pairs(list) do out[k] = k; any = true end
      -- Never hand back an EMPTY list. A dropdown with no options cannot be opened, and the CLI's
      -- allowed-values check refuses every value including the one already stored — so a row whose
      -- media library has not loaded yet becomes unusable rather than merely unpopulated.
      if not any then out[lib.STRINGS.LSM_NONE] = lib.STRINGS.LSM_NONE end
      return out
    end
  end

  -- ── the page registry ────────────────────────────────────────────────────────────────────
  --
  -- O.RegisterOptionsPage, O.__pages, O.CreateOptionsPanel (with its combat park) and
  -- O.OpenOptionsPanel are OptionsRegistry.lua's from minor 26, attached here, where they used to
  -- be defined, so an instance gets its members in the same order. The registry's state (the page
  -- queue, the main category, the parked flag) went with them: nothing else here read it.
  if lib.__AttachRegistry then lib.__AttachRegistry(O, d) end

  -- ── test seams ───────────────────────────────────────────────────────────────────────────
  --
  -- Following Perf's P.__buckets() idiom, and for the same reason it exists there: a host suite
  -- otherwise has no handle on a live ctx, because the registry is private. AbsorbTracker's mock
  -- records that a real bug shipped precisely because one page's ctx was unreachable and therefore
  -- never asserted on.

  function O.__panels() return renderedPanels end

  function O.__panelFor(pageKey)
    for _, ctx in ipairs(renderedPanels) do
      if ctx.pageKey == pageKey then return ctx end
    end
  end

  --- Select one tab on an already-rendered page. For a host sending the player somewhere specific
  --- -- a link on one page that lands on another page's tab -- without reaching into the private
  --- __panelFor test seam to do it. The page must be rendered: a page the player has never opened
  --- has no ctx and therefore no tab to hold, and `false` says so rather than storing an intent
  --- this function has nowhere to keep.
  ---
  --- The caller opens the page (a host's own OpenToCategory wrapper, with its own combat gate);
  --- this only moves the tab.
  ---
  --- Refreshes ONLY the target page (`O.RefreshPanel(ctx, true)` -- a tab switch is a shape
  --- change), never a sweep. A player with more than one of this library's pages rendered in a
  --- session must not have every other one rebuilt -- and its transient UI state (an open
  --- dropdown, scroll position) dropped -- by a link that only meant to move one page's tab.
  --- @return boolean  whether a rendered panel with that page key was found and its tab set
  ---
  --- Refused in combat (minor 22): a tab switch is a structural re-render (options-ui-§13).
  function O.SelectTab(pageKey, tabKey)
    if O.__combatRefused("tab", pageKey, tabKey) then return false end
    local ctx = O.__panelFor(pageKey)
    if not ctx then return false end
    ctx.activeTab = tabKey
    -- Minor 43: a tab switch, so the body it leaves is kept (OptionsTabbed minor 5).
    if O.ViewSwitch then
      O.ViewSwitch(ctx, function() O.RefreshPanel(ctx, true) end)
    else
      O.RefreshPanel(ctx, true)
    end
    return true
  end

  -- The widget makers, the flow engine and the scrollbar patch attach here, so every host gets
  -- them on the same instance the shell lives on. Both are guarded: a file that failed to load
  -- leaves its half absent rather than erroring at :New, which is why the shell's own members
  -- reach for O.AttachTooltip and O.PatchAlwaysShowScrollbar at CALL time and never at load time.
  -- A function of its own (minor 30) so lib:New stays under automated-tests-§3's CCN 15 ceiling.
  local function attachHalves()
    if lib.__AttachWidgets then lib.__AttachWidgets(O, d) end
    -- After the widgets, because the chrome half's RenderTabbedSchema replaces the widget half's
    -- untabbed fallback. The descriptor reaches it for `rowsForPage` alone (OptionsTabs minor 4).
    if lib.__AttachTabs    then lib.__AttachTabs(O, d)    end
    if lib.__AttachCompose then lib.__AttachCompose(O, d) end
    if lib.__AttachScroll  then lib.__AttachScroll(O, d)  end
    if lib.__AttachNav     then lib.__AttachNav(O)        end
    if lib.__AttachDrawer  then lib.__AttachDrawer(O)     end
    if lib.__AttachKeybinds then lib.__AttachKeybinds(O, d) end
    if lib.__AttachAppearance then lib.__AttachAppearance(O, d) end   -- minor 33: the Appearance tab
    if lib.__AttachSkinPicker then lib.__AttachSkinPicker(O, d) end   -- minor 34: the skin picker
    if lib.__AttachSkinNoticeArm then lib.__AttachSkinNoticeArm(O) end   -- minor 40: the notice's retry
    if lib.__AttachSkinAce then lib.__AttachSkinAce(O, d) end   -- minor 32: O.AceGUI's rows
    if lib.__AttachIconChooser then lib.__AttachIconChooser(O, d) end   -- minor 39: the icon chooser
  end
  attachHalves()

  return O
end
