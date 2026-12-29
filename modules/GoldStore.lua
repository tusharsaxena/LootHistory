local _, NS = ...
-- luacheck: ignore 212/self
NS.GoldStore = NS.GoldStore or {}
local GS = NS.GoldStore

-- Gold by source (issue #60, spec 7.3): the one writer of db.global.goldDaily, goldSince,
-- goldZero and goldSession. Three seams feed it, all O(1) table writes:
--   * FLOWS come from NS.Database:OnWrite, as the daily rollup's tallies do: a row knows its reason,
--     and the hook hands over the quantity that CHANGED, so an amended row counts once per delta.
--   * MAIL comes from modules/Escrow.lua's commit, whenever the gold in the mail to an own character
--     changes.
--   * THE SESSION starts at the end of the login scan (NS.Reconciler:LoginScan), so what changed
--     while the character was offline is no part of it, and survives a /reload.
-- Closes stay the rollup's (modules/Rollup.lua). Gold flows are counted, balances never: the model
-- (modules/GoldModel.lua) works every figure out from the closes and names the rest Unexplained.

local Ledger = NS.Ledger

local DAY = 86400
local WARBAND = NS.Constants.WARBAND_HOLDER

-- Session-only: the counter readers cache against, whether this load's record has begun, and whether
-- this load was a /reload.
local rev, began, reloaded = 0, false, false

local function global() return NS.db and NS.db.global end

local function debug(fmt, ...)
  if NS.State.debug and NS.Debug then NS.Debug("Gold", fmt, ...) end
end

-- A simulation is running: its session table is in NS.SimStores.goldDaily (core/State.lua).
local function sim()
  local S = NS.SimStores
  return S and S.goldDaily and S or nil
end

--- The day table every WRITE resolves against: the simulator's while one runs, else the saved one.
function GS:Store()
  local S = sim()
  if S then return S.goldDaily end
  local g = global()
  if not g then return {} end
  g.goldDaily = g.goldDaily or {}
  return g.goldDaily
end

--- The day table every READ resolves against: test mode's sample while it is on, else Store().
function GS:ActiveStore()
  local t = NS.State.testGold
  return t and t.daily or self:Store()
end

--- The first day the saved record covers, nil before the store exists. A simulation has no history
--- of its own, so its record covers the day it runs on.
function GS:Since()
  if sim() then return Ledger.DayKey(time()) end
  local g = global()
  return g and g.goldSince or nil
end

--- The balances a simulation opened with, `{ [holder] = copper }`: its stores hold no day before today.
--- Nil for the saved record.
function GS:Opening()
  local S = sim()
  return S and S.goldSession and S.goldSession.start or nil
end

--- What is known of the warband's old zeros (`goldZero`, set by the v26 step), nil during a simulation,
--- whose readings are its own.
function GS:Zero()
  local g = global()
  return not sim() and g and g.goldZero or nil
end

-- The saved session record while it is this character's and this session's: begun by this load, or
-- carried over a /reload. After a login the last one's record is stale until BeginSession replaces it.
local function liveSession()
  local g = global()
  local s = g and g.goldSession
  if not s or s.char ~= NS.Util.PlayerKey() or not (began or reloaded) then return nil end
  return s
end

--- The running session's record, or nil: { char, at, start = { [holder] = copper }, r = { [holder] = { [reason] = { i, o } } } }.
function GS:Session()
  local S = sim()
  if S then return S.goldSession end
  return liveSession()
end

--- The same from the saved record, whatever a simulation is doing.
function GS:SavedSession() return liveSession() end

--- A counter that moves whenever a figure could: a flow, a mail balance, a gold balance, the session, a
--- prune or a forget. Readers cache against it.
function GS:Rev() return rev end

--- Something the figures read has changed.
function GS:Touch() rev = rev + 1 end

--- NS.Rollup:NoteClose hands over every gold balance as it changes. The warband's first one after the v26
--- step settles whether the zeros its closes ended on were real: a 0 now says the bank was empty all along,
--- a balance that it never was.
function GS:NoteClose(holder, copper, ts)
  self:Touch()
  local g = global()
  local z = g and g.goldZero
  if holder ~= WARBAND or not z or sim() then return end
  if copper == 0 then z.from = z.from or z.run or Ledger.DayKey(ts) end
  z.run = nil
end

local function ledgerOn()
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  return not s or s.trackLedger ~= false
end

local function addToSession(self, holder, reason, dir, qty)
  local s = self:Session()
  if not s or self._before then return end
  local h = s.r[holder]
  if not h then h = {}; s.r[holder] = h end
  Ledger.AddFlow(h, reason, dir, qty)
end

-- The Database write hook. `delta` is what this write changed. A new row counts on its own day, an
-- amended one on today, as NS.Rollup:OnWrite counts them; a MOVE stays inside one holder and counts nothing.
function GS:OnWrite(row, delta, isNew)
  if not row or NS.Util.RowKind(row) ~= "GOLD" or not ledgerOn() then return end
  local dir, holder, qty = NS.Util.RowDir(row), NS.Util.RowHolder(row), delta or 0
  if not holder or qty <= 0 or (dir ~= "IN" and dir ~= "OUT") then return end
  local ts = (isNew ~= false) and row.ts or time()
  local reason = row.source or "OTHER"
  Ledger.GoldFlow(self:Store(), Ledger.DayKey(ts), holder, reason, dir, qty)
  addToSession(self, holder, reason, dir, qty)
  self:Touch()
end

--- The gold in the mail to `holder` from own characters is `copper` now.
function GS:NoteMail(holder, copper, ts)
  Ledger.GoldMail(self:Store(), Ledger.DayKey(ts or time()), holder, copper or 0)
  self:Touch()
end

-- ── the session ──────────────────────────────────────────────────────────────────────────────

--- The first world entry of this load (addon:OnEnterWorld): a /reload keeps the running session, a
--- login ends it, so a /reload before the login scan cannot bring the last login's record back.
function GS:NoteEntry(isReload)
  began, reloaded = false, isReload == true
  if not isReload then self:DropSession() end
  self:Touch()
end

--- Forget the saved session record. addon:OnEnable calls it on a load with the addon switched off: that
--- login passes unseen, so a later /reload must not carry an older one's record on.
function GS:DropSession()
  local g = global()
  if g then g.goldSession = nil end
end

local function newSession(now)
  local start = {}
  for holder, e in pairs(NS.Holdings:Store()) do start[holder] = e.money end
  return { char = NS.Util.PlayerKey(), at = now, start = start, r = {} }
end

--- Start this session's record, or keep the one a /reload carried over. Called at the end of every
--- finished login scan; the saved record begins once per load, so the scan a stand-up runs leaves it
--- alone. While a simulation runs it is the simulated record that begins, once per simulation. Answers
--- true when a new saved record began.
function GS:BeginSession(now)
  now = now or time()
  local S = sim()
  if S then
    S.goldSession = S.goldSession or newSession(now)
    self:Touch()
    return
  end
  local g = global()
  if began or not g then return end
  local kept = liveSession() ~= nil
  if not kept then g.goldSession = newSession(now) end
  began = true
  self:Touch()
  debug("session %s", kept and "kept over a reload" or "started")
  -- The scan announced only the holders whose gold moved, and the session's figures are new either way.
  if NS.GoldBroker then NS.GoldBroker:Refresh() end
  if NS.GoldTab then NS.GoldTab.RefreshPage() end
  return not kept
end

--- A change of `copper` in `holder`'s gold that came before this session and is only read now (a doubted
--- warband reading at the login): the session's start takes it in, and what `write` writes is counted for
--- the day alone.
function GS:BeforeSession(holder, copper, write)
  local s = self:Session()
  if s and s.start[holder] then s.start[holder] = s.start[holder] + copper end
  self._before = true
  write()
  self._before = nil
