-- tests/test_sample_you.lua: the sample "you" (LibKa0s#138, Sim minor 9, LibKa0s v1.132.0; item RV-LH of
-- Ka0sAddonsCommonTasks docs/2026-12-13-ISSUE_BATCH). Test mode and a simulation never draw the player's
-- real name: where either would, the label is the library's sample "you" (the sample name and realm, the
-- player's real class). Only the drawn label moves; every key, store and "is this me" test stays real.
--
-- The kit's real-name check (T.assertNoRealName, kit revision 75) swaps a sentinel identity in behind
-- UnitName("player") and the realm readers while each fixture runs; every label a case draws is noted
-- into its guard, so a label carrying the sentinel fails the case by name.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

local Sim = T.mocks.LibStub("LibKa0s-Sim-1.0", true)
local CLIENT = NS.Compat.ClientKey() == "forever" and "forever" or "retail"

--- Run `fn` as if a simulation were running (the label seam reads NS.Sim:IsActive), then put it back.
local function inSim(fn)
  local saved = NS.Sim.IsActive
  NS.Sim.IsActive = function() return true end
  local ok, err = pcall(fn)
  NS.Sim.IsActive = saved
  if not ok then error(err, 0) end
end

test("SampleYou: the library's sample \"you\" for this client, with the player's real class", function()
  T.assertNoRealName(M, function(g)
    local key, you = NS.SampleYouKey(), NS.SampleYou()
    g:note("SampleYouKey", tostring(key))
    assertEqual(key, Sim.SampleYou(CLIENT).fullName, "the client's holder-key shape")
    assertEqual(you.classFile, NS.Compat.PlayerClassFile(), "the class stays the player's")
    assertTrue(key ~= NS.Util.PlayerKey(), "never the player's key")
  end)
end)

test("HolderLabel: while a simulation runs the player's own key reads as the sample \"you\"; keys stay real", function()
  local ann = T.nameKey("Ann")
  -- Outside a simulation every key reads as itself.
  assertEqual(NS.LedgerFormat.HolderLabel(NS.Util.PlayerKey()), NS.Util.PlayerKey())
  T.assertNoRealName(M, function(g)
    inSim(function()
      local me = NS.Util.PlayerKey()
      local label = NS.LedgerFormat.HolderLabel(me)
      g:note("HolderLabel", label)
      assertEqual(label, NS.SampleYouKey())
      assertEqual(NS.LedgerFormat.HolderLabel(ann), ann, "another character reads as itself")
      assertEqual(NS.LedgerFormat.HolderLabel(NS.Constants.WARBAND_HOLDER), NS.Constants.ACCOUNT.holder)
      assertEqual(NS.Util.PlayerKey(), me, "the key itself is untouched")
    end)
  end)
end)

test("Sim labels: the Farm Character column and Insights' character bars draw the sample \"you\"", function()
  T.assertNoRealName(M, function(g)
    inSim(function()
      local me = NS.Util.PlayerKey()
      local farm = NS.FarmTab.COLUMNS.char.text({ ref = { char = me }, s = {} })
      local bar = NS.Analytics._shortChar(me)
      g:note("FarmTab char", farm); g:note("Insights bar", bar)
      local you = NS.SampleYouKey()
      assertEqual(farm, you:match("^(.-)%-") or you)
      assertEqual(bar, you:match("^[^-]+") or you)
    end)
  end)
end)

test("Tooltip placeholder: test mode's own row is the sample \"you\", still marked as the player", function()
  T.assertNoRealName(M, function(g)
    local rows = NS.HoldingsTip.SampleRows(1800000000)
    for _, r in ipairs(rows) do g:note("placeholder holder", tostring(r.holder)) end
    assertEqual(rows[1].holder, NS.SampleYouKey())
    assertTrue(rows[1].isMe, "isMe stays true")
  end)
end)
