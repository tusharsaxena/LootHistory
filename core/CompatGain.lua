local _, NS = ...
-- core/CompatGain.lua — the gain feed's client reads (#38, toast spec
-- docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md §3): experience, profession skills,
-- currency caps, the equip and item-level reads the toast rows use, the mount and look checks, the
-- modified-click and currency-link reads, the icon reads, the sound player and the Blizzard alert
-- suppression. Its own file so core/Compat.lua and its split siblings stay under their layout-§1
-- re-check; the rules are core/Compat.lua's: globals read bare at call time, never captured at load;
-- a secret is never compared, concatenated or indexed; a missing API answers its documented absent
-- value, never a raise.
--
-- LOAD-BEARING POSITION: in the compat family (below core/CompatClient.lua, whose IsSecret every
-- member here asks at call time) and above core/SimSeam.lua (core/CompatFarm.lua between), which wraps every NS.Compat
-- member at file load, classes ModifiedLinkClick, PlayMediaSound, SuppressAlertEvents,
-- RestoreAlertEvents and AlertEventsRegistered PURE and GUARDS ListSkillLines; below the seam these members would escape it.

NS.Compat = NS.Compat or {}
local Compat = NS.Compat

-- A plain (non-secret) number, or nil.
local function plainNumber(v)
  if Compat.IsSecret(v) or type(v) ~= "number" then return nil end
  return v
end
-- A plain (non-secret), non-empty string, or nil.
local function plainText(v)
  if Compat.IsSecret(v) or type(v) ~= "string" or v == "" then return nil end
  return v
end

-- ── Experience ───────────────────────────────────────────────────────────────────────────────

--- cur, max, level of the player's experience; nil when any read is absent, secret or not a number
--- (Forever's UnitStat family can answer secrets, docs/forever-quirks.md §3). `capped` is true when
--- IsXPUserDisabled() answers true or the level is at GetMaxPlayerLevel().
function Compat.PlayerXP()
  if not (type(UnitXP) == "function" and type(UnitXPMax) == "function" and type(UnitLevel) == "function") then
    return nil
  end
  local cur, max, level = plainNumber(UnitXP("player")), plainNumber(UnitXPMax("player")), plainNumber(UnitLevel("player"))
  if not (cur and max and level) then return nil end
  local capped = type(IsXPUserDisabled) == "function" and IsXPUserDisabled() == true
  if not capped and type(GetMaxPlayerLevel) == "function" then
    local top = plainNumber(GetMaxPlayerLevel())
    capped = top ~= nil and level >= top
  end
  return cur, max, level, capped
end

-- ── Profession skills ────────────────────────────────────────────────────────────────────────

-- Write one profession's entry into `out`, making the entry only the first time it is seen.
-- `tier` is Retail's current tier name (GetProfessionInfo's eleventh return, "Khaz Algar Mining").
local function putSkill(out, line, name, rank, max, tier)
  local e = out[line]
  if not e then e = {}; out[line] = e end
  e.name, e.rank, e.max, e.tier = name, rank, max, tier
end

--- Retail: the professions GetProfessions() names, each read with GetProfessionInfo(i), whose
--- seventh return is the (base) skill line and eleventh the current tier's name. No UI state is
--- touched. Fills and answers `out` = { [skillLine] = { name, rank, max, tier } }; nil when the reads
--- are absent.
function Compat.ProfessionSkills(out)
  if not (type(GetProfessions) == "function" and type(GetProfessionInfo) == "function") then return nil end
  local list = { GetProfessions() }
  for i = 1, 6 do
    local index = plainNumber(list[i])
    if index then
      local name, _, rank, max, _, _, line, _, _, _, tier = GetProfessionInfo(index)
      name, rank, max, line = plainText(name), plainNumber(rank), plainNumber(max), plainNumber(line)
      if name and rank and line then putSkill(out, line, name, rank, max, plainText(tier)) end
    end
  end
  return out
end

