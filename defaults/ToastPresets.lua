local _, NS = ...

-- The toast presets (#46 F61, docs/superpowers/specs/2026-12-04-46-feedback-round-5-design.md, "The
-- presets"): four setups of the three fixed feeds, matched to how much a player wants to see. PURE
-- DATA plus one builder; modules/ToastPresets.lua applies them through the Schema seam.
--
-- A PRESET REPLACES EACH FEED WHOLE (#50 F76, docs/superpowers/specs/2026-12-05-50-feedback-round-6-design.md):
-- every feed starts from its OWN defaults in defaults/Profile.lua (placement, kinds, style, motion,
-- the countdown bar, the toast layouts, highlights, hidden sources: every per-feed field), and the
-- preset's own fields, D.FIELDS (enabled, kinds, slot, x, y, grow, shown and minQuality), are laid on
-- top. An "off" feed is its defaults with `enabled = false`. The page-wide toast settings (outside
-- `settings.toasts.feeds.<fid>`) are never a preset's. Before #50 a preset wrote D.FIELDS alone and
-- kept the look, so a customized layout outlived the apply (the owner's report).
--
-- Positions are today's defaults (defaults/Profile.lua): Loot's spot is BOTTOMRIGHT -220, 180, grow
-- up; Progress's is TOP 0, -40, grow down. Advanced IS a new profile's feeds, every field, and
-- tests/test_toast_presets.lua pins that. Expert's third feed is the Wallet, left of Loot: its x is
-- built from the Loot feed's x and Loot's width AFTER the reset (its default), in D.Fields.
NS.ToastPresetData = NS.ToastPresetData or {}
local D = NS.ToastPresetData

D.FIELDS = { "enabled", "kinds", "slot", "x", "y", "grow", "shown", "minQuality" }
-- The kind leaves (C.TOAST_KIND_KEYS' keys), in the Toasts page's order.
D.KINDS = { "item", "money", "currency", "reputation", "appearance", "xp", "skill" }
-- The space between the Wallet's right edge and the Loot feed's left edge, in pixels.
D.WALLET_GAP = 12

--- A full kinds set: every leaf in D.KINDS, true for the ones `list` names.
local function kinds(list)
  local out = {}
  for _, k in ipairs(D.KINDS) do out[k] = false end
  for _, k in ipairs(list) do out[k] = true end
  return out
end

--- An enabled feed at `spot`, showing `list`, at least `minQuality`, `shown` at once.
local function on(spot, list, minQuality, shown)
  return { enabled = true, kinds = kinds(list), slot = spot.slot, x = spot.x, y = spot.y, grow = spot.grow,
           shown = shown, minQuality = minQuality }
end

local OFF = { enabled = false }
local LOOT_SPOT     = { slot = "BOTTOMRIGHT", x = -220, y = 180, grow = "up" }
local PROGRESS_SPOT = { slot = "TOP", x = 0, y = -40, grow = "down" }
local ALL = D.KINDS
local PROGRESS_KINDS = { "reputation", "xp", "skill" }

-- The Wallet's spot: BOTTOMRIGHT, grow up, at Loot's height; `leftOf` names the feed whose left edge
-- it sits beside, and D.Fields turns it into an x.
local wallet = on({ slot = "BOTTOMRIGHT", y = 180, grow = "up" }, { "money", "currency" }, 0, 3)
wallet.leftOf = "main"

-- In the picker's order. `feeds` is how many feeds the preset turns on.
D.PRESETS = {
  { id = "simple", label = "Simple", feeds = 1,
    description = "One feed: items, money and currencies, Common and better.",
    set = { main = on(LOOT_SPOT, { "item", "money", "currency" }, 1, 4), progress = OFF, extra = OFF } },
  { id = "intermediate", label = "Intermediate", feeds = 1,
    description = "One feed that shows every kind of gain.",
    set = { main = on(LOOT_SPOT, ALL, 0, 6), progress = OFF, extra = OFF } },
  { id = "advanced", label = "Advanced", feeds = 2,
    description = "Two feeds: Loot, and Progress for reputation, experience and skill-ups. A new profile's setup.",
    set = { main = on(LOOT_SPOT, { "item", "money", "currency", "appearance" }, 0, 5),
            progress = on(PROGRESS_SPOT, PROGRESS_KINDS, 0, 5), extra = OFF } },
  { id = "expert", label = "Expert", feeds = 3,
    description = "Three feeds: Loot, Progress, and a Wallet feed (the third feed) for money and currencies.",
    set = { main = on(LOOT_SPOT, { "item", "appearance" }, 0, 5),
            progress = on(PROGRESS_SPOT, PROGRESS_KINDS, 0, 5), extra = wallet } },
}

--- The preset `name` names (its id or its label, in any case), or nil.
function D.Find(name)
  local want = type(name) == "string" and name:lower() or nil
  if not want then return nil end
  for _, p in ipairs(D.PRESETS) do
    if p.id == want or p.label:lower() == want then return p end
  end
  return nil
end

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end

--- Feed `fid`'s own shipped defaults (defaults/Profile.lua), a fresh deep copy.
local function defaultsOf(fid)
  local d = NS.defaults and NS.defaults.profile.settings.toasts.feeds[fid]
  return copy(d) or {}
end

--- The x of a feed that sits `D.WALLET_GAP` left of feed `of`, from that feed as BUILT (`out[of]`,
--- reset to its defaults, then the preset): its x less its width less the gap, held inside the nudge
--- range. The width is the reset's, so the Wallet lands in the same place on every profile.
local function leftOfX(out, of)
  local f = out[of] or {}
  local x = (tonumber(f.x) or 0) - (tonumber(f.width) or 0) - D.WALLET_GAP
  local max = NS.Constants and NS.Constants.TOAST_NUDGE_MAX or 600
  return math.max(-max, math.min(max, x))
end

--- The builder: every feed preset `name` writes, WHOLE. Each feed is its own defaults
--- (defaults/Profile.lua) with the preset's D.FIELDS laid on top; an off feed is its defaults with
--- `enabled = false`. Answers `{ [fid] = <a whole feed table> }`, fresh tables every call, or nil for
--- an unknown name.
function D.Fields(name)
  local p = D.Find(name)
  if not p then return nil end
  local out = {}
  for fid, spec in pairs(p.set) do
    local f = defaultsOf(fid)
    for _, field in ipairs(D.FIELDS) do
      if spec[field] ~= nil then f[field] = copy(spec[field]) end
    end
    out[fid] = f
  end
  for fid, spec in pairs(p.set) do
    if spec.leftOf then out[fid].x = leftOfX(out, spec.leftOf) end
  end
  return out
end
