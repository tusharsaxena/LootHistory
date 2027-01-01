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
  if f.enabled == false then return "off" end
  local ks = {}
  for _, k in ipairs(KINDS) do if f.kinds[k] then ks[#ks + 1] = k end end
  return ("%s %s %s,%s %s shown %s q%s kinds %s"):format(f.enabled and "on" or "off", tostring(f.slot),
    tostring(f.x), tostring(f.y), tostring(f.grow), tostring(f.shown), tostring(f.minQuality), table.concat(ks, ","))
end

--- `v` as one comparable string, table keys sorted, so two whole feeds compare by value.
local function ser(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local out = {}
  for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. ser(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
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

test("ToastPresets: each preset's fields are the spec's table, laid on each feed's own defaults (#50 F76)", function()
  -- red under: a kind, a spot, a Maximum toasts or a minimum quality off the spec's table, or a feed
  -- field outside enabled, kinds, slot, x, y, grow, shown and minQuality that is not the feed's own
  -- default (an off feed included: its defaults with enabled = false).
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
  local preset = {}
  for _, f in ipairs(D.FIELDS) do preset[f] = true end
  assertEqual(table.concat(D.FIELDS, ","), "enabled,kinds,slot,x,y,grow,shown,minQuality")
  for id, byFeed in pairs(want) do
    local got = D.Fields(id)
    for _, fid in ipairs(C.TOAST_FEEDS) do
      local f = got[fid]
      assertEqual(line(f), byFeed[fid], id .. " " .. fid)
      if byFeed[fid] == "off" then
        local d = NS.Util.DeepCopy(PD[fid])
        d.enabled = false
        assertEqual(ser(f), ser(d), id .. " " .. fid .. ": an off feed is its defaults, turned off")
      end
      -- #51 F83: each preset's own layouts are its; tests below pin them.
      for k, v in pairs(PD[fid]) do
        if not preset[k] and k ~= "layouts" then
          assertEqual(ser(f[k]), ser(v), id .. " " .. fid .. " " .. k .. " is the default")
        end
      end
      for k in pairs(f) do assertTrue(PD[fid][k] ~= nil, id .. " " .. fid .. " carries only feed fields: " .. k) end
    end
  end
  assertEqual(D.Fields("nope"), nil)
  local a, b = D.Fields("expert"), D.Fields("expert")
  assertTrue(a.main.layouts ~= b.main.layouts and a.main.layouts ~= PD.main.layouts, "fresh tables every call")
end)

test("ToastPresets: Advanced IS a new profile's feeds, every field of all three (#50 F76)", function()
  -- red under: defaults/Profile.lua's feeds and the Advanced preset drifting apart.
  local got = D.Fields("advanced")
  for _, fid in ipairs(C.TOAST_FEEDS) do assertEqual(ser(got[fid]), ser(PD[fid]), fid) end
  assertEqual(TPr.Match(PD), "advanced", "the shipped feeds match Advanced")
end)

-- ── each preset's own layouts (#51 F83) ──────────────────────────────────────────────────────

local function els(layout, slot) return table.concat(layout.slots[slot].elements, ",") end

--- Every kind a built feed stores a layout for, and the layout, as { [GainKind] = layout } per fid.
local function eachLayout(id, fn)
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local f = D.Fields(id)[fid]
    for kind, layout in pairs(f.layouts or {}) do fn(fid, f, kind, layout) end
  end
end

test("ToastPresets: each preset carries its own layouts, only for kinds its feeds show, none a default (#51 F83)", function()
  -- red under: a preset on the defaults, a layout for a kind its feed does not show, a stored copy of a
  -- default (a kind left at its default stores none), or Advanced storing any (it is a new profile).
  local TL, back = NS.ToastLayout, {}
  for leaf, kind in pairs(C.TOAST_KIND_KEYS) do back[kind] = leaf end
  local count = {}
  for _, id in ipairs(TPr.Names()) do
    count[id] = 0
    eachLayout(id, function(fid, f, kind, layout)
      count[id] = count[id] + 1
      assertTrue(f.kinds[back[kind]] == true, id .. " " .. fid .. ": a layout only for a kind it shows: " .. kind)
      assertEqual(layout.kind, kind, id .. " " .. kind .. ": stamped")
      assertTrue(not TL.SamePlacement(layout, TL.Default(kind)), id .. " " .. fid .. " " .. kind .. ": not the default")
      assertTrue(TL.SamePlacement(TL.Normalize(layout, kind), layout), id .. " " .. kind .. ": every element offered")
    end)
  end
  assertEqual(count.advanced, 0, "Advanced stores none")
  assertEqual(count.simple, 3, "Simple: item, money and currency")
  assertEqual(count.intermediate, 4, "Intermediate: the kinds it changes from the default (PL1)")
  assertEqual(count.expert, 6, "Expert: every kind but the skill-up, Intermediate's and the default (PL1)")
end)

test("ToastPresets: Simple is lean, Intermediate moderate, Expert the richest (#51 F83, PL1)", function()
  -- red under: Simple with a third row or a Source, or the presets out of order by how much they store.
  local function size(id)
    local n = 0
    eachLayout(id, function(_, _, _, layout)
      for _, slot in ipairs(NS.ToastLayout.SLOTS) do n = n + #layout.slots[slot].elements end
    end)
    return n
  end
  eachLayout("simple", function(_, _, kind, layout)
    assertEqual(els(layout, "r2l") .. els(layout, "r2r"), "", "Simple " .. kind .. ": nothing in Row 3")
    assertEqual(NS.ToastLayout.SlotOf(layout, "source"), nil, "Simple " .. kind .. ": no Source")
  end)
  assertTrue(size("simple") < size("intermediate") and size("intermediate") < size("expert"), "lean, moderate, rich")
end)

-- ── the layouts table (PL1, docs/superpowers/specs/2026-12-06-preset-layouts-design.md) ─────────

--- Every preset's layouts as the design's table has them ON THIS CLIENT, per feed and kind: a slot is
--- its element ids, with `sep` (the space when absent) and `tpl` (none when absent). Intermediate is the
--- owner's SmokeTest1 profile as stored (its money placeholder Text left out).
local function wantLayouts()
  local wb = C.FEATURE.warbandBank == true
  local rank = C.FEATURE.toastProficiency and "proficiency" or "expansion"
  local NAME_UP = { "name", "upgradeShort" }
  local LOOK = { "slot", "itemType", tpl = { itemType = "({value})" } }
  local ITEM = { icon = { "ilvl" }, tl = NAME_UP, tr = { "change" }, r1l = { "bags" }, r1r = { "source" },
                 r2l = { "vendor" }, r2r = { "ah" } }
  local XP = { tl = { "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "source" }, r2l = { "remaining" },
               r2r = { "timeToLevel" } }
  local SKILL = { tl = { "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "remaining" }, r2l = { rank } }
  local CUR_I = { tl = { "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "source" } }
  local REP_I = { tl = { "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "source" }, r2l = { "standing" } }
  local function plus(base, extra)
    local out = {}
    for k, v in pairs(base) do out[k] = v end
    for k, v in pairs(extra) do out[k] = v end
    return out
  end
  return {
    simple = { main = {
      ITEM = { icon = { "ilvl" }, tl = NAME_UP, tr = { "change" }, r1l = { "bags" }, r1r = { "price" } },
      GOLD = { tl = { "change" }, r1l = { "amount" } },
      CURRENCY = { tl = { "name" }, tr = { "change" }, r1l = { "progress" } } } },
    intermediate = { main = {
      ITEM = ITEM, GOLD = { tl = { "change" }, tr = { "source" }, r1l = { "amount" } }, CURRENCY = CUR_I,
      APPEARANCE = { tl = { "name" }, r1l = LOOK }, REPUTATION = REP_I, XP = XP, SKILL = SKILL } },
    advanced = {
      main = { ITEM = ITEM, GOLD = { tl = { "change" }, tr = { "source" }, r1l = { "amount" }, r1r = { "sessionTotal" } },
               CURRENCY = plus(CUR_I, { r2l = { "remaining" } }),
               APPEARANCE = { tl = { "name" }, r1l = LOOK, r1r = { "source" }, r2l = { "look" } } },
      progress = { REPUTATION = plus(REP_I, { r2r = { "remaining" } }), XP = XP, SKILL = SKILL } },
    expert = {
      main = { ITEM = plus(ITEM, { r1l = { "bags", "sessionTotal", sep = "dot" }, r2l = { "vendor", "bind", sep = "dot" } }),
               APPEARANCE = { tl = { "name" }, tr = { "source" }, r1l = LOOK, r1r = { "look" } } },
      progress = {
        REPUTATION = plus(REP_I, { r2l = { "standing", "sessionTotal", sep = "dot" },
                                   r2r = wb and { "remaining", "warband", sep = "dot" } or { "remaining" } }),
        XP = plus(XP, { r2l = { "remaining", "rested", sep = "dot" }, r2r = { "timeToLevel", "perHour", sep = "dot" } }),
        SKILL = SKILL },
      extra = {
        GOLD = { tl = { "change" }, tr = { "source" }, r1l = { "amount" }, r1r = wb and { "bags" } or {},
                 r2l = { "sessionTotal" }, r2r = { "perHour" } },
        CURRENCY = plus(CUR_I, { r2l = { "weeklyCap", "sessionTotal", sep = "dot" }, r2r = { "remaining" } }) } },
  }
end

--- What feed `f` draws for kind `kind`: its stored layout, read as the model reads it, or the default.
local function drawn(f, kind)
  return NS.ToastLayout.Normalize(f.layouts and f.layouts[kind], kind)
end

test("ToastPresets: each preset's layouts are the design's table on this client, Intermediate the owner's SmokeTest1 (PL1)", function()
  -- red under: a preset slot off the table, a separator other than the owner's space or the dot, the
  -- appearance's "(Plate)" wording missing, money's Held by container drawn on WoW Forever, Warband
  -- on WoW Forever, the skill-up's Row 3 left not this client's rank (Proficiency on WoW Forever,
  -- Expansion on Retail), or a shown kind the table does not name.
  local back = {}
  for leaf, kind in pairs(C.TOAST_KIND_KEYS) do back[kind] = leaf end
  local want = wantLayouts()
  for _, id in ipairs(TPr.Names()) do
    local built = D.Fields(id)
    for _, fid in ipairs(C.TOAST_FEEDS) do
      local f, wf = built[fid], want[id][fid] or {}
      for kind, leaf in pairs(back) do
        local shows = f.enabled ~= false and f.kinds[leaf] == true
        assertEqual(wf[kind] ~= nil, shows, id .. " " .. fid .. " " .. kind .. ": the table names what the feed shows")
        if shows then
          local L, w = drawn(f, kind), wf[kind]
          for _, slot in ipairs(NS.ToastLayout.SLOTS) do
            local tag = id .. " " .. fid .. " " .. kind .. " " .. slot
            local ws = w[slot] or {}
            assertEqual(els(L, slot), table.concat(ws, ","), tag)
            assertEqual(L.slots[slot].sep, ws.sep or "space", tag .. ": separator")
            assertEqual(ser(L.slots[slot].tpl), ser(ws.tpl), tag .. ": wording")
          end
        end
      end
    end
  end
end)

test("ToastPresets: Advanced lists no layouts, and every kind it shows draws a new profile's (PL1)", function()
  -- red under: modules/ToastLayout.lua's DEFAULTS and Advanced's column drifting apart.
  local adv = D.Fields("advanced")
  for _, fid in ipairs(C.TOAST_FEEDS) do
    assertEqual(next(adv[fid].layouts or {}), nil, fid .. ": no layouts stored")
  end
  assertEqual(ser(drawn(adv.main, "APPEARANCE")), ser(NS.ToastLayout.Default("APPEARANCE")), "the appearance default")
end)

test("ToastPresets: the appearance's per-slot wording draws \"Chest (Plate)\" on the sample (PL1)", function()
  -- red under: the slot's `tpl` dropped on the way from the preset spec to the store, or the wording
  -- not reaching the drawn text.
  withFeeds(function()
    for _, id in ipairs({ "intermediate", "advanced", "expert" }) do
      assertTrue(TPr.Apply(id), id .. " applies")
      NS.ToastModel.Rebuild()
      local texts = NS.ToastContent.SlotTexts("main", NS.ToastSample.ForKind("APPEARANCE"))
      assertEqual(texts.r1l, NS.L["Chest"] .. " (" .. NS.L["Plate"] .. ")", id .. ": Row 2 left")
    end
  end)
  NS.ToastModel.Rebuild()
end)

test("ToastPresets: every slot of every preset's layouts draws on its sample (#51 F82, F83)", function()
  -- Review Focus 5's other half: a preset layout draws with no error, and every element the presets
  -- place has something to say on the sample (round 2's F37). red under: a slot left blank in the
  -- preview, or a read that raises.
  withFeeds(function()
    for _, id in ipairs(TPr.Names()) do
      assertTrue(TPr.Apply(id), id .. " applies")
      NS.ToastModel.Rebuild()
      eachLayout(id, function(fid, _, kind, layout)
        local texts = NS.ToastContent.SlotTexts(fid, NS.ToastSample.ForKind(kind))
        assertTrue(texts ~= nil, id .. " " .. kind .. ": drawn")
        for _, slot in ipairs(NS.ToastLayout.SLOTS) do
          if #layout.slots[slot].elements > 0 then
            assertTrue(texts[slot] ~= nil and texts[slot] ~= "", id .. " " .. fid .. " " .. kind .. " " .. slot .. " draws")
          end
        end
      end)
    end
  end)
  NS.ToastModel.Rebuild()
end)

test("ToastPresets: Expert's Wallet sits left of Loot, from Loot's x and its width after the reset (#50 F76)", function()
  -- red under: a constant x off the spec, no gap, or an x read off the profile's Loot width, which the
  -- reset puts back to its default before the Wallet is placed.
  assertEqual(D.Fields("expert").extra.x, -220 - PD.main.width - 12)
  withFeeds(function()
    NS.Schema:Set(prefix("main") .. "width", 280)
    assertTrue(TPr.Apply("expert"))
    assertEqual(feeds().main.width, PD.main.width, "the apply resets Loot's width")
    assertEqual(feeds().extra.x, -220 - PD.main.width - 12, "and the Wallet sits by the reset width")
  end)
end)

test("ToastPresets: every per-feed default is reached by a row of its feed, so a reset reaches it all (#50 F76)", function()
  -- red under: a feed field with no row (an apply would keep the player's value), or a leaf list
  -- that leaves out a feed's rows.
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local rows = {}
    for _, leaf in ipairs(TPr._feedLeaves(fid)) do rows[leaf] = true end
    local function walk(t, pre)
      for k, v in pairs(t) do
        local leaf = pre .. k
        if not rows[leaf] then
          assertTrue(type(v) == "table" and next(v) ~= nil, fid .. "." .. leaf .. " has a row")
          walk(v, leaf .. ".")
        end
      end
    end
    walk(PD[fid], "")
    assertTrue(rows.layouts and rows.gap and rows.barHeight and rows["hl.mount"] and rows["kinds.item"],
      fid .. ": the leaves name the layouts, the style, the countdown, the highlights and the kinds")
  end
end)

-- ── the apply ────────────────────────────────────────────────────────────────────────────────

test("ToastPresets: Apply resets every feed whole in ONE SetMany and ONE SETTINGS_CHANGED (#50 F76)", function()
  -- red under: a write per feed or per row, a SETTINGS_CHANGED per row, the slot row's onChange
  -- resetting the preset's offsets and grow, a style, motion, countdown, layout or highlight leaf kept
  -- (the owner's report: a customized layout outlived the apply), or a page-wide row touched.
  local alerts = NS.Schema:Get("settings.toasts.hideAlerts")
  withFeeds(function()
    NS.Schema:Set("settings.toasts.hideAlerts", not alerts)
    NS.Schema:Set(prefix("main") .. "fontSize", 17)
    NS.Schema:Set(prefix("main") .. "gap", 7)
    NS.Schema:Set(prefix("main") .. "bgColor", { r = 1, g = 0, b = 0, a = 1 })
    NS.Schema:Set(prefix("extra") .. "hold", 9)
    NS.Schema:Set(prefix("extra") .. "barHeight", 4)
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
    assertEqual(f.main.fontSize, PD.main.fontSize, "a style leaf is reset")
    assertEqual(f.main.gap, PD.main.gap, "the gap is reset")
    assertEqual(ser(f.main.bgColor), ser(PD.main.bgColor), "a color is reset")
    assertEqual(f.extra.hold, PD.extra.hold, "a motion leaf is reset")
    assertEqual(f.extra.barHeight, PD.extra.barHeight, "a countdown leaf is reset")
    assertEqual(f.progress.hl.mount, true, "a highlight is reset")
    assertEqual(f.main.layouts.GOLD, nil, "a stored layout is reset: the preset's own replace it (#51 F83)")
    assertTrue(f.main.layouts.ITEM ~= nil and f.main.layouts.APPEARANCE ~= nil, "Expert's Loot layouts")
    assertEqual(NS.Schema:Get("settings.toasts.hideAlerts"), not alerts, "the page-wide row is untouched")
    assertEqual(TPr.Match(), "expert")
    assertEqual(NS.SchemaToasts.dropping, nil, "the drop flag is always cleared")
  end)
  NS.Schema:Set("settings.toasts.hideAlerts", alerts)
end)

test("ToastPresets: an off feed is reset to its own defaults, turned off (#50 F76)", function()
  -- red under: an off feed written as `enabled = false` alone, keeping the last preset's spot and kinds.
  withFeeds(function()
    assertTrue(TPr.Apply("expert"))
    NS.Schema:Set(prefix("progress") .. "fontSize", 19)
    assertTrue(TPr.Apply("simple"))
    local f = feeds()
    assertEqual(f.extra.enabled, false); assertEqual(f.progress.enabled, false)
    assertEqual(f.extra.slot, PD.extra.slot); assertEqual(f.extra.x, PD.extra.x)
    assertEqual(f.extra.kinds.item, PD.extra.kinds.item, "its kinds are its defaults")
    assertEqual(f.progress.slot, "TOP", "Progress's own default spot")
    assertEqual(f.progress.fontSize, PD.progress.fontSize, "and its look")
    assertEqual(TPr.Match(), "simple")
  end)
end)

test("ToastPresets: Match holds an off feed to `enabled` alone (#50 F76 review)", function()
  -- red under: a match that holds an off feed's placement and kinds to its defaults.
  withFeeds(function()
    assertTrue(TPr.Apply("expert"))
    assertTrue(TPr.Apply("simple"))
    NS.Schema:Set(prefix("extra") .. "x", -552)
    NS.Schema:Set(prefix("extra") .. "kinds.item", not PD.extra.kinds.item)
    assertEqual(TPr.Match(), "simple", "an off feed moved and given other kinds still names the preset")
    NS.Schema:Set(prefix("extra") .. "enabled", true)
    assertEqual(TPr.Match(), nil, "an off feed turned on does not")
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

test("ToastPresets: Snapshot and Restore round-trip the whole feeds in one SETTINGS_CHANGED (#50 F76)", function()
  -- red under: a restore that misses a feed, a kind, an offset, a style leaf, a color or a layout, one
  -- write per row, or a restore into a profile other than the one the snapshot was taken on.
  withFeeds(function()
    NS.Schema:Set(prefix("extra") .. "enabled", true)
    NS.Schema:Set(prefix("main") .. "kinds.xp", true)
    NS.Schema:Set(prefix("main") .. "gap", 6)
    NS.Schema:Set(prefix("main") .. "fontColor", { r = 0.1, g = 0.2, b = 0.3, a = 1 })
    NS.Schema:Set(prefix("progress") .. "barHeight", 3)
    local layouts = NS.Util.DeepCopy(NS.ToastLayout and NS.ToastLayout.Default
      and NS.ToastLayout.Default(C.GainKind.ITEM) or { slots = {} })
    NS.Schema:Set(prefix("main") .. "layouts", { [C.GainKind.ITEM] = layouts })
    local before, whole = {}, ser(TPr.Snapshot().feeds)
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
    assertEqual(ser(TPr.Snapshot().feeds), whole, "every row of every feed is back exactly, layouts included")
    assertEqual(feeds().main.gap, 6); assertEqual(feeds().progress.barHeight, 3)
    assertTrue(feeds().main.layouts[C.GainKind.ITEM] ~= nil, "the customized layout is back")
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

test("Slash: /lh toast preset <name> asks first, and Accept applies the whole setup, look included (#50 F76)", function()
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
      assertTrue(d.text:find("whole setup", 1, true) ~= nil, "the confirm says the whole setup is replaced")
      assertTrue(d.text:find("how they look", 1, true) ~= nil, "look included")
      assertTrue(d.text:find("kept", 1, true) == nil, "nothing is said to be kept")
      local out = chatDuring(function() d.OnAccept(nil, shown[1][4]) end)
      assertEqual(TPr.Match(), "expert", "Accept applies")
      assertEqual(feeds().main.fontSize, PD.main.fontSize, "the look is reset with the rest")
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
