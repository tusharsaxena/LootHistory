-- LibKa0s-TooltipBlock-1.0 — TooltipBlockRoles: several rules per tooltip, the heading band and the
-- line-role table every Ka0s tooltip shares (LibKa0s#142, IR-LK-142 of Ka0sAddonsCommonTasks
-- docs/2026-12-21-IS_REDESIGN_LK140, the owner's R16).
--
-- ── WHY THIS EXISTS ──────────────────────────────────────────────────────────────────────────
--
-- `block:Separator` draws one rule per block per tooltip. Character Ledger's row tooltip (round 8,
-- R8-CL2) needed a rule per divider and a tinted band behind each section heading, so it hung its own
-- one-pixel textures through `block:Hang` and sized them from the shown tooltip's width. It also drew
-- every line by role (a gold heading one size up, a sky group heading, body and value rows, subtle
-- indented rows, footer notes one size down, click keys in the emphasis color), from its own RT.TONES
-- and RT.SIZES. The owner ruled that every tooltip addon (Character Ledger, Item Search, Loot History,
-- Trade Craft) draws one hierarchy, so the table and the rules live here.
--
-- ── THE SURFACE ──────────────────────────────────────────────────────────────────────────────
--
--   lib.ROLES, lib.SIZES, lib.BAND_TOKEN, lib.BAND_INSET, lib.BAND_PAD   (read only)
--   block:Rule(tip, n, opts), block:Band(tip, n, opts), block:DropRules(tip), block:DropBands(tip),
--   block:RoleColor(role, side), block:RoleText(role, text, side), block:RoleFont(tip, n, role, base),
--   block:AppendRoles(tip, lines, opts, n), and the diagnostics block:Rules(tip), block:RuleAt(tip, n),
--   block:Bands(tip), block:BandAt(tip, n). From minor 2, the show reassert (internal, below).
--   From minor 3, block:Header(tip, title, right, opts) and lib.HEADER: the block's opening, below.
--   From minor 4, lib.GAP, block:Gap(tip) and block:Hint(tip, text, opts): the small gap under the
--   header and over the closing key hint, below.
--
-- ── HOW A RULE IS KEPT ───────────────────────────────────────────────────────────────────────
--
-- Each block keeps, per tooltip, a pool of rules and a pool of bands. A rule belongs to the line it
-- was last hung on: a refill that asks for the same line takes the same texture back and sets
-- nothing, so a repeat hover allocates nothing (TooltipBlock.lua's rule 3). A line not seen before
-- takes a pooled texture that is down, else a new one. The tooltip's clear unclaims every rule and
-- band and arms the next frame's sweep, which takes down what no refill claimed again; a skin change
-- repaints them; the block's ReleaseAll takes them all down now. Rules and bands are anchored, never
-- measured: each hangs from two invisible edges of the tooltip's own, pinned from its top corners to
-- the line's left font string, as the separator does.
--
-- ── HOW A ROLE FONT SURVIVES ANOTHER ADDON'S SHOW (minor 2, FU-LK-TIPFONT) ─────────────────────
--
-- EllesmereUI's tooltip skin hooks OnShow and points every line of the tooltip at its own body font
-- object (SetFontObject), the strings a block had just put in its role fonts among them; a data refresh
-- refills the tooltip with no new show and the block's sizes come back, so the line flipped between
-- the two sizes mid-fight. The shell (minor 5) hooks each watched tooltip's OnShow once and keeps the
-- role object per held string; on a show, every string any block holds on that tooltip and someone
-- else has since pointed elsewhere goes back on its role object, and if one moved the tooltip is laid
-- out again once (pcall(tip.Show), under a per-tooltip re-entry guard). One more check runs on the
-- next frame, for a skin whose hook runs after the library's. A tooltip no block holds a string on is
-- left alone; a string the clear or RestoreFonts put back is no longer held, so it is never
-- reasserted. Each tooltip's state and its next-frame closure are made once: a show allocates
-- nothing. The role fonts copy the face of the string's own object, so the other skin's face carries.
--
-- Depends on LibStub and TooltipBlock.lua's shell at minor 5 or later (its private helpers arrive as
-- lib.__parts). Paired on the shell's minor, as CorePixel.lua is on Core's. Retail and WoW Forever run
-- the same code.

