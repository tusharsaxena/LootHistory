# 03 — Evidence

Every command below was run from the repo root (`/mnt/d/Profile/Users/Tushar/Documents/GIT/LootHistory`) at tree `5cebd105`, on
2026-12-08. Suite, lint and complexity runs went through `~/.claude/dev-copilot/bin/ka0s-bounded`. Scope is stated per census.

## Standard resolved

```
$ git -C ../WowAddonStandards status --porcelain        # (empty)
$ git -C ../WowAddonStandards rev-parse HEAD            # 969d90b85ff0d81d1f0e1d3cd3eb2d8ef96cd27f
$ git -C ../WowAddonStandards ls-remote origin refs/heads/master
969d90b85ff0d81d1f0e1d3cd3eb2d8ef96cd27f	refs/heads/master
$ head -1 ../WowAddonStandards/standards/STANDARDS.md
# Ka0s WoW Addon Standard (v2.127.0, 2026-12-07)
$ grep -oE '\]\(standards/[a-z0-9-]+\.md\)' standards/STANDARDS.md | sort -u | wc -l     # 32
```

## Mechanical checks

### Lint

```
$ ka0s-bounded luacheck .
Total: 0 warnings / 0 errors in 256 files
exit=0
```
`.luacheckrc:9` — `exclude_files = { "libs/", "docs/audits/", "docs/reviews/", "_dev/", "tests/_kit/" }`; `:11` "NO TOP-LEVEL `ignore`".

### Headless suite, both profiles

```
$ ka0s-bounded lua tests/run.lua
3285 passed, 0 failed, 2 skipped, 3287 total
exit=0
$ KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua
3264 passed, 0 failed, 23 skipped, 3287 total
exit=0
```
`docs/test-cases.md` `## Totals`: `| Skipped | 2 |`, `| **Total** | **3285** |`; `README.md:7` `Tests-3285%2F3285_passing`.

### Vendored payloads (LibKa0s tag v1.128.0, from `CLAUDE.md:60`)

```
$ git -C ../LibKa0s archive v1.128.0 LibKa0s testkit | tar -x -C $S/lk
$ diff -r $S/lk/LibKa0s libs/LibKa0s
Only in .../lk/LibKa0s/media/sounds: callout          # no `LibKa0s sounds:` line = none: the declaration working
$ diff -r $S/lk/testkit tests/_kit                     # (empty), exit 0
$ grep -n 'Bundles \[LibKa0s\]' CLAUDE.md   → 60:Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.128.0 (MIT).
$ grep -n 'Bundles \[LibKa0s\]' README.md   → (none)
$ grep -n -A1 'Bundles \[LibKa0s\]' CLAUDE.md → 61:LibKa0s icons: all (icon browser).
$ grep -n 'WoW_Addon_Standard' README.md    → 6:![Standard](https://img.shields.io/badge/Ka0s-WoW_Addon_Standard-yellow)   (bare)
```

### Line endings (whole tracked set, no exclusions)

```
$ sed -n '164,247p' ../WowAddonStandards/standards/standards/line-endings.md > canon_client   # 84 lines
$ tr -d '\r' < .gitattributes | diff - canon_client          # (empty)  BODY-IDENTICAL
$ tr -d '\r' < .gitattributes | grep -c ' binary$'           # 20
$ <the AUDIT/agent (e) check, verbatim>                       # 0      (of `git ls-files | wc -l` = 6982)
```
Pin `.gitattributes:26` `* text=auto eol=crlf`; carve-outs `:36` `*.sh text eol=lf`, `:37` `*.py text eol=lf`. `test_eol` at `tests/run.lua:279`.

### Packaging

The `AUDIT.md` step-4 snippet (a)/(b)/(c), CR stripped: no line printed. `.pkgmeta` ignores `.superpowers`, `.pytest_cache`, `docs`,
`tests`, `tools`, `_dev`, `media/screenshots`, `CLAUDE.md`, `DEPENDENCIES.md`.

### Complexity (runner verbatim)

