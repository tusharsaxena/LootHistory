-- tests/test_refuse_combat.lua — a settings-page confirmation is refused in combat (options-ui-§2).
--
-- A StaticPopup a settings-page control opens sits at DIALOG, above the page's combat cover, so it can
-- be accepted after a pull starts and the library's write seam never sees that accept. From LibKa0s
-- v1.130.0 (Options 41) the host asks the library's own refusal, `O.RefuseInCombat(kind, subject)`, on
-- the press before StaticPopup_Show and again at the top of OnAccept, and a refused act writes
-- nothing; the library prints its gray notice at most once a combat (anti-pattern #132 otherwise).
-- Each case below pins both halves under the lock, and the unlocked press or accept unchanged, with a
-- spy on the act so a refusal that still ran it goes red. A slash verb raising the same popup keeps
-- its own rule (the Purge and preset accepts, data.panel), and the two confirms of a row's change (the
-- retention prune and the farm keep trim) take their No path when refused, so nothing is deleted.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse =
  T.test, T.assertEqual, T.assertTrue, T.assertFalse

local S = dofile("tests/panel_support.lua")
local AceGUI = S.AceGUI

local O = NS.Options
local NOTICE = M.LibStub("LibKa0s-Options-1.0").STRINGS.COMBAT_LOCKED_NOTICE

