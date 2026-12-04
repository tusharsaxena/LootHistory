local _, NS = ...

-- The toast presets' apply logic (#46 F61, F63; docs/superpowers/specs/2026-12-04-46-feedback-round-5-design.md).
-- The data and the builder are defaults/ToastPresets.lua's (NS.ToastPresetData, loaded above every
-- module by section order); this file names them, matches the profile's feeds against them, applies
-- one, snapshots and restores the fields a preset writes, and owns `/lh toast preset [name]` (alias
-- `/lh preset toast [name]`, settings/Schema.lua) with its confirm.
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
--- page's Presets row's (settings/ToastPresetPicker.lua, settings/PanelToasts.lua). nil when unknown.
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

local function presetHolds(id, feeds)
  for fid, want in pairs(D.Fields(id, feeds)) do
    if not feedHolds(feeds[fid], want) then return false end
  end
  return true
end

--- The id of the preset the feeds equal on every field it sets, or nil. `feeds` defaults to the active
--- profile's; a raw table must carry every leaf a preset sets (AceDB's merged view does).
function TPr.Match(feeds)
  feeds = feeds or liveFeeds()
  if type(feeds) ~= "table" then return nil end
  for _, p in ipairs(D.PRESETS) do
    if presetHolds(p.id, feeds) then return p.id end
  end
  return nil
end

-- ── writing ──────────────────────────────────────────────────────────────────────────────────

--- Append feed `fid`'s fields `f` to `out` as SetMany entries; a kind leaf each, nil fields left out.
local function entriesFor(fid, f, out)
  local P = prefix(fid)
  for _, key in ipairs(D.FIELDS) do
    local v = f[key]
    if key == "kinds" and type(v) == "table" then
      for _, k in ipairs(D.KINDS) do
        if v[k] ~= nil then out[#out + 1] = { path = P .. "kinds." .. k, value = v[k] } end
      end
    elseif v ~= nil and key ~= "kinds" then
      out[#out + 1] = { path = P .. key, value = v }
    end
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

--- Apply preset `name` to the active profile's three feeds: every feed's preset fields in ONE
--- NS.Schema:SetMany (one SETTINGS_CHANGED). Answers true, or false and why.
function TPr.Apply(name)
  local id = TPr.Find(name)
  if not id then return false, "unknown preset" end
  local feeds = liveFeeds()
  if not feeds then return false, "no profile" end
  return write(D.Fields(id, feeds), "preset", id)
end

--- The fields any preset writes, read off the active profile's three feeds: `{ profile =, feeds =
--- { [fid] = { enabled, kinds, slot, x, y, grow, shown, minQuality } } }`, fresh tables; nil before
--- InitDB. `profile` is the profile it was taken on.
function TPr.Snapshot()
  local feeds = liveFeeds()
  if not feeds then return nil end
  local db = NS.db
  local snap = { profile = db.GetCurrentProfile and db:GetCurrentProfile() or nil, feeds = {} }
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local f, s = type(feeds[fid]) == "table" and feeds[fid] or {}, { kinds = {} }
    for _, key in ipairs(D.FIELDS) do
      if key ~= "kinds" then s[key] = f[key] end
    end
    local fk = type(f.kinds) == "table" and f.kinds or {}
    for _, k in ipairs(D.KINDS) do s.kinds[k] = fk[k] end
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
--- as its new baseline (settings/, when it is loaded), so its Not now keeps what the player confirmed.
function TPr.ApplyAndSay(id)
  local ok = TPr.Apply(id)
  if ok then NS.Print(L["Toast preset applied: %s."]:format(TPr.Label(id))) end
  if ok and type(NS.ToastPresetPickerAdopt) == "function" then NS.ToastPresetPickerAdopt() end
  return ok and true or false
end

--- Ask first (StaticPopup), then apply on Accept. With no popup to draw, apply at once.
function TPr.Confirm(name)
  local id = TPr.Find(name)
  if not id then return false end
  local dialog = StaticPopupDialogs and StaticPopupDialogs[TPr.POPUP]
  if not (dialog and type(StaticPopup_Show) == "function") then return TPr.ApplyAndSay(id) end
  StaticPopup_Show(TPr.POPUP, TPr.Label(id), nil, { name = id })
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
    text = L["Apply the %s toast preset? It replaces where your toast feeds sit and what they show. "
      .. "Their look is kept."],
    button1 = L["Apply"],
    button2 = L["Cancel"],
    OnAccept = function(_, data) if data and data.name then TPr.ApplyAndSay(data.name) end end,
    timeout = 0, whileDead = true, hideOnEscape = true,
    preferredIndex = 3,
  }
end
