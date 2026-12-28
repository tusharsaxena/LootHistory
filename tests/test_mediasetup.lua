-- tests/test_mediasetup.lua — core/MediaSetup.lua, the LibKa0s-Media-1.0 seam.
--
-- THE CASE THAT EARNS THIS FILE is the catalog cross-check. Every mark this addon draws is a plain
-- string in modules/, resolved against a catalog that now lives in ANOTHER REPO. If the library
-- renames one, or this addon asks for one it never shipped, the answer is nil, the ladder walks
-- down to the Blizzard art it used to draw, and the control quietly stops being the mark it was --
-- with every suite green, because a texture that does not load draws nothing and raises nothing.
-- The same failure mode retires the ladder's usefulness as a safety net: it is a fallback for a
-- MISSING LIBRARY, not a license to misspell a name.

local T = _G.LH_TEST
local NS = T.NS
local Loader = T.Loader
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue
local assertNil = T.assertNil

local VENDORED = "Interface\\AddOns\\LootHistory\\libs\\LibKa0s\\media\\"

-- Every catalog name this addon asks for, in one place, so the cross-check below cannot be told a
-- shorter story than the source. Both halves of every two-state control are listed, because only
-- one is drawn at a time and a test taking the default state would miss the other.
--
--   grep -rhno 'NS\.Icon("[a-z-]*")\|NS\.IconMarkup("[a-z-]*"' core modules settings
--
-- plus the names the row menus carry as data (`icon = "..."` in BrowserTable:RowMenuItems and
-- HoldingsTab.RowActions -- `graph` is "Show in Timeline" on both), the one
-- passed as a trailing argument to a button factory ("spreadsheet", on the export window's
-- "Export to CSV" -- the filter bar's Export button is deliberately unmarked), and the ones the
-- LIBRARY draws on this addon's behalf once core/DebugLogSetup.lua tells it the folder name.
local DRAWN = {
  -- this addon's own art
  "chevron-down", "chevron-right", "confirm", "lock", "sort-down", "sort-up",
  "ban", "chat", "clear", "graph", "spreadsheet",
  -- the AH price table's leading tick and its per-row info button (settings/PanelAuction.lua). The
  -- tick's OFF half is `ban`, already listed above because the row menu draws it too -- a name
  -- earns one entry, not one per drawing site.
  "circle-check", "info",
  -- the reorder handle on the AH price tab's cascade, resolved host-side and passed to
  -- LibKa0s-Widgets-1.0's ReorderList (core/WidgetsSetup.lua) for the reason every other mark is:
  -- a vendored library cannot know which addon folder it was copied into.
  "segment",
  -- the History window's header lock mark (modules/Browser.lua's lockFace, AF-HDR-LH), both halves:
  -- `lock` while locked (listed above, the Bound column draws it too) and `unlock` while not. Named
  -- through a local, so the source sweep below cannot see either literal; this line is the record.
  "unlock",
  -- drawn by LibKa0s on our behalf: Core's close on four windows, DebugLog's strip on two (its
  -- copy and clear; `clear` is listed once, above, because the row menus draw it too), and the
  -- Options id list's help mark (`info`, above: settings/Panel.lua's IdList passes no helpIcon)
  "close", "copy",
  -- and the first-run skin picker's eye and gear (LibKa0s OptionsSkinPicker 1, LibKa0s#64), which
  -- reads each through the owner's Media.Icon
  "eye", "settings",
  -- owed by the library's own marks at v1.85.0 (docs/releasing.md, Step 8): the scroll step buttons'
  -- chevron-up, and the skin's move, reset and volume-high beside skinned controls
  "chevron-up", "move", "reset", "volume-high",
  -- the Tooltip page's icon picker (LibKa0s IconBrowser, M5.3): its search box's magnifier
  "search",
  -- the farm panel's marks (#39, modules/FarmPanel.lua): the header's minimize extra, `fullscreen-exit`
  -- while expanded and `fullscreen-enter` while minimized (named through minimizeFace, a local), and the status
  -- chip's `media-play` / `media-pause`.
  "fullscreen-enter", "fullscreen-exit", "media-pause", "media-play",
  -- the saved-session lists' best-per-zone mark (#39, modules/FarmTab.lua's star column, which the
  -- panel's sessions list shares)
  "star",
  -- the History window's farm session mark and the panel title's mark (#39, modules/Browser.lua's
  -- farmExtra, modules/FarmPanel.lua's titleBar; owner, 2026-11-28)
  "ph:timer",
  -- the mark before an automatic farm session's date (LH#61, modules/FarmTab.lua's FT.DateCell) and the
  -- picture on its notice (modules/FarmAutoNotice.lua)
  "timer",
}

