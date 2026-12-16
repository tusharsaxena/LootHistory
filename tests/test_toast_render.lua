-- tests/test_toast_render.lua — the golden render (#52 F94, Review Focus 1; re-baselined at PL1): every
-- type's default and every toast preset draws, on every sample, on this client, what
-- tests/toast_render_golden.txt holds.
--
-- The golden was first cut from the pre-#52 code (892a9e5f), and #52's differences were rewrites applied
-- to it before the compare. PL1 (docs/superpowers/specs/2026-12-06-preset-layouts-design.md) moved every
-- preset's layouts and the defaults to the owner's SmokeTest1 profile, so the file was re-cut on purpose
-- from the PL1 code by this very suite in the write mode (`LH_WRITE_GOLDEN=1`, tests/golden.lua), inside
-- the full run on both clients (so the skin and every other state the earlier suites leave are the same
-- as here); each client's sections are its own cut, so nothing is rewritten before the compare. A later
-- deliberate change to a shipped layout or an element reader re-cuts it in its own commit and says so.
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

--- Run `fn` under Ka0s Default, the skin the golden was cut under, and put the applied skin back.
---
--- The cut ran inside the full serial run, where an earlier suite had left the skin on Ka0s Default.
--- WoW Forever boots on the Ka0s Forever skin (its `lh.toast.xp` is another color), so a `--jobs N`
--- shard that reached this suite before any skin suite drew a different title color.
local function onKa0sDefault(fn)
  local Skin = T.mocks.LibStub("LibKa0s-Skin-1.0")
  local source, key = Skin:GetChoice("LootHistory")
  NS.ApplySkinChoice("ka0s", "ka0s")
  local ok, err = pcall(fn)
  NS.ApplySkinChoice(source, key)
  if not ok then error(err, 0) end
end

local rendered
local function render()
  if not rendered then onKa0sDefault(function() sampleOnly(function() rendered = Render.Render(NS) end) end) end
  return rendered
end

test("ToastPresets: every type's default and every preset draws as the golden render holds, on every sample (#52 F94, PL1)", function()
  -- Review Focus 1. red under: a default layout, a preset's layout or an element reader that draws
  -- differently from the PL1 cut in any field of the row (text, color, parts, separator, prefix,
  -- highlight, icon).
  local golden = G.read(GOLDEN)
  local got = render()
  if G.WRITE then
    -- The cut: print this client's sections for the golden file.
    for _, s in ipairs(got) do print(("-- GOLDEN BEGIN %s\n== %s %s ==\n%s\n-- GOLDEN END"):format(GOLDEN, CLIENT, s[1], s[2])) end
    return
  end
  assertEqual(#got, 5, "defaults and the four presets")
  for _, s in ipairs(got) do
    local name = CLIENT .. " " .. s[1]
    local want = golden[name]
    assertTrue(want ~= nil, "a golden section " .. name)
    assertTrue(want == s[2], name .. " differs from the golden render at " .. firstDiff(want, s[2]))
  end
end)

test("ToastPresets: the golden render holds both clients, and each client's money draws Held by container only with a warband bank (#52 F93, PL1)", function()
  -- red under: one client's sections missing, or money's Held by container (its bag mark) drawn on WoW
  -- Forever, where it would repeat Total.
  local golden = G.read(GOLDEN)
  for _, client in ipairs({ "retail", "forever" }) do
    for _, sc in ipairs({ "defaults", "simple", "intermediate", "advanced", "expert" }) do
      assertTrue(golden[client .. " " .. sc] ~= nil, "a golden section " .. client .. " " .. sc)
    end
  end
  local mark = "money lines.1.right=|TInterface\\Icons\\INV_Misc_Bag_10_Blue:"
  assertTrue(golden["retail expert"]:find(mark, 1, true) ~= nil, "Retail's Expert Wallet draws it")
  assertTrue(golden["forever expert"]:find(mark, 1, true) == nil, "WoW Forever's does not")
end)

test("ToastPresets: the golden render puts the profile's own feeds back (#52 F94)", function()
  local before = NS.db.profile.settings.toasts.feeds
  sampleOnly(function() Render.Render(NS) end)
  assertTrue(NS.db.profile.settings.toasts.feeds == before, "the same feeds table")
end)
