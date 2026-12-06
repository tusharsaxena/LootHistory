# Feedback round 8 (2026-12-06, issue #52): element templates, the editable slot string, and new elements

This is the owner's feedback of 2026-12-06 (#52), which reached the toast layout elements after #51's review, and the owner's answers the same day. It builds on #51 (F77–F83), which is not merged yet: this branch starts from `feat/2026-12-06-feedback-51`.
This file records the decisions. Where it disagrees with an earlier round's spec, this file wins.

## Intent

The player should be able to word every toast element as they like, add icons and their own text, and pick how money and numbers read, without learning a language first. A player who never edits sees today's toasts, with the relabels below. A power user can type the whole slot as one string.

## The debate (owner asked: elements, or just a string with tags?)

An adversarial debate (three advocates, rebuttals, three judges by lens: player, engineering, product) scored three models 0–10:

| Model | Player | Engineering | Product |
|---|---|---|---|
| **A. Elements stay; each gets an editable template** | **7.5** | **8** | **7.5** |
| B. No elements; one tag string per slot | 4 | 3.5 | 3.5 |
| C. A stored string, edited as element chips | 6 | 5.5 | 6 |

A won. Elements are what everything already keys on: the overflow unit (drop from the end), the per-element color, the client gate, the preset and migration key, the title prefix and the upgrade-diff trigger. B fails silently (a group's label dangles or vanishes with a nil value; words get ellipsized, not dropped) and freezes English labels into storage. C needs two views kept in step and, minimal, is A plus an icon element. The owner then asked for the slot string to be **editable** and chose the **combined model** (F86): element templates per type, plus per-slot wording through the slot string.

## Decisions

| ID | Area | Decision |
|---|---|---|
| F84 | Element template (per type) | Every element has a **template**: text with tags, stored per toast type in the layout, `layout.fmt[id] = { tpl, money, num }`, sparse, nil meaning the shipped default. The tag syntax is `{tag}` (square brackets already appear in item names and links). Each element has one **value token** it must keep: `{value}` for every element, `{diff}` for the two upgrade elements. Global tokens in any template: `{icon:<glyph>}` (a LibKa0s glyph from the vendored catalog) and `{atlas:<name>}` (a Blizzard atlas). Typed `|` is escaped to `||`, so a template can never inject an escape. A template is at most 64 characters. The shipped defaults stay localized strings (`L["Total: %s"]`), so translators never see tag syntax; the editor shows them with `{value}`. **Compile once**: templates compile when the feed's layout cache is built and clear on its rebuild; a paint fills the compiled segments with no parsing. A template that does not compile, lost its value token or names an unknown tag is never saved by the editor (red, with the reason; the last good one stays live) and is dropped by `Normalize` on read (the element draws its default). A nil value hides the whole piece, its words with it, so `Total:` never dangles. |
| F85 | Formats | Per element, by dropdown (players never type modifiers), stored in `fmt[id]`: **Money as** Coins (today's coin icons, the default), `12g 34s 56c`, Gold only (`1,234g`), Short (`1.2k g`), on every money-valued element (money Change, Total, Held by container, Session total, Per hour; item Price, AH price, Vendor price). **Numbers as** Full (`1,204,000`, the default) or Short (`1.2M`), on every count-valued element. |
| F86 | Editable slot string (the combined model) | Each slot shows one editable line, its **slot string**: the slot's pieces joined by its separator. A piece is an element written `{<id>}` with any per-slot words around it, e.g. `Total: {amount}`, or a piece of plain text and icons. On commit (Enter or focus lost; never mid-keystroke) the string is split on the slot's separator into pieces: a piece with one element tag becomes that element, and its words become the element's **per-slot wording** (`slot.tpl[id]`, the tag stored as `{value}`), which wins over the type template in this slot only and is hidden and dropped with the element; a piece with no element tag becomes a **Text element**; a piece with two element tags, an unknown tag, an element the type does not offer, or an element twice is refused (red, with the reason; nothing saved). The drag list and the string stay in step both ways: a drag, an add or a remove rewrites the string; a committed string rewrites the list. The string a slot shows is canonical (per-slot wording with `{value}` written back as `{<id>}`, else `{<id>}`), so a commit with no change changes nothing. Changing the separator dropdown re-joins the pieces. |
| F87 | Text elements | A new element, **Text**, up to four per slot (`text1`..`text4`), on every type: the slot's own words and icons (`slot.tpl.textN`), no value token, its own color swatch, dropped and ellipsized like any element. The Add element list offers "Text" and takes the next free id. |
| F88 | Editor | Selecting an element in the drag list opens its **element editor** under the list: the **Template** box (the type template), **Insert value** (the element's tokens with a line each), **Insert icon…** (the existing icon chooser, Glyphs and a vetted **Atlas** list, each atlas checked to resolve on the client; inserts at the cursor), **Money as** / **Numbers as** where they apply, **Reset** (back to the default), a live preview line with OK or the error, and the line "Applies to every <type> toast slot that holds <element>; type words in the slot string to change this slot only." The slot's editable slot string sits above the separator. The drag list, its tooltip, the drag ghost and the color rows name an element as the Add element list does: `<Type> - <Name>` (e.g. "Item - Upgrade full"). |
| F89 | Upgrade full and Upgrade short | Item's **Upgrade** becomes two elements: **Upgrade full** (`upgradeFull`), today's text with the arrow changed to Blizzard's atlas `bags-greenarrow` (owner's pick; Pawn's arrow is CC BY-NC-ND and cannot ship), default `{atlas:bags-greenarrow} +{diff} over equipped`; and **Upgrade short** (`upgradeShort`), `+13` only, default `+{diff}`, in sem.good. Either one placed triggers the upgrade diff. **v24** renames a stored `upgrade` to `upgradeFull` (color override with it) in every stored layout, and the presets' specs use the new id. |
| F90 | Relabels | Defaults on every type that has them: **Total** reads `Total: 132` (was `132 held`), **Session total** reads `Session: 84` (was `x84 this session`, `Session 456g`, `+320 this session`), **Per hour** reads `Per hr: 78g 30s` / `Per hr: 410,000` (was a bare rate or `410,000 per hour`). |
| F91 | XP elements | Three new XP elements: **XP at level** (`xpCur`, `61,200 XP`), **XP for level** (`xpMax`, the level's total, `98,000 XP`) and **Time to level** (`timeToLevel`, `~1h 12m to level`): the XP still needed over the running farm session's XP per hour; nothing with no session, under the per-hour minimum time, on a level-up or at the level cap (owner: the farm rate). |
| F92 | Skill elements | **Proficiency** (`proficiency`), WoW Forever only (a `C.FEATURE` gate): the rank the trainable cap names, 75 Apprentice, 150 Journeyman, 225 Expert, 300 Artisan, localized; nothing for another cap. **Expansion** (`expansion`), Retail only, a separate element: the skill line's expansion (e.g. "Khaz Algar"), from the profession info the client gives for the skill line; nothing when it cannot be read. |
| F93 | Money's Held by container on Forever | Hidden on WoW Forever (it repeats Total there: there is no warband bank): not listed, not placed, dropped by `Normalize` on Forever (a `C.FEATURE` gate, `warbandBank`). The money default layout on Forever draws without it. |
| F94 | Presets | Each preset keeps its own layouts (#51 F83) with the new ids, and may use the new elements and formats where they suit its tier (Simple lean, Expert richest). Advanced still equals a new profile. |

## Constraints

- Ka0s WoW Addon Standard. A deviation is flagged, never taken silently. Settings writes go through the Schema seam (the layout table is one stored value, as today).
- Green gate on both clients, luacheck 0/0, the seeds' pytest, no function above CCN 15.
- No LibKa0s change. If the icon chooser's Atlas list needs one, stop and flag it.
- Golden tests: every v23 default and every preset renders byte-identical on every sample payload, Retail and Forever, apart from F89's arrow and F90's relabels.

## Left to the builder

- The compiled template's shape and where the cache lives; the parser's functions.
- Each element's value token beyond `{value}`/`{diff}` (only if an element needs a second one).
- The vetted atlas list's members.
- The Retail expansion name's source and fallback.
- The exact error wording.
- The docs ripple: schema.md (fmt, slot.tpl, v24), settings-panel.md, smoke-tests.md (new TOAST rows), test-cases.md, module-map, README and the badge.
