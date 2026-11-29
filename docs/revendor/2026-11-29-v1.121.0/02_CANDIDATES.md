# Candidates (v1.118.0 -> v1.121.0)

| # | Candidate | Class | Evidence | Touches here | Recommendation | Blast radius |
|---|---|---|---|---|---|---|
| 1 | `Sim:Cover(seam, tbl, opts)`: a second host table under one sim seam | B | LibKa0s `docs/api/Sim/version-6.3.11.4-docs.md:495`; `CHANGELOG.md` v1.120.0 *The read seam* | `core/SimSeam.lua` | Defer: this addon has one seamed table (its Compat reads) and no instance read table to cover; nothing to cover today. | Additive |
| 2 | `LibKa0s-Verdict-1.0` (the verdict engine, instance, settings section) | C | `CHANGELOG.md` v1.119.0 *The verdict engine*, *The verdict instance*, *The settings section*; v1.120.0 *The weight slider's range*, *The lazy stand-up* | none | Defer: Loot History records what dropped and does not judge upgrades or collection status; no surface asks for a verdict. | Whole module |
| 3 | Kit revision 67's skip on an unresolvable provenance tag | A | `CHANGELOG.md` v1.120.0 *The vendor-sync gate skips a tag it cannot resolve*; `docs/api/testkit/version-67-docs.md` | none | Delivered on the copy (an unreleased-branch provenance line no longer needs the branch-head fallback to stay green when a tag is missing). | none |
| 4 | Kit revision 66's worktree-aware automated runner | A | `CHANGELOG.md` v1.119.0 *The review fixes* (F-011) | none | Delivered on the copy. | none |
| 5 | DebugLogDiagnostics 14: the report header names Verdict | A | `docs/api/DebugLog/version-23.14.1.5-docs.md` | none | Delivered on the copy. | none |

Feed 1.1.1.1 is not a candidate: this addon adopted it on the branch (plan M3.0 to M3.3b) and the tag
carries the same bytes.
