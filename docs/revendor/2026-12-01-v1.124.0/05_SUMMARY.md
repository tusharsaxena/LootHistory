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
- Still to come on this branch: TB-LH, HB-LH and IC-LH (04_EXECUTION_PLAN.md), then SD124-LH.
