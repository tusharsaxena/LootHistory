-- tests/test_farm_details_fold.lua — the farm session Details window folds to its title bar (MIN-LH;
-- standalone-windows *The minimize mark*, standard v2.132.0; the owner's rulings D1 to D9 of
-- 2026-12-14, Ka0sAddonsCommonTasks docs/2026-12-13-ISSUE_BATCH/M6_MINIMIZE_ROLLOUT.md). The farm
-- panel itself keeps its own small view (ruling D5) and is not folded here.
--
-- The characterization cases came first and were green before the fold existed: the open window shows
-- its tab strip, its list host and its grip, the panel's Details button reads it as shown, and a
-- title-bar drag saves the window's own height. The fold's cases follow them.
--
-- After tests/test_farm_details.lua, with the whole addon brought up. Every case runs on a scratch
-- db.global.farm, hides the window and puts the profile's farm tables back.
local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local F, FD, FM = NS.Farm, NS.FarmDetails, NS.FarmModel

--- Run `fn(f)` with the Details window open on a saved session at 900 x 520, the farm unlocked, the
--- visibility row at "always"; the farm store, the profile's farm tables and the window put back.
local function withDetails(fn)
  local g, s = NS.db.global, NS.db.profile.settings
  local p = s.farm
  local saved = { farm = g.farm, details = p.details, panel = p.panel, vis = s.visibility,
    folded = p.detailsFolded }
  g.farm, p.details, p.panel, s.visibility = {}, {}, { minimized = false, locked = false }, "always"
  local ok, err = pcall(function()
    local sess = FM.New(1795000000, 1, NS.Util.PlayerKey(), "MAGE", "Isle of Dorn")
    sess.endedAt, sess.endReason, sess.name = 1795003600, "manual", "Isle of Dorn"
    sess.totals = FM.Totals(sess)
    local store = F:LiveStore()
    store[sess.char] = store[sess.char] or { sessions = {}, nextId = 1 }
    table.insert(store[sess.char].sessions, sess)
    FD:Open({ store = "live", char = sess.char, id = 1 })
    local f = FD:DetailsWindow()
    local gw, gh = f:GetWidth(), f:GetHeight()
    f:SetSize(900, 520)
    local ok2, err2 = pcall(fn, f)
    if FD.SetFolded then FD:SetFolded(false) end   -- every case leaves the window expanded
    f:SetSize(gw, gh)
    if not ok2 then error(err2, 0) end
  end)
  FD:Hide()
  NS.FarmPanel:Hide()
  g.farm, p.details, p.panel, s.visibility = saved.farm, saved.details, saved.panel, saved.vis
  p.detailsFolded = saved.folded
  if not ok then error(err, 0) end
end

-- ── characterization ─────────────────────────────────────────────────────────────────────────

test("Details fold (characterization): the open window shows its tab strip, list host and grip", function()
  withDetails(function(f)
    assertTrue(f:IsShown())
    assertTrue(f.tabStrip:IsShown(), "the tab strip")
    assertTrue(f.host:IsShown(), "the list host")
    assertTrue(f.resizeGrip ~= nil and f.resizeGrip:IsShown(), "the resize grip")
    assertTrue(FD:IsShown(), "the panel's Details toggle reads the window as shown")
  end)
end)

test("Details fold (characterization): a title-bar drag saves the window's own width and height", function()
  withDetails(function(f)
    f.titleBar:__fire("OnDragStop")
    local d = FD.DetailsState()
    assertEqual(d.w, 900)
    assertEqual(d.h, 520)
  end)
end)

-- ── the fold ─────────────────────────────────────────────────────────────────────────────────

local function foldedHeight(f) return f.titleBar:GetHeight() + 2 end
local function click(f) f.minimizeButton:__fire("OnClick", "LeftButton") end
local function body(f) return { tabs = f.tabStrip, host = f.host, note = f.note } end

