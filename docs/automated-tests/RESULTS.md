# Automated test results

<!-- Regenerated whole by tests/_kit/run-automated-tests.sh on every run. -->
<!-- This file is OVERWRITTEN IN PLACE — the git history of this one path is the trend line. -->
<!-- Everything here is generated EXCEPT the watch list's Disposition column. -->

One row per run. The frozen evidence for each is in the dated folder beside this file;
the analysis of a given run is its `ANALYSIS.md`.

**`lint` and `tests` gate the run and gate the commit** (`testing-§4`).
**`perf` and `complexity` never fail a run and never block a commit** — they are recorded,
read and compared, not thresholded (`performance-§9`, `performance-§10`).

**The tag is gated on all four suites at `pass`, plus zero functions above CCN 15**
(`automated-tests-§3`, *The release gate*), evaluated by `/dev-copilot:bump-version` from the
`manifest.json` the release run writes — not by this script, whose exit code is unchanged.

A `skip` is a suite that did not run at all. It is never a pass, and at the release gate it is
**NOT EVALUATED** rather than passed: install the tool and re-run. A `—` is a suite that was
not selected, which is a different fact again.

The **Tests** cell reads `passed/skipped/total`.

**Commit** is the short sha the run measured and **Tree** is whether that tree was clean at the
time. Both are read from git by the runner; neither is ever typed. A **dirty** row measured bytes
that no sha can bring back, so it is kept as an experiment honestly labeled rather than dropped —
and a release record is refused outright on a dirty tree, so no release row can be one.

A row reading `unknown` in both cells was recorded before the runner emitted them. That is what
the record holds about those runs — it is not `clean`, and it is not reconstructed from git
archaeology, for the same reason a skip is never a pass (`automated-tests-§4`).

