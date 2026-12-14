local _, NS = ...
NS.FarmInsights = NS.FarmInsights or {}
local FI = NS.FarmInsights
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above

-- modules/FarmInsights.lua — the Farm tab's Insights view, its pure half (#48, design
-- docs/superpowers/plans/2026-12-07-48-44-farm-insights-perf-zeros.md). PURE: no client read, no
-- frame, no bus. It sums the saved sessions the Farm tab's filter passes into what the Insights pane
-- draws (modules/FarmInsightsView.lua), so tests/test_farm_insights.lua drives every rule with plain
-- tables. No new capture and no saved data: it reads the sessions as Farm:ActiveStore() keeps them.
--
--   FI.Collect(store, kind, f, matches)   the entries the filter passes, oldest first
--   FI.Build(entries, measure, basis)     { count, tiles, trend, zones, items, money }
--   FI.UnitPrice(it, measure)             an item's unit price at the measure
--
-- An entry is { s, char, ref }, `ref` the { store, char, id } the farm windows open a session by.
-- `measure` is the Farm tab's ("money" | "vendor" | "ah"), `basis` "gross" or "net" (gross when nil).
-- Value per hour is a total over a time (the sum of the values over the sum of the active seconds),
-- never a mean of the sessions' rates, and no rate is read under MIN_RATE_SEC (FarmModel.PerHour).

FI.TOP_ITEMS = 10

-- Oldest first; one start shared by two characters falls to the character, then the id.
local function byStart(a, b)
  local sa, sb = a.s.startedAt or 0, b.s.startedAt or 0
  if sa ~= sb then return sa < sb end
  if a.char ~= b.char then return tostring(a.char) < tostring(b.char) end
  return (a.s.id or 0) < (b.s.id or 0)
end

--- Every character's saved sessions in `store` that pass `f` (`matches(s, char, f)`, the Farm tab's
--- FarmTab.Matches), as entries in start order. `kind` is the store's ("live" | "sim" | "test").
function FI.Collect(store, kind, f, matches)
  local out = {}
  for char, mine in pairs(store or {}) do
    for _, s in ipairs(mine.sessions or {}) do
      if matches(s, char, f or {}) then
        out[#out + 1] = { s = s, char = char, ref = { store = kind, char = char, id = s.id } }
      end
    end
  end
  table.sort(out, byStart)
  return out
end

--- An item tally's unit price at `measure`: its vendor price under Vendor; its AH price (its vendor
--- price without one, F8) under AH, and under Money too, which prices no item, so Top items still
--- ranks what earned.
function FI.UnitPrice(it, measure)
  if measure == "vendor" then return it.vu or 0 end
  return it.au or it.vu or 0
end

local function totalsOf(s) return s.totals or FarmModel.Totals(s) end

local function rateOf(value, sec)
  return FarmModel.PerHour(value, sec or 0)
end

-- A sum's rate (value over time) only where one of its sessions has a rate of its own: several
-- sessions each under MIN_RATE_SEC never add up to a rate, so their zone (or the headline) reads a
-- dash, as its best does.
local function sumRate(best, value, sec)
  return best and rateOf(value, sec) or nil
end

