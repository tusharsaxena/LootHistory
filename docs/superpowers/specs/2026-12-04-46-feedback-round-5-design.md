# Feedback round 5 (2026-12-04, issue #46): farm window chips and buttons, toast presets, gold in g/s/c

The owner's feedback of 2026-12-04 (#46), with screenshots, and the owner's answers the same day. F64–F66 are the owner's follow-ups the same evening, added after H1–H4 were planned.
This file records the decisions. Where it disagrees with an earlier round's spec, this file wins.

## Intent

The farm session window should read as one grid: its chips and its action row line up with the boxes
and tables above them. A new player should get a working toast setup in one pick, matched to how much
they want to see, without learning the Toasts page first. An experienced player should be able to
switch setups with one command, and should not lose their styling when they do.

## Decisions

| ID | Area | Decision |
|---|---|---|
| F59 | Farm chips | The HUD's four chips (Elapsed, Mobs, Items, XP) are **four equal, fixed-width cells spanning the content width**, the same `PAD` (12) edges as the Vendor value / Auction value boxes: width `(W − 2·PAD − 3·GAP) / 4`, whatever their words. They grow **16 → 22 px** tall (`CHIP_H`), and `FH.HEIGHT` grows with them. Each chip's text stays centered. A value too wide for its cell ellipsizes rather than widening the cell. The summary's HUD (`opts.chips = false`) is unchanged. |
| F60 | Farm action row | The action row's buttons **share the tables' 12 px edges and split the row equally**: with n buttons, each is `(W − 2·12 − (n−1)·BTN_GAP) / n` wide, the first at x = 12 and the last ending 12 px from the right edge. The rule holds for every view (running 4 buttons, paused, none, minimized). |
| F61 | Toast presets | Four **toast presets**, each setting only the feeds' **enabled, kinds, slot, x, y, grow, shown and minQuality**. Style, motion, countdown bar, toast layouts, highlights, hidden sources and the page-wide switches are untouched. See *The presets* below. |
| F62 | Preset picker | A **first-run preset picker modelled on Ka0s Aura Master's** (`AuraMaster/settings/PresetPicker.lua`). It is offered once per profile on a **new or reset profile**, before the skin picker, and **existing profiles never see it unprompted** (a migration marks them seen). It also opens on demand from `/lh toast preset` with no name. See *The picker* below. |
| F63 | Apply surfaces | `/lh toast preset <name>`, alias `/lh preset toast <name>`, applies a preset; with no name it opens the picker. The Toasts page gets a page-wide **Presets** row: a dropdown plus an "Apply preset…" button. Outside the first-run picker, every apply goes through a **confirm** (StaticPopup) that says the feeds' placement and contents will be replaced and their look kept. |
| F64 | Gold everywhere in g/s/c | Every gold amount on every screen reads in **gold, silver and copper**: the farm windows' compact whole-gold form retires. `FarmModel.GoldCoins` and `RateCoins` draw the full `Coins` form (`NS.Compat.CoinMarkup` without `compact`), and the chat's `RateText` becomes `CopperText`'s shape. That covers the farm HUD's per-hour rates, the farm window's Session and Gold per hour tables, the Session summary's Top items and By source, the sessions list's Total and Gross/h (both the Farm tab and the Farm window), the Session details lists, the farm rate on toasts, and the session-finish chat line. Columns widen so a full value is not ellipsized at the window's default and minimum width. History, Insights, the ledger and the tooltips already read in g/s/c (`NS.Util.FormatMoney`). The Timeline chart's axis labels stay whole gold (crowding; builder's call, the owner may revisit). |
| F65 | Session summary buttons | The Session summary window's **Details and Close buttons move out of the footer** into their own row **above it, centered** as a pair. The footer stays. The window's height is the body, the gap, the button row and the footer. |
| F66 | Session details width | The Session details window's **default and minimum width grow** so it reads uncramped and its money columns (Vendor/u, Vendor, AH/u, AH) fit full g/s/c values without ellipsis at the minimum width. A stored narrower width is lifted to the new minimum on open. |

## The presets

Positions are relative to today's defaults. Main's default spot is `BOTTOMRIGHT x = −220, y = 180,
grow up`; Progress's is `TOP x = 0, y = −40, grow down`. Kind keys are `C.TOAST_KIND_KEYS`. "All" means
item, money, currency, reputation, appearance, xp and skill. Appearance is masked on Forever by the
feature gate, as today.

