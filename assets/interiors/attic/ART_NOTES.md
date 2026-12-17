# Rascal's attic: interactive environment pilot

Approved art: final closed four-pane day window, unlit lantern, plain rug, molds-only casting table; corresponding dark blue nighttime scene with lit lantern. Both original PNG images are retained at their native 1670 × 942 size (no invented 4K detail). The 1920 × 1080 target is a layout target, not an exported pixel size. All masks are hand-traced polygon approximations of the visible objects, antialiased at source resolution. They are not pixel-perfect segmentation. Night artwork is very closely aligned but not identical; separate masks are supplied, using the day trace as a starting point with minor offsets. Review overlays at game scale before production. No engine integration is verified.

## Assets and coordinate contract
- `day/attic_day.png`, `night/attic_night.png`: complete opaque RGB illustration. Keep the exact same aspect-fit transformation on art, masks and cursor coordinates. If filling viewport, crop art and masks identically. No independent stretch or crop.
- `attic_mask_{smelting,casting,forging,quenching,bed,storage,exit}.png`: full-canvas grayscale data; 255 = object, 0 = outside, antialiased edge. Use red channel; import as linear data rather than sRGB color. No independent pivot or attachment required; top-left origin. Station supports included where visible; avoid highlighting occluded surfaces. Exit targets the opening and folded-back rug corner, not the entire rug. Masks are approximate at cloth edges, furniture legs and adjacent objects.
- `attic_sdf_*.png`: precomputed signed distance data for the seven masks. 128 boundary, inside positive, outside negative, ±64 source-pixel range. Decode `(sample*255 - 128)*64/127`. Use linear filtering, no lossy compression or gamma correction. Convert to logical pixels using actual display scale. If a future glow requires a wider distance range, regenerate distance maps from masks.
- `attic_mask_lantern.png`: lamp silhouette/location reference, not a clickable control or an actual surface-light-response mask. Use a separately controlled soft radial light if dynamic illumination is requested; the night art already includes its glow. Avoid double lighting.
- `preview_day.jpg`, `preview_night.jpg`: colored review overlays, not runtime textures.
- `manifest.json`: mask IDs, source canvas, bounding regions and status. All grades share art; no stat changes.

## Integration requirements (Claude)
1. Render background as one art layer. Use seven hit regions from masks, not visible button boxes. At most one eligible station responds to the cursor; direct hit wins, otherwise choose nearest eligible contour. For proximity beyond SDF radius, use a wider generated distance map or coarse bounding region followed by exact distance query. Preserve keyboard/controller focus and touch/direct click alternatives.
2. Produce a soft gold *surrounding* light from the signed distance near the contour, multiplied by a smooth radial falloff centered on cursor position. Near-side edge is brightest, far-side fades. The object itself may receive a subtle warm wash but no full flat tint. Draw glow above background, below HUD. Maintain stable hover targets, with hysteresis for adjoining stations.
3. Approved starting values (tune in-game): 100 logical px activation, 140 px directional falloff, 2–3 px rim, 12–24 px soft outer glow; fade in 120 ms, out 180 ms. On valid click, suppress other hover effects and flare the selected silhouette for ~200 ms, then transition to its existing destination (~300 ms). Avoid double activation. Reduced effects may use a static thin outline and instant/short fade.
4. Destinations: smelting (furnace + bellows), casting (ceramic mold table), forging (anvil + stump), quenching (barrel), rest/recovery/training (bed), storage (chest), shop exit (trapdoor). Respect existing navigation, inventory and crafting rules; no additional gameplay mechanic introduced. Mirror is decorative for now.
5. Keep cursor glow separate from environmental firelight and lantern illumination. Day and night select corresponding art and mask sets. Current approved day/night backgrounds have baked ambient lighting; these assets do not implement a fully relightable room. Use the existing separate front-facing furnace pack in the smelting minigame, not the painted attic furnace as an interactive simulation asset.
6. Test at 1920×1080 and 1280×720; verify silhouette alignment on both variants and aspect ratios, hover near neighbors, selection of narrow/occluded features, keyboard focus, click routing, flare timing, reduced effects and transition cancel behavior. Refine hand-traced polygons wherever visible glow spills onto unrelated surfaces. Recheck masks if background art changes.

## Known issues / open work
- Approved illustration shows an empty-looking quench barrel; intentionally left unchanged. Water layer is not supplied.
- Bed upgrades will require separate furniture and a clean backing plate; not included. The mirror is not interactive.
- No final exact engine coordinates or input implementation verified. No repository changes in this pack.
- Next illustrated smelting family: modular bellows (top/bottom board, deformable leather, nozzle), neutral side profile with aligned hinge/attachment points.

## Engine note (R3 glow, Dec 15)
- The game now uses sub-pixel distance maps `attic_sdf_<obj>_subpx.png` rebuilt from these masks by `tools/art/build_interior_sdf.py`; the `attic_sdf_<obj>.png` maps above are kept but unused. See `SDF_README.md` here for how to rebuild them when the masks change.

## Eight-layer attic (December 16, 2026)

The attic is now drawn from Morrie's layered pack in `layers/day/` and `layers/night/`:
background, contact shadows, the eight objects (lantern, exit, bed, smelting, casting,
quenching, forging, storage) placed at their `registration.json` world rects on the same
1670 x 942 canvas, then foreground clutter and foreground rocks. Night adds
`lantern_emission.png` as an additive layer, and the lantern's light is a game light, not a
hotspot. Masks are Morrie's `hit-<id>.png` traces; distance maps were rebuilt from them with
`tools/art/build_interior_sdf.py`. The hover glow is drawn from the visible silhouette and every
layer after the lit object is drawn again over it, so a halo stays behind the barrel, anvil and
clutter in front. The old flat `day/attic_day.png` and `night/attic_night.png` stay as a
fallback for interiors without layers and are no longer drawn for the attic.

## Four-post night bed (December 17, 2026)

- `layers/night/bed.png` is now Morrie's `11_night_bed/attic_bed_night_four_post.png` (runtime,
  821 x 479), placed at the day V2 bed rect `Rect2(703, 317, 535, 312)` in `data/interiors/attic.tres`
  (was `Rect2(707, 318, 449, 290)`). The day bed is unchanged; the new bed shows at night only.
- The old night bed had three posts, and its fourth post (knob, post and plank foot) was painted
  into `layers/night/background.png` at about x 1146-1202, y 355-596. That stand-in was removed:
  the wall, baseboard and floor were rebuilt row by row from the clean strips 58 px either side,
  blended with a smoothstep cross-fade and a 3 px feather, and the window-sill corner the knob
  covered was rebuilt from the sill and the wall beside it.
- `night/attic_mask_bed.png` was regenerated as bed alpha x (1 - night casting alpha), the same
  rule as the day mask, and `night/attic_sdf_bed_subpx.png` was rebuilt with
  `tools/art/build_interior_sdf.py`. The casting bench still draws in front of the bed.
