-- tests/test_layers.lua — frame layering (frame-layering, standard v2.88.0; item 030).
--
-- WHAT THIS PINS. The one layers table (NS.Constants.LAYERS, frame-layering-§5) and where every
-- frame this addon draws for itself sits: the History window (T4 on demand: HIGH, toplevel,
-- clamped), the Export modal (T6: DIALOG, toplevel, clamped) and the shared row context menu (T8:
-- FULLSCREEN_DIALOG, clamped, dismissed by GLOBAL_MOUSE_DOWN with no full-screen catcher, closed on
-- every path its window closes). Everything else the addon shows is inherited from those parents or
-- is a library / Blizzard tier the table's header comment names.
--
-- WHY A FRESH INSTANCE. The kit's layer recorder (tests/_kit/mock_layers.lua) wraps CreateFrame
-- for the frames built AFTER it is installed, and the window, the modal and the row menu are all
-- memoized for the session -- the shared harness has usually built them by the time this suite
-- runs. So the cases that read layers load the library and the TOC into a namespace of their own,
-- on a mock of their own, with the recorder installed first; nothing here touches T.NS's frames.

local T = _G.LH_TEST
local NS, Loader = T.NS, T.Loader
local test, assertEqual, assertTrue, assertFalse =
  T.test, T.assertEqual, T.assertTrue, T.assertFalse

-- frame-layering-§1's tier keys, the only names a layers table may use.
local TIER_KEYS = { HUD = true, CHROME = true, HUD_POPUP = true, WINDOW_PERSISTENT = true, WINDOW = true, ALERT = true,
  SCREEN_ALERT = true, MODAL = true, CHILD = true, POPUP = true, CURSOR = true }

