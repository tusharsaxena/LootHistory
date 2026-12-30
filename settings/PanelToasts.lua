local _, NS = ...
NS.ToastsPage = NS.ToastsPage or {}
local TP = NS.ToastsPage
local C = NS.Constants
local O = NS.Options
-- Load-time upvalue: settings/Panel.lua loads above this file and publishes the set picker.
local makeMultiCheck = NS.Panel._makeMultiCheck

-- The Toasts page (#38, toast spec docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md §9.1;
-- D23, options-ui-§13/§14). The BANNER picks the feed every tab edits, and is the page's only picker:
-- the mockup's feed tabs became the banner, and the strip holds the sections (General, Presets, Layout,
-- Style, Motion, Countdown, Behavior; F28 keeps the banner the one picker, options-ui-§13/§14). The
-- Layout tab is a host tab keyed by its group: settings/PanelToastLayout.lua draws its editor. The
-- Presets tab (#47) is a host tab of its own, second: settings/PanelToastPresets.lua draws it. The
-- pick is session state, never stored; each render hands it to the rows filter as the page ctx's
-- `unit` (settings/OptionsSetup.lua rowsForPage), so every control on screen is bound to that feed's
-- own path. Picking a feed keeps the tab.
--
-- THE ACTS sit on the General tab (options-ui-§14's escape): Test feed, Unlock/Lock and Reset feed.
-- Reset style to skin closes the Style tab. The Hide sources picker is host-drawn under the Behavior
-- tab's Details subsection, as General's Record data from is. The page Defaults resets all three feeds and the
-- alert row; the addon's global reset resets them as part of the profile.

local L = NS.L
local selected = "main"   -- the banner's pick: session state
local rendering = false   -- true while render runs: a write it makes (a leave's restore) redraws nothing
local lastTab             -- the tab the last render drew, so a render can tell the Presets tab was left

-- The Presets tab's key (#47): settings/PanelToastPresets.lua draws it, second, before Layout.
TP.PRESETS_TAB = "Presets"

--- The feed the page edits now.
function TP.Selected() return selected end

local function redraw()
  if TP.ctx and not rendering then O.RefreshPanel(TP.ctx, true) end
end

--- Redraw the page when it shows (an unlock made elsewhere, review of F32); a hidden page redraws on
--- its next show anyway.
function TP.Refresh()
  local ctx = TP.ctx
  local panel = ctx and ctx.panel
  if panel and panel.IsShown and panel:IsShown() then redraw() end
end

-- A banner act refuses with the addon's one refusal line while it stands down (review of F32): the
-- band is drawn outside the tabs, so the tabs' disabled notice does not gray it.
local function guarded(fn)
  return function()
    local line = NS.RefusalLine and NS.RefusalLine()
    if line then return NS.Print(line) end
    return fn()
  end
end

--- Pick feed `fid` in the banner (an unknown key is refused); the tab is kept.
function TP.Select(fid)
  if not C.TOAST_FEED_LABEL[fid] then return false end
  selected = fid
  redraw()
  return true
end

local function prefix(fid) return "settings.toasts.feeds." .. fid .. "." end

--- The banner's *New feed*: the first feed that is off is turned on and selected. With none left it
--- says so and changes nothing.
function TP.AddFeed()
  for _, fid in ipairs(C.TOAST_FEEDS) do
    if NS.Schema:Get(prefix(fid) .. "enabled") ~= true then
      NS.Schema:Set(prefix(fid) .. "enabled", true)
      return TP.Select(fid)
    end
  end
  NS.Print(L["All three feeds are on."])
  return false
end

--- Every row of feed `fid` back to its default, as one bulk reset (debug-logging-§10).
function TP.ResetFeed(fid)
  local S = NS.Schema
  S.BulkBegin("reset", fid)
  local ok, err = pcall(function()
    for _, row in ipairs(S.Schema) do
      if row.page == NS.SchemaToasts.PAGE and row.feed == fid then S:ApplyDefault(row) end
    end
  end)
  S.BulkEnd("reset", fid, not ok)
  NS.SchemaToasts.FlushChanged()
  if ok and NS.ToastLayoutPage then NS.ToastLayoutPage.DropUnsaved(fid) end   -- typed and not saved: reset too
  redraw()
  if not ok then error(err, 0) end
  return true
end

--- Reset style to skin (D12): every Style `FromSkin` companion of feed `fid` on, in one batch inside
--- one bulk bracket, so the feeds hear one SETTINGS_CHANGED. The stored picks stay where they are.
function TP.ResetStyle(fid)
  local entries = {}
  for _, path in ipairs(NS.SchemaToasts.StyleCompanions(fid)) do
    entries[#entries + 1] = { path = path, value = true }
  end
  local S = NS.Schema
  S.BulkBegin("reset", fid)
  local done, ok = pcall(S.SetMany, S, entries)
  S.BulkEnd("reset", fid, nil, not done or nil)
  NS.SchemaToasts.FlushChanged()
  if not done then error(ok, 0) end
  if TP.ctx and O.RefreshScalars then O.RefreshScalars() end
  return ok
end

--- The Unlock act: unlock (or lock) the feed; a refused unlock says it could not, and redraws nothing.
function TP.ToggleUnlock(fid)
  local want = not NS.State.toastUnlocked[fid]
  local unlocked = NS.Toasts:SetUnlocked(fid, want)
  if want and not unlocked then
    NS.Print(L["The feed cannot be unlocked now."])
    return false   -- nothing changed, so the page keeps its Unlock button
  end
  redraw()   -- the button now reads Lock, or Unlock again
  return unlocked
end

if type(StaticPopupDialogs) == "table" then
  StaticPopupDialogs["KA0S_LOOTHISTORY_RESET_FEED"] = {
    text = "Put every setting of the %s back to its default?",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(_, data)
      if not (data and data.fid) then return end
      if O.RefuseInCombat("reset", data.fid) then return end   -- options-ui-§2: asked again on the accept
      TP.ResetFeed(data.fid)
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
    preferredIndex = 3,
  }
end

--- Reset feed...'s press: refused in combat through the library (options-ui-§2, LibKa0s Options 41),
--- then asks first, or resets at once where nothing can ask. The accept asks the refusal again.
function TP.ConfirmReset(fid)
  if O.RefuseInCombat("reset", fid) then return end
  local label = C.TOAST_FEED_LABEL[fid]:lower()
  if type(StaticPopup_Show) == "function" then
    StaticPopup_Show("KA0S_LOOTHISTORY_RESET_FEED", label, nil, { fid = fid })
  else
    TP.ResetFeed(fid)
  end
end

-- ── the host-drawn blocks ────────────────────────────────────────────────────────────────────

-- F32 (options-ui-§14): the band's one row carries the picker, the create control and the feed's acts,
-- New feed first; the library's banner holds four acts beside the picker (OptionsTabs 18).
local function bannerActs()
  local fid = selected
  local unlocked = NS.State.toastUnlocked[fid] and true or false
  return {
    { text = L["New feed"], tooltip = L["Turn on the next feed that is off, and edit it."],
      onClick = function() TP.AddFeed() end },
    { text = L["Test feed"], tooltip = L["Show one sample toast of each kind this feed shows, even while it is off."],
      onClick = guarded(function() NS.Toasts:Test(fid) end) },
    { text = unlocked and L["Lock"] or L["Unlock"],
      tooltip = unlocked and L["Stop moving this feed. Its place is saved as the nudge."]
        or L["Show this feed with a handle, and drag it where you want it."],
      onClick = guarded(function() TP.ToggleUnlock(fid) end) },
    { text = L["Reset feed\226\128\166"],
      tooltip = L["Put every setting of this feed back to its default. Asks first."],
      onClick = function() TP.ConfirmReset(fid) end },
  }
end

local function styleActs(ctx)
  local fid = selected
  O.InlineButtonPair(ctx,
    { text = L["Reset style to skin"],
      tooltip = L["Turn every Use the skin's option of this feed back on. The picks you made are kept."],
      onClick = function() TP.ResetStyle(fid) end }, nil)
end

TP.AFTER_GROUP = { Style = styleActs }

local function drawHideSources(ctx)
  local row = NS.Schema:FindRow(prefix(selected) .. "hideSources")
  local scroll = O.EnsureScroll(ctx)
  if row and scroll and makeMultiCheck then makeMultiCheck(ctx, row, scroll) end
end

-- ── the render ───────────────────────────────────────────────────────────────────────────────

-- The Layout tab's editor (F20), reached at call time: settings/PanelToastLayout.lua loads below.
local function drawLayout(ctx) NS.ToastLayoutPage.Draw(ctx) end
-- The Presets tab (#47), reached at call time: settings/PanelToastPresets.lua loads below.
local function drawPresetsTab(ctx) NS.ToastPresetsTab.Draw(ctx) end

local TAB_OPTS = {
  afterSubgroup = { Details = drawHideSources },
  tabs = {
    { key = TP.PRESETS_TAB, label = L["Presets"], before = "Layout", render = drawPresetsTab,
      tooltip = L["Set where all three toast feeds sit and what they show in one go, previewed on your "
        .. "screen first."] },
    { key = "Layout", label = "Layout", render = drawLayout },
  },
  disabledFor = function() return NS.AddonIsOff and NS.AddonIsOff() end,
  disabledNotice = "Loot History is disabled. Nothing here takes effect until Enable Loot History is ticked "
    .. "(the General page > Master controls).",
  rerender = function(ctx) O.RefreshPanel(ctx, true) end,
}

--- A render that finds the page moved off the Presets tab ends the preview that tab put up (#47 P3):
--- a tab click sets `ctx.activeTab` and re-renders through TAB_OPTS.rerender, so this is the leave.
local function noteTab(ctx)
  local now = ctx.activeTab
  if lastTab == TP.PRESETS_TAB and now ~= TP.PRESETS_TAB and NS.ToastPresetsTab then
    NS.ToastPresetsTab.Leave()
  end
  lastTab = now
end

local function draw(ctx)
  -- The Layout tab's reorder controller first, before any widget is made (options-ui-§18).
  if NS.ToastLayoutPage then NS.ToastLayoutPage.Cancel(ctx) end
  O.ClearScroll(ctx)
  ctx.unit = selected
  -- No Feed banner on the Presets tab (#47 P4, a ratified options-ui-§14 deviation): a preset sets
  -- all three feeds, and a banner act taken during its preview would be undone by the restore.
  if ctx.activeTab ~= TP.PRESETS_TAB then
    O.PageBanner(ctx, {
      label = L["Feed"], list = C.TOAST_FEED_LABEL, order = C.TOAST_FEEDS, value = selected,
      tooltip = L["The feed every tab below edits."],
      onSelect = function(fid) TP.Select(fid) end,
      acts = bannerActs(),
    })
  end
  O.RenderTabbedSchema(ctx, NS.SchemaToasts.PAGE, TP.AFTER_GROUP, nil, TAB_OPTS)
  lastTab = ctx.activeTab   -- as settled: the first render of a fresh page lands on General
  if ctx.scroll and ctx.scroll.DoLayout then ctx.scroll:DoLayout() end
end

local function render(ctx)
  rendering = true
  local ok, err = pcall(function()
    noteTab(ctx)
    draw(ctx)
  end)
  rendering = false
  if not ok then error(err, 0) end
end
TP._render = render   -- tests only

TP.DEFAULTS_TOOLTIP = "Restore every setting of all three toast feeds, and the Blizzard alert option, to "
  .. "their defaults. Other pages are not changed."

--- The page builder (settings/Panel.lua P:Register, between General and Profiles).
function TP.Build(mainCategory)
  local ctx = O.CreatePanel(nil, "Toasts", {
    pageKey = NS.SchemaToasts.PAGE, defaultsButton = true,
    defaultsTooltip = TP.DEFAULTS_TOOLTIP .. " " .. O.KEYBINDS_UNCHANGED,
  })
  TP.ctx = ctx
  ctx.rebuilders = {}
  ctx.panel.defaultsOnClick = function()
    if O.RefuseInCombat("defaults", NS.SchemaToasts.PAGE) then return end
    -- Every text box of this addon's settings is on this page's Layout tab, on rows with no path, which
    -- RestoreDefaults cannot tell are its own: their unsaved text goes with the reset (options-ui-§36).
    O.DropSaveDrafts()
    O.RestoreDefaults(NS.SchemaToasts.PAGE, ctx)
    redraw()
  end
  O.SetRenderer(ctx, render)
  -- Closing Settings, or moving to another page, ends the Presets tab's preview (#47 P3).
  if ctx.panel.HookScript then
    ctx.panel:HookScript("OnHide", function() if NS.ToastPresetsTab then NS.ToastPresetsTab.Leave() end end)
  end
  Settings.RegisterCanvasLayoutSubcategory(mainCategory, ctx.panel, "Toasts")
end
