-- LibKa0s-Options-1.0 — the schema composers: one declaration expands into the canonical block.
--
-- Nine addons were about to hand-write the same six font rows, the same four border rows, the same
-- four bar rows and the same eight master controls, and each copy would have been defensible on its
-- own. The SET of them is the drift this library was extracted to end: color before flags here, no
-- shadow there, "Font Outline" in one addon and "Font flags" in the next, thickness in px on one
-- page and unlabeled on another. options-ui-§15, §16 and §17 say what the blocks are; this file is
-- what makes nine copies of them identical without nine people agreeing to be careful.
--
-- ── EVERY COMPOSER IS A PURE FUNCTION RETURNING AN ARRAY OF ORDINARY SCHEMA ROWS ───────────────
--
-- It creates no widget, touches no AceGUI and reads no state. That is the whole design: what comes
-- out is indistinguishable from hand-written rows, so `rowsForPage`, `applyDefault`,
-- `RestoreDefaults`, the CLI and the reset sweep all keep working with nothing added to them -- and
-- the composers themselves are testable with no mock at all. A composer that RENDERED would have
-- had to take a ctx, and every one of those seams would have needed a second implementation.
--
-- It also never mutates what it is handed. A host hoists its spec (and its `extra` rows) to a file
-- constant and re-renders freely, which is the same promise `afterGroup` and `pairWith` make in
-- OptionsWidgets.lua and for the same reason.
--
-- Part of the Options major rather than a major of its own, and guarded with the same multi-file
-- idiom as OptionsWidgets.lua and OptionsScroll.lua: composers from one vendored copy paired with a
-- flow engine from another would emit row fields the engine does not read, and nothing would say so.

local lib = LibStub and LibStub("LibKa0s-Options-1.0", true)
if not lib then return end