| Preset | Loot (`main`) | Progress (`progress`) | Third feed (`extra`) |
|---|---|---|---|
| **Simple**: one feed, core loot | on; item, money, currency; minQuality 1 (Common); shown 4; main's spot | off | off |
| **Intermediate**: one feed, every event | on; all; minQuality 0; shown 6; main's spot | off | off |
| **Advanced**: two feeds, every event (= a new profile's defaults) | on; item, money, currency, appearance; minQuality 0; shown 5; main's spot | on; reputation, xp, skill; shown 5; progress's spot | off |
| **Expert**: three feeds, Loot / Wallet / Progress | on; item, appearance; minQuality 0; shown 5; main's spot | on; reputation, xp, skill; shown 5; progress's spot | on, as the **Wallet**: money, currency; shown 3; `BOTTOMRIGHT`, grow up, `y = 180`, `x = main.x − main.width − 12` (left of Loot, from the main feed's width at apply time) |

Advanced must equal `defaults/Profile.lua`'s feeds on those fields, and a case pins that. The third
feed keeps its "Third feed" label. Expert's description calls it "a Wallet feed (the third feed)".
Renaming feeds is out of scope.

## The picker

Modelled on Aura Master's. Where this table and that file differ, this table wins.

| Aspect | Decision |
|---|---|
| Window | A single narrow window, 300 wide, height following its content, DIALOG strata, toplevel, clamped and movable, Escape closes it (UISpecialFrames), and it re-raises any shown StaticPopup on show. Opens where the skin picker does: centered across, its center 75 % of the way up UIParent. Built from this addon's skin seams and LibKa0s widgets (`W.Dropdown`, `W.HeaderButtons` gear + close, `W.Footer`), each guarded with a stock fallback. |
| Contents, top to bottom | Title "Choose a toast preset" with gear and close; the owner line "Ka0s Loot History"; a dropdown of the four presets labelled "Name - N feeds"; a one-line description of the picked preset; "The skin picker opens next." while the skin picker is still due; while a preview is up, "On your screen now. Nothing is saved until Apply."; two toggles, "Toasts: locked/unlocked" (the `/lh toast unlock` seam) and "Test mode: on/off" (the toast test-mode seam); Apply (primary) and Not now; footer "Change it later on Toasts > Presets." |
| Preview | Nothing is previewed on open; the dropdown shows the preset that matches the profile's feeds, or none. A pick snapshots the feeds' preset fields once, writes the preset, and turns toast test mode on, so the real feeds show samples where they will sit. Apply keeps it and turns test mode off. Not now, close, Escape and the addon's own hides restore the snapshot and put back the test mode and lock they found. |
| When | Due while the profile's `settings.toasts.presetPickerSeen` is false and the addon stands up. Login shows it at once, and the skin picker waits behind it (`NS.ToastPresetPickerHolding()`). In combat it waits for `PLAYER_REGEN_ENABLED`. Every close the player makes marks it seen and then offers the skin picker (except the gear, which opens Settings). The addon's own hides (stand-down, profile events, logout) do not mark it seen. A new or reset profile gets it again; a copied profile carries its source's flag. |
| Existing profiles | Migration **v20** writes `presetPickerSeen = true` into every stored profile, so an upgrade never shows it. |
| Confirm | The first-run picker's Apply asks nothing (the profile is new). `/lh toast preset <name>`, the Presets row and an on-demand picker's Apply confirm first. |

## Approaches considered

- **Offering it on a new profile.** The options were a picker window after the skin picker, a chat
  line, or a second step inside the shared LibKa0s skin picker. The owner chose "a preset picker like
  AuraMaster". Aura Master's is its own code, not a library surface, so this round needs no LibKa0s
  release.
- **Expert's third feed.** Loot / Wallet / Progress (chosen), Loot / Progress / Highlights (epic
  drops would show twice, because feeds filter but cannot hand an item off), and Loot / Gold / Progress.
- **Scope of an apply.** Feeds only with a confirm (chosen), feeds only without a confirm, or every
  toast setting.

## Constraints

- Ka0s WoW Addon Standard. A deviation is flagged, never taken silently. The picker's DIALOG strata is
  frame-layering-§1's modal tier, the same as the skin picker's, so it is not a deviation.
- Every write goes through the Schema seam (`NS.Schema:SetMany`), one SETTINGS_CHANGED per apply.
- Green gate on both clients, luacheck 0/0, the seeds' pytest, and no function above CCN 15.
- No LibKa0s change.

## Left to the builder

The file split (preset data in `defaults/`, apply logic in `modules/`, the window in `settings/`), how
the snapshot is held, the confirm's exact wording, the migration's cases, the Presets row's exact
placement on the Toasts page, and the docs ripple: schema.md, settings-panel.md, slash-dispatch.md,
smoke-tests.md, test-cases.md, ARCHITECTURE's module map, README features and badge, and farm.md for
F59/F60.
