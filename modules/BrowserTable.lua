local _, NS = ...
NS.BrowserTable = NS.BrowserTable or {}
local BrowserTable = NS.BrowserTable
local C = NS.Constants

-- Virtualized pooled-row table over Database:Query — filter -> group -> sort -> slice -> bind
-- (see docs/browser.md).

-- Row height was `local ROW_H = 18` here. It is `settings.rowHeight` now (settings/Schema.lua,
-- General ▸ Interface), and 18 is still what ships — a player who never touches the slider gets
-- the table this file always drew.
--
-- CLAMPED on read, not on write. The value arrives from SavedVariables, which a player can
-- hand-edit and an older profile can hold, and a row 400px tall is not an error the client
-- reports: it is a table with one row on it. `math.floor(v + 0.5)` because the height is a pixel
-- count and a fractional row leaves the last one clipped against the scroll viewport.
-- PUBLISHED, not file-local, for the same reason RenderSummary is: it is the whole of the
-- clamp, it is pure, and a clamp only a live frame can observe is a clamp no case can state.
BrowserTable.ROW_H_DEFAULT, BrowserTable.ROW_H_MIN, BrowserTable.ROW_H_MAX = 18, 14, 28
function BrowserTable.RowHeight()
  local v = NS.Schema and NS.Schema.Get and NS.Schema:Get("settings.rowHeight")
  if type(v) ~= "number" then return BrowserTable.ROW_H_DEFAULT end
  return math.max(BrowserTable.ROW_H_MIN,
    math.min(BrowserTable.ROW_H_MAX, math.floor(v + 0.5)))
end
local rowHeight = BrowserTable.RowHeight
local HEADER_H = 20
local ITEM_MIN = 150  -- minimum width of the flex (Item) column
local COL_GAP = 8     -- horizontal space between columns
-- The header color, the skin's list.header.text (Blizzard header gold on Ka0s Default). One value
-- for the column labels, the sort arrows, the Bound header's lock and the group-header row and its
-- chevron, so a header reads as one color rather than a gold word beside a white mark. Read at call
-- time (three components when opaque), so a skin switch reaches every one of them (Reskin, below).
local function headerRGB() return NS.SkinColor("list.header.text") end
-- The Bound lock, one size for the header and the rows. They were 14 and briefly disagreed; a
-- column label and the cells beneath it drawing the same mark at two sizes reads as two marks.
local LOCK_SIZE = 11
-- The Direction cell's glyph (▲/▼/↔) is its own FontString, drawn in the mono face at the left of
-- the cell, with the label ("Gain"/"Loss"/"Transfer") in the row font beside it -- BankLedger's
-- Direction column (BankLedger modules/LedgerTable.lua), same 12px glyph and 2px gap. The default font has none of the
-- three glyphs and draws boxes, so only the glyph takes C.FONT_MONO; the label stays in the row font
-- so it reads like every other cell. Both take one color (paintDirectionCell).
local ARROW_SIZE, ARROW_GAP = 12, 2
-- Every row shows a lock; color + opacity encode the binding state. The colors are the skin's
-- sem.bound* tokens, whose Ka0s Default values are the ones this table always drew (hues from WoW's
-- palette, muted a touch): not bound faint gray at .4, bind on equip off-white at .95, bind on
-- pickup green, warbound blue, warbound until equipped orange. Insights draws three of them in a
-- split of its own (the sem.bound*Alt tokens); the two are not reconciled in leg 1.
local BOUND_TOKEN = {
  UNBOUND = "sem.boundNone", BOE = "sem.boundBoE", BOP = "sem.boundBoP",
  WARBAND = "sem.boundWarband", WARBAND_UE = "sem.boundWarbandUE",
}
-- A binding state's r, g, b, alpha (an unknown or nil state reads as not bound).
local function boundColor(state)
  local r, g, b, a = NS.Skin.Color(BOUND_TOKEN[state] or BOUND_TOKEN.UNBOUND)
  return r, g, b, a or 1
end
-- The one ladder for the binding states: filter menu, legend and column sort all read this order.
-- Warbound sits second-to-last and warbound-until-equipped last.
local BOUND_RANK = { UNBOUND = 1, BOE = 2, BOP = 3, WARBAND = 4, WARBAND_UE = 5 }

-- Apply a padlock look to a texture, tolerant of missing art: use the first lock atlas that
-- actually exists on this client, else fall back to a solid chip so the column is never blank.
-- communities-icon-lock + greatVault-lock confirmed present on 11.x; the rest are fallbacks
-- for other flavors/versions.
local LOCK_ATLASES = {
  "communities-icon-lock", "greatVault-lock", "UI-LFG-Lock",
  "Professions-Recipe-Locked", "collections-icon-lock",
}

-- Resolve (once) the first lock atlas that exists on this client; false if none.
local resolvedLockAtlas
local function lockAtlas()
  if resolvedLockAtlas ~= nil then return resolvedLockAtlas end
  resolvedLockAtlas = false
  if C_Texture and C_Texture.GetAtlasInfo then
    for _, atlas in ipairs(LOCK_ATLASES) do
      if C_Texture.GetAtlasInfo(atlas) then
        resolvedLockAtlas = atlas
        break
      end
    end
  end
  return resolvedLockAtlas
end

-- The shared `lock` mark first; the client-atlas ladder and the solid chip stay BELOW it, because
-- nil is a real answer (no library) and the column must never come up blank. The comment on the
-- chip used to read "pending a real lock atlas" -- this is that lock, and it ships WHITE, so the
-- per-state bind tint (sem.bound*) every caller applies still multiplies the way it always did.
local function applyLockTexture(tex)
  local path = NS.Icon and NS.Icon("lock")
  if path then
    tex:SetTexture(path)
    return
  end
  local atlas = lockAtlas()
  if atlas then
    tex:SetAtlas(atlas)
  else
    tex:SetTexture("Interface\\Buttons\\WHITE8X8") -- visible chip fallback
  end
end

-- Inline colored lock (or chip) for tooltip text, tinted to a binding state's color.
local function lockMarkup(state)
  local style = { boundColor(state) }
  local r = math.floor((style[1] or 1) * 255)
  local g = math.floor((style[2] or 1) * 255)
  local b = math.floor((style[3] or 1) * 255)
  -- The legend must draw the SAME mark as the column it explains -- a legend showing a different
  -- glyph is exactly the drift a shared catalog exists to stop.
  --
  -- NS.IconMarkup and NOT CreateTextureMarkup, which is what this used to call with (r, g, b) in
  -- its last three arguments: those are (xOffset, yOffset) and one argument too many, so every
  -- legend lock drew white and was thrown up to 255px off its line -- the locks the player saw
  -- scattered across the screen. The tint belongs in the escape's vertex fields instead.
  local path = NS.Icon and NS.Icon("lock")
  if path then
    return NS.IconMarkup("lock", path, 14, style[1], style[2], style[3])
  end
  local atlas = lockAtlas()
  if atlas and CreateAtlasMarkup then
    -- CreateAtlasMarkup's 6th-8th arguments ARE the vertex color, so this one is spelled right.
    return CreateAtlasMarkup(atlas, 14, 14, 0, 0, r, g, b)
  end
  return NS.IconMarkup("lock", "Interface\\Buttons\\WHITE8X8", 12, style[1], style[2], style[3])
end

-- Legend for the Bound column tooltip: one "[lock] - Label" line per state.
local BOUND_LEGEND = {
  { "UNBOUND",    "Not Bound" },
  { "BOE",        "Bind on Equip" },
  { "BOP",        "Bind on Pickup" },
  { "WARBAND",    C.ACCOUNT.bound },     -- "Warbound"; "Account Bound" on WoW Forever
  { "WARBAND_UE", C.ACCOUNT.boundUE },
}
function BrowserTable:AddBoundLegend(tooltip)
  for _, entry in ipairs(BOUND_LEGEND) do
    local r, g, b = NS.SkinColor("gtip.body")
    tooltip:AddLine(lockMarkup(entry[1]) .. " - " .. entry[2], r, g, b)
  end
end

