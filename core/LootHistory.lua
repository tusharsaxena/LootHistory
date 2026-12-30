local addonName, NS = ...

local AceAddon = LibStub("AceAddon-3.0")
local addon = AceAddon:NewAddon(NS, addonName, "AceEvent-3.0", "AceTimer-3.0", "AceConsole-3.0")
NS.addon = addon
NS.bus = addon   -- closed message bus: SendMessage / RegisterMessage

-- Reclaim NS.Print from AceConsole. NewAddon(NS, …, "AceConsole-3.0") embeds AceConsole's mixins
-- directly onto NS, and its :Print method OVERWRITES the secret-safe, cyan-[LH]-prefixed NS.Print
-- published by core/CoreSetup.lua — after which every `local print = NS.Print` call site would render
-- AceConsole's green "|cff33ff99<msg>|r:" form (no tag, trailing colon) and lose secret-safety. The
-- embed never touches NS.Util.print, so restore the real printer from it (architecture-§2).
if NS.Util and NS.Util.print then NS.Print = NS.Util.print end

-- Bus-receiver factory. A module that CONSUMES Ka0s_LootHistory_* messages must register on its
-- OWN AceEvent target, never on the shared bus-as-self: CallbackHandler keys callbacks by
-- (message, target), so two consumers that share a target silently clobber each other — only the
-- last registrant of a given message ever receives it. Each call returns a fresh AceEvent-embedded
-- table (nil if AceEvent is unavailable); SendMessage on NS.bus still fans out to every target.
function NS.NewBusTarget()
  local AceEvent = LibStub and LibStub("AceEvent-3.0", true)
  if not AceEvent then return nil end
  local t = {}
  AceEvent:Embed(t)
  return t
end

function addon:OnInitialize()
  -- The LibSharedMedia registration that used to sit here is gone: core/MediaSetup.lua does it at
  -- FILE LOAD through the library, which is where it belonged. This ran at ADDON_LOADED, after
  -- core/Constants.lua had already resolved a path and settings/Schema.lua had already built rows
  -- naming the face -- a window in which a stored default named a font LSM had not yet heard of.
  NS:InitDB()
  -- The skin the active profile names (core/SkinSetup.lua), right after the store exists: the
  -- owner registered at file load, before AceDB, and has worn Ka0s Default since. Before any
  -- page or window is built, so the first paint is already the profile's skin.
  NS.ApplySkinChoice()
  -- The fade's settings (LibKa0s#98, options-ui-§24): the fader reads the profile's
  -- `settings.windowFade` at every show and hide (core/WidgetsSetup.lua). After NS:InitDB, before any
  -- window or page is built.
  NS.RegisterFade()
  -- The "Keep history for" confirm's baseline: the stored retention is the confirmed one.
  if NS.Schema and NS.Schema.SyncRetention then NS.Schema:SyncRetention() end
  if NS.Schema and NS.Schema.Register then NS.Schema:Register() end
  if NS.Slash and NS.Slash.Register then NS.Slash:Register() end
  if NS.Panel and NS.Panel.Register then NS.Panel:Register() end
  -- AFTER NS:InitDB, and that is the whole of the ordering: the launcher hands LibDBIcon
  -- `db.global.minimap` at this moment (launcher-§3), and the table does not exist before InitDB.
  -- Idempotent by the library's own design, so a second call from a login handler would build no
  -- second button; there is only this one.
  if NS.Launcher then NS.Launcher:Register() end
  -- AFTER NS:InitDB, which is what makes `NS.db` exist to register callbacks on. AceDB's profile
  -- callbacks are one of the things a disabled addon KEEPS (slash-commands-§7): a profile switch
  -- can flip the stored enable path with no verb and no checkbox touched, and the latch has to
  -- re-evaluate when it does.
  NS.BindLifecycle()
end

