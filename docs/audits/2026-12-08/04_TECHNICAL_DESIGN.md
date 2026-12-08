# 04 — Technical design

Keyed to `02_DEVIATIONS.md`. Read-only audit: nothing here is applied; a separate remediation run executes `05_EXECUTION_PLAN.md`.

## A. The stand-down timer (LH-93) — the one reachable defect

**Shape.** Replace the bare `_G.C_Timer.After(NOTICE_RETRY, …)` in `NS.MaybeShowSkinNotice` (`core/SkinSetup.lua:571-576`) with
`NS.After(NOTICE_RETRY, …)`. `NS.After` (`core/LifecycleSetup.lua:65-76`) returns a cancelable handle and records it in the `live`
set that `NS.CancelDeferrals` drops on every stand-down (`:156`), so the retry is canceled by the existing seam, not a second teardown
(anti-pattern #85's other face). Keep `noticeWaiting` cleared on cancel: either clear it in the stand-down path or have the retry's
body clear it before the stood-down check, so a stand-up re-arms cleanly.

**Load order.** `core/SkinSetup.lua` loads above `core/LifecycleSetup.lua` (`LootHistory.toc:96`, `:107`). The call is at run time
(the notice is asked from `OnEnable`/the preset picker's close), so a late-bound `NS.After` read inside the function is enough; do not
bind it as a file-scope upvalue.

**Test.** Extend `tests/test_disabled.lua` step 4 (`:485`) to arm the notice in combat (mock `InCombatLockdown` true, a fresh notice
store), disable, advance the timer mock, and assert no `store.set` and no armed timer. `-- red under: the bare C_Timer.After retry`.

**Risk.** Low. The retry still fires while the addon is up.

## B. The probe verb (LH-91, LH-90, LH-92) — one change to the probe surface and its sheet

**Verb.** Add `{ "probe", NS.L["Record client facts for the WoW Forever probe sheet: probe start|stop|status|clear"], function(rest) return NS.Probe.OnVerb(rest) end }`
to `NS.COMMANDS` (`settings/Schema.lua`), placed with the diagnostic rows (after `diagnostics`). Keep `debug probe` routing to the
same `NS.Probe.OnVerb` (the MAY alias). The help row shows `probe`.

**Read-out.** `status` builds its lines through `NS.DebugLog:Report("Probe", title, function(out) … end)` with one chat pointer
(debug-logging-§15), as `settings/Slash.lua:268` already does for holdings. `start`/`stop`/`clear` acknowledgements stay one chat line.

**Live while disabled.** A MAY. If taken, add `probe` to `LIVE_WHILE_DISABLED` / the descriptor's `liveVerbs` (`settings/Slash.lua:435`)
and to `tests/test_disabled.lua`'s `HOST_LIVE` (`:613`); otherwise it is a feature verb and refuses on one line like the others.

**Docs in the same commit.** `docs/forever-probes.md` names `/lh probe …` (keeping the alias); `docs/slash-dispatch.md`, the hub's slash
table (`docs/ARCHITECTURE.md:202`) and `docs/schema.md:608` follow. **LH-90:** move the `forever-probes.md` row from Tier 3
(`docs/ARCHITECTURE.md:744`) into `### Conditional` with Status `Present` and its trigger. **LH-92:** blank P6's `Result:`
(`docs/forever-probes.md:116`) and move the "nothing here reads the vault" reasoning into the entry's prose, or drop P6 if it is not this
addon's probe; only the owner writes a `Result:`.

## C. Test strength (LH-94, LH-68)

**LH-94.** In step 6, keep the registration-respecting survey as an extra assertion if wanted, but add the required one: for each
`r` in `R_on` (and `PLAYER_REGEN_DISABLED`), `local n = M.__fireUnconditional(r.target, r.event)`, `assertTrue(n >= 1, …)` per event,
then the three zero assertions. Where a handler is registered under a method name the kit revision cannot find, call the registered
handler directly (§7 step 6's own fallback). Comment: `-- red under: a capture handler that writes while the latch is held (drop its stoodDown() guard)`.

**LH-68.** Five cases in `tests/test_surface_parity.lua`, each with `-- members from: grep -rno "<seam>[:.][A-Za-z]*" core/ modules/ settings/`:
Launcher (`NS.Launcher`), Charts (`Analytics._chartsLib` / `NS.MakeLineChart`), IconBrowser (`NS.IconBrowserLib`), Tooltip and
TooltipBlock (call-time `LibStub` reads in `core/Compat.lua` / `core/CompatTooltip.lua`; the degraded arm asserts the nil branch answers
every member the host reaches). Degraded arm from `tests/degraded_env.lua`'s partial file list, never a hand stub.

## D. Compat stub (LH-95)

`core/CompatClient.lua:29-44`: the stub answers `IsForever → false`, `IsRetail → false`, `ClientKey → nil`, `ForClient(nil) → true`
per the Compat absent table. Remove `WOW_PROJECT_ID`, `WOW_PROJECT_MAINLINE`, `WOW_PROJECT_CAMELOT` from `.luacheckrc` read_globals (keep
`GetBuildInfo` for `ClientBuild`). Update the degraded cases in `tests/test_compat_routing.lua`. **Risk:** on a library-less install
per-client features gated `ForClient` fall to "both"/none per the absent table — that is the documented degraded behavior.

## E. Records (LH-96, LH-87)

**LH-96.** One span bundle `docs/revendor/<date>-v1.124.1-v1.128.0/` (`01_DELTA.md` line 1:
`Delta: LibKa0s v1.124.1 -> v1.128.0 (span: v1.125.0 v1.126.0 v1.128.0)`), via `/dev-copilot:wow-revendor-libka0s`'s bundle shape;
no per-tag reconstruction of deliberation that did not happen.

**LH-87.** At the next release: run the full sighted battery (a bundle, not `--no-bundle`); rule on or refactor the six warned functions
(characterization test first; `FD.LogTip` is a flat kind dispatch and suits a module-level dispatch table, `Attribution.Consume` splits
its window, context and fishing arms into named helpers); disposition all 24 band files and peel `core/Database.lua` (migrations file) and
`tests/test_browsertable.lua` (the reputation/appearance cases) before either grows. The runner writes `RESULTS.md`; only the Disposition
column is the owner's.

## F. Docs (LH-97, LH-60, LH-98, LH-99) and code hygiene (LH-82, LH-77, LH-89)

- **LH-97.** README description to the supported-clients sentence plus one or two paragraphs and the table; the Reputation/Appearance and
  Certain/Inferred paragraphs move under `## How attribution works`. De-AI pass (documentation-§1).
- **LH-60.** New Tier 3 docs, each registered in the map: `skins.md` (the hub's *Skins* 159 lines, *Intentional exceptions* included),
  `public-api.md` (*Public API (v1)*), and *Tooltip placement* / *The simulator* folded into `browser.md` / a `simulator.md`. The hub
  keeps one line and one link per moved section. Mandated sections stay. Target: under ~400 lines.
- **LH-98.** Date each count (`as of <date>`) or replace it with the command that reproduces it.
- **LH-99.** Nothing to rename. The next pair puts mockups under `docs/superpowers/research/` and writes plan and spec under one topic.
- **LH-82.** Reconciler reads `NS.Escrow`'s step lists at call time (or Escrow registers from an init the Reconciler calls); `TM.TOTAL` and
  `NS.Schema.MASTER_GROUP` read inside their functions. Re-mark the three TOC lines conventional where that makes them so.
- **LH-77 / LH-89.** Opportunistic: printer arguments instead of pre-formatting; build `LOGO_PATH` from the first vararg.

## G. Adoption declines — where they go (owner direction, this run)

The owner's direction relayed with this run: **an adoption decline is not filed as a GitHub issue**; every such decline is collated in
one place in the repo's documentation, for the owner to review later. This run found **no** adoption decline to record (every
owed-at-adoption item is adopted; #41 was closed as superseded by LibKa0s#123, and its chooser is adopted, so it is not a decline). The
remediation run therefore files no issue for one. If a later step declines an adoption, the record goes in that collated documentation
section, not the issue store — and, where the decline departs from a MUST or SHOULD, it still needs its `## Documented deviations` row,
because a deviation not in the register is not ratified (`documentation-§3`); the collation is the review list, the register the ratification.

## Ordering constraints

1. A (LH-93) first: the only reachable defect, self-contained.
2. B before C's step 7 edit: the new `probe` row changes `tests/test_disabled.lua`'s live/feature lists.
3. D independent. E (LH-96) independent; LH-87 at release.
4. F last; LH-60's moves touch the map rows that B's LH-90 edits, so do B first.
