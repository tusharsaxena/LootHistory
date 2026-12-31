local _, NS = ...

-- LibKa0s-Lifecycle-1.0 seam: ONE latch, many reasons to be inert (slash-commands-§7).
--
-- ── WHAT THIS IS FOR ──────────────────────────────────────────────────────────────────────────
--
-- "Disabled" used to be a DRAW GATE in this addon, and in the ten beside it: `settings.enabled`
-- was one upvalue modules/Collector.lua read at the top of OnChatMsgLoot, and everything else
-- carried on exactly as before. CHAT_MSG_LOOT stayed registered, so the client still walked the
-- registration list on every loot line in the raid, still built the argument frame, still entered
-- Lua, and still ran the comparison that decided to leave. The addon had not stopped watching --
-- it had stopped reacting -- and the dispatch it went on paying is precisely what a player
-- switching it off is trying to stop paying. The owner rejected that shape in those words
-- (anti-patterns #85), and slash-commands-§7 is the numbered MUST that replaced it.
--
-- ── WHY A LATCH AND NOT A BOOLEAN ─────────────────────────────────────────────────────────────
--
-- There is more than one reason to be inert, and the interesting state is the one a boolean cannot
-- hold: two of them at once. Releasing the perf harness's hold on an addon the PLAYER has switched
-- off must not bring it back to life under them, and a `disable` that stands the addon up on its
-- way past must not end a capture. So both are named HOLDS on one latch: stood down while at least
-- one hold is taken, stood up only when the last is released. There is deliberately no StandUp
-- member on the library instance -- a bare stand-up is the bug the latch exists to prevent.
--
-- THIS ADDON TAKES BOTH HOLDS. `disabled` from the stored switch, `perf` from LibKa0s-Perf's
-- Suspend/Resume (core/PerfSetup.lua, wired for the timeline ledger, spec §13 F2).
-- tests/test_disabled.lua and tests/test_perf.lua drive both through the latch.
--
-- ── WHAT STANDS DOWN, AND WHAT DOES NOT ───────────────────────────────────────────────────────
--
-- Down: every event this addon registered (the AceAddon target's own, the three modules' private
-- bus targets, Attribution's per-unit spell frame), every deferred timer it owns, and every frame
-- it draws -- refused AT THE SOURCE, in NS.Browser's own show ladder, because a frame hidden
-- imperatively comes back on the next combat transition or settings change.
--
-- Up, because it is SETUP and not a feature: the chat command and the dispatcher, NS.COMMANDS,
-- the settings categories and the panel body, the AceDB handle and its profile callbacks, and the
-- launcher's registration. Without those, `/lh enable` would not exist and the switch would only
-- go one way.
--
-- The one carve-out on the teardown side is `hooksecurefunc`, which has no un-hook, so every hook
-- gates its own body instead, through one of two funnels. The three merchant/mail hooks and the two
-- in core/Compat.lua land in NS.Attribution:Stamp; the ledger's loss-side hooks (repair, buy, delete,
-- mail, auction, craft, guild bank) land in NS.Attribution:StampOut or one of the On* bodies beside
-- it in modules/AttributionOut.lua, each of which checks the latch first. The third funnel is the
-- holdings tooltip's (#34): TooltipDataProcessor's post calls and the tooltips' OnHide /
-- OnTooltipCleared HookScripts (LibKa0s-TooltipBlock-1.0's since TB-LH) have no removal either, so
-- the post calls land in NS.HoldingsTip.OnTooltip, whose first rung is NS.IsStoodDown(); the
-- library's clear hooks only put back what a block drew.

local Lifecycle = LibStub and LibStub("LibKa0s-Lifecycle-1.0", true)

-- ── cancelable deferrals ─────────────────────────────────────────────────────────────────────
--
-- `C_Timer.After` cannot be canceled, and slash-commands-§7 asks for every timer CANCELED rather
-- than left armed to wake up and find a flag. So every deferral this addon owns goes through here:
-- a `C_Timer.NewTimer` handle where the client has one, tracked in a live set, and dropped on the
-- way down. The retention prune is the case that made this load-bearing -- it is a SavedVariables
-- write on a five-second fuse lit by PLAYER_ENTERING_WORLD, and a player who switched the addon
-- off in those five seconds got the write anyway, from a game event, while it was disabled.
local live = {}

--- Defer `fn` by `delay` seconds, cancellably. Returns the handle, or nil when the deferral ran
--- straight through (headless, or a client too old for C_Timer).
function NS.After(delay, fn)
  if not (C_Timer and C_Timer.After) then fn(); return nil end
  local h = {}
  local function body()
    live[h] = nil
    if h.canceled then return end
    fn()
  end
  if C_Timer.NewTimer then h.timer = C_Timer.NewTimer(delay, body) else C_Timer.After(delay, body) end
  live[h] = true
  return h
end

--- Defer `fn` by `delay` seconds as NS.After does, and then hold it while the player is in combat:
--- a fuse that burns down in a fight re-arms for COMBAT_RETRY seconds until one burns down out of
--- it (PL-R-LootHistory, the audit's item 12). The login work that reads or writes the whole store
--- goes through here, so it never lands in a fight, and never in the regen frame either (the retry
--- is a timer, not the PLAYER_REGEN_ENABLED handler). Every handle is NS.After's, so a stand-down
--- cancels a held one with the rest. Returns the first handle.
NS.COMBAT_RETRY = 2
-- Whether the log has said a fight holds some of them: one [State] line when the first is held and one
-- when the first of them runs (DC-6), never one per piece of work or per retry.
local heldTold = false
local function traceHeld(line)
  if NS.State.debug and NS.Debug then NS.Debug("State", line) end
end

function NS.AfterOutOfCombat(delay, fn)
  local held = false
  local function run()
    if NS.Compat and NS.Compat.InCombatLockdown() then
      if not held then
        if not heldTold then traceHeld("login work held: combat") end
        held, heldTold = true, true
      end
      NS.After(NS.COMBAT_RETRY, run)
      return
    end
    if held and heldTold then
      heldTold = false
      traceHeld("held login work runs now, combat is over")
    end
    fn()
  end
  return NS.After(delay, run)
end

--- Drop every deferral still waiting. Both halves matter: the flag stops a `C_Timer.After` fallback
--- body that is already queued, and `Cancel` takes the handle out of the client's own ticker list
--- so nothing is left to wake up at all.
--- Returns how many were dropped: the stand-down line names that count, because a held deferral
--- that never runs is exactly what debug-logging-§8's "held, then never flushed" asks to see.
function NS.CancelDeferrals()
  local n = 0
  for h in pairs(live) do
    h.canceled = true
    if h.timer and h.timer.Cancel then h.timer:Cancel() end
    live[h] = nil
    n = n + 1
  end
  heldTold = false
  return n
end

--- Drop ONE deferral and leave every other armed. The simulator's stop needs this (LootHistory#37,
--- req-lh-sim §3.4): it must put out the Reconciler's flush and recheck fuses without taking the
--- login deferrals (retention prune, rollup seed, bound-state repair, `loginSettled`) down with them,
--- which is what NS.CancelDeferrals would do. A nil handle -- a deferral that ran straight through --
--- and a handle already run or canceled are no-ops. Returns true when it canceled something.
function NS.CancelDeferral(h)
  if h == nil or not live[h] then return false end
  h.canceled = true
  if h.timer and h.timer.Cancel then h.timer:Cancel() end
  live[h] = nil
  return true
end

-- ── the two edge lines (debug-logging-§8, Diagnosis) ─────────────────────────────────────────
--
-- The EDGE is the library's line: from Lifecycle minor 3 (LibKa0s v1.65.0) the latch writes one
-- [Lifecycle] line per stand-down / stand-up through the `debug` sink passed below, naming the hold
-- added or released and the resulting set, before this host's callback runs. The host's [State]
-- line names only what the library's cannot know -- what this addon took down or brought up -- so
-- it never repeats the edge or the holds (debug-logging-§4, "The library's own lines"). Both are
-- built only while logging is on.

--- The price providers found, named once per stand-up: the only optional companions this addon
--- consults (debug-logging-§8, Dependencies). The latch kind rides the same line. Written through
--- the console's at-enable queue, because the load-time stand-up runs from OnEnable with the flag
--- off: held, it lands the first time logging is turned on, and on a later edge it lands at once.
local function dependencyText()
  local AP, found = NS.AuctionPrice, {}
  for _, p in ipairs({ "auctionator", "tsm", "oribos" }) do
    if AP and AP.IsProviderAvailable and AP:IsProviderAvailable(p) then found[#found + 1] = p end
  end
  return ("price providers: %s; latch: %s"):format(#found > 0 and table.concat(found, ",") or "none",
    Lifecycle and "LibKa0s-Lifecycle-1.0" or "local fallback")
end

-- ── the two host callbacks ────────────────────────────────────────────────────────────────────
--
-- Each callback is an ORDERED LIST OF STEPS walked by one loop, and every step carries its own
-- nil-guard: a surface not built yet (the load path stands down before the modules come up) or
-- built without the member its step calls is skipped, and the steps after it still run. The
-- surfaces are named, not captured, because the modules publish themselves into NS after this file
-- runs -- each step reads NS at call time. tests/test_disabled.lua pins the order and that every
-- surface is reached exactly once.

--- A step that calls `NS[key]:member()` when both exist.
local function method(key, member)
  return function()
    local m = NS[key]
    if m and m[member] then m[member](m) end
  end
end

--- A step that calls the plain function `NS[key]()` when it exists.
local function call(key)
  return function()
    local f = NS[key]
    if f then f() end
  end
end

--- Drop every deferral, and name the count on the [State] line while logging is on.
local function cancelDeferralsStep()
  local dropped = NS.CancelDeferrals()
  if NS.State.debug and NS.Debug then
    NS.Debug("State", "stand-down: capture unregistered, %d deferral(s) canceled", dropped)
  end
end

--- PLAYER_ENTERING_WORLD on the AceAddon target, through the rejection-tolerant seam.
local function registerEnterWorldStep()
  if NS.addon and NS.addon.RegisterEvent then
    NS.SafeRegisterEvent(NS.addon, "PLAYER_ENTERING_WORLD", "OnEnterWorld", NS.RejectedEvents)
  end
end

local function standUpLogStep()
  if NS.State.debug and NS.Debug then NS.Debug("State", "stand-up: capture registered") end
  if NS.DebugAtEnable then NS.DebugAtEnable("State", "dependencies: %s", dependencyText()) end
end

local STAND_DOWN_STEPS = {
  -- FIRST (LibKa0s-Sim-1.0's H6): a running simulation stops while every module still holds its
  -- state, so its stop steps reset the Reconciler and release the session stores before the
  -- modules below take themselves down. modules/Sim.lua's NS.SimStop, reason `standDown`.
  call("SimStop"),
  -- The load-time notice's host (LN-AD-LootHistory): unhosted, so a summary still open closes
  -- unprinted; the stand-up hosts it again.
  call("AnnounceUnhost"),
  -- Blizzard's alert toasts back (#38, toast spec §10.2) while everything else is still up.
  method("ToastBlizz", "Disable"),
  -- The AceAddon target's OWN registrations -- PLAYER_ENTERING_WORLD plus the Collector's three,
  -- the Reputation owner's one, the Appearance owner's two (Retail), Progress's five and
  -- Attribution's ten (six on WoW Forever) that register through it (Toasts' two combat rows sit on
  -- their own target, which Toasts:Disable unregisters). UnregisterAllEvents reaches every one; it does not touch messages, and this target
  -- subscribes to none.
  method("addon", "UnregisterAllEvents"),
  method("Collector", "Disable"), method("Reputation", "Disable"), method("Appearance", "Disable"),
  method("Progress", "Disable"),
  method("Reconciler", "Disable"), method("Attribution", "Disable"),
  method("Browser", "Disable"), method("Analytics", "Disable"), method("HoldingsTab", "Disable"),
  method("Timeline", "Disable"),
  method("GoldTab", "Disable"),
  -- The gold data source (#60): its bus target, and its text reads "Off".
  method("GoldBroker", "Disable"),
  -- The farm panel's, the farm reading windows' and the Farm tab's bus targets (#39); the frames go
  -- in the Hide steps below.
  method("FarmPanel", "Disable"), method("FarmDetails", "Disable"), method("FarmTab", "Disable"),
  method("Rollup", "Disable"),
  -- Gold by source (#60): its write hook, beside the rollup's.
  method("GoldStore", "Disable"),
  -- The farm session (#39): a running session paused `standDown`, its rows, lifecycle events, GAIN
  -- receiver, write hook and deferrals down, and the farm set dropped -- after every gain observer and
  -- before the gain feed.
  method("Farm", "Disable"),
  -- The instance offer (D37): its two events, its settle timer, a shown offer and its listener.
  method("FarmOffer", "Disable"),
  -- An automatic session's notice, and the callback behind its chat link (LH#61).
  method("FarmAutoNotice", "Disable"),
  -- The toast feeds (#38): every feed Clear()ed (rows hidden, clock disarmed, locked) and its two
  -- listeners and combat rows gone; then the gain feed, after every observer that taps it: nothing
  -- is wanted any more.
  method("Toasts", "Disable"),
  method("GainFeed", "Disable"),
  method("HoldingsTally", "Disable"), method("HoldingsTip", "Disable"), method("HoldingsAPI", "Disable"),
  method("Attribution", "DisableOut"),
  call("DropLedgerResetOffer"),
  -- The key-binding repair held for the end of combat (core/LauncherSetup.lua, LH-107).
  call("DropBindingRepair"),
  -- The first-run skin picker is a frame this addon shows; it goes down unmarked, so it comes back
  -- on the next login the addon stands up for (core/SkinSetup.lua). The toast preset picker too
  -- (settings/ToastPresetPicker.lua, #46 F62), its preview restored and the test mode and lock it
  -- found put back; and the Toasts page's Presets tab's preview the same way (#47), the lock left as
  -- Toasts:Disable left it.
  call("HideSkinPicker"), call("HideToastPresetPicker"), call("EndToastPresetsPreview"),
  -- The skin notice's combat retry (core/SkinSetup.lua, LIB-PCS-25): the arm told its retry is out.
  call("CancelSkinNoticeRetry"),
  -- The Tooltip page's icon browser (#34b, settings/PanelTooltip.lua): closed, and refusing an Open
  -- until the stand-up; the segment editor's icon buttons say why meanwhile.
  method("TooltipPage", "StandDown"),
  -- The Toasts page's Layout tab (round 2's F34, settings/PanelToastLayout.lua): its preview row, the
  -- Feed's row outside any feed, handed back (the next draw of the tab takes a fresh one), and its Icon
  -- picker's openers grayed on the lease the step above stood down (#43 F46).
  method("ToastLayoutPage", "StandDown"),
  -- A probe the player started (modules/Probe.lua, LH-106): its events are on its own frame, so no step
  -- above reaches them. Its record is closed, and the stand-up does not start it again.
  method("Probe", "Stop"),
  cancelDeferralsStep,
  -- Hidden here as well as refused in the ladder, and both are needed: the ladder stops the window
  -- coming back, this takes down the one that is already up.
  call("CloseMenu"), method("BrowserTable", "HideMenu"),
  method("Browser", "Hide"), method("Export", "Hide"),
  -- The farm panel (#39): hidden, and its OnUpdate cleared with it (the frame's OnHide); then the
  -- Details and summary windows.
  method("FarmPanel", "Hide"), method("FarmDetails", "Hide"),
  -- The debug console is a diagnostic surface and `/lh debug` keeps answering while the addon is
  -- off (slash-commands-§7), so this hides the window without gating the verb that reopens it.
  method("DebugLog", "Hide"),
}

local STAND_UP_STEPS = {
  registerEnterWorldStep,
  method("Attribution", "Enable"), method("Attribution", "EnableOut"),
  -- The gain feed BEFORE every observer (#38): what each one registers depends on `wants`.
  method("GainFeed", "Enable"),
  method("Collector", "Enable"), method("Reputation", "Enable"), method("Appearance", "Enable"),
  method("Progress", "Enable"),
  method("Reconciler", "Enable"), method("Rollup", "Enable"),
  method("GoldStore", "Enable"),
  -- The farm session (#39), after the gain feed and every observer: the logout hooks once, the
  -- restore once, a stand-down pause resumed, and the farm set handed to the gain feed again.
  method("Farm", "Enable"),
  -- The instance offer (D37): its settings listener, and its two events while the switch is on.
  method("FarmOffer", "Enable"),
  -- The chat link's callback again, when a link was printed this session (LH#61).
  method("FarmAutoNotice", "Enable"),
  method("Browser", "Enable"), method("Analytics", "Enable"), method("HoldingsTab", "Enable"),
  method("Timeline", "Enable"),
  method("GoldTab", "Enable"),
  -- The gold data source (#60), after the holdings and the gold record it reads.
  method("GoldBroker", "Enable"),
  -- The farm panel's, the farm reading windows' and the Farm tab's bus targets (#39): FARM_CHANGED
  -- and SETTINGS_CHANGED, coalesced.
  method("FarmPanel", "Enable"), method("FarmDetails", "Enable"), method("FarmTab", "Enable"),
  -- The toast feeds (#38): built once through NS.NewFeed, the GAIN receiver, the combat rows.
  method("Toasts", "Enable"),
  -- Blizzard's alert toasts hidden, when the switch is on and a feed is enabled (#38).
  method("ToastBlizz", "Enable"),
  method("HoldingsTally", "Enable"), method("HoldingsTip", "Enable"),
  method("HoldingsAPI", "Enable"),
  method("TooltipPage", "StandUp"),
  -- The Toasts page Layout tab's Icon picker (#43 F46), on that lease: its openers live again.
  method("ToastLayoutPage", "StandUp"),
  -- The load-time notice's host (LN-AD-LootHistory): OnEnable reaches it through this stand-up.
  call("AnnounceHost"),
  standUpLogStep,
}

--- Tear the addon down to setup. Idempotent: every module guards its own teardown, so this is safe
--- on an addon that never came up (the load path calls it when the stored switch is already off).
function NS.StandDown()
  for i = 1, #STAND_DOWN_STEPS do STAND_DOWN_STEPS[i]() end
end

--- Rebuild FROM CURRENT STATE, never from a snapshot taken on the way down: a setting changed while
--- the addon was off has to be the setting that comes back (performance-§6).
function NS.StandUp()
  for i = 1, #STAND_UP_STEPS do STAND_UP_STEPS[i]() end
end

-- ── stepped work (LibKa0s-Stepper-1.0, PL-R-LootHistory) ────────────────────────────────────────
-- A build that can run past the 5 ms step budget in one frame (the Insights totals over a long
-- history, the idle warm-up, Export's All data) steps through the library's stepper: one step a
-- frame, never in the caller's frame, paused in combat, latched to this addon's lifecycle and given
-- its [TIMING] lines through NS.Debug. nil without the library: the caller then does the work at once.
local Stepper = LibStub and LibStub("LibKa0s-Stepper-1.0", true)

function NS.NewStepper(desc)
  if not (Stepper and Stepper.New) then return nil end
  local d = {}
  for k, v in pairs(desc) do d[k] = v end
  d.lifecycle = d.lifecycle or NS.Lifecycle
  d.debug = d.debug or function(tag, message) if NS.Debug then NS.Debug(tag, message) end end
  return Stepper:New(d)
end

-- ── the load-time notice (LibKa0s-Stepper-1.0 minor 2's announcer, LN-AD-LootHistory) ─────────
-- The owner, 2026-12-23: "whatever indexing is going on at load, give a start and end notification in
-- the chat frame ... also time taken". This addon's one load-time job is the History window's idle
-- warm-up (modules/BrowserViews.lua, `announce = "historyWarm"`); it takes part in no shared job (it
-- loads no ForeverDB and no recipe index: `LibKa0s forever: no.`), so its host lists none. Hosted on
-- the stand-up and unhosted on the stand-down, beside every other registration this addon owns (the
-- two steps below); the library prints nothing while no host is registered. An older winning copy of
-- the library has no Announce: then nothing is hosted and nothing prints.
NS.ANNOUNCE_HOST = "LootHistory"
local ANNOUNCE_LABELS = { historyWarm = "History" }

--- The host's enabled(): the "Announce load-time indexing in chat" setting AND not stood down AND
--- not perf-held AND not in test mode. The library reads it at each Begin and when each line is due.
function NS.AnnounceEnabled()
  if not (NS.db and NS.db.profile and NS.Schema) then return false end
  if NS.Schema:Get("settings.announceIndexing") == false then return false end
  if NS.IsStoodDown() then return false end
  if NS.Lifecycle and NS.Lifecycle:IsHeld(NS.HOLD_PERF) then return false end
  local BT = NS.BrowserTable
  if BT and BT.AnyTestOn and BT.AnyTestOn() then return false end
  return true
end

--- Register this addon with the announcer. Answers whether the library carries one.
function NS.AnnounceHost()
  local A = Stepper and Stepper.Announce
  if not A then return false end
  A:Host(NS.ANNOUNCE_HOST, {
    -- Late-bound: core/LootHistory.lua reclaims NS.Print after this file has run.
    print   = function(line) NS.Print(line) end,
    enabled = NS.AnnounceEnabled,
    label   = function(jobKey)
      local key = ANNOUNCE_LABELS[jobKey]
      return key and NS.L[key] or nil
    end,
    L       = NS.L,
  })
  return true
end

--- Forget this addon's host: a summary still open closes unprinted. Answers whether one was hosted.
function NS.AnnounceUnhost()
  local A = Stepper and Stepper.Announce
  return A ~= nil and A:Unhost(NS.ANNOUNCE_HOST) or false
end

--- The stepper's idle queue: `fn` once this session at the idle moment (a few seconds after the
--- loading screen, out of combat). Answers false without the library; the caller decides then.
function NS.WhenIdle(key, fn)
  if not (Stepper and Stepper.WhenIdle) then return false end
  return Stepper.WhenIdle(key, fn) and true or false
end

-- ── the latch ─────────────────────────────────────────────────────────────────────────────────

if Lifecycle then
  NS.HOLD_DISABLED = Lifecycle.HOLD_DISABLED
  NS.HOLD_PERF     = Lifecycle.HOLD_PERF
  NS.Lifecycle = Lifecycle:New({
    name      = "LootHistory",
    standDown = function() NS.StandDown() end,
    standUp   = function() NS.StandUp() end,
    -- Late-bound like every other seam's: core/LootHistory.lua reclaims NS.Print from AceConsole
    -- after this file has run.
    print     = function(line) NS.Print(line) end,
    -- The host's gated sink (Lifecycle minor 3): each edge's [Lifecycle] line lands in this addon's
    -- console. Late-bound, because core/DebugLogSetup.lua publishes NS.Debug after this file runs.
    debug     = function(tag, message) if NS.Debug then NS.Debug(tag, message) end end,
  })
else
  -- Degrade, not error, and not by absence either. Every caller below reaches the latch on the
  -- ordinary enable/disable path, so an absent one would leave the switch doing nothing at all --
  -- which is the one failure mode worse than the draw gate this file replaced. The stand-in is the
  -- hold SET and the two edges, which is the whole of the contract this addon uses; it is not a
  -- second teardown path, because it drives the same NS.StandDown and NS.StandUp.
  NS.HOLD_DISABLED, NS.HOLD_PERF = "disabled", "perf"
  local held, down = {}, false
  local function edge()
    local any = next(held) ~= nil
    if any == down then return false end
    down = any
    if any then NS.StandDown() else NS.StandUp() end
    return true
  end
  NS.Lifecycle = {
    name = "LootHistory",
    Hold       = function(_, key) held[key] = true; return edge() end,
    Release    = function(_, key) held[key] = nil; return edge() end,
    Set        = function(self, key, v) if v then return self:Hold(key) else return self:Release(key) end end,
    IsHeld     = function(_, key) return held[key] == true end,
    IsDown     = function() return down end,
    Reevaluate = function() return edge() end,
    Holds      = function()
      local out = {}
      for k in pairs(held) do out[#out + 1] = k end
      table.sort(out)
      return out
    end,
    PrintHolds = function() return false end,
  }
end

--- Is the addon standing down -- for ANY reason. The show ladder and the launcher ask this; the
--- slash gate asks NS.AddonIsOff instead, because a perf capture is not a reason to refuse a verb.
function NS.IsStoodDown()
  return NS.Lifecycle and NS.Lifecycle:IsDown() or false
end

--- The one line a press that cannot be grayed owes the player while the addon stands down, or nil
--- when it may act: the addon's ONE refusal-by-hold helper (launcher-§6). Disabled answers the
--- dispatcher's own line (NS.Slash.DisabledLine, read at call time); otherwise any hold left is
--- the perf capture's, and that is its own line. The slash gate and B:Show keep their behavior: the
--- gate keys on NS.AddonIsOff only and B:Show refuses a stand-down silently, so the Show window
--- key binding (core/LauncherSetup.lua) asks HERE first, or under a capture it would do nothing and
--- say nothing.
function NS.RefusalLine()
  if NS.AddonIsOff() then
    return NS.Slash and NS.Slash.DisabledLine and NS.Slash.DisabledLine() or nil
  end
  if NS.IsStoodDown() then return NS.L["Not available during a performance capture."] end
  return nil
end

--- The stored enable path, read through the Schema READ seam so the verbs, the Master controls
--- checkbox and this can never answer from two places. Guarded because the table exists only after
--- NS:InitDB, and a read before that is not a disabled addon -- it is an unbuilt one.
function NS.AddonIsOff()
  if not (NS.db and NS.db.profile and NS.Schema) then return false end
  return NS.Schema:Get("settings.enabled") == false
end

--- The one place the stored switch reaches the latch. The Master controls checkbox's onChange, the
--- `enable` / `disable` verbs (which are that same write by its long name) and the profile
--- callbacks all land here, so there is exactly one branch and nobody writes it backwards.
function NS.OnEnabledChanged()
  NS.Lifecycle:Set(NS.HOLD_DISABLED, NS.AddonIsOff())
end

--- AceDB's three profile callbacks, all onto ONE adopt path (NS.OnProfileEvent, core/LootHistory.lua).
--- `settings.enabled` is profile-scoped, so a switch, a copy or a reset can flip the stored path
--- with no verb and no checkbox touched; the adopt path re-reads it into the latch first, then
--- re-applies every other setting. A disabled addon KEEPS these registrations (slash-commands-§7):
--- switching to a profile where the addon is on is one of the ways it comes back up.
function NS.BindLifecycle()
  local db = NS.db
  if not (db and db.RegisterCallback) then return false end
  -- AceDB hands (event, db, key): the profile switched TO, the SOURCE of a copy, nothing on a reset.
  local function onProfile(event, _, key) NS.OnProfileEvent(event, key) end
  db.RegisterCallback(NS, "OnProfileChanged", onProfile)
  db.RegisterCallback(NS, "OnProfileCopied",  onProfile)
  db.RegisterCallback(NS, "OnProfileReset",   onProfile)
  -- And two that are not adopt paths (#46 F62): AceDB fires OnProfileShutdown while the profile it
  -- is switching away from is still the active one, and OnDatabaseShutdown at the logout, before
  -- SavedVariables are written. The toast preset picker goes down at both, unmarked, so the preview it
  -- shows is restored into the profile it opened on and never saved.
  db.RegisterCallback(NS, "OnProfileShutdown",  function() NS.OnProfileShutdown() end)
  db.RegisterCallback(NS, "OnDatabaseShutdown", function() NS.OnProfileShutdown() end)
  return true
end

--- AceDB's OnProfileShutdown and OnDatabaseShutdown: the toast preset picker down, unmarked, while the
--- profile it opened on is still the active one (settings/ToastPresetPicker.lua); the Toasts page's
--- Presets tab's preview restored the same way (settings/PanelToastPresets.lua, #47).
function NS.OnProfileShutdown()
  if NS.HideToastPresetPicker then NS.HideToastPresetPicker() end
  if NS.EndToastPresetsPreview then NS.EndToastPresetsPreview() end
end
