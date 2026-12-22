-- LibKa0s-TooltipBlock-1.0 -- content written into a tooltip someone else owns: a block of lines
-- added under every item (or currency) tooltip, its separator hairline, its line fonts and the
-- frames hung on its lines, kept across the client's rebuilds and put back when the tooltip clears.
--
-- -- WHY THIS EXISTS ---------------------------------------------------------------------------
--
-- LibKa0s-Tooltip-1.0 places tooltips. Nothing in the library wrote content into a tooltip another
-- owner fills, so Ka0s Item Search (modules/ItemSearchTip.lua, ItemSearchTipFonts.lua,
-- core/CompatSearch.lua) and Ka0s Loot History (modules/HoldingsTipPaint.lua, HoldingsTip.lua,
-- core/CompatTooltip.lua, a port of Item Search's) each carried the same machinery: the post-call
-- install and its secret-safe reads, the per-tooltip mark cleared by OnHide and OnTooltipCleared,
-- the re-entry guard, the anchored one-pixel separator with its claim / mark-stale / next-frame
-- sweep, the font-object swap and restore. This major is that machinery, promoted under
-- library-stack-§7's *What earns promotion* (LibKa0s#124 part 1, LK-124B of Ka0sAddonsCommonTasks
-- docs/2026-11-30-LIBKA0S_ISSUES_112_125; it also answers LibKa0s#116, the separator). A major of its
-- own and not more Tooltip-1.0 members, because Tooltip-1.0 is placement-only with no dependency,
-- and this reads Core's pixel size, the skin's tokens and C_Timer.
--
-- -- THE SURFACE ---------------------------------------------------------------------------------
--
--   Reads (pure, secret-guarded, lib-level):
--     HookType(typeName, fn)   fn(tip, data) for every tooltip of TooltipDataType `typeName`
--     UnhookType(typeName, fn) ("Item", "Currency"; resolved BY NAME, absent where the enum lacks it)
--     ItemID(data), CurrencyID(data), Writable(tip), IsComparison(tip), ShownItemID([tip]),
--     LeftLine(tip, n), RightLine(tip, n), NumLines(tip)
--   Blocks:  NewBlock{ name, owner, onClear, colorOf, perf, perfKey, perfParent } -> block, with
--     block:Guard(fn, ...), block:Marked(tip, key), block:Mark(tip, key), block:Unmark(tip),
--     block:AppendRows(tip, rows, colorOf, n), block:Separator(tip, n, opts),
--     block:LineFont(tip, fs, role, size), block:RestoreFonts(tip), block:Hang(tip, n, region, opts),
--     block:MinWidth(tip, width), block:ResetWidth(tip), block:Repaint(), block:ReleaseAll(),
--     block:Color(token), and the diagnostics block:RuleOf(tip), block:Held(tip), block:Hung(tip).
--   TooltipBlockRoles.lua (paired on this file's minor, LibKa0s#142): several rules per tooltip
--     (block:Rule), the heading band (block:Band), the line-role table (lib.ROLES, lib.SIZES) and
--     block:RoleColor / RoleText / RoleFont / AppendRoles. It reaches this file's private helpers
--     through lib.__parts and joins the clear, the repaint and the stand-down through lib.__ext.
--
-- -- THE RULES EVERY MEMBER OBEYS -----------------------------------------------------------------
--
--   1. AddTooltipPostCall CANNOT BE REMOVED, so a library upgrade could never replace a callback an
--      older copy registered. HookType registers ONE trampoline per data type, ever, and the
--      trampoline dispatches through `lib` at call time to the hook list this minor keeps; a hook is
--      added or removed by swapping that list (copy on write), never by touching the client. Each hook
--      runs under pcall, so one host's error reaches the error handler and the next host still runs.
--      Each host's own stand-down gate stays inside its own hook.
--   2. RE-ENTRY. Pawn's scan tooltip re-enters item post calls (it once overflowed the C stack inside
--      Item Search, R5-DW-00). `block:Guard` is per block, never global: a call that arrives while the
--      same block runs answers false and writes nothing; the busy flag is released before an error
--      is raised again.
--   3. THE HOT PATH. A hovered item tooltip rebuilds about five times a second. A repeat hover
--      allocates nothing here: records are made on a tooltip's (or a font string's) first touch and
--      refilled in place; the separator and hung regions are anchored once and set again only when
--      their line or size moved; a hide on clear is deferred to a next-frame sweep, because hiding on
--      every clear blinked for one frame (Item Search R4-DW-06).
--   4. SECRETS. Only data.id and data.hyperlink are read from post-call data, never a line's text.
--      A value that may be secret (`issecretvalue`, read bare at call time) is never compared,
--      concatenated or indexed; a secret read answers nil. Separators are anchored, never measured.
--   5. SHARED STRINGS. A tooltip line's font strings (`<name>TextLeft<n>`) are the client's, reused
--      by every later tooltip. LineFont never calls SetFont on them: it points the string at a font
--      object of the block's (CreateFont, one per block and role) and puts the string's own object
--      back on the clear. Width and line spacing set on the shared tooltip are reset on the clear.
--      From minor 5 a show puts a held string another addon re-pointed back on its role object
--      (EllesmereUI's tooltip skin re-fonts every line OnShow; TooltipBlockRoles.lua, FU-LK-TIPFONT).
--   6. NEVER A FORBIDDEN TOOLTIP. Every entry that writes asks Writable first (AddLine and
--      AddDoubleLine present, IsForbidden() not true).
--   7. BOTH CLIENTS. Everything is gated on what the client has: TooltipDataProcessor and
--      Enum.TooltipDataType (HookType answers false without them), C_Timer.After (the sweep runs at
--      once without it), CreateFont, SetMinimumWidth, SetCustomLineSpacing, HasScript, each checked
--      at call time. Retail and WoW Forever run the same code.
--
-- Depends on LibStub only. LibKa0s-Core-1.0 (PixelSize) and LibKa0s-Skin-1.0 (Color, IsOwner,
-- OnLooksChanged) are looked up at call time, each optional: without Core a separator is 1 unit
-- tall, without Skin colors come from Ka0s Default's values below. No frames of its own, no events,
-- no SavedVariables, no addon framework.

local MAJOR, MINOR = "LibKa0s-TooltipBlock-1.0", 5
-- Minor 4 (IR-LK-142, LibKa0s#142): the role tokens in DEFAULTS, lib.__parts and lib.__ext for
-- TooltipBlockRoles.lua. Minor 5 (FU-LK-TIPFONT): the role font kept per held string, and watch
-- hooks OnShow too, for TooltipBlockRoles.lua's show reassert.
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

lib.MAJOR, lib.MINOR = MAJOR, MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.TooltipBlock = MINOR

-- The separator's defaults (both hosts' values): the white square, 8 units in from each edge, the
-- skin's `divider` (each host's own rule token follows it).
lib.RULE_TEXTURE = "Interface\\Buttons\\WHITE8X8"
lib.RULE_INSET = 8
lib.RULE_TOKEN = "divider"

