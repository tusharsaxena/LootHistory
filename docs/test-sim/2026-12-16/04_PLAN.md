# Test and sim mode re-look 2026-12-16: the plan

Phase 2b (execute), from [03_FIX_LIST.md](03_FIX_LIST.md) under its *Owner approval* section. Files 01 to
03 are frozen; only this file's ledger and its *Changes made while executing* move. Branch:
`feat/2026-12-16-pre-release` (the run's own branch, which takes precedence over `feat/<date>-test-sim`).
Commit subjects start `TS2-<n>: ` for row `TS-<n>`.

## Approved rows

TS-1, TS-2 (P2); TS-3, TS-4 (P3). D-1 to D-3 stay deferred (03_FIX_LIST.md, *Deferred*).

## The owner's answers

The request that started the run (2026-12-16), relayed by the run lead: "update test/sim mode data (we'll
be releasing changes soon) for all addons that support it". Read for this addon in 03_FIX_LIST.md's
*Owner approval*: every P1 row (none), and every P2 or P3 row on a feature changed since `2.0.0-release`.

## Claude's calls

The six in 03_FIX_LIST.md's *Decisions made*, and these made while executing:

- **The arrow is Jagged Arrow 11285, not 3030.** Decision 5 had the id checked against the WoW Forever
  item DB2 before it was written. The live `wowf` build's ItemSparse (1.60.1.71427, read through
  wago.tools on 2026-12-16) names 3030 *Razor Arrow* (item level 30); *Jagged Arrow* is 11285:
  Projectile (6), Arrow (2), item level 45, required level 40, quality 1, a vendor stack of 200 for
  1000 copper. The scenario item is 11285, priced 1000 per 200. SIM-21 still reads it in game.
- **TS-1: the shoot step plays first, the buy right after the potions.** See *Changes made while
  executing*. The vendor and social fixtures carry a stack of 200 arrows on WoW Forever (appended last
  to the bags list, so every earlier bag draw for seed 7 is unchanged).
- **TS-1: `tests/sim_support.lua` answers the arrow's class.** The suites' item answers give 11285
  class 6 and subclass 2, as the client does, so `Compat.IsAmmo` reads it as ammunition there too.

## Rows left for later

- D-1, D-2, D-3: deferred by the fix list (older features).

## Ledger

| Row | Status | Commit |
|---|---|---|
| TS-1 | done | `9bc89473` |
| TS-2 | done | `415807d6` |
| TS-3 | done | `5f457021` |
| TS-4 | done | `TS2-4` (this commit) |

## Changes made while executing

- **TS-1: "Shoot: arrows used up" is the vendor scenario's first step, not the step after close.**
  Played straight after "Merchant: close", the shot arrows' loss read BUY: the merchant buy hook's
  out-stamp (`Attribution:StampOut`, `C.CONTEXT_TTL` 1.5 s) was still fresh one step later. In game no
  hunter shoots within 1.5 s of a purchase, so the step plays on the way to the merchant, from the
  bags' own stack, where the diff reads OTHER as it does live.
- **TS-1: "Merchant: buy arrows" plays right after the potion buy, not right before close.** Placed
  before close, its BUY stamp was still fresh for the disenchant step after close, so the disenchanted
  belt's loss read BUY. After the potions, the destroy and the repair steps stamp over it.
- **TS-1: the vendor scenario's exact-row pin on WoW Forever moves.** `tests/test_sim_e2e.lua`'s
  `EXPECT.vendor` gains `IN ITEM:11285 x200 VENDOR` and its one BUY gold row grows from 2950 to 3950
  copper (the arrows' 1000 joins the potions' on the coalesced row).
- **TS-2: the arrow mail is the social scenario's third step**, after "Mail: send to your alt" and
  before "Mailbox: close", sending the fixture's whole stack of 200 with no gold. On WoW Forever the
  social scenario's exact-row pin gains `OUT ITEM:11285 x200 ALT_MAIL @me me/bags>alt/mail`.
- **TS-4: the scenario lists in `docs/slash-dispatch.md` and the README's usage name `farm`.** Both still
  listed seven scenarios, the 2026-12-14 re-look's `farm` missing; mended with the ammunition note in
  `docs/slash-dispatch.md`. The ARCHITECTURE documentation map already registers `docs/test-sim/<date>/`.
  The case count moved by one run case (the two WoW Forever cases are declared skips on Retail): the badge
  reads 3514/3514 and `docs/test-cases.md` is regenerated.

## Side findings (reported, left alone)

- `tests/test_reconciler_rows.lua` (R8B-LH3's cases) names item 3030 *Jagged Arrow*; the WoW Forever
  ItemSparse names 3030 *Razor Arrow* (Jagged Arrow is 11285). The cases stub the item's class
  themselves, so they still prove the rule; only the label and the link's name are wrong.