-- The expansion a tier name carries before its profession's name ("Khaz Algar Mining" less
-- " Mining"); nil when the tier is the bare name or does not end with it (a locale that words it
-- the other way round).
local function tierPrefix(tier, name)
  if not (tier and name) then return nil end
  local cut = #tier - #name
  if cut < 2 or tier:sub(cut + 1) ~= name or tier:sub(cut, cut) ~= " " then return nil end
  local prefix = tier:sub(1, cut - 1):match("^%s*(.-)%s*$")
  return prefix ~= "" and prefix or nil
end

--- Retail: the expansion a profession skill line belongs to (#52 F92's Expansion element), e.g.
--- "Khaz Algar". First the `expansionName` of C_TradeSkillUI.GetProfessionInfoBySkillLineID(line);
--- the line a skill-up carries is the base profession line, which may name no expansion (#52 E1b,
--- unverified in game), so then the tier name before the profession's (`tier`, `name`, from
--- ProfessionSkills). Reads no UI state. nil when neither answers (the name empty or secret).
function Compat.SkillExpansion(line, tier, name)
  local TS = C_TradeSkillUI
  line = plainNumber(line)
  if line and TS and type(TS.GetProfessionInfoBySkillLineID) == "function" then
    local info = TS.GetProfessionInfoBySkillLineID(line)
    local got = type(info) == "table" and plainText(info.expansionName) or nil
    if got then return got end
  end
  return tierPrefix(plainText(tier), plainText(name))
end

-- The profession line a Forever skill-list row counts under: its parent (the vanilla line) when that
-- is a profession, else its own id when that is, else nil (a weapon skill, a language).
local function professionKey(info, lines)
  local parent = plainNumber(info.parentSkillLineID)
  if parent and lines[parent] then return parent end
  local id = plainNumber(info.skillID)
  if id and lines[id] then return id end
  return nil
end

-- One Forever skill-list row, kept when its own or its parent's id is a profession line; a pair
-- keeps the larger rank (T14).
local function keepSkillRow(out, info, lines)
  if type(info) ~= "table" or info.isHeader then return end
  local key, rank = professionKey(info, lines), plainNumber(info.rank)
  if not (key and rank) then return end
  local e = out[key]
  if e and e.seen and (e.rank or 0) >= rank then return end
  putSkill(out, key, plainText(info.name) or plainText(info.skillName), rank, plainNumber(info.maxRank))
  out[key].seen = true
end

