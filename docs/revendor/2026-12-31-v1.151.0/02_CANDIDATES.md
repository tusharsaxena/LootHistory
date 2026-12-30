# Candidates: LibKa0s v1.150.0 -> v1.151.0

One, and it was decided before the re-vendor (standard v2.154.0, options-ui-§36; the owner's ruling of 2026-12-31).

- **The save box on this addon's text rows** (OptionsSaveBox 1;
  `docs/api/Options/version-44.5.50.5.7.3.10.19.6.2.4.23.5.15.8.5.8.10.16.4.1.2.6.3.1.2.1-docs.md`): a `draftKey` and an
  answering `set` on Template, Text and Slot string (`settings/PanelToastElement.lua`) and Custom separator
  (`settings/PanelToastLayout.lua`).

`O.SaveBox` and `W.SaveBox` have no use here: every text box that stores is a row the library draws.
