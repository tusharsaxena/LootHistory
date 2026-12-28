local _, NS = ...
-- luacheck: ignore 212/self
NS.FarmAuto = NS.FarmAuto or {}
local FA = NS.FarmAuto
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above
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
--   instances      FA:OnSettled, on modules/FarmOffer.lua's settled zone read: entering a ticked kind
--                  starts a session at once (an automatic one ends first), leaving pauses it, and going
--                  back within C.FARM.LEAVE_GRACE runs it on.
--   the end        modules/Farm.lua's: End after idle on its ticker, New session in each zone before a third loot
--                  counts, Shortest automatic session kept at every finish.
--   quiet          Stop and a finish by hand keep this place (FarmAutoRules.PlaceKey) from starting one
--                  until a settled read finds the player elsewhere, or a start by hand.
--   where not      a rest area and any instance empty the buffer. With New session in each zone on, a loot in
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

-- ── quiet ────────────────────────────────────────────────────────────────────────────────────

-- The key of where the player is (FarmAutoRules.PlaceKey), or nil when it is not read yet.
local function placeKey()
  return R.PlaceKey((NS.Compat.CurrentInstance()), (NS.Compat.Zone()))
end

--- The place this character's automatic sessions stay quiet in after a Stop or a finish by hand, or nil.
--- Kept in the saved store, never in a simulation's, whose automatic steps ask nothing of it. A read: it
--- creates no entry.
function FA:Quiet()
  if self.simOpts then return nil end
  local mine = NS.Farm:LiveStore()[NS.Util.PlayerKey()]
  return mine and mine.autoQuiet or nil
end

