local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

-- ── THE DISABLED STATE IS TOTAL (slash-commands-§7) ───────────────────────────────────────────
--
-- The conformance suite that section makes a MUST, and it exists because a definition with no test
-- is what produced eleven draw gates. This addon shipped one of them: `settings.enabled` was an
-- upvalue modules/Collector.lua read at the top of OnChatMsgLoot, and CHAT_MSG_LOOT stayed
-- registered — so the client went on walking the registration list on every loot line in the raid,
-- building the argument frame and entering Lua for an addon the player had switched off.
--
-- EVERY NEGATIVE CASE HERE ASSERTS ON THE REGISTRATION SET, through the kit's recording mock, and
-- never on a handler's return value. That is the whole design of the file rather than a preference:
-- an early return is exactly what a draw gate does, so a suite written against one CERTIFIES the
-- thing it exists to catch. `M.__registrations()` removes an entry on the matching unregister, which
-- is what makes "nothing is registered" falsifiable in the useful direction.
--
-- AND `M.__fire` RATHER THAN `__fire` ON A FRAME. A frame's OnEvent runs whether or not the frame
-- ever registered, so a case that only fires an event passes against broken code. `M.__fire`
-- dispatches to the LIVE registration set and nothing else, which is what the client does.

local ENABLED = "settings.enabled"
local TDP = dofile("tests/mock_tooltip_data.lua")

--- Write the switch through the addon's SINGLE WRITE SEAM, never by calling a teardown function.
--- §7 step 2 asks for exactly this: the test has to exercise the route the checkbox and the verb
--- take, because a suite that called `NS.StandDown()` directly would pass on an addon whose
--- checkbox was wired to nothing.
local function setEnabled(v) NS.Schema:Set(ENABLED, v) end

--- A registration as a comparable string, WITHOUT its target's identity.
---
--- The target is deliberately left out. Three of the four registration owners subscribe on a
--- PRIVATE bus target built fresh by `NS.NewBusTarget()` (core/LootHistory.lua), so a stand-up
--- produces new tables holding the same subscriptions — and a comparison keyed on table identity
--- would report a correct restoration as a total mismatch. What §7 asks is that the addon watches
--- the same things again, which is what this compares.
local function key(r)
  return (r.kind or "?") .. ":" .. tostring(r.event) .. ":" .. tostring(r.unit)
end

