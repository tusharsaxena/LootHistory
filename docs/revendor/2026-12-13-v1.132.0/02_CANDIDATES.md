# Candidates: LibKa0s v1.131.1 -> v1.132.0

Sources, in the spec's order: `git -C ../LibKa0s log --oneline v1.131.1..v1.132.0` (10 commits), the tag's
`CHANGELOG.md` `## v1.132.0` block, and the *What changed* sections of the API documents whose minors moved
(`01_DELTA.md`, 3c and 3g).

## Class A: reached the addon on the re-vendor alone

- **Perf 19, the capture names its client** (LK-136; `docs/api/Perf/version-19.1.1.14-docs.md`). Every
  `/lh perf` capture records `client` and the report leads with a `client:` line; on WoW Forever `who:` reads
  the whole "First Surname" and the ruleset. No host change.
- **OptionsComposeMaster 3** (LK-135): reaches only a host passing `lockIsPreview`; this addon passes none.
- **SkinEUI 5** (LK-EUI): reaches a checkbox painted under the `eui` source; nothing to do here.
- **Test kit 75, `T.assertNoRealName`** (LK-138): arrives with the copy; used by the class B adoption below.

## Class B: host change required

- **`Sim.SampleYouAs` wherever test or sim would draw the player** (LK-138, LibKa0s#138;
  `docs/api/Sim/version-9.3.13.7-docs.md`, *The sample "you"*). Recommendation: **adopt** (the run's item).
  The roster grep (`UnitName("player")`, `UnitFullName`, `GetRealmName`, `GetNormalizedRealmName`,
  `CharacterKey`, `RealmKey`, and their one consumer here, `NS.Util.PlayerKey`) on the test and sim paths finds:
  - test mode's Holdings tooltip placeholder (`modules/HoldingsTip.lua`, `sampleRows`): its first row is the
    player under `NS.Util.PlayerKey()`, drawn by name;
  - the simulator: every capture path writes the player's real key (`char`, `holder`) into the session stores,
    and the History Character column, the Character dropdown, the group headers, Insights, the Holdings tab,
    the Timeline legend, the Farm tab and its details and insights, and the holdings tooltip all draw it;
  - test mode's History, Holdings, Timeline and Farm samples draw only sample people (`modules/BrowserTableTestData.lua`
    `SAMPLE_KEYS` covers every class of the client), and fall back to the player's key only with the library
    absent, where there is no `SampleYou` either.
  Blast radius: additive at the display edge (one label seam, `NS.LedgerFormat.HolderLabel`, which most
  surfaces already route through, plus the three Farm `charName` helpers, the Holdings tab's holder label and
  the tooltip's name line). Every key, `isMe`, "Current" preset, Forget guard and store stays on the real key.
- **`muted` tabs** (OptionsTabs 19): no tab here stands for a switched-off section. Decline.
- **`spec.minimize` / `W.Fold`** (WidgetsHeader 5): the History window has no minimize today, and the HUD
  rollout is a separate follow-up issue of the run. Decline for now.
- **`W.FramePick`** (WidgetsFramePick 1): nothing here anchors to another addon's frame. Decline.

## Class C: whole-module adoption

None new: no major is new and the consumption map is unchanged.