local lib = LibStub and LibStub("LibKa0s-TooltipBlock-1.0", true)
if not lib then return end
local P = lib.__parts
if not (P and lib.__ext and lib.__blockMeta and lib.__blockMeta.__index) then return end

local ROLES_MINOR = 4
-- Minor 1 (IR-LK-142, LibKa0s#142): Rule, Band, the role table, RoleColor, RoleText, RoleFont,
-- AppendRoles. Paired on the SHELL's minor as well as this file's own. Minor 2 (FU-LK-TIPFONT): the
-- show reassert, lib.__showTip. Minor 3 (the owner's ruling of 2026-12-27): block:Header, lib.HEADER.
-- Minor 4 (the owner, the same day): lib.GAP, block:Gap, block:Hint, and the Header's gap below it.
if lib.__rolesMinor and lib.__rolesMinor >= ROLES_MINOR
  and lib.__rolesShellMinor == lib.MINOR then return end
lib.__rolesMinor      = ROLES_MINOR
lib.__rolesShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.TooltipBlockRoles = ROLES_MINOR

local B = lib.__blockMeta.__index
local writable = lib.Writable

-- ── the table ────────────────────────────────────────────────────────────────────────────────

--- The size steps, in points from the body size (Character Ledger's RT.SIZES): a title two up, a
--- heading one up, notes and hints one down. Read only.
lib.SIZES = { title = 2, heading = 1, body = 0, small = -1 }

--- The line roles: `token` the left text's color, `value` the right text's, `size` the step from the
--- body size, `band` whether AppendRoles draws a heading band behind it. Character Ledger's tones
--- (modules/RowTooltip.lua's TONES): a heading in the title color, a group heading in the info color,
--- a row's label body and its value the value color, an indented row subtle and body, a note in the
--- footer color, a click key in the emphasis color and its action muted. Read only.
lib.ROLES = {
  heading = { token = "gtip.title", value = "gtip.title", size = lib.SIZES.heading, band = true },
  group = { token = "sem.info", value = "sem.info", size = lib.SIZES.body },
  row = { token = "gtip.body", value = "gtip.value", size = lib.SIZES.body },
  subrow = { token = "gtip.subtle", value = "gtip.body", size = lib.SIZES.body },
  rate = { token = "gtip.muted", value = "gtip.value", size = lib.SIZES.body },
  note = { token = "gtip.footer", value = "gtip.footer", size = lib.SIZES.small },
  ["hint-key"] = { token = "gtip.emphasis", value = "gtip.muted", size = lib.SIZES.small },
  ["hint-action"] = { token = "gtip.muted", value = "gtip.muted", size = lib.SIZES.small },
}

--- The heading band's defaults: the list header's tint (Character Ledger's `cl.headerBg` follows it),
--- 4 units in from each edge, 2 units taller than the line's font.
lib.BAND_TOKEN = "list.header.bg"
lib.BAND_INSET = 4
lib.BAND_PAD = 2

local ROLES = lib.ROLES

-- The font object names a role draws in, per side, made once (LineFont's `role` argument).
local FONT_KEY = {}
for name in pairs(ROLES) do
  FONT_KEY[name] = { left = "role" .. name .. "Left", right = "role" .. name .. "Right" }
end

-- A size function per step, made once: the string's own size plus the step.
local STEP_FN = {}
local function stepFn(step)
  local fn = STEP_FN[step]
  if not fn then
    fn = function(own) return own + step end
    STEP_FN[step] = fn
  end
  return fn
end

local function roleOf(role) return ROLES[role] or ROLES.row end

-- ── the pools ────────────────────────────────────────────────────────────────────────────────

local KINDS = { "ruleSet", "bandSet" }

-- The block's pools of `kind` ("ruleSet", "bandSet"), tooltip -> pool, made on first need.
local function setOf(b, kind)
  local set = b[kind]
  if not set then
    set = setmetatable({}, { __mode = "k" })
    b[kind] = set
  end
  return set
end

-- The sweep: every unclaimed record down; answers `line` (kept) while a refill still claims one.
local function hidePool(st, line)
  local held = false
  for i = 1, st.n do
    local rec = st.recs[i]
    if rec.claimed then
      held = true
    elseif rec.shown then
      rec.tex:Hide()
      rec.shown = false
    end
  end
  if held then return line end
  return nil
end

-- A record: the texture and its two invisible edges, down until claimed.
local function newRec(tip, layer, texture)
  if type(tip.CreateTexture) ~= "function" then return nil end
  local edgeL, edgeR = P.edgeOf(tip, texture), P.edgeOf(tip, texture)
  local tex = tip:CreateTexture(nil, layer)
  if not (edgeL and edgeR and type(tex) == "table") then return nil end
  tex:SetTexture(texture)
  P.snapped(tex)
  tex:Hide()
  return { tex = tex, edgeL = edgeL, edgeR = edgeR, texture = texture, shown = false, claimed = false }
end

-- The record for line `n` in `b`'s pool of `kind` on `tip`: the one already on that line, else a
-- pooled one that is down, else a new one. Answers the pool and the record (nil, nil when the
-- tooltip makes no texture).
local function claim(b, kind, tip, n, layer, texture)
  local set = setOf(b, kind)
  local st = set[tip]
  if not st then
    st = P.keep({ n = 0, recs = {}, byLine = {} }, hidePool)
    set[tip] = st
  end
  local rec = st.byLine[n]
  if rec then return st, rec end
  for i = 1, st.n do
    local r = st.recs[i]
    if not r.claimed and not r.shown then rec = r; break end
  end
  if not rec then
    rec = newRec(tip, layer, texture)
    if not rec then return nil, nil end
    st.n = st.n + 1
    st.recs[st.n] = rec
    P.hookLooks(b)   -- once its first texture exists, a skin owner's looks change repaints the block
  end
  if rec.at then st.byLine[rec.at] = nil end
  rec.at = n
  st.byLine[n] = rec
  return st, rec
end

local function paint(b, rec)
  local r, g, bl, a = b:Color(rec.token)
  if type(r) == "number" then rec.tex:SetVertexColor(r, g, bl, a or 1) end
end

-- Texture, token, inset, vertical offset and height, each set only when it moved.
local function style(b, rec, texture, token, inset, dy, h)
  if rec.texture ~= texture then rec.tex:SetTexture(texture); rec.texture = texture end
  if rec.token ~= token then rec.token = token; paint(b, rec) end
  if rec.inset ~= inset or rec.dy ~= dy then
    local tex = rec.tex
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", rec.edgeL, "BOTTOMLEFT", inset, dy)
    tex:SetPoint("TOPRIGHT", rec.edgeR, "BOTTOMRIGHT", -inset, dy)
    rec.inset, rec.dy = inset, dy
  end
  if rec.h ~= h then rec.tex:SetHeight(h); rec.h = h end
end

local function show(st, rec, n)
  rec.claimed = true
  st.line = n
  if not rec.shown then
    rec.tex:Show()
    rec.shown = true
  end
end

-- Hang `b`'s record of `kind` on `tip`'s line `n`: the shared opening of Rule and Band. Answers the
-- pool and the record, or nil when the tooltip is not writable, the line is not there, or no texture.
local function hangOn(b, kind, tip, n, layer, texture)
  if not (writable(tip) and P.plainPositive(n)) then return nil end
  if not lib.LeftLine(tip, n) then return nil end
  local st, rec = claim(b, kind, tip, n, layer, texture)
  if not rec then return nil end
  if not P.anchorRule(tip, rec, n) then return nil end
  return st, rec
end

--- Hang a rule on `tip`'s line `n` (a spacer line the host wrote): a hairline one physical pixel tall
--- (Core's PixelSize), `opts.inset` (lib.RULE_INSET) in from each edge, the texture `opts.texture`
--- (lib.RULE_TEXTURE) tinted token `opts.token` (lib.RULE_TOKEN), as the separator is, but as many
--- per tooltip as there are lines asked for. Each part is set again only when it moved: pass one
--- constant opts table. The tooltip's clear unclaims it and the next frame's sweep takes down what no
--- refill claimed again; a skin change repaints it. False for a forbidden, unnamed or textureless
--- tooltip, a line it lacks, or `n` not a positive number.
--- @return boolean  shown
function B:Rule(tip, n, opts)
  local texture = opts and opts.texture or lib.RULE_TEXTURE
  local st, rec = hangOn(self, "ruleSet", tip, n, "ARTWORK", texture)
  if not rec then return false end
  style(self, rec, texture, opts and opts.token or lib.RULE_TOKEN,
    opts and tonumber(opts.inset) or lib.RULE_INSET, 0, P.onePixel(tip))
  show(st, rec, n)
  P.watch(tip)
  return true
end

-- The band's height: `opts.height`, else the line's font size (a read, never a measure) plus the pad.
local function bandHeight(tip, n, opts)
  local h = opts and tonumber(opts.height)
  if h and h > 0 then return h end
  local _, size = P.plainFont(lib.LeftLine(tip, n))
  return (size or 12) + lib.BAND_PAD
end

--- Tint a band behind `tip`'s line `n` (a section heading): `opts.inset` (lib.BAND_INSET) in from each
--- edge, `opts.height` tall (else the line's font size plus lib.BAND_PAD), its middle on the line's
--- middle, on the BORDER layer under the line's text, in `opts.token` (lib.BAND_TOKEN) over
--- `opts.texture` (lib.RULE_TEXTURE). Kept, swept and repainted as Rule is; several per tooltip.
--- @return boolean  shown
function B:Band(tip, n, opts)
  local texture = opts and opts.texture or lib.RULE_TEXTURE
  local st, rec = hangOn(self, "bandSet", tip, n, "BORDER", texture)
  if not rec then return false end
  local h = bandHeight(tip, n, opts)
  style(self, rec, texture, opts and opts.token or lib.BAND_TOKEN,
    opts and tonumber(opts.inset) or lib.BAND_INSET, h / 2, h)
  show(st, rec, n)
  P.watch(tip)
  return true
end

-- Every record of `b`'s pool of `kind` on `tip` down now.
local function drop(b, kind, tip)
  local st = b[kind] and b[kind][tip]
  if not st then return end
  for i = 1, st.n do st.recs[i].claimed = false end
  P.dropKept(st)
end

--- Take every rule the block hung on `tip` down now (the separator and the bands stay).
function B:DropRules(tip)
  if writable(tip) then drop(self, "ruleSet", tip) end
end

--- Take every band the block hung on `tip` down now.
function B:DropBands(tip)
  if writable(tip) then drop(self, "bandSet", tip) end
end

local function claimed(b, kind, tip)
  local st = b[kind] and b[kind][tip]
  if not st then return 0 end
  local k = 0
  for i = 1, st.n do
    if st.recs[i].claimed then k = k + 1 end
  end
  return k
end

local function claimedAt(b, kind, tip, n)
  local st = b[kind] and b[kind][tip]
  local rec = st and st.byLine[n]
  return rec and rec.claimed and rec.tex or nil
end

--- How many rules the block holds on `tip` since its last clear (tests and diagnostics).
--- @return number
function B:Rules(tip) return claimed(self, "ruleSet", tip) end

--- The rule's texture on `tip`'s line `n`, or nil when none is claimed there (tests and diagnostics).
--- @return table|nil
function B:RuleAt(tip, n) return claimedAt(self, "ruleSet", tip, n) end

--- How many bands the block holds on `tip` since its last clear (tests and diagnostics).
--- @return number
function B:Bands(tip) return claimed(self, "bandSet", tip) end

--- The band's texture on `tip`'s line `n`, or nil when none is claimed there (tests and diagnostics).
--- @return table|nil
function B:BandAt(tip, n) return claimedAt(self, "bandSet", tip, n) end

-- The shell's clear, repaint and stand-down reach the pools here.
lib.__ext.clear = function(b, tip)
  for k = 1, #KINDS do
    local set = b[KINDS[k]]
    local st = set and set[tip]
    if st and st.line then
      for i = 1, st.n do st.recs[i].claimed = false end
      P.markStale(st)
    end
  end
end

lib.__ext.repaint = function(b)
  for k = 1, #KINDS do
    local set = b[KINDS[k]]
    if set then
      for _, st in pairs(set) do
        for i = 1, st.n do
          local rec = st.recs[i]
          if rec.token then paint(b, rec) end
        end
      end
    end
  end
end

lib.__ext.release = function(b)
  for k = 1, #KINDS do
    local set = b[KINDS[k]]
    if set then
      for tip in pairs(set) do
        if writable(tip) then drop(b, KINDS[k], tip) end
      end
    end
  end
end

-- ── the roles ────────────────────────────────────────────────────────────────────────────────

--- The block's color for `role`'s side as r, g, b, a: its `value` token for side "right", else its
--- `token`, through block:Color. An unknown role reads `row`.
function B:RoleColor(role, side)
  local spec = roleOf(role)
  return self:Color(side == "right" and spec.value or spec.token)
end

local function hex(v) return math.floor(v * 255 + 0.5) end

--- `text` wrapped in `role`'s color escape for side `side` ("|cffRRGGBB<text>|r"), for one line that
--- mixes roles (a one-line hint: each key in hint-key's color, its action in the line's own); `text`
--- alone when the role has no color.
--- @return string
function B:RoleText(role, text, side)
  local r, g, b = self:RoleColor(role, side)
  if type(r) ~= "number" then return text end
  return ("|cff%02x%02x%02x%s|r"):format(hex(r), hex(g), hex(b), tostring(text))
end

--- Draw both font strings of `tip`'s line `n` in `role`'s size through block:LineFont: `base` plus the
--- role's step when `base` is a number (the host's body size, the steady choice), else the string's
--- own size plus the step. A step of 0 with no `base` is left alone. The fonts go back on the clear.
--- One size per role and side at a time: each is one font object shared by every tooltip.
--- @return boolean  either side drawn
function B:RoleFont(tip, n, role, base)
  local spec = ROLES[role] and role or "row"
  local step = ROLES[spec].size or 0
  base = tonumber(base)
  if step == 0 and not base then return false end
  local size = base and base + step or stepFn(step)
  local key = FONT_KEY[spec]
  local l = self:LineFont(tip, lib.LeftLine(tip, n), key.left, size)
  local r = self:LineFont(tip, lib.RightLine(tip, n), key.right, size)
  return l or r
end

local NO_OPTS = {}

-- Write one role line: AddLine, or AddDoubleLine when it has a right side. A meaning color the caller
-- read (`lr/lg/lb`, `rr/rg/rb`) wins, else token `lt` / `rt`, else the role's.
local function addRoleLine(b, tip, l, spec)
  local lr, lg, lb = l.lr, l.lg, l.lb
  if not lr then lr, lg, lb = b:Color(l.lt or spec.token) end
  if l.right == nil then
    tip:AddLine(l.left, lr, lg, lb, l.wrap)
    return
  end
  local rr, rg, rb = l.rr, l.rg, l.rb
  if not rr then rr, rg, rb = b:Color(l.rt or spec.value) end
  tip:AddDoubleLine(l.left, l.right, lr, lg, lb, rr, rg, rb)
end

-- Decorate the role line just written at `at`: its role's size, and its band where asked.
local function decorate(b, tip, at, l, spec, opts)
  if opts.fonts ~= false then b:RoleFont(tip, at, l.role, opts.base) end
  if opts.band and spec.band then
    b:Band(tip, at, type(opts.band) == "table" and opts.band or nil)
  end
end

--- Append `lines` to a tooltip someone else owns, each drawn by its role. lines[i] is
---   { role, left, right, lt, lr, lg, lb, rt, rr, rg, rb, wrap }  a line in role `role` (default
---     "row"): its left in the role's `token`, its right in its `value`; `lt` / `rt` a token in place
---     of the role's, `lr/lg/lb` / `rr/rg/rb` a meaning color the caller read; a nil `left` skips it;
---   { rule = true }  a spacer line with a rule on it (block:Rule, opts.rule).
--- opts: `base` the body size RoleFont steps from (nil: each string's own size); `fonts = false` to
--- draw no role sizes; `band` true (or a Band opts table) for a band behind every role whose `band`
--- is set (heading); `rule` the Rule opts table. `n` paints only the first n entries (a reused
--- scratch array). Never SetOwner, never a placement, never Show (AppendRows' rule).
--- @return number|boolean  the line index the first line took; true when written but NumLines was not a
---   plain number (no line decorated, no index guessed); false for a forbidden tooltip or no lines
function B:AppendRoles(tip, lines, opts, n)
  if not (writable(tip) and type(lines) == "table") then return false end
  if type(opts) ~= "table" then opts = NO_OPTS end
  local before = lib.NumLines(tip)
  local at = before
  for i = 1, tonumber(n) or #lines do
    local l = lines[i]
    if type(l) == "table" and l.rule then
      tip:AddLine(" ")
      if at then at = at + 1; self:Rule(tip, at, opts.rule) end
    elseif type(l) == "table" and l.left ~= nil then
      local spec = roleOf(l.role)
      addRoleLine(self, tip, l, spec)
      if at then at = at + 1; decorate(self, tip, at, l, spec, opts) end
    end
  end
  return before and before + 1 or true
end

-- ── the header (minor 3) ─────────────────────────────────────────────────────────────────────
--
-- The opening every Ka0s block in the game's own tooltips shares (the owner, 2026-12-27: "Make this a
-- standard or reusable thing in LibKa0s"), Ka0s Loot History's Holdings header: its separator, then
-- the block's name in the title color, SIZES.title points over the tooltip's own body size.

--- The header's defaults: the title's color `token` and size `step` (points over the size of the font
--- the line came in), the least and most a step may be (`stepMin`, `stepMax`: a host's size slider),
--- and `font`, the LineFont role the title is drawn in. Its line is the separator's (RULE_TOKEN,
--- RULE_INSET, RULE_TEXTURE). Read only.
lib.HEADER = { token = "gtip.title", step = lib.SIZES.title, stepMin = 0, stepMax = 6, font = "headerTitle" }

local HEADER = lib.HEADER

-- `step` as whole points inside the range (so stepFn keeps a few functions, never one per call), the
-- default for anything that is no number.
local function headerStep(step)
  step = tonumber(step)
  if not step then return HEADER.step end
  return math.max(HEADER.stepMin, math.min(HEADER.stepMax, math.floor(step + 0.5)))
end

-- The title's line: AddLine, or AddDoubleLine with a right side.
local function addTitle(b, tip, title, right, token)
  local lr, lg, lb = b:Color(HEADER.token)
  if right == nil then
    tip:AddLine(title, lr, lg, lb)
    return
  end
  local rr, rg, rb = b:Color(token or "gtip.value")
  tip:AddDoubleLine(title, right, lr, lg, lb, rr, rg, rb)
end

--- The size, in points, a gap line is drawn in: about 3 px with the client's own line spacing. The one
--- gap of a Ka0s block: under its header, around a section heading, over its key hint. Read only.
lib.GAP = 1

--- Write a small gap on `tip`: a line of its own (a tooltip line has no padding) drawn at lib.GAP
--- points through LineFont, so the clear puts its font back. Nothing is written while NumLines is not
--- a plain number: a gap that cannot be sized would be a whole blank line.
--- @return number|boolean  the gap's line; false when none was written
function B:Gap(tip)
  if not writable(tip) then return false end
  local before = lib.NumLines(tip)
  if not before then return false end
  tip:AddLine(" ")
  self:LineFont(tip, lib.LeftLine(tip, before + 1), "gap", lib.GAP)
  return before + 1
end

--- Open the block on `tip`: a spacer line with the block's separator on it, then `title` (the host's
--- own words) in the title color and size, with `right` (nil: none) on the line's right side at the
--- size the line came in, then the small gap (block:Gap, minor 4). The block's rows follow through
--- AppendRows or AppendRoles. opts, one
--- constant table or one the host refills: `rule` a Separator opts table, or `false` for no line and
--- no spacer; `step` the title's points over the line's own size, 0 to 6 (HEADER.step); `rt` the right
--- side's token (`gtip.value`); `gap` false for no gap, for a title with nothing under it. Kept, swept, repainted and put back as Separator and LineFont are; a
--- repeat hover allocates nothing. Never SetOwner, never a placement, never Show (AppendRows' rule).
--- @return number|boolean first  the first line it took; true when written but NumLines was not a
---   plain number (nothing decorated, no index guessed); false for a forbidden tooltip or no title
--- @return number|nil at  the title's line, where a host hangs a region of its own (the rows start
---   after the gap under it: AppendRows and AppendRoles answer their own first line)
function B:Header(tip, title, right, opts)
  if title == nil or not writable(tip) then return false, nil end
  if type(opts) ~= "table" then opts = NO_OPTS end
  local ruled = opts.rule ~= false
  local before = lib.NumLines(tip)
  if ruled then tip:AddLine(" ") else self:Separator(tip, nil) end
  addTitle(self, tip, title, right, opts.rt)
  if not before then return true, nil end
  local at = before + 1
  if ruled then
    self:Separator(tip, at, type(opts.rule) == "table" and opts.rule or nil)
    at = at + 1
  end
  self:LineFont(tip, lib.LeftLine(tip, at), HEADER.font, stepFn(headerStep(opts.step)))
  if opts.gap ~= false then self:Gap(tip) end
  return before + 1, at
end

--- Close the block on `tip` with its key hint: the small gap, then `text` (the host's own words, each
--- key wrapped with RoleText("hint-key", key)) in the hint-action role's color and size. opts: `base`
--- the body size the role's step counts from, as RoleFont's (nil: the line's own size); `gap` false for
--- no gap, for a hint with nothing of the block above it but a gap. A repeat hover allocates nothing.
--- @return number|boolean  the hint's line; true when written but NumLines was not a plain number (no
---   gap, no size); false for a forbidden tooltip or no text
function B:Hint(tip, text, opts)
  if text == nil or not writable(tip) then return false end
  if type(opts) ~= "table" then opts = NO_OPTS end
  if opts.gap ~= false then self:Gap(tip) end
  local before = lib.NumLines(tip)
  local r, g, b = self:RoleColor("hint-action")
  tip:AddLine(text, r, g, b)
  if not before then return true end
  self:RoleFont(tip, before + 1, "hint-action", opts.base)
  return before + 1
end

-- ── the show reassert (minor 2) ──────────────────────────────────────────────────────────────

-- Per tooltip: { busy, pending, recheck }, made on its first show with a held string.
lib.__showState = lib.__showState or setmetatable({}, { __mode = "k" })

-- Every string a block holds on `tip` back on its role object where it was pointed elsewhere.
-- Answers whether one moved and whether any block holds one.
local function reassert(tip)
  local moved, held = false, false
  for _, b in pairs(lib.__blocks) do
    local st = b.held and b.held[tip]
    local role = st and st.role
    if role and st.n > 0 then
      held = true
      for k = 1, st.n do
        local fs, obj = st.fs[k], role[k]
        if obj and fs:GetFontObject() ~= obj then
          fs:SetFontObject(obj)
          moved = true
        end
      end
    end
  end
  return moved, held
end

-- Lay `tip` out again once (a string moved), under the re-entry guard. A raising Show is swallowed,
-- as EllesmereUI's own re-layout does.
local function relayout(tip, s)
  if type(tip.Show) ~= "function" then return end
  s.busy = true
  pcall(tip.Show, tip)
  s.busy = false
end

local function stateOf(tip)
  local s = lib.__showState[tip]
  if s then return s end
  s = { busy = false, pending = false }
  s.recheck = function()
    s.pending = false
    if not s.busy and writable(tip) and reassert(tip) then relayout(tip, s) end
  end
  lib.__showState[tip] = s
  return s
end

--- A watched tooltip's show (the shell's OnShow hook reaches it at call time). Internal.
function lib.__showTip(tip)
  if not writable(tip) then return end
  local s = lib.__showState[tip]
  if s and s.busy then return end
  local moved, held = reassert(tip)
  if not held then return end
  s = s or stateOf(tip)
  if moved then relayout(tip, s) end
  if s.pending then return end
  local timer = C_Timer
  if type(timer) == "table" and type(timer.After) == "function" then
    s.pending = true
    timer.After(0, s.recheck)
  end
end
