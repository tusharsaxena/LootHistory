local _, NS = ...
NS.Analytics = NS.Analytics or {}
local Analytics = NS.Analytics

-- The Insights tab's ledger half (timeline-ledger spec §6): a GAINS & LOSSES divider, the
-- pre-ledger caveat, and three back-to-back charts (by reason, by character, by kind) — losses grow
-- left of a fixed center axis in red, gains right in green, one shared scale per chart (BankLedger
-- InsightsWidgets BuildBackToBackRows / PeakShares). Drawn only when the range holds a loss or a
-- transfer, so a gains-only range (every legacy history) renders exactly as before.
--
-- Its chrome lives in inst.ledgerUI, NOT in inst.headers / inst.pool: the golden snapshot in
-- tests/test_analytics_layout.lua walks those two tables, and this section is pinned by its own cases.
--
-- The PROGRESS block (rep-appearance spec §6.1) is drawn here too, LAST, after the CURRENCY block:
-- "Reputation By Faction" (the same back-to-back bars, faction names in sem.info, the History
-- table's reputation color) and "Appearances Collected By Character" (a library bar section). It is
-- hidden unless the range holds a reputation or appearance row, and its chrome lives in
-- inst.progressUI for the same golden-snapshot reason.

local AL = {}
Analytics._ledger = AL

local C = NS.Constants
local BAR_H, BAR_GAP, LABEL_W, VALUE_W, SECTION_GAP = 16, 4, 130, 110, 14

-- ── Pure ────────────────────────────────────────────────────────────────────────────────────

function AL.HasLedger(stats)
  local L = stats and stats.ledger
  return L ~= nil and ((L.lostCount or 0) > 0 or (L.movedCount or 0) > 0)
end

-- True when the range holds a reputation row or an appearance row (either direction).
function AL.HasProgress(stats)
  local R = stats and stats.reputation
  local Ap = stats and stats.appearances
  if R and (R.rows or 0) > 0 then return true end
  return Ap ~= nil and ((Ap.collected or 0) + (Ap.removed or 0)) > 0
end

function AL.Caveat(resetPrompt, ledgerSince, preLedgerRows)
  if resetPrompt ~= "kept" or not ledgerSince or (preLedgerRows or 0) == 0 then return nil end
  return ("Before %s only gains were recorded \226\128\148 totals for that period overstate net.")
    :format(NS.Util.FormatDate(ledgerSince))
end

-- The union of both maps' keys, each once.
local function unionKeys(inMap, outMap)
  local keys, seen = {}, {}
  for _, m in ipairs({ inMap, outMap }) do
    for k in pairs(m) do
      if not seen[k] then
        seen[k] = true
        keys[#keys + 1] = k
      end
    end
  end
  return keys
end

local function frac(v, peak)
  if peak > 0 then return v / peak end
  return 0
end

-- Biggest total first; an equal total orders by label.
local function byTotalThenLabel(a, b)
  if a.total ~= b.total then return a.total > b.total end
  return tostring(a.label) < tostring(b.label)
end

function AL.BackToBackRows(inMap, outMap, labelOf, labelColorOf, signedFmt, plainFmt)
  inMap, outMap = inMap or {}, outMap or {}
  local keys = unionKeys(inMap, outMap)
  local peak = 0
  for _, k in ipairs(keys) do peak = math.max(peak, inMap[k] or 0, outMap[k] or 0) end
  local rows = {}
  for _, k in ipairs(keys) do
    local i, o = inMap[k] or 0, outMap[k] or 0
    rows[#rows + 1] = {
      key = k, label = labelOf(k), labelColor = labelColorOf and labelColorOf(k) or nil,
      rightFrac = frac(i, peak), leftFrac = frac(o, peak),
      total = i + o, value = signedFmt(i - o),
      rightTip = "Gained: " .. plainFmt(i), leftTip = "Lost: " .. plainFmt(o),
    }
  end
  table.sort(rows, byTotalThenLabel)
  return rows
end

-- The by-character chart's label for a holder key (the stats key it by holder, as History's
-- Character column does): the Warband as "Warband", a character by its name without the realm. A
-- WoW Forever "First Surname" has no realm and stays whole; the bar's label is cut to LABEL_W by the
-- client and its hover (_fullLabel) names it whole.
function AL.HolderShort(k)
  local s = NS.LedgerFormat.HolderLabel(k)
  return s:match("^[^-]+") or s
end

-- ── Widgets ─────────────────────────────────────────────────────────────────────────────────
--
-- The skin's colors (LH-04), each where its literal stood: the track chart.track, the center axis
-- chart.axisAlt (a step lighter than the strips' chart.axis), losses sem.bad and gains sem.good (the
-- Direction column's red and green, BankLedger's in Ka0s Default), the caveat text.accent and a
-- row's default label text.body. The hover is core/Compat.lua's (gtip.title over gtip.body).

-- A back-to-back bar's track, then its center axis (the order the factory always painted them in).
local function paintBar(bar)
  bar.track:SetColorTexture(NS.SkinColor("chart.track"))
  bar.axis:SetColorTexture(NS.SkinColor("chart.axisAlt"))
end

local function makeBar(parent)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(BAR_H)
  bar.label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  NS.Skin.Font(bar.label)
  bar.label:SetJustifyH("LEFT")
  bar.label:SetWordWrap(false)
  bar.value = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  NS.Skin.Font(bar.value)
  bar.value:SetJustifyH("RIGHT")
  bar.track = bar:CreateTexture(nil, "BACKGROUND")
  bar.axis = bar:CreateTexture(nil, "OVERLAY")
  bar._reskin = paintBar
  paintBar(bar)
  bar.left = bar:CreateTexture(nil, "ARTWORK")
  bar.right = bar:CreateTexture(nil, "ARTWORK")
  bar:EnableMouse(true)
  bar:SetScript("OnEnter", function(self)
    NS.Compat.ShowTextTooltip(self, self._fullLabel or "", self._info)   -- body: beside the window
  end)
  bar:SetScript("OnLeave", function() NS.Compat.HideTooltip() end)
  return bar
end

-- Anchored to the track's CENTER, not its edges: the split sits on one vertical line in every row.
-- `labelW` and `valueW` are the text columns inside the bar, 0 for a page that draws its own.
local function placeBar(bar, content, pad, y, w, row, labelW, valueW)
  labelW, valueW = labelW or LABEL_W, valueW or VALUE_W
  bar:ClearAllPoints()
  bar:SetPoint("TOPLEFT", content, "TOPLEFT", pad, y)
  bar:SetWidth(w)
  bar.label:ClearAllPoints(); bar.label:SetPoint("LEFT", bar, "LEFT", 0, 0); bar.label:SetWidth(labelW)
  bar.value:ClearAllPoints(); bar.value:SetPoint("RIGHT", bar, "RIGHT", 0, 0); bar.value:SetWidth(valueW)
  local trackW = math.max(2, w - labelW - valueW - 12)
  local half = trackW / 2
  bar.track:ClearAllPoints(); bar.track:SetPoint("LEFT", bar, "LEFT", labelW + 6, 0)
  bar.track:SetSize(trackW, BAR_H - 4)
  bar.axis:ClearAllPoints(); bar.axis:SetPoint("CENTER", bar.track, "CENTER", 0, 0)
  bar.axis:SetSize(1, BAR_H - 2)
  local lr, lg, lb = NS.Skin.Color("sem.bad")
  local gr, gg, gb = NS.Skin.Color("sem.good")
  local lw, rw = half * row.leftFrac, half * row.rightFrac
  bar.left:ClearAllPoints(); bar.left:SetPoint("RIGHT", bar.track, "CENTER", 0, 0)
  bar.left:SetSize(math.max(1, lw), BAR_H - 4); NS.SkinBar(bar.left, lr, lg, lb, 0.95)
  bar.left:SetShown(lw > 0)
  bar.right:ClearAllPoints(); bar.right:SetPoint("LEFT", bar.track, "CENTER", 0, 0)
  bar.right:SetSize(math.max(1, rw), BAR_H - 4); NS.SkinBar(bar.right, gr, gg, gb, 0.95)
  bar.right:SetShown(rw > 0)
end

-- The two-sided bar for another page (the Gold tab's Income & Expenses, modules/GoldIncome.lua, #60).
AL.MakeBar, AL.PlaceBar = makeBar, placeBar

-- Build the ledger chrome once, from Analytics:BuildCharts. Its divider and headings are the
-- context's, so a skin switch repaints them; the back-to-back bars are this file's.
function AL.Build(inst, content)
  local ctx = inst.charts
  inst.ledgerUI = {
    divider = Analytics._chartDivider(ctx, content, "GAINS & LOSSES"),
    caveat = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"),
    headers = {
      reason = ctx:sectionHeader(content, "Gains Vs Losses By Reason"),
      char   = ctx:sectionHeader(content, "Gains Vs Losses By Character"),
      kind   = ctx:sectionHeader(content, "Gains Vs Losses By Kind"),
    },
    pools = { reason = NS.Pool.New(), char = NS.Pool.New(), kind = NS.Pool.New() },
  }
  NS.Skin.Font(inst.ledgerUI.caveat)
  inst.ledgerUI.caveat:SetJustifyH("LEFT")
  inst.ledgerUI.caveat:SetTextColor(NS.SkinColor("text.accent"))
  AL.Hide(inst)
  inst.progressUI = {
    divider = Analytics._chartDivider(ctx, content, "PROGRESS"),
    headers = {
      faction = ctx:sectionHeader(content, "Reputation By Faction"),
      looks   = ctx:sectionHeader(content, "Appearances Collected By Character"),
    },
    pools = { faction = NS.Pool.New() },
    looksPool = ctx:Pool("progresslooks"),
  }
  AL.HideProgress(inst)
end

-- A skin switch (Analytics:Reskin): the caveat and every pooled bar's track and axis, active and
-- free. The next layout recolors the rest.
function AL.Reskin(inst)
  local ui = inst.ledgerUI
  if not ui then return end
  ui.caveat:SetTextColor(NS.SkinColor("text.accent"))
  local pools = { ui.pools.reason, ui.pools.char, ui.pools.kind,
                  inst.progressUI and inst.progressUI.pools.faction }
  for _, p in pairs(pools) do
    for _, w in ipairs(p.active) do paintBar(w) end
    for _, w in ipairs(p.free) do paintBar(w) end
  end
end

function AL.Hide(inst)
  local ui = inst.ledgerUI
  if not ui then return end
  ui.divider:Hide(); ui.caveat:Hide()
  for _, h in pairs(ui.headers) do h:Hide() end
  for _, p in pairs(ui.pools) do NS.Pool.ReleaseAll(p) end
end

function AL.HideProgress(inst)
  local ui = inst.progressUI
  if not ui then return end
  ui.divider:Hide()
  for _, h in pairs(ui.headers) do h:Hide() end
  NS.Pool.ReleaseAll(ui.pools.faction)
end

-- The value column of a section whose values may be long: VALUE_W, or what the widest one needs up to
-- `widest`. A value the client cannot measure yet asks for no more than VALUE_W.
local function valueColumn(bars, widest)
  local need = VALUE_W
  for _, bar in ipairs(widest and bars or {}) do
    local text = bar.value:GetUnboundedStringWidth()
    if type(text) == "number" then need = math.max(need, math.min(widest, math.ceil(text) + 2)) end
  end
  return need
end

-- `widest` (optional): how wide the value column may grow, for a section of money (LibKa0s#178's width).
local function section(inst, ui, key, rows, y, w, pad, widest)
  local header = ui.headers[key]
  if #rows == 0 then header:Hide(); return y end
  header:ClearAllPoints(); header:SetPoint("TOPLEFT", inst.content, "TOPLEFT", pad, y); header:Show()
  y = y - 18
  local bars = {}
  for i, row in ipairs(rows) do
    local bar = NS.Pool.Acquire(ui.pools[key], function() return makeBar(inst.content) end)
    bar._fullLabel = tostring(row.label)
    bar._info = row.rightTip .. "   " .. row.leftTip
    bar.label:SetText(row.label)
    local lc = row.labelColor
    if lc then bar.label:SetTextColor(lc[1], lc[2], lc[3]) else bar.label:SetTextColor(NS.SkinColor("text.body")) end
    bar.value:SetText(row.value)
    bars[i] = bar
  end
  local valueW = valueColumn(bars, widest)
  for i, bar in ipairs(bars) do
    placeBar(bar, inst.content, pad, y, w - pad * 2, rows[i], nil, valueW)
    bar:Show()
    y = y - (BAR_H + BAR_GAP)
  end
  return y - SECTION_GAP
end

local KIND_LABEL = { ITEM = "Items", CURRENCY = "Currency", GOLD = "Gold",
                     REPUTATION = "Reputation", APPEARANCE = "Appearances" }

-- Draw the caveat (when due) and, for a range with a loss or transfer, the three back-to-back
-- charts, top-down from y; returns the new y. Called first by Analytics:LayoutCharts.
function AL.Layout(inst, stats, y, w, pad)
  local ui = inst.ledgerUI
  for _, p in pairs(ui.pools) do NS.Pool.ReleaseAll(p) end
  local g = NS.db and NS.db.global or {}
  local note = AL.Caveat(g.resetPrompt, g.ledgerSince, stats.ledger and stats.ledger.preLedgerRows)
  if note then
    ui.caveat:ClearAllPoints(); ui.caveat:SetPoint("TOPLEFT", inst.content, "TOPLEFT", pad, y)
    ui.caveat:SetText(note); ui.caveat:Show()
    y = y - 18
  else
    ui.caveat:Hide()
  end
  if not AL.HasLedger(stats) then AL.Hide(inst); if note then ui.caveat:Show() end; return y end
  ui.divider:ClearAllPoints()
  ui.divider:SetPoint("TOPLEFT", inst.content, "TOPLEFT", pad, y)
  ui.divider:SetPoint("TOPRIGHT", inst.content, "TOPRIGHT", -pad, y)
  ui.divider:Show()
  y = y - 30
  local L, LF = stats.ledger, NS.LedgerFormat
  local function srcLabel(k) return C.SourceLabel[k] or k end
  local function classOf(ch) local ce = stats.byChar and stats.byChar[ch]; return ce and ce.classFile end
  local function charColor(ch)
    local cr, cg, cb = NS.Compat.ClassColor(classOf(ch))
    return cr and { cr, cg, cb } or nil
  end
  y = section(inst, ui, "reason", AL.BackToBackRows(L.reasonIn, L.reasonOut, srcLabel, nil, LF.SignedCount, tostring),
    y, w, pad)
  y = section(inst, ui, "char", AL.BackToBackRows(L.charIn, L.charOut, AL.HolderShort,
    charColor, LF.SignedMoney, function(v) return NS.Util.FormatMoney(v) end), y, w, pad, Analytics.K.MONEY_BARS.valueW)
  y = section(inst, ui, "kind", AL.BackToBackRows(L.kindIn, L.kindOut, function(k) return KIND_LABEL[k] or k end,
    nil, LF.SignedCount, tostring), y, w, pad)
  return y
end

-- The rows of "Appearances Collected By Character": one bar per character, most first, class-colored
-- where the range knows the character's class, else the library's bar color.
local function looksRows(stats)
  local byChar = stats.appearances and stats.appearances.byChar or {}
  local list, peak = {}, 1
  for ch, n in pairs(byChar) do
    list[#list + 1] = { char = ch, n = n }
    if n > peak then peak = n end
  end
  table.sort(list, function(a, b)
    if a.n ~= b.n then return a.n > b.n end
    return a.char < b.char
  end)
  local rows = {}
  for _, e in ipairs(list) do
    local ce = stats.byChar and stats.byChar[e.char]
    local cr, cg, cb = NS.Compat.ClassColor(ce and ce.classFile)
    rows[#rows + 1] = { label = AL.HolderShort(e.char), color = cr and { cr, cg, cb, 1 } or nil,
      frac = e.n / peak, value = tostring(e.n) }
  end
  return rows
end

-- Draw the PROGRESS block top-down from y, or hide it when the range holds no reputation or
-- appearance row; returns the new y. Called last by Analytics:LayoutCharts.
function AL.LayoutProgress(inst, stats, y, w, pad)
  local ui = inst.progressUI
  if not ui then return y end
  NS.Pool.ReleaseAll(ui.pools.faction)
  if not AL.HasProgress(stats) then AL.HideProgress(inst); return y end
  ui.divider:ClearAllPoints()
  ui.divider:SetPoint("TOPLEFT", inst.content, "TOPLEFT", pad, y)
  ui.divider:SetPoint("TOPRIGHT", inst.content, "TOPRIGHT", -pad, y)
  ui.divider:Show()
  y = y - 30
  local inMap, outMap = {}, {}
  for name, f in pairs(stats.reputation and stats.reputation.byFaction or {}) do
    inMap[name], outMap[name] = f.i, f.o
  end
  local ir, ig, ib = NS.SkinColor("sem.info")
  local info = { ir, ig, ib }
  local LF = NS.LedgerFormat
  y = section(inst, ui, "faction", AL.BackToBackRows(inMap, outMap, tostring, function() return info end,
    LF.SignedCount, tostring), y, w, pad)
  return inst.charts:renderBarSection(ui.looksPool, ui.headers.looks, looksRows(stats), y, w, pad)
end