-- One fresh, layer-recording instance: the library, the TOC, InitDB. Built once, on first use.
local fresh
local function instance()
  if fresh then return fresh end
  local M = dofile("tests/wow_mock.lua")()
  local restore = dofile("tests/_kit/mock_layers.lua")(M)
  local ns = {}
  Loader.loadAll(Loader.xmlFiles("libs/LibKa0s/LibKa0s.xml"), ns, M)
  Loader.loadAll(Loader.tocFiles("LootHistory.toc"), ns, M)
  ns:InitDB()
  -- Every frame built from here on, so a case can ask what one call created.
  local created = {}
  local prev = M.CreateFrame
  M.CreateFrame = function(...)
    local f = prev(...)
    created[#created + 1] = f
    return f
  end
  fresh = { M = M, NS = ns, created = created, restore = restore }
  return fresh
end

local function menuOf(I)
  local anchor = I.M.CreateFrame("Frame", nil, I.M.UIParent)
  local before = #I.created
  I.NS.BrowserTable:ShowMenu(anchor, { { label = "One", enabled = true, fn = function() end } })
  local made = {}
  for i = before + 1, #I.created do made[#made + 1] = I.created[i] end
  return I.NS.BrowserTable:MenuFrame(), made
end

-- ── the table ────────────────────────────────────────────────────────────────────────────────

test("Layers: NS.Constants.LAYERS names its strata by the standard's tier keys", function()
  local L = NS.Constants.LAYERS
  assertTrue(type(L) == "table" and type(L.STRATA) == "table" and type(L.LEVEL) == "table",
    "NS.Constants.LAYERS = { STRATA = {...}, LEVEL = {...} } (frame-layering-§5)")
  for k in pairs(L.STRATA) do
    assertTrue(TIER_KEYS[k] == true, "LAYERS.STRATA." .. tostring(k) .. " is not a frame-layering-§1 tier key")
  end
  -- T4's two keys (standard v2.123.0): the window kept up while playing, and the one opened to read.
  assertEqual(L.STRATA.WINDOW_PERSISTENT, "MEDIUM")
  assertEqual(L.STRATA.WINDOW, "HIGH")
  assertEqual(L.STRATA.MODAL, "DIALOG")
  assertEqual(L.STRATA.POPUP, "FULLSCREEN_DIALOG")
  assertEqual(L.STRATA.CURSOR, "TOOLTIP")   -- the gold broker's hover window
  -- T5 on DIALOG, not HIGH: this addon's documented deviation (#45 F57, docs/ARCHITECTURE.md).
  assertEqual(L.STRATA.ALERT, "DIALOG")
end)

test("Layers: no strata literal and no absolute level in the addon's own code", function()
  for _, path in ipairs(T.addonFiles) do
    local src = Loader.readFile(path)
    assertFalse(src:find('SetFrameStrata%("') ~= nil, path .. " writes a strata literal; read LAYERS.STRATA")
    assertFalse(src:find("SetFrameLevel%(%s*%d") ~= nil, path .. " writes an absolute frame level")
  end
end)

test("Layers: every frame level the addon writes names a LAYERS.LEVEL band (frame-layering-§5)", function()
  local L = NS.Constants.LAYERS.LEVEL
  assertEqual(L.TREND_AVERAGE, 5)
  assertEqual(L.LAYOUT_HIT, 20)
  assertEqual(L.LAYOUT_HIT_SLOT.icon, 2)
  assertEqual(L.LAYOUT_HIT_SLOT.tr, 1)
  local seen = 0
  for _, path in ipairs(T.addonFiles) do
    for line in Loader.readFile(path):gmatch("[^\n]+") do
      if line:find("SetFrameLevel%(") and not line:find("^%s*%-%-") then
        seen = seen + 1
        assertTrue(line:find("LAYERS%.LEVEL%.") ~= nil, path .. " writes a frame level with no LAYERS.LEVEL band: " .. line)
      end
    end
  end
  assertTrue(seen >= 2, "the scan found the Insights and Layout tab level writes")
end)

test("Layers: the Tooltip page's icon browser takes MODAL and POPUP from the layers table", function()
  -- red under: IB:New with no spec.layers, so the library's own DIALOG default places the window and
  -- its popup tier outside the one layers table (frame-layering-§5).
  local b = NS.TooltipPage.Browser()
  assertTrue(b ~= nil, "the browser builds")
  assertEqual(b.layers.strata, NS.Constants.LAYERS.STRATA.MODAL)
  assertEqual(b.layers.popup, NS.Constants.LAYERS.STRATA.POPUP)
end)

-- ── where each frame sits ────────────────────────────────────────────────────────────────────

test("Layers: the History window is the on-demand window tier, toplevel and clamped", function()
  local I = instance()
  I.NS.Browser:Show()
  local L = I.M.__layers(I.NS.Browser:GetWindow())
  assertEqual(L.strata, "HIGH")
  assertTrue(L.toplevel, "a click raises the window over the co-tier Settings panel (LOO-Z03)")
  assertTrue(L.clamped, "the window stays on screen")
end)

test("Layers: the farm panel is the persistent window tier, toplevel and clamped (#39)", function()
  local I = instance()
  I.NS.FarmPanel:Show()
  local f = I.NS.FarmPanel:Window()
  local L = I.M.__layers(f)
  assertEqual(L.strata, "MEDIUM", "WINDOW_PERSISTENT: below every window opened to read")
  assertTrue(L.toplevel, "a click raises the panel among its peers")
  assertTrue(L.clamped, "the panel stays on screen")
  I.NS.FarmPanel:Hide()
end)

test("Layers: the farm Details and summary windows are the on-demand window tier (#39)", function()
  local I = instance()
  local s = I.NS.FarmModel.New(1795000000, 1, I.NS.Util.PlayerKey(), "MAGE", "Isle of Dorn")
  I.NS.FarmModel.Log(s, 1795000010, "x", 100)
  I.NS.FarmModel.Close(s, "manual", 1795000600)
  local store = I.NS.Farm:LiveStore()
  store[s.char] = { sessions = { s }, nextId = 2 }
  local ref = { store = "live", char = s.char, id = 1 }
  I.NS.FarmDetails:Open(ref)
  I.NS.FarmDetails:OpenSummary(ref)
  for _, f in ipairs({ I.NS.FarmDetails:DetailsWindow(), I.NS.FarmDetails:SummaryWindow() }) do
    local L = I.M.__layers(f)
    assertEqual(L.strata, "HIGH", "WINDOW: a window opened to read, the History window's peer")
    assertTrue(L.toplevel, "a click raises it among its peers")
    assertTrue(L.clamped, "it stays on screen")
  end
  I.NS.FarmDetails:Hide()
  store[s.char] = nil
end)

test("Layers: the farm sessions list is the on-demand window tier beside the persistent panel (#39)", function()
  local I = instance()
  I.NS.FarmPanel:Show()
  I.NS.FarmPanel:ShowSessions()
  local L = I.M.__layers(I.NS.FarmPanel:SessionsWindow())
  assertEqual(L.strata, "HIGH", "WINDOW: one tier above the panel it docks to (farm spec §11.3)")
  assertTrue(L.toplevel, "a click raises it among its peers")
  assertTrue(L.clamped, "it stays on screen")
  I.NS.FarmPanel:Hide()
end)

-- #45 F57: the toast feeds draw over the HIGH windows (the History window covered them), on DIALOG
-- through LibKa0s-Feed's descriptor.strata (Feed 5): an accepted deviation from frame-layering-§1.
test("Layers: each toast feed's descriptor asks for the ALERT strata, DIALOG (#45 F57)", function()
  for _, fid in ipairs({ "main", "progress", "extra" }) do
    assertEqual(NS.Toasts._descriptor(fid).strata, NS.Constants.LAYERS.STRATA.ALERT, fid)
  end
  assertEqual(NS.Toasts._descriptor("main").strata, "DIALOG")
end)

test("Layers: a built toast feed container sits on DIALOG, above the HIGH windows (#45 F57)", function()
  local I = instance()
  local feed = I.NS.NewFeed(I.NS.Toasts._descriptor("main"))
  feed:Preview({})   -- builds the container, shows nothing
  local c = feed:Frame()
  assertTrue(c ~= nil, "the container was built")
  local L = I.M.__layers(c)
  assertEqual(L.strata, "DIALOG")
  assertFalse(L.toplevel, "a toast is not toplevel, so it never rises over a clicked modal")
  I.NS.Browser:Show()
  local RANK = { MEDIUM = 3, HIGH = 4, DIALOG = 5 }
  assertTrue(RANK[L.strata] > RANK[I.M.__layers(I.NS.Browser:GetWindow()).strata],
    "the toasts draw over the History window")
end)

test("Layers: the Export modal is the modal tier, toplevel and clamped", function()
  local I = instance()
  I.NS.Export:Open({})
  local L = I.M.__layers(I.NS.Export:Window())
  assertEqual(L.strata, "DIALOG")
  assertTrue(L.toplevel, "a click raises the modal among the DIALOG tool windows (LOO-Z04)")
  assertTrue(L.clamped, "the modal stays on screen")
end)

test("Layers: the row menu is a clamped popup with no full-screen catcher", function()
  local I = instance()
  local m, made = menuOf(I)
  local L = I.M.__layers(m)
  assertEqual(L.strata, "FULLSCREEN_DIALOG")
  assertTrue(L.clamped, "a menu opened near the screen edge stays on screen (LOO-Z08)")
  assertFalse(L.toplevel, "a transient popup is not toplevel")
  for _, f in ipairs(made) do
    assertTrue(f == m or rawget(f, "__parent") == m,
      "ShowMenu built a frame that is neither the menu nor one of its rows (a catcher?)")
  end
  assertEqual(m.catcher, nil, "the FULLSCREEN click catcher is gone (LOO-Z02)")
  m:Hide()
end)

test("Layers: an outside press dismisses the row menu through GLOBAL_MOUSE_DOWN", function()
  local I = instance()
  local m = menuOf(I)
  assertTrue(m:IsShown())
  assertTrue(m:IsEventRegistered("GLOBAL_MOUSE_DOWN"), "listens while shown")
  -- A press on the menu itself is not outside: the item's OnClick needs the release.
  rawset(m, "IsMouseOver", function() return true end)
  m:__fire("OnEvent", "GLOBAL_MOUSE_DOWN", "LeftButton")
  assertTrue(m:IsShown(), "a press on the menu closed it")
  rawset(m, "IsMouseOver", function() return false end)
  m:__fire("OnEvent", "GLOBAL_MOUSE_DOWN", "RightButton")
  assertFalse(m:IsShown(), "an outside press left the menu up")
  m:__fire("OnHide")
  assertFalse(m:IsEventRegistered("GLOBAL_MOUSE_DOWN"), "stops listening once hidden")
end)

test("Layers: the row menu closes when the History window hides", function()
  local I = instance()
  I.NS.Browser:Show()
  local m = menuOf(I)
  assertTrue(m:IsShown())
  I.NS.Browser:GetWindow():__fire("OnHide")   -- Escape, the close button and B:Hide all land here
  assertFalse(m:IsShown(), "the row menu outlived its window (LOO-Z01)")
end)

test("Layers: BrowserTable:HideMenu is safe before the menu exists", function()
  local M = dofile("tests/wow_mock.lua")()
  local ns = {}
  Loader.loadAll(Loader.xmlFiles("libs/LibKa0s/LibKa0s.xml"), ns, M)
  Loader.loadAll(Loader.tocFiles("LootHistory.toc"), ns, M)
  ns.BrowserTable:HideMenu()
  assertEqual(ns.BrowserTable:MenuFrame(), nil, "HideMenu built the menu it was asked to hide")
end)
