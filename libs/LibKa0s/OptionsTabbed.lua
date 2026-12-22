-- LibKa0s-Options-1.0 -- the tabbed page: O.RenderTabbedSchema and its helpers, which partition a
-- page's rows into the tabs of a strip and draw the selected one through the flow engine.
--
-- Peeled out of OptionsTabs.lua at its minor 12, unchanged (LK-M2-PEEL of Ka0sAddonsCommonTasks
-- docs/2026-10-31-FINDINGS_REMEDIATION), on the seam CLAUDE.md's band census named for that file. The
-- history is that file's header (minors 4 and 8).
--
-- WHO CALLS IN. lib.__AttachTabs calls lib.__AttachTabbed once per instance, at the end of its body,
-- handing over the shell's sink. Nothing else crosses the cut. A copy without this file keeps the
-- flow engine's untabbed fallback, every row under its heading.
--
-- A file of the Options major, paired on the shell's minor with the same multi-file idiom as
-- OptionsIds.lua.

local lib = LibStub and LibStub("LibKa0s-Options-1.0", true)
if not lib then return end

-- Minor 1: the tabbed page, moved here unchanged from OptionsTabs.lua (its minor 12).
-- Minor 2 (LibKa0s#59): `opts.beforeGroup` and `opts.afterSubgroup`, handed to the flow.
-- Minor 4 (PL-LK-X1, X-1 of Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS): KEPT TABS,
-- below. Opted into with `opts.keep` (or a host tab's `keep`), a tab click keeps the body it leaves
-- and re-shows a body it kept, refreshing its values; O.ViewSwitch and O.ForgetTabs.
-- Minor 5 (LibKa0s#160, IR-LK-160 of Ka0sAddonsCommonTasks docs/2026-12-21-IS_REDESIGN_LK140): kept bodies
-- survive every view switch, a structural refresh inside one included (rail, section, profile, skin
-- and unit switches), each re-shown body checked against its rows and probes and refreshed (values,
-- and its AceGUI rows painted again after a skin change) rather than rebuilt; O.ViewSwitch(nil, fn)
-- for every page; `opts.keepKey`; O.KeepProbe; and a first visit drawn above the fold, the rest
-- stepped (THE FIRST VISIT, below); `opts.step = false` opts a render out of the steps.
-- Minor 6 (FU-LK-KEEP of Ka0sAddonsCommonTasks docs/2026-12-22-IR_FOLLOWUPS, the owner's C6): a kept
-- body carries the host's own objects (O.KeepOwn: onDetach, onReshow, onRelease) and takes a host's
-- later fill (O.KeepDefer: part, done). THE HOST'S OWN OBJECTS, below.
local TABBED_MINOR = 6
-- Paired on the SHELL's minor as well as this file's own: see OptionsScroll.lua.
if lib.__tabbedMinor and lib.__tabbedMinor >= TABBED_MINOR
  and lib.__tabbedShellMinor == lib.MINOR then return end
lib.__tabbedMinor      = TABBED_MINOR
lib.__tabbedShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.OptionsTabbed = TABBED_MINOR

local L = lib.LAYOUT

--- The tabbed page for instance `O`, descriptor `d`. `h.print` is the shell's sink.
function lib.__AttachTabbed(O, d, h)
  local print = h.print

  -- ── the tabbed page (minor 4) ─────────────────────────────────
  -- Only over a flow engine: the widget half attaches first and leaves an untabbed fallback, which
  -- this replaces. Without that half, one that raised on its first O.RenderRows is worse than none.
  if not (d and O.RenderRows) then return end

  local NO_OPTS = {}

  --- The page's groups in declaration order, each group's rows, and (minor 8) which groups hold a
  --- row the flow engine draws, i.e. one that is not skipRender.
  local function partition(rows)
    local groups, byGroup, drawable = {}, {}, {}
    for _, row in ipairs(rows) do
      local g = row.group
      if g ~= nil then
        if not byGroup[g] then byGroup[g], groups[#groups + 1] = {}, g end
        byGroup[g][#byGroup[g] + 1] = row
        if not row.skipRender then drawable[g] = true end
      end
    end
    return groups, byGroup, drawable
  end

  --- A host tab entry the strip honors: keyed, with a render function.
  local function isHostTab(t)
    return type(t) == "table" and t.key ~= nil and type(t.render) == "function"
  end

  --- The groups `opts.untabbedSkipRender` (minor 8) keeps off the strip: every row skipRender, and
  --- neither a host tab nor an afterGroup hook keyed by the group, either of which draws it. The
  --- rows stay in their bucket, so a mixed group's skipRender row is skipped as before.
  local function untabbedGroups(opts, groups, drawable, afterGroup)
    if not opts.untabbedSkipRender then return NO_OPTS end
    local claimed = {}
    for _, t in ipairs(type(opts.tabs) == "table" and opts.tabs or NO_OPTS) do
      if isHostTab(t) then claimed[t.key] = true end
    end
    if type(afterGroup) == "table" then
      for g in pairs(afterGroup) do claimed[g] = true end
    end
    local skip = {}
    for _, g in ipairs(groups) do
      if not (drawable[g] or claimed[g]) then skip[g] = true end
    end
    return skip
  end

  --- Put a host tab ahead of the tab `before` names, or last when this render draws no such tab.
  local function placeTab(tabs, entry, before)
    for i, t in ipairs(tabs) do
      if before ~= nil and t.key == before then return table.insert(tabs, i, entry) end
    end
    tabs[#tabs + 1] = entry
  end

  --- The strip: one tab per group, then the host's tabs. A host tab keyed by a group takes that
  --- group's place (and may relabel it) rather than adding a second tab. An entry with no key or
  --- no render function is not a tab.
  local function collectTabs(groups, byGroup, hostTabs, skip)
    local tabs, index, bespoke = {}, {}, {}
    for _, name in ipairs(groups) do
      if not skip[name] then
        tabs[#tabs + 1] = { key = name, label = name }
        index[name] = tabs[#tabs]
      end
    end
    -- Minor 3: a host tab whose `clients` exclude this client is not a tab.
    for _, t in ipairs(lib.__GateClients(type(hostTabs) == "table" and hostTabs or NO_OPTS)) do
      if isHostTab(t) then
        bespoke[t.key] = t
        local own = index[t.key]
        if own then
          own.label, own.tooltip = t.label or own.label, t.tooltip
        elseif not byGroup[t.key] then
          local entry = { key = t.key, label = t.label or tostring(t.key), tooltip = t.tooltip }
          index[t.key] = entry
          placeTab(tabs, entry, t.before)
        end
      end
    end
    return tabs, bespoke
  end

  --- Keep the active tab when this render draws it, else heal to the first. A pointer at a tab
  --- the page no longer has would render an empty page under a strip.
  local function settleActiveTab(ctx, tabs)
    for _, t in ipairs(tabs) do if t.key == ctx.activeTab then return end end
    ctx.activeTab = tabs[1].key
  end

  --- `disabledFor(cfg)`, guarded: a raising predicate reads as enabled, as a row's disabledIf does.
  local function pageDisabled(opts)
    if type(opts.disabledFor) ~= "function" then return false end
    local ok, answer = pcall(opts.disabledFor, opts.cfg)
    return (ok and answer) and true or false
  end

  --- The notice over a page drawn disabled, and a row gap under it. A string, or a function of
  --- `opts.cfg` answering one; the host colors it with an escape sequence if it wants a color.
  local function drawDisabledNotice(ctx, opts)
    local notice = opts.disabledNotice
    if type(notice) == "function" then
      local ok, text = pcall(notice, opts.cfg)
      notice = ok and text or nil
    end
    if type(notice) ~= "string" or notice == "" or not O.TextRow then return end
    O.TextRow(ctx, notice, { fontObject = opts.disabledNoticeFont or "GameFontHighlightSmall" })
    local scroll = O.EnsureScroll(ctx)
    if scroll and O.AddSpacer then O.AddSpacer(scroll, L.ROW_VSPACER) end
  end

  --- A host tab's render under the page's disable, as RenderRows' `opts.disabled` holds it: every
  --- maker reads `ctx.__renderDisabled`, restored on the way out, a raise included.
  local function renderHostTab(ctx, tab, rows, disabled)
    local outer = ctx.__renderDisabled
    ctx.__renderDisabled = (disabled or outer) and true or nil
    local ok, err = pcall(tab.render, ctx, rows)
    ctx.__renderDisabled = outer
    if not ok then error(err, 0) end
    local scroll = O.EnsureScroll(ctx)
    if scroll and scroll.DoLayout then scroll:DoLayout() end
  end

  -- ── KEPT TABS (minor 4; every switch from minor 5) ────────────────────────────────────────
  --
  -- A tab click used to release the whole tab and build the next one from nothing: some 190
  -- widgets and half a megabyte on the audit's largest tabs, every click (X-1). A switch of view
  -- moves nothing structural, so the body a click leaves is TAKEN OFF the scroll, its frames
  -- hidden and its refreshers kept with it, and a later click back RE-SHOWS it: the same widgets
  -- put back in place, its refreshers the page's again and run once (values only), one DoLayout.
  --
  -- WHAT COUNTS AS A SWITCH (minor 5, LibKa0s#160). Anything run under O.ViewSwitch: for one page,
  -- O.ViewSwitch(ctx, fn); for every page of the instance, O.ViewSwitch(nil, fn). Inside one,
  -- O.ClearScroll keeps the body on screen (Options.lua asks lib's __keepOnClear first), and a
  -- structural refresh is one too: RefreshPanel and RefreshAllPanels re-render the page on screen
  -- inside it, and a hidden page they flag draws on its next show as a switch (Options minor 43),
  -- unless a refresh outside any switch flagged it as well. The library runs these as switches:
  --   a tab click (selectTab, the host's `rerender` included) and O.SelectTab;
  --   a nav rail click (O.NavRail's onSelect, OptionsNav minor 8), the rail's sections;
  --   a skin change (the instance's OnLooksChanged re-render, OptionsScroll minor 15).
  -- A host runs its own under it: a profile change (its OnProfileChanged handler's refresh), a unit
  -- or subject switch (a "Style for" banner), a section seam of its own (AuraMaster's
  -- SelectSection). EVERY OTHER ClearScroll lets every kept body go, back to AceGUI: a structural
  -- refresh that changes the page's shape (an id list's add, a drawer toggled, a side tab, a
  -- `shownWhen` selector moving, a schema registration, a host's own redraw).
  --
  -- WHAT IS KEPT. OPT-IN: `opts.keep = true` keeps every tab of the render, and a host tab's own
  -- `keep` decides for that tab either way. The host vouches that a re-show is a faithful redraw:
  -- the tab's host tab, hooks (afterGroup, beforeGroup, afterSubgroup, pairWith) and makers hold
  -- no state a second render would have rebuilt, and every value they show has a refresher, or a
  -- probe (O.KeepProbe) for a shape the refreshers cannot redraw. Off by default because a host
  -- suite that reads "the widgets a tab click created" sees none on a re-show (AuraMaster's page
  -- helpers do). A body that drew a secondary strip is never kept (ClearScroll drains that ledger),
  -- and neither is one still being drawn (THE FIRST VISIT, below). O.ForgetTabs(ctx) lets a page's
  -- kept bodies go by hand, for a host whose tab reads state it changes without a structural refresh.
  --
  -- WHEN A KEPT BODY IS RE-SHOWN, AND HOW IT IS REFRESHED. For the same page, `ctx.unit`, tab,
  -- disabled state and `opts.keepKey` (minor 5: a host's own subject, a container's id), at the same
  -- scroll width, and only while it still matches what the render would draw (minor 5):
  --   its rows   the rows the render hands the tab have the shape it drew: as many, each with the
  --              same path, type, label and skipRender. Else it is built anew.
  --   its probes each O.KeepProbe(ctx, fn) a maker took while it was drawn answers what it did then
  --              (an id list's entries; a host's own list). Else it is built anew.
  --   its skin   after a skin change (OptionsScroll minor 15 counts them), its AceGUI rows are
  --              painted again in place (LibKa0s-Skin-1.0's PaintAceTree, the owner's own), unless
  --              its draw read the skin's tokens for itself (a note's tint, an id list's marks:
  --              O.__chromeAway or O.__hoverArt, which OptionsScroll counts): that body is built anew.
  --   its values its refreshers run once, every time it is re-shown.
  -- A body that cannot be re-shown is released, never leaked, and a page keeps at most KEPT_MAX (24)
  -- bodies: past it, the one left longest ago is released.

  local function scrollWidth(scroll)
    local f = scroll and scroll.frame
    local w = f and f.GetWidth and f:GetWidth()
    return type(w) == "number" and math.floor(w + 0.5) or nil
  end

  --- The render's `opts.keepKey` (minor 5): a string or number, or a function(ctx) answering one.
  local function keepKeyOf(ctx, opts)
    local k = opts.keepKey
    if type(k) == "function" then
      local ok, v = pcall(k, ctx)
      k = ok and v or nil
    end
    return k
  end

  local function bodyKey(ctx, pageKey, tabKey, disabled, opts)
    return table.concat({ tostring(pageKey), tostring(ctx.unit), tostring(tabKey),
      disabled and "off" or "on", tostring(keepKeyOf(ctx, opts)) }, "\0")
  end

  -- ── THE HOST'S OWN OBJECTS (minor 6, FU-LK-KEEP) ─────────────────────────────────────────
  --
  -- A host tab may hang objects of its own on its widgets (a reorder list's handles and boxes on the
  -- row frames, a pooled list on a holder, a timer filling the rest). Canceled when the tab is
  -- left, they leave a kept body with dead rows; never canceled, they ride the frames back into
  -- AceGUI's pool. O.KeepOwn(ctx, hooks), called while the body is drawn, rides with it: onDetach(ctx)
  -- when a switch keeps it, onReshow(ctx, skinChanged) after a re-show's refreshers and layout, and
  -- onRelease(ctx), once, BEFORE its widgets go back to AceGUI, on every path that lets it go. A raise
  -- is reported through the page's sink. O.KeepDefer(ctx) takes a host fill that lands after the
  -- render returned into the body: `part(fn)`, then `done()`; only a done body is kept.

  --- Call `name` on each hook set in `owns` (once for onRelease), under pcall, reporting a raise.
  local function fireOwns(ctx, owns, name, ...)
    if not owns or #owns == 0 then return end
    if name == "onRelease" then
      if owns.released then return end
      owns.released = true
    end
    for _, hooks in ipairs(owns) do
      local fn = hooks[name]
      if type(fn) == "function" then
        local ok, err = pcall(fn, ctx, ...)
        if not ok then print(lib.STRINGS.RENDER_FAILED:format(tostring(owns.page), tostring(err))) end
      end
    end
  end

  local function releaseBody(ctx, body)
    fireOwns(ctx, body.owns, "onRelease")
    for _, w in ipairs(body.widgets) do
      if type(w.Release) == "function" then pcall(w.Release, w) end
    end
  end

  --- Whether a view switch holds for `ctx`: its own, or the instance's (minor 5).
  local function inSwitch(ctx)
    return (type(ctx) == "table" and ctx.__viewSwitch or O.__viewSwitchAll) and true or false
  end
  --- For Options.lua's dirty marks (minor 43): a hidden page flagged inside a switch draws as one.
  O.__inViewSwitch = inSwitch

  --- Stop the first visit `ctx` is stepping (minor 5): its rows drawn so far stay on the scroll for
  --- the clear that called this to release, and nothing of it is kept. Minor 6: so is a body a host
  --- fill holds open (O.KeepDefer), and the objects either carried are released.
  local function cancelJob(ctx)
    local job, open = ctx.__tabJob, ctx.__keepOpen
    ctx.__tabJob, ctx.__keepOpen = nil, nil
    if open then
      open.dead = true
      fireOwns(ctx, open.owns, "onRelease")
    end
    if job and job.rec then fireOwns(ctx, job.rec.owns, "onRelease") end
    local st = ctx.__tabStepper
    if st then st:Cancel() end
  end

  --- Release the objects of bodies drawn but never kept (minor 6), with the clear taking their widgets.
  local function releaseLoose(ctx)
    local loose = ctx.__keepLoose
    ctx.__keepLoose = nil
    for _, owns in ipairs(loose or NO_OPTS) do fireOwns(ctx, owns, "onRelease") end
  end

  --- Let every kept body of `ctx` go.
  local function forget(ctx)
    local kept = ctx.__kept
    ctx.__kept, ctx.__keptOrder = nil, nil
    for _, body in pairs(kept or NO_OPTS) do releaseBody(ctx, body) end
  end

  -- The most bodies one page keeps (minor 5): every key a switch visits is kept, and a host's own
  -- subject (`opts.keepKey`), a unit or a profile's ids can name far more than a player comes back
  -- to, so past this the body left longest ago goes back to AceGUI.
  local KEPT_MAX = 24

  --- Drop `key` from the page's kept order (least recently left first).
  local function unorder(ctx, key)
    local order = ctx.__keptOrder
    if not order then return end
    for i = #order, 1, -1 do
      if order[i] == key then table.remove(order, i); return end
    end
  end

  --- Where `w` sits in `kids`, or nil.
  local function indexOf(kids, w)
    for i, x in ipairs(kids) do
      if x == w then return i end
    end
  end

  --- Where `widgets` sit in `kids`, in order and unbroken, or nil.
  local function findRun(kids, widgets)
    local at = indexOf(kids, widgets[1])
    if not at then return nil end
    for j = 1, #widgets do
      if kids[at + j - 1] ~= widgets[j] then return nil end
    end
    return at
  end

  --- Hide a body's frames, remembering which were shown, so a re-show shows only those.
  local function hideBody(body)
    body.shown = {}
    for j, w in ipairs(body.widgets) do
      local f = w.frame
      body.shown[j] = not (f and f.IsShown) or f:IsShown() and true or false
      if f and f.Hide then f:Hide() end
    end
  end

  --- Take the body on screen off the scroll, frames hidden, and keep it under its key. A body no
  --- longer where it was drawn (a host moved the scroll's children) is left to ReleaseChildren, its
  --- objects released (minor 6). Answers true when kept.
  local function detach(ctx, body)
    local kids = ctx.scroll and ctx.scroll.children
    local at = kids and findRun(kids, body.widgets)
    if not at then
      fireOwns(ctx, body.owns, "onRelease")
      return false
    end
    local n = #body.widgets
    for i = at, #kids do kids[i] = kids[i + n] end
    hideBody(body)
    fireOwns(ctx, body.owns, "onDetach")
    ctx.__kept = ctx.__kept or {}
    ctx.__keptOrder = ctx.__keptOrder or {}
    if ctx.__kept[body.key] then releaseBody(ctx, ctx.__kept[body.key]) end
    unorder(ctx, body.key)
    ctx.__kept[body.key] = body
    local order = ctx.__keptOrder
    order[#order + 1] = body.key
    while #order > KEPT_MAX do
      local oldest = table.remove(order, 1)
      local gone = ctx.__kept[oldest]
      ctx.__kept[oldest] = nil
      if gone then releaseBody(ctx, gone) end
    end
    return true
  end

  --- Options.lua's ClearScroll asks this first (shell minor 42). A first visit still stepping is
  --- stopped (minor 5); inside a view switch the body on screen is kept, outside one every kept
  --- body goes.
  function O.__keepOnClear(ctx)
    cancelJob(ctx)
    releaseLoose(ctx)
    local shown = ctx.__keptShown
    ctx.__keptShown = nil
    if not inSwitch(ctx) then
      if shown then fireOwns(ctx, shown.owns, "onRelease") end
      return forget(ctx)
    end
    if shown then detach(ctx, shown) end
  end

  --- Take a probe for the body being drawn (minor 5): `fn()` answers a value (compared with ==) that
  --- names what the draw drew from, and a kept body whose probe answers otherwise when it would be
  --- re-shown is built anew. For a shape no refresher redraws: an id list's entries, a host tab's
  --- own list. Taken only while a body is recorded (a kept tab drawing); otherwise a no-op. A probe
  --- that raises reads as changed.
  function O.KeepProbe(ctx, fn)
    local list = type(ctx) == "table" and ctx.__keepProbes
    if list and type(fn) == "function" then list[#list + 1] = fn end
  end

  --- The library's own probe on the id list (minor 5): its entries, every scalar field of each, so
  --- a re-show after a profile switch never shows another profile's list or toggles. Wrapped here so
  --- OptionsIdList.lua, at its re-check trigger, takes no line for it.
  local idList = O.IdList
  if type(idList) == "function" then
    local function scalarSig(v)
      if type(v) ~= "table" then return tostring(v) end
      local keys = {}
      for k, x in pairs(v) do
        local t = type(x)
        if t == "string" or t == "number" or t == "boolean" then keys[#keys + 1] = tostring(k) .. "=" .. tostring(x) end
      end
      table.sort(keys)
      return table.concat(keys, ",")
    end
    function O.IdList(ctx, spec, ...)
      local lines = idList(ctx, spec, ...)
      if type(ctx) == "table" and ctx.__keepProbes and type(spec) == "table" and type(spec.entries) == "function" then
        O.KeepProbe(ctx, function()
          local list = spec.entries()
          local out = {}
          for i, e in ipairs(type(list) == "table" and list or NO_OPTS) do out[i] = scalarSig(e) end
          return table.concat(out, "\0")
        end)
      end
      return lines
    end
  end

  --- The skin's change count and the chrome's token reads (OptionsScroll minor 15), or 0.
  local function skinGen() return O.__skinGen or 0 end
  local function skinReads() return O.__skinReads or 0 end

  --- The body's AceGUI rows painted again for the page's owner, after a skin change (minor 5).
  local function repaint(body)
    local Skin = LibStub and LibStub("LibKa0s-Skin-1.0", true)
    local owner = d.addonName
    if not (Skin and type(Skin.PaintAceTree) == "function" and type(owner) == "string") then return end
    for _, w in ipairs(body.widgets) do pcall(Skin.PaintAceTree, Skin, owner, w) end
  end

  --- Put kept `body` back on the scroll: its widgets in order, its AceGUI rows painted again when the
  --- skin changed since it was drawn, its refreshers the page's again and run once, the heading
  --- trackers where its render left them, one DoLayout. At the top, as a tab built afresh starts (a
  --- change of subject, Options.lua's keepScroll note).
  local function reshow(ctx, body)
    local scroll = O.EnsureScroll(ctx)
    local st = scroll.status or scroll.localstatus
    if st then st.offset, st.scrollvalue = 0, 0 end
    if scroll.scrollbar and scroll.scrollbar.SetValue then scroll.scrollbar:SetValue(0) end
    local kids = scroll.children
    for j, w in ipairs(body.widgets) do
      kids[#kids + 1] = w
      if body.shown[j] and w.frame and w.frame.Show then w.frame:Show() end
    end
    if body.skinGen ~= skinGen() then
      repaint(body)
      body.skinGen = skinGen()
    end
    local refreshers = ctx.refreshers
    for _, fn in ipairs(body.refreshers) do refreshers[#refreshers + 1] = fn end
    for _, fn in ipairs(body.refreshers) do pcall(fn) end
    ctx.lastGroup, ctx.lastSubgroup = body.lastGroup, body.lastSubgroup
    if scroll.DoLayout then scroll:DoLayout() end
    ctx.__keptShown = body
    local skinChanged = body.shownGen ~= skinGen()
    body.shownGen = skinGen()
    fireOwns(ctx, body.owns, "onReshow", skinChanged)
  end

  --- Whether the active tab's body may be kept: a host tab's own `keep` when it says, else the
  --- render's `opts.keep`.
  local function keepable(opts, tab)
    if tab and tab.keep ~= nil then return tab.keep and true or false end
    return opts.keep == true
  end

  -- What a kept body remembers of each row it drew (minor 5): four fields a row, flat.
  local SHAPE = 4

  --- The shape of `rows`: each row's path, type, label and skipRender, flat in one list.
  local function rowsShape(rows)
    local out = {}
    for i, r in ipairs(rows or NO_OPTS) do
      local at = (i - 1) * SHAPE
      out[at + 1], out[at + 2], out[at + 3], out[at + 4] =
        r.path or r.field or false, r.type or false, r.label or false, r.skipRender and true or false
    end
    out.n = #(rows or NO_OPTS)
    return out
  end

  --- Whether `now`, the rows this render hands the tab, have the shape `was` recorded: the same
  --- count, and each row the same path, type, label and skipRender, in the same order.
  local function sameRows(was, now)
    now = now or NO_OPTS
    if was.n ~= #now then return false end
    for i, r in ipairs(now) do
      local at = (i - 1) * SHAPE
      if was[at + 1] ~= (r.path or r.field or false) or was[at + 2] ~= (r.type or false)
          or was[at + 3] ~= (r.label or false) or was[at + 4] ~= (r.skipRender and true or false) then
        return false
      end
    end
    return true
  end

  --- Whether every probe of `body` answers what it did when the body was drawn.
  local function probesHold(body)
    for _, p in ipairs(body.probes) do
      local ok, v = pcall(p.fn)
      if not ok or v ~= p.value then return false end
    end
    return true
  end

  --- The kept body for `key`, taken out of the cache, when it can be re-shown now for `rows`; one
  --- that cannot (the width moved, the rows or a probe differ, or the skin changed under a body
  --- that read its tokens) is released.
  local function takeKept(ctx, key, rows)
    local body = ctx.__kept and ctx.__kept[key]
    if not body then return nil end
    ctx.__kept[key] = nil
    unorder(ctx, key)
    if body.width ~= scrollWidth(O.EnsureScroll(ctx)) or not sameRows(body.rows, rows)
        or (body.skinBound and body.skinGen ~= skinGen()) or not probesHold(body) then
      releaseBody(ctx, body)
      return nil
    end
    return body
  end

  -- ── the record of a body being drawn ─────────────────────────────────────────────────────
  --
  -- A body kept must be exactly what its tab drew: the scroll children, refreshers and probes each
  -- part of its draw added, never the chrome above it or what a host put on the scroll after the
  -- render returned. So each part is recorded on its own (runRecorded), and a first visit drawn in
  -- steps adds a part a step.

  local function newRecord(ctx, key, rows, pageKey)
    return { key = key, rows = rowsShape(rows), widgets = {}, refreshers = {}, probes = {}, reads = 0,
      sub = false, scroll = O.EnsureScroll(ctx), owns = { page = pageKey }, open = 0, running = 0 }
  end

  --- `fn()`, a part of a body's draw, recorded into `rec` when there is one. Answers fn's answer.
  local function runRecorded(ctx, rec, fn)
    if not rec then return fn() end
    if rec.running > 0 then return fn() end   -- a part inside the draw: the outer run records it
    local kids = rec.scroll.children
    local n0, r0 = #kids, #ctx.refreshers
    if rec.before == nil then rec.before = kids[n0] or false end
    local sub0, reads0 = #(ctx.__subTabKids or NO_OPTS), skinReads()
    local outerProbes, outerRec = ctx.__keepProbes, ctx.__keepRec
    ctx.__keepProbes, ctx.__keepRec = rec.probes, rec
    rec.running = rec.running + 1
    local ok, ret = pcall(fn)
    rec.running = rec.running - 1
    ctx.__keepProbes, ctx.__keepRec = outerProbes, outerRec
    if not ok then error(ret, 0) end
    for i = n0 + 1, #kids do rec.widgets[#rec.widgets + 1] = kids[i] end
    for i = r0 + 1, #ctx.refreshers do rec.refreshers[#rec.refreshers + 1] = ctx.refreshers[i] end
    if #(ctx.__subTabKids or NO_OPTS) ~= sub0 then rec.sub = true end
    rec.reads = rec.reads + (skinReads() - reads0)
    return ret
  end

  --- The body a finished record makes, now on screen and kept on the next switch. A record that
  --- drew a secondary strip, or nothing, makes none (its objects let go with the next clear). A
  --- record a host's fill holds open (minor 6) waits for its done().
  local function finishRecord(ctx, rec)
    if not rec then return end
    if rec.open > 0 then
      ctx.__keepOpen = rec
      return
    end
    if rec.sub or #rec.widgets == 0 then
      if #rec.owns > 0 then
        ctx.__keepLoose = ctx.__keepLoose or {}
        ctx.__keepLoose[#ctx.__keepLoose + 1] = rec.owns
      end
      return
    end
    local probes = {}
    for i, fn in ipairs(rec.probes) do
      local ok, v = pcall(fn)
      probes[i] = { fn = fn, value = ok and v or {} }   -- a raise now never matches later
    end
    ctx.__keptShown = { key = rec.key, rows = rec.rows, widgets = rec.widgets,
      refreshers = rec.refreshers, probes = probes, width = scrollWidth(rec.scroll),
      skinGen = skinGen(), shownGen = skinGen(), skinBound = rec.reads > 0, owns = rec.owns,
      lastGroup = ctx.lastGroup, lastSubgroup = ctx.lastSubgroup }
  end

  -- ── THE FIRST VISIT (minor 5, LibKa0s#160) ───────────────────────────────────────────────
  --
  -- A tab drawn from nothing (no kept body for it) used to build every row in the click's frame:
  -- 20-60 widgets on the collection's feature tabs, some 190 on the largest. Now a schema tab's rows
  -- (not a host tab's, which draws itself) are drawn ABOVE THE FOLD first, in the click's frame: the
  -- rows that fill the scroll's viewport, from the top or, for a page re-rendered with its scroll
  -- carried (Options.lua's keepScroll), down to that offset and a viewport past it. The rest is
  -- drawn a step a frame through LibKa0s-Stepper-1.0 (the owner's 5 ms step), each step at least to
  -- the viewport under the CURRENT scroll position, so a player who scrolls before the rows land
  -- has the rows under their view drawn first, whatever the step's clock says.
  --
  -- A PART ENDS ONLY AT A LINE BOUNDARY (OptionsFlow minor 5's cursor), so no line is ever half a
  -- pair, and every one-shot hook (afterGroup, afterSubgroup, beforeGroup, pairWith) and selector
  -- watch fires once, as a whole draw does: what is on screen is a page whose lower rows have not
  -- landed, never one with a broken row. An afterGroup line lands with the group's last row.
  -- Rows a step draws go under the rows before them and above anything a host put on the scroll
  -- after the render returned (that tail is lifted off and put back after each step), and the
  -- heading trackers are the tab's during a step and given back to the host after it.
  --
  -- WHAT STOPS IT. Any O.ClearScroll (a switch, a refresh, a page's own redraw), a render on the
  -- same ctx, or the body no longer where it was drawn: the rows not drawn are never drawn, and the
  -- rows drawn go with the clear. A body still stepping is never kept; it is kept once its last row
  -- lands. In combat the stepper waits for its end (the page is covered then anyway).
  --
  -- WHEN IT STEPS. Only with a scroll whose viewport has a height (the client's, always; a
  -- headless suite's only when it gives one), LibKa0s-Stepper-1.0 and a flow engine with the
  -- cursor; otherwise, and with `opts.step = false`, the tab is drawn whole, as at minor 4.

  -- A child's height where the client measures none (a headless suite): a Flow line and its
  -- spacer are two children, so a line reads about 48 px.
  local CHILD_EST = 24
  -- Lines a step draws where there is no clock at all: about one budget's worth on the client.
  local STEP_LINES = 12

  local function clock()
    if type(debugprofilestop) == "function" then return debugprofilestop() end
    return nil
  end

  local function viewportHeight(scroll)
    local f = scroll and scroll.frame
    local px = f and f.GetHeight and f:GetHeight()
    if type(px) == "number" and px > 0 then return px end
    return nil
  end

  local function stepperLib()
    local St = LibStub and LibStub("LibKa0s-Stepper-1.0", true)
    if St and type(St.New) == "function" and C_Timer and type(C_Timer.NewTimer) == "function" then
      return St
    end
    return nil
  end

  --- The height drawn down to the body's last row: each child's own, or CHILD_EST, measured once.
  local function drawnHeight(job)
    local kids = job.scroll.children
    for i = job.measured + 1, #kids do
      local f = kids[i].frame
      local px = f and f.GetHeight and f:GetHeight()
      job.height = job.height + ((type(px) == "number" and px > 0) and px or CHILD_EST)
    end
    job.measured = #kids
    return job.height
  end

  --- How far down the rows must reach now: the viewport under the scroll position (the carried
  --- offset on a refresh's first part, else the scroll's own).
  local function target(job)
    local off = job.carry
    if not off then
      local st = job.scroll.status or job.scroll.localstatus
      off = st and tonumber(st.offset) or 0
    end
    return off + job.view
  end

  --- The children after `at`, lifted off `kids` in order (put back by the step once it has drawn).
  local function liftTail(kids, at)
    local tail = {}
    for i = at + 1, #kids do tail[#tail + 1] = kids[i] end
    for i = #kids, at + 1, -1 do kids[i] = nil end
    return tail
  end

  --- A first visit's last step: the job let go and its recorded rows finished under its own
  --- group and subgroup, the host's put back after.
  local function finishJob(ctx, job)
    ctx.__tabJob = nil
    if not job.rec then return end
    local g, s = ctx.lastGroup, ctx.lastSubgroup
    ctx.lastGroup, ctx.lastSubgroup = job.lastGroup, job.lastSubgroup
    finishRecord(ctx, job.rec)
    ctx.lastGroup, ctx.lastSubgroup = g, s
  end

  --- Where `ctx`'s job resumes in its scroll's children, or nil when the job no longer fits them.
  local function resumeAt(ctx, job)
    local kids = job.scroll.children
    local at = job.endAt
    if at > 0 and kids[at] ~= job.anchor then at = indexOf(kids, job.anchor) end
    if not at or at > #kids or ctx.scroll ~= job.scroll then return nil end
    return at
  end

  --- One step of `ctx`'s first visit (budget ms): the body's tail lifted, rows drawn to the view and
  --- then to the clock, the tail put back. Answers true when nothing is left to draw.
  local function step(ctx, budget)
    local job = ctx.__tabJob
    if not job then return true end
    local scroll = job.scroll
    local kids = scroll.children
    local at = resumeAt(ctx, job)
    if not at then
      cancelJob(ctx)
      return true
    end
    local tail = liftTail(kids, at)
    local hostGroup, hostSub = ctx.lastGroup, ctx.lastSubgroup
    local untouched = hostGroup == job.lastGroup and hostSub == job.lastSubgroup
    ctx.lastGroup, ctx.lastSubgroup = job.lastGroup, job.lastSubgroup
    local t0, lines = clock(), 0
    local ok, done = pcall(runRecorded, ctx, job.rec, function()
      return job.cur.run(function()
        lines = lines + 1
        if drawnHeight(job) < target(job) then return false end
        local t = t0 and clock()
        if t then return t - t0 >= budget end
        return lines >= STEP_LINES
      end)
    end)
    job.lastGroup, job.lastSubgroup = ctx.lastGroup, ctx.lastSubgroup
    job.endAt, job.anchor = #kids, kids[#kids]
    for _, w in ipairs(tail) do kids[#kids + 1] = w end
    if #tail > 0 and scroll.DoLayout then scroll:DoLayout() end
    if not untouched then ctx.lastGroup, ctx.lastSubgroup = hostGroup, hostSub end
    if not ok then
      cancelJob(ctx)
      print(lib.STRINGS.RENDER_FAILED:format(tostring(job.pageKey), tostring(done)))
      return true
    end
    if not done then return false end
    finishJob(ctx, job)
    return true
  end

  --- The stepper `ctx`'s first visits run on, made once per ctx.
  local function stepperFor(ctx, St)
    local st = ctx.__tabStepper
    if st then return st end
    st = St:New({ name = "Options tab " .. tostring(ctx.pageKey or "?"),
      step = function(budget) return step(ctx, budget) end })
    ctx.__tabStepper = st
    return st
  end

  --- Draw a schema tab's rows: above the fold now and the rest stepped, or whole (see above).
  local function drawFlowTab(ctx, opts, rows, flow, disabled, rec)
    local seams = { noHeadings = flow.noHeadings, disabled = disabled, beforeGroup = opts.beforeGroup,
      afterSubgroup = opts.afterSubgroup }
    local cur = O.__FlowCursor and O.__FlowCursor(ctx, rows, flow.afterGroup, flow.pairWith, seams)
    if not cur then
      runRecorded(ctx, rec, function() O.RenderRows(ctx, rows, flow.afterGroup, flow.pairWith, seams) end)
      return finishRecord(ctx, rec)
    end
    local scroll = O.EnsureScroll(ctx)
    local view = opts.step ~= false and viewportHeight(scroll)
    local St = view and stepperLib()
    if not St then
      runRecorded(ctx, rec, function() return cur.run() end)
      return finishRecord(ctx, rec)
    end
    local job = { cur = cur, rec = rec, scroll = scroll, view = view, height = 0, measured = 0,
      carry = ctx.__carryOffset, pageKey = flow.pageKey }
    local done = runRecorded(ctx, rec, function()
      return cur.run(function() return drawnHeight(job) >= target(job) end)
    end)
    if done then return finishRecord(ctx, rec) end
    job.carry = nil
    job.endAt, job.anchor = #scroll.children, scroll.children[#scroll.children]
    job.lastGroup, job.lastSubgroup = ctx.lastGroup, ctx.lastSubgroup
    ctx.__tabJob = job
    stepperFor(ctx, St):Start()
  end

  --- One step of `ctx`'s first visit, as the stepper runs it: a test and perf seam. Answers true
  --- when nothing is left to draw. Internal.
  function O.__tabStep(ctx, budget)
    if type(ctx) ~= "table" then return true end
    return step(ctx, type(budget) == "number" and budget or 5)
  end

  --- Hang the host's own objects on the body being drawn (minor 6): `hooks` = { onDetach, onReshow,
  --- onRelease }, each optional. Answers true when they ride with a recorded body; false (no keep,
  --- or outside a tab's draw) leaves the objects' life to the host, as before.
  function O.KeepOwn(ctx, hooks)
    local rec = type(ctx) == "table" and ctx.__keepRec
    if not (rec and type(hooks) == "table") then return false end
    rec.owns[#rec.owns + 1] = hooks
    return true
  end

  --- Where a part goes in the scroll's children: after the body's last widget, or where the body
  --- began; nil when the body is no longer where it was drawn.
  local function bodyEnd(rec)
    local kids = rec.scroll.children
    local last = rec.widgets[#rec.widgets]
    if last then return indexOf(kids, last) end
    if rec.before == false then return 0 end
    return rec.before and indexOf(kids, rec.before) or nil
  end

  --- Give up a deferred body whose widgets moved: not kept, its objects released.
  local function dropOpen(ctx, rec)
    if ctx.__keepOpen == rec then ctx.__keepOpen = nil end
    rec.dead = true
    fireOwns(ctx, rec.owns, "onRelease")
  end

  --- Where a deferred part goes in the scroll's children: where a first visit's steps reached, or
  --- after the body; falsy when the body is no longer where it was drawn.
  local function partAt(ctx, rec, job)
    if ctx.scroll ~= rec.scroll then return false end
    if job then return resumeAt(ctx, job) end
    return bodyEnd(rec)
  end

  --- Draw one deferred part at `at`: the host tail lifted off, fn recorded into the body, the tail
  --- put back under it. A raise in fn is re-raised once the children are whole again.
  local function drawPart(ctx, rec, job, at, fn)
    local kids = rec.scroll.children
    local tail = liftTail(kids, at)
    local ok, err = pcall(runRecorded, ctx, rec, fn)
    if job then job.endAt, job.anchor = #kids, kids[#kids] end
    for _, w in ipairs(tail) do kids[#kids + 1] = w end
    if #tail > 0 and rec.scroll.DoLayout then rec.scroll:DoLayout() end
    if not ok then error(err, 0) end
    return true
  end

  --- Hold a host tab's body open for its later fill (minor 6): answers `part`, `done`, and whether a
  --- body is recorded. `part(fn)` records what fn adds under the body's rows (above any host tail;
  --- while a first visit steps, where its steps reached), answering false with nothing drawn once
  --- the body was cleared; `done()` (idempotent) finishes it. No body: `part(fn)` just runs fn.
  function O.KeepDefer(ctx)
    local rec = type(ctx) == "table" and ctx.__keepRec
    if not rec then
      return function(fn) if type(fn) == "function" then fn() end return true end, function() end, false
    end
    rec.open = rec.open + 1
    local finished = false
    local function part(fn)
      if type(fn) ~= "function" or finished or rec.dead then return false end
      if rec.running > 0 then fn(); return true end
      local job = ctx.__tabJob and ctx.__tabJob.rec == rec and ctx.__tabJob or nil
      if ctx.__keepOpen ~= rec and not job then return false end
      local at = partAt(ctx, rec, job)
      if not at then
        dropOpen(ctx, rec)
        return false
      end
      return drawPart(ctx, rec, job, at, fn)
    end
    local function done()
      if finished then return end
      finished = true
      rec.open = rec.open - 1
      if rec.open == 0 and not rec.dead and ctx.__keepOpen == rec then
        ctx.__keepOpen = nil
        finishRecord(ctx, rec)
      end
    end
    return part, done, true
  end

  --- Everything under the strip: `chrome`, the disabled notice, then the tab's content, re-shown
  --- when a kept body stands for it.
  local function renderBody(ctx, opts, tab, rows, flow)
    cancelJob(ctx)
    local disabled = pageDisabled(opts)
    if type(opts.chrome) == "function" then opts.chrome(ctx) end
    if disabled then drawDisabledNotice(ctx, opts) end
    if disabled and opts.disabledReplaces then return end
    if not (tab or rows) then return end
    local key = flow.group ~= nil and bodyKey(ctx, flow.pageKey, flow.group, disabled, opts)
    local keep = key and keepable(opts, tab)
    local kept = keep and takeKept(ctx, key, rows)
    if kept then return reshow(ctx, kept) end
    local rec = keep and newRecord(ctx, key, rows, flow.pageKey) or nil
    if tab then
      runRecorded(ctx, rec, function() renderHostTab(ctx, tab, rows, disabled) end)
      return finishRecord(ctx, rec)
    end
    drawFlowTab(ctx, opts, rows, flow, disabled, rec)
  end

  --- Run `fn(ctx)`, a change of view that moves nothing structural (minor 4): a tabbed body a
  --- ClearScroll inside it takes off the scroll is kept, and a RenderTabbedSchema inside it
  --- re-shows a body it kept. A raise propagates, the flag cleared first.
  ---
  --- Minor 5: with no ctx -- O.ViewSwitch(nil, fn) or O.ViewSwitch(fn) -- the switch holds for
  --- every page of this instance and `fn()` is called with no argument: a profile change, a skin
  --- change or a unit switch, whose refresh (RefreshAllPanels) re-renders the page on screen inside
  --- it, and whose hidden pages draw as a switch on their next show.
  function O.ViewSwitch(ctx, fn)
    if type(ctx) == "function" and fn == nil then ctx, fn = nil, ctx end
    if type(fn) ~= "function" then return end
    if ctx == nil then
      O.__viewSwitchAll = (O.__viewSwitchAll or 0) + 1
      local ok, err = pcall(fn)
      O.__viewSwitchAll = O.__viewSwitchAll > 1 and O.__viewSwitchAll - 1 or nil
      if not ok then error(err, 0) end
      return
    end
    if type(ctx) ~= "table" then return end
    ctx.__viewSwitch = (ctx.__viewSwitch or 0) + 1
    local ok, err = pcall(fn, ctx)
    ctx.__viewSwitch = ctx.__viewSwitch > 1 and ctx.__viewSwitch - 1 or nil
    if not ok then error(err, 0) end
  end

  --- Let every body `ctx` keeps go, back to AceGUI (minor 4). The body on screen stays.
  function O.ForgetTabs(ctx)
    if type(ctx) == "table" then forget(ctx) end
  end

  --- A tab click: the host's `rerender` when it passed one (minor 8), else ClearScroll and a render
  --- with the same arguments. Both run as a view switch (minor 4).
  local function selectTab(ctx, key, pageKey, afterGroup, pairWith, opts)
    if key == ctx.activeTab then return end
    ctx.activeTab = key
    -- The re-render a change of subject takes. In combat the tab button refuses the click.
    if type(opts.rerender) == "function" then
      local ok, err = pcall(O.ViewSwitch, ctx, opts.rerender)
      if not ok then print(lib.STRINGS.RENDER_FAILED:format(tostring(pageKey), tostring(err))) end
      return
    end
    O.ViewSwitch(ctx, function()
      O.ClearScroll(ctx)
      O.RenderTabbedSchema(ctx, pageKey, afterGroup, pairWith, opts)
    end)
  end

  --- Render one page as a tab strip over its sections (options-ui-§13). The partition is by
  --- `group`, IN DECLARATION ORDER, one tab per group, and no second field names a tab: a tab list
  --- declared apart from the rows goes stale the first time a section is renamed (options-ui-§1).
  --- Returns the group names in tab order and (minor 4) every drawn tab's key in strip order.
  ---
  --- A ONE-GROUP PAGE DRAWS ITS STRIP TOO (OptionsWidgets minor 13): a page that lost its strip is
  --- the one that looks broken, and the tab is the only thing naming the group once `noHeadings`
  --- has suppressed the heading. No opt-out flag. A page with NO groups and no host tabs has nothing
  --- to name a tab with: an authoring defect (anti-patterns #69), REPORTED and rendered untabbed.
  --- With no AceGUI it reports an empty tab list and draws nothing.
  ---
  --- `opts` (minor 4, every field optional), for the pages five hosts hand-built around this:
  ---   tabs            { { key, label, tooltip, before, render = function(ctx, rows) } } host
  ---                   tabs drawn by their own callback. One keyed by a group takes that group's
  ---                   place in the strip and is handed the group's rows; any other is placed
  ---                   ahead of the tab `before` names, or last, and is handed nil.
  ---   cfg             the subject this render edits, handed to `disabledFor` and `disabledNotice`.
  ---   disabledFor     function(cfg) answering true to draw the page disabled: `disabledNotice`
  ---                   above the rows, and every row (a host tab's widgets through
  ---                   `ctx.__renderDisabled`) disabled. The rows are still drawn, unless
  ---                   `disabledReplaces`.
  ---   disabledNotice  a string, or function(cfg) answering one, drawn in the small font unless
  ---                   `disabledNoticeFont` names another.
  ---   chrome          function(ctx), called once per render after the strip and before the
  ---                   notice and the rows: a line that belongs above every tab. A banner is not
  ---                   chrome here -- draw it before calling this, as PageBanner says.
  ---   untabbedSkipRender  (minor 8) a group whose rows are ALL skipRender is no tab, unless a host
  ---                   tab or an afterGroup hook is keyed by it. Its rows stay in the page. The
  ---                   returned groups still name it.
  ---   disabledReplaces  (minor 8) a disabled page draws the notice and nothing under it: no rows
  ---                   and no host tab.
  ---   disabledNoticeFont  (minor 8) the notice's font object, by name; default
  ---                   "GameFontHighlightSmall".
  ---   beforeGroup, afterSubgroup  (OptionsTabbed minor 2) RenderRows' two seams, handed to the
  ---                   flow unchanged. A host tab draws its own content, so neither reaches one.
  ---   rerender        (minor 8) function(ctx): a tab click sets `ctx.activeTab` and calls this
  ---                   instead of ClearScroll and a render of its own, so the host's whole redraw
  ---                   (its chrome above, its refreshers after) runs. A raise is reported.
  --- Otherwise a tab click re-renders with the same `opts`. All four are off by default.
  function O.RenderTabbedSchema(ctx, pageKey, afterGroup, pairWith, opts)
    opts = type(opts) == "table" and opts or NO_OPTS
    local rows = lib.__GateClients(d.rowsForPage(pageKey, ctx.unit) or {})
    local groups, byGroup, drawable = partition(rows)
    if not O.AceGUI then return {}, {} end

    local skip = untabbedGroups(opts, groups, drawable, afterGroup)
    local tabs, bespoke = collectTabs(groups, byGroup, opts.tabs, skip)
    if #tabs == 0 then
      -- Reported only when the page has no group at all: one whose groups are all kept off the
      -- strip by untabbedSkipRender is not an authoring defect.
      if #groups == 0 then print(lib.STRINGS.NO_GROUPS:format(tostring(pageKey))) end
      renderBody(ctx, opts, nil, rows, { afterGroup = afterGroup, pairWith = pairWith })
      return groups, {}
    end
    settleActiveTab(ctx, tabs)

    O.TabStrip(ctx, {
      tabs  = tabs,
      value = ctx.activeTab,
      onSelect = function(key) selectTab(ctx, key, pageKey, afterGroup, pairWith, opts) end,
    })

    local active = ctx.activeTab
    renderBody(ctx, opts, bespoke[active], byGroup[active],
      { afterGroup = afterGroup, pairWith = pairWith, noHeadings = true, group = active,
        pageKey = pageKey })

    local keys = {}
    for i, t in ipairs(tabs) do keys[i] = t.key end
    return groups, keys
  end
end
