-- tests/test_holdings_tip_paint.lua — the holdings block's separator and header size (#34b, D34 and
-- D35; spec docs/superpowers/specs/2026-11-28-34b-tooltip-config-design.md section 3.3) and the
-- small gaps under the header and above the hint (F21): the anchored hairline, claimed per block and swept on the next frame,
-- and the header's and the gap's font objects, put back on the tooltip's clear and hide. Since TB-LH
-- they are LibKa0s-TooltipBlock-1.0's (modules/HoldingsTip.lua's block "LootHistory.Holdings"), and
-- the cases read the block's own diagnostics, block:RuleOf, Held and Hung. Painted on
-- tests/mock_tooltip_data.lua's double, which models the line font strings, the tooltip's own
-- textures and (opt-in) CreateFont.
--
-- Every case runs under the active kit profile (clients-§6): both clients draw both.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local TDP = dofile("tests/mock_tooltip_data.lua")
local C = NS.Constants
local ANN = T.nameKey("Ann")
local ITEM = 990101
local B = function() return NS.HoldingsTip.block end
-- The header's font object is the library's `headerTitle` role (block:Header, TooltipBlock Roles 3).
local HEADER_FONT = "LibKa0sTipBlockLootHistoryHoldingsheaderTitleFont"
local GAP = 1   -- LibKa0s-TooltipBlock-1.0's GAP, in points
local GAP_FONT = "LibKa0sTipBlockLootHistoryHoldingsgapFont"
-- The roles' font objects (LibKa0s#142, TooltipBlock Roles 1): the hint's and the key line's left strings.
local HINT_FONT = "LibKa0sTipBlockLootHistoryHoldingsrolehintactionLeftFont"
local NOTE_FONT = "LibKa0sTipBlockLootHistoryHoldingsrolenoteLeftFont"

local function setTip(key, v) NS.Schema:Set("settings.tooltip." .. key, v) end

--- Run `fn(h, tip)` with the block up on a fresh double, Ann holding three of ITEM in her bags.
--- `opts.fonts`: the double's CreateFont. Every Tooltip setting and the double are put back after.
local function with(opts, fn)
  local Cm, H, TL = NS.Compat, NS.HoldingsTip, NS.HoldingsTally
  local h = TDP.install(M, opts)
  local saved = { Cm.LiveItemCounts, H._hookedItem, H._hookedCurrency, NS.db.global.holdings,
                  NS.Schema:Get("settings.trackLedger") }
  local wasTally, wasTip = TL.__ev ~= nil, H.__ev ~= nil
  Cm.LiveItemCounts = function() return nil, nil, nil, nil end
  NS.db.global.holdings = {}
  H._hookedItem, H._hookedCurrency = nil, nil
  TL:Enable(); H:Enable()
  TL:Invalidate()
  NS.Holdings:ApplyContainer(ANN, "bags", { [ITEM] = 3 }, {}, M.time())
  local ok, err = pcall(fn, h, h.tooltip("GameTooltip"))
  B():ReleaseAll()
  M.__fireTimers()
  for k, v in pairs(NS.defaults.profile.settings.tooltip) do setTip(k, v) end
  NS.Schema:Set("settings.trackLedger", saved[5])
  Cm.LiveItemCounts, H._hookedItem, H._hookedCurrency = saved[1], saved[2], saved[3]
  NS.db.global.holdings = saved[4]
  TL:Invalidate()
  if not wasTip then H:Disable() else H:RefreshConfig() end
  if not wasTally then TL:Disable() end
  h.uninstall()
  if not ok then error(err, 0) end
end

local function show(h, tip) h.show(tip, "Item", { id = ITEM }) end

-- The rule: the texture the block hung from the two edges (the last of the three it made).
local function ruleShown(tip)
  local tex = B():RuleOf(tip)
  return tex ~= nil and tex:IsShown() == true
end

