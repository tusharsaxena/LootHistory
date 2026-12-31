# 04: Technical design

Each entry is keyed to its row in `02_DEVIATIONS.md`.

- **LH-106, with LH-111.** Before: `/lh disable` leaves a started probe registered and writing. After: `STAND_DOWN_STEPS` gains
  `call`/`method` step for the probe that runs `P.Stop()` when it is running, before `cancelDeferralsStep`; `P.Start` answers
  false with a reason while stood down, and the verb prints one line for it. The stop is not undone at stand-up: a probe is
  something the player starts. `P.Stop` writes its closing entry, which is the player's own act, not a game event.
  Tests in `tests/test_disabled.lua`: start a probe, disable through the write seam, assert no probe event is registered, fire each
  of `P.EVENTS` and assert the entry count is unchanged, then assert `probe start` while disabled registers nothing. Red under:
  drop the probe step. Docs: `docs/disabled-state.md`, `docs/debug.md`, `docs/slash-dispatch.md`.
  *Alternative the owner may prefer:* keep a probe recording while disabled, for diagnosing a disabled addon, as a register row.
- **LH-107.** Before: the held repair's target stays registered until combat ends. After: `NS.DropBindingRepair` unregisters and
  clears `repairTarget`, called from `STAND_DOWN_STEPS`. The once-per-session flag stays unset, so the next world entry repairs.
- **LH-108.** Before: four stale statements. After: the store list names `docs/pre-release-checklist/`; the map row names Gold; the
  gold settings leave the Interface row of `docs/settings-panel.md` and that table gains a Gold row; the register row says "the
  other four".
- **LH-109.** Before: three bundles without a summary. After: each gains `05_SUMMARY.md` written from its own delta, decisions and
  commits, saying on its first lines that it was added later. No existing file changes.
- **LH-110.** Before: 19 entries accepted run after run. After: each surviving entry reads "tracked as LH-110", with an owner and
  the line count that forces a peel. The runner carries dispositions forward, so only that authored column changes.
- **LH-68.** Before: no case for Stepper or Export. After: a case each, with the grep that made its member list, the live members
  asserted, and the degraded load answering nil from `NS.NewStepper` and `NS.ExportWindow`.
- **LH-87.** Before: two functions at 16. After: both at 15 or less. `compileFilter`: the character clause becomes a small named
  helper (the Timeline Account rule). `TM.Build`: the Total series becomes one. No table is built per call that is not built today,
  and `compileFilter`'s stored `false` values keep their meaning. Existing cases cover both.
- **LH-60.** Before: 489 lines. After: under about 400.
- **LH-77.** Before: 15 calls build text first. After: values passed to `NS.Format`.
