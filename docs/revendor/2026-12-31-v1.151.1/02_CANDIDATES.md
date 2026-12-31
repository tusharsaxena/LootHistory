# Candidates: LibKa0s v1.151.0 -> v1.151.1

None.

- **Delivered on the copy alone:** the green edge and *Saved* last their two seconds over a page drawn again; a refresh
  that changes nothing makes no garbage in a save box; a save that releases its own box and is refused keeps the text.
- **`row.saveBox = false`** (OptionsWidgets 51) is the release's one new field. It is only for a box inside a draft editor
  whose own Save stores everything (options-ui-§36). This addon's four text boxes each store by themselves, so it has no
  use here.