```
$ ka0s-bounded bash tests/_kit/run-automated-tests.sh --suite complexity --no-bundle
LootHistory 1.5.0 — automated tests — 20261208-012543
  complexity  pass  — 6 warnings (fun rate 0.00), 84563 NLOC / 12793 funcs, avg NLOC 6.5, avg CCN 2.3 (max 28), avg tokens 60.8 (recorded, non-gating)
  verdict: green
  record:  newest bundle 20261104-042200 measured 0b42d72, 390 commit(s) behind HEAD — its figures describe a tree this one is no longer
exit=0
```
The warned functions were listed by re-running the runner's own fixed command inside its sighted shadow (the shadow step and the
`lizard -l lua -L 1500 -x "./libs/*" -x "./tests/_kit/*" .` invocation copied from `tests/_kit/run-automated-tests.sh:516-522`, in a
scratch directory, plus `-w`):
```
./core/CompatGain.lua:131: warning: Compat.ListSkillLines has 20 NLOC, 16 CCN
./modules/Attribution.lua:182: warning: Attribution.Consume has 27 NLOC, 18 CCN
./modules/FarmDetails.lua:383: warning: FD.LogTip has 23 NLOC, 28 CCN
./modules/Appearance.lua:134: warning: appearanceEvent has 23 NLOC, 16 CCN
./tests/test_testdata.lua:623: warning: (anonymous) has 24 NLOC, 17 CCN
./tests/test_libka0s.lua:604: warning: (anonymous) has 28 NLOC, 17 CCN
```
Newest bundle `docs/automated-tests/20261104-042200/manifest.json` → `suites.complexity`: `warnings 0`, `maxCcn 15`, `functions 6363`,
`bandFiles 10`, `blindFiles 0`, `crashedFiles 0`, `release null`. Last release run `20261009-191728` (`release "1.5.0"`). Tags:
`1.5.0-release` = `68290f67` (2026-10-09); `git rev-list --count 1.5.0-release..HEAD` = 584. Kit `Kit.VERSION = 71`
(`tests/_kit/framework.lua:20`); `test_lizard_sighted` declared (`tests/run.lua:300`).

Watch list re-check triggers fired: `docs/automated-tests/RESULTS.md:118` `core/Database.lua` "Re-check at 1400 lines" (now 1498);
`:123` `tests/test_browsertable.lua` "Re-check at 1450 lines" (now 1499); `:121` `settings/Schema.lua` "re-check at 1450" (now 1480).
Anti-pattern #53: every *Accepted* disposition dates 2026-10-07 or later, and only one release run (1.5.0) follows — no entry has
three consecutive release runs.

### LOC census (default scope: `git ls-files '*.lua' | grep -vE '^(libs/|tests/_kit/)'`, `tests/` in, vendored out)

```
$ ... | wc -l                                  # 256
$ ... | xargs wc -l | tail -1                  # 114887 total
$ ... | xargs wc -l | awk '$2!="total" && $1>1500' | wc -l              # 0
$ ... | xargs wc -l | awk '$2!="total" && $1>=1000 && $1<=1500' | wc -l # 24
largest: 1499 tests/test_browsertable.lua · 1498 core/Database.lua · 1480 settings/Schema.lua
```

### Re-vendor store (AUDIT.md step-4 snippet, temp files in scratch)

```
horizon=2026-08-25
vendored (git log --since="2026-08-25 00:00" -- libs/LibKa0s tests/_kit, tag from CLAUDE.md at each commit): 89
recorded (docs/revendor/*/): 86
unrecorded: v1.125.0  v1.126.0  v1.128.0
```
Commits: `32765b9f 2026-12-04 R8-43: Re-vendor LibKa0s v1.125.0`; `185830d4 2026-12-07 V1: re-vendor LibKa0s v1.128.0 (unreleased …)`;
`bc211159 T1: re-vendor LibKa0s v1.128.0 (tagged)`. Newest bundles: `2026-12-02-v1.122.0-v1.123.0`, `2026-12-02-v1.124.1`. **LH-96.**

## Findings

### LH-93 — the skin-notice retry