| Run | Commit | Tree | Version | Lint w/e | Files | Tests | Perf | NLOC | Funcs | Avg NLOC | Avg CCN | Max CCN | CCN warn | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| [`20270102-030623`](20270102-030623/) | `f533eafc` | clean | 2.3.0 → 2.3.0 | 0/0 | 314 | 4076/4/4080 | pass (budgets 93/93) | 107707 | 16591 | 6.4 | 2.3 | 15 | 0 | **green** |
| [`20270102-005858`](20270102-005858/) | `285cdb8b` | clean | 2.2.0 → 2.3.0 | 0/0 | 314 | 4076/4/4080 | pass (budgets 93/93) | 107707 | 16591 | 6.4 | 2.3 | 15 | 0 | **green** |
| [`20270101-225817`](20270101-225817/) | `6db8ff47` | clean | 2.2.0 → 2.3.0 | 0/0 | 314 | 4073/4/4077 | pass (budgets 93/93) | 107621 | 16577 | 6.4 | 2.3 | 15 | 0 | **green** |
| [`20270101-200949`](20270101-200949/) | `16949f50` | clean | 2.2.0 → 2.3.0 | 0/0 | 314 | 4073/4/4077 | pass (budgets 93/93) | 107605 | 16576 | 6.4 | 2.3 | 15 | 0 | **green** |
| [`20270101-173935`](20270101-173935/) | `afc02f53` | clean | 2.2.0 → 2.3.0 | 0/0 | 314 | 4073/4/4077 | pass (budgets 93/93) | 107603 | 16575 | 6.4 | 2.3 | 15 | 0 | **green** |
| [`20270101-105534`](20270101-105534/) | `3a907d28` | clean | 2.2.0 → 2.3.0 | 0/0 | 314 | 4072/4/4076 | pass (budgets 93/93) | 107543 | 16568 | 6.4 | 2.3 | 15 | 0 | **green** |
| [`20261226-122922`](20261226-122922/) | `4a5c8c9d` | clean | 2.1.0 → 2.2.0 | 0/0 | 281 | 3575/4/3579 | pass (budgets 75/75) | 94821 | 14497 | 6.4 | 2.3 | 15 | 0 | **green** |
| [`20261226-115412`](20261226-115412/) | `56eff53c` | clean | 2.1.0 → 2.2.0 | 0/0 | 281 | 3575/4/3579 | fail (budgets 74/75) | 94803 | 14487 | 6.4 | 2.3 | 24 | 4 | **amber** |
| [`20261217-223931`](20261217-223931/) | `aec31f15` | clean | 2.0.0 → 2.1.0 | 0/0 | 277 | 3514/4/3518 | pass | 92525 | 14112 | 6.5 | 2.3 | 15 | 0 | **green** |
| [`20261210-233335`](20261210-233335/) | `f0594cda` | clean | 1.5.0 → 2.0.0 | 0/0 | 265 | 3359/2/3361 | pass | 86645 | 13189 | 6.5 | 2.3 | 15 | 0 | **green** |
| [`20261210-032728`](20261210-032728/) | `5019fc72` | clean | 1.5.0 | 0/0 | 265 | 3355/2/3357 | pass | 86577 | 13181 | 6.5 | 2.3 | 15 | 0 | **green** |
| [`20261209-221008`](20261209-221008/) | `24cb3dfc` | clean | 1.5.0 | 0/0 | 262 | 3346/2/3348 | pass | 86255 | 13126 | 6.5 | 2.3 | 15 | 0 | **green** |
| [`20261209-212624`](20261209-212624/) | `af43f8f6` | clean | 1.5.0 | 0/0 | 262 | 3346/2/3348 | pass | 86251 | 13123 | 6.5 | 2.3 | 17 | 2 | **green** |
| [`20261104-042200`](20261104-042200/) | `0b42d72` | clean | 1.5.0 | 0/0 | 162 | 1975/1/1976 | pass | 43403 | 6363 | 6.6 | 2.3 | 15 | 0 | **green** |
| [`20261101-202413`](20261101-202413/) | `ed7a0d5` | clean | 1.5.0 | 0/0 | 160 | 1954/1/1955 | pass | 42924 | 6290 | 6.6 | 2.3 | 15 | 0 | **green** |
| [`20261101-143701`](20261101-143701/) | `29746ad` | clean | 1.5.0 | 0/0 | 159 | 1845/1/1846 | pass | 42624 | 6183 | 6.7 | 2.3 | 15 | 0 | **green** |
| [`20261101-025810`](20261101-025810/) | `a3a2df2` | clean | 1.5.0 | 0/0 | 159 | 1841/1/1842 | pass | 42482 | 6166 | 6.7 | 2.3 | 15 | 0 | **green** |
| [`20261101-002120`](20261101-002120/) | `ad76bb7` | clean | 1.5.0 | 0/0 | 159 | 1841/1/1842 | pass | 42479 | 6166 | 6.7 | 2.3 | 15 | 0 | **green** |
| [`20261031-214112`](20261031-214112/) | `d902af3` | clean | 1.5.0 | 0/0 | 159 | 1860/1/1861 | pass | 42868 | 6212 | 6.7 | 2.3 | 15 | 0 | **green** |
| [`20261031-202125`](20261031-202125/) | `1952c06` | clean | 1.5.0 | 0/0 | 154 | 1860/1/1861 | pass | 42741 | 6203 | 6.7 | 2.3 | 15 | 0 | **green** |
| [`20261009-191728`](20261009-191728/) | `fe1b6cd` | clean | 1.4.0 → 1.5.0 | 0/0 | 118 | 1523/1/1524 | pass | 32955 | 4627 | 6.9 | 2.4 | 15 | 0 | **green** |
| [`20261007-215451`](20261007-215451/) | `15759e0` | clean | 1.4.0 | 0/0 | 118 | 1521/1/1522 | pass | 32937 | 4627 | 6.9 | 2.4 | 15 | 0 | **green** |
| [`20260927-030334`](20260927-030334/) | `8e60c1f` | clean | 1.3.0 → 1.4.0 | 0/0 | 70 | 961/0/961 | skip | 18447 | 2519 | 6.3 | 2.1 | 15 | 0 | **green** |
| [`20260926-193103`](20260926-193103/) | `93e879d` | clean | 1.3.0 | 0/0 | 70 | 961/0/961 | skip | 18447 | 2519 | 6.3 | 2.1 | 15 | 0 | **green** |
| [`20260926-160249`](20260926-160249/) | `3ce80a7` | clean | 1.3.0 | 0/0 | 70 | 961/0/961 | skip | 18443 | 2519 | 6.3 | 2.1 | 15 | 0 | **green** |
| [`20260924-121347`](20260924-121347/) | `2f232f0` | clean | 1.3.0 | 0/0 | 67 | 928/0/928 | skip | 17579 | 2395 | 6.3 | 2.1 | 15 | 0 | **green** |
| [`20260916-184506`](20260916-184506/) | unknown | unknown | 1.3.0 | 0/0 | 63 | 786/0/786 | skip | 15349 | 2045 | 6.4 | 2.1 | 15 | 0 | **green** |
| [`20260916-094432`](20260916-094432/) | unknown | unknown | 1.3.0 | 0/0 | 59 | 768/0/768 | skip | 14889 | 1980 | 6.4 | 2.2 | 16 | 1 | **green** |
| [`20260910-234511`](20260910-234511/) | unknown | unknown | 1.2.0 → 1.3.0 | 0/0 | 59 | 720/0/720 | skip | 13892 | 1810 | 6.5 | 2.2 | 15 | 0 | **green** |
| [`20260908-181338`](20260908-181338/) | unknown | unknown | 1.2.0 | 0/0 | 58 | 714/0/714 | skip | 13670 | 1803 | 6.5 | 2.2 | 15 | 0 | **green** |
| [`20260825-103428`](20260825-103428/) | unknown | unknown | 1.2.0 | 0/0 | 28 | 644/644 | skip | 12116 | 1639 | 6.4 | 2.2 | 15 | 0 | **green** |
| [`20260807-114650`](20260807-114650/) | unknown | unknown | 1.2.0 | 0/0 | 23 | 594/594 | skip | 11479 | 1531 | 6.5 | 2.2 | 15 | 0 | **green** |
| [`20260807-110451`](20260807-110451/) | unknown | unknown | 1.2.0 | 0/0 | 23 | 594/594 | skip | 11479 | 1531 | 6.5 | 2.2 | 15 | 0 | **green** |
| [`20260807-022940`](20260807-022940/) | unknown | unknown | 1.2.0 | 0/0 | 23 | 594/594 | skip | 11479 | 1531 | 6.5 | 2.2 | 15 | 0 | **green** |
| [`20260804-233322`](20260804-233322/) | unknown | unknown | 1.2.0 | 0/0 | 23 | 579/579 | skip | 11367 | 1518 | 6.5 | 2.2 | 15 | 0 | **green** |
| [`20260804-220017`](20260804-220017/) | unknown | unknown | 1.2.0 | 0/0 | 23 | 579/579 | skip | 11361 | 1518 | 6.5 | 2.2 | 0 | 0 | **green** |
| [`20260804-182216`](20260804-182216/) | unknown | unknown | 1.2.0 | 0/0 | 23 | 563/563 | skip | 11196 | 1457 | 6.7 | 2.3 | 58 | 9 | **green** |

## Test suite

**4080 cases** — 4076 passed, 0 failed, 4 skipped. The generated inventory
[`20270102-030623/test-cases.md`](20270102-030623/test-cases.md) is the authority on which cases existed at this run;
`docs/test-cases.md` is that same list at HEAD.

Unchanged from the previous run at 4080 cases.

**4 case(s) reported a `skip`.** A skip is counted in the total and never in `passed`, and at
the release gate it is NOT EVALUATED rather than passed (`automated-tests-§3`).

## Lint

**0 warnings / 0 errors over 314 files** (`luacheck .`).

Read that figure with its scope attached: `.luacheckrc` excludes 5 path(s) from it — `libs/`, `docs/audits/`, `docs/reviews/`, `_dev/`, `tests/_kit/` —
so nothing under them is in the count above. A `0/0` that never moves is partly a statement about
what was never looked at, which is why the exclusions are NAMED here on every run rather than left
to whoever thinks to open `.luacheckrc`.

## Perf

**18 scenarios** from `tests/perf.lua`; the measurements are in
[`20270102-030623/perf.json`](20270102-030623/perf.json).

