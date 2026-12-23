# Execution plan: LibKa0s v1.139.1 -> v1.140.0

1. `LN-RV-LootHistory`: both payloads, the prune, the provenance line, the Stepper re-pin, the test
   inventory and badge.
2. `LN-AD-LootHistory` (the bundle's item): the profile setting "Announce load-time indexing in chat"
   (default on), `Announce:Host("LootHistory", ...)` at enable with no shared jobs, and
   `announce = "historyWarm", host = "LootHistory"` on the `LootHistory.Warm` stepper. Tests first.