-- ── the profile events: ONE adopt path (savedvariables-§1, debug-logging-§10) ─────────────────
--
-- A switch, a copy and a reset all land here through NS.BindLifecycle (core/LifecycleSetup.lua).
-- Each one hands the addon a profile it has not seen yet, so each one does the same four things, in
-- this order, after first applying the new profile's skin (NS.ApplySkinChoice, core/SkinSetup.lua):
--
--   1. Migrations. None: every MIGRATIONS step runs on the account-wide store at load, before any
--      profile is read, and no step is profile-scoped (core/Database.lua). A profile created later
--      is born in today's shape, so there is nothing to carry it through.
--   2. The latch. `settings.enabled` is profile-scoped, so the switch the new profile holds is the
--      one the latch follows, before anything rebuilds against it (slash-commands-§7).
--   3. One line (debug-logging-§10), worded by the event. A reset and a copy replace the profile's
--      rows wholesale, so each is one [Set] line and no bulk bracket adds a second; a switch
--      rewrites no row and is the [Profile] trace.
--   4. Every setting's effect, re-applied: the History window (geometry, saved view, chrome,
--      visibility, row height), the Collector's upvalues through NS.Schema:AdoptProfile (the one
--      SettingsChanged message), and every open settings panel.
--
-- What this path NEVER does is touch the loot history (owner decision D6). The history and the
-- retention that prunes it are account-wide, outside every profile, so no event here counts,
-- confirms or prunes a record; the only prune is the login one in addon:OnEnterWorld below.

local function currentProfile()
  return (NS.db and NS.db.GetCurrentProfile and NS.db:GetCurrentProfile()) or "?"
end

--- The one line. The reset count is TAKEN whatever the debug state, so a count never outlives its
--- reset, and taking it is also what tells an open bulk bracket that this act reset the profile.
local function traceProfileEvent(event, source)
  local R = NS.SchemaRuntime
  local count = event == "OnProfileReset" and R and R.ConsumeResetCount and R.ConsumeResetCount() or nil
  if not (NS.State.debug and NS.Debug) then return end
  if event == "OnProfileReset" and count then
    NS.Debug("Set", "reset profile '%s' to defaults (%d rows)", currentProfile(), count)
  elseif event == "OnProfileReset" then
    NS.Debug("Set", "reset profile '%s' to defaults", currentProfile())
  elseif event == "OnProfileCopied" then
    NS.Debug("Set", "copied profile '%s' \226\134\146 '%s'", tostring(source), currentProfile())
  else
    NS.Debug("Profile", "switched to profile '%s'", currentProfile())
  end
end

