local _, NS = ...
NS.GoldModel = NS.GoldModel or {}
local GM = NS.GoldModel

-- The gold figures (issue #60, spec 7.3): balances, the change over a period, profit, the sources
-- behind it and one point per day. Pure over a source table, so all of it is pinned headless
-- (tests/test_gold_model.lua): `src = { daily, gold, since, holdings, session, now, reset, weekStart, zero, opening }`,
-- the rollup's day table, the gold record's (modules/GoldStore.lua), its first day, the holdings,
-- the session record, the clock, the seconds to the weekly reset, where a week starts and the warband's
-- doubtful zeros (GoldStore's `goldZero`), and what a record that began today opened with. Amounts are
-- copper, days are "YYYY-MM-DD" keys (string order is time order), a nil holder means everyone.
--
-- The rules, in full in docs/data-flow.md (How gold figures are worked out):
--   * the change is the value at the end minus the last close before the start, per holder; with no
--     close before the start the holder's first close ever is the start, and nothing it did up to and
--     including that day counts;
--   * profit leaves out moves between own characters and the warband bank, on both sides;
--   * gold in the mail between own characters is in everyone's balance and in nobody's own;
--   * Unexplained is profit minus the listed sources, so the sources always add up to the profit.

local Ledger = NS.Ledger
local L = NS.L
local WARBAND = NS.Constants.WARBAND_HOLDER
local MOVE = Ledger.HOLDER_MOVE_REASON
local WEEK = 7 * 86400

GM.PERIODS = { "session", "today", "yesterday", "week", "lastweek", "month", "lastmonth", "year" }
GM.LONG_PERIODS = { "session", "today", "yesterday", "week", "lastweek", "month", "lastmonth", "year", "30d", "all" }
GM.PERIOD_LABEL = {
  session = "Session", today = "Today", yesterday = "Yesterday", week = "This week", lastweek = "Last week",
  month = "This month", lastmonth = "Last month", year = "This year", ["30d"] = "Last 30 days", all = "All time",
}
-- The same inside a sentence, under a figure.
local LONG_LABEL = {
  session = "this session", today = "today", yesterday = "yesterday", week = "this week", lastweek = "last week",
  month = "this month", lastmonth = "last month", year = "this year", ["30d"] = "the last 30 days", all = "all time",
}

-- The groups the sources are listed under, in order. A reason in none of them, and no holder move, is Other's.
local GROUPS = {
  { key = "loot", label = "Loot", reasons = { "KILL", "CONTAINER", "MPLUS", "ROLL", "BONUS_ROLL", "GATHERING", "FISHING" } },
  { key = "quests", label = "Quests", reasons = { "QUEST" } },
  { key = "vendor", label = "Vendor", reasons = { "SELL", "BUY", "VENDOR", "REFUND" } },
  { key = "ah", label = "Auction house", reasons = { "AH", "AH_SOLD", "AH_BUY", "AH_POST_FEE" } },
  { key = "mail", label = "Mail", reasons = { "MAIL", "MAIL_SEND" } },
  { key = "repairs", label = "Repairs", reasons = { "REPAIR" } },
  { key = "training", label = "Training", reasons = { "TRAINING" } },
  { key = "travel", label = "Travel", reasons = { "TRAVEL" } },
  { key = "guild", label = "Guild bank", reasons = { "GUILD_DEPOSIT", "GUILD_WITHDRAW" } },
  { key = "untracked", label = "Untracked", reasons = { "UNTRACKED" } },
  { key = "other", label = "Other", reasons = {} },
}
local GROUP_OF = {}
for _, g in ipairs(GROUPS) do for _, r in ipairs(g.reasons) do GROUP_OF[r] = g.key end end
local OWN_ORDER = { "WARBAND_DEPOSIT", "WARBAND_WITHDRAW", "ALT_MAIL", "ALT_TRADE", "CURRENCY_TRANSFER" }

local M = {}
M.__index = M

-- ── the index: each holder's closes and mail balances, oldest first ──────────────────────────

local function sortedDays(store)
  local days = {}
  for day in pairs(store) do days[#days + 1] = day end
  table.sort(days)
  return days
end

local function push(lists, holder, day, v)
  local s = lists[holder]
  if not s then s = {}; lists[holder] = s end
  s[#s + 1] = { day = day, v = v }
end

-- Whether a warband close is one of the client's empty first answers, which were stored as balances until
-- LH-03: a 0 up to the day of the v26 step (`zero.doubt`) that no withdrawal of that day explains, and that
-- the bank's first reading after the step did not confirm (`zero.from`, GoldStore:NoteClose). A source with
-- no `zero` doubts every 0 from before its gold record.
local function badClose(self, holder, close, day)
  if holder ~= WARBAND or close ~= 0 then return false end
  local z = self.zero
  if not z then return self.since ~= nil and day < self.since end
  if day > z.doubt or (z.from and day >= z.from) then return false end
  local cell = self.gold[day] and self.gold[day][WARBAND]
  local out = cell and cell.r and cell.r.WARBAND_WITHDRAW
  return not (out and (out.o or 0) > 0)
end

local function indexCloses(self)
  for _, day in ipairs(sortedDays(self.daily)) do
    for holder, cells in pairs(self.daily[day]) do
      local c = cells.g and cells.g.c
      if c and not badClose(self, holder, c, day) then push(self.closes, holder, day, c) end
    end
  end
  self.goldDays = sortedDays(self.gold)
  for _, day in ipairs(self.goldDays) do
    for holder, cell in pairs(self.gold[day]) do
      if cell.m then push(self.mails, holder, day, cell.m) end
    end
  end
end

-- The last value of `series` on or before `day` (strictly before it with `before`), or nil.
local function lastValue(series, day, before)
  -- Before the record: All time asks this of every holder, so it must not cost their whole series.
  if not series or not series[1] or series[1].day > day or (before and series[1].day == day) then return nil end
  for i = #series, 1, -1 do
    local d = series[i].day
    if d < day or (d == day and not before) then return series[i].v end
  end
  return nil
end

-- A record that began today, a simulation's: the balances it opened with stand as yesterday's closes, so
-- Today counts what was done since instead of taking the day as the one the record began on.
local function openBefore(self, opening)
  local day = Ledger.ShiftDay(self.today, -1)
  for holder, copper in pairs(opening) do push(self.closes, holder, day, copper) end
  if self.since and self.since > day then self.since = day end
end

--- A model over one source table. It keeps what it worked out, so build a new one when the source changed.
function GM.New(src)
  src = src or {}
  local self = setmetatable({
    daily = src.daily or {}, gold = src.gold or {}, holdings = src.holdings or {},
    since = src.since, zero = src.zero, session = src.session, now = src.now or time(),
    reset = src.reset, weekStart = src.weekStart, closes = {}, mails = {}, memo = {}, flows = {},
  }, M)
  self.today = Ledger.DayKey(self.now)
  if src.opening then openBefore(self, src.opening) end
  indexCloses(self)
  return self
end

-- ── balances ─────────────────────────────────────────────────────────────────────────────────

-- What a holder holds now: its holdings, else its last close.
local function heldNow(self, holder)
  local e = self.holdings[holder]
  if e and e.money then return e.money end
  local s = self.closes[holder]
  return s and s[#s].v or 0
end

local function mailNow(self, holder)
  local e = self.holdings[holder]
  return e and e.escrow and e.escrow.mailMoneyAlt or 0
end

--- Every holder whose gold is known, by balance, the warband last.
function M:Holders()
  if self.holders then return self.holders end
  local list, held = {}, {}
  for h, e in pairs(self.holdings) do if e.money then held[h] = e.money end end
  for h in pairs(self.closes) do held[h] = held[h] or heldNow(self, h) end
  for h in pairs(held) do list[#list + 1] = h end
  table.sort(list, function(a, b)
    if (a == WARBAND) ~= (b == WARBAND) then return b == WARBAND end
    if held[a] ~= held[b] then return held[a] > held[b] end
    return a < b
  end)
  self.holders = list
  return list
end

--- Gold in the mail to `holder` from own characters; to anyone with nil.
function M:Mail(holder)
  if holder then return mailNow(self, holder) end
  local sum = 0
  for h in pairs(self.holdings) do sum = sum + mailNow(self, h) end
  return sum
end

--- One holder's held gold; with nil everyone's, plus the mail on its way between them.
function M:Balance(holder)
  if holder then return heldNow(self, holder) end
  local sum = self:Mail()
  for _, h in ipairs(self:Holders()) do sum = sum + heldNow(self, h) end
  return sum
end

-- ── periods ──────────────────────────────────────────────────────────────────────────────────

-- No region resets in the last minutes of a local day, and one that resets at midnight must not fall on the
-- day before when the computer's clock runs a little behind the server's.
local RESET_SLACK = 900

-- The first day a week began: the last weekly reset's, or Monday's when the setting says so or the
-- client gives no reset time.
local function weekFrom(self)
  if self.weekStart ~= "monday" and self.reset then return Ledger.DayKey(self.now + self.reset + RESET_SLACK - WEEK) end
  return Ledger.ShiftDay(self.today, -((tonumber(date("%w", self.now)) + 6) % 7))
end

-- The first recorded day: a holder's, or with nil the earliest of all.
local function firstDay(self, holder)
  if holder then
    local s = self.closes[holder]
    return s and s[1].day or nil
  end
  local first
  for _, s in pairs(self.closes) do if not first or s[1].day < first then first = s[1].day end end
  return first
end

local RANGE = {
  session = function(self) return Ledger.DayKey(self.session and self.session.at or self.now), self.today end,
  today = function(self) return self.today, self.today end,
  yesterday = function(self)
    local day = Ledger.ShiftDay(self.today, -1)
    return day, day
  end,
  week = function(self) return weekFrom(self), self.today end,
  lastweek = function(self)
    local from = weekFrom(self)
    return Ledger.ShiftDay(from, -7), Ledger.ShiftDay(from, -1)
  end,
  month = function(self) return self.today:sub(1, 8) .. "01", self.today end,
  lastmonth = function(self)
    local to = Ledger.ShiftDay(self.today:sub(1, 8) .. "01", -1)
    return to:sub(1, 8) .. "01", to
  end,
  year = function(self) return self.today:sub(1, 5) .. "01-01", self.today end,
  ["30d"] = function(self) return Ledger.ShiftDay(self.today, -29), self.today end,
  all = function(self) return firstDay(self) or self.today, self.today end,
}

-- The first recorded day when the period began before it, else nil. After the period's end it says the
-- period has no record at all. A session starts from its own record, so it never has one.
local function sinceOf(self, period, from, holder)
  local first = period ~= "session" and firstDay(self, holder)
  return first and first > from and first or nil
end

--- A period's days, inclusive.
function M:Range(period)
  local from, to = RANGE[period](self)
  return { key = period, from = from, to = to, since = sinceOf(self, period, from) }
end

local function noon(day)
  local y, mo, d = day:match("^(%d+)-(%d+)-(%d+)$")
  return time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = 12 })
end

--- A day key as a caption writes it ("6 Oct").
function GM.ShortDay(day) return ("%d %s"):format(tonumber(day:sub(9, 10)), date("%b", noon(day))) end
local shortDay = GM.ShortDay

--- A period's name; `long` is the one for a sentence, saying where the record starts when that is
--- inside the period ("this year, since 6 Oct"), one holder's record with `holder`.
function M:Label(period, long, holder)
  if not long then return L[GM.PERIOD_LABEL[period]] end
  local r = self:Range(period)
  local since = sinceOf(self, period, r.from, holder)
  local label = L[LONG_LABEL[period]]
  if since and since <= r.to then return L["%s, since %s"]:format(label, shortDay(since)) end
  return label
end

--- A period's name at the head of a row, saying where the record starts when that is inside the period
--- ("This year, since 6 Oct"); `holder` for one holder's record.
function M:RowLabel(period, holder)
  local r = self:Range(period)
  local since = sinceOf(self, period, r.from, holder)
  local label = self:Label(period)
  if since and since <= r.to then return L["%s, since %s"]:format(label, shortDay(since)) end
  return label
end

-- ── the change and what is behind it ─────────────────────────────────────────────────────────

-- The value at the end of `day`: what is held now for today, else the last close.
local function valueAt(self, holder, day)
  if day >= self.today then return heldNow(self, holder) end
  return lastValue(self.closes[holder], day)
end

-- One holder's change in value over a range, and the day after which its flows count (nil when it has
-- no value to start from, or none before the range ends).
local function dayChange(self, holder, r)
  local s = self.closes[holder]
  if not s or s[1].day > r.to then return 0, nil end
  local base = lastValue(s, r.from, true)
  if base then return valueAt(self, holder, r.to) - base, "" end
  return valueAt(self, holder, r.to) - s[1].v, s[1].day
end

local function addFlows(into, byReason)
  for reason, f in pairs(byReason or {}) do
    local t = into[reason]
    if not t then t = { i = 0, o = 0 }; into[reason] = t end
    t.i, t.o = t.i + (f.i or 0), t.o + (f.o or 0)
  end
end

-- Add the own moves of one record of flows by reason to `into` ({ i, o }). Only the reasons that are moves are
-- read: a year of days for every character is worked out in the frame the Summary opens in.
local function addMoves(into, byReason)
  if not byReason then return end
  for n = 1, #OWN_ORDER do
    local f = byReason[OWN_ORDER[n]]
    if f then into.i, into.o = into.i + (f.i or 0), into.o + (f.o or 0) end
  end
end

-- Hand each of one holder's flows by reason over a range of days, inside the gold record, to `add(into, r)`;
-- answers `into`. `after` is dayChange's. The days are read from the newest back, so a short period costs its
-- own days and not the record's.
local function overDays(self, holder, r, after, add, into)
  local days, first = self.goldDays, self.since or ""
  if r.from > first then first = r.from end
  for i = after and #days or 0, 1, -1 do
    local day = days[i]
    if day < first or day <= after then break end
    local cell = day <= r.to and self.gold[day][holder]
    if cell and cell.r then add(into, cell.r) end
  end
  return into
end

-- The same over the session's own record: nothing for a holder it did not know at login, who has no start.
local function overSession(self, holder, add, into)
  if self.session.start[holder] then add(into, self.session.r[holder]) end
  return into
end

-- One holder's change over a period, and the moves between own holders in it.
local function holderChange(self, period, holder, r)
  local own = { i = 0, o = 0 }
  if period == "session" then
    local start = self.session.start[holder]
    return start and heldNow(self, holder) - start or 0, overSession(self, holder, addMoves, own)
  end
  local delta, after = dayChange(self, holder, r)
  local flows = self.flows[period .. "|" .. holder]
  if flows then   -- the sources read these days already (flowsOf): not a second time
    addMoves(own, flows)
    return delta, own
  end
  return delta, overDays(self, holder, r, after, addMoves, own)
end

-- How the mail on its way changed over a range: in everyone's delta only, never in a profit.
local function mailChange(self, r)
  local change = 0
  for h, s in pairs(self.mails) do
    local at = r.to >= self.today and mailNow(self, h) or lastValue(s, r.to) or 0
    change = change + at - (lastValue(s, r.from, true) or 0)
  end
  return change
end

local figures

-- Everyone's: the holders' own figures together, which a page that lists them has worked out already.
local function overAll(self, period)
  local delta, own = 0, { i = 0, o = 0 }
  for _, h in ipairs(self:Holders()) do
    local f = figures(self, period, h)
    delta, own.i, own.o = delta + f.delta, own.i + f.own.i, own.o + f.own.o
  end
  return delta, own
end

-- { delta, profit, own, since, known } of one period and holder, kept for the model's life. `known` is false when part of the period is older than the gold record.
function figures(self, period, holder)
  local key = period .. "|" .. (holder or "")
  local f = self.memo[key]
  if f then return f end
  local session = period == "session"
  if session and not self.session then return nil end
  local r = self:Range(period)
  local delta, own
  if holder then delta, own = holderChange(self, period, holder, r) else delta, own = overAll(self, period) end
  f = { profit = delta - (own.i - own.o), own = own, since = sinceOf(self, period, r.from, holder) }
  f.delta = holder and delta or delta + (session and 0 or mailChange(self, r))
  f.known = session or (self.since ~= nil and (f.since or r.from) >= self.since)
  self.memo[key] = f
  return f
end

-- The flows by reason of one period and holder, kept beside the figures: what only the sources need, so read
-- when they are asked for. Nil for a session with no record. Ask it before `figures`, which takes a holder's
-- own moves from here instead of walking its days again: All time is every day of every character.
local function flowsOf(self, period, holder)
  local key = period .. "|" .. (holder or "")
  if self.flows[key] then return self.flows[key] end
  local session = period == "session"
  if session and not self.session then return nil end
  local flows = {}
  if not holder then
    for _, h in ipairs(self:Holders()) do addFlows(flows, flowsOf(self, period, h)) end
  elseif session then overSession(self, holder, addFlows, flows)
  else
    local r = self:Range(period)
    local _, after = dayChange(self, holder, r)
    overDays(self, holder, r, after, addFlows, flows)
  end
  self.flows[key] = flows
  return flows
end

--- The change over a period: `delta` in value, `profit` without the moves between own holders, those
--- moves (`own`), whether the record could tell them apart for the whole period (`ownKnown`), and the
--- first recorded day when the period began before it. Nil for a session with no record.
function M:Change(period, holder)
  local f = figures(self, period, holder)
  if not f then return nil end
  return { delta = f.delta, profit = f.profit, own = { i = f.own.i, o = f.own.o }, ownKnown = f.known, since = f.since }
end

--- `Change(...).delta` alone, without reading the sources: for a page that needs only what a period opened
--- with. Not for a session, whose start is its own record's.
function M:Delta(period, holder)
  local r = self:Range(period)
  if holder then return (dayChange(self, holder, r)) end
  local delta = mailChange(self, r)
  for _, h in ipairs(self:Holders()) do delta = delta + dayChange(self, h, r) end
  return delta
end

local function sourceRow(key, label, i, o)
  return { key = key, label = L[label], i = i, o = o, net = i - o }
end

-- The listed sources' sums by group key.
local function byGroup(flows)
  local sums = {}
  for reason, f in pairs(flows) do
    if not MOVE[reason] then
      local key = GROUP_OF[reason] or "other"
      local s = sums[key]
      if not s then s = { i = 0, o = 0 }; sums[key] = s end
      s.i, s.o = s.i + f.i, s.o + f.o
    end
  end
  return sums
end

--- The profit by source: `rows` in the listed order, only those with an amount, Unexplained last;
--- `own` the moves between own holders by reason, which no row counts; the totals; and `sourceSince`,
--- the gold record's first day when part of the period is older. Nil for a session with no record.
function M:Sources(period, holder)
  local flows = flowsOf(self, period, holder)
  local f = figures(self, period, holder)
  if not f then return nil end
  local out = { rows = {}, own = {}, i = 0, o = 0, net = f.profit, sourceSince = (not f.known) and self.since or nil }
  local function add(row)
    if row.i == 0 and row.o == 0 then return end
    out.rows[#out.rows + 1] = row
    out.i, out.o = out.i + row.i, out.o + row.o
  end
  local sums = byGroup(flows)
  for _, g in ipairs(GROUPS) do
    local s = sums[g.key]
    if s then add(sourceRow(g.key, g.label, s.i, s.o)) end
  end
  local rest = f.profit - (out.i - out.o)
  add(sourceRow("unexplained", "Unexplained", math.max(rest, 0), math.max(-rest, 0)))
  for _, reason in ipairs(OWN_ORDER) do
    local m = flows[reason]
    if m then out.own[#out.own + 1] = { reason = reason, i = m.i, o = m.o } end
  end
  return out
end

-- ── one point per day ────────────────────────────────────────────────────────────────────────

-- The net of the own moves in one holder's cell of one day.
local function ownNet(self, day, holder)
  local cells = self.gold[day]
  local r = cells and cells[holder] and cells[holder].r
  if not r or day < (self.since or "") then return 0 end
  local net = 0
  for n = 1, #OWN_ORDER do
    local f = r[OWN_ORDER[n]]
    if f then net = net + (f.i or 0) - (f.o or 0) end
  end
  return net
end

-- The day after one, kept: the calendar walk asks for the same few hundred at every rebuild.
local following = {}
local function dayAfter(day)
  local d = following[day]
  if not d then d = Ledger.ShiftDay(day, 1); following[day] = d end
  return d
end

-- A cursor over an oldest-first series: `at(day)` answers the last value on or before a day that never goes back.
local function cursor(series)
  local n, value = 1, nil
  return function(day)
    while series and series[n] and series[n].day <= day do value, n = series[n].v, n + 1 end
    return value
  end
end

-- One holder's walk: `step(day)` answers its value that day and its profit, 0 on its first day ever.
local function holderWalk(self, holder, from)
  local at = cursor(self.closes[holder])
  local prev = lastValue(self.closes[holder], from, true)
  return function(day)
    local value = at(day)
    if value and day == self.today then value = heldNow(self, holder) end
    local profit = value and prev and value - prev - ownNet(self, day, holder) or 0
    prev = value
    return value or 0, profit
  end
end

local function mailWalks(self)
  local walks = {}
  for h, s in pairs(self.mails) do
    local at = cursor(s)
    walks[#walks + 1] = function(day) return day == self.today and mailNow(self, h) or at(day) or 0 end
  end
  return walks
end

-- The first day a period lists: its own, or the first recorded one after it. Nil with no record.
local function firstShown(self, r, holder)
  local first = firstDay(self, holder)
  return first and (first > r.from and first or r.from)
end

local function buildDays(self, period, holder)
  local r, out = self:Range(period), {}
  local day = firstShown(self, r, holder)
  if not day then return out end
  local walks, mail = {}, holder and {} or mailWalks(self)
  for _, h in ipairs(holder and { holder } or self:Holders()) do walks[#walks + 1] = holderWalk(self, h, day) end
  while day <= r.to do
    local close, profit = 0, 0
    for _, step in ipairs(walks) do
      local v, p = step(day)
      close, profit = close + v, profit + p
    end
    for _, at in ipairs(mail) do close = close + at(day) end
    out[#out + 1] = { day = day, close = close, profit = profit }
    day = dayAfter(day)
  end
  return out
end

--- One entry per calendar day of the period from the first recorded day on, oldest first: the balance at
--- its end, counting the mail as Balance does, and its profit. The profits add up to Change's.
function M:Days(period, holder)
  local key = "days|" .. period .. "|" .. (holder or "")
  self.memo[key] = self.memo[key] or buildDays(self, period, holder)
  return self.memo[key]
end

--- One holder's balance at the end of each day Days lists for it, oldest first, and the balance the first of them
--- opened with (nil on its first day ever): a chart's line, without the profits.
function M:Closes(period, holder)
  local r, out = self:Range(period), {}
  local day = firstShown(self, r, holder)
  if not day then return out, nil end
  local before, at = lastValue(self.closes[holder], day, true), cursor(self.closes[holder])
  while day <= r.to do
    out[#out + 1] = day == self.today and heldNow(self, holder) or at(day)
    day = dayAfter(day)
  end
  return out, before
end

--- How many days Days lists, without working them out: for a page that only says so.
function M:DayCount(period, holder)
  local r = self:Range(period)
  local day = firstShown(self, r, holder)
  if not day or day > r.to then return 0 end
  return math.floor((noon(r.to) - noon(day)) / 86400 + 0.5) + 1   -- noon to noon: an hour off across a clock change
end

-- ── the insights ─────────────────────────────────────────────────────────────────────────────

-- Rows that name no source: never a headline while there is one that does.
local VAGUE = { unexplained = true, untracked = true, other = true }

-- One side of the sources (`side` "i" or "o"), the largest first and Unexplained last, each with its
-- share of the side's total.
local function ranked(rows, side)
  local out, total = {}, 0
  for _, r in ipairs(rows) do
    if r[side] > 0 then
      out[#out + 1] = { key = r.key, label = r.label, copper = r[side] }
      total = total + r[side]
    end
  end
  table.sort(out, function(a, b)
    if (a.key == "unexplained") ~= (b.key == "unexplained") then return b.key == "unexplained" end
    if a.copper ~= b.copper then return a.copper > b.copper end
    return a.label < b.label
  end)
  for _, r in ipairs(out) do r.share = r.copper / total end
  return out
end

local function headline(list)
  for _, r in ipairs(list) do if not VAGUE[r.key] then return r end end
  return list[1]
end

-- The holders that made or lost something, most first.
local function profitRows(self, period)
  local out, total = {}, 0
  for _, h in ipairs(self:Holders()) do
    local profit = figures(self, period, h).profit
    if profit ~= 0 then
      out[#out + 1] = { key = h, label = NS.LedgerFormat.HolderLabel(h), copper = profit }
      total = total + math.abs(profit)
    end
  end
  table.sort(out, function(a, b)
    if a.copper ~= b.copper then return a.copper > b.copper end
    return a.key < b.key
  end)
  for _, r in ipairs(out) do r.share = math.abs(r.copper) / total end
  return out
end

-- The best day, nil without a gain; and the average by weekday (0 = Sunday), nil under seven days.
local function byDay(days)
  local best, sums, counts = nil, {}, {}
  local wday = days[1] and tonumber(date("%w", noon(days[1].day))) or 0
  for _, d in ipairs(days) do   -- one entry per calendar day, so the weekday only steps
    if d.profit > (best and best.profit or 0) then best = d end
    sums[wday], counts[wday] = (sums[wday] or 0) + d.profit, (counts[wday] or 0) + 1
    wday = (wday + 1) % 7
  end
  if #days < 7 then return best, nil end
  local avg = {}
  for w = 0, 6 do avg[w] = math.floor(sums[w] / counts[w]) end
  return best, avg
end

local function buildInsights(self, period, holder)
  local s = self:Sources(period, holder)
  if not s then return nil end
  local days = self:Days(period, holder)
  local best, weekdays = byDay(days)
  -- A session's gain is its own record's, not its day's; over midnight it is no one day's.
  if period == "session" then best = #days == 1 and s.net > 0 and { day = days[1].day, profit = s.net } or nil end
  local from, to = ranked(s.rows, "i"), ranked(s.rows, "o")
  return { profit = s.net, days = #days, perDay = #days > 0 and math.floor(s.net / #days) or 0,
    best = best and { day = best.day, profit = best.profit }, earned = headline(from), spent = headline(to),
    from = from, to = to, byChar = holder and {} or profitRows(self, period), weekdays = weekdays,
    since = #days > 0 and figures(self, period, holder).since or nil, sourceSince = s.sourceSince }
end

--- What Insights: Gold says of one period and holder: `profit`, `perDay` over the `days` from the later of
--- the period's start and the first recorded day, the `best` day, the sources that `earned` and `spent`
--- most, both sides ranked (`from`, `to`: `{ key, label, copper, share }`, their difference the profit),
--- `byChar` (empty for one holder), the average profit by weekday (`weekdays`), and since when the record
--- and its sources go back. Moves between own holders are in none. Nil for a session with no record.
function M:Insights(period, holder)
  local key = "insights|" .. period .. "|" .. (holder or "")
  self.memo[key] = self.memo[key] or buildInsights(self, period, holder)
  return self.memo[key]
end

-- Weekday and hour of a time, kept by quarter hour: no time zone is off the hour by less.
local function clock(slots, ts)
  local slot = math.floor(ts / 900)
  local at = slots[slot]
  if not at then at = date("*t", ts); slots[slot] = at end
  return at.wday - 1, at.hour
end

-- Whether gold row `r` is a gain of `holder`'s (nil: anyone's) from outside their own characters.
local function earned(r, holder)
  return r.ts and Ledger.GoldEarned(NS.Util.RowDir(r), r.source) and (not holder or NS.Util.RowHolder(r) == holder)
end

-- Add `copper` to its hour; answers what the hour holds now.
local function addHour(cells, wday, hour, copper)
  local hours = cells[wday]
  if not hours then hours = {}; cells[wday] = hours end
  hours[hour] = (hours[hour] or 0) + copper
  return hours[hour]
end

--- The copper earned in each hour of the week, from single gold rows: `cells[wday 0-6, 0 = Sunday][hour]`
--- and the largest cell. From `fromTs` up to `toTs`, nil for no bound; moves between own holders left out.
--- The one reader is a session, which may begin in the middle of an hour; M:EarnGrid answers the rest.
function GM.EarnGrid(history, fromTs, toTs, holder)
  local cells, max, slots = {}, 0, {}
  fromTs, toTs = fromTs or 0, toTs or math.huge
  for i = 1, #history do
    local r = history[i]
    if r.kind == "GOLD" and earned(r, holder) and r.ts >= fromTs and r.ts < toTs then
      local wday, hour = clock(slots, r.ts)
      max = math.max(max, addHour(cells, wday, hour, r.quantity or 0))
    end
  end
  return { cells = cells, max = max }
end

--- The first day with gold earned by the hour, a holder's or with nil anyone's; nil with none.
function M:EarnedSince(holder)
  for _, day in ipairs(self.goldDays) do
    for h, cell in pairs(self.gold[day]) do
      if cell.h and (not holder or h == holder) then return day end
    end
  end
  return nil
end

-- One day of the gold record added to the grid; answers its largest cell now.
local function addDay(cells, max, wday, holders, holder)
  for h, cell in pairs(holders) do
    if cell.h and (not holder or h == holder) then
      for hour, copper in pairs(cell.h) do max = math.max(max, addHour(cells, wday, hour, copper)) end
    end
  end
  return max
end

local function earnGrid(self, period, holder)
  local cells, max, from, to = {}, 0, "", self.today
  if period ~= "all" then
    local r = self:Range(period)
    from, to = r.from, r.to
  end
  for i = #self.goldDays, 1, -1 do   -- from the newest back, as overDays reads them
    local day = self.goldDays[i]
    if day < from then break end
    if day <= to then max = addDay(cells, max, tonumber(date("%w", noon(day))), self.gold[day], holder) end
  end
  return { cells = cells, max = max, first = self:EarnedSince(holder) }
end

--- The copper earned in each hour of the week over a period's whole days, from the gold record, so the rows
--- behind it may be long gone: GM.EarnGrid's shape, and the `first` day on record, in the period or not.
function M:EarnGrid(period, holder)
  local key = "earn|" .. period .. "|" .. (holder or "")
  self.memo[key] = self.memo[key] or earnGrid(self, period, holder)
  return self.memo[key]
end

-- ── the two models the addon reads ───────────────────────────────────────────────────────────

local function weekStart()
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  return s and s.gold and s.gold.weekStart or "reset"
end

-- `src` with the clock's part filled in, and the parts a cached model depends on beside its tables.
local function clocked(src)
  src.now, src.reset, src.weekStart = time(), NS.Compat.SecondsUntilWeeklyReset(), weekStart()
  return src
end

local STAMP = { "daily", "gold", "since", "holdings", "session", "zero" }
local function cached(slot, src)
  clocked(src)
  local rev, day = NS.GoldStore:Rev(), Ledger.DayKey(src.now)
  local week = weekFrom({ now = src.now, reset = src.reset, weekStart = src.weekStart, today = day })
  local same = slot.model and slot.rev == rev and slot.day == day and slot.week == week
  for _, k in ipairs(STAMP) do same = same and slot[k] == src[k] end
  if same then return slot.model end
  slot.rev, slot.day, slot.week = rev, day, week
  for _, k in ipairs(STAMP) do slot[k] = src[k] end
  slot.model = GM.New(src)
  return slot.model
end

local live, real, NONE = {}, {}, {}

--- The model the window draws: test mode's sample while it is on, a simulation's stores while one
--- runs, else the saved ones. Rebuilt only once something it read has changed.
function GM.Live()
  local GS, sample = NS.GoldStore, NS.State.testGold
  local src = { daily = NS.Rollup:ActiveStore(), gold = GS:ActiveStore(), holdings = NS.Holdings:ActiveStore() }
  if sample then
    src.since, src.session = sample.since, sample.session
  elseif NS.State.testDaily then
    src.gold = NONE                       -- a sample with no gold half of its own never mixes with the player's
  else
    src.since, src.session, src.zero, src.opening = GS:Since(), GS:Session(), GS:Zero(), GS:Opening()
  end
  return cached(live, src)
end

--- The model over the saved stores, whatever the window shows: the broker's.
function GM.Real()
  local g = NS.db and NS.db.global or NONE
  return cached(real, { daily = g.daily or NONE, gold = g.goldDaily or NONE, since = g.goldSince,
    zero = g.goldZero, holdings = g.holdings or NONE, session = NS.GoldStore:SavedSession() })
end
