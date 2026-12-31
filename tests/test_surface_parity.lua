-- tests/test_surface_parity.lua — every degradation stub carries the whole live surface.
--
-- The cases in tests/test_libka0s.lua assert the members somebody thought to name. Parity asserts
-- the SET: every key the live seam publishes is present on the degraded one, and a key that is a
-- function live is a function degraded (`X = UI and UI.X` leaves `false` in place, and a check that
-- only asks "is the key set?" waves that through while the call site raises anyway).
--
-- ONE FILE, AT THIS NAME, IN ALL NINE ADDONS. The gate itself is not new here — these five cases
-- have run inside tests/test_libka0s.lua since 20b4574 — but they were the only copy in the
-- collection kept somewhere a reader had to already know about. M4-09 puts every addon's stub-parity
-- gate at the same path, so "is this addon's degradation stub checked?" is one `ls` in any of the
-- nine rather than a grep through a suite named after something else.
--
-- Two rules the cases follow, both from testing-§8:
--
--   * The degraded arm comes from a REAL LOAD with a partial file list (tests/degraded_env.lua
--     loads the TOC and nothing from libs/), never from a hand-written stub. A hand-stub asserts
--     the test author's typing, not the shipped file.
--   * Where a member is live-only on purpose, it is named in the `ignore` set with the grep that
--     proves this addon has no call site for it. An intentional omission and a bug are otherwise
--     indistinguishable, and the usual resolution for that is to delete the case.
--
-- WHICH FORM EACH CASE USES, and why they are not all the same. The kit publishes two:
--
--   assertSurfaceParity(live, degraded, label, ignore)   -- two tables, compared key for key
--   assertSurfaceParity(stub, majorName, ignore)         -- the live half is looked up by name
--
-- The by-name form arrived at kit 15 with M4-01 and compares only Kit.publicMembers — LibStub's
-- MAJOR/MINOR/MODULES and every `__`-prefixed key drop out, because those are the library talking to
-- itself across its own file boundary. DebugLog and Options use it: both are `lib:New(...)`
-- instances, so there is a major to name. Core, Widgets and Slash do NOT, and the reason is worth
-- having written down — none of the three is a major's surface at all. Core's and Widgets' halves
-- are two blocks of one file of ours and what they have in common is a set of names hung on NS;
-- Slash's are the two halves of settings/Slash.lua's own `Sl` table, which wraps the library's
-- dispatcher rather than being it. There is no name to look up, so the four-argument form is the
-- right one, not a form they have yet to be moved off.
--
-- WHAT THE BY-NAME FORM STOPPED CHECKING, said out loud because it is a real trade. The live Options
-- instance carries thirteen `__` members and settings/OptionsSetup.lua's stub deliberately mirrors
-- twelve of them, with its own argument at the `__layoutTabs` block for why. Under the four-argument
-- form this case COMPELLED all twelve and had to exempt the thirteenth, `__print`, by hand — an
-- exemption that grew by one on every re-vendor that published an internal, which is what the
-- entry's own comment said as it was written. Under the by-name form none of the twelve is compared,
-- so keeping them is now the host's decision (argued where they are written) instead of this file's.
-- That is the collection's rule rather than this repo's preference: LibKa0s' own comment at O.__print
-- says a degradation stub does not mirror an internal, and cites Kit.publicMembers by name.
-- (Eleven since LibKa0s v1.75.0: OptionsTabs minor 9 took `__releaseChrome` off the instance, and
-- the stub's mirror of it left in the same re-vendor.)
--
-- WHERE THE LIVE HALF COMES FROM. tests/run.lua registers it with Kit.setSurfaceSource, and it has
-- to: both stubs mirror an INSTANCE — what `lib:New(descriptor)` returned — and not the library
-- table LibStub answers for the same name. Left to Kit.expose's auto-wiring, which reaches for the
-- mock's LibStub, "LibKa0s-Options-1.0" would resolve the library's four-member module table and
-- this case would go red for reasons that have nothing to do with the stub.

local T = _G.LH_TEST
local NS, Loader = T.NS, T.Loader
local test, assertTrue, assertEqual = T.test, T.assertTrue, T.assertEqual

local loadDegraded = dofile("tests/degraded_env.lua")

-- One load for the whole file. The environment is immutable as far as these cases are concerned —
-- none of them writes to it — and a fresh full-addon load per case buys nothing but seconds.
local degradedNS, _, degradedMocks = loadDegraded()

-- ── Core ───────────────────────────────────────────────────────────────────────────────────────

test("parity: the Core seam publishes the same NS members on both paths", function()
  -- Core publishes onto NS itself rather than onto a module table, so the member list is derived
  -- from the seam file rather than re-typed:
  --   grep -nE "^\s*NS\.[A-Za-z_]+\s*=" core/CoreSetup.lua
  -- Deriving it is what makes a member added to the live half and forgotten in the stub go red;
  -- a hand-typed list here would go stale in exactly that case.
  local live, degraded = {}, {}
  local seen = {}
  for line in Loader.readFile("core/CoreSetup.lua"):gmatch("[^\r\n]+") do
    local key = line:match("^%s*NS%.([A-Za-z_][A-Za-z0-9_]*)%s*=")
    if key and not seen[key] then
      seen[key] = true
      live[key], degraded[key] = NS[key], degradedNS[key]
    end
  end
  assertTrue(seen.Print and seen.SafeToString,
    "the derivation found no NS.Print/NS.SafeToString — core/CoreSetup.lua changed shape and this "
    .. "case is now asserting nothing")
  T.assertSurfaceParity(live, degraded, "Core seam (NS members)")
end)

-- ── Widgets ────────────────────────────────────────────────────────────────────────────────────

test("parity: the Widgets seam publishes the same NS members on both paths", function()
  -- Derived from the seam file, exactly as the Core case above is:
  --   grep -nE "^\s*function NS\.[A-Za-z_]+" core/WidgetsSetup.lua
  -- Both members exist on both paths BY CONSTRUCTION here -- the seam defines them outside any
  -- `if W` branch and each degrades inside itself (nil dropdown, no-op close). That is the shape
  -- worth pinning: the alternative, defining them only when the library resolved, is what turns a
  -- missing library into "attempt to call a nil value" at the first close of a window.
  local live, degraded = {}, {}
  local seen = {}
  for line in Loader.readFile("core/WidgetsSetup.lua"):gmatch("[^\r\n]+") do
    local key = line:match("^%s*function NS%.([A-Za-z_][A-Za-z0-9_]*)")
    if key and not seen[key] then
      seen[key] = true
      live[key], degraded[key] = NS[key], degradedNS[key]
    end
  end
  assertTrue(seen.MakeDropdown and seen.CloseMenu,
    "the derivation found neither NS.MakeDropdown nor NS.CloseMenu — core/WidgetsSetup.lua changed "
    .. "shape and this case is now asserting nothing")
  T.assertSurfaceParity(live, degraded, "Widgets seam (NS members)")
end)

-- ── Slash ──────────────────────────────────────────────────────────────────────────────────────

test("parity: the Slash stub carries the whole live surface", function()
  -- Members from: grep -nE "^Sl\.[A-Za-z]|^function Sl[.:]" settings/Slash.lua
  -- Both arms are settings/Slash.lua's own `Sl` table, which is why this stays on the four-argument
  -- form: the live half wraps LibKa0s-Slash-1.0's dispatcher (Sl.CliGet forwards to Dispatcher:CliGet)
  -- and is not that dispatcher, so naming the major would compare the wrong pair of tables.
  T.assertSurfaceParity(NS.Slash, degradedNS.Slash, "Slash stub")
end)

-- ── DebugLog ───────────────────────────────────────────────────────────────────────────────────

test("parity: the DebugLog stub carries the whole live surface", function()
  -- The live half is the LibKa0s-DebugLog-1.0 instance core/DebugLogSetup.lua builds, registered
  -- under that name by tests/run.lua. Read off the built instance rather than the file, which is the
  -- same list as
  --   grep -nE "^function D[:.]|^  [A-Za-z_]+ *= *function" libs/LibKa0s/DebugLog.lua
  -- without a parser.
  T.assertSurfaceParity(degradedNS.DebugLog, "LibKa0s-DebugLog-1.0", {
    -- The library's own window internals. `grep -rn "DebugLog[.:]\(CopyText\|Text\|MakeCloseButton\)"
    -- core settings modules` returns nothing: this addon reaches the console through
    -- Show/Hide/IsShown/Toggle/SetEnabled/ConsoleCheckbox only, and there is no window to copy
    -- text out of when the library is absent.
    "CopyText", "Text", "MakeCloseButton",
    -- Reached under its published name instead: core/DebugLogSetup.lua does `NS.Debug =
    -- NS.DebugLog.Debug` live and publishes a no-op `NS.Debug` on the stub path, which is what the
    -- ~40 call sites across seven files actually call. Asserted directly below.
    "Debug",
    -- Test-only seams the library attaches to the live instance the first time the window is
    -- built (tests/test_debuglog.lua drives it, and that suite loads before this one). They are
    -- not addon surface, and there is no window to attach them to on the degraded path. Single
    -- underscore, so Kit.publicMembers does not filter them — that exclusion is the `__` prefix.
    "_frameForTest", "_toggleClickForTest",
    -- The copy window's pair, attached the first time the console's copy window is built
    -- (tests/test_skin_tools.lua opens it to hold it to its skin owner, and loads before this one).
    "_copyWindowForTest", "_copyFrameForTest",
  })
  assertTrue(type(NS.Debug) == "function" and type(degradedNS.Debug) == "function",
    "NS.Debug is the name the sink is called by; it must be a function on BOTH paths")
end)

-- ── Options ────────────────────────────────────────────────────────────────────────────────────

test("parity: the Options stub carries the whole live surface", function()
  -- The live half is the LibKa0s-Options-1.0 instance settings/OptionsSetup.lua assigns to
  -- NS.Options, registered under that name by tests/run.lua.
  --   grep -n "Options\.[A-Za-z_]" core modules settings   names the addon's call sites.
  T.assertSurfaceParity(degradedNS.Options, "LibKa0s-Options-1.0", {
    -- Live-only, all four with no call site in this addon:
    --   grep -rn "Options\.\(AceGUI\|BuildLandingPage\|PADDING_X\|TextRow\)" core settings modules
    -- returns nothing. The AceGUI instance is reached as NS.AceGUI (settings/OptionsSetup.lua's
    -- `onAceGUI` hook), never off the Options table; the landing page is built by NS.Panel through
    -- `buildMain`; and this addon reads none of the library's published layout scalars — it draws
    -- its two carve-outs (the set picker, the AH price rows) with its own constants.
    "AceGUI", "BuildLandingPage", "PADDING_X", "TextRow",
    -- `__print` USED TO BE THE FIFTH ENTRY HERE, and its departure is the measurable half of
    -- M4-09. It is the one instance print sink the shell publishes so OptionsWidgets stops building
    -- a second one from the same descriptor (libs/LibKa0s/Options.lua:507, read at
    -- OptionsWidgets.lua:413), it arrived with v1.27.0 three days ago, and the library's comment
    -- where it is published says a degradation stub does not mirror it BECAUSE Kit.publicMembers
    -- drops the `__` prefix. That was true of the by-name form and not of the four-argument form
    -- this case used to use, so the exemption had to be typed. It no longer does, and neither will
    -- the next internal the library publishes.
  })
end)

-- ── Bus (Catalog only) ─────────────────────────────────────────────────────────────────────────

test("parity: the Bus stub carries the live surface this addon calls", function()
  -- core/Constants.lua resolves LibKa0s-Bus-1.0 for `Catalog` alone and publishes the resolved table
  -- as NS.BusLib, which on the degraded path is its one-member stub.
  T.assertSurfaceParity(degradedNS.BusLib, "LibKa0s-Bus-1.0", {
    -- Live-only on purpose. `New` builds a stand-down record for TRACKED receivers, and this addon's
    -- receivers are untracked by design: every one registers on its own NS.NewBusTarget() target
    -- (core/LootHistory.lua) and each module stands its own down. `grep -rn "BusLib" core modules
    -- settings` names only core/Constants.lua, which calls `Catalog`. A member the major adds later
    -- is in neither list and fails this case until the addon decides.
    "New",
  })
end)

-- ── Compat (GetSpellName only) ─────────────────────────────────────────────────────────────────

test("parity: the Compat seam carries every LibKa0s-Compat-1.0 member it wires", function()
  -- NS.Compat is this addon's compat firewall, and most of it is this addon's own shims. The by-name
  -- form compares only the major's members, so those shims do not count here.
  T.assertSurfaceParity(degradedNS.Compat, "LibKa0s-Compat-1.0", {
    -- Not wired, and deliberately so. None of the eight is called here:
    --   grep -rnE "Compat\.(IsSecret|CanAccess|IsSafeKey|GetSpellInfo|GetSpellTexture|GetSpellCooldown|GetSpecialization)" core modules settings
    -- finds no call site, so the addon has no secret guard or spec read to route. A member
    -- the major adds later is in neither list and fails this case until the addon decides.
    "IsSecret", "CanAccess", "IsSafeKey", "GetSpellInfo", "GetSpellTexture", "GetSpellCooldown",
    "GetSpecialization", "GetSpecializationInfo",
    -- Wired, and so compared: the client helpers (Compat minor 2), the region-unique identity helpers
    -- (minor 4) and the container and bank readers (minor 6, LibKa0s#101, K101-LH-02), each routed
    -- with its degraded stub by core/CompatClient.lua.
  })
end)

-- ── Schema (full adopter) ──────────────────────────────────────────────────────────────────────

test("parity: the Schema stub instance carries every member of the live runtime", function()
  -- The instance surface is not in the major's member manifest, which lists lib-level members only,
  -- so the stub's instance is held to a live instance key for key (the two-table form). Both are
  -- NS.SchemaRuntime, built by settings/Schema.lua's `SchemaLib:New{...}` on each path.
  T.assertSurfaceParity(NS.SchemaRuntime, degradedNS.SchemaRuntime, "schema instance vs host stub")
end)

test("parity: the Schema stub library carries the major's lib-level surface", function()
  T.assertSurfaceParity(degradedNS.SchemaLib, "LibKa0s-Schema-1.0", {
    -- The library's default refusal words. The stub refuses in this addon's own words instead,
    -- which are the same words the live instance is handed through its descriptor's `L`.
    "STRINGS",
  })
end)

-- ── Item ───────────────────────────────────────────────────────────────────────────────────────

test("parity: the Item stub carries the whole LibKa0s-Item-1.0 surface", function()
  -- Members from: grep -nE "^function lib\.[A-Za-z]" libs/LibKa0s/Item.lua
  -- core/ItemSetup.lua publishes the resolved major unchanged as NS.Item, so the stub mirrors the
  -- library table and the by-name form is the right one. No ignore set: four primitives are
  -- called here (`grep -rnE "Item[.:](ItemIDFromLink|QualityFromLink|QualityLabel|LoadItem)" core
  -- modules settings`), and the fifth, BonusIDsFromLink (Item minor 3, LibKa0s v1.75.0), is
  -- mirrored with the library's own walk (tests/test_itemsetup.lua compares the two) ahead of its
  -- call sites. A member the major adds later fails this case until the addon decides.
  T.assertSurfaceParity(degradedNS.Item, "LibKa0s-Item-1.0")
end)

-- ── Pool ───────────────────────────────────────────────────────────────────────────────────────

test("parity: the Pool stub carries the LibKa0s-Pool-1.0 surface this addon calls", function()
  -- Members from: grep -nE "^function lib\.[A-Za-z]" libs/LibKa0s/Pool.lua
  -- NS.Pool is the resolved major itself (core/PoolSetup.lua), so the by-name form applies.
  T.assertSurfaceParity(degradedNS.Pool, "LibKa0s-Pool-1.0", {
    -- The keyed pool family, live-only on purpose. `grep -rnE "Keyed\(" core modules settings`
    -- returns nothing: every pool this addon owns (the chart pools in modules/Analytics.lua, the
    -- row pool in modules/BrowserTable.lua) is a plain New/Acquire/ReleaseAll pool.
    "NewKeyed", "AcquireKeyed", "ReleaseAllKeyed", "CountsKeyed",
  })
end)

-- ── Feed ───────────────────────────────────────────────────────────────────────────────────────

-- A live feed instance's public members: what `Feed:New(d)` hands back, minus its internal test seam
-- (`__Step`, LibKa0s docs/api/Feed/version-1.1.1.1-docs.md, *Instance members*), which no stub mirrors.
local function publicFeedMembers(inst)
  local out = {}
  for k, v in pairs(inst) do
    if type(k) ~= "string" or k:sub(1, 2) ~= "__" then out[k] = v end
  end
  return out
end

test("parity: the Feed stub carries every member of a live feed instance, and nothing more", function()
  -- core/FeedSetup.lua's NS.FeedStub is the Feed doc's *The degradation stub*: an INSTANCE stub, since
  -- an instance is what modules/ToastFeed.lua calls. The live half is a fresh instance off the
  -- vendored major (nothing is built until its first Push), compared both ways.
  local Feed = T.mocks.LibStub("LibKa0s-Feed-1.0", true)
  assertTrue(Feed ~= nil, "LibKa0s-Feed-1.0 did not register")
  local live = publicFeedMembers(Feed:New({ content = function() end }))
  assertTrue(type(live.Push) == "function" and type(live.Stats) == "function",
    "a live feed carries no Push/Stats: the instance changed shape and this case asserts nothing")
  T.assertSurfaceParity(live, NS.FeedStub, "Feed instance")
  T.assertSurfaceParity(NS.FeedStub, live, "Feed instance (reverse)")
  assertTrue(degradedNS.FeedStub ~= nil and degradedNS.NewFeed({}) == degradedNS.FeedStub,
    "without the major, NS.NewFeed answers the stub")
end)

test("parity: the Toast stub carries every member of a live toast, and nothing more (LH#61)", function()
  -- core/ToastSetup.lua's NS.ToastStub, an INSTANCE stub as the Feed's: modules/FarmAutoNotice.lua calls an
  -- instance. The live half is a fresh one off the vendored major (no frame until its first Show).
  local Toast = T.mocks.LibStub("LibKa0s-Toast-1.0", true)
  assertTrue(Toast ~= nil, "LibKa0s-Toast-1.0 did not register")
  local toast = Toast:New({ build = function() end })
  local live = publicFeedMembers(toast)
  assertTrue(type(live.Show) == "function" and type(live.Stats) == "function",
    "a live toast carries no Show/Stats: the instance changed shape and this case asserts nothing")
  T.assertSurfaceParity(live, NS.ToastStub, "Toast instance")
  T.assertSurfaceParity(NS.ToastStub, live, "Toast instance (reverse)")
  local stats = NS.ToastStub.Stats()
  for k in pairs(toast:Stats()) do assertTrue(stats[k] ~= nil, "Stats." .. k) end
  assertTrue(degradedNS.ToastStub ~= nil and degradedNS.NewToast({}) == degradedNS.ToastStub,
    "without the major, NS.NewToast answers the stub")
end)

-- ── Lifecycle ──────────────────────────────────────────────────────────────────────────────────

test("parity: the Lifecycle stand-in carries every member of the live latch", function()
  -- Members from: grep -nE "^  function LC[:.]|^  LC\.[a-z]+ *=" libs/LibKa0s/Lifecycle.lua
  -- Both arms are NS.Lifecycle: the live one is what `Lifecycle:New{...}` returned, the degraded one
  -- is core/LifecycleSetup.lua's hand-built stand-in. An instance has no major to name, so this is
  -- the two-table form, key for key, with nothing ignored.
  T.assertSurfaceParity(NS.Lifecycle, degradedNS.Lifecycle, "Lifecycle latch vs host stand-in")
end)

-- ── Env and Media (NS members, derived from the seam file) ─────────────────────────────────────

-- The NS members a seam file publishes, as a { name = true } set, found the way the grep in each
-- case's comment finds them. Env and Media publish onto NS itself, like Core, so there is no table
-- to compare and the member list has to be derived rather than re-typed.
local function seamMembers(path)
  local found = {}
  for line in Loader.readFile(path):gmatch("[^\r\n]+") do
    local key = line:match("^%s*function NS%.([A-Za-z_][A-Za-z0-9_]*)")
      or line:match("^%s*NS%.([A-Za-z_][A-Za-z0-9_]*)%s*=")
    if key then found[key] = true end
  end
  return found
end

local function assertSeamParity(path, known, label)
  local found = seamMembers(path)
  assertTrue(found[known], "the derivation found no NS." .. known .. " — " .. path
    .. " changed shape and this case is now asserting nothing")
  local live, degraded = {}, {}
  for key in pairs(found) do live[key], degraded[key] = NS[key], degradedNS[key] end
  T.assertSurfaceParity(live, degraded, label)
end

test("parity: the Env seam publishes the same NS members on both paths", function()
  -- Members from: grep -nE '^\s*function NS\.[A-Za-z_]+|^\s*NS\.[A-Za-z_]+\s*=' core/EnvSetup.lua
  assertSeamParity("core/EnvSetup.lua", "Version", "Env seam (NS members)")
end)

test("parity: the Media seam publishes the same NS members on both paths", function()
  -- Members from: grep -nE '^\s*function NS\.[A-Za-z_]+|^\s*NS\.[A-Za-z_]+\s*=' core/MediaSetup.lua
  assertSeamParity("core/MediaSetup.lua", "MediaFont", "Media seam (NS members)")
end)

-- ── Perf ───────────────────────────────────────────────────────────────────────────────────────

-- The members core/PerfSetup.lua's stub carries: the gate fields (`on`, `suspended`), the bucket
-- order, the bracket sinks, the hold pair and the slash entry point. The live half is what
-- `lib:New{...}` returned, which publishes far more (the panel, the record schema, the run state);
-- the stub is obliged to carry only what the addon can reach, so this case compares these members
-- and nothing else, and the derivation below is what keeps the list honest.
local PERF_MEMBERS = {
  "on", "suspended", "BUCKET_ORDER",
  "Note", "Open", "Close", "Suspend", "Resume", "OnCommand",
}

test("parity: the Perf stub carries every member the addon reads off NS.Perf", function()
  -- Members from: grep -rhoE 'Perf[.:][A-Za-z_]+' core modules settings | sort -u
  -- The scan below is that grep over the TOC's own core/, modules/ and settings/ files, minus
  -- core/PerfSetup.lua itself (the seam that BUILDS NS.Perf, not a reader of it). Every member it
  -- finds must be in PERF_MEMBERS, so a new `Perf.X` read added to a module and forgotten in the
  -- stub goes red here instead of raising on the library-absent path. An instance has no major to
  -- name, so this is the two-table form over the listed members, both arms read off NS.Perf.
  local listed = {}
  for _, key in ipairs(PERF_MEMBERS) do listed[key] = true end
  local reads, unlisted = {}, {}
  for _, path in ipairs(Loader.tocFiles("LootHistory.toc")) do
    path = path:gsub("\\", "/")
    if path:match("^core/") or path:match("^modules/") or path:match("^settings/") then
      if path ~= "core/PerfSetup.lua" and path:match("%.lua$") then
        for key in Loader.readFile(path):gmatch("Perf[.:]([A-Za-z_]+)") do
          -- `key ~= "lua"`: a comment citing libs/LibKa0s/Perf.lua is a file name, not a read.
          reads[key] = true
          if not listed[key] and key ~= "lua" then unlisted[#unlisted + 1] = key .. " (" .. path .. ")" end
        end
      end
    end
  end
  assertTrue(reads.on and reads.Note and reads.OnCommand,
    "the derivation found no Perf.on/Perf.Note/Perf.OnCommand read — the call sites changed shape "
    .. "and this case is now asserting nothing")
  assertTrue(#unlisted == 0, "the addon reads NS.Perf members the stub list does not name: "
    .. table.concat(unlisted, ", "))

  local live, degraded = {}, {}
  for _, key in ipairs(PERF_MEMBERS) do
    live[key], degraded[key] = NS.Perf[key], degradedNS.Perf[key]
    assertTrue(live[key] ~= nil, "NS.Perf." .. key .. " is absent on the LIVE path — the library "
      .. "dropped it and this list is stale")
    assertTrue(degraded[key] ~= nil, "NS.Perf." .. key .. " is absent from core/PerfSetup.lua's stub")
  end
  T.assertSurfaceParity(live, degraded, "Perf stub vs live instance")
end)

-- ── Sim (the session and its seam) ─────────────────────────────────────────────────────────────

test("parity: the Sim session and seam stubs carry the whole live surface, both ways", function()
  -- LibKa0s-Sim-1.0's H9. The live halves are the instance modules/Sim.lua builds (NS.Sim) and the
  -- seam core/SimSeam.lua wraps NS.Compat with (NS.SimSeam); the degraded halves are the reference
  -- stubs those two files publish when the major is absent. No manifest lists instance members,
  -- because Sim:New builds them per host, so the four-argument form compares the two tables, and
  -- both ways with no ignore set: a stub that carries a member the live surface lacks is as wrong as
  -- one that is missing one. tests/test_sim_seam.lua pins the stubs member by member; this is the
  -- collection's one place to ask whether every degradation stub is checked. `/lh sim` (the COMMANDS
  -- row, settings/Schema.lua) and the History window's marker call NS.Sim on both paths.
  T.assertSurfaceParity(NS.Sim, degradedNS.Sim, "Sim session stub", {})
  T.assertSurfaceParity(degradedNS.Sim, NS.Sim, "Sim session stub carries nothing the instance lacks", {})
  T.assertSurfaceParity(NS.SimSeam, degradedNS.SimSeam, "Sim seam stub", {})
  T.assertSurfaceParity(degradedNS.SimSeam, NS.SimSeam, "Sim seam stub carries nothing the seam lacks", {})
end)


-- ── Skin (the owner's facade, and the seam's NS members) ───────────────────────────────────────

test("parity: the degraded Skin facade answers every name the live facade carries", function()
  -- core/SkinSetup.lua: live, NS.Skin is LibKa0s-Skin-1.0's `Skin:For("LootHistory")`; without the
  -- library it is the host's table, whose painting names are no-ops (Shell and TitleBar excepted)
  -- and whose Token / Color / Text answer the host copy NS.SKIN_FALLBACK. A facade is per owner and
  -- built by `For`, not a major's lib-level surface, so this is the two-table form, key for key,
  -- with nothing ignored: a vocabulary name the library adds fails here until the stub answers it.
  T.assertSurfaceParity(NS.Skin, degradedNS.Skin, "Skin facade vs host stub", {})
end)

test("parity: the Skin seam publishes the same NS members on both paths", function()
  -- Members from: grep -nE '^\s*function NS\.[A-Za-z_]+|^\s*NS\.[A-Za-z_]+\s*=' core/SkinSetup.lua
  assertSeamParity("core/SkinSetup.lua", "Skin", "Skin seam (NS members)")
end)

test("parity: each host-copy skin token is the live library's Ka0s Default value", function()
  -- The degraded facade answers Ka0s Default from NS.SKIN_FALLBACK, a copy of the library's own
  -- values limited to the tokens this addon reads. A copy is the thing that drifts, so every entry
  -- is held to LibKa0s-Skin-1.0's resolved Ka0s Default here.
  -- red under: a token added to the copy with a value of its own, or the library moving a value.
  local live = T.mocks.LibStub("LibKa0s-Skin-1.0"):ResolveSkin("ka0s")
  local n = 0
  local function same(label, c, want)
    for i = 1, 4 do
      local a, b = c[i] or 1, want[i] or 1
      assertTrue(math.abs(a - b) < 1e-6, ("%s[%d]: host copy %s, library %s"):format(label, i, a, b))
    end
  end
  for name, c in pairs(degradedNS.SKIN_FALLBACK) do
    n = n + 1
    local want = live[name]
    assertTrue(type(want) == "table", name .. " is not a Ka0s Default color token in the library")
    if type(c[1]) == "table" then
      -- A list of colors (chart.series): the same length, entry by entry.
      assertEqual(#c, #want, name .. ": the host copy's length")
      for i, entry in ipairs(c) do same(("%s #%d"):format(name, i), entry, want[i]) end
    else
      same(name, c, want)
    end
  end
  assertTrue(n > 0, "the host copy is empty, so this case asserts nothing")
end)

test("parity: the degraded facade's FontFlags and HudFontSize answer what SetFont accepts", function()
  -- The names alone are pinned above; this pins the answers (LH-01's review). red under: a nil that
  -- SetFont refuses, "" read as OUTLINE, or a bad size passed through.
  local S = degradedNS.Skin
  assertEqual(S.FontFlags(S.FROM_SKIN), "OUTLINE", "From skin reads as the default mode's outline")
  assertEqual(S.FontFlags(nil), "OUTLINE", "none reads as the default mode's outline")
  assertEqual(S.FontFlags(S.FROM_SKIN, "window"), "", "the default mode leaves window text bare")
  assertEqual(S.FontFlags("OUTLINE", "window"), "OUTLINE", "a picked flag wins in a window too")
  assertEqual(S.FontFlags(""), "", "a picked no-outline is kept")
  assertEqual(S.FontFlags("THICKOUTLINE"), "THICKOUTLINE", "a picked flag as is")
  assertEqual(S.HudFontSize(0), 12, "a zero size")
  assertEqual(S.HudFontSize("x"), 12, "a size that is not a number")
  assertEqual(S.HudFontSize(nil), 12, "no size")
  assertEqual(S.HudFontSize(14), 14, "a positive size, unscaled")
end)

test("parity: the degraded facade draws today's edge, and the file-load markup still builds", function()
  -- Shell routes to core/CoreSetup.lua's pre-library NS.ApplySkin, so a degraded window wears the
  -- edge it always wore; every other painting name is a no-op that never raises. The markup this
  -- addon builds once at FILE LOAD (the sort arrows, modules/BrowserTable.lua and
  -- modules/HoldingsTab.lua; the AH price ticks, settings/Panel.lua) is built from a tint the
  -- facade answers once the surfaces move to tokens, so it is built here from the degraded answer.
  local S = degradedNS.Skin
  local shelled
  local apply = degradedNS.ApplySkin
  degradedNS.ApplySkin = function(f) shelled = f end
  local frame = {}
  local ok, err = pcall(S.Shell, frame)
  degradedNS.ApplySkin = apply
  assertTrue(ok, "the degraded Shell raised: " .. tostring(err))
  assertTrue(shelled == frame, "the degraded Shell did not route to NS.ApplySkin")
  for _, name in ipairs({ "Button", "Tab", "ListRow", "MenuFrame", "Strip", "Divider", "Footer" }) do
    local fine, why = pcall(S[name], frame, {})
    assertTrue(fine, "the degraded " .. name .. " raised: " .. tostring(why))
  end
  local r, g, b = S.Color("title.text")
  assertTrue(r == 1 and g == 0.82 and b == 0, "the degraded title color is not today's gold")
  for _, args in ipairs({
    { "sort-up", "Interface\\Buttons\\Arrow-Up-Up", 0 },
    { "sort-down", "Interface\\Buttons\\Arrow-Down-Up", 0 },
    { "circle-check", "Interface\\RaidFrame\\ReadyCheck-Ready", 16 },
    { "ban", "Interface\\RaidFrame\\ReadyCheck-NotReady", 16 },
  }) do
    local markup = degradedNS.IconMarkup(args[1], args[2], args[3], r, g, b)
    assertTrue(type(markup) == "string" and markup ~= "", args[1] .. " markup did not build degraded")
  end
  assertTrue(degradedNS.BrowserTable ~= nil and degradedNS.HoldingsTab ~= nil and degradedNS.Panel ~= nil,
    "the degraded load did not finish the files that build markup at load")
end)

-- ── Call-time seams: Launcher, Charts, Tooltip, TooltipBlock, Stepper, Export, IconBrowser (LH-68) ──────────────
--
-- Six of these seven majors are read through a call-time LibStub seam with no stub table: the
-- absent arm is a nil branch at the read, not a mirror. For those the case lists the members the
-- addon reaches (the grep is on the line above each list), asserts every one is a function or a
-- value on the live major, and asserts the degraded load took the nil branch without raising.
-- IconBrowser alone publishes a stub table (NS.IconBrowserLib), so it gets the by-name form.

local function assertLiveMembers(major, members)
  local live = T.mocks.LibStub(major, true)
  assertTrue(type(live) == "table", major .. " is vendored and loaded")
  for _, m in ipairs(members) do
    assertTrue(live[m] ~= nil, major .. "." .. m .. " is reached by the addon but absent on the live major")
  end
  return live
end

test("parity: the Launcher seam reaches New on the live major, and the degraded load has no launcher", function()
  -- members from: grep -oE "Launcher[.:][A-Za-z_]+" core/LauncherSetup.lua
  local live = assertLiveMembers("LibKa0s-Launcher-1.0", { "New" })
  assertEqual(type(live.New), "function")
  -- core/LauncherSetup.lua's degraded exit publishes nil, and OnInitialize registers behind `if NS.Launcher`.
  assertEqual(degradedNS.Launcher, nil, "the degraded load built a launcher it has no library for")
  assertTrue(degradedNS.LAUNCHER_ICON ~= nil, "the degraded load did not finish core/LauncherSetup.lua")
end)

test("parity: the Charts seam reaches the members Insights calls, and the degraded load publishes nil", function()
  -- members from: grep -rhoE "(_chartsLib|Charts|charts\(\))[.:][A-Za-z_]+" core modules settings
  local live = assertLiveMembers("LibKa0s-Charts-1.0", { "New", "K", "OTHER", "StackSegments", "fitFontSize", "StripSlots" })
  for _, fn in ipairs({ "New", "StackSegments", "fitFontSize", "StripSlots" }) do
    assertEqual(type(live[fn]), "function", "Charts." .. fn)
  end
  assertEqual(type(live.K.SECTION_GAP), "number", "Charts.K.SECTION_GAP (modules/Analytics.lua)")
  -- modules/AnalyticsCharts.lua publishes the resolved major; every reader asks it before use.
  assertTrue(degradedNS.Analytics ~= nil, "the degraded load did not publish NS.Analytics")
  assertEqual(degradedNS.Analytics._chartsLib, nil, "the degraded load holds a charts library it does not have")
end)

test("parity: the Tooltip seam reaches its four members live, and the degraded placers take the nil branch", function()
  -- members from: grep -oE "Tip[.:][A-Za-z_]+" core/Compat.lua modules/FarmPanel.lua
  local live = assertLiveMembers("LibKa0s-Tooltip-1.0", { "PlaceOr", "FollowGrowth", "HideFor", "SetGroup" })
  for _, fn in ipairs({ "PlaceOr", "FollowGrowth", "HideFor", "SetGroup" }) do
    assertEqual(type(live[fn]), "function", "Tooltip." .. fn)
  end
  -- core/Compat.lua's lib() answers nil with no major: PlaceTooltip attaches above the owner and
  -- HideTooltipFor checks the owner itself. Neither raises.
  local owner = degradedMocks.CreateFrame("Frame")
  local ok, err = pcall(degradedNS.Compat.PlaceTooltip, owner)
  assertTrue(ok, "the degraded PlaceTooltip raised: " .. tostring(err))
  ok, err = pcall(degradedNS.Compat.HideTooltipFor, owner)
  assertTrue(ok, "the degraded HideTooltipFor raised: " .. tostring(err))
end)

test("parity: the TooltipBlock seam reaches its members live, and the degraded load draws no block", function()
  -- members from: grep -oE "(TB|TipBlock)[.:][A-Za-z_]+" modules/HoldingsTip.lua core/LauncherSetup.lua
  local members = { "NewBlock", "HookType", "ItemID", "CurrencyID", "IsComparison", "LeftLine", "Writable", "ShownItemID" }
  local live = assertLiveMembers("LibKa0s-TooltipBlock-1.0", members)
  for _, fn in ipairs(members) do assertEqual(type(live[fn]), "function", "TooltipBlock." .. fn) end
  assertTrue(degradedNS.HoldingsTip ~= nil, "the degraded load did not finish modules/HoldingsTip.lua")
  assertEqual(degradedNS.HoldingsTip.block, nil, "the degraded load built a holdings block with no major")
end)

test("parity: the Stepper seam reaches its members live, and the degraded load answers no stepper", function()
  -- members from: grep -oE "(Stepper|A)[.:][A-Z][A-Za-z]+" core/LifecycleSetup.lua
  local live = assertLiveMembers("LibKa0s-Stepper-1.0", { "New", "WhenIdle", "Announce" })
  for _, fn in ipairs({ "New", "WhenIdle" }) do assertEqual(type(live[fn]), "function", "Stepper." .. fn) end
  for _, fn in ipairs({ "Host", "Unhost" }) do assertEqual(type(live.Announce[fn]), "function", "Stepper.Announce." .. fn) end
  -- The members the callers use on the handle NS.NewStepper answers (modules/Analytics.lua, BrowserViews.lua).
  -- from: grep -rhoiE "stepper[.:][A-Z][A-Za-z]+" modules
  local s = NS.NewStepper({ name = "LootHistory.ParityCase", step = function() return true end })
  for _, fn in ipairs({ "Start", "Cancel", "IsRunning" }) do assertEqual(type(s[fn]), "function", "a stepper's " .. fn) end
  -- Without the major every seam answers its nil branch: the caller does the work at once.
  assertEqual(degradedNS.NewStepper({ name = "x", step = function() end }), nil, "the degraded NewStepper")
  assertEqual(degradedNS.WhenIdle("x", function() end), false, "the degraded WhenIdle")
  assertEqual(degradedNS.AnnounceHost(), false, "the degraded AnnounceHost")
  assertEqual(degradedNS.AnnounceUnhost(), false, "the degraded AnnounceUnhost")
end)

test("parity: the Export seam reaches Serialize and Window live, and the degraded load answers nil", function()
  -- members from: grep -hoE "\bX[.:][A-Za-z]+" core/WidgetsSetup.lua modules/Export.lua
  local live = assertLiveMembers("LibKa0s-Export-1.0", { "Serialize", "Window" })
  for _, fn in ipairs({ "Serialize", "Window" }) do assertEqual(type(live[fn]), "function", "Export." .. fn) end
  -- The handle's members modules/Export.lua calls; building it makes no frame until the first Open.
  local handle = NS.Export:Handle()
  for _, fn in ipairs({ "Open", "Hide", "Refresh", "GetFrame", "GetCopyWindow" }) do assertEqual(type(handle[fn]), "function", "the export window's " .. fn) end
  assertEqual(degradedNS.ExportLib(), nil, "the degraded ExportLib")
  assertEqual(degradedNS.ExportWindow(), nil, "the degraded ExportWindow")
  assertEqual(degradedNS.Export._serialize({ title = "x", columns = {}, rows = {} }, "csv"), nil,
    "the degraded serializer")
end)

test("parity: the IconBrowser stub carries every LibKa0s-IconBrowser-1.0 member the addon calls", function()
  -- members from: grep -rhoE "IB[.:](New|IsGlyph|ValidColor|Tint|ColorFrom)" core modules settings
  -- core/IconBrowserSetup.lua publishes the resolved major, or its stub, as NS.IconBrowserLib.
  T.assertSurfaceParity(degradedNS.IconBrowserLib, "LibKa0s-IconBrowser-1.0", {
    -- Live-only on purpose. `New` is the browser itself: the stub has none, so settings/PanelTooltip.lua
    -- draws the icon buttons disabled with NS.LIBKA0S_MISSING. The rest have no call site here:
    -- `grep -rnE "IB[.:](ValidFileId|Resolve|Lease|MacroIcons|STRINGS|Sources)" core modules settings`
    -- finds none of them, and the browser's own constants are read only inside the library:
    -- `grep -rnwE "BUILTIN_TABS|FALLBACK_ICON|GLYPH_LABELS|SKIN_TOKENS|WOWHEAD_ICONS" core modules settings`
    -- finds nothing. A member the major adds later fails this case until the addon decides.
    "New", "ValidFileId", "Resolve", "Lease", "MacroIcons", "Sources", "STRINGS",
    "BUILTIN_TABS", "FALLBACK_ICON", "GLYPH_LABELS", "SKIN_TOKENS", "WOWHEAD_ICONS",
  })
end)
