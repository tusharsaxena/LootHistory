-- tests/test_toast_render.lua — the golden render (#52 F94, Review Focus 1): every type's default and
-- every toast preset draws, on every sample, on this client, what it drew before #52, apart from the
-- differences #52 decided: F89's arrow, F90's relabels and F93's Held by container off on WoW Forever.
--
-- tests/toast_render_golden.txt was cut from the pre-#52 code (892a9e5f) by this very suite in the write
-- mode (`LH_WRITE_GOLDEN=1`, tests/golden.lua), with tests/toast_render.lua and this file copied onto that
-- commit, inside the full run on both clients (so the skin and every other state the earlier suites leave
-- are the same as here). It is never regenerated: each difference #52 makes is
-- one rewrite in REWRITES below, applied to the golden before the compare, so the list of what changed
-- is spelled out here and nowhere else. Each rewrite must fire (a dead allowance would hide a change).
--
-- Pure apart from the feeds swap: the samples carry every value, and every client read is stubbed to
-- raise. tests/toast_render.lua puts the profile's own feeds back.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

local G = dofile("tests/golden.lua")
local Render = dofile("tests/toast_render.lua")
local GOLDEN = "tests/toast_render_golden.txt"
local CLIENT = T.forever and "forever" or "retail"

local OLD_ARROW = "|TInterface\\AddOns\\LootHistory\\libs\\LibKa0s\\media\\icons\\chevron-up:0:0:0:0:64:64:0:64:0:64:89:204:115|t"
local NEW_ARROW = "|A:bags-greenarrow:0:0|a"
local BAG_MARK = "|TInterface\\Icons\\INV_Misc_Bag_10_Blue:"
local DOT = " · "

-- The differences #52 made, each with its decision. `piece` rewrites one piece of a value (a value is
-- split on the dot separator, so a joined slot's pieces and its parts are rewritten alike); `key`
-- rewrites one line's whole value; `arrow` is a plain swap.
local REWRITES = {
  { id = "F89 arrow", arrow = true },
  { id = "F90 Total", piece = "^(.+) held$", to = "Total: %1" },
  { id = "F90 Session total (count)", piece = "^x(%d+) this session$", to = "Session: %1" },
  { id = "F90 Session total (gain)", piece = "^%+(%d+) this session$", to = "Session: %1" },
  { id = "F90 Session total (money)", piece = "^Session (.+)$", to = "Session: %1" },
  { id = "F90 Per hour (count)", piece = "^(%d+) per hour$", to = "Per hr: %1" },
  -- The bare money rate: the Expert Wallet's money Row 3 right, Per hour alone.
  { id = "F90 Per hour (money)", section = "expert", key = "extra money lines.2.right", prefix = "Per hr: " },
}
-- F93: with no warband bank, money's Held by container is not drawn; its side of the row goes with it.
local F93 = "F93 Held by container"

local fired = {}

local function rewritePieces(value)
  local pieces, start = {}, 1
  while true do
    local a, b = value:find(DOT, start, true)
    pieces[#pieces + 1] = value:sub(start, (a or 0) - 1)
    if not a then break end
    start = b + 1
  end
  for i, piece in ipairs(pieces) do
    for _, r in ipairs(REWRITES) do
      if r.piece and piece:find(r.piece) then
        piece = piece:gsub(r.piece, r.to)
        fired[r.id] = true
      end
    end
    pieces[i] = piece
  end
  return table.concat(pieces, DOT)
end

local function rewriteLine(section, line)
  local key, value = line:match("^(.-)=(.*)$")
  if not key then return line end
  if value:find(OLD_ARROW, 1, true) then
    value = value:gsub(OLD_ARROW:gsub("%p", "%%%0"), (NEW_ARROW:gsub("%%", "%%%%")))
    fired["F89 arrow"] = true
  end
  value = rewritePieces(value)
  for _, r in ipairs(REWRITES) do
    if r.key and r.section == section and r.key == key then
      value = r.prefix .. value
      fired[r.id] = true
    end
  end
  return key .. "=" .. value
end

--- The money sides Held by container drew ("<fid> money lines.N.left"), to drop on a client with no
--- warband bank.
local function heldSides(lines)
  local out = {}
  for _, line in ipairs(lines) do
    local side, value = line:match("^(%a+ money lines%.%d%.%a+)=(.*)$")
    if side and (side:sub(-4) == "left" or side:sub(-5) == "right") and value:sub(1, #BAG_MARK) == BAG_MARK then
      out[#out + 1] = side
    end
  end
  return out
end

--- The golden section `section` as this build should draw it.
local function expected(section, text)
  local lines = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
  local drop = NS.Constants.FEATURE.warbandBank and {} or heldSides(lines)
  local out = {}
  for _, line in ipairs(lines) do
    local gone = false
    for _, side in ipairs(drop) do
      if line:sub(1, #side) == side then gone = true end
    end
    if gone then fired[F93] = true else out[#out + 1] = rewriteLine(section, line) end
  end
  return table.concat(out, "\n")
end

local function firstDiff(a, b)
  local la, lb = {}, {}
  for line in (a .. "\n"):gmatch("(.-)\n") do la[#la + 1] = line end
  for line in (b .. "\n"):gmatch("(.-)\n") do lb[#lb + 1] = line end
  for i = 1, math.max(#la, #lb) do
    if la[i] ~= lb[i] then
      return ("line %d:\n  want: %s\n  got:  %s"):format(i, tostring(la[i]), tostring(lb[i]))
    end
  end
  return "no difference"
end

--- Run `fn` with every client read an element or the first line can make raising (the samples answer
--- from their own values), and the feed refresh held.
local function sampleOnly(fn)
  local boom = function() error("a sample reads nothing from the client", 2) end
  local saved = {}
  for _, k in ipairs({ "GetItemExtras", "ItemEquipInfo", "LiveItemCounts", "GetMoney", "CurrencyCap",
                       "CurrencyQuantity", "CurrencyWeekly", "PlayerXP", "RestedXP", "ItemTypeName",
                       "ItemBindState", "IsMountItem", "IsUncollectedLook", "EquippedLink", "ItemIcon",
                       "CurrencyIcon", "EquipSlotName", "SkillExpansion" }) do
    saved[k] = { NS.Compat[k] }
    NS.Compat[k] = boom
  end
  local trap = setmetatable({}, { __index = function() return boom end })
  local mods = { AuctionPrice = NS.AuctionPrice, HoldingsTally = NS.HoldingsTally, Holdings = NS.Holdings,
                 Farm = NS.Farm }
  NS.AuctionPrice, NS.HoldingsTally, NS.Holdings, NS.Farm = trap, trap, trap, trap
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do NS.Compat[k] = s[1] end
  for k, v in pairs(mods) do NS[k] = v end
  if not ok then error(err, 0) end
end

local rendered
local function render()
  if not rendered then sampleOnly(function() rendered = Render.Render(NS) end) end
  return rendered
end

test("ToastPresets: every type's default and every preset draws as before #52 on every sample, apart from the arrow and the relabels (#52 F94)", function()
  -- Review Focus 1. red under: a default layout, a preset's layout or an element reader that draws
  -- differently from the pre-#52 code in any field of the row (text, color, parts, separator, prefix,
  -- highlight, icon), other than the rewrites above.
  local golden = G.read(GOLDEN)
  local got = render()
  if G.WRITE then
    -- The cut (run once, on the pre-#52 code): print this client's sections for the golden file.
    for _, s in ipairs(got) do print(("-- GOLDEN BEGIN %s\n== %s %s ==\n%s\n-- GOLDEN END"):format(GOLDEN, CLIENT, s[1], s[2])) end
    return
  end
  assertEqual(#got, 5, "defaults and the four presets")
  for _, s in ipairs(got) do
    local name = CLIENT .. " " .. s[1]
    local want = golden[name]
    assertTrue(want ~= nil, "a golden section " .. name)
    want = expected(s[1], want)
    assertTrue(want == s[2], name .. " differs from the pre-#52 render at " .. firstDiff(want, s[2]))
  end
end)

test("ToastPresets: each difference the golden render allows is one #52 made, and each one is used (#52 F94)", function()
  -- red under: a rewrite left in REWRITES after its change went away (it would let a later change of the
  -- same text through unseen), or F93's drop firing on a client with a warband bank.
  render()
  local golden = G.read(GOLDEN)
  for _, s in ipairs(render()) do expected(s[1], golden[CLIENT .. " " .. s[1]] or "") end
  for _, r in ipairs(REWRITES) do assertTrue(fired[r.id], r.id .. " is used on " .. CLIENT) end
  assertEqual(fired[F93] == true, not NS.Constants.FEATURE.warbandBank, "F93 only where there is no warband bank")
  assertTrue(golden["retail expert"] ~= nil and golden["forever expert"] ~= nil, "the golden holds both clients")
end)

test("ToastPresets: the golden render puts the profile's own feeds back (#52 F94)", function()
  local before = NS.db.profile.settings.toasts.feeds
  sampleOnly(function() Render.Render(NS) end)
  assertTrue(NS.db.profile.settings.toasts.feeds == before, "the same feeds table")
end)
