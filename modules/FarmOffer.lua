local _, NS = ...
-- luacheck: ignore 212/self
NS.FarmOffer = NS.FarmOffer or {}
local FO = NS.FarmOffer
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above
local C = NS.Constants
local L = NS.L

-- modules/FarmOffer.lua — the farm session offer (D37, farm spec docs/superpowers/specs/
-- 2026-11-27-39-farm-mode-design.md §5.10). Entering instanced content (a dungeon, a raid, a delve or
-- another scenario, a battleground or an arena) asks whether to start a farm session. The offer itself
-- starts none unasked; with Start in instances without asking on, automatic sessions do (LH#61), and
-- its settled read is what tells them where the player is. With a session already open (running or paused) it asks whether to end it and start
-- a new one. The decision is pure (FarmModel.OfferKind); this file owns when it is asked, the window
-- (LootHistoryFarmOffer, a small Ka0s window built like the toast preset picker) and the two answers:
--
--   registration   `FO.__ev` holds PLAYER_ENTERING_WORLD and ZONE_CHANGED_NEW_AREA while the addon
--                  stands up AND Offer a farm session in instances or Start farm sessions
--                  automatically is on: both unticked, it is a real unregister, never a draw gate. `FO._settings` hears SETTINGS_CHANGED (`farm`,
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
--                  (Farm:FinishVerb, then Farm:Start); Not now / Keep current (and the close mark, Escape
--                  and the gear, which then opens Settings on the Farm page) only record the
--                  instance. Leaving the instance before answering hides the window unanswered,
--                  and so does a session started or finished another way (FARM_CHANGED `start` /
--                  `finish`, heard on `FO._settings`), so no button is left that would do nothing
--                  or something the player no longer wants.
--
-- Nothing here is a capture row: the simulator's real-event filter never sees these events, and a
-- simulation suppresses the offer (it stops itself on entering an instance anyway, modules/Sim.lua).

FO.EVENTS = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }

-- The window's two shapes (D37). %s = the instance's name.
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

-- Whether the player has automatic sessions on (LH#61): their own switch, never the simulator's.
local function autoOn()
  local p = NS.db and NS.db.profile
  local f = p and p.settings and p.settings.farm
  return f ~= nil and f.auto ~= nil and f.auto.enabled == true
end

-- Whether anything reads the settled zone: the offer, or the automatic sessions (LH#61).
local function heard()
  return on() or autoOn()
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

--- Any session start inside an instance (the offer's, the panel's, the verb's, the binding's) marks
--- that instance answered, so a reload inside it does not ask to replace the session just started.
function FO:NoteStart()
  if NS.SimStores and NS.SimStores.farm then return end
  local id = NS.Compat.CurrentInstance()
  if id == nil then return end
  self._current = id
  self:Record(id)
  if self._shown and self._shown.id == id then self:Hide() end
end

-- ── the window ───────────────────────────────────────────────────────────────────────────────
--
-- Built lazily from this addon's seams, as settings/ToastPresetPicker.lua is: the shell through
-- NS.ApplySkin, the title marks through NS.MakeHeaderButtons (gear and close), the buttons through
-- NS.Browser.MakeFlatButton and the footer through NS.MakeFooter, each guarded so a degraded install
-- draws stock frames. DIALOG strata (NS.Constants.LAYERS.STRATA.MODAL), toplevel, in UISpecialFrames
-- (Escape is Not now), placed on each fresh show where the preset picker opens. Nothing on it is
-- protected, so it shows in combat too.

local WINDOW = "LootHistoryFarmOffer"
local WIDTH, PAD, ROW_H, GAP = 320, 14, 22, 8
local CANCEL_W = 110
local SHARE = 0.75        -- the preset picker's spot: its center 75 % of the way up UIParent
local closing = false     -- true while this file hides the window itself, so OnHide is not an answer
-- True from this file's own fade-out (FF-2, LibKa0s#98) to the real Hide that ends it, which runs
-- later than `closing` can cover: that OnHide is ours too, never an answer. A show clears it (a show
-- during the fade-out reverses it, and no OnHide follows).
local quiet = false

--- Call the skin facade's `member` when it has one (the degraded facade lacks some).
local function paint(member, ...)
  local fn = NS.Skin and NS.Skin[member]
  if type(fn) == "function" then return fn(...) end
end

local function hideQuietly()
  local f = FO.frame
  closing = true
  if f and f:IsShown() then
    quiet = true
    NS.FadeHide(f)
  end
  closing = false
end

--- The player's answer: the window down (not itself an answer), then FO:Answer on the shown offer.
local function answer(accepted)
  local data = FO._shown
  hideQuietly()
  FO:Answer(data, accepted)
end

--- The gear: Not now, then Settings on the Farm page, where Offer a farm session in instances is.
local function openSettings()
  answer(false)
  local O = NS.Options
  if O and O.OpenOptionsPanel then O.OpenOptionsPanel("Farm") end
end

local function fontString(f, template, role)
  local fs = f:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
  if fs.SetJustifyH then fs:SetJustifyH("LEFT") end
  if fs.SetJustifyV then fs:SetJustifyV("TOP") end
  paint("Text", fs, role or "body")
  return fs
end

local function button(f, text, onClick, primary)
  local b
  local B = NS.Browser
  if B and B.MakeFlatButton then
    b = B.MakeFlatButton(f, text, 80, ROW_H, function() onClick() end)
  else
    b = CreateFrame("Button", nil, f, "BackdropTemplate")
    b:SetHeight(ROW_H)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(text)
    b:SetScript("OnClick", function() onClick() end)
  end
  if primary then paint("Button", b, { primary = true }) end
  return b
end

local function plainClose(parent, onClick)
  local b = button(parent, "x", onClick)
  b:SetWidth(ROW_H)
  return b
end

local function buildMarks(f)
  local close = function() answer(false) end
  local hb = NS.MakeHeaderButtons and NS.MakeHeaderButtons(f, { frame = f, point = "TOPRIGHT", y = -6,
    close = close, settings = openSettings,
    makeClose = function(parent, onClick) return NS.MakeCloseButton(parent, onClick) or plainClose(parent, onClick) end })
  if hb then
    f.close, f.settings = hb.close, hb.settings
    return hb.right
  end
  f.close = NS.MakeCloseButton(f, close) or plainClose(f, close)
  f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
  return { f.close }
end

local function buildBody(f)
  f.title = fontString(f, "GameFontNormal", "heading")
  f.title:SetText(L["Farm session"])
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -10)
  paint("Header", f, { title = f.title, right = buildMarks(f) })
  f.text = fontString(f, "GameFontHighlight")
  if f.text.SetWordWrap then f.text:SetWordWrap(true) end
  f.accept = button(f, "", function() answer(true) end, true)
  f.cancel = button(f, "", function() answer(false) end)
  f.footer = NS.MakeFooter(f, { left = L["Turn this off in Settings > Farm."] })
end

local function build()
  if not (type(CreateFrame) == "function" and UIParent) then return nil end
  local f = CreateFrame("Frame", WINDOW, UIParent, "BackdropTemplate")
  FO.frame = f
  f:Hide()
  f:SetWidth(WIDTH)
  f:SetFrameStrata(NS.Constants.LAYERS.STRATA.MODAL)   -- DIALOG, the preset picker's tier (frame-layering-§1)
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  -- Escape (UISpecialFrames) hides it: Not now. A hide of UIParent (Alt-Z) fires OnHide with the window
  -- still shown, and a hide this file makes itself is not the player's: neither is an answer.
  f:SetScript("OnHide", function(self)
    if quiet then quiet = false return end   -- the end of this file's own fade-out
    if closing or (self.IsShown and self:IsShown()) then return end
    answer(false)
  end)
  if NS.ApplySkin then NS.ApplySkin(f) end
  buildBody(f)
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, WINDOW) end
  return f
end

--- The offer window, built on the first call; nil when the client cannot build one.
function FO:Window()
  return FO.frame or build()
end

--- One row under the last: `region` placed `h` tall, a GAP below the previous row.
local function stack(f, y, region, h, x, w)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT", f, "TOPLEFT", x or PAD, -y)
  region:SetWidth(w or (WIDTH - 2 * PAD))
  region:SetHeight(h)
  return y + h + GAP
end

local function layout(f)
  local inner = WIDTH - 2 * PAD
  f.text:SetWidth(inner)
  local th = f.text.GetStringHeight and f.text:GetStringHeight()
  th = (type(th) == "number" and th > 28) and math.ceil(th) or 28
  local y = stack(f, 36, f.text, th)
  local acceptW = inner - CANCEL_W - 6
  stack(f, y, f.accept, ROW_H, PAD, acceptW)
  y = stack(f, y, f.cancel, ROW_H, PAD + acceptW + 6, CANCEL_W)
  -- The body ends a row gap above the footer, which sits on the bottom edge.
  f:SetHeight(y + (NS.FooterHeight and NS.FooterHeight() or 24))
end

--- Centered across, its center 75 % of the way up UIParent (the preset picker's spot), or the bare
--- CENTER when UIParent's height cannot be read.
local function place(f)
  local h = UIParent and UIParent.GetHeight and UIParent:GetHeight()
  f:ClearAllPoints()
  if type(h) == "number" and h > 0 then
    f:SetPoint("CENTER", UIParent, "BOTTOM", 0, h * SHARE)
  else
    f:SetPoint("CENTER")
  end
end

local function hidePopup(self)
  local f = FO.frame
  if f and NS.FadeShown(f) then hideQuietly() end
  self._shown = nil
end

--- Hide a shown offer, unanswered (the player left the instance, the switch went off, a stand-down).
function FO:Hide()
  if self._shown then debug("offer hidden unanswered (instance %s)", tostring(self._shown.id)) end
  hidePopup(self)
end

--- The window's answers. `accepted`: Start session / End and start new. Either answer records the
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

--- Show the window; true when it is drawn. A shown offer is repainted in place (a newer offer replaces
--- it, which is not an answer); a fresh show is placed again. With no window (no CreateFrame or no
--- UIParent) nothing is marked shown, and the caller leaves the instance unhandled so the next settled
--- read inside it asks again.
local function show(self, what, id, name)
  local f = self:Window()
  if not f then
    debug("offer not drawn (instance %s): asks again on the next settled read", tostring(id))
    return false
  end
  local shape = FO.SHAPES[what]
  self._shown = { id = id, what = what, name = name }
  debug("offer %s (instance %s, %s)", what, tostring(id), tostring(name))
  f.text:SetText(L[shape.text]:format(name))
  f.accept.text:SetText(L[shape.accept])
  f.cancel.text:SetText(L[shape.cancel])
  if not NS.FadeShown(f) then place(f) end
  quiet = false
  NS.FadeShow(f)   -- a fade-in, or the reversal of a fade-out under way (FF-2)
  layout(f)
  if f.Raise then f:Raise() end
  return true
end

-- ── the check ────────────────────────────────────────────────────────────────────────────────

-- What the offer asks on a settled read inside instance `id` (FarmModel.OfferKind), or nil. The answer
-- saved for another instance is dropped here.
local function question(self, id, kind)
  local answered = self:Answered()
  if answered ~= nil and answered ~= id then
    self:Forget()
    answered = nil
  end
  return FarmModel.OfferKind(id, kind, NS.Farm:Active() ~= nil, self._current, answered, offerOpts())
end

--- The settled read (the timer's body): hide an offer the player walked out of (a simulation
--- included), drop the persisted answer once inside a different instance, then ask when
--- FarmModel.OfferKind says so. An automatic session gets the read first, and an instance it has is not
--- asked about (LH#61). Quiet while stood down, while the switch is off and during a simulation.
function FO:Check()
  self._pending = nil
  if NS.IsStoodDown() or not heard() then return end
  local id, name, kind = NS.Compat.CurrentInstance()
  if self._shown and self._shown.id ~= id then self:Hide() end
  if NS.Sim and NS.Sim.IsActive and NS.Sim:IsActive() then return end
  local handled = NS.FarmAuto:OnSettled(id, name, kind)
  if id == nil then
    self._current = nil
    return
  end
  local what = question(self, id, kind)
  if what and not handled and not show(self, what, id, name or (NS.Compat.Zone()) or "") then return end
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

-- A shown offer whose switch or kind was just turned off goes.
local function dropUnasked(self, asks)
  local _, _, kind = NS.Compat.CurrentInstance()
  local switch = FarmModel.OFFER_KINDS[kind]
  if not (asks and switch and offerOpts()[switch]) then self:Hide() end
end

--- Bring the two events in line with the switches: up while the addon stands up and the offer or the
--- automatic sessions are on, down otherwise. One of the two switched on beside events already up reads
--- where the player is, as bringing them up does, and the offer then asks afresh. A shown offer whose
--- switch or kind was just turned off goes.
function FO:Sync()
  local want, asks, auto = not NS.IsStoodDown() and heard(), on(), autoOn()
  if want and not self._live then goLive(self)
  elseif not want and self._live then goDown(self)
  elseif want then
    if asks and self._asks == false then self._current = nil; self:Arm() end
    if auto and self._auto == false then self:Arm() end
  end
  self._asks, self._auto = asks, auto
  if self._shown and want then dropUnasked(self, asks) end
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
        if reason ~= "farm" and reason ~= "profile" then return end
        NS.Farm:Reconcile()   -- automatic sessions switched on or off (LH#61), here or by a profile
        FO:Sync()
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
