-- tests/test_skin_picker.lua — the first-run skin picker on this addon's seam (core/SkinSetup.lua;
-- LibKa0s OptionsSkinPicker 1, LibKa0s#64).
--
-- What this addon owes the picker, and nothing the library pins itself: the spec it hands
-- O.SkinPicker (its owner, its two seams, the Skin tab's page and key, the eye, the close); WHEN it
-- shows (a profile whose `pickerSeen` is false, once after login and after every profile event,
-- never while the addon stands down, held through combat); and that only the player's close marks
-- it seen. The trigger cases spy on O.SkinPicker; the last cases drive the library's real window.
--
-- And, since the library's PK-02 rework (a pick previews, Apply saves, one window across addons):
-- the title naming this addon; a pick worn but unsaved and Apply saving it through
-- NS.WriteSkinChoice; the close control putting the old skin back unsaved; the gear saving and
-- opening General on its Skin tab; each marking the picker seen; behind another Ka0s addon's picker
-- (a probe owner on a second Options instance sharing the library table) a queued nil, "queued",
-- shown when that one closes, dismissed seen and skinned by its "Apply to all Ka0s addons", and taken
-- out unseen by this addon's own hide; and a profile switch with a preview pending wearing the new
-- profile's skin (NS.OnProfileEvent takes the picker down before applying it). Then the eye raising
-- the picker over the History window it opens, a close after the store moved under a preview
-- wearing the stored skin, and the stand-down putting a pending preview back unsaved and taking a
-- queued picker out of the queue, both unseen. Last, since the library's PK-03 took the raise and
-- the stored-skin put-back over from this addon: a close that moves no skin of the host's own, and a
-- picker queued behind another addon's waiting out combat.
--
-- And, since OptionsSkinPicker 11 (R6-PV): the preview in test mode (spec.preview), entered at show
-- with the History window hidden, toggled by the eye, put back by every close route.
--
-- After test_skin_overrides; leaves the harness on `Default`, the picker down and marked unseen.

local T = _G.LH_TEST
local NS, mocks = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local O = NS.Options
local PATH = "settings.appearance.pickerSeen"

-- Every frame built from here on, by parent, so a case can reach the picker list's rows: the
-- shared mock's frames do not list their children (only the paint recorder's do), and the picker
-- builds its window, rows included, on its first show, which is in this file. The wrapper sees every
-- frame the whole run builds, so it must keep none alive: weak keys alone do not do that under Lua
-- 5.1, which has no ephemerons (a child that points at its parent keeps the parent's key, and so the
-- whole tree, reachable), so each parent's children are held weakly too (AD-92-LH, the leak gate).
-- They are a weak-KEYED set, child -> build order, never a weak-valued array: a collected middle
-- child would leave a hole in an array, and # and ipairs would then stop early or append over a live
-- slot. children(parent) answers the live ones as a sequence, in the order they were built.
local WEAK_K = { __mode = "k" }
local childrenOf = setmetatable({}, WEAK_K)
local built = 0
do
  local create = mocks.CreateFrame
  mocks.CreateFrame = function(frameType, name, parent, ...)
    local f = create(frameType, name, parent, ...)
    if parent ~= nil then
      local set = childrenOf[parent] or setmetatable({}, WEAK_K)
      childrenOf[parent] = set
      built = built + 1
      set[f] = built
    end
    return f
  end
end

