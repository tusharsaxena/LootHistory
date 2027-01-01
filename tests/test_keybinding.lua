local T = _G.LH_TEST
local NS, M, Loader = T.NS, T.mocks, T.Loader
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

-- ── The Show window key binding (launcher-§6, anti-pattern #96, LibKa0s#58) ────────────────────
--
-- A root Bindings.xml declares ONE binding, `CLICK LootHistoryToggleWindow:LeftButton`, in the
-- addon's own category `BINDING_HEADER_LOOTHISTORY` (standard v2.88.0), and the
-- client fires it by clicking the button of that global name. So the contract is two halves that
-- must agree by NAME: the XML, which the client reads on its own (it is never a TOC line), and the
-- plain button core/LauncherSetup.lua creates at load. The button's click is the launcher's own
-- toggleWindow handler -- the `/lh toggle` verb -- asked first for a refusal by hold, because a key
-- cannot be grayed the way the menu entry is (tests/test_disabled.lua step 8 owns those cases).

local BUTTON  = "LootHistoryToggleWindow"
local BINDING = "CLICK " .. BUTTON .. ":LeftButton"
-- The farm pair (#39, farm spec §8): after Show window, in the same category.
local FARM_TOGGLE = "LootHistoryToggleFarm"
local FARM_SF     = "LootHistoryFarmStartFinish"
local FARM_TOGGLE_BINDING = "CLICK " .. FARM_TOGGLE .. ":LeftButton"
local FARM_SF_BINDING     = "CLICK " .. FARM_SF .. ":LeftButton"
-- Open in Loot History (#34, D28): fourth, in the same category, with the default key Ctrl-Alt-L
-- (the owner-ratified launcher-§6 deviation, docs/ARCHITECTURE.md -> Documented deviations), written
-- in the client's modifier order, ALT-CTRL-L: the client matches a key press by the chord string it
-- builds in that order, so the CTRL-ALT-L this shipped with never fired (SF 2026-12-10).
local OPEN_ITEM_DEFAULT = "ALT-CTRL-L"
local OPEN_ITEM = "LootHistoryOpenItem"
local OPEN_ITEM_BINDING = "CLICK " .. OPEN_ITEM .. ":LeftButton"
-- The Gold tab (#60): fifth, in the same category, no default key.
local GOLD = "LootHistoryToggleGold"
local GOLD_BINDING = "CLICK " .. GOLD .. ":LeftButton"

local function readBindings()
  local f = io.open("Bindings.xml", "rb")
  assertTrue(f ~= nil, "Bindings.xml is missing from the addon root")
  local text = f:read("*a")
  f:close()
  return text
end

test("keybinding: Bindings.xml has the launcher-§6 shape: Show window, the two farm bindings, Open in "
  .. "Loot History, Toggle gold, in category BINDING_HEADER_LOOTHISTORY, no header, one ratified default, labeled", function()
  -- The kit's shared check (Kit.assertBindingsXml, kit revision 42): every <Binding> carries
  -- category="BINDING_HEADER_LOOTHISTORY" (its own section in Options -> Keybindings, titled with
  -- the brand) and no header= (a header inside a category draws as a blank spacer row); no default
  -- key; the names equal NS.BINDINGS' commands in order; each has a BINDING_NAME_ label; and the
  -- category global is the brand.
  -- red under: the shared ADDONS category or a header= coming back, a renamed button (the binding
  -- then clicks nothing and every player's saved key is lost), a `default` key, or NS.BINDINGS and
  -- the file disagreeing.
  -- The one ratified default (launcher-§6 deviation row): Open in Loot History, and only it, carries
  -- default="ALT-CTRL-L". The kit's check fails any default, so it reads a copy with that single
  -- attribute taken out; every other binding still goes through it untouched.
  -- red under: the default gone or changed, a default on any other binding, or a second default.
  local text0 = readBindings()
  local n = 0
  for tag in text0:gmatch("<Binding%s[^>]*>") do
    local d = tag:match('default="([^"]*)"')
    if d then
      n = n + 1
      assertTrue(tag:find(OPEN_ITEM_BINDING, 1, true) ~= nil, "only Open in Loot History has a default")
      assertEqual(d, OPEN_ITEM_DEFAULT, "its default is ALT-CTRL-L")
      -- red under: a default whose modifiers are out of the client's order (the shipped CTRL-ALT-L):
      -- the client stores it, GetBindingKey answers it and the hint names it, but no press matches it.
      assertEqual(NS.Compat.CanonicalChord(d), d, "the default is in the client's modifier order")
    end
  end
  assertEqual(n, 1, "exactly one ratified default")
  local stripped = text0:gsub('%s+default="' .. OPEN_ITEM_DEFAULT:gsub("%-", "%%-") .. '"', "", 1)
  local path = os.tmpname()
  local out = assert(io.open(path, "wb")); out:write(stripped); out:close()
  local ok, list = pcall(T.assertBindingsXml, path, {
    category = "BINDING_HEADER_LOOTHISTORY",
    commands = NS.BINDINGS,
    brand    = NS.BRAND,
    labels   = { [BINDING] = "Toggle history browser", [FARM_TOGGLE_BINDING] = "Toggle farm session",
                 [FARM_SF_BINDING] = "Start or finish farm session",
                 [OPEN_ITEM_BINDING] = "Open in Loot History", [GOLD_BINDING] = "Toggle gold" },
  })
  os.remove(path)
  if not ok then error(list, 0) end
  assertEqual(#list, 5, "exactly five <Binding>s")
  assertEqual(list[1].name, BINDING, "the binding's name never changes: saved keys survive")
  assertEqual(list[2].name, FARM_TOGGLE_BINDING, "the farm toggle second")
  assertEqual(list[3].name, FARM_SF_BINDING, "Start or finish third")
  assertEqual(list[4].name, OPEN_ITEM_BINDING, "Open in Loot History fourth")
  assertEqual(list[5].name, GOLD_BINDING, "Toggle gold fifth")
  -- No Lua in the element: the click IS the action, and a body would be a second handler.
  local text = readBindings()
  for tag in text:gmatch("<Binding%s[^>]*>") do
    assertTrue(tag:match("/>$") ~= nil, "self-closing: the binding carries no Lua")
  end
end)

test("keybinding: NS.BINDINGS is one table, Bindings.xml order, Show window first, each with a tooltip",
  function()
    -- launcher-§6's one bindings table, read by the Keybindings tab (options-ui-§20) and this suite.
    -- red under: a second list somewhere else, the Show window binding not first, or a row with no
    -- tooltip (the tab's label would hover blank).
    assertEqual(type(NS.BINDINGS), "table", "NS.BINDINGS is declared")
    assertEqual(#NS.BINDINGS, 5, "five bindings")
    assertEqual(NS.BINDINGS[1].command, BINDING, "Show window first")
    assertEqual(NS.BINDINGS[1].tooltip, NS.L["Shows or hides the history browser."], "its tooltip")
    assertEqual(NS.BINDINGS[1].tooltip, "Shows or hides the history browser.", "the English")
    assertEqual(NS.BINDINGS[2].command, FARM_TOGGLE_BINDING, "the farm toggle second")
    assertEqual(NS.BINDINGS[2].tooltip, "Shows or hides the farm session panel.", "its tooltip")
    assertEqual(NS.BINDINGS[3].command, FARM_SF_BINDING, "Start or finish third")
    assertEqual(NS.BINDINGS[3].tooltip,
      "Starts a farm session, or finishes the running one and shows its summary.", "its tooltip")
    assertEqual(NS.BINDINGS[4].command, OPEN_ITEM_BINDING, "Open in Loot History fourth")
    assertEqual(NS.BINDINGS[4].tooltip,
      "Opens the Holdings page on the item in the tooltip you are looking at.", "its tooltip")
    assertEqual(NS.BINDINGS[5].command, GOLD_BINDING, "Toggle gold fifth")
    assertEqual(NS.BINDINGS[5].tooltip, "Shows or hides the Gold tab.", "its tooltip")
  end)

test("keybinding: Bindings.xml is not listed in LootHistory.toc", function()
  -- The client reads a root Bindings.xml by itself; listing it in the TOC loads it a second time as
  -- a UI file, which the client rejects with an error at login (toc-file rule).
  local toc = Loader.readFile("LootHistory.toc")
  assertTrue(toc:find("Bindings", 1, true) == nil, "LootHistory.toc must not name Bindings.xml")
end)

test("keybinding: the button exists, is named, is not secure, registers AnyDown", function()
  -- red under: a missing button (the key does nothing), a secure template (the press would be
  -- blocked in combat for a window that is not secure), or no click registration (a binding's
  -- CLICK only reaches a button registered for that click).
  local b = M.__namedFrames[BUTTON]
  assertTrue(b ~= nil, "no frame named " .. BUTTON)
  assertEqual(b.__frameType, "Button", "a plain Button")
  assertEqual(b.__name, BUTTON, "the global name the binding clicks")
  assertEqual(b.__parent, M.UIParent, "parented to UIParent")
  assertTrue(b.__template == nil, "no template, so nothing secure: "
    .. tostring(b.__template))
  assertEqual(b:IsShown(), false, "hidden: it is a click target, never drawn")
  assertTrue(b.__clicks ~= nil, "RegisterForClicks was never called")
  assertEqual(table.concat(b.__clicks, ","), "AnyDown", "registered for AnyDown")
  assertEqual(type(b:GetScript("OnClick")), "function", "it has a click handler")
end)

test("keybinding: labels: BINDING_HEADER_LOOTHISTORY == NS.BRAND and the BINDING_NAME global is set",
  function()
    -- Options -> Keybindings titles the section with the category global and the row with the
    -- BINDING_NAME_ one; unset, it prints the raw token. The row says what it toggles and no brand:
    -- the section title already carries it (launcher-§6).
    assertEqual(_G.BINDING_HEADER_LOOTHISTORY, NS.BRAND, "the header label is the brand name")
    assertEqual(rawget(_G, "BINDING_NAME_" .. BINDING), NS.L["Toggle history browser"],
      "the binding's row label")
    assertEqual(rawget(_G, "BINDING_NAME_" .. BINDING), "Toggle history browser", "the English")
  end)

test("keybinding: one press toggles once (open then close) through the toggle verb", function()
  -- The handler is the launcher's toggleWindow and `/lh toggle`: B:Toggle, once per press.
  -- red under: a press that calls nothing, a press that calls Toggle twice (a click registered for
  -- both down and up), or a handler that skips the verb and calls B:Show directly.
  local b = M.__namedFrames[BUTTON]
  local B = NS.Browser
  local realToggle, calls, shown = B.Toggle, 0, false
  B.Toggle = function() calls = calls + 1; shown = not shown end
  local ok, err = pcall(function()
    NS.Schema:Set("settings.enabled", true)
    b:GetScript("OnClick")(b, "LeftButton", true)
    assertEqual(calls, 1, "the first press toggles once")
    assertEqual(shown, true, "the first press opens")
    b:GetScript("OnClick")(b, "LeftButton", true)
    assertEqual(calls, 2, "the second press toggles once more")
    assertEqual(shown, false, "the second press closes")
  end)
  B.Toggle = realToggle
  if not ok then error(err, 0) end
end)

test("keybinding: the button exists on a degraded install (no Launcher library)", function()
  -- The degraded launcher seam returns early; the button is created ABOVE that exit, so a key the
  -- player bound still works on a library-less install.
  local degradedNS, _, mocks = dofile("tests/degraded_env.lua")()
  assertTrue(degradedNS.Launcher == nil, "this environment really has no launcher")
  local b = mocks.__namedFrames[BUTTON]
  assertTrue(b ~= nil, "no " .. BUTTON .. " on the degraded path")
  assertEqual(type(b:GetScript("OnClick")), "function", "and it has its click handler")
end)

-- ── The two farm bindings (#39, farm spec §8, D21) ──────────────────────────────────────────────
--
-- The same contract as Show window: a named, plain, hidden Button registered for AnyDown, created
-- above the launcher seam's degraded exit, asked for a refusal by hold first, and one press is ONE
-- call of the `/lh farm` verb in NS.COMMANDS (spied in place), never the model underneath it.

--- Run `fn(calls)` with the `/lh farm` verb's handler (or `verb`'s) replaced by a recorder of the word it
--- is handed.
local function withFarmVerb(fn, verb)
  verb = verb or "farm"
  local entry
  for _, c in ipairs(NS.COMMANDS) do if c[1] == verb then entry = c end end
  assertTrue(entry ~= nil, "a /lh " .. verb .. " verb exists")
  local real, calls = entry[3], {}
  entry[3] = function(rest) calls[#calls + 1] = rest end
  local ok, err = pcall(fn, calls)
  entry[3] = real
  if not ok then error(err, 0) end
end

test("keybinding: the two farm buttons exist, are named, are not secure, register AnyDown", function()
  -- red under: a missing or renamed button (the key clicks nothing), a secure template, or no click
  -- registration.
  for _, name in ipairs({ FARM_TOGGLE, FARM_SF }) do
    local b = M.__namedFrames[name]
    assertTrue(b ~= nil, "no frame named " .. name)
    assertEqual(b.__frameType, "Button", name .. ": a plain Button")
    assertEqual(b.__parent, M.UIParent, name .. ": parented to UIParent")
    assertTrue(b.__template == nil, name .. ": no template, so nothing secure")
    assertEqual(b:IsShown(), false, name .. ": hidden")
    assertEqual(table.concat(b.__clicks or {}, ","), "AnyDown", name .. ": registered for AnyDown")
  end
end)

test("keybinding: the farm labels are set and say what each binding does", function()
  assertEqual(rawget(_G, "BINDING_NAME_" .. FARM_TOGGLE_BINDING), "Toggle farm session")
  assertEqual(rawget(_G, "BINDING_NAME_" .. FARM_SF_BINDING), "Start or finish farm session")
end)

test("keybinding: one farm toggle press is one bare /lh farm; Start or finish picks the word", function()
  -- red under: a press that calls the panel or the model directly (it skips the verb's gate), a press
  -- that runs the verb twice, or Start or finish naming the wrong word for the session's state.
  NS.Schema:Set("settings.enabled", true)
  withFarmVerb(function(calls)
    local t = M.__namedFrames[FARM_TOGGLE]
    t:GetScript("OnClick")(t, "LeftButton", true)
    assertEqual(#calls, 1, "one press, one verb call")
    assertEqual(calls[1], "", "the bare verb toggles the panel")
    local sf = M.__namedFrames[FARM_SF]
    local realActive = NS.Farm.Active
    local open = false
    NS.Farm.Active = function() return open and {} or nil end
    local ok, err = pcall(function()
      sf:GetScript("OnClick")(sf, "LeftButton", true)
      open = true
      sf:GetScript("OnClick")(sf, "LeftButton", true)
    end)
    NS.Farm.Active = realActive
    if not ok then error(err, 0) end
    assertEqual(table.concat(calls, ","), ",start,finish", "no session: start; a session open: finish")
  end)
end)

test("keybinding: a farm press refuses with the RefusalLine while the addon cannot act", function()
  -- red under: a press that runs the verb during a refusal by hold, or one that says nothing.
  withFarmVerb(function(calls)
    local realRefusal, realPrint, printed = NS.RefusalLine, NS.Print, {}
    NS.RefusalLine = function() return "refused for the test." end
    NS.Print = function(line) printed[#printed + 1] = line end
    local ok, err = pcall(function()
      for _, name in ipairs({ FARM_TOGGLE, FARM_SF }) do
        local b = M.__namedFrames[name]
        b:GetScript("OnClick")(b, "LeftButton", true)
      end
    end)
    NS.RefusalLine, NS.Print = realRefusal, realPrint
    if not ok then error(err, 0) end
    assertEqual(#calls, 0, "no verb call while refused")
    assertEqual(table.concat(printed, "|"), "refused for the test.|refused for the test.", "one line per press")
  end)
end)

test("keybinding: a Toggle gold press is one bare /lh gold, or the refusal alone", function()
  -- red under: a missing or secure button, a press reaching B:ShowGold past the verb's gate, or a press
  -- that says nothing while the addon cannot act.
  NS.Schema:Set("settings.enabled", true)
  local b = M.__namedFrames[GOLD]
  assertTrue(b ~= nil, "no frame named " .. GOLD)
  assertTrue(b.__template == nil, "no template, so nothing secure")
  assertEqual(b:IsShown(), false, "hidden")
  assertEqual(table.concat(b.__clicks or {}, ","), "AnyDown")
  withFarmVerb(function(calls)
    b:GetScript("OnClick")(b, "LeftButton", true)
    assertEqual(#calls, 1); assertEqual(calls[1], "")
    local realRefusal, realPrint, printed = NS.RefusalLine, NS.Print, {}
    NS.RefusalLine = function() return "refused for the test." end
    NS.Print = function(line) printed[#printed + 1] = line end
    local ok, err = pcall(b:GetScript("OnClick"), b, "LeftButton", true)
    NS.RefusalLine, NS.Print = realRefusal, realPrint
    if not ok then error(err, 0) end
    assertEqual(#calls, 1, "no verb call while refused")
    assertEqual(table.concat(printed, "|"), "refused for the test.")
  end, "gold")
end)

test("keybinding: the farm and gold buttons exist on a degraded install (no Launcher library)", function()
  local _, _, mocks = dofile("tests/degraded_env.lua")()
  for _, name in ipairs({ FARM_TOGGLE, FARM_SF, GOLD }) do
    local b = mocks.__namedFrames[name]
    assertTrue(b ~= nil, "no " .. name .. " on the degraded path")
    assertEqual(type(b:GetScript("OnClick")), "function", name .. " has its click handler")
  end
end)

-- ── Open in Loot History (#34, D28; spec 2026-11-28-34b section 4) ───────────────────────────────
--
-- The same contract once more: a named, plain, hidden Button registered for AnyDown, above the
-- launcher seam's degraded exit, asked for a refusal by hold first. A press reads the shown
-- tooltip's item (LibKa0s-TooltipBlock-1.0's ShownItemID since TB-LH) and hands it to
-- B:ShowHolding, once.

--- Run `fn(calls, setItem)` with B:ShowHolding recording what it is handed and the TooltipBlock
--- major's ShownItemID answering what setItem(id) last set.
local function withShowHolding(fn)
  local B, TB = NS.Browser, M.LibStub("LibKa0s-TooltipBlock-1.0")
  local realShow, realShown, calls, item = B.ShowHolding, TB.ShownItemID, {}, nil
  B.ShowHolding = function(_, id) calls[#calls + 1] = id == nil and "none" or id end
  TB.ShownItemID = function() return item end
  local ok, err = pcall(fn, calls, function(id) item = id end)
  B.ShowHolding, TB.ShownItemID = realShow, realShown
  if not ok then error(err, 0) end
end

test("keybinding: the Open in Loot History button exists, is named, is not secure, registers AnyDown", function()
  -- red under: a missing or renamed button (the key clicks nothing), a secure template, or no click
  -- registration.
  local b = M.__namedFrames[OPEN_ITEM]
  assertTrue(b ~= nil, "no frame named " .. OPEN_ITEM)
  assertEqual(b.__frameType, "Button", "a plain Button")
  assertEqual(b.__parent, M.UIParent, "parented to UIParent")
  assertTrue(b.__template == nil, "no template, so nothing secure")
  assertEqual(b:IsShown(), false, "hidden")
  assertEqual(table.concat(b.__clicks or {}, ","), "AnyDown", "registered for AnyDown")
  assertEqual(rawget(_G, "BINDING_NAME_" .. OPEN_ITEM_BINDING), "Open in Loot History", "its row label")
end)

test("keybinding: an Open in Loot History press hands the shown tooltip's item to B:ShowHolding, once",
  function()
    -- red under: a press that skips the tooltip read, one that calls ShowHolding twice, or one that
    -- does nothing with no item tooltip up (D28: it then opens the Holdings tab as it was).
    NS.Schema:Set("settings.enabled", true)
    withShowHolding(function(calls, setItem)
      local b = M.__namedFrames[OPEN_ITEM]
      setItem(990101)
      b:GetScript("OnClick")(b, "LeftButton", true)
      setItem(nil)
      b:GetScript("OnClick")(b, "LeftButton", true)
      assertEqual(table.concat(calls, ","), "990101,none", "the item, then no item")
    end)
  end)

test("keybinding: an Open in Loot History press refuses with the RefusalLine while the addon cannot act",
  function()
    withShowHolding(function(calls)
      local realRefusal, realPrint, printed = NS.RefusalLine, NS.Print, {}
      NS.RefusalLine = function() return "refused for the test." end
      NS.Print = function(line) printed[#printed + 1] = line end
      local ok, err = pcall(function()
        local b = M.__namedFrames[OPEN_ITEM]
        b:GetScript("OnClick")(b, "LeftButton", true)
      end)
      NS.RefusalLine, NS.Print = realRefusal, realPrint
      if not ok then error(err, 0) end
      assertEqual(#calls, 0, "no ShowHolding while refused")
      assertEqual(table.concat(printed, "|"), "refused for the test.", "one line per press")
    end)
  end)

test("keybinding: the Open in Loot History button exists on a degraded install (no Launcher library)", function()
  local _, _, mocks = dofile("tests/degraded_env.lua")()
  local b = mocks.__namedFrames[OPEN_ITEM]
  assertTrue(b ~= nil, "no " .. OPEN_ITEM .. " on the degraded path")
  assertEqual(type(b:GetScript("OnClick")), "function", "it has its click handler")
end)

-- ── The stored-chord repair (SF 2026-12-10) ─────────────────────────────────────────────────────
--
-- Open in Loot History shipped with default="CTRL-ALT-L". The client stored that string as given,
-- so GetBindingKey answered it and the tooltip hint read "Ctrl-Alt-L", but a key press builds its
-- chord as ALT-CTRL-L and no press ever matched: the key did nothing. Fixing the default does not
-- reach a player whose binding set already holds the old string, so NS.RepairBindingChords moves
-- any of this addon's keys stored out of the client's modifier order to its canonical chord, once
-- per session from addon:OnEnterWorld, out of combat (SetBinding and SaveBindings are refused in
-- combat), and never over a key another action holds.

--- Run `fn()` on a clean binding set, the repair's once-per-session latch reset, then put both back.
local function withBindings(fn)
  local live, set = M.__bindingLive, M.__bindingSet
  local saved, writes = M.__savedBindingSets, M.__bindingWrites
  M.__bindingLive = { keys = {}, actions = {} }
  M.__savedBindingSets, M.__bindingWrites = {}, {}
  NS.__bindingRepairDone = nil
  local ok, err = pcall(fn)
  M.__bindingLive, M.__bindingSet = live, set
  M.__savedBindingSets, M.__bindingWrites = saved, writes
  NS.__bindingRepairDone = nil
  if not ok then error(err, 0) end
end

test("keybinding: the repair moves a stored CTRL-ALT-L to ALT-CTRL-L and saves the set once", function()
  -- red under: no repair (the stale chord stays and the key keeps doing nothing), the stale string
  -- left bound beside the new one, the wrong command bound, or no save (the fix lasts one session).
  withBindings(function()
    M.SetBinding("CTRL-ALT-L", OPEN_ITEM_BINDING)
    M.__savedBindingSets = {}
    assertEqual(NS.RepairBindingChords(), 1, "one key moved")
    assertEqual(M.GetBindingKey(OPEN_ITEM_BINDING), "ALT-CTRL-L", "bound in the client's order")
    assertEqual(M.GetBindingAction("CTRL-ALT-L"), "", "the stale string is unbound")
    assertEqual(M.GetBindingAction("ALT-CTRL-L"), OPEN_ITEM_BINDING, "the press reaches the button")
    assertEqual(#M.__savedBindingSets, 1, "the set is saved once")
    assertEqual(M.__savedBindingSets[1], M.__bindingSet, "the current set")
  end)
end)

test("keybinding: the repair covers every binding of the addon and leaves canonical keys alone", function()
  -- red under: a repair keyed on Open in Loot History alone, or one that rewrites (and saves) a key
  -- already in order.
  withBindings(function()
    M.SetBinding("SHIFT-CTRL-F", FARM_TOGGLE_BINDING)
    M.SetBinding("ALT-SHIFT-H", BINDING)
    M.__savedBindingSets, M.__bindingWrites = {}, {}
    assertEqual(NS.RepairBindingChords(), 1, "only the out-of-order key")
    assertEqual(M.GetBindingKey(FARM_TOGGLE_BINDING), "CTRL-SHIFT-F")
    assertEqual(M.GetBindingKey(BINDING), "ALT-SHIFT-H", "a canonical key is untouched")
    NS.__bindingRepairDone = nil
    M.__savedBindingSets, M.__bindingWrites = {}, {}
    assertEqual(NS.RepairBindingChords(), 0, "nothing left to move")
    assertEqual(#M.__bindingWrites, 0, "no write")
    assertEqual(#M.__savedBindingSets, 0, "no save")
  end)
end)

test("keybinding: the repair never takes a chord another action holds", function()
  -- red under: a repair that unbinds the player's own ALT-CTRL-L binding to make room.
  withBindings(function()
    M.SetBinding("ALT-CTRL-L", "TOGGLEWORLDMAP")
    M.SetBinding("CTRL-ALT-L", OPEN_ITEM_BINDING)
    M.__savedBindingSets = {}
    assertEqual(NS.RepairBindingChords(), 0, "nothing moved")
    assertEqual(M.GetBindingAction("ALT-CTRL-L"), "TOGGLEWORLDMAP", "the player's binding stands")
    assertEqual(#M.__savedBindingSets, 0, "no save")
  end)
end)

test("keybinding: in combat the repair waits for PLAYER_REGEN_ENABLED, then runs once", function()
  -- red under: a SetBinding in combat (refused, and the repair lost), or a held repair that never runs.
  withBindings(function()
    M.SetBinding("CTRL-ALT-L", OPEN_ITEM_BINDING)
    local real = M.InCombatLockdown
    M.InCombatLockdown = function() return true end
    local ok, err = pcall(function()
      M.__bindingRefusals = {}
      assertEqual(NS.RepairBindingChords(), 0, "held in combat")
      assertEqual(#M.__bindingRefusals, 0, "no refused write")
      assertEqual(M.GetBindingKey(OPEN_ITEM_BINDING), "CTRL-ALT-L", "still the stale chord")
      M.InCombatLockdown = function() return false end
      M.__fireEvent("PLAYER_REGEN_ENABLED")
      assertEqual(M.GetBindingKey(OPEN_ITEM_BINDING), "ALT-CTRL-L", "repaired on the combat edge")
      M.SetBinding("ALT-CTRL-L", nil)
      M.SetBinding("CTRL-ALT-L", OPEN_ITEM_BINDING)
      M.__fireEvent("PLAYER_REGEN_ENABLED")
      assertEqual(M.GetBindingKey(OPEN_ITEM_BINDING), "CTRL-ALT-L", "the one-shot target is gone")
    end)
    M.InCombatLockdown = real
    if not ok then error(err, 0) end
  end)
end)

test("keybinding: disabling the addon drops a repair held for combat, and the next world entry repairs (LH-107)", function()
  -- red under: no NS.DropBindingRepair step in NS.StandDown (the one-shot's registration outlives the
  -- disabled addon until the fight ends), or a drop that keeps the target (no later hold could arm).
  withBindings(function()
    M.SetBinding("CTRL-ALT-L", OPEN_ITEM_BINDING)
    local function regenTargets()
      local out = {}
      for _, r in ipairs(M.__registrations()) do
        if r.event == "PLAYER_REGEN_ENABLED" then out[r.target] = true end
      end
      return out
    end
    local real, before = M.InCombatLockdown, regenTargets()
    M.InCombatLockdown = function() return true end
    local ok, err = pcall(function()
      NS.RepairBindingChords()
      local held
      for t in pairs(regenTargets()) do if not before[t] then held = t end end
      assertTrue(held ~= nil, "precondition: the held repair registers on its own target")
      NS.Schema:Set("settings.enabled", false)
      assertEqual(regenTargets()[held], nil, "the held repair's registration survived the stand-down")
      NS.Schema:Set("settings.enabled", true)
      NS.RepairBindingChords()
      M.InCombatLockdown = function() return false end
      M.__fireEvent("PLAYER_REGEN_ENABLED")
      assertEqual(M.GetBindingKey(OPEN_ITEM_BINDING), "ALT-CTRL-L", "a later world entry holds and repairs")
    end)
    M.InCombatLockdown = real
    NS.Schema:Set("settings.enabled", true)
    if not ok then error(err, 0) end
  end)
end)

test("keybinding: addon:OnEnterWorld runs the repair, once per session", function()
  -- red under: a repair nothing calls (the fix would reach no player), or one that runs on every
  -- zone change.
  withBindings(function()
    local after, done = NS.After, NS.State.cleanupDone
    NS.After = function() end
    local ok, err = pcall(function()
      M.SetBinding("CTRL-ALT-L", OPEN_ITEM_BINDING)
      NS.addon:OnEnterWorld()
      assertEqual(M.GetBindingKey(OPEN_ITEM_BINDING), "ALT-CTRL-L", "the login repairs the stored chord")
      M.SetBinding("ALT-CTRL-L", nil)
      M.SetBinding("CTRL-ALT-L", OPEN_ITEM_BINDING)
      NS.addon:OnEnterWorld()
      assertEqual(M.GetBindingKey(OPEN_ITEM_BINDING), "CTRL-ALT-L", "a zone change repairs nothing more")
    end)
    NS.After, NS.State.cleanupDone = after, done
    if not ok then error(err, 0) end
  end)
end)
