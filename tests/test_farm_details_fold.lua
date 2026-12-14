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
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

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