--- Run `fn` under the combat lock (or out of it when `locked` is false), with StaticPopup_Show and
--- NS.Print recorded. A combat edge first re-arms the library's once-a-combat notice, as a real pull
--- does. Answers the popups shown and the number of notices printed.
local function under(locked, fn)
  local shown, notices = {}, 0
  local realShow, realCombat, realPrint = M.StaticPopup_Show, M.InCombatLockdown, NS.Print
  M.StaticPopup_Show = function(which, _, _, data) shown[#shown + 1] = { which = which, data = data } end
  NS.Print = function(line, ...)
    if line == NOTICE then notices = notices + 1 return end
    return realPrint(line, ...)
  end
  O.__combatHook(false)
  M.InCombatLockdown = function() return locked end
  local ok, err = pcall(fn)
  M.StaticPopup_Show, M.InCombatLockdown, NS.Print = realShow, realCombat, realPrint
  O.__combatHook(false)
  if not ok then error(err, 0) end
  return shown, notices
end

--- Replace `tbl[key]` with a counting spy for the length of `fn`; answers the calls' argument lists.
local function spying(tbl, key, fn)
  local calls, real = {}, tbl[key]
  tbl[key] = function(...) calls[#calls + 1] = { ... } end
  local ok, err = pcall(fn)
  tbl[key] = real
  if not ok then error(err, 0) end
  return calls
end

local function accept(which, data) return M.StaticPopupDialogs[which].OnAccept(nil, data) end

--- The newest live AceGUI button labeled `text`.
local function button(text)
  for i = #AceGUI.__created, 1, -1 do
    local w = AceGUI.__created[i]
    if w.type == "Button" and not w.__released and w.text == text then return w end
  end
end

test("refuse in combat: the instance carries the library's own refusal (Options 41)", function()
  assertEqual(type(O.RefuseInCombat), "function", "Options 41's RefuseInCombat is on the instance")
  assertTrue(O.RefuseInCombat == O.__combatRefused, "an alias of the library's own refusal")
end)

test("refuse in combat: Purge history... refuses its press and its panel accept; /lh purge keeps its rule", function()
  local ctx = NS.Panel.general
  S.clickTab(M.__subcategories["General"], ctx, S.tabAt("History"))
  local purge = button("Purge history\226\128\166")
  assertTrue(purge ~= nil, "the Purge history... button is drawn")
  local purged = spying(NS.Database, "Purge", function()
    local shown, notices = under(true, function()
      purge:__fire("OnClick")
      accept("KA0S_LOOTHISTORY_PURGE", { panel = true })
    end)
    assertEqual(#shown, 0, "no confirm is raised in combat")
    assertEqual(notices, 1, "the library's notice, once for the press and the accept together")
  end)
  assertEqual(#purged, 0, "nothing purged in combat")
  local shown
  purged = spying(NS.Database, "Purge", function()
    shown = under(false, function() purge:__fire("OnClick") end)
    under(true, function() accept("KA0S_LOOTHISTORY_PURGE") end)   -- the slash verb's popup: no data
  end)
  assertEqual(shown[1] and shown[1].which, "KA0S_LOOTHISTORY_PURGE", "out of combat the press asks")
  assertTrue(shown[1].data and shown[1].data.panel == true, "and tells the accept the page raised it")
  assertEqual(#purged, 1, "/lh purge's accept keeps its own rule")
  S.homeTab(ctx)
end)

test("refuse in combat: Clear all... refuses its press, and each list's accept clears nothing", function()
  local ctx = NS.Panel.general
  S.clickTab(M.__subcategories["General"], ctx, S.tabAt("Filters"))
  local clear = button("Clear all\226\128\166")
  assertTrue(clear ~= nil, "the Clear all... button is drawn")
  local cleared = spying(NS.Filters, "ClearList", function()
    local shown = under(true, function()
      clear:__fire("OnClick")
      accept("KA0S_LOOTHISTORY_CLEAR_BLACKLIST")
      accept("KA0S_LOOTHISTORY_CLEAR_WHITELIST")
      accept("KA0S_LOOTHISTORY_CLEAR_CURRENCY")
    end)
    assertEqual(#shown, 0, "no confirm is raised in combat")
  end)
  assertEqual(#cleared, 0, "no list cleared in combat")
  cleared = spying(NS.Filters, "ClearList", function()
    under(false, function() accept("KA0S_LOOTHISTORY_CLEAR_WHITELIST") end)
  end)
  assertEqual(#cleared, 1, "out of combat the accept clears")
  S.homeTab(ctx)
end)

test("refuse in combat: Reset all settings' accept is refused; out of combat it resets", function()
  local calls = spying(NS.Slash, "CliResetAll", function()
    under(true, function() accept("KA0S_LOOTHISTORY_RESETALL") end)
  end)
  assertEqual(#calls, 0, "no reset in combat")
  calls = spying(NS.Slash, "CliResetAll", function()
    under(false, function() accept("KA0S_LOOTHISTORY_RESETALL") end)
  end)
  assertEqual(#calls, 1, "the reset out of combat")
end)

test("refuse in combat: Reset feed..., a type's layout reset and Reset tooltip layout refuse press and accept", function()
  local TP, TLP, TT = NS.ToastsPage, NS.ToastLayoutPage, NS.TooltipPage
  local kind = NS.Constants.GainKind.ITEM
  local feeds, kinds, tips
  local shown = under(true, function()
    feeds = spying(TP, "ResetFeed", function()
      TP.ConfirmReset("main"); accept("KA0S_LOOTHISTORY_RESET_FEED", { fid = "main" })
    end)
    kinds = spying(TLP, "ResetKind", function()
      TLP.ConfirmResetKind("main", kind); accept("KA0S_LOOTHISTORY_RESET_TOAST_LAYOUT", { fid = "main", kind = kind })
    end)
    tips = spying(TT, "ResetLayout", function()
      TT.ConfirmReset(); accept("KA0S_LOOTHISTORY_RESET_TIP_LAYOUT")
    end)
  end)
  assertEqual(#shown, 0, "no confirm is raised in combat")
  assertEqual(#feeds + #kinds + #tips, 0, "nothing reset in combat")
  shown = under(false, function()
    feeds = spying(TP, "ResetFeed", function() accept("KA0S_LOOTHISTORY_RESET_FEED", { fid = "main" }) end)
    TP.ConfirmReset("main"); TLP.ConfirmResetKind("main", kind); TT.ConfirmReset()
  end)
  assertEqual(#feeds, 1, "the feed reset out of combat")
  assertEqual(#shown, 3, "each press asks out of combat")
  assertEqual(shown[1].which .. "|" .. shown[2].which .. "|" .. shown[3].which,
    "KA0S_LOOTHISTORY_RESET_FEED|KA0S_LOOTHISTORY_RESET_TOAST_LAYOUT|KA0S_LOOTHISTORY_RESET_TIP_LAYOUT")
end)

test("refuse in combat: the retention prune and the farm trim accepts take their No path", function()
  local prunes = spying(NS.Schema, "ConfirmRetention", function()
    under(true, function() accept("KA0S_LOOTHISTORY_PRUNE", { days = 30 }) end)
    under(false, function() accept("KA0S_LOOTHISTORY_PRUNE", { days = 30 }) end)
  end)
  assertEqual(#prunes, 2)
  assertEqual(tostring(prunes[1][3]), "false", "refused: the previous retention back, nothing deleted")
  assertEqual(tostring(prunes[2][3]), "true", "out of combat the prune runs")
  local trims = spying(NS.SchemaFarm, "ConfirmKeep", function()
    under(true, function() accept("KA0S_LOOTHISTORY_FARM_TRIM", { keep = 4 }) end)
    under(false, function() accept("KA0S_LOOTHISTORY_FARM_TRIM", { keep = 4 }) end)
  end)
  assertEqual(#trims, 2)
  assertEqual(tostring(trims[1][2]), "false", "refused: the last confirmed cap back, no session deleted")
  assertEqual(tostring(trims[2][2]), "true", "out of combat the trim runs")
end)

test("refuse in combat: the preset confirm's accept refuses when the Presets tab raised it, not the slash verb", function()
  local TPr = NS.ToastPresets
  local applied = spying(TPr, "ApplyAndSay", function()
    under(true, function()
      accept(TPr.POPUP, { name = "expert", panel = true })
      accept(TPr.POPUP, { name = "expert" })   -- `/lh toast preset expert` or the preset window
    end)
  end)
  assertEqual(#applied, 1, "only the slash verb's accept applies in combat")
  assertFalse(applied[1][1] == nil, "it applied the named preset")
end)
