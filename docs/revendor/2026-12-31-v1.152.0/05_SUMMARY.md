# Summary: LibKa0s v1.151.1 -> v1.152.0

Added later (LH-112), from this bundle's own files and the commits named below. The re-vendor itself is `de0c03d9`.

- **Base:** v1.151.1, from the provenance line. Options 45 to 46, OptionsWidgets 51 to 52, WidgetsSaveBox 2 to 3, and
  OptionsSaveBox (2) removed. Test kit unchanged at 84. The tag was local, not pushed, on this day.
- **Delivered on the copy alone:** nothing new to a player.
- **Contract changes, answered in the re-vendor's commit:** `O.SaveBox`, `O.SaveBoxState`, `O.DropSaveDrafts`,
  `row.saveBox` and `row.draftKey` are gone, so the four text boxes of the Toasts page's Layout tab went back to AceGUI's
  own box, and the profile change, the layout and feed resets and the page's Defaults drop no drafts. The save box's
  suites, its bench and smoke rows TOAST-44 to TOAST-48, never run, went with it.
- **Span bundle, base correction:** none owed.
- **Declarations:** icons (`all`) and forever (`no.`) lines kept.
- **Adopted, declined:** nothing; there was no candidate, so the bundle has no `02_CANDIDATES.md`. The removal follows the
  owner's ruling of 2026-12-31 that a settings page keeps plain text boxes. `W.SaveBox` stays in the library for an
  addon's own windows, and no window of this addon uses it.
- **Gate:** the bundle and the commit record no pass count. `docs/test-cases.md` had 4022 cases at `de0c03d9`.
