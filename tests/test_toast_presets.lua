-- tests/test_toast_presets.lua — the toast presets (#46 F61, F63's slash half;
-- docs/superpowers/specs/2026-12-04-46-feedback-round-5-design.md): the preset data and its builder
-- (defaults/ToastPresets.lua), the apply, match, snapshot and restore (modules/ToastPresets.lua), the
-- hidden `settings.toasts.presetPickerSeen` row, and `/lh toast preset [name]` with its alias
-- `/lh preset toast [name]` and its confirm. The v20 step that marks stored profiles seen is pinned
-- beside the other settings steps, in tests/test_views.lua.
--
-- Runs after tests/test_toast_test.lua, with the whole addon brought up; every case runs on a deep
-- copy of the feeds and puts the profile's own back.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

local C = NS.Constants
local TPr = NS.ToastPresets
local D = NS.ToastPresetData
local PD = NS.defaults.profile.settings.toasts.feeds
local KINDS = { "item", "money", "currency", "reputation", "appearance", "xp", "skill" }

local function feeds() return NS.db.profile.settings.toasts.feeds end
local function prefix(fid) return "settings.toasts.feeds." .. fid .. "." end

--- Run `fn` on deep copies of the stored feeds, putting the profile's own back however it ends. The
--- live feeds and the gain feed do not follow the copies (Toasts:RefreshConfig and GainFeed:Recompute
--- are held for the case): these cases pin the stored fields and the one message, and a preset's
--- kinds would otherwise register capture rows and seed baselines that outlive the case (the leak
--- gate's budget, tests/run.lua). One real SETTINGS_CHANGED "toasts" on the way out puts both back
--- on the profile's own feeds.
local function withFeeds(fn)
  local t, Toasts, GF = NS.db.profile.settings.toasts, NS.Toasts, NS.GainFeed
  local saved, refresh, recompute = t.feeds, Toasts.RefreshConfig, GF.Recompute
  t.feeds = NS.Util.DeepCopy(saved)
  Toasts.RefreshConfig, GF.Recompute = function() end, function() end
  local ok, err = pcall(fn)
  t.feeds = saved
  Toasts.RefreshConfig, GF.Recompute = refresh, recompute
  NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "toasts")
  if not ok then error(err, 0) end
end