-- ---------------------------------------------------------------------------
-- The seam
-- ---------------------------------------------------------------------------

test("MediaSetup: NS.Icon answers the vendored path, extensionless", function()
  -- Extensionless is not a preference. The client appends the extension, and a path carrying `.tga`
  -- is one of the two spellings that draw nothing -- which matters more here than in most hosts,
  -- because modules/BrowserTable.lua splices these paths into inline `|T...|t` escapes where a bad
  -- path is not even a blank square.
  assertEqual(NS.Icon("close"), VENDORED .. "icons\\close")
end)

test("MediaSetup: an icon the library does not ship answers nil", function()
  -- nil is a value a ladder can branch on. A plausible path to a texture that is not there is a
  -- control that is simply absent, forever, silently.
  assertNil(NS.Icon("nosuchicon"))
end)

test("MediaSetup: NS.MediaFont answers the vendored face, and only a face it ships", function()
  assertEqual(NS.MediaFont("JetBrains Mono"),
    VENDORED .. "fonts\\JetBrainsMono-Regular.ttf")
  assertNil(NS.MediaFont("Comic Sans"))
end)

test("MediaSetup: the font this addon names is the face the library registers", function()
  -- Two names for one thing, in two repos: Constants.FONT_MONO_NAME is the key core/MediaSetup.lua
  -- registers with LibSharedMedia and a profile stores, and the library's FONTS is what carries it.
  -- A name nobody registered renders in Blizzard's proportional fallback, which is the exact
  -- outcome shipping a monospace face was meant to prevent.
  local Media = T.mocks.LibStub("LibKa0s-Media-1.0", true)
  assertTrue(Media ~= nil, "the vendored library did not load")
  assertTrue(Media.FONTS[NS.Constants.FONT_MONO_NAME] ~= nil,
    "FONT_MONO_NAME is '" .. tostring(NS.Constants.FONT_MONO_NAME)
    .. "', which the library's FONTS does not carry")
  assertEqual(NS.Constants.FONT_MONO, NS.MediaFont(NS.Constants.FONT_MONO_NAME))
end)

test("MediaSetup: the font no longer resolves inside this addon's own folder", function()
  -- media/fonts/ is deleted. A path still pointing there would load nothing and raise nothing --
  -- the debug console would simply render in whatever the client picked.
  assertTrue(NS.Constants.FONT_MONO:find("LootHistory\\media\\fonts", 1, true) == nil,
    "FONT_MONO still names this addon's deleted media folder: " .. NS.Constants.FONT_MONO)
  assertTrue(NS.Constants.FONT_MONO:find("libs\\LibKa0s\\media\\fonts", 1, true) ~= nil)
end)

-- ---------------------------------------------------------------------------
-- The catalog, against what this addon actually asks for
-- ---------------------------------------------------------------------------

test("MediaSetup: every mark this addon draws is one the library ships", function()
  local Media = T.mocks.LibStub("LibKa0s-Media-1.0", true)
  local known = {}
  for _, name in ipairs(Media.ICONS) do known[name] = true end
  for _, name in ipairs(DRAWN) do
    assertTrue(known[name] == true,
      "this addon draws '" .. name .. "', which LibKa0s-Media does not ship")
    assertTrue(NS.Icon(name) ~= nil, "NS.Icon answered nil for " .. name)
  end
end)