--- `on`: stay quiet here (only with automatic sessions on, and never for a simulation's session); not
--- `on`: no longer.
function FA:SetQuiet(on)
  local F = NS.Farm
  if NS.SimStores and NS.SimStores.farm then return end
  if on then
    local s = F:Active()
    if opts().enabled then F:Mine(F:LiveStore()).autoQuiet = placeKey() or R.PlaceKey(nil, s and s.zone) end
  elseif self:Quiet() then
    F:Mine(F:LiveStore()).autoQuiet = nil
  end
end

local function quietHere(self)
  local quiet = self:Quiet()
  return quiet ~= nil and quiet == placeKey()
end

--- Stop, on the notice: the open automatic session is thrown away and nothing starts here until the
--- player goes to another zone or instance. A session of the player's own is left alone.
function FA:Stop()
  local s = NS.Farm:Active()
  if not (s and R.IsAuto(s)) then return end
  self:SetQuiet(true)
  NS.Farm:Discard()
  NS.Print("farm session discarded. Automatic start is quiet until you change zone.")
end

--- Whether what happens here may start a session: not in a rest area, not in an instance, not where a
--- Stop or a finish by hand asked for quiet. A no also empties the buffer.
function FA:Listening()
  local Compat = NS.Compat
  if not Compat.IsResting() and not Compat.InInstance() and not quietHere(self) then return true end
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

-- A clock set back starts everything over: what is held would be in the future.
local function hold(event, now, zone, subzone)
  local last = events[#events]
  if last and now < last.t then FA:Clear() end
  event.t, event.zone, event.subzone = now, zone, subzone
  events[#events + 1] = event
  prune(now)
end

--- Hold one activity event read by modules/Farm.lua (a loot window, a windowless catch, an opened
--- container, a turned-in quest), as of `now` (this second when nil); a nil `event` is none.
function FA:Note(event, now)
  if not event then return end
  local zone, subzone = NS.Compat.Zone()
  hold(event, now or time(), zone, subzone)
end

-- What a loot gives: experience, reputation, a skill-up or a look can follow a kill nobody looted.
local LOOT_KINDS = { ITEM = true, GOLD = true, CURRENCY = true }

--- Whether loots from `source` count, by the kind's own switch.
function FA.Ticked(source)
  local kind = R.KindOf(source)
  return kind ~= nil and opts()[kind] == true
end

--- Whether the gain `g` is a loot of a ticked kind.
function FA.IsLoot(g)
  return g.dir == "IN" and LOOT_KINDS[g.kind] == true and FA.Ticked(g.source)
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
  -- The full buffer let the first loot's gains go: the session is dated from the oldest one it does have.
  local first = held[1]
  if first and first.t > st.from then
    debug("auto start: over %d events held, dated %d s later", C.FARM.AUTO_EVENTS, first.t - st.from)
    st.from, st.zone, st.subzone = first.t, first.zone, first.subzone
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
  local loot = FA.IsLoot(g)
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

-- ── the simulator (LH-27) ────────────────────────────────────────────────────────────────────

--- `on`, from the simulator's automatic steps alone (modules/SimScenario.lua): automatic sessions run in
--- the simulated store on the shipped choices, switched on and with none too short to keep, whatever the
--- player's are (`simOpts`, which Farm.AutoOpts answers from). Nothing is registered: the steps feed the
--- watcher themselves. Off, at the simulation's stop: that is over, and a session still open takes its
--- notice with it.
function FA:SimMode(on)
  if on then
    local o = {}
    for k, v in pairs(NS.defaults.profile.settings.farm.auto) do o[k] = v end
    o.enabled, o.shortest = true, 0
    self.simOpts = o
  elseif self.simOpts then
    local s = NS.Farm:Active()
    if s then NS.FarmAutoNotice:Remove(s) end
    self.simOpts = nil
  end
  self:Clear()
end

-- ── instances ────────────────────────────────────────────────────────────────────────────────

-- The rules' own choices and the instance kinds, which the offer keeps (settings.farm.offer).
local function instanceOpts()
  local o, kinds = opts(), NS.db.profile.settings.farm.offer
  return { enabled = o.enabled, instances = o.instances, party = kinds.party, raid = kinds.raid,
           scenario = kinds.scenario, pvp = kinds.pvp }
end

-- An open automatic session that belongs to an instance, at a settled read in `id` (nil outside): back in,
-- it runs on; out, it waits paused; straight into another, it gives way as any automatic one does when
-- `replaced`, else it is over, as a wait is. With `next` another starts here at once, and its start is all
-- that is told. Answers whether it goes on in here.
local function settleOwn(s, id, now, replaced, next)
  local F = NS.Farm
  if id == s.instanceID then return F:ReturnTo(now, next) end
  local waits = s.pauseReason == "left"
  if not waits and not replaced then F:LeaveInstance(now) end
  if id ~= nil and (waits or not replaced) then F:FinishLeft(next) end
  return false
end

local function enter(self, action, id, name, kind, now)
  local F = NS.Farm
  local s = F:Active()
  if action == "replace" then F:Finish("instance", FarmModel.LastActivity(s)) end
  local zone, subzone = NS.Compat.Zone()
  local info = { kind = "instance", at = now, zone = zone, subzone = subzone, instanceID = id, name = name,
                 instanceKind = kind }
  s = F:StartAuto(info)
  if s then self:Announce("start", s, info) end
end

--- A settled read of where the player is (modules/FarmOffer.lua, C.FARM.OFFER_DELAY after a zone event):
--- instance `id`, its `name` and `kind`, all nil outside one. Answers whether an automatic session has
--- this instance, so the offer must not ask about it.
function FA:OnSettled(id, name, kind)
  local F, now, o = NS.Farm, time(), instanceOpts()
  local s = F:Active()
  local replaced = R.InstanceAction(id, kind, s, o) == "replace"
  local next = R.InstanceAction(id, kind, nil, o) ~= nil and not quietHere(self)
  if s and s.instanceID and R.IsAuto(s) and settleOwn(s, id, now, replaced, next) then return true end
  local quiet, at = self:Quiet(), placeKey()
  if quiet and quiet == at then return false end
  if quiet and at then self:SetQuiet(false) end   -- the player is somewhere else now
  local action = R.InstanceAction(id, kind, F:Active(), o)
  if not action then return false end
  enter(self, action, id, name, kind, now)
  return true
end

-- ── what the player is told ──────────────────────────────────────────────────────────────────

--- Tell the player about an automatic session's edge: `what` is "start", "split" or "end", `info` what
--- Farm:StartAuto took. One chat line, when Say it in chat is on; for a start also the notice, whose shell
--- plays the sound, or the sound alone with Show a notice off (modules/FarmAutoNotice.lua).
function FA:Announce(what, s, info)
  local FN, o = NS.FarmAutoNotice, opts()
  if o.chat then FN:Say(what, s, info) end
  if what ~= "start" then return end
  if o.notice then FN:Show(s, info) elseif o.sound then NS.Compat.PlayAlert() end
end

--- What is held right now: events, loots (a test seam).
function FA:Held() return events, loots end
