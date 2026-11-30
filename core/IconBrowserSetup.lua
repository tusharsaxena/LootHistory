local _, NS = ...
-- core/IconBrowserSetup.lua: NS.IconBrowserLib from LibKa0s-IconBrowser-1.0, the icon browser's seam
-- (library-stack-§7; #34b, spec docs/superpowers/specs/2026-11-28-34b-tooltip-config-design.md 2.2, A8).
-- Quick Comms' core/IconBrowserSetup.lua is the shape followed.
--
-- Two callers read it, both at call time: settings/PanelTooltip.lua builds the one browser with
-- `IB:New` on the first icon pick of the Tooltip page's segment editor, and opens it from each
-- container's icon and Choose icon... button; and modules/HoldingsTip.lua (with the editor's
-- swatch) reads the glyph helpers, IsGlyph, ValidColor, Tint and ColorFrom, to draw a picked glyph
-- in its container's color (feedback round F22: the Glyphs tab is offered, and the addon ships the
-- full glyph set, `LibKa0s icons: all` in CLAUDE.md).
--
-- An absent major means no browser and no glyph. The stub has no New, so the editor's icon buttons
-- are drawn disabled and their tooltip says why (NS.LIBKA0S_MISSING); IsGlyph answers nil for every
-- icon, so every mark draws as an item icon; ColorFrom stores none; Tint answers no color (nothing
-- asks it, since no icon is a glyph). ValidColor keeps the real check
-- (Quick Comms' core/IconBrowserSetup.lua stub, the shape followed), so the schema's validate never
-- refuses a stored color a degraded install could not draw anyway.

local IB = LibStub and LibStub("LibKa0s-IconBrowser-1.0", true)

local function validColor(v)
  if v == nil or v == false then return true end
  if type(v) == "string" and v:match("^%x%x%x%x%x%x$") and v == v:lower() then return true end
  return false, "badColor"
end

NS.IconBrowserLib = IB or {
  IsGlyph = function() return nil end,
  ValidColor = validColor,
  ColorFrom = function() return false end,
  Tint = function() return nil end,
}
