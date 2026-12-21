-- tests/test_widgets.lua — the LibKa0s-Widgets-1.0 adoption.
--
-- WHY THIS IS ITS OWN SUITE. Every case here is about the WIDGET rather than about a filter: it
-- exists because this addon deleted ~200 lines of hand-rolled dropdown out of modules/Browser.lua
-- and now leases the same behavior from a vendored library shared with every other Ka0s addon. A
-- reader asking "did the adoption lose anything, and does the degraded install still come up?" has
-- one file to read. The FILTER behavior those dropdowns drive stays in tests/test_browser.lua.
--
-- THE ROWS ARE BUILT FOR REAL. LibKa0s v1.11.0 and v1.11.1 both shipped a crash on the very first
-- click of a dropdown -- `FontString:SetText(): Font not set`, out of a menu row whose glyph
-- FontString was created bare -- and 553 green library cases sailed straight over it because every
-- one of them seeded a stand-in row instead of letting the widget build one. So the cases below
-- fire the dropdown's real OnClick, let the library's own EnsureMenu/Populate/makeMenuRow run, and
-- read the painted row back out. tests/wow_mock.lua was made stricter in the same commit for the
-- same reason: a FontString there is a distinct object and raises on SetText until it has a face.
--
-- WHAT THIS SUITE COUPLES TO, DELIBERATELY. Reading a painted row back (`b.fs`, `b.glyph`, and the
-- menu's own `buttons` array) is not on the library's published surface, and it is the only way to
-- see what a real row build produced -- LibKa0s docs/api/Widgets/version-7-docs.md forbids a HOST from reading library
-- internals and notes that the library's own suite reads them anyway, because a suite pinning
-- behavior needs some seam to pin it through. This is that, one layer out. The line that matters is
-- kept elsewhere: no `__`-prefixed field is touched anywhere (bar the kit recorder `__madeLines`, which is mock state and not a library internal), nothing is ever WRITTEN onto a pooled
-- row, and no shipping file in modules/ or core/ reads any of this. If the library reshapes a row,
-- these cases are the ones to re-anchor -- and that is a cost this suite accepts to keep the first
-- click covered.

local T = _G.LH_TEST
local NS, Loader = T.NS, T.Loader
local test, assertEqual, assertTrue, assertFalse =
  T.test, T.assertEqual, T.assertTrue, T.assertFalse

local B = NS.Browser

-- ── reaching the library's process-wide popup ────────────────────────────────────────────────
--
-- The menu is a file-local singleton inside libs/LibKa0s/WidgetsDropdown.lua (Widgets.lua until
-- v1.91.0), parented to UIParent and deliberately unreachable from a host (that is the whole reason
-- CloseMenu exists). A suite still has to see it, so it is caught on the way past: CreateFrame is
-- wrapped for the duration of the click and the created frame that carries a `buttons` table is the
-- menu. Nothing is read off a ROW that the library did not paint onto it -- rows are pooled across
-- every dropdown in the process and stashing state on one is the documented way to corrupt another
-- addon's menu.
local function clickAndCaptureMenu(dd)
  local created = {}
  local stock = T.mocks.CreateFrame
  T.mocks.CreateFrame = function(...)
    local f = stock(...)
    created[#created + 1] = f
    return f
  end
  local ok, err = pcall(function() dd:__fire("OnClick") end)
  T.mocks.CreateFrame = stock
  if not ok then error(err, 0) end
  for _, f in ipairs(created) do
    if rawget(f, "buttons") then return f end
  end
  -- Built by an earlier case: the singleton survives, so find it through the dropdown's own click
  -- having repopulated it. Only the first case in the process ever creates it.
  return nil
end

-- The popup, captured once and remembered — every later click repopulates this same frame.
local MENU

local function menuFor(dd)
  local m = clickAndCaptureMenu(dd)
  MENU = m or MENU
  assertTrue(MENU ~= nil, "the library's popup menu was never created by a click")
  return MENU
end

local function rowTexts(m)
  local out = {}
  for i, b in ipairs(m.buttons) do out[i] = b.fs:GetText() end
  return out
end

local GOLD = { 1, 0.82, 0 }
local function isGold(fs)
  local c = fs.__color or {}
  return c[1] == GOLD[1] and c[2] == GOLD[2] and c[3] == GOLD[3]
end

local function newDropdown(width)
  local parent = T.mocks.CreateFrame("Frame")
  return NS.MakeDropdown(parent, width or 120)
end

-- ── the seam ─────────────────────────────────────────────────────────────────────────────────

test("Widgets: the seam builds a real library dropdown, art passed as parameters", function()
  local lib = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  assertTrue(lib ~= nil, "LibKa0s-Widgets-1.0 did not register")
  -- Re-pinned to 9 at the v1.24.0 re-vendor and to 10 at the v1.56.0 one, and the pin did its job
  -- three times now: the bump stops the suite and forces the re-read, which is the only reason this
  -- assertion exists.
  --
  -- Minor 8 added `ReorderList` and this addon did not call it. Minor 9 is the release this addon
  -- ADOPTS it in: the AH price tab's cascade is dragged now instead of clicked up and down
  -- (settings/Panel.lua, options-ui-§18), through the seam below. What minor 9 changes on top of 8
  -- is the chrome the widget owns -- `lib.ROW_BOX`, the bounded box behind every row, the `dimmed`
  -- variant for an inert one, and a `handleSize` default that moved 24 -> ROW_BOX.HANDLE_W. All
  -- three are read rather than restated here: core/WidgetsSetup.lua's NS.ReorderRowBox hands the
  -- table through and settings/Panel.lua reads HANDLE_W off it for the gutter.
  --
  -- Minor 10 (LibKa0s docs/api/Widgets/version-10.2-docs.md) moves two ReorderList internals: the
  -- drag poll runs on the library's own ghost frame, never on the row frame a host hands AddRow,
  -- and the insertion line comes from a per-drag free list instead of being cached on the
  -- container, so `Finish(container)` now returns nothing. Re-read against this addon: no row
  -- frame settings/Panel.lua builds sets an OnUpdate, its `list:Finish(hf)` discards the return,
  -- and no suite here fires a row frame's OnUpdate to drive a drag. Nothing to change; the drag
  -- itself is an in-client smoke.
  --
  -- Minor 11 (LibKa0s v1.64.0, docs/api/Widgets/version-11.3-docs.md) makes every CopyWindow
  -- resizable on both axes for the session (Core.MakeResizable's grip; the edit box re-widens on
  -- each resize, and the scroll frame's bottom inset moves from 10 to 18 px to clear the grip).
  -- Re-read against this addon: the export modal's CopyWindow descriptor keeps its width/height as
  -- the default, nothing here saves or reapplies a size, and no suite asserts the insets. Nothing
  -- to change; the resize itself is an in-client smoke.
  --
  -- `Dropdown` and `CloseMenu` are untouched across 7 through 11; `CopyWindow` is untouched across
  -- 7 through 10 and gains only the resize above at 11.
  --
  -- Minor 12 (LibKa0s v1.66.0, docs/api/Widgets/version-12.1.3-docs.md) moves ReorderList, ROW_BOX
  -- and their machinery unchanged into WidgetsReorder.lua (minor 1). No member, opts field or
  -- controller method moves, and Dropdown, CloseMenu and CopyWindow are untouched. Nothing to
  -- change; the drag-reorder itself is an in-client smoke.
  --
  -- Minor 13 (LibKa0s v1.75.0, docs/api/Widgets/version-13.1.4.3.2-docs.md) adds SearchBox,
  -- TestStrip and TEST_STRIP, and hoists the dropdown's skin literals into a file-local SKIN table
  -- with the same values (20px, the same fill and line colors). Dropdown, CloseMenu, CopyWindow and
  -- ReorderList keep every member and opts field. Nothing to change on the re-vendor; the two new
  -- widgets are adopted in their own commits.
  --
  -- Minor 14 (LibKa0s v1.76.0, docs/api/Widgets/version-14.1.4.3.2-docs.md) gives TestStrip an
  -- optional `kind` ("test", the default, or "sim" for the simulation cyan) and a read-only
  -- strip.kind. No member is added, and Dropdown, CloseMenu, CopyWindow, ReorderList, SearchBox and
  -- every existing TestStrip call are unchanged. Nothing to change on the re-vendor; the sim strip
  -- is adopted in its own commit (LH-10).
  --
  -- Minor 15 (LibKa0s v1.77.0, docs/api/Widgets/version-15.1.5.3.3-docs.md) clamps the dropdown
  -- menu to the screen (frame-layering-§4). No member or opts field moves; nothing to change here.
  --
  -- Minor 16 (LibKa0s v1.78.0, docs/api/Widgets/version-16.2.6.4.4.1-docs.md) gives Dropdown,
  -- SearchBox, TestStrip, Autocomplete, DragHandle, ReorderList and LineChart an optional `owner`
  -- (a registered skin owner paints through its facade) and peels CopyWindow into its own file. No
  -- member is added or removed, and an unregistered owner or none paints as minor 15 did; the
  -- owner is passed in its own commit when this addon adopts skins.
  --
  -- Minor 17 (LibKa0s v1.81.0, docs/api/Widgets/version-17.3.7.5.5.2-docs.md) paints an owned
  -- control's strings in the skin's face (so Ignore fonts reaches them) and adds `panel = true` for a
  -- control on its owner's settings page. No member is added or removed; this addon's dropdowns sit
  -- on its windows, never its settings panel, so none passes `panel`.
  --
  -- Minor 22 (LibKa0s v1.85.0 round 5 re-cut, R5-L5) adds `lib.IconText`, inline icon markup cropped
  -- by the icon rule. No member or opts field of Dropdown, CloseMenu or CopyWindow moves; this addon
  -- draws no icon markup through Widgets, so nothing to change here.
  --
  -- Minor 23 (LibKa0s v1.87.0, carried at v1.89.0) adds cascading `W.ContextMenu` rows (`submenu`,
  -- `radio`, `selected`, `opts.check`). A dropdown ignores all three and CloseMenu still closes every
  -- level; this addon opens no W.ContextMenu of its own, so nothing to change here.
  --
  -- Minor 24 (LibKa0s v1.90.0, SF1-L1) lays the dropdown's, search box's, menus' and autocomplete
  -- list's backdrop edge in physical pixels. No member, option or row field moves, and GetBackdrop
  -- answers the table as given, so nothing to change here.
  --
  -- Minor 26 (LibKa0s v1.91.0, FU-L2) moves Dropdown, ContextMenu and CloseMenu, unchanged, to
  -- WidgetsDropdown.lua. No member, option or row field moves, so nothing to change here.
  --
  -- Minor 27 (LibKa0s v1.103.0, carried at v1.105.0) adds `W.Footer`, `W.FOOTER` and the strip's
  -- docking, and v1.105.0 adds `W.HeaderButtons` and `W.Bar` in files of their own; WidgetsDropdown
  -- minor 2 (LibKa0s#92) opens an entry's tooltip beside its menu where it owned at ANCHOR_RIGHT on the
  -- row. No Dropdown, ContextMenu or CloseMenu member, option or row field moves, so nothing to change here.
  -- Minor 28 (LibKa0s v1.106.0, RangeMaster#17) guards the HUD dock's measurements; no member moves.
  -- Minor 29 (LibKa0s v1.107.0, LibKa0s#95) reads secret dock geometry as none; no member moves.
  -- Minor 30 (LibKa0s v1.108.0, LibKa0s#94 and #97) lays a footer's shown marks only, reports an
  -- owner-less widget to a registered sink, and WidgetsDropdown minor 3 tints a submenu arrow from
  -- the menu palette and measures no secret label. This addon passes `owner` on every widget, hides
  -- no footer mark and opens no submenu, so nothing to change here.
  -- Minor 32 (LibKa0s v1.129.0, LibKa0s#132) lets a host stop the pixel watch at its own frame
  -- (Core.PixelStop, Footer opts.pixelStopAt); this addon opts into neither, so nothing moves here.
  -- Minor 33 (LibKa0s v1.135.0, R8B-LK1) lets a Footer's right inset follow its resize grip's shown state;
  -- the History window's grip sits in its footer and now hides while locked, so the corner is given back
  -- then. No Dropdown, ContextMenu or CloseMenu member moves, so nothing to change here.
  -- Minor 34 (LibKa0s v1.137.0, LibKa0s#148) moves W.SearchBox into WidgetsSearchBox.lua (its clear mark and
  -- typing debounce live there); no Dropdown, ContextMenu or CloseMenu member moves, so nothing to change here.
  -- Minor 35 (LibKa0s v1.138.0, LibKa0s#161/#162) adds the pooled reorder list, IsDragging and W.VirtualBand beside
  -- the dropdown; no Dropdown, ContextMenu or CloseMenu member moves, so nothing to change here.
  assertEqual(lib.MODULES.Widgets, 35, "this adoption is written against Widgets minor 35 (v1.138.0; 35 added the reorder pool and band, not the dropdown)")
  local seen
  local stockDropdown = lib.Dropdown
  lib.Dropdown = function(parent, width, opts) seen = opts; return stockDropdown(parent, width, opts) end
  local dd = newDropdown(100)
  lib.Dropdown = stockDropdown
  assertTrue(dd ~= nil, "the seam must return the library's dropdown")
  assertEqual(seen.chevron, NS.Icon("chevron-down"), "the chevron is resolved host-side and passed")
  assertEqual(seen.check, NS.Icon("confirm"), "the multi-select tick is resolved host-side and passed")
  -- glyphFont is a PRECONDITION for a row carrying `glyph`, and a face nothing uses is noise.
  assertEqual(seen.glyphFont, nil,
    "no option this addon builds carries a glyph, so no monospace face may be passed")
end)

test("Widgets: no option table in this addon sets a glyph", function()
  -- The other half of the case above: the seam passing no face is only correct while this stays
  -- true. The class icon and the tick are inline texture markup, not monospace characters.
  for _, path in ipairs({ "modules/Browser.lua", "modules/BrowserFilterBar.lua", "modules/Export.lua",
                        "core/WidgetsSetup.lua" }) do
    local src = Loader.readFile(path)
    assertTrue(src:find("glyph%s*=") == nil,
      path .. " sets `glyph` on an option, which needs opts.glyphFont passed by the seam")
  end
end)

-- ── a real row build ─────────────────────────────────────────────────────────────────────────

test("Widgets: the first click builds real menu rows through the library's own makeMenuRow",
  function()
    local dd = newDropdown(120)
    dd:SetOptions({
      { value = "all", label = "Source: All" },
      { value = "KILL", label = "Creature" },
      { value = "AH", label = "Auction House", color = { 0.5, 0.6, 0.7 } },
    })
    dd:SetValue("KILL", "Creature")
    local m = menuFor(dd)
    assertEqual(#m.buttons, 3, "one pooled row per option")
    assertEqual(rowTexts(m)[1], "Source: All")
    assertEqual(rowTexts(m)[3], "Auction House")
    -- A row's label and its glyph are two FontStrings, not one object.
    assertTrue(m.buttons[1].fs ~= m.buttons[1].glyph, "label and glyph must be distinct FontStrings")
    -- The single-select row holding the current value is the gold one.
    assertTrue(isGold(m.buttons[2].fs), "the row holding _value is highlighted")
    assertFalse(isGold(m.buttons[1].fs))
    -- An unselected row keeps its own color.
    assertEqual(m.buttons[3].fs.__color[1], 0.5)
  end)

test("Widgets: a selected multi-select row is ticked and gold", function()
  local dd = newDropdown(100)
  dd:SetMulti(true)
  dd:SetOptions({
    { value = "all", label = "Quality: All" },
    { value = 4, label = "Epic" },
  })
  dd:SetSelected({ [4] = true })
  local m = menuFor(dd)
  assertTrue(isGold(m.buttons[2].fs), "a selected multi-select row is gold")
  assertTrue(rowTexts(m)[2]:find("|T", 1, true) == 1,
    "a selected multi-select row carries the tick markup ahead of its label: " .. rowTexts(m)[2])
  assertEqual(rowTexts(m)[1], "Quality: All", "an unselected row is the bare label")
end)

-- ── the two seams that came upstream from this addon ─────────────────────────────────────────

test("Widgets: the Character preset row lights up through its own isActive", function()
  local ck = NS.Util.PlayerKey()
  local dd = newDropdown(146)
  dd:SetMulti(true)
  dd:SetOptions({
    { value = "all", label = "Character: All" },
    { value = "current", label = "Character: Current",
      isActive = function(d)
        local sel = d._selected or {}
        if not sel[ck] then return false end
        for k in pairs(sel) do if k ~= ck then return false end end
        return true
      end },
    { value = ck, label = ck },
  })
  dd:SetSelected({ [ck] = true })
  local m = menuFor(dd)
  assertFalse(isGold(m.buttons[1].fs), "the All sentinel is not lit while something is selected")
  assertTrue(isGold(m.buttons[2].fs),
    "the preset row selects a value that is not its own, so only isActive can light it")
  assertEqual(dd.text:GetText(), "Character: Current",
    "an active preset's own label is the collapsed button's label")
end)

-- THE SELECTED ROW STANDS OFF (FB2-LH-01; LibKa0s v1.113.0, WidgetsDropdown 4; decision D3). The
-- owner, 2026-11-24: "Character dropdown - current character is not highlighted in gold. It uses the
-- skin color. - in this specific case, make the current selected always be a different color than
-- the other texts". The History window's real Character options (B._options.char(), the class-tinted
-- rows and the "Character: Current" preset) are opened in every shipped skin with only the current
-- player selected: the preset row and the selected character both paint the library's selected
-- color (W.SelectedColor), which differs from a plain row's and from the class color the selected
-- character would otherwise wear. Red under WidgetsDropdown 3 (v1.112.0), which has no
-- W.SelectedColor and painted Azeroth's selection in its accent, 16 ΔE00 off its body text. Then the
-- owner's ruling of 2026-11-24 on round 2 (FB2-LH-02, the re-cut v1.113.0): round 2 kept a skin's
-- accent where it stood 20 ΔE00 off the skin's text, so WoW Forever's default skin painted its tan;
-- "leave it as gold". The selection is now Ka0s Default's gold in every shipped skin, WoW Forever's
-- included, so the case also asserts gold on each one (no shipped skin's text sits under the floor
-- off the gold).
local function rgbOf(fs) local c = fs.__color or {}; return { c[1] or -1, c[2] or -1, c[3] or -1 } end
local function apart(a, b)
  return math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) > 0.15
end

test("Widgets: the Character menu's selected rows stand off plain rows in every skin (FB2-LH-01)", function()
  local Skin = T.mocks.LibStub("LibKa0s-Skin-1.0", true)
  local W = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  assertTrue(Skin ~= nil and W ~= nil and type(W.SelectedColor) == "function", "Skin and Widgets 4 vendored")
  local me = NS.Util.PlayerKey()
  local savedRecords = NS.State.testRecords
  local source, skin = Skin:GetChoice("LootHistory")
  NS.State.testRecords = {
    { ts = 1000, char = me, classFile = "MAGE", source = "VENDOR", itemName = "Robe", quality = 2 },
    { ts = 2000, char = "Alt-Realm", classFile = "WARRIOR", source = "KILL", itemName = "Axe", quality = 4 },
  }
  local ok, err = pcall(function()
    local walked = 0
    for _, def in ipairs(Skin:Skins()) do
      Skin:SetChoice("LootHistory", "ka0s", def.key)
      local opts = B._options.char()
      local at = {}
      for i, o in ipairs(opts) do at[o.value] = i end
      local dd = newDropdown(146)
      dd:SetMulti(true)
      dd:SetOptions(opts)
      dd:SetSelected({ [me] = true })
      local m = menuFor(dd)
      local sel = { W.SelectedColor("LootHistory") }
      local current, mine = rgbOf(m.buttons[at.current].fs), rgbOf(m.buttons[at[me]].fs)
      local plain, alt = rgbOf(m.buttons[at.all].fs), rgbOf(m.buttons[at["Alt-Realm"]].fs)
      local tag = tostring(def.key) .. ": "
      assertTrue(not apart(current, sel), tag .. "the Current preset paints the selected color")
      assertTrue(not apart(mine, sel), tag .. "the selected character paints the selected color")
      assertTrue(apart(current, plain), tag .. "the Current preset stands off the plain All row")
      assertTrue(apart(mine, rgbOf({ __color = opts[at[me]].color })),
        tag .. "the selection replaces the selected character's class color")
      assertTrue(not apart(alt, rgbOf({ __color = opts[at["Alt-Realm"]].color })),
        tag .. "an unselected character keeps its own class color")
      assertTrue(sel[1] == GOLD[1] and sel[2] == GOLD[2] and sel[3] == GOLD[3],
        tag .. "W.SelectedColor answers Ka0s Default's gold")
      assertTrue(isGold(m.buttons[at.current].fs), tag .. "the Current preset is gold")
      assertTrue(isGold(m.buttons[at[me]].fs), tag .. "the selected character is gold")
      walked = walked + 1
    end
    assertTrue(walked >= 9, "every shipped skin walked: " .. walked)
  end)
  Skin:SetChoice("LootHistory", source, skin)
  NS.State.testRecords = savedRecords
  if not ok then error(err, 0) end
end)

test("Widgets: the Character preset is a one-click 'only me', not a toggle of its own value",
  function()
    local ck = NS.Util.PlayerKey()
    local dd = newDropdown(146)
    dd:SetMulti(true)
    dd:SetOptions({ { value = "all", label = "Character: All" },
                    { value = "current", label = "Character: Current" } })
    dd.presets = { current = function(d) d._selected = { [ck] = true } end }
    dd:SetSelected({ ["Someone-Else"] = true })
    dd:ToggleSelected("current")
    assertEqual(dd._selected[ck], true, "the preset replaces the selection with the current player")
    assertEqual(dd._selected["Someone-Else"], nil, "and drops what was selected before")
    assertEqual(dd._selected.current, nil, "the preset's own value never enters the selection")
  end)

test("Widgets: a selected character with no option row still counts in the collapsed label",
  function()
    -- The option lists are data-driven, so a character with no rows in the current dataset is not
    -- offered. Minor 3 walked the options and asked which were selected, so such a value was
    -- invisible and the button read "Character: All" while the filter was still on.
    local dd = newDropdown(146)
    dd:SetMulti(true)
    dd:SetOptions({ { value = "all", label = "Character: All" },
                    { value = "Ka0z-Realm", label = "Ka0z-Realm" } })
    dd:SetSelected({ ["Ghost-Realm"] = true })
    assertEqual(dd.text:GetText(), "Ghost-Realm", "an off-list selection reads as its raw value")
    dd:SetSelected({ ["Ghost-Realm"] = true, ["Ka0z-Realm"] = true })
    assertEqual(dd.text:GetText(), "Character: 2 selected", "and it still counts")
  end)

-- ── the eleven live instances ───────────────────────────────────────────────────────────────────

test("Widgets: the filter bar builds all eleven of its dropdowns through the seam", function()
  -- COUNTING THE LIBRARY CALL IS THE WHOLE POINT. "Has a SetOptions method" was also true of the
  -- hand-rolled widget this adoption deleted, so shape alone pins nothing: the case only pins the
  -- SEAM if it can tell a library dropdown from a look-alike. So lib.Dropdown is wrapped for the
  -- duration of the build and every frame it returns is remembered by identity -- eleven calls (Min.
  -- time joined in R8-LH3), and each published field must be one the library itself handed back.
  local lib = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  local stock, built, n = lib.Dropdown, {}, 0
  lib.Dropdown = function(parent, width, opts)
    local f = stock(parent, width, opts)
    n = n + 1; built[f] = true
    return f
  end
  -- The whole singleton bar state is put back afterwards, not only the dropdowns.
  local KEYS = { "_dd", "_search", "_onSearchText", "_autocomplete", "_exportBtn", "_ddWidths", "_bar",
                 "_barCtl", "_barW", "_barKind", "_barHint", "_labelW" }
  local saved = {}
  for _, k in ipairs(KEYS) do saved[k] = B[k] end
  local bar = T.mocks.CreateFrame("Frame")
  local ok, err = pcall(function() B:BuildFilterBar(bar) end)
  lib.Dropdown = stock
  local dd = B._dd
  for _, k in ipairs(KEYS) do B[k] = saved[k] end
  if not ok then error(err, 0) end
  assertTrue(dd ~= nil, "the filter bar must build with the library present")
  assertEqual(n, 11, "the filter bar must build exactly eleven dropdowns through the library")
  for _, key in ipairs({ "group", "dir", "date", "bound", "quality", "type", "subtype",
                         "source", "zone", "char", "mintime" }) do
    assertTrue(type(dd[key]) == "table" and type(dd[key].SetOptions) == "function",
      "dd." .. key .. " is not a library dropdown")
    assertTrue(built[dd[key]] == true,
      "dd." .. key .. " was not built by LibKa0s-Widgets-1.0's own Dropdown")
  end
  assertFalse(dd.group.multi, "Group-by is single-select")
  for _, key in ipairs({ "dir", "bound", "quality", "type", "subtype", "source", "zone", "char" }) do
    assertEqual(dd[key].multi, true, "dd." .. key .. " must be multi-select")
  end
  assertTrue(dd.char.presets ~= nil and dd.char.presets.current ~= nil,
    "the Character dropdown carries the 'current' preset")
  assertFalse(dd.mintime.multi, "Min. time is single-select")
end)

test("Widgets: the Character options fold the class icon into the label, not into an icon field",
  function()
    -- `opt.icon` is NOT in the library and is deliberately not being added: inline |T…|t markup in
    -- a label is measured by the library's menuWidth, which is the supported way to put art on a
    -- row.
    local saved = NS.State.testRecords
    NS.State.testRecords = {
      { ts = 1, char = "Ka0z-Realm", classFile = "MAGE", source = "KILL", quality = 2 },
    }
    local opts = B._options.char()
    NS.State.testRecords = saved
    local row
    for _, o in ipairs(opts) do if o.value == "Ka0z-Realm" then row = o end end
    assertTrue(row ~= nil, "the fixture character must be offered")
    assertEqual(row.icon, nil, "no option may carry an `icon` field; the library has no such seam")
    assertTrue(row.label:find("|A", 1, true) ~= nil or row.label:find("|T", 1, true) ~= nil,
      "the class icon must be folded into the label markup: " .. tostring(row.label))
    assertTrue(row.label:find("Ka0z-Realm", 1, true) ~= nil, "and the name must still be there")
  end)

-- LH-14 (review F-001 / LH-R-01): characterization pins for the two Character-option builders in
-- modules/BrowserWidgets.lua (historyCharItems, holderCharItems), written before they were brought
-- under CCN 15. Every option is pinned whole -- value, label (icon markup folded in) and tint -- over
-- each branch: a row keyed by its holder vs its char, the Warband half of a move, a known class, an
-- unclassed row and a duplicate; on the holders side an entry with a class, one without, one with no
-- meta at all and the Warband.
local function charOptionLines(opts)
  local out = {}
  for i, o in ipairs(opts) do
    local c = o.color and string.format("%.2f,%.2f,%.2f", o.color[1], o.color[2], o.color[3]) or "-"
    out[i] = tostring(o.value) .. "|" .. tostring(o.label) .. "|" .. c
  end
  return table.concat(out, "\n")
end

local MAGE_ICON, WARRIOR_ICON = "|A:classicon-mage:14:14|a ", "|A:classicon-warrior:14:14|a "

test("Widgets: history Character options pin value, label and tint over every branch", function()
  local W = NS.Constants.WARBAND_HOLDER
  local saved = NS.State.testRecords
  NS.State.testRecords = {
    { ts = 1, char = "Ka0z-Realm", classFile = "MAGE", source = "KILL" },
    { ts = 2, char = "Ka0z-Realm", classFile = "MAGE", source = "VENDOR" },          -- duplicate
    { ts = 3, char = "Ka0z-Realm", holder = W, classFile = "MAGE", source = "WARBAND_DEPOSIT" },
    { ts = 4, char = "Nomad-Other", source = "AH" },                                  -- no class
    { ts = 5, char = "Alt-Realm", holder = "Alt-Realm", classFile = "WARRIOR", source = "KILL" },
  }
  local ok, got = pcall(function() return charOptionLines(B._options.char(nil)) end)
  NS.State.testRecords = saved
  if not ok then error(got, 0) end
  assertEqual(got, table.concat({
    "all|Character: All|-",
    "current|Character: Current|-",
    "Alt-Realm|" .. WARRIOR_ICON .. "Alt-Realm|0.78,0.61,0.43",
    "Ka0z-Realm|" .. MAGE_ICON .. "Ka0z-Realm|0.25,0.78,0.92",
    "Nomad-Other|Nomad-Other|-",
    W .. "|" .. NS.Constants.ACCOUNT.holder .. "|-",
  }, "\n"))
end)

test("Widgets: holders Character options pin value, label and tint over every branch", function()
  local W = NS.Constants.WARBAND_HOLDER
  local saved = NS.db.global.holdings
  NS.db.global.holdings = {
    ["Ka0z-Realm"] = { meta = { classFile = "MAGE" } },
    ["Bare-Realm"] = { meta = {} },
    ["Nometa-Realm"] = {},
    [W] = { meta = {} },
  }
  local ok, got = pcall(function() return charOptionLines(B._options.char("holders")) end)
  NS.db.global.holdings = saved
  if not ok then error(got, 0) end
  assertEqual(got, table.concat({
    "all|Character: All|-",
    "current|Character: Current|-",
    "Bare-Realm|Bare-Realm|-",
    "Ka0z-Realm|" .. MAGE_ICON .. "Ka0z-Realm|0.25,0.78,0.92",
    "Nometa-Realm|Nometa-Realm|-",
    W .. "|" .. NS.Constants.ACCOUNT.holder .. "|-",
  }, "\n"))
end)

-- ── CloseMenu from every non-click close path ────────────────────────────────────────────────

local function countingCloseMenu(fn)
  local lib = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  local stock, n = lib.CloseMenu, 0
  lib.CloseMenu = function() n = n + 1; return stock() end
  local ok, err = pcall(fn)
  lib.CloseMenu = stock
  if not ok then error(err, 0) end
  return n
end

test("Widgets: the History window's OnHide closes the shared popup", function()
  local win = B:GetWindow() or (function() B:Show(); B:Hide(); return B:GetWindow() end)()
  assertTrue(win ~= nil, "the browser window must be buildable headlessly")
  assertTrue(countingCloseMenu(function() win:__fire("OnHide") end) > 0,
    "OnHide must call CloseMenu -- this is the Escape/UISpecialFrames path")
end)

test("Widgets: Browser:Hide closes the shared popup", function()
  assertTrue(countingCloseMenu(function() B:Hide() end) > 0,
    "the slash-command close must call CloseMenu")
end)

test("Widgets: the export modal's close path closes the shared popup", function()
  -- LIVE BUG BEFORE THE ADOPTION: the modal's close button just called frame:Hide(), and the
  -- UISpecialFrames registration had no OnHide handler at all, so Escape out of the export window
  -- left the Data Set menu floating over the game with nothing left to hide it.
  local created = {}
  local stock = T.mocks.CreateFrame
  T.mocks.CreateFrame = function(...)
    local f = stock(...)
    created[#created + 1] = f
    return f
  end
  NS.Export:Open({ title = "Export History", providers = {}, csv = function() return "" end })
  T.mocks.CreateFrame = stock
  local modal
  for _, f in ipairs(created) do
    if f:GetScript("OnHide") then modal = f end
  end
  -- The modal is memoized for the session: an earlier suite (the reset prompt's "Export first"
  -- cases) may already have built it, in which case this Open created nothing to catch.
  if not modal and #created == 0 then modal = NS.Export:Window() end
  assertTrue(modal ~= nil, "the export modal must register an OnHide handler")
  assertTrue(countingCloseMenu(function() modal:__fire("OnHide") end) > 0,
    "the export modal's OnHide must call CloseMenu")
end)

test("Widgets: every frame that owns a dropdown sits below the menu's FULLSCREEN_DIALOG", function()
  -- The popup is at FULLSCREEN_DIALOG (it has had no click-catcher since Widgets minor 5). A host
  -- frame at or above that strata could draw over the menu it dropped (frame-layering-§1: a window
  -- that wants a pullout to open over it stays at or below FULLSCREEN). The two hosts read their
  -- strata from NS.Constants.LAYERS, so the tier is checked there and the call sites are checked
  -- to read it.
  local RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5,
                 FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
  local checked = 0
  -- The export modal is LibKa0s-Export-1.0's since LibKa0s v1.129.0: its strata is the descriptor's.
  local SITES = {
    ["modules/Browser.lua"] = { "WINDOW", "frame:SetFrameStrata(NS.Constants.LAYERS.STRATA.WINDOW)" },
    ["core/WidgetsSetup.lua"] = { "MODAL", "strata    = C.LAYERS.STRATA.MODAL" },
  }
  for path, site in pairs(SITES) do
    local key = site[1]
    local strata = NS.Constants.LAYERS.STRATA[key]
    assertTrue(Loader.readFile(path):find(site[2], 1, true) ~= nil,
      path .. " does not set its frame to LAYERS.STRATA." .. key)
    checked = checked + 1
    assertTrue(RANK[strata] ~= nil, key .. " names an unknown strata: " .. tostring(strata))
    assertTrue(RANK[strata] < RANK.FULLSCREEN_DIALOG,
      path .. " parks a dropdown host at " .. strata .. ", at or above the menu's strata")
  end
  assertTrue(checked >= 2, "the derivation found no strata calls and is asserting nothing")
end)

-- ── degraded: no library, no surface ─────────────────────────────────────────────────────────

local function loadDegraded()
  local mocks = dofile("tests/wow_mock.lua")()
  local lines = {}
  mocks.DEFAULT_CHAT_FRAME.AddMessage = function(_, line) lines[#lines + 1] = line end
  local ns = {}
  Loader.loadAll(Loader.tocFiles("LootHistory.toc"), ns, mocks)
  return ns, lines, mocks
end

test("degraded install: the dropdown seam answers nil and CloseMenu is a safe no-op", function()
  local ns = loadDegraded()
  assertEqual(ns.MakeDropdown(nil, 100), nil,
    "with no library the seam must answer nil, never a dead control that opens no menu")
  ns.CloseMenu()   -- must not raise: there is no library and so no menu to close
end)

test("degraded install: the filter bar refuses to draw and the browser still comes up", function()
  local ns, _, mocks = loadDegraded()
  ns:InitDB()
  ns.Browser:BuildFilterBar(mocks.CreateFrame("Frame"))
  assertEqual(ns.Browser._dd, nil, "no dropdowns means no _dd, which every reader already guards")
  -- The view/filter paths downstream of the bar all tolerate a nil _dd, so the addon still works.
  local v = ns.Browser:CaptureView()
  assertEqual(v.date, "all")
  ns.Browser:ApplyView(ns.Browser._stockView, "current")
  ns.Browser:Hide()
end)

test("degraded install: the export modal's refusal builds no frame, on the first Open or the tenth",
  function()
    -- The refusal deliberately memoizes nothing -- `frame` goes back to nil so a later /reload with
    -- the library present still builds a real modal. That is only free if the refusal is decided
    -- BEFORE anything is created: probing the seam by building the modal and throwing it away
    -- leaks a globally-named frame per Open call, unreachable and never collected, for as long as
    -- the player keeps clicking Export.
    local ns, _, mocks = loadDegraded()
    ns:InitDB()
    local stock, made = mocks.CreateFrame, 0
    mocks.CreateFrame = function(...) made = made + 1; return stock(...) end
    local ok, err = pcall(function()
      for _ = 1, 10 do
        ns.Export:Open({ title = "Export History", providers = {}, csv = function() return "" end })
      end
    end)
    mocks.CreateFrame = stock
    if not ok then error(err, 0) end
    assertEqual(made, 0, "a refused export modal must create no frames at all")
  end)

test("degraded install: the export modal refuses rather than calling methods on a nil dropdown",
  function()
    local ns, lines = loadDegraded()
    ns:InitDB()
    ns.Export:Open({ title = "Export History", providers = {}, csv = function() return "" end })
    local body = table.concat(lines, "\n")
    assertTrue(body:find(ns.LIBKA0S_MISSING, 1, true) ~= nil,
      "the refusal must be explained through the shared cause clause: " .. body)
  end)

-- ── the line chart seam (timeline ledger, Phase 3) ─────────────────────────────────────────────

test("seam: NS.MakeLineChart builds the library's chart and routes hover back to the host", function()
  local hovered = "unset"
  local c = NS.MakeLineChart(T.mocks.UIParent, { onHover = function(_, i) hovered = i end })
  assertTrue(c ~= nil, "the library is present in this run, so the seam must build")
  assertTrue(type(c.SetData) == "function" and type(c.Render) == "function")
  c:SetData({ xMin = 0, xMax = 100, series = { { points = { { x = 0, y = 1 }, { x = 100, y = 2 } } } },
    hoverXs = { 0, 100 } })
  c:Render(300, 150)
  c:HoverAtPixel(c:XToPixel(90))
  assertEqual(hovered, 2)
end)

test("seam: NS.MakeLineChart copies the host's opts rather than stamping them", function()
  local opts = { onHover = function() end }
  NS.MakeLineChart(T.mocks.UIParent, opts)
  assertEqual(opts.font, nil, "the seam's default face must not be written into the caller's table")
end)

test("seam: the chart draws Line regions, not textures", function()
  local c = NS.MakeLineChart(T.mocks.UIParent, {})
  c:SetData({ xMin = 0, xMax = 10, series = { { points = { { x = 0, y = 0 }, { x = 10, y = 1 } } } } })
  c:Render(300, 150)
  assertTrue(#c.__madeLines >= 3, "crosshair, axis and at least one segment, all Lines")
end)

-- ── the search box seam (LibKa0s#52, Widgets minor 13) ─────────────────────────────────────────
--
-- The filter bar's Search box is the library's W.SearchBox, leased through NS.MakeSearchBox, so it
-- wears the collection's gold focus line. These cases build a SCRATCH bar and put the window's
-- singleton bar state back afterwards, as tests/test_browser_filterbar.lua's withMeasuredBar does, and restore
-- the filter text the typing changed.

local BAR_KEYS = { "_dd", "_search", "_onSearchText", "_autocomplete", "_exportBtn", "_ddWidths", "_bar",
                   "_barCtl", "_barW" }

local function withScratchBar(fn, prep)
  local saved = {}
  for _, k in ipairs(BAR_KEYS) do saved[k] = B[k] end
  local text = B.activeFilter.text
  local undo = prep and prep()
  local ok, err = pcall(function()
    B:BuildFilterBar(T.mocks.CreateFrame("Frame"))
    fn(B._search)
  end)
  if undo then undo() end
  for _, k in ipairs(BAR_KEYS) do B[k] = saved[k] end
  B.activeFilter.text = text
  if not ok then error(err, 0) end
end

local function type_(box, text)
  box:SetText(text); box:__fire("OnTextChanged", true)
end

-- Since LibKa0s v1.137.0 (WidgetsSearchBox 1) the library SearchBox runs onChange 0.15 s after the
-- last typed key; W.SearchFlush runs the pending change now, as the timer would. The plain box of
-- the degraded path filters on every key and needs no flush.
local function typeSettled(box, text)
  type_(box, text)
  local W = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  W.SearchFlush(box)
end

local function spyBorder(box)
  local seen = {}
  rawset(box, "SetBackdropBorderColor", function(self, r, g, b, a) seen[#seen + 1] = { r, g, b, a }; return self end)
  return seen
end

test("search: the filter bar's search is the library SearchBox when Widgets is present", function()
  local lib = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  local stock, built, seenOpts = lib.SearchBox, {}, nil
  withScratchBar(function(box)
    assertTrue(built[box] == true, "B._search was not built by LibKa0s-Widgets-1.0's own SearchBox")
    assertEqual(box.hint:GetText(), "Search items…", "the hint is passed to the widget")
    assertEqual(seenOpts.icon, nil, "no icon is passed: the box draws none, so no declaration changes")
  end, function()
    lib.SearchBox = function(parent, width, opts)
      local f = stock(parent, width, opts)
      built[f], seenOpts = true, opts
      return f
    end
    return function() lib.SearchBox = stock end
  end)
end)

test("search: typing filters and hides the hint; clearing restores it", function()
  withScratchBar(function(box)
    assertTrue(box.hint:IsShown(), "an empty box shows its hint")
    typeSettled(box, "robe")
    assertEqual(B.activeFilter.text, "robe", "typing sets the shared filter text")
    assertFalse(box.hint:IsShown(), "the hint hides while text is present")
    typeSettled(box, "")
    assertEqual(B.activeFilter.text, nil, "clearing drops the filter text")
    assertTrue(box.hint:IsShown(), "and the hint comes back")
  end)
end)

test("search: Esc and Enter clear focus, and the focus line lights gold and returns to gray", function()
  withScratchBar(function(box)
    local cleared = 0
    rawset(box, "ClearFocus", function(self) cleared = cleared + 1; return self end)
    box:__fire("OnEscapePressed"); box:__fire("OnEnterPressed")
    assertEqual(cleared, 2, "Escape and Enter each let go of the keys")
    local seen = spyBorder(box)
    box:__fire("OnEditFocusGained")
    assertEqual(seen[1][1], 1); assertEqual(seen[1][2], 0.82); assertEqual(seen[1][3], 0)
    box:__fire("OnEditFocusLost")
    assertEqual(seen[2][1], 0.24, "losing focus returns the line to the dropdown's gray")
  end)
end)

test("search: the Autocomplete still attaches to the search box", function()
  local lib = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  local stock, hostBox = lib.Autocomplete, nil
  withScratchBar(function(box)
    assertTrue(B._autocomplete ~= nil, "the suggestion list was not hung from the search box")
    assertEqual(hostBox, box, "the Autocomplete hooks the library SearchBox itself")
    typeSettled(box, "robe")
    assertEqual(B.activeFilter.text, "robe", "the box's own filter still runs under the hooks")
  end, function()
    lib.Autocomplete = function(editBox, opts) hostBox = editBox; return stock(editBox, opts) end
    return function() lib.Autocomplete = stock end
  end)
end)

test("search: degraded (no W.SearchBox): a plain box is built and filters", function()
  -- A Widgets shell older than minor 13 can win the LibStub negotiation (another addon vendored an
  -- older copy), leaving Dropdown present and SearchBox absent: the bar still draws and searches.
  local lib = T.mocks.LibStub("LibKa0s-Widgets-1.0", true)
  local stock = lib.SearchBox
  assertEqual((function() lib.SearchBox = nil; local r = NS.MakeSearchBox(T.mocks.UIParent); lib.SearchBox = stock
    return r end)(), nil, "the seam answers nil without W.SearchBox")
  withScratchBar(function(box)
    assertTrue(box ~= nil, "a plain box must still be built")
    type_(box, "axe")
    assertEqual(B.activeFilter.text, "axe", "the plain box filters")
    local cleared = 0
    rawset(box, "ClearFocus", function(self) cleared = cleared + 1; return self end)
    box:__fire("OnEscapePressed"); box:__fire("OnEnterPressed")
    assertEqual(cleared, 2, "Escape and Enter clear focus on the plain box too")
  end, function()
    lib.SearchBox = nil
    return function() lib.SearchBox = stock end
  end)
end)