`core/SkinSetup.lua:548` `local NOTICE_RETRY = 5   -- seconds between asks while the player is in combat`
`core/SkinSetup.lua:563-566`:
```lua
    if NS.IsStoodDown and NS.IsStoodDown() then
        -- A stood-down addon shows nothing, but a seen record still silences the rest (SG-L3).
        O.SkinNotice(nil, noticeStore, true)
        return nil, "standdown"
```
`core/SkinSetup.lua:571-576`:
```lua
    if why == "combat" and not noticeWaiting and type(_G.C_Timer) == "table" and _G.C_Timer.After then
        noticeWaiting = true
        _G.C_Timer.After(NOTICE_RETRY, function()
            noticeWaiting = false
            NS.MaybeShowSkinNotice()
        end)
```
`libs/LibKa0s/OptionsSkinPicker.lua:1341-1342` (library, cited for the reach only): `if lib.__noticeClaimed and lib.__noticeClaimed >= v then` / `store.set(v)`.
Timer census over the TOC-derived load list (108 authored files): `C_Timer.After` call sites at `core/ItemSetup.lua:88` (no callback
from its one caller, `core/Database.lua:646`), `core/Util.lua:344` (fallback only; the live path is `NS.After`), `settings/OptionsSetup.lua:288`
and `settings/PanelToastLayout.lua:112`, `:988` (settings-page throttles, player-driven), and `core/SkinSetup.lua:573` — the only one armed off a player-independent path.
`NS.After` handles are dropped at stand-down: `core/LifecycleSetup.lua:83` `function NS.CancelDeferrals()`, called at `:156`.

### LH-91 — `probe`

`settings/Schema.lua:1412` `{ "debug",    "Toggle window; 'on'/'off' set logging; 'events' lists rejected events; 'probe' records client facts",`
`settings/Schema.lua:1427-1429`: `if arg == "probe" then` / `return NS.Probe.OnVerb(tostring(rest):match("^%s*%S+%s*(%S*)"))`
`sed -n '/^NS.COMMANDS = gateFeatureVerbs{/,/^}/p' settings/Schema.lua | grep -cE '^  \{ *"'` → **29** rows, none `"probe"`.
`modules/Probe.lua:500` `NS.Print("probe started; /lh debug probe stop ends it. …")`; `:505`, `:508`, `:509` `NS.Print(P.StatusLine())`; `:517` `NS.Print("usage: /lh debug probe start|stop|status|clear")`.
`docs/ARCHITECTURE.md:202` "… `probe`: the WoW Forever port's probe verbs … its lines in chat and nothing in the console".
Rule: `slash-commands.md:40` "**`probe` is the in-game check of what this client offers the addon** (v2.127.0) … as a **top-level** verb … Its report goes to the debug console through `D:Report`".

### LH-90 — map placement

`docs/ARCHITECTURE.md:736` `### Addon-specific (documentation-§3, Tier 3)`; `:744` `| forever-probes.md | The WoW Forever port's probe sheet (ruling R4): …`.
Rule: `documentation.md:299` (Tier 2 table) `| docs/forever-probes.md | the roster's **Clients** value includes **Forever** **and** the addon carries at least one **unanswered** WoW Forever probe …`.
Trigger fired: `docs/forever-probes.md:76`, `:83`, `:102`, `:113` end in an empty `Result:`.

### LH-92 — P6's result

`docs/forever-probes.md:115-116`: `**P6. The guild vault.** BankLedger's probe (`/bl debug probe`). Loot History records guild` / `deposits and withdrawals only through its bank model, so nothing here reads the vault. Result: n/a.`
`git blame -L 116,116 --porcelain` → `f234ae76…`, summary `LH-13: Probe verbs /lh debug probe start|stop|status|clear record the R4 facts …`.
Owner-filled lines for contrast: `:93-94` "Result: WoW Forever: the game lets a key go into the bank (owner, 2026-11-24)", blame `34bd6db4` "SMOKE-2026-11-24: owner smoke passed"; `:197`, `:200` same commit.

### LH-94 — step 6

`tests/test_disabled.lua:570-576`:
```lua
    local ran = 0
    for _, r in ipairs(R_on) do
      if r.kind ~= "message" then ran = ran + M.__fire(r.event) end
    end
    ran = ran + M.__fire("PLAYER_REGEN_DISABLED")

    assertEqual(ran, 0, "an event reached a handler on a stood-down addon")
```
`grep -rln '__fireUnconditional' tests/*.lua` → (none); kit: `tests/_kit/mock_record.lua:622` `function M.__fireUnconditional(target, event, ...)`.
Steps present otherwise: step 1 `:242`, 3 `:254` (red-under `:259`), 4 `:485`, 5 `:511`, 6 `:546` (red-under `:553`), 7 `:629`/`:700`/`:744`, 8 `:780`/`:834`/`:857`/`:878`, 9 `:906`, 10 `:935` (both hold orders, red-under `:945`).