--- Forever: walks C_SkillInfo.GetNumSkillLines / GetSkillLineInfo(i), expanding each collapsed header
--- with ExpandSkillHeader and collapsing it again afterwards, last to first (as ListCurrencies does).
--- Keeps only the rows whose skillID or parentSkillLineID is in C.PROFESSION_SKILL_LINES, keyed on the
--- vanilla line. GUARDED by core/SimSeam.lua: the header walk is UI state. Answers `out`, or nil when
--- the API is absent.
-- ListSkillLines' header walk, in two halves (LH-87 hoisted them out of the one function). Expand
-- every collapsed header first to last, re-reading the count as each one opens, and answer the
-- indices opened; then collapse those, last to first, so each index still names its header.
local function expandAllSkillHeaders(SI)
  local expanded, i = {}, 1
  if not SI.ExpandSkillHeader then return expanded end
  while i <= (plainNumber(SI.GetNumSkillLines()) or 0) do
    local info = SI.GetSkillLineInfo(i)
    if type(info) == "table" and info.isHeader and info.isCollapsed then
      SI.ExpandSkillHeader(i); expanded[#expanded + 1] = i
    end
    i = i + 1
  end
  return expanded
end
local function collapseSkillHeaders(SI, expanded)
  if not SI.CollapseSkillHeader then return end
  for k = #expanded, 1, -1 do SI.CollapseSkillHeader(expanded[k]) end
end

function Compat.ListSkillLines(out)
  local SI = C_SkillInfo
  if not (SI and SI.GetNumSkillLines and SI.GetSkillLineInfo) then return nil end
  local lines = NS.Constants.PROFESSION_SKILL_LINES
  for _, e in pairs(out) do e.seen = nil end
  local expanded = expandAllSkillHeaders(SI)
  for j = 1, plainNumber(SI.GetNumSkillLines()) or 0 do keepSkillRow(out, SI.GetSkillLineInfo(j), lines) end
  collapseSkillHeaders(SI, expanded)
  for _, e in pairs(out) do e.seen = nil end
  return out
end

-- ── Currency, items, mounts, looks ───────────────────────────────────────────────────────────

local function currencyInfo(id)
  local CI = C_CurrencyInfo
  local info = id and CI and CI.GetCurrencyInfo and CI.GetCurrencyInfo(id)
  return type(info) == "table" and info or nil
end

--- quantity, max, earnedTotal, usesEarned for a currency: max is maxQuantity (0 answers nil),
--- usesEarned is useTotalEarnedForMaxQty, earnedTotal is totalEarned. All nil when unreadable.
function Compat.CurrencyCap(id)
  local info = currencyInfo(id)
  if not info then return nil end
  local max = plainNumber(info.maxQuantity)
  if max == 0 then max = nil end
  return plainNumber(info.quantity), max, plainNumber(info.totalEarned), info.useTotalEarnedForMaxQty == true
end

--- A currency's week (feedback round F18): quantityEarnedThisWeek and maxWeeklyQuantity, the max nil
--- when the currency has no weekly cap (0). Both nil when unreadable.
function Compat.CurrencyWeekly(id)
  local info = currencyInfo(id)
  if not info then return nil end
  local max = plainNumber(info.maxWeeklyQuantity)
  if max == 0 then max = nil end
  return plainNumber(info.quantityEarnedThisWeek), max
end

--- The player's rested experience (GetXPExhaustion), a plain number, or nil with none or unreadable.
function Compat.RestedXP()
  if type(GetXPExhaustion) ~= "function" then return nil end
  local v = plainNumber(GetXPExhaustion())
  return (v and v > 0) and v or nil
end

--- An item's subtype name, else its type name (C_Item.GetItemInfoInstant's 3rd and 2nd: no item cache
--- needed), or nil.
function Compat.ItemTypeName(linkOrID)
  if not (linkOrID and C_Item and C_Item.GetItemInfoInstant) then return nil end
  local _, itemType, subType = C_Item.GetItemInfoInstant(linkOrID)
  subType, itemType = plainText(subType), plainText(itemType)
  if subType and subType ~= "" then return subType end
  return itemType ~= "" and itemType or nil
end

--- C_CurrencyInfo.GetCurrencyInfo(id).iconFileID, a plain number, else nil.
function Compat.CurrencyIcon(id)
  local info = currencyInfo(id)
  return info and plainNumber(info.iconFileID) or nil
end

--- C_CurrencyInfo.GetCurrencyLink(id, 0), for the shift-click on a currency toast; nil when absent.
function Compat.CurrencyLink(id)
  local CI = C_CurrencyInfo
  if not (id and CI and CI.GetCurrencyLink) then return nil end
  return plainText(CI.GetCurrencyLink(id, 0))
end

--- itemEquipLoc, classID, subclassID from C_Item.GetItemInfoInstant(link or id); nil when absent.
function Compat.ItemEquipInfo(linkOrID)
  if not (linkOrID and C_Item and C_Item.GetItemInfoInstant) then return nil end
  local _, _, _, equipLoc, _, classID, subclassID = C_Item.GetItemInfoInstant(linkOrID)
  return plainText(equipLoc), plainNumber(classID), plainNumber(subclassID)
end

-- The equip locations that name no place the gear goes.
local NO_SLOT = { INVTYPE_NON_EQUIP_IGNORE = true, INVTYPE_NON_EQUIP = true }

