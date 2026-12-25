# Candidates: LibKa0s v1.141.0 -> v1.142.0

Source: the tag's CHANGELOG `## v1.142.0` block and `docs/api/Feed/version-6.10.9.3.4.4-docs.md`.

- **Class A (delivered):** nothing visible. Feed 6 / FeedModel 10 / FeedInput 4 reach the addon's three toast
  feeds, but with no `layout.alpha` they draw as before; FeedInput 4's drag handle and test/sim strips now
  ignore the container's alpha, which only matters once an alpha is set.
- **Class B, Feed `layout.alpha`** (FeedModel 10, docs `version-6.10.9.3.4.4-docs.md:27`): the whole feed's
  opacity, 0.1 to 1. The CHANGELOG names Loot History as a consumer. Would land as a per-feed Opacity row in
  the toast layout settings (`settings/PanelToastElement.lua`, the layout getter at
  `modules/ToastFeed.lua:59`), a new `alpha = 1` key per stored layout (no migration), and a smoke row.
  **Deferred** to this addon's next settings coverage pass (`/dev-copilot:wow-settings-coverage`), not
  adopted in this run.
- **Not candidates:** Callout `alpha` / `tagScale` / `fade`, WaypointArrow `alpha`, Toast `d.alpha` /
  `d.channel` / `SetAlpha`. This addon builds no call-out, no waypoint arrow and no LibKa0s toast (its toasts
  are Feed rows), so there is nothing to adopt.
