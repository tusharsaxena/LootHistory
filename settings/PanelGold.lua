local _, NS = ...
NS.GoldPage = NS.GoldPage or {}
local GP = NS.GoldPage
local O = NS.Options

-- The Gold page (#60; its own page since 2026-12-29, the owner), between Farm and Profiles: the gold
-- data source's text and the gold week. settings/PanelFarm.lua's shape over settings/SchemaGold.lua's
-- one tab. The gold broker's right click opens it (modules/GoldBroker.lua). Record gold stays on General
-- > Capture, beside the ledger switch it depends on.

GP.DEFAULTS_TOOLTIP = "Restore every Gold setting on this profile to its default: the gold broker and the gold "
  .. "tooltip. Other pages are not changed."

--- The page builder (settings/Panel.lua P:Register, after Farm and before Profiles).
function GP.Build(mainCategory)
  local page, title = NS.SchemaGold.PAGE, NS.L["Gold"]
  local ctx = O.CreatePanel(nil, title, {
    pageKey = page, defaultsButton = true,
    defaultsTooltip = GP.DEFAULTS_TOOLTIP .. " " .. O.KEYBINDS_UNCHANGED,
  })
  GP.ctx = ctx
  ctx.panel.defaultsOnClick = function() O.RestoreDefaults(page, ctx) end
  O.SetRenderer(ctx, function(c)
    O.ClearScroll(c)
    O.RenderTabbedSchema(c, page)
  end)
  Settings.RegisterCanvasLayoutSubcategory(mainCategory, ctx.panel, title)
end
