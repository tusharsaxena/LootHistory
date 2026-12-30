-- tests/toast_layout_support.lua -- the Toasts page's Layout tab for a suite: shown on one feed and type,
-- and everything put back after. Not a suite. Shared by tests/test_panel_toast_layout.lua and
-- tests/test_toast_save_boxes.lua; it keeps no state, so each may load its own copy.

local T = _G.LH_TEST
local NS, mocks = T.NS, T.mocks
local assertTrue = T.assertTrue

local S = dofile("tests/panel_support.lua")
local AceGUI = S.AceGUI

-- The kit's mock AceGUI keeps every widget it ever made in AceGUI.__created, and each of this suite's
-- renders is a few hundred of them: kept, they took the run 6-7 MB past the leak gate (testing-§15).
-- Each case trims the list back to the length it found, so only the widgets this case made go. Every
-- other reader slices the list after an index it took itself or scans it for its own labels, and no
-- other suite looks for the Layout tab's widgets, so nothing they read is lost.
local function test(name, fn)
  T.test(name, function()
    local mark = #AceGUI.__created
    local ok, err = pcall(fn)
    for i = #AceGUI.__created, mark + 1, -1 do AceGUI.__created[i] = nil end
    if not ok then error(err, 0) end
  end)
end
local show, findByLabel = S.show, S.findByLabel

local C = NS.Constants
local K = C.GainKind
local TP = NS.ToastsPage
local TLP = NS.ToastLayoutPage
local TL = NS.ToastLayout

local function panel() return mocks.__subcategories["Toasts"] end
local function stored(fid) return NS.db.profile.settings.toasts.feeds[fid or "main"].layouts end
local function ids(list) return table.concat(list or {}, ",") end

--- Run the timers queued since `mark` (the editor's and the library's next-frame redraws).
local function settle(mark)
  local q = mocks.__timers
  while #q > mark do
    local t = table.remove(q, mark + 1)
    if t.fn then t.fn() end
  end
end

--- The widgets the page builds while `fn` runs, in creation order.
local function built(fn)
  local before = #AceGUI.__created
  fn()
  local out = {}
  for i = before + 1, #AceGUI.__created do out[#out + 1] = AceGUI.__created[i] end
  return out
end

--- Show the page on feed `fid`'s Layout tab, on toast type `kind`, run `fn(widgets, ctx)`, then put
--- the feeds, the editor's picks, the feed pick and the tab back.
local function onLayout(fid, kind, fn)
  local feeds = NS.db.profile.settings.toasts.feeds
  local saved = {}
  for _, f in ipairs(C.TOAST_FEEDS) do saved[f] = NS.Util.DeepCopy(feeds[f]) end
  local ctx = TP.ctx
  TLP._reset()
  -- One render: the tab and the type set first, as the strip's onSelect sets them, so the show that
  -- redraws a page the last case left dirty draws the Layout tab itself; a page that is not dirty is
  -- drawn by the feed pick. The kit's AceGUI keeps every widget it ever made, so each render here is
  -- heap the leak gate counts.
  ctx.activeTab = "Layout"
  ctx.activeSubTab = ctx.activeSubTab or {}
  ctx.activeSubTab.Layout = kind or K.ITEM
  local widgets = built(function() show(panel()) end)
  if #widgets == 0 or TP.Selected() ~= (fid or "main") then
    widgets = built(function() TP.Select(fid or "main") end)
  end
  local mark = #mocks.__timers
  local ok, err = pcall(fn, widgets, ctx)
  for f, v in pairs(saved) do feeds[f] = v end
  NS.ToastModel.Rebuild()
  TLP._reset()
  -- Hidden first, so the redraws the case queued (the editor's, the library's shownWhen switch) only
  -- mark the page dirty when they run here, and none is left armed for the next case.
  panel():Hide()
  settle(mark)
  ctx.activeTab = "General"
  TP.Select("main")
  NS.Toasts:RefreshConfig()
  if not ok then error(err, 0) end
end

--- The widget labeled `label` in `widgets`, asserted present.
local function control(widgets, label)
  local w = findByLabel(widgets, label)
  assertTrue(w ~= nil, "a control labeled " .. label)
  return w
end

--- The widgets the library's next-frame re-render (a shownWhen selector's change) builds.
local function switched(mark) return built(function() settle(mark) end) end

local function slotOf(slot, kind) return TL.Normalize(stored()[kind or K.ITEM], kind or K.ITEM).slots[slot] end

--- The first Label in `widgets` whose text holds `needle` (plain), or nil.
local function labelWith(widgets, needle)
  for _, w in ipairs(widgets) do
    if w.type == "Label" and type(w.text) == "string" and w.text:find(needle, 1, true) then return w end
  end
  return nil
end

--- Count the toasts' SETTINGS_CHANGED sends while `fn` runs (one per Schema write of a layout).
local function writes(fn)
  local sends, real = 0, NS.bus.SendMessage
  NS.bus.SendMessage = function(self, msg, reason, ...)
    if msg == NS.MSG.SETTINGS_CHANGED and reason == "toasts" then sends = sends + 1 end
    return real(self, msg, reason, ...)
  end
  local ok, err = pcall(fn)
  NS.bus.SendMessage = real
  if not ok then error(err, 0) end
  return sends
end

return { test = test, panel = panel, stored = stored, ids = ids, settle = settle, built = built,
  onLayout = onLayout, control = control, find = findByLabel, switched = switched, slotOf = slotOf,
  labelWith = labelWith, writes = writes }
