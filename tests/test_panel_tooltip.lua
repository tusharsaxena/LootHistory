-- tests/test_panel_tooltip.lua: the Tooltip page's segment editor and icon picker (#34b, D32; spec
-- docs/superpowers/specs/2026-11-28-34b-tooltip-config-design.md 2.1 and 2.2): settings/PanelTooltip.lua's
-- reorder rows over the three whole-value rows, and core/IconBrowserSetup.lua's seam over
-- LibKa0s-IconBrowser-1.0. Runs after the panel suites, which register and first show the page;
-- every case puts the stored rows back and leaves the page on its General tab, hidden.

local T = _G.LH_TEST
local NS, mocks = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local S = dofile("tests/panel_support.lua")
local show, clickTab, homeTab, findByLabel = S.show, S.clickTab, S.homeTab, S.findByLabel

local C = NS.Constants
local CONT = C.Container
local TT = NS.TooltipPage
local PATHS = { "segments", "hidden", "icons", "enabled", "containers", "iconSize" }

local function panel() return mocks.__subcategories["Tooltip"] end
local function tip() return NS.db.profile.settings.tooltip end

--- Show the page on its Containers tab, run `fn(widgets, ctx)`, then put the rows back, the browser
--- closed, the page on General and hidden.
local function onContainers(fn)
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
  if not ok then error(err, 0) end
end

-- The mock's textures are the frame they were made on, whose SetTexture records nothing: each row's
-- icon texture records what it is told, then the rows repaint.
local function recordIcons(ctx)
  for _, r in ipairs(ctx._segRows) do
    rawset(r.icon.tex, "SetTexture", function(self, v) rawset(self, "__icon", v); return self end)
  end
  TT._paintSegments(ctx)
end

local function iconShown(r) return rawget(r.icon.tex, "__icon") end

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

