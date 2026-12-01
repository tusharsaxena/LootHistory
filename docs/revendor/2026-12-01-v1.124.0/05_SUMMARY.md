# Summary

- LibKa0s v1.124.0, already vendored (`1b6eae4`, feedback round 2's R4.2). M1 verified it and wrote no
  commit: the payload is byte-identical to the tag, `test_toc_paths` is declared in `tests/run.lua`,
  and the provenance line reads `v1.124.0 (MIT)` (the run's `exceptions.tsv`, `RV124-LH`).
- Candidates: seven (02_CANDIDATES.md), none refuted. Four clear wins, three owner rulings, no
  decline, no issue filed.
- RV124A-LH adopted the four clear wins:
  - `core/Compat.lua`: `PlaceTooltip` is `Tip.PlaceOr` + `Tip.FollowGrowth`, `HideTooltipFor` is
    `Tip.HideFor`; the host growth hook retired (about 35 lines). New behavior: a next-frame re-place
    and growth-following for function-placed (Charts) tooltips.
  - `modules/HoldingsTipPaint.lua`: the separator's pixel reads the public `Core.PixelSize`.
  - `modules/Browser.lua`: header marks swap faces through `mark:SetArt(icon)`.
  - `settings/PanelTooltip.lua`: the icon browser is an `IB.Lease`, made on the first call with the
    live `NS.db`, so a profile change, copy or reset now closes it too.
  - Tests: five new cases (the library follow and function-place growth, `HideTooltipFor`'s owner
    check, the public PixelSize with its `__PixelSize` fallback, `SetArt` with the WidgetsHeader 2
    fallback, the lease closing on a profile switch).
  - Smoke: HIST-55, HIST-56 and TIP-22, new, both clients, awaiting the owner.
  - Gate: `lua tests/run.lua` 2964 passed / 0 failed / 2 skipped; `KA0S_KIT_CLIENT=forever lua
    tests/run.lua` 2943 passed / 0 failed / 23 skipped; `ka0s-bounded luacheck .` 0/0; `pytest
    tools/seeds` 17 passed; `tests/perf.lua` within its ceilings; no file over 1500 lines.
- TB-LH ported the holdings block to `LibKa0s-TooltipBlock-1.0` (owner ruling: full port):
  - `modules/HoldingsTip.lua` hooks through `TB.HookType`, reads through `TB.ItemID` / `CurrencyID` /
    `Writable` / `IsComparison`, and draws through the block `LootHistory.Holdings` (`Guard`, `Mark`,
    `AppendRows`, `Separator`, `LineFont`, `ReleaseAll`); the Open in Loot History key reads
    `TB.ShownItemID`. `modules/HoldingsTipPaint.lua` (313 lines) is deleted, and eight members of
    `core/CompatTooltip.lua` retire (378 to 223 lines).
  - New behavior: the block never calls `Show` inside the post call, so the client lays the tooltip
    out once every post call has added its lines. The header and gap font objects are now
    `LibKa0sTipBlockLootHistoryHoldingsheaderFont` / `...gapFont`.
  - Skipped on verification (03_DECISIONS.md): `Hang` and `MinWidth`, since nothing is hung.
  - Tests: three characterization cases first (comparison tooltips, a refill whose lines moved, the
    placeholder), then the suites moved to `block:RuleOf` / `Held` / `Hung`, the no-`Show` case and
    the perf-bracket case; sixteen cases of retired Compat members removed with them.
  - Smoke: TIP-23 and TIP-24, new, both clients, awaiting the owner.
  - Gate: Retail 2952 / 0 / 2; Forever 2931 / 0 / 23; luacheck 0/0; seeds 17 passed; no file over
    1500 lines. `tests/perf.lua`: `tooltipBlockReplay` (recorded, not gated) is a one-off 2.3 KB over
    the run (2.3 B/iter at 1000, 0.6 at 4000), zero per call. `lootDroppedBracketed` and
    `lootDroppedBare` fail their zero ceilings (about 16.5 KB/iter) on this branch, on master and on
    older commits alike: not caused by this run, and outside the green gate.
- **HB-LH** (`farmmarkbadge`, owner ruling): each farm clock state is an owner skin token,
  `lh.farm.<state>` (core/Constants.lua `FARM_STATE_TOKENS`), registered in core/SkinSetup.lua with
  its Ka0s Default value and following the role token it was drawn in before (`text.highlight`,
  `sem.good`, `sem.statusWarn`, `sem.warn`, `text.muted`); `FarmHud.TokenColor` falls back to that
  role on the degraded facade. `FP:PaintStateMarks` badges the History window's farm mark through
  `mark:SetBadge(token or false)`, feature-detected (a WidgetsHeader 2 mark keeps its rest tint);
  `FP:AttachHistoryMark`, its OnEnter/OnLeave hooks, the `__lhState`/`__lhHot` fields and the
  vertex-color overwrite are gone. The panel's title stopwatch keeps its tint.
  - Smoke: FARM-33 new, FARM-28 amended, both clients, awaiting the owner.
  - Gate: Retail 2953 / 0 / 2; Forever 2932 / 0 / 23; luacheck 0/0; seeds 17 passed; no file over
    1500 lines; `tests/perf.lua` unchanged (the same two pre-existing `lootDropped*` ceiling misses).
- **IC-LH** (`iconchooserrow`, owner ruling): each Containers editor row hosts the library's
  `O.IconChooser` on the page's `IB.Lease`, bound to `TT.SetIcon` / `TT.SetColor` / `TT.ColorOf` and
  `C.TIP_ICONS`; the hand-made icon, Choose icon..., clear and swatch cells and the color-picker
  bookkeeping are gone (03_DECISIONS.md, *IC-LH on verification*, for what the host keeps). The rows
  are 46 px tall; the clear is the skin's close mark; combat refuses the browser and every write; the
  swatch's picker closes with its chooser, with the settings window and on the stand-down, and a
  drag that moves its slot closes it too (review fix, *IC-LH: Address review findings*).
  - Tests: two characterization cases first (every chooser control's hover and reason, the
    stand-down graying only the openers), then the suite moved onto the handle, with new cases for
    the library handle and shared lease, a fresh chooser per render, a drag-moved slot writing its
    container, the combat refusal, and the picker closing with its chooser; the review fix restored
    the window-hide close and added the stand-down, drag-then-tick and reorder-then-Choose cases.
  - Smoke: TIP-25 new, TIP-21 amended, both clients, awaiting the owner.
  - Gate: Retail 2957 / 0 / 2; Forever 2936 / 0 / 23; luacheck 0/0; seeds 17 passed; no file over
    1500 lines; `tests/perf.lua` unchanged (the same two pre-existing `lootDropped*` ceiling misses).
    After the review fix: Retail 2960 / 0 / 2; Forever 2939 / 0 / 23; luacheck 0/0; seeds 17 passed.
- Still to come on this branch: SD124-LH.
