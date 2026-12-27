# Delta: LibKa0s v1.146.0 -> v1.147.0

A payload re-vendor the owner asked for on 2026-12-27, for the small gaps of a tooltip block. Base: v1.146.0, from the
CLAUDE.md provenance line.

| File | old | new |
|---|---|---|
| `TooltipBlockRoles.lua` | minor 3 | minor 4 |

No other payload file moves. Test kit: revision 82 at both tags, byte-identical.

**Copy check.** Every vendored file is compared with the tag's own by `tests/test_vendor_sync.lua`.

**Contract.** One behavior moves under an unchanged signature: `block:Header` writes a small gap line under its title, so
a block's rows start two lines after it; `opts.gap = false` leaves it out. New: `GAP` (1 point), `block:Gap(tip)` and
`block:Hint(tip, text, opts)`, the closing key hint with the same gap over it.
