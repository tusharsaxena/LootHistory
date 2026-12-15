-- tests/test_toast_preset_picker.lua — the first-run toast preset picker (#46 F62;
-- docs/superpowers/specs/2026-12-04-46-feedback-round-5-design.md, "The picker";
-- settings/ToastPresetPicker.lua).
--
-- What this pins: the latch (due while `settings.toasts.presetPickerSeen` is false and the addon stands
-- up), the order before the skin picker (login shows it at once and arms no skin start; the skin
-- picker answers "held" while it is up), the combat hold, a pick previewing (one snapshot, the preset
-- written, toast test mode on), Not now / the close mark / Escape restoring the feeds, the test mode
-- and the lock (and on the first-run showing the close mark, Escape and the gear then applying the
-- simplest preset, Simple: PF-PR-LH), Apply keeping the preview (and, on an on-demand showing, asking first), this addon's
-- own hides not marking it seen, the gear, and a profile switch restoring into the profile it opened on.
--
-- Runs after tests/test_toast_presets.lua, with the addon brought up. Every case puts the feeds back,
-- leaves the window down and the Default profile's latch false.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local TPr = NS.ToastPresets
local O = NS.Options
local SEEN = "settings.toasts.presetPickerSeen"
local SKIN_SEEN = "settings.appearance.pickerSeen"

