local _, NS = ...

-- settings/ToastPresetPicker.lua -- the first-run toast preset picker (#46 F62;
-- docs/superpowers/specs/2026-12-04-46-feedback-round-5-design.md, "The picker"). Modeled on Ka0s
-- Aura Master's settings/PresetPicker.lua; where the spec's table and that file differ, the spec wins.
--
-- WHAT IT PUBLISHES
--
--   NS.ToastPresetPickerDue()       true while the active profile has not closed the picker
--                                   (`settings.toasts.presetPickerSeen` false) and the addon stands
--                                   up: what the login and every profile event ask.
--   NS.MaybeShowToastPresetPicker() the first-run showing, when due; in combat held for
--                                   PLAYER_REGEN_ENABLED (one target at most). Answers the window or nil.
--   NS.ShowToastPresetPicker()      `/lh toast preset` with no name: the window on demand, whatever
--                                   the latch says; refused in combat with the combat line.
--   NS.HideToastPresetPicker(r)     this addon's own hide (the stand-down, the profile events, AceDB's
--                                   OnProfileShutdown and OnDatabaseShutdown): the window down WITHOUT
--                                   marking it seen, a preview it started restored, the test mode and
--                                   lock it found put back, a held start dropped. `r` true when the
--                                   active profile was just replaced (a reset or a copy): its feeds are
--                                   the replacement's, so no snapshot is written over them.
--   NS.ToastPresetPickerAdopt()     a preset confirmed elsewhere while the window is up (the slash
--                                   verb's or the Toasts page's confirm, NS.ToastPresets.ApplyAndSay):
--                                   the snapshot dropped and the dropdown repainted, so that apply is
--                                   the new baseline and Not now keeps it.
--   NS.ToastPresetPickerHolding()   true while the window is up or a start is held: core/SkinSetup.lua's
--                                   skin picker waits behind it, so the two never show at once.
--   NS.ToastPresetPicker            { frame, state }: the window once built and its session state, for
--                                   the suites.
--
-- WHEN. Once per profile, before the skin picker: addon:OnEnterWorld (core/LootHistory.lua) shows it at
-- once and arms no skin start while it is due; every close the player makes marks it seen through the
-- Schema seam and then calls NS.MaybeShowSkinPicker, except the gear's, which opens Settings (the skin
-- picker is modal too and would cover the panel the player asked for, so it stays due). A new or reset
-- profile is offered it again after the profile event (NS.OnProfileEvent); a copied profile carries
-- its source's flag. Migration v20 marks every stored profile seen, so an upgrade never shows it.
--
-- WHAT A PICK DOES. Nothing is previewed on open: the dropdown shows the preset the feeds match, or
-- none. The first pick snapshots the feeds' preset fields (NS.ToastPresets.Snapshot, once per
-- showing), every pick writes its preset (NS.ToastPresets.Apply, one batch) and turns toast test mode
-- on (NS.Toasts:SetTestMode, the toast half of `/lh test`), so the real feeds show samples where they
-- will sit. Apply keeps it, turns test mode off and locks the feeds; Not now, the close mark, Escape
-- and this addon's own hides restore the snapshot and put back the test mode and the lock they found
-- (the lock through NS.Toasts:SetUnlocked, the seam `/lh toast unlock` drives).
--
-- THE CONFIRM. The first-run showing's Apply asks nothing (the profile is new). An on-demand showing's
-- Apply ends the preview with a restore and hands the pick to NS.ToastPresets.Confirm, the StaticPopup
-- `/lh toast preset <name>` raises, so the player's own feeds are what the question is about.
--
-- A PROFILE SWITCH restores into the profile the window opened on: AceDB fires OnProfileShutdown while
-- that profile is still the active one (core/LifecycleSetup.lua's NS.BindLifecycle), and the hide
-- there writes the snapshot back through the Schema seam. A logout or /reload does the same at
-- OnDatabaseShutdown, before SavedVariables are written.
--
-- BUILT FROM THIS ADDON'S SEAMS: the shell through NS.ApplySkin, the title marks through
-- NS.MakeHeaderButtons (gear and close), the dropdown through NS.MakeDropdown, the footer through
-- NS.MakeFooter and the buttons through NS.Browser.MakeFlatButton, each guarded so a degraded install
-- draws stock frames. DIALOG strata (NS.Constants.LAYERS.STRATA.MODAL), the skin picker's layer
-- (frame-layering-§1); toplevel, and on show it re-raises any shown StaticPopup (frame-layering-§4).

local L = NS.L

NS.ToastPresetPicker = NS.ToastPresetPicker or {}
local Picker = NS.ToastPresetPicker

local KC = LibStub and LibStub("LibKa0s-Core-1.0", true)

local WINDOW = "LootHistoryToastPresetPicker"
local SEEN_PATH = "settings.toasts.presetPickerSeen"
local WIDTH, PAD, ROW_H, GAP = 300, 14, 22, 8
local NOT_NOW_W = 90
local SKIN_SHARE = 0.75   -- the skin picker's spot: its center 75 % of the way up UIParent

-- The window's session state. `sel` is the preset the dropdown shows (nil: none matches); `picked`
-- whether the player chose one since it opened; `snap` the feeds before the first pick (nil while
-- nothing is previewed); `firstRun` whether this showing is the first-run one (no confirm);
-- `testAtOpen` and `unlockedAtOpen` the toast test mode and the unlocked feeds it found.
local state = { sel = nil, picked = false, snap = nil, firstRun = false, testAtOpen = false, unlockedAtOpen = {} }
Picker.state = state
local closing = false   -- true while this file hides the window itself, so OnHide is not a close
local toSettings = false -- true while the gear closes the window: no skin picker over the panel
local holdTarget        -- the one-shot PLAYER_REGEN_ENABLED target, while a start is held

local refresh           -- below: repaints the controls from `state`

--- Call the skin facade's `member` when it has one (the degraded facade lacks some).
local function paint(member, ...)
  local fn = NS.Skin and NS.Skin[member]
  if type(fn) == "function" then return fn(...) end
end

local function choiceLabel(id) return NS.ToastPresets.ChoiceLabel(id) end

-- ── the toast test mode and the lock ─────────────────────────────────────────────────────────

local function testModeOn() return NS.Toasts ~= nil and NS.Toasts._testMode == true end

local function setTestMode(on)
  local T = NS.Toasts
  if T and T.SetTestMode and testModeOn() ~= (on == true) then T:SetTestMode(on) end
end

local function anyUnlocked() return next(NS.State.toastUnlocked) ~= nil end

--- Every feed back to `want` ({ [fid] = true } unlocked, else locked), through the unlock seam.
local function setUnlocked(want)
  local T = NS.Toasts
  if not (T and T.SetUnlocked) then return end
  for _, fid in ipairs(NS.Constants.TOAST_FEEDS) do
    local on = want[fid] == true
    if (NS.State.toastUnlocked[fid] == true) ~= on then T:SetUnlocked(fid, on) end
  end
end

--- What the window found at open: the toast test mode and the unlocked feeds.
local function recordFound()
  state.testAtOpen = testModeOn()
  local u = {}
  for fid in pairs(NS.State.toastUnlocked) do u[fid] = true end
  state.unlockedAtOpen = u
end

--- The test mode and lock the window found, put back. On a stood-down addon the lock stays as
--- Toasts:Disable left it (every feed locked): an unlock there would show a draggable feed with
--- samples while the addon is off.
local function putBackFound()
  setTestMode(state.testAtOpen)
  if NS.IsStoodDown and NS.IsStoodDown() then return end
  setUnlocked(state.unlockedAtOpen)
end

--- The preview this window started, restored (one batch; refused, writing nothing, on another profile).
local function restorePreview()
  local snap = state.snap
  state.snap = nil
  if snap then NS.ToastPresets.Restore(snap) end
end

local function toggleLock()
  if NS.Toasts and NS.Toasts.RunVerb then NS.Toasts:RunVerb(anyUnlocked() and "lock" or "unlock") end
  refresh()
end

local function toggleTest()
  setTestMode(not testModeOn())
  refresh()
end

-- ── closing ──────────────────────────────────────────────────────────────────────────────────

local function hideQuietly()
  local f = Picker.frame
  closing = true
  if f then f:Hide() end
  closing = false
  state.picked = false
end

--- The player's close of any kind: the window down, the latch set through the Schema seam, then the
--- skin picker's turn (not after the gear, which opens Settings).
local function finish()
  hideQuietly()
  if NS.Schema and NS.Schema.Set then NS.Schema:Set(SEEN_PATH, true) end
  if not toSettings and NS.MaybeShowSkinPicker then NS.MaybeShowSkinPicker() end
end

--- Not now, the close mark, Escape, the gear: the preview restored, the found state back.
local function dismiss()
  restorePreview()
  putBackFound()
  finish()
end

--- Apply. Nothing picked keeps what is there. The first-run showing keeps the preview with no question;
--- an on-demand one ends it with a restore and asks first (NS.ToastPresets.Confirm).
local function apply()
  local sel = state.sel
  if not (state.picked and sel) then return dismiss() end
  if state.firstRun then
    state.snap = nil
    setTestMode(false)
    setUnlocked({})
    finish()
    NS.Print(L["Toast preset applied: %s."]:format(L[NS.ToastPresets.Label(sel)]))
    return
  end
  restorePreview()
  putBackFound()
  finish()
  NS.ToastPresets.Confirm(sel)
end

--- A pick: snapshot once, write the preset, toast test mode on.
local function pick(id)
  if not NS.ToastPresets.Find(id) then return end
  if not state.snap then state.snap = NS.ToastPresets.Snapshot() end
  state.sel, state.picked = id, true
  NS.ToastPresets.Apply(id)
  setTestMode(true)
  refresh()
end

-- ── building the window ──────────────────────────────────────────────────────────────────────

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

--- The preset dropdown: the library's, or, without it, a button that steps through the presets.
local function buildDropdown(f)
  local width = WIDTH - 2 * PAD
  local dd = NS.MakeDropdown and NS.MakeDropdown(f, width)
  if dd then
    local options = {}
    for _, id in ipairs(NS.ToastPresets.Names()) do options[#options + 1] = { value = id, label = choiceLabel(id) } end
    dd:SetOptions(options)
  else
    dd = button(f, "", function() end)
    dd.SetValue = function(self, _, label) self.text:SetText(label or "") end
    dd:SetScript("OnClick", function(self)
      local names, at = NS.ToastPresets.Names(), 0
      for i, id in ipairs(names) do if id == state.sel then at = i end end
      self.onSelect(names[at % #names + 1])
    end)
  end
  dd:SetHeight(ROW_H)
  dd.onSelect = function(value) pick(value) end
  f.dd = dd
end

local function plainClose(parent, onClick)
  local b = button(parent, "x", onClick)
  b:SetWidth(ROW_H)
  return b
end

--- The gear: the window down as Not now (its latch set, no skin picker over the panel), then
--- Settings on the Toasts page, where its Presets row is.
local function openSettings()
  toSettings = true
  dismiss()
  toSettings = false
  local O = NS.Options
  if O and O.OpenOptionsPanel then O.OpenOptionsPanel("Toasts") end
end

local function buildMarks(f)
  local close = function() dismiss() end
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
  f.title:SetText(L["Choose a toast preset"])
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -10)
  paint("Header", f, { title = f.title, right = buildMarks(f) })
  f.owner = fontString(f, "GameFontNormal", "heading")
  f.owner:SetText(NS.BRAND or "Ka0s Loot History")
  buildDropdown(f)
  f.blurb = fontString(f, "GameFontHighlightSmall")
  f.nextHint = fontString(f, "GameFontHighlightSmall", "muted")
  f.nextHint:SetText(L["The skin picker opens next."])
  f.status = fontString(f, "GameFontNormalSmall", "accent")
  f.status:SetText(L["On your screen now. Nothing is saved until Apply."])
  f.lockToggle = button(f, "", toggleLock)
  f.testToggle = button(f, "", toggleTest)
  f.apply = button(f, L["Apply"], apply, true)
  f.notNow = button(f, L["Not now"], dismiss)
  f.footer = NS.MakeFooter(f, { left = L["Change it later on Toasts > Presets."] })
end

local function build()
  local f = CreateFrame("Frame", WINDOW, UIParent, "BackdropTemplate")
  Picker.frame = f
  f:Hide()
  f:SetWidth(WIDTH)
  f:SetFrameStrata(NS.Constants.LAYERS.STRATA.MODAL)   -- DIALOG, the skin picker's tier (frame-layering-§1)
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  -- Escape (UISpecialFrames) hides it: a close. A hide of UIParent (Alt-Z) fires OnHide with the window
  -- still shown, and a hide this file makes itself is not the player's: neither is a close.
  f:SetScript("OnHide", function(self)
    if closing or (self.IsShown and self:IsShown()) then return end
    dismiss()
  end)
  if NS.ApplySkin then NS.ApplySkin(f) end
  buildBody(f)
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, WINDOW) end
  return f
end

-- ── laying it out and painting it ────────────────────────────────────────────────────────────

--- One row under the last: `region` placed `h` tall, a GAP below the previous row.
local function stack(f, y, region, h, x, w)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT", f, "TOPLEFT", x or PAD, -y)
  region:SetWidth(w or (WIDTH - 2 * PAD))
  region:SetHeight(h)
  return y + h + GAP
end

local function layout(f)
  local half = (WIDTH - 2 * PAD) / 2
  local y = stack(f, 34, f.owner, 16)
  y = stack(f, y, f.dd, ROW_H)
  y = stack(f, y, f.blurb, 28)
  if f.nextHint:IsShown() then y = stack(f, y, f.nextHint, 14) end
  if f.status:IsShown() then y = stack(f, y, f.status, 14) end
  stack(f, y, f.lockToggle, ROW_H, PAD, half - 3)
  y = stack(f, y, f.testToggle, ROW_H, PAD + half + 3, half - 3)
  local applyW = WIDTH - 2 * PAD - NOT_NOW_W - 6
  stack(f, y, f.apply, ROW_H, PAD, applyW)
  y = stack(f, y, f.notNow, ROW_H, PAD + applyW + 6, NOT_NOW_W)
  -- The body ends a row gap above the footer, which sits on the bottom edge.
  f:SetHeight(y + (NS.FooterHeight and NS.FooterHeight() or 24))
end

function refresh()
  local f = Picker.frame
  if not f then return end
  local sel = state.sel
  if f.dd.SetValue then f.dd:SetValue(sel, sel and choiceLabel(sel) or L["Pick a preset"]) end
  f.blurb:SetText(sel and L[NS.ToastPresets.Description(sel)] or L["Your feeds match no preset. Pick one to see it on your screen."])
  f.nextHint:SetShown((NS.SkinPickerDue and NS.SkinPickerDue()) and true or false)
  f.status:SetShown(state.snap ~= nil)
  f.lockToggle.text:SetText(anyUnlocked() and L["Toasts: unlocked"] or L["Toasts: locked"])
  f.testToggle.text:SetText(testModeOn() and L["Test mode: on"] or L["Test mode: off"])
  layout(f)
end

-- ── showing and hiding ───────────────────────────────────────────────────────────────────────

local function dropHold()
  if holdTarget then holdTarget:UnregisterAllEvents(); holdTarget = nil end
end

--- Place the window where the skin picker opens: centered across, its center 75 % of the way up
--- UIParent, or the bare CENTER when UIParent's height cannot be read.
local function place(f)
  local h = UIParent and UIParent.GetHeight and UIParent:GetHeight()
  f:ClearAllPoints()
  if type(h) == "number" and h > 0 then
    f:SetPoint("CENTER", UIParent, "BOTTOM", 0, h * SKIN_SHARE)
  else
    f:SetPoint("CENTER")
  end
end

--- Show the window, fresh: the matching preset (or none) selected, nothing picked or previewed. The
--- skin picker goes down first, unmarked, so the two never show at once; it comes back after the close.
local function show(firstRun)
  local f = Picker.frame or build()
  if not f:IsShown() then
    state.sel, state.picked, state.snap, state.firstRun = NS.ToastPresets.Match(), false, nil, firstRun
    recordFound()
    place(f)
  end
  if NS.HideSkinPicker then NS.HideSkinPicker() end
  f:Show()
  refresh()
  if f.Raise then f:Raise() end
  if KC and type(KC.RaiseStaticPopups) == "function" then KC.RaiseStaticPopups() end
  return f
end

function NS.ToastPresetPickerDue()
  local S = NS.Schema
  if not (NS.db and NS.db.profile and S and S.Get and NS.ToastPresets) then return false end
  if NS.IsStoodDown and NS.IsStoodDown() then return false end
  return S:Get(SEEN_PATH) == false
end

function NS.ToastPresetPickerHolding()
  local f = Picker.frame
  return holdTarget ~= nil or (f ~= nil and f:IsShown() == true)
end

function NS.MaybeShowToastPresetPicker()
  if not NS.ToastPresetPickerDue() then return nil end
  if NS.Compat.InCombatLockdown() then
    if holdTarget then return nil end
    holdTarget = NS.NewBusTarget and NS.NewBusTarget()
    if not holdTarget then return nil end
    NS.SafeRegisterEvent(holdTarget, "PLAYER_REGEN_ENABLED", function()
      dropHold()
      NS.MaybeShowToastPresetPicker()
    end, NS.RejectedEvents)
    return nil
  end
  return show(true)
end

function NS.ShowToastPresetPicker()
  if NS.Compat.InCombatLockdown() then
    NS.Print(L["The toast preset picker cannot open in combat."])
    return nil
  end
  return show(false)
end

function NS.ToastPresetPickerAdopt()
  local f = Picker.frame
  if not (f and f:IsShown()) then return end
  state.snap, state.picked = nil, false
  state.sel = NS.ToastPresets.Match()
  refresh()
end

function NS.HideToastPresetPicker(replaced)
  dropHold()
  local f = Picker.frame
  if not (f and f:IsShown()) then return end
  if replaced then state.snap = nil else restorePreview() end
  putBackFound()
  hideQuietly()
end