local function regSet()
  local out = {}
  for _, r in ipairs(M.__registrations()) do out[#out + 1] = key(r) end
  table.sort(out)
  return out
end

local function setOf(list)
  local t = {}
  for _, v in ipairs(list) do t[v] = (t[v] or 0) + 1 end
  return t
end

--- Which of `want`'s entries are missing from `got`, as a readable line.
local function missing(want, got)
  local have, out = setOf(got), {}
  for _, k in ipairs(want) do
    if not have[k] then out[#out + 1] = k end
  end
  return table.concat(out, ", ")
end

--- The registrations this ADDON owns, named rather than counted. §7 asks for the assertion "by
--- count AND by name", and a count alone passes an addon that unregistered the cheap seven and kept
--- the expensive one. Spelled out here rather than derived from the modules, because a list read off
--- the implementation agrees with it however wrong it gets.
local OWNED = {
  "event:PLAYER_ENTERING_WORLD:nil",
  "event:CHAT_MSG_LOOT:nil",
  "event:CHAT_MSG_CURRENCY:nil",
  "event:CHAT_MSG_MONEY:nil",
  "event:LOOT_CLOSED:nil",
  "event:LOOT_OPENED:nil",
  "event:ENCOUNTER_START:nil",
  "event:ENCOUNTER_END:nil",
  "event:CHALLENGE_MODE_START:nil",
  "event:CHALLENGE_MODE_COMPLETED:nil",
  "event:TRADE_ACCEPT_UPDATE:nil",
  "event:QUEST_TURNED_IN:nil",
  "event:ZONE_CHANGED_NEW_AREA:nil",
  "event:CHALLENGE_MODE_RESET:nil",
  -- modules/Reputation.lua (Record reputation defaults on); its SettingsChanged is named below.
  "event:FACTION_STANDING_CHANGED:nil",
  -- modules/Appearance.lua (Record appearances defaults on, Retail; on WoW Forever the default Loot
  -- feed takes appearances, F43).
  "event:TRANSMOG_COLLECTION_SOURCE_ADDED:nil",
  "event:TRANSMOG_COLLECTION_SOURCE_REMOVED:nil",
  "event:PLAYER_REGEN_DISABLED:nil",
  "event:PLAYER_REGEN_ENABLED:nil",
  "unit:UNIT_SPELLCAST_SUCCEEDED:player",
  "message:Ka0s_LootHistory_SettingsChanged:nil",
  "message:Ka0s_LootHistory_HistoryChanged:nil",
  "message:Ka0s_LootHistory_RecordAdded:nil",
  -- modules/Reconciler.lua (trackLedger defaults on): the holdings capture events. Its
  -- SettingsChanged subscription is already named above, on its own private target.
  "event:BAG_UPDATE:nil",
  "event:BAG_UPDATE_DELAYED:nil",
  "event:PLAYER_EQUIPMENT_CHANGED:nil",
  "event:PLAYER_MONEY:nil",
  "event:ACCOUNT_MONEY:nil",
  "event:CURRENCY_DISPLAY_UPDATE:nil",
  "event:PLAYERBANKSLOTS_CHANGED:nil",
  "event:PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED:nil",
  "event:PLAYER_INTERACTION_MANAGER_FRAME_SHOW:nil",
  "event:PLAYER_INTERACTION_MANAGER_FRAME_HIDE:nil",
  "event:CURRENCY_TRANSFER_LOG_UPDATE:nil",
  "event:MAIL_INBOX_UPDATE:nil",
  "event:OWNED_AUCTIONS_UPDATED:nil",
  -- modules/AttributionOut.lua: the ledger's loss-side mail and guild-bank events, on `__outEv`.
  "event:MAIL_SEND_SUCCESS:nil",
  "event:MAIL_FAILED:nil",
  "event:ADDON_LOADED:nil",
  -- modules/HoldingsTip.lua: the Open in Loot History hint re-reads its key on a rebind (#34, D28).
  "event:UPDATE_BINDINGS:nil",
  -- modules/HoldingsTab.lua: repaints the Holdings pane when the Reconciler's flush lands.
  "message:Ka0s_LootHistory_HoldingsChanged:nil",
}
-- The warband bank's two events are Retail-only (R1, clients-§4), and so are the keystone's four
-- (R2): WoW Forever registers none of them. The appearances' two serve both since #43 (F43).
local RETAIL_ONLY_EVENTS = { ["event:ACCOUNT_MONEY:nil"] = true, ["event:PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED:nil"] = true,
  ["event:CHALLENGE_MODE_START:nil"] = true, ["event:CHALLENGE_MODE_COMPLETED:nil"] = true,
  ["event:ZONE_CHANGED_NEW_AREA:nil"] = true, ["event:CHALLENGE_MODE_RESET:nil"] = true }
if T.forever then
  for i = #OWNED, 1, -1 do if RETAIL_ONLY_EVENTS[OWNED[i]] then table.remove(OWNED, i) end end
end

--- WHAT SURVIVES, AND WHY THE SET IS NOT SIMPLY EMPTY. §7 exempts a short named list as SETUP
--- rather than feature, and one item on it registers: the settings PANEL's body subscribes to the
--- history bus so its counts stay live (settings/Panel.lua). The panel stays listed in Blizzard's
--- tree with its Enable checkbox live while the addon is off — that registration is what replaces
--- the things a disabled addon can no longer do for itself — so it is not a survivor of the
--- stand-down, it is one of the things the stand-down is defined not to reach.
---
--- The statement is therefore made in two halves, and together they are as strong as "empty": every
--- registration this addon OWNS is gone, and NOTHING that survives is a game event. The panel
--- subscribes to messages only, so a game-event survivor of any kind is the draw gate.
--- The five TARGETS this addon registers on, as a set, read off the addon itself.
---
--- KEYED BY TARGET AND NOT BY NAME, because the addon and the settings panel subscribe to the SAME
--- three message names — `SettingsChanged`, `HistoryChanged`, `RecordAdded` — and a survey that
--- dropped the target could not tell the Browser's live subscription from the panel's. Captured
--- while the addon is UP, and then reused after it goes down: a stand-down that nils its handle
--- without unregistering still has its registrations counted here, because this set remembers the
--- table even after the module forgets it.
local function featureTargets()
  local t = {}
  -- Walked by count, not ipairs: a target that is nil (NS.Appearance._settings on WoW Forever, which
  -- lacks the feature) must not end the walk early.
  local list = { NS.addon, NS.Collector.__ev, NS.Browser.__ev, NS.Analytics.__ev,
                 NS.Attribution.__spellFrame, NS.Attribution.__outEv, NS.Reconciler.__ev, NS.Reconciler._settings,
                 NS.Reputation._settings, NS.Appearance._settings,
                 NS.HoldingsTab.__ev, NS.Timeline.__ev, NS.GoldTab.__ev, NS.GoldBroker.__ev, NS.HoldingsTally.__ev,
                 NS.HoldingsTip.__ev, NS.HoldingsAPI.__ev,
                 NS.Toasts.__ev, NS.Toasts.__rows, NS.FarmPanel.__ev, NS.FarmDetails.__ev, NS.FarmTab.__ev,
                 NS.FarmOffer.__ev, NS.FarmOffer._settings }
  for i = 1, table.maxn(list) do
    if list[i] then t[list[i]] = true end
  end
  return t
end

--- Every live registration held by one of `targets`, by name, sorted.
---
--- ONE EXCLUSION, and it is about the harness rather than the addon: `NS.addon` is also `NS.bus`,
--- the shared message bus, and a suite that ran earlier can leave a probe subscribed to it. The
--- addon itself subscribes to NO message on that target — every module uses a private bus target
--- (core/LootHistory.lua's NS.NewBusTarget), precisely so two consumers cannot clobber each other —
--- so a message there is somebody else's and never a survivor of this stand-down. Its game EVENTS
--- are very much this addon's and are counted.
local function liveOn(targets)
  local out = {}
  for _, r in ipairs(M.__registrations()) do
    if targets[r.target] and not (r.target == NS.addon and r.kind == "message") then
      out[#out + 1] = key(r)
    end
  end
  table.sort(out)
  return out
end

--- Every LIVE registration that is a game event rather than a message — the half of the set the
--- setup exemption cannot account for.
local function liveGameEvents()
  local out = {}
  for _, r in ipairs(M.__registrations()) do
    if r.kind ~= "message" then out[#out + 1] = key(r) end
  end
  table.sort(out)
  return out
end

--- Bring the addon up the way the client does — `addon:OnEnable`, not a fan-out of Enable calls —
--- and open the window, so there is something drawn to take down.
---
--- FIRST, CLOSE EVERY SETTINGS PAGE AN EARLIER SUITE LEFT ON SCREEN. Since LibKa0s v1.46.1 the
--- library's combat lock (options-ui-§2) registers PLAYER_REGEN_DISABLED / _ENABLED while one of its
--- pages is on screen, and correctly keeps them while that page stays up — a stood-down addon's
--- settings window stays usable, and its lock with it. The panel suites show pages and never close
--- them, so without this the baseline would carry the library's two REGEN registrations, which are
--- not this addon's and are not a survivor of the stand-down. The kit mock's Hide fires no script,
--- hence the explicit OnHide that lets the library let go.
---
--- AND LET THE SKIN LIBRARY'S LOGIN RETRY SETTLE. Since LibKa0s v1.78.0 the first RegisterOwner
--- (core/SkinSetup.lua) makes LibKa0s-Skin-1.0's EllesmereUI retry frame, registered for
--- ADDON_LOADED and PLAYER_LOGIN; in the client PLAYER_LOGIN fires once, long before a player can
--- switch the addon off, and the frame unregisters both. The headless run never fires it, so the
--- frame would stand in the baseline as two game events that are the library's, not this addon's,
--- and not a survivor of the stand-down. Delivering the one login event the client delivers puts
--- the frame where every real session has it.
local function bringUp()
  local optionsLib = M.LibStub("LibKa0s-Options-1.0", true)
  -- Snapshot first: each OnHide re-syncs the lock, which drops OTHER off-screen pages from
  -- __shownPages, and clearing a key other than the current one under pairs() can skip a page.
  local pages = {}
  for ctx in pairs(optionsLib and optionsLib.__shownPages or {}) do pages[#pages + 1] = ctx end
  for _, ctx in ipairs(pages) do
    ctx.panel:Hide()
    ctx.panel:__fire("OnHide")
  end
  -- And re-sync once at the end: a page whose OnHide does not reach the lock (the Profiles page an
  -- earlier suite built) would otherwise leave the last sync's registration standing.
  if optionsLib and optionsLib.__syncCombatEvents then optionsLib.__syncCombatEvents() end
  local skinLib = M.LibStub("LibKa0s-Skin-1.0", true)
  local retry = skinLib and skinLib.__euiEventFrame
  if retry then retry:__fire("OnEvent", "PLAYER_LOGIN") end
  -- Likewise the library's two loading-screen frames (LibKa0s v1.137.0): ForeverDBLoad's scheduler
  -- frame, made at file load, and Stepper's idle frame, made on the first WhenIdle job, each hear
  -- PLAYER_ENTERING_WORLD once and unregister it. The client fires it long before a player can
  -- switch the addon off; the headless run never does, so it is delivered here.
  local fdb = M.LibStub("LibKa0s-ForeverDB-1.0", true)
  if fdb and fdb.__loadFrame then fdb.__loadFrame:__fire("OnEvent", "PLAYER_ENTERING_WORLD") end
  local stepper = M.LibStub("LibKa0s-Stepper-1.0", true)
  if stepper and stepper.__idleFrame then stepper.__idleFrame:__fire("OnEvent", "PLAYER_ENTERING_WORLD") end
  setEnabled(true)
  NS.addon:OnEnable()
  NS.Analytics:Enable()
  NS.Browser:Show()
end

local function shownNames()
  local t = {}
  for _, f in ipairs(M.__shownFrames()) do t[f] = true end
  return t
end

-- ── 1. baseline ───────────────────────────────────────────────────────────────────────────────

test("slash-commands-§7 step 1: enabled, the addon registers a NON-EMPTY set and draws", function()
  -- An addon that registers nothing when enabled passes every later assertion trivially, which is
  -- why §7 makes this step 1 rather than an implied precondition.
  bringUp()
  local R_on = regSet()
  assertTrue(#R_on > 0, "the enabled addon registered nothing at all")
  assertEqual(missing(OWNED, R_on), "",
    "the enabled addon is missing registrations this suite is written against")
end)

-- ── 2/3. the registration set is empty ────────────────────────────────────────────────────────

test("slash-commands-§7 step 3: disabling UNREGISTERS every event, unit-event and message the addon owns",
  function()
    -- THE ASSERTION THE WHOLE SUITE EXISTS FOR, and the one that reddens a draw gate. It is
    -- deliberately NOT written as "call a handler and assert it returned early": that is the draw
    -- gate passing its own test.
    -- red under: drop the UnregisterAllEvents / UnregisterEvent calls from NS.StandDown and the
    -- three modules' Disable, and put modules/Collector.lua's `if not enabled then return end`
    -- back — the addon behaves identically from the outside and every entry below survives.
    bringUp()
    local targets = featureTargets()
    assertEqual(missing(OWNED, liveOn(targets)), "",
      "the baseline is not what this case is written against")
    setEnabled(false)
    assertEqual(table.concat(liveOn(targets), ", "), "",
      "these registrations survived the disabled state")
    assertEqual(table.concat(liveGameEvents(), ", "), "",
      "a GAME EVENT is still registered: the setup exemption reaches messages, never these")
    -- The two capture owners' private settings listeners go with the stand-down (spec §8).
    assertEqual(NS.Reputation._settings, nil, "the Reputation owner's settings target survived")
    assertEqual(NS.Appearance._settings, nil, "the Appearance owner's settings target survived")
    setEnabled(true)
  end)

test("slash-commands-§7: the stand-down drops the reputation baseline and its pending seed", function()
  -- red under: Reputation:DisableCapture without its ResetState, which leaves a stale baseline (and a
  -- seed still armed) for the stand-up to diff against.
  local PM = dofile("tests/mock_progress.lua")
  local h = PM.install(M)
  local ok, err = pcall(function()
    bringUp()
    h.faction(72, { name = "Stormwind", reaction = 5, standing = 3000 })
    h.list = { { id = 72, depth = 0 } }
    assertTrue(NS.Reputation:Seed(true))
    assertTrue(NS.Reputation:Baseline(72) ~= nil, "precondition: the baseline holds the faction")
    setEnabled(false)
    assertEqual(NS.Reputation:Baseline(72), nil, "the stand-down cleared the baseline")
    assertEqual(NS.Reputation._seedTimer, nil, "and left no seed armed")
  end)
  setEnabled(true)
  NS.Reputation:ResetState()
  h.uninstall()
  if not ok then error(err, 0) end
end)

test("slash-commands-§7: the stand-down clears every toast feed, and the stand-up keeps the instances", function()
  -- red under: Toasts:Disable without its Clear() (an entry left waiting, the Feed's clock armed) or
  -- without its Release() (a stand-down in combat coming back up still holding every gain). The
  -- entry waits on a held feed, so no row is painted (modules/ToastFeed.lua, Toasts:Enable).
  local ok, err = pcall(function()
    bringUp()
    local main = NS.Toasts:Feed("main")
    assertTrue(main ~= nil, "precondition: the stand-up built the Main feed")
    main:Hold()
    NS.Toasts:OnGain({ kind = "GOLD", dir = "IN", qty = 500 })
    assertEqual(main:Stats().waiting, 1, "precondition: a gain waits on the held Main feed")
    setEnabled(false)
    for _, fid in ipairs(NS.Constants.TOAST_FEEDS) do
      local s = NS.Toasts:Feed(fid):Stats()
      assertEqual(s.live + s.waiting + s.dropping, 0, fid .. ": an entry survived the stand-down")
      assertFalse(s.awake, fid .. ": the Feed's clock is still armed")
      assertTrue(s.locked, fid .. ": the feed is not locked again")
      assertFalse(s.held, fid .. ": the stand-down left the feed holding")
    end
    setEnabled(true)
    assertTrue(NS.Toasts:Feed("main") == main, "the stand-up reuses the feed instance")
  end)
  setEnabled(true)
  if NS.Toasts:Feed("main") then NS.Toasts:Feed("main"):Clear(); NS.Toasts:Feed("main"):Release() end
  if not ok then error(err, 0) end
end)

--- A stable text form of a table, keys sorted, for "is this store byte-for-byte what it was".
local function dump(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local out = {}
  for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end

test("slash-commands-§7 step 3: a row written while stood down tallies NO daily rollup cell", function()
  -- The rollup's write hook (modules/Rollup.lua) is a NS.Database:OnWrite function, not an event or
  -- message registration, so the survey above cannot see it: this proof is behavioral.
  -- red under: drop NS.Rollup from NS.StandDown's Disable list -- the hook stays on the Database and
  -- the stood-down Add below writes an in-tally for A-R.
  bringUp()
  local g, h = NS.db.global, NS.db.global.history
  local savedDaily = g.daily
  g.daily = {}
  local n = #h
  NS.Database:Add({ ts = os.time(), dir = "IN", kind = "GOLD", holder = "A-R", quantity = 1 })
  assertTrue(next(g.daily) ~= nil, "precondition: with the addon up, the same Add does tally")
  h[n + 1] = nil
  g.daily = {}
  local before = dump(g.daily)
  setEnabled(false)
  NS.Database:Add({ ts = os.time(), dir = "IN", kind = "GOLD", holder = "A-R", quantity = 1 })
  assertEqual(dump(g.daily), before, "a stood-down addon wrote a daily rollup cell")
  h[n + 1] = nil
  g.daily = savedDaily
  setEnabled(true)
end)

test("slash-commands-§7 step 3: an open farm session holds its rows, lifecycle events, GAIN receiver, hook, "
  .. "ticker, price pass and panel tick only while up; stood down it pauses, tallies nothing, and the stand-up "
  .. "resumes it", function()
  -- The farm session (#39, farm spec §11.1) registers nothing with no session open, so step 1's
  -- baseline cannot see it; this case opens one. The write hook is a Database:OnWrite function, so
  -- that half of the proof is behavioral, as for the rollup above.
  -- red under: drop method("Farm", "Disable") from NS.StandDown -- the rows, events, message, the
  -- idle ticker, the price pass and the farm set survive, and the stood-down REPAIR row is counted
  -- as a cost; or drop method("FarmPanel", "Hide") -- the panel and its 1 Hz OnUpdate stay up.
  bringUp()
  local F, g, cf = NS.Farm, NS.db.global, M.DEFAULT_CHAT_FRAME
  local savedFarm, savedAdd, h = g.farm, cf.AddMessage, g.history
  g.farm, cf.AddMessage = {}, function() end
  local n = #h
  local ok, err = pcall(function()
    local s = F:Start()
    local targets = { [F.__ev] = true, [F.__unitFrame] = true }
    assertEqual(table.concat(liveOn(targets), ", "), table.concat({
      "event:CHAT_MSG_COMBAT_XP_GAIN:nil", "event:LOGOUT_CANCEL:nil", "event:PLAYER_CAMPING:nil", "event:PLAYER_DEAD:nil",
      "event:PLAYER_LOGOUT:nil", "event:PLAYER_QUITING:nil", "event:PLAYER_TARGET_CHANGED:nil", "event:ZONE_CHANGED:nil", "event:ZONE_CHANGED_INDOORS:nil",
      "event:ZONE_CHANGED_NEW_AREA:nil", "message:Ka0s_LootHistory_Gain:nil",
      "unit:PLAYER_FLAGS_CHANGED:player" }, ", "), "an open session's registrations")
    local function armed(handle)
      for _, x in ipairs(M.__timers()) do if handle and x == handle.timer then return true end end
      return false
    end
    local tick = F._tick
    assertTrue(armed(tick), "the idle ticker is armed")
    assertTrue(NS.GainFeed._farm ~= nil, "the gain feed holds the farm set")
    -- An item gain with no row carries no price, so it queues the deferred price pass.
    F:OnGain({ kind = "ITEM", dir = "IN", id = 2589, qty = 1, quality = 1, source = "KILL", origin = "chat",
      link = "|Hitem:2589|h[Linen Cloth]|h" })
    local price = F._price
    assertTrue(armed(price), "the price pass is armed")
    local panel = NS.FarmPanel:Window()
    assertTrue(panel ~= nil and panel:GetScript("OnUpdate") ~= nil, "the shown, running panel ticks")
    setEnabled(false)
    assertEqual(table.concat(liveOn(targets), ", "), "", "a farm registration survived the stand-down")
    assertEqual(F._tick, nil, "the idle ticker survived")
    assertFalse(armed(tick), "the idle ticker's timer was canceled")
    assertEqual(F._price, nil, "the price pass survived")
    assertFalse(armed(price), "the price pass's timer was canceled")
    assertEqual(panel:GetScript("OnUpdate"), nil, "the panel's OnUpdate survived the stand-down")
    assertFalse(panel:IsShown(), "the panel stayed up")
    assertEqual(NS.GainFeed._farm, nil, "the farm set survived")
    assertEqual(s.pauseReason, "standDown", "the running session paused standDown")
    NS.Database:Add({ ts = os.time(), dir = "OUT", kind = "GOLD", holder = NS.Util.PlayerKey(),
      quantity = 5000, source = "REPAIR" })
    assertEqual(next(s.costs), nil, "a REPAIR row written while stood down was counted")
    setEnabled(true)
    assertEqual(s.pauseReason, nil, "the stand-up resumed the standDown pause")
    assertTrue(s.runningSince ~= nil, "and the clock runs again")
    assertTrue(NS.GainFeed._farm ~= nil, "the stand-up handed the gain feed the farm set again")
    assertEqual(#liveOn(targets), 12, "the registrations are back (the two LH-FK rows among them)")
    assertTrue(armed(F._price), "the stand-up re-armed the pending price pass")
  end)
  for i = #h, n + 1, -1 do h[i] = nil end
  if F:Active() then F:Finish("manual", os.time()) end
  g.farm, cf.AddMessage = savedFarm, savedAdd
  setEnabled(true)
  if not ok then error(err, 0) end
end)

test("slash-commands-§7 step 3: a held ledger-reset offer is dropped by NS.StandDown, never shown after", function()
  -- red under: drop the NS.DropLedgerResetOffer call from NS.StandDown -- the one-shot
  -- PLAYER_REGEN_ENABLED target survives and the popup appears from a game event while off.
  bringUp()
  local g, realCombat, realShow = NS.db.global, M.InCombatLockdown, M.StaticPopup_Show
  local savedH, savedPending, savedPrompt = g.history, g.resetPromptPending, g.resetPrompt
  local function regen()
    local n = 0
    for _, r in ipairs(M.__registrations()) do
      if r.event == "PLAYER_REGEN_ENABLED" then n = n + 1 end
    end
    return n
  end
  local shown = {}
  g.history, g.resetPrompt, g.resetPromptPending = { {} }, nil, true
  M.StaticPopup_Show = function(which) shown[#shown + 1] = which end
  M.InCombatLockdown = function() return true end
  local before = regen()
  NS.OfferLedgerReset()
  assertEqual(regen(), before + 1, "the combat-held offer did not register its one-shot target")
  setEnabled(false)
  assertEqual(regen(), before - before, "the held offer survived NS.StandDown")
  M.InCombatLockdown = function() return false end
  M.__fire("PLAYER_REGEN_ENABLED")
  assertEqual(#shown, 0, "the reset popup appeared while the addon was stood down")
  setEnabled(true)
  M.StaticPopup_Show, M.InCombatLockdown = realShow, realCombat
  g.history, g.resetPromptPending, g.resetPrompt = savedH, savedPending, savedPrompt
end)

test("slash-commands-§7 step 3: an \"Export first\" re-ask does not pop the reset prompt during NS.StandDown", function()
  -- red under: NS.DropLedgerResetOffer leaving NS._ledgerResetAfterExport set -- StandDown hides
  -- the export window after dropping the offer, and its OnHide hook showed the popup on an addon
  -- that had just been switched off. The kit's Hide fires no script, so the window's Hide is
  -- wrapped to fire OnHide as the client does.
  bringUp()
  local g, realShow = NS.db.global, M.StaticPopup_Show
  local savedH, savedPending, savedPrompt = g.history, g.resetPromptPending, g.resetPrompt
  g.history, g.resetPrompt, g.resetPromptPending = { {} }, nil, true
  local shown = {}
  M.StaticPopup_Show = function(which) shown[#shown + 1] = which end
  NS.Export:Open({ title = "Export History", providers = {}, csv = function() return "" end })
  local win = NS.Export:Window()
  local ok, err = pcall(function()
    assertTrue(win ~= nil, "the export window did not open")
    local realHide = win.Hide
    win.Hide = function(self) realHide(self); self:__fire("OnHide") end
    NS._ledgerResetAfterExport = true          -- the popup's "Export first" was clicked
    setEnabled(false)
    win.Hide = realHide
    assertEqual(#shown, 0, "the reset popup appeared while the addon was being stood down")
    assertEqual(NS._ledgerResetAfterExport, nil, "the re-ask flag survived the stand-down")
  end)
  setEnabled(true)
  NS._ledgerResetAfterExport = nil
  if win then win:Hide() end
  M.StaticPopup_Show = realShow
  g.history, g.resetPromptPending, g.resetPrompt = savedH, savedPending, savedPrompt
  if not ok then error(err, 0) end
end)

-- ── 4. nothing is left to wake up ─────────────────────────────────────────────────────────────

test("slash-commands-§7 step 4: every deferral the addon armed is CANCELED, not left to find a flag",
  function()
    -- The retention prune is the case that makes this more than bookkeeping: it is a
    -- SavedVariables write on a five-second fuse lit by PLAYER_ENTERING_WORLD, and `C_Timer.After`
    -- cannot be put out. A player who switched the addon off inside those five seconds got the
    -- write anyway, from a game event, while it was disabled.
    --
    -- MEASURED AS A DELTA. The kit's live-timer set is shared with every suite that ran before this
    -- one, so the absolute count is not this addon's to assert; what is this addon's is that the
    -- deferrals it armed are gone again. The baseline is read while the addon is DOWN: bringing it
    -- up can itself arm one (the Reconciler's resume reconcile, once a session has logged in), and
    -- that one has to be canceled by the stand-down too.
    setEnabled(false)
    local before = #M.__timers()
    bringUp()
    NS.State.cleanupDone = false
    assertTrue(M.__fire("PLAYER_ENTERING_WORLD") > 0, "the login handler must be registered")
    assertTrue(#M.__timers() > before, "PLAYER_ENTERING_WORLD must arm the retention deferrals")

    setEnabled(false)
    assertEqual(#M.__timers(), before, "a deferral was left armed on a stood-down addon")
    setEnabled(true)
  end)

test("slash-commands-§7 step 4: the skin notice's combat retry is CANCELED by the stand-down", function()
  -- red under: the bare C_Timer.After retry in NS.MaybeShowSkinNotice (LH-93) -- it outlived the
  -- stand-down and, once another addon had claimed the notice, wrote db.global.skinNotice from a timer.
  -- (Its `_G.C_Timer` read also missed the loader env's C_Timer, so headless it never armed at all.)
  local optionsLib = M.LibStub("LibKa0s-Options-1.0", true)
  local g = NS.db.global
  local savedSeen, savedClaim, savedLock = g.skinNotice, optionsLib.__noticeClaimed, M.InCombatLockdown
  local ok, err = pcall(function()
    setEnabled(false)
    local before = #M.__timers()
    bringUp()
    g.skinNotice, optionsLib.__noticeClaimed = nil, nil
    M.InCombatLockdown = function() return true end
    local q0, mid = #M.__timers, #M.__timers()   -- what the notice arms lands after q0
    local _, why = NS.MaybeShowSkinNotice()
    assertEqual(why, "combat", "in combat the notice is held for a retry")
    assertEqual(#M.__timers(), mid + 1, "the combat hold must arm its retry")
    optionsLib.__noticeClaimed = optionsLib.SKIN_NOTICE_VERSION   -- another addon claims it meanwhile
    setEnabled(false)
    assertEqual(#M.__timers(), before, "the notice retry was left armed on a stood-down addon")
    local live = {}
    for _, h in ipairs(M.__timers()) do live[h] = true end
    for i = q0 + 1, #M.__timers do   -- run only what the notice armed and is still live
      local t = M.__timers[i]
      if live[t.timer or t] then t.fn() end
    end
    assertEqual(g.skinNotice, nil, "a timer wrote the notice record after the stand-down")
  end)
  M.InCombatLockdown = savedLock
  g.skinNotice, optionsLib.__noticeClaimed = savedSeen, savedClaim
  setEnabled(true)
  assertTrue(ok, tostring(err))
end)

test("LIB-PCS-25: the skin notice's combat retry is the library's O.SkinNoticeArm, put out by the stand-down", function()
  -- red under: the hand-rolled NOTICE_RETRY block in core/SkinSetup.lua (no library arm to read), and
  -- under an adoption that forgets the stand-down's Cancel: the arm still reads its retry as armed,
  -- so the first combat ask after the stand-up would arm nothing.
  local optionsLib = M.LibStub("LibKa0s-Options-1.0", true)
  local g = NS.db.global
  local savedSeen, savedClaim, savedLock = g.skinNotice, optionsLib.__noticeClaimed, M.InCombatLockdown
  local ok, err = pcall(function()
    local src = assert(io.open("core/SkinSetup.lua", "rb")):read("*a")
    assertFalse(src:find("NOTICE_RETRY", 1, true) ~= nil, "the hand-rolled retry block is gone")
    setEnabled(false)
    bringUp()
    g.skinNotice, optionsLib.__noticeClaimed = nil, nil
    M.InCombatLockdown = function() return true end
    local _, why = NS.MaybeShowSkinNotice()
    assertEqual(why, "combat", "in combat the notice is held for a retry")
    local notice = NS._skinNotice()
    assertTrue(notice ~= nil and notice.Pending(), "the retry is armed on the library's notice arm")
    setEnabled(false)
    assertFalse(notice.Pending(), "the stand-down put the library's retry out")
    _, why = NS.MaybeShowSkinNotice()
    assertEqual(why, "standdown", "a stood-down ask only records")
    bringUp()
    _, why = NS.MaybeShowSkinNotice()
    assertEqual(why, "combat")
    assertTrue(NS._skinNotice().Pending(), "a combat ask after the stand-up arms a fresh retry")
  end)
  if NS.CancelSkinNoticeRetry then NS.CancelSkinNoticeRetry() end
  M.InCombatLockdown = savedLock
  g.skinNotice, optionsLib.__noticeClaimed = savedSeen, savedClaim
  setEnabled(true)
  assertTrue(ok, tostring(err))
end)

-- ── 5. every frame is hidden, and stays hidden ────────────────────────────────────────────────

test("slash-commands-§7 step 5: the window goes down, and the SHOW LADDER is what keeps it down", function()
  -- §7 asks for hiding enforced AT THE SOURCE rather than imperatively, for the reason
  -- performance-§6 already gives about suspend: hidden frames come back. A combat transition, a
  -- settings change or the next ApplyVisibility re-shows the window behind the switch's back, and
  -- the addon is then visibly running while it claims to be off.
  -- F_on IS A DELTA, and it has to be: the settings panel's canvases are built and shown by the
  -- suites that ran before this one, and they are SETUP — §7 keeps the panel listed and live while
  -- the addon is off, which is what replaces the things it can no longer do for itself. What this
  -- case owns is the frames BRINGING THE ADDON UP put on the screen.
  setEnabled(false)
  local before = shownNames()
  bringUp()
  local F_on = {}
  for f in pairs(shownNames()) do
    if not before[f] then F_on[f] = true end
  end
  assertTrue(next(F_on) ~= nil, "bringing the addon up must draw something for this to be about")
  assertTrue(NS.Browser:GetWindow() ~= nil and NS.Browser:GetWindow():IsShown(),
    "the window must be up before this asks whether it goes down")

  setEnabled(false)
  for f in pairs(F_on) do
    assertFalse(f:IsShown(), "a frame that was shown is still shown on a disabled addon")
  end
  -- The source, not the symptom: every route into the window asks this one question.
  assertFalse(NS.Browser:VisibilityAllows(),
    "the show ladder must answer NO while the addon is stood down")
  NS.Browser:Show()
  assertTrue(NS.Browser:GetWindow() == nil or not NS.Browser:GetWindow():IsShown(),
    "the window came back on a disabled addon")
  setEnabled(true)
end)

-- ── 6. fire everything anyway ─────────────────────────────────────────────────────────────────

test("slash-commands-§7 step 6: firing every event it used to watch writes nothing, prints nothing, draws nothing",
  function()
    -- The client will not fire these, because nothing is registered — but a SURVIVOR would get
    -- them, and this is what says so. The combat-entry event is named explicitly because it is the
    -- one the collection's worst live example rides: an addon that writes `locked = true` and
    -- prints a line to chat on entering combat WHILE DISABLED, which is the failure in its purest
    -- form — the player's evidence that the addon is off is the absence of exactly that line.
    -- red under: any registration left in place by NS.StandDown; every one of them makes `M.__fire`
    -- reach a handler again, and the three surveys below stop being empty.
    -- The holdings tooltip's post calls cannot be removed (the third one-way funnel): its hooks are
    -- installed on the tooltip data double while the addon is up, and an item post call fired once
    -- it is down must write no line of its own.
    local tdp = TDP.install(M)
    local HT = NS.HoldingsTip
    local savedHooks = { HT._hookedItem, HT._hookedCurrency }
    HT._hookedItem, HT._hookedCurrency = nil, nil
    bringUp()
    local R_on = M.__registrations()
    setEnabled(false)

    local shownBefore = shownNames()
    M.__resetSvWrites()
    M.__resetPrinted()

    -- The live registry is empty by step 3, so `M.__fire` here would reach nothing and the three
    -- surveys would be true of a harness that dispatched nothing (testing-§12). Each event in R_on
    -- is fired AT the target that registered it, past the removed registration, and must reach at
    -- least one handler, per event; the combat-entry event by name with them.
    -- red under: a handler that writes SavedVariables with the latch held.
    local fired = {}
    for _, r in ipairs(R_on) do
      if r.kind ~= "message" then
        local n = M.__fireUnconditional(r.target, r.event, r.unit)
        fired[r.event] = (fired[r.event] or 0) + n
      end
    end
    assertTrue(fired.PLAYER_REGEN_DISABLED ~= nil, "the combat-entry event must be in R_on to be fired by name")
    for event, n in pairs(fired) do
      assertTrue(n >= 1, event .. " reached no handler: zero writes after zero dispatches proves nothing")
    end
    local writes = {}
    for _, w in ipairs(M.__svWrites()) do writes[#writes + 1] = w.path end
    assertEqual(table.concat(writes, ", "), "",
      "a game event wrote SavedVariables while the addon was disabled")
    assertEqual(table.concat(M.__printed(), " | "), "",
      "a game event printed to chat while the addon was disabled")
    for _, f in ipairs(M.__shownFrames()) do
      assertTrue(shownBefore[f], "a game event shed a frame onto the screen while disabled")
    end
    local tip = tdp.tooltip("GameTooltip")
    NS.db.global.holdings[T.nameKey("Zed")] = { items = { [990101] = { bags = 3 } }, scanned = {}, meta = {} }
    tdp.show(tip, "Item", { id = 990101 })
    local lines = #tip.__lines
    NS.db.global.holdings[T.nameKey("Zed")] = nil
    HT._hookedItem, HT._hookedCurrency = savedHooks[1], savedHooks[2]
    tdp.uninstall()
    assertEqual(lines, 1, "a post call drew the holdings block on a stood-down addon")
    setEnabled(true)
  end)

--- The chat lines `fn` prints.
local function capture(fn)
  local cf = M.DEFAULT_CHAT_FRAME
  local old, out = cf.AddMessage, {}
  cf.AddMessage = function(_, line) out[#out + 1] = line end
  local ok, err = pcall(fn)
  cf.AddMessage = old
  if not ok then error(err, 0) end
  return out
end

test("slash-commands-§7: disabling stops a running probe, and /lh probe start refuses while disabled (LH-106)", function()
  -- The probe registers on its own frame, started by the player, so step 1's baseline cannot see it.
  -- red under: drop method("Probe", "Stop") from STAND_DOWN_STEPS (every event survives and two of
  -- them write db.global.probe), or drop the stand-down refusal from P.Start.
  bringUp()
  local P, g = NS.Probe, NS.db.global
  local saved = g.probe
  g.probe = nil
  local ok, err = pcall(function()
    assertTrue(P.Start(), "precondition: the probe starts while the addon is on")
    local f = P._state.frame
    local targets = { [f] = true }
    assertTrue(#liveOn(targets) > 0, "precondition: the running probe registers")
    setEnabled(false)
    assertFalse(P.IsRunning(), "the stand-down stopped the probe")
    assertEqual(table.concat(liveOn(targets), ", "), "", "a probe event survived the stand-down")
    assertEqual(#P._state.timers, 0, "a pending bank snapshot survived")
    local store = P.Store(false)
    local n = #store.entries
    assertEqual(store.entries[n].kind, "stop", "the record is closed")
    for _, event in ipairs(P.EVENTS) do M.__fireUnconditional(f, event) end
    assertEqual(#store.entries, n, "an event wrote to the probe record while disabled")

    local out = capture(function() NS.Slash:OnSlash("probe start") end)
    assertEqual(table.concat(out, " | "), NS.PREFIX .. " " .. NS.Slash.DisabledLine(), "one refusal line")
    assertFalse(P.IsRunning(), "probe start ran while disabled")
    assertEqual(table.concat(liveOn(targets), ", "), "", "the refused start registered an event")
    assertEqual(#store.entries, n, "the refused start wrote an entry")
    capture(function() NS.Slash:OnSlash("probe clear") end)
    assertEqual(g.probe, nil, "clear still answers while disabled")
    setEnabled(true)
    assertFalse(P.IsRunning(), "the stand-up does not start the probe again")
  end)
  if P.IsRunning() then P.Stop() end
  g.probe = saved
  setEnabled(true)
  if not ok then error(err, 0) end
end)

-- ── 7. the slash surface, which is UNCHANGED ──────────────────────────────────────────────────

--- slash-commands-§2's live set, verbatim, and spelled out rather than read off the addon. The
--- standard narrowed this to `enable` and `help` at v2.56.0 and REVERSED it at v2.57.0: every one of
--- these answers normally while disabled, and so does the bare `/lh`, which opens the panel. That
--- last one is the case that settled it.
local RESERVED = {
  "help", "config", "version", "enable", "disable", "debug", "perf", "diagnostics",
  "get", "set", "list", "reset", "resetall",
}

--- The host verbs this addon keeps live besides the reserved set: its descriptor passes
--- `lib.LIVE_VERBS` plus these as `liveVerbs`, and settings/Schema.lua's LIVE_WHILE_DISABLED names
--- them too. `profile` (LibKa0s Slash minor 17) is a host verb, not a reserved one, so it is not in
--- the library's thirteen; a disabled addon still lists and switches profiles, because the profile
--- it switches to may be the one where the addon is on. `probe` is reserved (slash-commands-§2) but
--- not on the library's set, and the standard lets a host keep it live, a diagnostic (LH-91).
local HOST_LIVE = { "profile", "probe" }

--- The addon's own FEATURE verbs — the ones §2's SHOULD refuses. This addon takes that SHOULD, so
--- the suite pins the choice and it cannot drift silently.
local FEATURE = { "show", "hide", "toggle", "test", "purge", "farm" }

test("slash-commands-§7 step 7: every RESERVED verb and /lh profile still answer, and the bare /lh opens the panel",
  function()
    -- STEP 7 IS NOT THE STAND-DOWN — steps 1-6 are, and a green step 7 says nothing about whether
    -- the addon is inert. What it says is that the addon is still REACHABLE: a player has to be
    -- able to read and repair settings, and to reach the panel, while it is off, which is precisely
    -- when they are most likely to need to.
    bringUp()
    local byName = {}
    for _, c in ipairs(NS.COMMANDS) do byName[c[1]] = true end
    local args = { get = "settings.scale", set = "settings.scale 1", reset = "settings.scale",
                   debug = "off" }
    local realOpen, opens = NS.Panel.Open, 0
    NS.Panel.Open = function() opens = opens + 1 end
    local saved = {}
    for k, v in pairs(NS.db.global) do saved[k] = v end

    local ok, err = pcall(function()
      local live = {}
      for _, verb in ipairs(RESERVED) do live[#live + 1] = verb end
      for _, verb in ipairs(HOST_LIVE) do
        assertTrue(byName[verb], "/lh " .. verb .. " is a COMMANDS row")
        live[#live + 1] = verb
      end
      for _, verb in ipairs(live) do
        if byName[verb] then
          -- Re-asserted per verb, because `enable` in this very list turns the addon back on.
          setEnabled(false)
          local out = capture(function() NS.Slash:OnSlash(verb .. " " .. (args[verb] or "")) end)
          assertTrue(out[1] ~= NS.PREFIX .. " " .. NS.Slash.DisabledLine(),
            "/lh " .. verb .. " was refused, and §2 MUSTs that it keeps answering")
        end
      end
      -- The bare command, which is the case the reversal turned on.
      setEnabled(false)
      local was = opens
      capture(function() NS.Slash:OnSlash("") end)
      assertEqual(opens, was + 1, "the bare /lh must open the settings panel while disabled")
      -- And the way back, asserted on its effect rather than its output.
      capture(function() NS.Slash:OnSlash("enable") end)
      assertEqual(NS.Schema:Get(ENABLED), true, "/lh enable must still turn the addon on")
    end)

    NS.Panel.Open = realOpen
    for k in pairs(NS.db.global) do NS.db.global[k] = nil end
    for k, v in pairs(saved) do NS.db.global[k] = v end
    if not ok then error(err, 0) end
    setEnabled(true)
  end)

test("slash-commands-§7 step 7: /lh profile switches while disabled, and a profile where the addon is on brings it up", function()
  -- `settings.enabled` is profile-scoped, so the way back in may be a profile rather than a verb.
  -- red under: `profile` missing from the descriptor's liveVerbs or from LIVE_WHILE_DISABLED
  -- (either gate would answer the refusal line and switch nothing).
  bringUp()
  local db = NS.db
  db:SetProfile("On")
  db:SetProfile("Default")
  setEnabled(false)
  local ok, err = pcall(function()
    local out = capture(function() NS.Slash:OnSlash("profile On") end)
    assertEqual(table.concat(out, " | "), NS.PREFIX .. " Switched to profile 'On'.")
    assertEqual(db:GetCurrentProfile(), "On")
    assertTrue(not NS.AddonIsOff(), "the new profile's switch is on")
    assertTrue(not NS.Lifecycle:IsHeld(NS.HOLD_DISABLED), "and the latch released the disabled hold")
  end)
  if db:GetCurrentProfile() ~= "Default" then db:SetProfile("Default") end
  db:DeleteProfile("On")
  setEnabled(true)
  if not ok then error(err, 0) end
end)

test("slash-commands-§7 step 7: every FEATURE verb refuses on ONE line and reaches no write seam", function()
  -- The other half of step 7, and the addon's answer to §2's SHOULD pinned so it cannot drift. Both
  -- halves are asserted because either alone is passable by a broken implementation: a case that
  -- only read the line would pass over a verb that printed and then acted anyway.
  bringUp()
  setEnabled(false)
  local realSet, writes = NS.Schema.Set, 0
  NS.Schema.Set = function(...) writes = writes + 1; return realSet(...) end
  local ok, err = pcall(function()
    for _, verb in ipairs(FEATURE) do
      local out = capture(function() NS.Slash:OnSlash(verb) end)
      assertEqual(#out, 1, "/lh " .. verb .. " must answer on exactly ONE line, got: "
        .. table.concat(out, " | "))
      assertEqual(out[1], NS.PREFIX .. " " .. NS.Slash.DisabledLine(),
        "the refusal is the collection's one line, not a wording of this addon's")
    end
  end)
  NS.Schema.Set = realSet
  if not ok then error(err, 0) end
  assertEqual(writes, 0, "a refused feature verb reached the write seam")
  setEnabled(true)
end)

test("slash-commands-§7 step 7: the live set the COMMANDS table gates on IS the library's own", function()
  -- The restatement in settings/Schema.lua exists because that table is built at file load, before
  -- the library is resolved, and because it has to gate the library-LESS dispatcher too. This is
  -- what stops the copy drifting from `lib.LIVE_VERBS` — in particular back to v2.56.0's narrowed
  -- `{ enable, help, disable }`, which is what Slash minor 12 shipped and minor 13 reversed.
  local lib = M.LibStub("LibKa0s-Slash-1.0", true)
  assertTrue(lib ~= nil and type(lib.LIVE_VERBS) == "table", "the library must publish LIVE_VERBS")
  local libSet = setOf(lib.LIVE_VERBS)
  for _, verb in ipairs(RESERVED) do
    assertTrue(libSet[verb] ~= nil, "the library's live set is missing " .. verb)
  end
  assertEqual(#lib.LIVE_VERBS, #RESERVED, "the two sets must be the same thirteen verbs")
  -- The host's own live verbs widen the set here and are never the library's (Slash minor 17).
  for _, verb in ipairs(HOST_LIVE) do
    assertTrue(libSet[verb] == nil, verb .. " is a host verb and must not be on the library's set")
  end
  for _, verb in ipairs(FEATURE) do
    assertTrue(libSet[verb] == nil, verb .. " is a feature verb and must not be on the live set")
  end
end)

test("slash-commands-§7 step 7: both diagnostics forms write a full report while stood down", function()
  -- debug-logging-§14: a disabled addon is the one a player is most likely to be reporting, so the
  -- report runs from the stand-down itself, not from a flag this case set. It reads state only, so
  -- the registration set it leaves is the stood-down one.
  bringUp()
  setEnabled(false)
  local D = NS.DebugLog
  local before = regSet()
  local ok, err = pcall(function()
    for _, form in ipairs({ "diagnostics", "debug diagnostics" }) do
      local mark = #D.buffer
      -- red under: `diagnostics` left off LIVE_WHILE_DISABLED, which turns the row into a feature
      -- verb and prints the refusal line instead; or a debug handler that refuses while disabled.
      capture(function() NS.Slash:OnSlash(form) end)
      local began, ended
      for i = mark + 1, #D.buffer do
        if D.buffer[i]:find("Ka0s Loot History diagnostics begin", 1, true) then began = i end
        if D.buffer[i]:find("Ka0s Loot History diagnostics end:", 1, true) then ended = i end
      end
      assertTrue(began ~= nil and ended ~= nil and ended > began, "/lh " .. form .. " wrote a whole report")
      -- red under: a capture section that prints the (empty) wiring of a stood-down addon.
      local says
      for i = began, ended do
        if D.buffer[i]:find("capture: stood down", 1, true) then says = true end
      end
      assertTrue(says, "/lh " .. form .. ": the capture section says the addon is stood down")
    end
    assertEqual(table.concat(regSet(), ","), table.concat(before, ","),
      "the report registered something on a stood-down addon")
  end)
  setEnabled(true)
  if not ok then error(err, 0) end
end)

-- ── 8. the launcher ───────────────────────────────────────────────────────────────────────────

--- The registered launcher object. In the serial order tests/test_launcher.lua has registered it over
--- its inert LibDataBroker / LibDBIcon fakes; a `--jobs N` shard that starts here has neither, so the
--- same two inert fakes are registered first (only where no suite has) and the launcher wired on them.
local function launcherObject()
  local object = NS.Launcher and NS.Launcher:Object()
  if object or not NS.Launcher then return object end
  local stub = M.LibStub
  if not stub("LibDataBroker-1.1", true) then
    local ldb = stub:NewLibrary("LibDataBroker-1.1", 1)
    function ldb.NewDataObject(_, name, obj) obj.__name = name; return obj end
    function ldb.GetDataObjectByName() return nil end
  end
  if not stub("LibDBIcon-1.0", true) then
    local icons, registered = stub:NewLibrary("LibDBIcon-1.0", 1), {}
    function icons.Register(_, name) registered[name] = true end
    function icons.IsRegistered(_, name) return registered[name] == true end
    function icons.Show() end
    function icons.Hide() end
    function icons.Refresh() end
  end
  NS.Launcher:Register()
  return NS.Launcher:Object()
end


test("slash-commands-§7 step 8: the left click opens the panel and writes nothing; the menu grays every feature",
  function()
    -- launcher-§2 (standard v2.67.0, Launcher minor 4). The left button opens the settings panel in
    -- either state -- the panel is setup, and where the addon is switched back on -- so it prints no
    -- refusal. The right button opens the options menu, where Enabled stays live and Locked, Test
    -- mode and Show window are grayed with "enable the addon first": features refuse while off, and
    -- a grayed entry calls no handler and writes nothing, even when a client dispatches it anyway.
    bringUp()
    local object = launcherObject()
    assertTrue(object ~= nil, "the launcher's object is registered")
    setEnabled(false)

    local realToggle, toggles = NS.Browser.Toggle, 0
    local realOpen, opens = NS.Panel.Open, 0
    NS.Browser.Toggle = function() toggles = toggles + 1 end
    NS.Panel.Open = function() opens = opens + 1 end
    local MENU = dofile("tests/mock_menu.lua")(M)
    M.__resetSvWrites()

    local out = capture(function() object.OnClick(object, "LeftButton") end)
    local menuOut = capture(function()
      object.OnClick(object, "RightButton")
      for _, prefix in ipairs({ "Locked", "Test mode", "Show window" }) do MENU.last:ForceClick(prefix) end
    end)
    MENU.remove()
    NS.Browser.Toggle, NS.Panel.Open = realToggle, realOpen

    assertEqual(#out, 0, "the left click speaks no refusal, got: " .. table.concat(out, " | "))
    assertEqual(opens, 1, "left-click must open the settings panel while disabled")
    assertTrue(MENU.last ~= nil, "right-click must open the options menu while disabled")
    assertTrue(MENU.last:Find("Enabled").enabled, "Enabled is the off switch and stays live")
    for _, prefix in ipairs({ "Locked", "Test mode", "Show window" }) do
      assertEqual(MENU.last:Find(prefix).enabled, false, prefix .. " must be grayed while disabled")
    end
    assertEqual(#menuOut, 0, "a grayed entry prints nothing, got: " .. table.concat(menuOut, " | "))
    assertEqual(toggles, 0, "a grayed Show window must not reach the window")
    assertEqual(#M.__svWrites(), 0, "a launcher click wrote SavedVariables on a disabled addon")
    setEnabled(true)
  end)

--- The Show window key binding's button (launcher-§6), pressed the way the client presses it: the
--- binding's CLICK runs the named button's OnClick with LeftButton, down.
local function pressKey()
  local b = M.__namedFrames.LootHistoryToggleWindow
  assertTrue(b ~= nil, "core/LauncherSetup.lua creates the LootHistoryToggleWindow button at load")
  return capture(function() b:GetScript("OnClick")(b, "LeftButton", true) end)
end

--- Whether the History window is up, without building it.
local function windowShown()
  local f = NS.Browser.GetWindow and NS.Browser:GetWindow()
  return (f ~= nil and f:IsShown()) and true or false
end

test("slash-commands-§7 step 8: the key binding's press while disabled prints exactly one refusal line, "
  .. "writes nothing, shows nothing", function()
    -- launcher-§6: a key cannot be grayed the way the menu's Show window entry is, so the press
    -- answers by its hold. Disabled, that is the dispatcher's own line, byte for byte.
    -- red under: a silent press (B:Show's own refusal is silent), a second line, a press that
    -- reached B:Toggle, or a write to SavedVariables on a disabled addon.
    bringUp()
    setEnabled(false)
    local realToggle, toggles = NS.Browser.Toggle, 0
    NS.Browser.Toggle = function() toggles = toggles + 1 end
    M.__resetSvWrites()
    local ok, out = pcall(pressKey)
    NS.Browser.Toggle = realToggle
    if not ok then setEnabled(true); error(out, 0) end
    assertEqual(#out, 1, "exactly one line, got: " .. table.concat(out, " | "))
    assertTrue(out[1]:find(NS.Slash.DisabledLine(), 1, true) ~= nil,
      "the line is the disabled refusal: " .. tostring(out[1]))
    assertEqual(toggles, 0, "the press must not reach the window")
    assertEqual(windowShown(), false, "no window on a disabled addon")
    assertEqual(#M.__svWrites(), 0, "the press wrote SavedVariables on a disabled addon")
    setEnabled(true)
  end)

test("slash-commands-§7 step 8: under the perf hold alone the press prints exactly one performance-capture "
  .. "line, never the disabled line, and toggles nothing", function()
    -- The perf hold is a stand-down the dispatcher's gate does not see (it keys on the stored
    -- switch), and B:Show refuses it silently -- so without the press asking NS.RefusalLine first,
    -- the key would do nothing and say nothing, which launcher-§6 forbids.
    bringUp()
    local realToggle, toggles = NS.Browser.Toggle, 0
    NS.Browser.Toggle = function() toggles = toggles + 1 end
    NS.Lifecycle:Hold(NS.HOLD_PERF)
    local ok, out = pcall(pressKey)
    NS.Lifecycle:Release(NS.HOLD_PERF)
    NS.Browser.Toggle = realToggle
    if not ok then error(out, 0) end
    assertEqual(#out, 1, "exactly one line, got: " .. table.concat(out, " | "))
    assertTrue(out[1]:find("Not available during a performance capture.", 1, true) ~= nil,
      "the line names the capture: " .. tostring(out[1]))
    assertTrue(out[1]:find(NS.Slash.DisabledLine(), 1, true) == nil, "never the disabled line")
    assertEqual(toggles, 0, "the press must not reach the window during a capture")
    assertEqual(#NS.Lifecycle:Holds(), 0, "no hold outlives this case")
  end)

test("slash-commands-§7 step 8: an Open in Loot History press while disabled prints exactly one refusal "
  .. "line, writes nothing, shows nothing", function()
    -- #34, D28: the fourth binding asks the same refusal helper first, so a disabled press says the
    -- dispatcher's line and never reaches B:ShowHolding. red under: a silent press, a second line, a
    -- press that opened the window, or a SavedVariables write on a disabled addon.
    bringUp()
    setEnabled(false)
    local realShow, shows = NS.Browser.ShowHolding, 0
    NS.Browser.ShowHolding = function() shows = shows + 1 end
    M.__resetSvWrites()
    local b = M.__namedFrames.LootHistoryOpenItem
    local ok, out = pcall(function()
      assertTrue(b ~= nil, "core/LauncherSetup.lua creates the LootHistoryOpenItem button at load")
      return capture(function() b:GetScript("OnClick")(b, "LeftButton", true) end)
    end)
    NS.Browser.ShowHolding = realShow
    if not ok then setEnabled(true); error(out, 0) end
    assertEqual(#out, 1, "exactly one line, got: " .. table.concat(out, " | "))
    assertTrue(out[1]:find(NS.Slash.DisabledLine(), 1, true) ~= nil,
      "the line is the disabled refusal: " .. tostring(out[1]))
    assertEqual(shows, 0, "the press must not reach B:ShowHolding")
    assertEqual(windowShown(), false, "no window on a disabled addon")
    assertEqual(#M.__svWrites(), 0, "the press wrote SavedVariables on a disabled addon")
    setEnabled(true)
  end)

-- ── 9. restoration, from CURRENT state ────────────────────────────────────────────────────────

test("slash-commands-§7 step 9: re-enabling restores the registration set, and from the settings as they are NOW",
  function()
    -- performance-§6's restore-from-current-state rule, which §7 applies to this latch in full: the
    -- stand-up rebuilds from the enabled set AS IT IS, never from a snapshot taken when the hold
    -- was acquired, so a setting changed while the addon was off comes back correctly.
    bringUp()
    local R_on = regSet()
    setEnabled(false)
    setEnabled(true)
    assertEqual(missing(R_on, regSet()), "", "these registrations did not come back")
    assertEqual(#regSet(), #R_on, "the rebuilt set is a different size from the one that went down")
    assertEqual(missing(OWNED, liveOn(featureTargets())), "",
      "and every registration this addon owns is among them")

    -- The same cycle with ONE setting changed while the addon is down. `visibility` is the one this
    -- addon can be asked about directly: it IS the show ladder's other rung, so an addon rebuilt
    -- from a stale snapshot answers the old value here.
    local before = NS.Schema:Get("settings.visibility")
    setEnabled(false)
    NS.Schema:Set("settings.visibility", "never")
    setEnabled(true)
    assertFalse(NS.Browser:VisibilityAllows(),
      "the stand-up read a snapshot rather than the setting as it is now")
    NS.Schema:Set("settings.visibility", before)
    assertTrue(NS.Browser:VisibilityAllows(), "and it follows the setting back")
  end)

-- ── 10. the latch ─────────────────────────────────────────────────────────────────────────────

test("slash-commands-§7 step 10: releasing ONE hold does not resurrect an addon the other is still holding down",
  function()
    -- The trap, and the whole reason `LibKa0s-Lifecycle-1.0` is a hold set rather than a boolean.
    -- `/lh disable` is a live verb, so a player can switch the addon off DURING a suspended perf
    -- arm; `/lh enable` is live too. A resume that called a bare StandUp would bring the addon back
    -- mid-capture and silently ruin the run.
    --
    -- LibKa0s-Perf takes the `perf` hold through P.Suspend (core/PerfSetup.lua; tests/test_perf.lua
    -- drives that route). The invariant is the latch's rather than the harness's, so it is driven
    -- here directly, hold by hold.
    -- red under: an `enable` path that calls NS.StandUp() directly instead of releasing the hold,
    -- or a perf resume that does — either one stands the addon up under a player who switched it
    -- off, and the registration set below comes back non-empty.
    bringUp()
    local lc, targets = NS.Lifecycle, featureTargets()
    local function down(why) assertEqual(table.concat(liveOn(targets), ", "), "", why) end
    local function up(why) assertEqual(missing(OWNED, liveOn(featureTargets())), "", why) end

    -- perf first, then disabled.
    lc:Hold(NS.HOLD_PERF)
    down("taking the perf hold must stand the addon down")
    setEnabled(false)
    lc:Release(NS.HOLD_PERF)
    down("releasing perf resurrected an addon the player had disabled")
    assertTrue(lc:IsHeld(NS.HOLD_DISABLED), "the disabled hold is still taken")
    setEnabled(true)
    up("the last hold released, the addon stands up")

    -- and the other order.
    targets = featureTargets()
    setEnabled(false)
    lc:Hold(NS.HOLD_PERF)
    setEnabled(true)
    down("enabling resurrected an addon the perf harness was holding down")
    assertEqual(table.concat(lc:Holds(), ","), NS.HOLD_PERF, "only the perf hold is left")
    lc:Release(NS.HOLD_PERF)
    up("the last hold released, the addon stands up")
    assertEqual(#lc:Holds(), 0, "no hold outlives this case")
  end)

test("slash-commands-§7: the latch persists NOTHING, and the stored switch is the only thing that does",
  function()
    -- The `perf` hold is session-only and the `disabled` hold is re-taken at load from the stored
    -- enable path, which is why the latch itself writes nothing: a hold persisted across a reload
    -- would leave a player's addon dead with no visible cause.
    bringUp()
    M.__resetSvWrites()
    NS.Lifecycle:Hold(NS.HOLD_PERF)
    NS.Lifecycle:Release(NS.HOLD_PERF)
    local paths = {}
    for _, w in ipairs(M.__svWrites()) do paths[#paths + 1] = w.path end
    assertEqual(table.concat(paths, ", "), "", "the latch wrote to SavedVariables")
  end)


-- ── the two host callbacks, characterized ─────────────────────────────────────────────────────
--
-- The cases above drive the latch through the write seam and assert on the registration set. These
-- two pin what that set cannot show: the ORDER of NS.StandDown's and NS.StandUp's steps, that each
-- surface is reached exactly once, and that every step keeps its own nil-guard (an addon with none
-- of its surfaces built stands down and up without error). Every surface is swapped for a recorder,
-- so they call the two callbacks directly; nothing here reaches the real modules.
local SURFACES = { "addon", "GainFeed", "Collector", "Reputation", "Appearance", "Progress", "Reconciler", "Attribution", "Browser", "Analytics", "HoldingsTab",
  "Timeline", "GoldTab", "GoldBroker", "Farm", "FarmOffer", "FarmAutoNotice", "FarmPanel", "FarmDetails", "FarmTab", "Toasts", "HoldingsTally", "HoldingsTip", "HoldingsAPI", "Rollup", "GoldStore", "Export", "DebugLog", "SimStop", "DropLedgerResetOffer", "DropBindingRepair", "CancelDeferrals", "CloseMenu",
  "BrowserTable", "Probe", "SafeRegisterEvent", "DebugAtEnable", "Debug", "AnnounceHost", "AnnounceUnhost" }

local function withSurfaces(fill, body)
  local saved, savedDebug = {}, NS.State.debug
  for _, k in ipairs(SURFACES) do saved[k] = NS[k]; NS[k] = nil end
  local log = {}
  fill(log)
  local ok, err = pcall(body, log)
  for _, k in ipairs(SURFACES) do NS[k] = saved[k] end
  NS.State.debug = savedDebug
  if not ok then error(err, 0) end
end

local function recorder(log, name, methods)
  local t = {}
  for _, m in ipairs(methods) do
    t[m] = function(self)
      assertTrue(self == t, name .. ":" .. m .. " was not called as a method")
      log[#log + 1] = name .. ":" .. m
    end
  end
  return t
end

local function fillAll(log)
  NS.State.debug = true
  NS.addon = recorder(log, "addon", { "UnregisterAllEvents", "RegisterEvent" })
  for _, k in ipairs({ "GainFeed", "Collector", "Reputation", "Appearance", "Progress", "Reconciler", "Browser", "Analytics", "HoldingsTab", "Timeline", "GoldTab", "GoldBroker", "Rollup", "GoldStore", "HoldingsTally",
                        "HoldingsTip", "HoldingsAPI", "Toasts", "Farm", "FarmOffer", "FarmAutoNotice", "FarmPanel", "FarmDetails", "FarmTab" }) do
    NS[k] = recorder(log, k, { "Disable", "Enable", "Hide" })
  end
  NS.Attribution = recorder(log, "Attribution", { "Disable", "Enable", "DisableOut", "EnableOut" })
  NS.Export = recorder(log, "Export", { "Hide" })
  NS.BrowserTable = recorder(log, "BrowserTable", { "HideMenu" })
  NS.DebugLog = recorder(log, "DebugLog", { "Hide" })
  NS.Probe = recorder(log, "Probe", { "Stop" })
  for _, k in ipairs({ "SimStop", "DropLedgerResetOffer", "DropBindingRepair", "CloseMenu", "AnnounceHost", "AnnounceUnhost" }) do
    NS[k] = function() log[#log + 1] = k end
  end
  NS.CancelDeferrals = function() log[#log + 1] = "CancelDeferrals"; return 3 end
  NS.SafeRegisterEvent = function(target, event, handler, rejected)
    assertTrue(target == NS.addon, "SafeRegisterEvent targets NS.addon")
    assertTrue(rejected == NS.RejectedEvents, "SafeRegisterEvent is handed NS.RejectedEvents")
    log[#log + 1] = "SafeRegisterEvent:" .. event .. ":" .. handler
  end
  NS.Debug = function(tag, fmt, ...) log[#log + 1] = "Debug:" .. tag .. ":" .. fmt:format(...) end
  NS.DebugAtEnable = function(tag) log[#log + 1] = "DebugAtEnable:" .. tag end
end

test("lifecycle: NS.StandDown reaches every surface exactly once, in order", function()
  withSurfaces(fillAll, function(log)
    NS.StandDown()
    assertEqual(table.concat(log, "\n"), table.concat({
      -- H6: the simulation stops FIRST, while every module still holds its state.
      "SimStop",
      "AnnounceUnhost",
      "addon:UnregisterAllEvents",
      "Collector:Disable", "Reputation:Disable", "Appearance:Disable", "Progress:Disable", "Reconciler:Disable",
      "Attribution:Disable", "Browser:Disable", "Analytics:Disable",
      "HoldingsTab:Disable", "Timeline:Disable", "GoldTab:Disable", "GoldBroker:Disable", "FarmPanel:Disable", "FarmDetails:Disable", "FarmTab:Disable", "Rollup:Disable", "GoldStore:Disable", "Farm:Disable", "FarmOffer:Disable", "FarmAutoNotice:Disable", "Toasts:Disable",
      "GainFeed:Disable",
      "HoldingsTally:Disable", "HoldingsTip:Disable", "HoldingsAPI:Disable",
      "Attribution:DisableOut",
      "DropLedgerResetOffer",
      "DropBindingRepair",
      "Probe:Stop",
      "CancelDeferrals",
      "Debug:State:stand-down: capture unregistered, 3 deferral(s) canceled",
      "CloseMenu", "BrowserTable:HideMenu",
      "Browser:Hide", "Export:Hide", "FarmPanel:Hide", "FarmDetails:Hide", "DebugLog:Hide",
    }, "\n"))
  end)
end)

test("lifecycle: NS.StandUp reaches every surface exactly once, in order", function()
  withSurfaces(fillAll, function(log)
    NS.StandUp()
    assertEqual(table.concat(log, "\n"), table.concat({
      "SafeRegisterEvent:PLAYER_ENTERING_WORLD:OnEnterWorld",
      "Attribution:Enable", "Attribution:EnableOut",
      "GainFeed:Enable", "Collector:Enable", "Reputation:Enable", "Appearance:Enable", "Progress:Enable", "Reconciler:Enable", "Rollup:Enable", "GoldStore:Enable", "Farm:Enable", "FarmOffer:Enable", "FarmAutoNotice:Enable", "Browser:Enable", "Analytics:Enable",
      "HoldingsTab:Enable", "Timeline:Enable", "GoldTab:Enable", "GoldBroker:Enable", "FarmPanel:Enable", "FarmDetails:Enable", "FarmTab:Enable", "Toasts:Enable", "HoldingsTally:Enable", "HoldingsTip:Enable",
      "HoldingsAPI:Enable",
      "AnnounceHost",
      "Debug:State:stand-up: capture registered",
      "DebugAtEnable:State",
    }, "\n"))
  end)
end)

test("lifecycle: with logging off, neither callback writes its [State] line", function()
  withSurfaces(function(log) fillAll(log); NS.State.debug = false end, function(log)
    NS.StandDown(); NS.StandUp()
    for _, line in ipairs(log) do assertFalse(line:find("^Debug:") ~= nil, "logged while off: " .. line) end
    assertEqual(log[#log], "DebugAtEnable:State", "the at-enable queue is written regardless")
  end)
end)

test("lifecycle: every step keeps its own nil-guard -- nothing built, both callbacks are no-ops", function()
  withSurfaces(function(log)
    NS.State.debug = true
    -- A surface present WITHOUT the member its step calls is skipped too.
    NS.addon, NS.Attribution = {}, { Disable = function() log[#log + 1] = "Attribution:Disable" end }
    NS.CancelDeferrals = function() log[#log + 1] = "CancelDeferrals"; return 0 end
  end, function(log)
    NS.StandDown(); NS.StandUp()
    assertEqual(table.concat(log, ","), "Attribution:Disable,CancelDeferrals")
  end)
end)

-- ── the simulator's host contract (LootHistory#37, req-lh-sim §3.4 and §5.1 item 9) ──────────

--- Whether a queued kit timer is still armed: the kit's live set, rather than its own flag.
local function isLive(t)
  for _, x in ipairs(M.__timers()) do
    if x == t then return true end
  end
  return false
end

--- Arm the login deferrals the way PLAYER_ENTERING_WORLD does, and hand back the queued 20 s one.
local function armLogin()
  setEnabled(false)
  local before = #M.__timers()
  bringUp()
  NS.State.cleanupDone, NS.State.loginSettled = false, false
  assertTrue(M.__fire("PLAYER_ENTERING_WORLD") > 0, "the login handler must be registered")
  local settle
  for _, t in ipairs(M.__timers) do
    if t.delay == 20 and isLive(t) then settle = t end
  end
  assertTrue(settle ~= nil, "PLAYER_ENTERING_WORLD must arm the 20 s deferral")
  return before, settle
end

test("lifecycle: CancelDeferral cancels one handle and leaves the login deferrals running", function()
  local _, settle = armLogin()
  local live = #M.__timers()
  local ran = false
  local h = NS.After(30, function() ran = true end)
  assertEqual(#M.__timers(), live + 1)
  assertTrue(NS.CancelDeferral(h), "a live handle must report it was canceled")
  assertTrue(h.canceled, "the handle must be flagged canceled")
  assertEqual(#M.__timers(), live, "CancelDeferral touched a deferral other than its own")
  assertTrue(isLive(settle), "CancelDeferral canceled a login deferral")
  assertFalse(NS.CancelDeferral(h), "a second cancel of the same handle is a no-op")
  assertFalse(NS.CancelDeferral(nil), "a nil handle (a deferral that ran straight through) is a no-op")
  assertFalse(ran, "a canceled deferral ran")
  setEnabled(true)
end)

test("lifecycle: loginSettled flips at the 20 s deferral", function()
  local _, settle = armLogin()
  assertFalse(NS.State.loginSettled, "loginSettled must stay false until the 20 s deferral runs")
  settle.fn()
  assertTrue(NS.State.loginSettled, "the 20 s deferral must set loginSettled")
  setEnabled(false)
  setEnabled(true)
end)
