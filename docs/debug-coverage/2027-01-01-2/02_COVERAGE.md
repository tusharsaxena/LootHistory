# Loot History: debug coverage, results, second run of 2027-01-01

`01_INVENTORY.md` maps each flow to its lines. This file holds what those lines can explain, and the counts.

## Can the log explain the five likeliest reports?

The same five as in the earlier checks: #58 and #55, the two bugs on file about play, and three from the flows. The
CurseForge journal holds no comment on this addon.

| Report | What the trace and the report say now | Gap |
|---|---|---|
| "I sold something and it is not in the history" | The scan line names the row written, or the refusal and its setting: `refused: gold -5000 (recordGold off)`. A scan that waits says what for. The report counts rows by kind and direction. | None |
| "The Timeline (or Gold, or Farm) page is empty" | One line a page with what it drew, or why it is empty. The filters are named, in the trace and in the report. | None |
| "My toast did not show" | `no toast for ITEM 171276: loot quality`, a combat hold and its end, and the report's `toasts` line. | None |
| "My farm session counts too few fish" (#58) | The cast, the source of each catch, `[Gain]`, and the session's start and end. | None |
| "There are rows in my history I never made" | Test mode, simulation, and the skin picker that starts test mode. | None |

## The change, read again

- **The names in the log.** The `[UI]` line for a tab change (`modules/Browser.lua:424`) and the report's `browser:` line
  (`modules/Diagnostics.lua:429`) both take the title the player sees, header first. The headless session printed:
  `tab -> Loot: Browser`, `Loot: Timeline`, `Loot: Holdings`, `Loot: Insights`, `Gold: Summary`, `Gold: Income & Expenses`,
  `Gold: Timeline`, `Gold: Insights`, `Farm: Sessions` and `Farm: Insights`. Two pages are called Timeline and three are
  called Insights, and the header in front keeps them apart.
- **The names by key.** The `[TIMING]` lines (`modules/Browser.lua:403`) and the report's saved views
  (`modules/Diagnostics.lua:445`) still use the stable keys: `History`, `Insights`, `Gold History`, `Farm`. Each timing
  line stands next to a `[UI]` line with the new title. The steps below name tabs by key too.
- **`/lh gold timeline`.** It opens the same page as `/lh gold history` (`modules/BrowserViews.lua:544`), so the same
  `[UI]` line follows. An unknown word prints the usage in chat, as before.

## Counts

Made headless with the script below, the same script and session as the last check, from fakes. They count lines, not time.
Every figure, step by step, is the one the last check gave.

| | Retail | Forever |
|---|---|---|
| One normal session (steps 1 to 3) | 96 | 94 |
| Steady state (step 4) | 0 | 0 |
| Diagnostics report, running | 113 | 112 |
| Diagnostics report, stood down | 112 | 111 |
| Console lines with logging off | 0 | 0 |

The report may hold 1200 lines. The mock client does not answer the skill read of step 4f. With logging off the script counts
every piece of text the addon builds, most of it for the screen; each debug call was read in the code, and none of the addon's
own builds its text before the gate.

| Step | Retail | Forever |
|---|---|---|
| 1 login, enable, debug on | 4 | 4 |
| 1b world entered, the login passes | 1 | 1 |
| 2a item looted | 7 | 7 |
| 2b item blacklisted | 5 | 5 |
| 2c blacklisted item looted (refused) | 4 | 4 |
| 2d blacklisted item sold or destroyed (no row) | 1 | 1 |
| 2e taken off the blacklist | 1 | 1 |
| 2f two items lost | 1 | 1 |
| 2g bank opened | 1 | 0 |
| 2h deposit | 2 | 1 |
| 2i bank closed | 0 | 0 |
| 2j gold spent | 1 | 1 |
| 2k gold recording off | 1 | 1 |
| 2l gold spent, refused by the setting | 1 | 1 |
| 2m gold recording on | 1 | 1 |
| 2n bags changed in combat (scan put off) | 1 | 1 |
| 2o combat left, the scan runs | 4 | 4 |
| 2p a muted source | 1 | 1 |
| 2q and put back | 1 | 1 |
| 2r a player's mail taken | 2 | 2 |
| 2s a character forgotten | 1 | 1 |
| 2t the character in play refused | 1 | 1 |
| 3a History window opened | 3 | 3 |
| 3b tab Holdings | 3 | 3 |
| 3b tab Timeline | 3 | 3 |
| 3b tab Gold Summary | 3 | 3 |
| 3b tab Gold Income | 3 | 3 |
| 3b tab Gold History | 3 | 3 |
| 3b tab Farm | 3 | 3 |
| 3b tab Insights | 3 | 3 |
| 3b tab Farm Insights | 4 | 4 |
| 3b tab Gold Insights | 3 | 3 |
| 3b tab History | 2 | 2 |
| 3c farm session started | 2 | 2 |
| 3d paused | 1 | 1 |
| 3e resumed | 1 | 1 |
| 3f finished with nothing gained | 2 | 2 |
| 3g toast test | 1 | 1 |
| 3h a scale changed twice | 2 | 2 |
| 3i window closed | 0 | 0 |
| 3j window refused | 2 | 2 |
| 3k put back | 1 | 1 |
| 3l stand-down | 3 | 3 |
| 3m /lh show while disabled | 1 | 1 |
| 3n stand-up | 4 | 4 |
| 3o the stand-up's own passes | 1 | 1 |
| 4a 100 bag updates, nothing changed | 0 | 0 |
| 4b 100 money scans, nothing changed | 0 | 0 |
| 4c 100 pulls | 0 | 0 |
| 4d 100 ledger repaints, History tab open | 0 | 0 |
| 4d 100 ledger repaints, Holdings tab open | 0 | 0 |
| 4d 100 ledger repaints, Timeline tab open | 0 | 0 |
| 4d 100 ledger repaints, Gold Summary tab open | 0 | 0 |
| 4d 100 ledger repaints, Farm tab open | 0 | 0 |
| 4d 100 ledger repaints, Insights tab open | 0 | 0 |
| 4e 100 resizes of the Holdings tab | 0 | 0 |
| 4f 100 loading screens | 0 | 0 |
| 5a test mode on and off (apart) | 10 | 10 |
| 6a skin picker asked for in combat | 1 | 1 |
| 6b skin picker shown | 6 | 6 |
| 6c skin picker taken down | 4 | 4 |
| 6d toast preset picker asked for in combat | 1 | 1 |
| 6e toast preset picker shown | 1 | 1 |
| 6f toast preset picker taken down | 1 | 1 |

Step 5a and steps 6a to 6f are played apart and count in neither total.

**Not measured:** a real loot window with its corpses, a trade, a craft, an encounter and a keystone, an automatic farm
session and its offer, the export click, a simulation, a gain no toast type takes, a slow bank, the farm panel hidden in
combat, and the window's fade-out (the mock never ends it, so step 3i shows no "window hidden"). These were read in the code.
The suite plays most of them (`tests/test_debug_coverage.lua`, `tests/test_sim_e2e.lua`).

## The measuring script

```lua
-- measure.lua: one normal session of Loot History with debug logging on, then off (fakes throughout).
-- From the addon's root: [KA0S_KIT_CLIENT=forever] ka0s-bounded lua <this file> on|off [verbose]
local MODE, VERBOSE = arg[1] or "on", arg[2] == "verbose"
local out = print
arg = {}
-- The addon's own runner, everything but its last call, so the load list and the mocks are the suite's.
local f = assert(io.open("tests/run.lua")); local src = f:read("*a"); f:close()
src = src:gsub("Kit%.run{ dir = [^\n]*", "")
assert(loadstring(src, "@tests/run.lua"))()
local T = _G.LH_TEST
T.test = T.test or function() end
local NS, m = T.NS, T.mocks
local LS = dofile("tests/ledger_support.lua")
local D, R, B = NS.DebugLog, NS.Reconciler, NS.Browser
local FOREVER = os.getenv("KA0S_KIT_CLIENT") == "forever"
m.DEFAULT_CHAT_FRAME.AddMessage = function() end
-- The mock's section titles answer no font size, which this one scales.
NS.Analytics._chartDivider = function(ctx, content, title) return ctx:sectionDivider(content, title) end

-- Count string building made by the addon's own files, by line.
local real = { format = string.format, concat = table.concat, tostring = tostring }
local built
local function hook(tbl, name)
  tbl[name] = function(...)
    if built then
      for level = 2, 3 do
        local i = debug.getinfo(level, "Sl")
        local s = i and i.source or ""
        if s:find("core/", 1, true) or s:find("modules/", 1, true) or s:find("settings/", 1, true) then
          local k = s:gsub("^@", "") .. ":" .. i.currentline
          built[k] = (built[k] or 0) + 1
          break
        end
      end
    end
    return real[name](...)
  end
end
hook(string, "format"); hook(table, "concat"); hook(_G, "tostring"); hook(m, "tostring")

local now = 1000
m.GetTime = function() return now end; _G.GetTime = m.GetTime
m.__epoch = 1800000000; m.time = function(t) if t then return os.time(t) end return m.__epoch end
local function settle(dt) now = now + (dt or 0.4); m.__epoch = m.__epoch + 1; m.__fireTimers() end
local steps, last = {}, 0
local seq = 0   -- counted at the sink, so a full buffer or a folded repeat cannot hide a line
local add = D.Add
function D.Add(self, tag, msg, ...) seq = seq + 1; steps.lines = steps.lines or {}
  steps.lines[seq] = "[" .. real.tostring(tag) .. "] " .. real.tostring(msg); return add(self, tag, msg, ...) end
local function step(name) steps[#steps + 1] = { name = name, n = seq - last, from = last + 1, to = seq }; last = seq end
local function set(p, v) return NS.Schema:Set(p, v) end
local function try(name, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then out("NOT PLAYED " .. name .. ": " .. real.tostring(err):sub(1, 200)) end
end
local function slash(s) try("/lh " .. s, NS.Slash.OnSlash, NS.Slash, s) end
local LINK = "|cff0070dd|Hitem:211296::::::::80:::::|h[Sample Blade]|h|r"
local function loot(link) NS.Collector:OnChatMsgLoot(nil, real.format(m.LOOT_ITEM_SELF, link or LINK)) end
local function bags(n) LS.setBag(0, n and { [1] = { itemID = 211296, link = LINK, count = n } } or {}) end
local function flush() R:MarkDirty("bags"); R:MarkDirty("money"); R:Flush(); settle(7); R:Flush(); settle(7) end

set("settings.appearance.pickerSeen", true); NS.db.global.skinNotice = 1e9; set("settings.toasts.presetPickerSeen", true)   -- not a first run
LS.reset()
bags(2)
m.__money = 100000
NS.addon:OnEnable(); LS.genesis(); R._enabled = true
NS.State.cleanupDone, NS.State.loginSettled = true, true
D:Clear(); seq, last = 0, 0
if MODE == "on" then slash("debug on") else built = {} end
step("1 login, enable, debug on")
try("OnEnterWorld", NS.addon.OnEnterWorld, NS.addon); settle(); settle(30); step("1b world entered, the login passes")
NS.Attribution:Stamp("KILL", { npc = "Sample" }, "CERTAIN", "LOOT_OPENED"); loot(); bags(3); flush(); step("2a item looted")
loot(LINK:gsub("211296", "211296")); NS.Filters:AddBlacklist(211296); step("2b item blacklisted")
loot(); bags(4); flush(); step("2c blacklisted item looted (refused)")
bags(3); flush(); step("2d blacklisted item sold or destroyed (no row)")
NS.Filters:RemoveBlacklist(211296); step("2e taken off the blacklist")
local h0 = #NS.db.global.history
bags(1); flush(); step("2f two items lost: rows " .. h0 .. " -> " .. #NS.db.global.history)
LS.show("Banker"); LS.setBag(6, {}); R:MarkDirty("bank"); R:Flush(); settle(); step("2g bank opened")
h0 = #NS.db.global.history
bags(nil); LS.setBag(6, { [1] = { itemID = 211296, link = LINK, count = 1 } }); R:MarkDirty("bank"); flush()
step("2h deposit: rows " .. h0 .. " -> " .. #NS.db.global.history)
R:OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", NS.Compat.InteractionType("Banker")); step("2i bank closed")
h0 = #NS.db.global.history
m.__money = m.__money - 5000; flush(); step("2j gold spent: rows " .. h0 .. " -> " .. #NS.db.global.history)
set("settings.recordGold", false); step("2k gold recording off")
h0 = #NS.db.global.history
m.__money = m.__money - 5000; flush(); step("2l gold spent, refused by the setting: rows " .. h0 .. " -> " .. #NS.db.global.history)
set("settings.recordGold", true); step("2m gold recording on")
m.InCombatLockdown = function() return true end
bags(5); R:MarkDirty("bags"); R:Flush(); R:Flush(); step("2n bags changed in combat (scan put off)")
m.InCombatLockdown = function() return false end; R:OnEvent("PLAYER_REGEN_ENABLED"); settle(); settle(7); step("2o combat left, the scan runs")
set("settings.excludedSources", { MAIL = true }); step("2p a muted source"); set("settings.excludedSources", {}); step("2q and put back")
m.__inbox = { { sender = "Friend", subject = "PRIVATE WORDS", money = 0 } }
local gm = NS.Compat.GetMailHeader; NS.Compat.GetMailHeader = function() return "Friend", "PRIVATE WORDS" end
try("StampMail", NS.Attribution.StampMail, NS.Attribution, 1); NS.Compat.GetMailHeader = gm; step("2r a player's mail taken")
NS.db.global.holdings["Alt-Realm"] = { items = { [211296] = { bags = 1 } } }
try("ForgetHolder", R.ForgetHolder, R, "Alt-Realm"); step("2s a character forgotten")
try("ForgetHolder me", R.ForgetHolder, R, NS.Util.PlayerKey()); step("2t the character in play refused")
B:Show(); settle(); step("3a History window opened")
for _, t in ipairs({ "Holdings", "Timeline", "Gold Summary", "Gold Income", "Gold History", "Farm", "Insights", "Farm Insights", "Gold Insights", "History" }) do
  try("tab " .. t, B.SelectTab, B, t); settle(); step("3b tab " .. t)
end
slash("farm start"); settle(); step("3c farm session started"); slash("farm pause"); step("3d paused"); slash("farm resume"); step("3e resumed")
slash("farm finish"); step("3f finished with nothing gained")
slash("toast test"); step("3g toast test"); set("settings.windowScale", 1.1); set("settings.windowScale", 1); step("3h a scale changed twice")
B:Hide(); step("3i window closed")
set("settings.visibility", "never"); B:Show(); step("3j window refused"); set("settings.visibility", "always"); step("3k put back")
slash("disable"); step("3l stand-down"); slash("show"); step("3m /lh show while disabled"); slash("enable"); step("3n stand-up")
settle(); settle(30); step("3o the stand-up's own passes")
local normal = seq
for _ = 1, 100 do R:OnEvent("BAG_UPDATE", 0); R:OnEvent("BAG_UPDATE_DELAYED"); settle() end; step("4a 100 bag updates, nothing changed")
for _ = 1, 100 do R:MarkDirty("money"); R:Flush(); settle() end; step("4b 100 money scans, nothing changed")
for _ = 1, 100 do m.InCombatLockdown = function() return true end; R:MarkDirty("bags"); R:Flush()
  m.InCombatLockdown = function() return false end; R:OnEvent("PLAYER_REGEN_ENABLED"); settle() end; step("4c 100 pulls")
B:Show(); settle(); last = seq
for _, t in ipairs({ "History", "Holdings", "Timeline", "Gold Summary", "Farm", "Insights" }) do
  try("tab " .. t, B.SelectTab, B, t); settle(); last = seq
  for _ = 1, 100 do NS.bus:SendMessage(NS.MSG.HOLDINGS_CHANGED, NS.Util.PlayerKey()); settle() end
  step("4d 100 ledger repaints, " .. t .. " tab open")
end
try("tab Holdings", B.SelectTab, B, "Holdings"); settle(); last = seq
for _ = 1, 100 do NS.HoldingsTab:Refresh() end; step("4e 100 resizes of the Holdings tab")
B:Hide(); last = seq
for _ = 1, 100 do NS.addon:OnEnterWorld(); settle() end; step("4f 100 loading screens")
slash("test"); slash("test"); B:Hide(); step("5a test mode on and off (apart)")
set("settings.appearance.pickerSeen", false); last = seq
m.InCombatLockdown = function() return true end; NS.MaybeShowSkinPicker(); step("6a skin picker asked for in combat")
m.InCombatLockdown = function() return false end; NS.MaybeShowSkinPicker(); step("6b skin picker shown")
NS.HideSkinPicker(); step("6c skin picker taken down"); set("settings.appearance.pickerSeen", true); B:Hide()
set("settings.toasts.presetPickerSeen", false); last = seq
m.InCombatLockdown = function() return true end; NS.MaybeShowToastPresetPicker(); step("6d toast preset picker asked for in combat")
m.InCombatLockdown = function() return false end; NS.MaybeShowToastPresetPicker(); step("6e toast preset picker shown")
NS.HideToastPresetPicker(); step("6f toast preset picker taken down")
local eager = built; built = nil
out("== client " .. (FOREVER and "forever" or "retail") .. ", logging " .. MODE)
local steady = 0
for _, s in ipairs(steps) do
  if s.name:sub(1, 1) == "4" then steady = steady + s.n end
  if MODE == "on" then
    out(real.format("%5d  %s", s.n, s.name))
    if VERBOSE then for i = s.from, math.min(s.to, s.from + 14) do out("         " .. steps.lines[i]) end end
  end
end
out("normal session " .. normal .. ", steady state " .. steady .. ", all " .. seq .. ", buffer " .. #D.buffer)
if MODE == "on" then
  for i = 1, 50 do NS.Database:Add({ ts = 1700000000 + i, itemID = 211296, itemName = "Sample", itemLink = LINK, quantity = 1, quality = 3, source = "KILL", char = NS.Util.PlayerKey() }) end
  for _, down in ipairs({ false, true }) do
    if down then slash("disable") end
    local r = D:BuildDiagnostics()
    local by, order = {}, {}
    for _, l in ipairs(r.lines) do if not by[l[1]] then by[l[1]] = 0; order[#order + 1] = l[1] end; by[l[1]] = by[l[1]] + 1
      if VERBOSE and not down then out("  R [" .. l[1] .. "] " .. real.tostring(l[2]):sub(1, 170)) end end
    for i, t in ipairs(order) do order[i] = t .. " " .. by[t] end
    out("report" .. (down and " stood down" or "") .. ": " .. #r.lines .. " lines of " .. real.tostring(m.LibStub("LibKa0s-DebugLog-1.0").DIAG_MAX_LINES) .. ": " .. real.concat(order, ", "))
  end
else
  local keys = {}
  for k in pairs(eager) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do out(real.format("%6d  %s", eager[k], k)) end
end
```
