local _, NS = ...
NS.FarmModel = NS.FarmModel or {}
local M = NS.FarmModel
local C = NS.Constants

-- modules/FarmModel.lua — farm mode's pure session model (#39, farm spec
-- docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §4, §5). PURE: no client read, no store
-- read, no frame, no bus. Every function takes the session table (or the values) it works on and the
-- clock the caller read, so tests/test_farm_model.lua drives each rule with plain tables. The runtime
-- (modules/Farm.lua, M4.1b) owns the store, the events, the deferrals and the messages.
--
--   M.New(now, id, char, classFile, zone, subzone)   a fresh open session (§4.2), running from `now`
--   M.Elapsed / PausedSec / Bank / BankZone / Pause / Resume / IdleAt / SetZone      the clock (§5.2)
--   M.LastActivity                              what an automatic session's idle end counts from (LH#61)
--   M.PrimaryZone / PrimarySubzone / Close      Finish's pure half (§5.4; the subzone #51 F80)
--   M.Place                                     a session's "Zone - Subzone" (the lists' Zone, #51 F80)
--   M.Subzone                                   a subzone text read against its zone (one equal to it is none)
--   M.Pack / Unpack / Log / TrimLog             the packed log and its cap (§4.3)
--   M.DetailExpired / TrimDetail                the retention's end of a saved session's log and kills
--   M.Totals / Value / PerHour                  the sums and the rates (§5.3, F8)
--   M.ApplyGain / SetPrices / ApplyCost / ApplyCurrencyCost      the tallies (§5.5, §5.6, F4)
--   M.NoteMob / MobSet                          the corpse ring (§5.7)
--   M.BestPerZone                               the sessions list's star (§5.9), per zone and subzone
--   M.OFFER_KINDS / OfferKind                   the instance offer's decision (D37)
--   M.ACTIVITY / ActivityValue / ActivityLines  the activity tally's lines, in display order (§6)
--   M.Clock / Short / Grouped / Signed / DayLabel                              display formatters
--   M.Coins / GoldCoins / RateCoins             money, with coin icons: the windows (F7) and the chat lines (LH-02)
--
-- Binds NS.Constants at load only (C.FARM, C.SourceType); date() and NS.Compat.CoinMarkup (pure
-- text over the client's coin textures) are read at call time.

M.VERSION = 1          -- a session's own shape stamp (`v`); a later reshape migrates by it

local floor, max, min = math.floor, math.max, math.min

local function F() return C.FARM end

-- ── the session ──────────────────────────────────────────────────────────────────────────────

local function newActivity()
  return { mobs = 0, items = 0, nodes = 0, fish = 0, quests = 0, questRewards = 0, containers = 0,
           quality = {}, rep = {}, xp = 0, skill = {}, looks = 0, currency = 0, deaths = 0 }
end

-- The place stretches since the clock last started (#51 F80), open-only: each entry opens a stretch
-- in its zone and subzone at `t`, and the next one closes it. Only the idle back-bank reads it, to
-- take the seconds past the last gain back from the subzones they were banked to. Bounded: past
-- TRAIL_MAX the oldest goes (its stretch is then left whole by a back-bank).
local TRAIL_MAX = 64

local function markStretch(s, at)
  local trail = s.subTrail
  if not trail then trail = {}; s.subTrail = trail end
  if #trail >= TRAIL_MAX then table.remove(trail, 1) end
  trail[#trail + 1] = { t = at, z = s.zone, sb = s.subzone }
end

--- A subzone text read against its `zone`: the client answers some cities and instances with the
--- zone's own name, which is no subzone (""), so the spot does not sit apart from the zone's own
--- time as "Dornogal - Dornogal". nil (not read) stays nil.
function M.Subzone(zone, subzone)
  if subzone ~= nil and subzone == zone then return "" end
  return subzone
end

--- A fresh open session, running from `now` in `zone` ("" when unknown) and `subzone` ("" with no
--- subzone text, nil when not read; one equal to the zone is none, M.Subzone). `zoneOrder` keeps the
--- zones in the order first seen, which PrimaryZone's tie rule reads; `subSec` keeps the seconds per
--- zone and subzone (#51 F80).
function M.New(now, id, char, classFile, zone, subzone)
  zone = zone or ""
  subzone = M.Subzone(zone, subzone)
  local s = {
    v = M.VERSION, id = id, name = "", char = char, classFile = classFile,
    startedAt = now, activeSec = 0, runningSince = now, lastSeen = now,
    zone = zone, zoneSince = now, zoneSec = {}, zoneOrder = {}, subzone = subzone, subSec = {},
    items = {}, money = {}, currencies = {}, costs = {}, costCurrencies = {},
    activity = newActivity(), log = {}, logDropped = 0, mobRing = {}, mobPos = 0,
    kills = {}, killsDropped = 0,   -- the Kills tab's record (LH-FK, modules/FarmKills.lua)
  }
  if zone ~= "" then s.zoneSec[zone], s.zoneOrder[1] = 0, zone end
  markStretch(s, now)
  return s
end

-- ── the clock (§5.2) ─────────────────────────────────────────────────────────────────────────

--- Active seconds at `now`: the banked seconds plus the running stretch.
function M.Elapsed(s, now)
  return s.activeSec + (s.runningSince and max(0, now - s.runningSince) or 0)
end

--- A finished session's paused seconds: its wall span less its active seconds.
function M.PausedSec(s)
  return max(0, ((s.endedAt or s.startedAt) - s.startedAt) - s.activeSec)
end

-- Bank `sec` to `zone`'s `sub`; a subzone never read (nil, an open session saved before #51) banks none.
local function bankSub(s, zone, sub, sec)
  if sub == nil then return end
  local all = s.subSec
  if not all then all = {}; s.subSec = all end
  local by = all[zone]
  if not by then by = {}; all[zone] = by end
  by[sub] = (by[sub] or 0) + sec
end

--- Bank the current zone's (and subzone's) running seconds up to `at`, and restart its stretch there.
function M.BankZone(s, at)
  if s.runningSince and s.zone ~= "" then
    local from = max(s.zoneSince or s.runningSince, s.runningSince)
    local sec = max(0, at - from)
    s.zoneSec[s.zone] = (s.zoneSec[s.zone] or 0) + sec
    bankSub(s, s.zone, s.subzone, sec)
  end
  s.zoneSince = at
end

-- Take back `over` seconds banked past `at` from the zone stretches that ended last, newest first.
-- The stretches are read from the `z` lines (each opens its zone's stretch, the next one closes it);
-- the start zone, before the first `z`, takes what is left. Each take is bounded by the stretch's
-- span past `at` and by the zone's seconds, so no zone goes below 0. `since` is where the newest
-- stretch was last banked to (a subzone move banks the zone too, #51 F80); with none since its `z`
-- line, it is that line's own time and the take is 0.
local function takeBack(s, at, over, since)
  local to = since
  for i = #s.log, 1, -1 do
    if over <= 0 then return end
    local t, k, zone = M.Unpack(s.log[i])
    if k == "z" then
      t = s.startedAt + t
      if to and s.zoneSec[zone] then
        local take = min(over, max(0, to - max(t, at)), s.zoneSec[zone])
        s.zoneSec[zone], over = s.zoneSec[zone] - take, over - take
      end
      if t <= at then return end
      to = t
    end
  end
  local first = s.zoneOrder and s.zoneOrder[1]
  if to and over > 0 and first and s.zoneSec[first] then
    s.zoneSec[first] = s.zoneSec[first] - min(over, max(0, to - at), s.zoneSec[first])
  end
end

-- After a back-bank to `at` from before the current zone's stretch began (the idle rule banking back
-- to a gain made in an earlier zone or subzone): the earlier zones already hold the seconds past `at`,
-- so the sum of zoneSec is clamped back to activeSec.
local function unbankZones(s, at, since)
  local over = -s.activeSec
  for _, sec in pairs(s.zoneSec) do over = over + sec end
  if over > 0 then takeBack(s, at, over, since) end
end

-- The same back-bank for the subzones (#51 F80): each stretch on the trail that ended past `at` gives
-- back its seconds past `at`, newest first, never below 0. The newest stretch banked nothing.
local function unbankSubs(s, at)
  local trail = s.subTrail or {}
  for i = #trail - 1, 1, -1 do
    local e, to = trail[i], trail[i + 1].t
    if to <= at then return end
    local by = e.sb and s.subSec and s.subSec[e.z]
    local have = by and by[e.sb]
    if have then by[e.sb] = have - min(have, to - max(e.t, at)) end
  end
end

--- Stop the clock at `at` (never before it started), banking the stretch. A paused session is left.
function M.Bank(s, at)
  if not s.runningSince then return end
  at = max(at, s.runningSince)
  local since = s.zoneSince
  local crossed = since ~= nil and at < since
  M.BankZone(s, at)
  s.activeSec = s.activeSec + (at - s.runningSince)
  s.runningSince = nil
  if crossed then
    unbankZones(s, at, since)
    unbankSubs(s, at)
  end
end

--- Pause for `reason` ("manual"|"idle"|"afk"|"standDown"), the clock banked at `at`; logs `p`.
--- `pausedAt` keeps when a running clock stopped (LH#61); pausing a paused session leaves it.
function M.Pause(s, reason, at)
  if s.runningSince then s.pausedAt = max(at, s.runningSince) end
  M.Bank(s, at)
  s.pauseReason = reason
  M.Log(s, at, "p", reason)
end

--- Start the clock again at `now`; logs `u`.
function M.Resume(s, now)
  s.runningSince, s.zoneSince, s.pauseReason, s.pausedAt = now, now, nil, nil
  s.subTrail = nil
  markStretch(s, now)
  M.Log(s, now, "u")
end

--- Whether the idle rule pauses a running session at `now` with `idleMinutes` (0 = off): answers the
--- time to bank back to (the last gain, or the clock's start with none, F2/D16), else nil. The span
--- runs from the later of the two, so a gain from before a pause does not idle a fresh resume.
function M.IdleAt(s, now, idleMinutes)
  if not s.runningSince or not idleMinutes or idleMinutes <= 0 then return nil end
  local last = max(s.lastGainAt or s.runningSince, s.runningSince)
  if now - last < idleMinutes * 60 then return nil end
  return last
end

--- When anything last happened in an open session (LH#61): the last gain or, when later, the running
--- clock's start, or the open pause's stamp (a session paused before the stamp existed: its start). Every
--- rule that ends an automatic session early ends it here: an AFK pause or a reload banks minutes past the
--- last gain, and an end before them would leave more time on the clock than between start and end.
function M.LastActivity(s)
  local clock = s.runningSince or s.pausedAt or s.startedAt
  return max(s.lastGainAt or 0, clock)
end

--- Enter `zone` and `subzone` at `now`: the old place banked, the new one remembered; a new zone is
--- logged (`z`), a subzone move is not (#51 F80). An empty zone, or an unchanged zone and subzone,
--- changes nothing. A nil `subzone` keeps the current one in the same zone; one equal to the zone is
--- none (M.Subzone). Answers whether the zone changed.
function M.SetZone(s, zone, now, subzone)
  if not zone or zone == "" then return false end
  subzone = M.Subzone(zone, subzone)
  local moved = zone ~= s.zone
  if subzone == nil and not moved then subzone = s.subzone end
  if not moved and subzone == s.subzone then return false end
  M.BankZone(s, now)
  s.subzone = subzone
  if moved then
    s.zone = zone
    if s.zoneSec[zone] == nil then
      s.zoneSec[zone] = 0
      s.zoneOrder[#s.zoneOrder + 1] = zone
    end
    M.Log(s, now, "z", zone)
  end
  markStretch(s, now)
  return moved
end

--- The zone with the most active seconds; a tie goes to the zone seen first. nil with none.
function M.PrimaryZone(s)
  local best, bestSec
  for _, zone in ipairs(s.zoneOrder or {}) do
    local sec = s.zoneSec[zone] or 0
    if not bestSec or sec > bestSec then best, bestSec = zone, sec end
  end
  return best
end

--- `zone`'s subzone with the most active seconds (#51 F80); a tie goes to the name first in byte
--- order. Time with no subzone text ("") is a candidate of its own, and when it wins (or the zone has
--- no subzone seconds) the answer is nil: the session is the zone's alone.
function M.PrimarySubzone(s, zone)
  local by = zone and s.subSec and s.subSec[zone]
  local best, bestSec
  for sub, sec in pairs(by or {}) do
    if not bestSec or sec > bestSec or (sec == bestSec and sub < best) then best, bestSec = sub, sec end
  end
  if best == "" then return nil end
  return best
end

--- A session's place (#51 F80): "Zone - Subzone", or the zone alone with no subzone (a session saved
--- before #51 has none, and a subzone equal to the zone is none); "" with no zone. The lists' Zone
--- column, their zone filters and the star's grouping all read it.
function M.Place(s)
  local zone, sub = s.primaryZone or "", s.primarySubzone
  if zone ~= "" and sub and sub ~= "" and sub ~= zone then return zone .. " - " .. sub end
  return zone
end

-- The fields a finished session no longer carries (§5.4).
local OPEN_ONLY = { "runningSince", "pauseReason", "resumeOnLoad", "wasRunning", "mobRing", "mobPos", "lastSeen",
  "subTrail", "pausedAt", "lootZone", "instanceID", "leftAt",   -- these four and the next LH#61's
  "awayZone", "awayN", "awayAt", "awayWindow" }

--- Finish's pure half at `at`: the clock banked, then false when the log is empty (F6: the caller
--- discards it). Otherwise the end stamps, the primary zone (else the current zone, else
--- `fallbackZone`, else "Unknown") and its primary subzone (#51 F80), the name (its Place) unless
--- renamed, the totals snapshot, the log trimmed to LOG_CAP (the kills to KILL_CAP, LH-FK) and the
--- open-only fields cleared; answers true.
function M.Close(s, reason, at, fallbackZone)
  M.Bank(s, at)
  if #s.log == 0 then return false end
  s.endedAt, s.endReason = at, reason
  local zone = M.PrimaryZone(s)
  if not zone and s.zone ~= "" then zone = s.zone end
  s.primaryZone = zone or fallbackZone or "Unknown"
  s.primarySubzone = M.PrimarySubzone(s, s.primaryZone)
  if s.name == "" then s.name = M.Place(s) end
  s.totals = M.Totals(s)
  M.TrimLog(s, true)
  if s.kills and NS.FarmKills then NS.FarmKills.Trim(s, true) end   -- LH-FK: KILL_CAP, as the log
  for _, k in ipairs(OPEN_ONLY) do s[k] = nil end
  return true
end

-- ── the packed log (§4.3) ────────────────────────────────────────────────────────────────────

-- Each kind's fields: "n" a number, "s" free text.
M.LOG_FIELDS = {
  i = { "n", "n", "s" },      -- itemID, qty, source
  m = { "n", "s" },           -- copper, source
  c = { "n", "n", "s" },      -- currencyID, qty, source
  r = { "n", "n" },           -- factionID, signed delta
  x = { "n" },                -- amount
  s = { "n", "n" },           -- lineID, newLevel
  a = { "n" },                -- itemID or 0
  q = { "n", "s" },           -- questID, title (cut to 60)
  o = { "s", "n", "n", "n" }, -- reason, copper, currencyID or 0, qty or 0
  d = {},                     -- died
  z = { "s" },                -- zone name
  p = { "s" },                -- pause reason
  u = {},                     -- resumed
}
M.TITLE_MAX = 60

-- Cut `s` to at most `n` bytes without splitting a UTF-8 character.
local function cutUTF8(s, n)
  if #s <= n then return s end
  local cut = n
  while cut > 0 do
    local b = s:byte(cut + 1)
    if not b or b < 0x80 or b >= 0xC0 then break end
    cut = cut - 1
  end
  return s:sub(1, cut)
end

local function packField(kind, v)
  if kind == "n" then return tostring(floor(tonumber(v) or 0)) end
  return (tostring(v or ""):gsub("|", "/"))
end

--- One log line: `<t>|<k>|<fields...>`, `t` whole seconds. A `|` inside free text becomes `/`.
function M.Pack(t, k, ...)
  local spec = M.LOG_FIELDS[k]
  local parts = { tostring(floor(t)), k }
  for i = 1, #spec do
    local v = select(i, ...)
    if k == "q" and i == 2 then v = cutUTF8(tostring(v or ""), M.TITLE_MAX) end
    parts[#parts + 1] = packField(spec[i], v)
  end
  return table.concat(parts, "|")
end

--- The line back: t, k, then each field (numbers as numbers). nil for an unknown kind.
function M.Unpack(line)
  local raw = {}
  for part in (line .. "|"):gmatch("([^|]*)|") do raw[#raw + 1] = part end
  local spec = M.LOG_FIELDS[raw[2]]
  if not spec then return nil end
  local out = { tonumber(raw[1]) or 0, raw[2] }
  for i = 1, #spec do
    local v = raw[i + 2]
    if spec[i] == "n" then v = tonumber(v) or 0 else v = v or "" end
    out[i + 2] = v
  end
  return unpack(out, 1, #spec + 2)
end

-- Drop the oldest `n` lines in place, counted in logDropped.
local function dropOldest(s, n)
  local log, len = s.log, #s.log
  for i = 1, len - n do log[i] = log[i + n] end
  for i = len, len - n + 1, -1 do log[i] = nil end
  s.logDropped = (s.logDropped or 0) + n
end

--- The two log trims: while open, past LOG_CAP + LOG_BATCH the oldest LOG_BATCH go; `exact` (Finish)
--- trims to LOG_CAP. Totals never read the log, so a trim changes no total.
function M.TrimLog(s, exact)
  local cap, batch, len = F().LOG_CAP, F().LOG_BATCH, #s.log
  if exact then
    if len > cap then dropOldest(s, len - cap) end
  elseif len > cap + batch then
    dropOldest(s, batch)
  end
end

--- Append one line at `now` (seconds since startedAt, never negative), then the batch trim.
function M.Log(s, now, k, ...)
  s.log[#s.log + 1] = M.Pack(max(0, now - s.startedAt), k, ...)
  M.TrimLog(s)
end

--- Whether saved session `s` ended before `cutoff` and still has a log or kills for the retention to clear.
function M.DetailExpired(s, cutoff)
  if s.trimmed or (s.endedAt or s.startedAt or 0) >= cutoff then return false end
  return #(s.log or {}) > 0 or #(s.kills or {}) > 0
end

--- Clear a saved session's detail: its log and its kills go, and `trimmed` says so. Its name, times, zones,
--- items, money, currencies, costs, activity and totals stay, and nothing but the two tabs reads the detail.
function M.TrimDetail(s)
  s.log, s.logDropped = {}, 0
  s.kills, s.killsDropped = nil, nil
  s.trimmed = true
end

M.NAME_MAX = 48

--- A saved session's name from the Rename popup's text (§7.6): trimmed, a `|` made `/` (no escape
--- sequence reaches a list cell), cut to NAME_MAX bytes on a character boundary; empty answers
--- `fallback` (the session's primary zone).
function M.SessionName(text, fallback)
  local t = tostring(text or ""):gsub("|", "/"):match("^%s*(.-)%s*$")
  t = cutUTF8(t, M.NAME_MAX):match("^(.-)%s*$")
  if t == "" then return fallback or "" end
  return t
end

-- ── totals and rates (§5.3) ──────────────────────────────────────────────────────────────────

--- { money, vendor, ah, costs } in copper. AH counts the vendor price for an item with no AH price
--- (F8), never Util.RecordValue's max.
function M.Totals(s, out)
  out = out or {}
  local money, vendor, ah, costs = 0, 0, 0, 0
  for _, v in pairs(s.money) do money = money + v end
  for _, it in pairs(s.items) do
    vendor = vendor + it.qty * (it.vu or 0)
    ah = ah + it.qty * (it.au or it.vu or 0)
  end
  for _, v in pairs(s.costs) do costs = costs + v end
  out.money, out.vendor, out.ah, out.costs = money, vendor, ah, costs
  return out
end

--- The value at `measure` ("money"|"vendor"|"ah") and `basis` ("gross"|"net").
function M.Value(t, measure, basis)
  local v = t.money
  if measure ~= "money" then v = v + (t[measure] or 0) end
  if basis == "net" then v = v - t.costs end
  return v
end

--- Per hour, or nil under MIN_RATE_SEC active seconds (drawn "—").
function M.PerHour(value, activeSec)
  if not activeSec or activeSec < F().MIN_RATE_SEC then return nil end
  return value * 3600 / activeSec
end

-- ── tallies (§5.5, §5.6) ─────────────────────────────────────────────────────────────────────

local function add(t, k, n) t[k] = (t[k] or 0) + n end

-- F4: an item, money or currency gain counts from a farm source only, and OTHER only from chat.
local function countsSource(g)
  if not F().GAIN_SOURCES[g.source] then return false end
  return g.source ~= C.SourceType.OTHER or g.origin == "chat"
end

local function questReward(s, g)
  if g.source == C.SourceType.QUEST then s.activity.questRewards = s.activity.questRewards + 1 end
end

local APPLY = {}

function APPLY.ITEM(s, g, now, vu, au)
  local it = s.items[g.id]
  if not it then
    it = { link = g.link, q = g.quality, qty = 0, src = {} }
    s.items[g.id] = it
  end
  if it.vu == nil then it.vu = vu end
  if it.au == nil then it.au = au end
  it.qty = it.qty + g.qty
  add(it.src, g.source, g.qty)
  local a = s.activity
  a.items = a.items + g.qty
  if it.q then add(a.quality, it.q, g.qty) end
  questReward(s, g)
  M.Log(s, now, "i", g.id, g.qty, g.source)
  return true, it.vu == nil and g.id or nil
end

function APPLY.GOLD(s, g, now)
  add(s.money, g.source, g.qty)
  questReward(s, g)
  M.Log(s, now, "m", g.qty, g.source)
  return true
end

function APPLY.CURRENCY(s, g, now)
  local cur = s.currencies[g.id]
  if not cur then cur = { qty = 0, src = {} }; s.currencies[g.id] = cur end
  cur.qty = cur.qty + g.qty
  add(cur.src, g.source, g.qty)
  s.activity.currency = s.activity.currency + g.qty
  questReward(s, g)
  M.Log(s, now, "c", g.id, g.qty, g.source)
  return true
end

function APPLY.REPUTATION(s, g, now)
  local delta = g.dir == "OUT" and -g.qty or g.qty
  local e = s.activity.rep[g.id]
  if not e then e = { name = "", delta = 0 }; s.activity.rep[g.id] = e end
  e.delta, e.name = e.delta + delta, g.name or e.name
  M.Log(s, now, "r", g.id, delta)
  return true
end

function APPLY.XP(s, g, now)
  s.activity.xp = s.activity.xp + g.qty
  M.Log(s, now, "x", g.qty)
  return true
end

function APPLY.SKILL(s, g, now)
  local old, new = g.old or g.new, g.new
  if not new then return false end
  local e = s.activity.skill[g.id]
  if not e then e = { name = "", from = old, to = new }; s.activity.skill[g.id] = e end
  e.from, e.to, e.name = min(e.from, old), max(e.to, new), g.name or e.name
  M.Log(s, now, "s", g.id, new)
  return true
end

function APPLY.APPEARANCE(s, g, now)
  if not g.newLook then return false end
  s.activity.looks = s.activity.looks + 1
  M.Log(s, now, "a", g.itemID or 0)
  return true
end

-- The kinds that carry a thing id, and the three a session counts by source and direction (F4).
local NEEDS_ID = { ITEM = true, CURRENCY = true, REPUTATION = true, SKILL = true }
local BY_SOURCE = { ITEM = true, GOLD = true, CURRENCY = true }

-- Whether `g` is a gain this session tallies at all (before the kind's own rule).
local function admissible(g)
  local apply = APPLY[g.kind]
  if not apply or type(g.qty) ~= "number" or g.qty <= 0 then return nil end
  if NEEDS_ID[g.kind] and g.id == nil then return nil end
  if BY_SOURCE[g.kind] and (g.dir ~= "IN" or not countsSource(g)) then return nil end
  -- A look counts only where appearances are a feature (Retail): on WoW Forever the toasts send
  -- them (toastAppearances, F43) but the New appearances line stays absent and its tally 0.
  if g.kind == "APPEARANCE" and (g.dir ~= "IN" or not C.FEATURE.appearances) then return nil end
  return apply
end

--- Tally one GAIN payload (§2's fields; `g` is the feed's reused scratch, so nothing of it is kept
--- but values). `vu`/`au` are the caller's per-unit prices for an item gain (from its row), or nil.
--- Answers tallied, and the itemID still needing a price (the caller queues the price pass).
function M.ApplyGain(s, g, now, vu, au)
  local apply = admissible(g)
  if not apply then return false, nil end
  return apply(s, g, now, vu, au)
end

--- Fill an item's missing per-unit prices (the price pass, F7: the first known price stays). Answers
--- whether anything changed.
local function fill(it, key, v)
  if it[key] ~= nil or v == nil then return false end
  it[key] = v
  return true
end

function M.SetPrices(s, itemID, vu, au)
  local it = s.items[itemID]
  if not it then return false end
  local a = fill(it, "vu", vu)
  local b = fill(it, "au", au)
  return a or b
end

--- A cost row's copper `delta` under `reason` (D19); logs `o`. Answers whether it counted.
function M.ApplyCost(s, reason, copper, now)
  if type(copper) ~= "number" or copper <= 0 then return false end
  add(s.costs, reason, copper)
  M.Log(s, now, "o", reason, copper, 0, 0)
  return true
end

--- Currency spent under BUY (no copper value); logs `o`. Answers whether it counted.
function M.ApplyCurrencyCost(s, currencyID, qty, now)
  if currencyID == nil or type(qty) ~= "number" or qty <= 0 then return false end
  add(s.costCurrencies, currencyID, qty)
  M.Log(s, now, "o", C.SourceType.BUY, 0, currencyID, qty)
  return true
end

-- ── the corpse ring (§5.7) ───────────────────────────────────────────────────────────────────

--- Count corpse `guid` once: new to `set`, it is written into the ring (MOB_RING slots, the oldest
--- evicted from `set`) and `mobs` rises. Answers whether it counted.
function M.NoteMob(s, set, guid)
  if set[guid] then return false end
  local ring, size = s.mobRing, F().MOB_RING
  local pos = (s.mobPos % size) + 1
  local old = ring[pos]
  if old then set[old] = nil end
  ring[pos], s.mobPos, set[guid] = guid, s.mobPos + 1, true
  s.activity.mobs = s.activity.mobs + 1
  return true
end

--- The corpse set rebuilt from the ring (a restore after a reload).
function M.MobSet(s, out)
  out = out or {}
  for _, guid in pairs(s.mobRing or {}) do out[guid] = true end
  return out
end

-- ── best per zone and subzone (§5.9, #51 F80) ─────────────────────────────────────────────────────────────────────

local function rateOf(s, measure, basis)
  if (s.activeSec or 0) < F().MIN_RATE_SEC then return nil end
  return M.PerHour(M.Value(s.totals or M.Totals(s), measure, basis or "gross"), s.activeSec)
end

-- Whether `s` beats the zone's best so far: a higher rate, a tie to the earlier session.
local function beats(s, rate, best)
  if not best then return true end
  if rate ~= best.rate then return rate > best.rate end
  return s.startedAt < best.s.startedAt
end

--- The ids of each place's best session (zone and subzone, M.Place, #51 F80: a session with no
--- subzone is its zone's own place) at `measure` (per hour on `basis`, gross when nil, eligible from
--- MIN_RATE_SEC active seconds; a tie to the earlier session), as a set.
function M.BestPerZone(sessions, measure, basis)
  local best = {}
  for _, s in ipairs(sessions) do
    local rate, place = rateOf(s, measure, basis), s.primaryZone and M.Place(s)
    if rate and place and beats(s, rate, best[place]) then best[place] = { s = s, rate = rate } end
  end
  local ids = {}
  for _, b in pairs(best) do ids[b.s.id] = true end
  return ids
end

--- The single best session of `sessions` (#53, the sessions list's blue star and the Farm Insights
--- best tile): its position in the array and its rate, at `measure` per hour on `basis` (gross when
--- nil), by BestPerZone's rule (eligible from MIN_RATE_SEC active seconds, a tie to the earlier
--- session). The position, not the id, since a list of every character repeats ids. nil when no
--- session has a rate. A session's zone plays no part, so the overall best is always its place's best
--- too, where it has a place.
function M.BestOverall(sessions, measure, basis)
  local at, top = nil, nil
  for i, s in ipairs(sessions) do
    local rate = rateOf(s, measure, basis)
    if rate and beats(s, rate, top) then at, top = i, { s = s, rate = rate } end
  end
  return at, top and top.rate
end

-- ── the instance offer (D37) ─────────────────────────────────────────────────────────────────

--- The instance kinds the offer asks in, each to the `settings.farm.offer` switch that governs it
--- (IsInInstance's second answer: an arena shares the battlegrounds' switch). "none" is not here.
M.OFFER_KINDS = { party = "party", raid = "raid", scenario = "scenario", pvp = "pvp", arena = "pvp" }

--- What the instance offer asks on a settled zone (D37): "start" with no session open, "replace" with
--- one open (running or paused), or nil to stay quiet. `id`/`kind` are the instance the player is in
--- (nil outside one); `current` the instance already handled this client session; `answered` the one
--- last answered for (persisted, so a reload or a reset run of it stays quiet); `opts` the
--- `settings.farm.offer` table.
function M.OfferKind(id, kind, open, current, answered, opts)
  if id == nil or type(opts) ~= "table" or not opts.enabled then return nil end
  local switch = M.OFFER_KINDS[kind]
  if not switch or not opts[switch] then return nil end
  if id == current or id == answered then return nil end
  return open and "replace" or "start"
end

-- ── activity lines (§6, D22) ─────────────────────────────────────────────────────────────────

--- The fourteen lines in display order: the `settings.farm.activity` key and the panel's label.
--- `signed` lines read "+1,240" (a sum that can fall); the rest are plain counts. `looks` is Retail's
--- only (C.FEATURE.appearances): on WoW Forever the line is never drawn and its tally stays 0.
M.ACTIVITY = {
  { key = "mobs", label = "Mobs looted" },
  { key = "items", label = "Items looted" },
  { key = "nodes", label = "Nodes gathered" },
  { key = "fish", label = "Fish caught" },
  { key = "quests", label = "Quests turned in" },
  { key = "questRewards", label = "Quest rewards" },
  { key = "containers", label = "Containers opened" },
  { key = "quality", label = "Epic+ drops" },
  { key = "rep", label = "Reputation", signed = true },
  { key = "xp", label = "Experience", signed = true },
  { key = "skill", label = "Skill-ups" },
  { key = "looks", label = "New appearances", feature = "appearances" },
  { key = "currency", label = "Currencies gained" },
  { key = "deaths", label = "Deaths" },
}

local ACTIVITY_SUM = {
  -- "Epic+ drops": every item of quality EPIC_FLOOR or better.
  quality = function(q)
    local n = 0
    for quality, count in pairs(q or {}) do
      if quality >= F().EPIC_FLOOR then n = n + count end
    end
    return n
  end,
  rep = function(rep)
    local n = 0
    for _, e in pairs(rep or {}) do n = n + (e.delta or 0) end
    return n
  end,
  skill = function(skill)
    local n = 0
    for _, e in pairs(skill or {}) do n = n + max(0, (e.to or 0) - (e.from or 0)) end
    return n
  end,
}

--- One activity line's number from a session's `activity` table.
function M.ActivityValue(a, key)
  local sum = ACTIVITY_SUM[key]
  if sum then return sum(a[key]) end
  return a[key] or 0
end

--- The lines to draw for `a`, in order, into `out` (cleared): every line `enabled[key]` turns on and
--- the client has, without the ones reading 0 when `hideZero`. Each entry is { key, label, value,
--- text }. A nil `enabled` draws none.
local function lineOn(line, enabled)
  if not (enabled and enabled[line.key]) then return false end
  return not line.feature or C.FEATURE[line.feature] == true
end

function M.ActivityLines(a, enabled, hideZero, out)
  out = out or {}
  for i = #out, 1, -1 do out[i] = nil end
  for _, line in ipairs(M.ACTIVITY) do
    local on = lineOn(line, enabled)
    local v = on and M.ActivityValue(a, line.key) or 0
    if on and not (hideZero and v == 0) then
      out[#out + 1] = { key = line.key, label = line.label, value = v,
        text = line.signed and M.Signed(v) or M.Grouped(v) }
    end
  end
  return out
end

-- ── display formatters ───────────────────────────────────────────────────────────────────────

--- Seconds as "hh:mm:ss".
function M.Clock(sec)
  sec = max(0, floor(sec or 0))
  return ("%02d:%02d:%02d"):format(floor(sec / 3600), floor(sec % 3600 / 60), sec % 60)
end

--- Seconds as "h:mm" (the sessions list's Active column).
function M.Short(sec)
  sec = max(0, floor(sec or 0))
  return ("%d:%02d"):format(floor(sec / 3600), floor(sec % 3600 / 60))
end

--- A whole number with thousands grouped by commas ("1,240").
function M.Grouped(n)
  local v = floor((n or 0) + 0.5)
  local digits = tostring(v < 0 and -v or v):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
  return (v < 0 and "-" or "") .. digits
end

--- A signed count: "+1,240", "-30", "0".
function M.Signed(n)
  local v = floor((n or 0) + 0.5)
  return (v > 0 and "+" or "") .. M.Grouped(v)
end

-- ── coin icons (F7) ──────────────────────────────────────────────────────────────────────────

--- Copper with the client's coin icons, "763<g> 45<s>" (the non-zero parts; 0 copper for none),
--- signed when negative, for every farm window and the farm chat lines.
function M.Coins(copper) return NS.Compat.CoinMarkup(copper) end

--- The ranked lists' and the sessions lists' totals: the full Coins form, gold, silver and copper
--- (#46 F64 retired the whole-gold form).
function M.GoldCoins(copper) return NS.Compat.CoinMarkup(copper) end

--- A copper-per-hour rate in the full Coins form; nil is "—".
function M.RateCoins(copperPerHour)
  if not copperPerHour then return "\226\128\148" end
  return NS.Compat.CoinMarkup(copperPerHour)
end

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

--- An epoch as "27 Nov" (the sessions list's Date column), in the client's local time.
function M.DayLabel(epoch)
  local d = date("*t", epoch)
  return ("%d %s"):format(d.day, MONTHS[d.month])
end

--- The same with its year ("27 Nov 2026"), or in the player's Date format once they pick another.
function M.FullDay(epoch)
  return NS.Util.FormatDateOr(epoch, M.DayLabel(epoch) .. " " .. date("%Y", epoch))
end