-- The skin owner a block with no owner reads its tokens as: an unregistered owner reads Ka0s Default.
local NO_OWNER = MAJOR

-- Ka0s Default's values for the tokens a block reads (SkinDefs.lua), for a client without the Skin
-- major. Three or four components; read only, never handed out.
local DEFAULTS = {
  ["gtip.title"] = { 1, 0.82, 0, 1 }, ["gtip.body"] = { 0.9, 0.9, 0.9, 1 },
  ["gtip.value"] = { 1, 1, 1, 1 }, ["gtip.muted"] = { 0.5, 0.5, 0.5, 1 },
  ["gtip.line"] = { 1, 0.82, 0, 1 }, ["divider"] = { 0.24, 0.24, 0.27, 0.85 },
  -- The role table's tokens (TooltipBlockRoles.lua, minor 4).
  ["gtip.subtle"] = { 0.7, 0.7, 0.7, 1 }, ["gtip.footer"] = { 0.6, 0.6, 0.6, 1 },
  ["gtip.emphasis"] = { 1, 1, 0, 1 }, ["sem.info"] = { 0.3, 0.8, 1, 1 },
  ["list.header.bg"] = { 0, 0, 0, 0.35 },
}

-- State kept across a minor upgrade: the trampolines the client holds, the hook lists they dispatch
-- to, every block by name, and the tooltips whose clear is hooked.
lib.__trampolines = lib.__trampolines or {}
lib.__hooks = lib.__hooks or {}
lib.__blocks = lib.__blocks or {}
lib.__watched = lib.__watched or setmetatable({}, { __mode = "k" })
lib.__blockMeta = lib.__blockMeta or {}
-- The secondary files' share of the clear, the repaint and the stand-down: fields clear(b, tip),
-- repaint(b) and release(b), each set by the file that owns that state (TooltipBlockRoles.lua).
lib.__ext = lib.__ext or {}

-- ── the plain-value guards ───────────────────────────────────────────────────────────────────

local function isSecret(v)
  local fn = issecretvalue
  return type(fn) == "function" and fn(v) == true
end

local function plainTable(v)
  if isSecret(v) or type(v) ~= "table" then return nil end
  return v
end

local function plainNumber(v)
  if isSecret(v) or type(v) ~= "number" then return nil end
  return v
end

local function plainPositive(v)
  v = plainNumber(v)
  if v and v > 0 then return v end
  return nil
end

local function plainText(v)
  if isSecret(v) or type(v) ~= "string" or v == "" then return nil end
  return v
end

local function report(err)
  if type(geterrorhandler) == "function" then
    local handler = geterrorhandler()
    if type(handler) == "function" then handler(err) end
  end
end

-- ── reads ────────────────────────────────────────────────────────────────────────────────────

-- TooltipDataProcessor.AddTooltipPostCall and the data type `typeName` names, or nil.
local function postCallTarget(typeName)
  local tdp, types = TooltipDataProcessor, Enum and plainTable(Enum) and Enum.TooltipDataType
  if not (plainTable(tdp) and plainTable(types) and plainText(typeName)) then return nil end
  if type(tdp.AddTooltipPostCall) ~= "function" then return nil end
  local kind = plainNumber(types[typeName])
  return kind and tdp.AddTooltipPostCall, kind
end

--- The one dispatcher every trampoline calls (rule 1): each hook of `typeName` in order, each under
--- pcall. Internal; replaced by a newer minor, which the trampolines reach at call time.
function lib.__dispatch(typeName, tip, data)
  local list = lib.__hooks[typeName]
  if not list then return end
  for i = 1, #list do
    local ok, err = pcall(list[i], tip, data)
    if not ok then report(err) end
  end
end

local function makeTrampoline(typeName)
  return function(tip, data)
    local d = lib.__dispatch
    if d then d(typeName, tip, data) end
  end
end

