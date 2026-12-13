local _, NS = ...
NS.ToastContent = NS.ToastContent or {}
local TC = NS.ToastContent
local C = NS.Constants

-- The toast row content (#38, toast spec docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md
-- §7.4): pure. TC.Content(fid, spec, payload, key) sits behind each feed's `d.content` and fills the
-- Feed's reused row spec from a payload. The Feed wipes the spec (and its three `lines` tables) before
-- each call and runs it under pcall (LibKa0s docs/api/Feed/version-1.1.1.1-docs.md, *The payload and
-- the row spec*); it draws everything, this file only says what. Answers nothing (draw) or false
-- (skip the payload).
--
--   icon, tint, title, count    every kind (the first line)
--   badge                       an item's level, over the icon (cfg.ilvl)
--   prefix                      ‹standing› on reputation, ‹level› on experience
--   lines[1]                    Row 2 (r1l, r1r): the counts as container marks (items, money), the cap
--                               (currencies) or the progress (reputation, experience); the source tag
--                               on the right
--   lines[2]                    Row 3 (r2l, r2r): an item's prices by the feed's price mode and its
--                               upgrade over the equipped item (TC.Upgrade, T13)
--   lines[3]                    the Feed's spare line, which no slot fills since #51 F81
--   highlight                   the first switched-on highlight that applies; its name is kept on
--                               the payload (p.highlight) for the host's sound (modules/ToastFeed.lua)
--
-- Each secondary part is built under pcall: a client read that raises leaves its line empty and the
-- rest of the row draws. The slow reads are cached on the payload so a repaint or the settle re-read
-- (motion.settle) does not repeat them: the item extras (p.ilvl, p.sellUnit, p.extrasRead) and the
-- prices (p.vendor, p.ah, p.value; p.ah is false once gathered with no price). The merge reducer
-- (modules/ToastModel.lua M.Merge) sums or drops the price cache. The counts are read on every call,
-- so the settle re-read sees the bags after the client caught up (client-quirks-§3).
--
-- Binds NS.Constants at load only; every other read (NS.Compat, NS.Skin, NS.L, NS.Util,
-- NS.HoldingsTally, NS.Holdings, NS.AuctionPrice, the profile) at call time.

local K = C.GainKind
local floor = math.floor

local function L(s) return NS.L[s] end
local function fmtCount(n) return NS.Compat.FormatCount(n) end
-- Money with the client's coin icons (F7), the farm windows' form.
local function money(v) return NS.Compat.CoinMarkup(v) end

-- An element's formats (#52 F85; `f` is its layout `fmt[id]` entry, NOFMT when it has none): a count by
-- its Numbers as, money by its Money as. The defaults are today's forms.
local NOFMT = {}
local function countAs(v, f)
  if f.num == "short" then return NS.ToastTemplate.Number(v, "short") end
  return fmtCount(v)
end
local function moneyAs(v, f)
  local how = f.money
  if how == nil or how == "coins" then return money(v) end
  return NS.ToastTemplate.Money(v, how)
end

