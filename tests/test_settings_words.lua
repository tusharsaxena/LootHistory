-- tests/test_settings_words.lua -- the words on the settings pages (settings review 2026-12-31, D-1 to
-- D-14): every row a page draws says its default in its tooltip, as "Default: <value>.", after what the
-- row does and before its "Needs" and "Multiplied by" tails (options-ui-§32), and the sentence agrees
-- with the row's own default, so changing one without the other fails here. Then the labels the review
-- renamed, and what grays.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

-- The pages this suite reads. Master controls, the skin and the composed blocks are the library's rows.
local PAGES = { General = true, Tooltip = true, Toasts = true, Farm = true, Gold = true }
-- Rows whose default no number, word or list entry names, with the words they use.
local SAID = {
  ["settings.excludedSources"] = "every source ticked",
}
for _, fid in ipairs({ "main", "progress", "extra" }) do
  SAID["settings.toasts.feeds." .. fid .. ".hideSources"] = "none ticked"
end

local UNIT = { px = "px", seconds = "seconds", minutes = "minutes" }

--- The text of the list entry whose value is `v`, without color codes: "Poor", never "Poor and above". Nil
--- when `row` has no list or no entry holds `v`.
local function listLabel(row, v)
  for _, o in ipairs(type(row.values) == "table" and row.values or {}) do
    if type(o) == "table" and o.value == v then
      return (o.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub(" and above$", ""))
    end
  end
end

--- The number `v` as `row` words it: a percentage, or the number with the unit the label names.
local function numberText(row, v)
  if row.isPercent then return ("%d%%"):format(v * 100 + 0.5) end
  local unit = UNIT[(row.label:match("%((%a+)[^()]*%)$")) or ""]
  if unit and unit ~= "px" and v == 1 then unit = unit:sub(1, -2) end
  return ("%g"):format(v) .. (unit and " " .. unit or "")
end

--- The value `row` ships with, as a player reads it: on or off, the list's own label, or the number with
--- the unit its label names.
local function said(row)
  local v = row.default
  if SAID[row.path] then return SAID[row.path] end
  if row.type == "bool" then return v and "on" or "off" end
  local label = listLabel(row, v)
  if label then return label end
  if type(v) == "string" then return v == "" and "None" or v end
  if type(v) == "number" then return numberText(row, v) end
  return nil
end

