-- tests/test_farm_offer.lua — modules/FarmOffer.lua, the farm session offer on entering instanced
-- content (D37, farm spec docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §5.10): each kind
-- asks, outside never does; the offer window (LootHistoryFarmOffer, built like the toast preset
-- picker) in its two shapes and its answers through the panel's own entry points (the accept, the
-- cancel, the close mark, Escape, the gear), and the hides that are not answers; no nagging (a zone
-- change inside, a re-entry, a reload); leaving hides the window; the master and kind switches; the
-- disabled state; a hand start inside an instance; a simulation.
--
-- After tests/test_farm, with the addon brought up. Every case runs on a scratch db.global.farm, with
-- the instance planted on the mock (IsInInstance, GetInstanceInfo) and the window's Show / Hide
-- recorded, and leaves no session open, no offer shown and the offer's switches on. It runs on both
-- kit profiles: the read is the same GetInstanceInfo on Retail and WoW Forever.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue = T.upFirst(T.test), T.assertEqual, T.assertTrue

local F, FO = NS.Farm, NS.FarmOffer
local T0 = 1795000000
local clock = { t = T0 }

local function with(t, fields, fn)
  local saved = {}
  for k, v in pairs(fields) do
    saved[k] = { v = rawget(t, k) }
    rawset(t, k, v)
  end
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do rawset(t, k, s.v) end
  if not ok then error(err, 0) end
end

-- The instance the mock says the player is in: { id, name, kind }, or nil outside one.
local where

local function enter(id, name, kind) where = { id = id, name = name, kind = kind or "party" } end
local function leave() where = nil end

local INSTANCE = {
  IsInInstance = function()
    if not where then return false, "none" end
    return true, where.kind
  end,
  GetInstanceInfo = function()
    if not where then return "Silvermoon City", "none", 0, "", 0, 0, false, 0 end
    return where.name, where.kind, 1, "Normal", 5, 0, false, where.id
  end,
}

