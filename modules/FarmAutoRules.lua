local _, NS = ...
NS.FarmAutoRules = NS.FarmAutoRules or {}
local R = NS.FarmAutoRules
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above
local C = NS.Constants
local L = NS.L

-- modules/FarmAutoRules.lua — the rules of farm sessions that start and end by themselves (LH#61; the
-- 2026-12-28 issue batch's spec §8). PURE: no client read, no settings, no store, no frame and no bus;
-- every input is an argument, so tests/test_farm_auto_rules.lua drives each rule with plain tables.
--
--   R.KindOf / AddLoot / StartFrom   which gains are loots, and when enough of them start a session
--   R.IdleEnd / Keeps                when an automatic session ends, and whether it is saved
--   R.Splits / CountAway / ClearAway when it gives way to a new one in another zone
--   R.InstanceAction / PlaceKey      what entering an instance does; the place a Stop stays quiet in
--   R.IsAuto                         the test every rule above asks first
--   R.StartedText / EndedText / TipRows   how a session started and why it ended, in words
--
-- "Automatic" is `s.auto` without `s.owned`: a session the player paused or resumed by hand keeps its
-- `auto` mark and gets `owned`, and from then on no rule here ends, splits, drops or replaces it, as
-- none ever does to one the player started.

local min = math.min

-- The gain sources that count toward a start, and the setting each is ticked by. A Mythic+ chest is a
-- kill (it has no switch of its own); a container, a quest, a vendor, the mail or a roll is no loot here.
local KINDS = {
  [C.SourceType.KILL] = "kills", [C.SourceType.MPLUS] = "kills",
  [C.SourceType.GATHERING] = "gathering", [C.SourceType.FISHING] = "fishing",
}

--- The `settings.farm.auto` kind a gain's source counts under: "kills", "gathering", "fishing" or nil.
function R.KindOf(source)
  if source == nil then return nil end
  return KINDS[source]
end

--- Whether `s` is automatic and still the rules' to end.
function R.IsAuto(s)
  return s.auto ~= nil and not s.owned
end

-- ── the start ────────────────────────────────────────────────────────────────────────────────

--- Note one gain in `loots` ({ t, from, zone, subzone }, oldest first): every gain of one second is one
--- loot. `at` is the gain's second and `from` when its loot window opened (`at` with none); a second's
--- gains keep the earliest. Entries more than `within` minutes before `at` go, and all of them when `at` is
--- before the last (the clock was set back). Answers `loots`.
function R.AddLoot(loots, at, from, zone, subzone, within)
  local last = loots[#loots]
  if last and at < last.t then
    for i = #loots, 1, -1 do loots[i] = nil end
    last = nil
  end
  if last and last.t == at then
    last.from = min(last.from, from)
  else
    loots[#loots + 1] = { t = at, from = from, zone = zone, subzone = subzone }
  end
  while loots[1] and at - loots[1].t > within * 60 do table.remove(loots, 1) end
  return loots
end

local function named(zone) return zone ~= nil and zone ~= "" end

-- The zone most of `loots` from the `first` on were in, the latest of equals; nil with none read.
local function homeZone(loots, first)
  local n, home = {}, nil
  for i = first, #loots do
    local zone = loots[i].zone
    if named(zone) then
      n[zone] = (n[zone] or 0) + 1
      if home == nil or n[zone] >= n[home] then home = zone end
    end
  end
  return home
end

--- Whether `loots` start a session: at least `need` of them within `within` minutes of the newest.
--- Answers { from, zone, subzone, n, sec, home } (dated from the first of them and in its place, `n` loots
--- over `sec` seconds, most of them in the zone `home`), else nil. Their zones need not be the same: along a
--- border a start takes no longer than elsewhere.
function R.StartFrom(loots, need, within)
  local newest = loots[#loots]
  if not newest then return nil end
  local i = 1
  while newest.t - loots[i].t > within * 60 do i = i + 1 end
  local n, first = #loots - i + 1, loots[i]
  if n < need then return nil end
  return { from = first.from, zone = first.zone, subzone = first.subzone, n = n, sec = newest.t - first.t,
           home = homeZone(loots, i) }
end

-- ── the end ──────────────────────────────────────────────────────────────────────────────────

--- Whether an automatic session idle at `now` ends, with `minutes` (0 = never): the time to end it at
--- (its last activity), else nil.
function R.IdleEnd(s, now, minutes)
  if not R.IsAuto(s) or not minutes or minutes <= 0 then return nil end
  local last = FarmModel.LastActivity(s)
  if now - last < minutes * 60 then return nil end
  return last
end

--- Whether a session finished for `reason` is saved, read after its last Bank. Only an open-world
--- automatic one under `shortestMin` active minutes (0 = keep all) is not; a finish by hand keeps it.
function R.Keeps(s, reason, shortestMin)
  if not R.IsAuto(s) or s.auto ~= "loot" or reason == "manual" then return true end
  return s.activeSec >= (shortestMin or 0) * 60
end

--- Whether a loot in `zone` counts toward a new session there (R.CountAway): an open-world automatic
--- session, a zone other than its own (`lootZone`), outside an instance, with the setting `on`. An
--- unread zone on either side (a loading screen) counts toward nothing.
function R.Splits(s, zone, inInstance, on)
  if not on or inInstance or not R.IsAuto(s) or s.auto ~= "loot" then return false end
  return named(zone) and named(s.lootZone) and zone ~= s.lootZone
end

--- Count a loot at `at` in another zone (R.Splits), and answer whether it is the C.FARM.SPLIT_LOOTS'th in a
--- row there: the one that starts a new session. `window`: a loot window or a catch; the lines that follow
--- it inside C.FARM.AUTO_LEAD are the same loot. One second is one loot, as for a start. A loot in yet
--- another zone, or a clock set back, counts from one again.
function R.CountAway(s, zone, at, window)
  if s.awayZone ~= zone or at < s.awayAt then
    s.awayZone, s.awayN, s.awayAt, s.awayWindow = zone, 0, nil, nil
  end
  local same = at == s.awayAt or (not window and s.awayWindow ~= nil and at - s.awayWindow <= C.FARM.AUTO_LEAD)
  if not same then s.awayN, s.awayAt = s.awayN + 1, at end
  if window then s.awayWindow = at end
  return s.awayN >= C.FARM.SPLIT_LOOTS
end

--- Back in its own zone: the count toward a new session starts over.
function R.ClearAway(s)
  s.awayZone, s.awayN, s.awayAt, s.awayWindow = nil, nil, nil, nil
end

-- ── places ───────────────────────────────────────────────────────────────────────────────────

--- The key of the place the player is in: the instance's, else the zone's, else nil (not read).
function R.PlaceKey(instanceID, zone)
  if instanceID ~= nil then return "i:" .. tostring(instanceID) end
  if named(zone) then return "z:" .. zone end
  return nil
end

--- What a settled read inside instance `id` of `kind` does with the session `open` (or nil): "start",
--- "replace" (an automatic session ends first), or nil for nothing. nil covers the instance the session
--- already belongs to, and a session of the player's own: the instance offer asks about that one.
--- `opts` is { enabled, instances, party, raid, scenario, pvp }, the kinds named as the offer names them.
function R.InstanceAction(id, kind, open, opts)
  if id == nil or not opts.enabled or not opts.instances then return nil end
  local switch = FarmModel.OFFER_KINDS[kind]
  if not switch or not opts[switch] then return nil end
  if not open then return "start" end
  if open.instanceID == id or not R.IsAuto(open) then return nil end
  return "replace"
end

-- ── the words ────────────────────────────────────────────────────────────────────────────────

local function count(n, one, many) return (n == 1 and L[one] or L[many]):format(n) end

-- "2 min", or "40 sec" under one.
local function length(sec)
  if sec < 60 then return L["%d sec"]:format(sec) end
  return L["%d min"]:format(math.floor(sec / 60))
end

local function startWords(s)
  if s.auto == "instance" then return L["on entering"] end
  if s.autoFrom == "zone" then return L["%d loots in a new zone"]:format(C.FARM.SPLIT_LOOTS) end
  local n = s.autoN or 1
  local loots = count(n, "%d loot", "%d loots")
  if n < 2 then return loots end
  return L["%s in %s"]:format(loots, length(s.autoSec or 0))
end

--- How the automatic session `s` started: "Automatically, 3 loots in 2 min". nil for the player's own; one
--- the player took over still answers, as its mark stays.
function R.StartedText(s)
  if s.auto == nil then return nil end
  return L["Automatically, %s"]:format(startWords(s))
end

local ENDED = {
  left = "You left the instance", zone = "You looted in a new zone", instance = "You entered an instance",
  manual = "By you", logout = "You logged out", stale = "Left open, closed later",
}

--- Why the automatic session `s` ended: "15 idle minutes". nil for the player's own and while it is open.
function R.EndedText(s)
  if s.auto == nil then return nil end
  if s.endReason == "idle" then return count(s.endMin or 0, "%d idle minute", "%d idle minutes") end
  return ENDED[s.endReason] and L[ENDED[s.endReason]] or nil
end

--- Both texts as tooltip rows ({ label, text }), the start alone while `s` is open; nil for the player's own.
function R.TipRows(s)
  local started, ended = R.StartedText(s), R.EndedText(s)
  if not started then return nil end
  return { { label = L["Started"], text = started }, ended and { label = L["Ended"], text = ended } or nil }
end