| `scenario` | `iters` | `ms/iter` | `scans/iter` | `bytes/iter` |
|---|---|---|---|---|
| `lootDroppedBracketed` | 2000 | 0.00429 | 0.00 | 0.0 |
| `lootDroppedBare` | 2000 | 0.00389 | 0.00 | 0.0 |
| `lootDroppedToasted` | 2000 | 0.32365 | 0.00 | 22270.9 |
| `combatBagUpdate` | 5000 | 0.00053 | 0.00 | 0.0 |
| `reconcileCleanBags` | 200 | 0.20806 | 1.00 | 118120.0 |
| `tallyItemCold` | 1000 | 0.43965 | 0.00 | 102920.0 |
| `tallyItemWarm` | 1000 | 0.31201 | 0.00 | 0.0 |
| `tooltipBlockReplay` | 1000 | 0.89233 | 0.00 | 0.0 |
| `repUnchanged` | 2000 | 0.00355 | 0.00 | 0.0 |
| `toastMerge200` | 200 | 0.26890 | 0.00 | 19770.1 |
| `toastContent200` | 200 | 0.02911 | 0.00 | 56.4 |
| `farmGain` | 1000 | 0.01186 | 0.00 | 350.8 |
| `farmAuto` | 1000 | 0.00948 | 0.00 | 1091.1 |
| `farmAutoOff` | 2000 | 0.00381 | 0.00 | 0.0 |
| `auctionGather` | 1000 | 0.00074 | 0.00 | 0.0 |
| `auctionGatherPriced` | 1000 | 0.00107 | 0.00 | 208.0 |
| `moneyFlush` | 500 | 0.07360 | 0.00 | 3256.0 |
| `goldMoneyFlush` | 500 | 0.08003 | 0.00 | 3256.0 |

**Frame budgets: 93 of 93 checks within budget** (`performance-§13`; the kit's
`perf_budget.lua`: ms against the budget times the machine factor, the other figures against
their ceilings).

