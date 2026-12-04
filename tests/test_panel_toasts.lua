-- tests/test_panel_toasts.lua — the Toasts page (toast spec
-- docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md §9, §13.2): settings/SchemaToasts.lua's
-- per-feed rows and settings/PanelToasts.lua's banner, strip, filter, acts and Defaults. Runs after
-- tests/test_toast_blizz.lua with the addon brought up; every case puts back the settings it wrote,
-- the banner's pick and the tab.

local T = _G.LH_TEST
local NS, mocks = T.NS, T.mocks
local assertEqual, assertTrue, assertFalse = T.assertEqual, T.assertTrue, T.assertFalse

local S = dofile("tests/panel_support.lua")
local AceGUI = S.AceGUI

-- The kit's mock AceGUI keeps every widget it made; each case here renders the page and kept a few
-- hundred, which took the run past the leak gate (testing-§15's register row: a leak to find, not a
-- budget to raise). Each case trims the list back to the length it found, as the Layout tab's suite
-- does; every reader slices after its own index or scans for its own labels.
local function test(name, fn)
  T.test(name, function()
    local mark = #AceGUI.__created
    local ok, err = pcall(fn)
    for i = #AceGUI.__created, mark + 1, -1 do AceGUI.__created[i] = nil end
    if not ok then error(err, 0) end
  end)
end
local show, findByLabel, widgetsOfType = S.show, S.findByLabel, S.widgetsOfType

local C = NS.Constants
local TP = NS.ToastsPage
local ST = NS.SchemaToasts
local O = NS.Options

local function prefix(fid) return "settings.toasts.feeds." .. fid .. "." end
local function stored(fid) return NS.db.profile.settings.toasts.feeds[fid] end

local function panel() return mocks.__subcategories["Toasts"] end

--- The widgets the page builds from here on, in creation order, while `fn` runs.
local function built(fn)
  local before = #AceGUI.__created
  fn()
  local out = {}
  for i = before + 1, #AceGUI.__created do out[#out + 1] = AceGUI.__created[i] end
  return out
end

--- Show the page on `fid` and tab `tab`, run `fn(widgets)` with that render's widgets, then put the
--- pick and the tab back (main, General) and every feed's settings as they were.
local function onPage(fid, tab, fn)
  local feeds = NS.db.profile.settings.toasts.feeds
  local saved, savedAlerts = {}, NS.db.profile.settings.toasts.hideAlerts
  for _, f in ipairs(C.TOAST_FEEDS) do saved[f] = NS.Util.DeepCopy(feeds[f]) end
  show(panel())
  local ctx = TP.ctx
  local widgets = built(function()
    ctx.activeTab = tab or "General"
    TP.Select(fid or "main")
  end)
  local ok, err = pcall(fn, widgets, ctx)
  for f, v in pairs(saved) do feeds[f] = v end
  NS.db.profile.settings.toasts.hideAlerts = savedAlerts
  NS.ToastModel.Rebuild()
  ctx.activeTab = "General"
  TP.Select("main")
  NS.Toasts:RefreshConfig()
  NS.GainFeed:Recompute()
  -- Off screen again, as a player leaves it: a page left shown keeps the library watching combat,
  -- and a later suite's bare PLAYER_REGEN_DISABLED would lock every settings page.
  panel():Hide()
  if not ok then error(err, 0) end
end

