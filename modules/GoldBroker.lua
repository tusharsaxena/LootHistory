local addonName, NS = ...
NS.GoldBroker = NS.GoldBroker or {}
local GB = NS.GoldBroker

-- The gold data source for broker displays (#60, spec 7.8): a second LibDataBroker object beside the
-- launcher's, `LootHistoryGold`, whose text is an amount of gold and whose hover is every character's gold
-- and the eight periods: the window of modules/GoldTip.lua on a display that hands over its button (OnEnter),
-- and GB.Lines in the display's own tooltip on one that does not (OnTooltipShow). It is never
-- handed to LibDBIcon, so it makes no minimap button (launcher-§1's ratified deviation, docs/ARCHITECTURE.md).
--
-- Every figure is NS.GoldModel.Real()'s, the saved record: a broker bar has no place for a test marker,
-- so the sample and a simulation never show on it. GB.Text and GB.Lines are pure over a model
-- (tests/test_gold_broker.lua).
--
-- The object is made when the file loads, reading "Off", so a display lists it while the addon is
-- disabled too; GB:Enable and GB:Disable (core/LifecycleSetup.lua) own its one bus target. Without
-- LibDataBroker there is no object and nothing here runs.

local L, C = NS.L, NS.Constants
local WARBAND = C.WARBAND_HOLDER

GB.NAME = "LootHistoryGold"

local ICON = "Interface\\Icons\\INV_Misc_Coin_01"
local MAX_CHARS = 15   -- the current character's line included
local ARROW_SIZE = 10
local NO_CHANGE = "\226\128\148"

local function coins(copper) return NS.Compat.CoinMarkup(copper) end

-- ── the text ─────────────────────────────────────────────────────────────────────────────────

local function textMode()
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  return s and s.gold and s.gold.text or "charSession"
end

--- What the bar reads: `mode` "account" everyone's gold, "char" this character's, "charSession" that and
--- this session's change, left out while it is nothing.
function GB.Text(mode, model)
  if mode ~= "char" and mode ~= "charSession" then return coins(model:Balance()) end
  local me = NS.Util.PlayerKey()
  local text = coins(model:Balance(me))
  if mode == "char" then return text end
  local change = model:Change("session", me)
  local n = change and change.profit or 0
  if n == 0 then return text end
  return text .. "  " .. NS.SkinEscape(n > 0 and "sem.good" or "sem.bad") .. (n > 0 and "+" or "-") .. coins(math.abs(n)) .. "|r"
end

-- ── the tooltip ──────────────────────────────────────────────────────────────────────────────

local function characterLine(model, holder)
  local e = model.holdings[holder]
  local meta = e and e.meta or {}
  return { NS.GoldTab.HolderLabel(holder), coins(model:Balance(holder)),
    icon = NS.Compat.FactionIcon(meta.faction), color = NS.Analytics._classColor(meta.classFile) }
end

-- The current character, whatever it holds; then the others by gold under a separator, MAX_CHARS lines
-- at most with the first, and how many more there are.
local function addCharacters(out, model)
  local me, n = NS.Util.PlayerKey(), 1
  out[#out + 1] = characterLine(model, me)
  for _, h in ipairs(model:Holders()) do
    if h ~= WARBAND and h ~= me then
      if n == 1 then out[#out + 1] = { rule = true } end
      n = n + 1
      if n <= MAX_CHARS then out[#out + 1] = characterLine(model, h) end
    end
  end
  if n > MAX_CHARS then out[#out + 1] = { note = L["+%d more"]:format(n - MAX_CHARS) } end
end

local function addTotals(out, model)
  out[#out + 1] = { rule = true }
  if C.FEATURE.warbandBank then
    out[#out + 1] = { L["Warband bank"], coins(model:Balance(WARBAND)), color = NS.SkinRGB("sem.warbandAlt") }
  end
  local mail = model:Mail()
  if mail > 0 then out[#out + 1] = { L["Mail on its way to your characters"], coins(mail) } end
  out[#out + 1] = { L["Total"], coins(model:Balance()), total = true }
end

-- A period's change: an arrow in place of the sign, both in the skin's green or red; nothing moved is a
-- plain dash. The arrow is a texture, because the game's fonts carry no arrow glyph.
local function changeText(n)
  if n == 0 then return NO_CHANGE end
  local token = n > 0 and "sem.goodAlt" or "sem.badAlt"
  local r, g, b = NS.SkinColor(token)
  local arrow = n > 0 and NS.IconMarkup("arrow-up", "Interface\\Buttons\\Arrow-Up-Up", ARROW_SIZE, r, g, b)
    or NS.IconMarkup("arrow-down", "Interface\\Buttons\\Arrow-Down-Up", ARROW_SIZE, r, g, b)
  return arrow .. " " .. NS.SkinEscape(token) .. coins(math.abs(n)) .. "|r"
end

-- One line for each period under a heading; `holder` nil is everyone.
local function addPeriods(out, model, heading, holder)
  out[#out + 1] = { head = heading }
  for _, p in ipairs(NS.GoldModel.PERIODS) do
    local change = model:Change(p, holder)
    out[#out + 1] = { model:RowLabel(p, holder), changeText(change and change.profit or 0) }
  end
end

-- What this character moved to its own side this year, which its profit leaves out: to the Warband bank
-- when that is all of it, else to the other characters.
local function addOwnMoves(out, model, holder)
  local sources = model:Sources("year", holder)
  local sum, bank = 0, 0
  for _, m in ipairs(sources and sources.own or {}) do
    sum = sum + m.o
    if m.reason == "WARBAND_DEPOSIT" then bank = bank + m.o end
  end
  if sum == 0 then return end
  local text = sum == bank and L["Not counted: %s moved to the Warband bank"]
    or L["Not counted: %s moved to your other characters"]
  out[#out + 1] = { note = text:format(coins(sum)) }
end

--- The tooltip's lines over `model`, in order: `{ left, right, color = rgb, icon = markup }`, `{ head =
--- text }`, `{ note = text }` or `{ rule = true }`, a separator. While recording is off, the title and why.
function GB.Lines(model)
  local out = { { head = L["Loot History: Gold"] } }
  local off = NS.GoldTab.Off()
  if off then
    out[2] = { note = off }
    return out
  end
  local me = NS.Util.PlayerKey()
  addCharacters(out, model)
  addTotals(out, model)
  addPeriods(out, model, NS.GoldTab.HolderLabel(me), me)
  addOwnMoves(out, model, me)
  addPeriods(out, model, L["All characters"])
  out[#out + 1] = { note = L["Left-click: open the Gold tab"], gap = true }
  out[#out + 1] = { note = L["Right-click: gold settings"] }
  return out
end

-- The separators are LibKa0s-TooltipBlock-1.0's hairlines, the holdings tooltip's token and inset: hung on
-- a spacer line, taken down by the library when the display clears or hides its tooltip. Without the
-- library, or on a tooltip whose lines it cannot find, the spacer line alone keeps the parts apart.
local TB = LibStub and LibStub("LibKa0s-TooltipBlock-1.0", true)
local RULE = { token = C.TIP_RULE_TOKEN, inset = C.TIP_RULE_INSET, texture = C.TIP_RULE_TEXTURE }
GB.block = TB and TB.NewBlock({
  name = "LootHistory.Gold", owner = addonName, colorOf = function(token) return NS.Skin.Color(token) end,
}) or nil

local function drawRule(tt)
  tt:AddLine(" ")
  if GB.block and GB.block.Rule then GB.block:Rule(tt, TB.NumLines(tt), RULE) end
end

local function drawLine(tt, line, first)
  if line.rule then return drawRule(tt) end
  if (line.head and not first) or line.gap then tt:AddLine(" ") end
  if line.head then return tt:AddLine(line.head, NS.SkinColor("gtip.title")) end
  if line.note then
    local r, g, b = NS.SkinColor("gtip.muted")
    return tt:AddLine(line.note, r, g, b, true)
  end
  local vr, vg, vb = NS.SkinColor("gtip.value")
  local lr, lg, lb = NS.SkinColor(line.total and "gtip.title" or "gtip.body")
  if line.color then lr, lg, lb = line.color[1], line.color[2], line.color[3] end
  tt:AddDoubleLine(line.icon and line.icon .. " " .. line[1] or line[1], line[2], lr, lg, lb, vr, vg, vb)
end

local function drawTooltip(tt)
  if not (tt and tt.AddLine and tt.AddDoubleLine) then return end
  local refused = NS.RefusalLine()
  local lines = refused and { { head = L["Loot History: Gold"] }, { note = refused } }
    or GB.Lines(NS.GoldModel.Real())
  for i, line in ipairs(lines) do drawLine(tt, line, i == 1) end
end

-- ── the hover window ─────────────────────────────────────────────────────────────────────────

local function onEnter(owner)
  local note = NS.RefusalLine() or NS.GoldTab.Off()
  NS.GoldTip:Show(owner, NS.GoldTip.View(not note and NS.GoldModel.Real() or nil, note))
end

local function onLeave(owner) NS.GoldTip:Hide(owner) end

-- ── the object ───────────────────────────────────────────────────────────────────────────────

--- The right click: the Gold settings page. In combat the library says so and opens nothing.
local function openSettings()
  local O = NS.Options
  if O and O.OpenOptionsPanel then O.OpenOptionsPanel("Gold") end
end

local function onClick(_, button)
  local refused = NS.RefusalLine()
  if refused then return NS.Print(refused) end
  if button == "RightButton" then return openSettings() end
  NS.Browser:ShowGold("summary")
end

--- Make the data source over `ldb`; nil without the library, or when it gives no object.
function GB.Create(ldb)
  if not (ldb and ldb.NewDataObject) then return nil end
  return ldb:NewDataObject(GB.NAME, {
    type = "data source", label = L["Loot History: Gold"], icon = ICON, text = L["Off"],
    OnClick = onClick, OnEnter = onEnter, OnLeave = onLeave, OnTooltipShow = drawTooltip,
  })
end

--- Write the text when it changed: every display redraws on a write.
function GB:Refresh()
  local object = self.object
  if not object then return end
  local text = L["Off"]
  if self.__ev and not NS.GoldTab.Off() then text = GB.Text(textMode(), NS.GoldModel.Real()) end
  if object.text ~= text then object.text = text end
end

--- The Reconciler sends HOLDINGS_CHANGED once per holder, so the writes are coalesced.
function GB:Enable()
  if self.__ev or not self.object or not NS.bus then return end
  self.__ev = NS.NewBusTarget()
  local live = NS.Coalesce(function() GB:Refresh() end, C.RECORD_ADDED_COALESCE)
  self.__ev:RegisterMessage(NS.MSG.HOLDINGS_CHANGED, live)
  self.__ev:RegisterMessage(NS.MSG.SETTINGS_CHANGED, live)
  self:Refresh()
end

--- The stand-down half (slash-commands-§7): the bus target goes and the text reads "Off".
function GB:Disable()
  NS.GoldTip:Hide()
  if not self.__ev then return end
  self.__ev:UnregisterAllMessages()
  self.__ev:UnregisterAllEvents()
  self.__ev = nil
  if self.block then self.block:ReleaseAll() end
  self:Refresh()
end

GB.object = GB.Create(LibStub and LibStub("LibDataBroker-1.1", true))
if NS.Skin then NS.Skin.OnLooksChanged(function() GB:Refresh() end) end