test("Details fold: the stock minimize mark sits inward of settings; the summary carries none", function()
  -- red under: no `spec.minimize`, a mark outside minimize · settings · close, or one on the summary.
  withDetails(function(f)
    local hb = f.headerButtons
    assertEqual(table.concat(hb.order, ","), "minimize,settings,close")
    assertTrue(f.minimizeButton ~= nil and f.minimizeButton == hb.minimize, "win.minimizeButton is the stock mark")
    assertEqual(f.minimizeButton.__tip, "Minimize window")
    assertFalse(f.minimizeButton:GetMinimized())
    assertEqual(NS.defaults.profile.settings.farm.detailsFolded, false, "the default is expanded")
    NS.db.profile.settings.farm.detailsFolded = nil
    assertFalse(FD.DetailsFolded(), "a profile stored before the row reads expanded")
    assertTrue(f.fold ~= nil, "one fold per window")
  end)
end)

test("Details fold: the mark folds the window to its title bar, a fold is not a hide, and it expands back", function()
  -- red under: a fold that hides the frame (the panel's Details toggle would read it closed), leaves
  -- a band or the grip shown, keeps its state off the profile, or does not give the height back.
  withDetails(function(f)
    click(f)
    assertTrue(f:IsShown() and FD:IsShown(), "a fold is not a hide: the panel's Details toggle stays pressed")
    assertEqual(f:GetHeight(), foldedHeight(f), "the title bar and its edges")
    for name, band in pairs(body(f)) do assertFalse(band:IsShown(), name .. " hidden folded") end
    assertFalse(f.resizeGrip:IsShown(), "the grip hidden folded")
    assertTrue(NS.db.profile.settings.farm.detailsFolded == true, "the profile holds the state")
    assertEqual(f.minimizeButton.__tip, "Expand window")
    FD:Refresh()
    assertFalse(f.note:IsShown(), "a refresh while folded shows no note")
    click(f)
    assertEqual(f:GetHeight(), 520, "the height the fold left")
    assertTrue(f.tabStrip:IsShown() and f.host:IsShown(), "the body back")
    assertTrue(f.resizeGrip:IsShown(), "the grip back")
    assertTrue(NS.db.profile.settings.farm.detailsFolded == false)
    assertEqual(f.minimizeButton.__tip, "Minimize window")
  end)
end)

test("Details fold: a fold never writes the saved geometry; a drag while folded saves the expanded height", function()
  withDetails(function(f)
    local p = NS.db.profile.settings.farm
    p.details = { point = "CENTER", x = 0, y = 0, w = 900, h = 520 }
    click(f)
    assertEqual(p.details.h, 520, "folding writes no height")
    assertEqual(p.details.point, "CENTER", "folding writes no position")
    f.titleBar:__fire("OnDragStop")
    assertEqual(p.details.h, 520, "a drag while folded saves the height the window expands to")
    p.details = {}
    f.resizeGrip:__fire("OnMouseDown", "LeftButton")
    f.resizeGrip:__fire("OnMouseUp", "LeftButton")
    assertEqual(p.details.w, nil, "a release while folded saves nothing")
    click(f)
    assertEqual(p.details.w, nil, "expanding writes nothing either")
  end)
end)

--- Give `f` a live one-point anchor: GetPoint answers the last SetPoint, starting at `start`, so a
--- re-anchor (the client's drag release, or B.PinTop) is read back. Returns the restore function.
local function liveAnchor(f, start)
  local cur = start
  local setPoint, rawGet, rawSet = f.SetPoint, rawget(f, "GetPoint"), rawget(f, "SetPoint")
  rawset(f, "GetPoint", function() return cur[1], cur[2], cur[3], cur[4], cur[5] end)
  rawset(f, "SetPoint", function(self, point, rel, relPoint, x, y)
    cur = { point, rel, relPoint, x, y }
    return setPoint(self, point, rel, relPoint, x, y)
  end)
  return function(to) cur = to end, function() rawset(f, "GetPoint", rawGet); rawset(f, "SetPoint", rawSet) end
end

test("Details fold: a drag released low on the screen saves the expanded window's top (LH-M6REV)", function()
  -- red under: saveGeometry reading the folded bar's bottom anchor with the expanded height.
  withDetails(function(f)
    local p = NS.db.profile.settings.farm
    p.details = { point = "CENTER", x = 0, y = 0, w = 900, h = 520 }
    local moveTo, restore = liveAnchor(f, { "CENTER", UIParent, "CENTER", 0, 0 })
    local ok, err = pcall(function()
      click(f)
      moveTo({ "BOTTOMLEFT", UIParent, "BOTTOMLEFT", 40, 80 })   -- the drag's release
      f.titleBar:__fire("OnDragStop")
    end)
    restore()
    if not ok then error(err, 0) end
    assertEqual(p.details.point, "TOPLEFT", "the saved point is the window's top")
    assertEqual(p.details.rel, "BOTTOMLEFT")
    assertEqual(p.details.y, 80 + foldedHeight(f), "the folded bar's top")
    assertEqual(p.details.h, 520)
  end)
end)

test("Details fold: the row is the state; /lh set and a profile switch lay it; it folds in combat", function()
  withDetails(function(f)
    NS.Schema:Set("settings.farm.detailsFolded", true)
    assertEqual(f:GetHeight(), foldedHeight(f), "a write through the seam folds the window")
    assertTrue(f.minimizeButton:GetMinimized(), "and turns the mark")
    NS.Schema:Set("settings.farm.detailsFolded", false)
    assertEqual(f:GetHeight(), 520, "and expands it")
    NS.db.profile.settings.farm.detailsFolded = true
    FD:AdoptProfile()
    assertFalse(f.tabStrip:IsShown(), "a profile switch lays the new profile's fold")
    NS.db.profile.settings.farm.detailsFolded = false
    FD:AdoptProfile()
    assertTrue(f.tabStrip:IsShown(), "and its expand")
    local M = T.mocks
    local stock = M.InCombatLockdown
    M.InCombatLockdown = function() return true end
    local ok, err = pcall(click, f)
    M.InCombatLockdown = stock
    if not ok then error(err, 0) end
    assertEqual(f:GetHeight(), foldedHeight(f), "no secure children: folded under lockdown")
  end)
end)

test("Details fold: folded on a simulation's session, the strip hides and the fold's marker reads SIM", function()
  -- preview-mode, *A minimized window keeps a marker*; FF-3, the fold's `spec.marker`. red under: a
  -- strip left over the folded title bar, no word, or a word not in the simulation's cyan.
  withDetails(function(f)
    local s = FM.New(1795000000, 9, NS.Util.PlayerKey(), "MAGE", "Isle of Dorn")
    s.endedAt, s.endReason, s.name = 1795003600, "manual", "Isle of Dorn"
    s.totals = FM.Totals(s)
    NS.SimStores.farm = { [s.char] = { sessions = { s }, nextId = 10 } }
    local ok, err = pcall(function()
      FD:Open({ store = "sim", char = s.char, id = 9 })
      assertTrue(f.simStrip:IsShown(), "expanded: the strip")
      assertFalse(f.fold:MarkerShown(), "and no word")
      assertEqual(f.modeBadge, nil, "the hand-built badge is gone")
      click(f)
      assertFalse(f.simStrip:IsShown(), "folded: no strip")
      assertTrue(f.fold:MarkerShown(), "the fold's word marks the mode")
      assertEqual(f.fold:Marker():GetText(), "SIM")
      local r, g, b = f.fold:Marker():GetTextColor()
      assertTrue(r < 0.5 and g > 0.6 and b > 0.9, "cyan, the sim strip's color: " .. r .. "," .. g .. "," .. b)
      click(f)
      assertTrue(f.simStrip:IsShown(), "the strip back")
      assertFalse(f.fold:MarkerShown())
    end)
    NS.SimStores.farm = nil
    if not ok then error(err, 0) end
  end)
end)

-- ── the locked grip (R8B-GRIP; the owner's ruling of 2026-12-16, standard v2.134.0 standalone-windows
-- *Locking*; LibKa0s v1.135.0, Core 22's MakeResizable `isLocked`) ──────────────────────────────────
-- The farm's own lock (`settings.farm.panel.locked`) hides the Details window's corner grip as well as
-- refusing its press. Before R8B-GRIP the grip stayed drawn and inert while locked (canResize alone).

local function lockFarm(on) NS.Schema:Set("settings.farm.panel.locked", on) end
local function sizings(f, fn)
  local calls = 0
  rawset(f, "StartSizing", function() calls = calls + 1 end)
  local ok, err = pcall(fn)
  rawset(f, "StartSizing", nil)
  if not ok then error(err, 0) end
  return calls
end

test("Details grip: locked, the grip is hidden and a press starts no sizing", function()
  -- red under: the grip built without `isLocked` (drawn while locked), or no sync on the lock's write.
  withDetails(function(f)
    lockFarm(true)
    assertFalse(f.resizeGrip:IsShown(), "a locked window wears no grip")
    assertEqual(sizings(f, function() f.resizeGrip:__fire("OnMouseDown", "LeftButton") end), 0,
      "a locked press starts no sizing")
    lockFarm(false)
  end)
end)

test("Details grip: unlocking shows the grip again, and it resizes", function()
  -- red under: a grip hidden on lock and never shown back.
  withDetails(function(f)
    lockFarm(true)
    lockFarm(false)
    assertTrue(f.resizeGrip:IsShown(), "the grip is back once unlocked")
    assertEqual(sizings(f, function()
      f.resizeGrip:__fire("OnMouseDown", "LeftButton")
      f.resizeGrip:__fire("OnMouseUp", "LeftButton")
    end), 1, "an unlocked press sizes")
  end)
end)

test("Details grip: fold then expand while locked keeps the grip hidden", function()
  -- red under: W.Fold showing the grip on expand.
  withDetails(function(f)
    lockFarm(true)
    click(f)
    click(f)
    assertFalse(f.fold:IsFolded(), "expanded again")
    assertFalse(f.resizeGrip:IsShown(), "expanded while locked: still no grip")
    lockFarm(false)
    assertTrue(f.resizeGrip:IsShown(), "and back once unlocked")
  end)
end)

test("Details grip: locked while the window is closed, the grip stays hidden when it opens", function()
  -- red under: a grip that reads the lock only at build or only on a write it saw while shown.
  withDetails(function(f)
    local ref = f.ref
    FD:Hide()
    lockFarm(true)
    FD:Open(ref)
    assertTrue(f:IsShown())
    assertFalse(f.resizeGrip:IsShown(), "opened locked: no grip")
    lockFarm(false)
  end)
end)

test("Details grip: the farm verb and a profile adopt move it, and the library reads the lock", function()
  -- red under: a route without the sync, or FarmDetails.lua passing no `isLocked`.
  withDetails(function(f)
    local grip = f.resizeGrip
    assertEqual(type(grip.IsLocked), "function", "a Core 22 grip")
    NS.RunVerb("farm", "lock")
    assertFalse(grip:IsShown(), "/lh farm lock")
    NS.RunVerb("farm", "unlock")
    assertTrue(grip:IsShown(), "/lh farm unlock")
    NS.db.profile.settings.farm.panel.locked = true
    assertTrue(grip:IsLocked(), "the grip reads FD.IsLocked at call time")
    NS.Browser:AdoptProfile()
    assertFalse(grip:IsShown(), "a profile adopted locked")
    NS.db.profile.settings.farm.panel.locked = false
    NS.Browser:AdoptProfile()
    assertTrue(grip:IsShown(), "a profile adopted unlocked")
    local src = T.Loader.readFile("modules/FarmDetails.lua")
    assertTrue(src:find("isLocked = ", 1, true) ~= nil, "FarmDetails.lua passes isLocked")
  end)
end)
