# 01 — Current state

**Addon:** Ka0s Loot History (`LootHistory`), `## Version: 1.5.0`, `## Interface: 120105, 16001` (`LootHistory.toc:1`, `:5`).
**Audited against:** Ka0s WoW Addon Standard **v2.127.0 (2026-12-07)** (`standards/STANDARDS.md:1`).
**Source of the rules:** the sibling checkout `../WowAddonStandards` at **`969d90b85ff0d81d1f0e1d3cd3eb2d8ef96cd27f`**, used because
all three sibling checks passed: `git status --porcelain` printed nothing, `git rev-parse HEAD` equals
`git ls-remote origin refs/heads/master` (`969d90b…`), and no fetched copy was made to diff against. `AUDIT.md`, `standards/STANDARDS.md`,
the 32 section files its Sections list links (`grep -oE '\]\(standards/[a-z0-9-]+\.md\)' standards/STANDARDS.md | sort -u | wc -l` → 32)
and `standards/ADDONS.md` were read from that tree.
**Tree audited:** `5cebd105ae8fba2d663458d74c9b37e6a2aa8db4` on branch `feat/2026-12-08-collection-sweep`, clean at the start. During the
run `git status --short` began showing an untracked `docs/reviews/2026-12-08/`, written by a concurrent review pass; it is not part of the
audited tree and nothing here counts it. Read-only: this folder is the only write.
**Run date:** 2026-12-08. `docs/audits/2026-12-08/` did not exist, so this is the day's first bundle. Prefix **`LH-`** (reused). The
highest ID issued before this run is `LH-89` (`docs/audits/2026-10-07/`); new rows start at **LH-90**.

**Tooling.** Every `luacheck`, `lua tests/run.lua` and complexity run went through `~/.claude/dev-copilot/bin/ka0s-bounded`.
Lua 5.1, Luacheck (0/0 over 256 files), lizard present (`/home/tushar/.local/bin/lizard`), test kit revision **71**
(`tests/_kit/framework.lua:20`).

## Repository kind

**Addon.** The repo has a root `.toc` and is row "Ka0s Loot History" of `ADDONS.md`'s addons table (`standards/ADDONS.md:28`):
Clients **`Retail · Forever`**, launcher entries `Enabled · Locked · Test mode · Sim mode · Show window (the History browser) · Farm session`,
skin preview `test`, Sim mode checkbox `next to Test mode`. The whole addon rule set applies.

## Snapshot, section by section

### layout
- Modular skeleton: `core/`, `defaults/`, `locales/enUS.lua`, `modules/`, `settings/`, `media/`, `libs/`, `tests/`, `tools/` (the
  seed-validation tool, `.pkgmeta`-ignored), `docs/`. Root `Bindings.xml` beside the TOC, not in the TOC or `.pkgmeta`.
- Authored Lua census (`git ls-files '*.lua' | grep -vE '^(libs/|tests/_kit/)'`, `tests/` included, `libs/` and `tests/_kit/` excluded):
  **256 files, 114,887 lines, 0 over the 1500 cap, 24 in the 1000–1500 band**. Largest: `tests/test_browsertable.lua` 1499,
  `core/Database.lua` 1498, `settings/Schema.lua` 1480. No generated-data exemption declared.
- The `### Files over the 1500-line cap` census sits under `## Documented deviations` (`docs/ARCHITECTURE.md:832`), reads
  "Nothing is over the cap today", and its figures (1499 / 1498 / 1480, dated 2026-12-07) match the tree. Gate:
  `{ name = "test_layout_cap", dir = "tests/_kit/" }` (`tests/run.lua:283`).
- Logo `media/logos/loothistory.logo.128.tga`: TGA type **2**, **128×128**, **32** bpp (header read with `od`).

