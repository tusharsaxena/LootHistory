# Feedback round 2026-11-29: farm panel, toasts, holdings tooltip

Owner feedback of 2026-11-29 on the shipped #34 / #38 / #39 work. The approved mockup (revision 3) is
[`2026-11-29-feedback-round-mockups.html`](2026-11-29-feedback-round-mockups.html). This file records
the decisions; the mockup shows the look. Where they disagree, this file wins.

## Decisions

| ID | Area | Decision |
|---|---|---|
| F1 | Farm panel | The top of the panel is a HUD: zone, a state badge colored like the stopwatch, a **Gross / Net** switch, two Combat Trail style boxes (**Vendor value**, **Auction value**), each the session total large and its per-hour rate as the smaller line, then four chips (Elapsed, Mobs, Items, XP). Money looted counts in both totals. Net takes costs off both. |
| F2 | Farm panel | The Gross / Net switch is a stored setting (`settings.farm.hudBasis`, `gross` default) shown on the Farm page; the HUD switch writes it through the schema. The HUD, the Sessions list and the summary all follow it. |
| F3 | Farm panel | The old headline rate badge and the "Headline value" setting are retired; the Sessions list and summary rank and show the AH rate. A stored old value is dropped on the first read (no migration of meaning needed). |
| F4 | Farm panel | Session, Activity and Gold per hour are tables with gold section headers, column headers (Value / Total / Per hour; Source / Count; blank / Money / Vendor / AH) and alternating row backgrounds. |
| F5 | Farm panel | Details is a toggle: drawn pressed while the Details window is shown; a second press hides it. Minimized, the panel shows just the HUD. |
| F6 | Farm, both windows | Stopwatch and badge color by state: not started white, running green, paused yellow, idle or AFK auto-paused orange, finished muted. The History title-bar stopwatch follows the same color. |
| F7 | Everywhere money shows | Gold, silver and copper are drawn with the client's coin icons (`GetCoinTextureString` or equivalent markup through Compat; a Forever-safe path), not `g s c` letters: the farm panel, Details, Sessions, summary, toasts and the History window's Farm tab. |
| F8 | Details window | Alternating rows on every tab. Source columns use the History window's source colors (`AnalyticsFormat` `SOURCE_COLOR`); Costs uses its reason colors; item names keep quality color. Every tab fits its columns to the table width (fixed number columns, the name column takes the rest, the header band spans the width); checked at the window's minimum and maximum size. |
| F9 | Sessions list, summary | Reworked to the F1/F4 look: column headers, full zone names (the zone column takes spare width, ellipsis only when narrow), a zone filter, the Gross / Net switch, alternating rows, the best-per-zone star. The summary reuses the HUD (Finished badge), shows date, times and character, then Top items and By source as tables inside the frame. Nothing draws outside the frame. |
| F10 | Toast unlock | The anchor is as wide as the feed's toasts and sits on the side the feed grows away from (grow up: below; grow down and center: above). The Test mode strip sits outside the anchor. Right-click on the anchor opens Settings > Toasts with that feed selected. |
| F11 | Toast drag | A feed can be dropped anywhere, including next to another feed, and stays there (the current snap-back is a bug to root-cause and fix). |
| F12 | Slash | `/lh toasts unlock`, `/lh toasts lock`, `/lh toasts test` act on the toast feeds only. `/lh unlock` keeps unlocking everything movable. |
| F13 | /lh test | Shows one toast of every type (upgrade item with ilvl badge and upgrade line, stack item, junk, money, currency near cap, appearance, reputation gain and loss, XP, skill-up), routed by each feed's kinds; opens the farm panel on a sample session marked Test (closed when test mode ends); shows a stand-alone placeholder tooltip with only the item name and the Loot History block, following the Tooltip settings live. |
| F14 | Toast motion | The countdown timer bar defaults to on (also for profiles that never set it). "Slide up" moves the toast upward on entry whatever the grow direction (today up and down are swapped). |
| F15 | Toast placement | New per-feed "Gap between toasts (px)", 0..24, default 4 (today's spacing). |
| F16 | Toast layout | Every toast type, per feed, has a layout of fixed slots: icon overlay, top left, top right, bottom left, bottom right, and an optional full-width third line (off by default). |
| F17 | Toast layout | A slot holds an ordered list of one or more elements joined by the slot's separator (space, `\|`, `·`, `/`, `–`, comma, or custom text). An element sits in at most one slot per type. Per slot: text size, color mode (each element's own color, or one slot color), font, outline and shadow, and an overflow rule (drop elements from the end, then ellipsis). |
| F18 | Toast layout | Every type offers **Change** (the delta: +250, +9, +1), **Amount** (the raw value now: Honored 4,250, 132 held, skill 87) and **Progress** (toward the next step: 4,250 / 12,000, or a thin progress bar), plus its own elements (item: name, item level, upgrade, AH price, vendor price, source, item type, bind type, count in bags; money: session total, per hour; currency: weekly cap; reputation: standing name; XP: percent to level, rested; skill-up: skill cap; appearance: source item). |
| F19 | Toast feeds | No feed is built in. A new profile gets two ordinary feeds, "Loot" (items, money, currency, appearance) and "Progress" (reputation, XP, skill-ups), whose default layouts reproduce today's toasts exactly. Existing profiles keep their feeds; their layouts start at the defaults, so nothing changes on screen until edited. Presets are later work (LootHistory#42). |
| F20 | Toasts settings | Feeds in a sidebar with an on/off dot and "+ New feed"; "Blizzard alerts" and "Test and unlock" are their own entries. Per-feed tabs: Placement, Layout, Style, Motion, Behavior. Layout: a type strip, a live preview with clickable labeled slots, and an inspector (elements list with drag reorder, per-element color, remove, "+ Add element…", separator, available elements tagged with their slot, the per-slot style rows). "Copy layout to…" copies a type's layout to other types and feeds; "Reset <type> layout". Built in this addon, shaped for promotion (LibKa0s#121); the unlock redesign across addons is LibKa0s#120. |
| F21 | Tooltip | Half a line of space above the "Ctrl-Alt-L: open in Loot History" hint. |
| F22 | Tooltip | Each Containers row gets "Choose icon…", a clear mark (back to the default Blizzard icon) and an icon color swatch, laid out like Quick Comms; clicking the icon still opens the picker. The picker shows the Glyphs tab with its filter, color toggle and search (the addon ships the full glyph set: the `LibKa0s icons:` line declares `all`, as Quick Comms does). The color tints glyphs only. Item Search's version is ItemSearch#7. |
| F23 | Farm windows | Tooltips wherever they help, in every farm window (panel, Details, Sessions, summary): an item row or log line shows the item's tooltip (its link); a currency row the currency tooltip; a reputation or XP log line a short text tooltip; every column header and HUD box, chip and badge a one-line explanation (what Vendor value counts, what Net takes off, what Active excludes); a Sessions row its zone, character, times and both rates. Built on the Compat tooltip helpers, hidden on leave, refused while the addon stands down. Owner request, 2026-11-29. |

## Standards

Conform to the Ka0s WoW Addon Standard. Any change that would deviate is flagged to the owner, never
taken silently. Known pressure points: F22's `all` declaration (Quick Comms precedent), F7's coin
markup (Compat), F2 (schema-driven), F12 (slash conventions), F10/F11 if they need LibKa0s changes
(upstream branch, unreleased re-vendor, tagged at merge, as in the last run).
