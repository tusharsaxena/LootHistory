# Decisions: LibKa0s v1.130.1 -> v1.131.0

Decision-maker: the run's brief, on the owner's behalf (no owner present): adopt nothing beyond what the run
needs, and record every other candidate as declined. This run makes no GitHub writes, so the decline is
recorded here rather than filed as an issue.

| Candidate | Class | Decision | Why |
|---|---|---|---|
| Perf 18 `(no bucket fired)` | A | delivered | arrives on the copy |
| TooltipBlock 3 `Guard` parent | A | delivered | arrives on the copy; `false` is true for this addon |
| Skin picker close default | A | delivered | arrives on the copy; this addon's store already answers the client default |
| `perfParent` on the holdings block | B | **never** (would be `state:will-not-do`, `severity:low`) | the block never runs inside a host bucket on either client (`01_DELTA.md` 3g), so naming a parent would make the record wrong |

Would-be issue (not filed, no GitHub writes in this run): "TooltipBlock perfParent not adopted for the holdings
block", labels `state:will-not-do` + `severity:low`, body: the 3g evidence above, from LibKa0s v1.131.0.

Nothing unreached.
