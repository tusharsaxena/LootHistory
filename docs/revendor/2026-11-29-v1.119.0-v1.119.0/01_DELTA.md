Delta: LibKa0s v1.119.0 -> v1.119.0 (span: v1.119.0)

Written by M6.1 of `docs/superpowers/plans/2026-11-27-tooltip-toasts-farm.md` under the re-vendor's step 3h,
before the v1.121.0 copy. The listing (horizon `2026-08-25`, the store's first bundle):

```
git log --since="2026-08-25 00:00" --format=%H -- libs/LibKa0s tests/_kit   # plus the CLAUDE.md provenance rolls
  -> vendored tags, minus the tags docs/revendor/*/ records
v1.119.0
```

The name is the provenance line's, not a tag's bytes. `445f421` ("M3.0: Re-vendor LibKa0s v1.119.0
(unreleased, branch feat/2026-11-27-feed)") vendored the LibKa0s Feed branch under the unreleased form
`v1.119.0 (unreleased, branch feat/2026-11-27-feed)`, and `f2ae79a` ("M3.3: Re-vendor the Feed's first-paint
font fix (LibKa0s 6b586ddc)") re-copied that branch's head. The bundle was owed to the tagged re-vendor, per
the plan's M3.0 row. The branch never shipped as v1.119.0: LibKa0s `master` released v1.119.0
(`LibKa0s-Verdict-1.0`) and v1.120.0 first, and the branch merged `master` and released as v1.121.0, recorded
beside this one in `docs/revendor/2026-11-29-v1.121.0/`. This addon never carried the tagged v1.119.0 bytes.
