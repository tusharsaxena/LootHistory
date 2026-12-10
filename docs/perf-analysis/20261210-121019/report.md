# Capture — 20261210-121019

What the client printed, copied out of the debug console after `/lh perf finish`. The report, the
run log and the dump line are unedited. The JSON record the summary was built from is beside it in
[`dump.json`](dump.json). This run printed no `(buckets nest: …)` footer: neither bucket that fired
declares or was observed inside a parent.

## The report

```
12:10:19 | [Perf] capture: 2026-12-10 12:08  (LootHistory, schema 2, v1.5.0)
12:10:19 | [Perf] who:       Traxex-, level 48 Hunter Hunter
12:10:19 | [Perf] where:     Desolace
12:10:19 | [Perf] group:     solo
12:10:19 | [Perf] active:       40.2s    7689 frames   191.5 fps    5.22 ms/frame
12:10:19 | [Perf] suspended:    33.4s    6484 frames   194.3 fps    5.15 ms/frame
12:10:19 | [Perf] delta:                                                   +0.08 ms/frame
12:10:19 | [Perf]
12:10:19 | [Perf] bucket            calls   total ms       ms/s    max ms
12:10:19 | [Perf] spellCast             2       0.01      0.000     0.004
12:10:19 | [Perf] ledgerEvent           2       0.02      0.001     0.016
```

## The run log

The capture's provenance (`performance-§7`): both arms combat-gated, arm B genuinely suspended, no
`/reload` between them. Kept with the client's own `HH:MM:SS | [Tag]` prefixes. Every line in the
run is `[Perf]`.

```
12:08:24 | [Perf] run started — 2026-12-10 12:08
12:08:24 | [Perf] who:       Traxex-, level 48 Hunter Hunter
12:08:24 | [Perf] where:     Desolace
12:08:24 | [Perf] group:     solo
12:08:24 | [Perf] perf run STARTED — 2026-12-10 12:08
12:08:24 | [Perf] experiment A armed (addon active) — waiting for combat
12:08:35 | [Perf] Experiment A RECORDING — combat started
12:09:15 | [Perf] Experiment A ENDED — 40.2s, 7689 frames, 191.5 fps
12:09:37 | [Perf] addon SUSPENDED — inert
12:09:37 | [Perf] experiment B armed (addon SUSPENDED) — waiting for combat
12:09:39 | [Perf] Experiment B RECORDING — combat started
12:10:12 | [Perf] Experiment B ENDED — 33.4s, 6484 frames, 194.3 fps
12:10:18 | [Perf] run finished — A 40.2s / 7689 frames, B 33.4s / 6484 frames
12:10:18 | [Perf] addon RESUMED — events and frames restored
12:10:18 | [Perf] perf run FINISHED — saved; `Report` or `Dump` in the panel to read it, `/reload` to flush it to SavedVariables
```

## The dump line

```
12:10:19 | [Perf] {"addon":"LootHistory","buckets":{"ledgerEvent":{"calls":2,"maxMs":0.0164,"totalMs":0.0223},"spellCast":{"calls":2,"maxMs":0.0039,"totalMs":0.0077}},"context":{"character":"Traxex","class":"Hunter","group":"solo","level":48,"realm":"","spec":"Hunter","subZone":"","zone":"Desolace"},"fps":{"active":{"avgFps":191.4830,"frames":7689,"msPerFrame":5.2224,"seconds":40.1550},"deltaMsPerFrame":0.0763,"suspended":{"avgFps":194.3237,"frames":6484,"msPerFrame":5.1461,"seconds":33.3670}},"interface":16001,"label":"2026-12-10 12:08","schema":2,"source":"ingame","timestamp":1796884819,"version":"1.5.0"}
```
