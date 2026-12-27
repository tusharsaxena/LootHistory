Delta: LibKa0s v1.143.0 -> v1.144.0

A re-vendor the owner asked for on 2026-12-27 for every addon. Base: v1.143.0, from the CLAUDE.md provenance line.

| File | old | new |
|---|---|---|
| `tests/_kit/framework.lua` | revision 81 | revision 82 |
| `tests/_kit/test_eol.lua` | no WebP line | `*.webp binary` in both canonical `.gitattributes` bodies |
| `tests/_kit/vendor_sync.lua` | WebP not listed | WebP files compared raw |
| `tests/_kit/README.md` | | the `test_eol.lua` row |

No payload file and no minor moves, so `libs/LibKa0s/` is unchanged.

**How it was copied.** The files that differ from `git archive v1.144.0` were written, and every file of both payloads
was then compared with the archive: none differs, and none is here that the tag lacks. What the tag has and
`libs/LibKa0s/` does not is what the declarations prune.

**What came with it.** This repo's `.gitattributes` takes `*.webp binary` in the same commit, as WowAddonStandards
v2.145.0's line-endings-§5 asks: the new gate fails without the line.