### LH-95 — Compat stub

`core/CompatClient.lua:29-30` "The stub is the library's body, both constants read bare at call time"; `:32-34`:
```lua
local function isForeverStub()
  return WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
end
```
`:36-38` `isRetailStub` reads `WOW_PROJECT_MAINLINE`. LibKa0s `docs/api/Compat/version-6-docs.md` *The absent table*: `| IsForever() | false |`, `| IsRetail() | false |`, `| ClientKey() | nil |`.
`grep -rnE 'WOW_PROJECT_|GetBuildInfo' --include='*.lua' core modules settings` (comments excluded) → only `core/CompatClient.lua:33`, `:37`, `:139-140` (`GetBuildInfo` is the `ClientBuild` stamp, not a client decision — compliant).

### LH-97 — description

`README.md:9` "Supports Retail and WoW Forever. Loot History is a passive loot tracker …"; `:11` "The history is account-wide. …"; `:13` lead-in; `:15-32` table; `:34` "Reputation is recorded too. …"; `:36` "Most items are filed straight from what the game reported …"; `:38` `## Screenshots`.

### LH-68 — parity

`grep -nE '^test\(' tests/test_surface_parity.lua` → 22 cases (Core, Widgets, Slash, DebugLog, Options, Bus, Compat, Schema ×2, Item, Pool,
Feed, Lifecycle, Env, Media, Perf `:338`, Sim, Skin ×4). Adopted majors (`grep -rn 'LibStub("LibKa0s-[A-Za-z]*-1.0"' core modules settings`):
also Charts, IconBrowser, Launcher, Tooltip, TooltipBlock — no case. `core/LauncherSetup.lua:42` `local Launcher = LibStub and LibStub("LibKa0s-Launcher-1.0", true)`;
`core/IconBrowserSetup.lua:20` `local IB = LibStub and LibStub("LibKa0s-IconBrowser-1.0", true)`; `core/Compat.lua:662` `local Tip = LibStub and LibStub("LibKa0s-Tooltip-1.0", true)`.

### LH-60 — hub shape

```
$ wc -l docs/ARCHITECTURE.md       # 873
$ awk '/^## /{...count lines per section...}' docs/ARCHITECTURE.md
37 Overview · 19 Module map · 22 Data model · 49 Settings schema · 29 Message bus · 49 Slash commands · 101 Public API (v1)
15 The disabled state · 13 Event subscriptions · 43 The simulator · 8 Menus · 24 Frame layering · 51 Tooltip placement
159 Skins · 36 Taint notes · 8 Standards compliance · 58 Documentation map · 114 Documented deviations · 11 Known limitations
```

### LH-82

`modules/Escrow.lua:18` `local R = NS.Reconciler`; `:26` `R.SCAN_STEPS[#R.SCAN_STEPS + 1] = function(self, snap, me)`; `:186-189` `R.PLAN_STEPS[#R.PLAN_STEPS + 1] = planMail` … `planMailMoney`.
`modules/Timeline.lua:25` `local TOTAL = TM.TOTAL`. `settings/Panel.lua:607` `AFTER_GROUP[NS.Schema.MASTER_GROUP] = NS.Schema.MasterAfterGroup`.
`modules/AnalyticsCharts.lua:2` `NS.Analytics = NS.Analytics or {}` (MUST half closed).

### LH-98 — undated counts

