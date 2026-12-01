# Decisions

Decided upfront for the whole run, with no interview here: the owner's rulings of 2026-12-01 and the
run lead's detail rulings, both in `Ka0sAddonsCommonTasks/docs/2026-12-01-REVENDOR_LIBKA0S_V1_124/00_PLAN.md`
(*Owner rulings*). Clear-win adoptions are the lead's: every candidate both discovery passes rated
`adopt`. No issue is filed for anything here (owner rulings of 2026-11-06 and 2026-12-01). The run's
`plan-data/declined.tsv` carries no row for this addon: nothing it offers is declined.

| # | Candidate | Ruling | Decision | Item |
|---|---|---|---|---|
| 1 | `placeor-followgrowth` | Clear-win (lead) | **Adopted.** `Compat.PlaceTooltip` is `Tip.PlaceOr` + `Tip.FollowGrowth`, `Compat.HideTooltipFor` is `Tip.HideFor` (a nil owner still hides nothing); the host's `placedFor` / `hooked` / `replaceOnGrowth` growth hook and every `placedFor[tt] = nil` reset retire. Only the plain attach above stays, for an install with no Tooltip major (the vendored minor 2 always out-ranks a minor 1 copy, so no Tooltip 1 fallback is kept). New: a next-frame re-place, and a function-placed (Charts) tooltip is re-placed on growth too | RV124A-LH |
| 2 | `pixelsize` | Clear-win (lead) | **Adopted.** `onePixel` reads `Core.PixelSize`, `__PixelSize` only on an older winning copy. `onePixel` itself goes with TB-LH, whose `block:Separator` reads `Core.PixelSize` | RV124A-LH |
| 3 | `headersetart` | Clear-win (lead) | **Adopted.** `B:PaintMark` calls `mark:SetArt(icon)`; a WidgetsHeader 2 mark (no `SetArt`) keeps the texture write. `mark.__tip` stays: there is no public tip setter | RV124A-LH |
| 4 | `iconbrowserlease` | Clear-win (lead) | **Adopted.** `IB.Lease` replaces the `browser` / `stoodDown` seam. The lease is made on the first call (never at load), so `db = NS.db` is the live AceDB object and its profile callbacks close the browser. The degraded stub has no `Lease` or `New`, so the icon buttons stay disabled and say why | RV124A-LH |
| 5 | `tooltipblock` | Owner: **full port, ItemSearch and LootHistory only** | Adopt: the whole block (`NewBlock`, `Guard`, `Mark`, `Separator`, `LineFont`, `Hang`, `TB.HookType` and the readers), characterization first, host machinery retired, perf ceilings re-measured, suites on `RuleOf` / `Held` / `Hung` | TB-LH |
| 6 | `farmmarkbadge` | Owner: **adopt** (LootHistory farm stopwatch) | Adopt: `SetBadge(token)` for the clock-state color, the hover hooks and `__lh*` fields retired | HB-LH |
| 7 | `iconchooserrow` | Owner: **adopt** (LootHistory Containers editor) | Adopt: `O.IconChooser` per container row, with the lease from row 4 | IC-LH |

Skipped on verification: none. Every clear-win candidate held against the v1.124.0 code: the
surfaces do what discovery said, and each had bespoke host code to retire.

## TB-LH on verification

Row 5 landed as ruled, with two members of the ruled list skipped because Loot History has nothing
bespoke for them to retire (never a substitute adoption):

- **`block:Hang`**: skipped. The holdings block hangs no region on a line. Its container marks are
  inline `|T` texture markup inside the line text (`NS.IconTextureMarkup`, `NS.GlyphTextureMarkup`),
  so there is no texture, font string or frame to anchor; `block:Hung(tip)` is pinned at 0 instead.
- **`block:MinWidth` / `ResetWidth`**: skipped. Nothing hung means nothing wider than the lines, and
  the host never set a minimum width or a line spacing on the shared tooltip.
- **`block:RestoreFonts`**: not called. The library's own clear (the tooltip's `OnTooltipCleared`
  and `OnHide`) puts the fonts back, and the placeholder's repaint and hide run that clear, so the
  host's explicit `Release` calls retired with nothing in their place.

Adopted: `TB.HookType` (both post calls), `TB.ItemID` / `CurrencyID` / `Writable` / `IsComparison` /
`LeftLine` / `ShownItemID` (the Open in Loot History key), `NewBlock` with `Guard` (re-entrancy and
the `tooltipBlock` perf bracket), `Mark` / `Marked`, `AppendRows` (no mid-fill `Show`), `Separator`
(the `lh.tipRule` hairline), `LineFont` (the `header` and `gap` roles) and `ReleaseAll` (the
stand-down). Retired: `modules/HoldingsTipPaint.lua` whole, and from `core/CompatTooltip.lua`
`HookTooltipType`, `TooltipItemID`, `TooltipCurrencyID`, `TooltipWritable`, `IsComparisonTooltip`,
`ShownTooltipItemID`, `AppendTooltipRows` and `TooltipLeftLine`, with the SimSeam PURE list and
`tests/test_sim_seam.lua` kept in step. The block's colors go through the host's skin facade
(`colorOf = NS.Skin.Color`), so the degraded skin stub still tints the rule.
