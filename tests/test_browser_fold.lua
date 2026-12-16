-- tests/test_browser_fold.lua — the History window folds to its title bar (MIN-LH; standalone-windows
-- *The minimize mark*, standard v2.132.0; LibKa0s#137 and #139, the owner's rulings D1 to D9 of
-- 2026-12-14, Ka0sAddonsCommonTasks docs/2026-12-13-ISSUE_BATCH/M6_MINIMIZE_ROLLOUT.md).
--
-- The characterization cases came first and were green before the fold existed: an open window shows
-- every band under its title bar and its grip, and a title-bar drag saves the window's own height.
-- The fold's cases follow them.
local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local B = NS.Browser

--- Run `fn(f)` with the History window open at 1200 x 640, the visibility row at "always", History
--- unlocked, and settings.window, the window's size and test mode put back after.
local function withWindow(fn)
  local s = NS.db.profile.settings
  local saved = { vis = s.visibility, lock = s.windowLocked, window = s.window, folded = s.windowFolded }
  s.visibility, s.windowLocked = "always", false
  local BT = NS.BrowserTable
  local ok, err = pcall(function()
    B:Show()
    local f = B:GetWindow()
    local gw, gh = f:GetWidth(), f:GetHeight()
    f:SetSize(1200, 640)
    local ok2, err2 = pcall(fn, f)
    if B.SetFolded then B:SetFolded(false) end   -- every case leaves the window expanded
    f:SetSize(gw, gh)
    if not ok2 then error(err2, 0) end
  end)
  if BT.testMode then BT:SetTestMode(false) end
  B:Hide()
  s.visibility, s.windowLocked, s.window = saved.vis, saved.lock, saved.window
  s.windowFolded = saved.folded
  if not ok then error(err, 0) end
end

-- ── characterization ─────────────────────────────────────────────────────────────────────────

test("History fold (characterization): an open window shows its tabs, filter bar, footer, grip and active pane", function()
  withWindow(function(f)
    assertTrue(f:IsShown())
    assertTrue(f.tabStrip:IsShown(), "the tab strip")
    assertTrue(f.filterHost:IsShown(), "the filter bar")
    assertTrue(f.footer:IsShown(), "the footer")
    assertTrue(f.resizeGrip ~= nil and f.resizeGrip:IsShown(), "the resize grip")
    local active = B:ActiveTab()
    for name, pane in pairs(f.panes) do
      assertEqual(pane:IsShown(), name == active, name .. ": only the active pane shows")
    end
  end)
end)

test("History fold (characterization): a title-bar drag saves the window's own width and height", function()
  withWindow(function(f)
    NS.db.profile.settings.window = nil
    f.titleBar:__fire("OnDragStop")
    local w = NS.db.profile.settings.window
    assertTrue(w ~= nil, "the drag's release saves settings.window")
    assertEqual(w.w, 1200)
    assertEqual(w.h, 640)
  end)
end)

-- ── the fold ─────────────────────────────────────────────────────────────────────────────────

local function foldedHeight() return B.SKIN.titleBarH + 2 end
local function click(f) f.minimizeButton:__fire("OnClick", "LeftButton") end
local function body(f) return { tabs = f.tabStrip, filter = f.filterHost, footer = f.footer } end

test("History fold: the stock minimize mark sits inward of settings, and an older profile starts expanded", function()
  -- red under: no `spec.minimize` (no mark, or a hand-drawn one outside W.HeaderButtons), a mark
  -- outside farm · lock · minimize · settings · close, or a profile with no row reading folded.
  withWindow(function(f)
    local hb = f.headerButtons
    assertEqual(table.concat(hb.order, ","), "farm,lock,minimize,settings,close")
    assertTrue(f.minimizeButton ~= nil and f.minimizeButton == hb.minimize, "win.minimizeButton is the stock mark")
    assertEqual(rawget(f.minimizeButton, "__owner"), "LootHistory", "the mark is this addon's")
    assertEqual(f.minimizeButton.__tip, "Minimize window")
    assertFalse(f.minimizeButton:GetMinimized())
    assertEqual(NS.defaults.profile.settings.windowFolded, false, "the default is expanded")
    NS.db.profile.settings.windowFolded = nil
    assertFalse(B:IsFolded(), "a profile stored before the row reads expanded")
    assertTrue(f.fold ~= nil, "one fold per window")
  end)
end)

