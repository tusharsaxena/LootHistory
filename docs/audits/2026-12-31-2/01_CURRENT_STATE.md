# 01: Current state

**Addon:** Ka0s Loot History (`LootHistory`), `## Version: 2.2.0`, `## Interface: 120107, 16001` (`LootHistory.toc:5`, `:1`).
**Audited against:** Ka0s WoW Addon Standard **v2.153.1 (2026-12-30)**.
**Source of the rules:** fetched over the network from `master` (`AUDIT.md`, the index and its 33 section files). The sibling checkout
`../WowAddonStandards` at `2a41941c8c3a2b9353ee26bb52b428234448a5c8` is clean, equals `git ls-remote origin refs/heads/master`, and
`diff -rq` against the fetched copy is empty.
**Tree audited:** `beb1722b6e86b1edfc95383bf920d2e3741c4ff5` on `feat/2026-12-30-pre-release`, clean at the start.
**Kind:** addon (detector `kind=addon`, and a row of `ADDONS.md`): Clients `Retail · Forever`. The whole rule set binds.
**Prefix:** `LH-`, reused. The highest id used before this run is LH-111; new rows start at LH-112.
**Run:** the second of the day, for `/dev-copilot:wow-pre-release`. The first (`2026-12-31`, tree `e5054446`) stopped holding when
`de0c03d9` changed code outside a chain. Ten commits lie between the two trees. The mechanical checks and the disabled-state census
were run again over the whole tree; the code those commits changed was read line by line. Read-only on the addon.

## Snapshot by section

| Section | State |
|---|---|
| layout, toc-file | 312 authored Lua files, 142,703 lines, none over 1500; 30 at 1000 or more (largest `modules/FarmDetails.lua`, 1451). Every shipped authored file is in the TOC. `Bindings.xml` at the root with five bindings, in neither the TOC nor `.pkgmeta`. `## IconTexture` names the addon's own 128 x 128, 32-bit, uncompressed `.tga` |
| library-stack | LibKa0s **v1.152.0** (`CLAUDE.md:62`), icons `all (icon browser)` (`:63`), forever `no` (`:64`). The payload matches the tag but for what those lines leave out; the test kit matches exactly (revision 84). The tag is a local annotated tag, not pushed yet |
| shared modules | Debug console, options toolkit, slash dispatcher, perf harness, launcher, lifecycle latch, skin engine and export modal are LibKa0s majors wired by descriptor and stub. No hand-rolled copy found. The settings pages' text boxes are AceGUI's own again; `W.SaveBox` is in the payload and unused |
| shared media | The addon's `media/` holds its logo and screenshots, no copy of library art. The one Unicode mark in a window, the History table's direction arrows, is a data cell pinned to the mono face, which localization-§7 allows. The one `SetAtlas` in a window draws class icons, which the catalog does not have |
| architecture, savedvariables | One write seam; the one direct write is ratified. Retention default 90 (`defaults/Global.lua:36`). Six bus messages, all declared constants |
| slash-commands | Reserved verbs, schema CLI, `probe`, `skin` and `diagnostics` present. `probe` and `profile` are the two host verbs live while disabled |
| disabled state | One latch with `disabled` and `perf` holds and one ordered teardown (`core/LifecycleSetup.lua:189`). Two owners are still not on it: LH-106, LH-107 |
| options-ui | Pages General (nine tabs), Tooltip, Toasts, Farm, Gold, Profiles. The first settings bundle, `docs/settings/2026-12-31/`, now exists. Its 21 questions are answered and wait for the settings step, so its gaps are open work, not #141 to #147 findings |
| standalone-windows, preview-mode, skinning, frame-layering | Close controls go through the one wrapper (`core/CoreSetup.lua:328`). No literal strata or absolute frame level, no `EllesmereUIDB`. In-game look is the owner's to check |
| debug-logging | The first coverage bundle, `docs/debug-coverage/2026-12-31/`, now exists: 13 rows, answered, waiting for the debug step. They are that step's and are not filed twice here |
| performance | 93 budget lines. `testStart` is over its API ceiling: LH-113. Time budgets could not be judged (see `03_EVIDENCE.md`) |
| automated-tests | Newest bundle `20261226-122922` is 123 commits behind HEAD: LH-87, LH-110 |
| documentation | The map covers every live doc and names every store; LH-108 is closed. Quirks blocks for both clients equal the v2.153.1 catalogs. Hub 489 lines: LH-60. README Usage 1300 words, largest sub-section 252 |
| audit-review-history | Every vendored tag has a bundle; four lack `05_SUMMARY.md`: LH-109, LH-112 |
| localization, clients, packaging, lint, line-endings, launcher, public-api, versioning-git | Compliant, or covered by a ratified register row |
