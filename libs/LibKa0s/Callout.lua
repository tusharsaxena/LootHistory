-- LibKa0s-Callout-1.0 — the big center-screen call-out: countdown numbers, stock and custom texts.
--
-- ── WHY THIS EXISTS ──────────────────────────────────────────────────────────────────────────
--
-- Combat Trail's race countdown drew its numbers off a chain of timers that drifted against the race
-- clock it was counting down to, and every other Ka0s addon that wants a "3, 2, 1, GO" or a big
-- "MOVE" would write the same frame, font, animation and voice again. This file is that call-out,
-- once (the owner's decisions of 2026-11-13, docs/superpowers/plans/2026-11-13-callout.md;
-- adoption issue LibKa0s#85).
--
-- ── THE CONTRACT ─────────────────────────────────────────────────────────────────────────────
--
-- `Callout:New(d)` answers one instance. `d.db` (required) is the host's profile table the instance
-- reads and writes its settings into, or a getter answering it (so a profile switch is followed);
-- `Callout.DEFAULTS` is the table a host seeds it from. Everything else in `d` is optional: `name`
-- (the frame's global name), `addon` and `vendorPath` (where the payload sits, for the voice packs
-- and the bundled fonts), `soundsBase` (the folder holding the packs, overriding the one `addon`
-- implies), `skin` (a registered skin owner, for the "Skin font" choice, the drag strip and,
-- from minor 3, the glow's skin color), `label` (the drag strip's text), from minor 5 `onClose` and
-- `onSettings` (the drag strip's close and settings marks) and `debug` (`debug(tag, msg)`).
-- docs/api/Callout/version-5.6-docs.md is the full contract.
--
-- ── WHERE A WRITE GOES (minor 2) ─────────────────────────────────────────────────────────────
--
-- With `d.path` (the prefix the host registered the call-out's schema rows under, `"callout."`) and
-- `d.set` (the host's single write seam, `NS.SetByPath`), every write the instance makes, a drag's
-- saved point included, is `d.set(d.path .. key, value)`: architecture-§5's helper validates, stores,
-- reacts and announces, and the instance only ever READS `d.db`. Without them the instance writes
-- `d.db` itself, as at minor 1; that route still works and is not conforming for a Ka0s host, whose
-- every setting needs a row and whose every write goes through its helper.
--
-- ── TIMING ───────────────────────────────────────────────────────────────────────────────────
--
-- `Countdown{ endsAt, from, finish, onTick, onDone }`. The number shown is ALWAYS
-- `math.ceil(endsAt - GetTime())`, read in an OnUpdate while the countdown runs, so it flips on the
-- frame the true remaining time crosses the integer, and a host drawing its own clock off the same
-- `endsAt` can never disagree with it. There is no timer chain to drift. The OnUpdate is armed only
-- while a countdown runs or a call-out waits out its hold, on a clock frame of its own with no
-- parent (so hiding the UI does not stop a countdown's onDone), and is cleared the moment neither
-- is true. Animations are AnimationGroups, which the client runs; no Lua runs per frame for them.
--
-- ── SOUND ────────────────────────────────────────────────────────────────────────────────────
--
-- The `voice` setting is a pack key of `Callout.PACKS` (a folder under media/sounds/callout/),
-- "tts" (the client's text to speech, C_VoiceChat.SpeakText with the player's chosen voice from
-- C_VoiceChat.GetTtsVoices) or "off". Both calls are presence-checked at call time, and their
-- signatures are the same on Retail and WoW Forever (Blizzard's generated API documentation, live and
-- forever branches, read 2026-11-13: SpeakText(voiceID, text, rate, volume, overlap)), so nothing
-- here is version-variant and nothing routes through LibKa0s-Compat-1.0. A pack line the consumer
-- pruned away (PlaySoundFile answers false) is silence, reported once per file through `d.debug`.
--
-- ── DEPENDENCIES ─────────────────────────────────────────────────────────────────────────────
--
-- LibStub and LibKa0s-Core-1.0 minor 1 or newer, the gate every module here takes so a partial
-- payload is every module absent. LibKa0s-Media-1.0 (the bundled fonts), LibKa0s-Skin-1.0 (the skin's
-- font), LibKa0s-Widgets-1.0 (the drag strip) and LibSharedMedia-3.0 are each resolved at the call
-- that needs them and optional. No SavedVariables of its own, no secret value passes through it,
-- and nothing here is a protected call, so it works in combat.

local core = LibStub and LibStub("LibKa0s-Core-1.0", true)
local NEEDS_CORE = 1
if not core or (core.MINOR or 0) < NEEDS_CORE then return end   -- no NewLibrary; module absent

-- Minor 1: the major (plan row L3).
-- Minor 2 (plan row L11, v1.98.0): the host-write route (`d.path` and `d.set`, `d.colorEncode`),
-- the leaf keys `texts.<KEY>`, `muted.<KEY>` and `colors.<kind>` that Get and Set take, and a color
-- read in either shape.
-- Minor 3 (plan row L15, v1.100.0): the glow behind the text as AuraMaster's text glow is: an on/off
-- `glow`, `glowIntensity`, `glowThickness`, `glowX` / `glowY`, and its color (`glowCustom` with
-- `glowColor`, `useClassColorGlow`, `glowColorFromSkin`; off, each word's kind color, as before).
-- A stored "off" / "soft" / "strong" reads as the same look (`GLOW_LEGACY`, `MigrateGlow`), and
-- Set("glow", choice) still takes one, written as those keys. Six more voice packs (plan row L16),
-- the arena announcer the default `voice`.
-- Minor 4 (plan row L17, v1.102.0): new look defaults, the owner's own in-game settings: the face
-- Oxanium SemiBold (`FONT_DEFAULT`), a 1 px shadow up and to the right (`shadowX = 1`,
-- `shadowY = 1`), and a black glow at full intensity, 1 px thick, 1 px right and 1 px down
-- (`glowCustom`, `glowColor = { 0, 0, 0 }`, `glowIntensity = 1`, `glowThickness = 1`, `glowX = 1`,
-- `glowY = -1`). A host that stored its own values reads them as before; `GLOW_LEGACY` is unchanged.
-- Minor 5 (LibKa0s#100, `SD-LK-100`): the descriptor's `onClose` and `onSettings` (functions) reach
-- the drag strip, so the strip carries its close mark (the standard's HUD header rule: close hides or
-- disables the display) and its settings mark opens the host's page. Each is called under pcall, as
-- every host callback here is. Without them the strip is minor 4's: no X, and the settings mark
-- opens the `skin` owner's registered opener. Extended, unreleased (LibKa0s#97, `SD-LK-97` Batch C,
-- the owner's R-2, U-1 and U-2): the look follows the skin (Skin font, an "@skin" outline, the skin's
-- glow color, `fontShadowFromSkin`), numbers read `hud.text` (`numberColorFromSkin`), the other kinds
-- their `sem.*` token until the player picks a color (`MEANING`), and with an owner the text and its
-- halo go through the facade's HudFont and HudFontSize. `FollowKeys` names a host's one-time move
-- and `MoveToSkin` makes it (the Skin font stored as itself, never "@skin").
-- Minor 6 (FU-LK-CALLOUT of Ka0sAddonsCommonTasks docs/2026-11-21-SYNC_FOLLOWUPS, layout-§1): the write
-- route and the setting verbs moved, unchanged, to CalloutRoute.lua, and the sound to CalloutSound.lua;
-- this file hands them its locals as `lib.__calloutKit`. No member and no behavior changes.
-- Minor 8 (LG-10, G-16 of Ka0sAddonsCommonTasks docs/2026-12-09-ADDON_POLISH/): the tag line.
-- `Show(what, { tag })`, `Countdown{ tag }` and a custom entry's `tag` (a non-empty string; anything
-- else is ignored) draw it as a second, smaller line under the word, in the word's face and kind
-- color, on the content frame, so it animates, holds and fades with the word; the voice still says
-- the stock line. preview-mode (WowAddonStandards v2.129.0) has a test or simulated call-out carry
-- the mode's tag in its own text. Without a tag nothing differs from minor 7.
-- Minor 9 (SC-4, SC-5 and SC-6 of docs/settings-coverage/2026-12-24/, the owner's rulings of 2026-12-24):
-- three settings, each defaulting to minor 8's literal, so nothing differs until a host stores one.
-- `alpha` (0.1 to 1, default 1) is the call-out's opacity at its peak, and the end fade runs from it to
-- 0; `tagScale` (0.2 to 1, default 0.45, the old TAG_SCALE) is the tag line's size over the word's;
-- `fade` (0 to 2 seconds, default 0.25, the old FADE) is the end fade's length, 0 hiding the call-out
-- at its hold's end with no fade. Look() answers all three.
local MAJOR, MINOR = "LibKa0s-Callout-1.0", 9
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

lib.MAJOR, lib.MINOR = MAJOR, MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.Callout = MINOR

-- ── the voice packs ──────────────────────────────────────────────────────────────────────────
--
-- One row per bundled pack: the `voice` setting's key, the folder under media/sounds/callout/ its
-- lines sit in, and the name a settings row shows. Order is the settings row's order: the arena
-- announcer (the default), then the female voices, then the male. A new pack is a row here and a
-- folder of LINES; nothing else names a pack. The first two packs (v1.96.0) keep their keys
-- `female` and `male`, so a stored choice still reads; every pack since is keyed by its folder.
lib.PACKS = {
  { key = "male-arena-john", folder = "male-arena-john", name = "Arena announcer (John)" },
  { key = "female",          folder = "female-kathleen", name = "Female (Kathleen)" },
  { key = "female-kristin",  folder = "female-kristin",  name = "Female (Kristin)" },
  { key = "female-cori",     folder = "female-cori",     name = "Female (Cori)" },
  { key = "female-bella",    folder = "female-bella",    name = "Female (Bella)" },
  { key = "male",            folder = "male-joe",        name = "Male (Joe)" },
  { key = "male-john",       folder = "male-john",       name = "Male (John)" },
  { key = "male-norman",     folder = "male-norman",     name = "Male (Norman)" },
}
lib.TTS, lib.OFF = "tts", "off"           -- the two `voice` values that are not a pack

local PACK = {}
for _, p in ipairs(lib.PACKS) do PACK[p.key] = p end

-- ── the texts ────────────────────────────────────────────────────────────────────────────────
--
-- The kinds, each with a default color the player can change.
lib.KINDS = { "number", "info", "go", "stop", "warn", "error" }
local KIND = {}
for _, k in ipairs(lib.KINDS) do KIND[k] = true end

-- The stock call-outs: key -> the text shown, its kind and what a voice says. `say` is the words
-- the packs speak (text to speech says the same), so PAUSE says "Pause" and LAST_TEN "Ten
-- seconds" whatever the text shown. Each key's pack line is its lower-case name (`NEW_BEST` -> `new_best.ogg`); the numbers 1 to 20 are `1.ogg` .. `20.ogg`.
lib.STOCK = {
  READY     = { text = "READY",     kind = "info",  say = "Ready" },
  GO        = { text = "GO!",       kind = "go",    say = "Go" },
  START     = { text = "START",     kind = "go",    say = "Start" },
  STOP      = { text = "STOP",      kind = "stop",  say = "Stop" },
  WARNING   = { text = "WARNING",   kind = "warn",  say = "Warning" },
  ERROR     = { text = "ERROR",     kind = "error", say = "Error" },
  DONE      = { text = "DONE",      kind = "info",  say = "Done" },
  FINISH    = { text = "FINISH",    kind = "go",    say = "Finish" },
  NEW_BEST  = { text = "NEW BEST",  kind = "go",    say = "New best" },
  PAUSE     = { text = "PAUSED",    kind = "warn",  say = "Pause" },
  RESUME    = { text = "RESUME",    kind = "info",  say = "Resume" },
  CANCELED = { text = "CANCELED", kind = "stop",  say = "Canceled" },
  PULL      = { text = "PULL",      kind = "warn",  say = "Pull" },
  INTERRUPT = { text = "INTERRUPT", kind = "warn",  say = "Interrupt" },
  MOVE      = { text = "MOVE",      kind = "warn",  say = "Move" },
  DEFENSIVE = { text = "DEFENSIVE", kind = "warn",  say = "Defensive" },
  REBUFF    = { text = "REBUFF",    kind = "info",  say = "Rebuff" },
  EXPIRING  = { text = "EXPIRING",  kind = "warn",  say = "Expiring" },
  UPGRADE   = { text = "UPGRADE",   kind = "go",    say = "Upgrade" },
  TIME_UP   = { text = "TIME UP",   kind = "stop",  say = "Time up" },
  VICTORY   = { text = "VICTORY",   kind = "go",    say = "Victory" },
  FAILED    = { text = "FAILED",    kind = "error", say = "Failed" },
  LAST_TEN  = { text = "LAST TEN",  kind = "warn",  say = "Ten seconds" },
}
lib.STOCK_ORDER = { "READY", "GO", "START", "STOP", "WARNING", "ERROR", "DONE", "FINISH", "NEW_BEST",
  "PAUSE", "RESUME", "CANCELED", "PULL", "INTERRUPT", "MOVE", "DEFENSIVE", "REBUFF", "EXPIRING",
  "UPGRADE", "TIME_UP", "VICTORY", "FAILED", "LAST_TEN" }

lib.MAX_FROM = 20                         -- the longest countdown, and the highest number with a line

-- Every line a pack carries, file names without the extension: the stock keys, then 1 .. 20.
lib.LINES = {}
for _, key in ipairs(lib.STOCK_ORDER) do lib.LINES[#lib.LINES + 1] = key:lower() end
for n = 1, lib.MAX_FROM do lib.LINES[#lib.LINES + 1] = tostring(n) end
lib.SOUND_EXT = ".ogg"

-- ── the choices ──────────────────────────────────────────────────────────────────────────────

lib.FONT_SKIN, lib.FONT_GAME = "Skin font", "Game default"   -- the two font values that are no face
-- The bundled display face: the default to minor 5's skin defaults, now what an owner-less (or
-- fonts-ignored) Skin font draws. A LibKa0s-Media-1.0 face, also its LSM name (Bold to minor 3).
lib.FONT_DEFAULT = "Ka0s Oxanium SemiBold"
lib.FROM_SKIN = "@skin"                   -- the Skin major's sentinel: an outline (or face) from the skin
lib.OUTLINES = { lib.FROM_SKIN, "NONE", "OUTLINE", "THICKOUTLINE", "MONOCHROME" }
lib.GLOWS = { "off", "soft", "strong" }    -- the retired glow choice (to minor 2), GLOW_LEGACY's keys
lib.ANIMS = { "slam", "pulse", "glow", "blink", "shake", "none" }
lib.CHANNELS = { "Master", "SFX", "Dialog" }
lib.SIZE_MIN, lib.SIZE_MAX = 32, 200
lib.ALPHA_MIN, lib.ALPHA_MAX = 0.1, 1      -- minor 9: the opacity's range (the floor keeps it findable)
lib.TAG_SCALE_MIN, lib.TAG_SCALE_MAX = 0.2, 1   -- minor 9: the tag line's share of the word's size
lib.FADE_MAX = 2                          -- minor 9: the longest end fade, seconds (0 is no fade)
-- frame-layering-§1's T5 non-interactive screen alert (`SCREEN_ALERT`): FULLSCREEN, mouse disabled
-- while locked. HIGH is the interactive toast's tier, and the Blizzard Settings panel (HIGH, toplevel)
-- would cover a call-out unlocked or tested from it.
lib.STRATA = "FULLSCREEN"
lib.WIDTH = 900                           -- the frame's width; its height follows the size

--- The settings a host seeds its profile with (AceDB copies a defaults table, so pass this one; a
--- host copying by hand copies `point` and `colors` too, never shares them).
--- From SD-LK-97 the look is the skin's (R-2, U-1): the Skin font, its outline, its shadow
--- (`fontShadowFromSkin`; the stored shadow while off), its glow color, `hud.text` for numbers, and
--- each meaning kind's `sem.*` token, whose default here is Ka0s Default's value of it.
lib.DEFAULTS = {
  font = lib.FONT_SKIN, size = 96, outline = lib.FROM_SKIN,
  shadow = true, shadowX = 1, shadowY = 1, fontShadowFromSkin = true, numberColorFromSkin = true,
  colors = {
    number = { 1, 1, 1 },        info = { 0.3, 0.8, 1 },    go = { 0.35, 0.8, 0.45 },
    stop   = { 1, 0.33, 0.33 },  warn = { 1, 0.5, 0 },      error = { 1, 0.33, 0.33 },
  },
  -- The glow behind the text (minor 3): on. From minor 4 at full intensity, 1 px thick, 1 px right
  -- and 1 px down, the swatch black; from SD-LK-97 drawn in the skin's glow color.
  glow = true, glowIntensity = 1, glowThickness = 1, glowX = 1, glowY = -1,
  glowCustom = true, glowColor = { 0, 0, 0 }, useClassColorGlow = false, glowColorFromSkin = true,
  anim = "slam", hold = 1.5,
  -- Minor 9: the opacity at its peak, the tag line's share of the word, and the end fade's seconds,
  -- each minor 8's literal.
  alpha = 1, tagScale = 0.45, fade = 0.25,
  point = { "CENTER", "CENTER", 0, 180 },
  voice = "male-arena-john", channel = "Master", speakFrom = 5,
  ttsVoice = false, ttsRate = 0, ttsVolume = 100,   -- false: the client's first voice
  texts = {},                                        -- key -> the player's own text for a stock key
  muted = {},                                        -- key -> true: that stock key shows unspoken
}

--- What a stored minor-2 `glow` choice reads as (minor 3): the halo was the text's size times 1.04
--- ("soft") or 1.1 ("strong") at alpha 0.35 or 0.7, so at the default size 96 "soft" is 2 px out and
--- "strong" 5. A setting stored on its own wins over the choice. Never mutate it.
lib.GLOW_LEGACY = {
  off    = { glow = false },
  soft   = { glow = true, glowIntensity = 0.35, glowThickness = 2 },
  strong = { glow = true, glowIntensity = 0.7, glowThickness = 5 },
}

--- The meaning kinds' tokens (U-2): with no color picked (nothing stored, or a stored default of
--- this or v1.107.0's minor) the kind draws its owner's token; a picked color wins. "number" is HUD
--- text, not a meaning: `numberColorFromSkin` is its companion. Never mutate it.
lib.MEANING = { info = "sem.info", go = "sem.good", stop = "sem.bad", warn = "sem.warn", error = "sem.bad" }
local COLORS_BEFORE = {   -- the kinds' defaults to v1.107.0, a stored copy of which follows too
  info = { 0.35, 0.75, 1 }, go = { 0.3, 1, 0.45 }, stop = { 1, 0.35, 0.3 }, warn = { 1, 0.78, 0.2 },
  error = { 1, 0.2, 0.25 },
}

--- What `FollowKeys` compares against: the look settings whose v1.107.0 (minor 4, plan row L17)
--- defaults the skin now replaces. Never mutate it.
lib.FOLLOW_FROM = { font = "Ka0s Oxanium SemiBold", outline = "THICKOUTLINE", glowColorFromSkin = false }
local FOLLOW_ORDER = { "font", "outline", "glowColorFromSkin" }
local FOLLOW_TO = { font = lib.FONT_SKIN, outline = lib.FROM_SKIN, glowColorFromSkin = true }   -- MoveToSkin's writes

local TAG = "CALLOUT"
local HEIGHT_FACTOR = 1.5                 -- the frame's height over the font size
local HANDLE_GAP = 2
local HANDLE_LEVEL = 10                   -- the drag strip's level over the frame's

-- ── small readers ────────────────────────────────────────────────────────────────────────────

local function inList(list, v)
  for _, x in ipairs(list) do if x == v then return true end end
  return false
end

-- The secret test comes first: in the client type() of a secret number answers "number" and
-- any comparison of it raises (WidgetsDragPlace minor 1, the owner's v1.124.0 smoke).
local function finite(v)
  local secret = issecretvalue
  if secret and secret(v) then return false end
  return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function between(lo, hi) return function(v) return finite(v) and v >= lo and v <= hi end end

local function oneOf(list) return function(v) return inList(list, v) end end

local function nonEmpty(v) return type(v) == "string" and v ~= "" end

local function isBool(v) return type(v) == "boolean" end

--- A stored color's channels, in either shape: named keys (`{ r =, g =, b = }`, the Options
--- descriptor's default codec) or an array (`{ r, g, b }`, what the instance writes into `d.db`
--- itself). Nil for anything else.
local function rgb(c)
  if type(c) ~= "table" then return nil end
  local r, g, b = c.r, c.g, c.b
  if r == nil and g == nil and b == nil then r, g, b = c[1], c[2], c[3] end
  if finite(r) and finite(g) and finite(b) then return r, g, b end
  return nil
end

local function validColor(c) return rgb(c) ~= nil end


-- The nine region points SetPoint takes. A stored anchor outside them would raise in SetPoint.
local ANCHOR = { TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
  BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true }

local function validPoint(pt)
  return type(pt) == "table" and ANCHOR[pt[1]] == true and (pt[2] == nil or ANCHOR[pt[2]] == true)
    and (pt[3] == nil or finite(pt[3])) and (pt[4] == nil or finite(pt[4]))
end

local function validVoice(v) return PACK[v] ~= nil or v == lib.TTS or v == lib.OFF end

local function validTexts(v)
  if type(v) ~= "table" then return false end
  for k, s in pairs(v) do
    if not (lib.STOCK[k] and type(s) == "string") then return false end
  end
  return true
end

local function validMuted(v)
  if type(v) ~= "table" then return false end
  for k, m in pairs(v) do
    if not (lib.STOCK[k] and type(m) == "boolean") then return false end
  end
  return true
end

-- What each setting may hold. A stored value that fails is read as the default (never written).
local VALID = {
  font = nonEmpty, size = between(lib.SIZE_MIN, lib.SIZE_MAX), outline = oneOf(lib.OUTLINES),
  shadow = isBool, shadowX = between(-20, 20), shadowY = between(-20, 20),
  fontShadowFromSkin = isBool, numberColorFromSkin = isBool, glow = isBool, glowIntensity = between(0.05, 1), glowThickness = between(1, 6),
  glowX = between(-20, 20), glowY = between(-20, 20), glowCustom = isBool, glowColor = validColor,
  useClassColorGlow = isBool, glowColorFromSkin = isBool,
  anim = oneOf(lib.ANIMS), hold = between(0.2, 10),
  alpha = between(lib.ALPHA_MIN, lib.ALPHA_MAX), tagScale = between(lib.TAG_SCALE_MIN, lib.TAG_SCALE_MAX),
  fade = between(0, lib.FADE_MAX),   -- minor 9
  point = validPoint, voice = validVoice, channel = oneOf(lib.CHANNELS),
  speakFrom = function(v) return between(1, lib.MAX_FROM)(v) and v == math.floor(v) end,
  ttsVoice = function(v) return v == false or finite(v) end,
  ttsRate = between(-10, 10), ttsVolume = between(0, 100),
  texts = validTexts, muted = validMuted,
}
lib.SETTINGS = {}
for key in pairs(VALID) do lib.SETTINGS[#lib.SETTINGS + 1] = key end
table.sort(lib.SETTINGS)

local function copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = copy(x) end
  return t
end

local function debugOut(S, msg)
  local sink = S.d.debug
  if type(sink) == "function" then pcall(sink, TAG, msg) end
end

--- Report `what` through d.debug the first time only.
local function logOnce(S, what)
  if S.logged[what] then return end
  S.logged[what] = true
  debugOut(S, what)
end

--- A host callback, under pcall: a raise reaches the error handler and the call-out runs on.
local function call(S, fn, ...)
  if type(fn) ~= "function" then return end
  local ok, err = pcall(fn, ...)
  if ok then return end
  local handler = type(geterrorhandler) == "function" and geterrorhandler() or nil
  if handler then pcall(handler, err) end
  debugOut(S, "callback failed: " .. tostring(err))
end

-- ── the settings ─────────────────────────────────────────────────────────────────────────────

local function store(S)
  local t = S.d.db
  if type(t) == "function" then t = t() end
  return type(t) == "table" and t or nil
end

local function get(S, key)
  local t = store(S)
  local v = t and t[key]
  if v ~= nil and VALID[key](v) then return v end
  local legacy = t and lib.GLOW_LEGACY[t.glow]   -- a minor-2 glow choice, read as its look (minor 3)
  if legacy and legacy[key] ~= nil then return legacy[key] end
  return lib.DEFAULTS[key]
end

--- The pack keys this instance offers, as a set: the packs whose folder `d.packs` names (the host's
--- `LibKa0s sounds:` line, each `callout/<folder>` or the bare folder), or every pack when `d.packs`
--- is not a table. Read once per instance: the shipped payload does not change in a session.
local function offered(S)
  if S.offered then return S.offered end
  local out, want = {}, S.d.packs
  local ships
  if type(want) == "table" then
    ships = {}
    for _, f in ipairs(want) do
      if type(f) == "string" then ships[(f:gsub("^callout/", ""))] = true end
    end
  end
  for _, p in ipairs(lib.PACKS) do
    if not ships or ships[p.folder] then out[p.key] = true end
  end
  S.offered = out
  return out
end

--- The voice as the instance speaks it. A stored (or default) pack the host does not ship reads as
--- the first pack it does ship, else off: an undeclared pack is never played.
local function voiceOf(S)
  local v = get(S, "voice")
  if not PACK[v] or offered(S)[v] then return v end
  for _, p in ipairs(lib.PACKS) do
    if offered(S)[p.key] then return p.key end
  end
  return lib.OFF
end

local function resolve(major) return LibStub and LibStub(major, true) end

--- The host's skin facade (`d.skin`, a registered owner), or nil.
local function skinFacade(S)
  local Skin = resolve("LibKa0s-Skin-1.0")
  local owner = S.d.skin
  if not (Skin and type(owner) == "string" and type(Skin.IsOwner) == "function" and type(Skin.For) == "function"
    and Skin:IsOwner(owner)) then
    return nil
  end
  return Skin:For(owner)
end

--- r, g, b of the facade's `member(...)`, or nil: no owner, no member, or no color.
local function skinColor(S, member, ...)
  local facade = skinFacade(S)
  if not (facade and type(facade[member]) == "function") then return nil end
  local r, g, b = facade[member](...)
  if finite(r) and finite(g) and finite(b) then return r, g, b end
  return nil
end

--- A kind's swatch: its stored color, else its default (what the color row reads and resets to).
local function ownColor(S, kind)
  local t = store(S)
  local r, g, b = rgb(t and type(t.colors) == "table" and t.colors[kind])
  if r then return r, g, b end
  local c = lib.DEFAULTS.colors[kind]
  return c[1], c[2], c[3]
end

local function near(r, g, b, c)
  return c ~= nil and math.abs(r - c[1]) < 0.002 and math.abs(g - c[2]) < 0.002 and math.abs(b - c[3]) < 0.002
end

--- The color a kind draws in: numbers the skin's HUD text color while `numberColorFromSkin` is on,
--- a meaning kind its `sem.*` token while its swatch holds a default, else the swatch.
local function colorOf(S, kind)
  if not KIND[kind] then kind = "info" end
  local r, g, b = ownColor(S, kind)
  local sr, sg, sb
  if kind == "number" then
    if get(S, "numberColorFromSkin") then sr, sg, sb = skinColor(S, "HudTextColor") end
  elseif near(r, g, b, lib.DEFAULTS.colors[kind]) or near(r, g, b, COLORS_BEFORE[kind]) then
    sr, sg, sb = skinColor(S, "Color", lib.MEANING[kind])
  end
  if sr then return sr, sg, sb end
  return r, g, b
end

-- ── the font ─────────────────────────────────────────────────────────────────────────────────

local function gameFont()
  if type(STANDARD_TEXT_FONT) == "string" then return STANDARD_TEXT_FONT end
  return "Fonts\\FRIZQT__.TTF"
end

--- The Skin font, or the "@skin" a host's ResetToSkin stores for it.
local function isSkinFace(name) return name == lib.FONT_SKIN or name == lib.FROM_SKIN end

--- The skin's HUD face (`BarStyle().font`, nil while the owner ignores fonts), or, from a facade with
--- no BarStyle, its body face.
local function skinFont(S)
  local facade = skinFacade(S)
  if not facade then return nil end
  if type(facade.BarStyle) == "function" then
    local style = facade.BarStyle()
    return type(style) == "table" and style.font or nil
  end
  return type(facade.GetFont) == "function" and facade.GetFont() or nil
end

--- A face by name: LibSharedMedia's, else LibKa0s-Media-1.0's bundled file of that name.
local function namedFont(S, name)
  local LSM = resolve("LibSharedMedia-3.0")
  local path = LSM and type(LSM.Fetch) == "function" and LSM:Fetch("font", name, true)
  if type(path) == "string" then return path end
  local Media = resolve("LibKa0s-Media-1.0")
  if Media and type(Media.Font) == "function" then return Media.Font(S.d.addon, name, S.d.vendorPath) end
  return nil
end

local function fontPath(S)
  local name = get(S, "font")
  if name == lib.FONT_GAME then return gameFont() end
  if isSkinFace(name) then return skinFont(S) or namedFont(S, lib.FONT_DEFAULT) or gameFont() end
  return namedFont(S, name) or namedFont(S, lib.FONT_DEFAULT) or gameFont()
end

--- The flags the text draws with: "@skin" through the facade's FontFlags (the skin's HUD outline),
--- or "OUTLINE" with no owner; "NONE" is none.
local function fontFlags(S)
  local o = get(S, "outline")
  if o == "NONE" then return "" end
  if o ~= lib.FROM_SKIN then return o end
  local facade = skinFacade(S)
  if facade and type(facade.FontFlags) == "function" then return facade.FontFlags(o) end
  return "OUTLINE"
end

--- SetFont answers false for a face the client cannot load; the game's face stands in.
local function setFont(fs, path, size, flags)
  if fs:SetFont(path, size, flags) == false then fs:SetFont(gameFont(), size, flags) end
end

-- ── the glow (minor 3) ───────────────────────────────────────────────────────────────────────
--
-- AuraMaster's text glow, on the halo this file has always drawn: one FontString behind the text,
-- in the text's face with a thick outline, `glowThickness` px bigger on every side, moved by
-- (`glowX`, `glowY`), at alpha `glowIntensity` while `glow` is on. Its color, first that answers:
-- the player's class color (`useClassColorGlow`, LibKa0s-Core-1.0's ClassColor, RAID_CLASS_COLORS),
-- the skin's glow color (`glowColorFromSkin`, the facade's GlowColor, `glow.color`), the swatch
-- (`glowCustom`, `glowColor`), else the word's kind color. A class or skin that answers nothing
-- falls through to the next. No OnUpdate: it is set when a call-out is painted.

local function skinGlow(S)
  local facade = skinFacade(S)
  if not (facade and type(facade.GlowColor) == "function") then return nil end
  local r, g, b = facade.GlowColor()
  if finite(r) and finite(g) and finite(b) then return r, g, b end
  return nil
end

local function classGlow()
  if type(core.ClassColor) ~= "function" then return nil end
  local r, g, b = core.ClassColor("player")
  if finite(r) and finite(g) and finite(b) then return r, g, b end
  return nil
end

local function glowColorOf(S, kind)
  local r, g, b
  if get(S, "useClassColorGlow") then r, g, b = classGlow() end
  if not r and get(S, "glowColorFromSkin") then r, g, b = skinGlow(S) end
  if r then return r, g, b end
  if get(S, "glowCustom") then return rgb(get(S, "glowColor")) end
  return colorOf(S, kind)
end

-- ── the animations ───────────────────────────────────────────────────────────────────────────
--
-- Each is a list of steps on the content frame (or, for "glow", on the halo behind the text). Built once
-- per instance, the first time it plays.
local ANIM_STEPS = {
  slam = {
    { type = "Scale", from = 2.2, to = 1, dur = 0.18, order = 1, smooth = "OUT" },
    { type = "Alpha", from = 0, to = 1, dur = 0.12, order = 1 },
  },
  pulse = {
    { type = "Scale", from = 1, to = 1.18, dur = 0.12, order = 1, smooth = "OUT" },
    { type = "Scale", from = 1.18, to = 1, dur = 0.18, order = 2, smooth = "IN" },
  },
  glow = {
    { type = "Alpha", from = 1, to = 0, dur = 0.6, order = 1, smooth = "OUT", halo = true },
  },
  blink = {
    { type = "Alpha", from = 1, to = 0.15, dur = 0.12, order = 1 },
    { type = "Alpha", from = 0.15, to = 1, dur = 0.12, order = 2 },
    { type = "Alpha", from = 1, to = 0.15, dur = 0.12, order = 3 },
    { type = "Alpha", from = 0.15, to = 1, dur = 0.12, order = 4 },
  },
  shake = {
    { type = "Translation", x = 14, dur = 0.04, order = 1 },
    { type = "Translation", x = -28, dur = 0.08, order = 2 },
    { type = "Translation", x = 28, dur = 0.08, order = 3 },
    { type = "Translation", x = -14, dur = 0.04, order = 4 },
  },
}

local STEP_SETUP = {
  Scale = function(a, s)
    a:SetScaleFrom(s.from, s.from)
    a:SetScaleTo(s.to, s.to)
    a:SetOrigin("CENTER", 0, 0)
  end,
  Alpha = function(a, s)
    a:SetFromAlpha(s.from)
    a:SetToAlpha(s.to)
  end,
  Translation = function(a, s) a:SetOffset(s.x or 0, s.y or 0) end,
}

local function buildGroup(target, steps)
  local ag = target:CreateAnimationGroup()
  for _, s in ipairs(steps) do
    local a = ag:CreateAnimation(s.type)
    a:SetDuration(s.dur)
    a:SetOrder(s.order or 1)
    if s.smooth then a:SetSmoothing(s.smooth) end
    STEP_SETUP[s.type](a, s)
  end
  return ag
end

local function animGroup(S, name)
  local ag = S.anims[name]
  if ag then return ag end
  local steps = ANIM_STEPS[name]
  if not steps then return nil end
  ag = buildGroup(steps[1].halo and S.halo or S.content, steps)
  if steps[1].halo then ag:SetToFinalAlpha(true) end
  S.anims[name] = ag
  return ag
end

local function stopAnims(S)
  for _, ag in pairs(S.anims) do ag:Stop() end
  if S.fade then S.fade:Stop() end
end

-- ── the frame ────────────────────────────────────────────────────────────────────────────────

local function paint(S, kind)
  local r, g, b = colorOf(S, kind)
  S.text:SetTextColor(r, g, b, 1)
  S.tagLine:SetTextColor(r, g, b, 1)   -- minor 8: the tag in the word's color
  S.halo:SetTextColor(glowColorOf(S, kind))
  S.halo:SetAlpha(get(S, "glow") and get(S, "glowIntensity") or 0)
end

--- The text's face, size, flags and shadow, and its halo's. With an owner (SD-LK-97.12) through the
--- facade's HudFont, the only shadow a 12.0.7 client draws: the Skin font's size scaled by
--- HudFontSize, the shadow the skin's while `fontShadowFromSkin` is on (else the stored one), the
--- halo thick and shadowless. Owner-less, set on the strings directly, as to minor 5.
local function applyFace(S, path, size, flags)
  local thick = 2 * math.floor(get(S, "glowThickness") + 0.5)
  local facade = skinFacade(S)
  if facade and type(facade.HudFont) == "function" then
    if type(facade.HudFontSize) == "function" then size = facade.HudFontSize(size, isSkinFace(get(S, "font"))) end
    local shadow = get(S, "shadow") and { get(S, "shadowX"), get(S, "shadowY"), 0, 0, 0, 1 } or false
    facade.HudFont(S.text, { face = path, size = size, flags = flags, shadow = shadow,
      shadowFromSkin = get(S, "fontShadowFromSkin") })
    facade.HudFont(S.tagLine, { face = path, size = math.max(1, math.floor(size * get(S, "tagScale") + 0.5)),
      flags = flags, shadow = shadow, shadowFromSkin = get(S, "fontShadowFromSkin") })   -- minor 8
    facade.HudFont(S.halo, { face = path, size = size + thick, flags = "THICKOUTLINE", shadow = false,
      shadowFromSkin = false })
    return
  end
  setFont(S.text, path, size, flags)
  setFont(S.halo, path, size + thick, "THICKOUTLINE")
  setFont(S.tagLine, path, math.max(1, math.floor(size * get(S, "tagScale") + 0.5)), flags)   -- minor 8, 9
  local on = get(S, "shadow")
  for _, fs in ipairs({ S.text, S.tagLine }) do
    fs:SetShadowOffset(on and get(S, "shadowX") or 0, on and get(S, "shadowY") or 0)
    fs:SetShadowColor(0, 0, 0, on and 1 or 0)
  end
end

local function applyLook(S)
  local size = get(S, "size")
  applyFace(S, fontPath(S), size, fontFlags(S))
  S.halo:ClearAllPoints()
  S.halo:SetPoint("CENTER", S.content, "CENTER", get(S, "glowX"), get(S, "glowY"))
  S.frame:SetSize(lib.WIDTH, math.floor(size * HEIGHT_FACTOR + 0.5))
  paint(S, S.current and S.current.kind or "info")
  -- Minor 9: a shown call-out takes its opacity at once; a running end fade keeps its own.
  if not (S.fade and S.fade:IsPlaying()) then S.frame:SetAlpha(get(S, "alpha")) end
end

local function applyPosition(S)
  local pt = get(S, "point")
  S.frame:ClearAllPoints()
  S.frame:SetPoint(pt[1], UIParent, pt[2] or pt[1], pt[3] or 0, pt[4] or 0)
end

--- The drag's point, written like any other write: through the host's seam on its route (a raise
--- there reaches the error handler, not the drag's script), into `d.db` otherwise.
local function savePosition(S)
  local point, _, relativePoint, x, y = S.frame:GetPoint(1)
  if type(point) ~= "string" then return end
  local pt = { point, type(relativePoint) == "string" and relativePoint or point,
    finite(x) and x or 0, finite(y) and y or 0 }
  if not validPoint(pt) then return end
  call(S, lib.__write, S, "point", pt)   -- CalloutRoute.lua's write (minor 6)
end

local function onDragStart(S)
  if S.locked then return end
  S.frame:StartMoving()
  S.moving = true
end

local function onDragStop(S)
  S.moving = nil
  S.frame:StopMovingOrSizing()
  savePosition(S)
end

--- A lock (or a Suspend) during a drag: the mouse-up never reaches a frame that no longer takes the
--- mouse, so the move ends here and the point is saved (Toast.lua's endDrag, the same shape).
local function endDrag(S)
  if not S.moving then return end
  S.moving = nil
  S.frame:StopMovingOrSizing()
  savePosition(S)
end

--- Minor 5: the descriptor's strip callback `key` under pcall (`call`), or nil when it is not a function.
local function hostMark(S, key)
  local fn = S.d[key]
  if type(fn) ~= "function" then return nil end
  return function() call(S, fn) end
end

--- The drag strip over the frame while it is unlocked, when LibKa0s-Widgets-1.0 is present. It is a
--- child of the frame, which never animates (the animations play on S.content), and it ignores the
--- frame's alpha and sits HANDLE_LEVEL over it (frame-layering-§2). From minor 5 the descriptor's
--- `onClose` builds the strip's close mark and `onSettings` is what its settings mark opens; a
--- descriptor without them builds minor 4's strip.
local function buildHandle(S)
  local Widgets = resolve("LibKa0s-Widgets-1.0")
  if not (Widgets and type(Widgets.DragHandle) == "function") then return end
  local handle = Widgets.DragHandle(S.frame, {
    label = type(S.d.label) == "string" and S.d.label or "Call-out",
    moveFrame = S.frame, owner = S.d.skin, ignoreParentAlpha = true, level = HANDLE_LEVEL,
    canDrag = function() return not S.locked end,
    onDragStart = function() S.moving = true end,
    onDragStop = function() S.moving = nil; savePosition(S) end,
    onClose = hostMark(S, "onClose"), onSettings = hostMark(S, "onSettings"),   -- minor 5
  })
  if not handle then return end
  handle:SetPoint("BOTTOM", S.frame, "TOP", 0, HANDLE_GAP)
  if type(handle.ApplyWidth) == "function" then handle:ApplyWidth() end
  handle:Hide()
  S.handle = handle
end

local function finishFade(S)
  S.frame:Hide()
  S.frame:SetAlpha(get(S, "alpha"))   -- minor 9: the stored opacity, where minor 8 set 1
  S.current = nil
  S.tagLine:SetText("")   -- minor 8: the tag goes with the word
  S.tagLine:Hide()
end

--- The end fade, built once. Minor 9: its from and its length are set as it starts (startFade), from
--- the stored `alpha` and `fade`; these are only the values it is built with.
local function buildFade(S)
  local ag = S.frame:CreateAnimationGroup()
  local a = ag:CreateAnimation("Alpha")
  a:SetDuration(lib.DEFAULTS.fade)
  a:SetOrder(1)
  STEP_SETUP.Alpha(a, { from = lib.DEFAULTS.alpha, to = 0 })
  ag:SetScript("OnFinished", function() finishFade(S) end)
  S.fade, S.fadeAlpha = ag, a
end

local tick   -- forward: the clock's OnUpdate calls it; defined with the countdown below

local function build(S)
  if S.frame then return S.frame end
  local f = CreateFrame("Frame", S.d.name, UIParent)
  S.frame = f
  f:Hide()
  f:SetFrameStrata(lib.STRATA)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(false)            -- never takes the mouse while locked
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function() onDragStart(S) end)
  f:SetScript("OnDragStop", function() onDragStop(S) end)
  -- The text and its halo sit on an inner frame the animations play on, so the frame (the drag
  -- target, the fade, and the drag strip's parent) never scales, shakes or blinks.
  local content = CreateFrame("Frame", nil, f)
  content:SetAllPoints(f)
  S.content = content
  S.halo = content:CreateFontString(nil, "BACKGROUND")   -- placed by applyLook, at the glow's offset
  S.text = content:CreateFontString(nil, "OVERLAY")
  S.text:SetPoint("CENTER", content, "CENTER", 0, 0)
  -- Minor 8: the tag line, under the word on the same content frame (so it animates and fades with
  -- it), hidden until an entry carries a tag. ARTWORK: the word is OVERLAY, its halo BACKGROUND.
  S.tagLine = content:CreateFontString(nil, "ARTWORK")
  S.tagLine:SetPoint("TOP", S.text, "BOTTOM", 0, 0)
  S.tagLine:Hide()
  S.clock = CreateFrame("Frame")   -- no parent: a hidden UI does not stop the countdown
  buildFade(S)
  buildHandle(S)
  applyLook(S)
  applyPosition(S)
  local facade = skinFacade(S)   -- a skin switch repaints the look (HudFont is not replayed)
  if facade and type(facade.OnLooksChanged) == "function" then facade.OnLooksChanged(function() applyLook(S) end) end
  return f
end

-- ── the clock ────────────────────────────────────────────────────────────────────────────────

local function wake(S)
  if S.awake then return end
  S.awake = true
  S.clock:SetScript("OnUpdate", function() tick(S) end)
end

local function sleep(S)
  if not S.awake then return end
  S.awake = false
  S.clock:SetScript("OnUpdate", nil)
end

local function startFade(S)
  S.hideAt = nil
  if not S.locked then return end   -- unlocked, the sample stays up to be placed
  for _, ag in pairs(S.anims) do ag:Stop() end
  -- Minor 9: from the stored opacity to 0 over the stored length; 0 seconds is no fade at all.
  local dur = get(S, "fade")
  if dur <= 0 then
    S.fade:Stop()
    finishFade(S)
    return
  end
  local a = S.fadeAlpha
  if a then
    a:SetFromAlpha(get(S, "alpha"))
    a:SetDuration(dur)
  end
  S.fade:Play()
end

local function hideNow(S)
  S.hideAt = nil
  if not S.frame then return end
  stopAnims(S)
  finishFade(S)
end

-- ── the entries ──────────────────────────────────────────────────────────────────────────────

local function numberEntry(n)
  local s = tostring(n)
  return { key = s, text = s, kind = "number", say = s, line = s, number = n }
end

local function stockEntry(S, key)
  local stock = lib.STOCK[key]
  if not stock then return nil end
  local own = get(S, "texts")[key]
  return { key = key, text = nonEmpty(own) and own or stock.text, kind = stock.kind,
    say = stock.say, line = key:lower(), stock = true }
end

local function customEntry(spec)
  if spec.text == nil then return nil end
  return { text = tostring(spec.text), kind = KIND[spec.kind] and spec.kind or "info",
    sound = (nonEmpty(spec.sound) or finite(spec.sound)) and spec.sound or nil,
    voice = spec.voice, hold = spec.hold, anim = spec.anim, key = spec.key,
    tag = nonEmpty(spec.tag) and spec.tag or nil }   -- minor 8
end

--- A stock key, a number from 1 to 20 (or its string), or a custom spec, as an entry; nil for none.
local function entryFor(S, what)
  local n = tonumber(what)
  if n and n == math.floor(n) and n >= 1 and n <= lib.MAX_FROM then return numberEntry(n) end
  if type(what) == "string" then return stockEntry(S, what) end
  if type(what) == "table" then return customEntry(what) end
  return nil
end

local function merge(entry, opts)
  if type(opts) ~= "table" then return entry end
  if opts.hold ~= nil then entry.hold = opts.hold end
  if opts.anim ~= nil then entry.anim = opts.anim end
  if opts.voice == false then entry.voice = false end
  if nonEmpty(opts.tag) then entry.tag = opts.tag end   -- minor 8
  return entry
end

--- Draw `entry` now, play its animation and its sound.
local function present(S, entry)
  build(S)
  S.current = entry
  S.text:SetText(entry.text)
  S.halo:SetText(entry.text)
  S.tagLine:SetText(entry.tag or "")   -- minor 8: cleared by every present without one
  S.tagLine:SetShown(entry.tag ~= nil)
  paint(S, entry.kind)
  stopAnims(S)
  S.frame:SetAlpha(get(S, "alpha"))   -- minor 9: the stored opacity, where minor 8 set 1
  S.frame:Show()
  local anim = inList(lib.ANIMS, entry.anim) and entry.anim or get(S, "anim")
  local ag = animGroup(S, anim)
  if ag then ag:Play() end
  if lib.__sound then lib.__sound(S, entry) end   -- CalloutSound.lua (minor 6)
end

local function holdFor(S, entry)
  if VALID.hold(entry.hold) then return entry.hold end
  return get(S, "hold")
end

--- Show `entry` and fade it after its hold.
local function showHeld(S, entry)
  present(S, entry)
  S.hideAt = GetTime() + holdFor(S, entry)
  wake(S)
end

-- ── the countdown ────────────────────────────────────────────────────────────────────────────

local function finishCountdown(S, cd)
  local finish = cd.finish
  if finish == nil then finish = "GO" end
  local entry = finish ~= false and entryFor(S, finish)
  if entry and entry.tag == nil then entry.tag = cd.tag end   -- minor 8: the countdown's tag
  if entry then showHeld(S, entry) else startFade(S) end
  call(S, cd.onDone)
end

local function stepCountdown(S, now)
  local cd = S.cd
  local n = math.ceil(cd.endsAt - now)
  if n == cd.last or n > cd.from then return end
  cd.last = n
  if n >= 1 then
    S.hideAt = nil   -- the number replaces a held Show (or the last finish); its hold goes with it
    local entry = numberEntry(n)
    entry.tag = cd.tag   -- minor 8
    present(S, entry)
    call(S, cd.onTick, n)
    return
  end
  S.cd = nil
  finishCountdown(S, cd)
end

tick = function(S)
  local now = GetTime()
  if S.cd then stepCountdown(S, now) end
  if S.hideAt and now >= S.hideAt then startFade(S) end
  if not (S.cd or S.hideAt) then sleep(S) end
end

-- ── the instance ─────────────────────────────────────────────────────────────────────────────

local STATE = setmetatable({}, { __mode = "k" })

local function state(self)
  local S = STATE[self]
  if not S then error(MAJOR .. ": call this on an instance from Callout:New", 3) end
  return S
end

local METHODS = {}

--- Count down to `spec.endsAt` (a GetTime() value): the number shown is ceil(endsAt - now), from
--- `spec.from` (at most 20; the default is 20) down to 1, then `spec.finish` (a stock key, a
--- custom spec, or false for none; "GO" when nil). `spec.onTick(n)` is called as each number
--- shows, `spec.onDone()` once at zero. A countdown already running is replaced. Answers false
--- (and does nothing) while suspended or for an endsAt that is not a number. From minor 8
--- `spec.tag` (a non-empty string) is drawn under every number and the finish (a custom finish's
--- own tag wins).
function METHODS:Countdown(spec)
  local S = state(self)
  if S.suspended or type(spec) ~= "table" or not finite(spec.endsAt) then return false end
  local from = tonumber(spec.from) or lib.MAX_FROM
  from = math.max(1, math.min(lib.MAX_FROM, math.floor(from)))
  build(S)
  -- A held call-out keeps its hold: through a lead-in (endsAt more than `from` away) it fades on its
  -- own schedule, and the first number replaces it (stepCountdown clears the hold).
  S.cd = { endsAt = spec.endsAt, from = from, finish = spec.finish,
    onTick = spec.onTick, onDone = spec.onDone, tag = nonEmpty(spec.tag) and spec.tag or nil }
  wake(S)
  tick(S)
  return true
end

--- Stop the countdown without its finish or its onDone, and take the call-out down.
function METHODS:Cancel()
  local S = state(self)
  local had = S.cd ~= nil
  S.cd = nil
  hideNow(S)
  sleep(S)
  return had
end

--- Whether a countdown runs, and the number it shows (nil before its first).
function METHODS:Running()
  local cd = state(self).cd
  if not cd then return false, nil end
  return true, cd.last
end

--- Show a stock key, a number 1-20, or a custom `{ text, kind, sound, voice = false, hold, anim, tag }`.
--- `opts` may carry `hold`, `anim`, `voice = false` and from minor 8 `tag`, the smaller line drawn
--- under the word (a stock key keeps its voice line). It shows over a running countdown, whose
--- next number replaces it. Answers false for nothing to show, or while suspended.
function METHODS:Show(what, opts)
  local S = state(self)
  if S.suspended then return false end
  local entry = entryFor(S, what)
  if not entry then
    debugOut(S, "nothing to show for " .. tostring(what))
    return false
  end
  showHeld(S, merge(entry, opts))
  return true
end

--- Take the call-out down now (a running countdown goes on, and shows its next number).
function METHODS:Hide()
  local S = state(self)
  hideNow(S)
  if not S.cd then sleep(S) end
end

--- The stand-down: the countdown stops with no onDone, the call-out goes, the frame locks, and
--- Show and Countdown answer false until Resume.
function METHODS:Suspend()
  local S = state(self)
  S.suspended, S.cd = true, nil
  self:SetLocked(true)
  hideNow(S)
  sleep(S)
end

function METHODS:Resume() state(self).suspended = false end

function METHODS:Suspended() return state(self).suspended == true end

function METHODS:Apply()
  local S = state(self)
  if not S.frame then return end
  applyLook(S)
  applyPosition(S)
end

--- Unlocked, the frame takes the mouse, shows a sample and its drag strip, and a drag saves the
--- point; locked (the default), it is mouse-transparent and the sample goes.
function METHODS:SetLocked(locked)
  local S = state(self)
  locked = locked ~= false
  if locked == S.locked then return end
  S.locked = locked
  if not S.frame then
    if locked then return end
    build(S)
  end
  if locked then endDrag(S) end
  S.frame:EnableMouse(not locked)
  if S.handle then S.handle:SetShown(not locked) end
  if not locked then
    present(S, merge(entryFor(S, "READY"), { voice = false }))
    S.hideAt = nil
  elseif not S.cd then
    hideNow(S)
  end
end

function METHODS:Locked() return state(self).locked end

--- The `voice` choices, in order: the packs the host ships (`d.packs`), then text to speech and
--- off. A fresh list.
function METHODS:Voices()
  local S = state(self)
  local out = {}
  for _, p in ipairs(lib.PACKS) do
    if offered(S)[p.key] then out[#out + 1] = { key = p.key, name = p.name } end
  end
  out[#out + 1] = { key = lib.TTS, name = "Game text to speech" }
  out[#out + 1] = { key = lib.OFF, name = "Off" }
  return out
end

--- The frame, built on first use.
function METHODS:Frame() return build(state(self)) end

--- The look as the frame draws it: `{ font, size, flags, shadow, shadowX, shadowY, glow }`, the
--- font resolved to a file path, and from minor 3 `glow` a boolean with `glowIntensity`,
--- `glowThickness`, `glowX` and `glowY`. A fresh table, for a host's (or CalloutSettings.lua's) preview.
function METHODS:Look()
  local S = state(self)
  return { font = fontPath(S), size = get(S, "size"), flags = fontFlags(S), shadow = get(S, "shadow"),
    shadowX = get(S, "shadowX"), shadowY = get(S, "shadowY"), glow = get(S, "glow"),
    glowIntensity = get(S, "glowIntensity"), glowThickness = get(S, "glowThickness"),
    glowX = get(S, "glowX"), glowY = get(S, "glowY"),
    alpha = get(S, "alpha"), tagScale = get(S, "tagScale"), fade = get(S, "fade") }   -- minor 9
end

--- The glow's color as a call-out of `kind` ("info" when not a kind) is drawn with it (minor 3).
function METHODS:GetGlowColor(kind)
  return glowColorOf(state(self), KIND[kind] and kind or "info")
end

--- The instance's state, for a host's diagnostics report and its suites.
function METHODS:Stats()
  local S = state(self)
  local cur, cd = S.current, S.cd
  local logged = 0
  for _ in pairs(S.logged) do logged = logged + 1 end
  return {
    built = S.frame ~= nil, shown = S.frame ~= nil and S.frame:IsShown() == true,
    running = cd ~= nil, number = cd and cd.last, endsAt = cd and cd.endsAt,
    key = cur and cur.key, text = cur and cur.text, kind = cur and cur.kind, tag = cur and cur.tag,
    awake = S.awake == true, suspended = S.suspended == true, locked = S.locked, logged = logged,
  }
end

--- Rewrite a minor-2 `glow` choice stored in `t` (the host's call-out table) as the minor-3 keys
--- (`GLOW_LEGACY`), for a host's own migration: `glow` becomes the boolean, and the intensity and
--- thickness the choice implied are stored where no valid one is. Answers whether it changed `t`.
--- The instance reads an unmigrated table the same way, so a host that never calls it looks the same.
function lib:MigrateGlow(t)   -- luacheck: ignore 212/self
  local legacy = type(t) == "table" and lib.GLOW_LEGACY[t.glow]
  if not legacy then return false end
  for key, v in pairs(legacy) do
    if key == "glow" or not VALID[key](t[key]) then t[key] = v end
  end
  return true
end

--- The keys of `t` (the host's call-out table) a one-time step moves onto the skin (SD-LK-97.10, the
--- owner's U-1): each of `FOLLOW_FROM`'s settings `t` still holds at its v1.107.0 default, as
--- `prefix .. key` (`prefix` gets its one dot; none for none), in the order `font`, `outline`,
--- `glowColorFromSkin`. A picked value is never listed. The list names what `MoveToSkin` moves; it is
--- not for `Skin.ResetToSkin`, which would store "@skin" for the face, a value the font picker does
--- not offer (the draw and the font row read it as the Skin font, but a host's own `get` answers it).
function lib:FollowKeys(t, prefix)   -- luacheck: ignore 212/self
  local out = {}
  if type(t) ~= "table" then return out end
  prefix = nonEmpty(prefix) and (prefix:sub(-1) == "." and prefix or prefix .. ".") or ""
  for _, key in ipairs(FOLLOW_ORDER) do
    if t[key] == lib.FOLLOW_FROM[key] then out[#out + 1] = prefix .. key end
  end
  return out
end

--- The one-time move itself (SD-LK-97.10, the owner's U-1): every `FollowKeys(t)` key takes the skin's
--- value in `t`, the face `FONT_SKIN`, the outline `FROM_SKIN` ("@skin") and `glowColorFromSkin` true.
--- Answers how many it moved (0 for a `t` that is not a table). A host calls it once per profile from
--- a step under its own per-profile record: a player who later picks an old default again is not
--- moved twice. With the library absent (a host's degraded mode) there is nothing to call.
function lib:MoveToSkin(t)
  local keys = self:FollowKeys(t)
  for _, key in ipairs(keys) do t[key] = FOLLOW_TO[key] end
  return #keys
end

--- A new call-out. `d.db` is required; every other field is optional (see the API document).
function lib:New(d)   -- luacheck: ignore 212/self
  if type(d) ~= "table" or (type(d.db) ~= "table" and type(d.db) ~= "function") then
    error(MAJOR .. ": New(d): d.db (the host's settings table, or a getter) is required", 2)
  end
  -- A seam with no prefix would leave every write going around it, silently: refuse it here.
  if d.set ~= nil and (type(d.set) ~= "function" or not nonEmpty(d.path)) then
    error(MAJOR .. ": New(d): d.set (the host's write seam) needs d.path, the prefix its rows sit under", 2)
  end
  local inst = {}
  for name, fn in pairs(METHODS) do inst[name] = fn end
  STATE[inst] = { d = d, anims = {}, logged = {}, locked = true, suspended = false, awake = false }
  return inst
end

-- The method table every New copies, for this major's paired files (CalloutSettings.lua adds the
-- settings section to it) and nobody else. Private: a host calls methods on an instance.
lib.__methods = METHODS

-- The locals CalloutRoute.lua and CalloutSound.lua read (minor 6), each once as it loads, private for
-- the same reason: the write route, the setting verbs and the sound moved there unchanged.
lib.__calloutKit = {
  nonEmpty = nonEmpty, finite = finite, rgb = rgb, validColor = validColor, copy = copy, logOnce = logOnce,
  store = store, get = get, offered = offered, voiceOf = voiceOf, ownColor = ownColor, colorOf = colorOf,
  isSkinFace = isSkinFace, applyPosition = applyPosition, state = state, VALID = VALID, KIND = KIND,
  PACK = PACK,
}
