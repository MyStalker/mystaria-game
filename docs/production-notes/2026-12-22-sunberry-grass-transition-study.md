# Grass transition reference study — 2026-12-22

## Creative direction
The user selected Sunberry Village's mine environment as a reference for uniform, readable, individual short grass blades and detailed tile transitions. The source is a privately examined reference, not a source of shipped pixels. No borrowed game/mod art is included in this repository.

## Read-only findings
Sunberry Village 1.1.2, `SBV_Mines_4.tmx` (55×50, 16px cells), matches the provided 880×800 screenshot. Its Back layer uses opaque hand-painted tiles from the mine mushroom tilesheet. Light interiors include IDs 137/138/155/169–171; dense interior 218. Density transitions use a 3×3 set (201–203, 217–219, 233–235), with inverse corners 185–188. Tile 234 has dark grass through row 10, a ragged blend of blade silhouettes in rows 11–13, and light grass in rows 14–15. The row-luma dip immediately inside its lower edge is localized contact tone. Separate dirt set 166–168, 182–184, 198–200, dirt-side accents 149–152. North and south profiles differ; not merely rotated blurs. AlwaysFront uses a separate translucent colored overlay across all 2750 cells.

Measured light tile 138: mean luma 85.06; 28 connected bright blade marks, 26 fitting within 2×3 source pixels. Dense tile 218: mean 60.71, ~29% darker; 38 one-pixel-wide bright marks. Deep grass is finer/fuller rather than broad decorative fronds. Source colors themselves are not the palette mandate.

## Original art trials (pending user selection)
A fine narrow strokes with lower contrast and clear distinct grass colors; direction preferred by Morrie. B fuller broader blades with stronger boundary shape, risk of shiny carpet/simulated raised step. Both are original concept sheets, not production-ready seamless atlases. Neither was installed in game. Previous Fell grass candidate remains unchanged.

## Proposed production approach
Keep D-scale calibration and existing terrain topology. Author consistent small narrow blade marks, roughly 1–3 display pixels wide at nominal outdoor camera, controlled uniform spacing without rigid repeating lines. Deep grass darker and more frequent blades. Original opaque two-material transition tiles: four straights, four convex corners, four inverse corners, with variants and color-matched underlying turf. Separate grass–dirt family; directional boundary micro-silhouettes and narrow contact tint positioned on correct side; 8–14px approximate test edge depth at nominal display scale, not a hard elevation. Keep cave lighting independent. Validate exact material joins and all inner/outer/saddle combinations, no hard rectangles, no runtime mesh changes, and inspect matched in-game normal and close crops with Rascal before calling production-ready. Existing user/Claire builds untouched.