--- One feed's preset fields as a line: "on BOTTOMRIGHT -220,180 up shown 4 q1 kinds item,money".
local function line(f)
  if f.enabled == false and f.slot == nil then return "off" end
  local ks = {}
  for _, k in ipairs(KINDS) do if f.kinds[k] then ks[#ks + 1] = k end end
  return ("%s %s %s,%s %s shown %s q%s kinds %s"):format(f.enabled and "on" or "off", tostring(f.slot),
    tostring(f.x), tostring(f.y), tostring(f.grow), tostring(f.shown), tostring(f.minQuality), table.concat(ks, ","))
end

--- Every chat line `fn` printed, in order, tags included.
local function chatDuring(fn)
  local cf, out = M.DEFAULT_CHAT_FRAME, {}
  local old = cf.AddMessage
  cf.AddMessage = function(_, l) out[#out + 1] = l end
  local ok, err = pcall(fn)
  cf.AddMessage = old
  if not ok then error(err, 0) end
  return out
end

-- ── the data ─────────────────────────────────────────────────────────────────────────────────

test("ToastPresets: four presets, in the picker's order, each with its label and feed count", function()
  assertEqual(table.concat(TPr.Names(), ","), "simple,intermediate,advanced,expert")
  local labels, counts = {}, {}
  for _, id in ipairs(TPr.Names()) do
    labels[#labels + 1] = TPr.Label(id); counts[#counts + 1] = TPr.FeedCount(id)
    assertTrue(type(TPr.Description(id)) == "string" and TPr.Description(id) ~= "", id .. " has a description")
  end
  assertEqual(table.concat(labels, ","), "Simple,Intermediate,Advanced,Expert")
  assertEqual(table.concat(counts, ","), "1,1,2,3")
  assertEqual(TPr.Find("EXPERT"), "expert", "a name matches in any case")
  assertEqual(TPr.Find("Intermediate"), "intermediate", "and by its label")
  assertEqual(TPr.Find("nope"), nil)
  assertTrue(TPr.Description("expert"):find("a Wallet feed (the third feed)", 1, true) ~= nil,
    "Expert calls the third feed the Wallet")
end)

test("ToastPresets: each preset's fields are the spec's table, and only the preset fields", function()
  -- red under: a kind, a spot, a Shown at once or a minimum quality off the spec's table, or a field
  -- outside enabled, kinds, slot, x, y, grow, shown and minQuality.
  local want = {
    simple = { main = "on BOTTOMRIGHT -220,180 up shown 4 q1 kinds item,money,currency",
               progress = "off", extra = "off" },
    intermediate = { main = "on BOTTOMRIGHT -220,180 up shown 6 q0 kinds item,money,currency,reputation,appearance,xp,skill",
                     progress = "off", extra = "off" },
    advanced = { main = "on BOTTOMRIGHT -220,180 up shown 5 q0 kinds item,money,currency,appearance",
                 progress = "on TOP 0,-40 down shown 5 q0 kinds reputation,xp,skill", extra = "off" },
    expert = { main = "on BOTTOMRIGHT -220,180 up shown 5 q0 kinds item,appearance",
               progress = "on TOP 0,-40 down shown 5 q0 kinds reputation,xp,skill",
               extra = "on BOTTOMRIGHT -552,180 up shown 3 q0 kinds money,currency" },
  }
  local allowed = {}
  for _, f in ipairs(D.FIELDS) do allowed[f] = true end
  assertEqual(table.concat(D.FIELDS, ","), "enabled,kinds,slot,x,y,grow,shown,minQuality")
  for id, byFeed in pairs(want) do
    local got = D.Fields(id, PD)
    for _, fid in ipairs(C.TOAST_FEEDS) do
      assertEqual(line(got[fid]), byFeed[fid], id .. " " .. fid)
      for k in pairs(got[fid]) do assertTrue(allowed[k], id .. " " .. fid .. " sets only preset fields: " .. k) end
    end
  end
  assertEqual(D.Fields("nope", PD), nil)
end)

test("ToastPresets: Advanced equals a new profile's feeds on every field it sets", function()
  -- red under: defaults/Profile.lua's feeds and the Advanced preset drifting apart.
  local got = D.Fields("advanced", PD)
  for _, fid in ipairs(C.TOAST_FEEDS) do
    for _, field in ipairs(D.FIELDS) do
      local v = got[fid][field]
      if field == "kinds" and v then
        for _, k in ipairs(KINDS) do assertEqual(v[k], PD[fid].kinds[k], fid .. " kinds." .. k) end
      elseif v ~= nil then
        assertEqual(v, PD[fid][field], fid .. " " .. field)
      end
    end
  end
  assertEqual(TPr.Match(PD), "advanced", "the shipped feeds match Advanced")
end)

test("ToastPresets: Expert's Wallet sits left of Loot, from Loot's x and the profile's Loot width", function()
  -- red under: a constant x, one read off the shipped width rather than the profile's, or no gap.
  local function walletX(width)
    local f = NS.Util.DeepCopy(PD)
    f.main.width = width
    return D.Fields("expert", f).extra.x
  end
  assertEqual(walletX(320), -220 - 320 - 12)
  assertEqual(walletX(250), -220 - 250 - 12, "a narrower Loot pulls the Wallet in")
  assertEqual(walletX(500), -C.TOAST_NUDGE_MAX, "held inside the nudge range")
  withFeeds(function()
    NS.Schema:Set(prefix("main") .. "width", 280)
    assertTrue(TPr.Apply("expert"))
    assertEqual(feeds().extra.x, -220 - 280 - 12, "the apply reads the width at apply time")
  end)
end)

-- ── the apply ────────────────────────────────────────────────────────────────────────────────

test("ToastPresets: Apply writes every feed in ONE SetMany, sends ONE SETTINGS_CHANGED, and keeps the look", function()
  -- red under: a write per feed or per row, a SETTINGS_CHANGED per row, the slot row's onChange
  -- resetting the preset's offsets and grow, or a style, layout or highlight leaf touched.
  withFeeds(function()
    NS.Schema:Set(prefix("main") .. "fontSize", 17)
    NS.Schema:Set(prefix("extra") .. "hold", 9)
    NS.Schema:Set(prefix("progress") .. "hl.mount", false)
    feeds().main.layouts = { GOLD = { kind = "GOLD", slots = {} } }
    local S, calls, reasons = NS.Schema, 0, {}
    local real = S.SetMany
    S.SetMany = function(self, ...) calls = calls + 1; return real(self, ...) end
    local ev = NS.NewBusTarget()
    ev:RegisterMessage(NS.MSG.SETTINGS_CHANGED, function(_, r) reasons[#reasons + 1] = r end)
    local ok, res = pcall(TPr.Apply, "expert")
    ev:UnregisterAllMessages()
    S.SetMany = real
    if not ok then error(res, 0) end
    assertTrue(res, "the apply answered true")
    assertEqual(calls, 1, "one batch")
    assertEqual(table.concat(reasons, ","), "toasts", "one SETTINGS_CHANGED")
    local f = feeds()
    assertEqual(line(f.extra), "on BOTTOMRIGHT -552,180 up shown 3 q0 kinds money,currency",
      "the Wallet's offsets survive the slot row's onChange")
    assertEqual(line(f.main), "on BOTTOMRIGHT -220,180 up shown 5 q0 kinds item,appearance")
    assertEqual(line(f.progress), "on TOP 0,-40 down shown 5 q0 kinds reputation,xp,skill")
    assertEqual(f.main.fontSize, 17, "a style leaf is untouched")
    assertEqual(f.extra.hold, 9, "a motion leaf is untouched")
    assertEqual(f.progress.hl.mount, false, "a highlight is untouched")
    assertTrue(f.main.layouts.GOLD ~= nil, "a stored layout is untouched")
    assertEqual(TPr.Match(), "expert")
    assertEqual(NS.SchemaToasts.dropping, nil, "the drop flag is always cleared")
  end)
end)

test("ToastPresets: an off feed keeps its own placement and kinds", function()
  withFeeds(function()
    assertTrue(TPr.Apply("expert"))
    assertTrue(TPr.Apply("simple"))
    local f = feeds()
    assertEqual(f.extra.enabled, false); assertEqual(f.progress.enabled, false)
    assertEqual(f.extra.x, -552, "the Wallet's spot is kept for the next time it is turned on")
    assertEqual(f.extra.kinds.item, false, "and what it showed")
    assertEqual(TPr.Match(), "simple")
  end)
end)

test("ToastPresets: Match answers nil once a feed is moved off the preset", function()
  withFeeds(function()
    assertTrue(TPr.Apply("intermediate"))
    assertEqual(TPr.Match(), "intermediate")
    NS.Schema:Set(prefix("main") .. "shown", 2)
    assertEqual(TPr.Match(), nil)
    assertEqual(TPr.Match({}), nil, "an empty table matches nothing")
  end)
end)

test("ToastPresets: Snapshot and Restore round-trip the preset fields in one SETTINGS_CHANGED", function()
  -- red under: a restore that misses a feed, a kind or an offset, one write per row, or a restore into
  -- a profile other than the one the snapshot was taken on.
  withFeeds(function()
    NS.Schema:Set(prefix("extra") .. "enabled", true)
    NS.Schema:Set(prefix("main") .. "kinds.xp", true)
    local before = {}
    for _, fid in ipairs(C.TOAST_FEEDS) do before[fid] = line(feeds()[fid]) end
    local snap = TPr.Snapshot()
    assertEqual(snap.profile, NS.db:GetCurrentProfile())
    assertTrue(TPr.Apply("expert"))
    snap.feeds.main.slot = snap.feeds.main.slot   -- the snapshot is plain data
    local reasons = {}
    local ev = NS.NewBusTarget()
    ev:RegisterMessage(NS.MSG.SETTINGS_CHANGED, function(_, r) reasons[#reasons + 1] = r end)
    local ok = TPr.Restore(snap)
    ev:UnregisterAllMessages()
    assertTrue(ok, "the restore answered true")
    assertEqual(#reasons, 1, "one SETTINGS_CHANGED")
    for _, fid in ipairs(C.TOAST_FEEDS) do assertEqual(line(feeds()[fid]), before[fid], fid .. " is back") end
    local other = NS.Util.DeepCopy(snap)
    other.profile = "Some other profile"
    local refused, why = TPr.Restore(other)
    assertEqual(refused, false); assertEqual(why, "another profile")
    assertEqual(TPr.Restore(nil), false)
  end)
end)

-- ── the hidden row ───────────────────────────────────────────────────────────────────────────

test("ToastPresets: presetPickerSeen is a hidden row defaulting to false", function()
  local row = NS.Schema:FindRow("settings.toasts.presetPickerSeen")
  assertTrue(row ~= nil, "a schema row")
  assertEqual(row.type, "bool"); assertEqual(row.default, false); assertEqual(row.skipRender, true)
  assertEqual(NS.defaults.profile.settings.toasts.presetPickerSeen, false)
  assertTrue(row.page ~= NS.SchemaToasts.PAGE, "the Toasts page's Defaults never put it back")
end)

-- ── the slash verb and its confirm ───────────────────────────────────────────────────────────

--- Run `fn(shown)` with StaticPopup_Show recording every show.
local function withPopups(fn)
  local real, shown = M.StaticPopup_Show, {}
  M.StaticPopup_Show = function(which, a, b, data) shown[#shown + 1] = { which, a, b, data }; return {} end
  local ok, err = pcall(fn, shown)
  M.StaticPopup_Show = real
  if not ok then error(err, 0) end
end

test("Slash: /lh toast preset <name> asks first, applies on Accept, and keeps the look", function()
  -- red under: an apply before the confirm, a popup that names no preset, or an Accept that does not apply.
  withFeeds(function()
    withPopups(function(shown)
      NS.Schema:Set(prefix("main") .. "fontSize", 15)
      NS.Slash:OnSlash("toast preset Expert")
      assertEqual(#shown, 1, "a confirm")
      assertEqual(shown[1][1], TPr.POPUP); assertEqual(shown[1][2], "Expert")
      assertEqual(shown[1][4].name, "expert")
      assertEqual(feeds().extra.enabled, false, "nothing is written before the confirm")
      local d = M.StaticPopupDialogs[TPr.POPUP]
      assertTrue(d.text:find("Their look is kept", 1, true) ~= nil, "the confirm says the look is kept")
      assertTrue(d.text:find("where your toast feeds sit and what they show", 1, true) ~= nil,
        "and that placement and contents are replaced")
      local out = chatDuring(function() d.OnAccept(nil, shown[1][4]) end)
      assertEqual(TPr.Match(), "expert", "Accept applies")
      assertEqual(feeds().main.fontSize, 15)
      assertEqual(out[#out], NS.PREFIX .. " Toast preset applied: Expert.")
    end)
  end)
end)

test("Slash: /lh preset toast <name> is /lh toast preset <name>", function()
  withFeeds(function()
    withPopups(function(shown)
      NS.Slash:OnSlash("preset toast simple")
      assertEqual(#shown, 1); assertEqual(shown[1][1], TPr.POPUP); assertEqual(shown[1][4].name, "simple")
      local out = chatDuring(function() NS.Slash:OnSlash("preset farm simple") end)
      assertEqual(out[1], NS.PREFIX .. " Usage: /lh preset [toast]", "toast is its only target")
      out = chatDuring(function() NS.Slash:OnSlash("preset") end)
      assertEqual(out[1], NS.PREFIX .. " Usage: /lh preset toast [name]")
      out = chatDuring(function() NS.Slash:OnSlash("lock tooltip") end)
      assertEqual(out[1], NS.PREFIX .. " Usage: /lh lock [history | toast | farm]", "the other verbs' usage is unchanged")
      assertEqual(#shown, 1, "no other confirm")
    end)
  end)
end)

test("Slash: an unknown preset prints the valid names; no name opens the picker, or names them", function()
  withPopups(function(shown)
    local out = chatDuring(function() NS.Slash:OnSlash("toast preset Hard") end)
    assertEqual(#out, 1, "one line")
    assertEqual(out[1], NS.PREFIX .. " No toast preset is called Hard. Presets: Simple, Intermediate, Advanced, Expert.")
    local saved = NS.ShowToastPresetPicker
    NS.ShowToastPresetPicker = nil
    out = chatDuring(function() NS.Slash:OnSlash("toast preset") end)
    assertEqual(out[1], NS.PREFIX .. " Toast presets: Simple, Intermediate, Advanced, Expert. Type /lh toast preset <name>.")
    local opened = 0
    NS.ShowToastPresetPicker = function() opened = opened + 1; return true end
    local ok, err = pcall(function()
      out = chatDuring(function() NS.Slash:OnSlash("preset toast") end)
      assertEqual(opened, 1, "the picker opens when it is loaded")
      assertEqual(#out, 0, "and nothing is printed")
    end)
    NS.ShowToastPresetPicker = saved
    if not ok then error(err, 0) end
    assertEqual(#shown, 0, "no confirm")
  end)
end)

test("Slash: the toast help row names preset, and preset sits right after toast", function()
  local at
  for i, c in ipairs(NS.COMMANDS) do if c[1] == "toast" then at = i end end
  assertTrue(NS.COMMANDS[at][2]:find("toast preset [name]", 1, true) ~= nil)
  assertEqual(NS.COMMANDS[at + 1][1], "preset")
end)
