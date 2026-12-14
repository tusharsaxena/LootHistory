Delta: LibKa0s v1.131.1 -> v1.131.1 (span: v1.131.1)

This back-fill was written by item RV-LH of the cross-repo run Ka0sAddonsCommonTasks
`docs/2026-12-13-ISSUE_BATCH/`, at the v1.132.0 re-vendor (`docs/revendor/2026-12-13-v1.132.0/`). One tag
reached this addon through the 2026-12-12 hotfix sweep and got no bundle. Nothing is re-vendored here.

```
horizon=$(ls -1 docs/revendor | sort | head -1 | cut -c1-10)        # 2026-08-25
# provenance tags at every payload commit since the horizon, plus every CLAUDE.md commit that rolled the line,
# minus the tags the docs/revendor/ folder names record
grep -vxF -f recorded.txt vendored.txt
v1.131.1
```

How it arrived:

```
git log --format='%h %ad %s' --date=short -3 -- CLAUDE.md libs/LibKa0s tests/_kit   # before this run
2583d123 2026-12-12 RV-1311: re-vendor LibKa0s v1.131.1      line v1.131.0 -> v1.131.1
db59fcd8 2026-12-10 PF-RV-LH: re-vendor LibKa0s v1.131.0     line v1.130.1 -> v1.131.0
```
