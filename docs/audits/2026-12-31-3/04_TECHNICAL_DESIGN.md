# 04: Technical design

Each entry is keyed to its row in `02_DEVIATIONS.md`. The carried designs are unchanged.

- **LH-114.** Before: `said` is one function of 15 lines at CCN 21. After: `listLabel(row, v)` answers the label of the option whose
  value is the default, or nil; `numberWords(row, v)` answers the percentage or the number with its unit; `said` keeps the guards and
  calls both. All three are file-local functions and measure 15 or less. The order of the checks stays the same, so every row gives the
  same words and no case changes meaning. Measure with the vendored runner's complexity suite, not with `lizard` by hand.
- **LH-112.** Before: `docs/revendor/2026-12-31-v1.152.0/` has no `05_SUMMARY.md`. After: it has one, written from its own delta,
  decisions and commits, saying on its first lines that it was added later. No existing file changes.
- **LH-115.** Before: "Collect & rank these prices". After: "Collect and rank these prices", with any doc or smoke row that quotes the
  label. The stored setting does not change.
- **LH-116.** Before: ceilings of 146, 86900, 91 and 135. After: the Forever figures plus about 2%: 150 calls, 88700 bytes, 94 calls and
  141 calls, with the measured figures, the date and the added sample session in the comment above them. Time budgets and every
  other ceiling stay. Measure again first, in case a later fix moves one.
- **LH-60.** Before: 489 lines. After: under about 400.
- **LH-77.** Before: 15 calls build text first. After: values passed to `NS.Format`.
