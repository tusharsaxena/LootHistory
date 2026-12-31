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

**3579 cases** — 3575 passed, 0 failed, 4 skipped. The generated inventory
[`20261226-122922/test-cases.md`](20261226-122922/test-cases.md) is the authority on which cases existed at this run;
`docs/test-cases.md` is that same list at HEAD.

Unchanged from the previous run at 3579 cases.

**4 case(s) reported a `skip`.** A skip is counted in the total and never in `passed`, and at
the release gate it is NOT EVALUATED rather than passed (`automated-tests-§3`).

## Lint

**0 warnings / 0 errors over 281 files** (`luacheck .`).

Read that figure with its scope attached: `.luacheckrc` excludes 5 path(s) from it — `libs/`, `docs/audits/`, `docs/reviews/`, `_dev/`, `tests/_kit/` —
so nothing under them is in the count above. A `0/0` that never moves is partly a statement about
what was never looked at, which is why the exclusions are NAMED here on every run rather than left
to whoever thinks to open `.luacheckrc`.

## Perf

**14 scenarios** from `tests/perf.lua`; the measurements are in
[`20261226-122922/perf.json`](20261226-122922/perf.json).

| `scenario` | `iters` | `ms/iter` | `scans/iter` | `bytes/iter` |
|---|---|---|---|---|
| `lootDroppedBracketed` | 2000 | 0.00503 | 0.00 | 0.0 |
| `lootDroppedBare` | 2000 | 0.00371 | 0.00 | 0.0 |
| `lootDroppedToasted` | 2000 | 0.33169 | 0.00 | 21181.3 |
| `combatBagUpdate` | 5000 | 0.00059 | 0.00 | 0.0 |
| `reconcileCleanBags` | 200 | 0.21127 | 1.00 | 118120.0 |
| `tallyItemCold` | 1000 | 0.44249 | 0.00 | 102920.0 |
| `tallyItemWarm` | 1000 | 0.30625 | 0.00 | 0.0 |
| `tooltipBlockReplay` | 1000 | 0.86206 | 0.00 | 0.0 |
| `repUnchanged` | 2000 | 0.00352 | 0.00 | 0.0 |
| `toastMerge200` | 200 | 0.26646 | 0.00 | 19770.1 |
| `toastContent200` | 200 | 0.03140 | 0.00 | 56.4 |
| `farmGain` | 1000 | 0.01126 | 0.00 | 350.8 |
| `auctionGather` | 1000 | 0.00077 | 0.00 | 0.0 |
| `auctionGatherPriced` | 1000 | 0.00107 | 0.00 | 208.0 |

**Frame budgets: 75 of 75 checks within budget** (`performance-§13`; the kit's
`perf_budget.lua`: ms against the budget times the machine factor, the other figures against
their ceilings).

