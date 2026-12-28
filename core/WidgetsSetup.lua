-- core/WidgetsSetup.lua
--
-- The LibKa0s-Widgets-1.0 seam: where this addon's flat dropdowns and its export copy window
-- come from.
--
-- ---------------------------------------------------------------------------
-- THIS ADDON WROTE THE WIDGET, AND THAT WAS THE PROBLEM
-- ---------------------------------------------------------------------------
--
-- The control this file leases used to live in modules/Browser.lua: a
-- MakeDropdown factory, a FULLSCREEN_DIALOG singleton popup with pooled rows,
-- a full-screen click-catcher and six helpers, about two hundred lines. It was
-- the third copy of the same widget in the collection -- BankLedger had one and
-- MultiMeters was growing another -- which is three skins to keep in step and
-- three chances for one of them to be restyled while the others are not. The
-- library copy is the same widget: LibKa0s-Widgets-1.0 minor 4 was cut with the
-- two extensions THIS addon's Character filter needed (`opt.isActive` and
-- `dd.presets`) precisely so this adoption would lose nothing.
--
-- ---------------------------------------------------------------------------
-- WHY THE ART IS A PARAMETER
-- ---------------------------------------------------------------------------
--
-- LibKa0s is VENDORED, so the widget's own copy cannot know which addon folder
-- it sits in, and `Media.Icon` needs exactly that to build a texture path (see
-- core/MediaSetup.lua). So the library takes no dependency on Media at all and
-- every piece of art arrives as an argument. Resolving them HERE, once, is what
-- keeps ten call sites from each having their own opinion: the filter bar's nine
-- dropdowns and the export modal's Data Set picker all come through this
-- function. NS.Icon answering nil is a real answer -- the library falls back to
-- the Blizzard chevron and the Blizzard tick, which is what this addon drew
-- before the collection shipped art of its own.
--
-- ---------------------------------------------------------------------------
-- WHY NO glyphFont IS PASSED, AND WHY THAT IS A DECISION
-- ---------------------------------------------------------------------------
--
-- `opts.glyphFont` is a PRECONDITION for any option carrying `opt.glyph`, not a
-- decoration: with no face named the library drops the glyph column entirely,
-- and with a PROPORTIONAL face named the glyph draws as a box. No option this
-- addon builds carries a glyph -- the multi-select tick is inline |T...|t markup
-- the library splices itself, and the Character rows' class icons are inline
-- markup folded into the label string. A face nothing draws in is noise, so none
-- is passed, and tests/test_widgets.lua pins both halves of that: the seam passes
-- no face, and no option table in this addon sets `glyph`.
--
-- ---------------------------------------------------------------------------
-- WHY CloseMenu IS A SEAM AND NOT A frame:Hide()
-- ---------------------------------------------------------------------------
--
-- The popup is a PROCESS-WIDE SINGLETON, built lazily by the first dropdown any
-- Ka0s addon opens and parented to UIParent at FULLSCREEN_DIALOG. It outlives
-- every window that ever dropped it and no host holds a reference to it, so
-- hiding this addon's own frame does not reach it. Every non-click close path
-- this addon has must call NS.CloseMenu(): the History window's OnHide (which is
-- also the Escape/UISpecialFrames path), Browser:Hide (the slash-command close),
-- and the export modal's OnHide (its close button and its own Escape). Miss one
-- and closing that window by that route leaves a menu floating over the game
-- with nothing left to hide it.
--
-- ---------------------------------------------------------------------------
-- WHAT A DEGRADED INSTALL GETS
-- ---------------------------------------------------------------------------
--
-- Nothing, deliberately. NS.MakeDropdown answers nil and the two surfaces that
-- use it REFUSE TO DRAW rather than build a dead control that opens no menu:
-- modules/Browser.lua's BuildFilterBar returns before it publishes B._dd (every
-- reader downstream already guards for that, because the filter paths have
-- always had to work headlessly), and modules/Export.lua's modal declines to
-- build at all and says why through the shared NS.LIBKA0S_MISSING clause.
-- NS.CloseMenu is then a no-op, because there is no menu that could be open.
--
-- NS.MakeReorderPool answers nil for the same reason. The pooled list owns its rows (LibKa0s#161),
-- so without the library a reorder list draws nothing; nobody re-adds up/down arrows as a
-- fallback (options-ui-§18) -- a host-drawn affordance beside the library's is the drift the shared
-- widget ends.
--
-- NS.CopyWindow answers nil for the same reason, and nothing downstream has to notice: the
-- export modal that would have shown the copy window declines to build in the first place, so
-- there is no path on a degraded install that reaches a window with nowhere to put the text.
--
-- NS.MakeLineChart answers nil for the same reason, and the Timeline tab degrades like the export
-- modal: it draws one line naming the cause (NS.LIBKA0S_MISSING) instead of a pane with nothing in
-- it. `W.LineChart` is checked as well as `W`, because a v1.68 copy of the Widgets major vendored by
-- another addon can win the LibStub negotiation for the SHELL while this addon's chart file still
-- attaches -- the paired guard refuses that pairing and leaves `LineChart` unset.
--
-- NS.MakeAutocomplete answers nil for the same reason, and the Search box simply stays a plain box:
-- typing still filters every tab, there is just no suggestion list under it. `W.Autocomplete` is
-- checked as well as `W`, for the same shell-negotiation reason as the chart.
--
-- NS.MakeSearchBox answers nil for the same reason. With no library at all the filter bar has
-- already refused to draw (its first dropdown is the probe), so the nil that reaches the bar is the
-- shell-negotiation one: a Widgets shell older than minor 13 won LibStub, Dropdown is there and
-- SearchBox is not. The bar then builds its own plain box (modules/BrowserFilterBar.lua's
-- makePlainSearch), which filters exactly as the box did before the library had one, without the
-- gold focus line.
--
-- NS.MakeTestStrip answers nil for the same reason, and the mode is still marked: the badge beside
-- the window title (red TEST MODE, or cyan SIM) does not depend on the library. It marks a mode
-- only on such a degraded install, where the window draws no strip and moves no band for one;
-- while a strip exists the strip is the marker and the badge stays hidden (the preview-mode
-- header-word rule, standard v2.87.0).
--
-- NS.MakeFooter answers a bare footer the same way: the window keeps its two lines at the same
-- FOOTER.HEIGHT, with no hairline, so a degraded window lays its panes out as a whole one does.

local addonName, NS = ...

-- THE SKIN OWNER. Every factory below that builds window chrome (the dropdown and the shared menu
-- it drops, the search box, its suggestion list, the mode strips, the line chart and the AH drag
-- list) names this addon's folder as the widget's skin `owner` (LibKa0s-Widgets-1.0 minor 16; the
-- copy window's owner is its descriptor's `addonName`): the library paints it for the owner
-- core/SkinSetup.lua registered, so it wears the player's skin and follows a switch. On Ka0s
-- Default it is the widget it always was; without the Skin major the field is ignored.

local W = LibStub and LibStub("LibKa0s-Widgets-1.0", true)

--- One flat-skin dropdown button, or nil when the library is absent.
---
--- NIL IS A REAL ANSWER and the caller must have a plan for it. See the header:
--- a dead control that opens no menu is strictly worse than no control.
---
--- @param parent table   the frame to parent it to
--- @param width number   the collapsed button's width; the menu never drops narrower
--- @return table|nil     the library's dropdown frame
function NS.MakeDropdown(parent, width)
    if not W then return nil end
    return W.Dropdown(parent, width, {
        chevron = NS.Icon and NS.Icon("chevron-down"),
        check   = NS.Icon and NS.Icon("confirm"),
        owner   = addonName,
        -- glyphFont deliberately absent -- see the header.
    })
end

--- The filter bar's flat search box, or nil when the library (or its SearchBox) is absent.
---
--- LibKa0s#52: the same EditBox the bar hand-built (the dropdown's fill and line, a gray hint while
--- empty, Escape and Enter let go of the keys), now the library's, so it wears the collection's gold
--- focus line. The widget owns the hint and its OnTextChanged; `opts.onChange` gets the text after
--- the hint has been toggled. A host EXTENDS it with HookScript (NS.MakeAutocomplete does) and never
--- SetScripts it. No icon is passed: the box draws none, so this addon's icon declaration is unchanged.
---
--- THE CLEAR MARK (WidgetsSearchBox 1, PL-R-LootHistory): a window's box, so the library draws its "x"
--- (the owner's `close` art) while the box holds text, and a click empties it through `onChange`. It is
--- the box's only clear control; the bar's Clear button is a whole-view reset, not a box clear. A typed
--- key reaches `onChange` after the box's default debounce (SEARCH_BOX.DEBOUNCE); the host keeps none.
---
--- NIL IS A REAL ANSWER and the caller builds a plain box instead (see the header).
---
--- @param parent table       the frame to parent it to
--- @param width number|nil   nil sets none: B:LayoutFilterBar sizes the box on every relayout
--- @param opts table|nil     { hint =, onChange = } (see LibKa0s docs/api/Widgets/version-13.1.4.3.2-docs.md)
--- @return table|nil         the library's EditBox, with `box.hint`
function NS.MakeSearchBox(parent, width, opts)
    if not (W and W.SearchBox) then return nil end
    local o = {}
    for k, v in pairs(opts or {}) do o[k] = v end
    o.owner = addonName
    return W.SearchBox(parent, width, o)
end

--- The library's loading state (LibKa0s-Widgets-1.0 WidgetsLoading 1, PL-LK-149) over `parent`,
--- painted for this addon's skin: a pane waiting on a stepped build says so meanwhile. nil on a
--- degraded install; the caller shows nothing then.
function NS.MakeLoadingState(parent, opts)
    if not (W and W.LoadingState) then return nil end
    local o = {}
    for k, v in pairs(opts or {}) do o[k] = v end
    o.owner = addonName
    return W.LoadingState(parent, o)
end

--- Close the shared popup menu behind every dropdown in the process, if one is open.
---
--- Safe when no dropdown has ever opened it, safe when it is already hidden, and
--- a no-op on a degraded install. Call it from EVERY non-click close path.
function NS.CloseMenu()
    if W then W.CloseMenu() end
end

--- One pooled drag-to-reorder list on `parent`, or nil when the library is absent (LibKa0s#161,
--- WidgetsReorderPool 1; IR-R-LootHistory).
---
--- ONE LIST PER HOST, MADE ONCE: the list owns its rows (each row frame, its handle and its row box
--- are made once, dressed by `opts.create(row, rl)`), and every repaint binds the shown rows again
--- through `opts.bind(row, index, rl)` with `rl:Refresh()`, making no frame. The rows are the
--- library's, never AceGUI's, so there is no Cancel-before-render rule to keep (the ReorderList
--- controller it replaced needed one, options-ui-§18); a `Cancel()` only ends a drag in flight.
--- Every settings-page list here is one: the AH price cascade, the tooltip's containers and a toast
--- slot's elements.
---
--- The handle art arrives as a PARAMETER for the reason the header gives -- `Media.Icon` needs the
--- consuming addon's folder name and a vendored library cannot know it -- so it is resolved here,
--- once, exactly like the dropdown's chevron and tick. `segment` is the collection's hamburger
--- mark; NS.Icon answering nil is a real answer and the library falls back to a Blizzard texture.
---
--- The caller's table is COPIED rather than stamped, because a host is expected to hoist its opts
--- to a file constant and this function would otherwise write into it.
---
--- NIL IS A REAL ANSWER: with no library there is no settings page to draw the list on either.
---
--- @param parent table  the host frame the rows stack on, from its top edge
--- @param opts table    stride / bind / create / count / onMove / boundary / handleTooltip / ...
--- @return table|nil  the library's pooled reorder list
function NS.MakeReorderPool(parent, opts)
    if not (W and W.ReorderPool) then return nil end
    local o = {}
    for k, v in pairs(opts or {}) do o[k] = v end
    o.handleIcon = NS.Icon and NS.Icon("segment")
    -- The skin owner (WidgetsReorder minor 2, LH-05): the row boxes, the handle's two tints and the
    -- drag ghost come from this addon's skin, read again on every Refresh.
    o.owner = addonName
    return W.ReorderPool(parent, o)
end

--- The reorder widget's published chrome constants, or nil when the library is absent.
---
--- READ, never restated (options-ui-§8): `HANDLE_W` is the gutter a host must leave clear at the
--- far left of every row, and a host copy of that number is the copy that goes stale. nil is again
--- a real answer -- there is no handle on a degraded install, so there is no gutter to reserve.
---
--- @return table|nil  { FILL, FILL_DIM, EDGE, EDGE_DIM, EDGE_SIZE, HANDLE_W }
function NS.ReorderRowBox()
    return W and W.ROW_BOX or nil
end

--- One read-only copy window -- text in, Ctrl+C out, Esc closes -- or nil when the library is absent.
---
--- A HANDLE, NOT A FRAME: nothing is built until the first :Show(text), which is what lets
--- modules/Export.lua ask for one at file load and still create no frame in a session that never
--- exports. Frames are never destroyed in WoW, so the alternative -- build per open -- leaks one
--- unreachable frame per export for the life of the session.
---
--- NIL IS A REAL ANSWER here too, and the caller degrades the same way the dropdown's callers do:
--- no window, and the export path says why through NS.LIBKA0S_MISSING rather than erroring.
---
--- Routed through this seam rather than a second LibStub lookup in modules/Export.lua for the
--- reason the header gives: one file leases LibKa0s-Widgets-1.0, and the art and the faces it needs
--- are resolved once, here.
---
--- @param d table  the descriptor: addonName, name, title, font, fontSize, applySkin, anchorTo
--- @return table|nil  the library's copy-window handle
function NS.CopyWindow(d)
    if not W then return nil end
    return W.CopyWindow(d)
end

--- LibKa0s-Export-1.0 (LibKa0s v1.129.0, LibKa0s#122), or nil when the library is absent: the
--- formats (CSV, TSV, Markdown, plain text) and the export modal every History-window tab uses.
function NS.ExportLib()
    return LibStub and LibStub("LibKa0s-Export-1.0", true) or nil
end

--- The addon's ONE export modal handle (modules/Export.lua asks once), or nil without the major.
--- The descriptor keeps the two global names (tests/test_layers.lua and the strata table,
--- NS.Constants.LAYERS, name them), the mono face, the History window as the anchor and its lock,
--- the house flat button, and the window's chrome; nothing is built until the first Open.
function NS.ExportWindow()
    local X = NS.ExportLib()
    if not (X and type(X.Window) == "function") then return nil end
    local C = NS.Constants
    return X.Window({
        addonName = addonName,
        name      = "LootHistoryExportWindow",
        copyName  = "LootHistoryExportCopyWindow",
        copyTitle = "Export \226\128\148 Ctrl+C, then Esc",
        font      = C.FONT_MONO,
        fontSize  = 10,
        -- DIALOG: above the HIGH History window that opens it, below the FULLSCREEN copy window it
        -- opens (the modal tier, frame-layering-§4).
        strata    = C.LAYERS.STRATA.MODAL,
        anchorTo  = function() return NS.Browser and NS.Browser.GetWindow and NS.Browser:GetWindow() or nil end,
        -- History's own lock (#50, F67: `settings.windowLocked`) covers this modal too.
        isLocked  = function() return NS.Browser and NS.Browser.IsLocked and NS.Browser:IsLocked() or false end,
        makeButton = function(parent, text, width, height, onClick, icon)
            return NS.Browser.MakeFlatButton(parent, text, width, height, onClick, { icon = icon })
        end,
        -- The strip that says the rows are samples or a simulation's (LH-16, LibKa0s#171).
        marker    = function() if NS.Export and NS.Export.Mark then return NS.Export.Mark() end end,
        -- Master scale, which the library multiplies by the player's Tool window scale (LibKa0s#167).
        scale     = function() return (NS.Browser:MasterChrome()) end,
        -- The house chrome on the first show (the title bar and the window edge through the skin, as
        -- the History window's), then the addon-wide opacity on every one. Never the scale: `scale` is.
        onShow = function(frame)
            if not frame.__lhChrome then
                frame.__lhChrome = true
                if frame.titleBar and NS.Skin and NS.Skin.TitleBar then
                    NS.Skin.TitleBar(frame.titleBar, { text = frame.title })
                end
                if NS.Browser and NS.Browser.ApplySkin then NS.Browser:ApplySkin(frame, nil, { noTopBar = true }) end
            end
            if NS.Browser and NS.Browser.MasterChrome then NS.FadeRest(frame, (select(2, NS.Browser:MasterChrome()))) end
        end,
        -- "Export first" on the ledger reset prompt: once the modal closes, ask again.
        onHide = function()
            if NS._ledgerResetAfterExport then
                NS._ledgerResetAfterExport = nil
                if NS.OfferLedgerReset then NS.OfferLedgerReset() end
            end
        end,
        -- The export flow's one line (debug-logging-§8): which data set and format, how big the
        -- text was. Never the text itself.
        onExport = function(info)
            if NS.State.debug and NS.Debug then
                NS.Debug("UI", "export %s: data set=%s, %d chars", tostring(info.format),
                    tostring(info.dataset), info.chars or 0)
            end
        end,
        -- The stepped build (ExportWindow 3, LibKa0s#159): a step that lands while the addon is stood
        -- down drops the build, as a cancel does, and the build's Stepper writes its TIMING lines to
        -- the gated debug sink, as every other stepper here does (NS.NewStepper).
        lifecycle = NS.Lifecycle,
        debug     = function(tag, message) if NS.Debug then NS.Debug(tag, message) end end,
    })
end

--- Apply the stored Tool window scale to every library window of this addon that is built (LibKa0s#167).
function NS.RefreshToolScale()
    if W and type(W.RefreshToolScale) == "function" then W.RefreshToolScale(addonName) end
end

--- One line chart, or nil when the library is absent.
---
--- The Timeline tab's whole drawing surface (modules/Timeline.lua): series as Line regions over a
--- time axis, a dashed marker, dashed ranges and a hover crosshair that reports the nearest x
--- index. Leased here, behind the same named seam as the dropdown, for the reason the header gives:
--- one file leases LibKa0s-Widgets-1.0.
---
--- The caller's opts are COPIED, as NS.MakeReorderPool's are: a host hoists its opts to a file
--- constant, and the default face below must not be written into it.
---
--- NIL IS A REAL ANSWER. The Timeline refuses to draw and says why through NS.LIBKA0S_MISSING
--- rather than building a pane with no chart in it.
---
--- @param parent table  the frame to parent it to
--- @param opts table    onHover / formatY / formatX / font (see LibKa0s docs/api/Widgets/version-12.1.4.1-docs.md)
--- @return table|nil    the library's chart frame
function NS.MakeLineChart(parent, opts)
    if not (W and W.LineChart) then return nil end
    local o = {}
    for k, v in pairs(opts or {}) do o[k] = v end
    o.font = o.font or "GameFontDisableSmall"
    -- The skin owner (LibKa0s-Widgets-1.0's line chart, minor 4): the axes, grid, crosshair, marker
    -- and tick labels follow this addon's skin, and a switch re-renders the chart with its data.
    -- The series colors are the host's (modules/TimelineModel.lua, from the skin too) and win.
    o.owner = addonName
    return W.LineChart(parent, o)
end

--- The chart's published chrome (its paddings), or nil when the chart is absent. Read by a host that
--- lines a decoration up with the plot while the chart has no plot rect to ask (a cleared chart).
---
--- @return table|nil    LibKa0s's LINE_CHART table
function NS.LineChartChrome()
    return (W and W.LineChart) and W.LINE_CHART or nil
end

--- One autocomplete list under a search EditBox, or nil when the library is absent.
---
--- The browser's shared Search box wears it on every tab (modules/BrowserFilterBar.lua): a list in
--- the box's own gray skin, hung directly under it and as wide as it, so it follows the box through
--- every FB-1 relayout with no handler of its own. What the rows say and what a pick does belong to
--- the active tab (B:Suggest / B:PickSuggestion in modules/BrowserViews.lua).
---
--- The caller's opts are COPIED, as NS.MakeLineChart's are.
---
--- NIL IS A REAL ANSWER: the box keeps filtering, it just offers no list.
---
--- @param editBox table  the EditBox to hang the list from (its scripts are hooked, never replaced)
--- @param opts table     provider / onPick / maxRows (see LibKa0s docs/api/Widgets/version-12.1.4.2.1-docs.md)
--- @return table|nil     the library's autocomplete handle
function NS.MakeAutocomplete(editBox, opts)
  if not (W and W.Autocomplete) then return nil end
  local o = {}
  for k, v in pairs(opts or {}) do o[k] = v end
  o.owner = addonName
  return W.Autocomplete(editBox, o)
end

--- A mode strip, or nil when the library (or its TestStrip) is absent.
---
--- LibKa0s#48 / LootHistory#36: a band with the info mark saying the rows under it are not the
--- player's live history, in the library's test flavor (amber) or, from Widgets minor 14
--- (LibKa0s v1.76.0), its simulation flavor (cyan, `kind = "sim"`). Born hidden; modules/Browser.lua
--- builds one of each kind, hooks a per-kind tooltip and shows the one whose mode is on. The `info`
--- art is resolved here, once, like the dropdown's chevron, which is why `info` is on this addon's
--- `LibKa0s icons:` line.
---
--- `dock` is the strip's docking (Widgets minor 27; preview-mode's *Where the strip sits*, standard
--- v2.110.0): `{ titleBar, window, onOffset }` docks it directly under that title bar, full width
--- (`dock = "title"`), and the library places it again on every show, hide and resize. The host
--- never anchors it: it moves everything below the title bar down by `strip:BodyOffset()`, told
--- through `onOffset` on each show and hide. With no `dock` the strip is unanchored (minor 26's).
---
--- NIL IS A REAL ANSWER: no strip, no body offset, and the title badge marks the mode instead.
---
--- @param parent table  the frame to parent it to
--- @param text string   the localized line, set once at birth
--- @param kind string|nil  "test" (the default) or "sim"; the library maps anything else to "test"
--- @param dock table|nil  { titleBar, window, onOffset, onEnd } for `dock = "title"`; `onEnd` (optional)
---                      is a test strip's end, the history part's when absent (#50, F68)
--- @return table|nil    the library's strip, with `strip.text` and `strip.kind` (and, docked,
---                      `strip:BodyOffset()` and `strip:Place()`)
function NS.MakeTestStrip(parent, text, kind, dock)
  if not (W and W.TestStrip) then return nil end
  -- sim / onEnd (LibKa0s Widgets minor 21, SF-F1): the strip's right-click menu ends the mode.
  local isSim = kind == "sim"
  local opts = { text = text, icon = NS.Icon and NS.Icon("info"), kind = kind,
    owner = addonName, sim = isSim and NS.Sim or nil,
    onEnd = (not isSim) and ((type(dock) == "table" and dock.onEnd)
      or function() NS.BrowserTable:SetTestMode(false) end) or nil }
  if type(dock) == "table" and dock.titleBar then
    opts.dock, opts.titleBar, opts.window, opts.onOffset = "title", dock.titleBar, dock.window, dock.onOffset
  end
  local strip = W.TestStrip(parent, opts)
  -- The end the right-click menu runs, kept on the strip so a caller (and the suite) can reach it.
  if strip then strip.onEnd = opts.onEnd end
  return strip
end

-- What a footer measures with no library: Widgets minor 27's published figures, so a degraded
-- window lays its panes out the same (it draws no hairline).
local FOOTER_FALLBACK = { HEIGHT = 24, PAD = 8, GRIP = 22 }

--- The window footer's height (W.FOOTER.HEIGHT, 24, skin-invariant; standalone-windows' *Window
--- chrome geometry*), read where the library publishes it, else the figure it publishes.
---
--- @return number
function NS.FooterHeight()
  local F = W and W.FOOTER
  return (type(F) == "table" and F.HEIGHT) or FOOTER_FALLBACK.HEIGHT
end

-- The degraded footer: a bare FOOTER.HEIGHT frame across the window's bottom edge with the two
-- lines W.Footer would lay, and the same SetLeft / SetRight; no hairline, no skin.
local function bareFooter(parent, opts)
  local F = FOOTER_FALLBACK
  local foot = CreateFrame("Frame", nil, parent)
  foot:SetHeight(F.HEIGHT)
  foot:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
  foot:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
  foot.left = foot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  foot.left:SetPoint("LEFT", foot, "LEFT", F.PAD, 0)
  foot.left:SetJustifyH("LEFT")
  foot.right = foot:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  foot.right:SetPoint("RIGHT", foot, "RIGHT", -(opts.grip and F.GRIP or F.PAD), 0)
  foot.right:SetJustifyH("RIGHT")
  foot.marks = {}
  foot.SetLeft = function(self, text) self.left:SetText(type(text) == "string" and text or "") end
  foot.SetRight = function(self, text) self.right:SetText(type(text) == "string" and text or "") end
  foot:SetLeft(opts.left)
  foot:SetRight(opts.right)
  return foot
end

--- A window footer (the library's W.Footer, Widgets minor 27; standalone-windows' *The footer*,
--- standard v2.110.0): no fill, a hairline in the skin's `divider` along its top, FOOTER.HEIGHT tall
--- across `parent`'s bottom edge, born shown, its `left` and `right` lines in `text.muted`, painted
--- for this addon's skin owner. With no library (or a Widgets shell older than minor 27) the bare
--- footer above stands in, so the window keeps its lines.
---
--- @param parent table  the frame whose bottom edge it spans
--- @param opts table|nil  W.Footer's opts (left, right, marks, grip, resize, inset); `owner` is always this addon
--- @return table  the footer, with `foot.left`, `foot.right`, `foot:SetLeft`, `foot:SetRight`
function NS.MakeFooter(parent, opts)
  local o = {}
  for k, v in pairs(opts or {}) do o[k] = v end
  if not (W and type(W.Footer) == "function") then return bareFooter(parent, o) end
  o.owner = addonName
  return W.Footer(parent, o)
end

--- A window's title-bar marks (the library's W.HeaderButtons, WidgetsHeader minor 1; standalone-windows'
--- *Title-bar controls*, standard v2.113.0, LibKa0s#86): right-aligned, left to right `spec.extras`,
--- settings, close. `owner` is always this addon's folder, which is also the launcher descriptor's
--- `name` (core/LauncherSetup.lua), so the settings mark's click reaches the opener the launcher
--- registered for it (Core.OpenSettings). `spec.makeClose` is the host's close factory (this addon's
--- one wrapper, B:MakeCloseButton). Answers nil with no library (or a Widgets older than v1.105.0),
--- and the caller builds its close alone, as before.
---
--- @param bar table   the title bar the marks sit on
--- @param spec table  W.HeaderButtons' spec (close, makeClose, settings, companion, extras, frame, ...)
--- @return table|nil  W.HeaderButtons' answer: { close, settings, extras, order, offsets, right, optOut }
function NS.MakeHeaderButtons(bar, spec)
  if not (W and type(W.HeaderButtons) == "function") then return nil end
  local o = {}
  for k, v in pairs(spec or {}) do o[k] = v end
  o.owner = addonName
  return W.HeaderButtons(bar, o)
end

--- A window's fold to its title bar (the library's W.Fold, WidgetsHeader minor 5, LibKa0s#137;
--- standalone-windows *The minimize mark*, standard v2.132.0; MIN-LH). Collapses `frame` to its
--- header and back: the body and the grip hidden folded, shown expanded, and `spec.onFold` laying
--- what is the window's own. Answers nil with no library (or a Widgets without `Fold`), and the
--- window then has no fold and no minimize mark.
---
--- The spec's `owner` defaults to this addon's folder (FF-3): the fold's mode marker (`spec.marker`,
--- WidgetsHeader minor 6) paints its word in this addon's skin strip colors.
---
--- @param frame table  the window
--- @param spec table   W.Fold's spec (header, body, grip, get, set, host, resize, onFold, marker, ...)
--- @return table|nil  the fold: IsFolded, Apply, Set, Toggle, Attach, ExpandedHeight, RefreshMarker,
---                    Marker, MarkerShown
function NS.MakeFold(frame, spec)
  if not (W and type(W.Fold) == "function") then return nil end
  local o = {}
  for k, v in pairs(spec or {}) do o[k] = v end
  if o.owner == nil then o.owner = addonName end
  return W.Fold(frame, o)
end

-- ── The fade (LibKa0s#98; LibKa0s v1.134.0, WidgetsFade 1; standard v2.133.0) ───────────────────
--
-- standalone-windows *Fading in and out*: every window this addon builds fades in on show and out
-- on hide, through the library's one fader, at the profile's General > Window settings
-- (`settings.windowFade`: fade, fadeIn, fadeOut; options-ui-§24; `toolScale` beside them is the size of the
-- library's own windows, LibKa0s#167, which the library reads from the same table). Every show and every hide of a
-- routed window goes through these seams, never a bare frame:Show() (a plain Show during a fade-out
-- is invisible to the fader, which then still hides the frame), and a toggle reads NS.FadeShown,
-- the LOGICAL state: false from the moment a fade-out starts, so a second press reverses it (C5).
-- The library's own windows (the debug console, the export modal, the sim step panel, the icon
-- browser) fade on their own and read the same config through NS.RegisterFade. With no library each
-- seam is the plain Show, Hide or IsShown.
--
-- No frame here is secure or protected, so every one fades both ways (C4 leaves nothing to gate).
-- The master opacity (General > Master controls, B:ApplyChrome) is a resting alpha: NS.FadeRest
-- hands it to the window's fader, so a fade-in ends at the player's opacity and a later fade never
-- puts back a stale one.

--- The profile's fade table (`settings.windowFade`), or nil before the store exists (the fader then
--- reads its defaults: on, 0.2 s, 0.2 s).
local function fadeSource()
  local p = NS.db and NS.db.profile
  local s = p and p.settings
  return s and s.windowFade or nil
end

--- Register this addon's fade settings with the fader (OnInitialize, after NS:InitDB). The source
--- is a function, read at every show and hide, so a settings write or a profile switch needs nothing
--- more. Answers whether the library took it.
function NS.RegisterFade()
  if not (W and type(W.RegisterFade) == "function") then return false end
  W.RegisterFade(addonName, fadeSource)
  return true
end

--- Show `f` with a fade-in (or reverse its fade-out). Without the library, f:Show().
function NS.FadeShow(f)
  if not f then return end
  if W and type(W.FadeShow) == "function" then return W.FadeShow(f, addonName) end
  f:Show()
end

--- Hide `f` with a fade-out (or reverse its fade-in); the real Hide, and with it OnHide, runs when
--- the fade ends. Without the library, f:Hide().
function NS.FadeHide(f)
  if not f then return end
  if W and type(W.FadeHide) == "function" then return W.FadeHide(f, addonName) end
  f:Hide()
end

--- Whether `f` is shown LOGICALLY: shown and not fading out. Without the library (or a fader),
--- f:IsShown().
function NS.FadeShown(f)
  if not f then return false end
  if W and type(W.FadeShown) == "function" then return W.FadeShown(f) == true end
  return f:IsShown() == true
end

--- Put opacity `a` on `f` as its resting alpha: the fader's, when `f` has one (a fade-in ends at it
--- and a fade under way is not jolted), else the frame's own alpha.
function NS.FadeRest(f, a)
  if not f then return end
  local fd = W and type(W.FaderOf) == "function" and W.FaderOf(f) or nil
  if fd then
    fd:SetRestingAlpha(a)
    if not fd:IsFading() and not f:IsShown() then f:SetAlpha(a) end
    return
  end
  f:SetAlpha(a)
end
