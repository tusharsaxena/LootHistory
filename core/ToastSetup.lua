local addonName, NS = ...

-- core/ToastSetup.lua — wires the addon into LibKa0s-Toast-1.0 (library-stack-§7; LH#61): the shell
-- under the notice of an automatic farm session (modules/FarmAutoNotice.lua). The shell owns the
-- lifetime (the countdown, its hover pause, the close mark and the right-click), the HIGH alert tier,
-- the drag and the sound; the module owns what the card says and the settings it reads. The gain
-- toasts are LibKa0s-Feed-1.0's (core/FeedSetup.lua), not this.
--
--   NS.NewToast(d)     d.owner = addonName (the folder name) unless given, then Toast:New(d);
--                      NS.ToastStub without the major
--   NS.ToastStub       an instance's surface with every member answering what an empty toast answers,
--                      so nothing shows and nothing raises
--   NS.TOAST_PREVIEW   the key Preview queues under, for Remove
--
-- LOAD-BEARING position (LootHistory.toc): modules/FarmAutoNotice.lua calls NS.NewToast at file load.

local Toast = LibStub and LibStub("LibKa0s-Toast-1.0", true)   -- silent: a missing major degrades

NS.TOAST_PREVIEW = Toast and Toast.PREVIEW or "preview"

NS.ToastStub = {
  Show = function() return false end, Dismiss = function() end, Remove = function() return 0 end,
  Clear = function() end, Hold = function() end, Release = function() end,
  Preview = function() end, Pause = function() end, Resume = function() end,
  Attach = function() end, Refresh = function() end, ResetPosition = function() end,
  SetStack = function() return 1, "DOWN" end, Visible = function() return {} end,
  FrameFor = function() return nil end, SetAlpha = function() return 1 end,
  Current = function() return nil end, Frame = function() return nil end,
  Stats = function() return { built = false, shown = false, waiting = 0, held = false,
    paused = false, sticky = false, keys = {}, visible = 0, visibleKeys = {},
    stack = 1, grow = "DOWN" } end,
}

--- One toast for descriptor `d` (`d.build` is required), its look following this addon's skin owner;
--- the stub when the major is absent.
function NS.NewToast(d)
  if not Toast then return NS.ToastStub end
  d.owner = d.owner or addonName
  return Toast:New(d)
end
