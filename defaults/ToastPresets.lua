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

-- ── each preset's own toast layouts (#51 F83) ────────────────────────────────────────────────
--
-- A feed's `layouts` names, per kind it shows (keyed by GainKind, as `settings.toasts.feeds.<fid>.layouts`
-- stores them), the elements in each slot; a kind left at its default (modules/ToastLayout.lua's
-- DEFAULTS) is not listed and stores none. D.Fields builds each through NS.ToastLayout.Build with the
-- dot separator, so a slot of two or more elements reads "a · b", unless the slot spec names its own
-- separator (`sep`) or carries its own wording (`tpl`, { [id] = wording }, #52 F86), and an element
-- this client lacks is left out (Warband and money's Held by container on WoW Forever, Proficiency on
-- Retail, Expansion on WoW Forever). `layouts` is not a D.FIELDS key: the match never reads it, so a
-- layout edited after an apply still names the preset.
--
-- The layouts follow the owner's SmokeTest1 profile (docs/superpowers/specs/2026-12-06-preset-layouts-
-- design.md, which amends #51 F83 and #52 F94's "no new element, no wording"): Intermediate IS
-- SmokeTest1 (its money Row 2 right placeholder Text left out); Simple is Intermediate less Row 3 and
-- less Source; Advanced is Intermediate plus a figure or two, and is the new profile's DEFAULTS, so it
-- lists none; Expert is the richest. The item's Name and Upgrade short and the appearance's Equip slot
-- and Item type keep the owner's space, and the appearance's Item type reads "(Plate)". A kind whose
-- preset layout equals the default (Intermediate's item, XP and skill-up; Expert's skill-up) is not
-- listed. tests/test_toast_presets.lua pins each preset's layouts on both clients, and
-- tests/test_toast_render.lua the render.
D.LAYOUT_SEP = "dot"

local NAME_UPGRADE = { "name", "upgradeShort", sep = "space" }
local LOOK_TYPE = { "slot", "itemType", sep = "space", tpl = { itemType = "({value})" } }

local SIMPLE_LAYOUTS = {
  ITEM = { icon = { "ilvl" }, tl = NAME_UPGRADE, tr = { "change" }, r1l = { "bags" }, r1r = { "price" } },
  GOLD = { tl = { "change" }, r1l = { "amount" } },
  CURRENCY = { tl = { "name" }, tr = { "change" }, r1l = { "progress" } },
}
local INTERMEDIATE_LAYOUTS = {
  GOLD = { tl = { "change" }, tr = { "source" }, r1l = { "amount" } },
  CURRENCY = { tl = { "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "source" } },
  APPEARANCE = { tl = { "name" }, r1l = LOOK_TYPE },
  REPUTATION = { tl = { "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "source" }, r2l = { "standing" } },
}
local EXPERT_LOOT = {
  ITEM = { icon = { "ilvl" }, tl = NAME_UPGRADE, tr = { "change" }, r1l = { "bags", "sessionTotal" }, r1r = { "source" },
           r2l = { "vendor", "bind" }, r2r = { "ah" } },
  APPEARANCE = { tl = { "name" }, tr = { "source" }, r1l = LOOK_TYPE, r1r = { "look" } },
}
local EXPERT_PROGRESS = {
  REPUTATION = { tl = { "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "source" },
                 r2l = { "standing", "sessionTotal" }, r2r = { "remaining", "warband" } },
  XP = { tl = { "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "source" },
         r2l = { "remaining", "rested" }, r2r = { "timeToLevel", "perHour" } },
}
local EXPERT_WALLET = {
  GOLD = { tl = { "change" }, tr = { "source" }, r1l = { "amount" }, r1r = { "bags" }, r2l = { "sessionTotal" },
           r2r = { "perHour" } },
  CURRENCY = { tl = { "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "source" },
               r2l = { "weeklyCap", "sessionTotal" }, r2r = { "remaining" } },
}

--- `feed` (an `on` table) with its layouts spec `layouts`. Answers `feed`.
local function withLayouts(feed, layouts)
  feed.layouts = layouts
  return feed
end
withLayouts(wallet, EXPERT_WALLET)

-- In the picker's order. `feeds` is how many feeds the preset turns on.
D.PRESETS = {
  { id = "simple", label = "Simple", feeds = 1,
    description = "One feed: items, money and currencies, Common and better.",
    set = { main = withLayouts(on(LOOT_SPOT, { "item", "money", "currency" }, 1, 4), SIMPLE_LAYOUTS),
            progress = OFF, extra = OFF } },
  { id = "intermediate", label = "Intermediate", feeds = 1,
    description = "One feed that shows every kind of gain.",
    set = { main = withLayouts(on(LOOT_SPOT, ALL, 0, 6), INTERMEDIATE_LAYOUTS), progress = OFF, extra = OFF } },
  { id = "advanced", label = "Advanced", feeds = 2,
    description = "Two feeds: Loot, and Progress for reputation, experience and skill-ups. A new profile's setup.",
    set = { main = on(LOOT_SPOT, { "item", "money", "currency", "appearance" }, 0, 5),
            progress = on(PROGRESS_SPOT, PROGRESS_KINDS, 0, 5), extra = OFF } },
  { id = "expert", label = "Expert", feeds = 3,
    description = "Three feeds: Loot, Progress, and a Wallet feed (the third feed) for money and currencies.",
    set = { main = withLayouts(on(LOOT_SPOT, { "item", "appearance" }, 0, 5), EXPERT_LOOT),
            progress = withLayouts(on(PROGRESS_SPOT, PROGRESS_KINDS, 0, 5), EXPERT_PROGRESS), extra = wallet } },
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

--- Layouts spec `spec` ({ [GainKind] = slot -> elements }) as a stored `layouts` table: each built by
--- NS.ToastLayout.Build (read at call time; this file loads above every module) with D.LAYOUT_SEP.
local function buildLayouts(spec)
  local out, TL = {}, NS.ToastLayout
  for kind, d in pairs(spec) do out[kind] = TL.Build(kind, d, D.LAYOUT_SEP) end
  return out
end

--- The builder: every feed preset `name` writes, WHOLE. Each feed is its own defaults
--- (defaults/Profile.lua) with the preset's D.FIELDS laid on top, and its own layouts where it lists
--- them (#51 F83); an off feed is its defaults with `enabled = false`. Answers `{ [fid] = <a whole feed
--- table> }`, fresh tables every call, or nil for an unknown name.
function D.Fields(name)
  local p = D.Find(name)
  if not p then return nil end
  local out = {}
  for fid, spec in pairs(p.set) do
    local f = defaultsOf(fid)
    for _, field in ipairs(D.FIELDS) do
      if spec[field] ~= nil then f[field] = copy(spec[field]) end
    end
    if spec.layouts then f.layouts = buildLayouts(spec.layouts) end
    out[fid] = f
  end
  for fid, spec in pairs(p.set) do
    if spec.leftOf then out[fid].x = leftOfX(out, spec.leftOf) end
  end
  return out
end
