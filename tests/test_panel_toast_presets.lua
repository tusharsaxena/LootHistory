-- tests/test_panel_toast_presets.lua — the Toasts page's Presets tab (#47;
-- docs/superpowers/specs/2026-12-05-47-presets-tab-design.md; settings/PanelToastPresets.lua).
--
-- What this pins: the tab second, after General, and the General tab without #46's Presets row (P1);
-- the tab's contents and its What it sets lines (P2); a pick previewing (one snapshot, the preset in
-- one SETTINGS_CHANGED, test mode on), Stop preview, a tab leave, the page's hide, a profile switch, a
-- reset and the stand-down ending it, Apply preset... keeping it (P3); and one preview at a time
-- against the first-run picker and the slash verb (P5).
--
-- Runs after tests/test_panel_toast_layout.lua, with the addon brought up. Every case puts the feeds,
-- the test mode, the lock, the profile and the page's tab back, and leaves the page and the picker down.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local assertEqual, assertTrue, assertFalse = T.assertEqual, T.assertTrue, T.assertFalse

local S = dofile("tests/panel_support.lua")
local AceGUI = S.AceGUI

local C = NS.Constants
local TP = NS.ToastsPage
local TPr = NS.ToastPresets
local Tab = NS.ToastPresetsTab
local O = NS.Options
local APPLY_TEXT = "Apply preset\226\128\166"
local SEEN = "settings.toasts.presetPickerSeen"

local function panel() return M.__subcategories["Toasts"] end
local function testMode() return NS.Toasts._testMode == true end
local function anyUnlocked() return next(NS.State.toastUnlocked) ~= nil end

--- The feeds' preset fields as one comparable line.
local function line(snap)
  snap = snap or TPr.Snapshot()
  local out = {}
  for _, fid in ipairs(C.TOAST_FEEDS) do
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

local function lockAll()
  for _, fid in ipairs(C.TOAST_FEEDS) do
    if NS.State.toastUnlocked[fid] then NS.Toasts:SetUnlocked(fid, false) end
  end
end

--- The widgets made while `fn` runs, in creation order.
local function built(fn)
  local before = #AceGUI.__created
  fn()
  local out = {}
  for i = before + 1, #AceGUI.__created do out[#out + 1] = AceGUI.__created[i] end
  return out
end

--- The live (unreleased) widget of `kind` whose label or text is `text`, newest first.
local function live(kind, text)
  for i = #AceGUI.__created, 1, -1 do
    local w = AceGUI.__created[i]
    if w.type == kind and not w.__released and (w.labelText == text or w.text == text) then return w end
  end
end

--- The page shown on the Presets tab: answers the render's widgets.
local function onTab()
  return built(function()
    TP.ctx.activeTab = Tab.KEY
    S.show(panel())
    TP.Select("main")
  end)
end

local function dropdown() return live("Dropdown", "Preset") end
local function pick(id) dropdown():__fire("OnValueChanged", id) end

--- Run `fn` with the live feeds, the gain feed and the skin picker held (the leak gate, tests/run.lua),
--- the feeds, test mode and lock as found, and everything put back however it ends: the preview
--- ended, the page down on General, the picker down, the Default profile with its own feeds.
local function test(name, fn)
  T.test(name, function()
    local mark = #AceGUI.__created
    local Toasts, GF = NS.Toasts, NS.GainFeed
    local refresh, recompute = Toasts.RefreshConfig, GF.Recompute
    Toasts.RefreshConfig, GF.Recompute = function() end, function() end
    local realSkin = O.SkinPicker
    O.SkinPicker = function() return { spy = true } end
    local snap0, seen0 = TPr.Snapshot(), NS.Schema:Get(SEEN)
    local ok, err = pcall(function() quietly(fn) end)
    quietly(function()
      NS.EndToastPresetsPreview()
      NS.HideToastPresetPicker()
      if NS.db:GetCurrentProfile() ~= "Default" then NS.db:SetProfile("Default") end
      pcall(NS.db.DeleteProfile, NS.db, "PresetTabProbe", true)
      NS.HideToastPresetPicker()
      TPr.Restore(snap0)
      NS.Schema:Set(SEEN, seen0)
      if testMode() then NS.Toasts:SetTestMode(false) end
      lockAll()
      TP.ctx.activeTab = "General"
      TP.Select("main")
    end)
    panel():Hide()
    O.SkinPicker = realSkin
    Toasts.RefreshConfig, GF.Recompute = refresh, recompute
    NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "toasts")
    for i = #AceGUI.__created, mark + 1, -1 do AceGUI.__created[i] = nil end
    if not ok then error(err, 0) end
  end)
