Delta: LibKa0s v1.122.0 -> v1.123.0 (span: v1.122.0 v1.123.0)

This back-fill was written by the v1.124.1 re-vendor (RV1241-LH, `docs/revendor/2026-12-02-v1.124.1/`),
Step 3h of `/dev-copilot:wow-revendor-libka0s`. Both tags reached this addon through feedback-round
re-vendors, and neither got a bundle.

```
horizon=$(ls -1 docs/revendor | sort | head -1 | cut -c1-10)        # 2026-08-25
# provenance tags at every payload commit since the horizon, plus every CLAUDE.md commit that rolled the line
# minus the tags the docs/revendor/ folder names record
grep -vxF -f recorded.txt vendored.txt
v1.122.0
v1.123.0
```

How each one arrived:

```
git log --format='%h %ad %s' --date=short -- CLAUDE.md libs/LibKa0s tests/_kit
1049149 2026-11-29 N2.2: ...       line -> v1.122.0 (unreleased, branch feat/2026-11-29-lh-feedback)
ba2dff5 2026-11-30 Re-vendor LibKa0s v1.122.0 from the tag
14b4849 2026-12-01 R1.2: ...       line -> v1.123.0 (unreleased, branch feat/2026-11-30-lh-feedback-2)
1b6eae4 2026-12-01 R4.2: Re-vendor LibKa0s v1.124.0 from the tag
```

- **v1.122.0.** The N-series adopted it from the unreleased branch: N2.2 `1049149`, N2.3 `01f7b53`,
  N3.2c `94b5935` and N4.1 `5101b0a`. The tagged payload then landed in `ba2dff5`.
- **v1.123.0.** The line named it only as the label of round 2's unreleased library branch
  (`14b4849`). Under the owner's ruling F40, that branch was rebased onto another session's v1.123.0
  and released as v1.124.0. So the published v1.123.0 tag reached this addon inside v1.124.0
  (`1b6eae4`), and the v1.124.0 bundle (`docs/revendor/2026-12-01-v1.124.0/`) records its adoption pass.
