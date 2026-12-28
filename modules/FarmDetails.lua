local addonName, NS = ...
-- luacheck: ignore 212/self
NS.FarmDetails = NS.FarmDetails or {}
local FD = NS.FarmDetails
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above
local FarmList = NS.FarmList    -- load-time upvalue: modules/FarmList.lua loads above
local C = NS.Constants
local L = NS.L

-- modules/FarmDetails.lua — a farm session's two reading windows (#39, farm spec
-- docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §7.3, §7.4; mockups #39 "Details window"
-- and "Summary at Finish").
--
--   LootHistoryFarmDetails   seven tabs (Items, Money, Currencies, Costs, Activity, Kills, Log), each
--                            one FarmList (Kills, LH-FK, is modules/FarmKillsView.lua's two); resizable, the size ticks relaying the columns only and the
--                            rebind and the save running once, on release; the Log binds only the
--                            visible slice of up to 2000 lines
--   LootHistoryFarmSummary   the finished session at a glance (the post-farm screen, F9): the HUD with
--                            its Finished badge and two meta lines, then the Activity, Top items
--                            and By source tables; Details · Close
--
-- Both are SECONDARY WINDOWS (standalone-windows): more than one surface opens them (the panel, the
-- Finish verb and, from M4.4, the Farm tab and the sessions list), so neither is a companion and
-- each carries settings and close. Both sit on C.LAYERS.STRATA.WINDOW (HIGH, frame-layering-§1 T4,
-- the History window's tier), toplevel and clamped, and refuse to show while stood down or while
-- General visibility hides the addon's windows.
--
-- A window shows a session REFERENCE, { store = "live"|"sim"|"test", char, id }, with id nil for
-- the character's open session (FD.Ref, FD.Resolve). The Details window re-reads on FARM_CHANGED
-- (coalesced 0.25 s); one showing the open session follows it into the saved list when it finishes,
-- and either window closes when its session is gone (deleted, discarded, a simulation's store
-- released). `settings.farm.details` ({ point, x, y, w, h }) is the Details window's named
-- non-setting state (§4.5); this file is its only writer.

-- The Details window's size (#46 F66). The minimum holds the widest tab, Items, whole: its fixed
-- columns (Qty 40, four 110 px money columns, Source 76: 556), the list's scroll bar (24), the side
-- padding (2 x 10) and a 160 px name column make 760; the default gives the name column 160 more.
-- A money column of 110 px holds a full 12,345g 67s 89c, one that can go negative (the Log's Value)
-- takes 114 for the minus sign.
local DEFAULT_W, DEFAULT_H, MIN_W, MIN_H = 920, 420, 760, 300
FD.DEFAULT_W, FD.DEFAULT_H, FD.MIN_W, FD.MIN_H = DEFAULT_W, DEFAULT_H, MIN_W, MIN_H
local MONEY_W, SIGNED_MONEY_W = 110, 114
local SUMMARY_W = 380
-- TAB_W fits seven tabs and the Export button in the 740 px the minimum leaves (LH-FK: 8 x 84 + 7 x 4).
local TITLE_H, TAB_H, TAB_W, PAD, NOTE_H = 30, 26, 84, 10, 18
local COALESCE = 0.25
local BTN_W, BTN_H = 72, 20
local TOP_N = 3

FD.TABS = { "Items", "Money", "Currencies", "Costs", "Activity", "Kills", "Log" }
local KILLS = "Kills"   -- the Kills tab (LH-FK) is modules/FarmKillsView.lua's, not a SPECS list

-- The reasons a SAVED session's window can be touched by (an open session's moves on every one).
local SAVED_REASONS = { finish = true, rename = true, delete = true, store = true }
local PAUSE_WORDS = { manual = "manual", idle = "idle", afk = "AFK", standDown = "addon disabled", left = "left the instance" }

local details, summary   -- the two frames, built on first show

local function debug(fmt, ...)
  if NS.State.debug and NS.Debug then NS.Debug("UI", fmt, ...) end
end

local function settings() return (NS.db and NS.db.profile and NS.db.profile.settings) or {} end
local function farmSettings() return settings().farm or {} end

-- Costs need ledger capture (§5.6): OUT gold rows exist only with both switches on.
local function costsTracked()
  local s = settings()
  return s.trackLedger ~= false and s.recordGold ~= false
end

-- ── the session reference ────────────────────────────────────────────────────────────────────

local function storeKind() return (NS.SimStores and NS.SimStores.farm) and "sim" or "live" end

--- A full reference from a partial one: the store the session lists read now (a simulation's while
--- one runs, else the saved one), this character, and `id` (nil: the open session).
function FD.Ref(ref)
  ref = ref or {}
  return { store = ref.store or storeKind(), char = ref.char or NS.Util.PlayerKey(), id = ref.id }
end

local function storeOf(kind)
  if kind == "test" then return NS.State and NS.State.testFarm end
  if kind == "sim" then return NS.SimStores and NS.SimStores.farm end
  return NS.Farm:LiveStore()
end

--- The session `ref` names, or nil when it is gone. A read: it creates nothing.
function FD.Resolve(ref)
  local store = ref and storeOf(ref.store)
  local mine = store and store[ref.char]
  if not mine then return nil end
  if ref.id == nil then return mine.active end
  for _, s in ipairs(mine.sessions or {}) do
    if s.id == ref.id then return s end
  end
  return nil
end

-- ── names, prices and words (pure over the session) ──────────────────────────────────────────

local function linkName(link) return type(link) == "string" and link:match("%[(.-)%]") or nil end

local function itemName(s, id)
  local it = s.items and s.items[id]
  return (it and linkName(it.link)) or ("item " .. tostring(id))
end

local function currencyName(id)
  return (NS.Compat.CurrencyName and NS.Compat.CurrencyName(id)) or ("currency " .. tostring(id))
end

local function sourceLabel(src) return L[C.SourceLabel[src] or tostring(src or "")] end

--- A source's (or a cost reason's) hue: the History window's source colors (modules/AnalyticsFormat.lua's
--- SOURCE_COLOR, read at call time), so a source reads the same in every window (F8). nil for a key
--- it has no hue for, and the cell keeps the body text.
function FD.SourceColor(src)
  local fmt = NS.Analytics and NS.Analytics._fmt
  local c = fmt and src ~= nil and fmt.SOURCE_COLOR[src]
  if c then return c[1], c[2], c[3] end
  return nil
end

-- The key with the largest count; a tie goes to the key that sorts first.
local function largest(counts)
  local best, n
  for k, v in pairs(counts or {}) do
    if not n or v > n or (v == n and tostring(k) < tostring(best)) then best, n = k, v end
  end
  return best
end

--- An item's per-unit value at `measure`: none for money, the vendor price, or the AH price with
--- the vendor price standing in (F8).
function FD.UnitAt(it, measure)
  if measure == "vendor" then return it.vu end
  if measure == "ah" then return it.au or it.vu end
  return nil
end

local function perUnit(v) return v and FarmModel.Coins(v) or L["n/a"] end

-- The ranked lists' money in gold, silver and copper ("445<g> 92<c>", F7; #46 F64).
local function goldText(copper) return FarmModel.GoldCoins(copper) end

-- Seconds as "1 h 12 m" (or "17 m" under an hour).
local function duration(sec)
  sec = math.max(0, math.floor(sec or 0))
  local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
  if h > 0 then return ("%d h %d m"):format(h, m) end
  return ("%d m"):format(m)
end

-- The Log tab's value measure: AH value (F3 retired the Headline value setting).
local function measureOf() return "ah" end

-- ── the tabs' rows (pure over the session; Kills is modules/FarmKills.lua's) ─────────────────

--- Items: one entry per item, with both per-unit prices, both totals and the largest source.
function FD.ItemRows(s)
  local out = {}
  for id, it in pairs(s.items or {}) do
    out[#out + 1] = { id = id, link = it.link, q = it.q, name = linkName(it.link) or ("item " .. id),
      qty = it.qty, vu = it.vu, au = it.au, vendor = it.qty * (it.vu or 0),
      ah = it.qty * (it.au or it.vu or 0), source = largest(it.src) }
  end
  return out
end

