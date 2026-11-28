local _, NS = ...
-- luacheck: ignore 212/self
NS.FarmOffer = NS.FarmOffer or {}
local FO = NS.FarmOffer
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above
local C = NS.Constants
local L = NS.L

-- modules/FarmOffer.lua — the farm session offer (D37, farm spec docs/superpowers/specs/
-- 2026-11-27-39-farm-mode-design.md §5.10). Entering instanced content (a dungeon, a raid, a delve or
-- another scenario, a battleground or an arena) asks whether to start a farm session; it never starts
-- one by itself. With a session already open (running or paused) it asks whether to end it and start
-- a new one. The decision is pure (FarmModel.OfferKind); this file owns when it is asked, the popup,
-- and the two answers:
--
--   registration   `FO.__ev` holds PLAYER_ENTERING_WORLD and ZONE_CHANGED_NEW_AREA while the addon
--                  stands up AND Offer a farm session in instances is on: unticked, it is a real
--                  unregister, never a draw gate. `FO._settings` hears SETTINGS_CHANGED (`farm`,
--                  `profile`) for as long as the addon is up, to hear the switch come back.
--   timing         every zone event (re)arms one NS.After of C.FARM.OFFER_DELAY seconds, so the read
--                  lands once the client has settled on where the player is; the stand-up arms one
--                  too, so a login, a reload or an enable inside an instance counts.
--   no nagging     `FO._current` is the instance already handled this client session (a zone change
--                  inside it stays quiet); `offerAnswered` in this character's farm entry (the LIVE
--                  store, never a simulation's) is the one last answered for, so a wipe run-back, a
--                  reload or a reset run of it stays quiet until a different instance is entered:
--                  a settled read inside any other instance drops it, answered there or not.
--   the answers    Start session / End and start new run the panel's own entry points
--                  (Farm:FinishVerb, then Farm:Start); Not now / Keep current (and Escape) only record
--                  the instance. Leaving the instance before answering hides the popup unanswered,
--                  and so does a session started or finished another way (FARM_CHANGED `start` /
--                  `finish`, heard on `FO._settings`), so no button is left that would do nothing
--                  or something the player no longer wants.
--
-- Nothing here is a capture row: the simulator's real-event filter never sees these events, and a
-- simulation suppresses the offer (it stops itself on entering an instance anyway, modules/Sim.lua).

FO.POPUP = "KA0S_LOOTHISTORY_FARM_OFFER"
FO.EVENTS = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }

-- The popup's two shapes (D37). %s = the instance's name.
FO.SHAPES = {
  start = { text = "You entered %s. Start a farm session?", accept = "Start session", cancel = "Not now" },
  replace = { text = "You entered %s. End the current farm session and start a new one?",
              accept = "End and start new", cancel = "Keep current" },
}

local function debug(fmt, ...)
  if NS.State.debug and NS.Debug then NS.Debug("Farm", fmt, ...) end
end

local function offerOpts()
  local p = NS.db and NS.db.profile
  local f = p and p.settings and p.settings.farm
  return f and f.offer
end

local function on()
  local o = offerOpts()
  return o ~= nil and o.enabled == true
end

-- ── the answered instance (persisted) ────────────────────────────────────────────────────────

--- The instance id this character last answered the offer for, or nil. A read: creates no entry.
function FO:Answered()
  local mine = NS.Farm:LiveStore()[NS.Util.PlayerKey()]
  return mine and mine.offerAnswered or nil
end

