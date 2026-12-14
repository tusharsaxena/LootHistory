# Execution plan: LibKa0s v1.131.1 -> v1.132.0

1. **The re-vendor** (`RV-LH: re-vendor LibKa0s v1.132.0`): both payloads copied whole from the tag, then the
   declaration-driven prune (icons `all`, no sounds); `CLAUDE.md:60` rolled v1.131.1 -> v1.132.0, `:61` kept;
   the 3g blocker fixes (`tests/test_libka0s.lua`'s library list, `tests/test_libka0s_releases.lua`'s floors
   and a new v1.132.0 case); `docs/test-cases.md` regenerated and the README test badge; this bundle and the
   v1.131.1 span bundle.
2. **The sample "you"** (`RV-LH: the sample "you" ...`, LibKa0s#138). Test first: a suite that runs test
   mode's holdings tooltip placeholder and a simulation's drawn labels under `T.assertNoRealName`, red before
   the change. Then:
   - `core/SimSeam.lua`: `NS.SampleYouKey()`, `Sim.SampleYouAs(client, <real classFile>, nil).fullName`, the
     client's holder-key shape; nil without the library.
   - `modules/LedgerFormat.lua` `F.HolderLabel(h)`: while a simulation runs, the player's own key reads as the
     sample "you" (`NS.LedgerFormat.SimSelfLabel`); every other key and every other time, unchanged.
   - the surfaces that draw a holder key without that seam route through it: `modules/HoldingsTab.lua`
     `holderLabel`, `modules/HoldingsTip.lua` `nameLine`, and the `charName` helpers of `modules/FarmTab.lua`,
     `modules/FarmDetails.lua` and `modules/FarmInsightsView.lua`.
   - `modules/HoldingsTip.lua` `sampleRows`: the placeholder's own row is the sample "you" (`isMe` stays true).
   - Keys stay real: stores, `isMe`, the "Current" preset, Forget's guard, exports and the public Holdings API.
   Smoke rows in `docs/smoke-tests.md`, Result empty.
3. **LibKa0s#135's Loot History rows**, one commit: RV130-SF-1 (each sample toast's title line carries the
   localized TEST tag, a simulated toast SIM; the feed strip is dropped), RM-1 (`craft` in the sim-verb list),
   SD-3 (criterion (a) in the past tense), SD-4 (`NS.HasWidgets` deleted with its doc mentions).

Gate before every commit: `ka0s-bounded luacheck .` 0/0, `ka0s-bounded lua tests/run.lua` and
`KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua` green, `python3 -m pytest -q tools/seeds`, every
touched source under the 1500-line cap, eol refreshed from git after the commit.
