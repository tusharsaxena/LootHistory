local _, NS = ...
-- luacheck: ignore 212/self
NS.FarmAuto = NS.FarmAuto or {}
local FA = NS.FarmAuto
local R = NS.FarmAutoRules      -- load-time upvalue: modules/FarmAutoRules.lua loads above
local Perf = NS.Perf            -- load-time upvalue (performance-§2); core/PerfSetup.lua loads above
local C = NS.Constants

-- modules/FarmAuto.lua — the watcher of farm sessions that start by themselves (LH#61; the 2026-12-28
-- issue batch's spec §8). modules/FarmAutoRules.lua holds the rules and modules/Farm.lua the session;
-- this file holds what happened before a session, and starts one when the rules say so:
--
--   registration   FA:Sync, from Farm:Reconcile alone: its GAIN receiver is up only while Farm._watch
--                  (no session open, the addon up, Start farm sessions automatically on, no simulation).
--                  Off, there is no receiver, no buffer and no timer.
--   the buffer     every gain, loot window, windowless catch, opened container and turned-in quest
--                  (Farm hands the last four over through FA:Note), each with its second and its place,
--                  from the first loot still in the window on, C.FARM.AUTO_EVENTS at most. A gain is a
--                  shallow copy: the feed's payload is one reused table.
--   the start      the loot that completes a start dates the session from the first loot's window, and
--                  Farm:Replay gives it everything held since. Farm's own GAIN receiver does not see that
--                  gain again: the bus queues a receiver added during a send.
--   where not      a rest area and any instance empty the buffer (entering an instance has its own rule,
--                  modules/FarmOffer.lua's settled read). With New session in each zone on, a loot in
--                  another zone than the last starts the count over.
--
-- FA:Announce is the one seam for what the player is told.

local events, loots = {}, {}   -- both oldest first

local function opts() return NS.Farm.AutoOpts() end

local function debug(fmt, ...)
  if NS.State.debug and NS.Debug then NS.Debug("Farm", fmt, ...) end
end

local function named(zone) return zone ~= nil and zone ~= "" end

--- Forget everything held.
function FA:Clear()
  if events[1] then events = {} end
  if loots[1] then loots = {} end
end

--- Whether what happens here may start a session: not in a rest area, not in an instance. A no also
--- empties the buffer.
function FA:Listening()
  local Compat = NS.Compat
  if not Compat.IsResting() and not Compat.InInstance() then return true end
  self:Clear()
  return false
end

-- Drop the first `n` events in place.
local function dropFirst(n)
  if n <= 0 then return end
  local len = #events
  for i = 1, len do events[i] = events[i + n] end
end

-- The loots past the window go, then the events before the first loot left (with none, those older than
-- a loot window's lead), then the oldest over the cap.
local function prune(now)
  local span = opts().within * 60
  while loots[1] and now - loots[1].t > span do table.remove(loots, 1) end
  local cut = loots[1] and loots[1].from or now - C.FARM.AUTO_LEAD
  local n = 0
  while events[n + 1] and events[n + 1].t < cut do n = n + 1 end
  dropFirst(math.max(n, #events - C.FARM.AUTO_EVENTS))
end

local function hold(event, now, zone, subzone)
  event.t, event.zone, event.subzone = now, zone, subzone
  events[#events + 1] = event
  prune(now)
end

--- Hold one activity event read by modules/Farm.lua (a loot window, a windowless catch, an opened
--- container, a turned-in quest); nil is none.
function FA:Note(event)
  if not event then return end
  local zone, subzone = NS.Compat.Zone()
  hold(event, time(), zone, subzone)
end

-- What a loot gives: experience, reputation, a skill-up or a look can follow a kill nobody looted.
local LOOT_KINDS = { ITEM = true, GOLD = true, CURRENCY = true }

local function isLoot(g)
  if g.dir ~= "IN" or not LOOT_KINDS[g.kind] then return false end
  local kind = R.KindOf(g.source)
  return kind ~= nil and opts()[kind] == true
end

-- When this loot's window opened: the first one of its source inside the lead that no earlier loot had,
-- else now (an autolooted or windowless loot).
local function openedAt(source, now)
  local last = loots[#loots]
  local after = math.max(now - C.FARM.AUTO_LEAD, last and last.t + 1 or 0)
  for _, e in ipairs(events) do
    if e.k == "window" and e.source == source and e.t >= after then return e.t end
  end
  return now
end

-- New session in each zone: a loot in another zone than the last drops what was held elsewhere.
local function startOver(zone)
  local last = loots[#loots]
  if not (opts().split and last and named(zone) and named(last.zone) and last.zone ~= zone) then return end
  loots = {}
  local here = {}
  for _, e in ipairs(events) do
    if e.zone == zone then here[#here + 1] = e end
  end
  events = here
end

local function start(self, st, zone)
  local held = {}
  for _, e in ipairs(events) do
    if e.t >= st.from then held[#held + 1] = e end
  end
  local info = { kind = "loot", at = st.from, zone = st.zone, subzone = st.subzone, n = st.n, sec = st.sec }
  local s = NS.Farm:StartAuto(info)
  self:Clear()
  if not s then return end
  NS.Farm:Replay(s, held)
  if named(zone) then s.lootZone = zone end
  debug("auto start #%s: %d loots in %d s, %d events replayed", tostring(s.id), st.n, st.sec, #held)
  self:Announce("start", s, info)
end

local function copyGain(g)
  local out, fields = {}, NS.GainFeed.FIELDS
  for i = 1, #fields do
    local k = fields[i]
    out[k] = g[k]
  end
  return out
end

--- One GAIN payload while watching: held, and a session started when it completes one. `g` is the
--- feed's reused scratch.
function FA:Feed(g, now)
  if not self:Listening() then return end
  local zone, subzone = NS.Compat.Zone()
  local loot = isLoot(g)
  if loot then startOver(zone) end
  hold({ k = "gain", g = copyGain(g) }, now, zone, subzone)
  if not loot then return end
  local o = opts()
  R.AddLoot(loots, now, openedAt(g.source, now), zone, subzone, o.within)
  prune(now)
  local st = R.StartFrom(loots, o.loots, o.within)
  if st then start(self, st, zone) end
end

-- GAIN is sent only from inside GainFeed:Send's gainSend bracket, as modules/Farm.lua's own receiver is.
local function onGain(_, g)
  local t0 = Perf.on and debugprofilestop()
  FA:Feed(g, time())
  if t0 then Perf.Note("farmAuto", debugprofilestop() - t0, "gainSend") end
end

--- Bring the receiver in line with Farm._watch; while it is down nothing is held.
function FA:Sync()
  local want = NS.Farm._watch == true
  if want and not self._on then
    self.__ev = self.__ev or NS.NewBusTarget()
    if not self.__ev then return end
    self.__ev:RegisterMessage(NS.MSG.GAIN, onGain)
    self._on = true
  elseif not want and self._on then
    self.__ev:UnregisterAllMessages()
    self._on = nil
  end
  if not want then self:Clear() end
end

-- ── what the player is told ──────────────────────────────────────────────────────────────────

local SAY = {
  start = function(s)
    if named(s.zone) then return NS.Format("farm session started in %s.", s.zone) end
    NS.Format("farm session started.")
  end,
}

--- Tell the player about an automatic session's edge: `what` is "start", "split" or "end", `info` what
--- Farm:StartAuto took. One chat line, when Say it in chat is on.
function FA:Announce(what, s, info) -- luacheck: ignore 212/info
  if opts().chat and SAY[what] then SAY[what](s) end
end

--- What is held right now: events, loots (a test seam).
function FA:Held() return events, loots end
