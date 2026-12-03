# Feedback round 3 (2026-12-02, issue #43): test feed, the Appearance kind, slots, icons, bar opacity, preview

Owner feedback of 2026-12-02 on the loot-toast feed (#43), with screenshots taken on WoW Forever, and the owner's
answers of 2026-12-03 to the upfront questions. This file records the decisions; where it and the earlier rounds'
specs ([`2026-11-29-feedback-round-design.md`](2026-11-29-feedback-round-design.md),
[`2026-11-30-feedback-round-2-design.md`](2026-11-30-feedback-round-2-design.md)) disagree, this file wins.

## Intent

The toast settings should show what the feed will really draw. A test pushes one toast per kind the feed shows. The
Layout preview is the bare toast, with no countdown, no extra hint boxes and no slot the owner does not want. The
title row's right slot sits at the corner. Fixed icons can be chosen and every icon styled. Bar opacity has to work
in every color mode.

## Decisions

| ID | Area | Decision |
|---|---|---|
| F41 | Test feed | **Test feed**, test mode and the unlocked preview each show **one sample per kind** the feed shows: item (the upgrade sample), money, currency, reputation (the gain), appearance, XP, skill-up, in the order the newest-nearest feed reads well. The extra samples (junk, cloth stack, reputation loss) go. A test push **lifts the Shown at once cap** while its own toasts are up, so every enabled kind shows at once; live gains keep the cap. **Owner, 2026-12-03 (after R7):** test mode's and the unlocked preview's samples lift it the same way, by the number of samples shown, for as long as they show. |
| F42 | Appearance kind | Appearance is a kind of its own, separate from Item. **The fold goes**: an appearance never merges into its item's toast (`ToastModel.Absorb` / `MarkLook` and the feed's absorb step are removed), and Item loses the **Appearance collected** element and its sample's `lookGot`. The item's **New appearances** glow (an uncollected look on the item itself) stays. |
| F43 | Appearance on Forever | Owner: the toasts get appearances on WoW Forever too. A new feature key, `toastAppearances` (`retail`, `forever`), gates the Appearances kind, its Layout entry, its sample, the New appearances highlight rows and the gain feed's APPEARANCE observer. History rows, the Record appearances switch and farm's New appearances line stay on `appearances` (Retail only) until probe P13 verifies the transmog events on Forever. On Forever the observer sends to the gain feed only, never writes a row, and drops events until `NS.State.loginSettled`, guarding against a login burst that P13 has not ruled out. |
| F44 | Layout model | The **full-width line slot (`sub`) goes**. A stored layout's `sub` elements move, on normalize, to the end of the first bottom row's left slot that is empty (row 1, 2, then 3), else to the end of Row 3 left. The Appearance default puts **Appearance collected** in Row 1 left. |
| F45 | Title row | The **Top right** slot (`tr`, the Feed's count) draws at the toast's top-right text edge, right-aligned with the bottom rows' right slots; the title ellipsizes before it. Library work: a `LibKa0s-Feed-1.0` layout flag, set by Loot History always. Right text alignment mirrors it. |
| F46 | Icons | **Per kind icon** (owner: only the kinds whose icon is fixed): Money, Reputation, Appearance, XP and Skill-up each get an **Icon** picker (`O.IconChooser`) in their Layout section; nil keeps today's `C.TOAST_KIND_ICON`. Items and currencies always keep their own icon. The choice lives in the kind's layout (`layout.icon`, normalized like the slots), so **Reset layout** resets it. |
| F47 | Icon style | A new **Icon** subsection on the Style tab, shared by every toast icon on the feed: **Show icon** (off: no icon, the text takes its width), **Size** (the existing `iconSize` row, moved), **Zoom** (the crop, 0–30%, default today's 7%), **Opacity** (0–100%), and a **Border** block (the canonical `O.BorderGroup`: style, size, color, class color and the skin's border, plus **Use the quality color**). While the skin's border is on, the skin draws the edge as today. Library work (`FeedRow`'s icon paint). |
| F48 | Countdown | **Bar opacity** applies in every color mode: the swatch, the class color and the skin's color. Root cause: under Use the skin's color the library draws the skin's bar color with the skin's alpha and ignores the host's opacity, which was folded only into the swatch. Library work: `FeedRow` takes `barAlpha` and multiplies it into whichever color it draws; the host stops folding it. |
| F49 | Layout preview | The preview draws **no countdown bar**. The **Add row N** hint box goes; instead the preview always draws all three bottom rows, an empty slot showing its name dimmed (clickable, as today's empty slots are). The live toast still hides an empty row. |

## Approaches considered

- **Library vs host for F45, F47, F48.** The host could fake the corner count with a bottom row's right slot, crop
  icons through a host-side texture, and resolve the skin's bar color itself. Each would duplicate `FeedRow`'s
  paint and drift from it. Loot History is the only `LibKa0s-Feed-1.0` consumer, and the library already owns the
  row's regions, so the work goes in the library (minor bumps on a LibKa0s branch), as F31 and F38 did.
- **Appearance on Forever (F43).** Turning on `appearances` everywhere was rejected: it leans on the unverified P13
  for History rows too. Keeping it Retail-only was rejected by the owner. Toast-only behind its own key is the
  chosen middle.
- **Icon choice (F46).** "Own icon plus an override for every kind" was offered; the owner chose fixed-icon kinds
  only.

## Constraints

- Ka0s WoW Addon Standard. Schema-driven rows for the Style tab's Icon group (options-ui-§16/§17's canonical
  blocks); the Layout tab's picker is host-drawn like the rest of that tab. Any deviation is flagged, never taken
  silently.
- Release order: the LibKa0s branch merges and tags only on the owner's go-ahead. Until then Loot History vendors it
  on the unreleased-branch provenance line (`(unreleased, branch <name>)`), then re-vendors the tag before merging.
- Both clients' suites green, luacheck 0/0, the seeds' pytest (the green gate).

## Left to the builder

The exact Zoom range and step, the sample order, the library's flag and leaf names, the migration's test cases, and
the docs ripple (ARCHITECTURE's feature table and row counts, schema.md, settings-panel.md, smoke-tests.md).