--- `key` is AceDB's third argument: the profile switched TO, or the SOURCE of a copy; nil on a reset.
function NS.OnProfileEvent(event, key)
  -- FIRST, the text typed into settings boxes and not saved (options-ui-§36): it was typed under the
  -- profile that is gone, and the redraw below would bring it back into a box of the new one.
  if NS.Options and NS.Options.DropSaveDrafts then NS.Options.DropSaveDrafts() end
  -- Then the first-run skin picker down, quietly (core/SkinSetup.lua): a showing belongs to the
  -- profile it opened on, and taking it down puts back a pending preview (the stored skin, through
  -- the library's revert), so it lands before NS.ApplySkinChoice below and the new profile's whole
  -- pair, exceptions and overrides with it, is the last skin written. A new or reset profile still
  -- shows it, fresh, below.
  if NS.HideSkinPicker then NS.HideSkinPicker() end
  -- And the first-run toast preset picker (settings/ToastPresetPicker.lua), unmarked. A switch took it
  -- down already at OnProfileShutdown, restoring its preview into the profile it opened on; a reset or
  -- a copy replaced the profile whole, so no snapshot is written over the replacement.
  if NS.HideToastPresetPicker then NS.HideToastPresetPicker(event ~= "OnProfileChanged") end
  -- The Toasts page's Presets tab's preview (settings/PanelToastPresets.lua, #47), the same way.
  if NS.EndToastPresetsPreview then NS.EndToastPresetsPreview(event ~= "OnProfileChanged") end
  -- Then, before anything rebuilds: the new profile's skin (core/SkinSetup.lua). Skin:SetChoice
  -- repaints every recorded frame and fires OnLooksChanged whether or not the History window was
  -- ever built (B:AdoptProfile returns early when it was not), so the skin cannot depend on it. No
  -- simulation is built under a skin, so this moves nothing the stop below protects.
  NS.ApplySkinChoice()
  -- Then: a switch, copy or reset ends a running simulation (modules/Sim.lua, reason `profile`)
  -- before any setting it was built under moves.
  if NS.SimStop then NS.SimStop("profile") end
  NS.OnEnabledChanged()
  traceProfileEvent(event, key)
  -- The first-run skin picker (core/SkinSetup.lua): a new or reset profile starts from the
  -- defaults, `pickerSeen` false, so it shows, a fresh showing over the new profile's skin; one
  -- that has seen it stays down. After the latch, so a profile with the addon switched off shows
  -- nothing. The toast preset picker first (#46 F62): a new or reset profile has not closed it
  -- either, and while it is up the skin picker answers "held" and its close shows it.
  if NS.MaybeShowToastPresetPicker then NS.MaybeShowToastPresetPicker() end
  if NS.MaybeShowSkinPicker then NS.MaybeShowSkinPicker() end
  if NS.Browser and NS.Browser.AdoptProfile then NS.Browser:AdoptProfile() end
  -- The one SettingsChanged("profile") every setting's reactor already listens to
  -- (docs/message-bus.md). Through the Schema module, the message's one sender.
  if NS.Schema and NS.Schema.AdoptProfile then NS.Schema:AdoptProfile() end
  -- STRUCTURAL: the Filters tab's lists and the AH price table are drawn off the profile's tables.
  if NS.Options and NS.Options.RefreshAllPanels then NS.Options.RefreshAllPanels() end
end

--- Come up, and then take the stored hold if the player has this addon switched off.
---
--- TWO CALLS, IN THIS ORDER, and the order is the contract rather than a style. `NS.StandUp` is the
--- ONE place the registrations live -- the same function the latch calls on the way back up -- so
--- the load path and the checkbox path can never build different addons. `Set` then re-reads the
--- stored switch: on an enabled install the hold set stays empty and nothing else happens, and on a
--- disabled one the latch fires the edge and `NS.StandDown` takes back down what this just built.
--- Building and immediately tearing down looks wasteful and is the cheap half of the trade -- the
--- alternative is a second, load-only spelling of "what does this addon register", which is exactly
--- the parallel mechanism anti-patterns #85 names.
---
--- Never `NS.Lifecycle:Release(...)` here, and never a bare stand-up: the only route out of the
--- disabled state is releasing the hold that caused it.
function addon:OnEnable()
  NS.StandUp()
  NS.Lifecycle:Set(NS.HOLD_DISABLED, NS.AddonIsOff())
  if NS.AddonIsOff() and NS.GoldStore then NS.GoldStore:DropSession() end   -- nobody watches this load (#60)
  -- The History window's warm-up (PL-R-LootHistory): queued here, run by the library's idle queue a
  -- few seconds after the loading screen, out of combat, never in this frame.
  NS.WhenIdle("LootHistory.browserWarm", function() NS.Browser:StartWarm() end)
  -- No [Init] line here: the debug flag is session-only and off at login, so a boot-time summary
  -- would always be gated off and never render. It rides the DebugLog:SetEnabled seam instead,
  -- emitted when capture is actually enabled (debug-logging-§5/§8).
end

-- Retention cleanup runs once per session, deferred off the login/zone spike. The warbound-state
-- repair rides the same deferral and then runs again a little later: it needs the item cache, which
-- is cold at login, and the first pass is what warms it (see Database:RepairBoundStates).
function addon:OnEnterWorld(_, _, isReload)
  -- The experience and skill baselines (#38, modules/Progress.lua) on every world entry, so a zone
  -- change or a login never reads as a gain. A no-op while no feed wants either.
  if NS.Progress and NS.Progress.Seed then NS.Progress:Seed() end
  -- A key binding stored out of the client's modifier order moved to its canonical chord, once per
  -- session and held for the combat edge (core/LauncherSetup.lua; SF 2026-12-10).
  if NS.RepairBindingChords then NS.RepairBindingChords() end
  if NS.State.cleanupDone then return end
  NS.State.cleanupDone = true
  -- Whether the gold session goes on (a /reload) or starts afresh (a login), before the login scan asks.
  if NS.GoldStore then NS.GoldStore:NoteEntry(isReload == true) end
  -- THROUGH NS.After, NOT C_Timer.After, and that is not a refactor for tidiness. Both of these
  -- are SavedVariables writes on a fuse lit by a game event, and `C_Timer.After` cannot be put out:
  -- a player who switched the addon off inside those first five seconds got the retention prune
  -- anyway, from a game event, while it was disabled -- the exact shape slash-commands-§7 forbids.
  -- NS.CancelDeferrals, which NS.StandDown calls, reaches these handles. Each of the three reads or
  -- writes the whole store, so each waits out a fight (NS.AfterOutOfCombat, PL-R-LootHistory).
  NS.AfterOutOfCombat(5, function()
    if NS.Database and NS.Database.PruneOld then NS.Database:PruneOld() end
    if NS.Database and NS.Database.RepairBoundStates then NS.Database:RepairBoundStates() end
    -- The Timeline's rollup: seed once (holdings that predate it), then prune by its own retention.
    -- After the 3 s login scan, so the seed reads this login's holdings.
    if NS.Rollup and NS.Rollup._hook then
      NS.Rollup:SeedOnce(time())
      NS.Rollup:Prune(time())
    end
  end)
  NS.AfterOutOfCombat(20, function()
    -- The simulator refuses to start until this has run (req-lh-sim §5.1 item 9): the prune, the
    -- bound-state repair and the rollup seed read and write NS.db.global directly, so they must not
    -- race its session-store swap. Set first, so a failing repair cannot hold the refusal forever.
    NS.State.loginSettled = true
    if NS.Database and NS.Database.RepairBoundStates then NS.Database:RepairBoundStates() end
  end)
  -- Holdings genesis / login scan (timeline-ledger spec §5.6). Three seconds in, after the item
  -- cache has had a moment; cancelable through NS.CancelDeferrals like the prune.
  NS.AfterOutOfCombat(3, function()
    if NS.Reconciler and NS.Reconciler._enabled then NS.Reconciler:LoginScan() end
  end)
  -- One-time reset recommendation (spec 9.2); in combat it holds for PLAYER_REGEN_ENABLED.
  NS.After(5, function() if NS.OfferLedgerReset then NS.OfferLedgerReset() end end)
  -- The first-run toast preset picker FIRST (settings/ToastPresetPicker.lua, #46 F62), at once, on a
  -- profile that has not closed it: while it is due no skin start is armed, because its close shows
  -- the skin picker. In combat it holds for PLAYER_REGEN_ENABLED, and the skin picker with it.
  if NS.ToastPresetPickerDue and NS.ToastPresetPickerDue() then
    NS.MaybeShowToastPresetPicker()
    return
  end
  -- The first-run skin picker (core/SkinSetup.lua), once per session, on a profile that has not
  -- closed it: two seconds in, off the login spike, and cancelable like the rest. The stored skin
  -- was applied in OnInitialize; in combat it holds for PLAYER_REGEN_ENABLED.
  NS.After(2, function() if NS.MaybeShowSkinPicker then NS.MaybeShowSkinPicker() end end)
end