--- Record the window's Show and Hide into `shown` and `hidden`: a Show as { name, data, text }, a Hide
--- of a shown window as "hide". Answers a function that puts the frame's own methods back.
local function spyWindow(f, shown, hidden)
  local show, hide = rawget(f, "Show"), rawget(f, "Hide")
  rawset(f, "Show", function(self)
    local d = FO._shown
    shown[#shown + 1] = { name = d and d.name, data = d, text = self.text:GetText() }
    return show(self)
  end)
  rawset(f, "Hide", function(self)
    if self:IsShown() then hidden[#hidden + 1] = "hide" end
    return hide(self)
  end)
  return function() rawset(f, "Show", show); rawset(f, "Hide", hide) end
end

--- Run `body(shown, hidden)` on a scratch farm store with the instance planted, the window's shows and
--- hides recorded and chat quiet; then close whatever is open and put the switches, the store and the
--- offer state back.
local function world(body)
  local g, cf = NS.db.global, M.DEFAULT_CHAT_FRAME
  local saved = { g.farm, cf.AddMessage }
  g.farm, cf.AddMessage = {}, function() end
  clock.t, where = T0, nil
  FO:Hide()
  FO._current, FO._shown = nil, nil
  local shown, hidden = {}, {}
  local planted = { time = function() return clock.t end }
  for k, v in pairs(INSTANCE) do planted[k] = v end
  local ok, err
  local unspy = spyWindow(FO:Window(), shown, hidden)
  with(M, planted, function()
    FO:Sync()
    ok, err = pcall(body, shown, hidden)
    FO:Hide()
    if F:Active() then F:Finish("manual", clock.t) end
    F:Reconcile()
    NS.FarmPanel:Hide()
    if NS.FarmDetails.Hide then NS.FarmDetails:Hide() end
    for _, leaf in ipairs({ "enabled", "party", "raid", "scenario", "pvp" }) do
      if NS.db.profile.settings.farm.offer[leaf] ~= true then NS.Schema:Set("settings.farm.offer." .. leaf, true) end
    end
    NS.CancelDeferral(FO._pending)
    FO._pending, FO._current, FO._shown = nil, nil, nil
  end)
  unspy()
  where = nil
  g.farm, cf.AddMessage = saved[1], saved[2]
  if not ok then error(err, 0) end
end

--- Run the armed settle timer's body now, as the client would after C.FARM.OFFER_DELAY.
local function settle()
  local h = FO._pending
  assertTrue(h ~= nil and h.timer ~= nil, "a zone event arms the settle timer")
  assertEqual(h.timer.delay, NS.Constants.FARM.OFFER_DELAY, "the settle delay")
  h.timer.fn()
end

--- Fire `event` (default the zone change) and let the zone settle.
local function zone(event)
  assertTrue(M.__fire(event or "ZONE_CHANGED_NEW_AREA") > 0, "the offer hears " .. tostring(event or "the zone change"))
  settle()
end

local function win() return FO.frame end
local function accept() win().accept:__fire("OnClick") end
local function cancel() win().cancel:__fire("OnClick") end
local function labels() return win().accept.text:GetText() .. "|" .. win().cancel.text:GetText() end

local function offerEvents()
  local out = {}
  for _, r in ipairs(M.__registrations()) do
    if FO.__ev and r.target == FO.__ev and r.kind ~= "message" then out[#out + 1] = tostring(r.event) end
  end
  table.sort(out)
  return table.concat(out, ",")
end

-- ── each kind asks; outside never does ───────────────────────────────────────────────────────

test("FarmOffer: entering each instanced kind asks to start a session; outside an instance never asks", function()
  -- red under: an instance kind that never asks (a delve, an arena), or an offer in the open world.
  world(function(shown)
    zone()
    assertEqual(#shown, 0, "the open world asks nothing")
    for i, kind in ipairs({ "party", "raid", "scenario", "pvp", "arena" }) do
      enter(2000 + i, "Instance " .. i, kind)
      zone()
      local last = shown[#shown]
      assertEqual(#shown, i, kind .. " asks")
      assertTrue(win():IsShown(), "the window is up")
      assertEqual(last.name, "Instance " .. i, "the offer names the instance")
      assertEqual(last.data.what, "start")
      assertEqual(win().text:GetText(), "You entered Instance " .. i .. ". Start a farm session?")
      assertEqual(labels(), "Start session|Not now")
      FO:Hide()
    end
  end)
end)

test("FarmOffer: PLAYER_ENTERING_WORLD inside an instance asks too (a login or a reload inside one)", function()
  world(function(shown)
    enter(2648, "The Rookery")
    zone("PLAYER_ENTERING_WORLD")
    assertEqual(#shown, 1)
    assertEqual(shown[1].data.id, 2648)
  end)
end)

-- ── the answers ──────────────────────────────────────────────────────────────────────────────

test("FarmOffer: Start session runs the panel's Start and records the instance as answered", function()
  -- red under: an accept that starts a session some other way (no panel, no chat line), or one that
  -- leaves the instance unanswered so the next reload asks again.
  world(function()
    enter(2648, "The Rookery")
    zone()
    local calls, realStart = {}, F.Start
    with(F, { Start = function(self) calls[#calls + 1] = "Start"; return realStart(self) end }, function()
      accept()
    end)
    assertEqual(table.concat(calls, ","), "Start", "the panel's entry point")
    assertTrue(not win():IsShown(), "the window went")
    assertTrue(F:Active() ~= nil, "a session is open")
    assertEqual(FO:Answered(), 2648, "the instance is answered")
    assertEqual(FO._shown, nil)
  end)
end)

test("FarmOffer: with a session open it asks to end and start new; accept finishes it as the panel does, then starts",
  function()
    -- red under: a second session refused because one is open, a replace that discards the running
    -- session instead of finishing it, or the new one started before the old one is saved.
    world(function(shown)
      local first = F:Start()
      F:OnDeath()   -- one log line, so the finish keeps it (F6)
      enter(2648, "The Rookery")
      zone()
      assertEqual(#shown, 1)
      assertEqual(shown[1].data.what, "replace")
      assertEqual(win().text:GetText(), "You entered The Rookery. End the current farm session and start a new one?")
      assertEqual(labels(), "End and start new|Keep current")
      local calls, realFinish, realStart = {}, F.FinishVerb, F.Start
      with(F, {
        FinishVerb = function(self) calls[#calls + 1] = "FinishVerb"; return realFinish(self) end,
        Start = function(self) calls[#calls + 1] = "Start"; return realStart(self) end,
      }, function()
        accept()
      end)
      assertEqual(table.concat(calls, ","), "FinishVerb,Start", "the panel's Finish, then its Start")
      local mine = F:Mine()
      assertEqual(mine.sessions[#mine.sessions].id, first.id, "the old session was finished and saved")
      assertTrue(F:Active() ~= nil and F:Active().id ~= first.id, "a new session is open")
      assertEqual(FO:Answered(), 2648)
    end)
  end)

test("FarmOffer: a paused session is open too, and Keep current leaves it as it is", function()
  world(function(shown)
    local s = F:Start()
    F:PauseVerb()
    enter(2648, "The Rookery")
    zone()
    assertEqual(shown[1].data.what, "replace", "a paused session asks to replace")
    cancel()
    assertTrue(F:Active() == s and s.pauseReason == "manual", "the session is untouched")
    assertEqual(FO:Answered(), 2648, "Keep current answers the instance")
  end)
end)

-- ── no nagging ───────────────────────────────────────────────────────────────────────────────

test("FarmOffer: after Not now, a zone change inside, a run-back, a reload and a reset run of it stay quiet", function()
  -- red under: an offer on every wipe run-back, or a reload that forgets the answer.
  world(function(shown)
    enter(2648, "The Rookery")
    zone()
    zone()
    assertEqual(#shown, 1, "a zone change inside the instance asks nothing new")
    cancel()
    assertEqual(F:Active(), nil, "Not now starts nothing")
    assertEqual(FO:Answered(), 2648)
    leave(); zone()
    enter(2648, "The Rookery"); zone()
    assertEqual(#shown, 1, "the run-back (or a reset run) asks nothing")
    FO._current = nil   -- a reload forgets the runtime state; the answer is saved
    zone("PLAYER_ENTERING_WORLD")
    assertEqual(#shown, 1, "the reload asks nothing")
  end)
end)

test("FarmOffer: a different instance asks again", function()
  world(function(shown)
    enter(2648, "The Rookery"); zone()
    cancel()
    leave(); zone()
    enter(2649, "Cinderbrew Meadery"); zone()
    assertEqual(#shown, 2, "a new instance asks")
    assertEqual(shown[2].name, "Cinderbrew Meadery")
  end)
end)

test("FarmOffer: leaving before answering hides the window unanswered, so re-entering asks again", function()
  -- red under: a window left on screen in the open world, or an unanswered offer treated as answered.
  world(function(shown, hidden)
    enter(2648, "The Rookery"); zone()
    leave(); zone()
    assertEqual(table.concat(hidden, ","), "hide", "the window was hidden")
    assertEqual(FO._shown, nil)
    assertEqual(FO:Answered(), nil, "nothing was answered")
    enter(2648, "The Rookery"); zone()
    assertEqual(#shown, 2, "re-entering asks again")
  end)
end)

test("FarmOffer: a session started by hand inside an instance answers it, so a reload does not ask to replace it", function()
  world(function(shown)
    enter(2648, "The Rookery")
    F:Start()
    assertEqual(FO:Answered(), 2648, "the hand start answered the instance")
    FO._current = nil
    zone("PLAYER_ENTERING_WORLD")
    assertEqual(#shown, 0)
  end)
end)

-- ── the switches, the disabled state, a simulation ──────────────────────────────────────────

test("FarmOffer: the master switch off unregisters both events and asks nothing; on registers them again", function()
  -- red under: a switch that only gates the window while the events stay registered (a draw gate).
  world(function(shown)
    assertEqual(offerEvents(), "PLAYER_ENTERING_WORLD,ZONE_CHANGED_NEW_AREA", "on: both events")
    enter(2648, "The Rookery")
    NS.Schema:Set("settings.farm.offer.enabled", false)
    assertEqual(offerEvents(), "", "off: no event registered")
    assertEqual(FO._pending, nil, "no settle timer")
    NS.Schema:Set("settings.farm.offer.enabled", true)
    assertEqual(offerEvents(), "PLAYER_ENTERING_WORLD,ZONE_CHANGED_NEW_AREA", "on again")
    settle()   -- switching it on inside an instance asks
    assertEqual(#shown, 1)
  end)
end)

test("FarmOffer: a kind's switch off keeps that kind quiet, and hides its shown offer", function()
  world(function(shown, hidden)
    enter(2648, "The Rookery", "party"); zone()
    assertEqual(#shown, 1)
    NS.Schema:Set("settings.farm.offer.party", false)
    assertEqual(table.concat(hidden, ","), "hide", "the dungeon offer went with its switch")
    leave(); zone()
    enter(2650, "Stonevault", "party"); zone()
    assertEqual(#shown, 1, "Dungeons off: quiet")
    leave(); zone()
    enter(2657, "Nerub-ar Palace", "raid"); zone()
    assertEqual(#shown, 2, "Raids still ask")
  end)
end)

test("FarmOffer: disabled, nothing is registered and nothing asks; the stand-up asks inside an instance", function()
  -- red under: method("FarmOffer", "Disable") missing from NS.StandDown -- the events and the
  -- listener survive and a zone change pops the offer on an addon that is off.
  world(function(shown, hidden)
    enter(2648, "The Rookery"); zone()
    NS.Schema:Set("settings.enabled", false)
    assertEqual(offerEvents(), "", "no event registered while disabled")
    assertEqual(FO._settings, nil, "the settings listener is down")
    assertEqual(table.concat(hidden, ","), "hide", "the shown offer went with the stand-down")
    M.__fire("ZONE_CHANGED_NEW_AREA")
    assertEqual(FO._pending, nil, "no timer armed while disabled")
    NS.Schema:Set("settings.enabled", true)
    assertEqual(offerEvents(), "PLAYER_ENTERING_WORLD,ZONE_CHANGED_NEW_AREA", "back with the stand-up")
    settle()
    assertEqual(#shown, 2, "the stand-up asks inside the (unanswered) instance")
  end)
end)

test("FarmOffer: a simulation never offers", function()
  world(function(shown)
    enter(2648, "The Rookery")
    with(NS.Sim, { IsActive = function() return true end }, function() zone() end)
    assertEqual(#shown, 0)
  end)
end)

-- ── review fixes (M5.5) ──────────────────────────────────────────────────────────────────────

test("FarmOffer: a newer offer replacing the shown one is not an answer", function()
  -- red under: a show that hides the shown window through its OnHide, so a replaced offer records a
  -- 'Not now' the player never gave.
  world(function(shown, hidden)
    F:Start()
    enter(2648, "The Rookery"); zone()
    assertEqual(shown[1].data.what, "replace")
    FO._current = nil   -- the same instance read afresh, with no session seen: the start shape
    with(F, { Active = function() return nil end }, function() zone() end)
    -- Repainted in place: the window is already up, so the fader shows nothing again (FF-2: a show of a
    -- shown frame is a no-op), and the newer offer is the text and the shape below.
    assertEqual(#shown, 1, "the newer offer is drawn in place")
    assertEqual(#hidden, 0, "the window stayed up")
    assertEqual(FO._shown.what, "start")
    assertEqual(labels(), "Start session|Not now", "repainted in place")
    assertEqual(FO:Answered(), nil, "the replacement answers nothing")
  end)
end)

test("FarmOffer: with no window to draw the offer is not marked shown, and the next read asks again", function()
  -- red under: _shown set before the window exists (a phantom offer), or _current set so every later
  -- zone event inside the instance stays quiet.
  world(function(shown)
    local f = FO.frame
    FO.frame = nil
    enter(2648, "The Rookery")
    local ok, err = pcall(function()
      with(M, { CreateFrame = false }, function() zone() end)
    end)
    FO.frame = f
    if not ok then error(err, 0) end
    assertEqual(#shown, 0, "nothing drawn")
    assertEqual(FO._shown, nil, "no phantom offer")
    assertTrue(FO._current ~= 2648, "the instance is not handled")
    zone()
    assertEqual(#shown, 1, "the next settled read asks")
  end)
end)

test("FarmOffer: entering a different instance drops the answer even unanswered there", function()
  -- red under: offerAnswered cleared only by a new answer, so A stays quiet forever once the player
  -- walks out of B's offer, or B's kind switch keeps it quiet.
  world(function(shown)
    enter(2648, "The Rookery"); zone()
    cancel()
    assertEqual(FO:Answered(), 2648)
    leave(); zone()
    enter(2649, "Cinderbrew Meadery"); zone()   -- B asks; the player walks out unanswered
    assertEqual(#shown, 2)
    assertEqual(FO:Answered(), nil, "inside B the answer for A is dropped")
    leave(); zone()
    enter(2648, "The Rookery"); zone()
    assertEqual(#shown, 3, "A asks again after B")
    cancel()
    NS.Schema:Set("settings.farm.offer.raid", false)
    leave(); zone()
    enter(2657, "Nerub-ar Palace", "raid"); zone()   -- quiet: Raids off
    assertEqual(#shown, 3)
    assertEqual(FO:Answered(), nil, "a quiet different instance drops it too")
    leave(); zone()
    enter(2648, "The Rookery"); zone()
    assertEqual(#shown, 4, "A asks again after the quiet raid")
  end)
end)

test("FarmOffer: a session started another way hides a shown Start offer and answers the instance", function()
  -- red under: NoteStart leaving the window up, so Start session reads as broken (it records and
  -- skips F:Start because a session is now open).
  world(function(shown, hidden)
    enter(2648, "The Rookery"); zone()
    assertEqual(shown[1].data.what, "start")
    F:Start()   -- the panel, the binding or /lh farm start
    assertEqual(table.concat(hidden, ","), "hide", "the window went")
    assertEqual(FO._shown, nil)
    assertEqual(FO:Answered(), 2648)
  end)
end)

test("FarmOffer: a session finished by hand hides a shown replace offer", function()
  -- red under: no FARM_CHANGED listener, so End and start new later starts a session the player may
  -- not want.
  world(function(shown, hidden)
    F:Start()
    F:OnDeath()
    enter(2648, "The Rookery"); zone()
    assertEqual(shown[1].data.what, "replace")
    F:FinishVerb()
    assertEqual(table.concat(hidden, ","), "hide", "the replace offer went with the finish")
    assertEqual(FO._shown, nil)
    assertEqual(F:Active(), nil)
  end)
end)

test("FarmOffer: the master switch off while an offer shows hides it and unregisters both events", function()
  world(function(_, hidden)
    enter(2648, "The Rookery"); zone()
    assertTrue(FO._shown ~= nil)
    NS.Schema:Set("settings.farm.offer.enabled", false)
    assertEqual(table.concat(hidden, ","), "hide", "the shown offer went")
    assertEqual(offerEvents(), "", "no event registered")
  end)
end)

test("FarmOffer: a profile switch to one with the offer off hides a shown offer and unregisters", function()
  -- red under: the listener deaf to SETTINGS_CHANGED "profile".
  world(function(_, hidden)
    enter(2648, "The Rookery"); zone()
    NS.db.profile.settings.farm.offer.enabled = false   -- the adopted profile's value
    NS.Schema:AdoptProfile()
    assertEqual(table.concat(hidden, ","), "hide", "the shown offer went")
    assertEqual(offerEvents(), "", "no event registered")
    NS.db.profile.settings.farm.offer.enabled = true
    NS.Schema:AdoptProfile()
    assertEqual(offerEvents(), "PLAYER_ENTERING_WORLD,ZONE_CHANGED_NEW_AREA", "back on the next profile")
  end)
end)

test("FarmOffer: an arena's shown offer goes with the Battlegrounds and arenas switch", function()
  -- red under: Sync's hide check reading the raw kind ("arena") as a switch name.
  world(function(shown, hidden)
    enter(1505, "Nagrand Arena", "arena"); zone()
    assertEqual(#shown, 1)
    NS.Schema:Set("settings.farm.offer.raid", false)
    assertEqual(#hidden, 0, "another kind's switch leaves it")
    NS.Schema:Set("settings.farm.offer.pvp", false)
    assertEqual(table.concat(hidden, ","), "hide", "the pvp switch hides the arena offer")
  end)
end)

test("FarmOffer: leaving the instance hides its offer even when a simulation has started", function()
  -- red under: the simulation gate ahead of the leave-hide, so a stale window outlives the walk-out
  -- and its accept writes to the simulation's farm store.
  world(function(_, hidden)
    enter(2648, "The Rookery"); zone()
    leave()
    with(NS.Sim, { IsActive = function() return true end }, function() zone() end)
    assertEqual(table.concat(hidden, ","), "hide", "hidden on the walk-out")
    assertEqual(FO._shown, nil)
  end)
end)

-- ── the window ───────────────────────────────────────────────────────────────────────────────

test("FarmOffer: the window is a Ka0s window like the preset picker: title, marks, Escape, footer", function()
  -- red under: the stock StaticPopup back, a title saying Ka0s (window text never brands), or a
  -- window Escape does not reach.
  world(function()
    enter(2648, "The Rookery"); zone()
    local f = win()
    assertTrue(f:IsShown(), "the window is up")
    assertEqual(f.title:GetText(), "Farm session")
    assertTrue(not f.title:GetText():find("Ka0s", 1, true), "no brand in the window")
    assertTrue(f.close ~= nil and f.settings ~= nil, "the gear and the close mark")
    assertEqual(f.footer.left:GetText(), "Turn this off in Settings > Farm.")
    local listed = false
    for _, n in ipairs(M.UISpecialFrames) do if n == "LootHistoryFarmOffer" then listed = true end end
    assertTrue(listed, "Escape closes it (UISpecialFrames)")
    assertEqual(M.StaticPopupDialogs.KA0S_LOOTHISTORY_FARM_OFFER, nil, "no StaticPopup registered")
  end)
end)

test("FarmOffer: the accept is painted primary and the cancel is not", function()
  -- red under: the accept built as a plain button, so the window has no default action.
  local old, real, painted = FO.frame, NS.Skin.Button, {}
  NS.Skin.Button = function(b, opts)
    painted[#painted + 1] = { b = b, primary = type(opts) == "table" and opts.primary == true }
    return real(b, opts)
  end
  FO.frame = nil
  local ok, err = pcall(function()
    local f = FO:Window()
    local acceptPrimary, cancelPrimary = false, false
    for _, p in ipairs(painted) do
      if p.b == f.accept and p.primary then acceptPrimary = true end
      if p.b == f.cancel and p.primary then cancelPrimary = true end
    end
    assertTrue(acceptPrimary, "the accept is primary")
    assertTrue(not cancelPrimary, "the cancel is not")
  end)
  NS.Skin.Button, FO.frame = real, old
  if not ok then error(err, 0) end
end)

test("FarmOffer: a fresh show opens where the preset picker does, 75 % of the way up UIParent", function()
  -- red under: a saved or stock spot, or a window that moves on a repaint.
  world(function()
    local f, points = win(), {}
    local uih = rawget(M.UIParent, "GetHeight")
    rawset(f, "SetPoint", function(_, ...) points[#points + 1] = { ... } end)
    rawset(M.UIParent, "GetHeight", function() return 1000 end)
    local ok, err = pcall(function()
      enter(2648, "The Rookery"); zone()
      local p = points[#points]
      assertEqual(p[1], "CENTER"); assertTrue(p[2] == M.UIParent); assertEqual(p[3], "BOTTOM")
      assertEqual(p[4], 0); assertEqual(p[5], 750, "75 % of the way up")
      local n = #points
      FO._current = nil
      zone()   -- a repaint of the shown window
      for i = n + 1, #points do assertTrue(points[i][2] ~= M.UIParent, "a shown window is not re-placed") end
      FO:Hide()
      rawset(M.UIParent, "GetHeight", function() return 0 end)
      FO._current = nil
      zone()
      assertEqual(points[#points][1], "CENTER"); assertEqual(points[#points][2], nil, "the bare CENTER fallback")
    end)
    rawset(f, "SetPoint", nil)
    rawset(M.UIParent, "GetHeight", uih)
    if not ok then error(err, 0) end
  end)
end)

test("FarmOffer: the close mark and Escape are Not now", function()
  -- red under: a close that leaves the instance unanswered, so the next reload asks again.
  world(function()
    enter(2648, "The Rookery"); zone()
    win().close:__fire("OnClick")
    assertTrue(not win():IsShown(), "the close mark hid it")
    assertEqual(FO:Answered(), 2648, "the close mark answers")
    assertEqual(F:Active(), nil, "and starts nothing")
    assertEqual(FO._shown, nil)
    leave(); zone()
    enter(2649, "Cinderbrew Meadery"); zone()
    local f = win()
    f:Hide()   -- Escape, through UISpecialFrames: the client hides it, then runs its OnHide
    f:__fire("OnHide")
    assertEqual(FO:Answered(), 2649, "Escape answers")
    assertEqual(F:Active(), nil)
    assertEqual(FO._shown, nil)
  end)
end)

test("FarmOffer: the gear is Not now, then Settings on the Farm page", function()
  world(function()
    local O = NS.Options
    local realOpen, opened = O.OpenOptionsPanel, {}
    O.OpenOptionsPanel = function(page) opened[#opened + 1] = page or "?" end
    local ok, err = pcall(function()
      enter(2648, "The Rookery"); zone()
      win().settings:__fire("OnClick")
      assertTrue(not win():IsShown(), "the gear hid it")
      assertEqual(FO:Answered(), 2648, "the gear answers")
      assertEqual(F:Active(), nil, "and starts nothing")
      assertEqual(table.concat(opened, ","), "Farm", "Settings opens on the Farm page")
    end)
    O.OpenOptionsPanel = realOpen
    if not ok then error(err, 0) end
  end)
end)

test("FarmOffer: this module's own hide and a UIParent hide are not answers", function()
  -- red under: an OnHide that answers whenever it runs, so FO:Hide (a walk-out, a switch, a
  -- stand-down) or Alt-Z records a 'Not now' the player never gave.
  world(function()
    enter(2648, "The Rookery"); zone()
    local f = win()
    f:__fire("OnHide")   -- Alt-Z: UIParent hidden, the window itself still shown
    assertTrue(FO._shown ~= nil, "Alt-Z keeps the offer")
    assertEqual(FO:Answered(), nil, "Alt-Z answers nothing")
    FO:Hide()
    f:__fire("OnHide")   -- the client runs OnHide after this module's own Hide
    assertTrue(not f:IsShown())
    assertEqual(FO:Answered(), nil, "FO:Hide answers nothing")
  end)
end)

test("FarmOffer: the offer shows in combat (nothing on it is protected)", function()
  world(function(shown)
    with(M, { InCombatLockdown = function() return true end }, function()
      enter(2648, "The Rookery"); zone()
    end)
    assertEqual(#shown, 1, "drawn in combat")
    assertTrue(win():IsShown())
  end)
end)

test("FarmOffer: the Farm page's General rows carry two subsections, and the offer sits under Auto start > Instances", function()
  -- red under: the session or panel rows unheaded (options-ui-§7), the panel rows back under Session
  -- (settings rework 2026-12-09, D5), a subgroup split by another (its heading draws twice), or a kind
  -- switch live-looking while the master is off (options-ui-§21, §22).
  local SF = NS.SchemaFarm
  local function read(group, sub)
    local order, runs, last = {}, 0, nil
    for _, row in ipairs(NS.Schema.Schema) do
      if row.page == "Farm" and row.group == group and (not sub or row.subgroup == sub) then
        order[#order + 1] = row.subgroup .. ":" .. row.path:sub(#"settings.farm." + 1)
        if row.subgroup ~= last then runs, last = runs + 1, row.subgroup end
      end
    end
    return order, runs
  end
  local order, runs = read("General")
  assertEqual(table.concat(order, ","), table.concat({ "Session:pauseOnAFK", "Session:idleMinutes",
    "Farm panel:showPanelOnStart", "Farm panel:panel.locked", "Farm panel:hudBasis",
    "Farm panel:sessionsPrice", "Farm panel:panel.scale", "Farm panel:panel.alpha", "Farm panel:panel.hideInCombat",
    "Farm panel:sessionsGroup", "Farm panel:killsGroup", "Farm panel:panel.minimized", "Farm panel:detailsFolded" }, ","))
  assertEqual(runs, 2, "Session and Farm panel, each contiguous")
  assertEqual(table.concat(read("Auto start", "Instances"), ","), table.concat({ "Instances:auto.instances",
    "Instances:offer.enabled", "Instances:offer.party", "Instances:offer.raid", "Instances:offer.scenario",
    "Instances:offer.pvp" }, ","))
  assertEqual(SF.PANEL_SUBGROUP, "Farm panel")
  local master = NS.Schema:FindRow("settings.farm.offer.enabled")
  assertEqual(master.subgroup, "Instances")
  assertEqual(master.disabledIf, nil, "the master switch is never grayed")
  for _, leaf in ipairs({ "party", "raid", "scenario", "pvp" }) do
    local r = NS.Schema:FindRow("settings.farm.offer." .. leaf)
    assertEqual(r.subgroup, "Instances")
    assertTrue(r.disabledIf == SF._kindsOff, leaf .. " grays under the offer (automatic starts are off)")
    assertTrue(r.tooltip:find("Needs Offer a farm session in instances or Start in instances without asking.", 1, true) ~= nil,
      leaf .. " says what it needs")
  end
  assertEqual(SF._kindsOff(), false, "master on: live")
  NS.Schema:Set("settings.farm.offer.enabled", false)
  local off = SF._kindsOff()
  NS.Schema:Set("settings.farm.offer.enabled", true)
  assertEqual(off, true, "master off: grayed")
end)

-- ── the fade (FF-2, LibKa0s#98; standalone-windows *Fading in and out*) ─────────────────────────

local FS = dofile("tests/fade_support.lua")
local assertFalse = T.assertFalse

test("FarmOffer: the offer fades in and out, a reshow mid fade-out reverses, 0 s and off are instant", function()
  -- red under: the offer's show or its quiet hide on a bare Show() / Hide().
  world(function()
    enter(2648, "The Rookery")
    FS.assertFades("Farm offer", {
      frame = win,
      show = function() FO._current = nil; zone() end,
      hide = function() FO:Hide() end,
      shown = function() return NS.FadeShown(win()) end,
    })
    assertEqual(FO:Answered(), nil, "none of those hides was an answer")
  end)
end)

test("FarmOffer: the end of this module's own fade-out is not an answer; Escape still is", function()
  -- red under: an OnHide that reads `closing` alone, which a fade-out's later real Hide has outlived,
  -- so every quiet hide records a Not now the player never gave.
  world(function()
    enter(2648, "The Rookery"); zone()
    FS.live(function()
      FO:Hide()
      assertTrue(win():IsShown(), "fading out")
      FS.W.FadeStep(0.25)
      assertFalse(win():IsShown())
      win():__fire("OnHide")   -- the client runs OnHide after the fade-out's real Hide
    end)
    assertEqual(FO:Answered(), nil, "the quiet hide's real Hide answered nothing")
    FO._current = nil; zone()
    FS.live(function()
      win():Hide()   -- Escape, through UISpecialFrames: the client hides it, then runs its OnHide
      win():__fire("OnHide")
    end)
    assertEqual(FO:Answered(), 2648, "Escape is Not now")
  end)
end)
