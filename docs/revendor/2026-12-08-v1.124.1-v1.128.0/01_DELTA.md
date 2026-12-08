Delta: LibKa0s v1.124.1 -> v1.128.0 (span: v1.125.0 v1.126.0 v1.128.0)

This back-fill was written by item LH-96 of the collection sweep in Ka0sAddonsCommonTasks
(`docs/2026-12-08-COLLECTION_SWEEP/`), from the 2026-12-08 audit's step-4 walk
(`docs/audits/2026-12-08/`). Three tags reached this addon through feedback-round and open-items
re-vendors after `docs/revendor/2026-12-02-v1.124.1/`, and none of them got a bundle. Nothing is
re-vendored here: the payload on the branch is already v1.128.0, and `tests/test_vendor_sync.lua`
holds it to that tag.

```
horizon=$(ls -1 docs/revendor | sort | head -1 | cut -c1-10)        # 2026-08-25
# provenance tags at every payload commit since the horizon, plus every CLAUDE.md commit that rolled the line
# minus the tags the docs/revendor/ folder names record
grep -vxF -f recorded.txt vendored.txt
v1.125.0
v1.126.0
v1.128.0
```

How each one arrived (the provenance line at each payload or CLAUDE.md commit since v1.124.1):

```
git log --format='%h %ad %s' --date=short -- CLAUDE.md libs/LibKa0s tests/_kit
6c4451a5 2026-12-02 RV1241-LH: Re-vendor LibKa0s v1.124.1        line -> v1.124.1
fa4e8ef8 2026-12-03 H1-43: Re-vendor LibKa0s (unreleased) ...      line -> v1.125.0 (unreleased, branch feat/2026-12-03-lh-toast-feedback-43)
32765b9f 2026-12-04 R8-43: Re-vendor LibKa0s v1.125.0            line -> v1.125.0
22b70ff0 2026-12-04 H1-45: Re-vendor LibKa0s (unreleased) ...      line -> v1.126.0 (unreleased, branch feat/2026-12-04-lh-feedback-45)
6f17e4f1 2026-12-04 H6-45: Re-vendor LibKa0s (Feed 5) ...          line -> v1.126.0 (unreleased, same branch)
028b6278 2026-12-04 R8-45: Re-vendor LibKa0s v1.126.0 (tagged)   line -> v1.126.0
185830d4 2026-12-07 V1: re-vendor LibKa0s v1.128.0 (unreleased)    line -> v1.128.0 (unreleased, branch feat/2026-12-07-lh-suite-hook)
5cbaa3fb 2026-12-07 R1: re-vendor LibKa0s f97e3704 (unreleased)    line -> v1.128.0 (unreleased, same branch)
bc211159 2026-12-07 T1: re-vendor LibKa0s v1.128.0 (tagged)      line -> v1.128.0
```

- **v1.125.0** (LibKa0s `29e52327`): Ka0s Loot History's feedback round 3 (#43). The Feed key moved
  to 4.7.6.3.3.3 (FeedModel minor 7, FeedRow minor 6, FeedRowFit minor 3, FeedPreview minor 3):
  `layout.countEdge` (F45), `style.iconZoom` (F47) and `style.barAlpha` in every color mode (F48). The
  round adopted all three from the unreleased branch (H1-43 `fa4e8ef8` through R7-43, read in
  `modules/ToastModel.lua` and `settings/SchemaToasts.lua`); the tagged payload landed in `32765b9f`.
- **v1.126.0** (LibKa0s `afb773fa`): feedback round 4 (#45). WidgetsHeader minor 4 (`btn:SetTint`,
  F50, the History window's farm mark tinted in the clock's state color, `modules/FarmPanel.lua`) and
  Feed minor 5 (`d.strata`, the toast feeds drawn on DIALOG, a documented deviation in
  `docs/ARCHITECTURE.md`). Adopted from the unreleased branch in H1-45 `22b70ff0` and H6-45
  `6f17e4f1`; the tagged payload landed in `028b6278`.
- **v1.127.0** (LibKa0s `3f9fccde`) is not in the span. It is Ka0s TradeCraft's milestone M0
  (ForeverDB minor 5, the new `LibKa0s-Recipes-1.0`, DebugLogDiagnostics minor 16, kit revisions 69
  and 70), and the provenance line never named it: it reached this addon inside the v1.128.0
  payload. This addon reads neither ForeverDB nor Recipes, so it has nothing to adopt from it.
- **v1.128.0** (LibKa0s `d01233d9`): the open items after #48/#44/#40 (task K1). Kit revision 71's
  `Kit.run{ afterSuite = ... }` (#40, the per-suite fixture release in `tests/run.lua`) and FeedModel
  minor 8 / FeedRow minor 7's `style.glowThickness` (the softer toast glow, `core/Constants.lua`,
  `modules/ToastModel.lua`). Adopted from the unreleased branch in H1 `1942987a` (vendored by V1
  `185830d4` and R1 `5cbaa3fb`); the tagged payload landed in `bc211159`.
