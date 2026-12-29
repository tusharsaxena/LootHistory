-- LibKa0s-Sim-1.0 — the step panel: a docked window listing the session's steps as clickable rows,
-- each with the slash command that does the same thing, the scenario picker under them while no
-- simulation runs, and the run controls while one does.
--
-- ── WHY IT IS A FILE OF ITS OWN AND NOT MORE OF Sim.lua ──────────────────────────────────────
--
-- A host that only scripts a simulation (the seam, the session and the step machine) needs no
-- frame, so the panel is a secondary file of `LibKa0s-Sim-1.0` paired on the shell's minor (Perf's
-- multi-file idiom), with an attach-file floor of its own: Core 9 or newer and Widgets present (the
-- picker's `W.Dropdown`). With the floor unmet this file returns before `lib.__AttachPanel` exists,
-- the shell's panel fallbacks answer (`ShowPanel` false, `PanelRows` {}), and a headless Sim is
-- never lost to a missing panel.
--
-- ── THE RENDERER IS PRIVATE (LK-11 OUTCOME B, LibKa0s#53) ────────────────────────────────────
--
-- The owner's scope made the step panel a public widget only if Perf's panel could be rebuilt on
-- it with every Perf suite passing unedited (OWNER_SCOPE C.6). It could not, so the renderer is a
-- file-local section of SimPanelRender.lua (of this file until minor 9), library-internal with no public contract. It is a deliberate
-- duplicate of PerfPanel.lua's renderer (same geometry, palette and chrome); PerfPanel.lua's header
-- names the same duplication from its side. The suites reach it through `lib.__StepPanel`, an
-- internal test seam (library-stack-§7's `__` clause): no host reads it, and the members manifest
-- leaves it out.
--
-- ── WHAT THE ADAPTER OWNS ────────────────────────────────────────────────────────────────────
--
-- Rows: Start, one per timeline step, Stop, addressed by index (keys repeat). States are Perf's set
-- and no other (design D8): a step before pos is done; the step at pos is busy while the run plays
-- or the gate holds; pos+1 is ready; further ahead is locked AND actionable (a click there runs
-- every step up to it through the internal click-ahead); every step is locked and inert while idle
-- or before the session's ready(). Start is ready while idle, busy until ready, then done; Stop is
-- cancel while running, the only time it acts. A click re-composes from the live model and
-- re-checks the clicked index, so a stale row never acts, and every action is `RunVerb` or the
-- click-ahead: the click path is the typed path. A click on a step row while the run plays holds
-- the run first and then acts, which is the timeline's rule for every manual act (SimTimeline
-- minor 3), so the run is left paused and Resume continues it.
--
-- Controls (minor 5): Pause/Resume, Restart and Stop, three equal buttons spanning the bar. There
-- is no Run all: a start from the picker or a Restart plays on its own. The first button reads
-- PAUSE while the run plays; otherwise RESUME, sending `resume` when the run is paused and `run`
-- when it is merely waiting (a session a host started through the member), and enabled while the
-- world is ready and steps remain.
--
-- Idle, the rows preview the picked scenario's `timeline(def, opts)` at pos 0, all locked.
--
-- The picked scenario is read at use (minor 2): `chosen(P)` answers the picker's choice while its
-- def resolves, else the first name `d.scenarios.names` lists NOW, so a host that fills its
-- scenarios after `Sim:New` (legal since Sim minor 2) gets a working Start row and picker. With no
-- scenario listed at all the Start row is locked and the picker's Start disabled.
--
-- Placement: a point dragged THIS SESSION wins, held in this instance's memory only (OWNER_SCOPE
-- C.11: the panel position is session-only and nothing is written to SavedVariables). Otherwise it
-- docks right of `d.panel.anchorTo()`, or left of it when the right has no room, or floats at
-- CENTER +420 when neither side fits or there is no anchor. It redocks on every Show with no
-- dragged point, and `ResetPanelPosition()` forgets the point. The library draws its own minimal
-- button and uses GameTooltip: there is no `d.panel.button` or `d.panel.tooltip` (C.7).

local lib = LibStub and LibStub("LibKa0s-Sim-1.0", true)
if not lib then return end

-- The attach-file floor: MakeResizable arrived at Core minor 9, and the picker is W.Dropdown.
local core = LibStub("LibKa0s-Core-1.0", true)
local W = LibStub("LibKa0s-Widgets-1.0", true)
local NEEDS_CORE = 9
if not core or (core.MINOR or 0) < NEEDS_CORE or not W then return end

local SIM_PANEL_MINOR = 14
-- Minor 6: the panel is toplevel and re-raises a shown StaticPopup on show (frame-layering-§4).
-- Minor 7: the panel and its buttons follow the skin owner (THE SKIN OWNER below; LK-09 of
-- Ka0sAddonsCommonTasks docs/2026-10-25-SKINNING).
-- Minor 8: an owned panel's tooltips take its tooltip tokens: the key column `gtip.title` (Ka0s
-- Default's gold where minor 7 drew 0.9, 0.82, 0.5, DECISIONS D-14) and every white line
-- `gtip.value`; the title still names no color. A window, so Ignore settings panel leaves them
-- skinned (D-01). LK-06d of Ka0sAddonsCommonTasks docs/2026-10-30-SKIN_LIBRARY_FOLLOWUPS.
-- Then (LK-06b of the same run, ruling R-5, decisions D-01 and D-13, still minor 8): an owned
-- panel's row, command and button labels in its skin's body face through the facade (`S.Font`, a
-- recorded paint), so a switch and "Ignore fonts" reach them (Oxanium under Ka0s Default); the
-- picker's two dropdowns are built with the panel's owner, where minor 7 built them with none and
-- they drew Widgets' literals in every skin (finding F-2); and the resize grip takes the owner
-- (Core minor 14). An owner-less panel is minor 7's, call for call.
-- Minor 9: the renderer section moved out, unchanged, to SimPanelRender.lua (LK-M2-PEEL of
-- Ka0sAddonsCommonTasks docs/2026-10-31-FINDINGS_REMEDIATION, the seam CLAUDE.md's census named).
-- This file keeps the six locals the two share and hands them over as `lib.__panelKit`.
-- Minor 10 (cause L2 of Ka0sAddonsCommonTasks docs/2026-11-01-FULL_SKINNING): an owned panel's tooltip title takes `gtip.title`, the
-- key column's token, whose Ka0s Default is the gold the client drew. An owner-less title names none.
-- Minor 11 (LibKa0s#78, LK-78 of Ka0sAddonsCommonTasks docs/2026-11-16-LIBKA0S_ISSUES_75_PLUS): the default
-- title is the string PANEL_TITLE, "%s - SIM" (was the literal name .. " - Simulation"), so a host's d.L
-- overrides it like every other panel string. Still minor 11 (LK-92B of the same bundle, LibKa0s#92): a
-- control's or a row's tooltip opens beside the panel's window group (LibKa0s-Tooltip-1.0's body rule),
-- where it owned at ANCHOR_RIGHT on the control; unreadable geometry attaches it above the control
-- (SR-L1 of the same bundle's smoke round 1; it was below). Still minor 11 (SR2-L3, smoke round 2's
-- answer 3): a footer button's label lights in the link color, Ka0s Default's orange (HOT_LINK,
-- `text.link`), where it lit gold; a row still hovers gold (HOVER_GOLD, `text.accent`).
-- Minor 12 (LIB-ABT-13 of Ka0sAddonsCommonTasks docs/2026-12-08-COLLECTION_SWEEP/): `d.panel.onShown(shown)`
-- is called once per edge of the window's own shown flag, whatever moved it (THE SHOWN EDGE below).
-- Still minor 12 (LIB-RNG-3, same bundle): `d.panel.close` reaches the renderer, so `close = false`
-- draws no close mark and keeps the frame off UISpecialFrames (SimPanelRender minor 5).
-- Minor 13 (LG-02 of Ka0sAddonsCommonTasks docs/2026-12-09-ADDON_POLISH/, its G-21): `d.panel.close`
-- reaches the renderer unchanged, the string "session" included, and under "session" the panel is
-- pinned only while a session runs (THE SESSION PIN below, the renderer's SetPinned, minor 6).
-- Minor 14 (LK-167 of Ka0sAddonsCommonTasks docs/2026-12-28-ISSUE_BATCH, LibKa0s#167): the panel takes
-- the player's Tool window scale (THE SCALE below), docked, floating or dragged.
-- Paired on the SHELL's minor as well as this file's own, as SimTimeline.lua is.
if lib.__panelMinor and lib.__panelMinor >= SIM_PANEL_MINOR
  and lib.__panelShellMinor == lib.MINOR then return end
lib.__panelMinor      = SIM_PANEL_MINOR
lib.__panelShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.SimPanel = SIM_PANEL_MINOR

local type, tostring, tonumber, pcall, ipairs, floor = type, tostring, tonumber, pcall, ipairs, math.floor

-- The six locals this file and the renderer (SimPanelRender.lua, loaded next) share.
local ROW_W, PAD = 360, 8

local COLORS = {
  done   = { 0.30, 0.85, 0.30 },
  used   = { 0.30, 0.85, 0.30 },
  ready  = { 0.90, 0.90, 0.92 },
  busy   = { 1.00, 0.82, 0.00 },
  locked = { 0.40, 0.40, 0.42 },
  cancel = { 0.80, 0.32, 0.32 },
}
local CMD_COLOR = { 0.45, 0.45, 0.48 }

local HOVER_GOLD   = { 1, 0.82, 0 }
local HOVER_CANCEL = { 1.00, 0.45, 0.45 }
local HOT_LINK     = { 1, 0.5, 0 }

local function setColor(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

-- The constants (and the buttons' rest / hot / off labels), for every panel without an owner.
local DEFAULT = { cmd = CMD_COLOR, hover = HOVER_GOLD, hoverCancel = HOVER_CANCEL,
  rest = { 0.9, 0.9, 0.92 }, hot = HOT_LINK, off = { 0.45, 0.45, 0.48 },
  tipKey = { 0.9, 0.82, 0.5 }, tipValue = { 1, 1, 1 } }
for state, c in pairs(COLORS) do DEFAULT[state] = c end

--- Close Widgets' shared dropdown menu. The picker's dropdowns drop that process-wide popup, which
--- no owner's Hide reaches (Widgets.lua's CloseMenu contract), so every non-click way the picker
--- leaves the screen calls this: HidePanel, the frame's OnHide (Escape through UISpecialFrames
--- never goes through HidePanel), and the footer swapping the picker out for the controls.
local function closeMenu()
  if type(W.CloseMenu) == "function" then W.CloseMenu() end
end


--- Keep a button's OnEnter and OnLeave running while it is disabled. The client runs neither on a
--- disabled Button by default, and the panel disables every row it will not act on (a played step,
--- the started Start row) and every control with nothing to do, each of which still has a tip.
local function hoverWhileDisabled(b)
  if type(b.SetMotionScriptsWhileDisabled) == "function" then b:SetMotionScriptsWhileDisabled(true) end
end

lib.__panelKit = {
  ROW_W = ROW_W, PAD = PAD, DEFAULT = DEFAULT, setColor = setColor,
  closeMenu = closeMenu, hoverWhileDisabled = hoverWhileDisabled,
}

lib.STRINGS = lib.STRINGS or {}
for key, line in pairs({
  PANEL_TITLE = "%s - SIM",
  PANEL_START = "Start: %s",
  START       = "Start",
  PANEL_STOP  = "Stop simulation",
  PAUSE       = "Pause",
  RESUME      = "Resume",
  RESTART     = "Restart",
  STOP        = "Stop",
  RANDOM      = "Random",
  RAN_AGO     = "Ran %s ago",
}) do lib.STRINGS[key] = line end

-- ════════════════════════════════════════════════════════════════════════════════════════════
-- THE ADAPTER: Sim's semantics on the renderer (P is one instance's panel state)
-- ════════════════════════════════════════════════════════════════════════════════════════════

local DOCK_GAP = 8
local FLOAT_X = 420
local BAR_H = 22                   -- the picker, or the controls, under the rows
local BUTTON_W, BUTTON_GAP = 84, 6
-- The running controls (Pause/Resume, Restart, Stop) share the bar's width equally (minor 5).
local CONTROL_W = floor((ROW_W - 2 * BUTTON_GAP) / 3)
-- The scenario dropdown takes what the bar leaves: everything left of START, less the size
-- dropdown and its gap while that is shown (paintPicker).
local SIZE_W = 90
local SCENARIO_W = ROW_W - BUTTON_W - BUTTON_GAP
local WIDTH = ROW_W + PAD * 2

-- What an internal click-ahead's failure code prints (the verbs' WHY lines, SimTimeline.lua).
local WHY = { notRunning = "NOT_RUNNING", building = "BUILDING", playing = "PLAYING", done = "DONE" }

local function panelField(P, key)
  local panel = P.ctx.d.panel
  return type(panel) == "table" and panel[key] or nil
end

--- A presentation callback's answer under pcall, or nil when it is absent or raises.
local function ask(P, key, ...)
  local fn = panelField(P, key)
  if type(fn) ~= "function" then return nil end
  local ok, v = pcall(fn, ...)
  if not ok then
    P.ctx.debug("panel.%s failed: %s", key, tostring(v))
    return nil
  end
  return v
end

--- A tip line list: the field's table, or the function's answer.
local function tipList(P, key, ...)
  local v = panelField(P, key)
  if type(v) == "function" then v = ask(P, key, ...) end
  return type(v) == "table" and v or nil
end

--- A fresh copy of a tip list, so a RAN_AGO line never lands in the host's own table.
local function copyTip(list)
  local out = {}
  for i, line in ipairs(list or {}) do out[i] = line end
  return out
end

--- "12s", "3m", "2h": how long ago `at` (a time() stamp) was.
local function agoText(at)
  local s = floor((time() or 0) - (tonumber(at) or 0))
  if s < 0 then s = 0 end
  if s < 60 then return s .. "s" end
  if s < 3600 then return floor(s / 60) .. "m" end
  return floor(s / 3600) .. "h"
end

local function ranLine(P, at)
  return { P.ctx.tr("RAN_AGO"):format(agoText(at)) }
end

local function slashOf(P, rest) return tostring(P.ctx.d.slash) .. " " .. rest end

--- The scenario def `name` names, read from d.scenarios now, or nil (a non-table entry included).
local function defOf(P, name)
  if name == nil then return nil end
  local def = P.ctx.d.scenarios.defs[name]
  return type(def) == "table" and def or nil
end

--- The scenario the picker means, read at use (minor 2): its choice while that def resolves, else
--- the first name d.scenarios.names lists now, else nil (nothing listed yet).
local function chosen(P)
  local name = P.choice.scenario
  if defOf(P, name) then return name end
  return P.ctx.d.scenarios.names[1]
end

--- The size the picker sends with `name`: its chosen size when the def has sizes, else nil.
local function sizeFor(P, name)
  local def = defOf(P, name)
  if not (def and def.sizes) then return nil end
  return tonumber(P.choice.size) or 0
end

--- The verb line that starts `name` at `size` (0 or nil: no size argument). No name: the bare verb.
local function startLine(name, size)
  if name == nil then return "start" end
  local n = tonumber(size)
  if n and n > 0 then return ("start %s %d"):format(tostring(name), n) end
  return "start " .. tostring(name)
end

--- The picked scenario's pure timeline at pos 0: the idle preview. A raising timeline is empty.
local function previewSteps(P, name, size, seed)
  local def = defOf(P, name)
  if not def then return {} end
  local ok, steps = pcall(def.timeline, def, { scenario = name, size = size, seed = seed or 0 })
  if ok and type(steps) == "table" then return steps end
  P.ctx.debug("preview timeline %s failed: %s", tostring(name), tostring(steps))
  return {}
end

--- The model the rows are composed from: idle (the picker's preview), stopping, or running.
local function model(P)
  local ctx, sim = P.ctx, P.sim
  local session = ctx.session()
  if not session then
    local name = chosen(P)
    local size = sizeFor(P, name)
    return { mode = "idle", scenario = name, size = size, steps = previewSteps(P, name, size), pos = 0 }
  end
  if ctx.stopping() then
    return { mode = "stopping", scenario = session.scenario, size = session.size,
      steps = previewSteps(P, session.scenario, session.size, session.seed), pos = 0 }
  end
  local st = sim:Status()
  return { mode = "running", scenario = session.scenario, size = session.size, session = session,
    steps = sim:Steps(), pos = st.pos or 0, ready = st.ready, busy = st.playing or st.settling }
end

local function stepLabel(P, step, i, steps)
  local text = ask(P, "stepLabel", step, i, steps)
  if text ~= nil then return tostring(text) end
  return tostring(step.label or step.kind)
end

--- A timeline row's state and whether it acts (the header's table).
local function stepState(m, i)
  if m.mode ~= "running" or not m.ready then return "locked", false end
  if i < m.pos then return "done", false end
  if i == m.pos then return (m.busy and "busy" or "done"), false end
  if i == m.pos + 1 then return "ready", true end
  return "locked", true                           -- ahead: a click-ahead target
end

local function startState(m)
  if m.mode == "idle" then
    if m.scenario == nil then return "locked", false end   -- nothing listed yet: nothing to start
    return "ready", true
  end
  if m.mode == "running" and m.ready then return "done", false end
  return "busy", false
end

local function startRow(P, m)
  local def = defOf(P, m.scenario)
  local state, act = startState(m)
  local tip = copyTip(tipList(P, "startTip"))
  if state == "done" and m.session then tip[#tip + 1] = ranLine(P, m.session.startedAt) end
  return { key = "start", index = 0, state = state, actionable = act, tip = tip,
    label = P.ctx.tr("PANEL_START"):format(m.scenario == nil and "" or tostring(def and def.label or m.scenario)),
    command = slashOf(P, startLine(m.scenario, m.size)) }
end

local function timelineRow(P, m, i, step)
  local state, act = stepState(m, i)
  local tip = copyTip(type(step) == "table" and tipList(P, "stepTip", step, i) or nil)
  if state == "done" and step.ranAt then tip[#tip + 1] = ranLine(P, step.ranAt) end
  return { key = "step", index = i, state = state, actionable = act, tip = tip,
    label = stepLabel(P, step, i, m.steps), command = slashOf(P, "step") }
end

local function stopRow(P, m, index)
  local running = m.mode == "running"
  return { key = "stop", index = index, state = running and "cancel" or "locked", actionable = running,
    tip = copyTip(tipList(P, "stopTip")), label = P.ctx.tr("PANEL_STOP"), command = slashOf(P, "stop") }
end

--- The panel's rows (pure): Start, one per step, Stop. A fresh list of fresh tables each call.
local function compose(P)
  local m = model(P)
  local rows = { startRow(P, m) }
  for i, step in ipairs(m.steps) do rows[#rows + 1] = timelineRow(P, m, i, step) end
  rows[#rows + 1] = stopRow(P, m, #m.steps + 1)
  return rows
end

--- A clicked row, already re-checked by the renderer against a fresh compose: Start and Stop are
--- the typed verbs; the ready row is the typed `step`; a row ahead is the internal click-ahead.
local function act(P, row)
  local sim, ctx = P.sim, P.ctx
  if row.key == "start" then
    local name = chosen(P)
    return sim:RunVerb(startLine(name, sizeFor(P, name)))
  end
  if row.key == "stop" then return sim:RunVerb("stop") end
  if row.index == (sim:Status().pos or 0) + 1 then return sim:RunVerb("step") end
  if type(ctx.runTo) ~= "function" then return false end
  local ok, code = ctx.runTo(row.index)
  if not ok and WHY[code] then ctx.print(ctx.tr(WHY[code])) end
  return ok
end

--- GameTooltip: the row's label, then each tip line ({left, right?} or a string). The colors are
--- `pal`'s, the panel's palette at this hover (minor 8; DEFAULT's literals for an owner-less one,
--- whose title names no color: the key column's literal is not the client's gold).
local function showTip(owner, row, pal)
  local tip = GameTooltip
  if type(tip) ~= "table" then return end
  local k, v = (pal or DEFAULT).tipKey or DEFAULT.tipKey, (pal or DEFAULT).tipValue or DEFAULT.tipValue
  tip:SetOwner(owner, "ANCHOR_NONE")
  if pal and pal ~= DEFAULT then
    tip:SetText(tostring(row.label), k[1], k[2], k[3])
  else
    tip:SetText(tostring(row.label))
  end
  for _, line in ipairs(row.tip or {}) do
    if type(line) ~= "table" then
      tip:AddLine(tostring(line), v[1], v[2], v[3])
    elseif line[2] ~= nil then
      tip:AddDoubleLine(tostring(line[1]), tostring(line[2]), k[1], k[2], k[3], v[1], v[2], v[3])
    else
      tip:AddLine(tostring(line[1]), v[1], v[2], v[3])
    end
  end
  tip:Show()
  local Tip = LibStub("LibKa0s-Tooltip-1.0", true)
  if not (Tip and Tip.PlaceBeside(tip, owner)) then
    tip:ClearAllPoints()
    tip:SetPoint("BOTTOM", owner, "TOP", 0, 2)
  end
end

-- ── the picker and the controls ─────────────────────────────────────────────────────────────

--- The library's minimal button: a Core-skinned box with a centered label, the link color under the pointer,
--- and a GameTooltip naming the typed command (`typed()`). There is no d.panel.button (C.7).
--- Minor 7: `f` is the panel frame (its `__pal` labels, its `__skin` box; THE SKIN OWNER).
local function makeButton(f, parent, width, text, onClick, typed)
  local pal = f.__pal or DEFAULT
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b:SetSize(width, BAR_H)
  core.ApplySkin(b)
  if f.__skin then f.__skin.Shell(b, { noTopBar = true }) end
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  if f.__skin then f.__skin.Font(b.label) end   -- minor 8: the skin's body face, recorded
  b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.label:SetText(text)
  setColor(b.label, pal.rest)
  b.__label = text
  b.__pal = pal
  hoverWhileDisabled(b)
  b:SetScript("OnEnter", function()
    if b:IsEnabled() then setColor(b.label, pal.hot) end
    showTip(b, { label = b.__label, tip = { { typed() } } }, pal)
  end)
  b:SetScript("OnLeave", function()
    setColor(b.label, b:IsEnabled() and pal.rest or pal.off)
    if type(GameTooltip) == "table" and GameTooltip.Hide then GameTooltip:Hide() end
  end)
  b:SetScript("OnClick", function() if b:IsEnabled() then onClick() end end)
  return b
end

local function setLabel(b, text)
  b.__label = text
  b.label:SetText(text)
end

local function setEnabled(b, on)
  if on then b:Enable() else b:Disable() end
  local pal = b.__pal or DEFAULT
  setColor(b.label, on and pal.rest or pal.off)
end

local function scenarioOptions(P)
  local out = {}
  for _, name in ipairs(P.ctx.d.scenarios.names) do
    local def = defOf(P, name)
    out[#out + 1] = { value = name, label = tostring(def and def.label or name) }
  end
  return out
end

local function sizeOptions(P, def)
  local out = { { value = 0, label = P.ctx.tr("RANDOM") } }
  local sizes = def and def.sizes
  for _, n in ipairs(type(sizes) == "table" and sizes or {}) do out[#out + 1] = { value = n, label = tostring(n) } end
  return out
end

local function bar(f)
  local b = CreateFrame("Frame", nil, f)
  b:SetSize(ROW_W, BAR_H)
  b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, PAD)
  return b
end

local function buildPicker(P, f)
  local pk = bar(f)
  -- Minor 8 (F-2): an owned panel's dropdowns wear its skin, and their menu opens in it; an
  -- owner-less panel builds them with no opts, as minor 7 did. A window's, so not `panel`.
  local ddOpts = f.__skin and { owner = tostring(P.ctx.d.name) } or nil
  pk.scenario = W.Dropdown(pk, SCENARIO_W, ddOpts)
  pk.scenario:SetPoint("LEFT", pk, "LEFT", 0, 0)
  -- One line: a label too long for the width truncates rather than wrapping out of the box.
  local label = pk.scenario.text
  if type(label) == "table" and type(label.SetWordWrap) == "function" then label:SetWordWrap(false) end
  pk.scenario.onSelect = function(v)
    if defOf(P, v) then P.choice.scenario = v end
    P.refresh()
  end
  pk.size = W.Dropdown(pk, SIZE_W, ddOpts)
  pk.size:SetPoint("LEFT", pk, "LEFT", SCENARIO_W + BUTTON_GAP, 0)
  pk.size.onSelect = function(v)
    P.choice.size = tonumber(v) or 0
    P.refresh()
  end
  local function line()
    local name = chosen(P)
    return startLine(name, sizeFor(P, name))
  end
  pk.start = makeButton(f, pk, BUTTON_W, P.ctx.tr("START"),
    function() P.sim:RunVerb(line()) end, function() return slashOf(P, line()) end)
  pk.start:SetPoint("RIGHT", pk, "RIGHT", 0, 0)
  f.picker = pk
end

local function buildControls(P, f)
  local c = bar(f)
  local function verbOf(key)
    if key == "pause" then return c.pause.__verb or "pause" end
    return key
  end
  local list = { { "pause", "PAUSE" }, { "restart", "RESTART" }, { "stop", "STOP" } }
  for i, spec in ipairs(list) do
    local key = spec[1]
    local b = makeButton(f, c, CONTROL_W, P.ctx.tr(spec[2]), function() P.sim:RunVerb(verbOf(key)) end,
      function() return slashOf(P, verbOf(key)) end)
    b:SetPoint("LEFT", c, "LEFT", (i - 1) * (CONTROL_W + BUTTON_GAP), 0)
    c[key] = b
  end
  f.controls = c
end

local function paintPicker(P, f)
  local pk = f.picker
  local name = chosen(P)
  local def = defOf(P, name)
  pk.scenario:SetOptions(scenarioOptions(P))
  if name == nil then pk.scenario:SetValue(nil, "") else pk.scenario:SelectValue(name) end
  pk.size:SetOptions(sizeOptions(P, def))
  pk.size:SelectValue(tonumber(P.choice.size) or 0)
  local sized = def ~= nil and def.sizes ~= nil
  pk.size:SetShown(sized)
  local w = sized and SCENARIO_W - SIZE_W - BUTTON_GAP or SCENARIO_W
  pk.scenario:SetWidth(w)
  pk.size:ClearAllPoints()
  pk.size:SetPoint("LEFT", pk, "LEFT", w + BUTTON_GAP, 0)
  setEnabled(pk.start, name ~= nil)
end

local function paintControls(P, f)
  local c, st = f.controls, P.sim:Status()
  local left = st.ready and (st.pos or 0) < (st.total or 0)
  if st.playing then
    c.pause.__verb = "pause"
    setLabel(c.pause, P.ctx.tr("PAUSE"))
    setEnabled(c.pause, true)
  else
    -- Resume continues a paused run; a waiting one (a member start) has nothing to resume, so the
    -- same button sends `run` (minor 5, which dropped Run all).
    c.pause.__verb = st.paused and "resume" or "run"
    setLabel(c.pause, P.ctx.tr("RESUME"))
    setEnabled(c.pause, left and true or false)
  end
  setEnabled(c.restart, true)
  setEnabled(c.stop, true)
end

--- The footer: the picker while idle, the controls while a session runs.
local function footer(P)
  return {
    height = BAR_H,
    build = function(f)
      buildPicker(P, f)
      buildControls(P, f)
    end,
    paint = function(f)
      local running = P.ctx.session() ~= nil and not P.ctx.stopping()
      -- A typed start swaps the picker out with no mouse press: its open menu would stay behind.
      if running and f.picker:IsShown() then closeMenu() end
      f.picker:SetShown(not running)
      f.controls:SetShown(running)
      if running then paintControls(P, f) else paintPicker(P, f) end
    end,
  }
end

-- ── placement (session-only: never written anywhere but this instance's memory) ──────────────

local function num(v) return type(v) == "number" and v or nil end

--- right, left or float for a panel `width` wide beside an anchor at left..right on a screen
--- `screen` wide. Unmeasurable geometry docks right.
local function dockSide(left, right, width, screen)
  left, right, screen = num(left), num(right), num(screen)
  if not (left and right and screen and screen > 0) then return "right" end
  if right + DOCK_GAP + width <= screen then return "right" end
  if left - DOCK_GAP - width >= 0 then return "left" end
  return "float"
end

local function screenWidth()
  return type(UIParent) == "table" and type(UIParent.GetWidth) == "function" and UIParent:GetWidth() or nil
end

local function edge(f, method)
  return type(f[method]) == "function" and num(f[method](f)) or nil
end

-- THE SCALE (minor 14). The panel may be larger or smaller than its anchor, so the side is worked out
-- in UIParent units, and the gap and the float, which are screen figures, are divided by the panel's
-- scale. A dragged point is kept with the scale it was read at. A live change (Widgets'
-- RefreshToolScale) grows the panel around its center: a dragged one remembers that place, a docked
-- one docks again on its next show.

--- One of `f`'s units in UIParent units; 1 when either cannot be read.
local function unitsOf(f)
  local own, screen = edge(f, "GetEffectiveScale"), edge(UIParent, "GetEffectiveScale")
  return own and screen and screen > 0 and own / screen or 1
end

--- The side for a panel at scale `s` beside `anchor`.
local function sideOf(anchor, s)
  if type(anchor) ~= "table" then return "float" end
  local left, right, k = edge(anchor, "GetLeft"), edge(anchor, "GetRight"), unitsOf(anchor)
  return dockSide(left and left * k, right and right * k, WIDTH * s, screenWidth())
end

local function place(P, frame)
  local s = type(W.ApplyToolScale) == "function" and W.ApplyToolScale(frame, tostring(P.ctx.d.name)) or 1
  P.scale = s
  frame:ClearAllPoints()
  local pt = P.point
  if pt then
    local k = pt[5] / s
    frame:SetPoint(pt[1], UIParent, pt[2], pt[3] * k, pt[4] * k)
    frame.__dock = "dragged"
    return
  end
  local anchor = ask(P, "anchorTo")
  local side = sideOf(anchor, s)
  if side == "right" then
    frame:SetPoint("TOPLEFT", anchor, "TOPRIGHT", DOCK_GAP / s, 0)
  elseif side == "left" then
    frame:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -DOCK_GAP / s, 0)
  else
    frame:SetPoint("CENTER", UIParent, "CENTER", FLOAT_X / s, 0)
  end
  frame.__dock = side
end

--- On drag stop: remember where the player put it and at which scale, for this session only.
local function remember(P, frame)
  local point, _, relPoint, x, y = frame:GetPoint(1)
  if type(point) ~= "string" then return end
  P.point = { point, type(relPoint) == "string" and relPoint or point, num(x) or 0, num(y) or 0,
    P.scale or 1 }
  frame.__dock = "dragged"
end

-- ── the members ──────────────────────────────────────────────────────────────────────────────

local function title(P)
  local t = panelField(P, "title")
  if type(t) == "function" then t = ask(P, "title") end
  if t ~= nil then return tostring(t) end
  return P.ctx.tr("PANEL_TITLE"):format(tostring(P.ctx.d.name))
end

--- `d.panel.close` as the renderer takes it: true when absent, else the value (false, true, "session").
local function closeOf(d)
  if type(d.panel) ~= "table" or d.panel.close == nil then return true end
  return d.panel.close
end

--- The renderer for one instance, built on the first Show.
local function renderer(P)
  if P.panel then return P.panel end
  local d = P.ctx.d
  P.panel = lib.__StepPanel({
    name = tostring(d.name) .. "SimPanel", addonName = tostring(d.name),
    title = function() return title(P) end,
    rows = function() return compose(P) end,
    onClick = function(row) act(P, row) end,
    check = panelField(P, "check"),
    -- Minor 12 (LIB-RNG-3): false pins the panel. Not panelField, whose `and/or` turns false into nil.
    -- Minor 13: forwarded unchanged, so "session" reaches the renderer; absent is true.
    close = closeOf(d),
    tooltip = showTip,
    footer = footer(P),
  })
  return P.panel
end

-- THE SHOWN EDGE (minor 12). The host's `d.panel.onShown(shown)` hears every change of the window's
-- own shown flag exactly once: ShowPanel (every start, the bare verb, a host's box or launcher),
-- HidePanel, and the close mark and Escape, which hide the frame directly and never reach HidePanel.
-- The session's listeners do not fire for a window-only show, which is why a host wrapped ShowPanel
-- and hooked the frame by its global name to learn it (AbsorbTracker's AT-98). Edge-detected against
-- the last answer rather than fired per script: the client's Show fires OnShow from inside itself
-- and the check after ShowPanel then sees no change, a headless frame fires no script and the check
-- after ShowPanel is the edge, and a parent hide (UIParent toggled) fires OnHide while the window's
-- own flag stays set, which is no edge at all. Under pcall: a raising host is a SIM debug line.
local function shownEdge(P)
  local now = P.panel ~= nil and P.panel.IsShown() or false
  if now == P.wasShown then return end
  P.wasShown = now
  local fn = panelField(P, "onShown")
  if type(fn) ~= "function" then return end
  local ok, err = pcall(fn, now)
  if not ok then P.ctx.debug("panel onShown failed: %s", tostring(err)) end
end

-- THE SESSION PIN (minor 13). Under `close = "session"` the panel is pinned (no close mark, off
-- UISpecialFrames, so Escape leaves it) exactly while a session runs, and closable while idle: what
-- KickCD did by hand through the frame's global name (its SIM-13). Synced on every transition this
-- file hears, idempotently against the last answer, so the renderer's SetPinned runs once per edge:
-- ShowPanel (before the first Show, so a panel the start builds is born pinned), HidePanel (the
-- stand-down stop's hide), and the session listener (start, stop, every repaint). true and false
-- never reach here: their pin is the build's.
local function syncPin(P)
  if not P.panel or closeOf(P.ctx.d) ~= "session" then return end
  local want = P.ctx.session() ~= nil
  if want == P.pinned then return end
  if type(P.panel.SetPinned) ~= "function" then return end   -- a renderer older than minor 6
  P.pinned = want
  P.panel.SetPinned(want)
end

local function hookDrag(P, frame)
  if P.hooked or type(frame.HookScript) ~= "function" then return end
  P.hooked = true
  frame:HookScript("OnDragStop", function() remember(P, frame) end)
  rawset(frame, "__onToolScale", function(_, s)            -- minor 14, THE SCALE
    P.scale = s
    if frame.__dock == "dragged" then remember(P, frame) end
  end)
  frame:HookScript("OnShow", function() shownEdge(P) end)   -- minor 12, THE SHOWN EDGE
  frame:HookScript("OnHide", function() shownEdge(P) end)
end

local function installMembers(sim, P)
  function sim.ShowPanel()
    if P.ctx.d.isStoodDown() then return false end
    local panel = renderer(P)
    local frame = panel.Frame()
    if not frame then return false end
    hookDrag(P, frame)
    place(P, frame)
    syncPin(P)                                     -- minor 13, before the Show
    panel.Show()
    shownEdge(P)
    return true
  end

  function sim.HidePanel()
    if not P.panel then return end
    P.panel.Hide()
    closeMenu()                                    -- no orphaned dropdown menu
    syncPin(P)                                     -- minor 13: a stand-down stop unpins here
    shownEdge(P)
  end

  function sim.IsPanelShown() return P.panel ~= nil and P.panel.IsShown() end

  function sim.TogglePanel()
    if sim:IsPanelShown() then
      sim:HidePanel()
      return false
    end
    return sim:ShowPanel()
  end

  function sim.RefreshPanel() P.refresh() end

  function sim.ResetPanelPosition()
    P.point = nil
    local frame = P.panel and P.panel.Frame()
    if frame and P.panel.IsShown() then place(P, frame) end
  end

  function sim.PanelRows() return compose(P) end
end

--- Attach the panel to one instance. Called by Sim:New with the instance and the handshake's
--- internal ctx (Sim.lua); overwrites the shell's panel fallbacks.
--- `first` only seeds the choice and may be nil (scenarios filled after New); every read of the
--- choice goes through chosen(P), which falls back to the live first name (minor 2).
function lib.__AttachPanel(sim, ctx)
  if not lib.__StepPanel then return end   -- a copy with no renderer has no panel
  local first = ctx.d.scenarios.names[1]
  local P = { sim = sim, ctx = ctx, choice = { scenario = first, size = 0 }, point = nil, wasShown = false,
    pinned = false }   -- minor 13: a "session" panel is built unpinned (THE SESSION PIN)
  -- Repaint a shown panel. While a session runs the picker follows its scenario, so the preview
  -- after a stop is the scenario that just ran.
  function P.refresh()
    local session = ctx.session()
    if session and defOf(P, session.scenario) then P.choice.scenario = session.scenario end
    syncPin(P)                                     -- minor 13: start and stop reach here
    if P.panel and P.panel.IsShown() then P.panel.Refresh() end
  end
  installMembers(sim, P)
  sim:AddListener(function() P.refresh() end)
end
