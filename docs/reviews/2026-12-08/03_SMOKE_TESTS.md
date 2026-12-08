# LootHistory: smoke tests (2026-12-08 review)

These are in-client checks for the changes in `02_PROPOSED_CHANGES.md`. The headless suites already ran during the review. After the changes land, re-run them once as pre-flight. Nothing below repeats a headless suite.

## Pre-flight

1. In a shell: `lua tests/run.lua`, `KA0S_KIT_CLIENT=forever lua tests/run.lua` and `~/.claude/dev-copilot/bin/ka0s-bounded luacheck .`. Each must report 0 failed and 0/0.
2. Clients: **Retail 12.1.5** (`## Interface: 120105`) and **WoW Forever 1.60.1** (`16001`). The addon folder is the live checkout.
3. In game, on both clients: `/console scriptErrors 1`, then `/reload`. Keep `/lh debug` available for the console.

## S-01 (C-01): no in-client step

C-01 changes only a headless case. This row has no in-game step: it is verified by pre-flight step 1 passing on both clients, ideally three runs each.

## S-02 (C-02): does an addon-driven skill-header expand fire `SKILL_LINES_CHANGED`? (WoW Forever)

- **Setup:** a WoW Forever character with at least one profession, on the default profile (the Progress feed is on and takes skill-ups). Open the Skills frame (`K`) and **collapse** one header, for example *Weapon Skills*. Close the frame. Make sure you are out of combat.
- **Steps (before C-02, to settle F-002):**
  1. `/lh debug` to open the console and turn logging on.
  2. `/lh debug probe start` (the probe's `progress` stream records every `SKILL_LINES_CHANGED` into `db.global.probe`; see `docs/forever-probes.md`).
  3. Trigger one scan: open and close the Skills frame once, or learn a recipe.
  4. Wait 10 seconds without touching anything, then `/lh debug probe stop`. Count the `SKILL_LINES_CHANGED` entries the probe recorded in those 10 seconds (`/lh debug probe status`, or the `probe.progress` table in SavedVariables after a `/reload`).
- **Expected:** if 10 idle seconds show **one or two** events, the client does not echo (F-002 is not a defect). If they show **about 20** (one every ~0.5 s), the client echoes, F-002 is confirmed, and C-02 lands.
- **Steps (after C-02):** repeat steps 1–4.
- **Expected (after C-02):** at most one scan after the trigger, then silence. Skill up once (craft a skill-up recipe): one skill toast, one scan.
- **Pass / Fail:** Pass when the 10 idle seconds after C-02 show no repeating scan, and a real skill-up still produces its toast. Record the before result as a row in `docs/forever-probes.md`.

## S-03 (C-03): the Farm Details log hovers, one per kind (both clients)

- **Setup:** an open or saved farm session with at least one item, currency, money, cost, reputation, experience and skill line. On Retail, also an appearance line. `/lh test farm` fills a sample.
- **Steps:** `/lh farm`, then **Details** → **Log** tab. Hover one line of each kind.
- **Expected:** an item or appearance line shows the item tooltip. A currency line or currency cost shows the currency tooltip. A non-currency cost shows its source label and the cost text. A reputation line shows the faction name and "+N reputation with this faction.". An experience line shows "Experience" with "+N experience points.". A skill line shows the skill name and "Skill rose to N.". Money, quest, death, zone and pause lines show no tooltip. No Lua error.
- **Pass / Fail:** Pass when every kind matches and no error is raised.

## S-04 (C-03): loot attribution after the `Consume` split (both clients)

- **Setup:** default profile, out of combat.
- **Steps:** 1. Kill a mob and loot two items from one corpse. 2. On WoW Forever, fish and catch something with no loot window. 3. Buy one item from a vendor. Then `/lh` → History.
- **Expected:** both corpse items show the kill as source. The catch shows **Fishing**. The vendor item shows the vendor. No row reads *Other* where one of these applied.
- **Pass / Fail:** Pass when all three sources are right.

## S-05 (C-04): migrations and settings after the peels (both clients)

- **Setup:** a copy of a real `LootHistoryDB` from before the change (`WTF/Account/<acct>/SavedVariables/LootHistory.lua`) saved aside.
- **Steps:** 1. Log in with the old SavedVariables. 2. `/lh diagnostics`, and note the schema version. 3. Open Settings → Loot History and visit every page once (General, Tooltip, Toasts, Farm, Profiles), toggling one option per page and back. 4. `/reload`.
- **Expected:** the schema version matches the one the code declares, history rows are intact (the History count equals the pre-change count), every page draws, every toggle round-trips through `/reload`, and no Lua error is raised.
- **Pass / Fail:** Pass when all four steps hold.

## S-06 (C-05): perf capture for the toast paint (Retail)

- **Setup:** default profile, a farm-friendly zone, `/reload` before the first arm.
- **Steps:** follow the standard two-arm capture protocol through `/lh perf` (the clean arm first, the suspend arm second, no `/reload` between arms, windows opened on the player's combat state), looting for about 5 minutes per arm. Record the bundle with `/dev-copilot:wow-perf-analysis`.
- **Expected:** the bundle's `toastPaint` and `gainSend` bucket figures, read from `dump.json` and not from the frame-time delta, sit beside the offline `toastContent200` split, so the content's share of the paint can be compared within the one capture.
- **Pass / Fail:** Pass when the bundle is committed under `docs/perf-analysis/<YYYYMMDD-HHMMSS>/` with its `ANALYSIS.md` naming the dominant half.

## S-07 (C-06): Blizzard loot toasts come back exactly once (Retail)

- **Setup:** Settings → Loot History → Toasts: under *Hide Blizzard alerts (all feeds)*, turn on **Loot and money alert toasts** (`settings.toasts.hideAlerts`).
- **Steps:** 1. Loot an item that raises Blizzard's loot toast (a dungeon boss, or a quest reward with a toast). Only LootHistory's toast should show. 2. Turn the switch off. 3. Loot another such item.
- **Expected:** step 1 shows no Blizzard toast. Step 3 shows exactly one Blizzard toast and one LootHistory toast. No Lua error.
- **Pass / Fail:** Pass when both steps hold.

## Regression suite (both clients)

1. `/reload` is clean, with no error on login, `ADDON_LOADED` → `PLAYER_LOGIN` → `PLAYER_ENTERING_WORLD`.
2. Combat enter and leave with the History window, a farm panel and a toast showing: no `Interface action failed because of an AddOn` line.
3. `/lh disable` then `/lh enable`. While disabled, loot one item and confirm no toast and no new History row. After enable, the next loot records.
4. Profile switch (Settings → Profiles): toasts, tooltip and farm settings follow the profile.
5. **Cross-addon half:** with the full roster loaded, type each roster addon's slash root and confirm it opens its own addon (`/lh` and `/loothistory` open Loot History). Open Settings → AddOns and confirm Loot History appears exactly once, with its pages under it.

## Sign-off

| ID | Tested? | Pass/Fail | Notes |
|---|---|---|---|
| S-01 (C-01) | | | headless only |
| S-02 (C-02) | | | record the before result in `docs/forever-probes.md` |
| S-03 (C-03) | | | |
| S-04 (C-03) | | | |
| S-05 (C-04) | | | |
| S-06 (C-05) | | | |
| S-07 (C-06) | | | |
| C-07 | n/a | | doc only |
| Regression 1–5 | | | |
