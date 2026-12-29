# Frame layering

Every strata and frame level the addon writes, by the standard's tiers (frame-layering). Moved out of [ARCHITECTURE.md](ARCHITECTURE.md#frame-layering), which keeps a one-line summary and a link here.

Every strata this addon writes is read from the one layers table, `NS.Constants.LAYERS` in
`core/Constants.lua` (frame-layering-§5), whose header comment states the whole stack, the library's
and Blizzard's tiers included. The addon owns six tiers, by the standard's keys: `CURSOR`
(TOOLTIP: the gold broker's hover window, `modules/GoldTip.lua`, clamped, no mouse), `WINDOW_PERSISTENT`
(MEDIUM: the farm session's companion panel, #39, a window kept up while playing, toplevel and
clamped; frame-layering-§1 T4, standard v2.123.0), `WINDOW` (HIGH:
the History window, the farm Details and summary windows and the farm sessions list docked to the panel, #39, each toplevel and clamped, every
pane inside them inherited), `ALERT` (DIALOG: the toast feeds' containers, #38, not toplevel; a documented deviation from T5's HIGH, #45 F57, in ARCHITECTURE.md's Documented deviations), `MODAL` (DIALOG: the
Export modal and the farm session offer window `LootHistoryFarmOffer`, D37, each toplevel and clamped) and `POPUP` (FULLSCREEN_DIALOG: the row context menu, clamped,
dismissed by `GLOBAL_MOUSE_DOWN` with no click catcher, closed by the window's `OnHide` and the
disable ladder). It writes no absolute frame level, and two relative bands of its own: the Farm tab's Insights average
line, +5 over its trend strip (`C.LAYERS.LEVEL.TREND_AVERAGE`, `modules/FarmInsightsView.lua`, #48), and the Toasts
page's Layout tab hit frames, +20 over the edited toast row with +1 / +2 per slot (`LAYOUT_HIT` /
`LAYOUT_HIT_SLOT`, `settings/PanelToastLayout.lua`), both named in `C.LAYERS.LEVEL`
(frame-layering-§5). The library's grip (+10) is the only explicit band in a window's chrome.
`tests/test_layers.lua` pins all of it through the kit's layer recorder and fails an absolute level. The toast feeds'
containers (#38) are `LibKa0s-Feed-1.0`'s, with its own levels and row bands. The addon hands each
feed `ALERT`, DIALOG, through the Feed's `descriptor.strata` (Feed 5) in `modules/ToastFeed.lua`'s
`descriptor`, over the library's T5 default of HIGH, so the toasts draw above the HIGH History and farm
windows (#45 F57; the `frame-layering-§1` row under [ARCHITECTURE.md → Documented deviations](ARCHITECTURE.md#documented-deviations)). Not toplevel, they are
peers of the Export modal and the StaticPopups; the addon sets no level on a toast frame. The notice of an
automatic farm session (LH#61, `modules/FarmAutoNotice.lua`) is one `LibKa0s-Toast-1.0` card at the library's own
T5 default, HIGH: the addon hands it no strata and no level, and its two buttons inherit. The Tooltip page's icon browser (`LibKa0s-IconBrowser-1.0`, a
library-owned window) is handed `MODAL` and `POPUP` through its `spec.layers` by
`settings/PanelTooltip.lua`, and the header comment names it beside the modal's other peers.
