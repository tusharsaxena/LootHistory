# 04: Technical design

Each entry is keyed to its row in `02_DEVIATIONS.md`. The carried designs are unchanged from this morning's run.

- **LH-106, with LH-111.** Before: `/lh disable` leaves a started probe registered and writing. After: `STAND_DOWN_STEPS` gains a
  step for the probe that runs `P.Stop()` when it is running, before `cancelDeferralsStep`; `P.Start` answers false with a reason
  while stood down, and the verb prints one line for it. The stop is not undone at stand-up: a probe is something the player
  starts. `P.Stop` writes its closing entry, which is the player's own act, not a game event.
  Tests in `tests/test_disabled.lua`: start a probe, disable through the write seam, assert no probe event is registered, fire each
  of `P.EVENTS` and assert the entry count is unchanged, then assert `probe start` while disabled registers nothing. Red under:
  drop the probe step. Docs: `docs/disabled-state.md`, `docs/debug.md`, `docs/slash-dispatch.md`.
- **LH-107.** Before: the held repair's target stays registered until combat ends. After: `NS.DropBindingRepair` unregisters and
  clears `repairTarget`, called from `STAND_DOWN_STEPS`. The once-per-session flag stays unset, so the next world entry repairs.
- **LH-109.** Before: three bundles without a summary. After: each gains `05_SUMMARY.md` written from its own delta, decisions and
  commits, saying on its first lines that it was added later. No existing file changes.
- **LH-112.** Before: `docs/revendor/2026-12-31-v1.152.0/` has no `05_SUMMARY.md`. After: it has one, written the same way: what left
  the payload, that `W.SaveBox` stays unused, and the commit (`de0c03d9`). No existing file changes.
- **LH-110.** Before: 19 entries accepted run after run. After: each entry still in the band reads "tracked as LH-110", with an owner
  and the line count that forces a peel. The runner carries dispositions forward, so only that authored column changes.
- **LH-68.** Before: no case for Stepper or Export. After: a case each, with the grep that made its member list, the live members
  asserted, and the degraded load answering nil from `NS.NewStepper` and `NS.ExportWindow`.
- **LH-87.** Before: two functions at 16. After: both at 15 or less. `compileFilter`: the character clause becomes a small named
  helper (the Timeline Account rule). `TM.Build`: the Total series becomes one. No table is built per call that is not built today,
  and `compileFilter`'s stored `false` values keep their meaning. Existing cases cover both.
- **LH-113.** Before: ceiling 3388, measured 3401. After: ceiling 3470 (3401 plus about 2%), and the comment above it gives the measured
  figure and the ninth sample session as the reason. The bytes and frames ceilings stay. No addon code changes. Measure again after
  the other fixes land, in case one of them moves it.
- **LH-60.** Before: 489 lines. After: under about 400.
- **LH-77.** Before: 15 calls build text first. After: values passed to `NS.Format`.
