# Delta: LibKa0s v1.145.0 -> v1.146.0

A payload re-vendor the owner asked for on 2026-12-27, for the shared tooltip header. Base: v1.145.0, from the
CLAUDE.md provenance line.

| File | old | new |
|---|---|---|
| `TooltipBlockRoles.lua` | minor 2 | minor 3 |

No other payload file moves. Test kit: revision 82 at both tags, byte-identical.

**Copy check.** Every vendored file was compared with the tag's own (`diff -r --strip-trailing-cr`): no difference
but the files the declarations leave out.

**Contract.** No existing member and no signature moves. New: `block:Header(tip, title, right, opts)` and `HEADER`, its
defaults: a spacer line with the block's separator on it, then the block's title in `gtip.title`, two points over the
line's own size. It claims the block's one separator, so a block that calls it does not call `Separator` too.