--- The client's words for equip location `equipLoc` (its INVTYPE_* global string: "Chest",
--- "One-Hand"), or nil for none, a non-equip location or a missing string (#51 F82's Equip slot).
function Compat.EquipSlotName(equipLoc)
  if type(equipLoc) ~= "string" or equipLoc == "" or NO_SLOT[equipLoc] then return nil end
  if equipLoc:sub(1, 8) ~= "INVTYPE_" then return nil end
  return plainText(_G[equipLoc])
end

--- The effective item level of a link: C_Item.GetDetailedItemLevelInfo, else the global of that name.
function Compat.ItemLevelOf(link)
  if not link then return nil end
  local fn = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
  if type(fn) ~= "function" then return nil end
  return plainNumber(fn(link))
end

--- The link in an equipment slot (GetInventoryItemLink("player", slot)); nil when empty or secret.
function Compat.EquippedLink(slot)
  if type(GetInventoryItemLink) ~= "function" then return nil end
  return plainText(GetInventoryItemLink("player", slot))
end

-- A plain icon: a positive file id or a non-empty path; a secret, zero or anything else is nil.
local function plainIcon(v)
  if Compat.IsSecret(v) then return nil end
  if type(v) == "number" then return v > 0 and v or nil end
  return plainText(v)
end

--- The item id `ref` names: a number as it is, else the id inside an item link or "item:<id>" string.
local function itemIDOf(ref)
  if type(ref) == "number" then return ref end
  local text = plainText(ref)
  return text and tonumber(text:match("item:(%d+)")) or nil
end
Compat.ItemIDOf = itemIDOf

-- The fallback chain for one item id (#57): C_Item.GetItemIconByID, then GetItemInfoInstant's fifth
-- return (no cache needed; C_Item's, else the global), then the global GetItemIcon. Each read is
-- feature-detected at call time: docs/forever-quirks.md records which ones Forever's dump carries.
local function iconByID(id)
  local byID = C_Item and C_Item.GetItemIconByID
  local icon = type(byID) == "function" and plainIcon(byID(id)) or nil
  if icon then return icon end
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if type(instant) == "function" then
    icon = plainIcon((select(5, instant(id))))
    if icon then return icon end
  end
  if type(GetItemIcon) == "function" then return plainIcon(GetItemIcon(id)) end
  return nil
end

--- An item's icon (#57), a plain fileID or path, else nil: the chain above for `idOrLink`'s id, then
--- for the id parsed from `link` (an appearance's payload can carry a link and no id). nil only when
--- no read answers, which for an id the client has never seen can be until its data loads
--- (Compat.RequestItemData, the toast feed's icon wait).
function Compat.ItemIcon(idOrLink, link)
  local id = itemIDOf(idOrLink)
  local icon = id and iconByID(id) or nil
  if icon then return icon end
  local fromLink = itemIDOf(link)
  if fromLink and fromLink ~= id then return iconByID(fromLink) end
  return nil
end

--- Ask the client to load item `id`'s data (C_Item.RequestLoadItemDataByID); GET_ITEM_INFO_RECEIVED
--- or ITEM_DATA_LOAD_RESULT follows. Answers whether the request went out.
function Compat.RequestItemData(id)
  local fn = C_Item and C_Item.RequestLoadItemDataByID
  if type(id) ~= "number" or type(fn) ~= "function" then return false end
  fn(id)
  return true
end

local resolved, resolvedBy = {}, nil

--- Whether `v` has an icon's shape: a positive whole file id or a non-empty path.
local function isIconShape(v)
  if type(v) == "number" then return v > 0 and v < math.huge and v == math.floor(v) end
  return type(v) == "string" and v ~= ""
end

--- The probe texture, made on the first ask (nil when no frame can be made).
local function iconProbe()
  local probe = Compat.__iconProbe
  if not probe and type(CreateFrame) == "function" then
    local ok, f = pcall(CreateFrame, "Frame")
    if ok and f and f.CreateTexture then probe = f:CreateTexture(); f:Hide() end
    Compat.__iconProbe = probe
  end
  return probe
end

--- Whether `v` is an icon the client can draw (#43, F46): a non-empty texture path or a positive whole
--- file id, which a hidden probe texture's SetTexture does not refuse. SetTexture answers false for a
--- file it cannot load (a file id a patch removed); a client that answers nothing, or a probe that
--- cannot be made, reads as drawable, so only the client's own refusal drops a pick. The probe is made
--- once, on the first ask (`Compat.__iconProbe`, a test's seam), and each value is asked once: the
--- answer is kept per value for the probe that gave it (a toast repaint asks again on the hot path).
function Compat.IconResolves(v)
  if not isIconShape(v) then return false end
  local probe = iconProbe()
  if not probe then return true end
  if resolvedBy ~= probe then resolved, resolvedBy = {}, probe end
  local known = resolved[v]
  if known ~= nil then return known end
  local ok, loaded = pcall(probe.SetTexture, probe, v)
  known = not (ok and loaded == false)
  resolved[v] = known
  return known
end

--- True when C_MountJournal.GetMountFromItem(itemID) answers a mount id (both clients).
function Compat.IsMountItem(itemID)
  local MJ = C_MountJournal
  if not (itemID and MJ and MJ.GetMountFromItem) then return false end
  return plainNumber(MJ.GetMountFromItem(itemID)) ~= nil
end

--- Retail only (C.FEATURE.appearances): true when C_TransmogCollection.PlayerHasTransmogByItemInfo
--- answers false for the link; nil on WoW Forever or when it cannot say.
function Compat.IsUncollectedLook(link)
  if not (link and NS.Constants.FEATURE.appearances) then return nil end
  local TC = C_TransmogCollection
  if not (TC and TC.PlayerHasTransmogByItemInfo) then return nil end
  local has = TC.PlayerHasTransmogByItemInfo(link)
  if type(has) ~= "boolean" then return nil end
  return not has
end

-- ── UI actions (PURE: never simulated) ───────────────────────────────────────────────────────

--- HandleModifiedItemClick(link): shift inserts the link in chat, ctrl opens the dressing room.
--- Answers whether the client handled it.
function Compat.ModifiedLinkClick(link)
  if not link or type(HandleModifiedItemClick) ~= "function" then return false end
  return HandleModifiedItemClick(link) == true
end

--- `channel` when it is one of C.SOUND_CHANNELS, else the first, Master.
function Compat.SoundChannel(channel)
  local list = NS.Constants.SOUND_CHANNELS
  for _, o in ipairs(list) do if o.value == channel then return channel end end
  return list[1].value
end

--- The LibSharedMedia sound `key` ("" or nil is none) played on `channel` (a Sound channel row's word).
--- Answers whether a sound was started.
function Compat.PlayMediaSound(key, channel)
  if not key or key == "" or type(PlaySoundFile) ~= "function" then return false end
  local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
  local file = LSM and LSM:Fetch("sound", key, true)
  if not file then return false end
  return PlaySoundFile(file, Compat.SoundChannel(channel)) and true or false
end

--- AlertFrame event suppression: each name in `events` that AlertFrame has registered is unregistered
--- and recorded in `into`, in order. Answers how many were suppressed.
function Compat.SuppressAlertEvents(events, into)
  local AF = AlertFrame
  if not (AF and AF.IsEventRegistered and AF.UnregisterEvent) then return 0 end
  local n = 0
  for _, name in ipairs(events) do
    if AF:IsEventRegistered(name) then
      AF:UnregisterEvent(name)
      into[#into + 1] = name
      n = n + 1
    end
  end
  return n
end

--- Which names in `events` AlertFrame has registered now, as { [name] = bool }, filled into `into`;
--- nil without AlertFrame. A read for the probe (FOREVER-T1): nothing is changed.
function Compat.AlertEventsRegistered(events, into)
  local AF = AlertFrame
  if not (AF and AF.IsEventRegistered) then return nil end
  for _, name in ipairs(events) do into[name] = AF:IsEventRegistered(name) == true end
  return into
end

--- Re-registers exactly the names `into` recorded, in the same order, and wipes it. Answers how many.
function Compat.RestoreAlertEvents(into)
  local AF = AlertFrame
  local n = #into
  if AF and AF.RegisterEvent then
    for i = 1, n do AF:RegisterEvent(into[i]) end
  end
  for i = n, 1, -1 do into[i] = nil end
  return n
end