local COMPOSE_MINOR = 23
-- Minor 8: O.StrataTooltip(values[, strings]), the one tooltip every player strata row carries
-- (frame-layering-§1, options-ui-§16).
-- Minor 9: MasterControls takes `notes`, `resetPositionTooltip` and `lockIsPreview`, the only ways a
-- host extends the composed words; the alpha row reads Master opacity (stored leaf unchanged); and
-- with Lock frame omitted, Minimap button packs beside Debug console (options-ui-§15, v2.88.0).
-- Minor 10: the group composers take `tooltips` beside `labels`, replacing a leaf's tooltip where the
-- canonical words misdescribe the host's wiring; a swatch keeps its class-color sentence after it,
-- and MasterControls ignores the field (options-ui-§16, v2.88.0).
-- Minor 11: O.ResetAllTooltip(tail), the Reset all settings tooltip for the General page's header
-- Defaults, read from the descriptor exactly as the button reads it (options-ui-§12, U-04).
-- Minor 12: FontGroup, BorderGroup and BarGroup take an opt-in `fromSkin = true`, which adds one
-- companion bool `<key>FromSkin` ("Use the skin's font / border / texture", default false) after the
-- canonical rows. While it is set the media picker is disabled and shows the skin's value, read at
-- call time (LK-07 of the skinning run, the owner's ruling R3). No sentinel enters a media list.
-- Minor 13: BorderGroup takes `fromSkin = "icon"` (LK-04 of Ka0sAddonsCommonTasks
-- docs/2026-10-29-SKINNING_ROLLOUT, gap DW-G14): the same companion, following the skin's icon
-- border family (`icon.borderStyle`, `icon.borderSize`, SkinDefs minor 15) rather than the bar's,
-- and governing the thickness slider as well as the style picker. `fromSkin = true` is unchanged.
-- Minor 14 (LK-04 of Ka0sAddonsCommonTasks docs/2026-10-30-SKIN_FONTS_AND_FEEDBACK, the owner's ruling
-- D-07): FontGroup takes `flagsFromSkin = true`, which leads the Font flags row with "From skin" (the
-- Skin major's FROM_SKIN, "@skin") and makes it the row's default; the host draws with
-- `S.FontFlags(stored)` (LibKa0s-Skin-1.0 SkinPaintExtras minor 7), which resolves it through the
-- owner's Font outline and lets a picked flag win. A flags value is a CLI value, not a media path, so
-- the sentinel is honest here. `fromSkin = true, flagsFromSkin = true` is the minimum font setting
-- D-07 asks of every element: face (with "Use the skin's font"), size, color with its class-color
-- companion, flags with From skin, and shadow. Without `flagsFromSkin` the block is minor 13's.
-- Minor 15 (LibKa0s#59, ruling U-14): O.PositionBlock(spec), the X | Y offset pair under its
-- subgroup's heading with a Reset position hook for RenderRows' `opts.afterSubgroup`.
-- Minor 16 (the owner's ruling of 2026-11-01): the three media rows write dialogControl =
-- "Ka0sMedia_*". The row draws what it drew; the name now says so.
-- Minor 17 (FS-D1 of Ka0sAddonsCommonTasks docs/2026-11-01-FULL_SKINNING, cause D1): a `<key>FromSkin`
-- companion defaults true, and Font and Bar texture default to Ka0s Default's own picks (SKIN_PICK),
-- so a row a host writes from now on starts on the skin. `spec.defaults` still wins, leaf by leaf. Also
-- BorderGroup's `fromSkin = "bar"`: minor 13's icon arrangement on the bar family, the companion
-- governing the thickness too. `fromSkin = true` keeps the thickness the player's.
-- Minor 18 (FS-FIX of the same bundle, the owner's rulings of 2026-11-01): a skin's None leaves the bar
-- border's rows the player's and live, Skin:Resolve deferring with them; a real style in a skin
-- disables them, Show border included, which reads true meanwhile.
-- Minor 19 (R6-SIM-L of Ka0sAddonsCommonTasks docs/2026-11-03-SMOKE_ROUND6, the owner's "a sim checkbox
-- in settings (next to test)"): MasterControls takes `isSimMode` and `toggleSim`, the launcher
-- descriptor's own pair, and with both draws a session-only Sim mode row beside Test mode, or beside
-- Lock frame where the host has no Test mode row (THE SIM ROW, below). Without them nothing moves.
-- Minor 20 (SD-LK-97.6 to SD-LK-97.9 of Ka0sAddonsCommonTasks docs/2026-11-20-SKIN_DEFAULTS_AUDIT, LibKa0s#97,
-- the owner's ruling R-2): every group starts on the skin unless the host opts out. With no `fromSkin`
-- FontGroup, BorderGroup and BarGroup emit their picker's companion as `fromSkin = true` did, and with
-- no `flagsFromSkin` Font flags leads with From skin. Every swatch (FontGroup's, BarGroup's,
-- BorderGroup's and ColorPair's) gains `<color key>FromSkin` and Font shadow `fontShadowFromSkin`,
-- bool rows defaulting true; a swatch stays live (options-ui-§17) and Font shadow is disabled while
-- its companion is on. `fromSkin = false` is minor 19's block, byte for byte; `flagsFromSkin = false`,
-- `colorFromSkin = false` and `shadowFromSkin = false` each take one part back. A companion a host
-- already writes in `extra` is kept and not emitted again (FOLLOWING THE SKIN, below).
-- Minor 21 (FU-LK-COMPOSE of Ka0sAddonsCommonTasks docs/2026-11-21-SYNC_FOLLOWUPS, layout-§1): the Master
-- controls block (O.MasterControls and its file-level helpers) moved, unchanged, to
-- OptionsComposeMaster.lua, attached from lib.__AttachCompose and handed this file's locals as
-- `lib.__composeKit`. No member and no behavior changes.
-- Minor 22 (LG-04, G-29 of Ka0sAddonsCommonTasks docs/2026-12-09-ADDON_POLISH): every group composer
-- (ColorPair, PositionBlock, FontGroup, BorderGroup, BarGroup) takes `spec.needs = { label, where }`,
-- or the shorthand `needs = "<label>"`, and appends options-ui-§21's dependent tail, " Needs <label>."
-- or " Needs <label> (<where>).", to every row it emits, after `labels` / `defaults` / `tooltips` and
-- after the class-color sentence on a swatch (THE DEPENDENT TAIL, below). `extra` rows and
-- MasterControls take none, and no `disabledIf` is set. Without `needs` the rows are byte-identical.
-- Also minor 22 (LG-05, G-47 of the same bundle): Font flags' From skin tooltip and the font and bar
-- texture companions name the Skin tab as options-ui-§21's location, "the General page > Skin"; the
-- border companion keeps its words (the Skin tab has no border override). Wording only.
-- Minor 23 (LK-168, LibKa0s#168): every row a composer emits is stamped for the default sentence
-- (`defaultAfter`, OptionsDefaultLine.lua), and a picker or swatch with a companion says "the skin's
-- <what>" while that companion defaults on (`defaultSkin`). `extra` rows are the host's and are not.
-- Paired on the SHELL's minor as well as this file's own — see OptionsScroll.lua for why the
-- file's own counter is not enough.
if lib.__composeMinor and lib.__composeMinor >= COMPOSE_MINOR
  and lib.__composeShellMinor == lib.MINOR then return end
lib.__composeMinor      = COMPOSE_MINOR
lib.__composeShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.OptionsCompose = COMPOSE_MINOR

-- Read-only stand-in for an absent optional table, so the readers below index one shape rather than
-- branching on nil at every lookup.
local EMPTY = {}

-- The gap between two consecutive rows of a composed block. Ten, so a host can splice a row of its
-- own between two canonical ones without renumbering either.
local ORDER_STEP = 10

-- The tab every addon's General page opens on (options-ui-§15). A literal, and the same literal the
-- host uses as its `afterGroup` key, because the group name IS the hook key.
local MASTER_GROUP = "Master controls"

-- What a color swatch's tooltip says about its companion. IN WORDS, because the swatch is never
-- disabled: it is still read for its ALPHA under class color, so graying it would tell the player
-- something untrue (options-ui-§17, anti-patterns #74).
local CLASS_COLOR_NOTE =
  "Not read while Use class color is on, except for its opacity, which always applies."

-- What a player strata row's tooltip says, in three parts (frame-layering-§1, player-chosen
-- strata). Written once here so no host restates the tiers: BASE always, DIALOG when the row offers
-- Dialog or above, POPUP when it offers Fullscreen Dialog or Tooltip. ASCII only, and US English.
local STRATA_TEXT = {
  BASE   = "The layer this frame draws in. Background and Low draw under most of the interface, Medium is the default for displays, and High draws over other windows, in the same layer as the game's Settings window.",
  DIALOG = " Dialog and above also cover confirmation dialogs, this addon's debug console and the Settings window, so a frame placed there can hide them.",
  POPUP  = " Fullscreen Dialog and Tooltip can also cover dropdown menus and tooltips.",
}

-- The offered strata that earn each appended part. DIALOG and above for the DIALOG sentence; the
-- two that also cover dropdown menus and tooltips for the POPUP one.
local STRATA_DIALOG_UP = { DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true, TOOLTIP = true }
local STRATA_POPUP_UP  = { FULLSCREEN_DIALOG = true, TOOLTIP = true }

--- The strata keys a row offers: the strings of an array, or the keys of a map such as a dropdown's
--- `{ DIALOG = "Dialog", ... }`. A non-table offers none.
local function offeredStrata(values)
  local offered = {}
  if type(values) ~= "table" then return offered end
  for k, v in pairs(values) do
    if type(k) == "number" then
      if type(v) == "string" then offered[v] = true end
    else
      offered[k] = true
    end
  end
  return offered
end

--- True when any key of `set` is in `offered`.
local function offersAny(offered, set)
  for key in pairs(set) do
    if offered[key] then return true end
  end
  return false
end

-- The font flag combinations the client accepts, and the order they are offered in. A key map plus
-- an explicit `sorting`, which is the shape the flow engine and the CLI parser both already read;
-- the empty string is a real stored value, and "None" is the only honest label for it.
local FONT_FLAGS = {
  [""]                    = "None",
  OUTLINE                 = "Outline",
  THICKOUTLINE            = "Thick outline",
  MONOCHROME              = "Monochrome",
  ["OUTLINE, MONOCHROME"] = "Monochrome outline",
}
local FONT_FLAGS_SORT = { "", "OUTLINE", "THICKOUTLINE", "MONOCHROME", "OUTLINE, MONOCHROME" }

-- The same list led by "From skin" (minor 14, `flagsFromSkin`): the Skin major's FROM_SKIN, which
-- `S.FontFlags` resolves through the owner's Font outline. Private, as copies, so no host's list and
-- no instance member changes shape.
local FLAGS_FROM_SKIN = "@skin"
local FONT_FLAGS_SKIN = { [FLAGS_FROM_SKIN] = "From skin" }
for k, v in pairs(FONT_FLAGS) do FONT_FLAGS_SKIN[k] = v end
local FONT_FLAGS_SKIN_SORT = { FLAGS_FROM_SKIN }
for _, k in ipairs(FONT_FLAGS_SORT) do FONT_FLAGS_SKIN_SORT[#FONT_FLAGS_SKIN_SORT + 1] = k end
-- The Skin tab's place is fixed (skinning-§3: a tab on the General page labeled Skin), so its
-- options-ui-§21 location is a constant, and "the General page > Skin" is right whether or not the
-- addon also has a General tab (minor 22, LG-05).
local FLAGS_SKIN_TIP = "Outline and monochrome rendering. From skin follows Font outline on the General "
  .. "page > Skin; any other choice is drawn as picked."

-- General visibility is a DROPDOWN and not a boolean (options-ui-§15): a boolean can only ever
-- answer two of the four, which is why every addon that shipped a "show only in combat" checkbox
-- migrates it rather than keeping it.
local VISIBILITY_VALUES = {
  always       = "Always",
  inCombat     = "Only in combat",
  outOfCombat  = "Only out of combat",
  never        = "Never",
}
local VISIBILITY_SORT = { "always", "inCombat", "outOfCombat", "never" }

-- The Position block's heading and its range when the host names none. A range this wide is a screen
-- edge to edge at any resolution a frame is dragged in; a nudge passes `min` and `max`.
local POSITION_SUBGROUP = "Position"
local POSITION_RANGE    = 2000

--- A flat copy, so nothing a caller handed in is written to.
local function shallow(t)
  local out = {}
  for k, v in pairs(t or EMPTY) do out[k] = v end
  return out
end

-- ── THE RECORD-BACKED ARM (compose minor 4) ─────────────────────────────────────────────────────
--
-- Every composer takes `spec.bind` as an alternative to settings paths, for a page that edits
-- REGISTRY RECORDS -- PanelMaster's panel editor, whose three options-ui-§16 groups could not
-- compose while every row came out path-keyed (PanelMaster#48, PANELMASTER-A-03).
--
--   spec.bind = {
--     set    = function(field, value, row) end,   -- required: the record's single write seam
--     get    = function(field, row) return v end, -- read the LIVE record
--     record = function() return rec end,         -- or this, and get becomes record()[field]
--   }
--
-- A bound row carries NO `path`. It carries `field` -- exactly what its path would have been, so
-- `prefix` and `keys` rename a record field the way they rename a leaf -- and `get` / `set`
-- closures, which the flow engine uses for any row without a path (OptionsWidgets minor 15).
-- Everything else is the composer's, unchanged: the rows, their order, their labels and defaults,
-- `startsLine`, the class-color stamps. The arm changes where a value lives, never which controls
-- a block has.
--
-- Bound rows are for DIRECT rendering -- `O.RenderField` into the host's own container, or
-- `O.RenderRows` over the returned list. They are not settings: they have no path for the CLI to
-- address or for RestoreDefaults to reset, so they must never be put in the host's schema. A
-- record's reset is the host's, as it always was.
--
-- A spec with no `bind` never reaches any of this, and emits byte-for-byte what minor 3 emitted
-- (tests/fixture_compose_golden.lua holds the record that proves it).

--- The reader a bind supplies, refusing a bind that cannot both read and write. A bound control
--- with nowhere to write is a dead control that looks alive; refusing it at compose time names the
--- host instead of shipping it.
local function bindReader(bind)
  if type(bind.set) ~= "function" then
    error("LibKa0s-Options: spec.bind needs set(field, value, row) -- a bound row must be able to write", 5)
  end
  if type(bind.get) == "function" then return bind.get end
  if type(bind.record) == "function" then
    return function(field)
      local rec = bind.record()
      return rec and rec[field]
    end
  end
  error("LibKa0s-Options: spec.bind needs get(field, row) or record() -- a bound row must be able to read", 5)
end

--- Bind `row` to the record field `field`: no path, and get/set closures over the bind.
---
--- `row.get(key)` with an argument reads ANOTHER field of the same record -- which is how the flow
--- engine resolves a bound row's `disabledIf`, a record field rather than a settings path.
local function bindRow(bind, row, field)
  local read = bindReader(bind)
  row.path, row.field = nil, field
  row.get = function(key) return read(key or field, row) end
  row.set = function(value) return bind.set(field, value, row) end
  return row
end

--- Replace `row`'s tooltip with the host's own words (compose minor 10, options-ui-§16), for a
--- composed group whose canonical tooltip misdescribes the host's wiring -- a *Bar opacity* applied
--- to the whole frame rather than the fill. Only a non-empty string does anything. A color swatch
--- keeps CLASS_COLOR_NOTE after the host's words, because that sentence is options-ui-§17's and
--- describes the pair, not the wiring; its companion takes the words as given. The label is not
--- touched: a host that needs other words for the label passes `labels`, as before.
local function withTooltip(row, tip)
  if type(tip) ~= "string" or tip == "" then return end
  if row.type == "color" then tip = tip .. " " .. CLASS_COLOR_NOTE end
  row.tooltip = tip
end

-- THE DEPENDENT TAIL (minor 22, options-ui-§21 *Dependent rows*). A composed group under a host
-- switch (a flyout's colors under *Enable flyout*) does nothing while that switch is off, and §21 asks
-- each such row to end its tooltip "Needs <label>.". The composed words are the library's
-- (options-ui-§16, anti-pattern #106), so the host names the parent through `spec.needs` and the
-- composer adds the sentence: `{ label = "<the parent's exact label>", where = "<Page> > <Tab>" }`,
-- `where` only when the parent sits on another tab or page, or the bare label as a string. It is
-- wording only: no `disabledIf`, which stays the host's separate act.

--- The tail `spec.needs` asks for, or nil when it names no label (a nil, empty or non-string label,
--- or no `needs` at all). A `where` that is not a non-empty string is no location.
local function needsTail(spec)
  local needs = spec.needs
  local label, where = needs, nil
  if type(needs) == "table" then label, where = needs.label, needs.where end
  if type(label) ~= "string" or label == "" then return nil end
  if type(where) == "string" and where ~= "" then
    return " Needs " .. label .. " (" .. where .. ")."
  end
  return " Needs " .. label .. "."
end

--- Append one canonical row to `rows`, unless the caller omitted that leaf.
---
--- Everything a caller can override is applied HERE and nowhere else — the path leaf, the label, the
--- default — so each composer body below reads as the canonical row list and nothing else. A row
--- that already carries a `path` keeps it verbatim: the debug-console toggle is stored outside the
--- block's own prefix, and it is the only such row.
---
--- `order` counts EMITTED rows, so an omitted row leaves no hole. The relative order of the
--- survivors is what matters and it is unchanged either way.
---
--- Under `spec.bind` the same key becomes the row's record `field` instead of its path (see the arm
--- above); nothing else in this function looks at the bind.
---
--- `spec.tooltips` (compose minor 10, options-ui-§16) is read here too, keyed by the canonical LEAF
--- exactly as `labels` is, never by a `keys` rename: see withTooltip below for what it does. Then
--- `spec.needs` (minor 22) appends its tail to whatever tooltip that left (THE DEPENDENT TAIL).
-- The caller's per-leaf label, default and tooltip, then the `needs` tail (emit's second half).
local function decorate(spec, row, leaf)
  local labels   = spec.labels or EMPTY
  local tooltips = spec.tooltips or EMPTY
  local defaults = spec.defaults or EMPTY
  if labels[leaf]   ~= nil then row.label   = labels[leaf]   end
  if defaults[leaf] ~= nil then row.default = defaults[leaf] end
  withTooltip(row, tooltips[leaf])
  -- The stamp goes on before the tail, so the default sentence lands between the two (minor 23).
  if type(row.tooltip) == "string" then row.defaultAfter = row.tooltip end
  local tail = needsTail(spec)
  if tail and type(row.tooltip) == "string" then row.tooltip = row.tooltip .. tail end
end

local function emit(spec, rows, leaf, row)
  local omit = spec.omit or EMPTY
  if omit[leaf] then return nil end

  local keys = spec.keys or EMPTY
  local key = row.path or ((spec.prefix or "") .. (keys[leaf] or leaf))
  if spec.bind then bindRow(spec.bind, row, key) else row.path = key end
  row.page     = spec.page
  row.group    = spec.group
  row.subgroup = spec.subgroup
  row.order    = (tonumber(spec.order) or 0) + (#rows * ORDER_STEP)
  decorate(spec, row, leaf)

  rows[#rows + 1] = row
  return row
end

--- Append the caller's own rows AFTER the mandated block, order continuing.
---
--- A legitimate extra — a border offset, a fill direction, a bar spacing — belongs to the same
--- block and takes the block's page, group and subgroup; it is NEVER interleaved with the mandated
--- rows (options-ui-§16). It declares its own `path` in full, because an extra is a hand-written
--- row rather than a canonical leaf and there is no leaf name to prefix.
---
--- Under `spec.bind` an extra declares its record `field` in full instead, and is bound like a
--- canonical row. One that declares a `path`, or brings its own get/set, is left exactly as given.
local function appendExtra(spec, rows)
  for _, row in ipairs(spec.extra or EMPTY) do
    local copy = shallow(row)
    if spec.bind and copy.path == nil and copy.field ~= nil and copy.get == nil then
      bindRow(spec.bind, copy, copy.field)
    end
    copy.page     = spec.page
    copy.group    = spec.group
    copy.subgroup = spec.subgroup
    copy.order    = (tonumber(spec.order) or 0) + (#rows * ORDER_STEP)
    rows[#rows + 1] = copy
  end
  return rows
end

--- The class-color declaration both halves of a pair carry.
---
--- WHICH CLASS is the host's call and it is DECLARED rather than inferred (options-ui-§17): the
--- color resolves to the class of the unit the surface DESCRIBES, and a path prefix cannot be
--- trusted to say which that is — a control stored under `units.<unit>.` that draws the player's
--- own cooldowns is player-scoped. So both rows are stamped, and that stamp is what an audit reads.
local function classSource(spec)
  local cc = spec.classColor or EMPTY
  return cc.source or "player", cc.unit
end

--- The swatch half of a color pair.
local function swatchRow(spec, label, tooltip, hasAlpha)
  local source, unit = classSource(spec)
  return {
    type             = "color",
    label            = label,
    tooltip          = tooltip .. " " .. CLASS_COLOR_NOTE,
    hasAlpha         = hasAlpha ~= false,
    -- The pair can never be split across two lines by an odd number of widgets above it, which is
    -- what "immediately to its right" requires and what every author was counting by hand.
    startsLine       = true,
    classColorSource = source,
    classColorUnit   = unit,
  }
end

--- The companion half. NO `disabledIf`, on either row, ever — see CLASS_COLOR_NOTE.
local function companionRow(spec, tooltip)
  local source, unit = classSource(spec)
  local cc = spec.classColor or EMPTY
  return {
    type             = "bool",
    label            = "Use class color",
    tooltip          = tooltip,
    default          = cc.default or false,
    classColorSource = source,
    classColorUnit   = unit,
  }
end

-- ── FOLLOWING THE SKIN (compose minor 12) ───────────────────────────────────────────────────
--
-- A HUD setting can follow the owner's skin instead of a stored pick (the owner's ruling R3). A
-- SENTINEL value in the picker cannot say so: a media picker previews each list key as a media key,
-- and the same list is the CLI's allowed values, so a
-- "From skin" entry would draw no preview and be a value the CLI accepts and nothing can render. A
-- companion bool says it instead, beside the picker it governs: `<key>FromSkin`, emitted only when
-- the spec opts in. While it is true the picker is disabled (bar border: see minor 18) (`disabledIf`, the companion's own key,
-- so a record-backed row reads its record) and shows the skin's value (`skinValue`, the row field the
-- flow engine reads before the stored one, OptionsWidgets minor 35); the host draws with
-- `S.Resolve(token, stored, fromSkin)`, which answers the skin's value while the companion is set.
-- `Skin.ResetToSkin` sets the companions to true. Without `fromSkin` a composer emitted what minor 11
-- emitted through minor 19, but for the picker defaults below (minor 17).
--
-- ON BY DEFAULT (minor 20, the owner's ruling R-2). Every skinnable value a group composes starts on
-- the skin: the picker's companion unless `fromSkin = false`, Font flags' From skin unless
-- `flagsFromSkin = false` (or `fromSkin = false` with no `flagsFromSkin`), and a companion per swatch
-- and for Font shadow unless `colorFromSkin = false` / `shadowFromSkin = false` (or `fromSkin = false`).
-- Each companion is stored beside the row it governs (`<its key>FromSkin`), `keys` naming another
-- stored key by the companion's canonical leaf, and comes after the canonical rows, the first opening a
-- line and the next pairing beside it. A companion whose key an `extra` row already declares is the
-- host's: the composer emits none and governs with the host's. A swatch is never disabled
-- (options-ui-§17, CLASS_COLOR_NOTE's reason); Font shadow is, while its companion is on, showing ticked
-- where the skin draws a shadow.

-- What a picker starts on: Ka0s Default's `hud.font`, `bar.borderStyle` and `bar.texture`, written out
-- because a composer reads no state (tests/test_options_compose_skin.lua holds them to SkinDefs.lua).
-- Font size 12, thickness 1 and OUTLINE are that skin's values already, so those rows keep their
-- literals. Without a companion (`fromSkin = false`) a row keeps this pick through a skin change. Font
-- flags' From skin, on by default since minor 20, is read only through `S.FontFlags`, so a host that
-- draws its stored flags any other way passes `flagsFromSkin = false`.
local SKIN_PICK = { font = "Ka0s Prototype", borderStyle = "None", barTexture = "Ka0s Default" }

-- The three media pickers that can follow the skin, by canonical leaf: the token the skin answers
-- with and the companion's words.
local FROM_SKIN = {
  font = { token = "hud.font", label = "Use the skin's font",
    tooltip = "Draw this text in the skin's font. The font picker is not read while this is on. The skin "
      .. "and its font are set on the General page > Skin." },
  borderStyle = { token = "bar.borderStyle", label = "Use the skin's border",
    tooltip = "Draw this border in the skin's border style. A skin with no border style of its own "
      .. "leaves it to the border picker and Show border." },
  barTexture = { token = "bar.texture", label = "Use the skin's texture",
    tooltip = "Draw this bar in the skin's texture. The texture picker is not read while this is on. The "
      .. "skin and its texture are set on the General page > Skin." },
}

-- What each picker takes from the skin, as its default sentence says it (minor 23).
local SKIN_WORD = { font = "font", borderStyle = "border", barTexture = "texture" }

-- The two tokens a skin's None hands back to the player (Skin:Resolve, Skin minor 15).
local BAR_EDGE = { ["bar.borderStyle"] = true, ["bar.borderSize"] = true }

-- The other families a picker can follow, by `spec.fromSkin` value (minor 13, `bar` minor 17); `true`,
-- and any value not named here, is FROM_SKIN's. `sizeToken` makes the companion govern the group's
-- thickness row too (`disabledIf` it, showing that token while it is set).
-- The color and shadow companions' words (minor 20), by canonical swatch leaf; ColorPair's names its
-- own label. Class color comes first, which every color companion says.
local COLOR_FROM_SKIN = {
  fontColor = "Draw this text in the skin's HUD text color. The Font color swatch is not read while this "
    .. "is on, and Use class color comes first.",
  borderColor = "Draw this border in the skin's border color. The Border color swatch is not read while "
    .. "this is on, and Use class color comes first.",
  barColor = "Draw this bar's fill in the skin's bar color. The Bar color swatch is not read while this "
    .. "is on, and Use class color comes first.",
}
local COLOR_FROM_SKIN_LABEL = "Use the skin's color"
local SHADOW_FROM_SKIN = { label = "Use the skin's shadow",
  tooltip = "Draw this text with the skin's shadow. Font shadow is not read while this is on." }

--- Whether each part of a group follows the skin (minor 20): on unless the host opts out.
local function follows(spec)
  local block = spec.fromSkin ~= false
  local flags = spec.flagsFromSkin
  if flags == nil then flags = block end
  return { picker = block, flags = flags == true, color = block and spec.colorFromSkin ~= false,
    shadow = block and spec.shadowFromSkin ~= false }
end

--- The keys the host's `extra` rows already declare, a path or (bound) a field: a companion named
--- there is the host's, and the composer emits no second one (minor 20). Each key maps to its row.
local function declared(spec)
  local set = {}
  for _, row in ipairs(spec.extra or EMPTY) do
    local key = type(row) == "table" and (row.path or row.field) or nil
    if key ~= nil then set[key] = row end
  end
  return set
end

local FROM_SKIN_FAMILY = {
  bar = {
    borderStyle = { token = "bar.borderStyle", sizeToken = "bar.borderSize", label = "Use the skin's border",
      tooltip = "Draw this border in the skin's border style and thickness. A skin with no border style "
        .. "of its own leaves them to the pickers and Show border." },
  },
  icon = {
    borderStyle = { token = "icon.borderStyle", sizeToken = "icon.borderSize", label = "Use the skin's border",
      tooltip = "Draw this border in the skin's icon border style and thickness. The border style and "
        .. "thickness pickers are not read while this is on." },
  },
}

--- Attach the composers to one instance, beside the widget makers and the flow engine.
---
--- Takes no descriptor: a composer reads no state and writes none, so there is nothing of the
--- host's for it to close over. It takes `O` because the media-backed rows call O.LSMValues, which
--- is the instance's deferred reader.
---
--- CONTRACT, for a host that supplies its own `O.LSMValues`: it MUST RETURN A FUNCTION, the way
--- Options.lua's does. The three media rows below read that member ONCE, at row-declaration time,
--- and assign what comes back straight into `values` -- because enumList (OptionsWidgets.lua:78-79)
--- unwraps a row's `values` exactly once, so anything wrapped twice reaches it as a function and
--- comes back as an empty dropdown with no report. A host handing back a TABLE therefore does not
--- error: it freezes its own media list at whatever was registered when this file loaded, which is
--- precisely the failure Options.lua:759-763 says the deferral exists to prevent. Pass the deferred
--- reader itself, never a caller of it.
-- The "Reset all settings" tooltip, chosen by what the reset IS on this host (compose minor 5).
-- Through minor 4 it was one literal, "Restore every setting in this addon to its default", and a
-- host could not change it without keeping a second copy of the button in its own source. But a
-- host that supplies `resetProfile` resets the CURRENT PROFILE (options-ui-§12), and "every setting
-- in this addon" overstates it -- other profiles survive. So the descriptor picks the wording:
-- no `resetProfile`, the minor-4 text byte for byte; `resetProfile`, the profile wording; and
-- `profilesPage` as well, the equivalence §12 asks the tooltip to name. Read at call time, from
-- lib.STRINGS, so the three wordings live beside the shell's other user-visible text.
local function resetAllTooltip(desc)
  local S = lib.STRINGS
  if type(desc.resetProfile) ~= "function" then return S.RESET_ALL_TIP end
  if desc.profilesPage then return S.RESET_ALL_TIP_PROFILES_PAGE end
  return S.RESET_ALL_TIP_PROFILE
end

-- What OptionsComposeMaster.lua reads of this file (minor 21), once as it loads. Private.
lib.__composeKit = {
  EMPTY = EMPTY, shallow = shallow, emit = emit, appendExtra = appendExtra, resetAllTooltip = resetAllTooltip,
  MASTER_GROUP = MASTER_GROUP, VISIBILITY_VALUES = VISIBILITY_VALUES, VISIBILITY_SORT = VISIBILITY_SORT,
}

--- `d` is the instance's descriptor, handed through by lib:New since Options minor 18. A shell
--- older than that passes none, and every descriptor read below then answers as absent.
function lib.__AttachCompose(O, d)
  local desc = type(d) == "table" and d or EMPTY

  --- The skin's value of `token` for this instance's owner (the descriptor's `addonName`; an
  --- unregistered one reads Ka0s Default), or nil with no Skin major or no owner.
  local function skinValue(token)
    local Skin = LibStub and LibStub("LibKa0s-Skin-1.0", true)
    local owner = desc.addonName
    if not (Skin and type(Skin.For) == "function" and type(owner) == "string" and owner ~= "") then return nil end
    local S = Skin:For(owner)
    return type(S.Resolve) == "function" and S.Resolve(token, nil, true) or nil
  end

  --- The companion's stored value, as row `row` reads it.
  local function companionOn(row, companion)
    if row.path == nil and type(row.get) == "function" then return row.get(companion) == true end
    return type(desc.get) == "function" and desc.get(companion) == true
  end

  --- True while `token` is the bar border's and the skin's None leaves it to the player (minor 18).
  local function deferred(token)
    return BAR_EDGE[token] == true and skinValue("bar.borderStyle") == "None"
  end

  --- Put row `r` under `companion`: disabled while it is set, showing the skin's `token` meanwhile,
  --- but for a bar border under a skin's None, where the row stays the player's (minor 18).
  local function governed(r, companion, token)
    r.disabledIf = companion
    if BAR_EDGE[token] then
      r.disabledIf = function(row) return companionOn(row, companion) and not deferred(token) end
    end
    r.skinValue = function(row)
      if not companionOn(row, companion) or deferred(token) then return nil end
      return skinValue(token)
    end
  end

  --- Show border under `companion` (minor 18): a real style in a skin wins, so the toggle reads true
  --- and is disabled meanwhile; under None, or with no skin to read, it is the player's.
  local function governedShow(r, companion)
    local function realStyle(row)
      local style = skinValue("bar.borderStyle")
      return companionOn(row, companion) and style ~= nil and style ~= "None"
    end
    r.disabledIf = realStyle
    r.skinValue = function(row) return realStyle(row) or nil end
  end

  --- The `<key>FromSkin` companion of `picker` (the row emit returned for canonical `leaf`), when
  --- `spec.fromSkin` asks for it and the caller did not omit either row. Appended after the
  --- canonical rows, on a line of its own, so the block's pairs stay as they are. `size` is the
  --- group's thickness row, governed too when the family names a size token (minor 13), and `show`
  --- its Show border row, when the picker is the bar's (minor 18).
  --- The stored key of the companion of `target` (the row emit returned for canonical `leaf`):
  --- `keys[<leaf>FromSkin]` under the prefix when the host names one, else the target's own key plus
  --- "FromSkin" (minor 20; minor 12's picker rule).
  local function companionKey(spec, target, leaf)
    local own = (spec.keys or EMPTY)[leaf .. "FromSkin"]
    if own ~= nil then return (spec.prefix or "") .. own end
    return (target.path or target.field) .. "FromSkin"
  end

  --- Emit the companion `key` for canonical `leaf` (minor 20): nothing when the host's `extra`
  --- declares the key, which then answers true as the host's own row. `st` counts the block's
  --- companions, so the first opens a line and the next pairs beside it. Answers whether a row (the
  --- composer's or the host's) now carries the key: that row, or false.
  local function emitCompanion(spec, st, rows, leaf, key, label, tooltip)
    if st.taken[key] then return st.taken[key] end
    local row = emit(spec, rows, leaf .. "FromSkin", {
      path = key, type = "bool", label = label, tooltip = tooltip, default = true,
      startsLine = (st.n % 2 == 0) or nil,
    })
    if not row then return false end
    st.n = st.n + 1
    return row
  end

  --- Row `r` starts on the skin's `what` while `companion` (the row emitCompanion answered) defaults
  --- on, which its default sentence says instead of the pick under it (minor 23). Read at the hover.
  local function onSkin(r, companion, what)
    r.defaultSkin = function() return companion.default == true and what or nil end
  end

  --- A fresh companion count for one block, with the keys its `extra` declares.
  local function companions(spec)
    return { n = 0, taken = declared(spec) }
  end

  --- The `<key>FromSkin` companion of `picker` (the row emit returned for canonical `leaf`), unless
  --- `spec.fromSkin` is false (minor 20; an opt-in through minor 19) or the caller omitted either
  --- row. Appended after the canonical rows, so the block's pairs stay as they are. `size` is the
  --- group's thickness row, governed too when the family names a size token (minor 13), and `show`
  --- its Show border row, when the picker is the bar's (minor 18).
  local function fromSkinRow(spec, st, rows, picker, leaf, size, show)
    local family = FROM_SKIN_FAMILY[spec.fromSkin]
    local f = family and family[leaf] or FROM_SKIN[leaf]
    if not (spec.fromSkin ~= false and picker and f) then return end
    local companion = companionKey(spec, picker, leaf)
    local companionAt = emitCompanion(spec, st, rows, leaf, companion, f.label, f.tooltip)
    if not companionAt then return end
    onSkin(picker, companionAt, SKIN_WORD[leaf])
    governed(picker, companion, f.token)
    if size and f.sizeToken then governed(size, companion, f.sizeToken) end
    if show and BAR_EDGE[f.token] then governedShow(show, companion) end
  end

  --- The `<color key>FromSkin` companion of `swatch` (canonical `leaf`), unless the host opted out
  --- (minor 20). The swatch is not governed: it stays live (options-ui-§17).
  local function colorFromSkinRow(spec, st, rows, swatch, leaf, tooltip)
    if not (swatch and follows(spec).color) then return end
    local companion = emitCompanion(spec, st, rows, leaf, companionKey(spec, swatch, leaf),
      COLOR_FROM_SKIN_LABEL, tooltip)
    if companion then onSkin(swatch, companion, "color") end
  end

  --- Font shadow's `fontShadowFromSkin` companion, unless the host opted out (minor 20). While it is
  --- on the toggle is disabled, and reads ticked where the skin draws a shadow (`hud.shadow`, a color
  --- while on, false while off).
  local function shadowFromSkinRow(spec, st, rows, shadow)
    if not (shadow and follows(spec).shadow) then return end
    local companion = companionKey(spec, shadow, "fontShadow")
    if not emitCompanion(spec, st, rows, "fontShadow", companion, SHADOW_FROM_SKIN.label,
      SHADOW_FROM_SKIN.tooltip) then return end
    shadow.disabledIf = companion
    shadow.skinValue = function(row)
      if not companionOn(row, companion) then return nil end
      return type(skinValue("hud.shadow")) == "table" or nil
    end
  end
  -- Published on the INSTANCE, not on the lib table, for the reason Options.lua's layout block
  -- gives: a lib-level table is shared by every instance, so handing it out lets one host's
  -- mutation retune every other host's dropdowns.
  O.FONT_FLAGS         = FONT_FLAGS
  O.FONT_FLAGS_SORT    = FONT_FLAGS_SORT
  O.VISIBILITY_VALUES  = VISIBILITY_VALUES
  O.VISIBILITY_SORT    = VISIBILITY_SORT
  O.MASTER_GROUP       = MASTER_GROUP
  O.CLASS_COLOR_NOTE   = CLASS_COLOR_NOTE

  --- The one tooltip a player strata row carries (frame-layering-§1, player-chosen strata: a MUST
  --- for every such row; options-ui-§16). Since compose minor 8.
  ---
  --- `values` is the row's own value table: an array of strata keys, or the dropdown's map keyed by
  --- strata key. Returns one string: BASE always; DIALOG appended when the row offers DIALOG,
  --- FULLSCREEN, FULLSCREEN_DIALOG or TOOLTIP; POPUP appended when it offers FULLSCREEN_DIALOG or
  --- TOOLTIP. A non-table offers nothing and answers BASE alone.
  ---
  --- `strings` (optional `{ BASE =, DIALOG =, POPUP = }`) overrides each part. The library carries
  --- no locale, so a host with one passes its own L's three strings through here. No value set is
  --- published: each knob keeps the values it stores, because changing a stored value set is a
  --- migration, not a tooltip.
  function O.StrataTooltip(values, strings)
    local S = type(strings) == "table" and strings or EMPTY
    local offered = offeredStrata(values)
    local text = S.BASE or STRATA_TEXT.BASE
    if offersAny(offered, STRATA_DIALOG_UP) then
      text = text .. (S.DIALOG or STRATA_TEXT.DIALOG)
    end
    if offersAny(offered, STRATA_POPUP_UP) then
      text = text .. (S.POPUP or STRATA_TEXT.POPUP)
    end
    return text
  end

  --- The tooltip *Reset all settings* carries, for the General page's header Defaults where that
  --- button is the global reset (options-ui-§12, U-04). Since compose minor 11.
  ---
  --- Reads the descriptor at call time through the same resetAllTooltip MasterControls uses, so the
  --- two controls for one act can never describe it two ways. `tail` (optional) follows after one
  --- space when it is a non-empty string; an addon with key bindings passes O.KEYBINDS_UNCHANGED
  --- (options-ui-§20). MasterControls' `notes.resetAll` is that button's own and never appears here.
  function O.ResetAllTooltip(tail)
    local text = resetAllTooltip(desc)
    if type(tail) == "string" and tail ~= "" then text = text .. " " .. tail end
    return text
  end

  --- A color swatch and its "use class color" companion, as exactly two adjacent rows
  --- (options-ui-§17). The primitive the three group composers below are built out of, and the one
  --- a host calls directly for a standalone swatch.
  ---
  --- `spec` takes the common fields (prefix, page, group, subgroup, order, keys, labels, tooltips,
  --- needs, defaults, omit, classColor, extra; `tooltips` since compose minor 10, a swatch's override
  --- keeping the class-color sentence after it; `needs` since minor 22) plus:
  ---   key           string   the swatch's leaf. Defaults to "color".
  ---   companionKey  string   the companion's leaf. Defaults to "useClassColor<Key>".
  ---   label         string   the swatch's label. Defaults to "Color".
  ---   hasAlpha      boolean  defaults true, exactly as the color maker's own default does.
  ---   fromSkin, colorFromSkin  boolean  since compose minor 20 the pair is followed by
  ---                 `<key>FromSkin`, "Use the skin's color" (default true, a line of its own, the
  ---                 swatch left live); either false emits none, for a class or meaning color.
  function O.ColorPair(spec)
    spec = spec or EMPTY
    local rows = {}
    local key   = spec.key or "color"
    local label = spec.label or "Color"
    local companion = spec.companionKey
      or ("useClassColor" .. key:sub(1, 1):upper() .. key:sub(2))

    local swatch = emit(spec, rows, key, swatchRow(spec, label, "The " .. label:lower() .. ".", spec.hasAlpha))
    emit(spec, rows, companion,
      companionRow(spec, "Take this color from the class color instead of the swatch beside it."))
    colorFromSkinRow(spec, companions(spec), rows, swatch, key, "Draw this in the skin's color. The "
      .. label .. " swatch is not read while this is on, and Use class color comes first.")
    return appendExtra(spec, rows)
  end

  --- The Position block (compose minor 15, ruling U-14 of LibKa0s#59):
  ---
  ---   -- Position --
  ---   [X offset]        [Y offset]
  ---   [Reset position]
  ---
  --- The heading is the rows' own `subgroup`, so the host draws none, which is what options-ui-§7
  --- asks. `spec` takes the common fields (prefix, page, group, subgroup, order, keys, labels,
  --- tooltips, defaults, omit, bind, extra) on the leaves `x` and `y`, with `subgroup` defaulting to
  --- "Position", plus:
  ---   min, max, step  numbers   both sliders' range. Default -2000, 2000 and 1.
  ---   onReset         function  the button's click handler. Omitted, there is no button and no hook.
  ---   resetText       string    the button's words. Default "Reset position".
  ---   resetTooltip    string    its tooltip.
  ---
  --- @return table rows             the schema rows
  --- @return function|nil afterSubgroup  the hook drawing the button: key it by the rows' subgroup in
  ---                                RenderRows' or RenderTabbedSchema's `opts.afterSubgroup`
  function O.PositionBlock(spec)
    spec = spec or EMPTY
    if spec.onReset ~= nil and type(spec.onReset) ~= "function" then
      error("LibKa0s-Options: PositionBlock onReset must be a function", 2)
    end
    -- `__index` rather than a copy, as MasterControls: the default is not written to the caller's.
    local ps = setmetatable({ subgroup = spec.subgroup or POSITION_SUBGROUP }, { __index = spec })
    local low, high, step = spec.min or -POSITION_RANGE, spec.max or POSITION_RANGE, spec.step or 1
    local rows = {}
    emit(ps, rows, "x", { type = "number", label = "X offset", default = 0, min = low, max = high,
      step = step, startsLine = true, tooltip = "Horizontal offset from the anchor, in pixels." })
    emit(ps, rows, "y", { type = "number", label = "Y offset", default = 0, min = low, max = high,
      step = step, tooltip = "Vertical offset from the anchor, in pixels." })
    appendExtra(ps, rows)
    if not spec.onReset then return rows, nil end
    local reset = { text = spec.resetText or "Reset position", onClick = spec.onReset,
      tooltip = spec.resetTooltip or "Put this back at its default position." }
    return rows, function(ctx) return O.InlineButtonPair(ctx, reset, nil) end
  end

  --- The canonical FONT block (options-ui-§16): six rows, which land as three lines.
  ---
  ---   [Font]        [Font size]
  ---   [Font color]  [Use class color]
  ---   [Font flags]  [Font shadow]
  ---
  --- An even row count plus `startsLine` on rows 1 and 3 is what makes that layout parity-proof
  --- rather than a property of how many rows happen to precede the block.
  ---
  ---   [Use the skin's font]  [Use the skin's color]
  ---   [Use the skin's shadow]
  ---
  --- `spec.flagsFromSkin = true` (compose minor 14) leads Font flags with "From skin" ("@skin") and
  --- makes it the default; the host draws with `S.FontFlags(stored)`. With `fromSkin = true` too it
  --- is the minimum font setting every element carries (D-07).
  ---
  --- Since compose minor 20 that is the default: no `fromSkin` is `true` and no `flagsFromSkin` is
  --- `true`, and the block ends with three companions, each a bool defaulting true: `fontFromSkin`
  --- (the picker's, governing it), `fontColorFromSkin` (the swatch stays live) and
  --- `fontShadowFromSkin` (Font shadow disabled while it is on). `fromSkin = false` is minor 19's
  --- block; `flagsFromSkin = false`, `colorFromSkin = false` and `shadowFromSkin = false` each take
  --- one part back. A companion an `extra` row already declares is the host's and is not emitted.
  function O.FontGroup(spec)
    spec = spec or EMPTY
    local rows = {}
    local skinFlags = follows(spec).flags

    local picker = emit(spec, rows, "font", {
      type = "string", label = "Font", tooltip = "The face this text is drawn in.",
      dialogControl = "Ka0sMedia_Font", default = SKIN_PICK.font, startsLine = true,
      values = O.LSMValues("font"),
    })
    emit(spec, rows, "fontSize", {
      type = "number", label = "Font size", tooltip = "Height of the text, in points.",
      min = 6, max = 32, step = 1, default = 12,
    })
    local swatch = emit(spec, rows, "fontColor",
      swatchRow(spec, "Font color", "The color the text is drawn in.", spec.hasAlpha))
    emit(spec, rows, "useClassColorFont",
      companionRow(spec, "Draw this text in the class color instead of the swatch beside it."))
    emit(spec, rows, "fontFlags", {
      type = "string", label = "Font flags",
      tooltip = skinFlags and FLAGS_SKIN_TIP or "Outline and monochrome rendering.",
      values = skinFlags and FONT_FLAGS_SKIN or FONT_FLAGS,
      sorting = skinFlags and FONT_FLAGS_SKIN_SORT or FONT_FLAGS_SORT,
      default = skinFlags and FLAGS_FROM_SKIN or "OUTLINE",
    })
    local shadow = emit(spec, rows, "fontShadow", {
      type = "bool", label = "Font shadow",
      tooltip = "Draw a soft shadow behind the text, for legibility over bright art.",
      default = false,
    })
    local st = companions(spec)
    fromSkinRow(spec, st, rows, picker, "font")
    colorFromSkinRow(spec, st, rows, swatch, "fontColor", COLOR_FROM_SKIN.fontColor)
    shadowFromSkinRow(spec, st, rows, shadow)
    return appendExtra(spec, rows)
  end

  --- The canonical BORDER block (options-ui-§16): four rows, optionally preceded by the group's own
  --- "Show border" toggle where the addon has one.
  ---
  ---   [Border style]  [Border thickness (px)]
  ---   [Border color]  [Use class color]
  ---
  --- `spec.show = true` prepends the toggle, which then leads the block and is the only thing that
  --- may. Anything else the addon legitimately has — a border offset — goes in `spec.extra` and is
  --- appended AFTER the mandated four, never interleaved.
  ---
  --- `spec.fromSkin`: `true` follows the bar's style and leaves the thickness the player's; `"bar"`
  --- (compose minor 17) and `"icon"` (minor 13) govern the thickness as well. On the bar's family a
  --- skin's None leaves the picker, the thickness and Show border live, the player's, and a real
  --- style disables all three (minor 18).
  ---
  --- Since compose minor 20 no `fromSkin` is `true`, and `borderColorFromSkin` ("Use the skin's
  --- color", default true, the swatch left live) follows the style's companion; `fromSkin = false`
  --- emits neither, `colorFromSkin = false` the color's alone.
  function O.BorderGroup(spec)
    spec = spec or EMPTY
    local rows = {}

    local show
    if spec.show then
      show = emit(spec, rows, "borderShow", {
        type = "bool", label = "Show border", tooltip = "Draw a border around this element.",
        default = true, startsLine = true,
      })
    end
    local picker = emit(spec, rows, "borderStyle", {
      type = "string", label = "Border style", tooltip = "The border texture.",
      dialogControl = "Ka0sMedia_Border", default = SKIN_PICK.borderStyle, startsLine = true,
      values = O.LSMValues("border"),
    })
    local size = emit(spec, rows, "borderSize", {
      type = "number", label = "Border thickness (px)", tooltip = "Border edge width, in pixels.",
      min = 0, max = 16, step = 1, default = 1,
    })
    local swatch = emit(spec, rows, "borderColor",
      swatchRow(spec, "Border color", "The color the border is drawn in.", spec.hasAlpha))
    emit(spec, rows, "useClassColorBorder",
      companionRow(spec, "Draw this border in the class color instead of the swatch beside it."))
    local st = companions(spec)
    fromSkinRow(spec, st, rows, picker, "borderStyle", size, show)
    colorFromSkinRow(spec, st, rows, swatch, "borderColor", COLOR_FROM_SKIN.borderColor)
    return appendExtra(spec, rows)
  end

  --- The canonical BAR block (options-ui-§16): four rows over a STATUS BAR, a thing with a fill
  --- texture.
  ---
  ---   [Bar texture]  [Bar opacity]
  ---   [Bar color]    [Use class color]
  ---
  --- A group over a BACKGROUND is not a bar group. A container with a backdrop and no fill texture
  --- takes the swatch and its companion (O.ColorPair) and nothing else; inventing a texture picker
  --- for a surface that has no texture is a control wired to nothing.
  ---
  --- Since compose minor 20 the block ends with `barTextureFromSkin` (no `fromSkin` is `true`) and
  --- `barColorFromSkin` ("Use the skin's color", the swatch left live), each defaulting true;
  --- `fromSkin = false` emits neither, `colorFromSkin = false` the color's alone.
  function O.BarGroup(spec)
    spec = spec or EMPTY
    local rows = {}

    local picker = emit(spec, rows, "barTexture", {
      type = "string", label = "Bar texture", tooltip = "The bar's fill texture.",
      dialogControl = "Ka0sMedia_Statusbar", default = SKIN_PICK.barTexture, startsLine = true,
      values = O.LSMValues("statusbar"),
    })
    emit(spec, rows, "barAlpha", {
      type = "number", label = "Bar opacity", tooltip = "How opaque the bar's fill is.",
      isPercent = true, min = 0, max = 1, step = 0.05, default = 1,
    })
    local swatch = emit(spec, rows, "barColor",
      swatchRow(spec, "Bar color", "The color the bar's fill is drawn in.", spec.hasAlpha))
    emit(spec, rows, "useClassColorBar",
      companionRow(spec, "Draw this bar in the class color instead of the swatch beside it."))
    local st = companions(spec)
    fromSkinRow(spec, st, rows, picker, "barTexture")
    colorFromSkinRow(spec, st, rows, swatch, "barColor", COLOR_FROM_SKIN.barColor)
    return appendExtra(spec, rows)
  end

  -- The Master controls block (minor 21): OptionsComposeMaster.lua's, attached here so the shell's
  -- attach list does not change.
  if lib.__AttachComposeMaster then lib.__AttachComposeMaster(O, desc) end
end
