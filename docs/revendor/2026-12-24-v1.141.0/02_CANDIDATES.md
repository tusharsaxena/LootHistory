# Candidates: LibKa0s v1.140.1 -> v1.141.0

Source: the tag's CHANGELOG `## v1.141.0` block and `docs/api/ForeverDB/version-11.4.3.1-docs.md`.

- **Class A (delivered):** nothing reaches this addon; no file it loads moved.
- **Class B:** `ForeverDB.IsToy(itemID)` (CHANGELOG v1.141.0, "ForeverDB minor 11"). Files: none; the addon
  ships no ForeverDB (`LibKa0s forever: no.`, `core/LifecycleSetup.lua:320`) and removed its ForeverDB
  tooltip lines (SF-LH-02, `core/DatabaseMigrations.lua:269`). Recommendation: do not adopt. Blast radius
  would be the whole Forever payload opt-in.
- **Class C:** ForeverDBSpots (new paired file on the ForeverDB shell). Settled by the same `forever: no`
  decision. Recommendation: do not adopt.