end

-- ── forget, prune and the one-time backfill ──────────────────────────────────────────────────

--- Drop a holder from every day and from the running session. Answers the number of day cells dropped.
function GS:ForgetHolder(holder)
  local s = self:Session()
  if s then s.start[holder], s.r[holder] = nil, nil end
  self:Touch()
  return Ledger.ForgetHolderGold(self:Store(), holder)
end

--- The rollup's retention (db.global.rollupRetentionDays, 0 = Always), run beside NS.Rollup:Prune
--- from the login deferral. Live-only: it names the saved store and never touches a simulation's.
function GS:Prune(now)
  self:Touch()
  local g = global()
  local days = g and g.rollupRetentionDays
  if not days or days == 0 or not g.goldDaily then return 0 end
  local cutoff = Ledger.DayKey((now or time()) - days * DAY)
  local removed = Ledger.PruneGold(g.goldDaily, cutoff)
  if g.goldSince and g.goldSince < cutoff then g.goldSince = cutoff end
  debug("retention %dd: removed %d days", days, removed)
  return removed
end

-- The oldest stored row's day, and whether any row is gold.
local function historySpan(rows)
  local oldest, gold
  for _, r in ipairs(rows) do
    if r.ts then
      oldest = oldest and math.min(oldest, r.ts) or r.ts
      gold = gold or NS.Util.RowKind(r) == "GOLD"
    end
  end
  return oldest and Ledger.DayKey(oldest), gold
