-- tests/test_compat_farm.lua — core/CompatFarm.lua's farm-session reads (#39, farm spec
-- docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §11.6): LootSourceGUIDs (every GUID of
-- a slot, the tail wiped, the absent API), IsPlayerAFK (a secret or non-boolean answers nil),
-- QuestTitle, HookLogoutFamily's count, and CoinMarkup (F7: the coin icons, the zeros form and the
-- retired compact one (#46 F64), the sign, the icon height). Each case plants the client globals it needs on the mock
-- and puts them back; a secret is the kit's secret double (T.secret) with issecretvalue planted.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

local NIL = {}
local function with(t, fields, fn)
  local saved = {}
  for k, v in pairs(fields) do
    saved[k] = { v = rawget(t, k) }
    if v == NIL then rawset(t, k, nil) else rawset(t, k, v) end
  end
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do rawset(t, k, s.v) end
  if not ok then error(err, 0) end
end

local C = function() return NS.Compat end
local SECRETS = { issecretvalue = function(v) return T.isSecret(v) end }

test("CompatFarm LootSourceGUIDs: every pair's GUID in order, the tail wiped, 0 without the API", function()
  local out = {}
  with(M, { GetLootSourceInfo = function(slot)
    if slot == 1 then return "Creature-0-1-2-3-11-A", 2, "Creature-0-1-2-3-12-B", 1, "Creature-0-1-2-3-13-C", 3 end
    return "GameObject-0-1-2-3-99-D", 1
  end }, function()
    -- red under: one GUID per slot (Compat.LootSourceGUID's shape), so an AoE slot counts one corpse
    assertEqual(C().LootSourceGUIDs(1, out), 3)
    assertEqual(table.concat(out, ","), "Creature-0-1-2-3-11-A,Creature-0-1-2-3-12-B,Creature-0-1-2-3-13-C")
    assertEqual(C().LootSourceGUIDs(2, out), 1)
    assertEqual(#out, 1, "the previous call's tail is wiped")
    assertEqual(out[1], "GameObject-0-1-2-3-99-D")
  end)
  with(M, { GetLootSourceInfo = function() return nil end }, function()
    assertEqual(C().LootSourceGUIDs(1, out), 0, "a slot with no source")
    assertEqual(next(out), nil)
  end)
  out[1] = "stale"
  with(M, { GetLootSourceInfo = NIL }, function()
    assertEqual(C().LootSourceGUIDs(1, out), 0, "absent API")
    assertEqual(next(out), nil, "absent API still wipes the tail")
  end)
end)

test("CompatFarm IsPlayerAFK: a boolean, nil for a secret, a non-boolean or no API", function()
  with(M, { UnitIsAFK = function(unit) return unit == "player" end }, function()
    assertEqual(C().IsPlayerAFK(), true)
  end)
  with(M, { UnitIsAFK = function() return false end }, function() assertEqual(C().IsPlayerAFK(), false) end)
  with(M, { UnitIsAFK = function() return 1 end }, function() assertEqual(C().IsPlayerAFK(), nil, "not a boolean") end)
  with(M, SECRETS, function()
    with(M, { UnitIsAFK = function() return T.secret(true) end }, function()
      assertEqual(C().IsPlayerAFK(), nil, "a secret changes nothing")
    end)
  end)
  with(M, { UnitIsAFK = NIL }, function() assertEqual(C().IsPlayerAFK(), nil, "absent API") end)
end)

test("CompatFarm IsResting: a boolean; false for a secret, an error or no API (LH#61)", function()
  with(M, { IsResting = function() return true end }, function() assertEqual(C().IsResting(), true) end)
  with(M, { IsResting = function() return false end }, function() assertEqual(C().IsResting(), false) end)
  with(M, { IsResting = function() return nil end }, function() assertEqual(C().IsResting(), false) end)
  with(M, { IsResting = function() error("no") end }, function() assertEqual(C().IsResting(), false, "it raised") end)
  with(M, SECRETS, function()
    with(M, { IsResting = function() return T.secret(true) end }, function()
      assertEqual(C().IsResting(), false, "a secret")
    end)
  end)
  with(M, { IsResting = NIL }, function() assertEqual(C().IsResting(), false, "absent API") end)
end)

test("CompatFarm QuestTitle: a plain non-empty title, else nil", function()
  local titles = { [101] = "The Ore Thief", [102] = "", [103] = 7 }
  with(M, { C_QuestLog = { GetTitleForQuestID = function(id) return titles[id] end } }, function()
    assertEqual(C().QuestTitle(101), "The Ore Thief")
    assertEqual(C().QuestTitle(102), nil, "empty")
    assertEqual(C().QuestTitle(103), nil, "not a string")
    assertEqual(C().QuestTitle(104), nil, "unknown")
    assertEqual(C().QuestTitle(nil), nil, "no id")
    titles[105] = T.secret("Hidden")
    with(M, SECRETS, function() assertEqual(C().QuestTitle(105), nil, "a secret") end)
  end)
  with(M, { C_QuestLog = NIL }, function() assertEqual(C().QuestTitle(101), nil, "absent API") end)
end)

test("CompatFarm CurrentInstance: id, name and kind inside an instance; nil outside, absent or secret (D37)", function()
  -- red under: an instance read that answers "none" as an instance, raises on a client without
  -- GetInstanceInfo, or hands a secret on to the popup.
  local inside, kind, name, id = true, "party", "The Rookery", 2648
  local planted = {
    IsInInstance = function() return inside, kind end,
    GetInstanceInfo = function() return name, kind, 1, "Normal", 5, 0, false, id end,
  }
  with(M, planted, function()
    local a, b, c = C().CurrentInstance()
    assertEqual(tostring(a) .. "|" .. tostring(b) .. "|" .. tostring(c), "2648|The Rookery|party")
    for _, k in ipairs({ "raid", "scenario", "pvp", "arena" }) do
      kind = k
      assertEqual(select(3, C().CurrentInstance()), k, k .. " is an instance kind")
    end
    kind = "none"
    assertEqual(C().CurrentInstance(), nil, "kind none is not an instance")
    kind, inside = "party", false
    assertEqual(C().CurrentInstance(), nil, "outside an instance")
    inside, name = true, ""
    local a2, b2 = C().CurrentInstance()
    assertEqual(a2, 2648, "an empty name keeps the id")
    assertEqual(b2, nil, "and answers no name")
    name, id = "The Rookery", "2648"
    assertEqual(C().CurrentInstance(), nil, "a non-number id")
    id = T.secret(2648)
    with(M, SECRETS, function() assertEqual(C().CurrentInstance(), nil, "a secret id") end)
    id, name = 2648, T.secret("The Rookery")
    with(M, SECRETS, function()
      local a3, b3 = C().CurrentInstance()
      assertEqual(a3, 2648, "a secret name keeps the id")
      assertEqual(b3, nil, "and is never handed on")
    end)
  end)
  with(M, { IsInInstance = function() return true, "party" end, GetInstanceInfo = NIL }, function()
    assertEqual(C().CurrentInstance(), nil, "absent GetInstanceInfo")
  end)
  with(M, { IsInInstance = NIL }, function() assertEqual(C().CurrentInstance(), nil, "absent IsInInstance") end)
end)

test("CompatFarm HookLogoutFamily: intent on Logout/Quit/ForceQuit, cancel on CancelLogout/ReloadUI/C_UI.Reload", function()
  -- Compat.HookSecure resolves its target BY NAME through the real _G (tests/test_compat.lua's
  -- HookSecure case), so the six names go on _G; hooksecurefunc and C_UI are read bare (the mock).
  local hooked = {}
  local function hook(a, b, fn)
    if type(a) == "table" then hooked[#hooked + 1] = "C_UI." .. b .. "=" .. tostring(fn)
    else hooked[#hooked + 1] = a .. "=" .. tostring(b) end
  end
  local function f() end
  local names = { Logout = f, Quit = f, ForceQuit = f, CancelLogout = f, ReloadUI = f }
  local intent, cancel = function() end, function() end
  local function run(globals, ui, expect, why)
    with(_G, globals, function()
      with(M, { hooksecurefunc = hook, C_UI = ui }, function()
        assertEqual(C().HookLogoutFamily(intent, cancel), expect, why)
      end)
    end)
  end
  run(names, { Reload = f }, 6, "all six installed")
  local want = { "Logout=" .. tostring(intent), "Quit=" .. tostring(intent), "ForceQuit=" .. tostring(intent),
                 "CancelLogout=" .. tostring(cancel), "ReloadUI=" .. tostring(cancel), "C_UI.Reload=" .. tostring(cancel) }
  assertEqual(table.concat(hooked, ","), table.concat(want, ","), "each to its own callback")
  run(names, NIL, 5, "an absent C_UI installs five")
  names.Quit = NIL
  run(names, { Reload = f }, 5, "a missing global is skipped, presence-gated")
  assertTrue(#hooked == 16, "one hook per installed member, nothing twice")
end)

-- ── CoinMarkup (F7) ──────────────────────────────────────────────────────────────────────────

local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"

test("CompatFarm CoinMarkup: the client's coin icons, the non-zero parts, two-digit silver and copper after gold", function()
  local cm = C().CoinMarkup
  assertEqual(cm(7634500), "763" .. GOLD .. " 45" .. SILVER, "the icons replace the g s c letters")
  assertEqual(cm(31207), "3" .. GOLD .. " 12" .. SILVER .. " 07" .. COPPER)
  assertEqual(cm(5500), "55" .. SILVER, "a leading part keeps no leading zero")
  assertEqual(cm(507), "5" .. SILVER .. " 07" .. COPPER)
  assertEqual(cm(0), "0" .. COPPER, "none is 0 copper")
  assertEqual(cm(12345678), "1,234" .. GOLD .. " 56" .. SILVER .. " 78" .. COPPER, "gold groups its thousands")
  assertEqual(cm(-1420000), "-142" .. GOLD, "a negative amount is signed")
  assertEqual(cm(nil), "0" .. COPPER, "a non-number is 0")
  assertEqual(cm("12"), "0" .. COPPER)
  assertEqual(T.coinLetters(cm(6110500)), "611g 05s", "the suite's reader turns the icons back into letters")
end)

test("CompatFarm CoinMarkup: zeros shows every part below the largest; the retired compact form is gone", function()
  local cm = C().CoinMarkup
  assertEqual(T.coinLetters(cm(140000, { zeros = true })), "14g 00s 00c")
  assertEqual(T.coinLetters(cm(500, { zeros = true })), "5s 00c")
  assertEqual(T.coinLetters(cm(7, { zeros = true })), "7c")
  assertEqual(T.coinLetters(cm(0, { zeros = true })), "0c")
  -- #46 F64: every gold amount reads in g/s/c, so the whole-gold `compact` option was removed; a
  -- caller still passing it gets the full form.
  for _, v in ipairs({ 14669999, -14669999, 9922, 0 }) do
    assertEqual(cm(v, { compact = true }), cm(v), "no compact form: " .. v)
  end
  assertEqual(T.coinLetters(cm(14669999, { compact = true })), "1,466g 99s 99c")
end)

test("CompatFarm CoinIcon: one coin alone, the icon CoinMarkup draws (LH-02)", function()
  local icon, cm = C().CoinIcon, C().CoinMarkup
  assertEqual("5" .. icon("g"), cm(50000)); assertEqual("5" .. icon("s"), cm(500)); assertEqual("5" .. icon("c"), cm(5))
  assertEqual("1" .. icon("g", 12), cm(10000, { height = 12 }), "the height sizes it")
end)

test("CompatFarm FactionIcon: each faction's badge, and an empty square of the same size for anything else", function()
  local icon = C().FactionIcon
  assertEqual(icon("Alliance"), "|TInterface\\PVPFrame\\PVP-Currency-Alliance:14:14|t")
  assertEqual(icon("Horde"), "|TInterface\\PVPFrame\\PVP-Currency-Horde:14:14|t")
  for _, faction in ipairs({ "Neutral", "", "Pandaren" }) do
    assertEqual(icon(faction), "|TInterface\\Common\\spacer:14:14|t", faction)
  end
  assertEqual(icon(nil), icon("Neutral"))
end)

test("CompatFarm CoinMarkup: height sizes the icons; a secret is 0 and never compared", function()
  local cm = C().CoinMarkup
  assertEqual(cm(10000, { height = 12 }), "1|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t")
  with(M, SECRETS, function()
    assertEqual(cm(T.secret(5)), "0" .. COPPER)
  end)
end)

-- ── the Kills tab's reads (LH-FK) ────────────────────────────────────────────────────────────

test("CompatFarm LootSourceGUIDs (LH-FK): each GUID's quantity beside it, nil for a secret one", function()
  -- red under: the quantities dropped, so an AoE slot's loot could not be split between its corpses
  local out, qty = {}, {}
  with(M, SECRETS, function()
    with(M, { GetLootSourceInfo = function() return "Creature-0-1-2-3-11-A", 2, "Creature-0-1-2-3-12-B", T.secret(1) end },
      function()
        assertEqual(C().LootSourceGUIDs(1, out, qty), 2)
        assertEqual(qty[1], 2, "corpse A put two in the slot")
        assertEqual(qty[2], nil, "a secret quantity is not answered")
      end)
  end)
end)

test("CompatFarm LootSlotInfo (LH-FK): the slot's kind and an item's id; nil without the API or for a secret", function()
  with(M, { GetLootSlotType = function(slot) return ({ 1, 2, 3, 0 })[slot] end,
    GetLootSlotLink = function(slot) if slot == 1 then return "|cff1eff00|Hitem:212001::::|h[Bracers]|h|r" end end },
    function()
      local kind, id = C().LootSlotInfo(1)
      assertEqual(kind, "item")
      assertEqual(id, 212001)
      assertEqual(C().LootSlotInfo(2), "money")
      assertEqual(C().LootSlotInfo(3), "currency")
      assertEqual(C().LootSlotInfo(4), nil, "an empty slot")
    end)
  with(M, { GetLootSlotType = NIL }, function() assertEqual(C().LootSlotInfo(1), nil, "absent API") end)
  with(M, SECRETS, function()
    with(M, { GetLootSlotType = function() return T.secret(1) end }, function()
      assertEqual(C().LootSlotInfo(1), nil, "a secret kind")
    end)
  end)
end)

test("CompatFarm UnitGUIDName (LH-FK): both as plain strings, else nil; a secret never answered", function()
  with(M, { UnitGUID = function() return "Creature-0-1-2-3-4567-ABC" end, UnitName = function() return "Kobold Miner" end },
    function()
      local guid, name = C().UnitGUIDName("target")
      assertEqual(guid, "Creature-0-1-2-3-4567-ABC")
      assertEqual(name, "Kobold Miner")
    end)
  with(M, { UnitGUID = function() return nil end }, function() assertEqual(C().UnitGUIDName("target"), nil, "no target") end)
  with(M, SECRETS, function()
    with(M, { UnitGUID = function() return T.secret("Creature-0-1-2-3-4567-ABC") end,
      UnitName = function() return "Kobold Miner" end }, function()
      assertEqual(C().UnitGUIDName("target"), nil, "a secret GUID")
    end)
    with(M, { UnitGUID = function() return "Creature-0-1-2-3-4567-ABC" end,
      UnitName = function() return T.secret("Kobold Miner") end }, function()
      assertEqual(C().UnitGUIDName("target"), nil, "a secret name")
    end)
  end)
end)

test("CompatFarm XPGainFormats (LH-FK): the client's own formats that it has, none hard-coded", function()
  with(M, { COMBATLOG_XPGAIN_FIRSTPERSON = "%s stirbt, Ihr bekommt %d Erfahrung.",
    COMBATLOG_XPGAIN_FIRSTPERSON_GROUP = NIL, COMBATLOG_XPGAIN_EXHAUSTION1 = NIL }, function()
    assertEqual(table.concat(C().XPGainFormats(), "|"), "%s stirbt, Ihr bekommt %d Erfahrung.")
  end)
end)
