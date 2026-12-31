# 01: Current state

**Addon:** Ka0s Loot History (`LootHistory`), `## Version: 2.2.0`, `## Interface: 120107, 16001` (`LootHistory.toc:5`, `:1`).
**Audited against:** Ka0s WoW Addon Standard **v2.153.1 (2026-12-30)**.
**Source of the rules:** the sibling checkout `../WowAddonStandards` at `2a41941c8c3a2b9353ee26bb52b428234448a5c8`, no network
copy. It qualified: `git status --porcelain` printed nothing, and `git rev-parse HEAD` equals
`git ls-remote origin refs/heads/master`. No fetched copy existed to diff against.
**Tree audited:** `e5054446f6babece0f393d4989572be491be8782` on `feat/2026-12-30-pre-release`, clean at the start.
**Kind:** addon (detector `kind=addon`, and a row of `ADDONS.md`): Clients `Retail · Forever`. The whole rule set binds.
**Prefix:** `LH-`, reused. The highest id used in the live tree and the stores before this run is LH-105; new rows start at LH-106.
**Run:** the audit step of `/dev-copilot:wow-pre-release`. Read-only on the addon.

## Snapshot by section

| Section | State |
|---|---|
| layout, toc-file | 315 authored Lua files, 142,945 lines, none over 1500; 29 in the 1000-1500 band (largest `modules/FarmDetails.lua` 1451). The TOC lists every shipped authored file. `Bindings.xml` at the root with five bindings |
| library-stack | LibKa0s **v1.151.1** (`CLAUDE.md:62`), icons `all (icon browser)` (`:63`), forever `no` (`:64`). The payload matches the tag but for what those lines leave out; the test kit matches exactly (revision 84). The tag is local and not pushed today |
| shared modules | Debug console, options toolkit, slash dispatcher, perf harness, launcher, lifecycle latch, skin engine and export modal are all LibKa0s majors wired by descriptor and stub. No hand-rolled copy found |
| architecture, savedvariables | One write seam; the one direct write is ratified. Retention default 90 (`defaults/Global.lua:36`) |
| slash-commands | Reserved verbs, schema CLI, `probe`, `skin` and `diagnostics` present. `probe` and `profile` are the two host verbs live while disabled |
| disabled state | One latch with `disabled` and `perf` holds and one ordered teardown (`core/LifecycleSetup.lua:189`). Two owners are not on it: LH-106, LH-107 |
| options-ui | Pages General (nine tabs), Tooltip, Toasts, Farm, Gold, Profiles. `## Fixed by design` present (`docs/settings-panel.md:401`). No `docs/settings/<date>/` bundle, so the coverage and panel reviews are not evaluated |
| standalone-windows, preview-mode, skinning, frame-layering | Header marks, footers, strips and the fold come from the library. No literal strata, no `EllesmereUIDB`, no hand-typed color call found by the greps in `03_EVIDENCE.md`. In-game look is the owner's to check |
| events-frames-taint | Hooks go through `Compat.HookSecure`. The Blizzard source pins were not re-read (no network copy used) |
| performance | 93 budget lines, 0 over |
| automated-tests | Newest bundle `20261226-122922` is 112 commits behind HEAD: LH-87, LH-110 |
| documentation | Map covers every live doc; three stale statements: LH-108. Quirks blocks for both clients stamped v2.153.1. Hub 489 lines: LH-60 |
| audit-review-history | Every vendored tag has a bundle; three bundles lack `05_SUMMARY.md`: LH-109 |
| localization, clients, packaging, lint, line-endings, launcher, public-api, versioning-git | Compliant, or covered by a ratified register row |