| Check | Kind | Result | Figures |
|---|---|---|---|
| `browserWarm` | step | ok | `ms=1.675/10 bytes=460726/472100 api=0/0 rows=0/0 steps=30/30 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `windowFirstOpen` | open | ok | `ms=11.522/100 bytes=5929184/6080800 api=2539/2607 rows=40/40 frames=137/143 queries=0/0 refresh=3/3 stats=0/0 storage=2/2 widgets=0/0` |
| `windowReopen` | open | ok | `ms=2.727/100 bytes=299783/304500 api=749/767 rows=20/20 frames=0/0 queries=0/0 refresh=1/1 stats=0/0 storage=1/1 widgets=0/0` |
| `historyScrollBind` | frame | ok | `ms=2.284/32 bytes=226551/231100 api=695/713 rows=20/20 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `tabInsights` | transition | ok | `ms=6.745/32 bytes=1123269/1149000 api=315/322 rows=0/0 frames=46/46 queries=0/0 refresh=0/0 stats=1/1 storage=1/1 widgets=0/0` |
| `tabTimeline` | transition | ok | `ms=3.528/32 bytes=451403/459200 api=840/858 rows=0/0 frames=10/10 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabHoldings` | transition | ok | `ms=14.463/32 bytes=4824333/4911700 api=2846/2894 rows=0/0 frames=47/47 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabFarm` | transition | ok | `ms=6.357/32 bytes=267485/273300 api=142/146 rows=0/0 frames=12/12 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabFarmInsights` | transition | ok | `ms=1.905/32 bytes=605582/617800 api=231/236 rows=0/0 frames=33/33 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabHistory` | transition | ok | `ms=2.270/32 bytes=307577/312400 api=753/773 rows=20/20 frames=0/0 queries=0/0 refresh=1/1 stats=0/0 storage=1/1 widgets=0/0` |
| `tabAgainInsights` | transition | ok | `ms=1.091/32 bytes=72150/74500 api=56/60 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabAgainTimeline` | transition | ok | `ms=2.080/32 bytes=189565/193500 api=432/441 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabAgainHoldings` | transition | ok | `ms=7.722/32 bytes=337370/343700 api=916/932 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabAgainFarm` | transition | ok | `ms=6.494/32 bytes=94251/97200 api=90/95 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabAgainFarmInsights` | transition | ok | `ms=0.790/32 bytes=91303/94200 api=86/91 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `tabAgainHistory` | transition | ok | `ms=2.478/32 bytes=296606/301700 api=751/770 rows=20/20 frames=0/0 queries=0/0 refresh=1/1 stats=0/0 storage=1/1 widgets=0/0` |
| `historySort` | repaint | ok | `ms=11.622/32 bytes=389049/396800 api=702/717 rows=20/20 frames=0/0 queries=1/1 refresh=1/1 stats=0/0 storage=0/0 widgets=0/0` |
| `historyGroup` | repaint | ok | `ms=8.795/32 bytes=380121/387700 api=652/679 rows=20/20 frames=0/0 queries=1/1 refresh=1/1 stats=0/0 storage=0/0 widgets=0/0` |
| `searchKey` | repaint | ok | `ms=8.918/32 bytes=738423/752000 api=866/887 rows=20/20 frames=17/17 queries=2/2 refresh=1/1 stats=0/0 storage=0/0 widgets=0/0` |
| `searchKeyNarrow` | repaint | ok | `ms=3.223/32 bytes=307933/314100 api=783/798 rows=20/20 frames=0/0 queries=1/1 refresh=1/1 stats=0/0 storage=0/0 widgets=0/0` |
| `searchSuggest` | frame | ok | `ms=0.204/32 bytes=2592/2600 api=0/0 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `historyLive` | repaint | ok | `ms=2.051/32 bytes=248396/253400 api=712/733 rows=20/20 frames=0/0 queries=0/0 refresh=1/1 stats=0/0 storage=1/1 widgets=0/0` |
| `historyBurst` | repaint | ok | `ms=1.992/32 bytes=254040/259100 api=717/738 rows=20/20 frames=0/0 queries=1/1 refresh=1/1 stats=0/0 storage=1/1 widgets=0/0` |
| `settingsChanged` | repaint | ok | `ms=1.460/32 bytes=232437/237100 api=711/730 rows=20/20 frames=0/0 queries=0/0 refresh=1/1 stats=0/0 storage=0/0 widgets=0/0` |
| `insightsBuild` | step | ok | `ms=0.951/10 bytes=621848/826100 api=790/957 rows=0/0 steps=14/14 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `insightsFilter` | repaint | ok | `ms=4.132/32 bytes=12245/12400 api=3/5 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=1/1 storage=0/0 widgets=0/0` |
| `insightsLive` | repaint | ok | `ms=0.175/32 bytes=23686/24000 api=17/20 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=0/0` |
| `windowUnfold` | transition | ok | `ms=0.091/32 bytes=10148/10200 api=0/0 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `testStart` | open | ok | `ms=24.824/100 bytes=9178947/9349100 api=3335/3397 rows=20/20 frames=412/412 queries=2/2 refresh=2/2 stats=1/1 storage=2/2 widgets=0/0` |
| `testEnd` | transition | ok | `ms=2.978/32 bytes=305736/311700 api=791/831 rows=20/20 frames=0/0 queries=0/0 refresh=1/1 stats=1/1 storage=1/1 widgets=0/0` |
| `windowFold` | transition | ok | `ms=0.400/32 bytes=8943/9200 api=0/0 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `rowMenuFirstOpen` | open | ok | `ms=0.536/100 bytes=95002/96300 api=48/49 rows=0/0 frames=6/7 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `exportFirstOpen` | open | ok | `ms=0.744/100 bytes=189003/192800 api=35/36 rows=0/0 frames=12/13 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `exportAllGather` | step | ok | `ms=3.525/10 bytes=58371072/59658200 api=222/227 rows=0/0 steps=21/21 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `exportAllWrite` | step | ok | `ms=8.780/32 bytes=94814995/99448300 api=41353/42200 rows=0/0 steps=668/668 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `holdingsRefresh` | repaint | ok | `ms=2.524/32 bytes=261597/267700 api=854/872 rows=0/0 bound=32/32 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmPanelShow` | open | ok | `ms=0.124/100 bytes=3784/3900 api=22/29 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmSessionsFirstOpen` | open | ok | `ms=0.165/100 bytes=8649/519600 api=44/135 rows=0/0 frames=0/31 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsFirstOpen` | open | ok | `ms=3.321/100 bytes=866396/928400 api=171/182 rows=0/0 frames=38/46 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabItems` | transition | ok | `ms=0.732/32 bytes=66768/72500 api=40/41 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabMoney` | transition | ok | `ms=0.847/32 bytes=216638/224000 api=54/56 rows=0/0 frames=10/11 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabCurrencies` | transition | ok | `ms=0.722/32 bytes=137693/143800 api=32/33 rows=0/0 frames=8/9 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabCosts` | transition | ok | `ms=0.742/32 bytes=177120/183800 api=51/53 rows=0/0 frames=9/10 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabActivity` | transition | ok | `ms=1.355/32 bytes=551138/562400 api=170/174 rows=0/0 frames=22/23 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabKills` | transition | ok | `ms=2.436/32 bytes=706553/842900 api=157/161 rows=0/0 frames=29/30 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabLog` | transition | ok | `ms=2.853/32 bytes=1148797/1297300 api=295/301 rows=0/0 frames=29/30 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmDetailsTabAgain` | transition | ok | `ms=1.289/32 bytes=106983/113400 api=96/98 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmSummaryFirstOpen` | open | ok | `ms=2.744/100 bytes=1295675/1315900 api=399/407 rows=0/0 frames=54/56 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmOfferFirstOpen` | open | ok | `ms=0.638/100 bytes=189685/193500 api=26/27 rows=0/0 frames=11/12 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmTestStart` | transition | ok | `ms=2.632/32 bytes=416036/962900 api=336/457 rows=0/0 frames=0/9 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `farmTestEnd` | transition | ok | `ms=0.513/32 bytes=19838/21300 api=72/90 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `settingsGeneralFirstOpen` | open | ok | `ms=0.972/100 bytes=492680/499900 api=14/15 rows=0/0 frames=11/12 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=25/26` |
| `settingsGeneralCapture` | transition | ok | `ms=1.130/32 bytes=480309/484500 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=43/44` |
| `settingsGeneralFilters` | transition | ok | `ms=0.581/32 bytes=257640/275900 api=7/8 rows=0/0 frames=3/4 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=13/14` |
| `settingsGeneralAHprice` | transition | ok | `ms=5.560/32 bytes=1992527/2028500 api=60/61 rows=0/0 frames=47/48 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=20/21` |
| `settingsGeneralInterface` | transition | ok | `ms=0.782/32 bytes=335792/342600 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=26/26` |
| `settingsGeneralHistory` | transition | ok | `ms=0.576/32 bytes=136357/136500 api=3/4 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=1/1 widgets=7/7` |
| `settingsGeneralWindow` | transition | ok | `ms=0.510/32 bytes=132150/134800 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=7/8` |
| `settingsGeneralAppearance` | transition | ok | `ms=1.069/32 bytes=527253/540000 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=48/49` |
| `settingsGeneralKeybindings` | transition | ok | `ms=0.602/32 bytes=308306/314500 api=12/13 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=20/21` |
| `settingsTooltipFirstOpen` | open | ok | `ms=0.655/100 bytes=352131/414900 api=5/6 rows=0/0 frames=3/4 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=29/30` |
| `settingsTooltipContainers` | transition | ok | `ms=5.057/32 bytes=1383143/1406700 api=34/35 rows=0/0 frames=26/27 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=61/63` |
| `settingsToastsFirstOpen` | open | ok | `ms=1.560/100 bytes=554998/562900 api=10/11 rows=0/0 frames=8/9 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=37/38` |
| `settingsToastsPresets` | transition | ok | `ms=1.560/32 bytes=453236/455000 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=16/17` |
| `settingsToastsLayout` | transition | ok | `ms=4.246/32 bytes=1702938/1935500 api=116/138 rows=0/0 frames=32/57 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=62/64` |
| `settingsToastsStyle` | transition | ok | `ms=2.218/32 bytes=1137294/1324900 api=20/21 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=111/114` |
| `settingsToastsMotion` | transition | ok | `ms=0.953/32 bytes=256784/260700 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=20/21` |
| `settingsToastsCountdown` | transition | ok | `ms=1.035/32 bytes=502343/511200 api=4/5 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=47/48` |
| `settingsToastsBehavior` | transition | ok | `ms=1.578/32 bytes=932893/950400 api=2/3 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=92/94` |
| `settingsFarmFirstOpen` | open | ok | `ms=0.749/100 bytes=425232/431600 api=5/6 rows=0/0 frames=3/4 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=37/38` |
| `settingsFarmActivity` | transition | ok | `ms=0.743/32 bytes=315155/319000 api=1/2 rows=0/0 frames=0/0 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=31/32` |
| `reportHoldings` | frame | ok | `ms=1.057/32 bytes=312174/320000 api=158/162 rows=0/0 frames=17/18 lines=12/13 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `reportList` | frame | ok | `ms=2.144/32 bytes=245936/250500 api=0/0 rows=0/0 frames=0/0 lines=417/425 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `reportDiagnostics` | frame | ok | `ms=14.505/32 bytes=238493/245300 api=116/121 rows=0/0 frames=0/0 lines=110/111 queries=0/0 refresh=0/0 stats=0/0 storage=0/0 widgets=0/0` |
| `simStart` | transition | ok | `ms=3.770/32 bytes=818333/829400 api=253/259 rows=0/0 frames=37/37 queries=1/1 refresh=2/2 stats=1/1 storage=2/2 widgets=0/0` |

`perf` never fails a run and never blocks a commit — it is recorded, read and compared, not
thresholded (`performance-§9`). It does gate the **tag** (`automated-tests-§3`).

## Complexity watch list

Current as of [`20261226-122922`](20261226-122922/) — **this run's measurement, not its diff.** Max CCN **15** across 14497
functions, **0** of them warned on; 27 file(s) in the 1000–1500 band and 0 over the 1500 cap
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
| 1000–1500 (on notice) | `core/Compat.lua` | 1112 | **Accepted (2026-10-31).** New in the band: 1001 lines, but 673 NLOC over 83 functions ([`complexity.txt`](20261031-202125/complexity.txt)). It is the compat firewall, small commented shims one API at a time, so the length is the API surface rather than tangle, and keeping every client read in one file is the point (`docs/ARCHITECTURE.md`, H1). On notice, the compliant state under `layout-§1`. Re-check at 1200 lines; the seam then is the Holdings and Ledger capture reads (from `-- ── Holdings reads`). **Peeled (#34 M1.6, 2026-11-27).** The 1200 re-check fired: #34's holdings-tooltip block took the file to 1326 (the family to 1602). The block is one topic, so it moved verbatim to `core/CompatTooltip.lua` (277 lines), loaded straight after `core/CompatClient.lua` and above `core/SimSeam.lua`, leaving 1105 (compat, "When to split"). Re-check at 1200 lines; the seam is unchanged. **Peeled again (M2.5, 2026-11-28).** The 1200 re-check fired: M2's reputation and appearance reads took the file to 1318. The block is one topic, so it moved verbatim to `core/CompatProgress.lua` (the legacy-filter fix landed there after the move), loaded straight after `core/CompatTooltip.lua` and above `core/SimSeam.lua`, leaving 1106 (compat, "When to split"). Re-check at 1200 lines; the seam is unchanged. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1200 lines. |
| 1000–1500 (on notice) | `core/Database.lua` | 1047 | **Accepted (2026-12-26). Newly crossed.** 1047 lines, 677 NLOC over 79 functions at an average CCN of 4.8 ([`complexity.txt`](20261226-122922/complexity.txt)), crossed by PL-R's store revisions and ranged list walks (899 → 1040 since 2.1.0) and the release run's `walkBounds` peel. Denser than the addon's average CCN of 2.3: the filter compile and match helpers, so read the next re-check for density, not only length. On notice, the compliant state under `layout-§1`. Re-check at 1200 lines; the seam then is the filter compile and match block (`compileFilter` and the `match*` helpers). |
| 1000–1500 (on notice) | `modules/Browser.lua` | 1500 | **Peeled (`LH-18`, 2026-10-07).** The 1400 re-check fired (1416 after the 2026-10-07 review, review F-002 / LH-R-02). The widget kit proper had already left: the dropdowns are `LibKa0s-Widgets-1.0`'s (through `core/WidgetsSetup.lua`) and the bar's construction is `modules/BrowserFilterBar.lua`. What remained of it, the dropdown-option kit — `qualityColor`, the Bound labels and order, `dataset`, `withAll` and the seven option builders (`B._options`) — moved verbatim to `modules/BrowserWidgets.lua` (209 lines), loaded directly before it. What remains is the window shell: frame, skin, tabs, per-tab views, the footer, master chrome and visibility. `LH-37` (`docs/audits/2026-08-05/02_DEVIATIONS.md`) stays the finding of record for its size; a file in the 1000–1500 band is the **compliant** state under `layout-§1`, so there is no deviation ID. Re-check at 1400 lines; the next seam is the per-tab view layer (`CaptureView` / `ApplyView` / `resolveInto` and the `live` park). **Tracked deviation (`layout-§1`, `modules/Browser.lua`, `docs/ARCHITECTURE.md` → Documented deviations, 2026-10-31).** 14 lines from the re-check: both seams write the file-local `frame`, `lastTab` and `switching`, so a pure move is unsafe. **Re-check fired (2026-12-17).** 1457 at the 2.1.0 release run, past the 1400 re-check and 43 under the cap, grown by the fold, the fade and the locked-grip footer. The tracked deviation stands; the per-tab view layer is still the seam, and it is owed before the next window change. **At the cap (2026-12-26).** 1500 at the 2.2.0 release run: the release's complexity peel of `B:OnSettingsChanged` (CCN 18) into `chromeFarm` and `reapplyShownFilter` took it from 1494 to the cap, with its comments trimmed to fit. No line is left: the per-tab view layer peel is owed before any further change to this file. |
| 1000–1500 (on notice) | `modules/BrowserTable.lua` | 1302 | **Peeled (`LH-08`, 2026-10-07).** The 1300 re-check fired (1476 at the 2026-10-07 review, 24 under the cap: review F-002), and the display-list layer — `SortRecords`, `SetSort`, `SetGroupBy`, `ToggleCollapse`, `GroupRecords` with `GROUP_OF` / `groupOf` / `GROUP_PREFIX`, `CurrentRecords`, `BuildDisplayList`, `SetFilter`, `OrderedFilteredRecords` — moved verbatim to `modules/BrowserTableGroup.lua` (227 lines), loaded directly after it. What remains is the column model, the pooled rows and header, the row menu and the test-mode dataset. 1272 after the peel, 1302 at this run: `LH-14` split `holderMoves` and `SetTestMode` into named helpers (941 NLOC over 109 functions, [`complexity.txt`](20261007-215451/complexity.txt)). Re-check at 1400 lines; the next seam is the test-mode dataset (`BuildTestData` and its `test*` helpers). **Peeled again (`FX-LH-SIZE`, 2026-10-31).** The 1400 re-check fired (1407 at `20261031-202125`), and the test-mode dataset (`BuildTestData`, `TestSample` and the `test*` helpers) moved verbatim to `modules/BrowserTableTestData.lua`, leaving 1127 lines. Re-check at 1400 lines; the next seam is the row context menu (from `-- ── Row context menu`). |
| 1000–1500 (on notice) | `modules/Farm.lua` | 1054 | **Accepted (2026-12-17). Newly crossed.** 1054 lines, 775 NLOC over 111 functions at an average CCN of 3.7 ([`complexity.txt`](20261217-223931/complexity.txt)), crossed by the Kills tab (`LH-FK`, 962 → 1045) and #58's fish count. The farm session model and its reads, many small functions, so the length is the surface rather than tangle. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. |
| 1000–1500 (on notice) | `modules/FarmDetails.lua` | 1497 | **Accepted (2026-12-09).** New in the band: 1023 NLOC over 222 functions at an average CCN of 2.7 ([`complexity.txt`](20261209-212624/complexity.txt)). Many small functions, so the length is the window's surface rather than tangle. On notice, the compliant state under `layout-§1`. Re-check at 1400 lines. **Re-check fired (2026-12-17).** 1495 at the 2.1.0 release run, past the 1400 re-check and 5 lines under the cap (1129 NLOC over 239 functions, average CCN 2.8), grown by the Kills tab (`LH-FK`), the fold (`MIN-LH`) and the fade (`FF-2`). Peel next, before any further Details change: the Kills tab into its own module. Still 1497 at the 2.2.0 release run (2026-12-26); the peel stays owed. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). 1451 lines, already past the 1400 above, so split it at 1480 at the latest. |
| 1000–1500 (on notice) | `modules/Reconciler.lua` | 1006 | **Accepted (2026-12-17). Newly crossed.** 1006 lines, 701 NLOC over 84 functions at an average CCN of 4.9 ([`complexity.txt`](20261217-223931/complexity.txt)), crossed by R8B-LH3's ammunition rule (997 → 1006). Denser than the addon's average CCN of 2.3: it is the bag-diff attribution, so read the next re-check for density, not only length. On notice, the compliant state under `layout-§1`. Re-check at 1200 lines. |
| 1000–1500 (on notice) | `modules/ToastContent.lua` | 1246 | **Accepted (2026-12-09).** New in the band: 850 NLOC over 136 functions at an average CCN of 4.6 ([`complexity.txt`](20261209-212624/complexity.txt)). Denser than the addon's average CCN of 2.3: it is the per-kind payload formatting, so read the next re-check for density, not only length. On notice, the compliant state under `layout-§1`. Re-check at 1350 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1350 lines. |
| 1000–1500 (on notice) | `modules/ToastLayout.lua` | 1281 | **Accepted (2026-12-09).** New in the band: 903 NLOC over 81 functions at an average CCN of 5.6 ([`complexity.txt`](20261209-212624/complexity.txt)). The densest authored file in the band (8.6 NLOC and CCN 5.6 per function): layout arithmetic rather than branching, but the first candidate for a peel if it grows. On notice, the compliant state under `layout-§1`. Re-check at 1400 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1400 lines. |
| 1000–1500 (on notice) | `settings/PanelToastLayout.lua` | 1158 | **Accepted (2026-12-09).** New in the band: 852 NLOC over 157 functions at an average CCN of 2.8 ([`complexity.txt`](20261209-212624/complexity.txt)). Declarative rows with one small handler each, so the length is the settings surface. On notice, the compliant state under `layout-§1`. Re-check at 1350 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1350 lines. |
| 1000–1500 (on notice) | `settings/Schema.lua` | 1145 | **Accepted (2026-10-07).** New in the band: 1133 lines, but 561 NLOC over 107 functions at an average CCN of 2.8 ([`complexity.txt`](20261007-215451/complexity.txt)). It is the schema row table, which is declarative data with one small getter or setter per row, so its length is the settings surface, not tangle. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines; the seam then is the row table split by settings page. **Re-dispositioned (#34 M1.6, 2026-11-27).** The 1300 re-check fired at 1337: #34's five `settings.tooltip.*` rows, their options-ui-§21 dependency wording and `tooltipChanged`. Still declarative rows, one small handler each, so the length is the settings surface. Accepted at 1337; re-check at 1450, and peel along the same seam then. Recorded by hand in the review pass, not by a battery run. **Accepted ×3 (2026-12-17).** Third consecutive release run carrying *Accepted* (1.5.0, 2.0.0, 2.1.0): owed a fix or a tracked deviation ID (anti-pattern #53). **Accepted ×4 (2026-12-26).** Carried again at the 2.2.0 release run with neither: still owed. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1450 lines. |
| 1000–1500 (on notice) | `tests/test_attribution.lua` | 1073 | **Accepted (2026-12-09).** New in the band: 861 NLOC over 138 functions at an average CCN of 1.5 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_browser.lua` | 1324 | **Peel next (2026-10-07).** New in the band and the largest authored file: 1459 lines, 41 under the cap, 1144 NLOC over 209 functions ([`complexity.txt`](20261007-215451/complexity.txt)). It already turned cases away: `LH-14` put its Character-option pins in `tests/test_widgets.lua` because adding them here would have crossed 1500. A test file has no runtime cost, but the next Browser change has no room, so it is peeled before it grows again. Seam: the timeline-ledger sections (P3 per-tab filters onward, from line 1020) into their own suite, the way `test_slash_degraded.lua` came out of `test_slash.lua`. Re-check at 1480 lines at the latest. **Peeled (`FX-LH-SIZE`, 2026-10-31).** The timeline-ledger sections moved verbatim to `tests/test_browser_filterbar.lua`, leaving 1018 lines. Re-check at 1300 lines; the next seam is the Master controls cases (from `-- ── Master controls`). **Re-check fired (2026-12-09).** 1437 at this run, past the 1300 re-check and 63 under the cap: Peel next, along the Master controls seam. **Peeled (AT-2, SF 2026-12-10).** The Master controls cases moved verbatim to `tests/test_browser_master.lua` (202 lines), which runs just before this suite, leaving 1259. Re-check at 1350 lines; the next seam is the title-bar and lock-mark cases (from `-- ── The title-bar marks`). |
| 1000–1500 (on notice) | `tests/test_browsertable.lua` | 1310 | **Accepted (2026-10-07).** New in the band: 1392 lines, 1130 NLOC over 149 functions ([`complexity.txt`](20261007-215451/complexity.txt)), grown by `LH-14`'s characterization cases. Its cases are grouped by concern under section rules. Re-check at 1450 lines; the seam then is the Test mode section (from `-- ── Test mode`) into its own suite. **Accepted ×3 (2026-12-17).** Third consecutive release run carrying *Accepted* (1.5.0, 2.0.0, 2.1.0): owed a fix or a tracked deviation ID (anti-pattern #53). **Accepted ×4 (2026-12-26).** Carried again at the 2.2.0 release run with neither: still owed. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1450 lines. |
| 1000–1500 (on notice) | `tests/test_compat.lua` | 1107 | **Accepted (2026-12-09).** New in the band: 918 NLOC over 193 functions at an average CCN of 1.3 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_database.lua` | 1284 | **Accepted (2026-10-07).** New in the band: 1157 lines, 980 NLOC over 114 functions ([`complexity.txt`](20261007-215451/complexity.txt)), grown with the timeline ledger's migration and query cases and `LH-09`'s characterization pins. A test file has no runtime cost and its cases are grouped by concern. Re-check at 1300 lines, and peel the v13 migration cases into their own suite then. **Accepted ×3 (2026-12-17).** Third consecutive release run carrying *Accepted* (1.5.0, 2.0.0, 2.1.0): owed a fix or a tracked deviation ID (anti-pattern #53). **Accepted ×4 (2026-12-26).** Carried again at the 2.2.0 release run with neither: still owed. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). 1321 lines, already past the 1300 above, so split it at 1480 at the latest. |
| 1000–1500 (on notice) | `tests/test_disabled.lua` | 1265 | **Accepted (2026-12-09).** New in the band: 886 NLOC over 108 functions at an average CCN of 2.0 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1400 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1400 lines. |
| 1000–1500 (on notice) | `tests/test_farm_details.lua` | 1171 | **Accepted (2026-12-09).** New in the band: 966 NLOC over 142 functions at an average CCN of 1.5 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_farm_panel.lua` | 1231 | **Accepted (2026-12-09).** New in the band: 1037 NLOC over 195 functions at an average CCN of 1.3 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1350 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1350 lines. |
| 1000–1500 (on notice) | `tests/test_farm_tab.lua` | 1182 | **Accepted (2026-12-09).** New in the band: 929 NLOC over 170 functions at an average CCN of 1.4 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_holdingstab.lua` | 1012 | **Accepted (2026-12-17). Newly crossed.** 1012 lines, 872 NLOC over 137 functions at an average CCN of 2.0 ([`complexity.txt`](20261217-223931/complexity.txt)), crossed by #55's Open in Loot History cases and #56's Holdings layout cases (741 → 1012). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_libka0s_releases.lua` | 1288 | **Accepted (2026-12-10).** New in the band, crossed by the LibKa0s v1.130.1 re-vendor's release pin (`57c9e291`): one case per vendored tag, each a flat list of minor and kit-revision pins (the largest function CCN 4, [`complexity.txt`](20261210-032728/complexity.txt)), so the length is the tag count, not tangle. A test file has no runtime cost. Re-check at 1300 lines; the seam then is the oldest tags' cases into their own suite, the way this file came out of `tests/test_libka0s.lua`. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). 1407 lines, already past the 1300 above, so split it at 1480 at the latest. |
| 1000–1500 (on notice) | `tests/test_panel.lua` | 1100 | **Accepted (2026-10-31).** Back in the band: it held *Accepted* at [`20260910-234511`](20260910-234511/), then sat below 1000 at [`20261009-191728`](20261009-191728/). 1080 lines, 750 NLOC over 73 functions ([`complexity.txt`](20261031-202125/complexity.txt)), one section per panel concern. A test file has no runtime cost. Re-check at 1300 lines; the seam then is the AH price tab cases (from `-- ── the AH price tab`). **Re-check fired (2026-12-09).** 1344 at this run, past the 1300 re-check: Peel next, along the AH price tab seam. **Peeled (AT-2, SF 2026-12-10).** The AH price tab cases and the two AH cases at the file's foot moved verbatim to `tests/test_panel_ahtab.lua` (266 lines), leaving 1097. Re-check at 1300 lines; the next seam is the Farm page cases (from `-- ── the Farm page`). **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_panel_toast_layout.lua` | 1289 | **Accepted (2026-12-09).** New in the band: 1085 NLOC over 213 functions at an average CCN of 1.5 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1400 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1400 lines. |
| 1000–1500 (on notice) | `tests/test_schema.lua` | 1101 | **Accepted (2026-12-09).** New in the band: 770 NLOC over 84 functions at an average CCN of 2.7 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1300 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1300 lines. |
| 1000–1500 (on notice) | `tests/test_toast_content.lua` | 1137 | **Peel next (2026-12-09).** New in the band and the largest authored file: 1464 lines, 36 under the cap, 1268 NLOC over 319 functions ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost, but the next toast-content change has no room, so it is peeled before it grows again: split the per-kind payload sections into their own suite. Re-check at 1480 lines at the latest. **Peeled (AT-2, SF 2026-12-10).** #51's element review and #52's element changes moved verbatim to `tests/test_toast_elements.lua` (444 lines), leaving 1137. Re-check at 1350 lines; the next seam is the layout rendering cases (from `-- ── rendering from the layout`). |
| 1000–1500 (on notice) | `tests/test_toast_feed.lua` | 1341 | **Accepted (2026-12-09).** New in the band: 1174 NLOC over 234 functions at an average CCN of 1.6 ([`complexity.txt`](20261209-212624/complexity.txt)). A test file has no runtime cost and its cases are grouped by concern. On notice, the compliant state under `layout-§1`. Re-check at 1450 lines. **Tracked as `LH-110`** ([`02_DEVIATIONS.md`](../audits/2026-12-31-2/02_DEVIATIONS.md); owner: add1kted2ka0s; 2026-12-31). Split it at 1450 lines. |

`lizard` counts every `and`/`or` short-circuit as a decision, so in Lua a run of
`t.k = rec.k or D.k` defaulting lines scores high with no visible branching at all: a large CCN
here usually means *this function defaults or guards a lot of fields* rather than *this function
is tangled*, and the two want different fixes (`performance-§10`).