--- Money: one entry per source, with its share of the money looted.
function FD.MoneyRows(s)
  local out, total = {}, 0
  for _, v in pairs(s.money or {}) do total = total + v end
  for src, v in pairs(s.money or {}) do
    out[#out + 1] = { source = src, amount = v, share = total > 0 and v / total or 0 }
  end
  return out
end

--- Currencies: one entry per currency, with its largest source.
function FD.CurrencyRows(s)
  local out = {}
  for id, cur in pairs(s.currencies or {}) do
    out[#out + 1] = { id = id, name = currencyName(id), qty = cur.qty, source = largest(cur.src) }
  end
  return out
end

local function byDesc(field)
  return function(a, b)
    if a[field] ~= b[field] then return a[field] > b[field] end
    return a.label < b.label
  end
end

--- Costs: the copper costs by reason, largest first, then the currency spent, largest first.
function FD.CostRows(s)
  local copper, cur = {}, {}
  for reason, v in pairs(s.costs or {}) do
    copper[#copper + 1] = { label = sourceLabel(reason), reason = reason, amount = v, text = FarmModel.Coins(-v),
      bad = true }
  end
  for id, qty in pairs(s.costCurrencies or {}) do
    cur[#cur + 1] = { label = currencyName(id), amount = qty, text = "x" .. FarmModel.Grouped(qty), id = id }
  end
  table.sort(copper, byDesc("amount"))
  table.sort(cur, byDesc("amount"))
  for _, e in ipairs(cur) do copper[#copper + 1] = e end
  return copper
end

local function sortedPairs(t, value)
  local out = {}
  for k, v in pairs(t or {}) do out[#out + 1] = { k = k, v = v, n = value(v) } end
  table.sort(out, function(a, b)
    if a.n ~= b.n then return a.n > b.n end
    return tostring(a.k) < tostring(b.k)
  end)
  return out
end

-- How a breakdown ranks its lines: by count, by the size of a reputation swing, by skill points
-- gained, by quantity.
local function plainCount(v) return v end
local function repWeight(v) return math.abs(v.delta or 0) end
local function skillWeight(v) return (v.to or 0) - (v.from or 0) end
local function currencyWeight(v) return v.qty end

local BREAKDOWNS = {
  { key = "quality", heading = "Drops by quality", rows = function(s)
      local out = {}
      for _, p in ipairs(sortedPairs(s.activity.quality, plainCount)) do
        out[#out + 1] = { label = NS.Item.QualityLabel(p.k), text = FarmModel.Grouped(p.v), q = p.k }
      end
      return out
    end },
  { key = "rep", heading = "Reputation by faction", rows = function(s)
      local out = {}
      for _, p in ipairs(sortedPairs(s.activity.rep, repWeight)) do
        local name = (p.v.name ~= "" and p.v.name) or ("faction " .. tostring(p.k))
        out[#out + 1] = { label = name, text = FarmModel.Signed(p.v.delta) }
      end
      return out
    end },
  { key = "skill", heading = "Skill-ups by profession", rows = function(s)
      local out = {}
      for _, p in ipairs(sortedPairs(s.activity.skill, skillWeight)) do
        local name = (p.v.name ~= "" and p.v.name) or ("skill " .. tostring(p.k))
        out[#out + 1] = { label = name, text = ("%d to %d"):format(p.v.from or 0, p.v.to or 0) }
      end
      return out
    end },
  { key = "currency", heading = "Currencies by kind", rows = function(s)
      local out = {}
      for _, p in ipairs(sortedPairs(s.currencies, currencyWeight)) do
        out[#out + 1] = { label = currencyName(p.k), text = FarmModel.Grouped(p.v.qty) }
      end
      return out
    end },
}

--- Activity: every enabled line (§6, zero lines included), then the breakdowns of the enabled
--- quality, reputation, skill and currency lines, each a heading and its indented lines.
function FD.ActivityRows(s, enabled)
  local out = {}
  for _, line in ipairs(FarmModel.ActivityLines(s.activity, enabled, false)) do
    out[#out + 1] = { label = L[line.label], text = line.text }
  end
  for _, b in ipairs(BREAKDOWNS) do
    local rows = (enabled and enabled[b.key]) and b.rows(s) or {}
    if #rows > 0 then
      out[#out + 1] = { label = L[b.heading], text = "", heading = true }
      for _, e in ipairs(rows) do
        e.label, e.indent = "    " .. e.label, true
        out[#out + 1] = e
      end
    end
  end
  return out
end

-- ── the Log (§4.3): one line decoded per bound row ───────────────────────────────────────────

local LOG = {}
function LOG.i(s, m, id, qty, src)
  local it = s.items and s.items[id]
  local unit = it and FD.UnitAt(it, m)
  return itemName(s, id) .. " x" .. FarmModel.Grouped(qty), unit and FarmModel.Coins(qty * unit) or "",
    sourceLabel(src), src
end
function LOG.m(_, _, copper, src)
  return FarmModel.Coins(copper) .. " " .. L["looted"], FarmModel.Coins(copper), sourceLabel(src), src
end
function LOG.c(_, _, id, qty, src)
  return currencyName(id) .. " x" .. FarmModel.Grouped(qty), "", sourceLabel(src), src
end
function LOG.r(s, _, id, delta)
  local e = s.activity and s.activity.rep[id]
  local name = (e and e.name ~= "" and e.name) or ("faction " .. tostring(id))
  return name .. " " .. FarmModel.Signed(delta), "", ""
end
function LOG.x(_, _, n) return L["Experience"] .. " " .. FarmModel.Signed(n), "", "" end
function LOG.s(s, _, id, level)
  local e = s.activity and s.activity.skill[id]
  local name = (e and e.name ~= "" and e.name) or ("skill " .. tostring(id))
  return name .. " " .. tostring(level), "", ""
end
function LOG.a(s, _, id)
  return L["New appearance"] .. ": " .. (id > 0 and itemName(s, id) or L["Unknown"]), "", ""
end
function LOG.q(_, _, id, title)
  if title == "" then title = "quest " .. tostring(id) end
  return L["Quest turned in"] .. ": " .. title, "", sourceLabel(C.SourceType.QUEST), C.SourceType.QUEST
end
function LOG.o(_, _, reason, copper, currencyID, qty)
  local what = sourceLabel(reason)
  if currencyID > 0 then
    return what .. ": " .. currencyName(currencyID) .. " x" .. FarmModel.Grouped(qty), "", L["Cost"], reason
  end
  return what, FarmModel.Coins(-copper), L["Cost"], reason
end
function LOG.d() return L["Died"], "", "" end
function LOG.z(_, _, zone) return L["Entered"] .. " " .. zone, "", "" end
function LOG.p(_, _, reason) return L["Paused"] .. " (" .. (PAUSE_WORDS[reason] or reason) .. ")", "", "" end
function LOG.u() return L["Resumed"], "", "" end

--- One packed line as the Log tab shows it: time ("hh:mm:ss" since the start), what, value and
--- source, with the item and money values at `measure`, then the line's kind and the source (or
--- cost reason) key its Source cell is colored by. nil for a line of an unknown kind.
local function decodeLine(s, measure, t, k, ...)
  if not (t and LOG[k]) then return nil end
  local what, value, source, srcKey = LOG[k](s, measure, ...)
  return FarmModel.Clock(t), what, value, source, k, srcKey
end

function FD.LogEntry(s, line, measure) return decodeLine(s, measure, FarmModel.Unpack(line)) end

-- The Log's rows are the packed strings themselves, newest first, in one reused array; a row's four
-- cells decode its line once (the last line decoded is memoized), so a bind costs one screen of
-- decodes whatever the log's length.
local logCtx = { s = nil, measure = "ah", line = nil, cells = {} }

local function logCells(line)
  if logCtx.line ~= line then
    local c = logCtx.cells
    c[1], c[2], c[3], c[4], c[5], c[6] = FD.LogEntry(logCtx.s, line, logCtx.measure)
    logCtx.line = line
  end
  return logCtx.cells
end

local function logRows(s, out)
  for i = #out, 1, -1 do out[i] = nil end
  local log = s.log or {}
  for i = #log, 1, -1 do out[#out + 1] = log[i] end
  return out
end

-- ── the list specs ───────────────────────────────────────────────────────────────────────────

local function qualityColor(q) if q ~= nil then return NS.QualityColor(q) end end
local function bad() return NS.SkinColor("sem.bad") end
local function headingColor() return NS.SkinColor("text.heading") end
local function entrySource(e) return FD.SourceColor(e.source) end

-- The rows' hovers (F23), each a FarmList.ShowTip descriptor: an item row its item's tooltip, a
-- currency row the currency's, a money or copper cost row a short line on what it counts.
local COST_TIP = "Gold spent this way during the session. Net takes it off."
local function itemTip(e) return "item", e.link end
local function currencyTip(e) return "currency", e.id end
local function moneyTip(e)
  return "text", sourceLabel(e.source), (L["%s, %d%% of the money looted."]):format(FarmModel.Coins(e.amount),
    math.floor(e.share * 100 + 0.5))
end
local function costTip(e)
  if e.id then return "currency", e.id end
  return "text", e.label, L[COST_TIP]
end

--- The Log line's hover (F23) for session `s`: an item (or appearance) line its item's tooltip, a
--- currency line (or a currency cost) the currency's, a reputation, experience or skill line a short
--- text one. nil for the lines whose row already says everything (money, quests, deaths, zones, pauses).
-- One answer per kind letter (LH-87: a file-scope table instead of an if-ladder over every kind).
-- Each takes (session, a, b, c) as FarmModel.Unpack gives them; a kind with no entry draws none.
local function activityName(s, set, id, fallback)
  local e = s and s.activity and s.activity[set] and s.activity[set][id]
  return (e and e.name ~= "" and e.name) or (fallback .. " " .. tostring(id))
end
local function itemLineTip(s, a)
  local it = s and s.items and s.items[a]
  return "item", (it and it.link) or ("item:" .. tostring(a))
end
local LOG_TIPS = {
  i = itemLineTip,
  a = function(s, a) if (a or 0) > 0 then return itemLineTip(s, a) end end,
  c = function(_, a) return "currency", a end,
  o = function(_, a, _, c)
    if (c or 0) > 0 then return "currency", c end
    return "text", sourceLabel(a), L[COST_TIP]
  end,
  r = function(s, a, b)
    return "text", activityName(s, "rep", a, "faction"), FarmModel.Signed(b) .. " " .. L["reputation with this faction."]
  end,
  x = function(_, a) return "text", L["Experience"], FarmModel.Signed(a) .. " " .. L["experience points."] end,
  s = function(s, a, b) return "text", activityName(s, "skill", a, "skill"), (L["Skill rose to %s."]):format(tostring(b)) end,
}

function FD.LogTip(s, line)
  local _, k, a, b, c = FarmModel.Unpack(line or "")
  local fn = k and LOG_TIPS[k]
  if fn then return fn(s, a, b, c) end
  return nil
end

local SPECS = {}
-- Every column's `tip` is its header's one-line explanation (F23).
local TIP_SOURCE = "Where most of it came from."
SPECS.Items = { sortKey = "ah", sortAsc = false, tip = itemTip, empty = "No items yet.", columns = {
  { key = "name", label = "Item", text = function(e) return e.name end, color = function(e) return qualityColor(e.q) end,
    defaultAsc = true, tip = "Each item looted, in its quality color. Hover a row for the item's tooltip." },
  { key = "qty", label = "Qty", width = 40, align = "RIGHT", text = function(e) return FarmModel.Grouped(e.qty) end,
    sort = function(e) return e.qty end, tip = "How many you looted this session." },
  { key = "vu", label = "Vendor/u", width = MONEY_W, align = "RIGHT", text = function(e) return perUnit(e.vu) end,
    sort = function(e) return e.vu or -1 end, tip = "What a vendor pays for one." },
  { key = "vendor", label = "Vendor", width = MONEY_W, align = "RIGHT",
    text = function(e) return FarmModel.Coins(e.vendor) end, sort = function(e) return e.vendor end,
    tip = "The quantity at the vendor price." },
  { key = "au", label = "AH/u", width = MONEY_W, align = "RIGHT", text = function(e) return perUnit(e.au) end,
    sort = function(e) return e.au or -1 end, tip = "The auction price for one, from your price source. n/a when it has none." },
  { key = "ah", label = "AH", width = MONEY_W, align = "RIGHT", text = function(e) return FarmModel.Coins(e.ah) end,
    sort = function(e) return e.ah end,
    tip = "The quantity at the AH price, the vendor price standing in where there is none." },
  { key = "source", label = "Source", width = 76, text = function(e) return sourceLabel(e.source) end,
    color = entrySource, defaultAsc = true, tip = TIP_SOURCE },
} }
SPECS.Money = { sortKey = "amount", sortAsc = false, tip = moneyTip, empty = "No money looted yet.", columns = {
  { key = "source", label = "Source", text = function(e) return sourceLabel(e.source) end, color = entrySource,
    defaultAsc = true, tip = "Where the money came from." },
  { key = "amount", label = "Amount", width = MONEY_W, align = "RIGHT",
    text = function(e) return FarmModel.Coins(e.amount) end, sort = function(e) return e.amount end,
    tip = "The money looted from this source." },
  { key = "share", label = "Share", width = 70, align = "RIGHT",
    text = function(e) return ("%d%%"):format(math.floor(e.share * 100 + 0.5)) end, sort = function(e) return e.share end,
    tip = "This source's part of all the money looted." },
} }
SPECS.Currencies = { sortKey = "qty", sortAsc = false, tip = currencyTip, empty = "No currencies yet.", columns = {
  { key = "name", label = "Currency", text = function(e) return e.name end, defaultAsc = true,
    tip = "Each currency gained. Hover a row for the currency's tooltip." },
  { key = "qty", label = "Qty", width = 80, align = "RIGHT", text = function(e) return FarmModel.Grouped(e.qty) end,
    sort = function(e) return e.qty end, tip = "How much you gained this session." },
  { key = "source", label = "Source", width = 100, text = function(e) return sourceLabel(e.source) end,
    color = entrySource, defaultAsc = true, tip = TIP_SOURCE },
} }
SPECS.Costs = { sortable = false, tip = costTip, empty = "No costs yet.", columns = {
  { key = "label", label = "Reason", text = function(e) return e.label end,
    color = function(e) return FD.SourceColor(e.reason) end,
    tip = "What the gold or currency went on: repairs, vendor buys and the like." },
  { key = "text", label = "Amount", width = 120, align = "RIGHT", text = function(e) return e.text end,
    color = function(e) if e.bad then return bad() end end,
    tip = "What it cost this session. Net takes the gold costs off." },
} }
SPECS.Activity = { sortable = false, empty = "No activity lines are turned on.", columns = {
  { key = "label", label = "Line", text = function(e) return e.label end,
    color = function(e)
      if e.heading then return headingColor() end
      return qualityColor(e.q)
    end, tip = "What the session counted. Settings > Farm picks the lines." },
  { key = "text", label = "Value", width = 120, align = "RIGHT", text = function(e) return e.text end,
    tip = "The count this session." },
} }
SPECS.Log = { sortable = false, tip = function(line) return FD.LogTip(logCtx.s, line) end,
  empty = "Nothing logged yet.", columns = {
  { key = "t", label = "Time", width = 70, text = function(line) return logCells(line)[1] or "" end,
    tip = "Time since the session started, paused time included." },
  { key = "what", label = "What", text = function(line) return logCells(line)[2] or "" end,
    tip = "What happened. Hover an item, currency, reputation or experience line for more." },
  { key = "value", label = "Value", width = SIGNED_MONEY_W, align = "RIGHT", text = function(line) return logCells(line)[3] or "" end,
    color = function(line) if logCells(line)[5] == "o" then return bad() end end,
    tip = "Its value at the AH price, the vendor price standing in. Costs are negative." },
  { key = "source", label = "Source", width = 80, text = function(line) return logCells(line)[4] or "" end,
    color = function(line) return FD.SourceColor(logCells(line)[6]) end, tip = "Where it came from." },
} }

local ROWS = {
  Items = FD.ItemRows, Money = FD.MoneyRows, Currencies = FD.CurrencyRows, Costs = FD.CostRows,
  Activity = function(s) return FD.ActivityRows(s, farmSettings().activity) end,
}

-- ── export (LibKa0s#122) ─────────────────────────────────────────────────────────────────────
--
-- Each tab as a LibKa0s-Export-1.0 table: its columns in display order, localized, with a plain
-- `export` (no coin icons) and the machine `raw` where a cell is money (copper). The Log decodes each
-- line through its own memo, never the bound list's logCtx, so an export leaves the list's cache be.

local function round(x) return x and math.floor(x + 0.5) or nil end
local function plainMoney(c) return c and NS.Export.Money(round(c)) or "" end
local function moneyField(get)
  return { export = function(e) return plainMoney(get(e)) end, raw = function(e) return round(get(e)) end }
end

--- One Log line as the export writes it: time, what, value in copper (nil when the line has none) and
--- source. A money line's "what" carries plain money where the list draws coins. nil for an unknown kind.
function FD.LogExport(s, line, measure)
  local time, what, _, source = FD.LogEntry(s, line, measure)
  if not time then return nil end
  local _, k, a, b, c = FarmModel.Unpack(line)
  local value
  if k == "i" then
    local it = s.items and s.items[a]
    local unit = it and FD.UnitAt(it, measure)
    value = unit and b * unit or nil
  elseif k == "m" then
    value, what = a, plainMoney(a) .. " " .. L["looted"]
  elseif k == "o" and (c or 0) == 0 then
    value = -b
  end
  return time, what, value, source
end

local EXPORT_FIELDS = {
  Items = {
    qty = { export = function(e) return e.qty end },
    vu = moneyField(function(e) return e.vu end), vendor = moneyField(function(e) return e.vendor end),
    au = moneyField(function(e) return e.au end), ah = moneyField(function(e) return e.ah end),
  },
  Money = { amount = moneyField(function(e) return e.amount end) },
  Currencies = { qty = { export = function(e) return e.qty end } },
  Costs = { text = { export = function(e) return e.id and e.text or plainMoney(-e.amount) end,
    raw = function(e) if not e.id then return -e.amount end end } },
}

-- The Log's four columns over session `s`, decoding each line once through a memo of their own.
local function logExportFields(s, measure)
  local memo = { line = nil, cells = {} }
  local function cells(line)
    if memo.line ~= line then
      local m = memo.cells
      m[1], m[2], m[3], m[4] = FD.LogExport(s, line, measure)
      memo.line = line
    end
    return memo.cells
  end
  return {
    t = { export = function(line) return cells(line)[1] or "" end },
    what = { export = function(line) return cells(line)[2] or "" end },
    value = { export = function(line) return plainMoney(cells(line)[3]) end, raw = function(line) return cells(line)[3] end },
    source = { export = function(line) return cells(line)[4] or "" end },
  }
end

-- Tab `tab`'s Export columns from its `spec`, localized, each with its `fields` export/raw readers
-- (the Log's columns carry no `text`).
local function exportColumns(tab, spec, fields)
  local cols = {}
  for i, col in ipairs(spec.columns) do
    local c = { key = col.key, label = L[col.label], align = col.align, text = col.text }
    local x = fields[col.key]
    if x then c.export, c.raw = x.export, x.raw end
    if tab == "Log" then c.text = nil end
    cols[i] = c
  end
  return cols
end

--- Tab `tab` of session `s` as an Export table with its localized columns: `rows` when given (the
--- tab's list, in the player's sort), else the tab's model rows (the Log newest first).
function FD.ExportTable(s, tab, rows)
  if tab == KILLS then
    local f = details
    return s and NS.FarmKillsView.ExportTable(s, f and f.lists[KILLS]) or nil
  end
  local spec = SPECS[tab]
  if not (s and spec) then return nil end
  local fields = (tab == "Log") and logExportFields(s, measureOf()) or EXPORT_FIELDS[tab] or {}
  local cols = exportColumns(tab, spec, fields)
  rows = rows or ((tab == "Log") and logRows(s, {}) or ROWS[tab](s))
  return { title = L[tab], columns = cols, rows = rows }
end

--- Every tab of session `s` as one book, in tab order; `rowsOf(tab)` may answer a tab's rows.
function FD.ExportBook(s, rowsOf)
  local tables = {}
  for i, tab in ipairs(FD.TABS) do tables[i] = FD.ExportTable(s, tab, rowsOf and rowsOf(tab)) end
  return { title = L["Farm session"], tables = tables }
end

-- ── the window frame (both windows) ──────────────────────────────────────────────────────────

local function makeText(parent, template, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  NS.Skin.Font(fs)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

local function stripOffset(f)
  for _, strip in ipairs({ f.simStrip, f.testStrip }) do
    if strip and strip:IsShown() and strip.BodyOffset then return strip:BodyOffset() or 0 end
  end
  return 0
end

-- The mode strips follow the shown session's store: the cyan simulation band for a simulation's
-- session, the amber test band for a test-mode sample (preview-mode).
-- A folded Details window (MIN-LH) shows neither strip; the fold's own marker (FF-3: W.Fold's
-- `spec.marker`, LibKa0s v1.134.0 WidgetsHeader 6) says the mode in its title bar instead
-- (preview-mode, *A minimized window keeps a marker*). The summary has no fold and no marker.
local function paintStrips(f, ref)
  local sim, test = ref ~= nil and ref.store == "sim", ref ~= nil and ref.store == "test"
  local down = f.foldLaid == true
  if f.simStrip then f.simStrip:SetShown(sim and not down) end
  if f.testStrip then f.testStrip:SetShown(test and not down) end
  if f.fold and f.fold.RefreshMarker then f.fold:RefreshMarker() end
end

--- The mode the Details window marks: its session's store, "sim" or "test", else nil (FF-3).
local function markedMode(f)
  local store = f.ref and f.ref.store
  if store == "sim" or store == "test" then return store end
  return nil
end

--- The Session summary and details windows follow the farm's own lock (#50, F67): FP.IsLocked,
--- `settings.farm.panel.locked`, asked at call time (modules/FarmPanel.lua loads first).
function FD.IsLocked()
  local FP = NS.FarmPanel
  return FP ~= nil and FP.IsLocked ~= nil and FP.IsLocked() or false
end

local function titleBar(f, onMoved, onClose, minimize)
  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(TITLE_H)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  -- The farm's own lock gates the drag (#50, F67), as on the farm panel.
  bar:SetScript("OnDragStart", function()
    if FD.IsLocked() then return end
    f:StartMoving()
  end)
  bar:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    if onMoved then onMoved() end
  end)
  f.titleBar = bar
  local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("CENTER")
  f.title = title
  NS.Skin.TitleBar(bar)
  -- A secondary window: settings (the Farm page) and close (not a companion; standalone-windows).
  -- The Details window passes the stock minimize mark (MIN-LH); the summary passes none.
  local marks = NS.Browser:MakeTitleMarks(bar, f, onClose, nil, nil, NS.Browser.OpenFarmSettings, minimize)
  NS.Skin.Header(f, { title = title, right = marks, bars = { bar } })
end

-- One window on the read tier (frame-layering-§1 T4 WINDOW, HIGH), toplevel, clamped and movable.
local function buildWindow(name, w, h, hooks)
  local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
  f:SetSize(w, h)
  f:SetFrameStrata(C.LAYERS.STRATA.WINDOW)
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  titleBar(f, hooks.onMoved, hooks.onClose, hooks.minimize)
  f.simStrip = NS.Browser.MakeSimStrip(f, hooks.relayout)
  -- The strip marks the farm part's sample (#51, F77), so its end stops that part.
  f.testStrip = NS.Browser.MakeTestModeStrip and NS.Browser.MakeTestModeStrip(f, hooks.relayout,
    function() NS.FarmPanel:SetTestMode(false) end)
  if f.simStrip then f.simStrip:Hide() end
  if f.testStrip then f.testStrip:Hide() end
  f:HookScript("OnHide", function()
    NS.CloseMenu()
    debug("%s hidden", name)
  end)
  NS.Browser:ApplySkin(f, nil, { noTopBar = true })
  NS.Browser:ApplyChrome(f)
  f:Hide()
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, name) end
  return f
end

-- Every show path's two refusals: silently while stood down (the verb gate already spoke), with a
-- line while General visibility hides the addon's windows.
local function showAllowed(what)
  if NS.IsStoodDown() then
    debug("%s refused: stood down", what)
    return false
  end
  if not NS.Browser:VisibilityAllows() then
    debug("%s refused: visibility", what)
    NS.Print("the farm windows are hidden by the General visibility setting.")
    return false
  end
  return true
end

-- ── the Details window ───────────────────────────────────────────────────────────────────────

local function detailsState()
  local s = settings()
  s.farm = s.farm or {}
  s.farm.details = s.farm.details or {}
  return s.farm.details
end

--- `settings.farm.details`, the window's named non-setting state (its geometry), created on demand.
FD.DetailsState = detailsState

-- Forward: the fold's state and expanded height (the fold section below).
local folded, expandedHeight

-- `rel` is the UIParent point the window is anchored to when it is not `point` itself (a fold pins
-- the window by its top edge, NS.Browser.PinTop). A folded window saves the height it expands to,
-- never its title bar's (MIN-LH: a fold never changes the saved size).
local function saveGeometry()
  -- Folded, pinned by its top first: a drag's release re-anchors the bar to the nearest screen point,
  -- and a bottom point saved with the expanded height would open the window higher (LH-M6REV).
  if folded() then NS.Browser.PinTop(details) end
  local point, _, rel, x, y = details:GetPoint(1)
  local d = detailsState()
  d.point, d.rel, d.x, d.y = point, rel ~= point and rel or nil, x, y
  local h = folded() and expandedHeight() or details:GetHeight()
  d.w, d.h = math.floor(details:GetWidth() + 0.5), math.floor(h + 0.5)
end

-- A stored size under the minimum (a width saved by an older, narrower window: #46 F66) is lifted to
-- it, on screen and in the store.
local function restoreGeometry()
  local d = detailsState()
  if d.w and d.w < MIN_W then d.w = MIN_W end
  if d.h and d.h < MIN_H then d.h = MIN_H end
  details:SetSize(d.w or DEFAULT_W, d.h or DEFAULT_H)
  details:ClearAllPoints()
  if d.point then
    details:SetPoint(d.point, UIParent, d.rel or d.point, d.x or 0, d.y or 0)
  else
    details:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
end


-- ── the Details window's fold to its title bar (MIN-LH) ──────────────────────────────────────
--
-- standalone-windows *The minimize mark* (standard v2.132.0), as the History window's
-- (modules/Browser.lua, *The fold*): the stock minimize mark inward of the settings mark (minimize ·
-- settings · close), one LibKa0s fold (NS.MakeFold) whose `body` is the tab strip, the list host and
-- the note and whose `grip` is the corner grip, the state in the profile
-- (`settings.farm.detailsFolded`, a skipRender row), the window pinned by its top edge and its saved
-- size never touched (`resize = false`; saveGeometry saves the expanded height while folded, and the
-- grip's release saves nothing folded). The mark is not attached to the fold: `onFold` turns its face
-- only on a change. No secure children, so it folds in combat. A fold is not a hide: the window stays
-- shown, so the farm panel's Details toggle (FD:IsShown) stays pressed. The farm panel keeps its own
-- small view (ruling D5) and the summary window takes no mark.

local function foldHeight() return TITLE_H + 2 end

folded = function() return details ~= nil and details.foldLaid == true end

--- The height the window expands to: the saved one, else the height the last fold left, else the
--- default; never under the floor.
expandedHeight = function()
  local d = detailsState()
  local h = tonumber(d.h) or (details and details.expandedH) or DEFAULT_H
  return math.max(MIN_H, h)
end

--- Whether the profile has the Details window folded (`settings.farm.detailsFolded`).
function FD.DetailsFolded() return farmSettings().detailsFolded == true end

local function onFold(f, down)
  local was = f.foldLaid == true
  if down then
    local h = tonumber(f:GetHeight())
    if h and h > foldHeight() + 0.5 then f.expandedH = h end
    NS.Browser.PinTop(f)
    f:SetHeight(foldHeight())
  elseif was then
    NS.Browser.PinTop(f)
    f:SetHeight(expandedHeight())
  end
  f.foldLaid = down
  paintStrips(f, f.ref)
  if was == down then return end
  NS.Browser.FoldFace(f.minimizeButton, down)
  debug("farm details %s", down and "folded" or "expanded")
  if not down and f:IsShown() then FD:Refresh() end
end

local applying = false

--- Lay the Details window out from `settings.farm.detailsFolded`: the row's onChange and a profile
--- switch (`force`, after a geometry restore). A no-op with no window or no fold, and while the
--- mark's own write is laying it.
function FD:ApplyFold(force)
  local fold = details and details.fold
  if not fold or applying then return end
  if not force and FD.DetailsFolded() == folded() then return end
  fold:Apply()
end

--- Fold (`down`) or expand the Details window through its fold, which writes the row. With no window
--- built, the row alone; the build lays it.
function FD:SetFolded(down)
  down = down and true or false
  local fold = details and details.fold
  if not fold then
    NS.Schema:Set("settings.farm.detailsFolded", down)
    return true
  end
  applying = true
  local ok, res = pcall(fold.Set, fold, down)
  applying = false
  if not ok then error(res, 0) end
  return res
end

--- The minimize mark's click.
function FD:ToggleFold() return FD:SetFolded(not FD.DetailsFolded()) end

--- The Details window's content width: the window's, less its side padding (0 before its first build).
function FD.ContentWidth()
  if not details then return 0 end
  return (details:GetWidth() or 0) - 2 * PAD
end

--- Place the tab strip and the content under the title (and a mode strip, while one shows).
function FD:LayoutDetails()
  local f = details
  if not f then return end
  local top = TITLE_H + stripOffset(f)
  f.tabStrip:ClearAllPoints()
  f.tabStrip:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(top + 2))
  f.tabStrip:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -(top + 2))
  f.host:ClearAllPoints()
  f.host:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(top + TAB_H + 8))
  f.host:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, PAD + NOTE_H)
end

local function buildTabs(f)
  local strip = CreateFrame("Frame", nil, f)
  strip:SetHeight(TAB_H)
  f.tabStrip, f.tabs = strip, {}
  for i, name in ipairs(FD.TABS) do
    local tab = CreateFrame("Button", nil, strip)
    tab:SetSize(TAB_W, TAB_H)
    tab:SetPoint("LEFT", strip, "LEFT", (i - 1) * (TAB_W + 4), 0)
    tab.label = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tab.label:SetPoint("CENTER")
    tab.label:SetText(L[name])
    tab:SetScript("OnClick", function() FD:SelectTab(name) end)
    NS.Skin.Tab(tab, { text = tab.label, selected = i == 1 })
    f.tabs[name] = tab
  end
  -- Export at the strip's right end (LibKa0s#122): the seven tabs take 612 of the 740 px the window's
  -- minimum leaves (LH-FK), so a tab-wide button always fits.
  f.exportBtn = NS.Browser.MakeFlatButton(strip, L["Export"], TAB_W, TAB_H, function() FD:OpenExport() end,
    { icon = "spreadsheet" })
  f.exportBtn:SetPoint("RIGHT", strip, "RIGHT", 0, 0)
  f.host = CreateFrame("Frame", nil, f)
  f.panes, f.lists = {}, {}
  f.note = makeText(f, "GameFontDisableSmall")
  f.note:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, PAD)
  f.note:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(PAD + 20), PAD)
end

-- The tab's list, built on its first selection.
local function listFor(name)
  local f = details
  if f.lists[name] then return f.lists[name] end
  local pane = CreateFrame("Frame", nil, f.host)
  pane:SetAllPoints(f.host)
  if name == KILLS then
    f.panes[name] = pane
    f.lists[name] = NS.FarmKillsView.New(pane, FD.ContentWidth)
    return f.lists[name]
  end
  local spec = {}
  for k, v in pairs(SPECS[name]) do spec[k] = v end
  spec.empty = L[spec.empty]
  spec.columns = {}
  for i, col in ipairs(SPECS[name].columns) do
    local c = {}
    for k, v in pairs(col) do c[k] = v end
    c.label = L[col.label]
    c.tip = col.tip and L[col.tip]
    spec.columns[i] = c
  end
  -- The pane is anchored, not sized, so the list is handed the width the window knows (F8): every
  -- tab's columns fit it, whatever size the window had when the tab was first built.
  spec.width = FD.ContentWidth
  f.panes[name] = pane
  f.lists[name] = FarmList.New(pane, spec)
  return f.lists[name]
end

-- The panel hears the Details window's show and hide (its pressed Details button, F5) and the
-- summary's (the finished state color, F6), at call time: modules/FarmPanel.lua loads above.
local function panelDetailsChanged()
  local FP = NS.FarmPanel
  if FP and FP.PaintDetailsButton then FP:PaintDetailsButton() end
end

local function panelStateChanged()
  local FP = NS.FarmPanel
  if FP and FP.PaintStateMarks then FP:PaintStateMarks() end
end

local function ensureDetails()
  if details then return details end
  details = buildWindow("LootHistoryFarmDetails", DEFAULT_W, DEFAULT_H, {
    onMoved = function() saveGeometry() end,
    onClose = function() FD:Hide() end,
    relayout = function() FD:LayoutDetails() end,
    minimize = { get = function() return FD.DetailsFolded() end, onClick = function() FD:ToggleFold() end },
  })
  local f = details
  f.tab = FD.TABS[1]
  buildTabs(f)
  -- The corner grip through the seam (Core.MakeResizable). The farm's lock hides it and refuses its
  -- press (isLocked, Core minor 22; R8B-GRIP), re-synced by the lock row's onChange. A size tick only marks the cheap relayout below pending, and the pending pass runs
  -- once on the next rendered frame (standalone-windows *Resizing*: at most one layout pass per
  -- frame, never one per call). The save and the full rebind run once, on release (onResizeStop),
  -- after a pending relayout is flushed, never per OnSizeChanged.
  f.relayPulse = CreateFrame("Frame", nil, f)
  NS.MakeResizable(f, {
    owner = addonName,
    minWidth = MIN_W,
    minHeight = MIN_H,
    isLocked = function() return FD.IsLocked() end,
    onResizeStop = function()
      if folded() then return end   -- the grip is hidden folded; a stray release saves nothing (MIN-LH)
      FD:FlushRelayout()
      saveGeometry()
      FD:Rebind()
    end,
  })
  f:HookScript("OnSizeChanged", function() FD:QueueRelayout() end)
  -- The fold to the title bar (MIN-LH), once the body and the grip exist; laid after the geometry.
  f.fold = NS.MakeFold and NS.MakeFold(f, {
    header = foldHeight,
    body = { f.tabStrip, f.host, f.note },
    grip = f.resizeGrip,
    get = function() return FD.DetailsFolded() end,
    set = function(_, down) NS.Schema:Set("settings.farm.detailsFolded", down) end,
    resize = false,
    onFold = onFold,
    -- The folded mode word (FF-3): SIM or TEST MODE after the title, in the skin's strip color, both
    -- strips kept hidden folded; the words are the History window's own (B.SIM_MARK / B.TEST_MARK).
    marker = {
      mode = function() return markedMode(f) end,
      word = function(_, kind)
        local mark = kind == "sim" and NS.Browser.SIM_MARK or NS.Browser.TEST_MARK
        return mark and L[mark.badge] or nil
      end,
      strips = (function()
        local out = {}
        if f.simStrip then out[#out + 1] = f.simStrip end
        if f.testStrip then out[#out + 1] = f.testStrip end
        return out
      end)(),
    },
  })
  -- The panel's Details button is a toggle drawn pressed while this window shows (F5).
  f:HookScript("OnShow", panelDetailsChanged)
  f:HookScript("OnHide", panelDetailsChanged)
  restoreGeometry()
  FD:LayoutDetails()
  if f.fold then f.fold:Apply() end
  return f
end

local function runPulse(pulse)
  pulse:SetScript("OnUpdate", nil)
  FD:RelayoutShown()
end

--- A size tick: arm the one-frame pulse that runs RelayoutShown once, however many ticks the frame
--- saw. Armed only while a pass is pending, so an idle window carries no OnUpdate.
function FD:QueueRelayout()
  local pulse = details and details.relayPulse
  if not pulse then return self:RelayoutShown() end
  if not pulse:GetScript("OnUpdate") then pulse:SetScript("OnUpdate", runPulse) end
end

--- Run a pending relayout now (the release, before its rebind reads the column widths).
function FD:FlushRelayout()
  local pulse = details and details.relayPulse
  if pulse and pulse:GetScript("OnUpdate") then runPulse(pulse) end
end

--- The pending pass's whole job: the shown list's column widths (no rebind, no save).
function FD:RelayoutShown()
  local list = details and details.lists[details.tab]
  if list then list:Relayout() end
end

--- The release's rebind: the shown list's visible slice at the new height.
function FD:Rebind()
  local list = details and details.lists[details.tab]
  if list then list:Bind() end
end

local function detailsTitle(ref, s)
  if ref.id == nil then return L["Farm session: details"] end
  return L["Session details"] .. ": " .. (s.name ~= "" and s.name or L["Unknown"])
end

local function paintNote(f, s)
  local text
  if f.tab == "Costs" and not costsTracked() then
    text = L["Costs come from the loss rows History records. Needs Track holdings and losses and Record gold (the General page > Capture)."]
  elseif f.tab == "Log" and (s.logDropped or 0) > 0 then
    text = (L["Showing the most recent %s lines."]):format(FarmModel.Grouped(C.FARM.LOG_CAP))
  elseif f.tab == KILLS then
    text = NS.FarmKillsView.Note(s)
  end
  f.note:SetText(text or "")
  f.note:SetShown(text ~= nil and not folded())   -- folded, the note goes with the body (MIN-LH)
end

-- Bind the shown tab's rows for session `s`.
local function bindTab(f, s)
  local list = listFor(f.tab)
  for name, pane in pairs(f.panes) do pane:SetShown(name == f.tab) end
  -- A tab built (or last shown) at another size takes this one's columns: a resize relays only the
  -- shown tab, so the others are fitted here, on their next bind.
  list:Relayout()
  if f.tab == KILLS then
    list:Show(s)
  elseif f.tab == "Log" then
    logCtx.s, logCtx.measure, logCtx.line = s, measureOf(), nil
    f.logRows = logRows(s, f.logRows or {})
    list:SetData(f.logRows)
  else
    list:SetData(ROWS[f.tab](s))
  end
  paintNote(f, s)
end

-- An open-session window whose session just finished follows it into the saved list; answers the
-- session to show, or nil when it is gone (discarded, deleted, a released simulation store).
local function follow(f)
  local s = FD.Resolve(f.ref)
  if s then
    if f.ref.id == nil then f.lastId = s.id end
    return s
  end
  if f.ref.id == nil and f.lastId then
    f.ref.id = f.lastId
    return FD.Resolve(f.ref)
  end
  return nil
end

--- Repaint the Details window for its reference: the title, the strips and the shown tab. A window
--- whose session is gone closes.
function FD:Refresh()
  local f = details
  if not (f and f.ref) then return end
  local s = follow(f)
  if not s then
    debug("farm details closed: its session is gone")
    return self:Hide()
  end
  f.title:SetText(detailsTitle(f.ref, s))
  if NS.SkinRelayTitle then NS.SkinRelayTitle(f.title) end   -- bounded again for its new text (LibKa0s#140)
  paintStrips(f, f.ref)
  self:LayoutDetails()
  bindTab(f, s)
end

--- Switch the Details window to tab `name`.
function FD:SelectTab(name)
  local f = details
  if not (f and (SPECS[name] or name == KILLS)) then return end
  f.tab = name
  for _, t in ipairs(FD.TABS) do NS.Skin.SetTabSelection(f.tabs[t], t == name) end
  self:Refresh()
end

--- The Export button: the modal titled for the shown tab, with This tab and All tabs (a seven-table
--- book). Refused while the window shows no session.
function FD:OpenExport()
  local f = details
  local s = f and f.ref and FD.Resolve(f.ref)
  if not s then
    debug("farm details export refused: no session")
    return false
  end
  local tab = f.tab
  -- A built sortable tab exports in the player's sort; the Log and an unbuilt tab read the model.
  local function rowsOf(name)
    local list = name ~= "Log" and name ~= KILLS and f.lists[name]
    return list and list:SortRows(ROWS[name](s)) or nil
  end
  return NS.Export:Open({ title = L["Export"] .. " " .. L[tab], anchorTo = f, mark = markedMode(f) or false, datasets = {
    { key = "thisTab", label = L["This tab"], get = function() return FD.ExportTable(s, tab, rowsOf(tab)) end },
    { key = "allTabs", label = L["All tabs"], get = function() return FD.ExportBook(s, rowsOf) end },
  } })
end

--- Open the Details window on `ref` (nil: this character's open session), replacing what it shows.
function FD:Open(ref)
  if not showAllowed("farm details") then return end
  ref = FD.Ref(ref)
  if not FD.Resolve(ref) then
    debug("farm details refused: no such session")
    return NS.Print("no farm session to show.")
  end
  local f = ensureDetails()
  f.ref, f.lastId = ref, nil
  NS.FadeShow(f)   -- through the fader (FF-2, LibKa0s#98)
  self:Refresh()
  debug("farm details shown (%s, %s)", ref.store, tostring(ref.id or "open"))
end

--- The Details window's reference and frame (test seams), nil before its first show.
function FD:DetailsWindow() return details end

-- ── the summary window ───────────────────────────────────────────────────────────────────────
--
-- The post-farm screen (F9): the same window whether a manual finish opens it or a Sessions row
-- does. On top, the panel's HUD (modules/FarmHud.lua: the zone, the Finished badge, the Gross / Net
-- switch, the Vendor value and Auction value boxes) with two meta lines under its top row, the date,
-- times and active time, then the character and the zones; no chips, since Activity carries them.
-- Under it three static tables (FarmList.Table: a gold heading, column headers, every second row
-- striped): Activity (Source / Count, two pairs a row, as on the panel), Top items (Item / Qty /
-- AH value, names in their quality color) and By source (Source / Value / Share, the History
-- window's source hues). A table with no rows is not drawn. Details and Close sit centered in a row
-- of their own under the last table, above the footer (#46 F65). The window's height is the sum of
-- what it places, and the meta lines cut with an ellipsis rather than wrap, so nothing draws past the
-- frame.

local SUMMARY_GAP = 4      -- between the HUD and each table
local SUMMARY_ROW_GAP = 8  -- above and below the Details / Discard / Close row (#46 F65)
local SUMMARY_BTN_GAP = 6  -- between the row's buttons
-- The money columns fit a full g/s/c value, 12,345g 67s 89c, in the 380 px window (#46 F64).
local SUMMARY_TOP = { { label = "Item", tip = "The session's three most valuable items. Hover one for its tooltip." },
  { label = "Qty", width = 44, align = "RIGHT", tip = "How many you looted." },
  { label = "AH value", width = 110, align = "RIGHT",
    tip = "The quantity at the AH price, the vendor price standing in where there is none." } }
local SUMMARY_SOURCES = { { label = "Source", tip = "The three sources the most value came from." },
  { label = "Value", width = 110, align = "RIGHT", tip = "Its items at their AH price, plus its money." },
  { label = "Share", width = 56, align = "RIGHT", tip = "Its part of everything the session earned." } }

-- A character key's name part, as drawn: while a simulation runs the player's own key reads as the sample
-- "you" (NS.LedgerFormat.HolderLabel, LibKa0s#138); the key itself stays real.
local function charName(char)
  char = char ~= nil and NS.LedgerFormat.HolderLabel(char) or char
  return (tostring(char or ""):match("^(.-)%-") or tostring(char or ""))
end

local function colorByte(v) return math.floor(v * 255 + 0.5) end

-- `text` in r, g, b as a |cff escape (the character's class color); the bare text with no color.
local function hued(text, r, g, b)
  if not r then return text end
  return ("|cff%02x%02x%02x"):format(colorByte(r), colorByte(g), colorByte(b)) .. text .. "|r"
end

local function zonesBySeconds(s)
  local order, out = {}, {}
  for i, z in ipairs(s.zoneOrder or {}) do order[z] = i end
  for z in pairs(s.zoneSec or {}) do out[#out + 1] = z end
  table.sort(out, function(a, b)
    local sa, sb = s.zoneSec[a] or 0, s.zoneSec[b] or 0
    if sa ~= sb then return sa > sb end
    return (order[a] or math.huge) < (order[b] or math.huge)
  end)
  return out
end

--- The two meta lines under the HUD's top row: "27 Nov 2026 · 19:02 to 20:31 · 1 h 12 m active,
--- 17 m paused", then the character (in its class color) and the zones by time spent.
function FD.MetaLines(s)
  local ended = s.endedAt or s.startedAt
  local first = table.concat({
    FarmModel.DayLabel(s.startedAt) .. " " .. date("%Y", s.startedAt),
    date("%H:%M", s.startedAt) .. " " .. L["to"] .. " " .. date("%H:%M", ended),
    ("%s %s, %s %s"):format(duration(s.activeSec), L["active"], duration(FarmModel.PausedSec(s)), L["paused"]),
  }, " \194\183 ")
  local second = { hued(charName(s.char), NS.Compat.ClassColor(s.classFile)) }
  local zones = zonesBySeconds(s)
  if #zones > 0 then second[2] = table.concat(zones, ", ") end
  return { first, table.concat(second, " \194\183 ") }
end

-- The item measure the ranked lists use: AH value (F3), the vendor price standing in.
local RANK_MEASURE = "ah"

--- Top items: the TOP_N items by AH value, { name, qty, q, link, value }.
function FD.TopEarners(s)
  local out = {}
  for id, it in pairs(s.items or {}) do
    out[#out + 1] = { name = itemName(s, id), qty = it.qty, q = it.q, link = it.link,
      value = it.qty * (FD.UnitAt(it, RANK_MEASURE) or 0) }
  end
  table.sort(out, function(a, b)
    if a.value ~= b.value then return a.value > b.value end
    return a.name < b.name
  end)
  for i = #out, TOP_N + 1, -1 do out[i] = nil end
  return out
end

-- Whole percents that sum to 100 (largest remainder), for `values` over `total`.
local function percents(values, total)
  local pct, rest, sum = {}, {}, 0
  for i, v in ipairs(values) do
    local exact = total > 0 and v * 100 / total or 0
    pct[i] = math.floor(exact)
    rest[#rest + 1] = { i = i, r = exact - pct[i] }
    sum = sum + pct[i]
  end
  table.sort(rest, function(a, b)
    if a.r ~= b.r then return a.r > b.r end
    return a.i < b.i
  end)
  for j = 1, (total > 0 and math.max(0, 100 - sum) or 0) do
    local e = rest[j]
    if e then pct[e.i] = pct[e.i] + 1 end
  end
  return pct
end

--- By source: every source's AH value (its items' share and its money), the TOP_N largest as
--- { src, label, value, pct }, the percents of the whole (largest remainder over all sources).
function FD.BySource(s)
  local by = {}
  for _, it in pairs(s.items or {}) do
    local unit = FD.UnitAt(it, RANK_MEASURE) or 0
    for src, n in pairs(it.src or {}) do by[src] = (by[src] or 0) + n * unit end
  end
  for src, v in pairs(s.money or {}) do by[src] = (by[src] or 0) + v end
  local list, values, total = {}, {}, 0
  for src, v in pairs(by) do list[#list + 1] = { src = src, value = v } end
  table.sort(list, function(a, b)
    if a.value ~= b.value then return a.value > b.value end
    return a.src < b.src
  end)
  for i, e in ipairs(list) do values[i] = e.value; total = total + e.value end
  local pct = percents(values, total)
  local out = {}
  for i = 1, math.min(TOP_N, #list) do
    out[i] = { src = list[i].src, label = sourceLabel(list[i].src), value = list[i].value, pct = pct[i] }
  end
  return out
end

--- The Top items table's rows: the name in its quality color, the quantity, the AH value; each row's
--- hover the item's tooltip (F23).
function FD.TopRows(top)
  local rows = {}
  for i, e in ipairs(top) do
    local r, g, b = qualityColor(e.q)
    rows[i] = { { e.name, rgb = r and { r, g, b } or nil }, FarmModel.Grouped(e.qty), goldText(e.value),
      tip = e.link and { "item", e.link } or nil }
  end
  return rows
end

--- The By source table's rows: the source in its hue (FD.SourceColor), the value, the share.
function FD.SourceRows(sources)
  local rows = {}
  for i, e in ipairs(sources) do
    local r, g, b = FD.SourceColor(e.src)
    rows[i] = { { e.label, rgb = r and { r, g, b } or nil }, goldText(e.value), e.pct .. "%" }
  end
  return rows
end

--- Everything the summary draws for finished session `s` (the suite's golden reads it): the HUD's
--- model on the HUD's basis (F2), the meta lines, the activity lines (the panel's hideZero) and
--- the two ranked lists.
function FD.SummaryModel(s)
  local fs = farmSettings()
  local basis = fs.hudBasis == "net" and "net" or "gross"
  return {
    hud = NS.FarmHud.Model(s, nil, basis, NS.Farm:Totals(s)),
    meta = FD.MetaLines(s),
    activity = FarmModel.ActivityLines(s.activity, fs.activity, fs.hideZero),
    top = FD.TopEarners(s),
    sources = FD.BySource(s),
  }
end

local function localized(cols)
  local out = {}
  for i, c in ipairs(cols) do
    out[i] = { label = L[c.label], width = c.width, align = c.align, pad = c.pad, tip = c.tip and L[c.tip] }
  end
  return out
end

local function buildSummaryBody(f)
  f.hud = NS.FarmHud.New(f, { meta = 2, chips = false,
    onBasis = function(v) if NS.FarmPanel and NS.FarmPanel.SetBasis then NS.FarmPanel:SetBasis(v) end end })
  f.activityTable = FarmList.Table(f, { title = L["Activity"], columns = NS.FarmPanel.ActivityColumns() })
  f.topTable = FarmList.Table(f, { title = L["Top items"], columns = localized(SUMMARY_TOP) })
  f.sourceTable = FarmList.Table(f, { title = L["By source"], columns = localized(SUMMARY_SOURCES) })
  f.footer = NS.MakeFooter(f)
  -- The window's own children, not the footer's (#46 F65): FD:LayoutSummary sets them in a row
  -- between the last table and the footer, centered. Discard (#51, owner 2026-12-06) sits between
  -- Details and Close and asks first: the sessions list's Delete confirm in its own word (FarmTab.AskDelete,
  -- refused on a test-mode sample), and the summary closes once its session is gone.
  f.buttons = {
    details = NS.Browser.MakeFlatButton(f, L["Details"], BTN_W, BTN_H, function() FD:SummaryDetails() end),
    discard = NS.Browser.MakeFlatButton(f, NS.BrowserTable.DangerLabel(L["Discard\226\128\166"]), BTN_W, BTN_H,
      function() FD:SummaryDiscard() end),
    close = NS.Browser.MakeFlatButton(f, L["Close"], BTN_W, BTN_H, function() FD:HideSummary() end),
  }
end

-- Details, Discard and Close in a row centered on the window, their tops at `top` (#46 F65): Discard
-- centered, Details SUMMARY_BTN_GAP left of it and Close as far right.
local function placeSummaryButtons(f, top)
  local edge = BTN_W / 2 + SUMMARY_BTN_GAP
  f.buttons.details:ClearAllPoints()
  f.buttons.details:SetPoint("TOPRIGHT", f, "TOP", -edge, -top)
  f.buttons.discard:ClearAllPoints()
  f.buttons.discard:SetPoint("TOP", f, "TOP", 0, -top)
  f.buttons.close:ClearAllPoints()
  f.buttons.close:SetPoint("TOPLEFT", f, "TOP", edge, -top)
end

local function ensureSummary()
  if summary then return summary end
  summary = buildWindow("LootHistoryFarmSummary", SUMMARY_W, 300, {
    onClose = function() FD:HideSummary() end,
    relayout = function() FD:LayoutSummary() end,
  })
  summary:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  summary:HookScript("OnShow", panelStateChanged)
  summary:HookScript("OnHide", panelStateChanged)
  buildSummaryBody(summary)
  return summary
end

--- Place the HUD and every table with rows, then the Details / Close row under them, and size the
--- window to it all, so the footer sits under the buttons and nothing draws past the frame
--- (F9, #46 F65). Answers the body's bottom y (a test seam).
function FD:LayoutSummary()
  local f = summary
  if not (f and f.model) then return end
  local y = f.hud:Place(TITLE_H + stripOffset(f) + 8)
  for _, t in ipairs({ f.activityTable, f.topTable, f.sourceTable }) do
    if t.shown > 0 then y = t:Place(y + SUMMARY_GAP) else t:Hide() end
  end
  f.bodyBottom = y
  placeSummaryButtons(f, y + SUMMARY_ROW_GAP)
  f:SetHeight(y + SUMMARY_ROW_GAP + BTN_H + SUMMARY_ROW_GAP + NS.FooterHeight())
  return y
end

local function paintSummary(f, s, m)
  f.hud:Paint(m.hud, s, { zone = s.primaryZone and FarmModel.Place(s) })
  f.hud:SetMeta(m.meta)
  f.activityTable:SetRows(NS.FarmPanel.ActivityRows(m.activity))
  f.topTable:SetRows(FD.TopRows(m.top))
  f.sourceTable:SetRows(FD.SourceRows(m.sources))
end

--- Repaint the summary for its reference; a summary whose session is gone closes.
function FD:RefreshSummary()
  local f = summary
  if not (f and f.ref) then return end
  local s = FD.Resolve(f.ref)
  if not s then
    debug("farm summary closed: its session is gone")
    return self:HideSummary()
  end
  f.model = FD.SummaryModel(s)
  f.title:SetText(L["Session summary"] .. ": " .. (s.name ~= "" and s.name or L["Unknown"]))
  if NS.SkinRelayTitle then NS.SkinRelayTitle(f.title) end
  paintStrips(f, f.ref)
  paintSummary(f, s, f.model)
  self:LayoutSummary()
end

--- Open the summary on finished session `ref` (Finish, and from M4.4 a row click).
function FD:OpenSummary(ref)
  if not showAllowed("farm summary") then return end
  ref = FD.Ref(ref)
  local s = FD.Resolve(ref)
  if not (s and s.endedAt) then
    debug("farm summary refused: no finished session")
    return
  end
  local f = ensureSummary()
  f.ref = ref
  NS.FadeShow(f)   -- through the fader (FF-2, LibKa0s#98)
  self:RefreshSummary()
  debug("farm summary shown (%s, #%s)", ref.store, tostring(ref.id))
end

--- The summary's Details button: the same session's full record.
--- The summary's Discard button: the Discard confirm on its session (#51, owner 2026-12-06).
function FD:SummaryDiscard()
  if summary and summary.ref and NS.FarmTab and NS.FarmTab.AskDelete then
    return NS.FarmTab.AskDelete(summary.ref, true)
  end
  return false
end

function FD:SummaryDetails()
  if summary and summary.ref then self:Open(summary.ref) end
end

--- The summary frame (a test seam), nil before its first show.
function FD:SummaryWindow() return summary end

-- ── show, hide, the master rows ──────────────────────────────────────────────────────────────

function FD:HideSummary()
  if summary then NS.FadeHide(summary) end
end

--- Hide both windows (their close marks, the stand-down's Hide step).
function FD:Hide()
  if details then NS.FadeHide(details) end
  self:HideSummary()
end

-- The LOGICAL state (FF-2, C5): false from the start of a fade-out, so the panel's Details toggle
-- reverses one.
function FD:IsShown() return details ~= nil and NS.FadeShown(details) end

--- Hide the Details window alone (the panel's Details toggle, F5); the summary stays.
function FD:HideDetails()
  if details then NS.FadeHide(details) end
end

--- A visibility edge (`inCombat`, as B:VisibilityAllows takes) or a settings change: a window the
--- setting no longer allows goes. Only ever hides, as on the History window.
function FD:ApplyVisibility(inCombat)
  if NS.Browser:VisibilityAllows(inCombat) then return end
  if (details and NS.FadeShown(details)) or (summary and NS.FadeShown(summary)) then
    debug("farm windows hidden by visibility")
    self:Hide()
  end
end

--- The master rows moved (B:OnSettingsChanged): chrome and visibility.
function FD:OnChromeChanged()
  for _, f in ipairs({ details, summary }) do
    if f then NS.Browser:ApplyChrome(f) end
  end
  self:ApplyVisibility()
end

--- The profile adopt path (B:AdoptProfile): the Details window's geometry from the new profile.
function FD:AdoptProfile()
  if not details then return end
  restoreGeometry()
  self:ApplyFold(true)   -- the new profile's folded state, over the geometry just restored (MIN-LH)
  self:OnChromeChanged()
end

-- ── the bus (lifecycle steps, core/LifecycleSetup.lua) ───────────────────────────────────────

local function onChanged(_, reason)
  if details and details:IsShown() and details.ref
      and (details.ref.id == nil or SAVED_REASONS[reason]) and FD._refresh then
    FD._refresh()
  end
  if summary and summary:IsShown() and SAVED_REASONS[reason] and FD._refreshSummary then
    FD._refreshSummary()
  end
end

local function onSettings()
  if details and details:IsShown() and FD._refresh then FD._refresh() end
  if summary and summary:IsShown() and FD._refreshSummary then FD._refreshSummary() end
end

--- Stand-up: the windows' own bus target, FARM_CHANGED and SETTINGS_CHANGED, both coalesced.
function FD:Enable()
  if self.__ev or not NS.bus then return end
  self._refresh = NS.Coalesce(function() FD:Refresh() end, COALESCE)
  self._refreshSummary = NS.Coalesce(function() FD:RefreshSummary() end, COALESCE)
  self.__ev = NS.NewBusTarget()
  self.__ev:RegisterMessage(NS.MSG.FARM_CHANGED, onChanged)
  self.__ev:RegisterMessage(NS.MSG.SETTINGS_CHANGED, onSettings)
end

--- Stand-down: the bus target goes (the windows themselves go in the Hide step).
function FD:Disable()
  if not self.__ev then return end
  self.__ev:UnregisterAllMessages()
  self.__ev = nil
  self._refresh, self._refreshSummary = nil, nil
end
