local _, NS = ...

-- The toast presets (#46 F61, docs/superpowers/specs/2026-12-04-46-feedback-round-5-design.md, "The
-- presets"): four setups of the three fixed feeds, matched to how much a player wants to see. PURE
-- DATA plus one builder; modules/ToastPresets.lua applies them through the Schema seam.
--
-- A preset sets ONLY the feed fields in D.FIELDS: enabled, kinds, slot, x, y, grow, shown and
-- minQuality. Style, motion, the countdown bar, the toast layouts, highlights, hidden sources and the
-- page-wide switches are never a preset's. An "off" feed is `{ enabled = false }` alone, so turning it
-- off keeps where it sat and what it showed for the next time the player turns it on.
--
-- Positions are today's defaults (defaults/Profile.lua): Loot's spot is BOTTOMRIGHT -220, 180, grow
-- up; Progress's is TOP 0, -40, grow down. Advanced IS a new profile's feeds on these fields, and
-- tests/test_toast_presets.lua pins that. Expert's third feed is the Wallet, left of Loot: its x is
-- built from the Loot feed's x and the profile's Loot width when the preset is applied (D.Fields).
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

--- The width of feed `fid` in `feeds` (the profile's feeds), else its shipped default.
local function widthOf(feeds, fid)
  local f = type(feeds) == "table" and feeds[fid]
  local w = type(f) == "table" and tonumber(f.width)
  if w then return w end
  local d = NS.defaults and NS.defaults.profile.settings.toasts.feeds[fid]
  return d and d.width or 0
end

--- The x of a feed that sits `D.WALLET_GAP` left of feed `of` in preset `set`: the other feed's x less
--- its width (from the profile) less the gap, held inside the nudge range. KNOWN LIMIT: with Loot at
--- x -220, a Loot width above 368 (600 - 220 - 12) puts the spec's x outside the range, and the held x
--- overlaps the Wallet onto Loot; the spec's placement has no answer there (R5-46, owner's call).
local function leftOfX(set, of, feeds)
  local x = (set[of].x or 0) - widthOf(feeds, of) - D.WALLET_GAP
  local max = NS.Constants and NS.Constants.TOAST_NUDGE_MAX or 600
  return math.max(-max, math.min(max, x))
end

--- The builder: the fields preset `name` writes, per feed, for a profile whose feeds are `feeds`
--- (`settings.toasts.feeds`, read for the widths a placement is built from). Answers
--- `{ [fid] = { field = value, kinds = { leaf = bool } } }`, fresh tables every call, or nil for an
--- unknown name. Only D.FIELDS are ever present.
function D.Fields(name, feeds)
  local p = D.Find(name)
  if not p then return nil end
  local out = {}
  for fid, spec in pairs(p.set) do
    local f = {}
    for _, field in ipairs(D.FIELDS) do f[field] = copy(spec[field]) end
    if spec.leftOf then f.x = leftOfX(p.set, spec.leftOf, feeds) end
    out[fid] = f
  end
  return out
end
