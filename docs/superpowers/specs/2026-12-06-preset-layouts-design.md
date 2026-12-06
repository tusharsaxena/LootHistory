# Preset layouts from the owner's SmokeTest1 profile (2026-12-06)

The owner set every toast type's layout by hand in their **SmokeTest1** profile (WoW Forever saved variables, schema v24) and said: "those are for the intermediate preset, but extrapolate from this so all profiles have a similar layout for whatever toasts they are using". This file records the four presets' layouts that follow. It amends #51 F83 and #52 F94 (presets stored no new element and no wording). Where they disagree, this file wins.

## Decisions

- **Intermediate is SmokeTest1, as stored.** The one exception is money's Row 2 right Text element, which still reads the placeholder "Text": it is left out as unfinished.
- **The other three presets are extrapolated from it.**
  - **Simple:** Intermediate less Row 3 and less Source.
  - **Advanced:** Intermediate plus one or two figures on the types it shows. Advanced is also a new profile's setup, so `modules/ToastLayout.lua`'s DEFAULTS become Advanced's layouts. Advanced lists no layouts of its own, so Advanced still equals a new profile.
  - **Expert:** the richest.
- **Separators.** A slot keeps the owner's separator: the space for the item's Name + Upgrade short and for the appearance's Equip slot + Item type. Other multi-element slots use the presets' dot.
- **Per-slot wording.** The appearance's Item type reads `({value})` in Row 2 left: "Chest (Plate)". A preset spec can carry per-slot wording and a per-slot separator.
- **Client-specific elements.** Skill-up Row 3 left lists Proficiency then Expansion. Each client draws the one it offers: Proficiency on WoW Forever, Expansion on Retail. `TL.Build` and `Normalize` drop the other.
- **Golden render.** The test that pinned the defaults and presets against the pre-#52 render is re-baselined on purpose, to these layouts.

## The layouts

| Type | Simple | Intermediate (SmokeTest1) | Advanced (= new profile) | Expert |
|---|---|---|---|---|
| Item | icon ilvl; R1 Name␣Upgrade short / Change; R2 Total held by container (bags) / Price | icon ilvl; R1 Name␣Upgrade short / Change; R2 Held by container / Source; R3 Vendor price / AH price | = Intermediate | icon ilvl; R1 Name␣Upgrade short / Change; R2 Held by container · Session total / Source; R3 Vendor price · Bind type / AH price |
| Money | R1 Change; R2 Total | R1 Change / Source; R2 Total | R1 Change / Source; R2 Total / Session total | R1 Change / Source; R2 Total / Held by container (Retail); R3 Session total / Per hour |
| Currency | R1 Name / Change; R2 Progress | R1 Name / Change; R2 Progress / Source | R1 Name / Change; R2 Progress / Source; R3 To go | R1 Name / Change; R2 Progress / Source; R3 Weekly cap · Session total / To go |
| Appearance | — | R1 Name; R2 Equip slot␣Item type "({value})" | R1 Name; R2 Equip slot␣(Item type) / Source; R3 New look | R1 Name / Source; R2 Equip slot␣(Item type) / New look |
| Reputation | — | R1 Faction / Change; R2 Progress / Source; R3 Standing | R1 Faction / Change; R2 Progress / Source; R3 Standing / To go | R1 Faction / Change; R2 Progress / Source; R3 Standing · Session total / To go · Warband |
| XP | — | R1 Title / Change; R2 Progress / Source; R3 To go / Time to level | = Intermediate | R1 Title / Change; R2 Progress / Source; R3 To go · Rested / Time to level · Per hour |
| Skill-up | — | R1 Name / Change; R2 Progress / To go; R3 Proficiency (Forever) or Expansion (Retail) | = Intermediate | = Intermediate |

(R1 = Row 1 left / right, R2 = Row 2, R3 = Row 3; ␣ = the space separator.)