test("MediaSetup: the icon declaration is `all`, and every drawn mark has its file", function()
  -- Since LibKa0s v1.75.0 a copy ships only the icons CLAUDE.md's `LibKa0s icons:` line declares
  -- (LibKa0s tools/prune-icons.lua cuts the rest). This addon declared exactly what it drew until
  -- feedback round F22, when the Tooltip page's icon browser began offering the player the whole
  -- glyph catalog (its Glyphs tab): library-stack-§7's `all`, kept for a player-facing chooser, as
  -- Ka0s Quick Comms declares. The kit's vendor gate then holds the folder whole; what it cannot
  -- see is a drawn mark with no file, so every DRAWN name is checked on disk, and a stray list form
  -- (which would prune the browser's cells blank) goes red here.
  local VendorSync = dofile("tests/_kit/vendor_sync.lua")
  local decl, err = VendorSync.iconDeclaration(Loader.readFile("CLAUDE.md"))
  assertTrue(type(decl) == "table", "CLAUDE.md's `LibKa0s icons:` line did not parse: " .. tostring(err))
  assertEqual(decl.mode, "all")
  assertEqual(decl.reason, "icon browser", "the player-facing chooser that earns `all`")
  local missing = {}
  for _, name in ipairs(DRAWN) do
    -- A set's prefix is its folder (the kit's vendor_sync: `gi:<n>` is game-icons/<n>.tga).
    local file = name:gsub("^gi:", "game-icons/"):gsub("^ph:", "phosphor/")
    local fh = io.open("libs/LibKa0s/media/icons/" .. file .. ".tga", "rb")
    if fh then fh:close() else missing[#missing + 1] = name end
  end
  assertEqual(table.concat(missing, ", "), "")
end)

test("MediaSetup: the source names no icon the DRAWN list above has forgotten", function()
  -- The list is the input to two cases above, so a name added to a module and not to the list would
  -- be checked by nothing. This closes that: it re-derives the names from the source and compares.
  local drawn = {}
  for _, name in ipairs(DRAWN) do drawn[name] = true end
  local unlisted = {}
  for _, file in ipairs({ "modules/Browser.lua", "modules/BrowserFilterBar.lua", "modules/BrowserTable.lua",
                          "modules/Export.lua",
                          -- The Holdings tab's row actions name their marks as data, like the
                          -- History row menu does.
                          "modules/HoldingsTab.lua",
                          -- The holdings tooltip's marks are Blizzard item icons (#34b, D29: C.TIP_ICONS
                          -- in core/Constants.lua), no catalog name; swept so one cannot creep back.
                          "modules/HoldingsTip.lua",
                          "core/Constants.lua", "core/CoreSetup.lua", "core/DebugLogSetup.lua",
                          -- The dropdown chevron, the multi-select tick and the reorder handle are
                          -- all resolved in this one file. It was missing from the list, so the
                          -- three names it asks for were checked by nothing.
                          "core/WidgetsSetup.lua",
                          -- settings/Panel.lua joined this list with M4-23, which routed the AH
                          -- Price table's tick and info marks through the catalog. It was the one
                          -- shipped file drawing art that this sweep could not see. Those marks
                          -- moved to settings/PanelAuction.lua with the table, so both are swept.
                          "settings/Panel.lua", "settings/PanelAuction.lua",
                          -- The farm panel's chip marks and the saved-session lists' star and
                          -- row-menu mark (#39).
                          "modules/FarmPanel.lua", "modules/FarmTab.lua" }) do
    local src = Loader.readFile(file)
    for name in src:gmatch('NS%.Icon%("([a-z%-]+)"%)') do
      if not drawn[name] then unlisted[#unlisted + 1] = file .. ": " .. name end
    end
    for name in src:gmatch('NS%.IconMarkup%("([a-z%-]+)"') do
      if not drawn[name] then unlisted[#unlisted + 1] = file .. ": " .. name end
    end
    for name in src:gmatch('icon = "([a-z%-]+)"') do
      if not drawn[name] then unlisted[#unlisted + 1] = file .. ": " .. name end
    end
    -- A Game-icons name anywhere as a string (C.TIP_ICONS held the tooltip's as data until #34b).
    for name in src:gmatch('"(gi:[a-z%-]+)"') do
      if not drawn[name] then unlisted[#unlisted + 1] = file .. ": " .. name end
    end
  end
  assertEqual(table.concat(unlisted, ", "), "")
end)

-- ---------------------------------------------------------------------------
-- The markup helper
-- ---------------------------------------------------------------------------

test("MediaSetup: a tinted mark spells the long escape, vertex color last", function()
  -- The short form has nowhere to put a color, and an inline texture is NOT reached by the
  -- FontString's SetTextColor -- which is why a gold column header used to carry a white arrow.
  -- 64:64 with bounds 0:64 is the whole texture whatever the file's real size is.
  assertEqual(NS.IconMarkup("sort-up", "Interface\\Buttons\\Arrow-Up-Up", 0, 1, 0.82, 0),
    "|T" .. VENDORED .. "icons\\sort-up:0:0:0:0:64:64:0:64:0:64:255:209:0|t")
  assertEqual(NS.IconMarkup("lock", "Interface\\Buttons\\WHITE8X8", 14, 0.3, 0.82, 0.42),
    "|T" .. VENDORED .. "icons\\lock:14:14:0:0:64:64:0:64:0:64:77:209:107|t")
  -- No color asked for, no color spelled: the untinted call is byte-identical to what it was.
  assertEqual(NS.IconMarkup("lock", "Interface\\Buttons\\WHITE8X8", 14),
    "|T" .. VENDORED .. "icons\\lock:14|t")
end)

test("MediaSetup: NS.IconMarkup splices the extensionless path and never answers nil", function()
  -- `"|T" .. nil` is the second spelling that draws nothing, and the reason `fallback` is required
  -- rather than optional: there is no shape of this call that can come back empty.
  assertEqual(NS.IconMarkup("lock", "Interface\\Buttons\\WHITE8X8"),
    "|T" .. VENDORED .. "icons\\lock:0|t")
  assertEqual(NS.IconMarkup("nosuchicon", "Interface\\Buttons\\WHITE8X8"),
    "|TInterface\\Buttons\\WHITE8X8:0|t")
  assertEqual(NS.IconMarkup("lock", "Interface\\Buttons\\WHITE8X8", 14),
    "|T" .. VENDORED .. "icons\\lock:14|t")
end)

test("MediaSetup: NS.IconTextureMarkup draws an item icon trimmed, untinted, and never a catalog name", function()
  -- #34b, D29: the holdings tooltip's marks are Blizzard item icons. The library's crop (W.IconText,
  -- exactly 8..92 of 100, Core's ICON_CROP 0.08; skinning-§11, IR-R-LootHistory) keeps the item border
  -- off the line; a texture id draws as well as a path; a non-texture draws the fallback. red under:
  -- the untrimmed short form, the old 4-60 of 64 hand-written crop, a vertex tint, or a nil icon spliced bare.
  local FB = "Interface\\Icons\\INV_Misc_QuestionMark"
  assertEqual(NS.IconTextureMarkup("Interface\\Icons\\INV_Box_02", FB, 12),
    "|TInterface\\Icons\\INV_Box_02:12:12:0:0:100:100:8:92:8:92|t")
  assertEqual(NS.IconTextureMarkup(133784, FB, 10), "|T133784:10:10:0:0:100:100:8:92:8:92|t")
  assertEqual(NS.IconTextureMarkup(nil, FB), "|T" .. FB .. ":0:0:0:0:100:100:8:92:8:92|t")
  assertEqual(NS.IconTextureMarkup("", FB, 12), "|T" .. FB .. ":12:12:0:0:100:100:8:92:8:92|t")
  assertEqual(NS.IconTextureMarkup(0, FB, 12), "|T" .. FB .. ":12:12:0:0:100:100:8:92:8:92|t")
  assertEqual(NS.IconTextureMarkup({}, FB, 12), "|T" .. FB .. ":12:12:0:0:100:100:8:92:8:92|t")
end)

-- ---------------------------------------------------------------------------
-- Degraded
-- ---------------------------------------------------------------------------

test("MediaSetup: with no library there is no art and no face, and that is not an error", function()
  -- Both are INSIDE the payload that is missing, so a degraded install has neither. NS.Icon
  -- answering nil is what sends every art site down to the Blizzard texture it drew before, and
  -- NS.MediaFont answering nil is what core/Constants.lua turns into STANDARD_TEXT_FONT -- a real
  -- client font, because SetFont on a path that is not there simply does not draw.
  local mocks = dofile("tests/wow_mock.lua")()
  local ns = {}
  Loader.loadAll(Loader.tocFiles("LootHistory.toc"), ns, mocks)
  assertNil(ns.Icon("close"))
  assertNil(ns.MediaFont("JetBrains Mono"))
  assertEqual(ns.Constants.FONT_MONO, mocks.STANDARD_TEXT_FONT)
  assertEqual(ns.IconMarkup("lock", "Interface\\Buttons\\WHITE8X8"),
    "|TInterface\\Buttons\\WHITE8X8:0|t")
end)

test("MediaSetup: with no Widgets library an item icon is still cropped by Core's ICON_CROP, never a literal", function()
  -- skinning-§11, anti-pattern #140 (IR-R-LootHistory review fix): the fallback reads the crop from
  -- Core (feature-detected, 0.08 when Core is older than v1.138.0, docs/api/README.md *Icon art*), so
  -- no hand-written `|T` crop sits in the tree. Proved with a Core whose crop is 0.10: red under the
  -- old literal 8:92.
  local mocks = dofile("tests/wow_mock.lua")()
  local ns = {}
  Loader.loadAll(Loader.tocFiles("LootHistory.toc"), ns, mocks)
  local FB = "Interface\\Icons\\INV_Misc_QuestionMark"
  assertEqual(ns.IconTextureMarkup(133784, FB, 10), "|T133784:10:10:0:0:100:100:8:92:8:92|t",
    "no Core either: the documented 0.08 stands in")
  mocks.LibStub = function(major)
    if major == "LibKa0s-Core-1.0" then return { ICON_CROP = 0.10 } end
    return nil
  end
  assertEqual(ns.IconTextureMarkup(133784, FB, 10), "|T133784:10:10:0:0:100:100:10:90:10:90|t")
  assertEqual(ns.IconTextureMarkup(nil, FB), "|T" .. FB .. ":0:0:0:0:100:100:10:90:10:90|t")
end)