local function lastPoint(edge)
  return edge.__points[#edge.__points]
end

-- ── the separator (D34) ───────────────────────────────────────────────────────────────────────

test("HoldingsTipPaint: the separator hangs across the spacer line, one pixel tall, in lh.tipRule", function()
  -- red under: a rule measured rather than anchored, anchored to the header instead of the spacer,
  -- a height other than one pixel, a missing inset, or a tint other than the owner token.
  with(nil, function(h, tip)
    show(h, tip)
    assertEqual(tip.__lines[2].text, " ", "line 2 is the spacer")
    local tex = B():RuleOf(tip)
    assertTrue(tex ~= nil, "the rule was made")
    assertTrue(tex:IsShown(), "and shown")
    assertEqual(#h.textures(tip), 3, "two invisible edges and the rule")
    assertEqual(B():Hung(tip), 0, "nothing hung: the container marks are inline markup")
    local edgeL, edgeR = h.textures(tip)[1], h.textures(tip)[2]
    assertEqual(edgeL.__alpha, 0, "the edges are invisible")
    local spacer = h.leftLine(tip, 2)
    assertTrue(lastPoint(edgeL)[2] == spacer and lastPoint(edgeL)[3] == "LEFT", "the left edge ends on the spacer")
    assertTrue(lastPoint(edgeR)[2] == spacer, "the right edge ends on the spacer")
    assertEqual(tex.__points[1][4], C.TIP_RULE_INSET, "inset from the left")
    assertEqual(tex.__points[2][4], -C.TIP_RULE_INSET, "inset from the right")
    assertEqual(tex:GetHeight(), 1, "one pixel (no PixelUtil in the harness)")
    assertEqual(tex.__texture, C.TIP_RULE_TEXTURE)
    assertTrue(tex.__snap == true, "pixel snapped")
    local r, g, b, a = NS.Skin.Color(C.TIP_RULE_TOKEN)
    assertTrue(type(r) == "number", "the owner token resolves")
    assertEqual(tex.__vertex[1], r); assertEqual(tex.__vertex[2], g); assertEqual(tex.__vertex[3], b)
    assertEqual(tex.__vertex[4], a or 1)
  end)
end)

test("HoldingsTipPaint: the separator's pixel is LibKa0s-Core's public PixelSize (RV124A-LH)", function()
  -- CorePixel minor 2 published Core.PixelSize for this very site (LibKa0s#117); the private
  -- __PixelSize stays only as the fallback for an older winning copy. red under: a read of
  -- __PixelSize while the public member exists, or a height that ignores the library's answer.
  local core = M.LibStub("LibKa0s-Core-1.0", true)
  local saved = { core.PixelSize, core.__PixelSize }
  local seen
  core.PixelSize = function(frame, n) seen = frame; return 0.75 * (n or 1) end
  core.__PixelSize = function() return 9 end
  local ok, err = pcall(with, nil, function(h, tip)
    show(h, tip)
    local tex = B():RuleOf(tip)
    assertTrue(seen == tip, "measured at the tooltip's own scale")
    assertEqual(tex:GetHeight(), 0.75, "the public PixelSize's answer")
  end)
  core.PixelSize = nil
  local ok2, err2 = pcall(with, nil, function(h, tip)
    show(h, tip)
    assertEqual(B():RuleOf(tip):GetHeight(), 9, "an older copy without PixelSize: __PixelSize")
  end)
  core.PixelSize, core.__PixelSize = saved[1], saved[2]
  if not ok then error(err, 0) end
  if not ok2 then error(err2, 0) end
end)

test("HoldingsTipPaint: lh.tipRule is the owner token, Item Search's default, following divider", function()
  -- red under: the token left out of the owner table (it would answer nil on Ka0s Default).
  local r, g, b, a = NS.Skin.Color(C.TIP_RULE_TOKEN)
  assertEqual(C.TIP_RULE_TOKEN, "lh.tipRule")
  assertTrue(type(r) == "number", "the token is registered and resolves under the live skin")
  if NS.SkinChoice and select(2, NS.SkinChoice()) == "ka0s" then
    assertTrue(math.abs(r - 0.55) < 1e-6 and math.abs(g - 0.46) < 1e-6 and math.abs(b - 0.25) < 1e-6,
      "Ka0s Default answers the default")
    assertTrue(math.abs((a or 1) - 0.9) < 1e-6, "at 0.9 alpha")
  end
end)

test("HoldingsTipPaint: a rebuild claims the rule again, and a hide takes it down on the next frame", function()
  -- red under: a rule hidden at once on the clear (the five-a-second rebuild would blink it), one
  -- never swept (a ghost on the tooltip that came back without the block), or a second rule made.
  with(nil, function(h, tip)
    show(h, tip)
    local tex = B():RuleOf(tip)
    h.refresh(tip, "Item", { id = ITEM })
    assertTrue(tex:IsShown(), "the clear leaves it up until the sweep")
    M.__fireTimers()
    assertTrue(ruleShown(tip), "the refill claimed it: the sweep keeps it")
    assertTrue(B():RuleOf(tip) == tex and #h.textures(tip) == 3, "the same rule, never a second")
    h.hide(tip)
    assertTrue(tex:IsShown(), "still up within the frame")
    M.__fireTimers()
    assertFalse(tex:IsShown(), "the sweep took it down")
    show(h, tip)
    assertTrue(ruleShown(tip), "the next block claims it again")
  end)
end)

test("HoldingsTipPaint: a tooltip that comes back with no block loses the rule on the next frame", function()
  -- red under: a sweep that only runs on hide, so a refill without the block keeps a ghost line.
  with(nil, function(h, tip)
    show(h, tip)
    h.show(tip, "Item", { id = ITEM + 1 })
    M.__fireTimers()
    assertFalse(ruleShown(tip), "no block, no rule")
  end)
end)

test("HoldingsTipPaint: Show the separator line off writes no spacer and draws no rule", function()
  -- red under: the spacer still written, or a rule from an earlier block left up.
  with(nil, function(h, tip)
    show(h, tip)
    assertTrue(ruleShown(tip))
    setTip("separator", false)
    h.refresh(tip, "Item", { id = ITEM })
    assertEqual(tip.__lines[2].text, "Loot History: Holdings", "the header is the block's first line")
    assertEqual(#tip.__lines, 4, "the client's line, the header, its gap and Ann")
    assertFalse(ruleShown(tip), "the rule is down at once")
    M.__fireTimers()
    assertFalse(ruleShown(tip))
  end)
end)

-- ── the header size (D35) ─────────────────────────────────────────────────────────────────────

local function headerString(h, tip, n) return h.leftLine(tip, n or 3) end

test("HoldingsTipPaint: the header draws 2 px larger by default, in its own face, through a font object", function()
  -- red under: SetFont on the client's string (it would beat the object for good), the wrong size,
  -- or the spacer or a holder line touched.
  with({ fonts = true }, function(h, tip)
    show(h, tip)
    local fs = headerString(h, tip)
    local obj = fs:GetFontObject()
    assertTrue(obj ~= TDP.LINE_FONT, "the header has the block's font object")
    assertEqual(obj:GetName(), HEADER_FONT, "the block's header role font")
    local face, size, flags = fs:GetFont()
    assertEqual(face, TDP.LINE_FONT.face); assertEqual(size, TDP.LINE_FONT.size + 2); assertEqual(flags, "")
    assertTrue(fs.__face == nil, "never SetFont on the client's string")
    assertTrue(h.leftLine(tip, 2):GetFontObject() == TDP.LINE_FONT, "the spacer keeps its font")
    assertTrue(h.leftLine(tip, 5):GetFontObject() == TDP.LINE_FONT, "a holder line keeps its font")
    assertEqual(B():Held(tip), 2, "the header and the gap under it")
  end)
end)

test("HoldingsTipPaint: the header's font is put back on the clear and the hide, and drawn again", function()
  -- red under: no restore (the client's pooled line keeps the larger font for the next tooltip), or
  -- a restore that records the block's own font object as the original.
  with({ fonts = true }, function(h, tip)
    show(h, tip)
    local fs = headerString(h, tip)
    tip:ClearLines()
    assertTrue(fs:GetFontObject() == TDP.LINE_FONT, "the clear put the client's object back")
    assertEqual(B():Held(tip), 0)
    show(h, tip)
    assertEqual(select(2, fs:GetFont()), TDP.LINE_FONT.size + 2, "the refill draws it again")
    h.repost(tip, "Item", { id = ITEM })
    h.hide(tip)
    assertTrue(fs:GetFontObject() == TDP.LINE_FONT, "the hide put it back")
  end)
end)

test("HoldingsTipPaint: Header text size 0 leaves the header's font alone", function()
  -- red under: the font object swapped at offset 0.
  with({ fonts = true }, function(h, tip)
    setTip("headerSize", 0)
    show(h, tip)
    assertTrue(headerString(h, tip):GetFontObject() == TDP.LINE_FONT, "untouched")
    assertEqual(B():Held(tip), 1, "the gap under it alone")
  end)
end)

test("HoldingsTipPaint: the header size follows the setting, and finds the header with no spacer", function()
  -- red under: the header found by a fixed offset from the first line (with Show the separator line off the
  -- header is the first line), or a size read once and kept.
  with({ fonts = true }, function(h, tip)
    setTip("separator", false)
    setTip("headerSize", 5)
    show(h, tip)
    local fs = headerString(h, tip, 2)
    assertEqual(select(2, fs:GetFont()), TDP.LINE_FONT.size + 5)
    assertTrue(h.leftLine(tip, 4):GetFontObject() == TDP.LINE_FONT, "Ann's line keeps its font")
  end)
end)

test("HoldingsTipPaint: the block and the placeholder open through the library's Header, the separator's one claim", function()
  -- red under: a spacer, title, separator or title font of the file's own beside the Header, an opts
  -- table made per fill, or a setting that does not reach the opts.
  with({ fonts = true }, function(h, tip)
    local blk, calls, claims = B(), {}, 0
    local header, separator = blk.Header, blk.Separator
    blk.Header = function(self, on, title, right, opts)
      calls[#calls + 1] = { tip = on, title = title, right = right, opts = opts, rule = opts.rule, step = opts.step }
      return header(self, on, title, right, opts)
    end
    blk.Separator = function(self, ...) claims = claims + 1; return separator(self, ...) end
    local H = NS.HoldingsTip
    local ok, err = pcall(function()
      show(h, tip)
      assertEqual(#calls, 1, "one Header per block")
      local c = calls[1]
      assertTrue(c.tip == tip, "on the hovered tooltip")
      assertEqual(c.title, "Loot History: Holdings"); assertEqual(c.right, nil)
      assertEqual(c.rule.token, C.TIP_RULE_TOKEN); assertEqual(c.rule.inset, C.TIP_RULE_INSET)
      assertEqual(c.rule.texture, C.TIP_RULE_TEXTURE); assertEqual(c.step, C.TIP_HEADER_SIZE)
      assertEqual(claims, 1, "the Header's own claim and no other")
      setTip("separator", false); setTip("headerSize", 4)
      h.refresh(tip, "Item", { id = ITEM })
      assertEqual(calls[2].rule, false, "Show the separator line off: no rule"); assertEqual(calls[2].step, 4)
      assertTrue(calls[2].opts == c.opts, "the one opts table, refilled")
      assertEqual(claims, 2)
      H._placeholderTip = h.tooltip("LootHistoryTipPlaceholder")
      H:ShowPlaceholder(true)
      assertEqual(#calls, 3, "the placeholder opens the same way")
      assertTrue(calls[3].tip == H._placeholderTip and calls[3].opts == c.opts)
      H:ShowPlaceholder(false)
    end)
    blk.Header, blk.Separator = nil, nil
    H._placeholderTip, H._placeholderUp = nil, nil
    if not ok then error(err, 0) end
  end)
end)

test("HoldingsTipPaint: a string someone else gave a font of its own is left alone", function()
  -- red under: the block overriding another addon's explicit font.
  with({ fonts = true }, function(h, tip)
    show(h, tip)
    tip:ClearLines()
    local fs = headerString(h, tip)
    fs:SetFont("Fonts\\OTHER.TTF", 20, "OUTLINE")
    show(h, tip)
    assertTrue(fs:GetFontObject() == TDP.LINE_FONT, "an explicit font is someone else's")
    fs.__face = nil
  end)
end)

-- ── the hint's gap (F21) ──────────────────────────────────────────────────────────────────────

local OPEN_ITEM_BINDING = "CLICK LootHistoryOpenItem:LeftButton"
-- The hint's text: its key in `hint-key`'s color (gtip.emphasis) inside the line (LibKa0s#142).
local function hex(v) return math.floor(v * 255 + 0.5) end
local function hintText()
  local r, g, b = NS.Skin.Color("gtip.emphasis")
  return ("|cff%02x%02x%02xCtrl-Alt-L|r: open in Loot History"):format(hex(r), hex(g), hex(b))
end

--- Run `fn()` with CTRL-ALT-L bound to Open in Loot History, so an item's block ends with the hint.
local function withKey(fn)
  M.SetBinding("CTRL-ALT-L", OPEN_ITEM_BINDING)
  local ok, err = pcall(fn)
  for _, k in ipairs({ M.GetBindingKey(OPEN_ITEM_BINDING) }) do M.SetBinding(k, nil) end
  if not ok then error(err, 0) end
end

test("HoldingsTipPaint: one small gap under the header and above the hint, through a font object (F21, LibKa0s v1.147.0)", function()
  -- red under: no gap under the header, the hint's gap at half a line where Search Master's is a point,
  -- SetFont on the client's string, the gap font on the hint itself or on the separator's spacer, or a
  -- gap font that is the header's.
  with({ fonts = true }, function(h, tip)
    withKey(function()
      show(h, tip)
      local n = #tip.__lines
      assertEqual(tip.__lines[n].text, hintText(), "the hint closes the block")
      assertEqual(tip.__lines[n - 1].text, " ", "the gap above it")
      local fs = h.leftLine(tip, n - 1)
      local obj = fs:GetFontObject()
      assertTrue(obj ~= TDP.LINE_FONT, "the gap has the block's font object")
      assertEqual(obj:GetName(), GAP_FONT, "the block's gap role font")
      local face, size, flags = fs:GetFont()
      assertEqual(face, TDP.LINE_FONT.face); assertEqual(size, GAP); assertEqual(flags, "")
      assertEqual(tip.__lines[4].text, " ", "the gap under the header")
      assertTrue(h.leftLine(tip, 4):GetFontObject() == obj, "the same gap, the one font object")
      assertTrue(tip.__lines[5].text ~= " ", "a holder after it, never a second gap")
      assertTrue(fs.__face == nil, "never SetFont on the client's string")
      assertEqual(h.leftLine(tip, n):GetFontObject():GetName(), HINT_FONT, "the hint in its role's font (#142)")
      assertEqual(select(2, h.leftLine(tip, n):GetFont()), TDP.LINE_FONT.size - 1, "one point down, hint-action's step")
      assertTrue(h.leftLine(tip, 2):GetFontObject() == TDP.LINE_FONT, "the separator's spacer keeps its font")
      assertEqual(B():Held(tip), 4, "the header's string, the two gaps' and the hint's")
    end)
  end)
end)

test("HoldingsTipPaint: the gap's font is put back on the clear and the hide, and found with no spacer (F21)", function()
  -- red under: no restore (the client's pooled line keeps the small font for the next tooltip, a
  -- squashed line on someone else's tooltip), or the gap found by a fixed offset from the first line.
  with({ fonts = true }, function(h, tip)
    withKey(function()
      show(h, tip)
      local n = #tip.__lines
      local fs = h.leftLine(tip, n - 1)
      tip:ClearLines()
      assertTrue(fs:GetFontObject() == TDP.LINE_FONT, "the clear put the client's object back")
      assertEqual(B():Held(tip), 0)
      show(h, tip)
      assertEqual(select(2, fs:GetFont()), GAP, "the refill draws it again")
      h.repost(tip, "Item", { id = ITEM })
      h.hide(tip)
      assertTrue(fs:GetFontObject() == TDP.LINE_FONT, "the hide put it back")
      setTip("separator", false); setTip("headerSize", 0)
      show(h, tip)
      n = #tip.__lines
      assertEqual(tip.__lines[n - 1].text, " ")
      assertEqual(h.leftLine(tip, n - 1):GetFontObject():GetName(), GAP_FONT, "found with no spacer")
      assertEqual(B():Held(tip), 3, "the two gaps and the hint (#142), with the header at 0")
    end)
  end)
end)

test("HoldingsTipPaint: with no hint there is no gap above one (F21)", function()
  -- red under: a gap claimed on the last holder line when the binding has no key.
  with({ fonts = true }, function(h, tip)
    show(h, tip)
    local n = #tip.__lines
    assertTrue(tip.__lines[n].text ~= hintText(), "no key, no hint")
    assertTrue(h.leftLine(tip, n):GetFontObject() == TDP.LINE_FONT, "the last line keeps its font")
    assertEqual(B():Held(tip), 2, "the header and the gap under it")
  end)
end)

test("HoldingsTipPaint: the key line draws in the note role's font, one point down, and goes back on the clear (LibKa0s#142)", function()
  -- red under: the key line left at the body size, a role size set with SetFont, or a font kept past
  -- the clear on the client's pooled line.
  with({ fonts = true }, function(h, tip)
    setTip("layout", "key")
    show(h, tip)
    local n = #tip.__lines
    local fs = h.leftLine(tip, n)
    assertEqual(fs:GetFontObject():GetName(), NOTE_FONT, "the key line closes the block, in the note font")
    assertEqual(select(2, fs:GetFont()), TDP.LINE_FONT.size - 1, "one point down, note's step")
    assertTrue(fs.__face == nil, "never SetFont on the client's string")
    tip:ClearLines()
    assertTrue(fs:GetFontObject() == TDP.LINE_FONT, "the clear put the client's object back")
  end)
end)

-- ── comparison tooltips, refills that move the lines, the placeholder (TB-LH characterization) ──

local CUR = 3008

test("HoldingsTipPaint: no comparison tooltip takes the block, a rule or a font, for an item or a currency", function()
  -- red under: a comparison guard that names only ShoppingTooltip1, one that runs after the item
  -- branch (a currency comparison drawing), or a rule or font claimed before the guard refused.
  with({ fonts = true }, function(h, tip)
    NS.Holdings:ApplyCurrency(ANN, { [CUR] = 40 }, M.time())
    show(h, tip)
    assertTrue(ruleShown(tip), "the hover tooltip draws (the control)")
    h.show(tip, "Currency", { id = CUR })
    assertEqual(tip.__lines[3].text, "Loot History: Holdings", "and a currency draws on it (the control)")
    for _, name in ipairs({ "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2" }) do
      local shop = h.tooltip(name)
      h.show(shop, "Item", { id = ITEM })
      assertEqual(#shop.__lines, 1, name .. ": no item block")
      h.show(shop, "Currency", { id = CUR })
      assertEqual(#shop.__lines, 1, name .. ": no currency block")
      assertEqual(#h.textures(shop), 0, name .. ": no rule made")
      assertTrue(h.leftLine(shop, 1):GetFontObject() == TDP.LINE_FONT, name .. ": no font touched")
    end
  end)
end)

test("HoldingsTipPaint: a refill whose client lines moved (an uncached item's data arriving) re-hangs the rule and the header font", function()
  -- red under: a rule left on the old spacer line, a second rule made, the old header line (now the
  -- client's) left in the larger font, or the new header drawn in the client's.
  with({ fonts = true }, function(h, tip)
    show(h, tip)
    local oldHeader = headerString(h, tip, 3)
    local tex = B():RuleOf(tip)
    tip:ClearLines(); tip:Show()
    tip:AddLine("Item " .. ITEM); tip:AddLine("Binds when picked up"); tip:AddLine("Sell Price")
    h.repost(tip, "Item", { id = ITEM })
    assertEqual(tip.__lines[4].text, " ", "the spacer moved down two lines")
    assertEqual(tip.__lines[5].text, "Loot History: Holdings")
    assertTrue(lastPoint(h.textures(tip)[1])[2] == h.leftLine(tip, 4), "the rule hangs from the new spacer")
    M.__fireTimers()
    assertTrue(B():RuleOf(tip) == tex and tex:IsShown(), "the same rule, claimed by the refill and kept by the sweep")
    assertEqual(#h.textures(tip), 3, "never a second rule")
    assertTrue(oldHeader:GetFontObject() == TDP.LINE_FONT, "line 3, the client's now, has its own font back")
    assertEqual(select(2, h.leftLine(tip, 5):GetFont()), TDP.LINE_FONT.size + 2, "the new header is larger")
    assertEqual(B():Held(tip), 2, "the header and its gap held, no more")
  end)
end)

test("HoldingsTipPaint: test mode's placeholder draws the rule and the header font, and test mode off puts them away", function()
  -- red under: a placeholder painted without the separator or the header size, a repaint that makes
  -- a second rule, or a placeholder taken down with the larger font left on the client's string.
  with({ fonts = true }, function(h)
    local H = NS.HoldingsTip
    local tip = h.tooltip("LootHistoryTipPlaceholder")
    H._placeholderTip = tip
    local ok, err = pcall(function()
      H:ShowPlaceholder(true)
      assertEqual(tip.__lines[2].text, " ", "the spacer under the sample item")
      assertTrue(ruleShown(tip), "the rule")
      local fs = h.leftLine(tip, 3)
      assertEqual(select(2, fs:GetFont()), TDP.LINE_FONT.size + 2, "the header is larger")
      setTip("showTotal", false)
      M.__fireTimers()
      assertTrue(ruleShown(tip), "a settings repaint claims the rule again")
      assertEqual(#h.textures(tip), 3, "the same rule")
      assertEqual(B():Held(tip), 2, "the header and its gap held")
      H:ShowPlaceholder(false)
      assertTrue(fs:GetFontObject() == TDP.LINE_FONT, "test mode off: the font is back")
      M.__fireTimers()
      assertFalse(ruleShown(tip), "and the rule is down")
    end)
    H._placeholderTip, H._placeholderUp = nil, nil
    if not ok then error(err, 0) end
  end)
end)

-- ── forbidden and stand-down ──────────────────────────────────────────────────────────────────

test("HoldingsTipPaint: a forbidden tooltip is never touched", function()
  -- red under: a claim, a clear or a stand-down that reaches a forbidden tooltip's regions.
  with({ fonts = true }, function(h, tip)
    show(h, tip)
    local fs, tex = headerString(h, tip), B():RuleOf(tip)
    tip.forbidden = true
    h.hide(tip)
    M.__fireTimers()
    assertTrue(tex:IsShown() and fs:GetFontObject() ~= TDP.LINE_FONT, "a hide on a forbidden tooltip does nothing")
    assertFalse(B():Separator(tip, 2, { token = C.TIP_RULE_TOKEN }), "a claim on a forbidden tooltip draws no rule")
    assertFalse(B():LineFont(tip, h.leftLine(tip, 5), "gap", 6), "nor sizes a gap (F21)")
    assertTrue(h.leftLine(tip, 5):GetFontObject() == TDP.LINE_FONT, "the line keeps its font")
    B():ReleaseAll()
    assertTrue(tex:IsShown(), "nor the stand-down")
    tip.forbidden = false
    tip:ClearLines()
    assertTrue(fs:GetFontObject() == TDP.LINE_FONT, "writable again: the clear puts it back")
  end)
end)

test("HoldingsTipPaint: the stand-down takes every rule down and puts every header font back", function()
  -- red under: a Disable that leaves the hairline or the larger font on a shown tooltip.
  with({ fonts = true }, function(h, tip)
    show(h, tip)
    local fs = headerString(h, tip)
    NS.HoldingsTip:Disable()
    assertFalse(ruleShown(tip), "the rule is down")
    assertTrue(fs:GetFontObject() == TDP.LINE_FONT, "the font is back")
    NS.HoldingsTip:Enable()
  end)
end)

test("HoldingsTipPaint: a skin switch paints the rule again", function()
  -- red under: a rule painted once at creation and never again (skinning-§9), or the file's
  -- NS.Skin.OnLooksChanged subscription missing: the switch goes through the real skin seam.
  with(nil, function(h, tip)
    show(h, tip)
    local tex = B():RuleOf(tip)
    tex.__vertex = nil
    local ok, err = pcall(function()
      local skins = M.LibStub("LibKa0s-Skin-1.0"):Skins()
      NS.ApplySkinChoice("ka0s", skins[1].key); NS.ApplySkinChoice("ka0s", skins[2].key)
      assertTrue(tex.__vertex ~= nil, "repainted")
    end)
    NS.ApplySkinChoice()
    if not ok then error(err, 0) end
  end)
end)

-- ── test mode's placeholder clear of the toasts (feedback round F51) ─────────────────────────

-- Each feed slot of NS.Toasts._feeds gets a fake Feed (its public Frame and Stats only) whose
-- container is a frame on the kit's fake screen; nil leaves the slot empty. `live` 0 is an empty feed.
local function fakeFeed(scr, rect, live)
  local f = scr.frame{ left = rect[1], bottom = rect[2], width = rect[3], height = rect[4] }
  return { Frame = function() return f end, Stats = function() return { live = live or 1 } end }
end

--- Run `fn(scr, tip, H)` with test mode's placeholder on a 1920x1080 fake screen, the tooltip 200x100
--- and recording its points, and NS.Toasts._feeds emptied (each case fills it); all put back after.
-- The windows the placeholder also keeps clear of (#45 F51+), by module and public getter. onScreen
-- answers each getter from its `wins` table (keyed by getter name), so a case shows exactly the
-- windows it puts there and the shared harness's own windows never count.
local WIN_GETTERS = { { "Browser", "GetWindow" }, { "FarmPanel", "Window" }, { "FarmPanel", "SessionsWindow" },
  { "FarmDetails", "DetailsWindow" }, { "FarmDetails", "SummaryWindow" } }

local function onScreen(fn)
  with(nil, function(h)
    local H, feeds = NS.HoldingsTip, NS.Toasts._feeds
    local wins, savedGet = {}, {}
    for i, g in ipairs(WIN_GETTERS) do
      local mod = NS[g[1]]
      savedGet[i] = rawget(mod, g[2])
      mod[g[2]] = function() return wins[g[2]] end
    end
    local scr = dofile("tests/_kit/mock_screen.lua")(M, { width = 1920, height = 1080 })
    local tip = h.tooltip("LootHistoryTipPlaceholder")
    rawset(tip, "GetWidth", function() return 200 end)
    rawset(tip, "GetHeight", function() return 100 end)
    rawset(tip, "GetEffectiveScale", function() return 1 end)
    rawset(tip, "ClearAllPoints", function(self) self.__pts = {} end)
    rawset(tip, "SetPoint", function(self, ...) self.__pts[#self.__pts + 1] = { ... } end)
    local saved = {}
    for _, fid in ipairs(C.TOAST_FEEDS) do saved[fid] = feeds[fid]; feeds[fid] = nil end
    H._placeholderTip = tip
    local ok, err = pcall(fn, scr, tip, H, wins)
    for i, g in ipairs(WIN_GETTERS) do NS[g[1]][g[2]] = savedGet[i] end
    H:ShowPlaceholder(false)
    H._placeholderTip = nil
    for _, fid in ipairs(C.TOAST_FEEDS) do feeds[fid] = saved[fid] end
    scr.restore()
    if not ok then error(err, 0) end
  end)
end

local function spot(tip)
  local p = tip.__pts[#tip.__pts]
  return p[1] .. " " .. p[3] .. " " .. p[4] .. " " .. p[5]
end

local RIGHT_MID, LEFT_MID = "RIGHT RIGHT -80 0", "LEFT LEFT 80 0"
local TOP_MID, BOTTOM_MID = "TOP TOP 0 -80", "BOTTOM BOTTOM 0 80"

test("HoldingsTipPaint: test mode's placeholder takes the first spot that covers no shown toast (F51)", function()
  -- red under: a placeholder pinned right-middle over a toast, a spot order other than right, left,
  -- top, bottom, an empty or hidden feed counted as a toast, no fallback when every spot is
  -- covered, or a spot read once and kept when a feed moves.
  onScreen(function(scr, tip, H)
    local feeds = NS.Toasts._feeds
    H:ShowPlaceholder(true)
    assertEqual(spot(tip), RIGHT_MID, "no feed shown: right-middle")
    assertEqual(#tip.__pts, 1, "one point")
    feeds.main = fakeFeed(scr, { 1600, 400, 320, 300 })
    H.PaintPlaceholder()
    assertEqual(spot(tip), LEFT_MID, "a feed at the right: left-middle (re-read on the repaint)")
    feeds.main = fakeFeed(scr, { 1600, 400, 320, 300 }, 0)
    H.PaintPlaceholder()
    assertEqual(spot(tip), RIGHT_MID, "an empty feed is no toast")
    feeds.main = fakeFeed(scr, { 1600, 400, 320, 300 })
    feeds.main:Frame():Hide()
    H.PaintPlaceholder()
    assertEqual(spot(tip), RIGHT_MID, "nor a hidden one")
    feeds.main = fakeFeed(scr, { 1600, 400, 320, 300 })
    feeds.progress = fakeFeed(scr, { 40, 400, 320, 300 })
    H.PaintPlaceholder()
    assertEqual(spot(tip), TOP_MID, "right and left taken: top-center")
    feeds.extra = fakeFeed(scr, { 800, 850, 320, 200 })
    H.PaintPlaceholder()
    assertEqual(spot(tip), BOTTOM_MID, "right, left and top taken: bottom-center")
    feeds.extra = fakeFeed(scr, { 800, 50, 320, 1000 })
    H.PaintPlaceholder()
    assertEqual(spot(tip), RIGHT_MID, "all four taken: right-middle")
    feeds.main, feeds.progress, feeds.extra = nil, { Frame = function() return nil end }, nil
    H.PaintPlaceholder()
    assertEqual(spot(tip), RIGHT_MID, "a feed not built yet (no container) is no toast")
    assertTrue(tip:IsShown(), "shown throughout")
  end)
end)

test("HoldingsTipPaint: test mode's placeholder keeps clear of the History window while it shows (#45 F51+)", function()
  -- red under: a placement that reads only the toast feeds.
  onScreen(function(scr, tip, H, wins)
    wins.GetWindow = scr.frame{ left = 1300, bottom = 200, width = 600, height = 700 }
    H:ShowPlaceholder(true)
    assertEqual(spot(tip), LEFT_MID, "the History window at the right: left-middle")
    wins.GetWindow:Hide()
    H.PaintPlaceholder()
    assertEqual(spot(tip), RIGHT_MID, "a hidden window is no obstacle")
    wins.GetWindow = nil
    H.PaintPlaceholder()
    assertEqual(spot(tip), RIGHT_MID, "nor one never built")
  end)
end)

test("HoldingsTipPaint: test mode's placeholder keeps clear of each farm window while it shows (#45 F51+)", function()
  -- red under: a farm window (the panel, its sessions list, Details or Summary) left out.
  for _, key in ipairs({ "Window", "SessionsWindow", "DetailsWindow", "SummaryWindow" }) do
    onScreen(function(scr, tip, H, wins)
      wins[key] = scr.frame{ left = 1500, bottom = 450, width = 400, height = 200 }
      H:ShowPlaceholder(true)
      assertEqual(spot(tip), LEFT_MID, key .. " at the right: left-middle")
      wins[key]:Hide()
      H.PaintPlaceholder()
      assertEqual(spot(tip), RIGHT_MID, key .. " hidden: right-middle")
    end)
  end
end)

test("HoldingsTipPaint: every spot taken, the placeholder takes the least overlapped one (#45 F51+)", function()
  -- red under: the right-middle fallback whatever the overlap, or a tie not kept on the earlier spot.
  -- The tooltip is 200x100 on 1920x1080:
  -- right-middle 1640..1840 x 490..590, left-middle 80..280 x 490..590, top 860..1060 x 900..1000,
  -- bottom 860..1060 x 80..180.
  onScreen(function(scr, tip, H, wins)
    local feeds = NS.Toasts._feeds
    feeds.main = fakeFeed(scr, { 1600, 400, 320, 300 })                         -- right: all of it
    wins.GetWindow = scr.frame{ left = 0, bottom = 540, width = 300, height = 300 } -- left: half
    wins.Window = scr.frame{ left = 800, bottom = 850, width = 400, height = 200 }  -- top: all
    wins.SessionsWindow = scr.frame{ left = 800, bottom = 50, width = 400, height = 200 } -- bottom: all
    H:ShowPlaceholder(true)
    assertEqual(spot(tip), LEFT_MID, "left-middle, half covered, beats three fully covered spots")
    wins.SessionsWindow = scr.frame{ left = 800, bottom = 50, width = 400, height = 60 } -- bottom: 30 of 100
    H.PaintPlaceholder()
    assertEqual(spot(tip), BOTTOM_MID, "bottom-center, under a third covered, beats left-middle's half")
    wins.SessionsWindow = scr.frame{ left = 800, bottom = 50, width = 400, height = 80 } -- bottom: half
    H.PaintPlaceholder()
    assertEqual(spot(tip), LEFT_MID, "a tie keeps the earlier spot")
  end)
end)

test("HoldingsTipPaint: test mode's placeholder still paints with no Toasts module (F51)", function()
  -- red under: a placement that indexes NS.Toasts unguarded.
  onScreen(function(_, tip, H)
    local saved = NS.Toasts
    NS.Toasts = nil
    local ok, err = pcall(function()
      H:ShowPlaceholder(true)
      assertTrue(tip:IsShown(), "shown")
      assertEqual(spot(tip), RIGHT_MID, "right-middle")
      assertEqual(tip.__lines[1].text, NS.L["Sample item"], "painted")
    end)
    NS.Toasts = saved
    if not ok then error(err, 0) end
  end)
end)