test("History fold: the mark folds the window to its title bar and a second click expands it", function()
  -- red under: a fold that hides the frame, leaves a band, a pane or the grip shown, keeps its state
  -- off the profile, or does not give the height back.
  withWindow(function(f)
    click(f)
    assertTrue(f:IsShown(), "a fold is not a hide")
    assertEqual(f:GetHeight(), foldedHeight(), "the title bar and its edges")
    for name, band in pairs(body(f)) do assertFalse(band:IsShown(), name .. " hidden folded") end
    for name, pane in pairs(f.panes) do assertFalse(pane:IsShown(), name .. " pane hidden folded") end
    assertFalse(f.resizeGrip:IsShown(), "the grip hidden folded")
    assertTrue(NS.db.profile.settings.windowFolded == true, "the profile holds the state")
    assertTrue(f.minimizeButton:GetMinimized())
    assertEqual(f.minimizeButton.__tip, "Expand window")
    click(f)
    assertEqual(f:GetHeight(), 640, "the height the fold left")
    for name, band in pairs(body(f)) do assertTrue(band:IsShown(), name .. " back") end
    local active = B:ActiveTab()
    for name, pane in pairs(f.panes) do assertEqual(pane:IsShown(), name == active, name .. " pane") end
    assertTrue(f.resizeGrip:IsShown(), "the grip back")
    assertTrue(NS.db.profile.settings.windowFolded == false)
    assertEqual(f.minimizeButton.__tip, "Minimize window")
  end)
end)

