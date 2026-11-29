# Plan — holdings tooltip (#34), loot toasts (#38), farm mode (#39)

**Status ledger is the checkpoint.** A resumed run reads the ledger, checks out the branch of the
first task not `done`, verifies that branch's last commit matches the ledger, and continues there.
Every task ends green (gate below) and with a commit; the ledger row is updated in that same commit.

- Issues: [#34](https://github.com/tusharsaxena/LootHistory/issues/34),
  [#38](https://github.com/tusharsaxena/LootHistory/issues/38),
  [#39](https://github.com/tusharsaxena/LootHistory/issues/39)
- Mockups (v4, owner-reviewed 2026-11-27):
  [`../specs/2026-11-27-tooltip-toasts-farm-mockups.html`](../specs/2026-11-27-tooltip-toasts-farm-mockups.html)
- Owner instructions: branch per milestone, commit per task, push after each milestone, **never merge
  without the owner's go-ahead**; after everything is merged, delete every branch, stash and worktree
  this run created.

## Gate (every task)

```
lua tests/run.lua
KA0S_KIT_CLIENT=forever lua tests/run.lua
~/.claude/dev-copilot/bin/ka0s-bounded luacheck .
python3 -m pytest -q tools/seeds
```

All 0 failed / 0 warnings. Files written by tools land LF on the WSL mount: after committing, restore
each with `rm <path> && git checkout -- <path>` (CRLF per `.gitattributes`), then re-run the gate.

## Branches (stacked, merged in this order)

| # | Branch | Base |
|---|---|---|
| M0 | `feat/2026-11-27-revendor-libka0s-v1.118.0` | `master` |
| M1 | `feat/2026-11-27-34-tooltip-holdings` | M0 |
| M2 | `feat/2026-11-27-rep-appearance-capture` | M1 |
| M3 | `feat/2026-11-27-38-loot-toasts` | M2 |
| M4 | `feat/2026-11-27-39-farm-mode` | M3 |
| M5 | `feat/2026-11-28-34b-tooltip-config` | M4 |

## Decisions (owner rulings in the grill, 2026-11-27)

| Id | Decision |
|---|---|
| D1 | Re-vendor LibKa0s to v1.118.0 first (M0). No upstream LibKa0s change planned; a need found later is flagged, not silently worked around. |
| D2 | #34: the logged-in character's counts are live client reads (bags, bank, warband bank via `C_Item.GetItemCount` diffs, currency via `C_CurrencyInfo`); every other holder and the Warband from `db.global.holdings`. Amended in M1.6 review: the equipped count is live too (worn slots are readable); see spec §5.3. |
| D3 | #34: with `settings.trackLedger` off the tooltip block is hidden entirely. |
| D4 | #34: containers render as LibKa0s catalog icons plus a count, never words. Icons are added to the CLAUDE.md `LibKa0s icons:` line and the vendored `media/icons/` in the same commit. |
| D5 | #34: a public API, `LootHistory.API.v1`, published `_G.LootHistory = { API = NS.API }` (public-api section): holders, holder info, item and currency counts per holder, money, a read-only holder copy, scan times, and `RegisterCallback(owner, "HoldingsChanged", fn)`. Every answer is a copy. Contract documented in ARCHITECTURE.md. |
| D6 | #38: toasts on by default; they see **every gain the addon can observe, before capture filters and minimum quality** (a pre-gate gain feed). Toast-only filters (own minimum quality, default Poor; own hidden-source list, default empty). |
| D7 | #38 kinds: items, money, currencies, reputation (gain and loss), appearances (Retail), experience, profession skill-ups. No losses of items/money. No party loot, no loot-roll rows. |
| D8 | Reputation and appearances are also **recorded as History rows** (new kinds, Type filter values, Insights, CSV), each with a capture switch, default on. Experience and skill-ups are toast + farm tally only. |
| D9 | #38 toast content: icon, name in quality color, xN, counts in bags / bank / warband bank as icons (no guild bank: scope D3 holds), source tag, value line by price mode (None / Vendor / AH / Vendor+AH / Highest, default Vendor+AH), item level badge, upgrade-over-equipped line, highlight glow + optional LSM sound for mounts / legendaries / upgrades / new appearances, currency cap coloring (70% orange, 90% red). |
| D10 | #38 placement: a 3x3 slot picker (Top/Mid/Bottom x Left/Center/Right) plus an X/Y nudge, grow up/down, **text alignment left (default) or right, icon side left (default) or right**. Default slot Bottom Right, growing up. |
| D11 | #38: up to 3 feeds (Main ships enabled, two more disabled), each with its own slot, kinds, content, style, motion, behavior. |
| D12 | #38 styling: skin by default, every part overridable per feed (background type/color, border texture/size/color mode, font face/size/secondary size/outline/shadow, width, row height, icon size, padding, gap, per-kind colors); one reset-to-skin control. |
| D13 | #38 motion: enter none/fade/slide(4 dirs) + time, hold + fade time, pulse on merged count, optional countdown bar, smooth reposition. Merge window default 3 s: a repeat replaces the toast with the summed one at the newest slot. |
| D14 | #38 behavior: shown-at-once, show in combat (default on), click-through in combat, pin on hover, shift-click link, ctrl-click dressing room, right-click dismiss, click opens History (or searches it when the gain has no row). Optional hiding of Blizzard's loot/money alert toasts and the matching chat message groups, off by default, fully restored on disable. |
| D15 | #39: headline shows total value **and** per-hour; gross or net and money / vendor / AH are settings (default gross, AH). |
| D16 | #39: auto-pause on AFK and after N idle minutes without a gain (default 5, 0 = off; idle time taken off the clock). |
| D17 | #39: logout finishes and saves the session; `/reload` and a disconnect keep it running. |
| D18 | #39: sessions saved account-wide per character, `db.global.farm`, cap per character is a setting (default 100, 0 = all). Each saved session is a full record (totals, item / money / currency / cost lines, activity counts, a log capped at 2000 lines), independent of History rows. |
| D19 | #39: gains come from the same pre-gate feed as the toasts; costs (repairs, buys, AH fees) from recorded `OUT` rows in the session window. |
| D20 | #39 surfaces: companion panel (headline, live numbers, activity tally, Pause/Finish/Details/Sessions, minimize to headline + buttons), a Details window (Items, Money, Currencies, Costs, Activity, Log tabs), a summary at Finish, a Farm tab in the History window, and the panel's own sessions list. |
| D21 | #39 ingress: a title-bar button on the History window, two key bindings (Toggle farm session, Start / finish farm session), `/lh farm [start|pause|resume|finish]`, the launcher menu. |
| D23 | Settings layout (options-ui-§13, at most 8 tabs on a page): #34's rows are a "Holdings in tooltips" subgroup on the Interface tab; #38 Toasts and #39 Farm are settings pages of their own beside General and Profiles (Toasts' tabs are the feeds and their sections). No deviation. |
| D22 | #39 activity tally (each line configurable): mobs looted (distinct corpses from loot windows; Retail 12.x gives addons no reliable kill count), items looted, nodes gathered, fish caught, quests turned in, quest rewards, containers opened, drops by quality, reputation, experience, skill-ups, new appearances; currencies gained and deaths off by default. |
| D24 | #38 toast host: extend LibKa0s upstream with a feed capability (task M3.0, in ../LibKa0s on a branch, vendored here in the unreleased provenance form; tag cut only at the owner's merge go-ahead). No library-stack-§7 deviation. |
| D25 | #38: hiding Blizzard's chat lines is dropped from scope (owner: skip). Hiding Blizzard's loot/money alert toasts stays, off by default. |
| D26 | #39: the farm panel uses a new MEDIUM persistent-window layers key (frame-layering-§1); if the standard lacks the key it is added upstream first (task M4.0). |
| D27 | #39: the existing localization-§4 register row widens to cover Gathering and the shipped Fishing name match. |
| D28-D36 | Owner rulings of 2026-11-28 on the #34 tooltip and #38 toasts, recorded in full in `docs/superpowers/specs/2026-11-28-34b-tooltip-config-design.md` §1 (mockups `2026-11-28-tooltip-icon-options.html` and `-2.html`): D28 the `CTRL-ALT-L` **Open in Loot History** binding; D29 Blizzard item icons per container at 12 px; D30 one line per holder; D31 age off by default; D32 everything configurable (show/hide, drag reorder, icon picker, size, layout); D33 a "Tooltip" settings page of its own (**supersedes D23 for #34**); D34 the separator line above the header; D35 the header 2 px larger; D36 toast hover shows the gain's tooltip (supersedes the M3 spec's exclusion). |
| D37 | Owner request of 2026-11-28 on #39: entering instanced content (dungeons, raids, delves and scenarios, battlegrounds and arenas) offers a farm session in a popup and never starts one by itself; with a session open (running or paused) it offers "End and start new" / "Keep current"; quiet for the instance the player is in or last answered for until a different one is entered; a master switch and four kind switches on the Farm page, all on by default. Recorded in `docs/superpowers/specs/2026-11-27-39-farm-mode-design.md` §1 and §5.10 (task M5.5). |

## Status ledger

| Task | What | Status | Commit |
|---|---|---|---|
| M0.1 | Save mockups + this plan | done | `M0.1` commit |
| M0.2 | Re-vendor LibKa0s v1.114.0 → v1.118.0 (both payloads, provenance line, icon prune, gate) | done | `M0.2` commit (bundle `docs/revendor/2026-11-27-v1.118.0/`) |
| M0.3 | Push M0 | done | pushed to origin |
| M1.1 | Compat: item and currency tooltip post-call hooks, tooltip id readers, live count reads (Retail + Forever) | done | `M1.1: Add Compat tooltip post calls, id readers, painters and live reads` |
| M1.2 | Holdings tally (per thing, per holder, per container; live current character; cache invalidated on `HOLDINGS_CHANGED`) + tests | done | `M1.2: Add the holdings tally over the saved store with a live overlay` |
| M1.3 | Tooltip block: icons + counts, staleness age, Total rule, settings rows (Interface tab subgroup "Holdings in tooltips", owner ruling), modifier mode, disabled-state, tests | done | `M1.3: Add the holdings tooltip block, its settings and container icons` |
| M1.4 | Public API v1 + CallbackHandler + tests + ARCHITECTURE contract | done | `M1.4: Add the public holdings API v1 with a CallbackHandler relay` |
| M1.5 | Docs (module map, schema rows, settings panel, smoke rows, per-client table, test-cases regen) | done | `M1.5: Document the holdings tooltip, its API and their smoke checks` |
| M1.6 | Review pass (workflow) + fixes; push M1 | done | `M1.6: Review fixes`; pushed to origin |
| M2.1 | Kinds `REPUTATION` / `APPEARANCE`, feature gate (appearance Retail-only), Compat reads | done | `M2.1: Add the reputation and appearance kinds, feature gate and Compat reads` |
| M2.2 | Reputation capture (gain + loss, faction, standing; Retail renown/friendship/paragon/warband; Forever standings) + tests | done | `M2.2: Add the reputation capture with its switch, seed and coalescing` |
| M2.3 | Appearance capture (collected IN, removed OUT; Retail) + tests | done | `M2.3: Add the Retail appearance capture with its switch and duplicate guard` |
| M2.4 | History / filters / Insights / Export / test data / sim for the new kinds; capture switches | done | `M2.4a: Add the reputation and appearance read side`; `M2.4b: Add the reputation and appearance simulator world, drivers and steps` |
| M2.5 | Docs + review pass + fixes; push M2 | done | `M2.5: Review fixes`; pushed to origin |
| M3.0 | LibKa0s-Feed-1.0 upstream (`../LibKa0s` branch `feat/2026-11-27-feed`, pushed) and its re-vendor here as `v1.119.0 (unreleased, branch feat/2026-11-27-feed)`; the revendor bundle is written with the tagged re-vendor (M5.1) | done | `M3.0: Re-vendor LibKa0s v1.119.0 (unreleased, branch feat/2026-11-27-feed)` |
| M3.1 | Gain feed: one pre-gate tap (loot, currency, money, rep, appearance, XP, skill-ups) with a single bus message | done | `M3.1: Add the pre-gate gain feed, its taps and the progress observer` |
| M3.2 | Feed host alignment: host is LibKa0s-Feed-1.0 (D24); spec aligned | done | `M3.2: Align the toast spec to LibKa0s-Feed-1.0` |
| M3.3 | Feed seam + wiring: `core/FeedSetup.lua` (ten adopted majors), 3 Feed instances, slots + nudge, grow, alignment + icon side, merge, stack, pin on hover, clicks, combat, unlock (all through LibKa0s-Feed-1.0) | done: the GAIN subscription, held for the Feed's first-paint font fix (LibKa0s 6b586ddc, re-vendored in `M3.3: Re-vendor the Feed's first-paint font fix (LibKa0s 6b586ddc)`), landed in M3.3b with the live-paint tests (Push, Preview, Release drain, both clients) | `M3.3: Wire the toast feeds on LibKa0s-Feed-1.0, GAIN subscription held for a Feed fix`; `M3.3b: Subscribe the toast feeds to the gain feed` |
| M3.4 | Row content: counts icons, price mode, ilvl badge, upgrade line, highlights + sounds, cap coloring, per-kind rows | done | `M3.4: Fill the toast rows: counts, prices, badge, upgrade, highlights and sounds` |
| M3.5 | Styling overrides (skin by default) + motion (enter, fade, pulse, timer bar, smooth reposition), mapped onto the Feed's style and motion keys | done | `M3.5: Map the toast style and motion onto the Feed, register the kind tokens` |
| M3.6 | Settings (Toasts page, per-feed tabs), test toasts, Blizzard alert hiding (D25), disabled-state, perf, sim | done | `M3.6: Add the Toasts settings page, test toasts and Blizzard alert hiding` |
| M3.7 | Docs + review pass + fixes; push M3 | done (pushed) | `M3.7: Document the loot toasts across the docs and smoke checks`, `M3.7: Review fixes` |
| M4.0 | Standards upstream: `WINDOW_PERSISTENT` T4 key (frame-layering-§1, v2.123.0) + Loot History launcher column `Farm session` (ADDONS.md, v2.123.1) | done | WowAddonStandards `feat/2026-11-27-lh-farm-standard` (`e171172`, `ed98e68`), pushed |
| M4.0b | Farm spec aligned to what M3 shipped (SetFarm contract, real gain payload, Toasts-precedent schema, WINDOW_PERSISTENT, refreshed citations, M4.1 split) | done | `M4.0b: Align the farm spec to the M3 gain feed` |
| M4.1 | Farm session model, in two commits. **M4.1a**: constants (GATHERING, `C.FARM` + `GAIN_KINDS`), `core/CompatFarm.lua`, defaults + State fields, `modules/FarmModel.lua` (pure) + tests, the GainFeed `SetFarm` contract tests, Attribution gathering + Farm notifications, the D27 register row. **M4.1b**: `modules/Farm.lua` runtime: store routing, clock, idle/AFK, logout hooks + suspend/restore, gains, costs, cap trim, lifecycle steps, perf buckets, `FARM_CHANGED`, a minimal `/lh farm` verb (spec §17) | done | `M4.1a: Add the farm session model, its Compat reads and the gathering source`; `M4.1b: Add the farm session runtime, its verb and lifecycle steps` |
| M4.2 | Companion panel (headline, numbers, activity, buttons, minimize, paused view) | done | `M4.2: Add the farm companion panel, its list widget and the persistent window tier` |
| M4.3 | Details window (6 tabs) + summary at Finish | done | `M4.3: Add the farm Details window, its six tabs and the session summary` |
| M4.4 | Farm tab in the History window + panel sessions list (rename, delete, best per zone) | done | `M4.4: Add the Farm tab, the sessions list and the farm test sample` |
| M4.5 | Ingress: title-bar button, 2 key bindings, slash verb, launcher entry; settings (Farm tab) | done | `M4.5: Add the farm ingress, its key bindings and the Farm settings page` |
| M4.6 | Test mode / sim, disabled-state, docs + review pass + fixes; push M4 | done (pushed) | `M4.6: Add the farm sim, test-mode and disabled checks, the farmGain scenario and the farm docs`; `M4.6: Review fixes` |
| M4.7 | Owner panel polish (2026-11-28): farm mark `ph:timer` (picked from `docs/superpowers/specs/2026-11-28-farm-icon-options.html`) on the History title bar and before the panel title; Drop Watcher's `fullscreen-exit`/`fullscreen-enter` for minimize/expand; the panel held by its top-left corner so it grows and recedes downward; the footer replaced by a padded action row (no hairline, no deviation: the panel has no window footer) | done | `M4.7: Polish the farm panel: stopwatch mark, shrink and enlarge marks, top-anchored growth, padded action row` |
| M5.0 | Toast hover tooltip (D36) | done | `M5.0: Show the gain's tooltip on toast hover` |
| M5.1 | Open in Loot History key binding (D28) | done | `M5.1: Add the Open in Loot History key binding` |
| M5.2 | Tooltip settings page, Blizzard icons, age, layouts (D29-D31, D33) | done | `M5.2: Add the Tooltip settings page with item icons, layouts and the age option` |
| M5.3 | Segment editor (show/hide, drag reorder) and icon picker (D32) | done | `M5.3: Add the Tooltip page's segment editor and icon picker` |
| M5.3b | Header size and separator line (D34, D35) | done | `M5.3b: Add the tooltip separator line and the larger header` |
| M5.4 | Docs + review pass + fixes; push M5 | done (pushed) | `M5.4: Document the Tooltip page, the binding and the tooltip follow-up`; `M5.4: Review fixes` |
| M5.5 | Owner request (2026-11-28, D37): offer a farm session on entering instanced content (dungeons, raids, delves and scenarios, battlegrounds and arenas); popup, never automatic; an open session gets "End and start new" / "Keep current"; quiet on re-entry to the instance last answered for; master and per-type toggles on the Farm page | done (pushed) | `M5.5: Offer a farm session on entering instanced content`, `M5.5: Review fixes` |
| M5.6 | Owner ruling (2026-11-29) on the D28 standards conflict: record a `launcher-§6` deviation and ship Open in Loot History with the default key `CTRL-ALT-L` (register row, `Bindings.xml`, the binding test, docs, TIP-10/TIP-11) | done (pushed) | `M5.6: Ship Open in Loot History on CTRL-ALT-L, a ratified launcher-§6 deviation` |
| M6.1 | Whole-run review, doc sync, release notes; report to owner; wait for merge go-ahead | done: owner gave the merge go-ahead 2026-11-29; LibKa0s re-vendored at the tag v1.121.0 (the Feed branch merged with master's v1.119.0 Verdict and v1.120.0; Feed key 1.1.1.1, DebugLog key 23.14.1.5, kit revision 67; bundles `docs/revendor/2026-11-29-v1.121.0/` and the span `docs/revendor/2026-11-29-v1.119.0-v1.119.0/`); standard cited at v2.123.3 (`WINDOW_PERSISTENT` frame-layering-§1 T4 v2.123.0, the Farm session launcher column v2.123.1); fast-forwarded into `master`, not pushed (the lead pushes) | `M6.1: Whole-run review fixes`; `M6.1: Ship the icon picker's search mark`; `M6.1: Re-vendor LibKa0s v1.121.0 and cite standard v2.123.3` |
| M6.2 | After merge: delete the run's branches (local + origin), stashes, worktrees | done | 2026-11-29: the six LootHistory branches, LibKa0s `feat/2026-11-27-feed` and WowAddonStandards `feat/2026-11-27-lh-farm-standard` deleted locally and on origin; no stashes or extra worktrees existed |
