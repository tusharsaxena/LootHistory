# Delta: LibKa0s v1.144.0 -> v1.145.0

A payload re-vendor the owner asked for on 2026-12-27. Base: v1.144.0, from the CLAUDE.md provenance line.

| File | old | new |
|---|---|---|
| `Charts.lua` | minor 5 | minor 6 |
| `ChartsRender.lua` | minor 3 | minor 4 |

No other payload file moves. Test kit: revision 82 at both tags, byte-identical.

**Copy check.** Every vendored file was compared with the tag's own (`diff -r --strip-trailing-cr`): no difference
but the files the declarations leave out.

**Consumption.** This addon draws charts with `LibKa0s-Charts-1.0` (modules/Analytics.lua modules/AnalyticsCharts.lua modules/AnalyticsFormat.lua), so its bars change: see below.

**Contract.** No member and no signature moves. A bar, stacked or range section makes its name and number columns as
wide as their longest text, up to the old fixed widths, and the bar takes the rest. A host whose `onReskin` does not
draw its rows again owes one that does.