-- ── colors (reused tables, refilled per call: a skin switch's repaint reads the new values) ─────

local function fill(t, r, g, b, a)
  a = a or 1
  t[1], t[2], t[3], t[4] = r, g, b, a
  t.r, t.g, t.b, t.a = r, g, b, a
  return t
end

local tints = {}

local function qualityTint(q)
  q = tonumber(q)
  if not (q and NS.QualityColor) then return nil end
  local r, g, b = NS.QualityColor(q)
  if r == nil then return nil end
  tints[q] = tints[q] or {}
  return fill(tints[q], r, g, b, 1)
end

local tokens = {}

--- The skin's color token `name` as a reused color table, or nil when the skin has none.
local function token(name)
  local S = NS.Skin
  if not (S and S.Color) then return nil end
  local r, g, b, a = S.Color(name)
  if type(r) ~= "number" then return nil end
  tokens[name] = tokens[name] or {}
  return fill(tokens[name], r, g, b, a)
end

local KIND_COLOR = { [K.XP] = "xp", [K.REPUTATION] = "rep", [K.SKILL] = "skill" }
local swatches = {}

--- A kind's color (§8.4): the owner token C.TOAST_TOKENS[key] (`lh.toast.<key>`, core/SkinSetup.lua)
--- while its FromSkin companion is on, else (or while the skin has no such token, the degraded
--- facade) the feed's stored swatch.
local function kindColor(cfg, kind)
  local key = KIND_COLOR[kind]
  local colors = type(cfg.colors) == "table" and cfg.colors or {}
  if colors[key .. "FromSkin"] ~= false then
    local c = token(C.TOAST_TOKENS[key])
    if c then return c end
  end
  local sw = colors[key]
  if type(sw) ~= "table" then return nil end
  swatches[key] = swatches[key] or {}
  return fill(swatches[key], sw.r or sw[1], sw.g or sw[2], sw.b or sw[3], sw.a or sw[4])
end

local function byte(v) return floor((tonumber(v) or 0) * 255 + 0.5) end

--- `text` in color `c` as inline codes; the text alone when there is no color.
local function colored(c, text)
  if not c then return text end
  return ("|cff%02x%02x%02x"):format(byte(c.r), byte(c.g), byte(c.b)) .. text .. "|r"
end

-- ── the counts (§7.4: container marks plus a count) ──────────────────────────────────────────

local marks = {}

local function mark(container)
  local m = marks[container]
  if not m then
    m = NS.IconTextureMarkup(C.TIP_ICONS[container], C.TIP_ICON_FALLBACK, 0)
    marks[container] = m
  end
  return m
end

local PARTS = {}

local function addPart(n, container, v, fmt, f)
  v = tonumber(v)
  if not v or v <= 0 then return n end
  n = n + 1
  PARTS[n] = mark(container) .. " " .. fmt(v, f)
  return n
end

local function joined(n)
  if n == 0 then return nil end
  return table.concat(PARTS, "  ", 1, n)
end

local function ledgerOn()
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  return s ~= nil and s.trackLedger ~= false
end

-- The logged-in holder's bags and bank, and the warband's tabs, from M1's tally.
local function tallyCounts(id)
  local _, rows, n = NS.HoldingsTally:Item(id)
  local bags, bank, tabs
  for i = 1, n or 0 do
    local r = rows[i]
    if r.isMe then
      bags, bank = r.containers[C.Container.BAGS], r.containers[C.Container.BANK]
    elseif r.isWarband then
      tabs = r.containers[C.Container.TABS]
    end
  end
  return bags, bank, tabs
end

-- An item's bags, bank and warband tabs (the tabs Retail only): a sample's own (F37; a sample never
-- reads the client), the ledger's tally while the ledger is on, else the live counts. Held by container
-- and Total both read this, so the two never disagree (#51 F82).
local function heldItem(p)
  local id = tonumber(p.id)
  if not id then return nil end
  local bags, bank, tabs
  local sc = p.sampleCounts
  if sc then bags, bank, tabs = sc[1], sc[2], sc[3]
  elseif p.sample then return nil
  elseif ledgerOn() and NS.HoldingsTally then
    bags, bank, tabs = tallyCounts(id)
  else
    bags, bank, tabs = NS.Compat.LiveItemCounts(id)
  end
  if not C.FEATURE.warbandBank then tabs = nil end
  return bags, bank, tabs
end

local function itemCounts(p, f)
  local bags, bank, tabs = heldItem(p)
  local n = addPart(0, C.Container.BAGS, bags, countAs, f)
  n = addPart(n, C.Container.BANK, bank, countAs, f)
  return joined(addPart(n, C.Container.TABS, tabs, countAs, f))
end

-- The money held, the bags and the warband's (Retail only, while the ledger is on): a sample's own.
local function heldGold(p)
  local sc = p.sampleCounts
  if sc then return sc[1], C.FEATURE.warbandBank and sc[3] or nil end
  if p.sample then return nil end
  local tabs
  if C.FEATURE.warbandBank and ledgerOn() and NS.Holdings then
    local e = NS.Holdings:Get(C.WARBAND_HOLDER)
    tabs = e and e.money
  end
  return NS.Compat.GetMoney(), tabs
end

local function goldCounts(p, f)
  local sc = p.sampleCounts
  if sc then   -- a sample's own (F37)
    local n = addPart(0, C.Container.BAGS, sc[1], moneyAs, f)
    if C.FEATURE.warbandBank then n = addPart(n, C.Container.TABS, sc[3], moneyAs, f) end
    return joined(n)
  end
  local n = addPart(0, C.Container.BAGS, NS.Compat.GetMoney(), moneyAs, f)
  if C.FEATURE.warbandBank and ledgerOn() and NS.Holdings then
    local e = NS.Holdings:Get(C.WARBAND_HOLDER)
    n = addPart(n, C.Container.TABS, e and e.money, moneyAs, f)
  end
  return joined(n)
end

-- ── the first secondary line's left part, per kind ───────────────────────────────────────────

--- A currency's have and cap: held, or earned this season when the cap counts that; nil with no cap
--- (#51 F82: Progress and To go draw nothing then).
local function capNumbers(p)
  local q, max, earned, uses
  if p.sampleCap then q, max = p.sampleCap[1], p.sampleCap[2]   -- a test-mode sample's own (F13)
  elseif not p.sample then q, max, earned, uses = NS.Compat.CurrencyCap(p.id) end
  local have = tonumber((uses and earned) or q)
  max = tonumber(max)
  if not (have and max and max > 0) then return nil end
  return have, max
end

--- sem.warn from 70% of the cap and sem.bad from 90%, else nil.
local function capColor(have, max)
  local r = have / max
  return (r >= 0.9 and token("sem.bad")) or (r >= 0.7 and token("sem.warn")) or nil
end

--- A currency's cap (§7.4): "have / max", in the cap's warning colors; nil with no cap.
local function capLine(p, f)
  local have, max = capNumbers(p)
  if not have then return nil end
  return countAs(have, f) .. " / " .. countAs(max, f), capColor(have, max)
end

--- The reputation inside the current standing and the standing's size (#51 F82: Compat.FactionSnapshot's
--- barValue and barMax, the paragon bar while paragon is on), or nil.
local function repBar(p)
  local v, m = tonumber(p.barValue), tonumber(p.barMax)
  if not (v and m and m > 0) then return nil end
  return v, m
end

local function repProgress(p, f)
  local v, m = repBar(p)
  if not v then return nil end
  f = f or NOFMT
  return countAs(v, f) .. " / " .. countAs(m, f)
end

-- The value is the percentage (its template "{value}% of level"); a level-up's "Level 71" is the
-- whole piece (the third answer), drawn as it is.
local function xpProgress(p)
  if p.levelUp and p.level then return L("Level %s"):format(tostring(p.level)), nil, true end
  local cur, max = tonumber(p.cur), tonumber(p.max)
  if not (cur and max and max > 0) then return nil end
  return ("%.1f"):format(cur / max * 100)
end

local SOURCE_KINDS = { [K.ITEM] = true, [K.CURRENCY] = true, [K.GOLD] = true, [K.APPEARANCE] = true,
                       [K.REPUTATION] = true, [K.XP] = true }
-- The kinds whose OTHER stamp is only the fallback guess, so Source draws nothing for it (#51 F82).
local QUIET_OTHER = { [K.REPUTATION] = true, [K.XP] = true }

-- ── item extras and the value line (§7.4) ────────────────────────────────────────────────────

--- The item level and the unit sell price, read once per payload (Compat.GetItemExtras' 1st and 3rd
--- returns). An uncached item answers no price yet, so it is read again on the next paint.
local function extras(p)
  if p.extrasRead or not p.link then return end
  local ilvl, _, sell = NS.Compat.GetItemExtras(p.link)
  p.ilvl, p.sellUnit = tonumber(ilvl), tonumber(sell)
  p.extrasRead = sell ~= nil or nil
end

local function vendorTotal(p, qty)
  if p.vendor == nil then
    extras(p)
    local unit = p.sellUnit
    p.vendor = (unit and unit > 0) and unit * qty or nil
  end
  return p.vendor
end

-- The AH price: a sample's own unit price (F37), else the recorded row's own map when the gain was
-- recorded, else gathered once.
local function ahUnit(p)
  if p.sampleAH then return p.sampleAH end
  if p.sample then return nil end
  local AP = NS.AuctionPrice
  local map = type(p.record) == "table" and p.record.auctionPrice or nil
  if map == nil and AP and p.link then map = AP:GatherAll(p.link, p.id) end
  return AP and map and AP:Pick(map)
end

local function ahTotal(p, qty)
  if p.ah == nil then
    local unit = tonumber(ahUnit(p))
    p.ah = (unit and unit > 0) and unit * qty or false
  end
  return p.ah or nil
end

local function priced(label, v, f)
  if not v then return nil end
  return L(label) .. " " .. moneyAs(v, f)
end

-- The Price element's text for a price mode (`both`: vendor then AH inline, joined by the middle dot,
-- #45 F54; `ah`; `highest`: the larger; `vendor` and anything else: the vendor price).
local function priceText(mode, vendor, ah, f)
  if mode == "both" then
    local v, a = priced("Vendor", vendor, f), priced("AH", ah, f)
    if v and a then return v .. NS.ToastLayout.SEPARATORS.dot .. a end
    return v or a
  end
  if mode == "ah" then return priced("AH", ah, f) end
  if mode == "highest" and ah and (not vendor or ah > vendor) then return priced("AH", ah, f) end
  return priced("Vendor", vendor, f)
end

-- ── the upgrade rule (§7.4, T13) ─────────────────────────────────────────────────────────────

local ITEMCLASS_WEAPON, ITEMCLASS_ARMOR = 2, 4

-- Whether the equipped `link` is the reference for a new item of this class and subclass: a weapon
-- the equipped weapon's subclass; armor of a worn type (Retail: the class's; WoW Forever: the
-- equipped piece's). A cloak is cloth for every class, so it takes no armor-type gate.
local function fits(classID, subclassID, equipLoc, classFile, link)
  if classID == ITEMCLASS_WEAPON then
    local _, eClass, eSub = NS.Compat.ItemEquipInfo(link)
    return eClass == ITEMCLASS_WEAPON and eSub == subclassID
  end
  local typed = classID == ITEMCLASS_ARMOR and subclassID and subclassID >= 1 and subclassID <= 4
  if not typed or equipLoc == "INVTYPE_CLOAK" then return true end
  if NS.Compat.ClientKey() == "forever" then
    local _, _, eSub = NS.Compat.ItemEquipInfo(link)
    return eSub == subclassID
  end
  return C.CLASS_ARMOR[classFile] == subclassID
end

-- RLF's rule (Features/ItemLoot/ItemLoot.lua:266-279): a Poor item over a better equipped piece, or a
-- Common item over one above Common, is no upgrade.
local function lowQualityRefuses(quality, equippedQuality)
  quality, equippedQuality = tonumber(quality), tonumber(equippedQuality)
  if not (quality and equippedQuality) then return false end
  return (quality == 0 and equippedQuality > 0) or (quality == 1 and equippedQuality > 1)
end

--- The item levels a new item of `equipLoc` (class, subclass, `ilvl`, `quality`) gains over what is
--- equipped, or nil: no line for gear that is not equippable, an empty slot, a type not worn, an
--- equal or lower level. A two-slot location compares against the lower equipped level.
--- `equippedFn(slot)` answers the link in that slot (Compat.EquippedLink).
-- The lower equipped item level over `slots` and that item's link, or nil when a slot is empty, an
-- equipped level is unknown or an equipped item is not the reference type (fits).
local function lowestEquipped(slots, classID, subclassID, equipLoc, classFile, equippedFn)
  local lowest, lowLink
  for i = 1, #slots do
    local link = equippedFn(slots[i])
    if not link then return nil end
    local e = tonumber(NS.Compat.ItemLevelOf(link))
    if not (e and fits(classID, subclassID, equipLoc, classFile, link)) then return nil end
    if not lowest or e < lowest then lowest, lowLink = e, link end
  end
  return lowest, lowLink
end

function TC.Upgrade(equipLoc, classID, subclassID, ilvl, quality, classFile, equippedFn)
  local slots = equipLoc and equipLoc ~= "" and C.EQUIP_LOC_SLOTS[equipLoc]
  ilvl = tonumber(ilvl)
  if not (slots and ilvl and equippedFn) then return nil end
  local lowest, lowLink = lowestEquipped(slots, classID, subclassID, equipLoc, classFile, equippedFn)
  if not lowest then return nil end
  local _, _, eQuality = NS.Compat.GetItemInfo(lowLink)
  if lowQualityRefuses(quality, eQuality) then return nil end
  local diff = ilvl - lowest
  return diff > 0 and diff or nil
end

local function upgradeOf(p)
  if p.kind ~= K.ITEM then return nil end
  if p.sampleUpgrade then return p.sampleUpgrade end   -- a test-mode sample's own (F13)
  if p.sample then return nil end                      -- and a sample never asks the client
  extras(p)
  local equipLoc, classID, subclassID = NS.Compat.ItemEquipInfo(p.link or p.id)
  return TC.Upgrade(equipLoc, classID, subclassID, p.ilvl, p.quality, NS.Compat.PlayerClassFile(),
    NS.Compat.EquippedLink)
end

-- ── the highlight (§7.4: the first switched-on one that applies) ─────────────────────────────

local function itemHighlight(p, hl, diff)
  local live = not p.sample   -- a sample asks the client nothing (F37)
  if hl.mount and live and NS.Compat.IsMountItem(tonumber(p.id)) then return "mount" end
  if hl.legendary and tonumber(p.quality) == 5 then return "legendary" end
  if hl.upgrade and diff then return "upgrade" end
  -- An uncollected look on the item itself (F42: an appearance never marks its item's toast).
  if hl.appearance and live and NS.Compat.IsUncollectedLook(p.link) then return "appearance" end
  return nil
end

local function highlightOf(p, cfg, diff)
  local hl = type(cfg.hl) == "table" and cfg.hl or {}
  if p.kind == K.ITEM then return itemHighlight(p, hl, diff) end
  if p.kind == K.APPEARANCE and hl.appearance and p.newLook then return "appearance" end
  return nil
end

-- ── the first line, per kind ─────────────────────────────────────────────────────────────────

-- The item's own icon (#57): the payload's (a capture's, a sample's), else the client's fallback chain
-- (Compat.ItemIcon) over the id and the link. A live toast on screen (`key`) whose item the client has
-- not loaded yet asks the feed to wait for its data (Toasts.AwaitItemIcon), which repaints it in place
-- when the data arrives. A sample asks the client nothing (preview-mode: its ids are made up).
local function ownItemIcon(p, id, link, fid, key)
  if p.icon then return p.icon end
  if p.sample then return nil end
  local Compat = NS.Compat
  local icon = Compat.ItemIcon(id, link)
  if icon then return icon end
  local T, itemID = NS.Toasts, Compat.ItemIDOf(id) or Compat.ItemIDOf(link)
  if key ~= nil and itemID and T and T.AwaitItemIcon then T.AwaitItemIcon(fid, key, itemID) end
  return nil
end

-- An item toast: its own icon while Use the item's icon is on (cfg.itemIcon, #57), the question mark
-- only when none resolves; off, the generic bag (C.TOAST_KIND_ICON.ITEM).
local function itemIcon(p, cfg, fid, key)
  if cfg.itemIcon == false then return C.TOAST_KIND_ICON.ITEM end
  return ownItemIcon(p, p.id, p.link, fid, key) or C.TOAST_ICON_UNKNOWN
end

-- An appearance toast: the icon of the item that taught the look while Use the item's icon is on (#57),
-- else nil, so the kind's icon draws (kindIcon: the layout's F46 pick, else C.TOAST_KIND_ICON), as it
-- does while the item's icon has not loaded yet.
local function appearanceIcon(p, cfg, fid, key)
  if cfg.itemIcon == false then return nil end
  return ownItemIcon(p, p.itemID, p.link, fid, key)
end

local function currencyIcon(p)
  return p.icon or NS.Compat.CurrencyIcon(p.id) or C.TOAST_ICON_UNKNOWN
end

local function qtyOf(p) return tonumber(p.qty) or 0 end

-- The title row's prefix: a Standing or Level first in Row 1 left, wrapped in ‹ › (#51 F82: elsewhere
-- the element draws plain).
local function asPrefix(text) return text and ("\226\128\185" .. text .. "\226\128\186") or nil end

-- Per kind: the icon, whether the quality tints it, the title (text and color), the count chip and
-- the dim prefix.
local EMPTY = {}

-- Per kind: the icon and whether the quality tints it (the title row's words are the layout's).
local KINDS = {
  [K.ITEM]       = { icon = itemIcon, tint = true },
  [K.CURRENCY]   = { icon = currencyIcon, tint = true },
  [K.APPEARANCE] = { icon = appearanceIcon, tint = true },
  [K.GOLD]       = {},
  [K.REPUTATION] = {},
  [K.XP]         = {},
  [K.SKILL]      = {},
}

-- ── the element readers (feedback round N3.2, F18; #52 F84) ──────────────────────────────────
--
-- VALUE[id](p, cfg, f) answers an element's VALUE for payload `p` (nil: nothing to say today), the color
-- it draws in (nil: the row's own, or inline codes already in the value), and, third, true when the
-- value is the whole piece (a state word such as Capped, drawn without the template). `f` is the
-- element's layout `fmt[id]` (NOFMT when none): its money and number formats (#52 F85). The piece is the
-- value put into the element's template (#52 F84: the layout's own, else the shipped default,
-- TC.DefaultTemplate), so the default templates draw exactly what the readers drew before. Every element
-- draws in its own slot alone (#45 F54 retired the price's spill into its row's other slot). Each reader
-- keeps today's switch: Item level (cfg.ilvl), Counts (cfg.counts), Source (cfg.source) and the price
-- mode (cfg.price).

local BIND_LABEL = { BOE = "Binds when equipped", BOP = "Soulbound" }

--- A bind state's words; the account ones are the client's (C.ACCOUNT, clients-§5: Forever says
--- Account Bound).
local function bindLabel(state)
  if state == "WARBAND" then return C.ACCOUNT.bound end
  if state == "WARBAND_UE" then return C.ACCOUNT.boundUE end
  local l = state and BIND_LABEL[state]
  return l and L(l) or nil
end

local function farmSession()
  local F = NS.Farm
  return F and F.Active and F:Active() or nil
end

-- The running farm session's tally of this gain's thing, per kind (#51 F82; FarmModel's APPLY tallies).
-- NS.MSG.GAIN reaches the farm and the feeds in no fixed order, so the count-settle repaint
-- (C.TOAST_COUNT_SETTLE) is what shows this gain in it.
local SESSION = {
  [K.GOLD] = function(s) local FM = NS.FarmModel; return FM and FM.Totals(s).money end,
  [K.ITEM] = function(s, p) local it = s.items and s.items[p.id]; return it and it.qty end,
  [K.CURRENCY] = function(s, p) local c = s.currencies and s.currencies[p.id]; return c and c.qty end,
  [K.REPUTATION] = function(s, p)
    local a = s.activity
    local e = a and a.rep and a.rep[p.id]
    return e and e.delta
  end,
  [K.XP] = function(s) return s.activity and s.activity.xp end,
}
-- A count with its sign only when it fell (a reputation lost this session).
local function count(v, f)
  if v < 0 then return "-" .. countAs(-v, f) end
  return countAs(v, f)
end
-- Session total's value per kind; #52 F90's one wording on every type is its template, "Session: {value}".
local SESSION_VALUE = {
  [K.GOLD] = moneyAs,
  [K.ITEM] = count,
  [K.CURRENCY] = count,
  [K.REPUTATION] = count,
  [K.XP] = count,
}

--- The session's number for payload `p` (a sample's `sampleSession[i]`), or nil with no session.
local function sessionValue(p, i)
  if p.sample then return tonumber(p.sampleSession and p.sampleSession[i]) end
  local s, get = farmSession(), SESSION[p.kind]
  if not (s and get) then return nil end
  local v = tonumber(get(s, p))
  if i == 1 or not v then return v end
  local FM = NS.FarmModel
  return FM and FM.PerHour and FM.PerHour(v, FM.Elapsed(s, time())) or nil
end

local VALUE = {}

function VALUE.name(p, cfg)
  local kind = p.kind
  if kind == K.SKILL then return tostring(p.name or ""), kindColor(cfg, K.SKILL) end
  if kind == K.REPUTATION then return tostring(p.name or ""), kindColor(cfg, K.REPUTATION) end
  if kind == K.XP then return L("Experience"), kindColor(cfg, K.XP) end
  local k = KINDS[kind]
  return tostring(p.name or ""), k and k.tint and qualityTint(p.quality) or nil
end

-- The value is the signed amount (the item and currency chip's "x" and the XP's " XP" are their
-- templates').
function VALUE.change(p, cfg, f)
  local kind, q = p.kind, qtyOf(p)
  if kind == K.REPUTATION then
    local up = p.dir ~= "OUT"
    return colored(token(up and "sem.good" or "sem.bad"), (up and "+" or "-") .. countAs(q, f))
  end
  if kind == K.XP then return "+" .. countAs(q, f), kindColor(cfg, K.XP) end
  if kind == K.SKILL then return colored(token("sem.good"), "+" .. countAs(q, f)) end
  if kind == K.GOLD then return moneyAs(q, f) end
  if kind == K.ITEM or kind == K.CURRENCY then return countAs(q, f) end   -- the loot chip (#51 F82)
  return "+" .. countAs(q, f)
end

function VALUE.standing(p) return p.label and tostring(p.label) or nil end
function VALUE.level(p) return p.level and tostring(p.level) or nil end

function VALUE.ilvl(p, cfg)
  if not (cfg.ilvl and p.kind == K.ITEM) then return nil end
  extras(p)
  return p.ilvl and tostring(p.ilvl) or nil
end

function VALUE.bags(p, cfg, f)
  if not cfg.counts then return nil end
  if p.kind == K.ITEM then return itemCounts(p, f) end
  if p.kind == K.GOLD then return goldCounts(p, f) end
  return nil
end

function VALUE.progress(p, _, f)
  local kind = p.kind
  if kind == K.REPUTATION then return repProgress(p, f) end
  if kind == K.XP then return xpProgress(p) end
  if kind == K.CURRENCY then return capLine(p, f) end
  local new, max = tonumber(p.new), tonumber(p.max)
  if kind == K.SKILL and new and max then return countAs(new, f) .. " / " .. countAs(max, f) end
  return nil
end

function VALUE.source(p, cfg)
  if not (cfg.source and p.source and SOURCE_KINDS[p.kind]) then return nil end
  if QUIET_OTHER[p.kind] and p.source == C.SourceType.OTHER then return nil end
  return C.SourceLabel[p.source] or tostring(p.source)
end

function VALUE.price(p, cfg, f)
  local mode = cfg.price
  if p.kind ~= K.ITEM or type(mode) ~= "string" or mode == "none" then return nil end
  local qty = tonumber(p.qty) or 1
  local vendor = mode ~= "ah" and vendorTotal(p, qty) or nil
  local ah = mode ~= "vendor" and ahTotal(p, qty) or nil
  if vendor or ah then p.value = math.max(vendor or 0, ah or 0) end
  return priceText(mode, vendor, ah, f)
end

-- Prices: None hides all three price elements (#51 F82); the other picks reach Price alone. The value is
-- the money; "AH" and "Vendor" before it are the templates'.
function VALUE.ah(p, cfg, f)
  if p.kind ~= K.ITEM or cfg.price == "none" then return nil end
  local v = ahTotal(p, tonumber(p.qty) or 1)
  return v and moneyAs(v, f) or nil
end

function VALUE.vendor(p, cfg, f)
  if p.kind ~= K.ITEM or cfg.price == "none" then return nil end
  local v = vendorTotal(p, tonumber(p.qty) or 1)
  return v and moneyAs(v, f) or nil
end

-- #52 F89: Upgrade full and Upgrade short, both the diff ({diff}). Upgrade full's arrow is Blizzard's
-- bags-greenarrow atlas (the owner's pick; it draws in its own green), its default template's
-- {atlas:bags-greenarrow}, the line height tall. A client that lacks the atlas (Compat.AtlasExists) gets
-- the pre-#52 chevron glyph there instead (#52 R1), so the default never loses its arrow.
TC.UPGRADE_ATLAS = "bags-greenarrow"

function VALUE.upgradeFull(p)
  local diff = p._diff
  if not diff then return nil end
  return tostring(diff), token("sem.good")
end
VALUE.upgradeShort = VALUE.upgradeFull

-- New look when the visual is new to the collection, New source when it is another source of a look
-- already owned (#51 F82; the gain's newLook, Compat.IsNewLook).
function VALUE.look(p)
  if p.kind ~= K.APPEARANCE then return nil end
  return p.newLook and L("New look") or L("New source")
end

local function sum(a, b, c)
  return (tonumber(a) or 0) + (tonumber(b) or 0) + (tonumber(c) or 0)
end

-- Total, per kind: how much you hold now (a sample answers its own, F37). #51 F82: item, money and
-- currency only; reputation, XP and skill offer it as a draws-nothing. #52 F90: its template reads
-- "Total: {value}".
local AMOUNT = {
  [K.CURRENCY] = function(p, f)
    local q = p.sampleHeld
    if not p.sample then q = NS.Compat.CurrencyQuantity(p.id) end
    return q and countAs(q, f) or nil
  end,
  [K.ITEM] = function(p, f)
    local n = sum(heldItem(p))
    return n > 0 and countAs(n, f) or nil
  end,
  [K.GOLD] = function(p, f)
    local n = sum(heldGold(p))
    return n > 0 and moneyAs(n, f) or nil
  end,
}

function VALUE.amount(p, _, f)
  local fn = AMOUNT[p.kind]
  return fn and fn(p, f) or nil
end

-- The item an item or an appearance toast is about, for the instant reads (GetItemInfoInstant).
local function gearRef(p)
  if p.kind == K.ITEM then return p.link or p.id end
  if p.kind == K.APPEARANCE then return p.itemID or p.link end
  return nil
end

local GEAR = { [K.ITEM] = true, [K.APPEARANCE] = true }

function VALUE.itemType(p)
  if not GEAR[p.kind] then return nil end
  if p.sample then return p.sampleType end
  local ref = gearRef(p)
  return ref and NS.Compat.ItemTypeName(ref) or nil
end

-- Where the gear goes (#51 F82): the client's INVTYPE_* words; nothing for an item you cannot wear.
function VALUE.slot(p)
  if not GEAR[p.kind] then return nil end
  if p.sample then return p.sampleSlot end
  local ref = gearRef(p)
  local loc = ref and NS.Compat.ItemEquipInfo(ref)
  return loc and NS.Compat.EquipSlotName(loc) or nil
end

-- How the item binds: the recorded row's state when the gain was recorded, else the client's (a
-- tooltip scan), kept on the payload once settled (#51 F82). An unsettled answer (a "BOE" from the
-- bind type before the tooltip reads) is shown but not kept: the next paint scans again, as
-- Compat.ItemBindState's contract asks.
function VALUE.bind(p)
  if p.kind ~= K.ITEM then return nil end
  if not p.bindRead then
    local state, settled = p.sampleBind, true
    if not p.sample then
      state = type(p.record) == "table" and p.record.bound or nil
      if not state then state, settled = NS.Compat.ItemBindState(p.id, p.link) end
    end
    p.bindState, p.bindRead = state, settled or nil
  end
  return bindLabel(p.bindState)
end

-- The value is "300 / 500"; " this week" is the template's.
function VALUE.weeklyCap(p, _, f)
  if p.kind ~= K.CURRENCY then return nil end
  local earned, max
  if p.sampleWeekly then earned, max = p.sampleWeekly[1], p.sampleWeekly[2]
  elseif not p.sample then earned, max = NS.Compat.CurrencyWeekly(p.id) end
  if not max then return nil end
  return countAs(earned or 0, f) .. " / " .. countAs(max, f)
end

-- What this gain's thing totals in the running farm session (#51 F82), nothing with no session.
function VALUE.sessionTotal(p, _, f)
  local fn = SESSION_VALUE[p.kind]
  local v = fn and sessionValue(p, 1)
  return v and fn(v, f) or nil
end

-- The rate per kind; #52 F90's "Per hr: {value}" is its template. Money's default is the farm windows'
-- rate form (FarmModel.RateCoins).
local RATE_VALUE = {
  [K.GOLD] = function(rate, f)
    if f.money ~= nil and f.money ~= "coins" then return moneyAs(floor(rate + 0.5), f) end
    local FM = NS.FarmModel
    return FM and FM.RateCoins and FM.RateCoins(rate) or nil
  end,
  [K.XP] = function(rate, f) return countAs(floor(rate + 0.5), f) end,
}

-- Money or experience per hour of the running farm session; nil under the minimum rate time.
function VALUE.perHour(p, _, f)
  local fn = RATE_VALUE[p.kind]
  local rate = fn and sessionValue(p, 2)
  return rate and fn(rate, f) or nil
end

-- To go (#51 F82), per kind: what is left before the cap, the next standing or the next level (the
-- template's " to cap", " to next", " to level"). A currency or a skill at its cap says Capped (owner,
-- 2026-12-06), the whole piece, the currency's in the cap's color.
local REMAINING = {
  [K.CURRENCY] = function(p, f)
    local have, max = capNumbers(p)
    if not have then return nil end
    if have >= max then return L("Capped"), capColor(have, max), true end
    return countAs(max - have, f), capColor(have, max)
  end,
  [K.REPUTATION] = function(p, f)
    local v, m = repBar(p)
    if not (v and m > v) then return nil end
    return countAs(m - v, f)
  end,
  [K.XP] = function(p, f)
    local cur, max = tonumber(p.cur), tonumber(p.max)
    if p.levelUp or not (cur and max and max > cur) then return nil end
    return countAs(max - cur, f)
  end,
  [K.SKILL] = function(p, f)
    local new, max = tonumber(p.new), tonumber(p.max)
    if not (new and max and max > 0) then return nil end
    if new >= max then return L("Capped"), nil, true end
    return countAs(max - new, f)
  end,
}

function VALUE.remaining(p, _, f)
  local fn = REMAINING[p.kind]
  if not fn then return nil end
  return fn(p, f)
end

-- Warband (#51 F82, Retail only): a reputation the whole warband shares.
function VALUE.warband(p)
  if p.kind ~= K.REPUTATION or not p.accountWide or not C.FEATURE.warbandBank then return nil end
  return L(C.ACCOUNT.holder)
end

function VALUE.rested(p, _, f)
  if p.kind ~= K.XP then return nil end
  local v = p.sampleRested
  if not p.sample then v = NS.Compat.RestedXP() end
  return v and countAs(v, f) or nil
end

-- #52 F91: the experience into this level and the level's whole size (" XP" is the template's).
function VALUE.xpCur(p, _, f)
  local cur = p.kind == K.XP and tonumber(p.cur)
  return cur and countAs(cur, f) or nil
end

function VALUE.xpMax(p, _, f)
  local max = p.kind == K.XP and tonumber(p.max)
  return (max and max > 0) and countAs(max, f) or nil
end

--- `hours` as "~1h 12m" (whole minutes, at least one; no hours under one).
local function aboutTime(hours)
  local m = math.max(1, floor(hours * 60 + 0.5))
  if m < 60 then return L("~%dm"):format(m) end
  return L("~%dh %dm"):format(floor(m / 60), m % 60)
end
TC.AboutTime = aboutTime   -- tests

-- Time to level (#52 F91): the experience still needed over the running farm session's experience per
-- hour; nothing with no session, under the per-hour minimum time, on a level-up (a ding to the level
-- cap is one; past it no gain sends) or with no rate yet.
function VALUE.timeToLevel(p)
  if p.kind ~= K.XP or p.levelUp then return nil end
  local cur, max = tonumber(p.cur), tonumber(p.max)
  if not (cur and max and max > cur) then return nil end
  local rate = sessionValue(p, 2)
  if not (rate and rate > 0) then return nil end
  return aboutTime((max - cur) / rate)
end

-- #52 F92: the rank a WoW Forever skill's trainable cap names, and nothing for another cap.
local PROFICIENCY = { [75] = "Apprentice", [150] = "Journeyman", [225] = "Expert", [300] = "Artisan" }
TC.PROFICIENCY = PROFICIENCY   -- tests

function VALUE.proficiency(p)
  if p.kind ~= K.SKILL or not C.FEATURE.toastProficiency then return nil end
  local cap = tonumber(p.sample and p.sampleRankCap or p.max)
  local rank = cap and PROFICIENCY[cap]
  return rank and L(rank) or nil
end

-- The skill line's expansion (#52 F92, Retail): the client's profession info for the line, else the
-- tier name's prefix (#52 E1b), read once per payload (a sample answers its own, F37); nothing when it
-- cannot be read.
function VALUE.expansion(p)
  if p.kind ~= K.SKILL or not C.FEATURE.toastExpansion then return nil end
  if p.sample then return p.sampleExpansion end
  if p.expansion == nil then p.expansion = NS.Compat.SkillExpansion(p.id, p.tier, p.name) or false end
  return p.expansion or nil
end

-- ── the default templates (#52 F84) ──────────────────────────────────────────────────────────
--
-- Each element's shipped wording, in template form. The words stay localized strings (L["Total: %s"]),
-- so translators never see tags; ToastTemplate.FromFormat turns the format spec into the value token.
-- An element missing here is its bare token. Read at call time (NS.L), compiled once per kind.

local function fromL(key, tokenName, spec) return NS.ToastTemplate.FromFormat(L(key), tokenName, spec) end
local TO_GO = { [K.CURRENCY] = "%s to cap", [K.SKILL] = "%s to cap", [K.REPUTATION] = "%s to next",
                [K.XP] = "%s to level" }
local function xpWords() return fromL("%s XP") end

local DEFAULT_TPL = {
  change = function(kind)
    if kind == K.ITEM or kind == K.CURRENCY then return "x{value}" end
    if kind == K.XP then return xpWords() end
    return nil
  end,
  amount = function() return fromL("Total: %s") end,
  progress = function(kind) return kind == K.XP and fromL("%.1f%% of level", nil, "%%%.1f") or nil end,
  ah = function() return L("AH") .. " {value}" end,
  vendor = function() return L("Vendor") .. " {value}" end,
  upgradeFull = function()
    local arrow = NS.Compat.AtlasExists(TC.UPGRADE_ATLAS) and ("{atlas:" .. TC.UPGRADE_ATLAS .. "}") or "{icon:chevron-up}"
    return arrow .. " " .. fromL("+%s over equipped", "diff")
  end,
  upgradeShort = function() return "+{diff}" end,
  weeklyCap = function() return fromL("%s / %s this week", nil, "%%s / %%s") end,
  sessionTotal = function() return fromL("Session: %s") end,
  perHour = function() return fromL("Per hr: %s") end,
  remaining = function(kind) return TO_GO[kind] and fromL(TO_GO[kind]) or nil end,
  rested = function() return fromL("Rested %s") end,
  xpCur = xpWords,
  xpMax = xpWords,
  timeToLevel = function() return fromL("%s to level") end,
}

--- Element `id`'s shipped template on toast type `kind`, in template form (the editor's Reset; #52 F84).
function TC.DefaultTemplate(kind, id)
  local fn = DEFAULT_TPL[id]
  return fn and fn(kind) or ("{" .. NS.ToastLayout.ValueToken(id) .. "}")
end

local defaultCache = {}   -- kind -> { [id] = compiled default }, built once (the locale never changes)

--- Element `id`'s compiled default on kind `kind`; the bare token when a translation does not compile.
local function defaultCompiled(kind, id)
  local byKind = defaultCache[kind]
  if not byKind then byKind = {}; defaultCache[kind] = byKind end
  local c = byKind[id]
  if not c then
    local TT, tokenName = NS.ToastTemplate, NS.ToastLayout.ValueToken(id)
    c = TT.Compile(TC.DefaultTemplate(kind, id), tokenName) or TT.Compile("{" .. tokenName .. "}", tokenName)
    byKind[id] = c
  end
  return c
end

--- Element `id`'s piece for payload `p`: its value put into its template (`own`, the slot's compiled
--- wording, #52 F86; else `tpls[id]`, the layout's compiled type template; else the default), and its
--- color; nil when the value is (F84: the words hide with it).
local function piece(id, p, cfg, fmt, tpls, own)
  local f = fmt and fmt[id] or NOFMT
  local value, color, whole = VALUE[id](p, cfg, f)
  if value == nil or value == "" then return nil, color end
  if whole then return value, color end
  return NS.ToastTemplate.Fill(own or tpls[id] or defaultCompiled(p.kind, id), value), color
end

local NOTPLS = {}

-- READ[id](p, cfg, f): the piece an element draws with its default template (the readers' contract
-- before #52, which the tests read); `f` its formats.
local READ = {}
for id in pairs(VALUE) do
  READ[id] = function(p, cfg, f)
    local fmt = f and { [id] = f } or nil
    return piece(id, p, cfg, fmt, NOTPLS)
  end
end

-- READ for the tests and the Layout tab's natural color (settings/PanelToastLayout.lua), VALUE for the
-- element editor's preview (settings/PanelToastElement.lua).
TC.READ, TC.VALUE = READ, VALUE

-- ── the slots (F16, F17, F27) ────────────────────────────────────────────────────────────────

local TEXTS = {}
local slotColors, elemColors = {}, {}

--- Element `id`'s color in slot `name`: the slot's override for it (F20, refilled into a reused
--- table), else what its reader answered.
local function elementColor(name, s, id, color)
  local o = s.colors and s.colors[id]
  if type(o) ~= "table" then return color end
  local key = name .. "." .. id
  elemColors[key] = elemColors[key] or {}
  return fill(elemColors[key], o.r, o.g, o.b, o.a)
end

--- The slot's one color: the player's class color with the swatch's alpha in the class mode (options-ui-
--- §17; an unresolved class falls through to the swatch), else the swatch; nil with neither.
local function slotColor(name, s)
  local c = s.color
  if s.colorMode == "class" then
    local r, g, b = NS.Compat.ClassColor(NS.Compat.PlayerClassFile())
    if r then
      slotColors[name] = slotColors[name] or {}
      return fill(slotColors[name], r, g, b, type(c) == "table" and c.a or 1)
    end
  end
  if not c then return nil end
  slotColors[name] = slotColors[name] or {}
  return fill(slotColors[name], c.r, c.g, c.b, c.a)
end

--- `t` with its color codes taken out. An escaped pipe (`||`, how a template writes a typed `|`) is
--- shielded first, so a typed `||r` or `||cff...` never becomes a live escape (#52 F84, R1).
local function stripColors(t)
  t = t:gsub("||", "\001"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  return (t:gsub("\001", "||"))
end

--- One piece's text in the element color mode, and the slot's color and plain-before flag after it.
--- The first colored piece is the slot's color only while every piece before it carries its own inline
--- codes (today's reputation title); after a plain piece it is drawn inline instead, so it never tints
--- the plain text before it.
local function tinted(text, color, base, plainBefore)
  if color then
    if base or plainBefore then return colored(color, text), base, plainBefore end
    return text, color, plainBefore
  end
  return text, base, plainBefore or not text:find("^|c")
end

--- Join TEXTS[1..n] of slot `s` (named `name`): the text, the slot's color, the pieces and the separator.
local function joinSlot(name, s, n, own, base)
  for i = n + 1, #TEXTS do TEXTS[i] = nil end
  if n == 0 then return nil end
  local sep = NS.ToastLayout.SepText(s)
  if not own then for i = 1, n do TEXTS[i] = stripColors(TEXTS[i]) end end
  local text = table.concat(TEXTS, sep, 1, n)
  -- Two or more pieces go to the row as well, which drops them from the end to fit (F17). A fresh
  -- table: the row may lay itself out again later, from the spec it kept, without a new content call.
  local parts
  if n > 1 then
    parts = {}
    for i = 1, n do parts[i] = TEXTS[i] end
  end
  if not own then base = slotColor(name, s) end
  return text, base, parts, sep
end

--- Slot element `id`'s piece and color, and whether it is one the slot draws: a Text element's own text
--- (#52 F87; `stpl` is the slot's compiled wording), else the element's piece in the slot's wording.
local function slotPiece(id, p, cfg, fmt, tpls, stpl)
  local own = stpl and stpl[id]
  if NS.ToastLayout.IsText(id) then return own and NS.ToastTemplate.Text(own) or nil, nil, true end
  if not VALUE[id] then return nil, nil, false end
  local text, color = piece(id, p, cfg, fmt, tpls, own)
  return text, color, true
end

--- Slot `name` of layout `slot` for payload `p`: its joined text, its color, the title row's prefix
--- (a standing or level leading the title slot). `fmt` is the layout's formats and templates, `tpls`
--- its compiled templates (#52 F84), `stpl` the slot's compiled wording (#52 F86).
local function renderSlot(name, s, p, cfg, fmt, tpls, stpl)
  local n, base, prefix = 0, nil, nil
  local plainBefore = false   -- a piece with no color of its own came first: it keeps the row's color
  local own = s.colorMode ~= "slot" and s.colorMode ~= "class"
  for i, id in ipairs(s.elements) do
    local text, color, drawn = slotPiece(id, p, cfg, fmt, tpls, stpl)
    if drawn then
      if name == "tl" and i == 1 and (id == "standing" or id == "level") then
        prefix = text
      elseif text ~= nil and text ~= "" then
        n = n + 1
        if own then text, base, plainBefore = tinted(text, elementColor(name, s, id, color), base, plainBefore) end
        TEXTS[n] = text
      end
    end
  end
  local text, color, parts, sep = joinSlot(name, s, n, own, base)
  return text, color, prefix, parts, sep
end

--- Slot `s`'s own text style for the row (F17), or nil when it sets nothing (the row's look).
local function styleOf(s)
  if s.size == nil and s.font == nil and s.outline == nil and s.shadow == nil then return nil end
  return { size = s.size, font = s.font, outline = s.outline, shadow = s.shadow }
end

-- The Feed's lines under the title: Row 2 (`r1*`) is its line 1, Row 3 (`r2*`) its line 2 (#51 F81).
local ROW_LINE = { r1l = 1, r1r = 1, r2l = 2, r2r = 2 }

--- Draw slot `name`'s text, its style and its pieces into the Feed's row spec.
local function place(spec, name, text, color, prefix, parts, sep, style)
  if name == "icon" then spec.badge, spec.badgeStyle = text, style
  elseif name == "tl" then
    spec.title, spec.titleColor, spec.prefix = text or "", color, asPrefix(prefix)
    spec.titleStyle, spec.prefixStyle, spec.titleParts, spec.titleSep = style, style, parts, sep
  elseif name == "tr" then spec.count, spec.countStyle, spec.countParts, spec.countSep = text, style, parts, sep
  else
    local l = spec.lines[ROW_LINE[name]]
    if name:sub(-1) == "l" then
      l.left, l.leftColor, l.leftStyle, l.leftParts, l.leftSep = text, color, style, parts, sep
    else
      l.right, l.rightColor, l.rightStyle, l.rightParts, l.rightSep = text, color, style, parts, sep
    end
  end
end

--- The kind's fixed icon: the layout's pick (F46, TL.ICON_KINDS only, so an item or a currency never
--- takes one) while the client can still draw it, else C.TOAST_KIND_ICON (Review Focus 5: a removed
--- file id falls back, never a blank square).
local function kindIcon(p, layout)
  local pick = layout and layout.icon
  if pick ~= nil and NS.ToastLayout.ICON_KINDS[p.kind] and NS.Compat.IconResolves(pick) then return pick end
  return C.TOAST_KIND_ICON[p.kind]
end

--- The icon's own edge color over the style's (F47): the quality color while Use the quality color is
--- on and the kind is tinted, else the skin's icon border color while the edge is the style's and its
--- color the skin's (cfg.iconEdgeSkin), read per paint so a skin switch's repaint takes the new one.
local function iconEdge(cfg, tint)
  if cfg.iconByQuality and tint then return tint end
  if cfg.iconEdgeSkin then return token("icon.border") end
  return nil
end

local function firstLine(spec, p, k, cfg, layout, fid, key)
  spec.tint = k.tint and qualityTint(p.quality) or nil
  spec.iconBorderColor = iconEdge(cfg, spec.tint)
  if cfg.iconShow == false then
    spec.icon = nil   -- Show icon off (F47): the Feed draws none, and the text takes its width
  else
    spec.icon = k.icon and k.icon(p, cfg, fid, key) or kindIcon(p, layout) or C.TOAST_ICON_UNKNOWN
  end
  spec.title = ""
end

-- The upgrade and the highlight, before the slots: the highlight is the feed's, whatever the layout
-- shows, and the upgrade element reads the diff kept on the payload.
-- #51 F82: the diff is computed while the Upgrade highlight is on or the layout places Upgrade (#52 F89:
-- Upgrade full or Upgrade short).
local function placesUpgrade(layout)
  local TL = NS.ToastLayout
  return layout ~= nil and (TL.SlotOf(layout, "upgradeFull") ~= nil or TL.SlotOf(layout, "upgradeShort") ~= nil)
end

local function upgradeAndHighlight(spec, p, cfg, layout)
  local hl = type(cfg.hl) == "table" and cfg.hl or {}
  local want = hl.upgrade or placesUpgrade(layout)
  local diff = want and upgradeOf(p) or nil
  p._diff = diff
  p.highlight = highlightOf(p, cfg, diff)
  spec.highlight = p.highlight ~= nil or nil
end

local function debugFail(p, what, err)
  if NS.State and NS.State.debug and NS.Debug then
    NS.Debug("Feed", "content %s part=%s failed: %s", tostring(p.kind), what, tostring(err))
  end
end

-- ── the hover tooltip (D36) ──────────────────────────────────────────────────────────────────

-- The reputation body: the standing's label and the progress inside it, whichever are known.
local function repBody(p)
  local label = p.label and tostring(p.label) or nil
  local prog = repProgress(p)
  if label and prog then return label .. "  " .. prog end
  return label or prog
end

local HOVER = {
  [K.ITEM]       = function(p) if p.link then return "item", p.link end end,
  [K.APPEARANCE] = function(p) if p.link then return "item", p.link end end,
  [K.CURRENCY]   = function(p)
    -- A sample's id is made up (test-sim TS-2): its own name and held over cap, never the client's
    -- (preview-mode, "MUST NOT hand an invented game-content id to the client", v2.129.0).
    if p.sample then
      local have, max = capNumbers(p)
      return "text", tostring(p.name or ""), have and (countAs(have, NOFMT) .. " / " .. countAs(max, NOFMT)) or nil
    end
    if p.id ~= nil then return "currency", p.id end
    if p.link then return "item", p.link end
  end,
  [K.REPUTATION] = function(p)
    if p.name == nil or p.name == "" then return nil end
    return "text", tostring(p.name), repBody(p)
  end,
}

--- What hovering a toast of payload `p` shows (D36), pure: "item" and a link (an item, an
--- appearance's source item when known), "currency" and its id (a currency link without an id goes
--- as "item"; a sample currency answers "text" from its own values), "text", a title and a body (a
--- reputation: the faction, its standing and progress), or
--- nil (gold, XP, a skill-up, a payload with nothing to show).
function TC.HoverTip(p)
  local pick = type(p) == "table" and HOVER[p.kind]
  if not pick then return nil end
  return pick(p)
end

--- Feed `fid`'s compiled type templates and slot wording for `kind` (the model's cache), or none.
local function compiledOf(M, fid, kind)
  if not M then return NOTPLS, NOTPLS end
  return M.TemplatesOf(fid, kind), M.SlotTemplatesOf(fid, kind)
end

--- Fill the Feed's row `spec` for `payload` on feed `fid`. False skips a payload of no known kind.
--- Each slot of the payload's layout on feed `fid` (ToastModel.LayoutOf) is read under pcall: a client
--- read that raises leaves that slot empty and the rest of the row draws. `key`, the Feed's key for the
--- row (nil for the Layout tab's preview), lets an item icon not loaded yet wait for its data (#57).
function TC.Content(fid, spec, payload, key)
  local p = payload
  local k = type(p) == "table" and KINDS[p.kind]
  if not k then return false end
  local M = NS.ToastModel
  local cfg = M and M.Config(fid) or EMPTY
  local layout = M and M.LayoutOf and M.LayoutOf(fid, p.kind) or NS.ToastLayout.Default(p.kind)
  -- The layout's templates and its slots' wording, compiled when its cache was built (#52 F84, F86): a
  -- paint parses none.
  local tpls, stpls = compiledOf(M, fid, p.kind)
  firstLine(spec, p, k, cfg, layout, fid, key)
  local ok, err = pcall(upgradeAndHighlight, spec, p, cfg, layout)
  if not ok then debugFail(p, "upgrade", err) end
  for _, name in ipairs(NS.ToastLayout.SLOTS) do
    local slot = layout.slots[name]
    local done, text, color, prefix, parts, sep = pcall(renderSlot, name, slot, p, cfg, layout.fmt, tpls,
      stpls[name])
    if done then
      place(spec, name, text, color, prefix, parts, sep, text and styleOf(slot) or nil)
    else
      debugFail(p, name, text)
    end
  end
end

-- ── the mode tag (preview-mode, the toast and call-out bullet, v2.129.0; LibKa0s#135 RV130-SF-1) ──

--- The mode's tag toast payload `p` carries in its own text, and its color token: TEST on a sample (test
--- mode's and the unlock preview's sticky samples, the Test act's copies), SIM on a gain pushed while a
--- simulation ran (`simTag`, stamped at the push, modules/ToastFeed.lua), nil on a real toast, even one
--- shown while test mode is on. A toast carries no strip: the tag is the marker.
function TC.ModeTag(p)
  if type(p) ~= "table" then return nil end
  if p.sample then return NS.L["TEST"], "sem.warn" end
  if p.simTag then return NS.L["SIM"], "sem.info" end
  return nil
end

--- Lead row `spec`'s title line with `p`'s mode tag in its color and " · " (TC.ModeTag), the title's
--- first piece with it, so a title cut to fit (F17) keeps the tag. A real toast is left as it is.
function TC.ApplyModeTag(spec, p)
  local tag, tok = TC.ModeTag(p)
  if not tag then return end
  local t = colored(token(tok), tag)
  if spec.title == nil or spec.title == "" then spec.title = t; return end
  spec.title = t .. " \194\183 " .. spec.title
  local parts = spec.titleParts
  if parts and parts[1] then parts[1] = t .. " \194\183 " .. parts[1] end
end

-- ── the Layout editor's preview (F20, round 2's F34) ─────────────────────────────────────────

local preview, previewLines = {}, { {}, {}, {} }
local SLOT_FIELD = { icon = "badge", tr = "count" }
local LINE_FIELD = { r1l = { 1, "left" }, r1r = { 1, "right" }, r2l = { 2, "left" }, r2r = { 2, "right" } }
local previewPayload = {}

--- The row spec TC.Content fills for `payload` on feed `fid`, read from a copy of the payload (TC.Content
--- caches reads and the upgrade diff on its payload, and a sample is shared): the one spec the Layout tab
--- paints through the Feed's own row (Feed.PreviewRow), so the preview is the toast, never a second
--- composition. The same reused table every call, its three `lines` with it; nil for a payload of no
--- known kind.
function TC.PreviewSpec(fid, payload)
  wipe(previewPayload)
  for k, v in pairs(payload or {}) do previewPayload[k] = v end
  wipe(preview)
  for i = 1, 3 do wipe(previewLines[i]) end
  preview.lines = previewLines
  if TC.Content(fid, preview, previewPayload) == false then return nil end
  return preview
end

--- What each slot draws for `payload` on feed `fid`, read off TC.PreviewSpec's row spec: { [slot] =
--- text }, the title slot's prefix before its text. A fresh table; nil for a payload of no known kind.
function TC.SlotTexts(fid, payload)
  local spec = TC.PreviewSpec(fid, payload)
  if not spec then return nil end
  local out = {}
  for slot, field in pairs(SLOT_FIELD) do out[slot] = spec[field] end
  for slot, at in pairs(LINE_FIELD) do out[slot] = spec.lines[at[1]][at[2]] end
  local title = spec.title ~= "" and spec.title or nil
  if spec.prefix and title then out.tl = spec.prefix .. " " .. title
  else out.tl = spec.prefix or title end
  return out
end
