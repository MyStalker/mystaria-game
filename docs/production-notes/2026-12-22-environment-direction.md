# Environment art and geometry production notes — 2026-12-22

Status: art direction and isolated technical pilots, not gameplay implementation. Approved decisions are distinct from candidate visuals. The current playable beta and renderer integration work were not modified.

## Decisions
- One authoritative 3D block grid governs height, occupancy, collision, support, sight and valid floor surfaces. Ordinary mining expands the current elevation horizontally. Do not synthesize automatic stairs, ramps or new traversable tiers after a cut; authored stairs and existing sanctioned ramps are intentional. Real structural support changes and cave-ins remain.
- Illustrated 2D source art is mapped onto physically meaningful 3D surfaces. Light and shadows must respond to actual geometry. No hard square lighting or shadow artifacts. A floor must be visibly distinct at adjacent levels.
- Stairs use straight, longer, broad one-stone-per-tread geometry, irregular slab noses, and packed rock shoulders. No cobble fill or flat painted slope. Freestanding rocks may use up to half a tile at either exterior side only where a legal route, water path, or exit is not obstructed. True 3D shadows must follow actual rock silhouettes. V2 packed shoulders selected over V1's tall separate rails.
- The visual starting point for outdoors is the hand-painted textured path without wheel tracks, not the initial flat turf/dirt coverage demonstration. Use broad irregular vegetation/earth-density patches, quieter space between purposeful small detail groups, variable worn dirt pockets, and partly buried individually inked stones. No tall swaying grass or parallel wheel tracks in this pass. The latest mottled woodland concept is awaiting visual review, not production art.
- Material-specific lineart is a requirement: actual illustrated exterior stone shapes with dark colored lineart matching surrounding stone size. Dirt crumbles into smaller soil clods. Normal stone has irregular rounded chips and joints. Hard rock is sharper and faceted. Do not replace these with arbitrary waves, noise, false rock contours or texture-only edges. Color blending may soften joins, never replace material-specific exterior ink.

## Production approach
Stage floors, then wall edges, then stairs. Approve individual art candidates before installation. Existing approved turf and dirt source art can be reused for coverage tests without declaring it final visual direction. Patch density, natural contours, prop legibility and material-separated ink should be reviewed at actual gameplay camera scale with lighting both on and off. Use shared art atlases, stable world-coordinate patterns, local dirty updates and batched render meshes; no per-pixel CPU painting or rebuilding an entire room for a local cut.

Do not install placeholders without explicit owner approval. Coordinate integration with the active terrain renderer merge; do not overlap edits to its working copy or run conflicting GPU tests. Keep source art, candidate models and game test builds distinct.

## Verified isolated floor/wall pilots (not native)
- 16 static linear turf/dirt masks passed 128/128 compatible edge joins byte-for-byte. A horizontal same-height cut fixture updated four transition vertices; 211,968 pixels outside the local update and 221,184 lower-layer pixels stayed identical. Mask is grid-vertex-centered (+/- half cell relative to cell centers), not a per-cell floor surface. Void/other tier never becomes dirt. Native filtering, gutter/mip behavior, 3+ material rules, and performance are untested. The initial flat-texture appearance was rejected; coverage plumbing may be retained.
- Wall silhouette pilot passed 31 registered contour checks, three abstract closed-shell connectivity fixtures and ten planar open/blocked samples. These are not physical 3D ray or thickness tests, not proof of native shadow, water occlusion, collision, or lineart art quality. Reuse the registration math; produce actual material-specific illustrated edges and verify geometry-derived shadow silhouettes in-engine.

## Verified isolated 3D stair optimization (not in-game)
Blender CPU, same two cameras and two lamp transforms, same twelve chipped slab treads and landings. V2 uses interlocked side rocks, no directional shadows baked into its material. V3 simplifies only the decorative rock banks.

| Matched complete flight (receiver floor excluded) | V2 | V3 |
|---|---:|---:|
| Triangles | 4,512 | 3,108 |
| Control vertices | 2,406 | 1,704 |
| Geometry-only batched GLB (POSITION/NORMAL/indices; no textures or UVs) | 246,584 B | 197,836 B |
| Export split vertices | 9,108 | 7,428 |

Triangle count decreased 31.1%, geometry-only GLB 19.8%. The matched stationary CPU ray grid contains 90,000 floor points. Shadow state changed at 187 points (0.208%) for lamp A and 180 (0.200%) for lamp B relative to V2. Front and side opaque silhouette sampled differences were 0.256% and 0.158%. Both preserve actual dynamic shape-dependent 3D shadows; these numbers describe differences on the specified offline sampled receiver, not actual game performance. All 12 tread geometries unchanged. Visual bank bounds retain a centered 0.94-tile strip; actual gameplay clearance untested.

Choose V3 for the next *candidate* because side-stone shape is nearly preserved at lower mesh cost. Preserve V2 source; don't mistake 3,108 triangles as a final per-flight budget. Use artwork/atlas for fine line detail and geometry only for shadow/shape; evaluate whether simpler silhouette LODs and batching give further measurable native benefits. Authored .blend file size is not runtime memory. Prior native V6.1 had +768 visual triangles over its own baseline, not directly comparable to whole-flight V2/V3 totals; count whole equivalent flights with identical camera, layout, material and caster scope for comparison. Do not infer an FPS speedup from mesh bytes alone.

## Native validation still required
- Matched release settings, real screen timing, same map/seed/input; 60 FPS routine target (16.7 ms/frame) on roughly Steam Deck-class hardware, ordinary cut p95 <=25 ms, natural cave-in <33 ms, terrain-rebuild work goal <=8 ms. Separate actual frame interval, work time, GPU time and edit-to-first-correct-visible-frame.
- Test front and side staircase approaches, lateral exits, mid-tread actor occlusion, moving lamps, water against stair/rock, sealed and open tunnel, mining and collapse, view switch. Ensure no squares or invalid water visibility, no ghost geometry on first accepted render.
- Verify shared texture memory, batch draw and shadow pass costs, total exported mesh bytes and GPU buffer sizes, native scene with representative repeated flights; compare to matched previous renderer and use measured quality/performance before final asset promotion.

No playable build/export or live game code change from these isolated studies.
