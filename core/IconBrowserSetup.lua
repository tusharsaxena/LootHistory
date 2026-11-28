local _, NS = ...
-- core/IconBrowserSetup.lua: NS.IconBrowserLib from LibKa0s-IconBrowser-1.0, the icon browser's seam
-- (library-stack-§7; #34b, spec docs/superpowers/specs/2026-11-28-34b-tooltip-config-design.md 2.2, A8).
-- Quick Comms' core/IconBrowserSetup.lua is the shape followed.
--
-- One caller reads it, at call time: settings/PanelTooltip.lua builds the one browser with `IB:New`
-- on the first icon pick of the Tooltip page's segment editor, and opens it from each container's
-- icon button.
--
-- An absent major means no browser. The stub has no New, so the editor's icon buttons are drawn
-- disabled and their tooltip says why (NS.LIBKA0S_MISSING). This addon reads no other member of the
-- library (no glyphs: the Glyphs tab is hidden, spec A6), so the stub carries none.

local IB = LibStub and LibStub("LibKa0s-IconBrowser-1.0", true)

NS.IconBrowserLib = IB or {}