-- Whether a rate beats the best so far: higher, a tie to the earlier session (FarmModel.BestPerZone's rule).
local function beats(rate, s, best)
  if not best then return true end
  if rate ~= best.rate then return rate > best.rate end
  return (s.startedAt or 0) < (best.e.s.startedAt or 0)
end

-- One pass: each entry's value and rate and the money sums; then the best session, by the one rule
-- the sessions list's blue star reads (FarmModel.BestOverall, #53), so the two always agree.
local function measureEntries(entries, measure, basis)
  local sum = { money = 0, vendor = 0, ah = 0, costs = 0 }
  local sec, rows, sessions = 0, {}, {}
  for i, e in ipairs(entries) do
    local t = totalsOf(e.s)
    for k in pairs(sum) do sum[k] = sum[k] + (t[k] or 0) end
    local active = e.s.activeSec or 0
    local value = FarmModel.Value(t, measure, basis)
    rows[i] = { e = e, value = value, rate = rateOf(value, active), sec = active }
    sec = sec + active
    sessions[i] = e.s
  end
  local at, rate = FarmModel.BestOverall(sessions, measure, basis)
  local best = at and { e = entries[at], rate = rate } or nil
  return sum, sec, best, rows
end

-- The trend: one point per session with a rate, in date order (entries come in start order).
local function trendOf(rows, average)
  local points = {}
  for _, r in ipairs(rows) do
    if r.rate then points[#points + 1] = { e = r.e, rate = r.rate, value = r.value, sec = r.sec } end
  end
  return { points = points, average = average }
end

-- Zones: by place (zone and subzone, FarmModel.Place, as the Farm tab's Zone column and filter).
local function zoneRow(byPlace, list, place)
  local z = byPlace[place]
  if not z then
    z = { place = place, sessions = 0, sec = 0, value = 0 }
    byPlace[place] = z
    list[#list + 1] = z
  end
  return z
end

-- Best value per hour first; a zone with no rate last; then the larger value, then the name.
local function byRate(a, b)
  local ra, rb = a.rate or -math.huge, b.rate or -math.huge
  if ra ~= rb then return ra > rb end
  if a.value ~= b.value then return a.value > b.value end
  return a.place < b.place
end

local function zonesOf(rows)
  local byPlace, list = {}, {}
  for _, r in ipairs(rows) do
    local z = zoneRow(byPlace, list, FarmModel.Place(r.e.s))
    z.sessions, z.sec, z.value = z.sessions + 1, z.sec + r.sec, z.value + r.value
    if r.rate and beats(r.rate, r.e.s, z.best) then z.best = { e = r.e, rate = r.rate } end
  end
  for _, z in ipairs(list) do z.rate = sumRate(z.best, z.value, z.sec) end
  table.sort(list, byRate)
  return list
end

-- An item link's name ("|Hitem:7|h[Apple]|h" -> "Apple"); nil without brackets.
local function linkName(link) return type(link) == "string" and link:match("%[(.-)%]") or nil end

local function addItem(byId, list, id, it, measure)
  local row = byId[id]
  if not row then
    row = { id = id, q = it.q, qty = 0, value = 0, sessions = 0 }
    byId[id] = row
    list[#list + 1] = row
  end
  -- The first session with a link names the row; without one it reads "item <id>", as FarmDetails does.
  if not row.link and it.link then row.link, row.name = it.link, linkName(it.link) end
  row.q = row.q or it.q
  row.name = row.name or ("item " .. tostring(id))
  local qty = it.qty or 0
  row.qty, row.sessions = row.qty + qty, row.sessions + 1
  row.value = row.value + qty * FI.UnitPrice(it, measure)
end

-- The most value first, then the larger count, then the lower id (a stable order for ties).
local function byValue(a, b)
  if a.value ~= b.value then return a.value > b.value end
  if a.qty ~= b.qty then return a.qty > b.qty end
  return a.id < b.id
end

local function itemsOf(entries, measure)
  local byId, list = {}, {}
  for _, e in ipairs(entries) do
    for id, it in pairs(e.s.items or {}) do addItem(byId, list, id, it, measure) end
  end
  table.sort(list, byValue)
  for i = #list, FI.TOP_ITEMS + 1, -1 do list[i] = nil end
  return list
end

--- What the Insights pane draws for `entries` (FI.Collect's) at `measure` on `basis`:
---   count    the sessions summed
---   tiles    { sessions, sec, value, rate (value over sec; nil when no session has a rate), best = { e, rate } | nil }
---   trend    { points = { { e, rate, value, sec } } in date order (sessions with a rate), average = tiles.rate }
---   zones    { { place, sessions, sec, value, rate, best = { e, rate } | nil } }, best value per hour first
---   items    the TOP_ITEMS items with the most value: { id, link, name, q, qty, value, sessions }
---   money    { money, vendor, ah, costs, gross, net }: the sums, and the total at `measure` both ways
function FI.Build(entries, measure, basis)
  measure, basis = measure or "ah", basis == "net" and "net" or "gross"
  local sum, sec, best, rows = measureEntries(entries or {}, measure, basis)
  local value = FarmModel.Value(sum, measure, basis)
  local rate = sumRate(best, value, sec)
  sum.gross, sum.net = FarmModel.Value(sum, measure, "gross"), FarmModel.Value(sum, measure, "net")
  return {
    count = #rows, measure = measure, basis = basis,
    tiles = { sessions = #rows, sec = sec, value = value, rate = rate, best = best },
    trend = trendOf(rows, rate),
    zones = zonesOf(rows),
    items = itemsOf(entries or {}, measure),
    money = sum,
  }
end
