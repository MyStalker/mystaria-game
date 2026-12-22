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

## Specific phase regression discovered during source audit

The successful R13c raster path `cave_stations_raster_view.gd::_phase` selected south cap/rim variants with positive world x modulo 4, preserving A→B→C→D. The original `south-face-master.png` (1536×816) was cut into consecutive cap/vertical-face strips at 384px source intervals. The modern brown atlas retains the four cap slices in exactly that physical order; SOUTH-only mask 4 lists [0,1,2,3]. However the native/script column top selection uses (3*x+5*y) modulo 4, advancing −1 on a same-y south run, so adjacent strips appear in reversed A→D→C→B order. The visible upright surfaces originally paired to the lower half of the master are instead sourced from unrelated face_top / face_middle sheets. This explains specific straight south cap discontinuities that predate P7; other corner/tier cases require their own evidence.

First next isolated A/B: restore the proven x phase only for the supported normal brown SOUTH-only mask in both script and native output; preserve mesh and caster bits. Separately test sampling the corresponding lower section of the original matching master on the first upright face, at original scale, only where geometry matches. Verify neighboring terminations, positive/negative phase, genuine continued stone fragments, lamp-on/off and actual mining. Do not mirror the solution to other directions or claim that a one-tier master fixes lower tiers. No new artwork needed for this first comparison. No test or implementation performed yet.
