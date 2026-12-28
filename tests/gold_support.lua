local T = _G.LH_TEST

-- The shared gold fixture (LootHistory#60): four recorded days and today, Monday 2026-12-28 at noon,
-- for two characters and the warband bank. Used by tests/test_gold_model.lua and the Gold tab's,
-- insights' and broker's suites. `src(over)` answers a fresh source table for NS.GoldModel.New, with
-- the fields of `over` laid over it, so a case may change its copy.
--   Alpha mailed Beta 10 gold today and Beta has not taken it: an OUT with no IN yet, and 10 in the mail.
--   Alpha put 50 in the warband bank yesterday, the first day the gold record covers.

local F = { A = T.nameKey("Alpha"), B = T.nameKey("Beta"), W = T.NS.Constants.WARBAND_HOLDER, G = 10000 }
local A, B, W, G = F.A, F.B, F.W, F.G

function F.at(day, hour)
  local y, m, d = day:match("^(%d+)-(%d+)-(%d+)$")
  return os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = hour or 12 })
end

local function closes(t)
  local out = {}
  for holder, gold in pairs(t) do out[holder] = { g = { c = gold * G } } end
  return out
end

local function flows(t)
  local out = {}
  for reason, f in pairs(t) do out[reason] = { i = f.i and f.i * G, o = f.o and f.o * G } end
  return out
end

local function holding(gold, lastSeen, classFile, escrow)
  return { money = gold * G, escrow = escrow, items = {}, currency = {}, links = {}, scanned = {},
    meta = { genesis = 1, classFile = classFile, lastSeen = lastSeen } }
end

function F.src(over)
  local src = {
    now = F.at("2026-12-28"), reset = 97200, weekStart = "reset", since = "2026-12-27",
    daily = {
      ["2026-10-06"] = closes({ [A] = 100, [B] = 50 }),
      ["2026-11-30"] = closes({ [A] = 200 }),
      ["2026-12-20"] = closes({ [A] = 300, [B] = 80, [W] = 30 }),
      ["2026-12-27"] = closes({ [A] = 350, [W] = 80 }),
      ["2026-12-28"] = closes({ [A] = 420 }),
    },
    gold = {
      ["2026-12-27"] = {
        [A] = { r = flows({ SELL = { i = 120 }, REPAIR = { o = 20 }, WARBAND_DEPOSIT = { o = 50 } }) },
        [W] = { r = flows({ WARBAND_DEPOSIT = { i = 50 } }) },
      },
      ["2026-12-28"] = {
        [A] = { r = flows({ QUEST = { i = 90 }, TRAVEL = { o = 5 }, ALT_MAIL = { o = 10 } }) },
        [B] = { m = 10 * G },
      },
    },
    holdings = {
      [A] = holding(420, F.at("2026-12-28"), "MAGE"),
      [B] = holding(80, F.at("2026-12-20"), "WARRIOR", { mailOwn = {}, exits = {}, mailMoney = 10 * G, mailMoneyAlt = 10 * G }),
      [W] = holding(80, F.at("2026-12-28")),
    },
    session = {
      char = A, at = F.at("2026-12-28", 10), start = { [A] = 400 * G, [B] = 80 * G, [W] = 80 * G },
      r = { [A] = flows({ QUEST = { i = 35 }, TRAVEL = { o = 5 }, ALT_MAIL = { o = 10 } }) },
    },
  }
  for k, v in pairs(over or {}) do src[k] = v end
  return src
end

return F
