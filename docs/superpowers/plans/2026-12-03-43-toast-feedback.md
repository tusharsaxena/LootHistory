# Feedback round 3 (#43) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship #43's eight toast fixes (F41–F49): one test toast per kind, Appearance as its own kind (Forever too), no
full-width slot, a corner Top right slot, per-kind fixed icons and a shared icon style, bar opacity in every color
mode, and a cleaner Layout preview.

**Architecture:** Library work in `LibKa0s-Feed-1.0` (FeedRow and FeedModel: the corner count, icon zoom, opacity and
border, the bar's alpha) on a LibKa0s branch, vendored into Loot History on the unreleased-branch provenance line.
Then the host: layout model, gain/appearance wiring, samples, the Style tab's Icon group and the Layout tab.

**Tech Stack:** Lua 5.1 (WoW), Ace3, LibKa0s (vendored), the headless harness `tests/run.lua`, luacheck.

**Spec:** [`../specs/2026-12-03-43-toast-feedback-design.md`](../specs/2026-12-03-43-toast-feedback-design.md)

**The status ledger is the checkpoint.** A resumed run reads the ledger, checks out the branches, verifies the last
commit matches the ledger, and continues at the first task not `done`. Every task ends green (gate below) and with a
commit that updates its ledger row.

## Global Constraints

- Ka0s WoW Addon Standard: any deviation is flagged to the owner, never taken silently.
- Owner: one branch per repo, commit per task, push after each milestone (M1 after H1, M2 after H4, M3 after H6),
  **never merge or tag without the owner's go-ahead**; after the merge, delete every branch, stash and worktree this
  run created.
- Defaults keep today's look wherever the spec does not change it: icon zoom 0.07, icon opacity 1, icon border from
  the skin, Show icon on, bar opacity unchanged.
- Tracked text files are CRLF on this mount: after any Write/sed, restore EOL (memory: eol-repair-after-write) or
  `test_eol` fails.
- Never edit `libs/LibKa0s/` or `tests/_kit/` by hand in Loot History: library changes land in the LibKa0s checkout
  and arrive by re-vendor (whole folder), with the CLAUDE.md provenance line bumped in the same commit.

## Gate (every task)

Loot History:
```
lua tests/run.lua
KA0S_KIT_CLIENT=forever lua tests/run.lua
~/.claude/dev-copilot/bin/ka0s-bounded luacheck .
python3 -m pytest -q tools/seeds
```
All 0 failed, luacheck 0/0. Regenerate `docs/test-cases.md` and the README test-count badge when the count changes.

LibKa0s (L1): its own documented gate (its CLAUDE.md / docs/testing.md), all green.

## Branches

| Branch | Base | Repo |
|---|---|---|
| `feat/2026-12-03-toast-feedback-43` | `master` (508b80f) | LootHistory |
| `feat/2026-12-03-lh-toast-feedback-43` | `master` (v1.124.1) | LibKa0s (unreleased re-vendor; tagged v1.125.0 at the owner's go-ahead) |

## Status ledger

| Task | What | Status | Commit |
|---|---|---|---|
| R0 | Spec and plan | done | `R0-43: Feedback round 3 spec and plan` |
| L1 | Library: corner count, icon zoom/alpha/border, bar alpha (F45, F47, F48 library half) | done | LibKa0s `d0c83c74`, `9a91fe81` (review fixes), `3e84a639` (no tint edge over the own icon edge, H5 review) |
| H1 | Unreleased re-vendor; bar opacity host half (F48); push (M1) | done | `H1-43: Re-vendor LibKa0s (unreleased); bar opacity in every color mode` |
| H2 | Layout model: drop `sub` + migration, Item loses `look`, Appearance default, `layout.icon` (F44, F42 model, F46 model) | done | `H2-43: Layout drops the full-width slot, Item drops Appearance collected, fixed-icon kinds carry an icon` |
| H3 | Appearance kind: no fold, `toastAppearances` key, Forever observer (F42, F43) | done | `H3-43: Appearance is its own toast kind, on Forever too, and never folds into its item`, `H3-43: Address review findings` |
| H4 | One sample per kind, test push lifts the cap (F41); push (M2) | done | `H4-43: Test feed shows one toast of every kind the feed shows, all at once`, `H4-43: Address review findings` |
| H5 | Style tab Icon group and the content wiring; corner count flag on (F45, F47) | done | `H5-43: An Icon group on the Style tab, chosen icons drawn, the top right slot in its corner`, `H5-43: Address review findings` |
| H6 | Layout tab: per-kind icon picker, preview without countdown, every row drawn, no Add row box (F46, F49); push (M3) | done | `H6-43: The Layout tab picks fixed icons and previews the bare toast` |
| R7 | Whole-branch review, fixes, doc sync, push, report; wait for the go-ahead | done (push and report the orchestrator's) | `R7-43: With Show icon off, the Layout preview drops the Icon hit frame`, `R7-43: The New appearances tooltip names only the glows this client draws`, `R7-43: testing.md's suite rows match the #43 suites`, `R7-43: The combat-path sweep and perf docs match the #43 toast paths`, `R7-43: TOAST-24 checks Bar opacity in every color mode (F48)`, `R7-43: Live gains keep the cap beside the test toasts; the minor review notes and doc sync`, `R7-43: The plan ledger marks R0 and R7 done`; LibKa0s `R7-43: FeedRow back under the band, its header rewrapped; a parted corner-count case` (`8e84fb87`) |
| R7b | Owner follow-up: test mode and the unlocked preview lift Shown at once too (`ToastModel.LiftPreview`) | done | `R7b-43: Test mode and the unlocked preview show every kind at once` |
| R8 | After the go-ahead: tag LibKa0s v1.125.0, re-vendor the tag, merge both, delete the run's branches | done | `R8-43: Re-vendor LibKa0s v1.125.0`; LibKa0s v1.125.0 tagged at `29e52327`, merged `c5388ec6` |

## Review Focus

1. A profile saved before this round, with elements in `sub` and `look` on Item: it must load with nothing lost but
   `look` on Item, no error, and the moved elements visible (H2 test `normalize migrates sub`).
2. Forever login or reload: a burst of `TRANSMOG_COLLECTION_SOURCE_ADDED` before login settles must toast nothing
   (H3 test `forever appearance waits for loginSettled`).
3. Show icon off with the icon on the right and right alignment: the text takes the icon's width on the right side
   too (H5 test `no icon, right side`).
4. Test feed pressed twice, or with Shown at once 1: every enabled kind shows once, no duplicates beyond the cap
   lift, and the cap returns once the test toasts leave (H4 test `test push lifts and restores the cap`).
5. A picked icon whose texture no longer resolves (a removed file id): the toast falls back to the kind's default,
   never a blank square (H2/H5 test `layout.icon falls back`).

---

### Task R0: Spec and plan

- [ ] Commit `docs/superpowers/specs/2026-12-03-43-toast-feedback-design.md` and this plan:
  `R0-43: Feedback round 3 spec and plan`.

### Task L1: LibKa0s-Feed-1.0 — corner count, icon style, bar alpha

**Files (LibKa0s checkout `../LibKa0s`):**
- Modify: `LibKa0s/FeedRow.lua` (title line placement ~343-375, `placeIcon` ~393, `paintIcon` ~824, `barColor` ~773;
  bump `ROW_MINOR` 5 → 6)
- Modify: `LibKa0s/FeedModel.lua` (normalize the new layout flag and style leaves; bump `MODEL_MINOR` 6 → 7)
- Modify: `docs/api/` page(s) for Feed (the new leaves), `CHANGELOG.md` Unreleased
- Test: `tests/test_feed_style.lua` (and `tests/test_feed.lua` for the layout flag)

**Interfaces — Produces (Loot History relies on these names):**
- layout `countEdge` (bool, default false): the count anchors at the row's top-right text edge (left edge under right
  alignment), the title ellipsizing before it; false keeps today's count-after-title.
- style `iconZoom` (number 0..0.3, default 0.07): the texcoord crop on every side. Applies when the skin's
  IconBorder does not own the crop; when it does, the library passes the zoom to the skin when the skin takes it,
  else applies it after the skin call.
- style `iconAlpha` (number 0..1, default 1): the icon texture's alpha.
- style `iconBorderFromSkin` (bool, default true: today's `S.IconBorder`), `iconBorderStyle` (an LSM border name or
  `"none"`), `iconBorderSize` (px), `iconBorderColor` ({r,g,b,a}): the icon's edge when not from the skin, drawn the
  way the row's own border (`borderStyle` / `borderSize` / `borderColor`) is.
- spec `iconBorderColor` (per row, optional): overrides the style's icon border color (the host's quality color).
- style `barAlpha` (number 0..1, default 1): multiplied into the drawn bar color in every mode (skin, swatch).

- [ ] **Step 1: Write failing tests** in `tests/test_feed_style.lua`:
  `countEdge anchors the count at the right edge` (left alignment: count's point is TOPRIGHT of the row's text box,
  title's right is left of the count); `countEdge mirrors under right alignment`; `iconZoom crops the texcoord`
  (zoom 0 → SetTexCoord(0,1,0,1); 0.2 → 0.2,0.8,0.2,0.8); `iconAlpha sets the texture alpha`;
  `icon border not from skin draws the style's edge` (no S.IconBorder call, edges colored iconBorderColor);
  `spec iconBorderColor wins over the style's`; `barAlpha applies under barColorFromSkin` (skin color a=1, barAlpha
  0.2 → drawn a 0.2); `barAlpha applies to the swatch`; `defaults draw as before` (no new leaf set → today's crop
  0.07, skin border, count after title).
- [ ] **Step 2: Run** the library suite; the new cases FAIL.
- [ ] **Step 3: Implement** in FeedRow/FeedModel; bump the minors; document the leaves in docs/api and CHANGELOG.
- [ ] **Step 4: Run** the library gate; all green.
- [ ] **Step 5: Commit** on the LibKa0s branch: `LH43: Feed rows take a corner count, icon zoom, opacity and border,
  and bar opacity in every color mode`.

### Task H1: Unreleased re-vendor; bar opacity, host half (F48)

**Files:** `libs/LibKa0s/`, `tests/_kit/` (whole-folder copy from the LibKa0s branch), `CLAUDE.md` provenance line
→ `v1.125.0 (unreleased, branch feat/2026-12-03-lh-toast-feedback-43)`; `modules/ToastModel.lua` `barFillOf`
(~197-219); `tests/test_toast_model.lua`.

- [ ] **Step 1:** Re-vendor (copy both payloads whole, bump the line, same commit); the vendor gate passes.
- [ ] **Step 2: Failing test** in `tests/test_toast_model.lua`: `bar opacity passes as barAlpha, not folded`
  (barAlpha 0.2, swatch a 1 → style.barAlpha == 0.2 and style.barColor.a == 1; class color the same; skin color on →
  barAlpha still 0.2).
- [ ] **Step 3:** `barFillOf` stops multiplying `f.barAlpha` into the color and sets `t.barAlpha`.
- [ ] **Step 4:** Gate green. Commit `H1-43: Re-vendor LibKa0s (unreleased); bar opacity in every color mode`.
  Push the Loot History branch and the LibKa0s branch (M1).

### Task H2: Layout model (F44, F42 model half, F46 model half)

**Files:** `modules/ToastLayout.lua`; `tests/test_toast_layout.lua`.

**Interfaces — Produces:**
- `TL.SLOTS` = `{ "icon", "tl", "tr", "r1l", "r1r", "r2l", "r2r", "r3l", "r3r" }` (no `sub`).
- Item's OWN list without `look`; DEFAULTS: Item without `sub`; Appearance `{ tl = { "name" }, r1l = { "look" },
  r1r = { "source" } }`.
- `TL.ICON_KINDS` = `{ [K.GOLD]=true, [K.REPUTATION]=true, [K.APPEARANCE]=true, [K.XP]=true, [K.SKILL]=true }`;
  `layout.icon` (string texture path or number file id) kept by `TL.Normalize` only for those kinds, else nil;
  `TL.Default(kind).icon` == nil.

- [ ] **Step 1: Failing tests:** `normalize migrates sub` (raw item layout with `sub = { "price" }` and `r1l` filled,
  `r2l` empty → `price` at the end of `r2l`; all bottom-left slots full → end of `r3l`); `item drops look`
  (raw item `r3l = { "look", "upgrade" }` → `{ "upgrade" }`); `appearance default puts look in row 1 left`;
  `layout.icon kept for icon kinds` (GOLD, `icon = 133784` → 133784; `"Interface\\Icons\\X"` kept); `layout.icon
  dropped for item and currency`; `layout.icon of a bad type dropped` (a table → nil).
- [ ] **Step 2:** Run; FAIL.
- [ ] **Step 3:** Implement. The migration runs inside `TL.Normalize` (raw is never written); Place/Remove refuse
  `sub` because it is no longer in `IS_SLOT`. Fix the callers that name `sub` (`modules/ToastContent.lua`
  `SLOT_FIELD` / ROW_LINE; `settings/PanelToastLayout.lua` slot labels and `slotRegion` / spec field cases).
- [ ] **Step 4:** Gate green (update existing tests that assert `sub`). Commit `H2-43: Layout drops the full-width
  slot, Item drops Appearance collected, fixed-icon kinds carry an icon`.

### Task H3: Appearance kind (F42, F43)

**Files:** `core/Constants.lua` (`C.FEATURE_CLIENTS.toastAppearances = { "retail", "forever" }`);
`modules/ToastModel.lua` (remove `M.MarkLook`, `M.Absorb`; kind mask on `toastAppearances`); `modules/ToastFeed.lua`
(the absorb step ~90); `modules/ToastContent.lua` (Item no longer reads `lookGot`/`newLook` for the line; the item's
uncollected-look highlight stays); `modules/GainFeed.lua` (`Recompute`: APPEARANCE wanted under `toastAppearances`
for toasts, `appearances` for farm); `modules/Appearance.lua` (register under `toastAppearances or appearances`;
rows only under `appearances`; on a client without `appearances`, drop events until `NS.State.loginSettled`);
`settings/SchemaToasts.lua` (kind and highlight rows' `clients` → `toastAppearances`); `settings/PanelToastLayout.lua`
`kindShown`; `docs/ARCHITECTURE.md` feature table (new row, amended toast row). Tests: `tests/test_toast_model.lua`,
`tests/test_toast_feed.lua`, `tests/test_appearance.lua`, `tests/test_gain_feed.lua`, `tests/test_panel_toasts.lua`.

- [ ] **Step 1: Failing tests:** `appearance never folds into its item` (item toast up, APPEARANCE gain with that
  itemID → a second toast keyed `a`, item payload has no `lookGot`); `item after appearance keeps both toasts`;
  `forever shows the Appearances kind row` (KA0S_KIT_CLIENT=forever: the kinds row and its Layout entry exist);
  `forever appearance writes no row` (event → GAIN sent, no History row); `forever appearance waits for
  loginSettled` (event before `loginSettled` → nothing sent; after → sent); `retail appearance unchanged` (rows and
  gains as before).
- [ ] **Step 2:** Run both clients; FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Gate green on both clients (fix the ARCHITECTURE row counts the registry tests pin). Commit
  `H3-43: Appearance is its own toast kind, on Forever too, and never folds into its item`.

### Task H4: One sample per kind; test push lifts the cap (F41)

**Files:** `modules/ToastSample.lua` (SAMPLES: drop `junk`, `stack`, `repLoss`, and the upgrade's `lookGot`; presented
in the order money, currency, reputation, appearance, XP, skill-up, then the upgrade, so the item lands newest); `modules/ToastFeed.lua` (the Test act ~219-230 and the config read);
`modules/ToastModel.lua` (`M.Config`'s `t.shown`); tests `tests/test_toast_feed.lua`, `tests/test_toast_model.lua`.

**Interfaces — Produces:** `Toasts:TestFeed(fid)` (existing act, ~219) sets a per-feed lift
`M.LiftShown(fid, n)` → `M.Config(fid).shown == max(stored, n)` (capped at the library's `SHOWN_MAX`), cleared by
`M.LiftShown(fid, nil)` when the last test toast closes (the Feed's `onClose`) or on Clear/Refresh.

- [ ] **Step 1: Failing tests:** `test feed pushes one per enabled kind` (all kinds on → 7 pushes on Retail, kinds
  item+money off → 5, each kind once); `test push lifts and restores the cap` (shown 1, 7 pushes → 7 live; after
  they close, Config shown == 1); `test pressed twice keeps one per kind` (second press re-pushes onto the same keys:
  7 live, not 14); `preview shows one per kind`.
- [ ] **Step 2:** Run; FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Gate green. Commit `H4-43: Test feed shows one toast of every kind the feed shows, all at once`.
  Push (M2).

### Task H5: Style tab Icon group; content wiring; corner count (F45, F47)

**Files:** `settings/SchemaToasts.lua` (`styleRows`: new subgroup **Icon** after Text: `iconShow` bool "Show icon",
`iconSize` moved from Size, `iconZoom` number 0–0.3 step 0.01 percent "Zoom", `iconAlpha` 0–1 step 0.05 percent
"Opacity", then an `O.BorderGroup` on leaves `iconBorderStyle`, `iconBorderSize`, `iconBorderColor`,
`useClassColorIconBorder`, `iconBorderStyleFromSkin`, `iconBorderColorFromSkin`, extra `iconBorderByQuality` "Use the
quality color"); `defaults/` toast feed defaults (iconShow true, iconZoom 0.07, iconAlpha 1, border from skin on,
byQuality off); `modules/ToastModel.lua` (`StyleFor`: map to the library's `iconZoom`, `iconAlpha`,
`iconBorderFromSkin`, `iconBorderStyle`, `iconBorderSize`, `iconBorderColor` with the class companion; `LayoutFor`:
`countEdge = true`); `modules/ToastContent.lua` (spec.icon nil while `iconShow` is off; `layout.icon` for ICON_KINDS
ahead of `C.TOAST_KIND_ICON`; spec `iconBorderColor` = quality color for items/currencies while
`iconBorderByQuality`); `docs/schema.md`, `docs/settings-panel.md`, ARCHITECTURE row counts. Tests:
`tests/test_toast_model.lua`, `tests/test_toast_content.lua`, `tests/test_panel_toasts.lua`.

If `O.BorderGroup` cannot take a key prefix for a second border on one page, STOP: that is a library gap to add on
the L1 branch (re-vendor again), not a hand-rolled border block (options-ui-§16).

- [ ] **Step 1: Failing tests:** `icon group rows in order` (Style tab, subgroup Icon: Show icon, Size, Zoom,
  Opacity, then the border block); `no icon, left side` / `no icon, right side` (iconShow false → spec.icon nil);
  `layout.icon wins for money` (layout.icon set → spec.icon == it); `layout.icon falls back` (Compat says the file
  id does not resolve → `C.TOAST_KIND_ICON.GOLD`); `item ignores layout.icon`; `style maps icon leaves`
  (iconZoom 0.15, iconAlpha 0.5, border not from skin → the library leaves); `quality colors the icon border`
  (byQuality on, epic item → spec.iconBorderColor = epic color; money → nil); `layout sets countEdge`.
- [ ] **Step 2:** Run; FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Gate green. Commit `H5-43: An Icon group on the Style tab, chosen icons drawn, the top right slot in
  its corner`.

### Task H6: Layout tab (F46 UI, F49)

**Files:** `settings/PanelToastLayout.lua` (preview paint ~544-560: pass nil for the bar fraction; remove the Add row
box ~522-540 and its strings; draw all three bottom rows' empty slots as dimmed placeholders on the preview only;
host an `O.IconChooser` row "Icon" in the kind's section for ICON_KINDS, writing `layout.icon` through the layout
row's existing write path, with a "Default" entry clearing it); `locales/` (drop "Turn a row on", "Add row"; add
"Icon", "Default icon" as needed); `docs/settings-panel.md`, `docs/smoke-tests.md` (new smokes: TOAST rows for F41–F49).
Tests: `tests/test_panel_toast_layout.lua`.

- [ ] **Step 1: Failing tests:** `preview draws no countdown` (Paint called with nil frac while the bar is on);
  `no add row box`; `empty rows draw their placeholders` (layout with only row 1 → r2l..r3r placeholders shown,
  clickable); `icon picker on money, not on item`; `picking an icon writes layout.icon`; `default clears it`;
  `reset layout clears the icon`.
- [ ] **Step 2:** Run; FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Gate green. Commit `H6-43: The Layout tab picks fixed icons and previews the bare toast`. Push (M3).

### Task R7: Whole-branch review and report

- [ ] Fresh reviewer over both branches against the spec (F41–F49) and the standard; fix Critical/Important findings
  (one commit each); doc sync (ARCHITECTURE, schema, settings-panel, smoke-tests, test-cases, README badge); push;
  report to the owner with the smoke list; update the memory note. Wait for the go-ahead.

### Task R8: Release and merge (owner's go-ahead only)

- [ ] LibKa0s: merge the branch, tag v1.125.0, push. Loot History: re-vendor from the tag (provenance line in its
  tagged shape), gate, merge to master, push. Delete both branches (local and origin), and any stash or worktree this
  run made. Close #43.