local function feedRows(fid)
  local out = {}
  for _, row in ipairs(NS.Schema.Schema) do
    if row.page == "Toasts" and row.feed == fid then out[#out + 1] = row end
  end
  return out
end

-- ── the Countdown tab (feedback round F25) ────────────────────────────────────────────────────

test("Toasts rows: the Countdown tab holds the bar's switch, the canonical bar block and its look (F25)", function()
  local P, leaves = prefix("main"), {}
  for _, row in ipairs(feedRows("main")) do
    if row.group == "Countdown" then leaves[#leaves + 1] = row.path:sub(#P + 1) end
  end
  assertEqual(leaves[1], "timerBar", "the switch first, moved from Motion")
  local have = {}
  for _, l in ipairs(leaves) do have[l] = true end
  for _, l in ipairs({ "barTexture", "barAlpha", "barColor", "useClassColorBar", "barTextureFromSkin",
                       "barColorFromSkin", "barHeight", "barPosition", "barDirection", "barFrom", "barTrack",
                       "barTrackColor" }) do
    assertTrue(have[l], "a Countdown row: " .. l)
  end
  for _, row in ipairs(feedRows("main")) do
    if row.group == "Motion" then assertTrue(row.path ~= P .. "timerBar", "no longer on Motion") end
  end
  local h = NS.Schema:FindRow(P .. "barHeight")
  assertEqual(h.min, 1); assertEqual(h.max, 12); assertEqual(h.default, 2, "today's 2 px")
  assertEqual(NS.Schema:FindRow(P .. "barPosition").default, "bottom")
  assertEqual(NS.Schema:FindRow(P .. "barDirection").default, "drain")
  assertEqual(NS.Schema:FindRow(P .. "barFrom").default, "left")
  assertEqual(NS.Schema:FindRow(P .. "barTrack").default, false, "the track off by default")
  -- options-ui-§22: a row that matters only while the bar is on is grayed, never hidden.
  -- (review of N2.4: a path here grays while the bar is ON, so it is a predicate on the bar being off)
  local saved = NS.Schema:Get(P .. "timerBar")
  for _, l in ipairs({ "barHeight", "barPosition", "barDirection", "barFrom", "barTrack" }) do
    local row = NS.Schema:FindRow(P .. l)
    assertEqual(type(row.disabledIf), "function", l .. ": a predicate")
    NS.Schema:Set(P .. "timerBar", true)
    assertFalse(row.disabledIf(row), l .. " is live with the bar on")
    NS.Schema:Set(P .. "timerBar", false)
    assertTrue(row.disabledIf(row), l .. " grays with the bar off")
    assertTrue(row.tooltip:find("Needs Countdown timer bar.", 1, true) ~= nil, l .. " says what it needs")
  end
  NS.Schema:Set(P .. "timerBar", saved)
end)

-- ── registration and chrome ──────────────────────────────────────────────────────────────────

test("Toasts page: registered as its own settings page, between General and Profiles", function()
  assertTrue(panel() ~= nil, "a Toasts subcategory")
  assertEqual(panel().name, "Toasts")
  local keys = {}
  for _, page in ipairs(O.__pages()) do keys[#keys + 1] = page.key end
  local at = {}
  for i, k in ipairs(keys) do at[k] = i end
  assertTrue(at.General ~= nil and at.Toasts ~= nil and at.Toasts > at.General, "Toasts after General")
  if at.Profiles then assertTrue(at.Toasts < at.Profiles, "and before Profiles") end
end)

test("Toasts page: the banner lists the three feeds, in order, and picks Loot first", function()
  onPage("main", "General", function(_, ctx)
    local dd = ctx.__bannerDropdown
    assertTrue(dd ~= nil, "the banner draws its picker")
    assertEqual(dd.labelText, "Feed")
    assertEqual(table.concat(dd.order, ","), "main,progress,extra")
    assertEqual(dd.list.main, "Loot"); assertEqual(dd.list.progress, "Progress", "F19's names")
    assertEqual(dd.list.extra, "Third feed")
    assertEqual(dd.value, "main")
  end)
end)

test("Toasts page: the strip is General, Layout, Style, Motion, Countdown, Behavior (F20, F25, F28)", function()
  onPage("main", "General", function(_, ctx)
    assertEqual(#ctx.__tabLayout.buttons, 6, "six tabs, the Layout tab second (N3.3b)")
    assertEqual(table.concat(ST.TABS, ","), "General,Layout,Style,Motion,Countdown,Behavior")
    local P = "settings.toasts.feeds.main."
    assertEqual(NS.Schema:FindRow(P .. "gap").group, "General", "gap and width are placement (F28)")
    assertEqual(NS.Schema:FindRow(P .. "width").group, "General")
    assertEqual(NS.Schema:FindRow(P .. "kinds.item").group, "Behavior", "the kinds are behavior (F28)")
    assertEqual(NS.Schema:FindRow(P .. "price").group, "Behavior")
    assertEqual(NS.Schema:FindRow("settings.toasts.hideAlerts").group, "General",
      "the page-wide alerts row on General, options-ui-§14's first tab")
    local groups, seen = {}, {}
    for _, row in ipairs(feedRows("main")) do
      if not seen[row.group] then seen[row.group] = true; groups[#groups + 1] = row.group end
    end
    assertEqual(table.concat(groups, ","), table.concat(ST.TABS, ","), "the rows' groups are the strip")
  end)
end)

test("Toasts page: picking a feed keeps the tab and filters the rows to that feed", function()
  local seen
  local saved = O.RenderRows
  -- The schema's rows only: the Presets row (#46 F63) is a nested path-less call from General's hook.
  O.RenderRows = function(ctx, rows, ...)
    if rows[1] and rows[1].path then seen = rows end
    return saved(ctx, rows, ...)
  end
  local ok, err = pcall(onPage, "main", "Style", function(_, ctx)
    TP.Select("progress")
    assertEqual(ctx.activeTab, "Style", "a feed pick keeps the tab (options-ui-§14)")
    assertEqual(ctx.unit, "progress")
    assertTrue(seen ~= nil and #seen > 0, "the Style tab drew rows")
    for _, row in ipairs(seen) do
      assertEqual(row.feed, "progress", row.path .. " is another feed's")
      assertEqual(row.group, "Style")
    end
    ctx.activeTab = "General"
    TP.Select("extra")
    local page = 0
    for _, row in ipairs(seen) do
      if row.feed == nil then page = page + 1; assertEqual(row.path, "settings.toasts.hideAlerts") end
      if row.feed then assertEqual(row.feed, "extra") end
    end
    assertEqual(page, 1, "the page-wide alert row is drawn under every feed's General tab (F28, options-ui-§14)")
    assertFalse(TP.Select("nosuch"), "an unknown feed is refused")
    assertEqual(TP.Selected(), "extra")
  end)
  O.RenderRows = saved
  if not ok then error(err, 0) end
end)

-- ── the rows (§9.2, §9.3) ────────────────────────────────────────────────────────────────────

test("Toasts rows: every feed emits the same leaves in the same order, stamped with its feed", function()
  local function leaves(fid)
    local out = {}
    for i, row in ipairs(feedRows(fid)) do
      assertEqual(row.page, "Toasts"); assertEqual(type(row.onChange), "function", row.path)
      out[i] = row.path:sub(#prefix(fid) + 1)
    end
    return table.concat(out, ",")
  end
  local main = leaves("main")
  assertTrue(#feedRows("main") >= 70, "the per-feed set is the whole page (" .. #feedRows("main") .. ")")
  assertEqual(leaves("progress"), main)
  assertEqual(leaves("extra"), main)
end)

test("Toasts rows: every path has a shipped default equal to the row's, and every FromSkin defaults true", function()
  for _, row in ipairs(NS.Schema.Schema) do
    if row.page == "Toasts" then
      local shipped = NS.SchemaLib.Read(NS.defaults.profile, row.path)
      assertTrue(shipped ~= nil, row.path .. " has no default in defaults/Profile.lua")
      if type(shipped) == "table" then
        for k, v in pairs(shipped) do assertEqual(row.default[k], v, row.path .. "." .. tostring(k)) end
      else
        assertEqual(row.default, shipped, row.path)
      end
      if row.path:sub(-8) == "FromSkin" then assertEqual(row.default, true, row.path .. " starts on the skin") end
    end
  end
end)

test("Toasts rows: the nudge sliders span the Feed's clamp, and the enter values are the Feed's words", function()
  for _, leaf in ipairs({ "x", "y" }) do
    local row = NS.Schema:FindRow(prefix("main") .. leaf)
    assertEqual(row.min, -C.TOAST_NUDGE_MAX); assertEqual(row.max, C.TOAST_NUDGE_MAX)
  end
  if NS.FeedLib then assertEqual(C.TOAST_NUDGE_MAX, NS.FeedLib.NUDGE_MAX) end
  local words = {}
  for i, o in ipairs(NS.Schema:FindRow(prefix("main") .. "enter").values) do words[i] = o.value end
  assertEqual(table.concat(words, ","), "none,fade,right,left,up,down")
  local slots = {}
  for i, o in ipairs(NS.Schema:FindRow(prefix("main") .. "slot").values) do slots[i] = o.value end
  assertEqual(table.concat(slots, ","), table.concat(C.TOAST_SLOTS, ","))
  assertEqual(NS.Schema:FindRow(prefix("main") .. "shown").max, C.TOAST_SHOWN_MAX)
  local gap = NS.Schema:FindRow(prefix("main") .. "gap")   -- F15: the space between toasts, named for it
  assertEqual(gap.label, "Gap between toasts (px)"); assertEqual(gap.min, 0); assertEqual(gap.max, 24)
  assertEqual(gap.default, 5, "today's spacing, kept")
  assertEqual(NS.Schema:FindRow(prefix("main") .. "timerBar").default, true, "the countdown bar on by default (F14)")
end)

test("Toasts rows: every color has its class companion beside it, but the kind palette, and none is disabled", function()
  local rows = feedRows("main")
  for i, row in ipairs(rows) do
    if row.type == "color" then
      assertEqual(row.disabledIf, nil, row.path .. ": a swatch is never disabled (anti-pattern #74)")
      if not row.path:find("%.colors%.") then
        local nxt = rows[i + 1]
        assertTrue(nxt and nxt.label == "Use class color", row.path .. " has its class companion beside it")
      end
    end
  end
  assertTrue(NS.Schema:FindRow(prefix("main") .. "useClassColorBgColor") ~= nil, "the background's class color")
end)

test("Toasts rows: the New appearances tooltip names only the glows this client can draw (F43, review)", function()
  -- red under: WoW Forever promising the item glow its uncollected-look check never answers there, or
  -- Retail leaving out the appearance toast's glow.
  local tip = NS.Schema:FindRow(prefix("main") .. "hl.appearance").tooltip
  assertTrue(tip:find("appearance toast", 1, true) ~= nil, "both clients: the appearance toast's glow named")
  if T.forever then
    assertTrue(tip:find("on an item", 1, true) == nil, "WoW Forever: no item glow promised")
  else
    assertTrue(tip:find("on an item whose appearance you do not have yet", 1, true) ~= nil,
      "Retail: the item's uncollected look named")
  end
  -- The item path the tooltip describes: the uncollected-look check answers on Retail only.
  local savedTC = _G.C_TransmogCollection
  rawset(_G, "C_TransmogCollection", { PlayerHasTransmogByItemInfo = function() return false end })
  local ok, got = pcall(NS.Compat.IsUncollectedLook, "|cff0070dd|Hitem:1234::::::::|h[Look]|h|r")
  rawset(_G, "C_TransmogCollection", savedTC)
  if not ok then error(got, 0) end
  if T.forever then
    assertEqual(got, nil, "WoW Forever: the item check stays silent (appearances is Retail's)")
  else
    assertEqual(got, true, "Retail: an uncollected look answers true")
  end
end)

test("Toasts rows: forever shows the Appearances kind row; the rows follow toastAppearances (F43)", function()
  for _, leaf in ipairs({ "kinds.appearance", "hl.appearance", "hl.appearanceSound" }) do
    local row = NS.Schema:FindRow(prefix("main") .. leaf)
    assertTrue(row.clients == C.FEATURE_CLIENTS.toastAppearances, leaf .. " is declared on toastAppearances")
  end
  local seen
  local saved = O.RenderRows
  O.RenderRows = function(ctx, rows, ...) seen = rows; return saved(ctx, rows, ...) end
  local ok, err = pcall(onPage, "main", "Behavior", function()
    local found = false
    for _, row in ipairs(seen or {}) do
      if row.path == prefix("main") .. "kinds.appearance" then found = true end
    end
    assertTrue(found, "drawn on both clients, WoW Forever too")
  end)
  O.RenderRows = saved
  if not ok then error(err, 0) end
end)

test("Toasts rows: a slot pick sets its growth and clears the nudge", function()
  onPage("main", "General", function()
    assertTrue(NS.Schema:Set(prefix("main") .. "slot", "TOPLEFT"))
    local f = stored("main")
    assertEqual(f.slot, "TOPLEFT"); assertEqual(f.grow, "down"); assertEqual(f.x, 0); assertEqual(f.y, 0)
    assertTrue(NS.Schema:Set(prefix("main") .. "slot", "BOTTOM"))
    assertEqual(stored("main").grow, "up")
  end)
end)

test("Toasts rows: a drag's nudge now lands through the Schema seam", function()
  onPage("main", "General", function()
    assertTrue(NS.Toasts:_Moved("progress", 40, -120))
    assertEqual(stored("progress").x, 40); assertEqual(stored("progress").y, -120)
  end)
end)

-- ── the acts (§9.1) ──────────────────────────────────────────────────────────────────────────

test("Toasts page: the band's one row carries New feed, Test feed, Unlock and Reset feed; Style carries Reset style to skin (F32)", function()
  onPage("main", "General", function(_, ctx)
    local texts = {}
    for i, w in ipairs(ctx.__bannerActs or {}) do texts[i] = w.text end
    assertEqual(table.concat(texts, ","), "New feed,Test feed,Unlock,Reset feed\226\128\166",
      "the identity control first, then the acts, beside the picker on the band's one row (options-ui-§14)")
    local scroll = NS.Options.EnsureScroll(ctx)
    for _, w in ipairs(scroll and scroll.children or {}) do
      assertTrue(w.text ~= "Test feed" and w.text ~= "Reset feed\226\128\166", "no act left on the General tab")
    end
  end)
  onPage("main", "Style", function(widgets)
    assertTrue(findByLabel(widgets, "Reset style to skin") ~= nil)
  end)
end)

test("Toasts page: the Behavior tab draws Hide sources with the set picker (F28)", function()
  onPage("progress", "Behavior", function(widgets)
    local group
    for _, w in ipairs(widgets) do if w.type == "InlineGroup" and w.titleText == "Hide sources" then group = w end end
    if not group then
      for _, w in ipairs(widgetsOfType(widgets, "InlineGroup")) do group = group or w end
    end
    assertTrue(group ~= nil, "the picker is drawn")
    assertEqual(#group.children, #C.SOURCE_OPTIONS, "one box per source")
    group.children[1].callbacks.OnValueChanged(nil, nil, true)
    assertTrue(stored("progress").hideSources[C.SOURCE_OPTIONS[1].value], "a ticked box hides that source")
    assertEqual(next(stored("main").hideSources), nil, "on the picked feed only")
  end)
end)

test("Toasts page: New feed turns on the next feed that is off and picks it; none left says so", function()
  onPage("main", "General", function()
    -- F19: Loot and Progress both ship on, so the third feed is the one New feed turns on.
    assertTrue(TP.AddFeed())
    assertTrue(stored("extra").enabled, "the third feed was the first off")
    assertEqual(TP.Selected(), "extra")
    local lines = {}
    local savedPrint = NS.Print
    NS.Print = function(line) lines[#lines + 1] = line end
    local res = TP.AddFeed()
    NS.Print = savedPrint
    assertFalse(res)
    assertEqual(lines[1], "All three feeds are on.")
    assertEqual(TP.Selected(), "extra", "nothing changed")
  end)
end)

test("Toasts page: Reset style to skin turns on exactly the feed's Style companions", function()
  onPage("extra", "Style", function()
    local companions = ST.StyleCompanions("extra")
    assertTrue(#companions >= 8, "the background, border, text and kind companions")
    for _, path in ipairs(companions) do
      assertTrue(path:find(prefix("extra"), 1, true) == 1, path)
      NS.Schema:Set(path, false)
    end
    NS.Schema:Set(prefix("extra") .. "width", 400)
    NS.Schema:Set(prefix("main") .. "fontFromSkin", false)
    assertTrue(TP.ResetStyle("extra"))
    for _, path in ipairs(companions) do assertEqual(NS.Schema:Get(path), true, path) end
    assertEqual(stored("extra").width, 400, "a stored pick is left alone")
    assertEqual(stored("main").fontFromSkin, false, "another feed is left alone")
  end)
end)

test("Toasts page: Reset feed resets only that feed", function()
  onPage("progress", "General", function()
    NS.Schema:Set(prefix("progress") .. "width", 444)
    NS.Schema:Set(prefix("progress") .. "kinds.item", true)
    NS.Schema:Set(prefix("main") .. "width", 333)
    assertTrue(TP.ResetFeed("progress"))
    assertEqual(stored("progress").width, NS.defaults.profile.settings.toasts.feeds.progress.width)
    assertEqual(stored("progress").kinds.item, false, "back to the Progress feed's own default")
    assertEqual(stored("main").width, 333, "another feed is untouched")
  end)
end)

test("Toasts page: the Defaults restore all three feeds and the alert row", function()
  onPage("main", "General", function(_, ctx)
    NS.Schema:Set(prefix("main") .. "width", 301)
    NS.Schema:Set(prefix("extra") .. "hold", 9)
    NS.Schema:Set("settings.toasts.hideAlerts", true)
    ctx.panel.defaultsOnClick()
    assertEqual(stored("main").width, 320)
    assertEqual(stored("extra").hold, 5)
    assertEqual(NS.db.profile.settings.toasts.hideAlerts, false)
    assertEqual(TP.DEFAULTS_TOOLTIP, "Restore every setting of all three toast feeds, and the Blizzard alert "
      .. "option, to their defaults. Other pages are not changed.")
  end)
end)

test("Toasts page: the Unlock act unlocks the feed, and a refused unlock says so", function()
  onPage("main", "General", function()
    local lines = {}
    local savedPrint = NS.Print
    NS.Print = function(line) lines[#lines + 1] = line end
    mocks.InCombatLockdown = function() return true end
    local ok, err = pcall(function()
      assertFalse(TP.ToggleUnlock("main"), "refused in combat")
      assertEqual(lines[1], "The feed cannot be unlocked now.")
    end)
    mocks.InCombatLockdown = function() return false end
    NS.Print = savedPrint
    if not ok then error(err, 0) end
    local unlocked = TP.ToggleUnlock("main")
    if unlocked then
      assertTrue(NS.State.toastUnlocked.main)
      assertFalse(TP.ToggleUnlock("main"), "the second press locks it again")
    end
    assertEqual(NS.State.toastUnlocked.main, nil)
  end)
end)

test("Toasts page: drawn under the disabled notice while the addon is off", function()
  local O2 = NS.Options
  local seenOpts
  local saved = O2.RenderTabbedSchema
  O2.RenderTabbedSchema = function(ctx, key, ag, pw, opts) seenOpts = opts; return saved(ctx, key, ag, pw, opts) end
  local ok, err = pcall(onPage, "main", "General", function()
    assertTrue(type(seenOpts.disabledFor) == "function")
    assertFalse(seenOpts.disabledFor(), "enabled: drawn live")
    local savedOff = NS.AddonIsOff
    NS.AddonIsOff = function() return true end
    local off = seenOpts.disabledFor()
    NS.AddonIsOff = savedOff
    assertTrue(off, "disabled: the page renders under the notice")
    assertTrue(type(seenOpts.disabledNotice) == "string" and seenOpts.disabledNotice ~= "")
    assertTrue(seenOpts.disabledNotice:find("Enable Loot History is ticked (the General page > Master controls)", 1, true)
      ~= nil, "the location string names the page and the tab (options-ui-§21)")
  end)
  O2.RenderTabbedSchema = saved
  if not ok then error(err, 0) end
end)

test("Toasts rows: Motion carries Exit beside Enter and the exit time (F31)", function()
  local P = prefix("main")
  local exit = NS.Schema:FindRow(P .. "exit")
  assertTrue(exit ~= nil and exit.group == "Motion", "an Exit row on Motion")
  assertEqual(exit.default, "fade")
  local words = {}
  for i, o in ipairs(exit.values) do words[i] = o.value end
  assertEqual(table.concat(words, ","), "none,fade,right,left,up,down", "the Enter list's choices")
  assertEqual(NS.Schema:FindRow(P .. "fade").label, "Exit time (seconds)", "the fade time is the exit's time")
end)

-- ── the R1 milestone review's fixes ─────────────────────────────────────────────────────────

test("Toasts page: the banner's Unlock follows an unlock made elsewhere (review of F32)", function()
  onPage("main", "General", function(_, ctx)
    local savedSet, feeds = NS.Toasts.SetUnlocked, NS.State.toastUnlocked
    local ok, err = pcall(function()
      NS.State.toastUnlocked.main = true             -- as /lh unlock toast or the anchor would leave it
      NS.Toasts:OnUnlockChanged("main")
      local texts = {}
      for i, w in ipairs(ctx.__bannerActs or {}) do texts[i] = w.text end
      assertEqual(texts[3], "Lock", "the act reads the live state")
    end)
    feeds.main = nil
    NS.Toasts.SetUnlocked = savedSet
    if not ok then error(err, 0) end
  end)
end)

test("Toasts page: while the addon is disabled the banner's acts refuse with the one disabled line (review of F32)", function()
  onPage("main", "General", function(_, ctx)
    local savedTest, tested = NS.Toasts.Test, false
    NS.Toasts.Test = function() tested = true; return 1 end
    local lines, savedPrint = {}, NS.Print
    NS.Print = function(line) lines[#lines + 1] = line end
    NS.Schema:Set("settings.enabled", false)
    local ok, err = pcall(function()
      local act = ctx.__bannerActs[2]
      assertEqual(act.text, "Test feed")
      act.callbacks.OnClick(act)
      assertFalse(tested, "no sample pushed while disabled")
      assertTrue(lines[1] ~= nil and lines[1]:find("enable", 1, true) ~= nil, "the disabled line: " .. tostring(lines[1]))
    end)
    NS.Print = savedPrint
    NS.Schema:Set("settings.enabled", true)
    NS.Toasts.Test = savedTest
    if not ok then error(err, 0) end
  end)
end)

-- ── the Style tab's Icon group (#43, F47) ────────────────────────────────────────────────────────

test("Toasts rows: icon group rows in order (F47: Show icon, Size, Zoom, Opacity, then the border block)", function()
  local P, subs, leaves, seen = prefix("main"), {}, {}, {}
  for _, row in ipairs(feedRows("main")) do
    if row.group == "Style" then
      if not seen[row.subgroup] then seen[row.subgroup] = true; subs[#subs + 1] = row.subgroup end
      if row.subgroup == "Icon" then leaves[#leaves + 1] = row.path:sub(#P + 1) end
    end
  end
  assertEqual(table.concat(subs, ","), "Background,Border,Text,Icon,Size,Kind colors", "Icon after Text")
  assertEqual(table.concat(leaves, ","), table.concat({ "iconShow", "iconSize", "iconZoom", "iconAlpha",
    "iconBorderStyle", "iconBorderSize", "iconBorderColor", "useClassColorIconBorder", "iconBorderStyleFromSkin",
    "iconBorderColorFromSkin", "iconBorderByQuality" }, ","))
  for _, row in ipairs(feedRows("main")) do
    if row.subgroup == "Size" then assertTrue(row.path ~= P .. "iconSize", "Icon size moved off Size") end
  end
  local zoom, alpha = NS.Schema:FindRow(P .. "iconZoom"), NS.Schema:FindRow(P .. "iconAlpha")
  assertEqual(zoom.min, 0); assertEqual(zoom.max, 0.3); assertEqual(zoom.step, 0.01); assertTrue(zoom.isPercent)
  assertEqual(zoom.default, 0.07, "today's crop"); assertEqual(zoom.label, "Zoom (%)", "options-ui-§21: the unit")
  assertEqual(alpha.min, 0); assertEqual(alpha.max, 1); assertEqual(alpha.step, 0.05); assertTrue(alpha.isPercent)
  assertEqual(alpha.default, 1); assertEqual(alpha.label, "Opacity")
  assertEqual(NS.Schema:FindRow(P .. "iconShow").label, "Show icon")
  assertEqual(NS.Schema:FindRow(P .. "iconShow").default, true)
  assertEqual(NS.Schema:FindRow(P .. "iconBorderByQuality").label, "Use the quality color")
  assertEqual(NS.Schema:FindRow(P .. "iconBorderByQuality").default, false)
  assertEqual(NS.Schema:FindRow(P .. "iconBorderStyleFromSkin").default, true, "the skin's edge by default")
  -- options-ui-§22: Size, Zoom and Opacity matter only while Show icon is on, so they gray, never hide.
  local saved = NS.Schema:Get(P .. "iconShow")
  for _, l in ipairs({ "iconSize", "iconZoom", "iconAlpha" }) do
    local row = NS.Schema:FindRow(P .. l)
    assertEqual(type(row.disabledIf), "function", l .. ": a predicate")
    NS.Schema:Set(P .. "iconShow", true)
    assertFalse(row.disabledIf(row), l .. " is live with the icon on")
    NS.Schema:Set(P .. "iconShow", false)
    assertTrue(row.disabledIf(row), l .. " grays with the icon off")
    assertTrue(row.tooltip:find("Needs Show icon.", 1, true) ~= nil, l .. " says what it needs")
  end
  NS.Schema:Set(P .. "iconShow", saved)
  -- Use the quality color colors only the icon's own edge: gray under Show icon off or the skin's border.
  local q, savedSkin = NS.Schema:FindRow(P .. "iconBorderByQuality"), NS.Schema:Get(P .. "iconBorderStyleFromSkin")
  assertEqual(type(q.disabledIf), "function", "the quality row: a predicate")
  NS.Schema:Set(P .. "iconShow", true); NS.Schema:Set(P .. "iconBorderStyleFromSkin", false)
  assertFalse(q.disabledIf(q), "live with the icon on and its own edge")
  NS.Schema:Set(P .. "iconBorderStyleFromSkin", true)
  assertTrue(q.disabledIf(q), "gray under the skin's border")
  NS.Schema:Set(P .. "iconBorderStyleFromSkin", false); NS.Schema:Set(P .. "iconShow", false)
  assertTrue(q.disabledIf(q), "gray with the icon off")
  assertTrue(q.tooltip:find("Needs Show icon on and Use the skin's border off.", 1, true) ~= nil, "says what it needs")
  NS.Schema:Set(P .. "iconShow", saved); NS.Schema:Set(P .. "iconBorderStyleFromSkin", savedSkin)
end)

test("Toasts page: the Style tab draws the Icon group's rows (F47)", function()
  onPage("main", "Style", function(widgets)
    for _, label in ipairs({ "Show icon", "Zoom (%)", "Opacity", "Use the quality color" }) do
      assertTrue(findByLabel(widgets, label) ~= nil, "drawn: " .. label)
    end
  end)
end)

-- ── the Presets row (#46 F63, the settings half) ─────────────────────────────────────────────

local TPr = NS.ToastPresets
local APPLY_TEXT = "Apply preset\226\128\166"

--- The Presets row's dropdown and button among `widgets`.
local function presetsRow(widgets)
  local dd, btn
  for _, w in ipairs(widgets) do
    if w.type == "Dropdown" and w.labelText == "Preset" then dd = w end
    if w.type == "Button" and w.text == APPLY_TEXT then btn = w end
  end
  return dd, btn
end

--- Run `fn` with the live feeds and the gain feed held (onPage puts both back on the profile's own
--- feeds on its way out): a preset's kinds would otherwise register capture rows and seed baselines
--- for a few lines of a case (the leak gate, tests/run.lua).
local function held(fn)
  local Toasts, GF = NS.Toasts, NS.GainFeed
  local refresh, recompute = Toasts.RefreshConfig, GF.Recompute
  Toasts.RefreshConfig, GF.Recompute = function() end, function() end
  local ok, err = pcall(fn)
  Toasts.RefreshConfig, GF.Recompute = refresh, recompute
  if not ok then error(err, 0) end
end

--- Run `fn(shown)` with StaticPopup_Show recording every show.
local function withPopups(fn)
  local real, shown = mocks.StaticPopup_Show, {}
  mocks.StaticPopup_Show = function(which, a, b, data) shown[#shown + 1] = { which, a, b, data }; return {} end
  local ok, err = pcall(fn, shown)
  mocks.StaticPopup_Show = real
  if not ok then error(err, 0) end
end

test("Toasts page: General draws a page-wide Presets row after the alert row: the four presets and Apply preset... (#46 F63)", function()
  onPage("progress", "General", function(widgets)
    local dd, btn = presetsRow(widgets)
    assertTrue(dd ~= nil, "a Preset dropdown on General, on any feed")
    assertTrue(btn ~= nil, "an Apply preset... button")
    assertEqual(table.concat(dd.order, ","), "simple,intermediate,advanced,expert", "the four, in order")
    assertEqual(dd.list.simple, "Simple - 1 feed")
    assertEqual(dd.list.intermediate, "Intermediate - 1 feed")
    assertEqual(dd.list.advanced, "Advanced - 2 feeds")
    assertEqual(dd.list.expert, "Expert - 3 feeds")
    local at = {}
    for i, w in ipairs(widgets) do
      if w.type == "Heading" and w.text == ST.ALERTS_SUBGROUP then at.alerts = i end
      if w.type == "Heading" and w.text == TP.PRESETS_SUBGROUP then at.presets = i end
      if w == dd then at.dd = i end
    end
    assertEqual(TP.PRESETS_SUBGROUP, "Presets (all feeds)")
    assertTrue(at.alerts and at.presets and at.alerts < at.presets and at.presets < at.dd,
      "under its own heading, after the alert row's")
  end)
  onPage("main", "Style", function(widgets)
    assertTrue(presetsRow(widgets) == nil, "General only")
  end)
end)

test("Toasts page: the Presets dropdown shows the preset the feeds match, or none (#46 F63)", function()
  onPage("main", "General", function(_, ctx)
    held(function()
      TPr.Apply("expert")
      local dd = presetsRow(built(function() TP.Select("main") end))
      assertEqual(dd.value, "expert", "a render shows the match")
      -- An apply may redraw the page (a newer dropdown) or only refresh it (the same one): read the live one.
      local function live()
        for i = #AceGUI.__created, 1, -1 do
          local w = AceGUI.__created[i]
          if w.type == "Dropdown" and w.labelText == "Preset" and not w.__released then return w end
        end
      end
      TPr.Apply("simple")
      O.RefreshPanel(ctx, false)
      assertEqual(live().value, "simple", "a refresh follows a preset applied elsewhere")
      NS.Schema:Set(prefix("main") .. "shown", 9)
      O.RefreshPanel(ctx, false)
      assertEqual(live().value, nil, "an edited feed matches none")
    end)
  end)
end)

test("Toasts page: Apply preset... asks first through the preset confirm, and Accept applies (#46 F63)", function()
  onPage("main", "General", function()
    held(function()
      withPopups(function(shown)
        TPr.Apply("advanced")
        local dd, btn = presetsRow(built(function() TP.Select("main") end))
        dd:__fire("OnValueChanged", "expert")
        assertEqual(dd.value, "expert", "the pick shows")
        assertEqual(TPr.Match(), "advanced", "a pick writes nothing")
        btn:__fire("OnClick")
        assertEqual(#shown, 1, "a confirm")
        assertEqual(shown[1][1], TPr.POPUP); assertEqual(shown[1][2], "Expert")
        assertEqual(shown[1][4].name, "expert")
        assertEqual(TPr.Match(), "advanced", "nothing is written before the confirm")
        mocks.StaticPopupDialogs[TPr.POPUP].OnAccept(nil, shown[1][4])
        assertEqual(TPr.Match(), "expert", "Accept applies")
      end)
    end)
  end)
end)

test("Toasts page: Apply preset... with nothing picked or matched says so and asks nothing (#46 F63)", function()
  onPage("main", "General", function()
    held(function()
      withPopups(function(shown)
        NS.Schema:Set(prefix("main") .. "shown", 9)
        local dd, btn = presetsRow(built(function() TP.Select("main") end))
        assertEqual(dd.value, nil)
        local out = {}
        local cf = mocks.DEFAULT_CHAT_FRAME
        local old = cf.AddMessage
        cf.AddMessage = function(_, l) out[#out + 1] = l end
        local ok, err = pcall(btn.__fire, btn, "OnClick")
        cf.AddMessage = old
        if not ok then error(err, 0) end
        assertEqual(#shown, 0, "no confirm")
        assertEqual(out[#out], NS.PREFIX .. " Pick a toast preset first.")
      end)
    end)
  end)
end)
