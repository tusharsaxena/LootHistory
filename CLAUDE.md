# CLAUDE.md — Ka0s Loot History

**Ka0s WoW addon.** Adheres to the **Ka0s WoW Addon Standard** —
<https://github.com/tusharsaxena/WowAddonStandards>

## Standards compliance (read first)

This repo is built to the **Ka0s WoW Addon Standard** (URL above). All development here — features,
refactors, doc changes — MUST conform to it. The standard is the source of truth for layout, TOC
shape, the Ace substrate, schema-driven settings, slash/prefix conventions, locales, Compat,
tests/lint, and doc structure.

**If a change would deviate from the standard, STOP and flag the deviation explicitly.** Do not
silently deviate and do not silently "fix" to match. Surface it and let the user decide which of
two things it is:

1. **An accepted deviation** — this addon intentionally differs; record it as a row in
   [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) → `## Documented deviations`, shaped
   `| Rule | What differs | Why | Decided | Re-check trigger |`, where Rule is the `filename-§N`
   reference. That register is the single home: the reasoning may live in
   this repo's GitHub issues or an audit bundle and the row cites it, but a
   deviation not in the register is not ratified.
2. **A change to the standard itself** — the standard's definition should evolve; the update belongs
   upstream in the WowAddonStandards repo, after which this addon conforms to the new rule.

When in doubt, treat conformance as a hard requirement and ask.

## Read the docs

This file is a stub (documentation-§2). The full context lives in `docs/` — read these before
touching code:

- **[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)** — what this addon is: module map, data model,
  message bus, slash surface, event wiring, taint notes, known limitations, the documented-deviations
  register, and the **`## Documentation map`** listing every page under `docs/` (`documentation-§3`). **Start here.**
- **[docs/testing.md](docs/testing.md)** — how to verify: the headless harness, the mock, the vendor
  gate, lint, and the green gate.
- **[docs/data-flow.md](docs/data-flow.md)** — **required** before touching capture or source
  code (the `CHAT_MSG_LOOT` + `lootContext` engine).
- **[docs/common-tasks.md](docs/common-tasks.md)** — the file-by-file rules: namespace preamble, module
  publishing, object pooling, hot-path upvalues.
- **[DEPENDENCIES.md](DEPENDENCIES.md)** (root) — the toolchain contract: what to install to run,
  test or release this addon.
- Everything else — `scope.md`, `module-map.md`, `schema.md`, `profiles.md`,
  `message-bus.md`, `browser.md`, `farm.md`, `debug.md`, `disabled-state.md`, `settings-panel.md`, `slash-dispatch.md`, `compat-layer.md`,
  `midnight-quirks.md`, `forever-quirks.md`, `forever-probes.md`, `performance.md`, `combat-path-sweep.md`, `smoke-tests.md`, `test-cases.md`,
  `automated-tests/`, `perf-analysis/` — is listed in ARCHITECTURE.md's `## Documentation map`, which also records which conditional docs do not apply here.

## Green gate

Run `lua tests/run.lua`, `KA0S_KIT_CLIENT=forever lua tests/run.lua` (Retail and WoW Forever,
both 0 failed; clients-§6) and `~/.claude/dev-copilot/bin/ka0s-bounded luacheck .` (0/0; the
kit bounds the suite on load, and `luacheck` loads no kit, so it runs through the bounded
runner, testing-§15) before every commit, plus `python3 -m pytest -q tools/seeds` (the seed tool's
cases, [docs/validate-seeds.md](docs/validate-seeds.md)'s `## Gate`; `python3 -m unittest discover
-s tools/seeds` without pytest); in-game checks are in [docs/smoke-tests.md](docs/smoke-tests.md).

## Vendored LibKa0s

Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.122.0 (unreleased, branch feat/2026-11-29-lh-feedback) (MIT).
LibKa0s icons: ban, chat, chevron-down, chevron-right, chevron-up, circle-check, clear, close, confirm, copy, eye, fullscreen-enter, fullscreen-exit, graph, info, lock, media-pause, media-play, move, reset, search, segment, settings, sort-down, sort-up, spreadsheet, star, unlock, volume-high, ph:timer.

That is the Ka0s-owned shared library behind the chat printer, the debug console, the
slash-command interface, the settings panel and the filter-bar dropdowns, vendored whole-folder
into `libs/LibKa0s/` with its test kit under `tests/_kit/`, apart from `media/icons/`, which holds
only the icons the declaration line above names. That line is what the tag's `tools/prune-icons.lua`
and the vendor gate read. A mark the library draws for this addon (`close`, `copy`, `clear`,
`info`, the scroll bar's `chevron-up` and `chevron-down`, the skin picker's `eye`, `settings` and `reset`, the icon picker's `search`,
the reorder list's `move`, the sound row's `volume-high`) or one this addon passes in (the History
window's header `lock`, `unlock` and `ph:timer`, the farm panel's `ph:timer`, `fullscreen-exit`, `fullscreen-enter`, `media-play` and `media-pause`, the farm session lists' `star`, the reorder handles' `segment` on the AH price table and the Tooltip page's segment editor, that editor's per-container `reset`, among others) that is missing from the line resolves to a path, draws blank,
and leaves every suite green.

The provenance line is not decoration. `tests/test_vendor_sync.lua` greps this file for it, resolves the tag
it names, and diffs both vendored payloads against what LibKa0s published at that tag — so a
provenance line and a payload that disagree fail the run. **Bump the line and re-vendor the bytes in
the same commit**; a maintainer's question about which build carries which library is answered here
rather than in the player-facing README.

An unreleased re-vendor writes the line as `v1.79.0 (unreleased, branch <name>)`, and the gate then
compares the payloads against that branch's head in the sibling checkout, because no tag carries
them yet. The re-vendor of the tag puts the line back in its tagged shape.