--- The feeds' preset fields as one comparable line.
local function line(snap)
  snap = snap or TPr.Snapshot()
  local out = {}
  for _, fid in ipairs(NS.Constants.TOAST_FEEDS) do
    local f = snap.feeds[fid]
    local ks = {}
    for _, k in ipairs(NS.ToastPresetData.KINDS) do if f.kinds[k] then ks[#ks + 1] = k end end
    out[#out + 1] = ("%s:%s %s %s,%s %s %s q%s [%s]"):format(fid, tostring(f.enabled), tostring(f.slot),
      tostring(f.x), tostring(f.y), tostring(f.grow), tostring(f.shown), tostring(f.minQuality), table.concat(ks, ","))
  end
  return table.concat(out, " | ")
end

local function quietly(fn)
  local cf = M.DEFAULT_CHAT_FRAME
  local add, out = cf.AddMessage, {}
  cf.AddMessage = function(_, l) out[#out + 1] = l end
  local ok, err = pcall(fn)
  cf.AddMessage = add
  if not ok then error(err, 0) end
  return out
end

--- Run `fn(skinCalls)` with the picker down and due, the skin picker due and spied (each O.SkinPicker
--- call recorded), the live feeds and the gain feed held (the leak gate, tests/run.lua), and everything
--- put back however it ends: the window down unmarked, the Default profile, its feeds, both latches.
local function around(fn)
  return function()
    local Toasts, GF = NS.Toasts, NS.GainFeed
    local refresh, recompute = Toasts.RefreshConfig, GF.Recompute
    Toasts.RefreshConfig, GF.Recompute = function() end, function() end
    local realSkin, calls = O.SkinPicker, {}
    O.SkinPicker = function(spec) calls[#calls + 1] = spec; return { spy = true } end
    local snap0 = TPr.Snapshot()
    NS.HideToastPresetPicker()
    NS.Schema:Set(SEEN, false)
    NS.Schema:Set(SKIN_SEEN, false)
    local ok, err = pcall(function() quietly(function() fn(calls) end) end)
    quietly(function()
      NS.HideToastPresetPicker()
      if NS.db:GetCurrentProfile() ~= "Default" then NS.db:SetProfile("Default") end
      pcall(NS.db.DeleteProfile, NS.db, "PresetProbe", true)
      TPr.Restore(snap0)
      NS.Schema:Set(SEEN, false)
      NS.Schema:Set(SKIN_SEEN, false)
    end)
    O.SkinPicker = realSkin
    Toasts.RefreshConfig, GF.Recompute = refresh, recompute
    NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "toasts")
    if not ok then error(err, 0) end
  end
end

local function frame() return NS.ToastPresetPicker.frame end
local function shown() local f = frame(); return f ~= nil and f:IsShown() == true end
local function testMode() return NS.Toasts._testMode == true end

-- ── the latch and the order ──────────────────────────────────────────────────────────────────

test("Preset picker: due while presetPickerSeen is false and the addon stands up", around(function()
  -- red under: a latch that ignores the flag, or one that offers it while the addon is switched off.
  assertTrue(NS.ToastPresetPickerDue(), "an unseen profile is due")
  NS.Schema:Set(SEEN, true)
  assertFalse(NS.ToastPresetPickerDue(), "a seen profile is not")
  assertEqual(NS.MaybeShowToastPresetPicker(), nil, "and shows nothing")
  NS.Schema:Set(SEEN, false)
  NS.Schema:Set("settings.enabled", false)
  local ok, err = pcall(function()
    assertTrue(NS.IsStoodDown(), "the switch stood the addon down")
    assertFalse(NS.ToastPresetPickerDue(), "a stood-down addon is never due")
  end)
  NS.Schema:Set("settings.enabled", true)
  if not ok then error(err, 0) end
end))

test("Preset picker: it shows when due, and the skin picker waits behind it", around(function(calls)
  -- red under: a skin picker that does not ask NS.ToastPresetPickerHolding, so both show at once.
  local f = NS.MaybeShowToastPresetPicker()
  assertTrue(f ~= nil and f:IsShown(), "the window is up")
  assertTrue(NS.ToastPresetPickerHolding(), "holding while up")
  local win, why = NS.MaybeShowSkinPicker()
  assertEqual(win, nil); assertEqual(why, "held", "the skin picker is held")
  assertEqual(#calls, 0, "no skin picker under the preset picker")
  assertEqual(f.title:GetText(), "Choose a toast preset")
  assertEqual(f.owner:GetText(), "Ka0s Loot History")
  assertEqual(f.nextHint:IsShown(), true, "the skin picker is still due: it says so")
  assertEqual(f.status:IsShown(), false, "nothing is previewed on open")
  assertEqual(f.scope:GetText(), "Replaces your feeds' whole setup, look included.",
    "it says a preset replaces the whole setup (#50 F76)")
  local specials = M.UISpecialFrames
  local listed = false
  for _, n in ipairs(specials) do if n == "LootHistoryToastPresetPicker" then listed = true end end
  assertTrue(listed, "Escape closes it (UISpecialFrames)")
end))

test("Preset picker: login shows it at once and arms no skin start while it is due", around(function(calls)
  -- red under: the login's two-second skin fuse armed under the preset picker, or no picker at login.
  local after, done = NS.After, NS.State.cleanupDone
  local fuses = {}
  NS.After = function(delay, fn2) fuses[#fuses + 1] = { delay = delay, fn = fn2 } end
  NS.State.cleanupDone = false
  local ok, err = pcall(function()
    NS.addon:OnEnterWorld()
    assertTrue(shown(), "the preset picker is up at once")
    for _, fz in ipairs(fuses) do assertTrue(fz.delay ~= 2, "no skin fuse while the preset picker is due") end
    frame().notNow:__fire("OnClick")
    assertEqual(#calls, 1, "its close offers the skin picker")
  end)
  NS.After, NS.State.cleanupDone = after, done
  if not ok then error(err, 0) end
end))

test("Preset picker: in combat a start waits for PLAYER_REGEN_ENABLED, and the skin picker with it", around(function(calls)
  local real = M.InCombatLockdown
  M.InCombatLockdown = function() return true end
  local ok, err = pcall(function()
    assertEqual(NS.MaybeShowToastPresetPicker(), nil)
    NS.MaybeShowToastPresetPicker()
    assertFalse(shown(), "nothing shows in combat")
    assertTrue(NS.ToastPresetPickerHolding(), "a held start holds the skin picker")
    assertEqual(select(2, NS.MaybeShowSkinPicker()), "held")
    local out = quietly(function() assertEqual(NS.ShowToastPresetPicker(), nil) end)
    assertEqual(out[1], NS.PREFIX .. " The toast preset picker cannot open in combat.", "on demand: the combat line")
    M.InCombatLockdown = function() return false end
    M.__fireEvent("PLAYER_REGEN_ENABLED")
    assertTrue(shown(), "the combat edge shows it")
    assertEqual(#calls, 0, "and the skin picker still waits")
  end)
  M.InCombatLockdown = real
  if not ok then error(err, 0) end
end))

-- ── preview, Not now, Apply ──────────────────────────────────────────────────────────────────

test("Preset picker: a pick previews it; Not now restores the feeds, test mode and lock", around(function(calls)
  -- red under: a snapshot taken per pick (the second pick's restore would land on the first preset),
  -- a pick with test mode off, or a close that leaves the preview, test mode or an unlock behind.
  local before = line()
  assertFalse(testMode(), "test mode off to start")
  local f = NS.MaybeShowToastPresetPicker()
  f.dd.onSelect("expert")
  assertEqual(TPr.Match(), "expert", "the pick is written")
  assertTrue(testMode(), "toast test mode on")
  assertTrue(f.status:IsShown(), "the preview line shows")
  f.dd.onSelect("simple")
  assertEqual(TPr.Match(), "simple")
  assertEqual(line(NS.ToastPresetPicker.state.snap), before, "one snapshot, taken before the first pick")
  f.lockToggle:__fire("OnClick")
  assertTrue(next(NS.State.toastUnlocked) ~= nil, "the lock toggle unlocks the feeds")
  assertEqual(f.lockToggle.text:GetText(), "Toasts: unlocked")
  f.notNow:__fire("OnClick")
  assertFalse(shown())
  assertEqual(line(), before, "Not now restores the feeds")
  assertFalse(testMode(), "and the test mode it found")
  assertEqual(next(NS.State.toastUnlocked), nil, "and the lock it found")
  assertEqual(NS.Schema:Get(SEEN), true, "the player's close marks it seen")
  assertEqual(#calls, 1, "then offers the skin picker")
end))

test("Preset picker: on a new profile Escape and the close mark apply the simplest preset (PF-PR-LH)", around(function(calls)
  -- red under: a first-run close that restores the preview and writes nothing, so a player who just
  -- closes the window is left with no chosen preset (owner, 2026-12-10). Not now stays a keep.
  local f = NS.MaybeShowToastPresetPicker()
  f.dd.onSelect("intermediate")
  f:Hide()   -- Escape, through UISpecialFrames: the client hides it, then runs its OnHide
  local out = quietly(function() f:__fire("OnHide") end)
  assertEqual(TPr.Match(), "simple", "Escape applies Simple")
  assertFalse(testMode(), "with the test mode it found")
  assertEqual(next(NS.State.toastUnlocked), nil, "and the lock it found")
  assertEqual(NS.Schema:Get(SEEN), true)
  assertEqual(out[#out], NS.PREFIX .. " Toast preset applied: Simple.", "it says so")
  TPr.Apply("advanced")
  NS.Schema:Set(SEEN, false)
  f = NS.MaybeShowToastPresetPicker()
  quietly(function() f.close:__fire("OnClick") end)
  assertFalse(shown())
  assertEqual(TPr.Match(), "simple", "the close mark applies Simple, with no pick too")
  assertEqual(NS.Schema:Get(SEEN), true)
  assertEqual(#calls, 2, "each close then offers the skin picker")
end))

test("Preset picker: Not now on a new profile keeps the feeds it found", around(function()
  -- red under: the default preset applied by the picker's own skip, which is a deliberate keep.
  local before = line()
  local f = NS.MaybeShowToastPresetPicker()
  f.dd.onSelect("expert")
  f.notNow:__fire("OnClick")
  assertEqual(line(), before, "Not now restores and writes no preset")
  assertEqual(NS.Schema:Get(SEEN), true)
end))

test("Preset picker: an on-demand showing's Escape and close mark restore, as Not now", around(function()
  -- red under: the first-run default reaching an existing profile through `/lh toast preset`.
  NS.Schema:Set(SEEN, true)
  local before = line()
  local f = NS.ShowToastPresetPicker()
  f.dd.onSelect("intermediate")
  f:Hide()
  f:__fire("OnHide")
  assertEqual(line(), before, "Escape restores")
  f = NS.ShowToastPresetPicker()
  f.dd.onSelect("intermediate")
  f.close:__fire("OnClick")
  assertFalse(shown())
  assertEqual(line(), before, "the close mark restores")
end))

test("Preset picker: the first-run Apply keeps the pick, asks nothing and marks it seen", around(function(calls)
  local popups = {}
  local real = M.StaticPopup_Show
  M.StaticPopup_Show = function(which) popups[#popups + 1] = which; return {} end
  local ok, err = pcall(function()
    local f = NS.MaybeShowToastPresetPicker()
    f.dd.onSelect("expert")
    local out = quietly(function() f.apply:__fire("OnClick") end)
    assertFalse(shown())
    assertEqual(TPr.Match(), "expert", "Apply keeps it")
    assertFalse(testMode(), "and turns test mode off")
    assertEqual(#popups, 0, "the first-run Apply asks nothing")
    assertEqual(NS.Schema:Get(SEEN), true)
    assertEqual(#calls, 1, "the skin picker is offered next")
    assertEqual(out[#out], NS.PREFIX .. " Toast preset applied: Expert.")
  end)
  M.StaticPopup_Show = real
  if not ok then error(err, 0) end
end))

test("Preset picker: an on-demand Apply restores the preview and asks first", around(function()
  local popups = {}
  local real = M.StaticPopup_Show
  M.StaticPopup_Show = function(which, a, b, data) popups[#popups + 1] = { which, a, b, data }; return {} end
  local ok, err = pcall(function()
    NS.Schema:Set(SEEN, true)
    local before = line()
    local f = NS.ShowToastPresetPicker()
    assertTrue(shown(), "on demand, whatever the latch says")
    f.dd.onSelect("expert")
    f.apply:__fire("OnClick")
    assertFalse(shown())
    assertEqual(line(), before, "the preview is restored before the question")
    assertEqual(#popups, 1, "the confirm")
    assertEqual(popups[1][1], TPr.POPUP); assertEqual(popups[1][4].name, "expert")
    M.StaticPopupDialogs[TPr.POPUP].OnAccept(nil, popups[1][4])
    assertEqual(TPr.Match(), "expert", "Accept applies")
  end)
  M.StaticPopup_Show = real
  if not ok then error(err, 0) end
end))

test("Preset picker: /lh toast preset with no name opens it", around(function()
  NS.Schema:Set(SEEN, true)
  NS.Slash:OnSlash("toast preset")
  assertTrue(shown(), "the bare verb opens the picker")
  assertTrue(NS.ToastPresetPickerHolding(), "and it holds the skin picker")
end))

test("Preset picker: a preset confirmed elsewhere during the preview survives Not now", around(function()
  -- red under: the picker's snapshot, taken before the outside apply, written back by Not now.
  local popups = {}
  local real = M.StaticPopup_Show
  M.StaticPopup_Show = function(which, a, b, data) popups[#popups + 1] = { which, a, b, data }; return {} end
  local ok, err = pcall(function()
    NS.Schema:Set(SEEN, true)
    local f = NS.ShowToastPresetPicker()
    f.dd.onSelect("expert")
    quietly(function() NS.Slash:OnSlash("toast preset simple") end)
    assertEqual(#popups, 1, "the slash verb asks first")
    quietly(function() M.StaticPopupDialogs[TPr.POPUP].OnAccept(nil, popups[1][4]) end)
    assertTrue(shown(), "the picker stays up")
    assertEqual(NS.ToastPresetPicker.state.snap, nil, "the confirmed apply is the new baseline")
    assertEqual(NS.ToastPresetPicker.state.sel, "simple", "and the dropdown shows it")
    f.notNow:__fire("OnClick")
    assertEqual(TPr.Match(), "simple", "Not now keeps the confirmed apply")
    assertFalse(testMode(), "and puts the test mode back")
  end)
  M.StaticPopup_Show = real
  if not ok then error(err, 0) end
end))

-- ── this addon's own hides and the gear ──────────────────────────────────────────────────────

test("Preset picker: this addon's own hide restores the preview but does not mark it seen", around(function(calls)
  local before = line()
  local f = NS.MaybeShowToastPresetPicker()
  f.dd.onSelect("expert")
  NS.HideToastPresetPicker()
  assertFalse(shown())
  assertEqual(line(), before, "the preview is restored")
  assertFalse(testMode(), "test mode put back")
  assertEqual(NS.Schema:Get(SEEN), false, "not the player's close: still due")
  assertEqual(#calls, 0, "and no skin picker")
end))

test("Preset picker: the stand-down takes it down, unmarked", around(function()
  NS.MaybeShowToastPresetPicker()
  NS.Schema:Set("settings.enabled", false)
  local ok, err = pcall(function()
    assertFalse(shown(), "the stand-down hid it")
    assertEqual(NS.Schema:Get(SEEN), false)
  end)
  NS.Schema:Set("settings.enabled", true)
  if not ok then error(err, 0) end
end))

test("Preset picker: the stand-down leaves the feeds locked, even unlocked at open", around(function()
  -- red under: putBackFound unlocking again after Toasts:Disable cleared the lock (a stood-down
  -- addon showing a draggable feed with samples).
  NS.Toasts:SetUnlocked("main", true)
  assertTrue(NS.State.toastUnlocked.main == true, "unlocked before the picker opens")
  local f = NS.MaybeShowToastPresetPicker()
  f.dd.onSelect("expert")
  NS.Schema:Set("settings.enabled", false)
  local ok, err = pcall(function()
    assertFalse(shown(), "the stand-down hid it")
    assertEqual(next(NS.State.toastUnlocked), nil, "no feed unlocked on the stood-down addon")
  end)
  NS.Schema:Set("settings.enabled", true)
  for _, fid in ipairs(NS.Constants.TOAST_FEEDS) do
    if NS.State.toastUnlocked[fid] then NS.Toasts:SetUnlocked(fid, false) end
  end
  if not ok then error(err, 0) end
end))

test("Preset picker: the gear marks it seen and opens Settings, with no skin picker", around(function(calls)
  local realOpen, opened = O.OpenOptionsPanel, {}
  O.OpenOptionsPanel = function(page) opened[#opened + 1] = page or "?" end
  local ok, err = pcall(function()
    local f = NS.MaybeShowToastPresetPicker()
    assertTrue(f.settings ~= nil, "a settings mark")
    f.dd.onSelect("expert")
    f.settings:__fire("OnClick")
    assertFalse(shown())
    assertEqual(TPr.Match(), "simple", "it applies the simplest preset, as the close mark (PF-PR-LH)")
    assertEqual(NS.Schema:Get(SEEN), true, "and marks it seen")
    assertEqual(#calls, 0, "no skin picker over the panel")
    assertEqual(opened[1], "Toasts", "Settings opens on the Toasts page")
  end)
  O.OpenOptionsPanel = realOpen
  if not ok then error(err, 0) end
end))

-- ── the profile events ───────────────────────────────────────────────────────────────────────

test("Preset picker: a switch restores into the profile it opened on, then offers the new one", around(function()
  -- red under: a hide at OnProfileChanged only (the restore would be refused, or land in the new
  -- profile), or no offer on the new profile.
  local before = line()
  local f = NS.MaybeShowToastPresetPicker()
  f.dd.onSelect("expert")
  -- AceDB's SetProfile fires OnProfileShutdown while the old profile is still active, then switches.
  NS.OnProfileShutdown()
  NS.db:SetProfile("PresetProbe")
  assertEqual(TPr.Match(), "advanced", "the new profile's feeds are its own defaults")
  assertTrue(shown(), "a new profile is offered the picker again")
  assertEqual(NS.ToastPresetPicker.state.snap, nil, "fresh: nothing previewed")
  NS.HideToastPresetPicker()
  NS.db:SetProfile("Default")
  assertEqual(line(), before, "the old profile got its feeds back")
end))

test("Preset picker: a reset profile takes it down without a restore and offers it again", around(function()
  NS.Schema:Set(SEEN, true)
  NS.db:SetProfile("PresetProbe")
  local f = NS.ToastPresetPicker.frame
  assertTrue(shown(), "a new profile is offered it")
  f.dd.onSelect("simple")
  NS.db:ResetProfile()
  assertEqual(TPr.Match(), "advanced", "the reset's defaults are kept, no snapshot written over them")
  assertTrue(shown(), "the reset profile is offered it again")
  assertEqual(NS.ToastPresetPicker.state.snap, nil)
  assertFalse(testMode(), "the test mode it found is back")
end))

-- ── the fade (FF-2, LibKa0s#98; standalone-windows *Fading in and out*) ─────────────────────────

local FS = dofile("tests/fade_support.lua")

test("Preset picker: it fades in and out, a reshow mid fade-out reverses, 0 s and off are instant", around(function()
  -- red under: show() or hideQuietly() on a bare Show() / Hide(), or NS.ToastPresetPickerHolding
  -- reading the frame's own IsShown (the skin picker held behind a picker already going).
  FS.assertFades("Preset picker", {
    frame = frame,
    show = function() NS.ShowToastPresetPicker() end,
    hide = function() NS.HideToastPresetPicker() end,
    shown = function() return NS.FadeShown(frame()) end,
  })
end))

test("Preset picker: the end of its own fade-out is not a close, and it holds nothing while it goes", around(function()
  -- red under: an OnHide that reads `closing` alone (the fade-out's later real Hide would run the
  -- close: the simplest preset applied, the latch marked), or a Holding read of the raw IsShown.
  NS.ShowToastPresetPicker()
  FS.live(function()
    NS.HideToastPresetPicker()
    assertTrue(frame():IsShown(), "fading out")
    assertFalse(NS.ToastPresetPickerHolding(), "holding nothing while it fades out")
    FS.W.FadeStep(0.25)
    assertFalse(shown())
    frame():__fire("OnHide")   -- the client runs OnHide after the fade-out's real Hide
  end)
  assertEqual(NS.Schema:Get(SEEN), false, "the real Hide closed nothing: not marked seen")
end))
