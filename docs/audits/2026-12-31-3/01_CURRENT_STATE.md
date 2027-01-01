# 01: Current state

**Addon:** Ka0s Loot History (`LootHistory`), `## Version: 2.2.0`, `## Interface: 120107, 16001` (`LootHistory.toc:5`, `:1`).
**Audited against:** Ka0s WoW Addon Standard **v2.154.0 (2026-12-31)**.
**Source of the rules:** the sibling checkout `../WowAddonStandards` at `e0d5927ba4b214e60a2c6542a2f2ed0e1246ba60`: clean, and equal to
`git ls-remote origin refs/heads/master`. No network copy was fetched, so there was none to compare it with.
**How much was read:** `AUDIT.md` with its longest lines cut short, and the whole v2.153.1 to v2.154.0 change. The other section files
were looked up rule by rule, not read again in full. This morning's second run read all 33 of them at v2.153.1.
**Tree audited:** `a9a2d7a8548e78e85ab79eb5b32d60cf52372ca1` on `feat/2026-12-30-pre-release`, clean at the start.
**Kind:** addon (detector `kind=addon`, and a row of `ADDONS.md`): Clients `Retail · Forever`. The whole rule set binds.
**Prefix:** `LH-`, reused. The highest id used before this run is LH-113; new rows start at LH-114.
**Run:** the third of the day, for `/dev-copilot:wow-pre-release`. The second (`2026-12-31-2`, tree `beb1722b`) stopped holding when the
standard moved to v2.154.0. The mechanical checks and the disabled-state census were run again over the whole tree. The code changed
since then was read: core, defaults, settings and locales mostly in full, modules by their added and removed lines. Read-only on the
addon.

## Snapshot by section

| Section | State |
|---|---|
| layout, toc-file | 314 authored Lua files, 144,812 lines, none over 1500; 31 at 1000 or more (largest `modules/FarmDetails.lua`, 1451) |
| library-stack | LibKa0s **v1.152.0** (`CLAUDE.md:62`), icons `all (icon browser)` (`:63`), forever `no` (`:64`). The payload matches the tag but for what those lines leave out; the test kit matches exactly |
| shared modules | Debug console, options toolkit, slash dispatcher, perf harness, launcher, lifecycle latch, skin engine and export modal are LibKa0s majors wired by descriptor and stub. No hand-rolled copy found |
| shared media | `media/` holds the logo and screenshots, no copy of library art. The one `SetAtlas` in a window draws class icons (`modules/BrowserTable.lua:99`), which the catalog does not have |
| save boxes (new in v2.154.0) | **Compliant, nothing owed.** The addon's own windows hold two text boxes. The History search box is the fallback for a missing library (`modules/BrowserFilterBar.lua:525`), and a search box is exempt. The farm session rename is a client dialog with its own button (`modules/FarmTab.lua:334`). The settings page boxes are the settings toolkit's and store on losing focus, as options-ui-§36 leaves them |
| architecture, savedvariables | One write seam; the one direct write is ratified. Six bus messages, all declared constants |
| slash-commands | Reserved verbs, schema CLI, `probe`, `skin` and `diagnostics` present |
| disabled state | **Compliant.** One latch with `disabled` and `perf` holds and one ordered teardown (`core/LifecycleSetup.lua:209`). The probe and the held key-binding repair are now on it. See `03_EVIDENCE.md` |
| options-ui | Pages General, Tooltip, Toasts, Farm, Gold, Profiles. One label breaks a wording rule: LH-115 |
| standalone-windows, preview-mode, skinning, frame-layering | Close controls go through the one wrapper (`core/CoreSetup.lua:328`). No literal strata or absolute frame level, no `EllesmereUIDB`. The look in game is the owner's to check |
| performance | Retail: 93 budget lines, none over. WoW Forever: 4 over, none of them on time: LH-116 |
| automated-tests | Newest bundle `20261226-122922` is 154 commits behind HEAD. One function over the complexity limit: LH-114 |
| documentation | The map covers every live doc. Quirks blocks for both clients equal the v2.154.0 catalogs. Hub 489 lines: LH-60. README Usage about 1376 words, largest sub-section 252 |
| audit-review-history | Every vendored tag has a bundle; one lacks `05_SUMMARY.md`: LH-112 |
| localization, clients, packaging, lint, line-endings, launcher, versioning-git | Compliant, or covered by a ratified register row |
