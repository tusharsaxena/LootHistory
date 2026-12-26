# Test and sim mode re-look, 2026-12-26: Phase 2b plan and ledger

Files 01 to 03 are frozen from approval on. Only this file's ledger moves.

## The approval

The owner asked for the test and sim data of every roster addon to be regenerated and said "use your
best judgement for this, dont wait for my approval". The run lead recorded the rulings in
Ka0sAddonsCommonTasks `docs/2026-12-26-RELEASE/TEST_SIM_RULINGS.md`. For LootHistory:

| Row | Ruling | Reason |
|---|---|---|
| TS-1 (`/lh test history large`) | **Deferred** | A held large-sample state (a new state word, effort M). The run takes no large sample states. |
| TS-2 (HIST-79's route) | **Taken** | A wording fix. HIST-79's steps are unchanged, so the owner's pass stands. |
| TS-3 (Retail season content) | **Taken**, with two items Deferred | A MUST under preview-mode, *Kept current at every release*. Each new id was checked against the 12.1.7 DB2, and any id that could not be checked was kept (see below). |
| TS-4 (docs for TS-1) | **Deferred** | Follows TS-1. |
| The export marker | **Deferred** to LibKa0s#171 | A library change. |

## Claude's calls in Phase 2b

1. **TS-2 without TS-1.** HIST-79 drops "(or `/lh test`)" and offers no test-mode route, because the
   default sample is one prepare step and cannot show *Preparing*.
2. **TS-3's ids** are in [TS3_EVIDENCE.md](TS3_EVIDENCE.md), each with its DB2 row at build
   12.1.7.71586. In short: Hero Mistcrest 3445 and Voidlight Marl 3316 replace Valorstones and
   Resonance Crystals. Undercoin 2803 stays, because it is filed under Midnight > Delves at 12.1.7, and
   its quality is corrected to the DB2's 3. Silvermoon Court 2710 replaces the Council of Dornogal in
   the History sample and the sim world. The toast sample's expansion becomes *Midnight*. Eversinging
   Dust 243599 and the Silvermoon Health Potion 241305 replace Storm Dust and the Algari Healing Potion,
   at link level 90.
3. **TS-3, Deferred inside the row** (old ids kept, see TS3_EVIDENCE.md): the `key` scenario's dungeon
   set, because its npc ids, chest object id and subzone cannot be checked in DB2 and a half-moved set
   would match no real dungeon; and `TEST_ILVL.retail`, because Midnight's effective season item levels
   cannot be read with certainty from DB2. Until both move, the release's Step 1b answer for this
   content is *Refreshed* with these two named as Deferred.
4. **Smoke.** TM-5's Result is cleared: its currency names change, and it now also reads the renown
   row and the toast's *Midnight* on Retail. PRESET-14's Retail skill-up word changes from *Khaz Algar*
   to *Midnight*. That word is the sample's alone and TM-5 reads it, so PRESET-14's pass stands with a
   note in the change log. HIST-79's route is amended and its pass stands. No SIM row names the moved
   content: the renown faction is in the sim world but no scenario step plays it, and the `key`
   dungeon did not move.
5. **Re-pins.** The pinned sample stores' Retail checksums move with the currency ids, and the toast
   golden's six Retail skill lines read *Midnight*. WoW Forever's pins did not move.

## Ledger

| Row | Status | Commit |
|---|---|---|
| TS-2 | Done | the commit whose subject starts `TS3-2 + TS3-3:` |
| TS-3 | Done (dungeon set and item levels Deferred, above) | the commit whose subject starts `TS3-2 + TS3-3:` |
| TS-1 | Deferred | |
| TS-4 | Deferred | |

## Smoke rows this run owes or touched

- **Cleared, awaiting the owner:** TM-5 (Retail).
- **Amended, pass stands:** PRESET-14, HIST-79.
- **New:** none.
