local _, NS = ...
NS.ToastTemplate = NS.ToastTemplate or {}
local TT = NS.ToastTemplate

-- The toast element templates and formats (#52 F84, F85; docs/superpowers/specs/2026-12-06-52-feedback-
-- round-8-design.md): pure, no frame and no client read but the glyph catalog (NS.Icon) and the
-- client's digit grouping and coin icons (NS.Compat.FormatCount, CoinMarkup), all at call time.
--
-- A template is text with tags, at most TT.MAX characters on one line:
--
--   {value}           the element's value (its one VALUE TOKEN; {diff} on the two upgrade elements,
--                     ToastLayout.ValueToken). A template must keep it.
--   {icon:<glyph>}    a LibKa0s glyph of the vendored catalog (NS.Icon), the line height tall
--   {atlas:<name>}    a Blizzard atlas, the line height tall
--
-- A typed `|` is escaped to `||` (it draws a bar), so a template can never inject an escape. A `}` with
-- no `{` is plain text. TT.Compile turns a template into its SEGMENTS once (the toast model compiles a
-- layout's templates when it builds its layout cache, modules/ToastModel.lua, and drops them on
-- Rebuild); TT.Fill puts a value into them on every paint with no parsing. A nil or empty value fills
-- nothing, so the element's words never dangle without it.
--
-- The formats (F85), picked from a dropdown per element and stored in the layout's `fmt[id]`:
--   money   coins (the client's coin icons, the default), gsc (12g 34s 56c), gold (1,234g), short (1.2k g)
--   num     full (1,204,000, the default), short (1.2M)

local floor, abs = math.floor, math.abs

TT.MAX = 64                                       -- characters of a template (#52 F84)
TT.MONEY = { "coins", "gsc", "gold", "short" }    -- Money as, in the editor's order; coins is the default
TT.NUMBER = { "full", "short" }                   -- Numbers as; full is the default
TT.MONEY_OK = { coins = true, gsc = true, gold = true, short = true }
TT.NUMBER_OK = { full = true, short = true }

local VALUE = {}   -- the value token's place in a compiled template
TT.VALUE = VALUE

local compiles = 0

--- How many times TT.Compile has run this session (tests: a paint never compiles).
function TT.CompileCount() return compiles end

local function L(s) return NS.L[s] end

-- ── compiling ────────────────────────────────────────────────────────────────────────────────

--- `s`'s length in characters (UTF-8 continuation bytes not counted).
local function length(s)
  local _, n = s:gsub("[^\128-\191]", "")
  return n
end

local GLOBAL = {}

function GLOBAL.icon(arg)
  local path = arg ~= "" and NS.Icon and NS.Icon(arg) or nil
  if not path then return nil, L("No icon named %s"):format(arg) end
  return NS.GlyphTextureMarkup(path, 0)
end

function GLOBAL.atlas(arg)
  if not arg:match("^[%w_%-%.]+$") then return nil, L("Not an atlas name: %s"):format(arg) end
  return "|A:" .. arg .. ":0:0|a"
end

--- One tag's segment: VALUE for the element's token, a global token's markup, or nil and the reason.
local function tagSegment(tag, token)
  if token and tag == token then return VALUE end
  local name, arg = tag:match("^(%a+):(.*)$")
  local global = name and GLOBAL[name]
  if not global then return nil, L("Unknown tag {%s}"):format(tag) end
  return global(arg)
end

--- Append segment `seg` to `out`, joining it onto a text segment before it; an empty text is skipped.
local function push(out, seg)
  if seg == "" then return end
  local n = #out
  if type(seg) == "string" and type(out[n]) == "string" then out[n] = out[n] .. seg
  else out[n + 1] = seg end
end

local function escaped(s) return (s:gsub("|", "||")) end

local function precheck(tpl)
  if type(tpl) ~= "string" then return L("Not text") end
  if length(tpl) > TT.MAX then return L("Longer than %d characters"):format(TT.MAX) end
  if tpl:find("%c") then return L("One line only") end
  return nil
end

--- Compile template `tpl` for an element whose value token is `token` ("value" when nil): its segments
--- (texts and TT.VALUE, `n` of them), or nil and the reason (localized) when it is not text, is too long,
--- spans lines, leaves a `{` open, names an unknown tag, icon or atlas, or lost its value token. A `token`
--- of false is a Text element's (#52 F87): no value token, so none is required and `{value}` is unknown.
function TT.Compile(tpl, token)
  compiles = compiles + 1
  if token == nil then token = "value" end
  local why = precheck(tpl)
  if why then return nil, why end
  local out, has, pos = {}, false, 1
  while pos <= #tpl do
    local a = tpl:find("{", pos, true)
    if not a then push(out, escaped(tpl:sub(pos))); break end
    push(out, escaped(tpl:sub(pos, a - 1)))
    local b = tpl:find("}", a + 1, true)
    if not b then return nil, L("A { with no }") end
    local seg, err = tagSegment(tpl:sub(a + 1, b - 1), token)
    if not seg then return nil, err end
    if seg == VALUE then has = true end
    push(out, seg)
    pos = b + 1
  end
  if token and not has then return nil, L("Missing {%s}"):format(token) end
  out.n = #out
  return out
end

--- A Text element's compiled template (TT.Compile with token false) as its one text: nil when empty.
function TT.Text(c)
  if type(c) ~= "table" or c.n ~= 1 or type(c[1]) ~= "string" then return nil end
  return c[1]
end

--- Whether `tpl` compiles for value token `token`, and the reason when it does not.
function TT.Valid(tpl, token)
  local c, why = TT.Compile(tpl, token)
  return c ~= nil, why
end

local parts = {}

--- Compiled template `c` filled with `value` (a string); nil for a nil or empty value (F84: the piece
--- hides, its words with it).
function TT.Fill(c, value)
  if value == nil or value == "" then return nil end
  local n = c.n
  if n == 1 then return value end   -- the bare token
  for i = 1, n do
    local s = c[i]
    parts[i] = s == VALUE and value or s
  end
  return table.concat(parts, "", 1, n)
end

--- A localized format string `s` in template form: its first format spec (the Lua pattern `spec`,
--- `%%s` when nil) as `{token}` and `%%` as `%`; the bare token when `s` has no such spec. The shipped
--- defaults stay localized strings (translators never see tags); the editor shows this form.
function TT.FromFormat(s, token, spec)
  token = token or "value"
  local out, n = tostring(s):gsub(spec or "%%s", "{" .. token .. "}", 1)
  if n == 0 then return "{" .. token .. "}" end
  return (out:gsub("%%%%", "%%"))
end

-- ── the formats (F85) ────────────────────────────────────────────────────────────────────────

local UNITS = { { 1e9, "B" }, { 1e6, "M" }, { 1e3, "k" } }

--- A non-negative number short: 1.2k, 3.4M, 5.6B (one decimal, a .0 dropped), whole under a thousand.
--- The thousand is checked against the rounded whole, so 999.6 reads 1k and never 1000.
local function short(a)
  local r = floor(a + 0.5)
  if r < 1000 then return tostring(r) end
  for i = 1, #UNITS do
    local u = UNITS[i]
    if i == #UNITS or a >= u[1] * 0.99995 then
      return (("%.1f"):format(a / u[1]):gsub("%.0$", "")) .. u[2]
    end
  end
end

--- Number `v` by format `how`: short (1.2M) or full (the client's grouping, 1,204,000; the default).
function TT.Number(v, how)
  v = tonumber(v) or 0
  if how == "short" then return (v < 0 and "-" or "") .. short(abs(v)) end
  return NS.Compat.FormatCount(v)
end

--- Copper as letters, "12g 34s 56c": the non-zero parts, the gold grouped; "0c" for none.
local function letters(copper)
  local g, s, c = floor(copper / 10000), floor(copper % 10000 / 100), copper % 100
  local out = {}
  if g > 0 then out[#out + 1] = NS.Compat.FormatCount(g) .. "g" end
  if s > 0 then out[#out + 1] = s .. "s" end
  if c > 0 then out[#out + 1] = c .. "c" end
  if #out == 0 then return "0c" end
  return table.concat(out, " ")
end

local MONEY = {
  gsc = letters,
  -- Whole gold; under a gold it has no gold to show, so it reads as letters.
  gold = function(c)
    if c < 10000 then return letters(c) end
    return NS.Compat.FormatCount(floor(c / 10000)) .. "g"
  end,
  short = function(c)
    if c < 10000 then return letters(c) end
    return short(floor(c / 10000)) .. " g"   -- whole gold, floored like Gold only
  end,
}

--- Copper `v` by format `how`: gsc, gold or short; coins (the client's coin icons) for anything else.
function TT.Money(v, how)
  v = floor(tonumber(v) or 0)
  local fn = MONEY[how]
  if not fn then return NS.Compat.CoinMarkup(v) end
  return (v < 0 and "-" or "") .. fn(abs(v))
end
