-- tests/test_browser_fold.lua — the History window folds to its title bar (MIN-LH; standalone-windows
-- *The minimize mark*, standard v2.132.0; LibKa0s#137 and #139, the owner's rulings D1 to D9 of
-- 2026-12-14, Ka0sAddonsCommonTasks docs/2026-12-13-ISSUE_BATCH/M6_MINIMIZE_ROLLOUT.md).
--
-- The characterization cases came first and were green before the fold existed: an open window shows
-- every band under its title bar and its grip, and a title-bar drag saves the window's own height.
-- The fold's cases follow them.
local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

local B = NS.Browser

--- Run `fn(f)` with the History window open at 1200 x 640, the visibility row at "always", History
--- unlocked, and settings.window, the window's size and test mode put back after.
local function withWindow(fn)
  local s = NS.db.profile.settings
  local saved = { vis = s.visibility, lock = s.windowLocked, window = s.window }
  s.visibility, s.windowLocked = "always", false
  local BT = NS.BrowserTable
  local ok, err = pcall(function()
    B:Show()
    local f = B:GetWindow()
    local gw, gh = f:GetWidth(), f:GetHeight()
    f:SetSize(1200, 640)
    local ok2, err2 = pcall(fn, f)
    f:SetSize(gw, gh)
    if not ok2 then error(err2, 0) end
  end)
  if BT.testMode then BT:SetTestMode(false) end
  B:Hide()
  s.visibility, s.windowLocked, s.window = saved.vis, saved.lock, saved.window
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
