# Decisions

Recorded as each landed. Mandated items come from the sweep's spec (`01_SPEC.md` §6) and are not re-interviewed;
the rest were decided by the run lead's standing rules in place of the owner interview. A decline is a row in the
sweep's declines register (`Ka0sAddonsCommonTasks/docs/2026-12-08-COLLECTION_SWEEP/plan-data/declines/LootHistory.md`),
never a GitHub issue (owner ruling for this run).

| # | Surface | Decision | Why | Commit |
|---|---|---|---|---|
| B2 | `O.SkinNoticeArm` | adopt (mandated) | retires the host's NOTICE_RETRY combat retry | `0ac67c4b` |
| B3 | `TextRow{ gapBelow }` | adopt (mandated, #127) | six copied spacers retired | `e0bfb647` |
| B1 | `LibKa0s-Export-1.0` | adopt (mandated, ISS-LK122) | the hand-rolled modal, quoter and serializer retired; every tab and the Farm Details window export | `454675c4`, `a4ee6372`, `510d53dc`, `c7deecdc` |
| B4 | Sim `panel.onShown` | adopt | retires `NS.WatchSimWindow`'s hook on the library frame by its global name | `78729135` |
| B5 | Sim `panel.close = false` | not taken | the addon keeps the close mark; nothing to change | none (not a decline: no host code either way) |
| B6 | `Skin.Escape` | decline | different shape | declines register |
| B7 | `Core.PixelStop` / `pixelStopAt` | decline | nothing to retire | declines register |
| B8 | `place.width` | decline | not consumed | declines register |
| B9 | `isPerfHeld` | decline | a behavior change against a recorded choice | declines register |
| B10 | `unchangedSuffix` | decline | retires nothing, changes debug text | declines register |
| B11 | IconBrowser `fileIdOnly` / `onPickerOpen` | decline | nothing to retire | declines register |
| B12 | `CreateMediaPicker` | decline | every picker is a settings row | declines register |
| B13 | function tooltips | decline | no paint-time tooltip | declines register |
| B14 | SubTabStrip `6` | decline | out of #127's scope; no library surface | declines register |
| B15 | kit `__hooks` / `__fireHooks` | decline | test-only, nothing to retire | declines register |
| C1 | ForeverDB 6 | decline (settled) | not consumed | declines register |
| C2 | Recipes 2 | decline (settled) | not consumed | declines register |
