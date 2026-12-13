# Decisions: LibKa0s v1.131.1 -> v1.132.0

Decision-maker: the run's brief, on the owner's behalf (no interview): item RV-LH of Ka0sAddonsCommonTasks
`docs/2026-12-13-ISSUE_BATCH/` (adopt LibKa0s#138 wherever test or sim draws the player; the owner's ruling:
the sample "you" keeps the player's real class and spec, only the name and realm are replaced). This run makes
no GitHub writes, so declines are recorded here rather than filed.

| Candidate | Class | Decision | Why |
|---|---|---|---|
| Perf 19 `client` | A | delivered | arrives on the copy |
| OptionsComposeMaster 3 sentence | A | delivered (no reach) | no `lockIsPreview` here |
| SkinEUI 5 | A | delivered (no reach) | only under an `eui` skin source |
| Kit 75 real-name check | A | delivered | used by the adoption below |
| `Sim.SampleYouAs` in test and sim | B | **adopt** | the run's item; LibKa0s#138 |
| `muted` tabs | B | **never** (would be `state:will-not-do`, `severity:low`) | no tab here stands for a switched-off section |
| `spec.minimize` / `W.Fold` | B | **not now** (would be `state:triaged`, `severity:low`) | the standalone-windows rule and the per-addon rollout are the run's own follow-up issues |
| `W.FramePick` | B | **never** (would be `state:will-not-do`, `severity:low`) | nothing here anchors to another frame |

Would-be issues (not filed, no GitHub writes in this run), each from LibKa0s v1.132.0 with the evidence in
`02_CANDIDATES.md`: "OptionsTabs muted tabs not adopted" (`state:will-not-do`), "History window minimize via
W.Fold" (`state:triaged`; superseded by the run's minimize-mark rollout issue when filed), "WidgetsFramePick not
adopted" (`state:will-not-do`).

The spec read: Loot History draws no spec anywhere, so `SampleYouAs` gets the real `classFile` and a nil spec;
the class color the surfaces draw stays the player's (`02_CANDIDATES.md`).

Nothing unreached.