Scope: the 31 live docs (`git ls-files 'docs/*.md' README.md CLAUDE.md DEPENDENCIES.md`, minus `docs/{audits,reviews,revendor,superpowers,seed-research,investigations}/` and the dated `automated-tests/` and `perf-analysis/` bundles).
```
$ xargs grep -nE '\b[0-9]{2,} (files|commands|shims|cases|suites|modules|messages|functions|events|hooks|rows)\b' < live_docs | grep -vE '20[0-9]{2}-[0-9]{2}-[0-9]{2}' | wc -l
20
```
(Pattern-limited: two-digit-plus counts of those nouns on an undated line. `docs/automated-tests/RESULTS.md` hits are the runner's and are dated by the run row.)
In-repo `path:line` citations in the same 31 docs: `grep -oE '[A-Za-z0-9_/.-]+\.(lua|toc|xml|py):[0-9]+'` → 4, all wow-ui-source pins in `docs/ARCHITECTURE.md` — none in-repo.

### LH-99 — superpowers

`git log --since='2026-10-08 00:00' --diff-filter=A --name-only --format= -- docs/superpowers | sort -u` → 34 files. Off-shape under
`specs/`: the five `.html` files named in `02_DEVIATIONS.md`. Plans with no `specs/*-<topic>-design.md`: `2026-11-27-tooltip-toasts-farm`,
`2026-12-07-48-44-farm-insights-perf-zeros`, `2026-12-07-open-items`.

### LH-77, LH-89

`grep -rnE 'NS\.Print\(' --include='*.lua' core modules settings | grep -vE ':\s*--' | grep -cE 'format|\.\.'` → 17; e.g.
`modules/BrowserTable.lua:424` `NS.Print("test mode not started \226\128\148 " .. refusal)`; `:1190` `NS.Print(("blacklisted %s. …"):format(`.
`settings/Panel.lua:23` `local LOGO_PATH     = "Interface\\AddOns\\LootHistory\\media\\logos\\loothistory.logo.tga"`.

## Compliance evidence (selected)

- Hooks vs Gethe/wow-ui-source `live` @ `440c243` (sparse clone of `Blizzard_APIDocumentationGenerated`, `Blizzard_MailFrame`,
  `Blizzard_UIPanels_Game`, `Blizzard_FrameXML`): API docs — `ContainerDocumentation.lua:584` UseContainerItem,
  `GameCursorDocumentation.lua:54` DeleteCursorItem, `SecureTransferDocumentation.lua:101` SendMail, `AuctionHouseDocumentation.lua:883`/`:864`/`:852`/`:83`
  PostItem/PostCommodity/PlaceBid/ConfirmCommoditiesPurchase, `TradeSkillUIDocumentation.lua:76`/`:91`/`:62` CraftRecipe/CraftSalvage/CraftEnchant;
  FrameXML callers — `Mainline/MerchantFrame.lua:648` BuyMerchantItem, `:709` BuybackItem, `Mainline/MerchantFrame.xml:268` RepairAllItems,
  `MailFrame.lua:1175` TakeInboxItem, `:478` AutoLootMailItem, `:1648` TakeInboxMoney, `Mainline/QuestFrame.lua:168` GetQuestReward.
- Quirks blocks: `docs/midnight-quirks.md:7` `<!-- BEGIN VENDORED: quirks catalog v2.127.0 (source: WowAddonStandards) -->` … `:327`;
  `docs/forever-quirks.md:5` `forever quirks catalog v2.127.0` … `:313`. `diff` of each block (CR and blank lines stripped) against
  `client-quirks.md` / `forever-quirks.md` in the standard: empty.
- Bus: `grep -rnE '(Send|Register)Message\("Ka0s_' … | grep -v libs/ tests/_kit/` → none; names `core/Constants.lua:632`, `:635`, `:637`, `:639`, `:643`, `:647`.
- Frame layering: `grep -rn 'SetFrameStrata("'` and both `SetFrameLevel` greps over `core modules settings` → none.
- Close: `grep -rn 'MakeCloseButton(' --include='*.lua' . | grep -v /libs/ | grep -v /tests/` → `core/CoreSetup.lua:295` (the wrapper), `modules/Browser.lua:83-85`, `:106`, `:114`, `modules/FarmOffer.lua:172`, `:177`, `settings/ToastPresetPicker.lua:238`, `:243` (calls to it).
- Tooltip anchors: `grep -rnE 'SetOwner\(|ANCHOR_'` → `ANCHOR_NONE` placers and `settings/PanelAuction.lua:156` (Settings canvas, out of scope). No `ANCHOR_CURSOR`.
- Keybinding API grep, `DevTools_Dump`, `LSM30_`, `stockDefault`, `EllesmereUIDB`, chat-scroll arrow art: none. `libs/AceGUI-3.0-SharedMediaWidgets` absent.
- `ForeverDB` grep (`AUDIT.md` clients-§11 pattern): none. `SendChatMessage|macrotext`: none.
- Diagnostics: `settings/Schema.lua:1426` (`debug diagnostics` first), `:1443` (one row); no `diag|dump|dx`; no host `SetEnabled` around the report.
- Launcher: `core/LauncherSetup.lua:260` `label = NS.BRAND`; `core/Namespace.lua:13` `NS.BRAND = "Ka0s Loot History"`; `:285-329` accessor pairs; `:314-318` *Farm session*; `:339-342` record-count line only.
- Bindings: `Bindings.xml` four `CLICK …:LeftButton` lines, `category="BINDING_HEADER_LOOTHISTORY"`; `grep -n Bindings LootHistory.toc .pkgmeta` → none.
- Logo: `od -An -tu1 -j2 -N1` → 2; `od -An -tu2 -j12 -N4` → 128 128; `od -An -tu1 -j16 -N1` → 32.
- Kit suites declared: `tests/run.lua:271` test_prose, `:279` test_eol, `:283` test_layout_cap, `:285` test_toc_paths, `:288-289` skin gates, `:290` test_client_globals, `:296` test_diagnostics_contract, `:300` test_lizard_sighted.
- Compat shims (`documentation-§3` grep): `cat core/Compat*.lua | grep -cE '^\s*function\s+[A-Za-z_][A-Za-z0-9_]*\.'` → 116, matching the map's row.

## Register

`docs/ARCHITECTURE.md:747` `## Documented deviations`; 9 rows. Triggers evaluated:
- auction priority / set pickers: `grep -n -iE 'orderedList|MultiCheck|SetMaker' libs/LibKa0s/Schema*.lua libs/LibKa0s/Options*.lua` → none.
- English only: `ls locales/` → `enUS.lua`.
- `launcher-§6`: `Bindings.xml` line 4 carries the one `default`.
- Issues: `gh issue list --state all --limit 200 --json number,title,state,labels` → 51; #2, #20, #45, #47, #50 resolve; `LH-48`
  (`docs/audits/2026-09-07/`), `LH-74` (`docs/audits/2026-09-23/`) resolve.
- `testing-§15` retirement: `grep -n leakBudget tests/run.lua` → only comments; `tests/run.lua:495` `Kit.run{ dir = "tests/", suites = SUITES, afterSuite = … }`.

## Closed rows (from `docs/audits/2026-10-07/`)

- LH-78…LH-81: `LootHistory.toc:181-183` (Escrow), `:210-212` (AnalyticsCharts), `:229-231` (Timeline), `:346-348` (Panel) annotated.
- LH-58: `LootHistory.toc:148-150` "CONVENTIONAL: every modules\ position below that carries no annotation of its own."
- LH-71: `README.md:79` "Everything else is on the addon's page under Settings > AddOns, which `/lh` (or `/loothistory`) opens on its own, and `/lh help` (or `/loothistory help`) lists every command." — one sentence.
- LH-73: the specific drifts are gone (the hub names no vendored tag; `docs/module-map.md:573` points at `grep -c LOAD-BEARING LootHistory.toc` instead of a number). Undated counts that remain are LH-98.
- LH-83: the 1.4.0 Version History row no longer carries the release-process line.
- LH-84: `DEPENDENCIES.md:151` `bash tests/_kit/run-automated-tests.sh --suite complexity --no-bundle   # complexity (release gate)`.
- LH-85: `docs/ARCHITECTURE.md:690-696` names `docs/automated-tests/<run>/`, `docs/perf-analysis/<run>/`, `docs/revendor/<date>-v<tag>/`, `docs/seed-research/<date>-<flavor>/`, `docs/superpowers/`.
- LH-86: `docs/schema.md:611` names `Reconciler:ForgetHolder` and `R.MarkLoginGenesis`.
- LH-88: `docs/test-cases.md` Totals separate `Skipped | 2` from `Total | 3285`.