--- Record `id` as answered, in the live store (never a simulation's session store).
function FO:Record(id)
  if id == nil then return end
  local F = NS.Farm
  F:Mine(F:LiveStore()).offerAnswered = id
end

--- Drop the persisted answer (the player is in a different instance now). Creates no entry.
function FO:Forget()
  local mine = NS.Farm:LiveStore()[NS.Util.PlayerKey()]
  if mine then mine.offerAnswered = nil end
end

--- Any session start inside an instance (the popup's, the panel's, the verb's, the binding's) marks
--- that instance answered, so a reload inside it does not ask to replace the session just started.
function FO:NoteStart()
  if NS.SimStores and NS.SimStores.farm then return end
  local id = NS.Compat.CurrentInstance()
  if id == nil then return end
  self._current = id
  self:Record(id)
  if self._shown and self._shown.id == id then self:Hide() end
end

-- ── the popup ────────────────────────────────────────────────────────────────────────────────

local function hidePopup(self)
  if self._shown and type(StaticPopup_Hide) == "function" then StaticPopup_Hide(FO.POPUP) end
  self._shown = nil
end

--- Hide a shown offer, unanswered (the player left the instance, the switch went off, a stand-down).
function FO:Hide()
  if self._shown then debug("offer hidden unanswered (instance %s)", tostring(self._shown.id)) end
  hidePopup(self)
end

--- The popup's answers. `accepted`: Start session / End and start new. Either answer records the
--- instance; an accept then runs the panel's own entry points.
function FO:Answer(data, accepted)
  self._shown = nil
  if type(data) ~= "table" then return end
  self:Record(data.id)
  debug("offer %s (instance %s): %s", data.what, tostring(data.id), accepted and "accepted" or "declined")
  if not accepted then return end
  local F = NS.Farm
  if data.what == "replace" and F:Active() then F:FinishVerb() end
  if not F:Active() then F:Start() end
end

--- Show the popup; true when the client drew it. StaticPopup_Show answers nil without drawing during
--- a cinematic, with every popup slot taken, or with the dialog missing: then nothing is marked shown,
--- and the caller leaves the instance unhandled so the next settled read inside it asks again.
local function show(self, what, id, name)
  local shape = FO.SHAPES[what]
  local dialog = StaticPopupDialogs and StaticPopupDialogs[FO.POPUP]
  if not (dialog and type(StaticPopup_Show) == "function") then return false end
  dialog.text = L[shape.text]
  dialog.button1, dialog.button2 = L[shape.accept], L[shape.cancel]
  self._shown = { id = id, what = what }
  debug("offer %s (instance %s, %s)", what, tostring(id), tostring(name))
  if StaticPopup_Show(FO.POPUP, name, nil, self._shown) then return true end
  debug("offer not drawn (instance %s): asks again on the next settled read", tostring(id))
  self._shown = nil
  return false
end

-- ── the check ────────────────────────────────────────────────────────────────────────────────

--- The settled read (the timer's body): hide an offer the player walked out of (a simulation
--- included), drop the persisted answer once inside a different instance, then ask when
--- FarmModel.OfferKind says so. Quiet while stood down, while the switch is off and during a
--- simulation.
function FO:Check()
  self._pending = nil
  if NS.IsStoodDown() or not on() then return end
  local id, name, kind = NS.Compat.CurrentInstance()
  if self._shown and self._shown.id ~= id then self:Hide() end
  if NS.Sim and NS.Sim.IsActive and NS.Sim:IsActive() then return end
  if id == nil then
    self._current = nil
    return
  end
  local answered = self:Answered()
  if answered ~= nil and answered ~= id then
    self:Forget()
    answered = nil
  end
  local what = FarmModel.OfferKind(id, kind, NS.Farm:Active() ~= nil, self._current, answered, offerOpts())
  if what and not show(self, what, id, name or (NS.Compat.Zone()) or "") then return end
  self._current = id
end

--- A zone event: (re)arm the one settle timer.
function FO:Arm()
  NS.CancelDeferral(self._pending)
  self._pending = NS.After(C.FARM.OFFER_DELAY, function() FO:Check() end)
end

-- ── registration ─────────────────────────────────────────────────────────────────────────────

local function onEvent() FO:Arm() end

local function goLive(self)
  self.__ev = self.__ev or NS.NewBusTarget()
  if not self.__ev then return end
  for _, event in ipairs(FO.EVENTS) do NS.SafeRegisterEvent(self.__ev, event, onEvent, NS.RejectedEvents) end
  self._live = true
  self:Arm()
end

local function goDown(self)
  if self.__ev then self.__ev:UnregisterAllEvents() end
  NS.CancelDeferral(self._pending)
  self._pending, self._live, self._current = nil, nil, nil
  self:Hide()
end

--- Bring the two events in line with the switch: up while the addon stands up and Offer a farm
--- session in instances is on, down otherwise. A shown offer whose kind was just switched off goes.
function FO:Sync()
  local want = not NS.IsStoodDown() and on()
  if want and not self._live then goLive(self)
  elseif not want and self._live then goDown(self) end
  if self._shown and want then
    local o = offerOpts()
    local _, _, kind = NS.Compat.CurrentInstance()
    local switch = FarmModel.OFFER_KINDS[kind]
    if not (switch and o[switch]) then self:Hide() end
  end
end

--- Stand-up (core/LifecycleSetup.lua, after Farm:Enable): the listener (SETTINGS_CHANGED re-syncs;
--- FARM_CHANGED `start` / `finish` hides a shown offer the session state just overtook), then Sync,
--- which arms one check so a login, a reload or an enable inside an instance is asked too.
function FO:Enable()
  if not NS.addon then return end
  if not self._settings then
    self._settings = NS.NewBusTarget()
    if self._settings then
      self._settings:RegisterMessage(NS.MSG.SETTINGS_CHANGED, function(_, reason)
        if reason == "farm" or reason == "profile" then FO:Sync() end
      end)
      self._settings:RegisterMessage(NS.MSG.FARM_CHANGED, function(_, reason)
        if reason == "start" or reason == "finish" then FO:Hide() end
      end)
    end
  end
  self:Sync()
end

--- Stand-down (after Farm:Disable): both events, the settle timer, a shown offer and the listener.
function FO:Disable()
  goDown(self)
  if self._settings then self._settings:UnregisterAllMessages(); self._settings = nil end
end

if type(StaticPopupDialogs) == "table" then
  -- One popup, two shapes (FO.SHAPES): its text and buttons are written just before each show. The
  -- instance's id and the shape arrive as the popup's data. A newer show replaces this one with
  -- reason "override", which is not the player's answer.
  StaticPopupDialogs[FO.POPUP] = {
    text = L[FO.SHAPES.start.text],
    button1 = L[FO.SHAPES.start.accept],
    button2 = L[FO.SHAPES.start.cancel],
    OnAccept = function(_, data) FO:Answer(data, true) end,
    OnCancel = function(_, data, reason)
      if reason == "override" then return end
      FO:Answer(data, false)
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
    preferredIndex = 3,
  }
end
