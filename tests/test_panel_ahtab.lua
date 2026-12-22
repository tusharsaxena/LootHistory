-- tests/test_panel_ahtab.lua — the General page's AH price tab: its structure (one slot per source,
-- the pooled host, the reorder controller, a drag) and its writes. Peeled verbatim from
-- tests/test_panel.lua along its AH price tab seam (AT-2, SF 2026-12-10), which had passed its
-- 1300-line re-check; no case changed. tests/test_panel_auction.lua pins what each row says against
-- its golden. It runs straight after tests/test_panel.lua, so it meets the same panel state.

local T = _G.LH_TEST
local NS, mocks, Loader = T.NS, T.mocks, T.Loader
local test, assertEqual, assertTrue, assertFalse =
  T.test, T.assertEqual, T.assertTrue, T.assertFalse

local S = dofile("tests/panel_support.lua")
local AceGUI        = S.AceGUI
local clickTab      = S.clickTab
local homeTab       = S.homeTab
local findByLabel   = S.findByLabel
local tabAt         = S.tabAt

-- ── the AH price tab ─────────────────────────────────────────────────────────────────────────

--- Render the AH price tab and hand back its context.
-- The pooled list's shown handles and its row boxes (LibKa0s#161: the rows, handles and boxes are the
-- list's own frames, `list.frames`, a row past the count hidden).
local function handlesShown(list)
  local n = 0
  for _, f in ipairs(list.frames) do if f:IsShown() and f.handle and f.handle:IsShown() then n = n + 1 end end
  return n
end
local function boxed(list)
  local n = 0
  for _, f in ipairs(list.frames) do if f:IsShown() and f.box then n = n + 1 end end
  return n
end

local function ahTab()
  local ctx = NS.Panel.general
  clickTab(mocks.__subcategories["General"], ctx, tabAt("AH price"))
  return ctx
end

test("Panel: the AH price tab draws one reusable row slot per known price source", function()
  local ctx = ahTab()
  assertEqual(ctx.activeTab, "AH price", "tab 4 is AH price")
  assertTrue(ctx._priRows ~= nil, "the row slots must be created")
  assertEqual(#ctx._priRows, #NS.Constants.AUCTION_KEYS,
    "one slot per key, created ONCE and repainted in place — this page froze the client at ~213 " ..
    "frames before the slots were pooled (docs/settings-panel.md)")
  homeTab(ctx)
end)

test("Panel: the price table's column headers are sentence case (item 020)", function()
  -- LOO-L11 (XC-06): "Price module", like every other label on the panel. The headers are raw
  -- FontStrings on the pooled host, which the headless mock does not read back, so the source is.
  local src = Loader.readFile("settings/PanelAuction.lua")
  assertTrue(src:find('header(ACOL.module, "Price module")', 1, true) ~= nil, "Price module header")
  assertTrue(src:find('"Price Module"', 1, true) == nil, "a Title Case header is left")
end)

test("Panel: the pooled slots survive the tab strip — a second visit re-allocates nothing",
  function()
    -- THE REASON THIS PAGE KEPT ITS OWN OnShow BEFORE R6, preserved through the merge. A tab click
    -- runs ClearScroll, which hands every AceGUI child back to the pool; the price host is this
    -- addon's own raw frame and is re-parented rather than released, so the eleven slots and their
    -- frames are created once for the session.
    -- red under: parenting the slots to an AceGUI SimpleGroup added to the scroll (they would be
    -- orphaned onto a pooled frame), or rebuilding them on every render.
    local ctx = ahTab()
    local rows, host, firstFrame = ctx._priRows, ctx._priHost, ctx._priRows[1].frame
    homeTab(ctx)
    ahTab()
    assertTrue(ctx._priRows == rows, "the slot table must be the same table")
    assertTrue(ctx._priHost == host, "and the host the same frame")
    assertTrue(ctx._priRows[1].frame == firstFrame, "and every row frame the same frame")
    homeTab(ctx)
  end)

