# Dependencies

Everything you need installed to run, develop, test or release **Ka0s Loot History**, with commands
that work on **WSL2 / Ubuntu** — the environment this addon is developed in. Required by
`documentation-§7` of the [Ka0s WoW Addon Standard](https://github.com/tusharsaxena/WowAddonStandards).

This file answers **what to install**. [`docs/testing.md`](docs/testing.md) answers **how to verify**;
neither repeats the other. Every entry below names the evidence for itself — a file:line, an import,
or a documented command. Nothing is listed on a hunch.

---

## 1. Runtime (in-game) — what a player needs

**World of Warcraft: Retail or WoW Forever.** One unsuffixed `LootHistory.toc` carries both
numbers, `## Interface: 120107, 16001` (Retail 12.1.7 Midnight, WoW Forever 1.60.1), and no
load-gating line (toc-file-§3, the roster's `Retail · Forever`). Evidence: the TOC's first line,
mirrored by the README's `[wow]` badge in its badge row and pinned by `tests/test_client_shape.lua`.
What one client lacks (the warband bank, Mythic+ and the sources WoW Forever has no content for) is
gated per feature, in `docs/module-map.md`'s per-client feature table (clients-§4).

**Nothing else.** Every library the addon uses is **vendored** under `libs/` and committed, so the
player installs one addon and no dependencies. `LootHistory.toc` declares
`## OptionalDeps: Ace3, LibStub, CallbackHandler-1.0, LibSharedMedia-3.0, LibDataBroker-1.1, LibDBIcon-1.0, EllesmereUI`
— that line exists only to fix **load order** when a player happens to have those libraries as
standalone addons; the copies under `libs/` (loaded by the TOC's `# Libraries` block) are what the addon
actually uses (`library-stack`). The Ace3 set includes AceConfig-3.0 (with its Registry, Cmd and
Dialog parts) and AceDBOptions-3.0, which only the Profiles settings page uses (`options-ui-§3`,
`settings/Profiles.lua`), copied from the same Ace3 release the rest of the collection vendors.
EllesmereUI is the exception on that line: a separate addon, never vendored and never required,
listed so it loads first when the player has it, because the Skin tab offers it as a skin source
(`core/SkinSetup.lua`).
There is no `## Dependencies` line, and there must not be one.
Ace3: WoWUIDev/Ace3@ac3d1225 (untagged master; LibKa0s#76).

- **Large data: none** (performance-§14). Ka0s Loot History has no LoadOnDemand dependency and reads
  neither ForeverDB nor QuestieDB: no `*LoadAddOn` call outside `libs/` and `tests/`, which the kit's
  `test_foreverdb_loads` suite (declared in `tests/run.lua`) checks on every run. Its largest data is
  its own SavedVariables history; the reads over it are kept, read on and stepped as
  [docs/performance.md § How the browser fits the budgets](docs/performance.md#how-the-browser-fits-the-budgets-pl-r-loothistory)
  describes.

### Optional in-game integrations (addons, not tooling)

The AH-price columns read three third-party addons **if they are installed**, and are silently
skipped if not. Each is presence-gated at the call site, so none of them is required:

| Addon | Global probed | Evidence |
|-------|---------------|----------|
| Auctionator | `Auctionator.API.v1` | `modules/AuctionPrice.lua`, `fetchAuctionator` and `AuctionPrice:IsProviderAvailable` |
| TradeSkillMaster | `TSM_API.GetCustomPriceValue` / `.ToItemString` | `modules/AuctionPrice.lua`, `fetchTSM` and `AuctionPrice:IsProviderAvailable` |
| OribosExchange | `OEMarketInfo` | `modules/AuctionPrice.lua`, `fetchOribos` and `AuctionPrice:IsProviderAvailable` |

All three are whitelisted in `.luacheckrc`'s `read_globals` with the comment "third-party
AH-pricing addon globals (presence-gated)". Each fetch is `pcall`-guarded, so a broken provider is
skipped rather than fatal. They are deliberately **not** in the TOC's `## OptionalDeps` — the addon
never touches them at load, only when a price is gathered.

---

## 2. Development — what a contributor installs

| Tool | Version | Why it is needed | Verify |
|------|---------|------------------|--------|
| **Lua** | **5.1 — a hard requirement** | The headless harness `setfenv`s every loaded chunk into a mock environment (`tests/_kit/loader.lua`, `Loader.load` and `Loader.loadSource`; the Lua-5.1 soundness argument is written out in the comment above `Loader.uncache`). `setfenv` was **removed in Lua 5.2**, so the suite does not run on 5.2+ — this is a requirement, not a preference. It also matches the client: WoW runs Lua 5.1 (`docs/testing.md`, *Testing*). | `lua -v` → `Lua 5.1.x` |
| **luacheck** | any recent (developed against 1.2.0) | The lint gate, `~/.claude/dev-copilot/bin/ka0s-bounded luacheck .`, must report 0 warnings / 0 errors before every commit (`docs/testing.md`, *The green gate*). Config is `.luacheckrc`. | `luacheck --version` |
| **`ka0s-bounded`** | installed with the dev-copilot plugin | `~/.claude/dev-copilot/bin/ka0s-bounded`, the bounded runner. `luacheck` loads no kit, so the lint gate runs through it, and long Lua runs can too. Exit 124 is its time limit and 137 a kill. | `ls ~/.claude/dev-copilot/bin/ka0s-bounded` |
| **lizard** | any recent (developed against 1.24.0) | Drives the `complexity` suite of the automated-test run at release (`automated-tests`; see "The complexity report" in [`docs/testing.md`](docs/testing.md)). **Optional** — its absence means the committed report is stale, not that the addon is broken. The headless suite's `test_lizard_sighted` end-to-end case (`tests/_kit/test_lizard_sighted.lua`) also runs it, and reports a skip when `lizard` is not on `PATH`. | `lizard --version` |
| **git** | any recent | Beyond version control: `tests/_kit/vendor_sync.lua`'s `gitOut` shells out to `git -C ../LibKa0s …` (and `gitShowMany` for the `cat-file --batch` bulk read, `shippedNames` for `ls-tree -r`) to prove the vendored payload matches the LibKa0s tag `CLAUDE.md` names. Without `git` on `PATH` those cases skip rather than fail. The commit gate itself needs it, though: the doc, lint-config, line-ending and layout-cap suites read the git index (`tests/test_doc_structure.lua`'s `trackedMarkdown`, `tests/test_lintconfig.lua`'s `trackedLua`, `tests/_kit/test_eol.lua`'s `trackedAttrs`, `tests/_kit/test_layout_cap.lua`'s `trackedFiles`) and fail rather than skip without it. | `git --version` |
| **A POSIX shell with coreutils (`find`, `ls`, `mktemp`, `timeout`, `nproc`)** | any | Lua 5.1 has no directory or process API and this repo does not depend on LuaFileSystem, so the kit shells out through `io.popen`: `localNames` (`tests/_kit/vendor_sync.lua`) uses `find` (`dir /b /s` under `cmd.exe`), the suite-inventory gate `ls -A` (`tests/_kit/inventory.lua`, listDir), the kit's self-bounding guard `timeout` and `ulimit -v`, plus `systemd-run --user --scope` where available (`tests/_kit/framework.lua`, `guardedCommand`), `--jobs auto` reads `nproc`, and the lizard case makes its scratch folder with `mktemp -d`. Ubuntu's base install has all of them. | `find --version` |
| **bash** | **4.0+ — a hard requirement** | `tests/_kit/run-automated-tests.sh` is `#!/usr/bin/env bash` and declares associative arrays (`declare -A ST DUR NOTE`), which `sh`/`dash` cannot parse; its timing setup reads milliseconds from GNU `date +%s%3N`, falls back to bash 5.0's `EPOCHREALTIME`, and drops to whole seconds below both (recorded in the manifest). Only the automated-test **bundle** needs it — `lua tests/run.lua` and `luacheck .` do not. | `bash --version` |
| **python3** | **3.8+**, standard library only | The seed-validation tool `tools/seeds/seeds.py` and its cases `tools/seeds/test_seeds.py` ([`docs/validate-seeds.md`](docs/validate-seeds.md)); `python3 -m pytest -q tools/seeds` is in the commit gate. Not needed to build, run or test the addon itself. `pytest` is optional: `python3 -m unittest discover -s tools/seeds` runs the same cases | `python3 --version` |
| **`../LibKa0s` checked out beside this repo** | matching the tag `CLAUDE.md` names | Not a package — a **sibling git checkout**. All four vendor-gate diffs (`docs/testing.md` → "The vendor gate") and the `test_vendor_sync` suite compare `libs/LibKa0s/` and `tests/_kit/` against it (`tests/test_vendor_sync.lua`). Everything else passes without it. | `ls ../LibKa0s/LibKa0s` |

### Install (WSL2 / Ubuntu)

```bash
# Lua 5.1 + luacheck
sudo apt update
sudo apt install -y lua5.1 liblua5.1-0-dev luarocks build-essential git   # luacheck's luafilesystem dependency is compiled C
sudo luarocks install luacheck

# python3 for the seed tool's cases (pytest optional: unittest runs the same cases)
sudo apt install -y python3 python3-pytest
```

`lua` must resolve to the 5.1 interpreter. On Ubuntu, `lua5.1` installs as `lua5.1`; if plain `lua`
is missing or points elsewhere, link it:

```bash
sudo update-alternatives --install /usr/bin/lua lua /usr/bin/lua5.1 100
```

`lizard` is a Python tool, and **`pip install lizard` fails on Ubuntu 24.04**: that release marks the
system Python `EXTERNALLY-MANAGED` (PEP 668), so `pip` refuses with
`error: externally-managed-environment`. Use `pipx`, which is the instruction that works:

```bash
sudo apt install -y pipx
pipx ensurepath          # then restart the shell, or: export PATH="$HOME/.local/bin:$PATH"
pipx install lizard
```

The documented alternative, if you would rather not use `pipx`, is to override the guard explicitly:

```bash
pip3 install --user --break-system-packages lizard
```

### Verify the whole toolchain

```bash
lua -v                   # Lua 5.1.x   <- 5.2+ will not run the suite
luacheck --version
lizard --version
git --version
bash --version           # 4.0+ <- the automated-test runner uses associative arrays
python3 --version        # 3.8+ <- the seed tool and its cases
```

---

## 3. Release / assets

**Nothing extra.** There is no build step, no bundler, no code generation, and no asset pipeline:

- Packaging is done by the **CurseForge packager** from `.pkgmeta`, which pulls no externals —
  `.pkgmeta`'s header comment states plainly that libraries are vendored in-tree and shipped as-is. Nothing is
  fetched or compiled at package time.
- The art under `media/` (`media/logos/*.tga|jpg|png`, and the CurseForge showcase under `media/screenshots/`:
  the captures in `captures/`, the rendered slides and GIF in `showcase/` and the shot list
  `showcase.json`, made by the dev-copilot plugin's `/dev-copilot:wow-screenshot-showcase`) is committed
  **assets, not dependencies**: nothing in this repo regenerates it, so no image tooling is needed here. This addon
  ships **no font and no icons of its own** — both arrive inside the vendored LibKa0s payload
  (`libs/LibKa0s/media/`), whose provenance and licenses are that library's to carry.
- The generated docs are produced by tools already listed above —
  `lua tests/run.lua --list > docs/test-cases.md` (`docs/testing.md`, *Keeping the inventory & badge in sync*) and the `lizard`
  invocation in `performance-§10`.

**Python is a development dependency only.** The one Python in the repo is the seed-validation tool
under `tools/seeds/` (section 2), which `.pkgmeta` leaves out of the package and nothing in the addon
imports. `.gitignore` ignores its `__pycache__/` and its per-build download cache
`tools/seeds/.cache/`. `lizard` brings its own interpreter, which `pipx` manages for you.

---

## 4. Commands this repo is verified with

Run from the repo root. See [`docs/testing.md`](docs/testing.md) for what each one means and what to
do when it disagrees.

```bash
lua tests/run.lua                                              # headless suite — all green
KA0S_KIT_CLIENT=forever lua tests/run.lua                      # the same suite as WoW Forever — green too
~/.claude/dev-copilot/bin/ka0s-bounded luacheck .              # 0 warnings / 0 errors
python3 -m pytest -q tools/seeds                               # the seed tool's cases
diff -r --strip-trailing-cr ../LibKa0s/LibKa0s libs/LibKa0s    # vendored library, content
diff -r --strip-trailing-cr ../LibKa0s/testkit tests/_kit      # vendored test kit, content
bash tests/_kit/run-automated-tests.sh --suite complexity --no-bundle   # complexity (release gate)
bash tests/_kit/run-automated-tests.sh                         # the frozen bundle (all four suites)
```

The first four are the commit gate. The two diffs need `../LibKa0s` beside this repo. The complexity
suite is a **release** step and is never a commit gate (`performance-§10`).

---

## Keeping this file honest

`documentation-§7` makes this a **MUST NOT drift** document, checked at release with the rest of the
doc set (`documentation-§5`). A new script, a new import, or a dropped tool changes this file **in
the same change** — a dependency list that is wrong is what makes a new contributor's first hour
their last. Listing a library here does not license fetching it at build time: libraries stay
vendored and committed (`library-stack`, `packaging`).