test("History fold: a fold never writes settings.window; a drag while folded saves the expanded height", function()
  -- red under: SaveWindow (or a size write) reading the folded height, or the grip's release saving
  -- while folded.
  withWindow(function(f)
    local s = NS.db.profile.settings
    s.window = { point = "CENTER", x = 0, y = 0, w = 1200, h = 640 }
    click(f)
    assertEqual(s.window.h, 640, "folding writes no height")
    assertEqual(s.window.point, "CENTER", "folding writes no position")
    f.titleBar:__fire("OnDragStop")
    assertEqual(s.window.h, 640, "a drag while folded saves the height the window expands to")
    assertEqual(s.window.w, 1200)
    s.window = nil
    local BT, refreshes = NS.BrowserTable, 0
    local stock = BT.Refresh
    BT.Refresh = function() refreshes = refreshes + 1 end
    local ok, err = pcall(function()
      f.resizeGrip:__fire("OnMouseDown", "LeftButton")
      f.resizeGrip:__fire("OnMouseUp", "LeftButton")
    end)
    BT.Refresh = stock
    if not ok then error(err, 0) end
    assertEqual(s.window, nil, "a release while folded saves nothing")
    assertEqual(refreshes, 0, "and refreshes no table")
    click(f)
    assertEqual(s.window, nil, "expanding writes nothing either")
    assertEqual(f:GetHeight(), 640)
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

test("History fold: a drag released low on the screen saves the expanded window's top, not the bar's bottom", function()
  -- The client re-anchors a dragged frame to the screen point nearest it (the owner's saved History
  -- window reads BOTTOMRIGHT). Saved as the folded bar's bottom with the expanded height, a /reload
  -- would open the window a body's height higher. red under: SaveWindow reading the bar's bottom anchor.
  withWindow(function(f)
    local s = NS.db.profile.settings
    s.window = { point = "CENTER", x = 0, y = 0, w = 1200, h = 640 }
    local moveTo, restore = liveAnchor(f, { "CENTER", UIParent, "CENTER", 0, 0 })
    local ok, err = pcall(function()
      click(f)
      moveTo({ "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -59, 100 })   -- the drag's release
      f.titleBar:__fire("OnDragStop")
    end)
    restore()
    if not ok then error(err, 0) end
    assertEqual(s.window.point, "TOPRIGHT", "the saved point is the window's top")
    assertEqual(s.window.rel, "BOTTOMRIGHT")
    assertEqual(s.window.y, 100 + foldedHeight(), "the folded bar's top")
    assertEqual(s.window.h, 640)
  end)
end)

test("History fold: the window is pinned by its top edge, so the title bar stays put", function()
  -- A CENTER anchor 640 tall becomes TOP on the same UIParent point, 320 higher: the title bar's
  -- place. red under: a fold that shrinks the window about its center.
  withWindow(function(f)
    rawset(f, "GetPoint", function() return "CENTER", UIParent, "CENTER", 10, 20 end)
    local ok, err = pcall(click, f)
    rawset(f, "GetPoint", nil)
    if not ok then error(err, 0) end
    local p = f:__lastPoint()
    assertEqual(p.point, "TOP")
    assertEqual(p.relativePoint, "CENTER")
    assertEqual(p.x, 10)
    assertEqual(p.y, 340)
  end)
end)

test("History fold: the row is the state; /lh set and a profile switch lay it", function()
  withWindow(function(f)
    NS.Schema:Set("settings.windowFolded", true)
    assertEqual(f:GetHeight(), foldedHeight(), "a write through the seam folds the window")
    assertTrue(f.minimizeButton:GetMinimized(), "and turns the mark")
    NS.Schema:Set("settings.windowFolded", false)
    assertEqual(f:GetHeight(), 640, "and expands it")
    NS.db.profile.settings.windowFolded = true
    B:AdoptProfile()
    assertFalse(f.tabStrip:IsShown(), "a profile switch lays the new profile's fold")
    assertEqual(f:GetHeight(), foldedHeight())
    NS.db.profile.settings.windowFolded = false
    B:AdoptProfile()
    assertTrue(f.tabStrip:IsShown(), "and its expand")
  end)
end)

test("History fold: no secure children, so the window folds in combat", function()
  withWindow(function(f)
    local M = T.mocks
    local stock = M.InCombatLockdown
    M.InCombatLockdown = function() return true end
    local ok, err = pcall(click, f)
    M.InCombatLockdown = stock
    if not ok then error(err, 0) end
    assertEqual(f:GetHeight(), foldedHeight(), "folded under lockdown")
  end)
end)

test("History fold: folded, the mode strip goes with the body and the fold's marker says the mode", function()
  -- preview-mode, *A minimized window keeps a marker*; FF-3, the fold's `spec.marker`. red under: a
  -- strip left over the folded title bar, no marker at all, two words (the old badge beside the
  -- fold's), or a tab selection re-showing a pane.
  withWindow(function(f)
    local BT = NS.BrowserTable
    assertTrue(BT:SetTestMode(true), "test mode starts")
    assertTrue(f.testStrip:IsShown())
    assertFalse(f.fold:MarkerShown(), "expanded: the strip is the marker")
    click(f)
    assertFalse(f.testStrip:IsShown(), "no strip folded")
    assertTrue(f.fold:MarkerShown(), "the fold's word marks the mode")
    assertEqual(f.fold:Marker():GetText(), "TEST MODE")
    assertFalse(f.testBadge:IsShown(), "and never the old badge beside it")
    B:SelectTab(B:ActiveTab())   -- the show path re-selects the tab: it shows no pane folded
    for name, pane in pairs(f.panes) do assertFalse(pane:IsShown(), name .. ": no pane folded") end
    assertTrue(f.fold:MarkerShown(), "a re-selection keeps the word")
    click(f)
    assertTrue(f.testStrip:IsShown(), "the strip back")
    assertFalse(f.fold:MarkerShown(), "and the word gone")
  end)
end)

test("History fold: the marker follows the mode while folded, and its words come from NS.L", function()
  -- FF-3. red under: a marker that is not told when the mode starts or ends (fold:RefreshMarker from
  -- B:UpdateTestStrip), or a word typed in the library rather than this window's own.
  withWindow(function(f)
    local BT = NS.BrowserTable
    click(f)
    assertFalse(f.fold:MarkerShown(), "folded with no mode: no word")
    assertTrue(BT:SetTestMode(true))
    assertTrue(f.fold:MarkerShown(), "test mode started while folded: the word shows")
    assertFalse(f.testStrip:IsShown(), "and the strip stays hidden")
    local r, g, b = f.fold:Marker():GetTextColor()
    assertTrue(r > 0.9 and g > 0.5 and b < 0.5, "amber, the test strip's color: " .. r .. "," .. g .. "," .. b)
    assertTrue(BT:SetTestMode(false))
    assertFalse(f.fold:MarkerShown(), "the mode ended: the word goes")
    local saved = NS.L["TEST MODE"]
    rawset(NS.L, "TEST MODE", "FOLD override")
    local ok, err = pcall(function()
      assertTrue(BT:SetTestMode(true))
      assertEqual(f.fold:Marker():GetText(), "FOLD override", "the word is NS.L's")
    end)
    rawset(NS.L, "TEST MODE", saved)
    if BT.testMode then BT:SetTestMode(false) end
    if not ok then error(err, 0) end
  end)
end)

-- ── the locked grip (R8B-GRIP; the owner's ruling of 2026-12-16, standard v2.134.0 standalone-windows
-- *Locking*; LibKa0s v1.135.0, Core 22's MakeResizable `isLocked`) ──────────────────────────────────
-- History's own lock (`settings.windowLocked`) hides the corner grip as well as refusing its press.
-- Before R8B-GRIP the grip stayed drawn and inert while locked (canResize alone).

local function lockHistory(on) NS.Schema:Set("settings.windowLocked", on) end
local function sizings(f, fn)
  local calls = 0
  rawset(f, "StartSizing", function() calls = calls + 1 end)
  local ok, err = pcall(fn)
  rawset(f, "StartSizing", nil)
  if not ok then error(err, 0) end
  return calls
end

test("History grip: locked, the grip is hidden and a press starts no sizing", function()
  -- red under: the grip built without `isLocked` (drawn while locked), or no sync on the lock's write.
  withWindow(function(f)
    lockHistory(true)
    assertFalse(f.resizeGrip:IsShown(), "a locked window wears no grip")
    local n = sizings(f, function() f.resizeGrip:__fire("OnMouseDown", "LeftButton") end)
    assertEqual(n, 0, "a locked press starts no sizing")
    lockHistory(false)
  end)
end)

test("History grip: unlocking shows the grip again, and it resizes", function()
  -- red under: a grip hidden on lock and never shown back (no sync on the unlock).
  withWindow(function(f)
    lockHistory(true)
    lockHistory(false)
    assertTrue(f.resizeGrip:IsShown(), "the grip is back once unlocked")
    local n = sizings(f, function()
      f.resizeGrip:__fire("OnMouseDown", "LeftButton")
      f.resizeGrip:__fire("OnMouseUp", "LeftButton")
    end)
    assertEqual(n, 1, "an unlocked press sizes")
  end)
end)

test("History grip: fold then expand while locked keeps the grip hidden", function()
  -- red under: W.Fold showing the grip on expand (a host gripShown, or a grip with no `isLocked`).
  withWindow(function(f)
    lockHistory(true)
    click(f)
    click(f)
    assertFalse(B:IsFolded(), "expanded again")
    assertFalse(f.resizeGrip:IsShown(), "expanded while locked: still no grip")
    lockHistory(false)
    assertTrue(f.resizeGrip:IsShown(), "and back once unlocked")
  end)
end)

test("History grip: locked while the window is closed, the grip stays hidden when it opens", function()
  -- red under: a grip that reads the lock only at build or only on a write it saw while shown.
  withWindow(function(f)
    B:Hide()
    lockHistory(true)
    B:Show()
    assertTrue(f:IsShown())
    assertFalse(f.resizeGrip:IsShown(), "opened locked: no grip")
    lockHistory(false)
  end)
end)

test("History grip: every lock route moves it (verb, lock all, profile adopt)", function()
  -- red under: a route that writes the lock without the sync (the grip then lags the lock).
  withWindow(function(f)
    local p = NS.db.profile.settings.farm.panel
    local farmLocked = p.locked
    local ok, err = pcall(function()
      NS.Browser.RunVerb("lock")
      assertFalse(f.resizeGrip:IsShown(), "/lh history lock")
      NS.Browser.RunVerb("unlock")
      assertTrue(f.resizeGrip:IsShown(), "/lh history unlock")
      B.LockAll(true)
      assertFalse(f.resizeGrip:IsShown(), "Lock frame / launcher Locked (lock all)")
      B.LockAll(false)
      assertTrue(f.resizeGrip:IsShown(), "lock all off")
      -- A profile switch, copy or reset lands on the adopt path with the new profile's lock.
      NS.db.profile.settings.windowLocked = true
      B:AdoptProfile()
      assertFalse(f.resizeGrip:IsShown(), "a profile adopted locked")
      NS.db.profile.settings.windowLocked = false
      B:AdoptProfile()
      assertTrue(f.resizeGrip:IsShown(), "a profile adopted unlocked")
    end)
    p.locked = farmLocked
    if not ok then error(err, 0) end
  end)
end)

test("History grip: the lock reaches the library's grip (isLocked), not a host SetShown", function()
  -- Pins the migration: the library reads History's lock (grip:IsLocked) and hides the grip itself.
  -- red under: Browser.lua passing no `isLocked`, or hiding the grip by hand.
  withWindow(function(f)
    local grip = f.resizeGrip
    assertEqual(type(grip.IsLocked), "function", "a Core 22 grip")
    assertFalse(grip:IsLocked())
    NS.db.profile.settings.windowLocked = true          -- raw: no write, no reaction
    assertTrue(grip:IsLocked(), "the grip reads B:IsLocked at call time")
    grip:Sync()
    assertFalse(grip:IsShown(), "and the library's Sync hides it")
    NS.db.profile.settings.windowLocked = false
    grip:Sync()
    local src = T.Loader.readFile("modules/Browser.lua")
    assertTrue(src:find("isLocked = ", 1, true) ~= nil, "Browser.lua passes isLocked")
    assertTrue(src:find("resizeGrip:SetShown", 1, true) == nil and src:find("resizeGrip:Hide", 1, true) == nil,
      "no hand-rolled grip visibility")
  end)
end)
