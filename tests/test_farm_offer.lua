-- tests/test_farm_offer.lua — modules/FarmOffer.lua, the farm session offer on entering instanced
-- content (D37, farm spec docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §5.10): each kind
-- asks, outside never does; the two popup shapes and their answers through the panel's own entry
-- points; no nagging (a zone change inside, a re-entry, a reload); leaving hides the popup; the master
-- and kind switches; the disabled state; a hand start inside an instance; a simulation.
--
-- After tests/test_farm, with the addon brought up. Every case runs on a scratch db.global.farm, with
-- the instance planted on the mock (IsInInstance, GetInstanceInfo) and StaticPopup_Show / _Hide
-- recorded, and leaves no session open, no offer shown and the offer's switches on. It runs on both
-- kit profiles: the read is the same GetInstanceInfo on Retail and WoW Forever. The planted
-- StaticPopup_Show answers a dialog, as the client's does when it draws one, unless `refuse` is set
-- (a cinematic, every popup slot taken): then it answers nil and draws nothing.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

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
local refuse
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

--- Run `body(shown, hidden)` on a scratch farm store with the instance planted, popups recorded and
--- chat quiet; then close whatever is open and put the switches, the store and the offer state back.
local function world(body)
  local g, cf = NS.db.global, M.DEFAULT_CHAT_FRAME
  local saved = { g.farm, cf.AddMessage }
  g.farm, cf.AddMessage = {}, function() end
  clock.t, where, refuse = T0, nil, nil
  FO._current, FO._shown = nil, nil
  local shown, hidden = {}, {}
  local planted = {
    time = function() return clock.t end,
    StaticPopup_Show = function(which, a, b, data)
      if refuse then return nil end
      shown[#shown + 1] = { which = which, name = a, b = b, data = data }
      return { which = which }
    end,
    StaticPopup_Hide = function(which) hidden[#hidden + 1] = which end,
  }
  for k, v in pairs(INSTANCE) do planted[k] = v end
  local ok, err
  with(M, planted, function()
    FO:Sync()
    ok, err = pcall(body, shown, hidden)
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
  where, refuse = nil, nil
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

local function dialog() return M.StaticPopupDialogs[FO.POPUP] end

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
  -- red under: an instance kind that never asks (a delve, an arena), or a popup in the open world.
  world(function(shown)
    zone()
    assertEqual(#shown, 0, "the open world asks nothing")
    for i, kind in ipairs({ "party", "raid", "scenario", "pvp", "arena" }) do
      enter(2000 + i, "Instance " .. i, kind)
      zone()
      local last = shown[#shown]
      assertEqual(#shown, i, kind .. " asks")
      assertEqual(last.which, FO.POPUP)
      assertEqual(last.name, "Instance " .. i, "the popup names the instance")
      assertEqual(last.data.what, "start")
      assertEqual(dialog().text, "You entered %s. Start a farm session?")
      assertEqual(dialog().button1 .. "|" .. dialog().button2, "Start session|Not now")
      FO._shown = nil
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
  world(function(shown)
    enter(2648, "The Rookery")
    zone()
    local calls, realStart = {}, F.Start
    with(F, { Start = function(self) calls[#calls + 1] = "Start"; return realStart(self) end }, function()
      dialog().OnAccept(nil, shown[1].data)
    end)
    assertEqual(table.concat(calls, ","), "Start", "the panel's entry point")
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
      assertEqual(dialog().text, "You entered %s. End the current farm session and start a new one?")
      assertEqual(dialog().button1 .. "|" .. dialog().button2, "End and start new|Keep current")
      local calls, realFinish, realStart = {}, F.FinishVerb, F.Start
      with(F, {
        FinishVerb = function(self) calls[#calls + 1] = "FinishVerb"; return realFinish(self) end,
        Start = function(self) calls[#calls + 1] = "Start"; return realStart(self) end,
      }, function()
        dialog().OnAccept(nil, shown[1].data)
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
    dialog().OnCancel(nil, shown[1].data, "clicked")
    assertTrue(F:Active() == s and s.pauseReason == "manual", "the session is untouched")
    assertEqual(FO:Answered(), 2648, "Keep current answers the instance")
  end)
end)

-- ── no nagging ───────────────────────────────────────────────────────────────────────────────

test("FarmOffer: after Not now, a zone change inside, a run-back, a reload and a reset run of it stay quiet", function()
  -- red under: a popup on every wipe run-back, or a reload that forgets the answer.
  world(function(shown)
    enter(2648, "The Rookery")
    zone()
    zone()
    assertEqual(#shown, 1, "a zone change inside the instance asks nothing new")
    dialog().OnCancel(nil, shown[1].data, "clicked")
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
    dialog().OnCancel(nil, shown[1].data, "clicked")
    leave(); zone()
    enter(2649, "Cinderbrew Meadery"); zone()
    assertEqual(#shown, 2, "a new instance asks")
    assertEqual(shown[2].name, "Cinderbrew Meadery")
  end)
end)

test("FarmOffer: leaving before answering hides the popup unanswered, so re-entering asks again", function()
  -- red under: a popup left on screen in the open world, or an unanswered offer treated as answered.
  world(function(shown, hidden)
    enter(2648, "The Rookery"); zone()
    leave(); zone()
    assertEqual(table.concat(hidden, ","), FO.POPUP, "the popup was hidden")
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
  -- red under: a switch that only gates the popup while the events stay registered (a draw gate).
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
    assertEqual(table.concat(hidden, ","), FO.POPUP, "the dungeon offer went with its switch")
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
    assertEqual(table.concat(hidden, ","), FO.POPUP, "the shown offer went with the stand-down")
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

test("FarmOffer: a newer show's override is not an answer", function()
  -- red under: the OnCancel guard on reason "override" removed, so a replaced popup records a
  -- 'Not now' the player never gave.
  world(function(shown)
    enter(2648, "The Rookery"); zone()
    local before = FO._shown
    dialog().OnCancel(nil, shown[1].data, "override")
    assertEqual(FO:Answered(), nil, "override answers nothing")
    assertTrue(FO._shown == before, "the shown offer is untouched")
  end)
end)

test("FarmOffer: a popup the client refuses to draw is not marked shown, and the next read asks again", function()
  -- red under: _shown set before StaticPopup_Show with its nil ignored (a phantom popup), or
  -- _current set so every later zone event inside the instance stays quiet.
  world(function(shown)
    enter(2648, "The Rookery")
    refuse = true
    zone()
    assertEqual(#shown, 0, "nothing drawn")
    assertEqual(FO._shown, nil, "no phantom popup")
    assertTrue(FO._current ~= 2648, "the instance is not handled")
    refuse = nil
    zone()
    assertEqual(#shown, 1, "the next settled read asks")
  end)
end)

test("FarmOffer: entering a different instance drops the answer even unanswered there", function()
  -- red under: offerAnswered cleared only by a new answer, so A stays quiet forever once the player
  -- walks out of B's popup, or B's kind switch keeps it quiet.
  world(function(shown)
    enter(2648, "The Rookery"); zone()
    dialog().OnCancel(nil, shown[1].data, "clicked")
    assertEqual(FO:Answered(), 2648)
    leave(); zone()
    enter(2649, "Cinderbrew Meadery"); zone()   -- B asks; the player walks out unanswered
    assertEqual(#shown, 2)
    assertEqual(FO:Answered(), nil, "inside B the answer for A is dropped")
    leave(); zone()
    enter(2648, "The Rookery"); zone()
    assertEqual(#shown, 3, "A asks again after B")
    dialog().OnCancel(nil, shown[3].data, "clicked")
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
  -- red under: NoteStart leaving the popup up, so Start session reads as broken (it records and
  -- skips F:Start because a session is now open).
  world(function(shown, hidden)
    enter(2648, "The Rookery"); zone()
    assertEqual(shown[1].data.what, "start")
    F:Start()   -- the panel, the binding or /lh farm start
    assertEqual(table.concat(hidden, ","), FO.POPUP, "the popup went")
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
    assertEqual(table.concat(hidden, ","), FO.POPUP, "the replace popup went with the finish")
    assertEqual(FO._shown, nil)
    assertEqual(F:Active(), nil)
  end)
end)

test("FarmOffer: the master switch off while an offer shows hides it and unregisters both events", function()
  world(function(_, hidden)
    enter(2648, "The Rookery"); zone()
    assertTrue(FO._shown ~= nil)
    NS.Schema:Set("settings.farm.offer.enabled", false)
    assertEqual(table.concat(hidden, ","), FO.POPUP, "the shown offer went")
    assertEqual(offerEvents(), "", "no event registered")
  end)
end)

test("FarmOffer: a profile switch to one with the offer off hides a shown offer and unregisters", function()
  -- red under: the listener deaf to SETTINGS_CHANGED "profile".
  world(function(_, hidden)
    enter(2648, "The Rookery"); zone()
    NS.db.profile.settings.farm.offer.enabled = false   -- the adopted profile's value
    NS.Schema:AdoptProfile()
    assertEqual(table.concat(hidden, ","), FO.POPUP, "the shown offer went")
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
    assertEqual(table.concat(hidden, ","), FO.POPUP, "the pvp switch hides the arena offer")
  end)
end)

test("FarmOffer: leaving the instance hides its offer even when a simulation has started", function()
  -- red under: the simulation gate ahead of the leave-hide, so a stale popup outlives the walk-out
  -- and its accept writes to the simulation's farm store.
  world(function(_, hidden)
    enter(2648, "The Rookery"); zone()
    leave()
    with(NS.Sim, { IsActive = function() return true end }, function() zone() end)
    assertEqual(table.concat(hidden, ","), FO.POPUP, "hidden on the walk-out")
    assertEqual(FO._shown, nil)
  end)
end)

test("FarmOffer: the Farm page's General rows carry two subsections and the kinds need the master", function()
  -- red under: the session rows unheaded (options-ui-§7), or a kind switch live-looking while the
  -- master is off (options-ui-§21, §22).
  local SF = NS.SchemaFarm
  for _, leaf in ipairs({ "headlineBasis", "headlineValue", "pauseOnAFK", "idleMinutes", "showPanelOnStart", "keep" }) do
    assertEqual(NS.Schema:FindRow("settings.farm." .. leaf).subgroup, "Session", leaf .. " subsection")
  end
  local master = NS.Schema:FindRow("settings.farm.offer.enabled")
  assertEqual(master.subgroup, "Instances")
  assertEqual(master.disabledIf, nil, "the master switch is never grayed")
  for _, leaf in ipairs({ "party", "raid", "scenario", "pvp" }) do
    local r = NS.Schema:FindRow("settings.farm.offer." .. leaf)
    assertEqual(r.subgroup, "Instances")
    assertTrue(r.disabledIf == SF._offerOff, leaf .. " grays under the master")
    assertTrue(r.tooltip:find(SF.NEEDS_OFFER, 1, true) ~= nil, leaf .. " says what it needs")
  end
  assertEqual(SF._offerOff(), false, "master on: live")
  NS.Schema:Set("settings.farm.offer.enabled", false)
  local off = SF._offerOff()
  NS.Schema:Set("settings.farm.offer.enabled", true)
  assertEqual(off, true, "master off: grayed")
end)
