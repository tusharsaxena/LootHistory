local _, NS = ...
NS.ToastModel = NS.ToastModel or {}
local M = NS.ToastModel
local C = NS.Constants

-- The toast feeds' pure model (#38, toast spec docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md
-- §7.1-§7.3). No frames: the geometry and the lifecycle are LibKa0s-Feed-1.0's (core/FeedSetup.lua).
-- This file decides WHICH feed takes a gain and WHAT it keeps of it:
--
--   M.Config(fid)        the host's flat snapshot of one feed's settings (M.Rebuild drops it)
--   M.LiftShown(fid, n)  the Test act's lift of the feed's Maximum toasts cap (#43, F41); nil clears it
--   M.LiftPreview(fid, n)  test mode's and the unlock's lift of the same cap, by the samples shown
--   M.LayoutFor / MotionFor / StyleFor(fid)
--                        the Feed descriptor's `layout`, `motion` and `style` getters: one reused table
--                        per feed, filled from the profile. The Feed reads them on its first build and
--                        on Refresh() only, never per frame
--   M.Accepts(cfg, g)    the toast-only filter (D6, D7)
--   M.Key(g)             the Feed's merge key for a gain
--   M.NewPayload(g)      a copy of the reused GAIN scratch (the Feed stores a payload untouched)
--   M.FreePayload(p)     wiped back onto the spare list
--   M.Merge(old, new)    the descriptor's `d.merge` reducer: sums into `old`, frees `new`
--
-- An appearance is a toast of its own (#43, F42): it never folds into its item's toast.
--
-- Binds NS.Constants at load only; everything else (the profile, GainFeed.FIELDS) at call time.

local function wipe(t) for k in pairs(t) do t[k] = nil end end

local layoutCache = {}   -- fid -> { [kind] = the normalized layout }, dropped on Rebuild
-- fid -> { [kind] = { [id] = compiled template } }: each layout's own templates (#52 F84), compiled once
-- when its layout is cached and dropped with it, so a paint never parses one.
local templateCache = {}
-- fid -> { [kind] = { [slot] = { [id] = compiled wording } } }: each slot's own wording (#52 F86, F87), built
-- and dropped with the layout cache.
local slotTemplateCache = {}

local function feedSettings(fid)
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  local feeds = s and s.toasts and s.toasts.feeds
  return feeds and feeds[fid]
end

-- ── The host's config snapshot (§7.1) ────────────────────────────────────────────────────────

local cfgCache = {}
local lifts = {}   -- fid -> how many of the Test act's toasts are up (M.LiftShown); Rebuild keeps it
local previewLifts = {}   -- fid -> how many sticky samples test mode or the unlock shows (M.LiftPreview)

-- The Maximum toasts the Feed is handed: the stored cap plus the Test act's toasts still up and the
-- samples test mode or the unlock shows, so they take slots of their own and a live gain still meets
-- the stored cap (never past the Feed's SHOWN_MAX).
local function shownOf(fid, stored)
  local n = (lifts[fid] or 0) + (previewLifts[fid] or 0)
  stored = tonumber(stored)
  if n == 0 then return stored end
  return math.min((stored or 0) + n, C.TOAST_SHOWN_MAX)
end

local function setOf(src, into)
  wipe(into)
  if type(src) == "table" then
    for k, v in pairs(src) do if v then into[k] = true end end
  end
  return into
end

local function fillKinds(src, into)
  wipe(into)
  for leaf, kind in pairs(C.TOAST_KIND_KEYS) do
    local on = type(src) == "table" and src[leaf] == true
    if kind == C.GainKind.APPEARANCE and not C.FEATURE.toastAppearances then on = false end
    into[kind] = on
  end
  return into
end

local function fillConfig(c, f)
  c.enabled = f.enabled == true
  fillKinds(f.kinds, c.kinds)
  c.minQuality = tonumber(f.minQuality) or 0
  setOf(f.hideSources, c.hideSources)
  c.price, c.ilvl, c.counts, c.source = f.price, f.ilvl ~= false, f.counts ~= false, f.source ~= false
  c.hl, c.colors = type(f.hl) == "table" and f.hl or {}, type(f.colors) == "table" and f.colors or {}
  c.soundChannel = f.soundChannel   -- Compat.SoundChannel reads an unknown word as Master
  c.showInCombat, c.clickThrough = f.showInCombat ~= false, f.clickThrough == true
  c.hoverTip = f.hoverTip ~= false
  -- The icon (#43, F47): drawn unless Show icon is off; its edge in the quality color; its own edge
  -- (the skin not drawing it) in the skin's icon border color, which the content resolves per paint so
  -- a skin switch's repaint reads the new one. The class color comes first and rides the style.
  c.iconShow, c.iconByQuality = f.iconShow ~= false, f.iconBorderByQuality == true
  c.itemIcon = f.itemIcon ~= false   -- Use the item's icon (#57), on unless switched off
  c.iconEdgeSkin = f.iconBorderStyleFromSkin == false and f.iconBorderColorFromSkin ~= false
    and f.useClassColorIconBorder ~= true
end

--- The flat snapshot of feed `fid` (cached until M.Rebuild). Draw paths read this, never the profile.
--- A feed with no stored settings is a disabled one with no kinds.
function M.Config(fid)
  local c = cfgCache[fid]
  if c and c.fresh then return c end
  c = c or { kinds = {}, hideSources = {} }
  cfgCache[fid] = c
  local f = feedSettings(fid)
  c.shown = shownOf(fid, f and f.shown)
  if f then
    fillConfig(c, f)
  else
    c.enabled = false
    fillKinds(nil, c.kinds)
    wipe(c.hideSources)
    c.hl, c.colors = {}, {}
    c.iconShow, c.iconByQuality, c.iconEdgeSkin, c.itemIcon = true, false, false, true
  end
  c.fresh = true
  return c
end

--- Lift feed `fid`'s Maximum toasts by `n`, the Test act's toasts up (#43, F41: every kind it pushes
--- shows at once, and live gains keep the cap): Config(fid).shown and LayoutFor(fid).shown answer
--- stored + n, capped at C.TOAST_SHOWN_MAX. nil clears it. The host Refresh()es the feed after, so the Feed re-reads it; a
--- settings write (Rebuild) keeps it.
function M.LiftShown(fid, n)
  lifts[fid] = tonumber(n)
  local c = cfgCache[fid]
  if c then c.fresh = nil end
end

--- Lift feed `fid`'s Maximum toasts by `n`, the sticky samples test mode or the unlock shows (#43, the
--- owner's follow-up to F41: the preview shows every kind at once, as the Test act does), on top of
--- any Test act lift. nil clears it. The host Refresh()es the feed after, as for M.LiftShown.
function M.LiftPreview(fid, n)
  previewLifts[fid] = tonumber(n)
  local c = cfgCache[fid]
  if c then c.fresh = nil end
end

--- Drop every cached snapshot (a settings write, a profile switch); the next Config re-reads.
function M.Rebuild()
  for _, c in pairs(cfgCache) do c.fresh = nil end
  for fid in pairs(layoutCache) do layoutCache[fid] = nil end
  for fid in pairs(templateCache) do templateCache[fid] = nil end
  for fid in pairs(slotTemplateCache) do slotTemplateCache[fid] = nil end
end

--- Feed `fid`'s layout for toast type `kind` (feedback round F16-F19), normalized from what the profile
--- stores (NS.ToastLayout.Normalize; nothing stored: the default, today's toast). Cached per feed and
--- kind until the next Rebuild (every SETTINGS_CHANGED `toasts` / `profile`). Read-only. The layout's
--- own templates compile here, once per build (#52 F84; M.TemplatesOf).
function M.LayoutOf(fid, kind)
  local byKind = layoutCache[fid]
  if not byKind then byKind = {}; layoutCache[fid] = byKind end
  local L = byKind[kind]
  if not L then
    local f = feedSettings(fid)
    local stored = f and type(f.layouts) == "table" and f.layouts[kind] or nil
    local tpls, stpls = {}, {}
    L = NS.ToastLayout.Normalize(stored, kind, tpls, stpls)
    byKind[kind] = L
    local t = templateCache[fid]
    if not t then t = {}; templateCache[fid] = t end
    t[kind] = tpls
    local st = slotTemplateCache[fid]
    if not st then st = {}; slotTemplateCache[fid] = st end
    st[kind] = stpls
  end
  return L
end

--- Feed `fid`'s compiled templates for toast type `kind` (#52 F84): { [id] = segments } for each element
--- whose template the layout sets (ToastTemplate.Compile); an element missing here draws its default.
--- Built with M.LayoutOf's cache and dropped with it on Rebuild. Read-only.
function M.TemplatesOf(fid, kind)
  local t = templateCache[fid]
  local tpls = t and t[kind]
  if tpls then return tpls end
  M.LayoutOf(fid, kind)
  return templateCache[fid][kind]
end

--- Feed `fid`'s compiled per-slot wording for toast type `kind` (#52 F86, F87): { [slot] = { [id] =
--- segments } } for each element or Text element its slot words (a slot with none is absent). Built with
--- M.LayoutOf's cache and dropped with it on Rebuild. Read-only.
function M.SlotTemplatesOf(fid, kind)
  local t = slotTemplateCache[fid]
  local stpls = t and t[kind]
  if stpls then return stpls end
  M.LayoutOf(fid, kind)
  return slotTemplateCache[fid][kind]
end

-- ── The descriptor getters (§7.1) ────────────────────────────────────────────────────────────

local layouts, motions, styles = {}, {}, {}

local function reused(cache, fid)
  local t = cache[fid]
  if not t then t = {}; cache[fid] = t end
  wipe(t)
  return t
end

--- The Feed's `layout` for feed `fid` (Feed doc *layout keys*). The stored leaves are the Feed's own
--- words apart from `grow`, which is stored lower case.
function M.LayoutFor(fid)
  local t, f = reused(layouts, fid), feedSettings(fid)
  if not f then return t end
  t.slot, t.x, t.y = f.slot, f.x, f.y
  t.grow = f.grow == "down" and "DOWN" or "UP"
  t.shown, t.width, t.rowHeight, t.iconSize = shownOf(fid, f.shown), f.width, f.rowHeight, f.iconSize
  t.padding, t.gap, t.align, t.iconSide = f.padding, f.gap, f.align, f.iconSide
  -- The Row 1 right slot (`tr`) draws at the toast's corner, the title fitted before it (#43, F45), always.
  t.countEdge = true
  return t
end

-- The stored enter word -> the Feed's (Feed doc *motion keys*). The profile names the way the toast
-- moves ("up": it rises into place), the Feed the side it comes in from, so up and down swap here and
-- only here (F14: "Slide up" moved the toast down); the rest are the same word.
local ENTER = { none = "none", fade = "fade", left = "left", right = "right", up = "down", down = "up" }
-- The exit's words pass as they are (F31): the Feed names the side a toast leaves toward.
local EXIT = { none = "none", fade = "fade", left = "left", right = "right", up = "up", down = "down" }

--- The Feed's `motion` for feed `fid` (Feed doc *motion keys*). `enter` is translated through ENTER,
--- and a word outside it (a hand-edited profile) is left out, so the Feed's default applies; the
--- countdown bar is on unless turned off (F14); right-click dismiss is not a setting (D14); `settle` re-reads the counts (§7.4).
function M.MotionFor(fid)
  local t, f = reused(motions, fid), feedSettings(fid)
  if not f then return t end
  t.enter = ENTER[f.enter]
  t.exit, t.exitTime = EXIT[f.exit], f.fade
  t.enterTime, t.hold, t.fadeTime, t.mergeWindow = f.enterTime, f.hold, f.fade, f.merge
  t.pulse, t.timerBar, t.smooth, t.pin = f.pulse ~= false, f.timerBar ~= false, f.smooth ~= false, f.pin ~= false
  t.rightDismiss = true
  t.settle = C.TOAST_COUNT_SETTLE
  return t
end

-- The style leaves stored under the Feed's own key names (§7.1).
local STYLE_SAME = {
  "bgColorFromSkin", "bgType", "bgColor", "bgColor2", "bgTexture",
  "borderStyleFromSkin", "borderStyle", "borderSize", "borderColorFromSkin", "borderColor",
  "fontFromSkin", "font", "fontSize", "fontSize2", "fontFlags", "fontShadowFromSkin", "fontShadow",
  "fontColorFromSkin", "fontColor",
}

local bgClass, bgClass2, barClass, trackClass, iconClass = {}, {}, {}, {}, {}
local barFill = {}   -- fid -> the reused bar color with the opacity folded in

-- The countdown bar's leaves under the Feed's own key names (F25).
local BAR_SAME = { "barTexture", "barTextureFromSkin", "barColorFromSkin", "barHeight", "barPosition",
  "barDirection", "barFrom", "barTrack", "barTrackColor", "barTrackColorFromSkin" }   -- fid -> the reused class color of its fill (one per feed: alphas differ)

--- `stored` in the player's class color, its own alpha kept (options-ui-§17), in feed `fid`'s reused
--- table of `cache`; nil when the class does not resolve, so the caller falls through to the skin,
--- then the swatch.
local function classColor(stored, cache, fid)
  local into = cache[fid]
  if not into then into = {}; cache[fid] = into end
  local r, g, b = NS.Compat.ClassColor(NS.Compat.PlayerClassFile())
  if not r then return nil end
  into.r, into.g, into.b = r, g, b
  into.a = type(stored) == "table" and tonumber(stored.a) or 1
  return into
end

--- The background's two Use class color companions (options-ui-§17): the Feed's style has no class
--- fill, so the host resolves it. Class comes first, before the skin: a resolved class color turns the
--- fill's FromSkin off and draws as the swatch would. The gradient end takes its own companion while
--- the fill is not the skin's.
local function classFill(t, f, fid)
  if f.useClassColorBgColor == true then
    local c = classColor(f.bgColor, bgClass, fid)
    if c then t.bgColor, t.bgColorFromSkin = c, false end
  end
  if f.useClassColorBgColor2 == true and t.bgColorFromSkin == false then
    local c = classColor(f.bgColor2, bgClass2, fid)
    if c then t.bgColor2 = c end
  end
end

--- The bar's color for the Feed: the swatch, or the class color under Use class color (which turns
--- the skin's off, as the background's does); the track's class color the same way. Bar opacity rides
--- `barAlpha`, which the library multiplies into whichever color it draws, the skin's included (F48),
--- so it is never folded into the swatch. Never writes the stored swatch.
local function barFillOf(t, f, fid)
  local src = f.barColor
  if f.useClassColorBar == true then
    local c = classColor(f.barColor, barClass, fid)
    if c then src, t.barColorFromSkin = c, false end
  end
  if type(src) == "table" then
    local into = barFill[fid] or {}
    barFill[fid] = into
    into.r, into.g, into.b = src.r, src.g, src.b
    into.a = tonumber(src.a) or 1
    t.barColor = into
  else
    t.barColor = nil
  end
  t.barAlpha = tonumber(f.barAlpha) or 1
  if f.useClassColorBarTrackColor == true then
    local c = classColor(f.barTrackColor, trackClass, fid)
    if c then t.barTrackColor, t.barTrackColorFromSkin = c, false end
  end
end

--- The icon's look (#43, F47): the crop and the opacity as stored; the edge from the skin while
--- Use the skin's border is on (the library's S.IconBorder), else the style's own, its color the swatch
--- or, under Use class color, the class color at the swatch's alpha. The skin's icon border color and
--- the quality color ride the row spec (ToastContent), over this one.
local function iconOf(t, f, fid)
  t.iconZoom, t.iconAlpha = f.iconZoom, f.iconAlpha
  t.iconBorderFromSkin = f.iconBorderStyleFromSkin ~= false
  t.iconBorderStyle, t.iconBorderSize, t.iconBorderColor = f.iconBorderStyle, f.iconBorderSize, f.iconBorderColor
  if f.useClassColorIconBorder == true then
    local c = classColor(f.iconBorderColor, iconClass, fid)
    if c then t.iconBorderColor = c end
  end
end

--- The Feed's `style` for feed `fid` (Feed doc *Style over the skin*): the stored leaves passed
--- through, the three renamed toggles mapped, and the stored font sizes always drawn (Options' cause
--- L11). An empty `font` (the profile's "the skin's own", as settings.appearance.font stores it) is
--- left out, so the Feed's own resolution applies. The countdown bar's keys (F25) pass through, its
--- opacity as `barAlpha` (F48) and its class color resolved here; the icon's look (F47, iconOf) is
--- mapped. The glow's color is left out, so the Feed's skin default applies; its width and breath
--- are the fixed C.TOAST_GLOW_THICKNESS and C.TOAST_GLOW_INTENSITY (1 UI unit, peak 0.4), not settings.
function M.StyleFor(fid)
  local t, f = reused(styles, fid), feedSettings(fid)
  if not f then return t end
  t.glowThickness, t.glowIntensity = C.TOAST_GLOW_THICKNESS, C.TOAST_GLOW_INTENSITY
  for i = 1, #STYLE_SAME do
    local k = STYLE_SAME[i]
    t[k] = f[k]
  end
  if t.font == "" then t.font = nil end
  t.borderTint, t.borderClass, t.fontClass = f.borderByQuality == true, f.useClassColorBorder == true,
    f.useClassColorFont == true
  t.fontSizeFromSkin = false
  classFill(t, f, fid)
  for i = 1, #BAR_SAME do t[BAR_SAME[i]] = f[BAR_SAME[i]] end
  barFillOf(t, f, fid)
  iconOf(t, f, fid)
  return t
end

-- ── The filter (§7.2) ────────────────────────────────────────────────────────────────────────

local IN_ONLY = { ITEM = true, GOLD = true, APPEARANCE = true }

--- True when feed config `cfg` shows gain `g`: the feed is on and takes the kind, an item clears the
--- feed's minimum quality, its source is not hidden, and it is a gain (only reputation shows a loss).
function M.Accepts(cfg, g)
  if not (cfg and cfg.enabled and g and cfg.kinds[g.kind]) then return false end
  if g.kind == C.GainKind.ITEM and (tonumber(g.quality) or 0) < (cfg.minQuality or 0) then return false end
  if g.source and cfg.hideSources[g.source] then return false end
  if IN_ONLY[g.kind] and g.dir ~= "IN" then return false end
  return true
end

--- Why feed config `cfg`, which is on, turns gain `g` away, in a word for the log (DC-11): the first of
--- M.Accepts' tests that fails. Asked only while logging is on.
function M.WhyNot(cfg, g)
  if not cfg.kinds[g.kind] then return "type off" end
  if g.kind == C.GainKind.ITEM and (tonumber(g.quality) or 0) < (cfg.minQuality or 0) then return "quality" end
  if g.source and cfg.hideSources[g.source] then return "source hidden" end
  return "a loss"
end

-- ── Keys, payloads and the merge reducer (§7.3) ──────────────────────────────────────────────

local KEY_PREFIX = { ITEM = "i:", CURRENCY = "c:", SKILL = "s:" }

--- The Feed's merge key for `g`: one per thing, reputation split by direction, every appearance on
--- one key (a burst reads "x3" with the latest name). nil for a kind the feeds do not know.
function M.Key(g)
  local kind = g and g.kind
  if kind == C.GainKind.GOLD then return "g" end
  if kind == C.GainKind.XP then return "x" end
  if kind == C.GainKind.APPEARANCE then return "a" end
  if kind == C.GainKind.REPUTATION then return "r:" .. tostring(g.id) .. ":" .. tostring(g.dir) end
  local prefix = KEY_PREFIX[kind]
  return prefix and (prefix .. tostring(g.id)) or nil
end

local spares = {}
M._spares = spares   -- tests only: the spare list's identity

--- A payload of its own for one feed: every GAIN field copied out of the reused scratch (the Feed
--- stores it untouched). Takes a spare when one is there.
function M.NewPayload(g)
  local p = table.remove(spares) or {}
  local fields = NS.GainFeed.FIELDS
  for i = 1, #fields do
    local k = fields[i]
    p[k] = g[k]
  end
  return p
end

--- Wipe `p` back onto the spare list (a refused push, a merged-away payload).
function M.FreePayload(p)
  if type(p) ~= "table" then return end
  wipe(p)
  spares[#spares + 1] = p
end

-- The fields a later gain of the same key moves forward (the newest read wins). `levelUp` is not one:
-- a level gained inside the merge window stays gained (it is ORed below, as newLook is).
local MOVING = { "standing", "threshold", "rank", "label", "level", "cur", "max", "new", "barValue", "barMax" }
-- An appearance burst shows the latest look.
local LATEST_LOOK = { "id", "itemID", "link", "name", "quality", "icon" }

local function addNumber(old, new, k)
  old[k] = (tonumber(old[k]) or 0) + (tonumber(new[k]) or 0)
end

-- A cached price (§7.4, filled lazily by the content) is summed only when both sides carry one; a
-- side that never painted leaves the sum unknown, so the cache is dropped and the next paint
-- prices the summed quantity.
local function addCached(old, new, k)
  local a, b = tonumber(old[k]), tonumber(new[k])
  old[k] = (a and b) and (a + b) or nil
end

local function copyFields(old, new, list)
  for i = 1, #list do
    local k = list[i]
    if new[k] ~= nil then old[k] = new[k] end
  end
end

--- The descriptor's `d.merge`: `new` summed into `old` (qty and the cached values), the moving
--- fields refreshed (a skill-up keeps its first `old` rank), the highlight carried forward, `new`
--- freed onto the spare list. Answers `old`.
function M.Merge(old, new)
  if type(old) ~= "table" or type(new) ~= "table" then return new end
  addNumber(old, new, "qty")
  addCached(old, new, "value")
  addCached(old, new, "vendor")
  addCached(old, new, "ah")
  copyFields(old, new, MOVING)
  if old.kind == C.GainKind.APPEARANCE then copyFields(old, new, LATEST_LOOK) end
  old.newLook = old.newLook or new.newLook
  old.levelUp = old.levelUp or new.levelUp
  old.highlight = old.highlight or new.highlight
  M.FreePayload(new)
  return old
end
