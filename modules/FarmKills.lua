local _, NS = ...
NS.FarmKills = NS.FarmKills or {}
local FK = NS.FarmKills
local C = NS.Constants

-- modules/FarmKills.lua — the farm session's per-kill record (LH-FK, the owner's Kills tab of
-- 2026-12-13, Ka0sAddonsCommonTasks docs/2026-12-13-ISSUE_BATCH/LH_FARM_KILLS.md). PURE: no client
-- read, no store read, no frame, no bus. modules/Farm.lua reads the loot window, the gains and the
-- experience line and hands the plain values here; modules/FarmKillsView.lua draws what this answers.
--
--   the record     FK.Pack / Unpack / Add / Update / Trim / PlaceIndex / PlaceOf   (`s.kills`)
--   attribution    FK.NewRuntime / OnWindow / OnItem / OnMoney / OnXP      (runtime state per session)
--   experience     FK.XPPatterns / ParseXP     (the client's own COMBATLOG_XPGAIN_* formats)
--   reading        FK.Entries / Summary / Group / TopDrops / DisplayName / Value
--
-- THE RECORD. `s.kills` holds one packed string per kill, `<t>|<npc>|<name>|<place>|<copper>|<xp>|
-- <looted>|<items>`: `t` the seconds since the session started, `npc` the creature ID decoded from the
-- corpse's GUID (0 when unknown; the GUID itself is never stored), `name` the mob's name ("" when
-- unknown), `place` an index into `s.killPlaces` ("zone\tsubzone" strings, one per place the session
-- killed in), `looted` 1 or 0, and `items` "id:qty;id:qty". It is capped like the log: while open the
-- oldest C.FARM.KILL_BATCH go once it passes KILL_CAP + KILL_BATCH, counted in `s.killsDropped`, and
-- Finish trims it to exactly KILL_CAP. A session saved before LH-FK has no `kills` at all.
--
-- THE RUNTIME (never saved): which corpse GUID is which record, the open window's claims (what each
-- corpse's slots hold, so a loot line lands on its corpse), the experience-only records still waiting
-- for their loot window, and the creature names learned from the target and the mouseover.

local floor, max = math.floor, math.max

local function F() return C.FARM end

-- ── the packed record ────────────────────────────────────────────────────────────────────────

local function clean(v) return (tostring(v or ""):gsub("[|\t]", "/")) end
local function int(v) return floor(tonumber(v) or 0) end

-- One scratch buffer for packItems, cleared after each use: a Kill gain repacks its record in combat
-- (bucket farmGain), so the pack allocates no table of its own.
local PARTS = {}

local function packItems(items)
  local n = 0
  for _, e in ipairs(items or {}) do
    n = n + 1
    PARTS[n] = ("%d:%d"):format(int(e[1]), int(e[2]))
  end
  local out = table.concat(PARTS, ";", 1, n)
  for i = n, 1, -1 do PARTS[i] = nil end
  return out
end

--- One kill as its packed line. `k` = { t, npc, name, place, copper, xp, looted, items = { {id, qty} } }.
function FK.Pack(k)
  return ("%d|%d|%s|%d|%d|%d|%s|%s"):format(int(k.t), int(k.npc), clean(k.name), int(k.place), int(k.copper),
    int(k.xp), k.looted and "1" or "0", packItems(k.items))
end

--- The line back as a fresh table (FK.Pack's shape). nil for a line that is not a kill.
function FK.Unpack(line)
  if type(line) ~= "string" then return nil end
  local t, npc, name, place, copper, xp, looted, items =
    line:match("^(%d+)|(%d+)|([^|]*)|(%d+)|(%d+)|(%d+)|([01])|(.*)$")
  if not t then return nil end
  local k = { t = tonumber(t), npc = tonumber(npc), name = name, place = tonumber(place),
    copper = tonumber(copper), xp = tonumber(xp), looted = looted == "1", items = {} }
  for id, qty in items:gmatch("(%d+):(%d+)") do k.items[#k.items + 1] = { tonumber(id), tonumber(qty) } end
  return k
end

--- The session's place index for `zone` and `subzone` (written into `s.killPlaces` on first use).
function FK.PlaceIndex(s, zone, subzone)
  local key = clean(zone) .. "\t" .. clean(subzone)
  local places = s.killPlaces
  if not places then places = {}; s.killPlaces = places end
  for i, p in ipairs(places) do
    if p == key then return i end
  end
  places[#places + 1] = key
  return #places
end

--- The zone and subzone of place index `i` ("" for each when unknown).
function FK.PlaceOf(s, i)
  local p = s.killPlaces and s.killPlaces[i or 0]
  if not p then return "", "" end
  local zone, sub = p:match("^(.-)\t(.*)$")
  return zone or p, sub or ""
end

-- Drop the oldest `n` kills in place, counted in killsDropped.
local function dropOldest(s, n)
  local list, len = s.kills, #s.kills
  for i = 1, len - n do list[i] = list[i + n] end
  for i = len, len - n + 1, -1 do list[i] = nil end
  s.killsDropped = (s.killsDropped or 0) + n
end

--- The two trims, as the log's: while open, past KILL_CAP + KILL_BATCH the oldest KILL_BATCH go;
--- `exact` (Finish) trims to KILL_CAP. No total reads the kills, so a trim changes no total.
function FK.Trim(s, exact)
  if not s.kills then return end
  local cap, batch, len = F().KILL_CAP, F().KILL_BATCH, #s.kills
  if exact then
    if len > cap then dropOldest(s, len - cap) end
  elseif len > cap + batch then
    dropOldest(s, batch)
  end
end

-- A kill's absolute number (1 = the session's first, however many were dropped since) and back.
local function absOf(s, i) return (s.killsDropped or 0) + i end
local function localOf(s, abs)
  local i = abs - (s.killsDropped or 0)
  if s.kills and i >= 1 and i <= #s.kills then return i end
  return nil
end

--- Append kill `k` (FK.Pack's shape) at `now` in the session's current place, then the batch trim.
--- Answers its absolute number.
function FK.Add(s, now, k)
  s.kills = s.kills or {}
  k.t = max(0, now - (s.startedAt or now))
  k.place = k.place or FK.PlaceIndex(s, s.zone or "", s.subzone or "")
  k.items = k.items or {}
  s.kills[#s.kills + 1] = FK.Pack(k)
  local abs = absOf(s, #s.kills)
  FK.Trim(s)
  return abs
end

-- Kill `abs` unpacked, and its local index: the runtime's hot record when it is still that line (a
-- window's loot lines update the same few records in a row, so each skips the unpack), else a fresh
-- unpack. nil when it was trimmed away.
local function load(s, rt, abs)
  local i = abs and localOf(s, abs)
  if not i then return nil end
  local hot = rt and rt.hot
  if hot and hot.abs == abs and hot.line == s.kills[i] then return i, hot.k end
  local k = FK.Unpack(s.kills[i])
  if not k then return nil end
  return i, k
end

-- Pack `k` back into place `i` and keep it as the runtime's hot record.
local function store(s, rt, i, abs, k)
  local line = FK.Pack(k)
  s.kills[i] = line
  if rt then
    local hot = rt.hot
    if not hot then hot = {}; rt.hot = hot end
    hot.abs, hot.line, hot.k = abs, line, k
  end
end

--- Change kill `abs` through `fn(k)` and pack it again (`rt`, the runtime, optional: its hot record
--- spares the unpack). Answers false when it was trimmed away.
function FK.Update(s, abs, fn, rt)
  local i, k = load(s, rt, abs)
  if not k then return false end
  fn(k)
  store(s, rt, i, abs, k)
  return true
end

local function addItem(k, id, qty)
  for _, e in ipairs(k.items) do
    if e[1] == id then e[2] = e[2] + qty; return end
  end
  k.items[#k.items + 1] = { id, qty }
end

-- ── attribution (runtime) ────────────────────────────────────────────────────────────────────

--- A session's runtime state: the corpse map, the open window's claims, the experience-only records
--- and the creature names learned.
function FK.NewRuntime()
  return { byGuid = {}, guidCount = 0, claims = nil, xpOnly = {}, names = {}, nameCount = 0 }
end

local NAME_MAX, GUID_MAX = 256, 1024

--- Remember creature `npc`'s name (the target or the mouseover; a secret never reaches here).
function FK.NoteName(rt, npc, name)
  if not (npc and npc > 0 and type(name) == "string" and name ~= "") then return end
  if rt.names[npc] == nil then
    if rt.nameCount >= NAME_MAX then rt.names, rt.nameCount = {}, 0 end
    rt.nameCount = rt.nameCount + 1
  end
  rt.names[npc] = name
end

local function mapGuid(rt, guid, abs)
  if rt.guidCount >= GUID_MAX then rt.byGuid, rt.guidCount = {}, 0 end
  if rt.byGuid[guid] == nil then rt.guidCount = rt.guidCount + 1 end
  rt.byGuid[guid] = abs
end

-- The oldest experience-only record named `name` inside KILL_MATCH_SEC of `now`, taken off the list.
local function takeXPOnly(s, rt, name, now)
  if name == "" then return nil end
  local window = F().KILL_MATCH_SEC
  for i, e in ipairs(rt.xpOnly) do
    if e.name == name and now - e.at <= window and localOf(s, e.abs) then
      table.remove(rt.xpOnly, i)
      return e.abs
    end
  end
  return nil
end

-- Drop the experience-only records too old to match.
local function ageXPOnly(rt, now)
  local window = F().KILL_MATCH_SEC
  for i = #rt.xpOnly, 1, -1 do
    if now - rt.xpOnly[i].at > window then table.remove(rt.xpOnly, i) end
  end
end

-- The record corpse `c` ({ guid, npc, name }) is: the one already mapped (a reopened or skinned
-- corpse), the experience-only record its name matches (the line came first), or a new one.
local function corpseRecord(s, rt, now, c)
  local abs = rt.byGuid[c.guid]
  if abs and localOf(s, abs) then return abs, false end
  local name = c.name or rt.names[c.npc or 0] or ""
  abs = takeXPOnly(s, rt, name, now)
  if abs then
    FK.Update(s, abs, function(k) k.looted, k.npc = true, c.npc or k.npc end)
  else
    abs = FK.Add(s, now, { npc = c.npc or 0, name = name, looted = true, copper = 0, xp = 0 })
  end
  mapGuid(rt, c.guid, abs)
  return abs, true
end

-- One slot's claims: each GUID that put something in `slot` and has a record in `byGuid` claims its
-- share (an item slot by item id, a money slot in order).
local function addSlotClaims(claims, slot, byGuid)
  for i, guid in ipairs(slot.guids or {}) do
    local abs, q = byGuid[guid], slot.qty and slot.qty[i]
    if abs and slot.kind == "item" and slot.id then
      local list = claims.items[slot.id]
      if not list then list = {}; claims.items[slot.id] = list end
      list[#list + 1] = { abs = abs, left = q }
    elseif abs and slot.kind == "money" then
      claims.money[#claims.money + 1] = { abs = abs, left = q }
    end
  end
end

--- A kill window at `now`: `corpses` the creature corpses in slot order ({ guid, npc, name }, each
--- once), `slots` what each slot holds ({ kind = "item"|"money"|nil, id, guids = {...}, qty = {...} },
--- `qty[i]` the quantity (or copper) GUID i put in the slot, nil when the client did not say). Each
--- corpse gets its record; each slot's share is a claim the next loot lines take. Answers how many
--- records are new.
function FK.OnWindow(s, rt, now, corpses, slots)
  ageXPOnly(rt, now)
  local byGuid, new, first = {}, 0, nil
  for _, c in ipairs(corpses) do
    local abs, isNew = corpseRecord(s, rt, now, c)
    byGuid[c.guid] = abs
    first = first or abs
    if isNew then new = new + 1 end
  end
  if not first then return 0 end
  local claims = { items = {}, money = {}, fallback = first, untilT = now + F().KILL_CLAIM_SEC }
  for _, slot in ipairs(slots or {}) do addSlotClaims(claims, slot, byGuid) end
  rt.claims = claims
  return new
end

-- The pieces one gain splits into, as two scratch arrays (record, amount) and a count: a Kill gain
-- runs in combat, so the split allocates nothing.
local PIECE_ABS, PIECE_N = {}, {}

-- Take `amount` from `list` front to back into the pieces after `n` of them: answers the new count and
-- what no claim covered. A claim whose amount is unknown (nil) takes everything still owed.
local function spend(list, amount, n)
  local i = 1
  while amount > 0 and list and list[i] do
    local c = list[i]
    local take = c.left == nil and amount or math.min(amount, c.left)
    if take > 0 then
      n = n + 1
      PIECE_ABS[n], PIECE_N[n] = c.abs, take
    end
    amount = amount - take
    if c.left ~= nil then c.left = c.left - take end
    if c.left ~= nil and c.left <= 0 then table.remove(list, i) else i = i + 1 end
  end
  return n, amount
end

-- The record a KILL gain no claim covers lands on: the open window's first corpse, else a record of
-- its own ("Unknown creature"), so every KILL gain the session tallies has a kill.
local function fallback(s, rt, now)
  local c = rt.claims
  if c and c.untilT >= now and localOf(s, c.fallback) then return c.fallback end
  local abs = FK.Add(s, now, { npc = 0, name = "", looted = true, copper = 0, xp = 0 })
  rt.claims = { items = {}, money = {}, fallback = abs, untilT = now + F().KILL_CLAIM_SEC }
  return abs
end

local function liveClaims(rt, now)
  local c = rt.claims
  if c and c.untilT >= now then return c end
  return nil
end

-- Split `amount` over `list`'s claims, the rest onto the fallback record: answers the piece count.
local function split(s, rt, now, list, amount)
  local n, rest = spend(list, amount, 0)
  if rest > 0 then
    n = n + 1
    PIECE_ABS[n], PIECE_N[n] = fallback(s, rt, now), rest
  end
  return n
end

--- A KILL item gain the session tallied: `qty` of `itemID`, onto the corpses whose slots held it.
function FK.OnItem(s, rt, now, itemID, qty)
  if not (itemID and qty and qty > 0) then return end
  local c = liveClaims(rt, now)
  for p = 1, split(s, rt, now, c and c.items[itemID], qty) do
    local abs = PIECE_ABS[p]
    local i, k = load(s, rt, abs)
    if k then
      addItem(k, itemID, PIECE_N[p])
      store(s, rt, i, abs, k)
    end
  end
end

--- A KILL money gain the session tallied: `copper`, onto the corpses whose coin slots held it.
function FK.OnMoney(s, rt, now, copper)
  if not (copper and copper > 0) then return end
  local c = liveClaims(rt, now)
  for p = 1, split(s, rt, now, c and c.money, copper) do
    local abs = PIECE_ABS[p]
    local i, k = load(s, rt, abs)
    if k then
      k.copper = k.copper + PIECE_N[p]
      store(s, rt, i, abs, k)
    end
  end
end

--- An experience line naming `name` for `xp` at `now`: onto the newest looted record of that name
--- inside KILL_MATCH_SEC with no experience yet (its loot came first), else a record of its own, not
--- looted, that a later loot window of that name takes over. Answers the record's absolute number.
function FK.OnXP(s, rt, now, name, xp)
  if type(name) ~= "string" or name == "" or not (xp and xp > 0) then return nil end
  ageXPOnly(rt, now)
  local window, list = F().KILL_MATCH_SEC, s.kills or {}
  for i = #list, 1, -1 do
    local k = FK.Unpack(list[i])
    if k and (s.startedAt or 0) + k.t < now - window then break end
    if k and k.looted and k.xp == 0 and k.name == name then
      local abs = absOf(s, i)
      FK.Update(s, abs, function(e) e.xp = xp end)
      return abs
    end
  end
  local abs = FK.Add(s, now, { npc = 0, name = name, looted = false, copper = 0, xp = xp })
  rt.xpOnly[#rt.xpOnly + 1] = { abs = abs, name = name, at = now }
  return abs
end

-- ── the experience line ──────────────────────────────────────────────────────────────────────

-- A client format string as a Lua pattern: magic characters escaped, each %s a lazy capture, each %d a
-- number, positional %1$s / %2$d honored. Answers the pattern and, per capture, its argument number.
local function formatPattern(fmt)
  local out, order, n, i = { "^" }, {}, 0, 1
  while i <= #fmt do
    local pos, kind = fmt:match("^%%(%d)%$([sd])", i)
    local len = 4
    if not pos then
      kind = fmt:match("^%%([sd])", i)
      len = 2
    end
    if kind then
      n = n + 1
      order[n] = tonumber(pos) or n
      out[#out + 1] = kind == "d" and "([%d,%.]+)" or "(.-)"
      i = i + len
    else
      local ch = fmt:sub(i, i)
      out[#out + 1] = ch:find("[%^%$%(%)%%%.%[%]%*%+%-%?]") and ("%" .. ch) or ch
      i = i + 1
    end
  end
  return table.concat(out), order
end

--- The patterns for the client's experience formats (each "%s dies, you gain %d experience." with
--- what it adds), longest first so a format's longer variants match before it does; nil and empty
--- formats are skipped. Each { pat, order }.
function FK.XPPatterns(formats)
  local list = {}
  for _, fmt in ipairs(formats or {}) do
    if type(fmt) == "string" and fmt:find("%%") then list[#list + 1] = fmt end
  end
  table.sort(list, function(a, b) return #a > #b end)
  local out = {}
  for i, fmt in ipairs(list) do
    local pat, order = formatPattern(fmt)
    out[i] = { pat = pat .. "$", order = order }
  end
  return out
end

--- The mob's name and the experience from one experience line, or nil when no pattern matches.
function FK.ParseXP(msg, patterns)
  if type(msg) ~= "string" then return nil end
  for _, p in ipairs(patterns or {}) do
    local caps = { msg:match(p.pat) }
    if caps[1] then
      local args = {}
      for i, pos in ipairs(p.order) do args[pos] = caps[i] end
      local name, xp = args[1], tonumber((tostring(args[2] or ""):gsub("[,%.]", "")))
      if name and name ~= "" and xp then return name, xp end
    end
  end
  return nil
end

-- ── reading the record ───────────────────────────────────────────────────────────────────────

--- A kill's name as the windows draw it: its name, else "Unknown creature (id N)", else "Unknown creature".
function FK.DisplayName(name, npc)
  if name and name ~= "" then return name end
  if npc and npc > 0 then return (NS.L["Unknown creature (id %d)"]):format(npc) end
  return NS.L["Unknown creature"]
end

-- An item's per-unit value at `measure` ("ah": the AH price, the vendor price standing in; "vendor").
local function unitOf(s, id, measure)
  local it = s.items and s.items[id]
  if not it then return 0 end
  if measure == "vendor" then return it.vu or 0 end
  return it.au or it.vu or 0
end

--- A kill's value: its items at `measure` plus its money.
function FK.Value(s, k, measure)
  local v = k.copper or 0
  for _, e in ipairs(k.items or {}) do v = v + e[2] * unitOf(s, e[1], measure) end
  return v
end

--- Every kill of session `s` as a row: the record's fields, its display name, zone and subzone, the
--- item count, the qualities it dropped (highest first) and its value at `measure`. Oldest first.
function FK.Entries(s, measure)
  local out = {}
  for i, line in ipairs(s.kills or {}) do
    local k = FK.Unpack(line)
    if k then
      k.abs = absOf(s, i)
      k.zone, k.subzone = FK.PlaceOf(s, k.place)
      k.label = FK.DisplayName(k.name, k.npc)
      k.count, k.value = 0, FK.Value(s, k, measure)
      local seen, quals = {}, {}
      for _, e in ipairs(k.items) do
        k.count = k.count + e[2]
        local it = s.items and s.items[e[1]]
        local q = it and it.q
        if q and not seen[q] then seen[q] = true; quals[#quals + 1] = q end
      end
      table.sort(quals, function(a, b) return a > b end)
      k.qualities = quals
      out[#out + 1] = k
    end
  end
  return out
end

--- The strip's totals over `entries` with `activeSec` on the clock: kills, looted, money, items, XP
--- and value, the two rates (nil under MIN_RATE_SEC) and the value per kill (nil with no kill).
function FK.Summary(entries, activeSec)
  local t = { kills = #entries, looted = 0, money = 0, items = 0, xp = 0, value = 0 }
  for _, k in ipairs(entries) do
    if k.looted then t.looted = t.looted + 1 end
    t.money, t.items, t.xp, t.value = t.money + k.copper, t.items + k.count, t.xp + k.xp, t.value + k.value
  end
  local FM = NS.FarmModel
  t.killsPerHour = FM.PerHour(t.kills, activeSec or 0)
  t.xpPerHour = FM.PerHour(t.xp, activeSec or 0)
  t.perKill = t.kills > 0 and floor(t.value / t.kills) or nil
  return t
end

-- ── grouping ─────────────────────────────────────────────────────────────────────────────────

FK.GROUP_MODES = { "none", "mob", "subzone", "zone", "block" }
FK.GROUP_LABELS = { none = "None", mob = "Mob", subzone = "Subzone", zone = "Zone", block = "10-minute block" }
FK.BLOCK_SEC = 600

local function placeLabel(zone, sub)
  if sub and sub ~= "" then return sub end
  if zone and zone ~= "" then return zone end
  return NS.L["Unknown"]
end

-- Each mode's group key, label and order value for kill `k`.
local GROUP_KEY = {
  mob = function(k) return "m:" .. k.label, k.label, k.label end,
  subzone = function(k)
    local label = placeLabel(k.zone, k.subzone)
    return "s:" .. k.zone .. "\t" .. k.subzone, label, label
  end,
  zone = function(k)
    local label = placeLabel(k.zone, "")
    return "z:" .. k.zone, label, label
  end,
  block = function(k)
    local from = floor(k.t / FK.BLOCK_SEC) * FK.BLOCK_SEC
    local FM = NS.FarmModel
    return "b:" .. from, FM.Short(from) .. " - " .. FM.Short(from + FK.BLOCK_SEC), from
  end,
}

--- The kills grouped by `mode` (one of FK.GROUP_MODES but "none"): one entry per group, in first-seen
--- order, { kind = "group", key, label, order, kills, looted, items, money, xp, value, perKill,
--- members (newest first) }.
function FK.Group(entries, mode)
  local keyOf = GROUP_KEY[mode] or GROUP_KEY.mob
  local out, byKey = {}, {}
  for _, k in ipairs(entries) do
    local key, label, order = keyOf(k)
    local g = byKey[key]
    if not g then
      g = { kind = "group", key = key, label = label, order = order, kills = 0, looted = 0, items = 0,
        money = 0, xp = 0, value = 0, members = {} }
      byKey[key] = g
      out[#out + 1] = g
    end
    g.kills, g.items, g.money, g.xp, g.value = g.kills + 1, g.items + k.count, g.money + k.copper,
      g.xp + k.xp, g.value + k.value
    if k.looted then g.looted = g.looted + 1 end
    table.insert(g.members, 1, k)
  end
  for _, g in ipairs(out) do g.perKill = floor(g.value / g.kills) end
  return out
end

--- A group's top drops: its members' items summed by id, the `n` with the most value at `measure`
--- first, each { id, qty, value }.
function FK.TopDrops(s, members, measure, n)
  local by, list = {}, {}
  for _, k in ipairs(members) do
    for _, e in ipairs(k.items) do by[e[1]] = (by[e[1]] or 0) + e[2] end
  end
  for id, qty in pairs(by) do list[#list + 1] = { id = id, qty = qty, value = qty * unitOf(s, id, measure) } end
  table.sort(list, function(a, b)
    if a.value ~= b.value then return a.value > b.value end
    return a.id < b.id
  end)
  for i = #list, (n or 5) + 1, -1 do list[i] = nil end
  return list
end