-- Inline class icon for the Character column. Prefer the classicon-<class> atlas (renders
-- cleanly inline); fall back to the shared class-circles texture via CLASS_ICON_TCOORDS.
local CLASS_ICON_TEX = "Interface\\TargetingFrame\\UI-Classes-Circles"
local function classIconMarkup(classFile)
  if not classFile then return "" end
  local atlas = "classicon-" .. classFile:lower()
  if CreateAtlasMarkup and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
    return CreateAtlasMarkup(atlas, 14, 14)
  end
  local c = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile]
  if c and CreateTextureMarkup then
    return CreateTextureMarkup(CLASS_ICON_TEX, 256, 256, 14, 14,
      c[1] * 256, c[2] * 256, c[3] * 256, c[4] * 256)
  end
  return ""
end

-- Exposed for the Browser's Character dropdown, so its menu items carry the same inline class
-- icon the Character column renders.
function BrowserTable:ClassIconMarkup(classFile) return classIconMarkup(classFile) end

-- The class of the row's HOLDER (timeline-ledger Phase 7: the Character column names the holder,
-- not the character that wrote the row). A row on its writer is the row's own classFile; a row on
-- another character (an alt's half of a currency transfer) reads that holder's stored class; the
-- Warband has none.
local function holderClassFile(r)
  local h = r.holder or r.char
  if h == r.char then return r.classFile end
  local e = NS.Holdings and NS.Holdings:View(h)
  return e and e.meta and e.meta.classFile or nil
end
function BrowserTable:HolderClassFile(r) return holderClassFile(r) end

-- Class-colored, icon-prefixed display value for the row's holder. Shows the full "Name-Realm" so
-- same-named characters on different realms stay distinct, and the Warband as "Warband". On WoW
-- Forever the key is "First Surname" (no realm), drawn whole: the column was sized for a
-- Name-Realm, which runs at least as long.
local function charDisplay(r)
  local name = NS.LedgerFormat.HolderLabel(r.holder or r.char)
  local icon = classIconMarkup(holderClassFile(r))
  return icon ~= "" and (icon .. " " .. name) or name
end

-- Direction column sort order: gains, then losses, then transfers (C.DirOrder).
local DIR_RANK = { IN = 1, OUT = 2, MOVE = 3 }

-- Column model. width 0 + flex=true means "absorb the remaining width" (the Item column).
-- Order note: the Character column is intentionally LAST, and Vendor second-last. Any new
-- columns (AH price, Pawn, …) should be inserted BEFORE Character so it stays the last column.
BrowserTable.COLUMNS = {
  { key = "date", label = "Date", width = 66, align = "LEFT",
    desc = "Date the item was looted.",
    valueFn = function(r) return NS.Util.FormatDate(r.ts) end,
    sortFn = function(r) return r.ts or 0 end },
  -- Date 66 / Time 40 are BankLedger's widths for the same two columns, and they are matched on
  -- purpose: both tables render the same "%d-%b-%Y" date and "%H:%M" clock in the same font, so a
  -- player moving between the two windows should not meet two different column rhythms. 32 was
  -- Time's width before it carried a sort arrow -- "Time" plus a line-height mark does not fit it,
  -- and a header FontString wraps rather than truncates, so the column header went to two lines.
  -- The 12-hour clock widens it (C.TIME_FORMATS, OnFormatsChanged below).
  { key = "time", label = "Time", width = 40, align = "LEFT",
    desc = "Time of day the item was looted.",
    valueFn = function(r) return NS.Util.FormatClock(r.ts) end,
    sortFn = function(r) return r.ts or 0 end },
  -- Direction (timeline-ledger spec §7). The cell text is the LABEL; the glyph is a separate mono
  -- FontString in front of it (BuildRow, paintDirectionCell). 86 = the 12px glyph + 2px gap + the
  -- widest label ("Transfer") at the row font with room to spare; BankLedger's is 82.
  { key = "dir", label = "Direction", width = 86, align = "LEFT",
    desc = "Direction: green up = gain, red down = loss, gray arrows = transfer between your own containers or characters.",
    valueFn = function(r) local d = NS.Util.RowDir(r); return C.DirLabel[d] or d end,
    sortFn = function(r) return DIR_RANK[NS.Util.RowDir(r)] or 0 end },
  { key = "ilvl", label = "iLvl", width = 34, align = "RIGHT",
    desc = "Item level (equippable gear only).",
    valueFn = function(r) return r.itemLevel and tostring(r.itemLevel) or "" end,
    sortFn = function(r) return r.itemLevel or 0 end },
  { key = "bound", label = "", width = 20, align = "CENTER", icon = true,
    desc = "Binding: gray = not bound, white = Bind on Equip, green = Bind on Pickup, "
      .. "blue = " .. C.ACCOUNT.bound .. ", orange = " .. C.ACCOUNT.bound .. " until equipped.",
    valueFn = function() return "" end,   -- rendered as an icon, not text
    -- Sort the ladder explicitly (BOUND_RANK), not by the token text: the display order is a
    -- product decision, not an alphabetical accident.
    sortFn = function(r) return BOUND_RANK[r.bound or "UNBOUND"] or 0 end },
  { key = "item", label = "Item", width = 0, flex = true, align = "LEFT",
    desc = "Item looted. Hover for its tooltip.",
    valueFn = function(r)
      return r.itemName or (r.itemLink and r.itemLink:match("%[(.-)%]")) or "?"
    end,
    sortFn = function(r) return (r.itemName or ""):lower() end },
  -- 34 is the FLOOR (an item or currency count). The column is widened to the widest signed gold
  -- string once the window can measure fonts (BrowserTable:MeasureColumns, below).
  { key = "qty", label = "Qty", width = 34, align = "RIGHT",
    desc = "Quantity: + gained, - lost, unsigned for a transfer. Gold rows show the amount.",
    valueFn = function(r) return NS.LedgerFormat.QtyText(r) end,
    sortFn = function(r) return NS.LedgerFormat.SignedQty(r) end },
  { key = "quality", label = "Quality", width = 64, align = "LEFT",
    desc = "Item quality (Poor to Legendary).",
    valueFn = function(r) return r.quality ~= nil and NS.Item.QualityLabel(r.quality) or "" end,
    sortFn = function(r) return r.quality or 0 end },
  { key = "type", label = "Type", width = 76, align = "LEFT",
    desc = "Item type (subtype in the Item tooltip).",
    valueFn = function(r) return r.itemType or "" end,
    sortFn = function(r) return (r.itemType or ""):lower() end },
  { key = "subtype", label = "SubType", width = 100, align = "LEFT",
    desc = "Item subtype (e.g. Cloth, One-Handed Swords, Potion).",
    valueFn = function(r) return r.itemSubType or "" end,
    sortFn = function(r) return (r.itemSubType or ""):lower() end },
  { key = "source", label = "Source", width = 96, align = "LEFT",
    desc = "How the item was acquired (kill, container, mail, trade, …).",
    valueFn = function(r) return C.SourceLabel[r.source] or r.source or "Other" end,
    sortFn = function(r) return C.SourceLabel[r.source] or r.source or "" end },
  { key = "zone", label = "Zone", width = 100, align = "LEFT",
    desc = "Zone where the item was looted (subzone in the item tooltip).",
    valueFn = function(r) return r.zone or "" end,
    sortFn = function(r) return (r.zone or ""):lower() end },
  { key = "vendor", label = "Vendor Price", width = 80, align = "RIGHT",
    desc = "Vendor sell price per unit.",
    valueFn = function(r) return NS.Util.FormatMoney(r.vendorPrice) end,
    sortFn = function(r) return r.vendorPrice or 0 end },
  { key = "auction", label = "Auction Price", width = 80, align = "RIGHT",
    desc = "Auction-house price per unit at loot time (chosen by your price-priority order).",
    valueFn = function(r) return NS.Util.FormatMoney((NS.AuctionPrice:Pick(r.auctionPrice))) end,
    sortFn = function(r) return (NS.AuctionPrice:Pick(r.auctionPrice)) or 0 end },
  -- Character is always the last column (see order note above).
  { key = "char", label = "Character", width = 132, align = "LEFT",
    desc = "Character the row belongs to — full " .. C.CHARACTER_FORM .. ", class-colored; " .. C.ACCOUNT.holder ..
      " for the " .. C.ACCOUNT.holder:lower() .. "'s half of a move.",
    valueFn = function(r) return charDisplay(r) end,
    sortFn = function(r) return NS.LedgerFormat.HolderLabel(r.holder or r.char):lower() end },
}

local COLUMN_BY_KEY = {}
for _, col in ipairs(BrowserTable.COLUMNS) do COLUMN_BY_KEY[col.key] = col end

-- ── Measured Qty width (P5 owner feedback) ───────────────────────────────────────
-- A fixed 34px truncated gold amounts ("9661…"). The column is measured instead, at the row font,
-- against the widest signed gold string the cell can show: the gold cap (9,999,999g 99s 99c) with
-- either sign, rendered through the Qty column's own valueFn so the measured string IS the cell's.
-- QTY_FLOOR is the width the column shipped with, so a font that measures 0 (headless) changes
-- nothing; QTY_PAD absorbs the measurer's sub-pixel rounding.
local QTY_FLOOR, QTY_PAD = COLUMN_BY_KEY.qty.width, 2
local QTY_GOLD_CAP = 99999999999   -- copper

local function qtySamples()
  local out, valueFn = {}, COLUMN_BY_KEY.qty.valueFn
  for _, dir in ipairs({ "IN", "OUT" }) do
    out[#out + 1] = valueFn({ kind = C.Kind.GOLD, dir = dir, quantity = QTY_GOLD_CAP })
  end
  return out
end

-- The Qty width from `measure(text)` (pixels): the widest sample + QTY_PAD, never under the floor.
local function qtyWidth(measure)
  local widest = 0
  for _, text in ipairs(qtySamples()) do widest = math.max(widest, measure(text) or 0) end
  return math.max(QTY_FLOOR, math.ceil(widest) + QTY_PAD)
end

-- Measure with a throwaway FontString in the row font on `parent`. Browser calls this before it
-- takes the window floor (B:MinWidth reads MinFrameWidth, which sums column widths).
function BrowserTable:MeasureColumns(parent)
  if not (parent and parent.CreateFontString) then return end
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  NS.Skin.Font(fs)
  fs:SetWordWrap(false)
  fs:Hide()
  COLUMN_BY_KEY.qty.width = qtyWidth(function(text)
    fs:SetText(text)
    local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()
    return type(w) == "number" and w or 0
  end)
  fs:SetText("")
end

--- The player picked another date or clock form (Util.ResolveFormats): the Time column takes that clock's
--- width and the window's floor with it, and the list in hand goes, since a day heading is written in the
--- old form. The repaint is the caller's.
function BrowserTable:OnFormatsChanged(clockWidth)
  COLUMN_BY_KEY.time.width = clockWidth
  self:DropList()
  NS.Browser:SyncMinWidth()
end

BrowserTable._qtySamples, BrowserTable._qtyWidth, BrowserTable._QTY_GOLD_CAP = qtySamples, qtyWidth, QTY_GOLD_CAP

-- ── Pipeline ───────────────────────────────────────────────────────────────────
BrowserTable.filter = {}
BrowserTable.testMode = false

-- Active sort. Default: newest loot first (Date column, descending).
BrowserTable.sortKey = "date"
BrowserTable.sortAsc = false

-- The default WoW font has no ▲/▼/▶ glyphs, so all arrows use inline texture markup instead.
-- ":0" sizes the texture to the surrounding line height.
--
-- `sort-up` / `sort-down` and NOT `sort-asc` / `sort-desc`: the latter pair draws TWO arrows each
-- (the library says so where it names them), which is a "sortable" affordance rather than "this
-- column is the sort key, this way up". The Blizzard spinner arrows stay underneath as the
-- degraded rung -- they ship in every flavor -- and the same two names serve four states, because
-- the grouped column's group-order arrow reads from them too (UpdateHeaderArrows).
--
-- The arrows are TINTED to the header color. An inline texture ignores the FontString's color, so
-- an untinted arrow reads white beside a gold label -- two colors for one word. Markup is baked, so
-- the pair is REBUILT on a skin change (Reskin, below) before the header is repainted.
local ARROW_ASC, ARROW_DESC
local function buildArrows()
  local r, g, b = NS.SkinColor("list.header.arrow")
  ARROW_ASC  = " " .. NS.IconMarkup("sort-up", "Interface\\Buttons\\Arrow-Up-Up", 0, r, g, b)
  ARROW_DESC = " " .. NS.IconMarkup("sort-down", "Interface\\Buttons\\Arrow-Down-Up", 0, r, g, b)
end
buildArrows()

-- groupBy mode → the table column it corresponds to (drives the header arrow + group-order
-- toggle). The human prefix each group header shows sits beside the grouping, in
-- modules/BrowserTableGroup.lua.
local GROUP_COLUMN = { source = "source", zone = "zone", char = "char", quality = "quality", type = "type", day = "date",
                       dir = "dir" }

-- The seam modules/BrowserTableGroup.lua binds at its file load: the display-list layer (sort,
-- group and the filter→sort→group pipeline) lives there, and GROUP_COLUMN stays here because
-- UpdateHeaderArrows reads it too.
BrowserTable._columnByKey, BrowserTable._groupColumn = COLUMN_BY_KEY, GROUP_COLUMN

-- ── Test mode (preview-mode, options-ui-§15) ─────────────────────────────────────────────────
--
-- Test mode has four parts (#50, F68), each turned on and off alone: history (the sample dataset,
-- modules/BrowserTableTestData.lua, on the History window and Insights; SetTestMode below), the
-- toasts (NS.Toasts:SetTestMode), the farm panel's running sample (NS.FarmPanel:SetTestMode) and the
-- holdings tooltip's placeholder (NS.HoldingsTip:ShowPlaceholder). Session-only (never stored, off
-- after /reload), independent of every lock, and ended when combat starts. The MASTER ACT,
-- SetAllTestMode, turns every part on or off together: the Master controls `Test mode` checkbox
-- (state.testMode, which reads AllTestOn), the bare `/lh test` (ToggleTestMode) and the launcher's
-- Test mode entry. `/lh history test`, `/lh toast test`, `/lh farm test` and `/lh tooltip test`
-- (and the other order, `/lh test <part>`) toggle the parts alone.

-- The Master controls checkbox reads every part, so every start, stop and refusal re-reads the
-- panel. The master act holds the repaint while it switches the parts and repaints once after.
local holdRepaint = false
local function refreshPanel()
  if holdRepaint then return end
  if NS.Panel and NS.Panel.Refresh then NS.Panel:Refresh() end
end

--- A part's test mode moved (the toasts, the farm sample, the tooltip placeholder): redraw the
--- settings panel, so the Test mode box re-reads all four.
BrowserTable.RepaintTestAll = refreshPanel

-- Why a start cannot go ahead right now, or nil. A preview nobody can see is not a preview, so a
-- start the General visibility setting would keep off screen is refused rather than run invisibly;
-- and the mode ends when combat starts, so it does not start inside one either. The combat read is
-- the player's flag, not the combat-lockdown flag: this is a display question
-- (events-frames-taint-§2), and lockdown lags PLAYER_REGEN_DISABLED.
local function testModeRefusal()
  -- Test mode and the simulator (modules/Sim.lua) exclude each other: each refuses while the other runs.
  if NS.Sim and NS.Sim:IsActive() then return "a simulation is running (/lh sim stop ends it)." end
  if NS.Compat.PlayerInCombat() then
    return "combat ends it, so it cannot start in combat."
  end
  if NS.Browser and NS.Browser.VisibilityAllows and not NS.Browser:VisibilityAllows() then
    return "the General visibility setting keeps the window hidden."
  end
end

--- Why a part's own start (`/lh toast test`, `/lh farm test`, `/lh tooltip test`) cannot go ahead
--- now, or nil: the simulator runs (test mode and the simulator exclude each other, part by part
--- too), or the player is in combat (combat ends test mode). The history part and the master act use
--- testModeRefusal above, which also reads the General visibility setting.
function BrowserTable.PartStartRefusal()
  if NS.Sim and NS.Sim.IsActive and NS.Sim:IsActive() then
    return NS.L["Test mode cannot start while a simulation is running (/lh sim stop ends it)."]
  end
  if NS.Compat.PlayerInCombat() then return NS.L["Test mode cannot start in combat."] end
end

--- A material effect (debug-logging-§10): every table and Insights line after this one reads the
--- sample rows, not the history, and nothing else in the log says so.
local function traceTestMode(on, why)
  if not (NS.State.debug and NS.Debug) then return end
  if on then
    NS.Debug("Table", "test mode on: %d sample rows", #(NS.State.testRecords or {}))
  else
    NS.Debug("Table", "test mode off%s", why and (" (" .. why .. ")") or "")
  end
end

--- A start testModeRefusal turned away: one [Table] line, one chat line, and the panel refreshed
--- so the checkbox unticks.
local function refuseTestMode(refusal)
  if NS.State.debug and NS.Debug then NS.Debug("Table", "test mode refused: %s", refusal) end
  NS.Format("test mode not started \226\128\148 %s", refusal)
  refreshPanel()
end

--- The dataset changed under the filter bar: reset filters, rebuild the dropdowns from the new
--- dataset, refresh the footer, and toggle the Test-Mode badge -- or, with no Browser to do that,
--- repaint the table alone. A start opens the window first; a stop never does.
local function showTestDataset(self, on)
  local B = NS.Browser
  if on and B and B.Show then B:Show() end
  if B and B.OnDatasetChanged then
    B:OnDatasetChanged()
  else
    self:Refresh()
  end
end

--- The history part: turn it on or off. Returns true when it now matches `on`, false for a refused
--- start, which prints one line. A start opens the window; a stop never does. `why` (optional) is the
--- reason a stop names in its [Table] line. The other three parts are not touched (#50, F68).
function BrowserTable:SetTestMode(on, why)
  on = on and true or false
  if on == (self.testMode == true) then return true end
  local refusal = on and testModeRefusal()
  if refusal then
    refuseTestMode(refusal)
    return false
  end
  self.testMode = on
  -- Publish to State so every read-path query (table + Insights) resolves against the same data.
  NS.State.testRecords = on and self:BuildTestData() or nil
  -- ...and the Holdings / Timeline sample beside it (modules/TestData.lua), built from those rows.
  if NS.TestData then NS.TestData.Publish(NS.State.testRecords) end
  if NS.GoldTip then NS.GoldTip:Hide() end   -- an open gold hover would keep the other mode's figures
  traceTestMode(on, why)
  showTestDataset(self, on)
  refreshPanel()
  return true
end

--- `/lh history test` and `/lh test history` (#50, F69): flip the history part alone. A switch prints
--- one line; a refused start prints its own.
function BrowserTable.ToggleHistoryTest()
  local part = BrowserTable.TEST_PARTS[1]
  local on = not part.on()
  if part.set(on) then NS.Format("history test %s", on and "on" or "off") end
end

-- The four parts, in the order the master act switches them (history first: it publishes the samples
-- the others' windows may read). Each is { name, has(), on(), set(on, why), reveal() }; `has` is false
-- for a part whose module is not loaded, which the master neither reads nor switches. `reveal`
-- (optional) brings back the windows of a part already on, which the master's start does not switch
-- (#51, F77): since #50 K2 a part outlives its closed window (the History strip's end stops History
-- alone, and the farm panel's close mark leaves the farm part on), so without it `/lh test` showed
-- no farm window. Published for the tests, which stand in for `on` and `set`.
local function T() return NS.Toasts end
local function FP() return NS.FarmPanel end
local function HT() return NS.HoldingsTip end
local TEST_PARTS = {
  { name = "history",
    has = function() return true end,
    on  = function() return BrowserTable.testMode == true end,
    set = function(on, why) return BrowserTable:SetTestMode(on, why) end,
    reveal = function()
      if BrowserTable.testMode and NS.Browser and NS.Browser.Show then NS.Browser:Show() end
    end },
  { name = "toast",
    has = function() return T() ~= nil and T().SetTestMode ~= nil end,
    on  = function() return T()._testMode == true end,
    set = function(on) T():SetTestMode(on) return true end },
  { name = "farm",
    has = function() return FP() ~= nil and FP().SetTestMode ~= nil and FP().TestModeOn ~= nil end,
    on  = function() return FP().TestModeOn() end,
    set = function(on) FP():SetTestMode(on) return true end,
    reveal = function() if FP().RevealTest then FP():RevealTest() end end },
  { name = "tooltip",
    has = function() return HT() ~= nil and HT().ShowPlaceholder ~= nil end,
    on  = function() return HT()._placeholderUp == true end,
    set = function(on) HT():ShowPlaceholder(on) return true end },
}
BrowserTable.TEST_PARTS = TEST_PARTS

--- The Test mode box's read: every loaded part on.
function BrowserTable.AllTestOn()
  for _, part in ipairs(TEST_PARTS) do
    if part.has() and not part.on() then return false end
  end
  return true
end

--- Whether any loaded part is on (the Test mode row's off-set and the combat end read it).
local function anyTestOn()
  for _, part in ipairs(TEST_PARTS) do
    if part.has() and part.on() then return true end
  end
  return false
end
BrowserTable.AnyTestOn = anyTestOn

--- The master act: every part on or off together. A start testModeRefusal turns away starts no
--- part, prints one line and answers false; otherwise each part not yet at `on` is switched (and on a
--- start each part already on brings its windows back), the panel is repainted once, and the answer
--- is true.
function BrowserTable:SetAllTestMode(on, why)
  on = on and true or false
  local refusal = on and testModeRefusal()
  if refusal then
    refuseTestMode(refusal)
    return false
  end
  holdRepaint = true
  local ok, err = pcall(function()
    for _, part in ipairs(TEST_PARTS) do
      if part.has() and part.on() ~= on then
        part.set(on, why)
      elseif on and part.has() and part.reveal then
        part.reveal()
      end
    end
  end)
  holdRepaint = false
  refreshPanel()
  if not ok then error(err, 0) end
  return true
end

--- The bare `/lh test` and the launcher entry: every part off when every part is on, otherwise every
--- part on. Returns the master's read after the call and whether the act ran.
function BrowserTable:ToggleTestMode()
  local switched = self:SetAllTestMode(not self.AllTestOn())
  return self.AllTestOn(), switched
end

--- PLAYER_REGEN_DISABLED (modules/Browser.lua): end every part that is on, with one line. Opens
--- nothing.
function BrowserTable:EndTestModeForCombat()
  if not anyTestOn() then return end
  self:SetAllTestMode(false, "combat started")
  NS.Print("test mode off \226\128\148 combat started")
end

-- ── Pooled rows ─────────────────────────────────────────────────────────────────

-- The quality text: the skin's q.* override where it sets one, else the client's color (NS.QualityColor).
local function qualityColor(q)
  local r, g, b = NS.QualityColor(q or 1)
  if r then return r, g, b end
  return 1, 1, 1
end

-- One tooltip line in a gtip.* token, as { text, r, g, b }.
local function tipLine(text, token)
  local r, g, b = NS.SkinColor(token)
  return { text, r, g, b }
end

-- Test mode's rows carry no item link (the sample's names are made up), so a hover gets a plain
-- tooltip instead: the name in its quality color, "Type · SubType", the INFERRED note, a gray
-- "Test-mode sample" and the menu hint (no link, so nothing to shift-click). The Holdings tab and the
-- farm windows show it for a sample item too (NS.TestData.ShowSampleTooltip, test-sim TS-1): `place`
-- is the Compat placement, and `noHint` drops the menu hint where the element has no menu.
function BrowserTable.ShowSampleTooltip(owner, r, place, noHint)
  local qr, qg, qb = qualityColor(r.quality)
  local lines = { { r.itemName or "?", qr, qg, qb } }
  if r.itemType and r.itemType ~= "" then
    local _, label = NS.LedgerFormat.TypeSub(r.itemType, r.itemSubType)
    lines[#lines + 1] = tipLine(label, "gtip.body")
  end
  if r.confidence == "INFERRED" then lines[#lines + 1] = tipLine("Source inferred (uncertain).", "gtip.muted") end
  lines[#lines + 1] = tipLine("Test-mode sample", "gtip.muted")
  if not noHint then lines[#lines + 1] = tipLine("Right-click for options", "gtip.muted") end
  return NS.Compat.ShowTintedTooltip(owner, lines, place)
end

-- A data row whose Character cell is cut off gets the holder's whole name (owner ruling F2), beside
-- the window like every row hover. True when it showed one; false leaves the hover to the row.
function BrowserTable:ShowCutOffName(row)
  local e = row and row.entry
  if not (e and e.kind == "row" and NS.Util.IsCutOff(row.cells.char)) then return false end
  return NS.Compat.ShowTextTooltip(row, NS.LedgerFormat.HolderLabel(NS.Util.RowHolder(e.record))) == true
end

function BrowserTable:AcquireRow()
  return NS.Pool.Acquire(self.rowPool, function() return self:BuildRow() end)
end

-- The frame construction AcquireRow used to inline. Unchanged; it is the pool's factory now.
function BrowserTable:BuildRow()
  local row = CreateFrame("Button", nil, self.rowHost)
  row:SetHeight(rowHeight())
  row:SetPoint("LEFT", self.rowHost, "LEFT", 0, 0)
  row:SetPoint("RIGHT", self.rowHost, "RIGHT", 0, 0)

  local stripe = row:CreateTexture(nil, "BACKGROUND")
  stripe:SetAllPoints()
  stripe:SetColorTexture(NS.SkinColor("list.stripe"))
  row.stripe = stripe

  -- The stripe and the hover are colored here, once per pooled row, and recolored on a skin change
  -- by the walk over BOTH pool lists (Reskin, below), so a parked row never comes back in the old skin.
  local hl = row:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(NS.SkinColor("list.hover"))
  row.hl = hl

  -- One FontString per data column, laid out left→right with the Item column flexing.
  row.cells = {}
  for _, col in ipairs(self.COLUMNS) do
    local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    NS.Skin.Font(fs)
    fs:SetJustifyH(col.align)
    fs:SetHeight(rowHeight())
    fs:SetWordWrap(false)
    row.cells[col.key] = fs
  end

  -- The direction glyph, drawn to the left of the Direction label and colored with it. Hidden until
  -- paintDirectionCell shows it, so a row that is never bound as data never shows one.
  local glyph = row:CreateFontString(nil, "OVERLAY")
  glyph:SetFont(C.FONT_MONO, ARROW_SIZE, "")
  glyph:SetJustifyH("CENTER")
  glyph:SetWidth(ARROW_SIZE)
  glyph:SetHeight(rowHeight())
  glyph:Hide()
  row.dirGlyph = glyph

  -- Bound-state lock icon (Bound column); tinted + shown per record in BindRow.
  local boundIcon = row:CreateTexture(nil, "OVERLAY")
  boundIcon:SetSize(LOCK_SIZE, LOCK_SIZE)
  applyLockTexture(boundIcon)
  boundIcon:Hide()
  row.boundIcon = boundIcon

  -- Group-header styling (used in 3.4); hidden for data rows.
  local header = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  NS.Skin.Font(header)
  header:SetPoint("LEFT", 4, 0)
  header:SetTextColor(headerRGB())
  header:Hide()
  row.header = header

  -- Hover → the full in-game item tooltip for this row's record (or the currency tooltip for
  -- currency rows); INFERRED rows get a note explaining the source is a guess. A hint line
  -- advertises the click interactions. A gold row has no link to hover, so it gets BankLedger's
  -- hand-built tooltip: a gold "Gold" title, the signed amount as "Amount", and the menu hint (gold
  -- rows carry no link, so there is nothing to shift-click). A link-less test-mode row gets the
  -- sample tooltip (ShowSampleTooltip above). A row is a BODY element: every one of these opens
  -- beside the History window, its top level with the row's (Compat.PlaceTooltip; AD-92-LH).
  row:SetScript("OnEnter", function(self2)
    local e = self2.entry
    if not (e and e.kind == "row") then return end
    local r = e.record
    local shown = BrowserTable.ShowRowTooltip(self2, r)
    if shown then
      local mr, mg, mb = NS.SkinColor("gtip.muted")
      if r.confidence == "INFERRED" then
        GameTooltip:AddLine("Source inferred (uncertain).", mr, mg, mb)
      end
      GameTooltip:AddLine("Shift-click to link · right-click for options", mr, mg, mb)
      GameTooltip:Show()
      NS.Compat.PlaceTooltip(self2)
    end
  end)
  row:SetScript("OnLeave", function() NS.Compat.HideTooltip() end)

  -- The Character cell's own hover region (owner ruling F2): a name the column cuts off ("...") is
  -- named whole there, on both clients. It takes pointer motion only, so a click still lands on the
  -- row (shift-click, right-click); a client without the split leaves it inert, the row as before.
  -- Over a name drawn whole it hands the hover to the row's own OnEnter, so nothing new shows.
  local hit = CreateFrame("Frame", nil, row)
  hit:SetAllPoints(row.cells.char)
  if hit.SetMouseClickEnabled and hit.SetMouseMotionEnabled then
    hit:SetMouseMotionEnabled(true)
    hit:SetMouseClickEnabled(false)
  end
  hit:SetScript("OnEnter", function()
    if row.LockHighlight then row:LockHighlight() end
    if not BrowserTable:ShowCutOffName(row) then
      local enter = row:GetScript("OnEnter")
      if enter then enter(row) end
    end
  end)
  hit:SetScript("OnLeave", function()
    if row.UnlockHighlight then row:UnlockHighlight() end
    NS.Compat.HideTooltip()
  end)
  row.charHit = hit

  -- Header left-click toggles collapse. Data rows: shift-left-click links the item to chat;
  -- right-click opens the row action menu.
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnClick", function(self2, button)
    local e = self2.entry
    if not e then return end
    if e.kind == "header" then
      if button == "LeftButton" then BrowserTable:ToggleCollapse(e.key) end
      return
    end
    local link = e.record.itemLink
    if button == "LeftButton" then
      if IsShiftKeyDown() and link and ChatEdit_InsertLink then
        ChatEdit_InsertLink(link)
      end
    elseif button == "RightButton" then
      BrowserTable:ShowRowMenu(self2, e.record)
    end
  end)

  self:LayoutRowCells(row)
  return row
end

-- Width available for columns (row host viewport), with a fallback before first layout.
function BrowserTable:ContentWidth()
  local w = self.rowHost and self.rowHost:GetWidth()
  if not w or w <= 0 then return 780 end
  return w
end

-- Minimum window width that shows every column without truncation: the sum of fixed column
-- widths + gaps + the Item column's minimum + scrollbar gutter + pane margins. Browser uses
-- this as both the default and the minimum window width so columns never overflow.
function BrowserTable:MinFrameWidth()
  local w = 0
  for _, col in ipairs(self.COLUMNS) do
    w = w + (col.flex and ITEM_MIN or col.width) + COL_GAP
  end
  return math.ceil(w + 24 + 12) -- scrollbar gutter + pane left/right margins
end

-- Position each cell by cumulative column widths; the flex column takes the slack.
function BrowserTable:LayoutRowCells(row, rh)
  rh = rh or rowHeight()
  local total = self:ContentWidth()
  local fixed = 0
  for _, col in ipairs(self.COLUMNS) do
    if not col.flex then fixed = fixed + col.width + COL_GAP end
  end
  local flexW = math.max(ITEM_MIN, total - fixed)

  local x = 0
  for _, col in ipairs(self.COLUMNS) do
    local w = col.flex and flexW or col.width
    local fs = row.cells[col.key]
    fs:ClearAllPoints()
    -- The Direction cell gives its first ARROW_SIZE+ARROW_GAP pixels to the direction glyph.
    if col.key == "dir" and row.dirGlyph then
      row.dirGlyph:ClearAllPoints()
      row.dirGlyph:SetPoint("LEFT", row, "LEFT", x, 0)
      row.dirGlyph:SetHeight(rh)
      fs:SetPoint("LEFT", row, "LEFT", x + ARROW_SIZE + ARROW_GAP, 0)
      fs:SetWidth(math.max(1, w - ARROW_SIZE - ARROW_GAP))
    else
      fs:SetPoint("LEFT", row, "LEFT", x, 0)
      fs:SetWidth(w)
    end
    fs:SetHeight(rh)
    if col.icon and row.boundIcon then
      row.boundIcon:ClearAllPoints()
      row.boundIcon:SetPoint("CENTER", row, "LEFT", x + w / 2, 0)
    end
    x = x + w + COL_GAP
  end
end

function BrowserTable:ReleaseAllRows()
  NS.Pool.ReleaseAll(self.rowPool)
end

-- ── Attach + render ──────────────────────────────────────────────────────────────

function BrowserTable:Attach(pane)
  if self.frame then return end
  self.pane = pane

  -- Header row (right inset matches the row host so columns line up with the data cells).
  local header = CreateFrame("Frame", nil, pane)
  header:SetPoint("TOPLEFT", 0, 0)
  header:SetPoint("TOPRIGHT", -24, 0)
  header:SetHeight(HEADER_H)
  self.headerFrame = header
  -- The header band: list.header.bg behind the labels. The labels, the lock and the arrows take list.header.text here, not through the
  -- primitive, so each keeps the call it always made.
  NS.Skin.SortHeaderBar(header)

  -- FauxScrollFrame drives the scrollbar + offset. Pooled rows live in a sibling overlay
  -- (rowHost) aligned with the scroll viewport, so the ScrollFrame never clips them.
  local scroll = CreateFrame("ScrollFrame", nil, pane, "FauxScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2)
  -- Bottom raised 16px so the scrollbar's down-arrow clears the window resize grip.
  scroll:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -24, 16)
  scroll:SetScript("OnVerticalScroll", function(self2, offset)
    FauxScrollFrame_OnVerticalScroll(self2, offset, rowHeight(), function() BrowserTable:Bind() end)
  end)
  scroll:SetScript("OnSizeChanged", function() BrowserTable:Bind() end)
  self.scroll = scroll
  -- The template's bar (its `ScrollBar` parentKey): the skin's thumb and track under every skin, and
  -- the skin's thumb fill where it sets one.
  local bar = rawget(scroll, "ScrollBar")
  if bar then NS.Skin.ScrollBar(bar) end

  local host = CreateFrame("Frame", nil, pane)
  host:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, 0)
  host:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 0, 0)
  self.rowHost = host

  self.rowPool = NS.Pool.New()

  -- Empty-state text.
  local empty = pane:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
  empty:SetPoint("CENTER", scroll, "CENTER", 0, 0)
  NS.Skin.Text(empty, "disabled")
  empty:Hide()
  self.emptyText = empty

  self:BuildHeaderCells()
  self.frame = pane
  self:Refresh()
end

-- Build one header button per column (text label, or a header-colored lock for the icon column).
-- Each shows a tooltip describing the column and sorts by that column on click.
function BrowserTable:MakeHeaderButton(col)
  local btn = CreateFrame("Button", nil, self.headerFrame)
  btn:SetHeight(HEADER_H)
  if col.icon then
    local tex = btn:CreateTexture(nil, "OVERLAY")
    tex:SetSize(LOCK_SIZE, LOCK_SIZE)
    tex:SetPoint("CENTER")
    applyLockTexture(tex)
    -- The header color, like every other column label: the lock IS this column's label.
    tex:SetVertexColor(headerRGB())
    btn.tex = tex
  else
    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    NS.Skin.Font(fs)
    fs:SetPoint("LEFT", 0, 0)
    fs:SetJustifyH(col.align)
    fs:SetText(col.label)
    fs:SetTextColor(headerRGB())
    btn.fs = fs
  end
  -- A column header is a BODY element (standalone-windows' *Terms*): beside the window (AD-92-LH).
  btn:SetScript("OnEnter", function(self2)
    NS.Compat.OwnTooltip(self2)
    local tr, tg, tb = NS.SkinColor("gtip.title")
    GameTooltip:AddLine(col.label ~= "" and col.label or "Bound", tr, tg, tb)
    if col.icon then
      BrowserTable:AddBoundLegend(GameTooltip)
    elseif col.desc then
      local r, g, b = NS.SkinColor("gtip.body")
      GameTooltip:AddLine(col.desc, r, g, b, true)
    end
    GameTooltip:Show()
    NS.Compat.PlaceTooltip(self2)
  end)
  btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  btn:SetScript("OnClick", function() BrowserTable:SetSort(col.key) end)
  return btn
end

-- Repaint the sort arrow: the active column shows ▲/▼ after its label; others show label only.
-- The icon (Bound) header has no label FontString, so it sorts but shows no arrow.
function BrowserTable:UpdateHeaderArrows()
  local header = self.headerFrame
  if not header or not header.buttons then return end
  -- The grouped column shows the group-order arrow; the row-sort column shows the sort arrow.
  local groupedCol = self.groupBy ~= "none" and GROUP_COLUMN[self.groupBy] or nil
  for key, btn in pairs(header.buttons) do
    if btn.fs then
      local col = COLUMN_BY_KEY[key]
      local label = col and col.label or ""
      if key == groupedCol then
        label = label .. (self.groupAsc and ARROW_ASC or ARROW_DESC)
      elseif key == self.sortKey then
        label = label .. (self.sortAsc and ARROW_ASC or ARROW_DESC)
      end
      btn.fs:SetText(label)
    end
  end
end

function BrowserTable:BuildHeaderCells()
  local header = self.headerFrame
  header.buttons = header.buttons or {}
  local total = self:ContentWidth()
  local fixed = 0
  for _, col in ipairs(self.COLUMNS) do
    if not col.flex then fixed = fixed + col.width + COL_GAP end
  end
  local flexW = math.max(ITEM_MIN, total - fixed)

  local x = 0
  for _, col in ipairs(self.COLUMNS) do
    local w = col.flex and flexW or col.width
    local btn = header.buttons[col.key]
    if not btn then
      btn = self:MakeHeaderButton(col)
      header.buttons[col.key] = btn
    end
    btn:ClearAllPoints()
    btn:SetPoint("LEFT", header, "LEFT", x, 0)
    btn:SetWidth(w)
    if btn.fs then btn.fs:SetWidth(w) end
    x = x + w + COL_GAP
  end
  self:UpdateHeaderArrows()
end

-- Pure one-line render summary for the [Table] trace. `filters` names the filters set beyond a fresh view
-- (NS.Browser.FilterWords, DC-9); sortAsc drives the direction word. No frames, no side effects.
function BrowserTable.RenderSummary(matchCount, total, filters, groupBy, sortKey, sortAsc)
  return ("rendered %s/%s rows (group=%s, sort=%s %s, filters=%s)"):format(
    tostring(matchCount), tostring(total), tostring(groupBy or "none"),
    tostring(sortKey), sortAsc and "asc" or "desc", tostring(filters or "none"))
end

-- The quiet-steady-state gate for the [Table] summary (debug-logging-§9), the console's DebugChanged
-- under one key. A repaint that changes nothing -- a coalesced RecordAdded in test mode, a resize, a
-- HistoryChanged that moved no row this view shows -- logs nothing; every real change still lands,
-- because the line is the comparison. Forgotten by the History window's OnShow, so each open logs
-- its render once, and re-armed by the console itself on a Clear or a fresh `debug on`.
local RENDER_KEY = "Table.render"

function BrowserTable.ResetRenderTrace()
  if NS.DebugForget then NS.DebugForget(RENDER_KEY) end
end

-- Recompute the display list and repaint. Safe to call before Attach (no-op).
function BrowserTable:Refresh()
  if not self.frame then return end
  -- Built only when its key moved (BrowserTableGroup.lua, the display-list cache): a reopen, a
  -- re-select, a settings change that moves no filter binds the list it has (PL-R-LootHistory).
  self:EnsureDisplayList()
  self:Bind()
  if NS.State.debug and NS.DebugChanged then
    local total = #(NS.Database:ActiveHistory() or {}) - NS.Browser._goldRows()
    local line = BrowserTable.RenderSummary(
      self.matchCount or 0, total, NS.Browser.FilterWords(self.filter), self.groupBy, self.sortKey, self.sortAsc)
    NS.DebugChanged(RENDER_KEY, "Table", "%s", line)
  end
end

-- Bind the visible slice of the display list onto pooled rows.
function BrowserTable:Bind()
  if not self.frame then return end
  self:BuildHeaderCells()   -- keep header columns aligned with rows across resizes
  local list = self.displayList or {}
  local scroll = self.scroll
  local viewH = scroll:GetHeight()
  -- Read ONCE per bind and threaded through: the slider's onChange re-enters Bind, and a height
  -- that could change between the visible-row count and the row placement would leave the last
  -- row half off the bottom.
  local rh = rowHeight()
  if not viewH or viewH <= 0 then viewH = rh * 20 end
  local numVisible = math.max(1, math.floor(viewH / rh))

  FauxScrollFrame_Update(scroll, #list, numVisible, rh)
  local offset = FauxScrollFrame_GetOffset(scroll)

  self:ReleaseAllRows()
  self.emptyText:SetShown(#list == 0)
  if #list == 0 then
    self.emptyText:SetText(next(self.filter or {}) and "No records match your filters."
      or "No loot recorded yet. Go kill something.")
    return
  end

  -- No manual `pool.active` push here any more: the seam's Acquire is what parks the row on the
  -- active list, and doing it twice would list every visible row twice and hand ReleaseAll a free
  -- list with duplicates on it.
  for i = 1, numVisible do
    local entry = list[offset + i]
    if entry then
      local row = self:AcquireRow()
      row:SetPoint("TOP", self.rowHost, "TOP", 0, -(i - 1) * rh)
      -- Rows are POOLED and outlive a height change: a row built at 18 and handed back out after
      -- the slider moved would still be 18 tall. Re-applied on every bind, which is where every
      -- visible row is touched anyway, so the pool never serves a stale height.
      row:SetHeight(rh)
      self:LayoutRowCells(row, rh)
      self:BindRow(row, entry, offset + i)
    end
  end
end

-- The only painter that SHOWS the row's glyph FontString, and it sets text, color AND shown-state
-- every time: rows are pooled, so a glyph left over from the record that last used this row is the
-- failure mode. A legacy row (no `dir`) reads as a gain through NS.Util.RowDir.
local function paintDirectionCell(fs, r, glyphFS)
  local dir = NS.Util.RowDir(r)
  local cr, cg, cb = NS.LedgerFormat.Color(dir)
  fs:SetTextColor(cr, cg, cb)
  if glyphFS then
    local glyph = C.DirGlyph[dir]
    glyphFS:SetText(glyph or "")
    glyphFS:SetTextColor(cr, cg, cb)
    glyphFS:SetShown(glyph ~= nil)
  end
end

-- The row hover's body, by kind; answers true when it opened the client's item or currency tooltip
-- (the caller then adds the hint lines). A reputation row, like a gold row, has no link: it gets the
-- hand-built amount tooltip, its faction name in sem.info over the standing after the change. An
-- appearance row with no link shows its source's item by id (rep-appearance spec §6.1).
function BrowserTable.ShowRowTooltip(owner, r)
  local kind = NS.Util.RowKind(r)
  if kind == C.Kind.GOLD then
    NS.Compat.ShowAmountTooltip(owner, C.GOLD_TYPE, NS.SkinRGB("sem.gold"), "Amount",
      NS.LedgerFormat.QtyText(r), "Right-click for options")
  elseif kind == C.Kind.REPUTATION then
    NS.Compat.ShowAmountTooltip(owner, r.itemName, NS.SkinRGB("sem.info"), r.itemSubType or "Amount",
      NS.LedgerFormat.QtyText(r), "Right-click for options")
  elseif r.itemLink then
    NS.Compat.OwnTooltip(owner)
    GameTooltip:SetHyperlink(r.itemLink)
    return true
  elseif r.itemID and kind == C.Kind.APPEARANCE and GameTooltip.SetItemByID then
    NS.Compat.OwnTooltip(owner)
    GameTooltip:SetItemByID(r.itemID)
    return true
  elseif r.currencyID and GameTooltip.SetCurrencyByID then
    NS.Compat.OwnTooltip(owner)
    GameTooltip:SetCurrencyByID(r.currencyID)
    return true
  elseif BrowserTable.testMode then
    BrowserTable.ShowSampleTooltip(owner, r)
  end
  return false
end

-- Paint ONE data cell: its text from the column's valueFn, its color from the column's rule.
-- `glyphFS` is the row's direction glyph; the Direction column shows it, and any other column that
-- is handed it hides it, so no column but Direction can ever leave a glyph on screen.
function BrowserTable:PaintCell(fs, colKey, r, glyphFS)
  local col = COLUMN_BY_KEY[colKey]
  if not (fs and col and r) then return end
  fs:SetText(col.valueFn(r))
  if colKey == "dir" then
    paintDirectionCell(fs, r, glyphFS)
    return
  end
  if glyphFS then glyphFS:Hide() end
  if colKey == "item" and NS.Util.RowKind(r) == C.Kind.REPUTATION then
    fs:SetTextColor(NS.SkinColor("sem.info"))   -- rep-appearance spec A9
  elseif colKey == "item" or colKey == "quality" then
    fs:SetTextColor(qualityColor(r.quality))
  elseif colKey == "char" then
    local cf = holderClassFile(r)
    local cr, cg, cb = NS.Compat.ClassColor(cf)
    if cr then fs:SetTextColor(cr, cg, cb) else fs:SetTextColor(NS.SkinColor("text.body")) end
  elseif colKey == "qty" then
    fs:SetTextColor(NS.LedgerFormat.QtyColor(r))
  else
    fs:SetTextColor(NS.SkinColor("text.body"))
  end
end

function BrowserTable:BindRow(row, entry, absIndex)
  row.entry = entry
  row.stripe:SetShown(absIndex % 2 == 0)

  if entry.kind == "header" then
    for _, col in ipairs(self.COLUMNS) do row.cells[col.key]:SetText("") end
    row.boundIcon:Hide()
    row.dirGlyph:Hide()
    row.header:Show()
    -- The disclosure mark: chevron right when collapsed, chevron down when expanded. The catalog
    -- carries `add` (a plus) but no minus, so the Blizzard +/- pair cannot be reproduced in the
    -- shared vocabulary -- and the chevron pair IS that vocabulary for collapsed/expanded, in both
    -- directions, at line height. The +/- textures stay as the degraded rung.
    -- Tinted to the header color the text carries: SetTextColor does not reach an inline texture,
    -- so an untinted chevron reads white in front of a gold label. The count is text.disabled (the
    -- |cff808080 it always was, on Ka0s Default). Both are built at bind time, so they follow the skin.
    local hr, hg, hb = headerRGB()
    local arrow = entry.collapsed
      and NS.IconMarkup("chevron-right", "Interface\\Buttons\\UI-PlusButton-Up", 0, hr, hg, hb)
      or NS.IconMarkup("chevron-down", "Interface\\Buttons\\UI-MinusButton-Up", 0, hr, hg, hb)
    row.header:SetText(arrow .. "  " .. (entry.label or "")
      .. "  " .. (NS.SkinEscape("text.disabled") or "") .. "(" .. (entry.count or 0) .. ")|r")
    return
  end

  row.header:Hide()
  local r = entry.record
  -- (INFERRED rows no longer get a dot before the item name; the row tooltip still notes it.)
  for _, col in ipairs(self.COLUMNS) do
    self:PaintCell(row.cells[col.key], col.key, r, col.key == "dir" and row.dirGlyph or nil)
  end

  -- Bound lock icon (always shown): blue = warbound, white = soulbound, faint gray = unbound.
  local br, bg, bb, ba = boundColor(r.bound)
  row.boundIcon:SetVertexColor(br, bg, bb)
  row.boundIcon:SetAlpha(ba)
  row.boundIcon:Show()
end

-- ── Row context menu (right-click) ───────────────────────────────────────────────
-- A tiny flat-skin popup with per-row actions, in the popup tier (frame-layering-§4: FULLSCREEN_DIALOG,
-- clamped). An outside press dismisses it the way the library's dropdown menu is dismissed: it
-- LISTENS for GLOBAL_MOUSE_DOWN while shown rather than laying a full-screen catcher behind itself.
-- The catcher it had until item 030 sat at FULLSCREEN and swallowed the press that dismissed, so a
-- right-click on a row followed by a click on a filter dropdown opened nothing (LOO-S02), and it tied
-- with the library's FULLSCREEN copy window (LOO-S03). Now one press both closes the menu and reaches
-- what is under the cursor: a press on another row closes it and that row's RightButtonUp opens it
-- there. With no catcher nothing else hides it, so the window's OnHide and the disable ladder call
-- BrowserTable:HideMenu (LOO-S01).
--
-- It stays this addon's own frame, never the library's shared popup menu (Holdings shares it). Its
-- look is the skin's MenuFrame with the `alt` edge: menu.bg under menu.borderAlt, which Ka0s Default
-- keeps at the muted gold this menu always wore (it reads against the world without glaring), the
-- WHITE8X8 box with no insets, call for call the backdrop it drew before. The primitive records the
-- frame, so a skin switch repaints it; its items' hover is recolored by Reskin, their text per open.
local rowMenu
local function EnsureRowMenu()
  if rowMenu then return rowMenu end
  rowMenu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
  rowMenu:SetFrameStrata(C.LAYERS.STRATA.POPUP)
  rowMenu:SetClampedToScreen(true)  -- a right-click near the screen's edge keeps every row on it
  NS.Skin.MenuFrame(rowMenu, { alt = true })
  rowMenu:Hide()
  rowMenu.buttons = {}

  -- A press ON the menu is not outside: the item's OnClick needs the release that follows it.
  -- Registered while shown and dropped on hide, so no handler runs on every press in the game.
  rowMenu:SetScript("OnEvent", function(self, event)
    if event == "GLOBAL_MOUSE_DOWN" and not self:IsMouseOver() then self:Hide() end
  end)
  rowMenu:SetScript("OnHide", function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
  return rowMenu
end

--- Hide the row context menu, if it was ever built. Called beside NS.CloseMenu wherever the window
--- closes (its OnHide, which Escape and B:Hide reach) and by the disable ladder.
function BrowserTable:HideMenu()
  if rowMenu then rowMenu:Hide() end
end

--- The row menu frame, or nil before the first right-click (tests/test_layers.lua reads it).
function BrowserTable:MenuFrame() return rowMenu end
--- Swap the row menu out (tests/test_skin_table.lua builds a fresh one under the paint recorder) and
--- answer the one it replaced.
function BrowserTable:_SwapMenuForTest(m) local old = rowMenu; rowMenu = m; return old end

--- A destructive menu entry's label (Delete here, Forget on Holdings): the text in sem.danger, a
--- function rather than a literal so it follows the skin; |cffff5555 on Ka0s Default.
function BrowserTable.DangerLabel(text) return (NS.SkinEscape("sem.danger") or "") .. text .. "|r" end

-- The History row's context entries, as data (tests/test_browsertable.lua reads them).
-- EVERY LABEL STAYS. A 150px row holds a 14px mark and the words after it, and three of these
-- five are hard to take back -- "which one deletes the row?" must never become a hover question.
-- `clear` for Delete rather than a bin of its own: the debug console already spells "remove this
-- data" that way, and one verb should not have two marks inside one addon.
function BrowserTable:RowMenuItems(record)
  local thing = NS.Ledger and NS.Ledger.RowThingKey and NS.Ledger.RowThingKey(record)
  return {
    { label = "Link to chat", icon = "chat", enabled = record.itemLink ~= nil, fn = function()
        if record.itemLink and ChatEdit_InsertLink then ChatEdit_InsertLink(record.itemLink) end
      end },
    -- Chart this row's item, currency or gold over time (timeline ledger P3, spec §8.2).
    { label = "Show in Timeline", icon = "graph", enabled = thing ~= nil and NS.Timeline ~= nil,
      fn = function() NS.Browser:ShowTimeline(thing) end },
    -- Blacklist this item: stop recording future loots of this id. Point-in-time — the row you
    -- clicked (and other existing rows of the same id) stay in the history; use Delete to remove
    -- them. Manage the list in Settings ▸ General ▸ Filters ▸ Blacklist.
    -- An item row only: an appearance row's itemID is its source's, not loot (rep-appearance §6.1).
    { label = "Blacklist item", icon = "ban",
      enabled = record.itemID ~= nil and NS.Util.RowKind(record) == C.Kind.ITEM, fn = function()
        if NS.Filters and NS.Filters:AddBlacklist(record.itemID) and NS.Format then
          NS.Format("blacklisted %s. Manage on the General page > Filters > Blacklist.",
            record.itemName or ("item " .. tostring(record.itemID)))
        end
      end },
    -- Blacklist this currency: stop recording future loots of this currency id. Point-in-time.
    { label = "Blacklist currency", icon = "ban", enabled = record.currencyID ~= nil, fn = function()
        if NS.Filters and NS.Filters:AddCurrencyBlacklist(record.currencyID) and NS.Format then
          NS.Format("blacklisted %s. Manage on the General page > Filters > Currency blacklist.",
            record.itemName or ("currency " .. tostring(record.currencyID)))
        end
      end },
    { label = BrowserTable.DangerLabel("Delete"), icon = "clear", enabled = true, fn = function()
        if NS.SimBlocks("Delete") then return end
        NS.Database:Delete(function(r) return r == record end) -- fires HistoryChanged
        BrowserTable:Refresh() -- repaint immediately (in case nothing else listens)
      end },
  }
end

-- One flat context menu at `anchor`, from item data ({ label, icon, enabled, fn } each). Shared by
-- the History table and the Holdings tab so the collection has one row-menu look, not two.
function BrowserTable:ShowMenu(anchor, items)
  local m = EnsureRowMenu()
  local MENU_ROW_H, W = 18, 150
  for _, b in ipairs(m.buttons) do b:Hide() end
  for i, item in ipairs(items) do
    local b = m.buttons[i]
    if not b then
      b = CreateFrame("Button", nil, m)
      b:SetHeight(MENU_ROW_H)
      local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      NS.Skin.Font(fs)
      fs:SetPoint("LEFT", 8, 0)
      fs:SetJustifyH("LEFT")
      b.fs = fs
      local hl = b:CreateTexture(nil, "HIGHLIGHT")
      hl:SetAllPoints()
      hl:SetColorTexture(NS.SkinColor("menu.hover"))
      b.hl = hl
      m.buttons[i] = b
    end
    b:SetWidth(W)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", 0, -4 - (i - 1) * MENU_ROW_H)
    -- The mark is a prefix on the label rather than a texture beside it, because these rows are
    -- FontStrings and a nil from the seam then costs nothing: the prefix is simply empty and the
    -- row reads exactly as it did before.
    local mark = item.icon and NS.Icon and NS.Icon(item.icon)
    b.fs:SetText((mark and (NS.Skin.MarkText(mark, 14) .. " ") or "") .. item.label)
    -- The token is kept on the item, so a skin switch with the menu open recolors its text too.
    b.textToken = item.enabled and "menu.text" or "text.disabled"
    b.fs:SetTextColor(NS.SkinColor(b.textToken))
    if item.enabled then
      b:EnableMouse(true)
      b:SetScript("OnClick", function() m:Hide(); item.fn() end)
    else
      b:EnableMouse(false)
      b:SetScript("OnClick", nil)
    end
    b:Show()
  end

  m:SetSize(W, #items * MENU_ROW_H + 8)
  m:ClearAllPoints()
  m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 4, 0)
  m:RegisterEvent("GLOBAL_MOUSE_DOWN")
  m:Show()
end

function BrowserTable:ShowRowMenu(anchor, record)
  self:ShowMenu(anchor, self:RowMenuItems(record))
end

-- ── the skin (LH-03) ─────────────────────────────────────────────────────────────────────────
--
-- What a skin switch repaints that the library's own repaint does not reach. The header band, the
-- scroll bar, the empty line and the row menu's backdrop are recorded frames the library repaints
-- itself; this walk covers what the table colors at build time: the sort-arrow markup (rebuilt),
-- the header labels and lock, every pooled row's stripe, hover and group-header text on the active
-- AND the free list (a parked row comes back in the new skin), and the row menu's item hover and
-- item text (menu.text, or text.disabled on a disabled item; SD-SK-LH.2). The
-- rebind then repaints the cells, the padlocks, the quality text and the chevrons. Fires after the
-- new skin is resolved (NS.Skin.OnLooksChanged); a no-op walk before the table is attached.
local function paintRowChrome(row)
  row.stripe:SetColorTexture(NS.SkinColor("list.stripe"))
  row.hl:SetColorTexture(NS.SkinColor("list.hover"))
  row.header:SetTextColor(headerRGB())
end

function BrowserTable:Reskin()
  buildArrows()
  local header = self.headerFrame
  for _, btn in pairs(header and header.buttons or {}) do
    if btn.tex then btn.tex:SetVertexColor(headerRGB()) end
    if btn.fs then btn.fs:SetTextColor(headerRGB()) end
  end
  local pool = self.rowPool
  if pool then
    for _, row in ipairs(pool.active) do paintRowChrome(row) end
    for _, row in ipairs(pool.free) do paintRowChrome(row) end
  end
  for _, b in ipairs(rowMenu and rowMenu.buttons or {}) do
    b.hl:SetColorTexture(NS.SkinColor("menu.hover"))
    if b.textToken then b.fs:SetTextColor(NS.SkinColor(b.textToken)) end
  end
  if self.frame then self:Bind() end
end

if NS.Skin then NS.Skin.OnLooksChanged(function() BrowserTable:Reskin() end) end
