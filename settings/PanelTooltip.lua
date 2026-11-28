local _, NS = ...
NS.TooltipPage = NS.TooltipPage or {}
local TT = NS.TooltipPage
local O = NS.Options

-- The Tooltip page (#34b, spec docs/superpowers/specs/2026-11-28-34b-tooltip-config-design.md section 2;
-- D33, options-ui-§13): a settings page of its own, between General and Toasts, whose strip is
-- settings/SchemaTooltip.lua's two tabs, General first. Every row is an ordinary schema row, so the
-- generic tabbed renderer draws them; the three whole-value rows are skipRender, drawn by the
-- Containers tab's segment editor (M5.3). Reset tooltip layout closes the Containers tab (the Toasts
-- page's Reset style to skin precedent; options-ui-§14's acts go last on their tab).
--
-- The page Defaults is page-wide (options-ui-§13): every Tooltip row back to its default.

local L = NS.L

local function redraw()
  if TT.ctx then O.RefreshPanel(TT.ctx, true) end
end

--- Reset tooltip layout (spec 2.3): the container order, the hidden set, the icons, the icon size and
--- the layout back to their defaults, as one bulk reset (debug-logging-§10). Whether the block shows,
--- and what closes it, are left as they are.
function TT.ResetLayout()
  local S = NS.Schema
  local want = {}
  for _, path in ipairs(NS.SchemaTooltip.LAYOUT_PATHS) do want[path] = true end
  S.BulkBegin("reset", NS.SchemaTooltip.PAGE)
  local ok, err = pcall(function()
    for _, row in ipairs(S.Schema) do
      if want[row.path] then S:ApplyDefault(row) end
    end
  end)
  S.BulkEnd("reset", NS.SchemaTooltip.PAGE, not ok)
  redraw()
  if not ok then error(err, 0) end
  return true
end

if type(StaticPopupDialogs) == "table" then
  StaticPopupDialogs["KA0S_LOOTHISTORY_RESET_TIP_LAYOUT"] = {
    text = "Put the tooltip's container order, icons, icon size and layout back to their defaults?",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function() TT.ResetLayout() end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
    preferredIndex = 3,
  }
end

--- The Reset tooltip layout button's click: asks first, or resets at once where nothing can ask.
function TT.ConfirmReset()
  if type(StaticPopup_Show) == "function" then
    StaticPopup_Show("KA0S_LOOTHISTORY_RESET_TIP_LAYOUT")
  else
    TT.ResetLayout()
  end
end

-- ── the host-drawn blocks ────────────────────────────────────────────────────────────────────

local function containerActs(ctx)
  O.InlineButtonPair(ctx,
    { text = L["Reset tooltip layout\226\128\166"],
      tooltip = L["Put the container order, the hidden containers, the icons, the icon size and the layout back to their defaults. Asks first."],
      onClick = function() TT.ConfirmReset() end }, nil)
end

TT.AFTER_GROUP = { Containers = containerActs }

local TAB_OPTS = {
  rerender = function(ctx) O.RefreshPanel(ctx, true) end,
}

local function render(ctx)
  O.ClearScroll(ctx)
  O.RenderTabbedSchema(ctx, NS.SchemaTooltip.PAGE, TT.AFTER_GROUP, nil, TAB_OPTS)
  if ctx.scroll and ctx.scroll.DoLayout then ctx.scroll:DoLayout() end
end
TT._render = render   -- tests only

TT.DEFAULTS_TOOLTIP = "Restores every setting on the Tooltip page to its default. Other pages are not changed."

--- The page builder (settings/Panel.lua P:Register, between General and Toasts).
function TT.Build(mainCategory)
  local ctx = O.CreatePanel(nil, "Tooltip", {
    pageKey = NS.SchemaTooltip.PAGE, defaultsButton = true,
    defaultsTooltip = TT.DEFAULTS_TOOLTIP .. " " .. O.KEYBINDS_UNCHANGED,
  })
  TT.ctx = ctx
  ctx.panel.defaultsOnClick = function() O.RestoreDefaults(NS.SchemaTooltip.PAGE, ctx); redraw() end
  O.SetRenderer(ctx, render)
  Settings.RegisterCanvasLayoutSubcategory(mainCategory, ctx.panel, "Tooltip")
end
