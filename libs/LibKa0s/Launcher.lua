-- LibKa0s-Launcher-1.0 — the minimap button and the broker plugin, as ONE object registered twice.
--
-- ── WHY THIS EXISTS ──────────────────────────────────────────────────────────────────────────
--
-- `launcher-§1` makes a launcher mandatory for every Ka0s addon, and it is the surface on which
-- the collection is most visibly one collection: eleven buttons around one minimap, each wearing
-- its own logo, each answering a click the same way. The wiring underneath is identical in all
-- eleven — one LibDataBroker-1.1 object of `type = "launcher"`, handed to LibDBIcon-1.0, one
-- OnClick, one `minimap` table in the global store — and every line of it is the kind of thing
-- that gets written eleven times in eleven spellings and then drifts on the first behavior change.
-- That is anti-pattern #81, and it is what this module exists to make impossible.
--
-- The HOST supplies what is genuinely its own: its folder name, its logo, how its settings panel
-- opens, and the accessor-and-toggle pairs for the states it has (enabled, locked, test mode, its
-- primary window). The library owns the rest: since minor 4 the left button opens the settings
-- panel on every addon and the right button opens one context menu of those toggles (launcher-§2).
--
-- ── WHAT IT DELIBERATELY DOES NOT OWN ────────────────────────────────────────────────────────
--
-- **The inversion.** `launcher-§3` stores the button's visibility as LibDBIcon's OWN `hide`
-- boolean, and the Master-controls row says *shown*. The row is emitted by
-- `LibKa0s-Options-1.0`'s `MasterControls` composer (`minimapPath`, compose minor 7) and its
-- get/set invert at the HOST's single write seam (options-ui-§1), which is the same seam every
-- other row writes through. This module offers `SetShown` / `IsShown` for that seam to call; it
-- never reaches into a settings store and never registers a row.
--
-- **The scope.** The `minimap` table is `db.global.minimap` and the standard fixes it there for
-- two stated reasons — a profile switch must not move a player's buttons, and options-ui-§12's
-- *Reset all settings*, a profile reset by definition, must not un-hide a button the player hid.
-- The host hands the table in; this module does not know what a profile is.
--
-- ── NEITHER BROKER LIBRARY IS A DEPENDENCY ───────────────────────────────────────────────────
--
-- LibDataBroker-1.1 and LibDBIcon-1.0 are resolved with `LibStub(..., true)` at REGISTER time, not
-- at load, and a host that has neither gets a launcher that reports itself absent rather than one
-- that raises. That is the same bargain LibSharedMedia strikes in `Media.lua` and AceGUI-3.0 in
-- `Options.lua`: the library is vendored into eleven addons whose `libs/` folders are not
-- identical, and a hard dependency here would take the whole module out — or worse, take the host
-- out — over a library that is genuinely optional to everything but the button itself.
--
-- Call time rather than load time is deliberate too. `LibKa0s.xml` is one entry in a TOC's
-- `# Libraries` block and the broker libraries are others; nothing fixes their relative order, and
-- a lookup taken at load would answer `nil` for a host that happens to list LibKa0s first.
--
-- Depends on LibStub and LibKa0s-Core-1.0, and on no addon framework. No Core member is called —
-- the gate is there so that a host holding a partial payload gets every module absent rather than
-- a working half, and "is LibKa0s here?" stays one question.
--
-- Minor 6: the status tooltip follows the host's skin (cause L1 of Ka0sAddonsCommonTasks
-- docs/2026-11-01-FULL_SKINNING). LibKa0s-Skin-1.0 is optional and resolved on every show, like the
-- broker libraries; a host that is no owner of it draws what minor 5 drew, call for call.
--
-- Minor 7 (SG-L1): the menu gains Sim mode (a toggle, for a host with a simulation) and Open
-- settings (on every host, never grayed), and every row follows one rule: a toggle is a checkbox
-- whose tick is asked live, an action is a plain button, and a gated row grays the same way
-- whichever kind it is, the note in its label.
--
-- Minor 10 (QFE-LK2): `lib:New`'s descriptor checks move to the file-local `checkDescriptor`, so no
-- function is over CCN 15 (releasing.md's tag gate). No behavior change: the same checks, in the same
-- order, raising the same messages at the host's line.
--
-- Minor 11 (LK-92B of Ka0sAddonsCommonTasks docs/2026-11-16-LIBKA0S_ISSUES_75_PLUS, LibKa0s#92;
-- WowAddonStandards launcher-§7 and standalone-windows, *Tooltip placement*): the minimap button's
-- tooltip opens toward the screen's center, TIP_GAP off the button, through LibKa0s-Tooltip-1.0's
-- PlaceLauncher, where LibDBIcon's own `getAnchors` put it flush. LibDBIcon is not patched: it owns
-- its tooltip at ANCHOR_NONE, points it, then calls our OnTooltipShow, and the tooltip is re-placed at
-- the end of that call, only when it is LibDBIcon's own tooltip owned by THIS addon's button. A broker
-- display's tooltip and the addon compartment's keep their anchors.
-- Also minor 11 (LK-86, LibKa0s#86): New registers `d.openSettings` as the addon's settings opener in
-- Core's registry (Core minor 18), so every library window's settings mark opens it. No instance
-- member is added.
-- Also minor 11 (LK-81, LibKa0s#81): an optional descriptor field, `extraEntries`, adds at most two of
-- the host's own rows to the options menu, after the last toggle and before Open settings, under the
-- minor 7 row rule. Checked once, at New. One consumer (Ka0s Skill Master's Journal), built by the
-- owner's ruling of 2026-11-16 (docs/api/Launcher/version-11-docs.md). No instance member is added.

local core = LibStub and LibStub("LibKa0s-Core-1.0", true)
local NEEDS_CORE = 1
if not core or (core.MINOR or 0) < NEEDS_CORE then return end   -- no NewLibrary; module absent

local MAJOR, MINOR = "LibKa0s-Launcher-1.0", 12
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

lib.MAJOR, lib.MINOR = MAJOR, MINOR

-- Which version of each FILE in this major is actually live, so version skew is discoverable at
-- runtime rather than by reading source. See docs/releasing.md.
lib.MODULES = lib.MODULES or {}
lib.MODULES.Launcher = MINOR

local floor = math.floor

-- The two libraries the launcher sits on, by their LibStub majors. Named here rather than inline
-- so the one place a reader has to look to answer "what does this need?" is the top of the file.
local LDB_MAJOR  = "LibDataBroker-1.1"
local ICON_MAJOR = "LibDBIcon-1.0"
-- Optional too, and the tooltip's only reason to ask (minor 6).
local SKIN_MAJOR = "LibKa0s-Skin-1.0"

-- Every user-visible string this module can emit. A literal table, as every other major's is: the
-- library carries no locale, and a host that wants its own words passes `d.L` keyed to these.
--
-- UNTAGGED since minor 2. Every line goes out through the host's printer (makeEmit), which carries
-- the host's own tag, so a library tag here read as two tags in chat. The `%s` is still the addon's
-- folder name, so the chat-frame fallback still says whose launcher it is. The keys are unchanged,
-- so a host's `d.L` override keeps working.
lib.STRINGS = {
  NO_BROKER    = "%s: LibDataBroker-1.1 is missing, so there is no launcher.",
  NO_ICON      = "%s: LibDBIcon-1.0 is missing, so there is no minimap button. "
              .. "A broker display will still show the plugin.",
  NO_MINIMAP   = "%s: the launcher descriptor's `minimap` did not answer a table, so "
              .. "LibDBIcon has nowhere to keep the button's position.",
  CLICK_FAILED = "%s: the launcher's %s-click raised: %s",

  -- The status tooltip (minor 3, launcher-§1). Every word of it is here so a host's `d.L` can
  -- reach it; a color is the code's (GREEN, RED and the skin's tokens), never a string's.
  TOOLTIP_TITLE_VERSION = "%s  v%s",
  TOOLTIP_ENABLED       = "Enabled: %s",
  TOOLTIP_LOCKED        = "Locked: %s",
  TOOLTIP_TEST_MODE     = "Test mode: %s",
  TOOLTIP_YES           = "Yes",
  TOOLTIP_NO            = "No",
  TOOLTIP_ON            = "On",
  TOOLTIP_OFF           = "Off",
  TOOLTIP_LEFT          = "Left-click: %s",
  TOOLTIP_RIGHT         = "Right-click: %s",
  TOOLTIP_OPEN_SETTINGS = "Open settings",
  -- Minor 4 (launcher-§2, v2.67.0): the hints are fixed. `TOOLTIP_LEFT_DEFAULT`,
  -- `TOOLTIP_DISABLED_HINT` and `TOOLTIP_DISABLED_BARE` described the retired left-click rungs and
  -- are gone; a host `d.L` still carrying them is read by nothing.
  TOOLTIP_OPTIONS_MENU  = "Options menu",

  -- The right-click options menu (minor 4, launcher-§2). The title is the plain-text label, so it
  -- has no key. A grayed entry reads `<entry> (<note>)`, the note in its label rather than in a
  -- tooltip, because the client does not run a disabled button's motion scripts by default and a
  -- note in a tooltip nobody can raise is no note.
  MENU_ENABLED          = "Enabled",
  MENU_LOCKED           = "Locked",
  MENU_TEST_MODE        = "Test mode",
  MENU_SHOW_WINDOW      = "Show window",
  MENU_NEEDS_ENABLE     = "enable the addon first",
  MENU_GRAYED           = "%s (%s)",
  MENU_SKIN             = "Open skin selector",
  MENU_SIM_MODE         = "Sim mode",
  MENU_SETTINGS         = "Open settings",
  MENU_FAILED           = "%s: the launcher menu's %s entry raised: %s",
}

-- The status values' two colors (launcher-§1), which are `gtip.on` and `gtip.off` under Ka0s Default.
local GREEN, RED, RESET = "|cFF00FF00", "|cFFFF0000", "|r"

--- The tooltip's palette for a host with no skin (minor 6): the words' two colors and no line color,
--- so the client's stands.
local PLAIN = { on = GREEN, off = RED }

--- A color token as the escape a status word opens with; `fallback` for a token this Skin lacks.
local function escapeOf(c, fallback)
  if type(c) ~= "table" or not (c[1] and c[2] and c[3]) then return fallback end
  local function byte(v) return floor(v * 255 + 0.5) end
  return ("|cFF%02X%02X%02X"):format(byte(c[1]), byte(c[2]), byte(c[3]))
end

--- The options menu's entries (minor 4, launcher-§2), in the one order the standard allows. Each
--- is drawn only where the descriptor passes BOTH its accessor (`get`) and its toggle (`set`).
--- `gated` entries drive features, which refuse while the addon is disabled (slash-commands-§7),
--- so they are grayed then; Enabled is the off switch and must work in the off state.
local ENTRIES = {
  { key = "MENU_ENABLED",     get = "isEnabled",     set = "setEnabled",     gated = false },
  { key = "MENU_LOCKED",      get = "isLocked",      set = "toggleLock",     gated = true  },
  { key = "MENU_TEST_MODE",   get = "isTestMode",    set = "toggleTestMode", gated = true  },
  { key = "MENU_SIM_MODE",    get = "isSimMode",     set = "toggleSim",      gated = true  },
  { key = "MENU_SHOW_WINDOW", get = "isWindowShown", set = "toggleWindow",   gated = true  },
}

--- The most rows a host may add to the options menu through `extraEntries` (minor 11, LibKa0s#81).
--- Two: Ka0s Skill Master's Journal needs one, and the menu is a short list of the addon's states,
--- not a second slash help. A third raises at New.
local MAX_EXTRAS = 2

--- Whether a `clients` declaration (what `LibKa0s-Compat-1.0`'s `ForClient` takes) includes this
--- client. None is every client, and a payload without Compat gates nothing.
local function forClient(clients)
  if clients == nil then return true end
  local compat = LibStub and LibStub("LibKa0s-Compat-1.0", true)
  if not (compat and compat.ForClient) then return true end
  return compat.ForClient(clients)
end

--- Whether the menu entry named `field` (a descriptor toggle's name, or `openSkinPicker`) is for this
--- client (minor 8). `d.entryClients[field]` is the value `LibKa0s-Compat-1.0`'s `ForClient` takes;
--- an entry with none is for every client, and a payload without Compat gates nothing. An entry the
--- client is not in is not built, so the menu has no row, checkbox or action for it.
local function entryForClient(d, field)
  local map = d.entryClients
  return forClient(type(map) == "table" and map[field] or nil)
end

--- One tooltip line, in `c` (a color token) or, with none, the client's color.
local function addLine(tt, line, c)
  if c then return tt:AddLine(line, c[1], c[2], c[3]) end
  tt:AddLine(line)
end

--- The host's own printer, or the chat frame. Same shape every other major uses.
local function makeEmit(d)
  if type(d.print) == "function" then return d.print end
  return function(line)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(line) end
  end
end

--- Resolve `d.minimap`, which may be the table itself or a function answering it.
---
--- A FUNCTION is the shape a host normally passes, and the reason is ordering: `db.global.minimap`
--- does not exist when the host builds its descriptor at file load, and a table captured then is a
--- table AceDB later replaces. Reading it at Register time through a closure is what keeps the
--- object LibDBIcon holds and the table the settings row writes the same table.
local function minimapTable(d)
  local t = d.minimap
  if type(t) == "function" then t = t() end
  return type(t) == "table" and t or nil
end

--- What is wrong with `extraEntries[i]`, or nil (minor 11). The label is a plain string, the host's
--- own words: no lib.STRINGS key, no function.
local function extraProblem(i, e, compat)
  local at = "extraEntries[" .. i .. "]"
  if type(e) ~= "table" then return at .. " must be a table" end
  if type(e.label) ~= "string" or e.label == "" then return at .. ".label must be a non-empty string" end
  if type(e.onClick) ~= "function" then return at .. ".onClick must be a function" end
  if e.checked ~= nil and type(e.checked) ~= "function" then return at .. ".checked must be nil or a function" end
  if e.gated ~= nil and type(e.gated) ~= "boolean" then return at .. ".gated must be nil or a boolean" end
  if e.clients ~= nil and compat and compat.ForClient then
    local ok, err = pcall(compat.ForClient, e.clients)
    if not ok then return at .. ".clients has invalid clients: " .. tostring(err) end
  end
  return nil
end

--- What is wrong with the `extraEntries` field as a whole, or nil (minor 11).
local function extrasProblem(list, compat)
  if list == nil then return nil end
  if type(list) ~= "table" then return "extraEntries must be a list of entries" end
  if #list > MAX_EXTRAS then
    return ("extraEntries holds at most %d entries, not %d"):format(MAX_EXTRAS, #list)
  end
  for i = 1, #list do
    local problem = extraProblem(i, list[i], compat)
    if problem then return problem end
  end
  return nil
end

--- The checked `extraEntries`, copied at New (minor 11), so a later edit of the host's table cannot
--- put an unchecked row in the menu. `gated` is resolved here: true unless the host said false.
local function copyExtras(list)
  local out = {}
  if type(list) ~= "table" then return out end
  for i = 1, #list do
    local e = list[i]
    out[i] = { label = e.label, checked = e.checked, onClick = e.onClick,
      gated = e.gated ~= false, clients = e.clients }
  end
  return out
end

--- The descriptor's checks, run by New before it builds anything (minor 10: lifted out of New so
--- no function is over CCN 15; the checks and their messages are unchanged). Level 3 is New's
--- caller, so every error still names the host's line, as New's level 2 did.
local function checkDescriptor(d)
  if type(d.name) ~= "string" or d.name == "" then
    error(MAJOR .. ":New requires descriptor.name — the addon's FOLDER name, e.g. \"BankLedger\"", 3)
  end
  if type(d.icon) ~= "string" or d.icon == "" then
    error(MAJOR .. ":New requires descriptor.icon — the addon's own logo path", 3)
  end
  if type(d.openSettings) ~= "function" then
    error(MAJOR .. ":New requires descriptor.openSettings — left-click ALWAYS opens the panel", 3)
  end

  -- Minor 9: an `entryClients` token is checked once, here, so a typo raises at the host's
  -- registration naming the entry, not when the menu first opens.
  local compat = LibStub and LibStub("LibKa0s-Compat-1.0", true)
  if compat and compat.ForClient and type(d.entryClients) == "table" then
    for field, clients in pairs(d.entryClients) do
      local ok, err = pcall(compat.ForClient, clients)
      if not ok then
        error(MAJOR .. ":New: entryClients." .. tostring(field) .. " has invalid clients: " .. tostring(err), 3)
      end
    end
  end

  -- Minor 11: `extraEntries` is checked once, here, for the same reason.
  local problem = extrasProblem(d.extraEntries, compat)
  if problem then error(MAJOR .. ":New: " .. problem, 3) end
end

--- Minor 11 (LibKa0s#86): `d.openSettings` becomes the addon's settings opener in Core's registry
--- (Core minor 18), keyed by `d.name`, the addon's folder, which is every library window's
--- `addonName`; also by `d.owner` where the host names a different skin owner. Every library window's
--- settings mark asks there, so it opens what the left click opens. Guarded: an older Core has no
--- registry and nothing is recorded. The launcher instance gains no member.
local function registerOpener(d)
  local core1 = LibStub and LibStub("LibKa0s-Core-1.0", true)
  if not (core1 and type(core1.RegisterSettingsOpener) == "function") then return end
  local function open() return d.openSettings("LeftButton") end
  core1.RegisterSettingsOpener(d.name, open)
  if type(d.owner) == "string" and d.owner ~= d.name then core1.RegisterSettingsOpener(d.owner, open) end
end

--- The descriptor documented, then checked.
---
---   name           string    REQUIRED. The addon's FOLDER name, used for BOTH registrations.
---                            Not cosmetic: LibDBIcon keys the button's saved position by it, so
---                            a second spelling loses the angle the player dragged the button to
---                            and labels the broker plugin with the other name (launcher-§1).
---   icon           string    REQUIRED. The addon's own logo — the same file the TOC's
---                            `## IconTexture` names, `media/logos/<addon>.logo.128.tga`
---                            (launcher-§4). Never a Blizzard path and never a numeric file id.
---   label          string    optional. What a broker display labels the plugin, the tooltip's
---                            title and the options menu's title. Defaults to `name`.
---   minimap        table|fn  REQUIRED. LibDBIcon's own table, `db.global.minimap`
---                            (launcher-§3), or a function answering it. A function is the usual
---                            shape — see minimapTable above.
---   openSettings   function  REQUIRED. Opens the addon's settings panel. Since minor 4 the LEFT
---                            click calls it, on every addon and in either state (launcher-§2); so
---                            does the right click on a client with no context-menu API.
---   isEnabled      function  optional, since minor 2. Whether the addon is enabled. The tooltip's
---                            Enabled line (minor 3), the menu's Enabled checkbox with
---                            `setEnabled`, and, while it answers false, the menu's other entries
---                            are grayed (minor 4). Asked on every show and every open, never
---                            cached. A host without it is always enabled.
---   setEnabled     function  optional, since minor 4. setEnabled(bool) — the addon's own
---                            enable/disable path, the one `/<slash> enable|disable` writes. With
---                            `isEnabled`, the menu draws the Enabled entry.
---   isLocked       function  optional, since minor 3. Where the addon has a lock: answers whether
---                            it is locked. Draws `Locked: Yes|No` in the tooltip, and with
---                            `toggleLock` the menu's Locked entry (minor 4).
---   toggleLock     function  optional, since minor 4. The addon's own lock/unlock toggle.
---   isTestMode     function  optional, since minor 3. Where the addon has a test mode: answers
---                            whether it is on. Draws `Test mode: On|Off` in the tooltip, and with
---                            `toggleTestMode` the menu's Test mode entry (minor 4).
---   toggleTestMode function  optional, since minor 4. The addon's own test-mode toggle.
---   isSimMode      function  optional, since minor 7. Where the addon has a simulation: answers
---                            whether it is running. With `toggleSim`, the menu's Sim mode entry.
---   toggleSim      function  optional, since minor 7. The addon's own sim toggle (the act of its
---                            `/<slash> sim` verb).
---   isWindowShown  function  optional, since minor 4. Where the addon has a primary window:
---                            answers whether it is shown. With `toggleWindow`, the menu's Show
---                            window entry.
---   toggleWindow   function  optional, since minor 4. The primary window's own toggle.
---   onTooltipShow  function  optional. Since minor 3 it is NOT the LDB object's hook: the
---                            library always draws the status tooltip and calls this once per
---                            show, handed the tooltip, to APPEND the addon's own lines between
---                            the status block and the click hints. It draws no title, version,
---                            status line or click hint of its own (launcher-§1).
---   version        str|fn    optional, since minor 3. The addon's version, drawn after the
---                            label in the tooltip's title. A leading `v` is not doubled.
---   print          function  optional. Where this module's own reports go. Defaults to the chat
---                            frame.
---   debug          function  optional. debug(tag, message) — the host's log seam, called with
---                            the tag "Launcher".
---   debugAtEnable  function  optional, since minor 5. debugAtEnable(tag, message) — where the
---                            STATE lines go (a broker library absent, no minimap table,
---                            registered): the console's `D.DebugAtEnable`, which holds a line
---                            written while logging is off and writes it when logging is turned
---                            on. Register runs at OnEnable, when the session-only flag is always
---                            off, so through `debug` these lines never land (debug-logging-§8).
---                            Absent, they go to `debug`, as before minor 5. Events (shown,
---                            hidden, a refusal, a raise) always go to `debug`.
---   owner          string    optional, since minor 6. The LibKa0s-Skin-1.0 owner the tooltip
---                            reads. Defaults to `name`, which is what every addon registers its
---                            skin under, so a host passes this only where the two differ.
---   openSkinPicker function  optional, since minor 6 (SF-F2). Opens the addon's skin picker (the
---                            act of its `/<slash> skin` verb). With it, and while `owner` is a
---                            registered skin owner, the menu ends with "Open skin selector".
---   entryClients   table     optional, since minor 8 (WFP-LK-04). Keyed by a menu entry's toggle name
---                            (setEnabled, toggleLock, toggleTestMode, toggleSim, toggleWindow) or
---                            `openSkinPicker`; each value is what LibKa0s-Compat-1.0's ForClient takes
---                            (nil or "both", or an array of "retail" / "forever"). An entry the running
---                            client is not in is not built. No declaration means every client.
---   extraEntries   table     optional, since minor 11 (LK-81, LibKa0s#81). At most MAX_EXTRAS (2) of the
---                            host's own menu rows, drawn after the last toggle and before Open settings,
---                            in declared order: { { label, onClick, checked, gated, clients }, ... }.
---                            `label` (a plain, non-empty string, the host's own words) and `onClick`
---                            (called with no argument) are required. `checked` (a function) makes the
---                            row a checkbox whose tick is asked live; without it the row is a plain
---                            button. `gated` (default true) grays the row while the addon is disabled.
---                            `clients` is what ForClient takes, for this row alone. Each row is a
---                            secondary window or action the addon already has a slash verb for
---                            (launcher-§2). Checked and copied at New; the instance gains no member.
---   L              table     optional. Locale override, keyed to lib.STRINGS.
---
--- RETIRED at minor 4, with launcher-§2's left-click rungs, and ignored if passed (no error):
--- `onClick` and `leftClickLabel` (the left button opens the settings panel now), and
--- `disabledLine` and `slash`, which served only the retired disabled left-click refusal and its
--- tooltip hint. Minor 2's rule that `isEnabled` needs a `disabledLine` goes with them.
---
--- @return table  the launcher instance
function lib.New(_, d)
  d = type(d) == "table" and d or {}
  checkDescriptor(d)

  local strings = type(d.L) == "table" and d.L or nil
  local emit    = makeEmit(d)
  local name    = d.name
  local extras  = copyExtras(d.extraEntries)
  registerOpener(d)

  local Lb = {}
  local object          -- the ONE LibDataBroker object, or nil until Register succeeds
  local iconLib         -- LibDBIcon-1.0, once resolved
  local minimap         -- the table LibDBIcon was handed, so IsShown reads what it writes

  --- One user-visible string, host override first.
  ---
  --- rawget, NOT a plain index: every Ka0s host's locale table answers an unknown key WITH THE
  --- KEY (anti-patterns #2), so a plain index would accept that synthesized string for every key
  --- and these strings would become unreachable. The same guard DebugLog.lua and Slash.lua carry,
  --- and for the same shipped defect.
  local function text(key)
    local v = strings and rawget(strings, key)
    if type(v) == "string" then return v end
    return lib.STRINGS[key]
  end

  local function log(message)
    if type(d.debug) == "function" then d.debug("Launcher", message) end
  end

  --- A state line (minor 5): held for the enable edge where the host wired the queue.
  local function logState(message)
    if type(d.debugAtEnable) == "function" then return d.debugAtEnable("Launcher", message) end
    log(message)
  end

  --- A missing-library notice, printed ONCE per instance. Register is callable from OnInitialize
  --- and again from login, and a Register that fails reaches its notice again each time; one
  --- missing library is one line in chat, not one per call. The debug log still hears every call.
  local noticed = {}
  local function notice(key)
    if noticed[key] then return end
    noticed[key] = true
    emit(text(key):format(name))
  end

  --- One descriptor accessor, asked now and never cached, and never allowed to raise into the
  --- client's hover or menu dispatch. A raise is heard by the debug seam and answers nil; nothing
  --- goes to chat, because a hover repeats and a chat line per hover is noise.
  local function ask(fn, what)
    if type(fn) ~= "function" then return fn end
    local ok, v = pcall(fn)
    if ok then return v end
    log(what .. " raised: " .. tostring(v))
    return nil
  end

  --- Whether the addon is enabled, read now. A host with no `isEnabled` is always enabled.
  local function enabledNow(what)
    if type(d.isEnabled) ~= "function" then return true end
    return ask(d.isEnabled, what) and true or false
  end

  --- The tooltip's colors, read on this show so a skin switch reaches the next hover. The Scope
  --- does not apply: this is no settings page, so "Ignore settings panel" leaves it skinned. A
  --- name that is no skin owner reads PLAIN, not Ka0s Default, as every factory taking an owner does.
  local function readPalette()
    local Skin = LibStub and LibStub(SKIN_MAJOR, true)
    local owner = d.owner or name
    if not Skin or not Skin:IsOwner(owner) then return PLAIN end
    return {
      title = Skin:Token(owner, "gtip.title"), line = Skin:Token(owner, "gtip.line"),
      on = escapeOf(Skin:Token(owner, "gtip.on"), GREEN),
      off = escapeOf(Skin:Token(owner, "gtip.off"), RED),
    }
  end

  --- A status value in the palette's on color when true and its off color when false.
  local function status(pal, flag, yes, no)
    return (flag and pal.on or pal.off) .. text(flag and yes or no) .. RESET
  end

  --- `<label>  v<version>`, or the label alone where no version answers.
  local function titleLine()
    local label = d.label or name
    local v = ask(d.version, "tooltip: version")
    if v == nil or v == "" then return label end
    return text("TOOLTIP_TITLE_VERSION"):format(label, (tostring(v):gsub("^[vV]", "")))
  end

  --- THE TOOLTIP (minor 3, launcher-§1). Always the LDB object's `OnTooltipShow`, on every host,
  --- in one shape: title, Enabled, Locked and Test mode where the host has them, the host's own
  --- lines, then the two click hints. Every state is read on this show, so the tooltip cannot
  --- disagree with the panel, and it draws while the addon is disabled, which is when a player
  --- most needs to ask. Since minor 4 the hints are fixed: the left button opens the settings
  --- panel and the right one the options menu, in either state (launcher-§2). Since minor 6 the
  --- lines and the words take the host's skin; the frame stays the client's (skinning-§7), and the
  --- host's own lines are the host's to color.
  --- Re-place `tt` toward the screen's center (minor 11), when it is LibDBIcon's tooltip and its
  --- owner is this addon's minimap button: GetMinimapButton(name), else a button carrying this
  --- launcher's data object.
  local function placeOwnTooltip(tt)
    local icons = LibStub and LibStub(ICON_MAJOR, true)
    local Tip = LibStub and LibStub("LibKa0s-Tooltip-1.0", true)
    if not (icons and Tip and tt == icons.tooltip and type(tt.GetOwner) == "function") then return end
    local btn = tt:GetOwner()
    if type(btn) ~= "table" then return end
    local mine
    if type(icons.GetMinimapButton) == "function" then
      mine = icons:GetMinimapButton(name) == btn
    else
      mine = object ~= nil and btn.dataObject == object
    end
    if mine then Tip.PlaceLauncher(tt, btn) end
  end

  local function drawTooltip(tt)
    if type(tt) ~= "table" or type(tt.AddLine) ~= "function" then return end
    local enabled = enabledNow("tooltip: isEnabled")
    local pal = ask(readPalette, "tooltip: skin") or PLAIN
    addLine(tt, titleLine(), pal.title)
    addLine(tt, text("TOOLTIP_ENABLED"):format(status(pal, enabled, "TOOLTIP_YES", "TOOLTIP_NO")), pal.line)
    if type(d.isLocked) == "function" then
      local locked = ask(d.isLocked, "tooltip: isLocked")
      addLine(tt, text("TOOLTIP_LOCKED"):format(status(pal, locked, "TOOLTIP_YES", "TOOLTIP_NO")), pal.line)
    end
    if type(d.isTestMode) == "function" then
      local testMode = ask(d.isTestMode, "tooltip: isTestMode")
      addLine(tt, text("TOOLTIP_TEST_MODE"):format(status(pal, testMode, "TOOLTIP_ON", "TOOLTIP_OFF")), pal.line)
    end
    if type(d.onTooltipShow) == "function" then
      local ok, err = pcall(d.onTooltipShow, tt)
      if not ok then log("tooltip: onTooltipShow raised: " .. tostring(err)) end
    end
    addLine(tt, text("TOOLTIP_LEFT"):format(text("TOOLTIP_OPEN_SETTINGS")), pal.line)
    addLine(tt, text("TOOLTIP_RIGHT"):format(text("TOOLTIP_OPTIONS_MENU")), pal.line)
    placeOwnTooltip(tt)
  end

  --- The menu's response to a click: close. The next open reads every state afresh, which is
  --- simpler to trust than a refresh that re-reads checkmarks but not which entries are grayed.
  --- `MenuResponse` is the client's; where it is absent the menu takes its own default.
  local function closeMenu()
    local R = MenuResponse
    return type(R) == "table" and R.Close or nil
  end

  --- One entry clicked. Toggles through the HOST's own handler, once, so its refusals, combat
  --- rules and messages are the addon's (launcher-§2). A gated entry clicked while disabled (a
  --- client that ran the click despite the gray) calls nothing and writes nothing. pcall'd: this
  --- runs in the client's menu dispatch, where a raise is a red error box naming no addon.
  local function choose(entry)
    if entry.gated and not enabledNow("menu: isEnabled") then
      log("menu: " .. entry.set .. " refused while disabled")
      return closeMenu()
    end
    local ok, err
    if entry.set == "setEnabled" then
      ok, err = pcall(d.setEnabled, not enabledNow("menu: isEnabled"))
    else
      ok, err = pcall(d[entry.set])
    end
    if not ok then emit(text("MENU_FAILED"):format(name, text(entry.key), tostring(err))) end
    return closeMenu()
  end

  --- The entries this host supplies, in ENTRIES order: each needs both halves, the accessor and
  --- the toggle, since an entry for a state the addon does not have is as wrong as a missing one.
  local function suppliedEntries()
    local out = {}
    for _, entry in ipairs(ENTRIES) do
      if type(d[entry.get]) == "function" and type(d[entry.set]) == "function"
        and entryForClient(d, entry.set) then
        out[#out + 1] = entry
      end
    end
    return out
  end

  --- Whether the menu offers the skin selector (minor 6): the host passed `openSkinPicker` and its
  --- owner is a registered skin owner, asked on every open.
  local function skinEntry()
    if type(d.openSkinPicker) ~= "function" or not entryForClient(d, "openSkinPicker") then return false end
    local Skin = LibStub and LibStub(SKIN_MAJOR, true)
    return Skin ~= nil and type(Skin.IsOwner) == "function" and Skin:IsOwner(d.owner or name) and true or false
  end

  local function chooseSkin()
    local ok, err = pcall(d.openSkinPicker)
    if not ok then emit(text("MENU_FAILED"):format(name, text("MENU_SKIN"), tostring(err))) end
    return closeMenu()
  end

  --- A row's label, with the gray note when it is grayed.
  local function rowLabel(label, grayed)
    if grayed then return text("MENU_GRAYED"):format(label, text("MENU_NEEDS_ENABLE")) end
    return label
  end

  --- Gray a menu element the client handed back, where it can be grayed.
  local function grayOut(element, grayed)
    if grayed and type(element) == "table" and type(element.SetEnabled) == "function" then
      element:SetEnabled(false)
    end
  end

  --- One action row (a plain button) labeled `label`: Open settings, Open skin selector, or a host's
  --- extra row. `gated` rows gray while the addon is disabled, with the note in the label, exactly as
  --- a gated checkbox does.
  local function actionRow(root, label, gated, enabled, onClick)
    if type(root.CreateButton) ~= "function" then return end
    local grayed = gated and not enabled
    grayOut(root:CreateButton(rowLabel(label, grayed), onClick), grayed)
  end

  --- One of the host's extra rows clicked (minor 11): its own `onClick`, once, under the same gate
  --- and the same pcall as a built-in entry. A raise is MENU_FAILED, named by the row's label.
  local function chooseExtra(e)
    if e.gated and not enabledNow("menu: isEnabled") then
      log("menu: " .. e.label .. " refused while disabled")
      return closeMenu()
    end
    local ok, err = pcall(e.onClick)
    if not ok then emit(text("MENU_FAILED"):format(name, e.label, tostring(err))) end
    return closeMenu()
  end

  --- The host's extra rows (minor 11), in declared order, each built only on its clients: a
  --- checkbox where it passed `checked` (the tick asked live), else a plain button.
  local function extraRows(root, enabled)
    for _, e in ipairs(extras) do
      if forClient(e.clients) then
        local function onSelect() return chooseExtra(e) end
        if e.checked then
          local grayed = e.gated and not enabled
          grayOut(root:CreateCheckbox(rowLabel(e.label, grayed),
            function() return ask(e.checked, "menu: " .. e.label .. " checked") and true or false end,
            onSelect), grayed)
        else
          actionRow(root, e.label, e.gated, enabled, onSelect)
        end
      end
    end
  end

  local function chooseSettings()
    local ok, err = pcall(d.openSettings, "RightButton")
    if not ok then emit(text("MENU_FAILED"):format(name, text("MENU_SETTINGS"), tostring(err))) end
    return closeMenu()
  end

  --- THE OPTIONS MENU (minor 4, launcher-§2), as a Blizzard menu generator: the title, then one
  --- checkbox per supplied toggle (its tick asked live, so it is never older than the draw), then
  --- the host's extra rows (minor 11), then the actions: Open settings on every host, Open skin
  --- selector for a skin owner. Gated rows gray while the addon is disabled, with the note in the
  --- label; Open settings never does.
  local function buildMenu(_, root, entries)
    if type(root) ~= "table" then return end
    if type(root.CreateTitle) == "function" then root:CreateTitle(d.label or name) end
    local enabled = enabledNow("menu: isEnabled")
    for _, entry in ipairs(entries) do
      local grayed = entry.gated and not enabled
      grayOut(root:CreateCheckbox(rowLabel(text(entry.key), grayed),
        function() return ask(d[entry.get], "menu: " .. entry.get) and true or false end,
        function() return choose(entry) end), grayed)
    end
    extraRows(root, enabled)
    actionRow(root, text("MENU_SETTINGS"), false, enabled, chooseSettings)
    if skinEntry() then actionRow(root, text("MENU_SKIN"), true, enabled, chooseSkin) end
  end

  --- The RIGHT click: the client's own context menu (`MenuUtil.CreateContextMenu`, 11.0+),
  --- resolved at call time so a client without it — or a host supplying no toggle at all —
  --- degrades to the settings panel rather than to a silent button.
  local function openMenu(owner)
    local MU = MenuUtil
    if type(MU) ~= "table" or type(MU.CreateContextMenu) ~= "function" then
      log("menu: MenuUtil.CreateContextMenu absent; right-click opens settings")
      return d.openSettings("RightButton")
    end
    local entries = suppliedEntries()
    MU.CreateContextMenu(owner or UIParent, function(o, root) buildMenu(o, root, entries) end)
  end

  --- THE ONE CLICK IMPLEMENTATION (launcher-§1/§2). Both surfaces dispatch into it, so the rule is
  --- satisfied on the minimap and in a broker display by construction rather than by two
  --- implementations agreeing.
  ---
  --- Since minor 4 the buttons mean the same thing on every addon: LEFT opens the settings panel,
  --- in either state — the panel is setup, not a feature, and is where a disabled addon is
  --- re-enabled — and RIGHT opens the options menu. There is no rung and no refusal.
  ---
  --- pcall'd, because this runs inside the client's click dispatch: a raising handler there is a
  --- red error box over the player's minimap with nothing saying which addon caused it. One line
  --- names the addon and the button instead, and the launcher keeps working.
  local function click(owner, button)
    local right = button == "RightButton"
    local ok, err
    if right then ok, err = pcall(openMenu, owner) else ok, err = pcall(d.openSettings, button) end
    if not ok then
      emit(text("CLICK_FAILED"):format(name, right and "right" or "left", tostring(err)))
    end
  end

  --- Build the object and register it, once.
  ---
  --- Idempotent by design rather than by accident: a host may call this from `OnInitialize` and
  --- again from a login handler, and LibDBIcon's `:Register` on a name it already holds would
  --- otherwise build a second button over the first.
  ---
  --- @return boolean  whether the launcher is FULLY wired — the broker object exists AND the
  ---                  minimap button is registered. A host with LibDataBroker but no LibDBIcon
  ---                  still gets the broker plugin and `false` here, which is the honest answer:
  ---                  the section's headline surface, the button, is not there.
  function Lb.Register(_)
    if object and iconLib then return true end

    local LDB = LibStub and LibStub(LDB_MAJOR, true)
    if not LDB then
      logState("LibDataBroker-1.1 absent; no launcher")
      notice("NO_BROKER")
      return false
    end

    -- ONE object, and `type = "launcher"` is the reason rather than a label: a broker display
    -- reads `type` to decide what to draw, and `"data source"` promises a `text` value that
    -- updates, which this object does not have. A display handed the wrong type draws an empty
    -- value cell beside the icon forever (launcher-§1).
    object = object or LDB:NewDataObject(name, {
      type  = "launcher",
      label = d.label or name,
      icon  = d.icon,
      OnClick = click,
      OnTooltipShow = drawTooltip,   -- always the library's (minor 3); the host's lines go inside
    })
    if not object then
      -- NewDataObject answers nil for a name already taken. Take the existing object rather than
      -- leaving the host with none: a second launcher under one addon's name is not a state this
      -- module can improve on, and the one already registered is the one the displays hold.
      object = LDB:GetDataObjectByName(name)
    end

    local icons = LibStub and LibStub(ICON_MAJOR, true)
    if not icons then
      logState("LibDBIcon-1.0 absent; broker plugin only")
      notice("NO_ICON")
      return false
    end

    minimap = minimapTable(d)
    if not minimap then
      logState("descriptor.minimap answered no table; no minimap button")
      notice("NO_MINIMAP")
      return false
    end

    -- The SAME table the settings row writes, handed straight in. LibDBIcon writes `minimapPos`
    -- into it when the player drags the button and `hide` when they use its own menu, so a copy
    -- here would be two records of one state and they would disagree the first time either was
    -- used (launcher-§3, anti-pattern #81).
    iconLib = icons
    icons:Register(name, object, minimap)
    logState("registered")
    return true
  end

  --- Whether Register has fully wired the launcher.
  function Lb.IsRegistered(_)
    return (object and iconLib) and true or false
  end

  --- The one LibDataBroker object, or nil before Register (or where LibDataBroker is absent).
  ---
  --- Published because a host with a live value to show — a count, a state — updates the object's
  --- own fields, and because there is no other honest way for a suite to drive the click that
  --- both surfaces share. It is NOT an invitation to register a second one.
  function Lb.Object(_)
    return object
  end

  --- Whether the minimap button is shown. Reads LibDBIcon's OWN `hide` key and inverts it, which
  --- is the whole of launcher-§3's storage rule: there is one boolean, the library writes it too,
  --- and a second key beside it would be a copy free to disagree.
  ---
  --- Answers from the STORE rather than from the button, so it is still the right answer on a
  --- host where LibDBIcon never loaded — the Master-controls checkbox then reflects what the
  --- player chose rather than reading `true` because nothing contradicted it.
  function Lb.IsShown(_)
    local t = minimap or minimapTable(d)
    if not t then return true end
    return not t.hide
  end

  --- Show or hide the minimap button, and record it.
  ---
  --- The Master-controls row's `set` calls this from the host's single write seam, AFTER its own
  --- write of the inverted value — so `hide` is written twice with the same value, which is
  --- deliberate: a host that drives the button from somewhere else (a slash verb, a migration)
  --- gets the store updated without having to remember the inversion a second time.
  ---
  --- @return boolean  whether the button itself could be moved. `false` means the store was still
  ---                  updated and LibDBIcon simply is not there to act on it.
  function Lb.SetShown(_, shown)
    local t = minimap or minimapTable(d)
    if t then t.hide = not shown end
    if not (iconLib and object) then return false end
    if shown then iconLib:Show(name) else iconLib:Hide(name) end
    log(shown and "shown" or "hidden")
    return true
  end

  return Lb
end
