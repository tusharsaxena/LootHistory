-- tests/test_panel_tooltip.lua: the Tooltip page's segment editor and icon picker (#34b, D32; spec
-- docs/superpowers/specs/2026-11-28-34b-tooltip-config-design.md 2.1 and 2.2): settings/PanelTooltip.lua's
-- reorder rows over the three whole-value rows, and core/IconBrowserSetup.lua's seam over
-- LibKa0s-IconBrowser-1.0. Runs after the panel suites, which register and first show the page;
-- every case puts the stored rows back and leaves the page on its General tab, hidden.

local T = _G.LH_TEST
local NS, mocks = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse

local S = dofile("tests/panel_support.lua")
local show, clickTab, homeTab, findByLabel = S.show, S.clickTab, S.homeTab, S.findByLabel

local C = NS.Constants
local CONT = C.Container
local TT = NS.TooltipPage
local PATHS = { "segments", "hidden", "icons", "iconColors", "enabled", "containers", "iconSize" }

local function panel() return mocks.__subcategories["Tooltip"] end
local function tip() return NS.db.profile.settings.tooltip end

--- Show the page on its Containers tab, run `fn(widgets, ctx)`, then put the rows back, the browser
--- closed, the page on General and hidden.
--- The kit's mock AceGUI keeps every widget it ever made in AceGUI.__created, and each render of the
--- Containers tab adds its rows' worth: kept, they took the run past the leak gate (testing-§15).
--- Each case trims the list back to the length it found (tests/test_panel_toast_layout.lua's shape).
--- The editor's held widgets (the boxes, Choose icon... buttons and swatches) stay alive on the rows.
local AceGUI = mocks.__libs["AceGUI-3.0"]

local function onContainers(fn)
  local mark = #AceGUI.__created
  local saved = {}
  for _, k in ipairs(PATHS) do saved[k] = NS.Util.DeepCopy(tip()[k]) end
  show(panel())
  local ctx = TT.ctx
  local widgets = clickTab(panel(), ctx, 2)
  local ok, err = pcall(fn, widgets, ctx)
  TT.CancelBrowser()
  for _, k in ipairs(PATHS) do NS.Schema:Set("settings.tooltip." .. k, saved[k]) end
  homeTab(ctx)
  panel():Hide()
  for i = #AceGUI.__created, mark + 1, -1 do AceGUI.__created[i] = nil end
  if not ok then error(err, 0) end
end

--- Run `fn(picker)` with a stand-in for Blizzard's ColorPickerFrame whose Hide fires its OnHide, as
--- the client's does (the library's note of the picker's owner clears there).
-- ONE picker for the whole suite, as the client has one ColorPickerFrame: since OptionsIconChooser
-- minor 2 (LibKa0s v1.129.0, LIB-QCS-15) the library hooks the picker's OnHide once, on the first
-- picker it sees, so a fresh mock per case would never clear the library's note of its owner.
local sharedPicker
local function withPicker(fn)
  local had = rawget(mocks, "ColorPickerFrame")
  local picker = sharedPicker
  if not picker then
    picker = mocks.CreateFrame("Frame")
    rawset(picker, "Hide", function(self)
      local was = self.__shown
      self.__shown = false
      if was then self:__fire("OnHide") end
      return self
    end)
    sharedPicker = picker
  end
  picker:Hide()
  mocks.ColorPickerFrame = picker
  local ok, err = pcall(fn, picker)
  mocks.ColorPickerFrame = had
  if not ok then error(err, 0) end
end

-- The rows repainted, so each chooser's preview holds what the stored rows draw now.
local function recordIcons(ctx) TT._paintSegments(ctx) end

--- The texture a row's chooser preview draws: the library's Icon widget keeps SetImage's arguments.
local function iconShown(r)
  local image = r.chooser and r.chooser.preview.image
  return type(image) == "table" and image[1] or nil
end

-- The pooled list's shown handles (LibKa0s#161: each row frame carries its own, hidden when inert).
local function handlesShown(list)
  local n = 0
  for _, f in ipairs(list.frames) do if f:IsShown() and f.handle and f.handle:IsShown() then n = n + 1 end end
  return n
end

local function rowFor(ctx, c)
  for _, r in ipairs(ctx._segRows) do
    if r._c == c then return r end
  end
end

local function shownOrder(ctx)
  local out = {}
  for i, r in ipairs(ctx._segRows) do out[i] = r._c end
  return table.concat(out, ",")
end

--- Count SETTINGS_CHANGED "tooltip" while `fn` runs.
local function tooltipSends(fn)
  local n, real = 0, NS.bus.SendMessage
  NS.bus.SendMessage = function(self, msg, reason, ...)
    if msg == NS.MSG.SETTINGS_CHANGED and reason == "tooltip" then n = n + 1 end
    return real(self, msg, reason, ...)
  end
  local ok, err = pcall(fn)
  NS.bus.SendMessage = real
  if not ok then error(err, 0) end
  return n
end

-- ── the seam ─────────────────────────────────────────────────────────────────────────────────

test("IconBrowser seam: NS.IconBrowserLib is the library's major, and degrades to a stub with no New", function()
  -- spec 2.2, A8: Quick Comms' seam shape. red under: a seam that resolves another name, or a
  -- degraded stub carrying a New that the editor would call.
  assertEqual(NS.IconBrowserLib, mocks.LibStub("LibKa0s-IconBrowser-1.0", true))
  assertEqual(type(NS.IconBrowserLib.New), "function")
  local degraded = dofile("tests/degraded_env.lua")()
  assertEqual(type(degraded.IconBrowserLib), "table", "a stub on a degraded install")
  assertEqual(degraded.IconBrowserLib.New, nil, "with no New: no browser, and the icon buttons say why")
end)

-- ── the editor ───────────────────────────────────────────────────────────────────────────────

-- The rows this client draws (#45, F53): every container on Retail, all but the warband bank on WoW
-- Forever, which has none (C.FEATURE.warbandBank).
local ROWS = T.forever and 5 or 6
local DEFAULT_ROWS = T.forever and "bags,equipped,bank,mail,auctions" or "bags,equipped,bank,tabs,mail,auctions"

test("Tooltip editor: one row per container this client has, in the stored order, atop the Containers tab", function()
  -- spec 2.1 and F22: [handle] [shown] [name] [icon] [Choose icon...] [clear] [swatch], one row per
  -- container this client has (#45, F53: no Warband bank row on WoW Forever). red under: the editor
  -- drawn below the rows (an afterGroup hook), a row per drawn container only, the rows out of the
  -- stored order, or a disabled Warband bank row drawn on Forever.
  onContainers(function(widgets, ctx)
    assertEqual(#ctx._segRows, ROWS, "one row per container this client has")
    assertEqual(shownOrder(ctx), table.concat(TT.ShownOrder(), ","), "the stored order")
    assertEqual(shownOrder(ctx), DEFAULT_ROWS, "D29's listing by default (A11)")
    assertEqual(table.concat(TT.Order(), ","), "bags,equipped,bank,tabs,mail,auctions",
      "the stored order keeps the warband bank on both clients")
    local intro, size
    for i, w in ipairs(widgets) do
      if w.type == "Label" and type(w.text) == "string" and w.text:find("drag it by the handle", 1, true) then
        intro = intro or i
      end
      if w == findByLabel(widgets, "Icon size (px)") then size = i end
    end
    assertTrue(intro ~= nil and size ~= nil and intro < size, "the editor opens the tab, above Icon size")
    local r = rowFor(ctx, CONT.MAIL)
    assertEqual(r.name.__text, "Mail")
    recordIcons(ctx)
    assertEqual(iconShown(r), C.TIP_ICONS[CONT.MAIL], "the D29 default icon")
    assertEqual(r.check.value, true, "shown by default")
    assertEqual(#ctx._segList.rows, ROWS, "every row registered with the reorder list")
    assertEqual(handlesShown(ctx._segList), ROWS, "a handle on every row")
  end)
end)

test("Tooltip editor: a drag is one splice of the whole order, one write, and it repaints", function()
  -- spec 2.1: onMove(from, to) writes segments whole through Schema:Set. red under: a run of
  -- swaps (several writes), a write of the drawn order only, or no repaint.
  onContainers(function(_, ctx)
    local n = tooltipSends(function() ctx._segList.onMove(1, 4) end)
    assertEqual(n, 1, "one SETTINGS_CHANGED")
    if T.forever then
      assertEqual(shownOrder(ctx), "equipped,bank,mail,bags,auctions", "Forever: the drag moved among the shown rows")
      assertEqual(table.concat(tip().segments, ","), "equipped,bank,tabs,mail,bags,auctions",
        "and the warband bank kept its place after Bank")
    else
      assertEqual(table.concat(tip().segments, ","), "equipped,bank,tabs,bags,mail,auctions")
      assertEqual(shownOrder(ctx), "equipped,bank,tabs,bags,mail,auctions", "the rows repainted")
    end
    assertEqual(NS.HoldingsTip.ORDER[1], CONT.EQUIPPED, "the block draws the new order")
    assertFalse(TT.MoveSegment(2, 2), "a drop in place writes nothing")
    assertFalse(TT.MoveSegment(0, 9), "nor an index off the list")
    assertFalse(TT.MoveSegment(1, ROWS + 1), "nor a drop past the last shown row")
  end)
end)

test("Tooltip editor: a drag on WoW Forever keeps the warband bank beside its stored neighbors (F53)", function()
  -- #45, F53: the stored order holds the warband bank on both clients. A drag of the shown row
  -- before it carries no warband entry along: it stays after the row stored before it, or, when that
  -- row is the one dragged, before the row stored after it. red under: a shown index used as a stored
  -- index, the warband entry dropped from the store, or one moved with the dragged row.
  onContainers(function(_, ctx)
    if not T.forever then
      TT.MoveSegment(3, 1)
      assertEqual(table.concat(tip().segments, ","), "bank,bags,equipped,tabs,mail,auctions", "Retail: the plain splice")
      return
    end
    TT.MoveSegment(3, 1)   -- Bank, the warband bank's predecessor, to the top
    assertEqual(shownOrder(ctx), "bank,bags,equipped,mail,auctions")
    assertEqual(table.concat(tip().segments, ","), "bank,bags,equipped,tabs,mail,auctions",
      "the warband bank stays before Mail")
    TT.MoveSegment(5, 1)   -- Auctions to the top
    assertEqual(table.concat(tip().segments, ","), "auctions,bank,bags,equipped,tabs,mail",
      "after Equipped, which did not move")
    NS.Schema:Set("settings.tooltip.segments", { "tabs", "bags", "equipped", "bank", "mail", "auctions" })
    TT.MoveSegment(2, 3)   -- first in the store: it stays before the row stored after it
    assertEqual(table.concat(tip().segments, ","), "tabs,bags,bank,equipped,mail,auctions", "before Bags")
    TT.MoveSegment(1, 3)   -- that row dragged, with none before: it keeps its stored index
    assertEqual(table.concat(tip().segments, ","), "tabs,bank,equipped,bags,mail,auctions", "still first")
  end)
end)

test("Tooltip editor: the shown box writes hidden whole, inverted, and the block leaves it out", function()
  onContainers(function(_, ctx)
    local r = rowFor(ctx, CONT.BANK)
    r.check:__fire("OnValueChanged", false)
    assertEqual(tip().hidden[CONT.BANK], true, "stored as hidden")
    assertEqual(r.check.value, false, "the box repainted")
    for _, c in ipairs(NS.HoldingsTip.ORDER) do assertTrue(c ~= CONT.BANK, "not drawn") end
    r.check:__fire("OnValueChanged", true)
    assertEqual(tip().hidden[CONT.BANK], nil, "shown is stored as no entry")
  end)
end)

test("Tooltip editor: a pick, and the row's reset mark puts the D29 default back", function()
  -- spec 2.1: the reset mark is disabled while the default is in use. red under: a reset that
  -- writes the default's path (the mark would then never disable), or a mark live on a default.
  onContainers(function(_, ctx)
    recordIcons(ctx)
    local r = rowFor(ctx, CONT.BAGS)
    assertTrue(r.chooser.clear.disabled, "the default is in use")
    assertTrue(TT.SetIcon(CONT.BAGS, 133784))
    assertEqual(tip().icons[CONT.BAGS], 133784)
    assertEqual(iconShown(r), 133784, "the button previews the pick")
    assertFalse(r.chooser.clear.disabled, "a pick can be reset")
    r.chooser.clear:__fire("OnClick")
    assertEqual(tip().icons[CONT.BAGS], nil, "the pick is gone")
    assertEqual(iconShown(r), C.TIP_ICONS[CONT.BAGS])
    assertTrue(r.chooser.clear.disabled)
    TT.SetIcon(CONT.BAGS, C.TIP_ICONS[CONT.BAGS])
    assertEqual(tip().icons[CONT.BAGS], nil, "picking the default stores none")
  end)
end)

test("Tooltip editor: the icon preview follows Icon size, kept between 12 and 24 px", function()
  onContainers(function(_, ctx)
    local function sized() return rowFor(ctx, CONT.MAIL).chooser.preview.imageSize[1] end
    NS.Schema:Set("settings.tooltip.iconSize", 8)
    TT._paintSegments(ctx)
    assertEqual(sized(), 12, "never smaller than 12")
    NS.Schema:Set("settings.tooltip.iconSize", 20)
    TT._paintSegments(ctx)
    assertEqual(sized(), 20)
    NS.Schema:Set("settings.tooltip.iconSize", 99)
    TT._paintSegments(ctx)
    assertEqual(sized(), 24, "never larger than 24")
  end)
end)

test("Tooltip editor: a repaint binds the pooled rows again and makes none (LibKa0s#161)", function()
  -- red under: a list made per repaint (a new set of frames each time), or a repaint that skips rows.
  onContainers(function(_, ctx)
    local list = ctx._segList
    local s = list:Stats()
    TT._paintSegments(ctx)
    assertTrue(ctx._segList == list, "the same list")
    assertEqual(list:Stats().built, s.built, "no row made")
    assertEqual(list:Stats().binds, s.binds + ROWS, "every row bound again")
  end)
end)

test("Tooltip editor: under the breakdown off, every control grays and nothing can be dragged", function()
  -- options-ui-§22, spec 2.3: the editor needs the block and the breakdown. red under: a live box,
  -- icon or handle on a grayed tab, or a reason that names the wrong parent.
  onContainers(function(_, ctx)
    NS.Schema:Set("settings.tooltip.containers", false)
    TT._paintSegments(ctx)
    local r = rowFor(ctx, CONT.BAGS)
    assertTrue(r.check.disabled, "the box grays")
    assertTrue(r.chooser.preview.disabled, "the icon button grays")
    assertEqual(handlesShown(ctx._segList), 0, "no handle")
    assertEqual(#ctx._segList.rows, ROWS, "the boxes stay")
    assertEqual(select(2, TT._iconState(CONT.BAGS)), "Needs Show the per-container breakdown (Tooltip > General).")
    assertEqual(TT._rowReason(CONT.BAGS), NS.SchemaTooltip.NEEDS_BREAKDOWN_TAB, "the schema's own clause")
    NS.Schema:Set("settings.tooltip.containers", true)
    NS.Schema:Set("settings.tooltip.enabled", false)
    assertEqual(TT._rowReason(CONT.BAGS), "Needs Show holdings in tooltips (Tooltip > General).")
    assertEqual(TT._rowReason(CONT.BAGS), NS.SchemaTooltip.NEEDS_ENABLED_TAB, "the schema's own clause")
    NS.Schema:Set("settings.tooltip.enabled", true)
    TT._paintSegments(ctx)
    assertFalse(rowFor(ctx, CONT.BAGS).check.disabled, "live again")
  end)
end)

test("Tooltip editor: the warband bank's row is live on Retail and left out on WoW Forever (F53)", function()
  -- #45, F53: Forever draws only the containers it has; the stored order still holds the warband
  -- bank, so one profile keeps one order on both clients. red under: a disabled row drawn on Forever,
  -- a browser opened for a container with no row, or a Retail row grayed.
  onContainers(function(_, ctx)
    local r = rowFor(ctx, CONT.TABS)
    if T.forever then
      assertEqual(r, nil, "Forever: no Warband bank row")
      assertFalse(TT.PickIcon(CONT.TABS), "Forever: the browser does not open for it")
      for _, slot in ipairs(ctx._segRows) do assertFalse(slot.check.disabled, "every drawn row is live") end
    else
      assertTrue(r ~= nil, "Retail: the row is drawn")
      assertFalse(r.check.disabled, "Retail: live")
    end
    assertEqual(TT._rowReason(CONT.TABS), nil, "no client reason left on any row")
  end)
end)

test("Tooltip editor: a skin switch repaints the rows through the skin seam", function()
  -- red under: the editor's NS.Skin.OnLooksChanged subscription missing (skinning-§9), so a shown
  -- row keeps the colors of the skin it was painted in.
  onContainers(function(_, ctx)
    local r = rowFor(ctx, CONT.BAGS)
    rawset(r.name, "__color", nil)
    local ok, err = pcall(function()
      local skins = mocks.LibStub("LibKa0s-Skin-1.0"):Skins()
      NS.ApplySkinChoice("ka0s", skins[1].key); NS.ApplySkinChoice("ka0s", skins[2].key)
      assertTrue(rawget(r.name, "__color") ~= nil, "the row's name was painted again")
    end)
    NS.ApplySkinChoice()
    if not ok then error(err, 0) end
  end)
end)

test("Tooltip editor: every row's tooltip names the container and what it counts", function()
  onContainers(function(_, ctx)
    local r = rowFor(ctx, CONT.AUCTIONS)
    local seen, real = nil, NS.Compat.ShowTextTooltip
    NS.Compat.ShowTextTooltip = function(owner, title, body) seen = { owner, title, body } end
    r.hit:__fire("OnEnter")
    NS.Compat.ShowTextTooltip = real
    assertEqual(seen[1], r.hit, "owned by the cell, through the Compat body placement")
    assertEqual(seen[2], "Auctions")
    assertEqual(seen[3], TT.COUNTS[CONT.AUCTIONS])
  end)
end)

-- ── the icon picker ──────────────────────────────────────────────────────────────────────────

test("Tooltip picker: a default opens on Game icons' items, and Choose writes the pick", function()
  -- spec 2.2, A7. red under: the browser opening on Markers with nothing selected, or Choose writing
  -- nothing.
  onContainers(function(_, ctx)
    recordIcons(ctx)
    assertTrue(TT.PickIcon(CONT.MAIL), "opens")
    local b = TT.Browser()
    assertTrue(b:IsOpen())
    local st = b:State()
    assertEqual(st.tab, "game", "the Game icons tab")
    assertEqual(st.filter, "items", "on its items")
    assertEqual(st.owner, CONT.MAIL, "opened for this container")
    b:Select(133784)
    local n = tooltipSends(function() assertTrue(b:Choose()) end)
    assertEqual(n, 1, "one write (no color to drop)")
    assertEqual(tip().icons[CONT.MAIL], 133784, "the pick is stored")
    assertEqual(iconShown(rowFor(ctx, CONT.MAIL)), 133784, "and previewed")
    assertFalse(b:IsOpen(), "Choose closes it")
    assertTrue(TT.PickIcon(CONT.MAIL))
    assertEqual(b:State().selected, 133784, "a stored texture id opens selected, on the tab that owns it")
    b:Cancel()
    assertEqual(tip().icons[CONT.MAIL], 133784, "Cancel writes nothing")
  end)
end)

test("Tooltip picker: leaving the page or the Containers tab closes the browser, as Cancel", function()
  onContainers(function(_, ctx)
    local b = TT.Browser()
    assertTrue(TT.PickIcon(CONT.BAGS))
    panel():__fire("OnHide")
    assertFalse(b:IsOpen(), "the page's hide cancels")
    assertTrue(TT.PickIcon(CONT.BAGS))
    homeTab(ctx)
    assertFalse(b:IsOpen(), "leaving the Containers tab cancels")
    clickTab(panel(), ctx, 2)
  end)
end)

test("Tooltip picker: the addon's stand-down closes the browser and refuses it until the stand-up", function()
  -- spec 2.2: the stand-down calls StandDown and StandUp (core/LifecycleSetup.lua). red under: a
  -- missing step (the browser stays open), or an icon button live while the browser refuses.
  onContainers(function()
    local b = TT.Browser()
    assertTrue(TT.PickIcon(CONT.BAGS))
    NS.Schema:Set("settings.enabled", false)
    local ok, err = pcall(function()
      assertFalse(b:IsOpen(), "the stand-down closed it")
      assertFalse(TT.PickIcon(CONT.BAGS), "and it refuses an Open")
      local live, why = TT._iconState(CONT.BAGS)
      assertFalse(live, "the icon button grays")
      assertEqual(why, NS.RefusalLine(), "and says why")
    end)
    NS.Schema:Set("settings.enabled", true)
    if not ok then error(err, 0) end
    assertTrue((TT._iconState(CONT.BAGS)), "live after the stand-up")
    assertTrue(TT.PickIcon(CONT.BAGS), "and it opens again")
  end)
end)

test("Tooltip picker: the browser is the IconBrowser lease's, and a profile change closes it (RV124A-LH)", function()
  -- IconBrowser minor 3's IB.Lease is the page's seam: one browser built on the first ask, closed on
  -- the stand-down and on an AceDB profile change, copy or reset. The page's own hide and tab change
  -- already canceled; a profile switched by slash while Containers stays up did not. red under: the
  -- retired build-once locals (the switch leaves the browser open over the new profile's icons).
  onContainers(function()
    local b = TT.Browser()
    assertTrue(b ~= nil and TT.Browser() == b, "one browser, built on the first ask")
    assertTrue(TT.PickIcon(CONT.BAGS))
    assertTrue(b:IsOpen())
    local db = NS.db
    local ok, err = pcall(function()
      db:SetProfile("RV124A-LH")
      assertFalse(b:IsOpen(), "the profile switch closed the browser, as Cancel")
    end)
    db:SetProfile("Default")
    db:DeleteProfile("RV124A-LH")
    if not ok then error(err, 0) end
  end)
end)

test("Tooltip picker: the icon browser's title bar reads the bare name, Loot History (WT-LH, review)", function()
  onContainers(function()
    local lease = TT.Lease()
    assertTrue(lease ~= nil and type(lease.spec) == "table", "the page's one lease")
    -- red under: the lease titled with NS.BRAND, so the browser read "Ka0s Loot History"
    assertEqual(lease.spec.title, "Loot History")
    assertEqual(lease.spec.title, NS.BRAND_SHORT, "the one plain-name constant")
  end)
end)

test("Tooltip picker: without the IconBrowser major the icon buttons gray and say the library is missing", function()
  onContainers(function(_, ctx)
    local real = NS.IconBrowserLib
    NS.IconBrowserLib = {}
    local ok, err = pcall(function()
      local live, why = TT._iconState(CONT.BAGS)
      assertFalse(live)
      assertEqual(why, NS.LIBKA0S_MISSING)
      TT._paintSegments(ctx)
      assertTrue(rowFor(ctx, CONT.BAGS).chooser.preview.disabled)
      assertFalse(rowFor(ctx, CONT.BAGS).check.disabled, "the rows still show and hide")
    end)
    NS.IconBrowserLib = real
    TT._paintSegments(ctx)
    if not ok then error(err, 0) end
  end)
end)

-- ── the row's chooser (O.IconChooser, IC-LH; feedback round F22's run of controls) ───────────

local function glyph(name) return NS.Icon(name) end

test("Tooltip editor: each row's chooser is the library's O.IconChooser on the page's lease, laid out icon, Choose icon..., clear, swatch (IC-LH)", function()
  -- Owner ruling (IC-LH): each container row hosts O.IconChooser bound to the page's icon and color
  -- reads and writes, with the IconBrowser lease. red under: a hand-made cell back on the row, a
  -- chooser on a lease of its own (a second browser), the library's "Icon" label drawn on the row,
  -- or a run of controls out of order.
  onContainers(function(_, ctx)
    local r = rowFor(ctx, CONT.BAGS)
    local h = r.chooser
    assertTrue(h ~= nil and h.row ~= nil, "the library's handle on the row")
    assertEqual(r.icon, nil, "no hand-made icon button")
    assertEqual(r.reset, nil, "no hand-made clear mark")
    assertTrue(r.spec.lease ~= nil, "the spec carries the page's lease")
    assertTrue(TT.PickIcon(CONT.BAGS))
    assertTrue(r.spec.lease:Browser() == TT.Browser(), "the page's lease: one browser")
    TT.CancelBrowser()
    local kids = h.row.children
    assertEqual(kids[1], h.preview, "the icon first")
    assertEqual(kids[3], h.choose, "Choose icon... after the gap")
    assertEqual(kids[4], h.clear, "the clear mark right after it")
    assertEqual(kids[5], h.swatch, "then the swatch")
    assertEqual(h.choose.text, "Choose icon\226\128\166", "this addon's word")
    assertEqual(h.swatch.labelText, "Icon color")
    assertEqual(h.swatch.hasAlpha, false, "no opacity: a glyph's color only")
    assertTrue(h.label.__released == true, "the library's Icon label is not drawn: the row's name is the label")
    assertEqual(h.row.width, TT._CHOOSER_W, "at the chooser's width")
    assertTrue(TT._COL.name < TT._COL.icon, "after the name")
  end)
end)

test("Tooltip editor: each render puts a fresh chooser on every row and gives the last one back (IC-LH)", function()
  -- red under: choosers stacked on a row render after render, or one left out of AceGUI's pool.
  onContainers(function(_, ctx)
    local before = rowFor(ctx, CONT.BAGS).chooser
    TT._render(ctx)
    local after = rowFor(ctx, CONT.BAGS).chooser
    assertTrue(after ~= nil and after ~= before, "a fresh chooser")
    assertTrue(before.row.__released == true, "the last one released")
    TT._releaseChoosers(ctx)
    assertEqual(rowFor(ctx, CONT.BAGS).chooser, nil)
    assertTrue(after.row.__released == true)
    TT._render(ctx)
  end)
end)

test("Tooltip editor: Choose icon... opens the same browser the icon does, for the row's container (F22)", function()
  -- red under: a button wired to another container (the slot repainted under it), or a second
  -- browser.
  onContainers(function(_, ctx)
    local b = TT.Browser()
    local r = rowFor(ctx, CONT.MAIL)
    r.chooser.choose:__fire("OnClick")
    assertTrue(b:IsOpen(), "Choose icon... opens it")
    assertEqual(b:State().owner, CONT.MAIL)
    assertEqual(b:State().tab, "game", "a default opens on Game icons")
    b:Cancel()
    r.chooser.preview:__fire("OnClick")
    assertTrue(b:IsOpen() and b:State().owner == CONT.MAIL, "and clicking the icon still does")
    assertTrue(TT.Browser() == b, "one browser")
    b:Cancel()
    ctx._segList.onMove(5, 1)   -- mail to the top: the slot that drew it now draws another
    r = rowFor(ctx, CONT.MAIL)
    r.chooser.choose:__fire("OnClick")
    assertEqual(b:State().owner, CONT.MAIL, "the moved slot opens for mail")
    b:Select(133784)
    assertTrue(b:Choose())
    assertEqual(tip().icons[CONT.MAIL], 133784, "and writes mail")
    NS.Schema:Set("settings.tooltip.containers", false)
    TT._paintSegments(ctx)
    assertTrue(rowFor(ctx, CONT.MAIL).chooser.choose.disabled, "grayed with the breakdown off")
    NS.Schema:Set("settings.tooltip.containers", true)
    TT._paintSegments(ctx)
    assertFalse(rowFor(ctx, CONT.MAIL).chooser.choose.disabled, "live again")
  end)
end)

test("Tooltip editor: in combat the chooser refuses the browser and every write (IC-LH)", function()
  -- The library's combat refusal (O.__combatRefused), new with the adoption. red under: a browser
  -- opened or a pick, clear or color written from a page the combat lock covers.
  onContainers(function(_, ctx)
    TT.SetIcon(CONT.BAGS, glyph("star"))
    local r = rowFor(ctx, CONT.BAGS)
    local h = r.chooser
    local b = TT.Browser()
    local real = mocks.InCombatLockdown
    mocks.InCombatLockdown = function() return true end
    local ok, err = pcall(function()
      h.choose:__fire("OnClick")
      assertFalse(b:IsOpen(), "the browser stays shut")
      assertFalse(h.Clear(), "the clear is refused")
      assertEqual(tip().icons[CONT.BAGS], glyph("star"), "the pick is kept")
      h.swatch:__fire("OnValueChanged", 0, 1, 0, 1)
      assertEqual(tip().iconColors[CONT.BAGS], nil, "no color written")
    end)
    mocks.InCombatLockdown = real
    if not ok then error(err, 0) end
    TT._paintSegments(ctx)
  end)
end)

test("Tooltip picker: the Glyphs tab is offered with its set filter, swatch and search, and Choose stores a glyph's color (F22)", function()
  -- red under: Glyphs still hidden (spec A6 retired), the color dropped on Choose, or the browser
  -- reopening a glyph without its stored color.
  onContainers(function()
    assertTrue(TT.PickIcon(CONT.BAGS))
    local b = TT.Browser()
    local keys = {}
    for _, tab in ipairs(b.tabs) do keys[tab.key] = tab end
    assertTrue(keys.glyphs ~= nil, "the Glyphs tab")
    assertTrue(keys.glyphs.swatch == true, "with the color swatch")
    b:SetTab("glyphs")
    assertEqual(b:State().tab, "glyphs")
    local w = b:Widgets()
    assertTrue(w.sets ~= nil and w.swatch ~= nil and w.search ~= nil, "the set filter, the swatch and the search")
    b:SetSearch("star")
    assertTrue(b:State().count > 0, "the search narrows the glyphs")
    b:SetSearch("")
    b:Select(glyph("star"))
    b:SetColor("ff8000")
    assertTrue(b:Choose())
    assertEqual(tip().icons[CONT.BAGS], glyph("star"), "the glyph is stored")
    assertEqual(tip().iconColors[CONT.BAGS], "ff8000", "with its color")
    assertTrue(NS.HoldingsTip._icons[CONT.BAGS]:find(":255:128:0|t", 1, true) ~= nil, "the block draws it tinted")
    assertTrue(TT.PickIcon(CONT.BAGS))
    assertEqual(b:State().selected, glyph("star"), "a stored glyph opens selected")
    assertEqual(b:State().color, "ff8000", "in its stored color")
    b:Select(133784)
    assertTrue(b:Choose())
    assertEqual(tip().icons[CONT.BAGS], 133784)
    assertEqual(tip().iconColors[CONT.BAGS], nil, "a game icon drops the color: it takes none")
  end)
end)

test("Tooltip editor: the swatch is live only on a glyph and writes its color; white is none (F22)", function()
  -- red under: a swatch live on an item icon (whose art takes no tint), a color written for one, or
  -- white stored as a color.
  onContainers(function(_, ctx)
    local r = rowFor(ctx, CONT.BANK)
    assertTrue(r.chooser.swatch.disabled, "the default item icon takes no color")
    assertFalse(TT.SetColor(CONT.BANK, "ff0000"), "refused on an item icon")
    assertEqual(tip().iconColors[CONT.BANK], nil)
    TT.SetIcon(CONT.BANK, glyph("star"))
    local sw = rowFor(ctx, CONT.BANK).chooser.swatch
    assertFalse(sw.disabled, "a glyph takes a color")
    local n = tooltipSends(function() sw:__fire("OnValueChanged", 0, 1, 0, 1) end)
    assertEqual(n, 1, "one write per moved color")
    assertEqual(tip().iconColors[CONT.BANK], "00ff00")
    assertEqual(sw.color.g, 1, "the swatch shows it")
    n = tooltipSends(function() sw:__fire("OnValueConfirmed", 0, 1, 0, 1) end)
    assertEqual(n, 0, "an unmoved color writes nothing")
    sw:__fire("OnValueConfirmed", 1, 1, 1, 1)
    assertEqual(tip().iconColors[CONT.BANK], nil, "white is none")
    NS.Schema:Set("settings.tooltip.containers", false)
    TT._paintSegments(ctx)
    assertTrue(rowFor(ctx, CONT.BANK).chooser.swatch.disabled, "grayed with the breakdown off")
    NS.Schema:Set("settings.tooltip.containers", true)
  end)
end)

test("Tooltip editor: the clear mark puts back the default Blizzard icon and drops the color (F22)", function()
  -- red under: a second clear control beside the old reset mark, a clear that keeps the color, or
  -- the preview left tinted on the item icon it went back to.
  onContainers(function(_, ctx)
    recordIcons(ctx)
    TT.SetIcon(CONT.MAIL, glyph("star"), "3366ff")
    local r = rowFor(ctx, CONT.MAIL)
    assertEqual(iconShown(r), glyph("star"))
    assertFalse(r.chooser.clear.disabled, "a pick can be cleared")
    r.chooser.clear:__fire("OnClick")
    assertEqual(tip().icons[CONT.MAIL], nil, "back to the default")
    assertEqual(tip().iconColors[CONT.MAIL], nil, "and no color")
    assertEqual(iconShown(r), C.TIP_ICONS[CONT.MAIL])
    assertTrue(r.chooser.clear.disabled, "idle at the default")
    assertTrue(r.chooser.swatch.disabled, "the item icon takes no color")
  end)
end)

test("Tooltip page: the swatch's color picker goes with its chooser (IC-LH)", function()
  -- The library's swatch notes the click that left Blizzard's non-modal picker shown and hides it
  -- on its release; the page releases the rows' choosers on every render. The kit's AceGUI forgets
  -- a released group's children rather than releasing them, so the swatch's own release is fired
  -- after the row's, as the client's AceGUI does. red under: a chooser never given back (its picker
  -- left up driving the next owner of the swatch).
  withPicker(function(picker)
    onContainers(function(_, ctx)
      TT.SetIcon(CONT.BAGS, glyph("star"))
      local h = rowFor(ctx, CONT.BAGS).chooser
      picker:Show()
      h.swatch.frame:__fire("OnClick")
      TT._render(ctx)
      assertTrue(h.row.__released == true, "the render gave the chooser back")
      h.swatch:__fire("OnRelease")
      assertFalse(picker:IsShown(), "and its swatch's release closed the picker")
    end)
  end)
end)

test("Tooltip page: the swatch's color picker closes with the page and on the stand-down (F22)", function()
  -- Neither releases a chooser, so the library's own release never runs. red under: Blizzard's
  -- non-modal picker left up after the page goes (or while the addon is stood down), still writing
  -- a color.
  withPicker(function(picker)
    onContainers(function(_, ctx)
      TT.SetIcon(CONT.BAGS, glyph("star"))
      local r = rowFor(ctx, CONT.BAGS)
      picker:Show()
      r.chooser.swatch.frame:__fire("OnClick")
      assertTrue(TT._pickerSlot() == r, "the page knows its row left the picker up")
      panel():__fire("OnHide")
      assertFalse(picker:IsShown(), "the page's hide closed it")
      assertEqual(TT._pickerSlot(), nil)
      picker:Show()
      r.chooser.swatch.frame:__fire("OnClick")
      NS.Schema:Set("settings.enabled", false)
      local shown = picker:IsShown()
      NS.Schema:Set("settings.enabled", true)
      assertFalse(shown, "the stand-down closed it")
    end)
  end)
end)

test("Tooltip editor: a drag closes the picker a moved slot's swatch left up, and no tick writes another container (IC-LH)", function()
  -- The picker is not modal, so a row can be dragged under it; the slot is repainted for another
  -- container without a new chooser. red under: the picker's ticks (or its Cancel's confirm of the
  -- old color) written onto the container that moved into the slot.
  withPicker(function(picker)
    onContainers(function(_, ctx)
      TT.SetIcon(CONT.BAGS, glyph("star"))
      TT.SetIcon(CONT.MAIL, glyph("star"), "3366ff")
      local r = rowFor(ctx, CONT.BAGS)
      local from, to
      for i, slot in ipairs(ctx._segRows) do
        if slot._c == CONT.MAIL then from = i end
        if slot == r then to = i end
      end
      picker:Show()
      r.chooser.swatch.frame:__fire("OnClick")
      ctx._segList.onMove(from, to)   -- mail into Bags' slot
      assertEqual(r._c, CONT.MAIL, "the slot now draws mail")
      assertFalse(picker:IsShown(), "the drag closed Bags' picker")
      local sw = r.chooser.swatch
      local n = tooltipSends(function()
        sw:__fire("OnValueChanged", 0, 1, 0, 1)
        sw:__fire("OnValueConfirmed", 1, 1, 1, 1)
      end)
      assertEqual(n, 0, "a late tick writes nothing")
      assertEqual(tip().iconColors[CONT.MAIL], "3366ff", "mail keeps its color")
      assertEqual(tip().iconColors[CONT.BAGS], nil, "and Bags keeps none")
      picker:Show()
      sw.frame:__fire("OnClick")
      sw:__fire("OnValueChanged", 0, 1, 0, 1)
      assertEqual(tip().iconColors[CONT.MAIL], "00ff00", "a click on the moved slot writes mail")
    end)
  end)
end)

test("Tooltip picker: a reorder while the browser is open closes it unwritten on Choose (IC-LH)", function()
  -- The browser's catcher blocks a drag, not a write by profile, slash or keybind. red under: the
  -- pick written onto the container that moved into the slot the browser was opened from.
  onContainers(function(_, ctx)
    local b = TT.Browser()
    local r = rowFor(ctx, CONT.BAGS)
    local at
    for i, slot in ipairs(ctx._segRows) do if slot == r then at = i end end
    assertTrue(TT.PickIcon(CONT.BAGS))
    assertTrue(TT.MoveSegment(at, at == 1 and 2 or 1), "a reorder as a slash write would")
    local other = r._c
    assertTrue(other ~= CONT.BAGS, "the slot now draws another container")
    b:Select(133784)
    assertFalse((b:Choose()), "Choose refuses")
    assertFalse(b:IsOpen(), "and closes the browser")
    assertEqual(tip().icons[other], nil, "the moved-in container is untouched")
    assertEqual(tip().icons[CONT.BAGS], nil, "and so is Bags")
  end)
end)

-- ── the chooser's controls, read through one seam (IC-LH characterization) ──────────────────
--
-- The row's four chooser controls by role, so the cases below pin what the player sees and reads
-- whoever owns the controls: the preview, Choose icon..., the clear mark and the Icon color swatch.
local function control(r, role)
  return r.chooser[role]
end

--- Whether a control is grayed: an AceGUI widget's SetDisabled, else a frame's SetEnabled.
local function grayed(w)
  if rawget(w, "callbacks") then return w.disabled == true end
  return not w:IsEnabled()
end

--- The hover a control shows through the Compat body placement: title, body.
local function hover(w)
  local seen, real = nil, NS.Compat.ShowTextTooltip
  NS.Compat.ShowTextTooltip = function(_, title, body) seen = { title, body } end
  local ok, err = pcall(function() w:__fire("OnEnter") end)
  NS.Compat.ShowTextTooltip = real
  if not ok then error(err, 0) end
  return seen and seen[1], seen and seen[2]
end

test("Tooltip editor: every chooser control's hover names it and says what a click does, or why not (IC-LH)", function()
  -- options-ui-§22: a grayed control says why. red under: a control whose hover drops the row's
  -- reason (the parent rows, the client's missing container) for the library's generic words, or
  -- a clear mark that stops saying the default is in use.
  onContainers(function(_, ctx)
    local r = rowFor(ctx, CONT.BAGS)
    local pick = select(2, TT._iconState(CONT.BAGS))
    local title, body = hover(control(r, "preview"))
    assertEqual(title, "Bags", "the preview names its container")
    assertEqual(body, pick)
    title, body = hover(control(r, "choose"))
    assertEqual(title, "Choose icon\226\128\166")
    assertEqual(body, pick)
    title, body = hover(control(r, "clear"))
    assertEqual(title, "Clear icon")
    assertEqual(body, "The default icon is in use.")
    title, body = hover(control(r, "swatch"))
    assertEqual(title, "Icon color")
    assertEqual(body, "The color this container's glyph is drawn in. Only a glyph takes a color; white is none.")
    TT.SetIcon(CONT.BAGS, 133784)
    r = rowFor(ctx, CONT.BAGS)
    assertEqual(select(2, hover(control(r, "clear"))),
      "Put back this container's default icon, the game's own, and drop its color.")
    NS.Schema:Set("settings.tooltip.containers", false)
    TT._paintSegments(ctx)
    r = rowFor(ctx, CONT.BAGS)
    for _, role in ipairs({ "preview", "choose", "clear", "swatch" }) do
      assertEqual(select(2, hover(control(r, role))), NS.SchemaTooltip.NEEDS_BREAKDOWN_TAB, role .. " says why")
      assertTrue(grayed(control(r, role)), role .. " grays")
    end
    NS.Schema:Set("settings.tooltip.containers", true)
  end)
end)

test("Tooltip editor: on the stand-down only the browser's openers gray; the clear and swatch stay live (IC-LH)", function()
  -- The stand-down refuses the browser, not the row's own writes. red under: a clear mark or a
  -- swatch grayed by the stand-down, or an opener left live while the browser refuses.
  onContainers(function(_, ctx)
    TT.SetIcon(CONT.MAIL, glyph("star"))
    NS.Schema:Set("settings.enabled", false)
    local ok, err = pcall(function()
      TT._paintSegments(ctx)
      local r = rowFor(ctx, CONT.MAIL)
      assertTrue(grayed(control(r, "preview")), "the preview grays")
      assertTrue(grayed(control(r, "choose")), "Choose icon... grays")
      assertFalse(grayed(control(r, "clear")), "the clear stays live on a pick")
      assertFalse(grayed(control(r, "swatch")), "the swatch stays live on a glyph")
      assertEqual(select(2, hover(control(r, "choose"))), NS.RefusalLine(), "and says why")
    end)
    NS.Schema:Set("settings.enabled", true)
    if not ok then error(err, 0) end
  end)
end)

test("Tooltip editor: a swatch tick on the stand-down keeps the browser's openers grayed (IC-LH)", function()
  -- The library's h.SetColor repaints the chooser from its own lock only, after spec.setColor; the
  -- slot repaints after it. red under: a written or combat-refused tick turning Choose icon... and
  -- the preview back on while the stand-down still refuses the browser.
  onContainers(function(_, ctx)
    TT.SetIcon(CONT.MAIL, glyph("star"))
    NS.Schema:Set("settings.enabled", false)
    local real = mocks.InCombatLockdown
    local ok, err = pcall(function()
      TT._paintSegments(ctx)
      local r = rowFor(ctx, CONT.MAIL)
      r.chooser.swatch:__fire("OnValueChanged", 0, 1, 0, 1)
      assertEqual(tip().iconColors[CONT.MAIL], "00ff00", "the tick is written")
      assertTrue(grayed(control(r, "preview")), "the preview stays grayed")
      assertTrue(grayed(control(r, "choose")), "Choose icon... stays grayed")
      assertFalse(grayed(control(r, "swatch")), "the swatch stays live")
      mocks.InCombatLockdown = function() return true end
      r.chooser.swatch:__fire("OnValueChanged", 1, 0, 0, 1)
      assertEqual(tip().iconColors[CONT.MAIL], "00ff00", "the combat tick is refused")
      assertTrue(grayed(control(r, "preview")), "the preview stays grayed after a refused tick")
      assertTrue(grayed(control(r, "choose")), "Choose icon... stays grayed after a refused tick")
    end)
    mocks.InCombatLockdown = real
    NS.Schema:Set("settings.enabled", true)
    if not ok then error(err, 0) end
  end)
end)

test("Schema: iconColors takes container -> rrggbb only", function()
  local V = NS.SchemaTooltip.ValidIconColors
  assertTrue(V({}))
  assertTrue(V({ bags = "ff8000" }))
  assertFalse(V({ bags = "FF8000" }), "lowercase, as the browser stores it")
  assertFalse(V({ bags = "#ff8000" }))
  assertFalse(V({ bags = true }))
  assertFalse(V({ nope = "ff8000" }), "a known container")
  assertFalse(V("ff8000"))
end)

--- F35: a note line never sits flush on the control below it: the child after each note Label is a
--- spacer of the library's ROW_VSPACER. Answers the notes checked.
local function notesSpaced(ctx, notes)
  local scroll = NS.Options.EnsureScroll(ctx)
  local kids, checked = scroll and scroll.children or {}, 0
  for i, w in ipairs(kids) do
    for _, text in ipairs(notes) do
      if w.text and w.text:find(text, 1, true) then
        local nxt = kids[i + 1]
        assertTrue(nxt ~= nil and nxt.height == NS.Options.ROW_VSPACER,
          "a ROW_VSPACER gap under the note: " .. text .. " (got " .. tostring(nxt and nxt.height) .. ")")
        checked = checked + 1
      end
    end
  end
  return checked
end

test("Tooltip page: the Containers note has the standard row gap under it (F35)", function()
  onContainers(function(_, ctx)
    assertEqual(notesSpaced(ctx, { "Tick a container to show it" }), 1, "the note found")
  end)
end)
