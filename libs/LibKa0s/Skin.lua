-- LibKa0s-Skin-1.0 — the skin engine: which skin each addon wears, what a token resolves to, and
-- the per-owner record of what was painted so a skin switch can repaint it live.
--
-- ── WHY THIS EXISTS ──────────────────────────────────────────────────────────────────────────
--
-- Every Ka0s window, panel, dialog and settings page is drawn from constants written into the
-- library and into each host (`Core.SKIN`, Widgets' file-local `SKIN`, the Options palettes, ~90
-- literals in LootHistory alone). A skin turns those constants into data: a token table, chosen per
-- addon (the owner's ruling R1), that every painter reads. Ka0s Default is today's constants, so a
-- host that never chooses another skin draws exactly what it drew before.
--
-- ── ONE LOADED COPY, MANY OWNERS ─────────────────────────────────────────────────────────────
--
-- LibStub keeps one copy of this major for the whole client, so every piece of state is keyed by
-- OWNER, the consumer's addon folder name, and written `lib.x = lib.x or {}` so a newer minor that
-- loads later keeps it. Two addons can show different skins at the same time, and one switching
-- never repaints the other's frames.
--
--   lib.skins[key]       the registered skin definitions (SkinDefs.lua registers them)
--   lib.owners[owner]    { label, get, set, source, skin, font, texture, pendingReload, listeners,
--                          tokens, tokGen }
--   lib.painted[frame]   weak-keyed: { owner, seq, calls = { [prim] = args }, order = { prim, ... } }
--   lib.byOwner[owner]   weak-keyed set of that owner's painted frames
--   lib.facades[owner]   the owner's facade S, one table kept across minors
--   lib.prim[name]       the painting primitives, fn(owner, ...); SkinPaint.lua fills them
--   lib.euiPainted[owner] true once EllesmereUI painted the owner this session (SkinEUI.lua)
--
-- None of these is contract: they are named so the secondary files and a newer minor can find
-- them, and a host reads the skin only through the members below and the facade.
--
-- ── THE FACADE ───────────────────────────────────────────────────────────────────────────────
--
-- `Skin:For(owner)` answers `lib.facades[owner]`. Every entry is a late-bound trampoline:
-- `S.Button(...)` looks `lib.prim.Button` up AT CALL TIME and calls it as `(owner, ...)`. A host
-- caches S at file load; a newer minor that loads later re-fills `lib.prim` and re-fills every
-- facade's entries in place, so the cached S always runs the winning copy's code. Nothing in a
-- facade closure captures a primitive. A primitive no loaded file provides answers nil.
--
-- ── WHAT IT DELIBERATELY IS NOT ──────────────────────────────────────────────────────────────
--
--   * no painting: the primitives are SkinPaint.lua's; this file only records and replays them;
--   * no SavedVariables: the host stores { source, skin } in its own profile and hands the engine
--     a getter and a setter (`RegisterOwner`); `SetChoice` never writes the profile;
--   * no EllesmereUI calls: the `eui` provider is SkinEUI.lua's. Here `eui` is a stored choice
--     whose tokens fall back to the owner's Ka0s skin until that file says EllesmereUI painted the
--     owner, and leaving it after that paint asks for a reload. SkinEUI.lua reaches this file
--     through four hook slots, each nil without it: `__euiOnOwner(owner)` (RegisterOwner),
--     `__euiRoute(owner, name)` (which primitive a call and a replay run), `__euiTokens(owner)`
--     (what `__Tokens` answers) and `__euiOnChoice(owner)` (SetChoice onto `eui`);
--   * no OnUpdate, no events: a repaint is one pass over the owner's recorded frames. The one
--     subscription is LibSharedMedia's own callback (minor 6), made the first time an owner's
--     override is checked, so a key a media pack registers late repaints the owners that name it.
--
-- Depends on LibStub and LibKa0s-Core-1.0. This file calls no Core member; the gate keeps the
-- payload's presence a single question. The major's one Core call is SkinEUI.lua's: it resolves
-- Core's SafeRegisterEvent at call time, and with a Core that lacks it makes no ADDON_LOADED /
-- PLAYER_LOGIN retry frame (owners then register with EllesmereUI only at RegisterOwner).

local core = LibStub and LibStub("LibKa0s-Core-1.0", true)
local NEEDS_CORE = 1
if not core or (core.MINOR or 0) < NEEDS_CORE then return end   -- no NewLibrary; module absent

-- Minor 3: ResetToSkin sets a setting's `<key>FromSkin` companion where it has one, and a bool key
-- (a companion named directly) to true, so the sentinel never lands in a media pick or a bool
-- (OptionsCompose minor 12's companions; LK-07 of the skinning run). Only a STORED companion was
-- seen until minor 8, which recognizes one by its name.
-- Minor 4: OwnerLabel and WriteChoice, the read and the write of a registration the Appearance tab's copy to
-- every Ka0s addon needs (OptionsAppearance.lua; LK-10 of the skinning run).
-- Minor 5: each owner's two exceptions, the Appearance tab's "Ignore settings panel" and "Ignore
-- fonts" (the owner's request, 2026-10-27): GetIgnore, SetIgnore, WriteChoice's third argument, and
-- the two questions the paint paths ask (__PanelSkinned, __FontsIgnored).
-- Minor 6: each owner's font and texture override, the Appearance tab's "Font and texture" section
-- (LibKa0s#63): GetOverride, SetOverride, WriteChoice's fourth argument `media`, and `__Tokens`
-- laying the overrides over the skin's table (font.body, font.title and hud.font; bar.texture).
-- ResolveSkin stays override-free: a picker reads another skin's own tokens through it. VOCAB gains
-- BarTexture (SkinPaintExtras minor 4), the bar texture on a Texture or a StatusBar. An override
-- LibSharedMedia cannot resolve leaves the skin's own token in place, and the owner repaints when a
-- media pack registers the key later (`LibSharedMedia_Registered`); `FROM_SKIN` stored as an
-- override means the skin's own; `__BaseTokens` answers the owner's table without its overrides.
-- Minor 7: owner tokens (LK-01 of Ka0sAddonsCommonTasks docs/2026-10-29-SKINNING_ROLLOUT).
-- `RegisterOwner(owner, { tokens = { ["<ns>.<name>"] = { default, follow, skins } } })` names an
-- addon's own colors (or any token value), laid over the owner's table in `__Tokens` after its
-- overrides, so `Token`, `Color`, the facade and every primitive that reads a token NAME resolve
-- them. Ka0s Default answers `default` (the addon's pixels today), a skin its `skins` entry, else the
-- `follow` library token's value in that skin; the eui source the follow token's EllesmereUI value. A
-- name with no dot, a schema name or a malformed definition is refused and logged once. And
-- `__RemapName`, the check a primitive's `opts.tokens` slot remap makes of each name (LK-02).
-- And `__DrawsKey`, the key an owner draws by, which a primitive's `opts.stockDefault` asks (LK-05).
-- Minor 8: ResetToSkin sets a companion named directly (a key ending in `FromSkin`) to true whether
-- it is stored or not, where minor 3 recognized one only when it already held a bool and wrote the
-- sentinel into an absent one, which Resolve reads as not following (AceDB strips a companion equal
-- to its default). `opts.companions` sets every listed pick's companion, stored or not, for a host
-- that names its picks (LK-07 of Ka0sAddonsCommonTasks docs/2026-10-30-SKIN_LIBRARY_FOLLOWUPS, R-6).
-- And `DrawsKey`, minor 7's `__DrawsKey` made public (lib-level, not a facade member; LK-10, R-9):
-- `__DrawsKey` stays one release as its alias. And Ignore fonts reaches the HUD (LK-01, R-1, D-09):
-- while the owner ignores fonts, `Token` answers nil for `hud.font` and `hud.outline` and `Resolve`
-- answers the stored value for them (nil for a stored FROM_SKIN), whatever the companion says.
-- And the stock look is retired (LK-02, R-2): no primitive reads `opts.stockDefault` any more
-- (SkinPaint minor 12), so the library itself no longer asks `DrawsKey`; a host may.
-- Minor 9: each owner's font outline, the Skin tab's "Font outline" (LK-03 of Ka0sAddonsCommonTasks
-- docs/2026-10-30-SKIN_FONTS_AND_FEEDBACK, the owner's ruling D-06): `OUTLINE_MODES` ("all", the
-- default, "hud", "off"), GetOutline, SetOutline, WriteChoice's `media.outline`, and `__Tokens`
-- answering "" for `font.outline` under "hud" and for both `font.outline` and `hud.outline` under
-- "off". "all" reads the skin as it states them, and every skin states OUTLINE for both (SkinDefs
-- minor 17). The mode is applied here and nowhere else; P.font, BarStyle, Token and Resolve follow.
-- And VOCAB gains FontFlags (LK-04, D-07) and HudFontSize (LK-06, D-09), SkinPaintExtras minor 7's.
-- Minor 10: a font override of a shipped face brings that face's sizes (LK-F02 of Ka0sAddonsCommonTasks
-- docs/2026-10-31-FONT_PICKERS_AND_SKIN_FACES, its D-07): `__Tokens` lays SkinDefs' `__FACE_SIZES` row
-- over `font.bodySize`, `font.titleSize` and `hud.fontSize`, so body, title and HUD text all keep
-- Prototype's width. A face with no row, a media pack's, draws unscaled at Ka0s Default's sizes, and
-- so does a skin whose own face this client's locale cannot register (FONTS' langmask): the sizes it
-- states were measured for a face that is not drawn. And the default font outline is "hud" (LK-F05,
-- the owner's item 5, D-10): OUTLINE_DEFAULT moves, an owner that never set a mode and a value not in
-- OUTLINE_MODES resolve to it, and `__Tokens` applies it, so window text is unoutlined until an owner
-- picks All text. A stored mode stays. `__StoredOutline` tells a stored mode from the default, so a
-- font or texture write does not store the default as if the player had chosen it.
-- Minor 11: the owner-token block moved out, unchanged, to SkinOwnerTokens.lua (LK-M2-PEEL of
-- Ka0sAddonsCommonTasks docs/2026-10-31-FINDINGS_REMEDIATION), reached through `lib.__takeTokens`.
-- Minors 12 to 14 (L6, FS-T1 and FS-FIX of Ka0sAddonsCommonTasks docs/2026-11-01-FULL_SKINNING): VOCAB
-- gains Mark, MarkText, HudTextColor, HudLabelColor, BarFillColor, HudShadow, BarGloss and HudFont; Ignore
-- fonts reaches `hud.shadow*` as it reaches `hud.outline`; FollowOnce, the record gate every host wrote.
-- Minor 15 (FS-FIX of the same bundle, the owner's rulings of 2026-11-01): a skin's None `bar.borderStyle`
-- defers in Resolve; VOCAB gains BarBorder and HoverArt, SkinPaintExtras minor 16's; a path's numeric
-- segment reaches a list entry, which ResetToSkin and FollowOnce skipped with no word. Then (R3-L7): a
-- font override naming a retired shipped face (`RETIRED_FONTS`, SkinDefsOthers) lands as its successor.
-- Minor 16 (R5-L3 of Ka0sAddonsCommonTasks docs/2026-11-03-SMOKE_ROUND5): VOCAB gains Band and Header,
-- SkinPaintExtras minor 17's, the title band as a frame and every header child centered on it.
-- Minor 17 (SF1-L2 of Ka0sAddonsCommonTasks docs/2026-11-06-REVENDOR_LIBKA0S_V1_89): RegisterOwner's
-- `opts.keepScope`, a Scope another addon's skin copy never writes.
-- Minor 18 (the owner's ruling of 2026-11-08, Ka0sAddonsCommonTasks docs/2026-11-07-WOW_FOREVER_PORT_STEP5):
-- the default skin is per client. `CLIENT_DEFAULTS` and `DefaultSkin()` answer WoW Forever on the
-- Forever client and Ka0s Default on Retail; a choice with no skin, and an unregistered owner, take it.
-- `DEFAULT` stays Ka0s Default, the base every skin's tokens lay over and the draw fallback for a key
-- no skin registers.
-- Minor 19 (LIB-TC-35 of Ka0sAddonsCommonTasks docs/2026-12-08-COLLECTION_SWEEP, Ka0s TradeCraft's
-- review F-008): `Escape(token, text, owner)` and the facade's `S.Escape(token, text)`, a color
-- token's inline escape around `text`, which TradeCraft built for itself as NS.SkinEscape.
-- Minor 20 (PL-LK-X3, Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS X-3): Repaint paints shown
-- frames; a hidden one paints on its next show (`__pending`, a child watcher), or at `PaintPending(owner[, frame])`.
local MAJOR, MINOR = "LibKa0s-Skin-1.0", 20
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

lib.MAJOR, lib.MINOR = MAJOR, MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.Skin = MINOR

--- The stored value that means "take this setting from the skin" (the owner's ruling R3). A
--- profile key holding it resolves through `Resolve` to the owner's skin token.
lib.FROM_SKIN = "@skin"
--- Ka0s Default: the base every skin's tokens lay over, and the skin a key no skin registers draws.
--- It is not the default CHOICE on every client; that is `DefaultSkin()` (minor 18).
lib.DEFAULT = "ka0s"
--- The skin each client's owners wear until they choose another (minor 18, the owner's ruling of
--- 2026-11-08): Ka0s Default on Retail, WoW Forever on the Forever client. Keyed by Compat's ClientKey.
lib.CLIENT_DEFAULTS = { retail = "ka0s", forever = "forever" }
--- The two skin sources: Ka0s's own skins, or EllesmereUI's (SkinEUI.lua).
lib.SOURCES = { "ka0s", "eui" }

-- The vocabulary the facade carries as trampolines into lib.prim: EllesmereUI's names first (its
-- SKINNING_API facade, API version 3), then the Ka0s extras.
lib.VOCAB = {
  "Shell", "Panel", "Inset", "FadeRegions", "FadeNineSlice", "Button", "WhiteButtonLabel",
  "StateButtonLabel", "EditBox", "Checkbox", "Dropdown", "ScrollBar", "Tab", "SetTabSelection",
  "CloseButton", "PageButton", "SquareIcon", "SortHeaderBar", "Font", "White", "ApplyBarFill",
  "GetAccentColor", "GetPanelColor", "GetFont",
  "TitleBar", "Divider", "Footer", "Card", "Slider", "NavItem", "Drawer", "ListRow", "MenuFrame",
  "Tooltip", "Strip", "Cover", "Text", "ChartStyle", "BarStyle", "IconBorder", "GlowColor",
  "BarTexture", "FontFlags", "HudFontSize", "Mark", "MarkText",
  "HudTextColor", "HudLabelColor", "BarFillColor", "HudShadow", "BarGloss", "HudFont", "BarBorder", "HoverArt",
  "Band", "Header",
}

local WEAK_KEYS = { __mode = "k" }

lib.skins    = lib.skins or {}
lib.__order    = lib.__order or {}
lib.owners   = lib.owners or {}
lib.painted  = lib.painted or setmetatable({}, WEAK_KEYS)
-- Minor 20: the frames a repaint passed over while hidden, and each one's watcher (`waits`).
lib.__pending = lib.__pending or setmetatable({}, WEAK_KEYS)
lib.__showWatch = lib.__showWatch or setmetatable({}, WEAK_KEYS)
lib.byOwner  = lib.byOwner or {}
lib.facades  = lib.facades or {}
lib.prim     = lib.prim or {}
-- Owners EllesmereUI painted this session (SkinEUI.lua writes it; its paint is one-way).
lib.euiPainted = lib.euiPainted or {}
-- The last first-paint stamp handed out: a record's `seq` orders the frames a repaint replays.
lib.__paintSeq = lib.__paintSeq or 0
-- The resolved token tables, one per skin key. A cache, rebuilt on demand: emptied here so a newer
-- minor's resolution rules apply, and by RegisterSkin because a skin derives from Ka0s Default.
lib.__resolved = {}
-- Each owner's token table with its overrides over it, `{ base, font, texture, t }`. A cache like
-- `__resolved`, emptied on load so a newer minor's override rules apply.
lib.__overTok = {}
-- Each owner's token table with its owner tokens over it, `{ from, key, gen, t }` (minor 7). A cache
-- like `__overTok`, emptied on load.
lib.__ownTok = {}
-- Each owner's token table with its font outline mode applied, `{ from, mode, t }` (minor 9). A cache
-- like `__overTok`, emptied on load.
lib.__outTok = {}
-- The owner token names refused per owner, `[owner][name] = why`, so each is logged once. Kept across
-- minors: a newer copy re-registering the same bad name must not log it again.
lib.__tokRefused = lib.__tokRefused or {}

local SOURCE_OK = { ka0s = true, eui = true }
-- The font outline modes (minor 9; `lib.OUTLINE_MODES`, below, is their order).
local OUTLINE_OK = { all = true, hud = true, off = true }

--- Hand `err` to the client's error handler and carry on: one raising listener or primitive must
--- not stop the repaint of every frame after it.
local function report(err)
  local h = type(geterrorhandler) == "function" and geterrorhandler()
  if type(h) == "function" then h(err) end
end

local function requireOwner(owner, what)
  if type(owner) ~= "string" or owner == "" then
    error(MAJOR .. ": " .. what .. " needs an owner (the addon folder name)", 3)
  end
end

-- ── skins ────────────────────────────────────────────────────────────────────────────────────

--- Register a skin: `{ key, label, desc, swatches = { 4 hex }, tokens = {...} }`. A second
--- registration of a key replaces the first (a newer SkinDefs.lua re-registering its skins).
--- Answers the stored definition.
function lib:RegisterSkin(def)
  if type(def) ~= "table" or type(def.key) ~= "string" or def.key == "" then
    error(MAJOR .. ": RegisterSkin needs a table with a string key", 2)
  end
  if type(def.tokens) ~= "table" then
    error(MAJOR .. ": RegisterSkin('" .. def.key .. "') needs a tokens table", 2)
  end
  if not self.skins[def.key] then self.__order[#self.__order + 1] = def.key end
  def.label = type(def.label) == "string" and def.label or def.key
  def.desc = type(def.desc) == "string" and def.desc or ""
  def.swatches = type(def.swatches) == "table" and def.swatches or {}
  self.skins[def.key] = def
  self.__resolved = {}
  return def
end

--- The registered definition for `key`, or nil.
function lib:GetSkin(key)
  return self.skins[key]
end

--- Every registered skin's definition, in registration order (Ka0s Default first). A fresh array
--- of the stored definitions: read `key`, `label`, `desc` and `swatches`, never write them.
function lib:Skins()
  local out = {}
  for _, key in ipairs(self.__order) do
    if self.skins[key] then out[#out + 1] = self.skins[key] end
  end
  return out
end

--- The schema kind of a token name, or nil (lib.SCHEMA, from SkinDefs.lua).
local function kindOf(name)
  local idx = lib.__schemaIndex
  local entry = idx and idx[name]
  return entry and entry.kind
end

local function overlay(out, tokens)
  for name, v in pairs(tokens) do out[name] = v end
end

-- `false` is how a skin says "none" for a token Ka0s Default sets (a skin with no inner rule);
-- it resolves to nil. A bool token keeps its false.
local function dropNone(out)
  for name, v in pairs(out) do
    if v == false and kindOf(name) ~= "bool" then out[name] = nil end
  end
end

--- The skin key a choice actually draws: the key itself when registered, else Ka0s Default.
local function effectiveKey(key)
  if type(key) == "string" and lib.skins[key] then return key end
  return lib.DEFAULT
end

--- The complete token table of a skin: Ka0s Default's tokens with the skin's own over them. An
--- unregistered key resolves as Ka0s Default. Cached; the table is shared, so never write to it.
function lib:ResolveSkin(key)
  key = effectiveKey(key)
  local out = self.__resolved[key]
  if out then return out end
  out = {}
  local base = self.skins[self.DEFAULT]
  if base then overlay(out, base.tokens) end
  if key ~= self.DEFAULT and self.skins[key] then overlay(out, self.skins[key].tokens) end
  dropNone(out)
  self.__resolved[key] = out
  return out
end

-- ── owners and their choice ──────────────────────────────────────────────────────────────────

--- Read a host getter's answer: `{ source, skin }`, or two values.
local function readChoice(get)
  if type(get) ~= "function" then return end
  local ok, a, b = pcall(get)
  if not ok then report(a); return end
  if type(a) == "table" then return a.source or a[1], a.skin or a[2] end
  return a, b
end

local function cleanSource(source)
  if SOURCE_OK[source] then return source end
  return "ka0s"
end

--- The default skin choice on this client (minor 18): `CLIENT_DEFAULTS[ClientKey()]` when that skin
--- is registered, else `DEFAULT`. Compat is looked up at call time with no floor, so without it, or
--- on a client that is neither, the answer is Ka0s Default. A host's profile defaults read it, so a
--- new profile, a reset and a profile with no stored skin all land on the client's default.
--- @return string
function lib.DefaultSkin(_)
  local compat = LibStub and LibStub("LibKa0s-Compat-1.0", true)
  local key = compat and type(compat.ClientKey) == "function" and compat.ClientKey()
  local skin = key and lib.CLIENT_DEFAULTS[key]
  if skin and lib.skins[skin] then return skin end
  return lib.DEFAULT
end

local function cleanSkin(skin)
  if type(skin) == "string" and skin ~= "" then return skin end
  return lib:DefaultSkin()
end

--- An override's stored form: a non-empty string key, else nil ("the skin's own"). The FROM_SKIN
--- sentinel is "the skin's own" too, as everywhere else it is stored.
local function mediaKey(v)
  if type(v) == "string" and v ~= "" and v ~= lib.FROM_SKIN then return v end
  return nil
end

--- A font override's stored form: mediaKey's, with a retired shipped face moved to its successor.
local function fontKey(v)
  v = mediaKey(v)
  return v and lib.RETIRED_FONTS and lib.RETIRED_FONTS[v] or v
end

local function fnOr(v, old)
  if type(v) == "function" then return v end
  return old
end

--- Take a registration's hooks onto the owner's record, keeping any it leaves out.
local function takeHooks(o, opts, owner)
  o.reloads = o.reloads or {}
  o.get, o.set, o.log = fnOr(opts.get, o.get), fnOr(opts.set, o.set), fnOr(opts.log, o.log)
  o.label = type(opts.label) == "string" and opts.label or o.label or owner
  if opts.keepScope ~= nil then o.keepScope = opts.keepScope == true end
end

-- ── owner tokens ─────────────────────────────────────────────────────────────────────────────
--
-- SkinOwnerTokens.lua: the three locals below are all that crosses the cut. A copy without that
-- file takes no owner token, and a primitive's slot remap leaves every slot as it was.
lib.__tokenHelpers = { kindOf = kindOf, overlay = overlay, report = report }

function lib.__Remap(_, _, T) return T end

--- Register `owner` (the addon folder name) at the consumer's file load. `opts.get()` answers the
--- profile's `{ source, skin }`; `opts.set(source, skin, ignore, media)` writes it (copy to every
--- Ka0s addon; `ignore` (minor 5) `{ panel, fonts }` or nil, `media` (minor 6) `{ font, texture,
--- outline }` or nil, its `outline` (minor 9) a mode or nil the host stores and restores with
--- `SetOutline`, see WriteChoice); `opts.label` names the addon to the player; `opts.log(line)`,
--- optional, takes the one line the EllesmereUI provider writes when it refuses or stops
--- (SkinEUI.lua). The choice is read once, here; afterwards it moves only through `SetChoice`. A
--- second call updates the hooks and keeps the applied choice. Answers the owner's facade.
--- `opts.tokens` (minor 7), optional, is the owner's own tokens, `{ ["<ns>.<name>"] = { default =
--- <Ka0s Default's value>, follow = "<library token>", skins = { [<skin key>] = <value>|false } } }`:
--- read through `Token`, `Color`, the facade and any primitive opt that names a token, like a library
--- token. A name carries the owner's namespace and a dot, never a library token family's (`text`,
--- `sem`, ...); a bad name or definition is refused and logged once (`opts.log`, else the client's error handler), and the
--- rest still land. A second call adds its tokens and replaces a name it repeats; it does not repaint,
--- so register them at file load, before the first paint. `opts.keepScope` (minor 17), true: another
--- addon's skin copy brings this owner skin and media, never its Scope (`owners[owner].keepScope`).
function lib:RegisterOwner(owner, opts)
  requireOwner(owner, "RegisterOwner")
  opts = type(opts) == "table" and opts or {}
  local o = self.owners[owner]
  if not o then
    local source, skin = readChoice(opts.get)
    o = { source = cleanSource(source), skin = cleanSkin(skin), listeners = {}, reloads = {} }
    self.owners[owner] = o
  end
  takeHooks(o, opts, owner)
  if lib.__takeTokens then lib.__takeTokens(o, owner, opts.tokens) end
  local hook = self.__euiOnOwner
  if type(hook) == "function" then
    local ok, err = pcall(hook, owner)
    if not ok then report(err) end
  end
  return self:For(owner)
end

--- True only for an owner that called RegisterOwner. Every factory that takes an owner paints
--- today's way, verbatim, for a name that is not one.
function lib:IsOwner(owner)
  return type(owner) == "string" and self.owners[owner] ~= nil
end

--- The registered owners, sorted.
function lib:Owners()
  local out = {}
  for name in pairs(self.owners) do out[#out + 1] = name end
  table.sort(out)
  return out
end

--- The label `owner` registered with (`opts.label`, else its folder name), or nil for a name that
--- never called RegisterOwner. What the Appearance tab's copy confirmation names each addon by.
function lib:OwnerLabel(owner)
  local o = self.owners[owner]
  return o and o.label or nil
end

--- Write (source, skin) into `owner`'s profile through the setter it registered (`opts.set`), under
--- pcall: the write of the Appearance tab's copy to every Ka0s addon, which reaches each addon only
--- through its own write seam. `ignore` (minor 5), optional, is `{ panel = bool, fonts = bool }`
--- and reaches the setter as its third argument; a setter written before minor 5 ignores it. Never
--- moves the applied choice (SetChoice and SetIgnore do). `media` (minor 6), optional, is
--- `{ font = key|false, texture = key|false }` and reaches the setter as its fourth argument, each
--- half an LSM key or false for "the skin's own"; a setter written before minor 6 ignores it, and
--- it never moves the applied overrides (SetOverride does). `media.outline` (minor 9), optional, one
--- of `OUTLINE_MODES` (else nil: left alone), never moves the applied mode (SetOutline does); a caller
--- writing it passes both overrides too, as a minor-6 setter stores both halves of any `media`.
--- Answers true when a setter ran and did not raise; false for an unregistered owner, one with no
--- setter, or a raise (handed to the client's error handler).
function lib:WriteChoice(owner, source, skin, ignore, media)
  local o = self.owners[owner]
  if not o or type(o.set) ~= "function" then return false end
  if type(ignore) == "table" then ignore = { panel = ignore.panel == true, fonts = ignore.fonts == true }
  else ignore = nil end
  if type(media) == "table" then
    media = { font = fontKey(media.font) or false, texture = mediaKey(media.texture) or false,
              outline = OUTLINE_OK[media.outline] and media.outline or nil }
  else media = nil end
  local ok, err = pcall(o.set, cleanSource(source), cleanSkin(skin), ignore, media)
  if not ok then report(err); return false end
  return true
end

--- The owner's applied choice: source, skin. An unregistered owner answers "ka0s" and the client's
--- default skin (`DefaultSkin`, minor 18).
function lib:GetChoice(owner)
  local o = self.owners[owner]
  if not o then return "ka0s", self:DefaultSkin() end
  return o.source, o.skin
end

--- True once the owner needs a reload: it left the `eui` source, or a gate condition failed, after
--- EllesmereUI painted it this session. EllesmereUI's paint is one-way, so only a reload removes it.
function lib:PendingReload(owner)
  local o = self.owners[owner]
  return o ~= nil and o.pendingReload == true
end

--- Fire the owner's OnLooksChanged listeners, each under pcall.
local function notify(o)
  for _, fn in ipairs(o.listeners) do
    local ok, err = pcall(fn, o.source, o.skin)
    if not ok then report(err) end
  end
end

-- The override field each LibSharedMedia kind feeds.
local OVERRIDE_FIELD = { font = "font", statusbar = "texture" }

--- LibSharedMedia registered `key` of `kind` (its `LibSharedMedia_Registered` callback): repaint and
--- notify every owner whose override names that key, unless a reload is pending, since until now its
--- tokens fell back to the skin's own. Internal. Answers how many owners repainted.
function lib:__MediaRegistered(kind, key)
  local field = OVERRIDE_FIELD[kind]
  if not field or type(key) ~= "string" then return 0 end
  local n = 0
  for owner, o in pairs(self.owners) do
    if o[field] == key and not o.pendingReload then
      self:Repaint(owner)
      notify(o)
      n = n + 1
    end
  end
  return n
end

--- For SkinEUI.lua: fire `owner`'s OnLooksChanged listeners (EllesmereUI painted it, or its looks
--- changed live).
function lib:__NotifyLooks(owner)
  local o = self.owners[owner]
  if o then notify(o) end
end

--- Set `owner`'s pending-reload flag and, the first time, fire its OnReloadRequest listeners, each
--- under pcall. Answers true only on the call that set the flag. SetChoice and SkinEUI.lua call it.
function lib:__RequestReload(owner)
  local o = self.owners[owner]
  if not o or o.pendingReload then return false end
  o.pendingReload = true
  for _, fn in ipairs(o.reloads or {}) do
    local ok, err = pcall(fn, owner)
    if not ok then report(err) end
  end
  return true
end

local function addListener(list, fn)
  for _, have in ipairs(list) do
    if have == fn then return fn end
  end
  list[#list + 1] = fn
  return fn
end

--- Call `fn(owner)` once, when `owner` first needs a reload (`PendingReload` turns true): on the
--- switch SetChoice answers `reload = true` for, or when a gate condition fails after EllesmereUI
--- painted it. A caller raises its reload popup from this or from SetChoice's answer, not both.
--- Registering the same function twice keeps one entry. Answers fn.
function lib:OnReloadRequest(owner, fn)
  requireOwner(owner, "OnReloadRequest")
  local o = self.owners[owner]
  if not o or type(fn) ~= "function" then return end
  o.reloads = o.reloads or {}
  return addListener(o.reloads, fn)
end

--- A move onto `eui`, handed to SkinEUI.lua's slot: answers handled, reload. Handled is true when
--- EllesmereUI painted the owner on this call, or its gate closed after an earlier paint (then the
--- reload is asked for); otherwise SetChoice repaints as for any change.
function lib:__EUIChoice(owner, source)
  local hook = source == "eui" and self.__euiOnChoice
  if type(hook) ~= "function" then return false, false end
  local handled = hook(owner)
  if handled == "reload" then return true, self:__RequestReload(owner) end
  return handled == true, false
end

--- Move `owner` to (source, skin); nil keeps that half. Idempotent: a choice equal to GetChoice
--- does nothing. Otherwise the new skin is resolved first, every frame recorded for the owner is
--- repainted, and the owner's OnLooksChanged listeners fire. Leaving `eui` after EllesmereUI painted
--- the owner cannot repaint (its paint is one-way): the choice is stored, the owner's pending-reload
--- flag is set, and nothing is repainted. Leaving an `eui` EllesmereUI never painted is an ordinary
--- change: the owner was wearing its Ka0s skin all along. Moving onto `eui` hands the paint to
--- SkinEUI.lua when it is loaded, which paints with EllesmereUI when its gate holds and otherwise
--- leaves the owner on its Ka0s skin. Never writes the host's profile.
--- Answers changed, reload: `reload` is true exactly once per owner, on the switch that first
--- needs a reload, so a caller raises its reload popup at most once.
function lib:SetChoice(owner, source, skin)
  requireOwner(owner, "SetChoice")
  local o = self.owners[owner]
  if not o then return false, false end
  source = source == nil and o.source or cleanSource(source)
  skin = skin == nil and o.skin or cleanSkin(skin)
  if source == o.source and skin == o.skin then return false, false end
  local leavingEUI = o.source == "eui" and source ~= "eui"
  o.source, o.skin = source, skin
  self:ResolveSkin(skin)
  if leavingEUI and self.euiPainted[owner] then return true, self:__RequestReload(owner) end
  if o.pendingReload then return true, false end
  local handled, reload = self:__EUIChoice(owner, source)
  if handled then return true, reload end
  self:Repaint(owner)
  notify(o)
  return true, false
end

-- ── the owner's two exceptions ───────────────────────────────────────────────────────────────

--- The owner's exceptions: ignorePanel (its settings panel stays the client's), ignoreFonts (every
--- string keeps the face and size it was given). false, false for an unregistered owner.
function lib:GetIgnore(owner)
  local o = self.owners[owner]
  if not o then return false, false end
  return o.ignorePanel == true, o.ignoreFonts == true
end

--- Set `owner`'s exceptions; nil keeps that half. Never writes the host's profile (WriteChoice's
--- third argument does). A change repaints every frame recorded for the owner and fires its
--- OnLooksChanged listeners, so both apply live: fonts go back or come back, and the Options
--- instance hands its chrome back as it was and re-renders its pages (OptionsScroll minor 7).
--- Answers changed, reload; `reload` is always false (kept so a caller's two-value read holds).
function lib:SetIgnore(owner, panel, fonts)
  requireOwner(owner, "SetIgnore")
  local o = self.owners[owner]
  if not o then return false, false end
  if panel == nil then panel = o.ignorePanel == true else panel = panel == true end
  if fonts == nil then fonts = o.ignoreFonts == true else fonts = fonts == true end
  if panel == (o.ignorePanel == true) and fonts == (o.ignoreFonts == true) then return false, false end
  o.ignorePanel, o.ignoreFonts = panel, fonts
  if not o.pendingReload then
    self:Repaint(owner)
    notify(o)
  end
  return true, false
end

--- True while `owner`'s settings panel is to be painted (a registered owner whose ignorePanel is
--- off); the Options chrome and the AceGUI rows ask it before they paint. Internal.
function lib:__PanelSkinned(owner)
  local o = self.owners[owner]
  return o ~= nil and not o.ignorePanel
end

--- True when `owner` ignores fonts: P.font gives every string back its own face. Internal.
function lib:__FontsIgnored(owner)
  local o = self.owners[owner]
  return o ~= nil and o.ignoreFonts == true
end

-- The HUD's font tokens: while the owner ignores fonts, the stored value wins for them in
-- `Resolve` and `Token` (minor 8, R-1; the shadow's three since minor 13). `hud.fontSize` is out of scope; `__Tokens` is unchanged,
-- since P.font already hands every painted string back through `__FontsIgnored`.
local HUD_FONT = { ["hud.font"] = true, ["hud.outline"] = true, ["hud.shadow"] = true,
                   ["hud.shadowX"] = true, ["hud.shadowY"] = true }

local function hudFontIgnored(self, owner, name)
  return HUD_FONT[name] == true and self:__FontsIgnored(owner)
end

-- ── the owner's font outline (minor 9) ───────────────────────────────────────────────────────

--- Where the skin's font flags apply for an owner (the Skin tab's "Font outline", D-06), in the tab's
--- order: "all", every string painted for the owner but the mono role, and the HUD; "hud" (the
--- default), the HUD only (`hud.outline`); "off", neither.
lib.OUTLINE_MODES = { "all", "hud", "off" }
lib.OUTLINE_DEFAULT = "hud"
-- The tokens each mode answers "" for in `__Tokens`; "all" leaves both as the skin states them.
local OUTLINE_DROP = { hud = { "font.outline" }, off = { "font.outline", "hud.outline" } }

--- The owner's font outline mode, one of `OUTLINE_MODES`: `OUTLINE_DEFAULT` ("hud") for an owner
--- that never set one and for an unregistered owner.
function lib:GetOutline(owner)
  local o = self.owners[owner]
  return o and o.outline or self.OUTLINE_DEFAULT
end

--- The mode `owner` stored, or nil for one that never moved off the default. Internal: a media write
--- carries this, not `GetOutline`, so the default stays a default in the host's profile.
function lib:__StoredOutline(owner)
  local o = self.owners[owner]
  return o and o.outline or nil
end

--- Put `owner`'s font outline back to never having been set: `OUTLINE_DEFAULT`, repainting as
--- SetOutline does, and nothing stored. Internal: the skin picker's dismissal undoes a preview, and
--- a default left stored would pin that owner when the default moves (`__StoredOutline`).
function lib:__ClearOutline(owner)
  self:SetOutline(owner, self.OUTLINE_DEFAULT)
  local o = self.owners[owner]
  if o then o.outline = nil end
end

--- Set `owner`'s font outline mode; a value not in `OUTLINE_MODES` (nil included) is `OUTLINE_DEFAULT`.
--- Idempotent. Never writes the host's profile (WriteChoice's `media.outline` does). A change
--- repaints every frame recorded for the owner and fires its OnLooksChanged listeners, unless a
--- reload is pending. "Ignore fonts" wins: P.font gives every string its own font, and `Token`
--- leaves `hud.outline` alone, whatever the mode. Answers changed.
function lib:SetOutline(owner, mode)
  requireOwner(owner, "SetOutline")
  local o = self.owners[owner]
  if not o then return false end
  if not OUTLINE_OK[mode] then mode = self.OUTLINE_DEFAULT end
  if mode == (o.outline or self.OUTLINE_DEFAULT) then return false end
  o.outline = mode
  if not o.pendingReload then
    self:Repaint(owner)
    notify(o)
  end
  return true
end

-- ── the owner's font and texture ─────────────────────────────────────────────────────────────

--- The owner's overrides: font, texture, each an LSM key (a `font` and a `statusbar` key), or nil
--- for "the skin's own". nil, nil for an unregistered owner.
function lib:GetOverride(owner)
  local o = self.owners[owner]
  if not o then return nil, nil end
  return o.font, o.texture
end

--- One half of SetOverride: nil keeps `old`, false or "" clears it, a string key sets it (`key`'s form).
local function nextOverride(v, old, key)
  if v == nil then return old end
  return (key or mediaKey)(v)
end

--- Set `owner`'s font and texture overrides (the Appearance tab's "Font and texture"); nil keeps
--- that half, false, "" or FROM_SKIN clears it. Idempotent. An override LibSharedMedia cannot
--- resolve is kept (GetOverride answers it) but leaves the skin's own token in place until a media
--- pack registers the key, which repaints the owner. A font override replaces `font.body`,
--- `font.title` and `hud.font` (`font.mono` and every size stay the skin's); a texture override
--- replaces `bar.texture`. "Ignore fonts" wins over a font override: P.font gives every string its
--- own face either way. Never writes the host's profile (WriteChoice's fourth argument does). A
--- change repaints every frame recorded for the owner and fires its OnLooksChanged listeners,
--- unless a reload is pending. Answers changed.
function lib:SetOverride(owner, font, texture)
  requireOwner(owner, "SetOverride")
  local o = self.owners[owner]
  if not o then return false end
  font, texture = nextOverride(font, o.font, fontKey), nextOverride(texture, o.texture)
  if font == o.font and texture == o.texture then return false end
  o.font, o.texture = font, texture
  if not o.pendingReload then
    self:Repaint(owner)
    notify(o)
  end
  return true
end

--- Call `fn(source, skin)` after each change of the owner's skin. Registering the same function
--- twice keeps one entry. Answers fn.
function lib:OnLooksChanged(owner, fn)
  requireOwner(owner, "OnLooksChanged")
  if type(fn) ~= "function" then return end
  local o = self.owners[owner]
  if not o then return end
  return addListener(o.listeners, fn)
end

-- ── tokens ───────────────────────────────────────────────────────────────────────────────────

-- The one LibSharedMedia subscription, kept across minors. CallbackHandler keeps one callback per
-- (event, target), and the callback reaches `lib` at call time, so a newer minor need not redo it.
lib.__mediaSub = lib.__mediaSub or {}

local function subscribeMedia(LSM)
  local sub = lib.__mediaSub
  if sub.lsm == LSM or type(LSM.RegisterCallback) ~= "function" then return end
  local ok = pcall(LSM.RegisterCallback, sub, "LibSharedMedia_Registered", function(_, kind, key)
    lib:__MediaRegistered(kind, key)
  end)
  if ok then sub.lsm = LSM end
end

--- True when `key` of `kind` resolves to a file: a path, or a key LibSharedMedia has (SkinPaint's
--- P.media rule). Subscribes to late registrations the first time it asks LibSharedMedia.
local function resolves(kind, key)
  if key:find("\\", 1, true) then return true end
  local LSM = LibStub("LibSharedMedia-3.0", true)
  if not (LSM and type(LSM.Fetch) == "function") then return false end
  subscribeMedia(LSM)
  return LSM:Fetch(kind, key, true) ~= nil
end

--- `t` with `face`'s sizes over its own (minor 10, D-07): the row SkinDefs measured for a shipped
--- face, so an override of it is as wide as Ka0s Default's text. Any other face, nil included, takes
--- Ka0s Default's sizes, which is every stored size unscaled: no client can measure it, and the
--- skin's sizes were measured for the skin's own face.
local function layFaceSizes(t, face)
  local rows = lib.__FACE_SIZES
  if not rows then return end
  local row = rows[face]
  if row then
    t["font.bodySize"], t["font.titleSize"], t["hud.fontSize"] = row[1], row[2], row[3]
    return
  end
  local ref = lib:ResolveSkin(lib.DEFAULT)
  t["font.bodySize"], t["font.titleSize"], t["hud.fontSize"] =
    ref["font.bodySize"], ref["font.titleSize"], ref["hud.fontSize"]
end

-- LibSharedMedia's locale groups; every other locale is "western".
local LOCALE_GROUP = { ruRU = "ruRU", koKR = "koKR", zhCN = "zhCN", zhTW = "zhTW" }

--- True for a shipped face this client's locale keeps out of LibSharedMedia (Media's `langmask`), so
--- it can never draw here. Static, so it needs no late-registration handling; a key Media does not
--- ship answers false.
local function faceRefused(face)
  local Media = LibStub("LibKa0s-Media-1.0", true)
  local entry = Media and Media.FONTS and Media.FONTS[face]
  if not (entry and entry.langmask and type(GetLocale) == "function") then return false end
  local group = LOCALE_GROUP[GetLocale()] or "western"
  for _, allowed in ipairs(entry.langmask) do
    if allowed == group then return false end
  end
  return true
end

--- `owner`'s font and texture overrides, each nil unless it resolves.
local function ownerMedia(owner)
  local o = lib.owners[owner]
  local font, texture = o and o.font, o and o.texture
  if font and not resolves("font", font) then font = nil end
  if texture and not resolves("statusbar", texture) then texture = nil end
  return font, texture
end

--- A copy of `base` with the overrides and their sizes on it.
local function layOverrides(base, font, texture, refused)
  local t = {}
  overlay(t, base)
  if font then
    t["font.body"], t["font.title"], t["hud.font"] = font, font, font
    layFaceSizes(t, font)
  elseif refused then
    layFaceSizes(t, nil)
  end
  if texture then t["bar.texture"] = texture end
  return t
end

--- `base` with `owner`'s overrides over it (minor 6): `base` itself when the owner sets none, so
--- Ka0s Default reads unchanged, else a derived copy cached on (base, font, texture). An override
--- that does not resolve is left out, so the skin's own face or texture stands rather than the
--- client's stock font or the flat bar (a media pack removed, or one that registers later). A font
--- override brings its face's sizes where SkinDefs has them, else Ka0s Default's, and with no font
--- override a skin whose own face this locale refuses takes Ka0s Default's too (minor 10). A nil
--- owner has no cache slot, so it gets the copy uncached.
local function withOverrides(owner, base)
  local font, texture = ownerMedia(owner)
  local refused = not font and (faceRefused(base["font.body"]) or faceRefused(base["hud.font"]))
  if not font and not texture and not refused then return base end
  local c = lib.__overTok[owner]
  if c and c.base == base and c.font == font and c.texture == texture then return c.t end
  local t = layOverrides(base, font, texture, refused)
  if owner == nil then return t end
  lib.__overTok[owner] = { base = base, font = font, texture = texture, t = t }
  return t
end

--- `t` with `owner`'s font outline mode applied (minor 9), the mode `GetOutline` answers: `t` itself
--- under "all" and with no owner named, else a derived copy, cached on (t, mode), whose dropped
--- tokens answer "".
local function withOutline(owner, t)
  if owner == nil then return t end
  local mode = lib:GetOutline(owner)
  local drop = OUTLINE_DROP[mode]
  if not drop then return t end
  local c = lib.__outTok[owner]
  if c and c.from == t and c.mode == mode then return c.t end
  local out = {}
  overlay(out, t)
  for _, name in ipairs(drop) do out[name] = "" end
  lib.__outTok[owner] = { from = t, mode = mode, t = out }
  return out
end

--- The owner's base table and the key its owner tokens resolve by: "eui" while EllesmereUI paints
--- the owner, else the skin key it draws.
local function baseOf(owner)
  local hook = lib.__euiTokens
  local t = type(hook) == "function" and hook(owner) or nil
  if t then return t, "eui" end
  local _, skin = lib:GetChoice(owner)
  local key = effectiveKey(skin)
  return lib:ResolveSkin(key), key
end

--- The owner's token table without its overrides (minor 6) or its owner tokens (minor 7): its skin
--- resolved (`ResolveSkin`), or, while EllesmereUI paints the owner, the table SkinEUI.lua derives
--- from EllesmereUI's accent, panel color and font. What the Skin tab's "Skin's default" entries name.
--- Shared: never write to it. Internal.
function lib.__BaseTokens(_, owner)
  return (baseOf(owner))
end

--- The key `owner` draws by: "eui" while EllesmereUI paints it (its derived tokens, the library's
--- technique when EllesmereUI is refused included), else the skin key it wears (`lib.DEFAULT` for
--- Ka0s Default, for a key no skin registers, and for an owner on `eui` before EllesmereUI paints
--- it: the live fallback). An unregistered owner answers `lib.DEFAULT`. Minor 7 (LK-05 of the
--- skinning rollout); public since minor 8 (R-9), lib-level and never a facade member.
function lib.DrawsKey(_, owner)
  local _, key = baseOf(owner)
  return key
end
--- Minor 7's internal name, kept one release as an alias for a copy or test that still names it.
lib.__DrawsKey = lib.DrawsKey

--- The owner's complete token table: `__BaseTokens`, with the owner's font and texture overrides
--- over it (minor 6) where they resolve, its font outline mode applied (minor 9), and its owner
--- tokens over that (minor 7). Shared: never write to it. An unregistered owner reads Ka0s Default.
--- Internal (SkinPaint.lua's P.T and `Token` read it); a host reads tokens through `Token` and `Color`.
function lib.__Tokens(_, owner)
  local base, key = baseOf(owner)
  local t = withOutline(owner, withOverrides(owner, base))
  if not lib.__withOwnTokens then return t end
  return lib.__withOwnTokens(owner, t, key, base)
end

--- The owner's resolved token `name` (from `__Tokens`): a color is `{ r, g, b, a }`, shared, never
--- written to. An unregistered owner reads Ka0s Default. nil for a token the skin leaves alone,
--- which `hud.font`, `hud.outline` and the HUD shadow's three are while the owner ignores fonts
--- (minor 8, R-1; the shadow since minor 13).
function lib:Token(owner, name)
  if hudFontIgnored(self, owner, name) then return nil end
  return self:__Tokens(owner)[name]
end

--- The owner's color token as r, g, b, a (alpha 1 when the token has three components), or nil.
function lib:Color(owner, name)
  local c = self:Token(owner, name)
  if type(c) ~= "table" then return nil end
  return c[1], c[2], c[3], c[4] or 1
end

local function channel(x)
  if x > 1 then x = 1 elseif x < 0 then x = 0 end
  return math.floor(x * 255 + 0.5)
end

--- `text` in the color of the owner's token `token` as an inline escape, `|cffRRGGBB<text>|r`: the
--- token as the skin draws it now, each channel clamped to [0, 1] and rounded, alpha dropped, the
--- text written with tostring. `tostring(text)` alone for a token the skin leaves alone (nil, or not
--- a color). Dot or colon. An unregistered owner reads the default skin, as `Color` does. A caller
--- that caches the string rebuilds it on a skin switch (OnLooksChanged). Minor 19 (LIB-TC-35).
--- @return string
function lib.Escape(a, b, c, d)
  local token, text, owner = a, b, c
  if a == lib then token, text, owner = b, c, d end
  local r, g, bl = lib:Color(owner == nil and MAJOR or owner, token)
  if type(r) ~= "number" or type(g) ~= "number" or type(bl) ~= "number" then return tostring(text) end
  return ("|cff%02x%02x%02x%s|r"):format(channel(r), channel(g), channel(bl), tostring(text))
end

--- True when `value` is the FROM_SKIN sentinel.
function lib.IsFromSkin(value)
  return value == lib.FROM_SKIN
end

-- The two tokens a skin's None hands back to the player (minor 15).
local BAR_EDGE = { ["bar.borderStyle"] = true, ["bar.borderSize"] = true }

--- `value`, or the owner's token `kind` when `value` is the FROM_SKIN sentinel or `fromSkin` (a
--- setting's companion "follow the skin" bool) is true. While the owner ignores fonts, `hud.font`,
--- `hud.outline` and the shadow's three answer the stored `value` whatever the companion says, and nil for a stored
--- FROM_SKIN, which names no face of its own (minor 8, R-1): the host's own setting stands. A skin's
--- None `bar.borderStyle` is no border of its own, so `bar.borderStyle` and `bar.borderSize` answer a
--- stored `value` under it, and a real style wins (minor 15). `S.BarBorder` adds Show border.
function lib:Resolve(owner, kind, value, fromSkin)
  if hudFontIgnored(self, owner, kind) then
    if value == self.FROM_SKIN then return nil end
    return value
  end
  if value ~= self.FROM_SKIN and fromSkin ~= true then return value end
  local defers = value ~= nil and value ~= self.FROM_SKIN and BAR_EDGE[kind]
    and self:Token(owner, "bar.borderStyle") == "None"
  if defers then return value end
  return self:Token(owner, kind)
end

--- The key `seg` names in `t`: itself, else the number it spells where that is a list entry (minor 15).
local function segKey(t, seg)
  local n = t[seg] == nil and tonumber(seg) or nil
  if n ~= nil and t[n] ~= nil then return n end
  return seg
end

--- Walk a dotted path ("font.face", "windows.1.font") to the table holding its last segment.
local function walk(t, path)
  local segs = {}
  for seg in path:gmatch("[^%.]+") do segs[#segs + 1] = seg end
  if #segs == 0 then return nil end
  local parent = t
  for i = 1, #segs - 1 do
    parent = parent[segKey(parent, segs[i])]
    if type(parent) ~= "table" then return nil end
  end
  return parent, segKey(parent, segs[#segs])
end

--- Put every listed key of `profile` back on the skin (the owner's ruling R3). A key whose name
--- ends in `FromSkin` is a companion named directly and is set to true, stored or not and whatever
--- it held (minor 8). A key holding a color (a table), or one with a `<key>FromSkin` companion
--- beside it (OptionsCompose's `fromSkin` pickers, minor 3), keeps its value and gets the companion
--- set to true; with `opts.companions` every listed key does, stored or not (minor 8); any other
--- bool key is set to true; any other key takes the FROM_SKIN sentinel. Keys may be dotted paths
--- into nested tables, a segment naming a list entry by its number too (minor 15); a path whose
--- table does not exist is skipped. Answers how many keys it set.
--- Called as `Skin.ResetToSkin(p, keys[, opts])`.
function lib.ResetToSkin(profile, keys, opts, extra)
  if profile == lib then profile, keys, opts = keys, opts, extra end
  if type(profile) ~= "table" or type(keys) ~= "table" then return 0 end
  local companions = type(opts) == "table" and opts.companions == true
  local n = 0
  for _, path in ipairs(keys) do
    local parent, leaf = walk(profile, tostring(path))
    if type(parent) == "table" then
      local v = parent[leaf]
      if tostring(leaf):match("FromSkin$") then
        parent[leaf] = true
      elseif companions or type(v) == "table" or parent[leaf .. "FromSkin"] ~= nil then
        parent[leaf .. "FromSkin"] = true
      elseif type(v) == "boolean" then
        parent[leaf] = true
      else
        parent[leaf] = lib.FROM_SKIN
      end
      n = n + 1
    end
  end
  return n
end

--- The one step onto the skin, per profile (minor 14). The stamp is per account and following the
--- skin leaves no shape to read, so the profile carries its own record, `skin.fullSkinReset`. Already
--- true: nothing moves, so a companion turned off since stays off, and it answers false. Otherwise
--- `ResetToSkin(profile, keys, opts)`, the record written (the `skin` table is the one table this may
--- create), and true. A bad profile or no `keys` answers false and writes no record. Called as
--- `Skin.FollowOnce(p, keys[, opts])`.
function lib.FollowOnce(profile, keys, opts, extra)
  if profile == lib then profile, keys, opts = keys, opts, extra end
  if type(profile) ~= "table" or type(keys) ~= "table" then return false end
  if type(profile.skin) == "table" and profile.skin.fullSkinReset == true then return false end
  lib.ResetToSkin(profile, keys, opts)
  if type(profile.skin) ~= "table" then profile.skin = {} end
  profile.skin.fullSkinReset = true
  return true
end

-- ── the frame registry and the repaint ───────────────────────────────────────────────────────

local function ownerSet(owner)
  local set = lib.byOwner[owner]
  if not set then
    set = setmetatable({}, WEAK_KEYS)
    lib.byOwner[owner] = set
  end
  return set
end

--- Record that primitive `prim` painted `frame` for `owner` with these arguments, so a skin
--- switch can replay it. One record per frame; a frame painted for a second owner moves to it.
--- Repeating a primitive replaces its arguments and keeps its place in the replay order. Called
--- by the primitives; answers the record, whose `regions` table is the primitive's own.
function lib:Track(owner, frame, prim, ...)
  requireOwner(owner, "Track")
  if type(frame) ~= "table" or type(prim) ~= "string" then return nil end
  local rec = self.painted[frame]
  if rec and rec.owner ~= owner then
    local old = self.byOwner[rec.owner]
    if old then old[frame] = nil end
    self.__pending[frame] = nil
    rec = nil
  end
  if not rec then
    lib.__paintSeq = lib.__paintSeq + 1
    rec = { owner = owner, seq = lib.__paintSeq, calls = {}, order = {}, regions = {} }
    self.painted[frame] = rec
  end
  if not rec.calls[prim] then rec.order[#rec.order + 1] = prim end
  rec.calls[prim] = { n = select("#", ...), ... }
  ownerSet(owner)[frame] = true
  return rec
end

--- Forget `frame` (a pooled widget handed back): it is no longer repainted for anyone.
function lib:Untrack(frame)
  local rec = self.painted[frame]
  if not rec then return end
  local set = self.byOwner[rec.owner]
  if set then set[frame] = nil end
  self.painted[frame] = nil
  self.__pending[frame] = nil
end

--- The primitive a call of `name` for `owner` runs: SkinEUI.lua's route while EllesmereUI paints the
--- owner, else `lib.prim[name]`.
local function primOf(owner, name)
  local route = lib.__euiRoute
  local fn = type(route) == "function" and route(owner, name) or nil
  return fn or lib.prim[name]
end

--- Replay one frame's primitives, in the order they first painted it.
local function replay(owner, frame, rec)
  local calls = 0
  for _, name in ipairs(rec.order) do
    local fn, args = primOf(owner, name), rec.calls[name]
    if type(fn) == "function" and args then
      local ok, err = pcall(fn, owner, frame, unpack(args, 1, args.n))
      if not ok then report(err) end
      calls = calls + 1
    end
  end
  return calls
end

local function bySeq(a, b) return (a.seq or 0) < (b.seq or 0) end

local function onWatchShow(w) local fn = lib.__paintOnShow; if fn then fn(w.__lkSkinFrame) end end  -- watcher's OnShow

--- True when `frame` is not visible now and carries (or takes) its watcher: a library-owned child whose
--- OnShow fires as `frame` comes into view, after `frame`'s own; a host's SetScript cannot drop it. A
--- target that is no Frame (a region, a plain table) or takes no child (CreateFrame raises) paints now.
local function waits(frame)
  local isType, vis = frame.IsObjectType, frame.IsVisible
  local okType, isFrame = pcall(type(isType) == "function" and isType or error, frame, "Frame")
  if not (okType and isFrame) or type(vis) ~= "function" then return false end
  local ok, shown = pcall(vis, frame)
  if not ok or shown then return false end
  if lib.__showWatch[frame] then return true end
  local made, w = pcall(CreateFrame, "Frame", nil, frame)
  if not (made and type(w) == "table") then return false end
  w.__lkSkinFrame, lib.__showWatch[frame] = frame, w
  w:SetScript("OnShow", onWatchShow)
  if lib.__ours then lib.__ours[w] = true end   -- SkinPaint's set: no fade or region walk takes it
  return true
end

--- Replay `list` (each `{ frame, rec, seq }`) in first-paint order, as a repaint. Answers the calls.
local function replayAll(list)
  table.sort(list, bySeq)
  local calls, was = 0, lib.__repainting
  lib.__repainting = true
  for _, e in ipairs(list) do calls = calls + replay(e.rec.owner, e.frame, e.rec) end
  lib.__repainting = was
  return calls
end

function lib.__paintOnShow(frame)   -- a waiting frame came into view
  local rec = lib.__pending[frame] and lib.painted[frame]
  lib.__pending[frame] = nil
  if rec then replayAll({ { frame = frame, rec = rec, seq = rec.seq } }) end
end

--- Re-run the primitives recorded for `owner`'s frames in its current skin, each frame once, in
--- first-paint order (a frame moved to it counts from the move), its primitives in theirs, with
--- `lib.__repainting` up. Minor 20: only frames shown now; one not visible is marked pending and
--- paints as it next comes into view (`waits`) or at `PaintPending`. Answers the primitive calls made now.
function lib:Repaint(owner)
  local set = self.byOwner[owner]
  if not set then return 0 end
  local recs, pending = {}, self.__pending
  for frame in pairs(set) do
    local rec = self.painted[frame]
    if rec and rec.owner == owner then
      local wait = waits(frame) or nil
      pending[frame] = wait
      if not wait then recs[#recs + 1] = { frame = frame, rec = rec, seq = rec.seq } end
    end
  end
  return replayAll(recs)
end

--- Paint now what a repaint left pending for `owner` (`frame` alone, else all), for a host that reads
--- a hidden frame's look before it shows or in its own OnShow, which runs first (`waits`). Answers the calls.
function lib:PaintPending(owner, frame)
  local recs, pending = {}, self.__pending
  for f in pairs(frame ~= nil and { [frame] = true } or pending) do
    local rec = pending[f] and self.painted[f]
    if rec and rec.owner == owner then
      pending[f] = nil
      recs[#recs + 1] = { frame = f, rec = rec, seq = rec.seq }
    end
  end
  return replayAll(recs)
end

-- ── the facade ───────────────────────────────────────────────────────────────────────────────

local function trampoline(owner, name)
  return function(...)
    local fn = primOf(owner, name)
    if fn then return fn(owner, ...) end
  end
end

--- (Re)fill S's entries with this minor's closures, in place: a host's cached S keeps working
--- across a minor upgrade. Every closure reaches `lib` at call time and captures only the owner
--- and a name.
local function fillFacade(S, owner)
  S.owner, S.apiVersion, S.FROM_SKIN = owner, 3, lib.FROM_SKIN
  for _, name in ipairs(lib.VOCAB) do S[name] = trampoline(owner, name) end
  S.Token = function(name) return lib:Token(owner, name) end
  S.Color = function(name) return lib:Color(owner, name) end
  S.Escape = function(token, text) return lib.Escape(token, text, owner) end
  S.Resolve = function(kind, value, fromSkin) return lib:Resolve(owner, kind, value, fromSkin) end
  S.OnLooksChanged = function(fn) return lib:OnLooksChanged(owner, fn) end
  S.IsEnabled = function() return lib:IsOwner(owner) end
  S.GetStyle = function()
    local _, skin = lib:GetChoice(owner)
    return "ka0s:" .. effectiveKey(skin)
  end
  return S
end

--- The owner's facade S: the painting vocabulary bound to `owner`, plus Token, Color, Escape, Resolve,
--- OnLooksChanged, IsEnabled, GetStyle, apiVersion and FROM_SKIN. One table per owner, kept for
--- the session. Does not register the owner: an unregistered owner's facade reads Ka0s Default.
function lib:For(owner)
  requireOwner(owner, "For")
  local S = self.facades[owner]
  if not S then
    S = fillFacade({}, owner)
    self.facades[owner] = S
  end
  return S
end

-- A newer minor re-fills every facade an older one built, so the hosts' cached tables run this
-- copy's trampolines.
for owner, S in pairs(lib.facades) do fillFacade(S, owner) end