test("Panel: the price host is parked off the page while another tab is on screen", function()
  -- The other half of keeping a raw frame across a re-render: it is not released by ClearScroll, so
  -- it has to be hidden and unparented by hand or it floats over whichever tab is drawn next.
  -- red under: dropping the park block at the top of renderGeneral.
  local ctx = ahTab()
  assertTrue(ctx._priHost:IsShown(), "the host is shown while its own tab is")
  homeTab(ctx)
  assertFalse(ctx._priHost:IsShown(), "and hidden the moment another tab is drawn")
end)

test("options-ui-§19: releasing the Price-sources placeholder outside renderGeneral parks " ..
  "ctx._priHost on ctx.panel, hidden", function()
  -- The rule's undo lives on the placeholder's own OnRelease, so a release that never passes
  -- through renderGeneral (the panel torn down, a library-side clear) still parks the host.
  -- red under: removing the placeholder's OnRelease callback in buildAuctionTable.
  -- The kit's stub frame answers GetParent with itself, so the host gets a parent recorder for the
  -- length of this case (rawset, then rawset nil: the kit's documented spy pattern).
  local ctx = ahTab()
  homeTab(ctx)
  local host = ctx._priHost
  rawset(host, "SetParent", function(self, p) self.__lhParent = p; return self end)
  rawset(host, "GetParent", function(self) return self.__lhParent end)
  ahTab()
  local placeholder
  for _, w in ipairs(AceGUI.__created) do
    if w.frame ~= nil and w.frame == host:GetParent() then placeholder = w end
  end
  assertTrue(placeholder ~= nil, "the host sits on a placeholder this render created")
  AceGUI:Release(placeholder)
  assertTrue(host:GetParent() == ctx.panel, "released placeholder hands the host back to the panel")
  assertFalse(host:IsShown(), "and the parked host is hidden")
  homeTab(ctx)
  rawset(host, "SetParent", nil); rawset(host, "GetParent", nil); host.__lhParent = nil
end)

test("Panel: the AH price tab renders its own schema row and no other tab's", function()
  local ctx = ahTab()
  local created = {}
  for _, w in ipairs(AceGUI.__created) do created[#created + 1] = w end
  assertTrue(findByLabel(created, "Enable AH pricing") ~= nil,
    "the master enable checkbox is the one schema row this tab draws")
  homeTab(ctx)
end)

test("Panel: the cascade is a reorder list — a handle per draggable row, a box under every row",
  function()
    -- options-ui-§18. The ▲▼ arrows are gone (anti-pattern #75); the library owns the handle, the
    -- bounded box and the drag. Every row is REGISTERED — an inert one is still a place a drag can
    -- land and still one of the blocks the list is made of — but only the collecting partition is
    -- draggable, which is what `boundary` enforces.
    -- red under: registering only the draggable rows, dropping the boundary, or drawing a host-side
    -- row background beside the library's.
    local ctx = ahTab()
    local list = ctx._priList
    assertTrue(list ~= nil, "the tab must build a reorder list")
    assertEqual(#list.rows, #NS.Constants.AUCTION_KEYS, "every slot is registered, in display order")
    assertEqual(boxed(list), #NS.Constants.AUCTION_KEYS, "and every one of them is boxed")

    -- No provider addon is present in the harness, so every source partitions to "not installed":
    -- nothing is draggable and the boundary is zero. That IS the invariant — handles follow the
    -- collecting partition, never the row count.
    local capture = NS.db.profile.settings.auction.capture or {}
    local collecting = 0
    for _, tag in ipairs(NS.AuctionPrice:ReconcilePriority()) do
      local prov = tag:match("^(.-):")
      if NS.AuctionPrice:IsProviderAvailable(prov) and capture[tag] then
        collecting = collecting + 1
      end
    end
    assertEqual(list.boundary, collecting, "the boundary is the collecting partition's size")
    assertEqual(handlesShown(list), collecting, "a handle only where a drag has meaning")
    homeTab(ctx)
  end)

test("Panel: the host draws no row chrome of its own — the library owns the box and the handle",
  function()
    -- The adoption cost options-ui-§18 names: a host that keeps its own row fill and border ends up
    -- with two of each. This addon never drew one, and this is what stops one appearing.
    -- red under: adding a SetBackdrop / row-background texture to the price rows, or passing
    -- `rowBox = false` and drawing it host-side.
    -- The price rows live in settings/PanelAuction.lua; settings/Panel.lua stays swept as their host.
    for _, path in ipairs({ "settings/PanelAuction.lua", "settings/Panel.lua" }) do
      local src = Loader.readFile(path)
      assertTrue(src:find("SetBackdrop", 1, true) == nil, path .. ": no host-drawn row background")
      assertTrue(src:find("rowBox", 1, true) == nil, path .. ": the library's box is never suppressed")
      assertTrue(src:find("ARR_UP", 1, true) == nil and src:find("ensureArrows", 1, true) == nil,
        path .. ": the reorder arrows must be gone, not merely hidden (anti-pattern #75)")
    end
  end)

test("Panel: a drag is one splice to index, and it repaints", function()
  -- `onMove(from, to)` is the whole contract, and it must be a splice — one write, one re-render —
  -- rather than a run of adjacent swaps. Driven through the controller's own hook, with the
  -- partition forced so there is something to drag.
  -- red under: expressing the move as repeated swaps (each would write and announce), or forgetting
  -- the repaint (the row would snap back to where it was on the next paint).
  local savedAvail = NS.AuctionPrice.IsProviderAvailable
  local savedCapture = NS.Schema:Get("settings.auction.capture")
  NS.AuctionPrice.IsProviderAvailable = function() return true end
  NS.Schema:Set("settings.auction.capture", { ["auctionator:minbuyout"] = true,
    ["tsm:dbmarket"] = true, ["tsm:dbminbuyout"] = true, ["oribos:market"] = true })

  local ctx = ahTab()
  local list = ctx._priList
  local built, binds = list:Stats().built, list:Stats().binds
  assertEqual(list.boundary, 4, "four sources are collecting, so four rows are draggable")
  local collecting = {}
  for _, tag in ipairs(NS.AuctionPrice:ReconcilePriority()) do
    if #collecting < 4 then collecting[#collecting + 1] = tag end
  end
  local moving = collecting[1]
  list.onMove(1, 4)

  local after = NS.AuctionPrice:ReconcilePriority()
  local pos
  for i, tag in ipairs(after) do if tag == moving then pos = i end end
  assertEqual(pos, 4, "the row landed at index 4 in one move, not three")
  -- LibKa0s#161: the repaint is the same pooled list binding its rows again, never a new one.
  assertTrue(ctx._priList == list, "the repaint keeps the pooled list")
  assertEqual(list:Stats().built, built, "and makes no row")
  assertTrue(list:Stats().binds >= binds + #NS.Constants.AUCTION_KEYS, "it binds every row again")

  NS.AuctionPrice.IsProviderAvailable = savedAvail
  NS.Schema:Set("settings.auction.capture", savedCapture)
  homeTab(ctx)
end)

test("Panel: the pooled list outlives a render of another tab, its rows kept, and a drag is ended at the TOP", function()
  -- LibKa0s#161: the rows, handles and boxes are the list's own frames on the session's host, so a
  -- render of another tab (ClearScroll) cannot reclaim them, and coming back binds them again. The
  -- render still ends a drag in flight before it clears the scroll.
  -- red under: a list made per render (a frame leak per visit), rows lost on another tab's render, or
  -- cancelReorder moved below O.ClearScroll.
  local ctx = ahTab()
  local list = ctx._priList
  local built = list:Stats().built
  homeTab(ctx)                                    -- render another tab
  assertEqual(ctx._priList, nil, "off the page while another tab is drawn")
  assertEqual(#list.frames, built, "its rows kept")
  ahTab()
  assertTrue(ctx._priList == list, "the same list back")
  assertEqual(list:Stats().built, built, "no row made again")
  assertEqual(boxed(list), #NS.Constants.AUCTION_KEYS, "every row boxed again")
  homeTab(ctx)

  local src = Loader.readFile("settings/Panel.lua")
  local cancelAt = src:find("cancelReorder(ctx)", src:find("local function renderGeneral"), true)
  local clearAt  = src:find("O.ClearScroll(ctx)", src:find("local function renderGeneral"), true)
  assertTrue(cancelAt ~= nil and clearAt ~= nil and cancelAt < clearAt,
    "renderGeneral must cancel BEFORE it clears the scroll")
end)

test("Panel: toggling a source's Enabled box writes the capture set and repaints", function()
  local ctx = ahTab()
  local saved = NS.Schema:Get("settings.auction.capture")
  local row = ctx._priRows[1]
  local tag = row._tag
  assertTrue(tag ~= nil, "the slot must be bound to a tag")
  row.check:__fire("OnValueChanged", true)
  assertEqual(NS.Schema:Get("settings.auction.capture")[tag], true)
  row.check:__fire("OnValueChanged", false)
  assertEqual(NS.Schema:Get("settings.auction.capture")[tag], nil,
    "unticking drops the key rather than storing false")
  NS.Schema:Set("settings.auction.capture", saved)
  homeTab(ctx)
end)

-- The two AH price cases that sat at the foot of tests/test_panel.lua, moved with the tab (AT-2).

test("Panel: the AH status colors are saturated, not muted", function()
  -- Reported from the game with a screenshot on 2026-09-09: the green/yellow/red read as three
  -- shades of gray-brown on the panel's near-black backdrop. They were {0.46,0.60,0.46},
  -- {0.66,0.62,0.42} and {0.62,0.45,0.45}, and the comment above them called that "extremely
  -- muted" approvingly.
  --
  -- The values carry twice -- the Status text and the tick marks, whose tint is baked into the |T
  -- escape because an inline texture is not reached by SetTextColor -- so a muted value here is a
  -- muted mark as well as muted text. Since the skin (LH-04) the values are the skin's sem.status*
  -- tokens, mapped by the file-local STATUS_TOKEN: a source scan finds the mapping, the facade
  -- answers the Ka0s Default values.
  -- red under: any of the three dropping back below a peak channel of 0.9, or the mapping moving.
  local f = assert(io.open("settings/PanelAuction.lua", "r"))
  local src = f:read("*a"); f:close()
  assertTrue(src:find("local STATUS_TOKEN = {", 1, true) ~= nil, "STATUS_TOKEN is no longer a table literal")
  local seen = 0
  for name, token in src:gmatch("(%a[%w]*)%s*=%s*\"(sem%.status%a+)\"") do
    if name == "collecting" or name == "notcollecting" or name == "notinstalled" then
      seen = seen + 1
      local r, g, b = NS.Skin.Color(token)
      local peak = math.max(r, g, b)
      assertTrue(peak >= 0.9,
        ("%s (%s) peaks at %.2f — that is a muted tint, and it tints the mark too"):format(name, token, peak))
    end
  end
  assertEqual(seen, 3, "expected three status colors; the scan needs updating")
end)

test("Panel: AH price: the price-sources note has the standard row gap under it (LibKa0s#127)", function()
  -- Characterization: the raw Label and its copied 8 become TextRow{gapBelow = true}; the gap is
  -- ROW_VSPACER either way.
  local ctx = ahTab()
  local note
  for i = #AceGUI.__created, 1, -1 do
    local w = AceGUI.__created[i]
    if w.type == "Label" and type(w.text) == "string" and w.text:find("Tick a source to collect", 1, true) then
      note = w; break
    end
  end
  assertTrue(note ~= nil, "the note is drawn")
  assertEqual(S.gapUnder(note), NS.Options.ROW_VSPACER, "the note's gap")
  homeTab(ctx)
end)
