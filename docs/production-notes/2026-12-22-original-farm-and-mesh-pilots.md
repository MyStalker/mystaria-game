# Environment production study — 2026-12-22

Status: isolated candidates; no production game integration, no new playable release, no performance claim. Stalker is final art authority.

## Outdoor material direction
- Separate bright short turf, distinctly deeper dense turf, ochre soil/path, cobble, water and shore materials. Dense grass is a ground material, not tall swaying sprites.
- Keep terrain coverage and collisions independent of art. Author distinct cardinal/corner transitions and stable variant selection; use illustrated clumps, not smooth color glows. Preserve quiet walking areas and readable material boundaries.
- A private reference study confirms a hand-authored layered map can separate visible soil/grass edges, fixed decorative art, invisible object placement markers and runtime props. The previous isolated pilot's single continuous wandering-path shader is not equivalent to that construction.
- A new isolated farm art study uses original individually cropped Mystaria-style assets for trees, weeds, stones, shrubs, structures, shoreline details and terrain. Reference art and map data are deliberately excluded from this public note and production/release distribution.
- For the separate art-study scene, the grid is 32 world pixels. Rascal's source canvas is 32×48 but front visible figure is about 17.4×26.7 world pixels. Measure actual visible art and logical footprint separately; align anchors; use uniform scaling instead of arbitrary aspect distortion. A front-aligned cottage door projects ~49 world pixels, ~1.84 visible Rascal heights in the isolated study. This is not verification at the production Camera3D angle.
- Source-derived scene arrangement remains a private study rather than a Mystaria level to ship. The original artwork is candidate art, not approval of every individual sprite or perspective.

## Wall atlas
- Straight-run V2 atlas: RGBA 1024×512, 414,708 bytes; three 768×120 ordered runs, 8 px gutters, distinct crumbling dirt, rounded normal stone, angular hard rock. Color atlas for opaque mesh ~346,472 bytes.
- Both stone runs unchanged from first pass. Smaller dirt fragments reduce its closed proxy mesh from 380 to 276 triangles; normal stone 420, hard rock 324. Mesh and ink silhouettes are paired; actual light/cast shadows are demonstrated in offline Blender. No exact native Godot render or frame-time result.
- Ordered A→B run only; NOT freely looping, not a finished corner kit. Next: authored concave and convex corners, material junctions, independent diagonal contact and dig exposure. Preserve continuous actual 3D volume/shadow silhouette and dark colored exterior lineart; no generic waves or hard square lighting.
- Horizontal-only ordinary mining remains unchanged; no automatic stairs or height routes.

## Optimized stair geometry
- Equivalent complete 12-tread textured flights: V2 4,512 → V3 3,108 triangles (31.1% fewer). Textured GLB 746,720 → 684,536 bytes (8.33% smaller, identical 426,524-byte texture); geometry attribute/index bytes 318,528 → 256,344 (19.5% fewer).
- 1536×162 shared texture atlas using existing wall art. Continuous slab cap/riser UV; physically raised uneven tread silhouettes and shoulder stones. One opaque lit surface, normals, UVs and cast-shadow flag verified by clean standalone Godot 4.8 import. 60/60 step probes per candidate/proxy and 36/36 static clearance samples passed. Two Blender lamp positions demonstrate genuine moving geometry shadows. This is not a production camera, 4.7.2 native render, movement-route proof or GPU benchmark.
- Do not merge while the other environment integration is in flight. Native gameplay integration and visual validation are separate acceptance gates.
