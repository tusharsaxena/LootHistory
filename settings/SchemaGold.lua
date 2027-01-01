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
-- Two subsections since 2026-12-31 (the settings review): the bar's text, then what the tooltip shows.
-- Their reason, "gold", is heard by the gold pages and the broker text; the History window's chrome and
-- filter read neither (B:OnSettingsChanged returns at once).

SGo.PAGE = "Gold"

local function changed()
  if NS.bus then NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "gold") end
end

SGo.BROKER_SUBGROUP, SGo.TOOLTIP_SUBGROUP = L["Gold broker"], L["Gold tooltip"]

local function noCharacters() return NS.Schema:Get("settings.gold.tipCharacters") == false end

--- One *Gold tooltip* row: what modules/GoldTip.lua's GP.Contents reads each time the tooltip opens.
local function tipRow(leaf, spec)
  spec.path, spec.default = "settings.gold." .. leaf, PD.settings.gold[leaf]
  spec.page, spec.group, spec.subgroup, spec.onChange = SGo.PAGE, "General", SGo.TOOLTIP_SUBGROUP, changed
  return spec
end

local ROWS = {
  { path = "settings.gold.text", default = PD.settings.gold.text, type = "string", widget = "Dropdown",
    page = SGo.PAGE, group = "General", subgroup = SGo.BROKER_SUBGROUP, label = L["Gold broker text"],
    values = { { value = "account", text = L["Account total"] }, { value = "char", text = L["This character"] },
      { value = "charSession", text = L["This character and session"] } },
    tooltip = L["What the gold display for broker bars shows. Default: This character and session."],
    onChange = changed },
  { path = "settings.gold.weekStart", default = PD.settings.gold.weekStart, type = "string", widget = "Dropdown",
    page = SGo.PAGE, group = "General", subgroup = SGo.BROKER_SUBGROUP, label = L["Week starts on"],
    values = { { value = "reset", text = L["Weekly reset"] }, { value = "monday", text = L["Monday"] } },
    tooltip = L["Where This week and Last week begin on the Gold pages and in the gold tooltip. Default: Weekly reset."],
    onChange = changed },
  tipRow("tipCharacters", { type = "bool", widget = "CheckBox", label = L["Show characters"],
    tooltip = L["Show each character's gold in the gold tooltip. Default: on."] }),
  tipRow("tipMaxCharacters", { type = "number", widget = "Slider", min = 1, max = 30, step = 1,
    label = L["Maximum characters"],
    tooltip = L["The most characters the gold tooltip lists. Default: 15. Needs Show characters."],
    disabledIf = noCharacters }),
  tipRow("tipChart", { type = "bool", widget = "CheckBox", label = L["Show the 30-day chart"],
    tooltip = L["Show everyone's gold over the last 30 days as a line in the gold tooltip. Default: on."] }),
  tipRow("tipChanges", { type = "bool", widget = "CheckBox", label = L["Show changes by period"],
    tooltip = L["Show how everyone's gold changed over each period in the gold tooltip. Default: on."] }),
}

function SGo.Rows() return ROWS end