end

-- The first day the stored rows cover whole. The ledger's first day, unless the oldest row is later:
-- then the history was pruned, possibly in the middle of that day, so the next day is the first sure
-- one (never later than today). With no ledger or no gold row there is nothing to fill in: today.
local function firstCoveredDay(g, rows, today)
  local oldest, gold = historySpan(rows)
  if not (g.ledgerSince and gold) then return today end
  local ledgerDay = Ledger.DayKey(g.ledgerSince)
  if oldest <= ledgerDay then return ledgerDay end
  local after = Ledger.ShiftDay(oldest, 1)
  return after < today and after or today
end

-- Whether the newest stored row of the warband's gold is a withdrawal.
local function withdrawnLast(rows)
  local newest
  for _, r in ipairs(rows) do
    if NS.Util.RowKind(r) == "GOLD" and NS.Util.RowHolder(r) == WARBAND and r.ts
      and (not newest or r.ts >= newest.ts) then newest = r end
  end
  return newest ~= nil and newest.source == "WARBAND_WITHDRAW" and NS.Util.RowDir(newest) == "OUT"
end

-- The first day of the zeros the warband's closes end on, nil when the last one is a balance.
local function emptySince(daily)
  local days, run = {}, nil
  for day, holders in pairs(daily or {}) do
    local g = holders[WARBAND] and holders[WARBAND].g
    if g and g.c then days[#days + 1] = { day = day, c = g.c } end
  end
  table.sort(days, function(a, b) return a.day > b.day end)
  for _, d in ipairs(days) do
    if d.c ~= 0 then break end
    run = d.day
  end
  return run
end

-- A stored warband balance of 0 may be one of the client's empty first answers, which were stored until
-- LH-03. Unless a withdrawal emptied the bank it counts as never read, so the next trusted reading is a
-- baseline and not a gain of the whole balance. `goldZero` keeps what the closes need to tell the same
-- readings apart (NS.GoldModel): `doubt`, the last day one may be on; `run`, the first of the zeros the
-- closes end on, while nothing has said yet whether the bank is empty; `from`, the day from which every 0
-- is a balance (GS:NoteClose settles the last two).
local function doubtStoredZero(g, rows, today)
  local z = { doubt = today, run = emptySince(g.daily) }
  g.goldZero = z
  local e = g.holdings and g.holdings[WARBAND]
  if not (e and e.money == 0) then return end
  if withdrawnLast(rows) then z.from, z.run = z.run, nil; return end
  e.money = nil
  if e.scanned then e.scanned.money = nil end
end

--- The v25 -> v26 step (core/DatabaseMigrations.lua): goldDaily and goldSince rebuilt from the rows
--- still stored. Counts `g.history` only, never `g.daily`: the warband's Retail tallies there hold large
--- false swings. Today's mail balances come from the holdings; earlier days have none. Running it
--- again gives the same store. Answers the number of rows used.
function GS.Migrate(g)
  local rows, today = g.history or {}, Ledger.DayKey(time())
  g.goldSince = firstCoveredDay(g, rows, today)
  doubtStoredZero(g, rows, today)
  local store, used = Ledger.BackfillGold(rows, g.goldSince)
  for holder, e in pairs(g.holdings or {}) do
    local mail = e.escrow and e.escrow.mailMoneyAlt or 0
    if mail > 0 then Ledger.GoldMail(store, today, holder, mail) end
  end
  g.goldDaily = store
  return used
end

-- A write hook, not a bus subscription, like the rollup's: the stand-down proof is behavioral (a row
-- written while stood down tallies nothing, tests/test_gold_store.lua).
function GS:Enable()
  if self._hook or not (NS.Database and NS.Database.OnWrite) then return end
  self._hook = NS.Database:OnWrite(function(row, delta, isNew) GS:OnWrite(row, delta, isNew) end)
end

function GS:Disable()
  if not self._hook then return end
  NS.Database:RemoveWriteHook(self._hook)
  self._hook = nil
end
