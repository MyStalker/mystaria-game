# First Room stone integration — 2026-12-22

Status: isolated candidates, not a release or production merge. Art approval, route correctness, and performance approval are deliberately separate gates.

## East stair V3 — art approved

- Owner approved the native East staircase appearance on December 22. Preserve it as a reference for other flights.
- Fit 12 broad irregular real stone treads into the existing one-cell-wide, four-cell-long authored staircase at East (2, 7.5) to (6, 7.5). Preserve traversal, logical elevation, actual landings and neighboring routes.
- Visible and shadow-casting geometry are paired (1,431 triangles). 60 tread probes, 90 query rows, 2,317 native/script chunk comparisons and 208 view updates matched. Actual climb, upper sidestep, reverse and descent passed on native Vulkan Mobile.
- V1 repeated rectangular support faces and V2 exposed a black ground gap at the top landing; reject both. V3 welds bank-foot vertices to the true owner boundary, without changing above-floor geometry or UVs. Matched landing ROI had no black gap after correction, with shadows on and off. Actual moving 3D shadows remain.
- Other flights remain untouched. Next: separately fit the one-wide North flight (test actual wet treads and unchanged waterfall); then continuous two-wide North flight with no central shoulder, shadow/caster seam or UV reset. Test both lanes and across the center.

## Wall P3/P4 — early local proof, NOT seamless approval

- P3: replace only protected normal-stone SW corner at (7,5,+1). Irregular bevel confined to upper ~0.2 tier, cardinal lower faces; eliminated straight bright shading stripe of P2. 54 native/script chunks matched, protected geometry unchanged after two unrelated hammer cuts.
- P4: dry normal-stone south-facing pair at (13,5,+1)/(14,5,+1), fitted A→B local join. 46 native/script chunks matched. Reciprocal eligibility and exact stock end collars preserve fallback correctness. Two actual cuts rendered correct first engine post-draw; protected geometry intact. No monitor-scanout or general mining-performance claim.
- The new pair still meets stock surrounding walls with visible seams. Owner explicitly rejected calling the walls seamless. Fix visual continuity across compatible rock joins, including corners and legacy transitions; retain individually shaped stone, dark colored exterior lineart, and real 3D relief. Don't sacrifice material distinction by smoothing every edge alike.
- Current source direction is intentionally limited; other orientations and exposed newly cut corner fall back to stock. No blanket rollout until matched native visual QA covers those joins. Caster submission grew on P4; this is not established as an optimization.

## Follow-through

Keep approved East as a frozen candidate; do not overwrite the playable beta, saves, or another developer's checkout. Privately review multiple art passes; reject visible seams/hard lighting squares before owner review. Native route and changing-light/wet-state validation before any promotion. Export a playable build only once testing is complete.
