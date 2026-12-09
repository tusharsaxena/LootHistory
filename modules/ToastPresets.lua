local _, NS = ...

-- The toast presets' apply logic (#46 F61, F63; docs/superpowers/specs/2026-12-04-46-feedback-round-5-design.md).
-- The data and the builder are defaults/ToastPresets.lua's (NS.ToastPresetData, loaded above every
-- module by section order); this file names them, matches the profile's feeds against them, applies
-- one, snapshots and restores the whole feeds a preset writes, and owns `/lh toast preset [name]`
-- (alias `/lh preset toast [name]`, settings/Schema.lua) with its confirm.
--
-- A PRESET REPLACES EACH FEED WHOLE (#50 F76): an apply writes every stored row of all three feeds
-- (every Toasts row whose `feed` is that feed, NS.SchemaToasts), each from the feed D.Fields built
-- (the feed's own defaults, then the preset). The page-wide row (`settings.toasts.hideAlerts`) and
-- `presetPickerSeen` are no feed's, so a preset never reaches them. The snapshot a preview takes reads
-- the same rows, so its restore puts a customized feed back exactly, layouts and colors included.
--
-- EVERY WRITE IS ONE BATCH through the Schema seam (NS.Schema:SetMany, `act` named), so an apply or a
-- restore is one `[Set] <act> <scope>: N rows` line and the feeds hear ONE SETTINGS_CHANGED "toasts"
-- (NS.SchemaToasts.FlushChanged after the bracket). The slot row's own onChange resets the grow and
-- both offsets for a slot picked on the page; a batch that writes its own grow and offsets must keep
-- them, so it is told, as a drag's drop is (NS.SchemaToasts.dropping, always cleared).
NS.ToastPresets = NS.ToastPresets or {}
local TPr = NS.ToastPresets
local C = NS.Constants
local L = NS.L
local D = NS.ToastPresetData

TPr.POPUP = "KA0S_LOOTHISTORY_TOAST_PRESET"

local function prefix(fid) return "settings.toasts.feeds." .. fid .. "." end

--- The active profile's feeds (AceDB's merged view, so every leaf reads), or nil before InitDB.
local function liveFeeds()
  local p = NS.db and NS.db.profile
  local t = p and p.settings and p.settings.toasts
  return t and t.feeds or nil
end

-- ── naming ───────────────────────────────────────────────────────────────────────────────────

--- The presets' ids, in the picker's order (a fresh array).
function TPr.Names()
  local out = {}
  for i, p in ipairs(D.PRESETS) do out[i] = p.id end
  return out
end

--- The id of the preset `name` names (its id or label, any case), or nil.
function TPr.Find(name)
  local p = D.Find(name)
  return p and p.id or nil
end

local function field(name, key)
  local p = D.Find(name)
  return p and p[key] or nil
end

--- The preset's label ("Expert"), the feeds it turns on and its one-line description; nil when unknown.
function TPr.Label(name) return field(name, "label") end
function TPr.FeedCount(name) return field(name, "feeds") end
function TPr.Description(name) return field(name, "description") end

--- The preset's line in a dropdown, "Expert - 3 feeds": the first-run picker's and the Toasts
--- page's Presets tab's (settings/ToastPresetPicker.lua, settings/PanelToastPresets.lua). nil when unknown.
function TPr.ChoiceLabel(name)
  local label, n = TPr.Label(name), TPr.FeedCount(name)
  if not label then return nil end
  if n == 1 then return L["%s - 1 feed"]:format(L[label]) end
  return L["%s - %d feeds"]:format(L[label], n)
end

--- The labels, joined for a chat line: "Simple, Intermediate, Advanced, Expert".
function TPr.LabelList()
  local out = {}
  for i, p in ipairs(D.PRESETS) do out[i] = p.label end
  return table.concat(out, ", ")
end

-- ── matching ─────────────────────────────────────────────────────────────────────────────────

--- Whether `have` (one feed's stored table) holds every field `want` sets.
local function feedHolds(have, want)
  have = type(have) == "table" and have or {}
  for _, key in ipairs(D.FIELDS) do
    local v = want[key]
    if key == "kinds" and type(v) == "table" then
      local hk = type(have.kinds) == "table" and have.kinds or {}
      for k, on in pairs(v) do
        if hk[k] ~= on then return false end
      end
    elseif v ~= nil and have[key] ~= v then
      return false
    end
  end
  return true
end

-- A feed the preset turns off names only `enabled = false`: the rest of its built table is the
-- feed's defaults, which an apply writes but the match does not hold it to (an off feed moved or
-- given other kinds still names the preset).
local function presetHolds(id, feeds)
  for fid, want in pairs(D.Fields(id)) do
    if want.enabled == false then
      local have = feeds[fid]
      if type(have) ~= "table" or have.enabled ~= false then return false end
    elseif not feedHolds(feeds[fid], want) then
      return false
    end
  end
  return true
end

--- The id of the preset the feeds equal on every field it sets, or nil. `feeds` defaults to the active
--- profile's; a raw table must carry every leaf a preset sets (AceDB's merged view does). The match
--- reads the preset's own fields (D.FIELDS) only, and only `enabled` of a feed it turns off: a look
--- changed after an apply, or an off feed moved, still names it.
function TPr.Match(feeds)
  feeds = feeds or liveFeeds()
  if type(feeds) ~= "table" then return nil end
  for _, p in ipairs(D.PRESETS) do
    if presetHolds(p.id, feeds) then return p.id end
  end
  return nil
