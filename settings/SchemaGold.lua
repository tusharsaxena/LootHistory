local _, NS = ...
NS.SchemaGold = NS.SchemaGold or {}
local SGo = NS.SchemaGold
local L = NS.L
-- Load-time read: defaults/ loads above this file, and settings/Schema.lua below it appends SGo.Rows()
-- after the Farm rows, before its runtime is built (LootHistory.toc).
local PD = NS.defaults.profile

-- The Gold page's rows (#60): what the gold data source writes on a broker bar, and where the gold
-- periods' week begins. A page of their own since 2026-12-29 (the owner): they were a heading halfway
-- down General > Interface, which the broker's right click could only open at the top. One tab, General
-- (options-ui-§13: a one-tab page is exempt from the two-line floor, and General is past its eight tabs).
-- Their reason, "gold", is heard by the gold pages and the broker text; the History window's chrome and
-- filter read neither (B:OnSettingsChanged returns at once).

SGo.PAGE = "Gold"

local function changed()
  if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "gold") end
end

local ROWS = {
  { path = "settings.gold.text", default = PD.settings.gold.text, type = "string", widget = "Dropdown",
    page = SGo.PAGE, group = "General", label = L["Gold broker text"],
    values = { { value = "account", text = L["Account total"] }, { value = "char", text = L["This character"] },
      { value = "charSession", text = L["This character and session"] } },
    tooltip = L["What the gold display for broker bars shows. Default: This character and session."],
    onChange = changed },
  { path = "settings.gold.weekStart", default = PD.settings.gold.weekStart, type = "string", widget = "Dropdown",
    page = SGo.PAGE, group = "General", label = L["Week starts on"],
    values = { { value = "reset", text = L["Weekly reset"] }, { value = "monday", text = L["Monday"] } },
    tooltip = L["Where This week and Last week begin on the Gold pages and in the gold tooltip. Default: Weekly reset."],
    onChange = changed },
}

function SGo.Rows() return ROWS end
