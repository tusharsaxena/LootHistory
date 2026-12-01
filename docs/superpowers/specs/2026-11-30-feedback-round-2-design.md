# Feedback round 2 (2026-11-30): slash targets, toast exits, the Toasts page and the Layout editor

Owner feedback of 2026-11-30 on the first feedback round (F1-F28,
[`2026-11-29-feedback-round-design.md`](2026-11-29-feedback-round-design.md)), with screenshots, after its merge. This
file records the decisions; where it and the first round's spec disagree, this file wins. The first round's mockup
([`2026-11-29-feedback-round-mockups.html`](2026-11-29-feedback-round-mockups.html), revision 3) still shows the look the
Layout tab's preview is held to (F34).

## Decisions

| ID | Area | Decision |
|---|---|---|
| F29 | Slash | The toast verbs are singular: `/lh toast unlock`, `/lh toast lock`, `/lh toast test` (the plural `toasts` row goes). The same verbs take a target in either order: `/lh unlock toast`, `/lh lock toast`, `/lh test toast` act as the sub-tree forms do. Targets and their verbs: **toast** (unlock, lock, test: every enabled feed), **farm** (unlock, lock: the farm panel's own lock, F30; test: the panel on test mode's running sample), **tooltip** (test: test mode's placeholder holdings tooltip alone). Bare `/lh unlock` and `/lh lock` keep writing the Lock frame checkbox's setting, and bare `/lh test` keeps turning on all of test mode. The top-level verb with a target departs from slash-commands' lock/unlock rule (the top-level verbs write the Lock frame setting); owner ruling 2026-11-30, recorded in the deviations register. |
| F30 | Farm panel | The farm panel gets its own lock (`settings.farm.panel.locked`, a Farm page row, off by default), written by `/lh farm lock|unlock` and its header's lock mark. The panel is locked while its own lock or the Lock frame checkbox is on. |
| F31 | Toast motion | Exit animations: a per-feed **Exit** with the enter's choices (none, fade, slide left, right, up, down; up and down name the way the toast moves, as F14), and an **Exit time (seconds)**. Fade stays the default, so nothing changes until edited. Library work on the run's LibKa0s branch (`LibKa0s-Feed-1.0`'s motion). |
| F32 | Toasts page | The per-feed acts (Test feed, Unlock / Lock, Reset feed…) move from the General tab to the banner, on a row below the feed picker and New feed (options-ui-§14: the band carries the identity controls and the page's acts). |
| F33 | Layout tab | The toast-type strip becomes a list on the left (`O.SideTabs`, options-ui-§13's rail look drawn inside the content), inside the tab's content under the top-level tab strip, with the preview and the inspector to its right. |
| F34 | Layout tab | The preview is drawn as the actual toast (the feed's own row painter: icon, quality edge, fonts, colors, fill and border in the feed's style, the countdown bar), for the selected type's sample, with each slot a clickable hit area over the part of the toast it draws, the selected slot outlined; an empty slot shows a faint labeled placeholder where it would draw. Library work if the row painter has no stand-alone entry. |
| F35 | Settings | Every place a line of text sits directly on the control below it gets the standard's vertical gap (the Layout tab's notes above the strip, the list and the preview are the first seen). A LibKa0s issue asks for the same sweep across every Ka0s addon. |
| F36 | Layout model | An element may be placed in more than one slot (amends F17's "at most one slot per type"); Add element lists every element not already in the selected slot, each tagged with the slots it sits in (one in this slot already would only move to the end). |
| F37 | Layout editor | Every element has a clear name and a one-line description (shown in Add element's entries and the list's tooltips); Add element is sorted alphabetically. The samples carry every value an element reads (AH and vendor prices, counts, caps, standings, ranks), so every element shows in the preview and in test mode. Owner report: AH price placed in Row 2 right, and a second element in Row 2 left, drew nothing; cause: the samples carried no AH price. |
| F38 | Toast countdown | A 1 px bar draws 1 physical pixel on every toast (owner report: some bars drew thicker): the bar's height and position snap to the pixel grid. Library work (`FeedRow`). |
| F39 | Toast countdown | Amends F38 (owner, 2026-12-01): the bar's height stays in **UI units**, as before (the default look unchanged), and each bar snaps to whole physical pixels so bars of one height match; a height of 1 may draw 2 px on a high-DPI screen. |
| F40 | Release order | Owner, 2026-12-01: the other LibKa0s branch (`feat/2026-11-30-libka0s-112-125`) releases first as v1.123.0; round 2's library work then rebases onto it, takes the next minors (Feed 3, FeedModel 5, FeedRow and OptionsTabs after theirs), reconciles the overlapping drop logic (their free drop vs our nearest-slot re-slot) and releases as v1.124.0; Loot History re-vendors from that tag before round 2 merges. |

## Standards

F29's top-level verb with a target is a ratified deviation (register row). F32 and F33 follow options-ui-§13/§14. Any
other change that would deviate is flagged to the owner, never taken silently.