--- `parent`'s live children, in build order.
local function children(parent)
  local set, list = childrenOf[parent], {}
  if not set then return list end
  for f in pairs(set) do list[#list + 1] = f end
  table.sort(list, function(a, b) return set[a] < set[b] end)
  return list
end

--- Run `fn(calls)` with O.SkinPicker replaced by a recorder: each call's spec, in order.
local function spying(fn)
  local real = O.SkinPicker
  local calls = {}
  O.SkinPicker = function(spec)
    calls[#calls + 1] = spec
    return { spy = true }
  end
  local ok, err = pcall(fn, calls)
  O.SkinPicker = real
  if not ok then error(err, 0) end
end

--- The picker down (quietly) and this profile's key back to false, whatever `fn` raised. The toast
--- preset picker, which goes first (#46 F62), is down and this profile has closed it, so these cases
--- see the skin picker alone; tests/test_toast_preset_picker.lua pins the order between the two.
local PRESET_PATH = "settings.toasts.presetPickerSeen"
local function clean(fn)
  return function()
    NS.HideToastPresetPicker()
    local presetSeen = NS.Schema:Get(PRESET_PATH)
    NS.Schema:Set(PRESET_PATH, true)
    NS.HideSkinPicker()
    NS.Schema:Set(PATH, false)
    local ok, err = pcall(fn)
    NS.HideSkinPicker()
    NS.HideToastPresetPicker()
    if NS.db:GetCurrentProfile() ~= "Default" then NS.db:SetProfile("Default") end
    NS.Schema:Set(PATH, false)
    NS.Schema:Set(PRESET_PATH, presetSeen)
    NS.HideToastPresetPicker()
    if not ok then error(err, 0) end
  end
end

local function quietly(fn)
  local cf = mocks.DEFAULT_CHAT_FRAME
  local add = cf.AddMessage
  cf.AddMessage = function() end
  local ok, err = pcall(fn)
  cf.AddMessage = add
  if not ok then error(err, 0) end
end

-- ── the key and the spec ─────────────────────────────────────────────────────────────────────

test("Skin picker: pickerSeen defaults to false, a skip-render row on the Skin tab", function()
  -- red under: a default of true (no profile would ever show it), or a row that draws itself.
  assertEqual(NS.defaults.profile.settings.appearance.pickerSeen, false)
  local row = NS.Schema:FindRow(PATH)
  assertTrue(row ~= nil, PATH .. " is not a schema row")
  assertEqual(row.type, "bool")
  assertEqual(row.group, "Appearance")
  assertTrue(row.skipRender == true, "nothing draws it")
end)

test("Skin picker: the spec names this owner, its seams, the Skin tab and the eye", function()
  -- red under: a set that is not the write seam (a pick would never reach the profile), or a page
  -- or tab key O.SelectTab does not know (the gear would open the panel on the wrong tab).
  local spec = NS.SkinPickerSpec()
  assertEqual(spec.owner, "LootHistory")
  assertTrue(rawequal(spec.get, NS.SkinChoice), "get is the read seam")
  assertTrue(rawequal(spec.set, NS.WriteSkinChoice), "set is the write seam")
  assertEqual(spec.page, "General")
  assertEqual(spec.tab, "Appearance", "the Skin tab's key")
  assertTrue(NS.Panel.general ~= nil and rawequal(O.__panelFor("General"), NS.Panel.general),
    "\"General\" is the page O.SelectTab finds")
  assertEqual(spec.onPreview, nil, "the one-shot eye is gone: spec.preview replaces it")
  local h = spec.preview
  assertTrue(type(h) == "table", "spec.preview is the eye's mode (LibKa0s OptionsSkinPicker 11)")
  assertEqual(h.mode, "test", "this addon previews in its test mode (00_PLAN.md call 2)")
  for _, k in ipairs({ "enter", "exit", "isActive", "isShown" }) do
    assertEqual(type(h[k]), "function", "spec.preview." .. k)
  end
  assertEqual(type(spec.onClose), "function")
end)

-- ── when it shows ────────────────────────────────────────────────────────────────────────────

test("Skin picker: an unseen profile shows it; a seen one does not", clean(function()
  spying(function(calls)
    NS.MaybeShowSkinPicker()
    assertEqual(#calls, 1, "pickerSeen false: the picker shows")
    assertEqual(calls[1].owner, "LootHistory")
    NS.Schema:Set(PATH, true)
    NS.MaybeShowSkinPicker()
    assertEqual(#calls, 1, "pickerSeen true: it does not show again")
  end)
end))

test("Skin picker: it shows once after login, two seconds in, on the once-per-session path", clean(function()
  -- red under: dropping the call from addon:OnEnterWorld, or making it a C_Timer.After the
  -- stand-down cannot cancel.
  local after, done = NS.After, NS.State.cleanupDone
  local fuses = {}
  NS.After = function(delay, fn) fuses[#fuses + 1] = { delay = delay, fn = fn } end
  NS.State.cleanupDone = false
  local ok, err = pcall(function()
    NS.addon:OnEnterWorld()
    local fuse
    for _, f in ipairs(fuses) do if f.delay == 2 then fuse = f end end
    assertTrue(fuse ~= nil, "OnEnterWorld lit no two-second fuse")
    spying(function(calls)
      fuse.fn()
      assertEqual(#calls, 1, "the login fuse shows the picker")
    end)
  end)
  NS.After, NS.State.cleanupDone = after, done
  if not ok then error(err, 0) end
end))

test("Skin picker: in combat a start waits for PLAYER_REGEN_ENABLED, once", clean(function()
  local real = mocks.InCombatLockdown
  mocks.InCombatLockdown = function() return true end
  local ok, err = pcall(function()
    spying(function(calls)
      assertEqual(NS.MaybeShowSkinPicker(), nil)
      NS.MaybeShowSkinPicker()
      assertEqual(#calls, 0, "nothing shows in combat")
      mocks.InCombatLockdown = function() return false end
      mocks.__fireEvent("PLAYER_REGEN_ENABLED")
      assertEqual(#calls, 1, "the combat edge shows it, once for two held starts")
      mocks.__fireEvent("PLAYER_REGEN_ENABLED")
      assertEqual(#calls, 1, "the one-shot target is gone")
    end)
  end)
  mocks.InCombatLockdown = real
  if not ok then error(err, 0) end
end))

test("Skin picker: a held start is dropped by the stand-down's HideSkinPicker", clean(function()
  local real = mocks.InCombatLockdown
  mocks.InCombatLockdown = function() return true end
  local ok, err = pcall(function()
    spying(function(calls)
      NS.MaybeShowSkinPicker()
      NS.HideSkinPicker()
      mocks.InCombatLockdown = function() return false end
      mocks.__fireEvent("PLAYER_REGEN_ENABLED")
      assertEqual(#calls, 0, "a dropped start must not fire on the combat edge")
    end)
  end)
  mocks.InCombatLockdown = real
  if not ok then error(err, 0) end
end))

test("Skin picker: never while the addon is switched off", clean(function()
  quietly(function()
    spying(function(calls)
      NS.Schema:Set("settings.enabled", false)
      local ok, err = pcall(function()
        assertTrue(NS.IsStoodDown(), "the switch stood the addon down")
        NS.MaybeShowSkinPicker()
        assertEqual(#calls, 0, "a disabled addon shows no picker")
      end)
      NS.Schema:Set("settings.enabled", true)
      if not ok then error(err, 0) end
    end)
  end)
end))

test("Skin picker: a new profile and a reset profile show it again", clean(function()
  -- Both start from the defaults, pickerSeen false (owner decision D6). red under: no call on the
  -- profile adopt path, or one before the latch re-reads the new profile's switch.
  local db = NS.db
  NS.Schema:Set(PATH, true)
  -- A new or reset profile has not closed the toast preset picker either, and it goes first; its
  -- close is what shows the skin picker then (tests/test_toast_preset_picker.lua). Held off here, so
  -- the skin picker's own offer on the profile adopt path is what is pinned.
  local maybePreset = NS.MaybeShowToastPresetPicker
  NS.MaybeShowToastPresetPicker = function() return nil end
  local okP, errP = pcall(quietly, function()
    spying(function(calls)
      db:SetProfile("PickerProbe")
      assertEqual(#calls, 1, "a new profile shows the picker")
      NS.Schema:Set(PATH, true)
      db:ResetProfile()
      assertEqual(#calls, 2, "a reset profile shows it again")
      NS.Schema:Set(PATH, true)
      db:SetProfile("Default")
      assertEqual(#calls, 2, "back on a profile that has seen it: no picker")
    end)
  end)
  NS.MaybeShowToastPresetPicker = maybePreset
  if not okP then error(errP, 0) end
  if db.DeleteProfile then pcall(db.DeleteProfile, db, "PickerProbe", true) end
end))

-- ── the real window ──────────────────────────────────────────────────────────────────────────

test("Skin picker: the player's close marks it seen; this addon's own hide does not", clean(function()
  local f = NS.MaybeShowSkinPicker()
  assertTrue(f ~= nil and f:IsShown(), "the library's picker did not show")
  NS.HideSkinPicker()
  assertEqual(NS.Schema:Get(PATH), false, "a stand-down hide is not the player's close")
  f = NS.MaybeShowSkinPicker()
  assertTrue(f ~= nil and f:IsShown(), "it shows again while unseen")
  O.HideSkinPicker()
  assertEqual(NS.Schema:Get(PATH), true, "the player's close sets pickerSeen")
  assertEqual(NS.MaybeShowSkinPicker(), nil, "and it does not show again")
end))

test("Skin picker: a profile that has seen it takes a shown picker down, unmarked", clean(function()
  local f = NS.MaybeShowSkinPicker()
  assertTrue(f ~= nil and f:IsShown())
  NS.db.profile.settings.appearance.pickerSeen = true
  NS.MaybeShowSkinPicker()
  assertFalse(f:IsShown(), "the picker stayed up on a profile that has seen it")
end))

-- ── preview, Apply, close and the gear (PK-02: a pick previews, Apply saves) ─────────────────

local Skin = mocks.LibStub("LibKa0s-Skin-1.0")
local OptionsLib = mocks.LibStub("LibKa0s-Options-1.0")
local OWNER = "LootHistory"
local OTHER = "LHPickerProbe"
local PS = dofile("tests/panel_support.lua")

--- The skin the Skin major wears for this addon now, and the one its profile stores.
local function worn() return select(2, Skin:GetChoice(OWNER)) end
local function stored() return select(2, NS.SkinChoice()) end

--- Open the window's list and click the row for skin `key`, as the player does.
local function pickRow(f, key)
  f.dd:__fire("OnClick")
  local hit = false
  for _, r in ipairs(children(f.list)) do
    if r.key == key then r:__fire("OnClick"); hit = true end
  end
  assertTrue(hit, "no row for " .. key)
end

--- Run `fn` on this addon's real picker, the skin put back on Ka0s Default (stored and worn) and any
--- probe owner and its queue entry gone, whatever `fn` raised.
local function onWindow(fn)
  return clean(function()
    local ok, err = pcall(function()
      quietly(function()
        local f = NS.MaybeShowSkinPicker()
        assertTrue(f ~= nil and f:IsShown(), "the library's picker did not show")
        fn(f)
      end)
    end)
    NS.HideSkinPicker()
    local q = OptionsLib.__pickerQueue
    if q then
      if q.current and q.current.owner == OTHER then q.current = nil end
      for i = #(q.waiting or {}), 1, -1 do
        if q.waiting[i].owner == OTHER or q.waiting[i].owner == OWNER then table.remove(q.waiting, i) end
      end
    end
    Skin.owners[OTHER] = nil
    NS.WriteSkinChoice("ka0s", "ka0s")
    Skin:SetChoice(OWNER, "ka0s", "ka0s")
    mocks.__fireTimers()
    if not ok then error(err, 0) end
  end)
end

test("Skin picker: the title is \"Choose a skin\" and the owner line names this addon", onWindow(function(f)
  -- red under: no owner label passed (the line would read the folder name), or the retired
  -- "Choose a skin for <label>" title, which the client cut off (LibKa0s OptionsSkinPicker minor 2).
  assertEqual(f.title:GetText(), "Choose a skin")
  assertTrue(f.ownerLabel ~= nil, "the picker has an owner line (frame.ownerLabel)")
  assertEqual(f.ownerLabel:GetText(), NS.BRAND)
end))

test("Skin picker: a pick previews, unsaved; Apply saves it and marks the picker seen", onWindow(function(f)
  -- red under: a spec.set that is not the write seam (Apply would save nothing), or an onClose
  -- that does not write pickerSeen (the picker would come back on the next login).
  pickRow(f, "obsidian")
  assertEqual(worn(), "obsidian", "the pick is worn at once")
  assertEqual(stored(), "ka0s", "a pick alone writes nothing to the profile")
  assertEqual(NS.Schema:Get(PATH), false, "a pick does not end the showing")
  assertTrue(f:IsShown(), "the window stays up for Apply")
  f.apply:__fire("OnClick")
  assertFalse(f:IsShown(), "Apply closes the window")
  assertEqual(stored(), "obsidian", "Apply saves through NS.WriteSkinChoice")
  assertEqual(worn(), "obsidian")
  assertEqual(NS.Schema:Get(PATH), true, "Apply marks the picker seen")
end))

test("Skin picker: the close control puts the old skin back, saves nothing, and marks it seen", onWindow(function(f)
  pickRow(f, "obsidian")
  assertTrue(f.close ~= nil, "the window has a close control")
  f.close:__fire("OnClick")
  assertFalse(f:IsShown(), "the close control closes the window")
  assertEqual(worn(), "ka0s", "closing puts back the stored skin, the one the window opened with")
  assertEqual(stored(), "ka0s", "and writes nothing")
  assertEqual(NS.Schema:Get(PATH), true, "a close by the player still counts as seen")
end))

test("Skin picker: the gear saves the pick and opens General on its Skin tab", onWindow(function(f)
  -- red under: a gear that opens the landing page (no page key) or another tab, or one that drops
  -- the pending pick.
  local realOpen, opened = O.OpenOptionsPanel, {}
  O.OpenOptionsPanel = function(page) opened[#opened + 1] = page; return realOpen(page) end
  local ok, err = pcall(function()
    pickRow(f, "obsidian")
    f.settings:__fire("OnClick")
  end)
  O.OpenOptionsPanel = realOpen
  if not ok then error(err, 0) end
  assertEqual(#opened, 1, "the gear opens the settings once")
  assertEqual(opened[1], "General", "on this addon's General page, not the landing page")
  assertEqual(NS.Panel.general.activeTab, "Appearance", "on its Skin tab")
  assertFalse(f:IsShown(), "the gear closes the window")
  assertEqual(stored(), "obsidian", "the gear saves the pending pick")
  assertEqual(NS.Schema:Get(PATH), true, "and marks the picker seen")
  PS.homeTab(NS.Panel.general)
end))

-- ── one window across Ka0s addons (PK-02) ────────────────────────────────────────────────────

--- A second Ka0s addon on the same client: a skin owner with its own store and its own Options
--- instance, which shares this addon's Options library table (and so its picker queue).
local function probe()
  local store = { source = "ka0s", skin = "ka0s", closed = 0 }
  Skin:RegisterOwner(OTHER, {
    label = "Probe Addon",
    get = function() return { source = store.source, skin = store.skin } end,
    set = function(src, sk) store.source, store.skin = src, sk end,
  })
  local inst = OptionsLib:New({
    parentTitle = "Picker Probe", mainPanelName = "LHPickerProbeMain", addonName = OTHER,
    print = function() end, get = function() end, set = function() end, applyDefault = function() end,
    rowsForPage = function() return {} end, allRows = function() return {} end,
  })
  local spec = {
    owner = OTHER,
    get = function() return { source = store.source, skin = store.skin } end,
    set = function(src, sk) store.source, store.skin = src, sk end,
    onClose = function() store.closed = store.closed + 1 end,
  }
  return inst, spec, store
end

test("Skin picker: behind another addon's picker it queues, answers nil, \"queued\", then shows", onWindow(function(mine)
  -- red under: a second window over the first (two pickers at once), or a host that reads the
  -- queued answer as a shown picker.
  NS.HideSkinPicker()
  local inst, spec = probe()
  local theirs = inst.SkinPicker(spec)
  assertTrue(theirs ~= nil and theirs:IsShown(), "the other addon's picker is up")
  local f, why = NS.MaybeShowSkinPicker()
  assertEqual(f, nil, "no frame while another addon's picker is up")
  assertEqual(why, "queued")
  assertFalse(mine:IsShown(), "this addon's window stays hidden")
  assertEqual(NS.Schema:Get(PATH), false, "queued is not seen")
  inst.HideSkinPicker()
  assertTrue(mine:IsShown(), "the other picker's close shows this addon's next")
end))

test("Skin picker: the other addon's Apply to all dismisses this queued picker, seen and skinned", onWindow(function(mine)
  NS.HideSkinPicker()
  local inst, spec, store = probe()
  local theirs = inst.SkinPicker(spec)
  assertTrue(select(2, NS.MaybeShowSkinPicker()) == "queued", "this addon's picker queued")
  pickRow(theirs, "obsidian")
  assertTrue(theirs.applyAll:IsShown(), "two owners: Apply to all is offered")
  theirs.applyAll:__fire("OnClick")
  assertFalse(theirs:IsShown(), "Apply to all closes the other addon's window")
  assertFalse(mine:IsShown(), "and never shows this addon's")
  assertEqual(store.skin, "obsidian", "the other addon saved its pick")
  assertEqual(stored(), "obsidian", "this addon got the same skin, through its write seam")
  assertEqual(worn(), "obsidian")
  assertEqual(NS.Schema:Get(PATH), true, "this addon's onClose ran: the picker counts as seen")
  assertEqual(NS.MaybeShowSkinPicker(), nil, "and it does not show again")
end))

test("Skin picker: this addon's own hide takes a queued picker out of the queue, unseen", onWindow(function(mine)
  NS.HideSkinPicker()
  local inst, spec = probe()
  inst.SkinPicker(spec)
  assertTrue(select(2, NS.MaybeShowSkinPicker()) == "queued")
  NS.HideSkinPicker()
  inst.HideSkinPicker()
  assertFalse(mine:IsShown(), "a queued picker this addon took down does not show later")
  assertEqual(NS.Schema:Get(PATH), false, "and was never seen")
end))

-- ── a profile event with a preview pending ───────────────────────────────────────────────────

test("Skin picker: a profile switch with a preview pending wears the new profile's skin", onWindow(function()
  -- The picker's dismissal puts back the skin its window opened with, which on a profile switch is
  -- the OLD profile's. red under: taking the picker down after the new profile's skin is applied
  -- (the old profile's skin would be worn over the new one's).
  local db = NS.db
  NS.HideSkinPicker()
  db:SetProfile("PickerProbe")
  NS.Schema:Set(PATH, true)
  NS.WriteSkinChoice("ka0s", "azeroth")
  NS.ApplySkinChoice()
  NS.HideSkinPicker()
  db:SetProfile("Default")
  assertEqual(stored(), "ka0s")
  local f = NS.MaybeShowSkinPicker()
  assertTrue(f ~= nil and f:IsShown(), "Default has not seen the picker")
  pickRow(f, "obsidian")
  assertEqual(worn(), "obsidian")
  db:SetProfile("PickerProbe")
  assertFalse(f:IsShown(), "a profile that has seen it takes the picker down")
  assertEqual(worn(), "azeroth", "the new profile's skin is worn, not the old one's")
  db:SetProfile("Default")
  assertEqual(worn(), "ka0s", "and back on Default, its own stored skin")
  assertEqual(stored(), "ka0s", "the preview was never saved")
  if db.DeleteProfile then pcall(db.DeleteProfile, db, "PickerProbe", true) end
end))

test("Skin picker: a new profile's picker closed with no choice leaves the client's default skin (PF-LK-04)", onWindow(function()
  -- The owner's ruling of 2026-12-10 (LibKa0s v1.131.0, OptionsSkinPicker 13): a player who only
  -- closes the window still wears the client's default, WoW Forever on Forever and Ka0s Default on
  -- Retail. This addon's profile default is NS.DEFAULT_SKIN (Skin:DefaultSkin()), so its `get` never
  -- answers no skin and the library's settle has nothing to write; the close's put-back is what leaves
  -- the default worn. red under: a profile default that is not the client's, or a close that keeps
  -- the previewed skin.
  local db, want = NS.db, T.forever and "forever" or "ka0s"
  assertEqual(NS.DEFAULT_SKIN, want, "the client's default skin")
  NS.HideSkinPicker()
  db:SetProfile("PickerProbe")
  NS.HideToastPresetPicker()
  NS.HideSkinPicker()
  NS.Schema:Set(PRESET_PATH, true)
  NS.Schema:Set(PATH, false)
  assertEqual(stored(), want, "a new profile stores the client's default")
  local f = NS.MaybeShowSkinPicker()
  assertTrue(f ~= nil and f:IsShown(), "the new profile shows the picker")
  pickRow(f, "obsidian")
  assertEqual(worn(), "obsidian", "the pick is previewed")
  f.close:__fire("OnClick")
  assertFalse(f:IsShown(), "the close control closes the window")
  assertEqual(worn(), want, "closing with no choice wears the client's default")
  assertEqual(stored(), want, "and the profile still stores it")
  assertEqual(NS.Schema:Get(PATH), true, "the close counts as seen")
  db:SetProfile("Default")
  if db.DeleteProfile then pcall(db.DeleteProfile, db, "PickerProbe", true) end
end))

-- ── the eye's window, a store moved under a preview, and the stand-down (LH-01 review) ───────

test("Skin picker: the eye raises the picker over the History window it opens", onWindow(function(f)
  -- The History window is HIGH and toplevel, and the client raises a toplevel frame it shows. The
  -- library raises its DIALOG window after each preview call (OptionsSkinPicker 11); this pins that
  -- the host's enter shows the window synchronously, before that raise. The picker opened with the
  -- window hidden, so test mode is on: the eye turns it off, then on again. red under: an enter that
  -- defers the window past its return, or a library that never raises after it.
  local B = NS.Browser
  local raisedOver
  rawset(f, "Raise", function()
    local w = B:GetWindow()
    raisedOver = w ~= nil and w:IsShown()
  end)
  local ok, err = pcall(function()
    pickRow(f, "obsidian")
    f.preview:__fire("OnClick")
    f.preview:__fire("OnClick")
    assertTrue(B:GetWindow():IsShown(), "the eye did not show the History window")
    assertEqual(raisedOver, true, "the picker was not raised after the History window showed")
    assertTrue(f:IsShown(), "the eye leaves the picker up")
  end)
  rawset(f, "Raise", nil)
  if not ok then error(err, 0) end
end))

test("Skin picker: a close after the store moved under a preview wears the stored skin", onWindow(function(f)
  -- The library's put-back reads spec.get at the close (PK-03), so the store moved under the
  -- preview is what is worn. red under: a spec.get that is not NS.SkinChoice, or a library put-back
  -- of the skin the window opened with (worn and stored would disagree until a reload).
  pickRow(f, "obsidian")
  NS.WriteSkinChoice("ka0s", "azeroth")
  f.close:__fire("OnClick")
  assertFalse(f:IsShown())
  assertEqual(stored(), "azeroth")
  assertEqual(worn(), "azeroth", "the close wore the opened skin over the stored one")
end))

test("Skin picker: the stand-down with a preview pending puts the old skin back, unsaved, unseen", onWindow(function(f)
  pickRow(f, "obsidian")
  NS.Schema:Set("settings.enabled", false)
  local ok, err = pcall(function()
    assertTrue(NS.IsStoodDown(), "the switch stood the addon down")
    assertFalse(f:IsShown(), "the stand-down takes the picker down")
    assertEqual(worn(), "ka0s", "the pending preview is put back")
    assertEqual(stored(), "ka0s", "and never saved")
    assertEqual(NS.Schema:Get(PATH), false, "a stand-down is not the player's close")
  end)
  NS.Schema:Set("settings.enabled", true)
  if not ok then error(err, 0) end
end))

test("Skin picker: the stand-down takes a queued picker out of the queue, unseen", onWindow(function(mine)
  NS.HideSkinPicker()
  local inst, spec = probe()
  inst.SkinPicker(spec)
  assertTrue(select(2, NS.MaybeShowSkinPicker()) == "queued")
  NS.Schema:Set("settings.enabled", false)
  local ok, err = pcall(function()
    inst.HideSkinPicker()
    assertFalse(mine:IsShown(), "a picker queued before the stand-down showed after it")
    assertEqual(NS.Schema:Get(PATH), false, "and was never seen")
  end)
  NS.Schema:Set("settings.enabled", true)
  if not ok then error(err, 0) end
end))

-- ── what the library now does itself (PK-03) ─────────────────────────────────────────────────

test("Skin picker: a close leaves the put-back to the library; the host moves no skin", onWindow(function(f)
  -- PK-03's revert reads spec.get at the close, so the host's old re-apply of the stored pair in
  -- pickerClosed is a second SetChoice for nothing. red under: a pickerClosed that still calls
  -- NS.ApplySkinChoice (a close with no preview pending would move the Skin major once).
  local real, calls = Skin.SetChoice, 0
  rawset(Skin, "SetChoice", function(...) calls = calls + 1; return real(...) end)
  local ok, err = pcall(function()
    f.close:__fire("OnClick")
    assertFalse(f:IsShown())
    assertEqual(calls, 0, "a close with nothing previewed moved the Skin major")
    assertEqual(NS.Schema:Get(PATH), true, "the close still marks the picker seen")
  end)
  rawset(Skin, "SetChoice", real)
  if not ok then error(err, 0) end
end))

test("Skin picker: a picker queued behind another addon's waits for combat to end", onWindow(function(mine)
  -- red under: a queue that shows the next owner's picker on a close made in combat (the old
  -- OptionsSkinPicker advance(), which never read InCombatLockdown()).
  NS.HideSkinPicker()
  local inst, spec = probe()
  local theirs = inst.SkinPicker(spec)
  assertTrue(theirs ~= nil and theirs:IsShown(), "the other addon's picker is up")
  assertTrue(select(2, NS.MaybeShowSkinPicker()) == "queued", "this addon's picker queued")
  local real = mocks.InCombatLockdown
  mocks.InCombatLockdown = function() return true end
  local ok, err = pcall(function()
    theirs.close:__fire("OnClick")
    assertFalse(theirs:IsShown(), "the close control still closes in combat")
    assertFalse(mine:IsShown(), "the queued picker showed mid-combat")
    assertEqual(NS.Schema:Get(PATH), false, "waiting is not seen")
    assertTrue(OptionsLib.__parkFrame ~= nil, "the queue did not park on OptionsRegistry's frame")
    mocks.InCombatLockdown = function() return false end
    -- The park frame's registration is raw (frame:RegisterEvent), which the mock records and
    -- __fireEvent does not reach, so the event goes to it as the client would deliver it.
    OptionsLib.__parkFrame:__fire("OnEvent", "PLAYER_REGEN_ENABLED")
    assertTrue(mine:IsShown(), "combat's end shows the queued picker")
  end)
  mocks.InCombatLockdown = real
  -- A park a failed assertion left behind is drained, so no later suite finds the event registered.
  if OptionsLib.__parkedPanels and #OptionsLib.__parkedPanels > 0 then
    pcall(OptionsLib.__OnParkEvent, "PLAYER_REGEN_ENABLED")
  end
  if not ok then error(err, 0) end
end))

-- ── the preview mode (R6-PV; LibKa0s OptionsSkinPicker 11, spec.preview) ─────────────────────
-- Ka0sAddonsCommonTasks docs/2026-11-03-SMOKE_ROUND6, the lead's call 2: this addon previews in its
-- test mode. A picker that shows with the History window hidden and test mode off turns it on (the
-- start opens the window); the eye toggles it; every close puts back the state the picker opened
-- with, the window hidden again when the preview opened it. Each switch is BrowserTable:SetTestMode,
-- the one switch /lh test, the launcher and the Master controls box share.

local BT, B = NS.BrowserTable, NS.Browser
local function windowShown()
  local w = B:GetWindow()
  return (w ~= nil and w:IsShown()) and true or false
end

--- Run `fn` from test mode off and the History window hidden, both put back whatever it raised.
local function fromHidden(fn)
  return clean(function()
    local ok, err = pcall(function()
      quietly(function()
        if BT.testMode then BT:SetTestMode(false) end
        B:Hide()
        fn()
      end)
    end)
    quietly(function()
      NS.HideSkinPicker()
      if BT.testMode then BT:SetTestMode(false) end
      B:Hide()
    end)
    if not ok then error(err, 0) end
  end)
end

--- `/lh skin`'s picker, asserted up.
local function openVerb()
  local f = NS.RunSkinVerb()
  assertTrue(f ~= nil and f:IsShown(), "/lh skin did not show the picker")
  return f
end

test("Skin preview: /lh skin with the window hidden turns test mode on and shows the window", fromHidden(function()
  -- red under: a spec with no preview hook (nothing enters at show), or an isShown that reads the
  -- window shown when it is not.
  local f = openVerb()
  assertTrue(BT.testMode == true, "the picker did not turn test mode on")
  assertTrue(windowShown(), "the start did not show the History window")
  assertEqual(NS.Schema:Get("state.testMode"), false,
    "the picker turns the history part alone, so the test-all box stays unticked (#50, F68)")
  assertEqual(f.preview.lit, true, "the eye is lit while test mode is on")
  assertTrue(f:IsShown(), "the picker stays up")
end))

test("Skin preview: the eye turns test mode off and on, the window it opened with it", fromHidden(function()
  -- red under: the old enter-only eye (a second click would leave test mode on), or an exit that
  -- leaves the window the preview opened on screen.
  local f = openVerb()
  f.preview:__fire("OnClick")
  assertFalse(BT.testMode == true, "the eye did not turn test mode off")
  assertFalse(windowShown(), "the window the preview opened stayed up")
  assertFalse(f.preview.lit == true, "the eye is dimmed while test mode is off")
  assertTrue(f:IsShown(), "the eye leaves the picker up")
  f.preview:__fire("OnClick")
  assertTrue(BT.testMode == true, "the eye did not turn test mode back on")
  assertTrue(windowShown(), "and the window with it")
  assertEqual(f.preview.lit, true)
end))

-- Every close route the library has, each from the picker open in the mode it entered.
local ROUTES = {
  { "the close control", function(f) f.close:__fire("OnClick") end },
  { "Escape", function(f) f:Hide(); f:__fire("OnHide") end },
  { "Apply", function(f) f.apply:__fire("OnClick") end },
  { "the gear", function(f) f.settings:__fire("OnClick"); PS.homeTab(NS.Panel.general) end },
  { "the stand-down's NS.HideSkinPicker", function() NS.HideSkinPicker() end },
}

for _, route in ipairs(ROUTES) do
  test("Skin preview: " .. route[1] .. " turns test mode off and hides the window again", fromHidden(function()
    -- red under: no restore at the close (test mode and the window left on after the picker), or
    -- one route that skips it.
    local f = openVerb()
    assertTrue(BT.testMode == true and windowShown(), "the picker entered test mode")
    route[2](f)
    assertFalse(f:IsShown(), route[1] .. " did not close the picker")
    assertFalse(BT.testMode == true, route[1] .. " left test mode on")
    assertFalse(windowShown(), route[1] .. " left the History window up")
  end))
end

test("Skin preview: the eye turned off, a close changes nothing more", fromHidden(function()
  local f = openVerb()
  f.preview:__fire("OnClick")
  f.close:__fire("OnClick")
  assertFalse(BT.testMode == true, "a close turned test mode back on")
  assertFalse(windowShown(), "a close showed the window")
end))

test("Skin preview: a History window already shown is left alone", fromHidden(function()
  -- red under: an isShown that always answers false (the picker would push the player's own
  -- window into test mode), or an exit that hides a window the preview did not open.
  B:Show()
  assertTrue(windowShown())
  local f = openVerb()
  assertFalse(BT.testMode == true, "the picker turned test mode on over a shown window")
  assertFalse(f.preview.lit == true, "the eye is dimmed")
  f.preview:__fire("OnClick")
  assertTrue(BT.testMode == true, "the eye still turns test mode on")
  f.preview:__fire("OnClick")
  assertFalse(BT.testMode == true, "and off")
  assertTrue(windowShown(), "the player's window stays up through the eye's stop")
  f.preview:__fire("OnClick")
  f.close:__fire("OnClick")
  assertFalse(BT.testMode == true, "the close turned the eye's test mode off")
  assertTrue(windowShown(), "the close hid a window the player had open")
end))

test("Skin preview: test mode already on stays on; stopped by the eye, a close turns it back on", fromHidden(function()
  BT:SetTestMode(true)
  local f = openVerb()
  assertTrue(BT.testMode == true)
  assertEqual(f.preview.lit, true)
  f.preview:__fire("OnClick")
  assertFalse(BT.testMode == true, "the eye did not stop test mode")
  assertTrue(windowShown(), "the eye hid a window the preview did not open")
  f.close:__fire("OnClick")
  assertTrue(BT.testMode == true, "the close did not put test mode back on")
  assertTrue(windowShown())
end))

test("Skin preview: test mode on with the window closed: the close that turns it back on hides the window again", fromHidden(function()
  -- Test mode outlives its window (the close control and Escape leave it on). The picker shows over
  -- a hidden window with the mode on, so it enters nothing; the eye stops the mode; the close's
  -- restore enter("picker") starts it again, and a start opens the window. red under: a restore that
  -- leaves open a window that was hidden when the picker showed.
  BT:SetTestMode(true)
  B:Hide()
  local f = openVerb()
  assertTrue(BT.testMode == true)
  assertFalse(windowShown(), "the picker opened a window over a mode already on")
  f.preview:__fire("OnClick")
  assertFalse(BT.testMode == true, "the eye did not stop test mode")
  f.close:__fire("OnClick")
  assertTrue(BT.testMode == true, "the close did not put test mode back on")
  assertFalse(windowShown(), "the restore left open a window that was hidden when the picker showed")
end))

test("Skin preview: combat ends the mode under the picker; the close still hides the window the preview opened", fromHidden(function()
  -- EndTestModeForCombat stops the mode without the preview's exit, so the library owes no restore.
  -- red under: a window the preview opened that outlives the picker because the stop was not its own.
  local f = openVerb()
  assertTrue(BT.testMode == true and windowShown())
  BT:EndTestModeForCombat()
  assertFalse(BT.testMode == true)
  f.close:__fire("OnClick")
  assertFalse(windowShown(), "the close left open the window the preview opened")
end))

test("Skin preview: a refused start (combat) moves nothing, and the close undoes nothing", fromHidden(function()
  -- SetTestMode refuses a start in combat with one line and answers false. red under: an enter
  -- that opens the window anyway, or a host flag set by a start that never happened.
  local C = NS.Compat
  local real = C.PlayerInCombat
  C.PlayerInCombat = function() return true end
  local ok, err = pcall(function()
    local f = openVerb()
    assertFalse(BT.testMode == true, "test mode started in combat")
    assertFalse(windowShown(), "a refused start opened the window")
    assertTrue(f:IsShown(), "the picker is still up")
    C.PlayerInCombat = real
    B:Show()
    f.close:__fire("OnClick")
    assertTrue(windowShown(), "the close hid a window the player opened after the refusal")
  end)
  C.PlayerInCombat = real
  if not ok then error(err, 0) end
end))