| Check | Kind | Result | Figures |
|---|---|---|---|
| `browserWarm` | step | ok | `ms=1.860/10 bytes=440446/472100 api=0/0 rows=0/0 steps=30/30 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `windowFirstOpen` | open | ok | `ms=11.006/100 bytes=6131714/6283100 api=2558/2612 rows=40/40 frames=150/163 queries=0/0 refresh=3/3 stats=0/0 storage=2/2 widgets=0/0` |
| `windowReopen` | open | ok | `ms=2.583/100 bytes=293079/313900 api=743/767 rows=20/20 frames=0/0 queries=0/0 refresh=1/1 stats=0/0 storage=1/1 widgets=0/0` |
| `historyScrollBind` | frame | ok | `ms=1.889/32 bytes=225516/231100 api=695/713 rows=20/20 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `tabInsights` | transition | ok | `ms=7.111/32 bytes=1129902/1174400 api=345/356 rows=0/0 frames=46/47 queries=0/0 refresh=0/0 stats=1/1 storage=1/1 widgets=0/0` |
| `tabTimeline` | transition | ok | `ms=3.530/32 bytes=467522/481100 api=844/858 rows=0/0 frames=10/10 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabHoldings` | transition | ok | `ms=12.504/32 bytes=4824272/4911700 api=2844/2894 rows=0/0 frames=47/47 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabFarm` | transition | ok | `ms=5.086/32 bytes=276884/279100 api=142/146 rows=0/0 frames=13/13 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabFarmInsights` | transition | ok | `ms=1.328/32 bytes=592830/617800 api=232/243 rows=0/0 frames=33/33 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabHistory` | transition | ok | `ms=1.979/32 bytes=306696/323000 api=751/773 rows=20/20 frames=0/0 queries=0/0 refresh=1/1 stats=0/0 storage=1/1 widgets=0/0` |
| `tabAgainInsights` | transition | ok | `ms=0.798/32 bytes=72728/86900 api=54/60 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabAgainTimeline` | transition | ok | `ms=2.039/32 bytes=192724/202800 api=432/441 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabAgainHoldings` | transition | ok | `ms=6.310/32 bytes=339975/350900 api=914/932 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabAgainFarm` | transition | ok | `ms=6.733/32 bytes=97003/104900 api=89/95 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabAgainFarmInsights` | transition | ok | `ms=0.725/32 bytes=93655/108500 api=85/91 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabAgainHistory` | transition | ok | `ms=2.002/32 bytes=295580/311600 api=749/770 rows=20/20 frames=0/0 queries=0/0 refresh=1/1 stats=0/0 storage=1/1 widgets=0/0` |
| `historySort` | repaint | ok | `ms=8.215/32 bytes=387436/396800 api=702/717 rows=20/20 frames=0/0 queries=1/1 refresh=1/1 stats=0/0 storage=0/0 widgets=0/0` |
| `historyGroup` | repaint | ok | `ms=6.999/32 bytes=359751/387700 api=652/679 rows=20/20 frames=0/0 queries=1/1 refresh=1/1 stats=0/0 storage=0/0 widgets=0/0` |
| `searchKey` | repaint | ok | `ms=9.887/32 bytes=738198/752000 api=865/887 rows=20/20 frames=17/17 queries=2/2 refresh=1/1 stats=0/0 storage=0/0 widgets=0/0` |
| `searchKeyNarrow` | repaint | ok | `ms=2.935/32 bytes=307743/314100 api=781/798 rows=20/20 frames=0/0 queries=1/1 refresh=1/1 stats=0/0 storage=0/0 widgets=0/0` |
| `searchSuggest` | frame | ok | `ms=0.034/32 bytes=2837/2900 api=0/0 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `historyLive` | repaint | ok | `ms=1.838/32 bytes=247622/253400 api=712/733 rows=20/20 frames=0/0 queries=0/0 refresh=1/1 stats=0/0 storage=1/1 widgets=0/0` |
| `historyBurst` | repaint | ok | `ms=1.977/32 bytes=252114/259100 api=715/738 rows=20/20 frames=0/0 queries=1/1 refresh=1/1 stats=0/0 storage=1/1 widgets=0/0` |
| `settingsChanged` | repaint | ok | `ms=1.659/32 bytes=231423/237100 api=711/730 rows=20/20 frames=0/0 queries=0/0 refresh=1/1 stats=0/0 storage=0/0 widgets=0/0` |
| `insightsBuild` | step | ok | `ms=2.052/10 bytes=613920/826100 api=777/957 rows=0/0 steps=14/14 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `insightsFirstDraw` | open | ok | `ms=10.927/100 bytes=8070753/8230700 api=1643/1675 rows=0/0 frames=502/502 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `insightsRedraw` | repaint | ok | `ms=3.856/32 bytes=822970/831900 api=275/278 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `insightsFilter` | repaint | ok | `ms=5.787/32 bytes=12744/12900 api=3/5 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=1/1 storage=0/0 widgets=0/0` |
| `insightsLive` | repaint | ok | `ms=0.203/32 bytes=24170/24600 api=17/20 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `windowUnfold` | transition | ok | `ms=0.183/32 bytes=15005/15400 api=0/0 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmSessionsFirstOpen` | open | ok | `ms=1.905/100 bytes=512884/522500 api=128/135 rows=0/0 frames=30/31 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `testStart` | open | ok | `ms=28.006/100 bytes=9839933/9928400 api=3396/3470 rows=20/20 frames=392/399 queries=2/2 refresh=2/2 stats=1/1 storage=2/2 widgets=0/0` |
| `testEnd` | transition | ok | `ms=3.209/32 bytes=316368/321500 api=791/831 rows=20/20 frames=0/0 queries=0/0 refresh=1/1 stats=1/1 storage=1/1 widgets=0/0` |
| `windowFold` | transition | ok | `ms=0.612/32 bytes=13760/14100 api=0/0 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `rowMenuFirstOpen` | open | ok | `ms=0.351/100 bytes=95019/96300 api=48/49 rows=0/0 frames=6/7 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `exportFirstOpen` | open | ok | `ms=0.670/100 bytes=193876/197600 api=35/36 rows=0/0 frames=12/13 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `exportAllGather` | step | ok | `ms=3.134/10 bytes=58371072/59658200 api=222/227 rows=0/0 steps=21/21 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `exportAllWrite` | step | ok | `ms=10.079/32 bytes=94815755/99448300 api=41353/42200 rows=0/0 steps=668/668 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `holdingsRefresh` | repaint | ok | `ms=1.903/32 bytes=261649/267700 api=854/872 rows=0/0 bound=32/32 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmPanelShow` | open | ok | `ms=0.088/100 bytes=3680/3900 api=20/29 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsFirstOpen` | open | ok | `ms=2.027/100 bytes=867821/928400 api=171/182 rows=0/0 frames=38/46 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabItems` | transition | ok | `ms=0.564/32 bytes=67623/72500 api=40/41 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabMoney` | transition | ok | `ms=0.732/32 bytes=218035/230400 api=54/56 rows=0/0 frames=10/11 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabCurrencies` | transition | ok | `ms=0.643/32 bytes=138977/143800 api=32/33 rows=0/0 frames=8/9 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabCosts` | transition | ok | `ms=0.683/32 bytes=177833/190000 api=51/53 rows=0/0 frames=9/10 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabActivity` | transition | ok | `ms=1.392/32 bytes=551782/562400 api=170/174 rows=0/0 frames=22/23 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabKills` | transition | ok | `ms=1.471/32 bytes=707377/842900 api=157/161 rows=0/0 frames=29/30 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabLog` | transition | ok | `ms=2.256/32 bytes=1152432/1297300 api=295/301 rows=0/0 frames=29/30 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabAgain` | transition | ok | `ms=0.798/32 bytes=107930/113400 api=96/98 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmSummaryFirstOpen` | open | ok | `ms=2.299/100 bytes=1309138/1315900 api=400/407 rows=0/0 frames=55/56 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmOfferFirstOpen` | open | ok | `ms=0.512/100 bytes=185205/193500 api=26/27 rows=0/0 frames=11/12 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmTestStart` | transition | ok | `ms=3.053/32 bytes=466014/962900 api=351/457 rows=0/0 frames=0/9 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmTestEnd` | transition | ok | `ms=0.247/32 bytes=24430/25200 api=72/90 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `settingsGeneralFirstOpen` | open | ok | `ms=0.774/100 bytes=495480/499900 api=14/15 rows=0/0 frames=11/12 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=25/26` |
| `settingsGeneralCapture` | transition | ok | `ms=0.645/32 bytes=484220/496600 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=43/44` |
| `settingsGeneralFilters` | transition | ok | `ms=0.708/32 bytes=257640/275900 api=7/8 rows=0/0 frames=3/4 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=13/14` |
| `settingsGeneralAHprice` | transition | ok | `ms=4.845/32 bytes=1992511/2028500 api=60/61 rows=0/0 frames=47/48 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=20/21` |
| `settingsGeneralInterface` | transition | ok | `ms=0.700/32 bytes=369424/541600 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=30/33` |
| `settingsGeneralHistory` | transition | ok | `ms=0.458/32 bytes=136581/139300 api=3/4 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=7/7` |
| `settingsGeneralWindow` | transition | ok | `ms=0.349/32 bytes=142750/145700 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=8/8` |
| `settingsGeneralAppearance` | transition | ok | `ms=0.762/32 bytes=527280/540000 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=48/49` |
| `settingsGeneralKeybindings` | transition | ok | `ms=0.606/32 bytes=290152/354500 api=14/14 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=24/24` |
| `settingsTooltipFirstOpen` | open | ok | `ms=0.552/100 bytes=362411/414900 api=5/6 rows=0/0 frames=3/4 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=30/30` |
| `settingsTooltipContainers` | transition | ok | `ms=3.321/32 bytes=1383383/1406700 api=34/35 rows=0/0 frames=26/27 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=61/63` |
| `settingsToastsFirstOpen` | open | ok | `ms=0.966/100 bytes=554998/562900 api=10/11 rows=0/0 frames=8/9 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=37/38` |
| `settingsToastsPresets` | transition | ok | `ms=1.453/32 bytes=453220/455000 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=16/17` |
| `settingsToastsLayout` | transition | ok | `ms=4.414/32 bytes=1705043/1935500 api=116/138 rows=0/0 frames=32/57 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=62/64` |
| `settingsToastsStyle` | transition | ok | `ms=1.829/32 bytes=1224974/1324900 api=20/21 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=111/114` |
| `settingsToastsMotion` | transition | ok | `ms=0.775/32 bytes=256784/260700 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=20/21` |
| `settingsToastsCountdown` | transition | ok | `ms=0.859/32 bytes=504503/511200 api=4/5 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=47/48` |
| `settingsToastsBehavior` | transition | ok | `ms=1.397/32 bytes=967509/986900 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=95/97` |
| `settingsFarmFirstOpen` | open | ok | `ms=0.644/100 bytes=355968/364200 api=6/6 rows=0/0 frames=4/4 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=27/28` |
| `settingsFarmAutostart` | transition | ok | `ms=0.979/32 bytes=544905/546100 api=1/2 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=55/55` |
| `settingsFarmActivity` | transition | ok | `ms=0.467/32 bytes=323091/329600 api=1/2 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=31/32` |
| `settingsGoldFirstOpen` | open | ok | `ms=0.521/100 bytes=243248/248200 api=4/5 rows=0/0 frames=2/2 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=20/21` |
| `reportHoldings` | frame | ok | `ms=0.889/32 bytes=312821/320000 api=158/162 rows=0/0 frames=17/18 lines=12/13 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `reportList` | frame | ok | `ms=1.741/32 bytes=262320/267600 api=0/0 rows=0/0 frames=0/0 lines=450/459 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `reportDiagnostics` | frame | ok | `ms=20.263/32 bytes=266759/272100 api=125/130 rows=0/0 frames=0/0 lines=117/118 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `simStart` | transition | ok | `ms=3.769/32 bytes=877325/911300 api=257/276 rows=0/0 frames=38/39 queries=1/1 refresh=2/2 stats=1/1 storage=2/2 widgets=0/0` |
| `tabGoldSummary` | transition | ok | `ms=9.908/32 bytes=4093622/4195300 api=1426/1460 rows=0/0 frames=42/42 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `tabGoldIncome` | transition | ok | `ms=12.392/32 bytes=1045066/1096600 api=564/638 rows=0/0 frames=26/26 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `tabGoldHistory` | transition | ok | `ms=17.035/32 bytes=1976705/2033600 api=2665/2692 rows=0/0 frames=21/21 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `tabGoldInsights` | transition | ok | `ms=6.695/32 bytes=3463824/3862800 api=1014/1243 rows=0/0 frames=238/245 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `tabAgainGoldSummary` | transition | ok | `ms=8.370/32 bytes=1679854/1731500 api=823/846 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `tabAgainGoldIncome` | transition | ok | `ms=17.577/32 bytes=1570069/1624700 api=328/337 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `tabAgainGoldHistory` | transition | ok | `ms=14.278/32 bytes=2362135/2422000 api=189/237 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `tabAgainGoldInsights` | transition | ok | `ms=9.131/32 bytes=1867573/1955300 api=454/598 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `goldTooltip` | frame | ok | `ms=9.796/32 bytes=1512214/1538600 api=534/547 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `goldHoverFirst` | transition | ok | `ms=5.047/32 bytes=1116899/1443900 api=443/452 rows=0/0 frames=5/5 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `goldHover` | frame | ok | `ms=11.247/32 bytes=1732163/1743600 api=612/625 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `goldBrokerRefresh` | frame | ok | `ms=6.787/32 bytes=1337220/1366100 api=8/10 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmAutoStart200` | frame | ok | `ms=2.409/10 bytes=83706/237300 api=52/85 rows=0/0 frames=0/9 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmTrimLogin600` | frame | ok | `ms=0.835/10 bytes=52772/53900 api=5/7 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |

`perf` never fails a run and never blocks a commit — it is recorded, read and compared, not
thresholded (`performance-§9`). It does gate the **tag** (`automated-tests-§3`).

## Complexity watch list

Current as of [`20270102-030623`](20270102-030623/) — **this run's measurement, not its diff.** Max CCN **15** across 16591
functions, **0** of them warned on; 31 file(s) in the 1000–1500 band and 0 over the 1500 cap
(`layout-§1`).

Every row below is generated from this run's own `lizard` output. **The `Disposition` column is
the one authored cell in this file** (`automated-tests-§4`, *the one boundary*): it is carried
forward verbatim while its entry is unchanged, and left **blank** when the entry is new — a blank
cell is this file saying something crossed and nobody has ruled on it yet.

### Functions `lizard` warned on

| Function | CCN | Location | Disposition |
|---|---|---|---|

None.

### Files by `layout-§1` band

| Band | File | LOC | Disposition |
|---|---|---|---|
| 1000–1500 (on notice) | `core/Compat.lua` | 1126 | **Accepted (2026-10-31).** New in the band: 1001 lines, but 673 NLOC over 83 functions ([`complexity.txt`](20261031-202125/complexity.txt)). It is the compat firewall, small commented shims one API at a time, so the length is the API surface rather than tangle, and keeping every client read in one file is the point (`docs/ARCHITECTURE.md`, H1). On notice, the compliant state under `layout-§1`. Re-check at 1200 lines; the seam then is the Holdings and Ledger capture reads (from `-- ── Holdings reads`). **Peeled (#34 M1.6, 2026-11-27).** The 1200 re-check fired: #34's holdings-tooltip block took the file to 1326 (the family to 1602). The block is one topic, so it moved verbatim to `core/CompatTooltip.lua` (277 lines), loaded straight after `core/CompatClient.lua` and above `core/SimSeam.lua`, leaving 1105 (compat, "When to split"). Re-check at 1200 lines; the seam is unchanged. **Peeled again (M2.5, 2026-11-28).** The 1200 re-check fired: M2's reputation and appearance reads took the file to 1318. The block is one topic, so it moved verbatim to `core/CompatProgress.lua` (the legacy-filter fix landed there after the move), loaded straight after `core/CompatTooltip.lua` and above `core/SimSeam.lua`, leaving 1106 (compat, "When to split"). Re-check at 1200 lines; the seam is unchanged. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1200 lines. |
| 1000–1500 (on notice) | `core/Database.lua` | 1063 | **Accepted (2026-12-26). Newly crossed.** 1047 lines, 677 NLOC over 79 functions at an average CCN of 4.8 ([`complexity.txt`](20261226-122922/complexity.txt)), crossed by PL-R's store revisions and ranged list walks (899 → 1040 since 2.1.0) and the release run's `walkBounds` peel. Denser than the addon's average CCN of 2.3: the filter compile and match helpers, so read the next re-check for density, not only length. On notice, the compliant state under `layout-§1`. Re-check at 1200 lines; the seam then is the filter compile and match block (`compileFilter` and the `match*` helpers). |
| 1000–1500 (on notice) | `modules/Browser.lua` | 1432 | **Peeled (`LH-18`, 2026-10-07).** The 1400 re-check fired (1416 after the 2026-10-07 review, review F-002 / LH-R-02). The widget kit proper had already left: the dropdowns are `LibKa0s-Widgets-1.0`'s (through `core/WidgetsSetup.lua`) and the bar's construction is `modules/BrowserFilterBar.lua`. What remained of it, the dropdown-option kit — `qualityColor`, the Bound labels and order, `dataset`, `withAll` and the seven option builders (`B._options`) — moved verbatim to `modules/BrowserWidgets.lua` (209 lines), loaded directly before it. What remains is the window shell: frame, skin, tabs, per-tab views, the footer, master chrome and visibility. `LH-37` (`docs/audits/2026-08-05/02_DEVIATIONS.md`) stays the finding of record for its size; a file in the 1000–1500 band is the **compliant** state under `layout-§1`, so there is no deviation ID. Re-check at 1400 lines; the next seam is the per-tab view layer (`CaptureView` / `ApplyView` / `resolveInto` and the `live` park). **Tracked deviation (`layout-§1`, `modules/Browser.lua`, `docs/ARCHITECTURE.md` → Documented deviations, 2026-10-31).** 14 lines from the re-check: both seams write the file-local `frame`, `lastTab` and `switching`, so a pure move is unsafe. **Re-check fired (2026-12-17).** 1457 at the 2.1.0 release run, past the 1400 re-check and 43 under the cap, grown by the fold, the fade and the locked-grip footer. The tracked deviation stands; the per-tab view layer is still the seam, and it is owed before the next window change. **At the cap (2026-12-26).** 1500 at the 2.2.0 release run: the release's complexity peel of `B:OnSettingsChanged` (CCN 18) into `chromeFarm` and `reapplyShownFilter` took it from 1494 to the cap, with its comments trimmed to fit. No line is left: the per-tab view layer peel is owed before any further change to this file. |
| 1000–1500 (on notice) | `modules/BrowserTable.lua` | 1311 | **Peeled (`LH-08`, 2026-10-07).** The 1300 re-check fired (1476 at the 2026-10-07 review, 24 under the cap: review F-002), and the display-list layer — `SortRecords`, `SetSort`, `SetGroupBy`, `ToggleCollapse`, `GroupRecords` with `GROUP_OF` / `groupOf` / `GROUP_PREFIX`, `CurrentRecords`, `BuildDisplayList`, `SetFilter`, `OrderedFilteredRecords` — moved verbatim to `modules/BrowserTableGroup.lua` (227 lines), loaded directly after it. What remains is the column model, the pooled rows and header, the row menu and the test-mode dataset. 1272 after the peel, 1302 at this run: `LH-14` split `holderMoves` and `SetTestMode` into named helpers (941 NLOC over 109 functions, [`complexity.txt`](20261007-215451/complexity.txt)). Re-check at 1400 lines; the next seam is the test-mode dataset (`BuildTestData` and its `test*` helpers). **Peeled again (`FX-LH-SIZE`, 2026-10-31).** The 1400 re-check fired (1407 at `20261031-202125`), and the test-mode dataset (`BuildTestData`, `TestSample` and the `test*` helpers) moved verbatim to `modules/BrowserTableTestData.lua`, leaving 1127 lines. Re-check at 1400 lines; the next seam is the row context menu (from `-- ── Row context menu`). |
| 1000–1500 (on notice) | `modules/Farm.lua` | 1341 | **Accepted (2026-12-17). Newly crossed.** 1054 lines, 775 NLOC over 111 functions at an average CCN of 3.7 ([`complexity.txt`](20261217-223931/complexity.txt)), crossed by the Kills tab (`LH-FK`, 962 → 1045) and #58's fish count. The farm session model and its reads, many small functions, so the length is the surface rather than tangle. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. **Re-check fired (2027-01-01).** 1341 at the 2.3.0 release run, past the 1300 re-check: automatic farm sessions (#61) took it from 1054, now 960 NLOC over 142 functions at an average CCN of 3.6 ([`complexity.txt`](20270101-105534/complexity.txt)). Third release run in the band (2.1.0, 2.2.0, 2.3.0), so *Accepted* no longer carries it (anti-pattern #53). Peel next, before the next farm change: the verbs block (from `-- ── the verbs`) into its own module. Split it at 1450 lines at the latest. |
| 1000–1500 (on notice) | `modules/FarmDetails.lua` | 1451 | **Accepted (2026-12-09).** New in the band: 1023 NLOC over 222 functions at an average CCN of 2.7 ([`complexity.txt`](20261209-212624/complexity.txt)). Many small functions, so the length is the window's surface rather than tangle. On notice, the compliant state under `layout-§1`. Re-check at 1400 lines. **Re-check fired (2026-12-17).** 1495 at the 2.1.0 release run, past the 1400 re-check and 5 lines under the cap (1129 NLOC over 239 functions, average CCN 2.8), grown by the Kills tab (`LH-FK`), the fold (`MIN-LH`) and the fade (`FF-2`). Peel next, before any further Details change: the Kills tab into its own module. Still 1497 at the 2.2.0 release run (2026-12-26); the peel stays owed. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). 1451 lines, already past the 1400 above, so split it at 1480 at the latest. |
| 1000–1500 (on notice) | `modules/Reconciler.lua` | 1236 | **Accepted (2026-12-17). Newly crossed.** 1006 lines, 701 NLOC over 84 functions at an average CCN of 4.9 ([`complexity.txt`](20261217-223931/complexity.txt)), crossed by R8B-LH3's ammunition rule (997 → 1006). Denser than the addon's average CCN of 2.3: it is the bag-diff attribution, so read the next re-check for density, not only length. On notice, the compliant state under `layout-§1`. Re-check at 1200 lines. **Re-check fired (2027-01-01).** 1236 at the 2.3.0 release run, past the 1200 re-check: the gold record and the warband zero rules (LH-03, LH-04) and the scan's debug lines took it from 1006, now 870 NLOC over 107 functions at an average CCN of 5.0 ([`complexity.txt`](20270101-105534/complexity.txt)), hardly denser than before. Third release run in the band (2.1.0, 2.2.0, 2.3.0), so *Accepted* no longer carries it (anti-pattern #53). Peel next: the currency deltas and account transfers block (from `-- ── Currency deltas and account transfers`) into its own module. Split it at 1400 lines at the latest. |
| 1000–1500 (on notice) | `modules/ToastContent.lua` | 1246 | **Accepted (2026-12-09).** New in the band: 850 NLOC over 136 functions at an average CCN of 4.6 ([`complexity.txt`](20261209-212624/complexity.txt)). Denser than the addon's average CCN of 2.3: it is the per-kind payload formatting, so read the next re-check for density, not only length. On notice, the compliant state under `layout-§1`. Re-check at 1350 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1350 lines. |
| 1000–1500 (on notice) | `modules/ToastLayout.lua` | 1280 | **Accepted (2026-12-09).** New in the band: 903 NLOC over 81 functions at an average CCN of 5.6 ([`complexity.txt`](20261209-212624/complexity.txt)). The densest authored file in the band (8.6 NLOC and CCN 5.6 per function): layout arithmetic rather than branching, but the first candidate for a peel if it grows. On notice, the compliant state under `layout-§1`. Re-check at 1400 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1400 lines. |
| 1000–1500 (on notice) | `settings/PanelToastLayout.lua` | 1159 | **Accepted (2026-12-09).** New in the band: 852 NLOC over 157 functions at an average CCN of 2.8 ([`complexity.txt`](20261209-212624/complexity.txt)). Declarative rows with one small handler each, so the length is the settings surface. On notice, the compliant state under `layout-§1`. Re-check at 1350 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1350 lines. |
| 1000–1500 (on notice) | `settings/Schema.lua` | 1180 | **Accepted (2026-10-07).** New in the band: 1133 lines, but 561 NLOC over 107 functions at an average CCN of 2.8 ([`complexity.txt`](20261007-215451/complexity.txt)). It is the schema row table, which is declarative data with one small getter or setter per row, so its length is the settings surface, not tangle. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines; the seam then is the row table split by settings page. **Re-dispositioned (#34 M1.6, 2026-11-27).** The 1300 re-check fired at 1337: #34's five `settings.tooltip.*` rows, their options-ui-§21 dependency wording and `tooltipChanged`. Still declarative rows, one small handler each, so the length is the settings surface. Accepted at 1337; re-check at 1450, and peel along the same seam then. Recorded by hand in the review pass, not by a battery run. **Accepted ×3 (2026-12-17).** Third consecutive release run carrying *Accepted* (1.5.0, 2.0.0, 2.1.0): owed a fix or a tracked deviation ID (anti-pattern #53). **Accepted ×4 (2026-12-26).** Carried again at the 2.2.0 release run with neither: still owed. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1450 lines. |
| 1000–1500 (on notice) | `tests/test_attribution.lua` | 1073 | **Accepted (2026-12-09).** New in the band: 861 NLOC over 138 functions at an average CCN of 1.5 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_browser.lua` | 1352 | **Peel next (2026-10-07).** New in the band and the largest authored file: 1459 lines, 41 under the cap, 1144 NLOC over 209 functions ([`complexity.txt`](20261007-215451/complexity.txt)). It already turned cases away: `LH-14` put its Character-option pins in `tests/test_widgets.lua` because adding them here would have crossed 1500. A test file has no runtime cost, but the next Browser change has no room, so it is peeled before it grows again. Seam: the timeline-ledger sections (P3 per-tab filters onward, from line 1020) into their own suite, the way `test_slash_degraded.lua` came out of `test_slash.lua`. Re-check at 1480 lines at the latest. **Peeled (`FX-LH-SIZE`, 2026-10-31).** The timeline-ledger sections moved verbatim to `tests/test_browser_filterbar.lua`, leaving 1018 lines. Re-check at 1300 lines; the next seam is the Master controls cases (from `-- ── Master controls`). **Re-check fired (2026-12-09).** 1437 at this run, past the 1300 re-check and 63 under the cap: Peel next, along the Master controls seam. **Peeled (AT-2, SF 2026-12-10).** The Master controls cases moved verbatim to `tests/test_browser_master.lua` (202 lines), which runs just before this suite, leaving 1259. Re-check at 1350 lines; the next seam is the title-bar and lock-mark cases (from `-- ── The title-bar marks`). |
| 1000–1500 (on notice) | `tests/test_browsertable.lua` | 1310 | **Accepted (2026-10-07).** New in the band: 1392 lines, 1130 NLOC over 149 functions ([`complexity.txt`](20261007-215451/complexity.txt)), grown by `LH-14`'s characterization cases. Its cases are grouped by concern under section rules. Re-check at 1450 lines; the seam then is the Test mode section (from `-- ── Test mode`) into its own suite. **Accepted ×3 (2026-12-17).** Third consecutive release run carrying *Accepted* (1.5.0, 2.0.0, 2.1.0): owed a fix or a tracked deviation ID (anti-pattern #53). **Accepted ×4 (2026-12-26).** Carried again at the 2.2.0 release run with neither: still owed. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1450 lines. |
| 1000–1500 (on notice) | `tests/test_compat.lua` | 1107 | **Accepted (2026-12-09).** New in the band: 918 NLOC over 193 functions at an average CCN of 1.3 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_database.lua` | 1321 | **Accepted (2026-10-07).** New in the band: 1157 lines, 980 NLOC over 114 functions ([`complexity.txt`](20261007-215451/complexity.txt)), grown with the timeline ledger's migration and query cases and `LH-09`'s characterization pins. A test file has no runtime cost and its cases are grouped by concern. Re-check at 1300 lines, and peel the v13 migration cases into their own suite then. **Accepted ×3 (2026-12-17).** Third consecutive release run carrying *Accepted* (1.5.0, 2.0.0, 2.1.0): owed a fix or a tracked deviation ID (anti-pattern #53). **Accepted ×4 (2026-12-26).** Carried again at the 2.2.0 release run with neither: still owed. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). 1321 lines, already past the 1300 above, so split it at 1480 at the latest. |
| 1000–1500 (on notice) | `tests/test_debug_coverage.lua` | 1087 | **Accepted (2027-01-01). Newly crossed.** 1087 lines, 905 NLOC over 175 functions at an average CCN of 1.6 ([`complexity.txt`](20270101-105534/complexity.txt)), crossed by the debug coverage passes of 2026-12-31 (590 → 1087 since 2.2.0). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines; the seam then is the 2026-12-31 rows (from `-- ── the 2026-12-31 rows`). |
| 1000–1500 (on notice) | `tests/test_disabled.lua` | 1308 | **Accepted (2026-12-09).** New in the band: 886 NLOC over 108 functions at an average CCN of 2.0 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1400 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1400 lines. |
| 1000–1500 (on notice) | `tests/test_farm_auto.lua` | 1152 | **Accepted (2027-01-01). Newly crossed.** 1152 lines, 1012 NLOC over 202 functions at an average CCN of 1.6 ([`complexity.txt`](20270101-105534/complexity.txt)), a new suite since 2.2.0 for automatic farm sessions (#61). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines; the seam then is the instance cases (from `-- ── instances`). |
| 1000–1500 (on notice) | `tests/test_farm_details.lua` | 1250 | **Accepted (2026-12-09).** New in the band: 966 NLOC over 142 functions at an average CCN of 1.5 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_farm_panel.lua` | 1299 | **Accepted (2026-12-09).** New in the band: 1037 NLOC over 195 functions at an average CCN of 1.3 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1350 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1350 lines. |
| 1000–1500 (on notice) | `tests/test_farm_tab.lua` | 1264 | **Accepted (2026-12-09).** New in the band: 929 NLOC over 170 functions at an average CCN of 1.4 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_holdingstab.lua` | 1013 | **Accepted (2026-12-17). Newly crossed.** 1012 lines, 872 NLOC over 137 functions at an average CCN of 2.0 ([`complexity.txt`](20261217-223931/complexity.txt)), crossed by #55's Open in Loot History cases and #56's Holdings layout cases (741 → 1012). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. **Accepted ×3 (2027-01-01).** Third consecutive release run carrying *Accepted* (2.1.0, 2.2.0, 2.3.0), at 1013 lines: owed a fix or a tracked deviation ID (anti-pattern #53). The fix is small: the cases from `-- ── Open in Loot History` on into their own suite. |
| 1000–1500 (on notice) | `tests/test_libka0s_releases.lua` | 1407 | **Accepted (2026-12-10).** New in the band, crossed by the LibKa0s v1.130.1 re-vendor's release pin (`57c9e291`): one case per vendored tag, each a flat list of minor and kit-revision pins (the largest function CCN 4, [`complexity.txt`](20261210-032728/complexity.txt)), so the length is the tag count, not tangle. A test file has no runtime cost. Re-check at 1300 lines; the seam then is the oldest tags' cases into their own suite, the way this file came out of `tests/test_libka0s.lua`. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). 1407 lines, already past the 1300 above, so split it at 1480 at the latest. |
| 1000–1500 (on notice) | `tests/test_panel.lua` | 1141 | **Accepted (2026-10-31).** Back in the band: it held *Accepted* at [`20260910-234511`](20260910-234511/), then sat below 1000 at [`20261009-191728`](20261009-191728/). 1080 lines, 750 NLOC over 73 functions ([`complexity.txt`](20261031-202125/complexity.txt)), one section per panel concern. A test file has no runtime cost. Re-check at 1300 lines; the seam then is the AH price tab cases (from `-- ── the AH price tab`). **Re-check fired (2026-12-09).** 1344 at this run, past the 1300 re-check: Peel next, along the AH price tab seam. **Peeled (AT-2, SF 2026-12-10).** The AH price tab cases and the two AH cases at the file's foot moved verbatim to `tests/test_panel_ahtab.lua` (266 lines), leaving 1097. Re-check at 1300 lines; the next seam is the Farm page cases (from `-- ── the Farm page`). **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_panel_toast_layout.lua` | 1311 | **Accepted (2026-12-09).** New in the band: 1085 NLOC over 213 functions at an average CCN of 1.5 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1400 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1400 lines. |
| 1000–1500 (on notice) | `tests/test_reconciler_rows.lua` | 1132 | **Accepted (2027-01-01). Newly crossed.** 1132 lines, 963 NLOC over 100 functions at an average CCN of 1.6 ([`complexity.txt`](20270101-105534/complexity.txt)), crossed by LH-03's warband zero cases (969 → 1132 since 2.2.0). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines; the seam then is those cases (from `-- ── LH-03`). |
| 1000–1500 (on notice) | `tests/test_schema.lua` | 1027 | **Accepted (2026-12-09).** New in the band: 770 NLOC over 84 functions at an average CCN of 2.7 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_toast_content.lua` | 1137 | **Peel next (2026-12-09).** New in the band and the largest authored file: 1464 lines, 36 under the cap, 1268 NLOC over 319 functions ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost, but the next toast-content change has no room, so it is peeled before it grows again: split the per-kind payload sections into their own suite. Re-check at 1480 lines at the latest. **Peeled (AT-2, SF 2026-12-10).** #51's element review and #52's element changes moved verbatim to `tests/test_toast_elements.lua` (444 lines), leaving 1137. Re-check at 1350 lines; the next seam is the layout rendering cases (from `-- ── rendering from the layout`). |
| 1000–1500 (on notice) | `tests/test_toast_feed.lua` | 1366 | **Accepted (2026-12-09).** New in the band: 1174 NLOC over 234 functions at an average CCN of 1.6 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1450 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1450 lines. |
| 1000–1500 (on notice) | `tests/test_views.lua` | 1087 | **Accepted (2027-01-01). Newly crossed.** 1087 lines, 929 NLOC over 67 functions at an average CCN of 1.9 ([`complexity.txt`](20270101-105534/complexity.txt)), crossed by the cases for gold leaving History (962 → 1087 since 2.2.0). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines; the seam then is the v13 to v14 migration cases (from `-- ── Review Focus 3`). |

`lizard` counts every `and`/`or` short-circuit as a decision, so in Lua a run of
`t.k = rec.k or D.k` defaulting lines scores high with no visible branching at all: a large CCN
here usually means *this function defaults or guards a lot of fields* rather than *this function
is tangled*, and the two want different fixes (`performance-§10`).