end

-- ── P4: no Feed banner on the tab ────────────────────────────────────────────────────────────

--- Whether `widgets` hold the banner's Feed picker.
local function hasBanner(widgets)
  for _, w in ipairs(widgets) do
    if w.type == "Dropdown" and w.labelText == "Feed" then return true end
  end
  return false
end

test("Presets tab: the Feed banner is not drawn on it, and is back on the other tabs (#47 P4)", function()
  -- red under: O.PageBanner drawn whatever the active tab.
  assertFalse(hasBanner(onTab()), "no Feed picker on Presets")
  local back = built(function()
    TP.ctx.activeTab = "General"
    TP.Select("main")
  end)
  assertTrue(hasBanner(back), "the Feed picker is back on General")
  local layout = built(function()
    TP.ctx.activeTab = "Layout"
    TP.Select("progress")
  end)
  assertTrue(hasBanner(layout), "and on Layout, with its feed")
  assertEqual(TP.Selected(), "progress")
end)

-- ── P1: the tab and its place ────────────────────────────────────────────────────────────────

test("Presets tab: second on the strip, right after General, labeled Presets (#47 P1)", function()
  -- red under: a tab placed last, or no tab at all.
  onTab()
  local ctx = TP.ctx
  assertEqual(ctx.activeTab, "Presets", "the page draws the tab")
  TP.ctx.activeTab = "General"
  TP.Select("main")
  ctx.__tabLayout.buttons[2]:__fire("OnClick")
  assertEqual(ctx.activeTab, "Presets", "the second tab is Presets")
  ctx.__tabLayout.buttons[3]:__fire("OnClick")
  assertEqual(ctx.activeTab, "Layout", "and Layout follows it")
  assertEqual(#ctx.__tabLayout.buttons, 7)
end)

test("Presets tab: the General tab no longer carries a Presets row (#47 P1)", function()
  -- red under: #46 F63's row left on General beside the tab.
  local widgets = built(function()
    S.show(panel())
    TP.ctx.activeTab = "General"
    TP.Select("progress")
  end)
  for _, w in ipairs(widgets) do
    assertFalse(w.type == "Dropdown" and w.labelText == "Preset", "no Preset dropdown on General")
    assertFalse(w.type == "Button" and w.text == APPLY_TEXT, "no Apply preset... on General")
    assertFalse(w.type == "Heading" and w.text == "Presets (all feeds)", "no Presets heading")
  end
  assertEqual(TP.PRESETS_SUBGROUP, nil, "the row's heading is gone")
end)

-- ── P2: the contents ─────────────────────────────────────────────────────────────────────────

test("Presets tab: the intro, the Preset dropdown, the status line, What it sets and the button pair (#47 P2)", function()
  NS.Schema:Set("settings.toasts.feeds.main.shown", 9)   -- matches no preset
  local widgets = onTab()
  -- Each part by its widget type and its text (or label): the first one of each, in creation order.
  local PARTS = {
    intro = { "Label", Tab.INTRO }, dd = { "Dropdown", "Preset" },
    status = { "Label", "Pick a preset to see it on your screen." }, what = { "Heading", "What it sets" },
    apply = { "Button", APPLY_TEXT }, stop = { "Button", "Stop preview" },
  }
  local at = {}
  for i, w in ipairs(widgets) do
    for name, want in pairs(PARTS) do
      if not at[name] and w.type == want[1] and (w.text == want[2] or w.labelText == want[2]) then at[name] = i end
    end
  end
  local dd = widgets[at.dd]
  assertTrue(Tab.INTRO:find("^A preset is a ready%-made set of toast feeds") ~= nil, "the intro")
  local order, last = { "intro", "dd", "status", "what", "apply", "stop" }, 0
  for _, name in ipairs(order) do
    assertTrue(at[name] ~= nil, "drawn: " .. name)
    assertTrue(at[name] > last, name .. " is below the part before it (the spec's order)")
    last = at[name]
  end
  assertEqual(table.concat(dd.order, ","), "simple,intermediate,advanced,expert", "the four, in order")
  assertEqual(dd.list.simple, "Simple - 1 feed")
  assertEqual(dd.list.expert, "Expert - 3 feeds")
  assertEqual(dd.value, nil, "no preset matches")
end)

test("Presets tab: What it sets names each feed's kinds, position and count, and Off (#47 P2)", function()
  -- red under: a line per preset rather than per feed, a slot code instead of words, or an off feed left out.
  local simple = Tab.Lines("simple")
  assertEqual(simple[1], "Loot: Items, Money, Currencies - bottom right - 4 shown")
  assertEqual(simple[2], "Progress: Off")
  assertEqual(simple[3], "Third feed: Off")
  local expert = Tab.Lines("expert")
  local loot = C.FEATURE.toastAppearances and "Loot: Items, Appearances - bottom right - 5 shown"
    or "Loot: Items - bottom right - 5 shown"
  assertEqual(expert[1], loot, "the Appearances kind follows the client's feature gate")
  assertEqual(expert[2], "Progress: Reputation, Experience, Skill-ups - top center - 5 shown")
  assertEqual(expert[3], "Third feed: Money, Currencies - bottom right - 3 shown")
  assertEqual(#Tab.Lines("nosuch"), 0)
end)

test("Presets tab: a client without toast appearances masks the Appearances kind (#47 P2, Forever gate)", function()
  -- red under: the kinds read straight off the preset, naming a kind the client cannot toast.
  local saved = C.FEATURE.toastAppearances
  C.FEATURE.toastAppearances = false
  local ok, err = pcall(function()
    assertEqual(Tab.Lines("expert")[1], "Loot: Items - bottom right - 5 shown")
    assertEqual(Tab.Lines("advanced")[1], "Loot: Items, Money, Currencies - bottom right - 5 shown")
  end)
  C.FEATURE.toastAppearances = saved
  if not ok then error(err, 0) end
end)

-- ── P3: the preview ──────────────────────────────────────────────────────────────────────────

test("Presets tab: a pick previews it in ONE SETTINGS_CHANGED; a second pick swaps without a new snapshot (#47 P3)", function()
  -- red under: a snapshot per pick (Stop would restore the first preset), a write per feed, or test mode left off.
  NS.Schema:Set("settings.toasts.feeds.main.shown", 9)
  local before = line()
  onTab()
  local reasons = {}
  local ev = NS.NewBusTarget()
  ev:RegisterMessage(NS.MSG.SETTINGS_CHANGED, function(_, r) reasons[#reasons + 1] = r end)
  local ok, err = pcall(pick, "expert")
  ev:UnregisterAllMessages()
  if not ok then error(err, 0) end
  assertEqual(table.concat(reasons, ","), "toasts", "one SETTINGS_CHANGED")
  assertEqual(TPr.Match(), "expert", "the preset is written")
  assertTrue(testMode(), "toast test mode on")
  assertEqual(line(Tab.state.snap), before, "the snapshot is the feeds before the pick")
  assertEqual(Tab.Status(), "Previewing Expert on your screen in test mode. Nothing is saved until Apply; "
    .. "leaving this tab or closing Settings puts your feeds back.")
  assertTrue(live("Label", Tab.Status()) ~= nil, "the status line says so")
  assertEqual(dropdown().value, "expert")
  pick("simple")
  assertEqual(TPr.Match(), "simple", "the second pick swaps")
  assertEqual(line(Tab.state.snap), before, "one snapshot, taken before the first pick")
  assertTrue(live("Label", "Loot: Items, Money, Currencies - bottom right - 4 shown") ~= nil,
    "What it sets follows the pick")
end)

test("Presets tab: Stop preview restores the feeds, the test mode and the lock found (#47 P3)", function()
  local before = line()
  onTab()
  pick("expert")
  NS.Toasts:SetUnlocked("main", true)
  live("Button", "Stop preview"):__fire("OnClick")
  assertEqual(line(), before, "the feeds are back")
  assertFalse(testMode(), "test mode is back off")
  assertFalse(anyUnlocked(), "the lock is back")
  assertEqual(Tab.state.snap, nil)
  assertEqual(Tab.Status(), "Pick a preset to see it on your screen.")
end)

test("Presets tab: leaving it for another tab restores the preview (#47 P3)", function()
  -- red under: a leave that is not noticed, so the preview stays on screen under another tab.
  local before = line()
  onTab()
  pick("intermediate")
  TP.ctx.__tabLayout.buttons[3]:__fire("OnClick")
  assertEqual(TP.ctx.activeTab, "Layout")
  assertEqual(line(), before, "the feeds are back")
  assertFalse(testMode(), "test mode is back off")
  assertEqual(Tab.state.snap, nil)
end)

test("Presets tab: closing Settings restores the preview (#47 P3)", function()
  local before = line()
  NS.Toasts:SetTestMode(true)   -- found on: put back on
  onTab()
  pick("expert")
  panel():Hide()
  panel():__fire("OnHide")
  assertEqual(line(), before, "the feeds are back")
  assertTrue(testMode(), "the test mode found (on) is back")
  assertEqual(Tab.state.snap, nil)
end)

test("Presets tab: a profile switch restores into the profile it previewed on (#47 P3)", function()
  -- red under: an end at OnProfileChanged only (Restore refuses the new profile, and the old keeps the preview).
  local before = line()
  NS.Schema:Set(SEEN, true)
  onTab()
  pick("expert")
  NS.OnProfileShutdown()   -- AceDB fires it while the old profile is still active
  NS.db:SetProfile("PresetTabProbe")
  assertEqual(Tab.state.snap, nil, "the preview ended")
  assertEqual(TPr.Match(), "advanced", "the new profile's feeds are its own")
  NS.HideToastPresetPicker()
  NS.db:SetProfile("Default")
  assertEqual(line(), before, "the old profile got its feeds back")
  assertFalse(testMode())
end)

test("Presets tab: a reset profile drops the snapshot rather than writing it over the reset (#47 P3)", function()
  NS.db:SetProfile("PresetTabProbe")
  NS.HideToastPresetPicker()
  onTab()
  pick("simple")
  NS.db:ResetProfile()
  NS.HideToastPresetPicker()
  assertEqual(Tab.state.snap, nil)
  assertEqual(TPr.Match(), "advanced", "the reset's defaults are kept")
  assertFalse(testMode(), "the test mode found is back")
end)

test("Presets tab: the stand-down restores the preview and leaves every feed locked (#47 P3)", function()
  -- red under: no stand-down step (the preview outlives the addon), or an unlock put back on a stood-down addon.
  local before = line()
  NS.Toasts:SetUnlocked("main", true)
  onTab()
  pick("expert")
  NS.Schema:Set("settings.enabled", false)
  local ok, err = pcall(function()
    assertEqual(Tab.state.snap, nil, "the preview ended")
    assertEqual(line(), before, "the feeds are back")
    assertFalse(testMode())
    assertFalse(anyUnlocked(), "no feed unlocked on the stood-down addon")
    local out = quietly(function() pick("simple") end)
    assertEqual(Tab.state.snap, nil, "a pick refuses while the addon is off")
    assertEqual(out[#out], NS.PREFIX .. " " .. NS.RefusalLine(), "with the refusal line")
    assertEqual(line(), before, "and writes nothing")
  end)
  NS.Schema:Set("settings.enabled", true)
  if not ok then error(err, 0) end
end)

test("Presets tab: Apply preset... asks; Accept keeps it, test mode off, every feed locked; Cancel keeps the preview (#47 P3)", function()
  local popups = {}
  local real = M.StaticPopup_Show
  M.StaticPopup_Show = function(which, a, b, data) popups[#popups + 1] = { which, a, b, data }; return {} end
  local ok, err = pcall(function()
    onTab()
    pick("expert")
    NS.Toasts:SetUnlocked("main", true)
    live("Button", APPLY_TEXT):__fire("OnClick")
    assertEqual(#popups, 1, "the preset confirm")
    assertEqual(popups[1][1], TPr.POPUP); assertEqual(popups[1][4].name, "expert")
    assertTrue(Tab.state.snap ~= nil and testMode(), "Cancel (nothing more) leaves the preview up")
    quietly(function() M.StaticPopupDialogs[TPr.POPUP].OnAccept(nil, popups[1][4]) end)
    assertEqual(TPr.Match(), "expert", "Accept keeps the preset")
    assertEqual(Tab.state.snap, nil, "the snapshot is dropped")
    assertFalse(testMode(), "test mode off")
    assertFalse(anyUnlocked(), "every feed locked")
  end)
  M.StaticPopup_Show = real
  if not ok then error(err, 0) end
end)

test("Presets tab: Apply preset... is refused in combat through the library, and its confirm tells the accept the page asked (options-ui-§2)", function()
  -- red under: the press without O.RefuseInCombat (a confirm raised mid-pull), or TPr.Confirm called
  -- without `panel`, so the accept could not refuse (tests/test_refuse_combat.lua pins the accept).
  local popups = {}
  local real, realCombat = M.StaticPopup_Show, M.InCombatLockdown
  M.StaticPopup_Show = function(which, a, b, data) popups[#popups + 1] = { which, a, b, data }; return {} end
  local ok, err = pcall(function()
    onTab()
    pick("expert")
    M.InCombatLockdown = function() return true end
    quietly(function() live("Button", APPLY_TEXT):__fire("OnClick") end)
    M.InCombatLockdown = realCombat
    assertEqual(#popups, 0, "no confirm is raised in combat")
    live("Button", APPLY_TEXT):__fire("OnClick")
    assertEqual(#popups, 1, "out of combat the press asks")
    assertTrue(popups[1][4] and popups[1][4].panel == true, "the confirm carries panel = true")
  end)
  M.StaticPopup_Show, M.InCombatLockdown = real, realCombat
  O.__combatHook(false)
  if not ok then error(err, 0) end
end)

--- `v` as one comparable string, table keys sorted.
local function ser(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local out = {}
  for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. ser(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end

--- A customized look on every feed: the gap, a color, the countdown and a stored layout on Loot.
local function customize()
  local P = "settings.toasts.feeds."
  NS.Schema:Set(P .. "main.gap", 6)
  NS.Schema:Set(P .. "main.bgColor", { r = 1, g = 0, b = 0, a = 1 })
  NS.Schema:Set(P .. "progress.barHeight", 4)
  NS.Schema:Set(P .. "main.layouts", { [C.GainKind.ITEM] = NS.ToastLayout.Default(C.GainKind.ITEM) })
end

test("Presets tab: Stop preview puts a customized feed back exactly, layouts and colors included (#50 F76)", function()
  -- red under: a snapshot of the preset fields alone, so the preset's reset of the look outlives the preview.
  customize()
  local before = ser(TPr.Snapshot().feeds)
  onTab()
  pick("intermediate")
  local layouts = NS.db.profile.settings.toasts.feeds.main.layouts
  local money = layouts[C.GainKind.GOLD]
  assertEqual(money and table.concat(money.slots.tr.elements, ","), "source",
    "the preview writes the preset's own layouts (#51 F83, PL1)")
  assertEqual(layouts[C.GainKind.ITEM], nil, "and the customized item layout gives way to the default")
  live("Button", "Stop preview"):__fire("OnClick")
  assertEqual(ser(TPr.Snapshot().feeds), before, "every row of every feed is back")
  assertTrue(NS.db.profile.settings.toasts.feeds.main.layouts[C.GainKind.ITEM] ~= nil, "the layout is back")
end)

test("Presets tab: pick, Apply, confirm, leave the tab and close Settings keeps the preset whole (#50 F76)", function()
  -- red under: the owner's report. A preset that keeps the layouts (or the look), or a leave or a hide
  -- after the confirm whose restore writes the snapshot back over the apply.
  local popups = {}
  local real = M.StaticPopup_Show
  M.StaticPopup_Show = function(which, a, b, data) popups[#popups + 1] = { which, a, b, data }; return {} end
  local ok, err = pcall(function()
    customize()
    onTab()
    pick("intermediate")
    live("Button", APPLY_TEXT):__fire("OnClick")
    assertEqual(#popups, 1, "the preset confirm")
    quietly(function() M.StaticPopupDialogs[TPr.POPUP].OnAccept(nil, popups[1][4]) end)
    TP.ctx.__tabLayout.buttons[3]:__fire("OnClick")
    assertEqual(TP.ctx.activeTab, "Layout", "the tab is left")
    panel():Hide()
    panel():__fire("OnHide")
    local want = NS.ToastPresetData.Fields("intermediate")
    local got = TPr.Snapshot().feeds
    for _, fid in ipairs(C.TOAST_FEEDS) do
      local w = {}
      for _, leaf in ipairs(TPr._feedLeaves(fid)) do
        local v = want[fid]
        for part in leaf:gmatch("[^%.]+") do
          if type(v) == "table" then v = v[part] else v = nil end
        end
        if v ~= nil then
          local node = w
          local parts = {}
          for part in leaf:gmatch("[^%.]+") do parts[#parts + 1] = part end
          for i = 1, #parts - 1 do node[parts[i]] = node[parts[i]] or {}; node = node[parts[i]] end
          node[parts[#parts]] = v
        end
      end
      assertEqual(ser(got[fid]), ser(w), fid .. " is the preset's, every row")
    end
    assertEqual(TPr.Match(), "intermediate")
    local money = NS.db.profile.settings.toasts.feeds.main.layouts[C.GainKind.GOLD]
    assertEqual(money and table.concat(money.slots.tr.elements, ","), "source", "the layouts are the preset's (#51 F83, PL1)")
    assertEqual(Tab.state.snap, nil, "no preview is left to restore")
  end)
  M.StaticPopup_Show = real
  if not ok then error(err, 0) end
end)

-- ── P5: one preview at a time ────────────────────────────────────────────────────────────────

test("Presets tab: opening the picker ends the tab's preview, and a tab pick ends the picker's (#47 P5)", function()
  -- red under: both holding a snapshot, so one's restore writes the other's preview back.
  local before = line()
  NS.Schema:Set(SEEN, true)
  onTab()
  pick("expert")
  local f = NS.ShowToastPresetPicker()
  assertEqual(Tab.state.snap, nil, "the tab's preview ended")
  assertEqual(line(), before, "restored")
  assertFalse(NS.ToastPresetPicker.state.testAtOpen, "the picker found the player's own test mode")
  f.dd.onSelect("simple")
  assertTrue(NS.ToastPresetPicker.state.snap ~= nil, "the picker previews")
  pick("intermediate")
  assertFalse(f:IsShown(), "the tab's pick took the picker down")
  assertEqual(NS.ToastPresetPicker.state.snap, nil)
  assertEqual(line(Tab.state.snap), before, "the tab snapshotted the player's own feeds")
  assertFalse(Tab.state.testAtOpen, "and found the player's own test mode")
  assertEqual(NS.Schema:Get(SEEN), true)
end)

test("Presets tab: a pick in combat is refused by the combat lock and keeps the picker's held start (#47 P5)", function()
  -- red under: a pick that reaches the tab in combat (a control outside the library's write seam), whose
  -- NS.HideToastPresetPicker drops the PLAYER_REGEN_ENABLED hold, so neither the toast preset picker nor
  -- the skin picker behind it shows this session.
  local before = line()
  NS.Schema:Set(SEEN, false)
  NS.HideToastPresetPicker()
  onTab()   -- drawn before the fight: the library refuses a structural render in combat
  local real = M.InCombatLockdown
  M.InCombatLockdown = function() return true end
  local ok, err = pcall(function()
    assertEqual(NS.MaybeShowToastPresetPicker(), nil, "held in combat")
    pick("simple")
    assertEqual(Tab.state.snap, nil, "the library's combat lock refused the pick")
    assertEqual(line(), before, "nothing written")
    assertTrue(NS.ToastPresetPickerHolding(), "the held start survives")
    M.InCombatLockdown = function() return false end
    M.__fireEvent("PLAYER_REGEN_ENABLED")
    assertTrue(NS.ToastPresetPicker.frame:IsShown(), "the combat edge shows the picker")
  end)
  M.InCombatLockdown = real
  if not ok then error(err, 0) end
end)

test("Presets tab: a preset confirmed by the slash verb during the preview ends it, keeping that preset (#47 P5)", function()
  local popups = {}
  local real = M.StaticPopup_Show
  M.StaticPopup_Show = function(which, a, b, data) popups[#popups + 1] = { which, a, b, data }; return {} end
  local ok, err = pcall(function()
    NS.Toasts:SetUnlocked("main", true)
    onTab()
    pick("expert")
    lockAll()
    quietly(function() NS.Slash:OnSlash("toast preset simple") end)
    quietly(function() M.StaticPopupDialogs[TPr.POPUP].OnAccept(nil, popups[#popups][4]) end)
    assertEqual(TPr.Match(), "simple", "the confirmed preset is kept")
    assertEqual(Tab.state.snap, nil, "the preview ended")
    assertFalse(testMode(), "the test mode found is back")
    assertTrue(NS.State.toastUnlocked.main == true, "and the lock found")
  end)
  M.StaticPopup_Show = real
  if not ok then error(err, 0) end
end)

test("Presets tab: no note sits flush on the control under it (LibKa0s#127)", function()
  -- red under: the intro flush on the Preset dropdown's row, or the last What it sets line flush on
  -- the button pair; each takes TextRow{gapBelow = true}, a ROW_VSPACER gap.
  local widgets = onTab()
  local intro
  for _, w in ipairs(widgets) do
    if w.type == "Label" and w.text == Tab.INTRO then intro = w; break end
  end
  assertTrue(intro ~= nil, "the intro is drawn")
  local holder = TP.ctx.scroll   -- the page's scroll, which the tab body draws into
  assertTrue(holder ~= nil and holder.children ~= nil, "the tab's container")
  local at
  for i, w in ipairs(holder.children) do if w == intro then at = i end end
  assertTrue(at ~= nil, "the intro is in the page's scroll")
  local flush = T.flushNotes(holder)
  assertEqual(#flush, 0, "a flush note: " .. tostring(flush[1] and flush[1].text))
  assertEqual(holder.children[at + 1].height, O.ROW_VSPACER, "the intro's gap")
end)