### toc-file
- Field order per `toc-file-§1`; dual-client `## Interface: 120105, 16001` with no load-gating line (`toc-file-§3`, clients `Retail · Forever`).
- `## SavedVariables: LootHistoryDB, LootHistoryPerfDB`; `## OptionalDeps` names `EllesmereUI` (skinning-§5); `## X-Curse-Project-ID: 1607560`.
- `libs\LibKa0s\LibKa0s.xml` listed once (`LootHistory.toc:29`). 52 `LOAD-BEARING` comments (`grep -c 'LOAD-BEARING' LootHistory.toc`), and the
  `# Modules` group now opens with a `CONVENTIONAL` statement for every unannotated `modules\` line (`LootHistory.toc:148-150`). A
  heuristic sweep of the unannotated `modules\` files for file-scope binds of sibling-published tables found only each file's own
  table and `NS.GainFeed`, whose position is annotated (`LootHistory.toc:153-156`). The 2026-10-07 rows LH-78…LH-81 and LH-58 are closed.
- `test_toc_paths` is declared (`tests/run.lua:285`) on kit 71 and the suite is green.

### library-stack
- Vendored: LibStub, CallbackHandler, Ace3 (Addon, Event, Timer, Console, DB, GUI, Config, DBOptions), LibSharedMedia, LibDataBroker,
  LibDBIcon, LibKa0s (whole folder). No `externals:` (`.pkgmeta`).
- Provenance `Bundles [LibKa0s](…) v1.128.0 (MIT).` at `CLAUDE.md:60`; `LibKa0s icons: all (icon browser).` at `CLAUDE.md:61`; no
  `LibKa0s sounds:` line (so `none`). None in `README.md`. v1.128.0 is above every floor this run checks.
- `diff -r` against `../LibKa0s` **at tag v1.128.0** (`git archive v1.128.0 LibKa0s testkit`): ship payload — one line,
  `Only in …/LibKa0s/media/sounds: callout`, which is the sound declaration (`none`) working; `media/icons/` identical (`all`).
  Test kit — empty. No #45/#48.
- Adopted majors (from `LibStub("LibKa0s-…-1.0"` call sites): Bus, Charts, Compat, Core, DebugLog, Env, Feed, IconBrowser, Item, Launcher,
  Lifecycle, Media, Options, Perf, Pool, Schema, Sim, Skin, Slash, Tooltip, TooltipBlock, Widgets.
- The 2026-10-07 owed-at-adoption items are all adopted: `D:Report` (`settings/Slash.lua:268`), `HeaderButtons` (`modules/Browser.lua:89-114`),
  `Sim.Sample` (`core/SimSeam.lua:137`), `extraEntries` (`core/LauncherSetup.lua:314`), `PlaceBeside`/`PlaceAttached` (3 call sites),
  `O.IconChooser` (`settings/PanelToastLayout.lua:999`).

### architecture / savedvariables
- Idempotent publishes throughout; `modules/AnalyticsCharts.lua:2` now carries `NS.Analytics = NS.Analytics or {}` (LH-82's MUST half closed).
  File-load reaches into sibling tables remain at `modules/Escrow.lua:26`, `:186-189`, `modules/Timeline.lua:25`, `settings/Panel.lua:607` (LH-82, SHOULD NOT).
- `docs/schema.md:611` names every writer of `holdings` (Flush, ForgetHolder, MarkLoginGenesis): LH-86 closed. `probe` is named at `docs/schema.md:608`.

### clients
- `Retail · Forever`: dual TOC, no gate. Client questions route through `NS.Compat` (LibKa0s-Compat-1.0). One breach: the library-absent
  branch of `core/CompatClient.lua:32-44` reads `WOW_PROJECT_ID`/`_MAINLINE`/`_CAMELOT` itself (LH-95).
- Suite green under both profiles: Retail 3285/2 skipped/3287, Forever 3264/23 skipped/3287 (`03_EVIDENCE.md`). `ForeverDB` grep: no hit.
- Per-client feature table in `docs/module-map.md` (spilled with *Module Map*, `docs/ARCHITECTURE.md:58-63`).

### events-frames-taint
- Every registration goes through `core/Dispatch.lua`'s rows and `NS.SafeRegisterEvent` (`core/Dispatch.lua:93`, `core/CoreSetup.lua:314-316`);
  rejected names reach `/lh debug events` and the report.
- Hooks: 18 Blizzard targets (`modules/Attribution.lua:671-676`, `modules/AttributionOut.lua:151-167`), all presence-gated through
  `Compat.Hook` (`core/Compat.lua:942-951`). Each was looked up in Gethe/wow-ui-source `live` @ **`440c243`** (sparse clone): 10 in the
  generated API documentation, 7 legacy globals called by FrameXML (e.g. `MerchantFrame.lua:648` `BuyMerchantItem`,
  `MailFrame.lua:1175` `TakeInboxItem`, `MerchantFrame.xml:268` `RepairAllItems`). None absent (`events-frames-taint-§9` compliant).
- `events-frames-taint-§10`: no hook body calls a Blizzard handler; the toast modifier click runs `HandleModifiedItemClick` from the player's own click.
- `events-frames-taint-§11`: no `SendChatMessage` / `macrotext` — not applicable.
- Bus: 6 `Ka0s_LootHistory_*` messages, all constants in `core/Constants.lua:632-647`, PascalCase tails, no literal at a call site.

### slash-commands (and the disabled state)
- `NS.COMMANDS` (`settings/Schema.lua:1329-1479`): 29 rows; `enable`/`disable` write `settings.enabled` through `Sl:CliSet`
  (`:1369-1370`); `diagnostics` one row (`:1443`), tested first in `debug` (`:1426`); `skin` directly after `config` (`:1338`).
- **`probe` is not a top-level verb**; the probe lives only at `/lh debug probe` (`:1412`, `:1427-1429`) and prints to chat
  (`modules/Probe.lua:500-517`) (LH-91).
- Stand-down: one `LibKa0s-Lifecycle-1.0` latch, holds `disabled` + `perf` (`core/LifecycleSetup.lua`). AceDB profile callbacks
  (`core/LifecycleSetup.lua:373-381`) are slash-commands-§7's named survivors. `hooksecurefunc` bodies gate on the latch
  (`modules/Attribution.lua:154-157`, `modules/AttributionOut.lua:143-146`).
- **One timer survives a stand-down:** the skin-notice combat retry, `C_Timer.After(NOTICE_RETRY, …)` (`core/SkinSetup.lua:571-576`),
  the instance v2.127.0's `AUDIT.md` names (LH-93).
- `tests/test_disabled.lua` (1152 lines) is listed in `tests/run.lua:159` and walks steps 1–10 with `-- red under:` comments
  (`:259`, `:553`, `:945`). **Step 6 never fires unconditionally**: it uses the registration-respecting `M.__fire` and asserts the reach
  is **0** (`:572-576`), not `__fireUnconditional` ≥ 1 per event (LH-94).

### launcher
- One object (`core/LauncherSetup.lua`), `label = NS.BRAND` = `"Ka0s Loot History"` (`:260`, `core/Namespace.lua:13`); the descriptor
  passes `isEnabled`/`setEnabled`, `isLocked`/`toggleLock`, `isTestMode`/`toggleTestMode`, `isWindowShown`/`toggleWindow`, `isSimMode`/`toggleSim`
  and one `extraEntries` row *Farm session* (`:285-329`), matching the roster. `onTooltipShow` adds only the record count (`:339-342`).
- `Bindings.xml`: four `CLICK …:LeftButton` lines, `category="BINDING_HEADER_LOOTHISTORY"` on each; the fourth's `default="CTRL-ALT-L"` is a ratified row.

### options-ui / skinning / preview-mode / standalone-windows / frame-layering
- Master controls composed by `O.MasterControls` (`settings/Schema.lua:80`) with `notes`, sim pair and `minimapPath = "minimap.shown"`.
- Skin owner registered; picker spec `mode = "test"` (`core/SkinSetup.lua:446`) matches the roster; kit gates `test_skin_values` /
  `test_skin_switch` declared (`tests/run.lua:288-289`) and green.
- `W.TestStrip`/footer through `NS.MakeTestStrip` / `NS.MakeFooter` (`modules/Browser.lua:594`, `:747`); the farm panel carries test and sim strips (`modules/FarmPanel.lua:432-436`).
- Close controls: one wrapper (`core/CoreSetup.lua:294-296`), every other hit a call to it. No `SetFrameStrata("`, no absolute
  `SetFrameLevel`. No `ANCHOR_CURSOR`; the one `ANCHOR_RIGHT` is on a Blizzard Settings-canvas page (`settings/PanelAuction.lua:156`), out of scope.
- **Pre-release scope note.** The last release is `1.5.0-release` (`68290f67`, 2026-10-09), before v2.87.0. Rules owed "from the addon's
  first/next release after vX" (localization-§7 v2.93.0, options-ui-§21/§22 vocabulary v2.88.0/v2.93.0, frame-layering v2.88.0, the
  preview-mode release re-look v2.87.0) have not bound yet; this run recorded the greps where cheap (49 non-ASCII and 63 decimal-escape
  hits in string or code lines over `core modules settings locales`, comments excluded) but files nothing under them. Rules bound by the
  re-vendor tag (v1.128.0) were checked.
- **Not exhaustively re-walked this run:** options-ui content checks (a)–(m) row by row, and skinning (c)/(h)/(k) literal-by-literal reads.
  The addon's own settings, skin and kit-gate suites are green over them; nothing here is claimed compliant beyond what `03_EVIDENCE.md` cites.

### localization
- `locales/enUS.lua` only; partial routing ratified (`localization-§1` row).

### debug-logging
- DebugLog descriptor with stub (`core/DebugLogSetup.lua`); diagnostics both forms, no alias, no host `SetEnabled` around it; `diagnosticsEnablesLogging` unset.
- `test_diagnostics_contract` declared (`tests/run.lua:296`).

### testing
- Retail **3285 passed, 0 failed, 2 skipped, 3287 total**; Forever **3264 passed, 0 failed, 23 skipped, 3287 total**; both exit 0.
- `docs/test-cases.md` Totals: Skipped 2, **Total 3285**; README badge `3285/3285` agrees (LH-88 closed).
- `tests/test_surface_parity.lua` has 22 cases, Perf now among them (`:338`); no case for Launcher, Charts, IconBrowser, Tooltip, TooltipBlock (LH-68).
- All nine vendored kit suites declared (`tests/run.lua:271-300`).

### performance / automated-tests
- Harness wired (`core/PerfSetup.lua`), `/lh perf` registered (`settings/Schema.lua:1448`).
- Complexity at HEAD (runner, `--suite complexity --no-bundle`): **6 warnings, max CCN 28, 12793 functions**, verdict green; the runner
  itself reports "newest bundle 20261104-042200 measured 0b42d72, **390** commit(s) behind HEAD". That bundle reads 0 warnings / max 15 /
  6363 functions / bandFiles 10 / crashedFiles 0. Last release bundle `20261009-191728` (1.5.0). LH-87.

### lint
- `luacheck .`: **0 warnings / 0 errors in 256 files**; `exclude_files` narrows to `libs/`, `docs/audits/`, `docs/reviews/`, `_dev/`,
  `tests/_kit/`; no top-level `ignore` (`.luacheckrc:9`, `:11-23`).

### packaging
- `.pkgmeta` checks (a)/(b)/(c): nothing printed. `.superpowers` and `.pytest_cache` listed; `tools`, `media/screenshots`, `CLAUDE.md`, `DEPENDENCIES.md` ignored.

### line-endings (`.gitattributes`)
- Pin `* text=auto eol=crlf` (client-bound, correct kind), both carve-outs, 20 binary lines; body **byte-identical** to `line-endings-§5`'s
  84-line client-bound canonical (`diff` empty). Working tree: **0** of 6982 tracked files disagree with the pin. `test_eol` declared (`tests/run.lua:279`).

### Root doc set
- `README.md` (181 lines): H1 `# Loot History` (brand dropped, allowed since `## Title` and `label` carry `Ka0s Loot History`); five badges,
  standard badge bare; "Supports Retail and WoW Forever." opens the description; no logo, no numbered list, no font text, no library
  inventory; `## Usage` names `/lh skin` in prose and closes on one sentence (LH-71 closed); `## Reporting a bug` verbatim; Version
  History rows `- `-prefixed (LH-83 closed); `## Credits` credits Open Iconic, Phosphor and Game-icons with authors and the modification
  statement. The description runs four paragraphs plus a table (LH-97).
- `CLAUDE.md`: stub in the mandated order, provenance and icons lines adjacent.
- `DEPENDENCIES.md`: the complexity line now names the runner (`DEPENDENCIES.md:151`; LH-84 closed).

### docs/
- Tier 1: all six present. Tier 2: `slash-dispatch`, `midnight-quirks`, `forever-quirks`, `compat-layer` (116 shims), `message-bus`,
  `profiles`, `debug`, `perf-analysis/README`, `known-limitations`, `forever-probes` present; `taint.md` *Not applicable* (Taint notes 36 lines).
- Quirks blocks: `docs/midnight-quirks.md:7` stamped `quirks catalog v2.127.0`, `docs/forever-quirks.md:5` stamped
  `forever quirks catalog v2.127.0`; both blocks identical to the section files (blank lines ignored).
- `## Documentation map` (`docs/ARCHITECTURE.md:688-746`): four tables in order, every live `.md` under `docs/` registered once, no dangling row;
  the out-of-scope sentence uses `documentation-§3`'s list (LH-85 closed). **`forever-probes.md` is registered in Tier 3** (`:744`), not Conditional (LH-90).
- Hub: **873 lines**; no mandated section over ~60 (the largest, Settings schema and Slash commands, 49 each); the length is in
  non-mandated sections — Skins 159, Public API 101, Tooltip placement 51, The simulator 43 (LH-60, narrowed to the SHOULD).
- No non-canonical Tier 1/2 filenames; no `file-index.md`, `conventions.md`, `complexity.md` or `docs/perf-runs/`.
- `docs/superpowers/`: 34 files added since 2026-10-07; 5 HTML mockups under `specs/` and 3 plans with no matching spec (LH-99).

### Register and issue store
- `## Documented deviations` (`docs/ARCHITECTURE.md:747`): **9 rows**, every trigger evaluated, none fired (`02_DEVIATIONS.md`, bottom).
- Issues (`gh issue list --state all --limit 200`): 51; open #9, #11, #16, #17 (`state:triaged`), #49 (`state:untriaged`), #34 (no `state:`
  label — the ordinary stray). `state:will-not-do`: #18, #19, #20, #21, #22, #29, #41; each is a register row, a retirement note, a
  "never a row" note or a declined feature; #41 was closed as superseded by LibKa0s#123 (and the chooser it wanted is adopted), not a
  rule decline. No `[status]` prefixes; no `docs/pending/LEDGER.md`.
- Re-vendor store: 86 recorded tags vs 89 vendored since 2026-08-25; **v1.125.0, v1.126.0 and v1.128.0 have no bundle** (LH-96).
