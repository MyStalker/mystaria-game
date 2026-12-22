# Preserve the proven ledge joins — 2026-12-22

Owner correction: past Claire builds already had much better ledges. Do not treat local P7 single-seam proof as a complete solution. Audit the actual successful asset/rendering path before authoring new materials; periodic-material experiments and broader P8 work are paused.

## Confirmed historical result

R13b repaired 10 brown edge PNGs (plus a true one-cell straight). The original washed-out 40–50px shared strip was removed. Whole separately painted cobbles join across the module boundary, with exact aligned boundary pixels, fully opaque backing over blocked rock, no alpha holes, and maximum encroachment 183/192 source pixels. Asset QA reported 83 matching aligned join comparisons.

Claire's R13c fit note confirms the repaired 11 pieces removed upright join bands in Long Steps south-wall junction, mined block, four previously see-through spots and odd-width run. It explicitly retained some unresolved black backing rectangles at tunnel/corner/slope forms; no claim that every cave surface was perfect. R13e further adjusted south-bank backing to mask lit lower-wall leakage. That legacy 2D backing is not a mandate for literal opaque black underpainting of 3D surfaces.

## Where the renderer diverged

Both render paths coexist in the current Stage 5 project. Cave Stations uses the raster/2D cave-art feature; its edge compositor and all 11 latest R13e south PNGs are still present and hash-identical. The compositor discovers physical boundaries, places corners before straight pieces, joins slopes and 2-cell straights with odd-tail handling, aligns the authored ports (12 source px per logical world unit), renders matching ends at full strength and blends only unmatched stock terminations.

The First Room feature filter excludes the old cave-art feature because its 2D overlays would render at the wrong elevation. First Room uses native 3D emitted columns, selecting unrelated per-cell cap and top/middle wall atlas swatches. Archived independent First Room captures show the hard tile/course discontinuities even before our local art branches. P7 QA targets this First Room path only, not Cave Stations; it did not exercise the successful ledge kit. Its one registered join improved locally, but produced visible mismatch near untouched art. This is a renderer/asset-path difference, not evidence the working 2D Cave Stations art was deleted.

## Recommended next action

Adapt, don't replace: retain matched existing R13e edge art, anchors, physical contour/port ordering, odd-run handling and exposed-shape selection. Test a single 3D south run and turn fitted to true geometry, preserving shared edges and real lighting/shadow casters; split out actual vertical surfaces from 2D composited banks and don't paste the entire top-down sprite onto upright walls. Establish exact geometry/UV mapping and collision; validate matching ports and regular same-material faces both with a moving lantern and without, and after actual mining. Use the successful archived Cave Stations ledge as the appearance reference as well as the stock 3D control. No whole-level baked texture, per-room handpatch scheme, global shading workaround, or overwrite of production/Claire checkout.

This was read-only historical analysis. No restored modern 3D ledges tested, and no new playable export.