--- The rows a page draws itself: not a library row (its stamp or its group), and not one a host control
--- draws (skipRender).
local function drawnRows(page)
  local out = {}
  for _, row in ipairs(NS.Schema.Schema) do
    if row.page == page and not row.skipRender and not row.defaultAfter and row.type ~= "color"
      and row.group ~= NS.Schema.MASTER_GROUP then out[#out + 1] = row end
  end
  return out
end

test("Settings words: every row says its default once, before its tails", function()
  -- red under: a default changed in defaults/Profile.lua with its sentence left behind, a row added
  -- without one, or the sentence written after "Needs ..." or "Multiplied by ...".
  for page in pairs(PAGES) do
    local rows = drawnRows(page)
    assertTrue(#rows > 5, page .. " has rows to read")
    for _, row in ipairs(rows) do
      local tip, want = tostring(row.tooltip), said(row)
      assertTrue(want ~= nil, row.path .. ": a default this suite can name")
      local at = tip:find("Default: " .. want .. ".", 1, true)
      assertTrue(at ~= nil, row.path .. " says Default: " .. want .. ". It reads: " .. tip)
      assertEqual(select(2, tip:gsub("Default: ", "")), 1, row.path .. " says it once")
      local rest = tip:sub(at + #("Default: " .. want .. "."))
      assertTrue(rest == "" or rest:find("^ Needs ") ~= nil or rest:find("^ Multiplied by ") ~= nil,
        row.path .. ": only its tails follow the default, not '" .. rest .. "'")
    end
  end
end)

test("Settings words: no label passes 40 characters", function()
  -- red under: a label the panel would cut (options-ui-§21).
  for page in pairs(PAGES) do
    for _, row in ipairs(drawnRows(page)) do
      assertTrue(#row.label <= 40, row.path .. ": '" .. row.label .. "' is " .. #row.label)
    end
  end
end)

local function labels(want)
  for path, label in pairs(want) do
    local row = NS.Schema:FindRow(path)
    assertTrue(row ~= nil, path .. " is a row")
    assertEqual(row.label, label, path)
  end
end

test("Settings words: General's renamed rows, and Record gold gray while the ledger is off", function()
  -- red under: the old labels back, or Record gold live while nothing records gold (options-ui-§22).
  labels{ ["settings.rowHeight"] = "Row height (px)", ["settings.timelineMaxLines"] = "Maximum Timeline lines" }
  local gold, saved = NS.Schema:FindRow("settings.recordGold"), NS.Schema:Get("settings.trackLedger")
  NS.Schema:Set("settings.trackLedger", false)
  local off = gold.disabledIf(gold)
  NS.Schema:Set("settings.trackLedger", true)
  local on = gold.disabledIf(gold)
  NS.Schema:Set("settings.trackLedger", saved)
  assertTrue(off, "gray with the ledger off"); assertFalse(on, "live with it on")
end)

test("Settings words: the Tooltip page's renamed rows, and the whole page gray while the ledger is off", function()
  -- red under: the old labels back, a tail naming the lead switch by its old label, or a live row on a
  -- block that cannot draw (options-ui-§22): the block needs the ledger.
  labels{ ["settings.tooltip.enabled"] = "Show holdings in tooltips",
    ["settings.tooltip.totalMin2"] = "Show a Total only for 2 or more holders",
    ["settings.tooltip.warband"] = T.forever and "Show the Account" or "Show the Warband",
    ["settings.tooltip.separator"] = "Show the separator line" }
  local ST, saved = NS.SchemaTooltip, NS.Schema:Get("settings.trackLedger")
  assertEqual(ST.NEEDS_ENABLED, "Needs " .. NS.Schema:FindRow("settings.tooltip.enabled").label .. ".")
  for _, on in ipairs({ false, true }) do
    NS.Schema:Set("settings.trackLedger", on)
    local live, reason = {}, NS.TooltipPage._rowReason(NS.Constants.Container.BAGS)
    for _, row in ipairs(drawnRows("Tooltip")) do live[#live + 1] = not row.disabledIf(row) end
    NS.Schema:Set("settings.trackLedger", saved)
    assertEqual(#live, 13, "every row the page draws itself has a parent")
    for i, l in ipairs(live) do assertEqual(l, on, "row " .. i) end
    assertEqual(reason, not on and ST.NEEDS_LEDGER or nil, "the container rows give the same reason")
  end
end)

test("Settings words: the Toasts page's renamed rows on every feed, and the tails that name them", function()
  -- red under: an old label back on one feed, or a tail naming a switch by its old label.
  local want = { grow = "Growth direction", gap = "Toast spacing (px)", bgType = "Background type",
    bgTexture = "Background texture", fontSize2 = "Secondary font size", iconZoom = "Icon crop (%)",
    iconAlpha = "Icon opacity", enterTime = "Enter duration (seconds)", hold = "Hold duration (seconds)",
    fade = "Exit duration (seconds)", timerBar = "Show the countdown bar", barTrack = "Show the background track",
    shown = "Maximum toasts", ilvl = "Show item level", counts = "Show how many you hold", source = "Show the source" }
  for _, fid in ipairs({ "main", "progress", "extra" }) do
    for leaf, label in pairs(want) do labels{ ["settings.toasts.feeds." .. fid .. "." .. leaf] = label } end
  end
  labels{ ["settings.toasts.hideAlerts"] = "Hide loot and money alerts" }
  local function tip(leaf) return NS.Schema:FindRow("settings.toasts.feeds.main." .. leaf).tooltip end
  assertEqual(tip("barHeight"), "How thick the bar is. Default: 1 px. Needs Show the countdown bar.")
  assertTrue(tip("barTrackColor"):find("Needs Show the background track.", 1, true) ~= nil)
  -- Each feed says its own default, not the first feed's.
  assertTrue(tip("grow"):find("Default: Up.", 1, true) ~= nil)
  assertTrue(NS.Schema:FindRow("settings.toasts.feeds.progress.grow").tooltip:find("Default: Down.", 1, true) ~= nil)
end)

test("Settings words: the Farm page's renamed rows", function()
  -- red under: the old labels back.
  labels{ ["settings.farm.hudBasis"] = "Gross or net values",
    ["settings.farm.auto.endIdle"] = "End after idle (minutes, 0 = never)",
    ["settings.farm.auto.shortest"] = "Minimum session kept (minutes, 0 = all)",
    ["settings.farm.auto.noticeSec"] = "Notice duration (seconds)" }
end)

test("Settings words: the page Defaults buttons say what they restore", function()
  -- red under: one page's button worded apart from the others (options-ui-§33).
  for name, page in pairs({ Tooltip = NS.TooltipPage, Toasts = NS.ToastsPage, Farm = NS.FarmPage, Gold = NS.GoldPage }) do
    local open = "Restore every " .. name .. " setting on this profile to its default: "
    assertEqual(page.DEFAULTS_TOOLTIP:sub(1, #open), open, name)
    assertTrue(page.DEFAULTS_TOOLTIP:find(" Other pages are not changed.", 1, true) ~= nil, name)
  end
end)