-- A copy of `list` with `fn` added (absent before) or removed: the dispatcher's list is never
-- written in place, so a hook that unhooks itself mid-dispatch does not skip its neighbor.
local function withHook(list, fn, add)
  local out = {}
  for i = 1, #(list or out) do
    if list[i] ~= fn then out[#out + 1] = list[i] end
  end
  if add then out[#out + 1] = fn end
  return out
end

--- Call fn(tip, data) for every tooltip of data type `typeName` ("Item", "Currency"), resolved by
--- name in Enum.TooltipDataType. The client's post call is registered once per type for the
--- session, a trampoline dispatching to this major's hook list, so hooking the same fn twice keeps
--- one entry and UnhookType removes it. False without TooltipDataProcessor, without the type on this
--- client, or for a fn that is not a function.
--- @return boolean
function lib.HookType(typeName, fn)
  if type(fn) ~= "function" then return false end
  if not lib.__trampolines[typeName] then
    local add, kind = postCallTarget(typeName)
    if not add then return false end
    add(kind, makeTrampoline(typeName))
    lib.__trampolines[typeName] = true
  end
  lib.__hooks[typeName] = withHook(lib.__hooks[typeName], fn, true)
  return true
end

--- Stop calling fn for `typeName` (the client's trampoline stays; it then calls nothing for fn).
--- @return boolean  true when fn was hooked
function lib.UnhookType(typeName, fn)
  local list = lib.__hooks[typeName]
  if not list then return false end
  for i = 1, #list do
    if list[i] == fn then
      lib.__hooks[typeName] = withHook(list, fn, false)
      return true
    end
  end
  return false
end

-- The id post-call data names: data.id, else the id `pattern` captures in data.hyperlink. Only those
-- two fields are read (rule 4).
local function dataID(data, pattern)
  data = plainTable(data)
  if not data then return nil end
  local id = plainPositive(data.id)
  if id then return id end
  local link = plainText(data.hyperlink)
  return link and plainPositive(tonumber(link:match(pattern))) or nil
end

--- The item a post call's data names: data.id, else the id in data.hyperlink ("item:(%d+)"). nil for
--- a secret, a non-table, or a missing or non-positive id.
--- @return number|nil
function lib.ItemID(data) return dataID(data, "item:(%d+)") end

--- The currency a post call's data names: data.id, else the id in data.hyperlink ("currency:(%d+)").
--- @return number|nil
function lib.CurrencyID(data) return dataID(data, "currency:(%d+)") end

--- A table with AddLine and AddDoubleLine whose IsForbidden() is not true (rule 6).
--- @return boolean
function lib.Writable(tip)
  if not plainTable(tip) then return false end
  if type(tip.AddLine) ~= "function" or type(tip.AddDoubleLine) ~= "function" then return false end
  if type(tip.IsForbidden) == "function" and tip:IsForbidden() == true then return false end
  return true
end
local writable = lib.Writable

--- ShoppingTooltip1/2 and ItemRefShoppingTooltip1/2, by frame name ("ShoppingTooltip%d$"); false for
--- an unnamed or secret-named tooltip.
--- @return boolean
function lib.IsComparison(tip)
  if not (plainTable(tip) and type(tip.GetName) == "function") then return false end
  local name = plainText(tip:GetName())
  return name ~= nil and name:find("ShoppingTooltip%d$") ~= nil
end

-- The item a tooltip's GetItem link names, or nil.
local function itemFromLink(tip)
  if type(tip.GetItem) ~= "function" then return nil end
  local _, link = tip:GetItem()
  link = plainText(link)
  return link and plainPositive(tonumber(link:match("item:(%d+)"))) or nil
end

-- The item a tooltip's own data names (GetTooltipData), only when that data is an Item.
local function itemFromData(tip)
  if type(tip.GetTooltipData) ~= "function" then return nil end
  local data = plainTable(tip:GetTooltipData())
  local types = Enum and plainTable(Enum) and plainTable(Enum.TooltipDataType)
  local itemType = types and plainNumber(types.Item)
  if not (data and itemType and plainNumber(data.type) == itemType) then return nil end
  return lib.ItemID(data)
end

local function shownItemOf(tip)
  if not plainTable(tip) then return nil end
  if type(tip.IsForbidden) == "function" and tip:IsForbidden() == true then return nil end
  if type(tip.IsShown) ~= "function" or tip:IsShown() ~= true then return nil end
  return itemFromLink(tip) or itemFromData(tip)
end

--- The item on a shown tooltip: `tip` alone when given, else the first of GameTooltip,
--- ItemRefTooltip, ShoppingTooltip1 and ShoppingTooltip2 that is shown and names one (each global
--- read bare at call time). Never reads a line's text; nil for a hidden, forbidden or non-item
--- tooltip, or a secret.
--- @return number|nil
function lib.ShownItemID(tip)
  if tip ~= nil then return shownItemOf(tip) end
  return shownItemOf(GameTooltip) or shownItemOf(ItemRefTooltip) or shownItemOf(ShoppingTooltip1)
    or shownItemOf(ShoppingTooltip2)
end

local function lineOf(tip, n, side)
  if not writable(tip) or type(tip.GetName) ~= "function" or not plainPositive(n) then return nil end
  local name = plainText(tip:GetName())
  if not name then return nil end
  local fs = _G[name .. side .. n]
  return type(fs) == "table" and fs or nil
end

--- The left font string of `tip`'s line `n` (the client's `<name>TextLeft<n>`, read at call time);
--- nil for an unnamed, secret-named or forbidden tooltip, or a line it lacks.
--- @return table|nil
function lib.LeftLine(tip, n) return lineOf(tip, n, "TextLeft") end

--- The right font string of `tip`'s line `n` (`<name>TextRight<n>`), the same guards.
--- @return table|nil
function lib.RightLine(tip, n) return lineOf(tip, n, "TextRight") end

--- `tip:NumLines()` as a plain number; nil when it is secret, missing, or the tooltip is forbidden.
--- @return number|nil
function lib.NumLines(tip)
  if not writable(tip) or type(tip.NumLines) ~= "function" then return nil end
  return plainNumber(tip:NumLines())
end

--- A font string's (or font object's) face, size and flags when it has a plain font; nil for a
--- secret or none. Flags that are not a plain string read "". Internal (the tests read it).
function lib.__PlainFont(fs)
  if not (type(fs) == "table" and type(fs.GetFont) == "function") then return nil end
  local face, size, flags = fs:GetFont()
  if isSecret(face) or isSecret(size) or type(face) ~= "string" or type(size) ~= "number" then return nil end
  if isSecret(flags) or type(flags) ~= "string" then flags = "" end
  return face, size, flags
end
local plainFont = lib.__PlainFont

-- ── the block ────────────────────────────────────────────────────────────────────────────────

local B = {}   -- this minor's block methods; lib.__blockMeta.__index points here

local function weak() return setmetatable({}, { __mode = "k" }) end

--- The block named `spec.name` (one per name: a second NewBlock of a name answers the same block,
--- with the spec's other fields taken over). `spec`:
---   name     string, required: the block's key, and part of its font objects' global names.
---            Name it after the addon ("LootHistory.Holdings"); two addons sharing one collide.
---   owner    the skin owner its tokens are read as (an unregistered owner reads Ka0s Default).
---   onClear  fn(tip), called once when a tooltip the block marked hides or clears, after the
---            block's own state on it was put back (under pcall).
---   colorOf  fn(token) -> r, g, b, a: the block's colors in place of the skin's.
---   perf     a table with `.on` and `.Note(key, ms, parentKey)` (a host's Perf facade): Guard
---            brackets its call while `perf.on` is true. perfKey: the bucket, "tooltipBlock" by
---            default. perfParent (minor 3): the bucket the call runs inside, passed as Note's third
---            argument; absent, `false`, Perf's "observed at top level" (PF-LK-02), so the capture
---            observes the bucket's placement. A two-argument facade Note ignores it. The default
---            is a claim the library cannot check: a host whose Guard can be reached from inside one
---            of its own brackets (a scan tooltip filled in a bag-scan bucket) MUST name perfParent.
--- @return table block
function lib.NewBlock(spec)
  if type(spec) ~= "table" or type(spec.name) ~= "string" or spec.name == "" then
    error(MAJOR .. ": NewBlock needs { name = <string> }", 2)
  end
  local b = lib.__blocks[spec.name]
  if not b then
    b = {
      name = spec.name, busy = false, marks = weak(), rules = weak(), held = weak(), hung = weak(),
      widened = weak(), fonts = {},
    }
    lib.__blocks[spec.name] = b
  end
  b.owner, b.onClear, b.colorOf = spec.owner, spec.onClear, spec.colorOf
  if spec.perfParent ~= nil and spec.perfParent ~= false and type(spec.perfParent) ~= "string" then
    error(MAJOR .. ": NewBlock's perfParent must be a bucket key (a string) or false", 2)
  end
  b.perf, b.perfKey, b.perfParent = spec.perf, spec.perfKey or "tooltipBlock", spec.perfParent or false
  return setmetatable(b, lib.__blockMeta)
end

--- Run fn(...) unless this block is already running one (rule 2): answers fn's first result, or
--- false for a call that arrived while the block was busy. The busy flag is released before an error
--- is raised again. With `perf` and `perf.on`, the call is bracketed into
--- perf.Note(perfKey, ms, perfParent), perfParent `false` (top level) unless the spec named one.
function B:Guard(fn, ...)
  if self.busy then return false end
  local perf = self.perf
  local t0 = perf and perf.on and type(debugprofilestop) == "function" and debugprofilestop()
  self.busy = true
  local ok, res = pcall(fn, ...)
  self.busy = false
  if t0 and type(perf.Note) == "function" then
    perf.Note(self.perfKey, debugprofilestop() - t0, self.perfParent or false)
  end
  if not ok then error(res, 0) end
  return res
end

--- The block's color for `token` as r, g, b, a: its colorOf, else the skin's (as its owner), else
--- Ka0s Default's values above; nil for a token none of them has.
function B:Color(token)
  if self.colorOf then return self.colorOf(token) end
  local Skin = LibStub and LibStub("LibKa0s-Skin-1.0", true)
  if Skin and type(Skin.Color) == "function" then
    local r, g, b, a = Skin:Color(self.owner or NO_OWNER, token)
    if type(r) == "number" then return r, g, b, a end
  end
  local c = DEFAULTS[token]
  if c then return c[1], c[2], c[3], c[4] or 1 end
  return nil
end

-- ── the clear (rule 3) ───────────────────────────────────────────────────────────────────────

-- The hook every watched tooltip's OnHide and OnTooltipCleared run, kept from the first minor that
-- made it and reaching this minor's __clearTip at call time. OnShow's (minor 5) reaches __showTip.
lib.__onTipClear = lib.__onTipClear or function(tip)
  local f = lib.__clearTip
  if f then f(tip) end
end
lib.__onTipShow = lib.__onTipShow or function(tip)
  local f = lib.__showTip
  if f then f(tip) end
end
lib.__showWatched = lib.__showWatched or setmetatable({}, { __mode = "k" })

-- Hook `tip`'s OnHide, and its OnTooltipCleared where HasScript says it has one, once per tooltip
-- across every block and minor; and its OnShow once (minor 5, kept apart so an older minor's
-- watched tooltip takes it too).
local function watch(tip)
  if type(tip.HookScript) ~= "function" then return end
  if not lib.__showWatched[tip] then
    lib.__showWatched[tip] = true
    tip:HookScript("OnShow", lib.__onTipShow)
  end
  if lib.__watched[tip] then return end
  lib.__watched[tip] = true
  tip:HookScript("OnHide", lib.__onTipClear)
  if type(tip.HasScript) == "function" and tip:HasScript("OnTooltipCleared") then
    tip:HookScript("OnTooltipCleared", lib.__onTipClear)
  end
end

-- A kept record `st` (a separator or a tooltip's hung regions): `stale` set on the clear, the sweep
-- armed for the next frame, `hide(st)` run by the sweep unless a refill claimed it again. `hide`
-- answers the line the record still holds (a hung record a refill partly claimed again keeps its
-- line, so the next clear sweeps it once more), or nil when nothing is left shown.
local function keep(st, hide)
  st.hide, st.stale, st.sweeping = hide, false, false
  st.sweep = function()
    st.sweeping = false
    if st.stale then
      st.stale = false
      local line = st.line
      st.line = nil
      st.line = hide(st, line)
    end
  end
  return st
end

local function markStale(st)
  if not (st and st.line) then return end
  st.stale = true
  if st.sweeping then return end
  local timer = C_Timer
  if type(timer) == "table" and type(timer.After) == "function" then
    st.sweeping = true
    timer.After(0, st.sweep)
  else
    st.sweep()
  end
end

local function dropKept(st)
  if not st then return end
  st.line, st.stale = nil, false
  st.hide(st)
end

local function restoreFonts(b, tip)
  local st = b.held[tip]
  if not st or st.n == 0 then return end
  for k = 1, st.n do
    local fs = st.fs[k]
    fs:SetFontObject(st.obj[k])
    st.at[fs], st.fs[k], st.obj[k] = nil, nil, nil
    if st.role then st.role[k] = nil end
  end
  st.n = 0
end

local staleHung   -- the hung regions' clear, defined with Hang below

local function resetWidth(b, tip)
  b.widened[tip] = nil
  if type(tip.SetMinimumWidth) == "function" then tip:SetMinimumWidth(0) end
  if type(tip.SetCustomLineSpacing) == "function" then tip:SetCustomLineSpacing(0) end
end

--- One tooltip's hide or clear, for every block: its mark goes, its fonts are put back, its width
--- reset where the block widened it, its separator and hung regions marked stale for the next
--- frame's sweep, then the block's onClear when it had marked the tooltip. Internal.
function lib.__clearTip(tip)
  if not writable(tip) then return end
  for _, b in pairs(lib.__blocks) do
    local had = b.marks[tip] ~= nil
    b.marks[tip] = nil
    restoreFonts(b, tip)
    if b.widened[tip] then resetWidth(b, tip) end
    markStale(b.rules[tip])
    staleHung(b.hung[tip])
    if lib.__ext.clear then lib.__ext.clear(b, tip) end
    if had and b.onClear then
      local ok, err = pcall(b.onClear, tip)
      if not ok then report(err) end
    end
  end
end

--- True while `tip` carries this block's mark `key` (set by Mark since the tooltip's last clear).
--- @return boolean
function B:Marked(tip, key)
  return key ~= nil and self.marks[tip] == key
end

--- Mark `tip` with `key` (an item id, say) until it hides or clears; the clear hook is installed on
--- the tooltip's first mark (rule 3). Nothing for a forbidden tooltip or a nil key.
--- @return boolean
function B:Mark(tip, key)
  if key == nil or not writable(tip) then return false end
  self.marks[tip] = key
  watch(tip)
  return true
end

--- Drop `tip`'s mark now (onClear is not called).
function B:Unmark(tip)
  if tip ~= nil then self.marks[tip] = nil end
end

-- ── painters: rows ───────────────────────────────────────────────────────────────────────────

local function rowLeft(b, row, colorOf)
  if row.lr then return row.lr, row.lg, row.lb end
  if colorOf then return colorOf(row.lt or "gtip.body") end
  return b:Color(row.lt or "gtip.body")
end

local function rowRight(b, row, colorOf)
  if row.rr then return row.rr, row.rg, row.rb end
  if colorOf then return colorOf(row.rt or "gtip.value") end
  return b:Color(row.rt or "gtip.value")
end

--- Append rows to a tooltip someone else owns. Never SetOwner, never a placement, never Show: inside
--- a post call the client shows the tooltip once every post call has run (showing it mid-fill sized
--- it before later post calls added theirs, Item Search R4-DW-06); outside one, the caller shows it.
--- rows[i] = { left, right, lt, lr, lg, lb, rt, rr, rg, rb, wrap }: a row with no `right` is
--- AddLine(left, r, g, b, wrap), otherwise AddDoubleLine; `lr/lg/lb` (`rr/rg/rb`) a meaning color
--- the caller read, else token `lt` (`rt`), default `gtip.body` (`gtip.value`), through `colorOf`,
--- else the block's Color. A row whose `left` is nil is skipped. `n`: paint only the first n entries
--- (rows a reused scratch array).
--- @return number|boolean  the line index the first row took; true when rows were written but
---   NumLines was not a plain number (no index is guessed); false for a forbidden tooltip or no rows
function B:AppendRows(tip, rows, colorOf, n)
  if not (writable(tip) and type(rows) == "table") then return false end
  local before = lib.NumLines(tip)
  for i = 1, tonumber(n) or #rows do
    local row = rows[i]
    if type(row) == "table" and row.left ~= nil then
      local lr, lg, lb = rowLeft(self, row, colorOf)
      if row.right == nil then
        tip:AddLine(row.left, lr, lg, lb, row.wrap)
      else
        local rr, rg, rb = rowRight(self, row, colorOf)
        tip:AddDoubleLine(row.left, row.right, lr, lg, lb, rr, rg, rb)
      end
    end
  end
  return before and before + 1 or true
end

-- ── painters: the separator ──────────────────────────────────────────────────────────────────

local function snapped(tex)
  if type(tex.SetSnapToPixelGrid) == "function" then tex:SetSnapToPixelGrid(true) end
  if type(tex.SetTexelSnappingBias) == "function" then tex:SetTexelSnappingBias(0) end
end

-- One physical pixel in `tip`'s units: Core's PixelSize (LK-117), its __PixelSize alias on an older
-- Core, 1 without either.
local function onePixel(tip)
  local core = LibStub and LibStub("LibKa0s-Core-1.0", true)
  local fn = core and (core.PixelSize or core.__PixelSize)
  local px = type(fn) == "function" and fn(tip, 1) or nil
  if type(px) ~= "number" or px <= 0 then return 1 end
  return px
end

local function paintRule(b, st)
  local r, g, bl, a = b:Color(st.token)
  if type(r) == "number" then st.tex:SetVertexColor(r, g, bl, a or 1) end
end

-- An invisible texture of the tooltip's own, there only to carry an anchor.
local function edgeOf(tip, texture)
  local e = tip:CreateTexture(nil, "BACKGROUND")
  if type(e) ~= "table" then return nil end
  e:SetTexture(texture)
  if type(e.SetAlpha) == "function" then e:SetAlpha(0) end
  return e
end

-- Hang the edges from line `n`: the left edge from the tooltip's top left to the line's left middle,
-- the right edge from the top right to the same point; the rule hangs from their bottom corners.
local function anchorRule(tip, st, n)
  if st.anchored == n then return true end
  local fs = lib.LeftLine(tip, n)
  if not fs then return false end
  st.edgeL:ClearAllPoints()
  st.edgeL:SetPoint("TOPLEFT", tip, "TOPLEFT", 0, 0)
  st.edgeL:SetPoint("BOTTOMRIGHT", fs, "LEFT", 0, 0)
  st.edgeR:ClearAllPoints()
  st.edgeR:SetPoint("TOPRIGHT", tip, "TOPRIGHT", 0, 0)
  st.edgeR:SetPoint("BOTTOMLEFT", fs, "LEFT", 0, 0)
  st.anchored = n
  return true
end

local function insetRule(st, inset)
  st.tex:ClearAllPoints()
  st.tex:SetPoint("TOPLEFT", st.edgeL, "BOTTOMLEFT", inset, 0)
  st.tex:SetPoint("TOPRIGHT", st.edgeR, "BOTTOMRIGHT", -inset, 0)
  st.inset = inset
end

local function hideRule(st) st.tex:Hide() end

-- The skin listener a block registers once its owner is a skin owner: every separator repainted.
local function hookLooks(b)
  if b.looksHooked or not b.owner then return end
  local Skin = LibStub and LibStub("LibKa0s-Skin-1.0", true)
  if not (Skin and type(Skin.IsOwner) == "function" and type(Skin.OnLooksChanged) == "function") then return end
  if not Skin:IsOwner(b.owner) then return end
  local name = b.name
  Skin:OnLooksChanged(b.owner, function()
    local blk = lib.__blocks[name]
    if blk then blk:Repaint() end
  end)
  b.looksHooked = true
end

-- The block's separator on `tip`, made on its first claim: the rule (pixel snapped) and its two
-- invisible edges. Nil for a tooltip that makes no texture.
local function ruleOf(b, tip, texture)
  local st = b.rules[tip]
  if st then return st end
  if type(tip.CreateTexture) ~= "function" then return nil end
  local edgeL, edgeR = edgeOf(tip, texture), edgeOf(tip, texture)
  local tex = tip:CreateTexture(nil, "ARTWORK")
  if not (edgeL and edgeR and type(tex) == "table") then return nil end
  tex:SetTexture(texture)
  snapped(tex)
  tex:Hide()
  st = keep({ tex = tex, edgeL = edgeL, edgeR = edgeR, texture = texture }, hideRule)
  b.rules[tip] = st
  hookLooks(b)
  return st
end

--- Claim the block's separator on `tip` for line `n` (the block's spacer line): a hairline one
--- physical pixel tall (Core's PixelSize), `opts.inset` (lib.RULE_INSET) in from each edge, the
--- texture `opts.texture` (lib.RULE_TEXTURE) tinted token `opts.token` (lib.RULE_TOKEN), hung by
--- anchors from the line's left font string, never measured. Each part is set again only when it
--- moved, so a repeat hover sets nothing; pass one constant opts table. The tooltip's clear marks it
--- stale and the next frame's sweep hides it unless a refill claims it again; a skin change repaints
--- it. `n` not a number drops it now (the host's separator switched off).
--- @return boolean  shown
function B:Separator(tip, n, opts)
  if not writable(tip) then return false end
  if not plainPositive(n) then dropKept(self.rules[tip]); return false end
  local texture = opts and opts.texture or lib.RULE_TEXTURE
  local st = ruleOf(self, tip, texture)
  if not st then return false end
  if st.texture ~= texture then
    st.tex:SetTexture(texture); st.texture = texture
  end
  local token = opts and opts.token or lib.RULE_TOKEN
  if st.token ~= token then st.token = token; paintRule(self, st) end
  local inset = opts and tonumber(opts.inset) or lib.RULE_INSET
  if st.inset ~= inset then insetRule(st, inset) end
  st.stale = false
  if not anchorRule(tip, st, n) then st.line = nil; st.tex:Hide(); return false end
  local px = onePixel(tip)
  if px ~= st.px then st.tex:SetHeight(px); st.px = px end
  st.line = n
  st.tex:Show()
  watch(tip)
  return true
end

--- Paint every separator this block made again in its token now (a skin change runs it for a block
--- whose owner is a skin owner; a host can call it from its own looks listener).
function B:Repaint()
  for _, st in pairs(self.rules) do paintRule(self, st) end
  if lib.__ext.repaint then lib.__ext.repaint(self) end
end

--- The block's separator texture on `tip`, or nil before its first claim (tests and diagnostics).
--- @return table|nil
function B:RuleOf(tip)
  local st = self.rules[tip]
  return st and st.tex or nil
end

-- ── painters: line fonts ─────────────────────────────────────────────────────────────────────

-- A font object's look beyond its font, onto `obj`: shadow and justification, where both answer.
local function copyLook(obj, base)
  if type(base.GetShadowOffset) == "function" and type(obj.SetShadowOffset) == "function" then
    obj:SetShadowOffset(base:GetShadowOffset())
  end
  if type(base.GetShadowColor) == "function" and type(obj.SetShadowColor) == "function" then
    obj:SetShadowColor(base:GetShadowColor())
  end
  if type(base.GetJustifyH) == "function" and type(obj.SetJustifyH) == "function" then
    obj:SetJustifyH(base:GetJustifyH())
  end
end

local function globalPart(s) return (tostring(s):gsub("[^%w]", "")) end

-- The block's font record for `role`: its object made once with CreateFont (false while the client
-- makes none), and the face, size, flags and base it was last painted from.
local function roleOf(b, role)
  local rec = b.fonts[role]
  if rec then return rec end
  local obj = type(CreateFont) == "function"
    and CreateFont("LibKa0sTipBlock" .. globalPart(b.name) .. globalPart(role) .. "Font") or nil
  if type(obj) ~= "table" or type(obj.SetFont) ~= "function" then obj = false end
  rec = { obj = obj }
  b.fonts[role] = rec
  return rec
end

local function isRoleFont(b, obj)
  for _, rec in pairs(b.fonts) do
    if rec.obj == obj then return true end
  end
  return false
end

-- The font object `obj` (the one `fs` is drawn in, read once by the caller), when the block may take
-- the string: a plain font that is its object's own (no explicit font someone else set), and not one
-- of the block's role fonts. Answers the object and its face, size and flags, each font read once.
local function ownObject(b, fs, obj)
  if not obj or isRoleFont(b, obj) then return nil end
  local face, size, flags = plainFont(fs)
  if not face then return nil end
  local f, s, fl = plainFont(obj)
  if f ~= face or s ~= size or fl ~= flags then return nil end
  return obj, face, size, flags
end

-- `size` for a string whose own object's size is `own`: a number as given, a function of `own`.
local function targetSize(size, own)
  if type(size) == "number" then return size end
  if type(size) ~= "function" then return nil end
  local s = size(own)
  return type(s) == "number" and s > 0 and s or nil
end

-- `rec`'s object at `size` in `base`'s face, flags, shadow and justification (face and flags read
-- once by the caller), painted only when one of them (or base itself) moved; nil when the client
-- makes no font object.
local function paintRole(rec, size, base, face, flags)
  local obj = rec.obj
  if not obj then return nil end
  if rec.base ~= base then copyLook(obj, base); rec.face = nil end
  if rec.face ~= face or rec.size ~= size or rec.flags ~= flags then
    obj:SetFont(face, size, flags)
    rec.face, rec.size, rec.flags = face, size, flags
  end
  rec.base = base
  return obj
end

-- A font string LineFont may draw: a table that both sets and reads its font object.
local function fontable(fs)
  return type(fs) == "table" and type(fs.SetFontObject) == "function"
    and type(fs.GetFontObject) == "function"
end

-- Record `fs` (first touched since the clear), its own object `base` and the role object `obj` it was
-- given on `tip`'s held list, so the clear (or RestoreFonts) puts it back and a show reasserts `obj`.
local function holdString(b, tip, fs, base, obj)
  local st = b.held[tip]
  if not st then
    st = { n = 0, at = {}, fs = {}, obj = {}, role = {} }
    b.held[tip] = st
  end
  local k = st.n + 1
  st.n = k
  st.at[fs], st.fs[k], st.obj[k] = k, fs, base
  st.role = st.role or {}   -- a list an older minor made
  st.role[k] = obj
end

--- Draw font string `fs` (a line the block wrote on `tip`; LeftLine / RightLine) in the block's font
--- object for `role` at `size` points (a number, or fn(ownSize) -> size, from the size of the object
--- the string came in), in that object's face, flags, shadow and justification. Never SetFont on the
--- string (rule 5): the string's own object is recorded on its first touch since the clear and put
--- back by the clear (or RestoreFonts). Left alone: a string already at the size, one with no plain
--- font (or a secret one), no font object, or a font that is not its object's (someone else's
--- explicit font). One size per role at a time: the role's object is shared by every tooltip.
--- @return boolean  drawn in the role font
function B:LineFont(tip, fs, role, size)
  if not (writable(tip) and fontable(fs)) then return false end
  local st = self.held[tip]
  local k = st and st.at[fs]
  -- Each font is read once per call (LIB-IS-43): a first touch reads the string's object, the
  -- string's font and that object's font; a warm refill reads the held object's font and the
  -- string's object, and nothing else.
  local base, face, own, flags, cur
  if k then
    base = st.obj[k]
    face, own, flags = plainFont(base)
  else
    cur = fs:GetFontObject()
    base, face, own, flags = ownObject(self, fs, cur)
  end
  if not (base and face) then return false end
  local px = targetSize(size, own)
  if not px then return false end
  if not k and own == px then return false end
  local obj = paintRole(roleOf(self, role or "body"), px, base, face, flags)
  if not obj then return false end
  if k then
    if st.role then st.role[k] = obj end
    cur = fs:GetFontObject()
  else
    holdString(self, tip, fs, base, obj)
  end
  if cur ~= obj then fs:SetFontObject(obj) end
  watch(tip)
  return true
end

--- Point every font string the block drew on `tip` since its last clear back at its own font object,
--- and nothing more. The clear does it on its own.
function B:RestoreFonts(tip)
  if writable(tip) then restoreFonts(self, tip) end
end

--- How many of `tip`'s font strings the block holds changed now (tests and diagnostics).
--- @return number
function B:Held(tip)
  local st = self.held[tip]
  return st and st.n or 0
end

-- ── painters: hung regions and the width ─────────────────────────────────────────────────────

-- The sweep: every unclaimed region hidden; answers `line` (kept) while a refill still claims one.
local function hideHung(st, line)
  local held = false
  for i = 1, st.n do
    local region = st.list[i]
    if st.claimed[region] then held = true else region:Hide() end
  end
  if held then return line end
  return nil
end

-- The block's hung regions on `tip`: a kept record whose `claimed[region]` the clear sets false
-- (staleHung) and a refill's Hang sets true again; the sweep hides the regions still unclaimed.
local function hungOf(b, tip)
  local st = b.hung[tip]
  if st then return st end
  st = keep({ n = 0, list = {}, index = {}, claimed = {}, to = {}, pt = {}, rp = {}, x = {}, y = {} }, hideHung)
  b.hung[tip] = st
  return st
end

staleHung = function(st)
  if not (st and st.line) then return end
  for i = 1, st.n do st.claimed[st.list[i]] = false end
  markStale(st)
end

local NO_OPTS = {}

-- Anchor `region` on `fs` at Hang's point, relPoint and offsets, only when one of them moved.
local function anchorHung(st, region, fs, opts)
  local point = opts.point or "LEFT"
  local relPoint = opts.relPoint or point
  local x, y = tonumber(opts.x) or 0, tonumber(opts.y) or 0
  if st.to[region] == fs and st.pt[region] == point and st.rp[region] == relPoint
    and st.x[region] == x and st.y[region] == y then return end
  if type(region.ClearAllPoints) == "function" then region:ClearAllPoints() end
  region:SetPoint(point, fs, relPoint, x, y)
  st.to[region], st.pt[region], st.rp[region], st.x[region], st.y[region] = fs, point, relPoint, x, y
end

--- Hang `region` (a texture, font string or frame of the host's own) on `tip`'s line `n`: its
--- `opts.point` (default "LEFT") on the line's left font string's `opts.relPoint` (default the same
--- point), offset `opts.x`, `opts.y`; `opts.side = "right"` hangs it from the right font string.
--- Anchored again only when the line or the point moved, shown, and kept like the separator: stale on
--- the clear, hidden by the next frame's sweep unless a refill hangs it again.
--- @return boolean  hung
function B:Hang(tip, n, region, opts)
  if not (writable(tip) and type(region) == "table") then return false end
  if type(opts) ~= "table" then opts = NO_OPTS end
  local fs
  if opts.side == "right" then fs = lib.RightLine(tip, n) else fs = lib.LeftLine(tip, n) end
  if not fs then return false end
  local st = hungOf(self, tip)
  if not st.index[region] then
    st.n = st.n + 1
    st.list[st.n], st.index[region] = region, st.n
  end
  anchorHung(st, region, fs, opts)
  st.claimed[region], st.line = true, n
  if type(region.Show) == "function" then region:Show() end
  watch(tip)
  return true
end

--- How many regions the block has hung on `tip` since its last clear (tests and diagnostics).
--- @return number
function B:Hung(tip)
  local st = self.hung[tip]
  if not st then return 0 end
  local k = 0
  for i = 1, st.n do
    if st.claimed[st.list[i]] then k = k + 1 end
  end
  return k
end

--- Set `tip`'s minimum width (where the client has SetMinimumWidth) for the block's hung content;
--- the clear resets it (ResetWidth).
--- @return boolean
function B:MinWidth(tip, width)
  width = plainNumber(width)
  if not (writable(tip) and width and type(tip.SetMinimumWidth) == "function") then return false end
  tip:SetMinimumWidth(width)
  self.widened[tip] = true
  watch(tip)
  return true
end

--- Put the shared tooltip's minimum width and custom line spacing back to 0, each where the client
--- has the method: a value left there makes the next owner's tooltip wide or spaced for no reason it
--- can find.
function B:ResetWidth(tip)
  if writable(tip) then resetWidth(self, tip) end
end

-- ── the stand-down ───────────────────────────────────────────────────────────────────────────

--- Everything this block holds, now: every separator and hung region down, every font put back,
--- every width it set reset, every mark dropped (onClear is not called).
function B:ReleaseAll()
  for tip, st in pairs(self.rules) do
    if writable(tip) then dropKept(st) end
  end
  for tip, st in pairs(self.hung) do
    if writable(tip) then
      for i = 1, st.n do st.claimed[st.list[i]] = false end
      dropKept(st)
    end
  end
  for tip in pairs(self.held) do
    if writable(tip) then restoreFonts(self, tip) end
  end
  for tip in pairs(self.widened) do
    if writable(tip) then resetWidth(self, tip) end
  end
  if lib.__ext.release then lib.__ext.release(self) end
  for tip in pairs(self.marks) do self.marks[tip] = nil end
end

-- Every block, old minors' included, takes this minor's methods.
lib.__blockMeta.__index = B

-- This minor's private helpers, for TooltipBlockRoles.lua (paired on this minor). Internal.
lib.__parts = {
  keep = keep, markStale = markStale, dropKept = dropKept, watch = watch, edgeOf = edgeOf,
  snapped = snapped, onePixel = onePixel, anchorRule = anchorRule, hookLooks = hookLooks,
  plainPositive = plainPositive, plainFont = plainFont,
}
