# Grass style comparison and cave follow-up — 2026-12-22

These are isolated art/implementation experiments, not a production merge, final art signoff or playable export.

## Exterior grass

The original low-resolution grass studies were rejected: either lumpy moss, too little blade detail, or insufficient distinction between dense and light turf. Retain the logical material/edge system and approved scale; replace the art.

Two original source treatments study different high-resolution illustrated RPG approaches:

- **Fell Seal-inspired:** fuller, warm olive/sap-green short directional brush marks and clearly deeper grass mass. Studied official developer gameplay imagery; no installed raw texture was located.
- **Doraemon-inspired:** broad watercolor pigment variation and much finer flecks, with softer visual hierarchy. Accessible installed terrain material proved to be a 512×512 mipmapped source texture; actual texture-to-world scale was not established. Only original Mystaria art is used in either candidate.

For A/B, change only the RGB grass contribution of the existing 22×14-cell house sample; identical semantic coverage, authored paths, stones, props, contacts, actor and camera. Each plate 3520×2240 (160 source texels per logical cell). 4,160,835 zero-mask RGB texels bit-exact in both comparisons. No new blockers or geometry. Not a full map render or runtime terrain architecture proposal.

Native Godot 4.7.2 Mobile Vulkan, RTX 5070, 1920×1080: both candidates captured in the same isolated Camera3D art-test scene. Exact calibration passed four profiles per candidate; exterior cell pitch 100.7775 px and Rascal projected body 87.19266 px. Unchanged field control image hash matched. Both native frames visually reviewed and delivered for owner choice. Recommendation: Fell-inspired grass reads more naturally against current authored architecture and retains recognizable blades. Doraemon-inspired offers a softer alternative; its broader washes may still feel mosslike. Wait for owner direction before expansion. No claim of full gameplay traversal or performance.

## North stairs

East V3 remains art-approved and frozen. N1, N2, N3 separately fitted to one-wide four-cell North staircase. N1 1,431 caster pairs, N2 1,956, N3 1,711; strong traversal/caster/query checks passed. N3 has fewer faces than N2; not a measured frame-time improvement. Final N3 native/reference 2,317 chunks across 208 updates matched. Actual North ascent/reverse descent, both edge stances, four same-lamp shadow pairs and real one-unit Wakecraft refill/pour passed. Four runoff packets; positive wet pixels on all three in-frame treads. Original adjacent waterfall and basin unchanged; East, West and wide flights untouched.

Reject the art of all three North passes for now: the footprint still reads as a tall straight rectangular strip at ordinary zoom despite more irregular chipped treads and shoulder stones. Don't repeat tiny changes within identical bounds. Next layout proposal: discrete staggered outboard shoulder islands partially occupying otherwise dry neighboring ground, not continuous rails. Keep the true walk lane, wet basin, waterfall and landings clear. Validate actual near-edge travel, other routes, collision and shadow shape before any promotion.

Inherited issue identified and reproduced: stair runoff can render over Rascal's upper body because authored water uses a later Canvas overlay over the native 3D character. Track separately. Any local fix must respect the actual native depth/solid-rock occlusion, only affect genuinely matching wet stair positions, preserve water volume/flow and waterfall, and test both dry/wet and behind-rock cases. No broad visibility workaround.

## Wall joins

P5 softened shared lower-face joins numerically but left cap-painted vertical lines and produced an artificial dark horizontal row. P6 used continuous opaque source plates spanning the cap/bevel/face, but shallow side-only art elongated in the unfolded vertical dimension and introduced obvious bands; rejected. Physical meshes and caster geometry remained identical to P4 and reciprocal eligibility safely expired. Do not iterate more blur or overstretch strip art.

Next: bespoke normally scaled opaque paired cap-and-face masters per tested socket, 64 world units wide × 68 depth (32 planar cap + 36 vertical face). Author 768×816 at 12px/world, downsample native to 384×408 at 6px/world; actual shared seam center U and cap/vertical fold remain registration metadata, not drawn lines. Paint continuous rock/fracture structure across joins and match both outside controls; preserve normal material and exterior colored dark ink. Validate all three registered S-facing joins in native scene with lantern on/off, motion/dig and fallback. Orientation-specific variants remain necessary. No blanket rollout.