test("Tooltip editor: six rows in the stored order, at the top of the Containers tab", function()
  -- spec 2.1: [handle] [shown] [icon] [name] [reset], one row per container. red under: the editor
  -- drawn below the rows (an afterGroup hook), a row per drawn container only, or the rows out of
  -- the stored order.
  onContainers(function(widgets, ctx)
    assertEqual(#ctx._segRows, 6, "one row per container")
    assertEqual(shownOrder(ctx), table.concat(TT.Order(), ","), "the stored order")
    assertEqual(shownOrder(ctx), "bags,equipped,bank,tabs,mail,auctions", "D29's listing by default (A11)")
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
    assertEqual(#ctx._segList.rows, 6, "every row registered with the reorder list")
    assertEqual(#ctx._segList.handles, 6, "a handle on every row, Forever's warband row too")
  end)
end)

test("Tooltip editor: a drag is one splice of the whole order, one write, and it repaints", function()
  -- spec 2.1: onMove(from, to) writes segments whole through Schema:Set. red under: a run of
  -- swaps (several writes), a write of the drawn order only, or no repaint.
  onContainers(function(_, ctx)
    local n = tooltipSends(function() ctx._segList.onMove(1, 4) end)
    assertEqual(n, 1, "one SETTINGS_CHANGED")
    assertEqual(table.concat(tip().segments, ","), "equipped,bank,tabs,bags,mail,auctions")
    assertEqual(shownOrder(ctx), "equipped,bank,tabs,bags,mail,auctions", "the rows repainted")
    assertEqual(NS.HoldingsTip.ORDER[1], CONT.EQUIPPED, "the block draws the new order")
    assertFalse(TT.MoveSegment(2, 2), "a drop in place writes nothing")
    assertFalse(TT.MoveSegment(0, 9), "nor an index off the list")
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
    assertFalse(r.reset:IsEnabled(), "the default is in use")
    assertTrue(TT.SetIcon(CONT.BAGS, 133784))
    assertEqual(tip().icons[CONT.BAGS], 133784)
    assertEqual(iconShown(r), 133784, "the button previews the pick")
    assertTrue(r.reset:IsEnabled(), "a pick can be reset")
    r.reset:__fire("OnClick")
    assertEqual(tip().icons[CONT.BAGS], nil, "the pick is gone")
    assertEqual(iconShown(r), C.TIP_ICONS[CONT.BAGS])
    assertFalse(r.reset:IsEnabled())
    TT.SetIcon(CONT.BAGS, C.TIP_ICONS[CONT.BAGS])
    assertEqual(tip().icons[CONT.BAGS], nil, "picking the default stores none")
  end)
end)

test("Tooltip editor: the icon preview follows Icon size, kept between 12 and 24 px", function()
  onContainers(function(_, ctx)
    local r = rowFor(ctx, CONT.MAIL)
    local sized
    rawset(r.icon, "SetSize", function(self, w) sized = w; return self end)
    NS.Schema:Set("settings.tooltip.iconSize", 8)
    TT._paintSegments(ctx)
    assertEqual(sized, 12, "never smaller than 12")
    NS.Schema:Set("settings.tooltip.iconSize", 20)
    TT._paintSegments(ctx)
    assertEqual(sized, 20)
    rawset(r.icon, "SetSize", nil)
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
    assertFalse(r.icon:IsEnabled(), "the icon button grays")
    assertEqual(#ctx._segList.handles, 0, "no handle")
    assertEqual(#ctx._segList.rows, 6, "the boxes stay")
    assertEqual(select(2, TT._iconState(CONT.BAGS)), "Needs Show the per-container breakdown (Tooltip > General).")
    assertEqual(TT._rowReason(CONT.BAGS), NS.SchemaTooltip.NEEDS_BREAKDOWN_TAB, "the schema's own clause")
    NS.Schema:Set("settings.tooltip.containers", true)
    NS.Schema:Set("settings.tooltip.enabled", false)
    assertEqual(TT._rowReason(CONT.BAGS), "Needs Show holdings in item and currency tooltips.")
    assertEqual(TT._rowReason(CONT.BAGS), NS.SchemaTooltip.NEEDS_ENABLED, "the schema's own clause")
    NS.Schema:Set("settings.tooltip.enabled", true)
    TT._paintSegments(ctx)
    assertFalse(rowFor(ctx, CONT.BAGS).check.disabled, "live again")
  end)
end)

test("Tooltip editor: the warband bank's row is live on Retail and disabled with the reason on WoW Forever", function()
  -- spec 2: one profile keeps one order on both clients, so Forever shows the row, disabled.
  onContainers(function(_, ctx)
    local r = rowFor(ctx, CONT.TABS)
    assertTrue(r ~= nil, "the row is listed on both clients")
    if T.forever then
      assertTrue(r.check.disabled, "Forever: the box grays")
      assertFalse(r.icon:IsEnabled(), "Forever: no pick")
      assertTrue(TT._rowReason(CONT.TABS):find("no warband bank", 1, true) ~= nil, "and says why")
      assertFalse(TT.PickIcon(CONT.TABS), "Forever: the browser does not open for it")
    else
      assertFalse(r.check.disabled, "Retail: live")
      assertEqual(TT._rowReason(CONT.TABS), nil)
    end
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

test("Tooltip picker: a default opens on Game icons' items, Glyphs is not offered, and Choose writes the pick", function()
  -- spec 2.2, A6, A7. red under: the browser opening on Markers with nothing selected, a Glyphs tab
  -- whose cells this addon's pruned catalog leaves blank, or Choose writing nothing.
  onContainers(function(_, ctx)
    recordIcons(ctx)
    assertTrue(TT.PickIcon(CONT.MAIL), "opens")
    local b = TT.Browser()
    assertTrue(b:IsOpen())
    local st = b:State()
    assertEqual(st.tab, "game", "the Game icons tab")
    assertEqual(st.filter, "items", "on its items")
    assertEqual(st.owner, CONT.MAIL, "opened for this container")
    for _, tab in ipairs(b.tabs) do assertTrue(tab.key ~= "glyphs", "no Glyphs tab") end
    b:Select(133784)
    local n = tooltipSends(function() assertTrue(b:Choose()) end)
    assertEqual(n, 1, "one write")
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

test("Tooltip picker: without the IconBrowser major the icon buttons gray and say the library is missing", function()
  onContainers(function(_, ctx)
    local real = NS.IconBrowserLib
    NS.IconBrowserLib = {}
    local ok, err = pcall(function()
      local live, why = TT._iconState(CONT.BAGS)
      assertFalse(live)
      assertEqual(why, NS.LIBKA0S_MISSING)
      TT._paintSegments(ctx)
      assertFalse(rowFor(ctx, CONT.BAGS).icon:IsEnabled())
      assertFalse(rowFor(ctx, CONT.BAGS).check.disabled, "the rows still show and hide")
    end)
    NS.IconBrowserLib = real
    TT._paintSegments(ctx)
    if not ok then error(err, 0) end
  end)
end)