end

-- ── writing ──────────────────────────────────────────────────────────────────────────────────

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end

--- The leaves (dotted, below the feed's prefix) of every stored row of feed `fid`, in the schema's
--- order: what a preset writes and a snapshot reads. The slot row comes before its x, y and grow, and
--- the batch's `dropping` flag keeps its onChange off them.
local function feedLeaves(fid)
  local out, P, ST = {}, prefix(fid), NS.SchemaToasts
  for _, row in ipairs(NS.Schema.Schema or {}) do
    local path = type(row) == "table" and row.path
    if row.feed == fid and ST and row.page == ST.PAGE and type(path) == "string" and not row.sessionOnly
       and path:sub(1, #P) == P then
      out[#out + 1] = path:sub(#P + 1)
    end
  end
  return out
end
TPr._feedLeaves = feedLeaves   -- tests only

--- The value at dotted `leaf` in table `t`, or nil.
local function readLeaf(t, leaf)
  for part in leaf:gmatch("[^%.]+") do
    if type(t) ~= "table" then return nil end
    t = t[part]
  end
  return t
end

--- `v` stored at dotted `leaf` in table `t`, making the tables on the way.
local function writeLeaf(t, leaf, v)
  local parts = {}
  for part in leaf:gmatch("[^%.]+") do parts[#parts + 1] = part end
  for i = 1, #parts - 1 do
    if type(t[parts[i]]) ~= "table" then t[parts[i]] = {} end
    t = t[parts[i]]
  end
  t[parts[#parts]] = v
end

--- Append feed `fid`'s table `f` to `out` as SetMany entries: one per stored row of the feed, its
--- value read off `f` (a copy); a row `f` holds nothing for is left out.
local function entriesFor(fid, f, out)
  local P = prefix(fid)
  for _, leaf in ipairs(feedLeaves(fid)) do
    local v = readLeaf(f, leaf)
    if v ~= nil then out[#out + 1] = { path = P .. leaf, value = copy(v) } end
  end
end

--- `byFeed` ({ [fid] = fields }) as ONE batch under one bracket, then the one owed SETTINGS_CHANGED.
local function write(byFeed, act, scope)
  local entries = {}
  for _, fid in ipairs(C.TOAST_FEEDS) do
    if byFeed[fid] then entriesFor(fid, byFeed[fid], entries) end
  end
  local ST = NS.SchemaToasts
  if ST then ST.dropping = true end
  local done, ok, err = pcall(NS.Schema.SetMany, NS.Schema, entries, { act = act, scope = scope })
  if ST then ST.dropping = nil end
  if ST and ST.FlushChanged then ST.FlushChanged() end
  if not done then error(ok, 0) end
  local TP = NS.ToastsPage
  if ok and TP and TP.Refresh then TP.Refresh() end
  return ok, err
end

--- Apply preset `name` to the active profile's three feeds: each feed reset to its own defaults and
--- the preset laid on top (D.Fields), every stored row of all three in ONE NS.Schema:SetMany (one
--- SETTINGS_CHANGED). Answers true, or false and why.
function TPr.Apply(name)
  local id = TPr.Find(name)
  if not id then return false, "unknown preset" end
  if not liveFeeds() then return false, "no profile" end
  return write(D.Fields(id), "preset", id)
end

--- The active profile's three feeds, WHOLE: every stored row of each feed read off it, `{ profile =,
--- feeds = { [fid] = <the feed's rows, nested as stored> } }`, fresh tables; nil before InitDB.
--- `profile` is the profile it was taken on.
function TPr.Snapshot()
  local feeds = liveFeeds()
  if not feeds then return nil end
  local db = NS.db
  local snap = { profile = db.GetCurrentProfile and db:GetCurrentProfile() or nil, feeds = {} }
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local f, s = type(feeds[fid]) == "table" and feeds[fid] or {}, {}
    for _, leaf in ipairs(feedLeaves(fid)) do
      local v = readLeaf(f, leaf)
      if v ~= nil then writeLeaf(s, leaf, copy(v)) end
    end
    snap.feeds[fid] = s
  end
  return snap
end

--- Write a Snapshot back as one batch (one SETTINGS_CHANGED). Refuses, writing nothing, when the
--- active profile is not the one the snapshot was taken on: the batch writes the active profile.
--- Answers true, or false and why.
function TPr.Restore(snap)
  if type(snap) ~= "table" or type(snap.feeds) ~= "table" then return false, "no snapshot" end
  local db = NS.db
  local now = db and db.GetCurrentProfile and db:GetCurrentProfile() or nil
  if snap.profile ~= nil and now ~= snap.profile then return false, "another profile" end
  return write(snap.feeds, "restore", "presets")
end

-- ── the preview (F62's picker and #47's Presets tab) ─────────────────────────────────────────
--
-- A preview is a preset written for real with toast test mode on, so the feeds show samples where
-- they will sit, and undone by writing the snapshot back. Its owner keeps the session state in a table
-- of its own, `st`: `snap` (the feeds before the first pick; nil while nothing is previewed),
-- `testAtOpen` and `unlockedAtOpen` (the test mode and the unlocked feeds found). The first-run picker
-- (settings/ToastPresetPicker.lua) records what it found when it opens; the Toasts page's Presets tab
-- (settings/PanelToastPresets.lua) at its first pick. Test mode goes through NS.Toasts:SetTestMode
-- (the toast half of `/lh test`), the lock through NS.Toasts:SetUnlocked (the seam `/lh toast unlock`
-- drives). Only one owner previews at a time (#47 P5); the owners see to that.

--- Whether toast test mode is on.
function TPr.TestModeOn() return NS.Toasts ~= nil and NS.Toasts._testMode == true end

--- Toast test mode on or off, when it is not already.
function TPr.SetTestMode(on)
  local T = NS.Toasts
  if T and T.SetTestMode and TPr.TestModeOn() ~= (on == true) then T:SetTestMode(on) end
end

--- Whether any feed is unlocked.
function TPr.AnyUnlocked() return next(NS.State.toastUnlocked) ~= nil end

--- Every feed back to `want` ({ [fid] = true } unlocked, else locked), through the unlock seam.
function TPr.SetUnlocked(want)
  local T = NS.Toasts
  if not (T and T.SetUnlocked) then return end
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local on = want[fid] == true
    if (NS.State.toastUnlocked[fid] == true) ~= on then T:SetUnlocked(fid, on) end
  end
end

--- What the owner found: the toast test mode and the unlocked feeds, into `st`.
function TPr.RecordFound(st)
  st.testAtOpen = TPr.TestModeOn()
  local u = {}
  for fid in pairs(NS.State.toastUnlocked) do u[fid] = true end
  st.unlockedAtOpen = u
end

--- The test mode and lock `st` found, put back. On a stood-down addon the lock stays as Toasts:Disable
--- left it (every feed locked): an unlock there would show a draggable feed with samples while the
--- addon is off.
function TPr.PutBackFound(st)
  TPr.SetTestMode(st.testAtOpen)
  if NS.IsStoodDown and NS.IsStoodDown() then return end
  TPr.SetUnlocked(st.unlockedAtOpen or {})
end

--- A pick: the feeds snapshotted once (the first pick of a preview), preset `id` written (one batch)
--- and toast test mode on. Answers what TPr.Apply answers.
function TPr.PreviewPick(st, id)
  if not st.snap then st.snap = TPr.Snapshot() end
  local ok, err = TPr.Apply(id)
  TPr.SetTestMode(true)
  return ok, err
end

--- The preview `st` holds, restored (one batch; refused, writing nothing, on another profile).
function TPr.PreviewRestore(st)
  local snap = st.snap
  st.snap = nil
  if snap then TPr.Restore(snap) end
end

--- The preview kept: the snapshot dropped, test mode off and every feed locked.
function TPr.PreviewKeep(st)
  st.snap = nil
  TPr.SetTestMode(false)
  TPr.SetUnlocked({})
end

-- ── schema v20 (F62) ─────────────────────────────────────────────────────────────────────────

--- core/Database.lua's v19 -> v20 step: `settings.toasts.presetPickerSeen = true` in every stored
--- profile, raw (the runner runs before anything reads db.profile), so an upgrade never offers the
--- first-run preset picker. As v18 tells them apart: an account with history predates the step, and
--- so does any profile that stores settings of its own; a blank profile on an empty account is a fresh
--- install's and keeps false. Answers the profiles changed. Idempotent.
function TPr.MarkSeen(g)
  local olderAccount = type(g) == "table" and type(g.history) == "table" and next(g.history) ~= nil
  local sv = NS.db and NS.db.sv
  local profiles = type(sv) == "table" and sv.profiles
  if type(profiles) ~= "table" then return 0 end
  local n = 0
  for _, prof in pairs(profiles) do
    if type(prof) == "table" and (olderAccount or type(prof.settings) == "table") then
      prof.settings = type(prof.settings) == "table" and prof.settings or {}
      local s = prof.settings
      s.toasts = type(s.toasts) == "table" and s.toasts or {}
      if s.toasts.presetPickerSeen ~= true then
        s.toasts.presetPickerSeen = true
        n = n + 1
      end
    end
  end
  return n
end

-- ── the slash verb and its confirm (F63) ─────────────────────────────────────────────────────

--- Apply preset `id` and say so on one line. A preset picker previewing meanwhile takes the apply
--- as its new baseline (settings/, when it is loaded), so its Not now keeps what the player confirmed;
--- so does the Toasts page's Presets tab (#47 P5). `from` names who asked ("tab": the tab's own Apply
--- preset..., which keeps its preview rather than putting back what it found).
function TPr.ApplyAndSay(id, from)
  local ok = TPr.Apply(id)
  if ok then NS.Print(L["Toast preset applied: %s."]:format(TPr.Label(id))) end
  if ok and type(NS.ToastPresetPickerAdopt) == "function" then NS.ToastPresetPickerAdopt() end
  if ok and type(NS.ToastPresetsTabAdopt) == "function" then NS.ToastPresetsTabAdopt(from) end
  return ok and true or false
end

--- Ask first (StaticPopup), then apply on Accept. With no popup to draw, apply at once. `from` is
--- handed to TPr.ApplyAndSay on Accept. `panel` is true when the Toasts page's Presets tab asks: its
--- accept is then refused in combat through the library (options-ui-§2); the slash verb and the
--- preset window keep their own rule.
function TPr.Confirm(name, from, panel)
  local id = TPr.Find(name)
  if not id then return false end
  local dialog = StaticPopupDialogs and StaticPopupDialogs[TPr.POPUP]
  if not (dialog and type(StaticPopup_Show) == "function") then return TPr.ApplyAndSay(id, from) end
  StaticPopup_Show(TPr.POPUP, TPr.Label(id), nil, { name = id, from = from, panel = panel or nil })
  return true
end

local function sayNames()
  NS.Print(L["Toast presets: %s. Type /lh toast preset <name>."]:format(TPr.LabelList()))
end

--- `/lh toast preset [name]` and `/lh preset toast [name]`. A known name asks first and applies on
--- Accept; an unknown one prints the valid names; none opens the preset picker (settings/, when it is
--- loaded) or, without one, prints the names.
function TPr.RunSlash(rest)
  local word = tostring(rest or ""):match("^%s*(.-)%s*$")
  if word == "" then
    if type(NS.ShowToastPresetPicker) == "function" then return NS.ShowToastPresetPicker() end
    sayNames()
    return false
  end
  if not TPr.Find(word) then
    NS.Print(L["No toast preset is called %s. Presets: %s."]:format(word, TPr.LabelList()))
    return false
  end
  return TPr.Confirm(word)
end

if type(StaticPopupDialogs) == "table" then
  -- The apply confirm: %s is the preset's label; the preset's id arrives as the popup's data.
  StaticPopupDialogs[TPr.POPUP] = {
    text = L["Apply the %s toast preset? It replaces your toast feeds' whole setup: where they sit, what "
      .. "they show and how they look."],
    button1 = L["Apply"],
    button2 = L["Cancel"],
    OnAccept = function(_, data)
      if not (data and data.name) then return end
      if data.panel and NS.Options and NS.Options.RefuseInCombat("preset", data.name) then return end
      TPr.ApplyAndSay(data.name, data.from)
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
    preferredIndex = 3,
  }
end
