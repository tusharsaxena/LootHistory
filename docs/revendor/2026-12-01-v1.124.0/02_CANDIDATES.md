# Candidates (v1.124.0, adoption pass)

This addon already carried LibKa0s v1.124.0 when the run started: the feedback round 2 re-vendor
(`1b6eae4`, R4.2) copied the tag, so M1 was verify-only (`RV124-LH` in the run's `exceptions.tsv`:
payload byte-identical, `test_toc_paths` declared, gate green). The delta this pass adopts from is
v1.123.0's and v1.124.0's surfaces. The candidates below come from the run's discovery
(`Ka0sAddonsCommonTasks/docs/2026-12-01-REVENDOR_LIBKA0S_V1_124/inputs/discovery.json`, entry
`LootHistory`): one scan and one skeptic pass, which refuted none of them. Line numbers are as
discovery found them on `master` `7f60c78`.

| # | Candidate | Library surface | Evidence | Touches here | Discovery | Effort |
|---|---|---|---|---|---|---|
| 1 | `placeor-followgrowth` | Tooltip minor 2: `PlaceOr`, `FollowGrowth`, `HideFor` | Addon: `core/Compat.lua:650-707` (TIP_GAP, `placedFor` / `hooked` / `replaceOnGrowth`, `OwnTooltip`, `attachAbove`, `PlaceTooltip`), `:835-842` `HideTooltipFor`. Library: `Tooltip.lua` `lib.PlaceOr` (the same chain, remembered so `Replace` re-runs it), `lib.FollowGrowth` (OnSizeChanged + OnHide hooks once per tooltip, plus a next-frame pass), `lib.HideFor`; `docs/api/Tooltip/version-2-docs.md:23` names this addon's growth hook | `core/Compat.lua` | adopt (both passes) | S |
| 2 | `pixelsize` | CorePixel minor 2: public `Core.PixelSize` | `modules/HoldingsTipPaint.lua:81-87` `onePixel` read the private `core.__PixelSize`; `CorePixel.lua:51-63` publishes `lib.PixelSize` (`__PixelSize` is the same function); library `CHANGELOG.md:73` cites this addon's separator as the reason | `modules/HoldingsTipPaint.lua` | adopt (both passes) | S |
| 3 | `headersetart` | WidgetsHeader minor 3: `btn:SetArt(icon)` | `modules/Browser.lua:165-176` `B:PaintMark` wrote `mark.icon:SetTexture(NS.Icon(icon))` by hand, used by the History lock and the farm panel's lock and minimize marks; `WidgetsHeader.lua:269-285` `setArt` resolves the owner's art, sets the texture and records `__art` | `modules/Browser.lua` | adopt (both passes) | S |
| 4 | `iconbrowserlease` | IconBrowser minor 3: `IB.Lease` | `settings/PanelTooltip.lua:174-238`: the `browser` / `stoodDown` locals, `TT.Browser` building `IB:New` once, `TT.CancelBrowser`, `TT.StandDown` / `StandUp`; `IconBrowser.lua:1090-1205` names this file's `TT.Browser` as a source of the seam. Skeptic correction: `db = NS.db` cannot be passed at file scope (the file loads before `OnInitialize` makes `NS.db`) | `settings/PanelTooltip.lua` | adopt (both passes) | S |
| 5 | `tooltipblock` | New major `LibKa0s-TooltipBlock-1.0` | `docs/api/TooltipBlock/version-1-docs.md:23` names `modules/HoldingsTipPaint.lua` as a source, `:105`/`:158` use `LootHistory.Holdings` as the example; hot path `modules/HoldingsTip.lua`, `modules/HoldingsTipPaint.lua`, `core/CompatTooltip.lua` (1316 lines). Behavior delta: `AppendTooltipRows` ends with `tt:Show()`, `block:AppendRows` never shows | `modules/HoldingsTip*.lua`, `core/CompatTooltip.lua`, `core/SimSeam.lua` | owner | L |
| 6 | `farmmarkbadge` | WidgetsHeader minor 3: `btn:SetBadge(token)` | `modules/FarmPanel.lua:627-655` `paintHistoryMark` writes `mark.icon:SetVertexColor` over the library's paint, with host-private `__lhState` / `__lhHot` and hover HookScripts | `modules/FarmPanel.lua`, `core/SkinSetup.lua` | owner (look changes) | M |
| 7 | `iconchooserrow` | Options 39: `O.IconChooser` (OptionsIconChooser 1) | `settings/PanelTooltip.lua:266-470` builds the icon, Choose icon..., clear and swatch cells by hand; `OptionsIconChooser.lua:11-12` was promoted from this addon's and Outfitter Reborn's rows; it takes `spec.lease` | `settings/PanelTooltip.lua` | owner (look changes) | L |

Discovery's missed-candidate sweep, every row judged skip: bare `GameTooltip:Hide()` in a few OnLeave
handlers (they hide this addon's own tooltip), `Tip.ShowLines` for the AH page's (i) mark and for
Compat's Show* helpers (the colors are the other way round), Feed `onClose` (the Feed already calls
`onLeave` on a hovered row it frees), `IB.Resolve` (trivial gain), the DragHandle place spec (no
DragHandle display here), `shownWhen {all=}` (no row needs an AND), ForeverDB (removed in v1.115.0),
Verdict and the class-list seed (not used), `Sim:Cover` (Compat is already a seam), the kit's
keybind mock (already used), and a public tip setter for header marks (WidgetsHeader 3 has none, so
`mark.__tip` stays).
