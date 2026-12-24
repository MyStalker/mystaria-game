# Environment prop art production, round 1 — 2026-12-23

**Scope:** Original Mystaria non-house environmental assets, using the existing Grimshire/Standard Farm reference inventory. Reference files do not enter the game or this repository. The earlier inventory is a functional-family baseline, not an exhaustive full-game asset extraction.

## Deliverables and approval
- 100 individually cropped candidate sprites across geology (6), flora/wetland (17), additional botanical forms (8), tree/wood (22, one earlier sapling reused), mine (27), outdoor furnishing (16), non-house greenhouse/ruin and remains (4).
- All 111 rows of the prior environment-family inventory have a tracked disposition: 71 candidate review, 9 previously approved/native pending, 8 rock-on-rock approved/native pending, 5 held, 5 preserved existing, 9 terrain integration separate, 2 shared candidates, 1 reuse review, 1 house exclusion.
- Rock-on-rock visual fit approved. Don't infer general approval of all foliage, furniture, or every possible placement. User approved the more muted watercolor meadow aesthetic; continue the continuous same-material and real material boundary work before promotion. Keep R4 available for rollback.
- 22 woodland/wood sprites include 5 repaired cavity mattes and a higher-resolution oak. Native canopy/trunk separation and contact/lighting remain pending.
- Preserve existing skeletons; loose remains are new decorative candidates only. Greenhouse/ruin architectural art is conceptual until native 3D registration.
- The five mine holds: low dirt clods, floor fracture, damp stone stain (art corrections); rail and minecart registration (geometry contract). No production integration or native performance claim.

## Technical gates
- 32 world units per cell, outdoor 100.78 px/tile, cave 134.37 px/tile, existing character ~87px. Detailed botanical prop visual width around one tile; small clutter around 0.15–0.35 tile. Root anchor and actual solid footprint separate; foliage may be walkable.
- Every prop explicitly placed and persisted by the level author, with habitat constraint. No procedural scatter. No plants on bare stone except valid moss/lichen or rooted substrate.
- Separate actual world-space illumination/shadow proxies; no fake baked cast shadows. Require native screen comparisons, shape/collider and correct ground contact fit; validate closed/open and walkable states separately.
- 106 handoff covers approved grass R4, B+C painterly water, R6c clear ice, and approved six flora; preserve until watercolor alternate and transitions are accepted. #105 C1 upper half-step correction supersedes earlier C1 lower-half candidate. Existing shoreline approval remains.
- Source/state catalog and proof images remain local to art work until approved; public docs contain decisions only.

## Next production
One design per visually distinct named species before seasonal/growth/harvest state variants; prioritize remaining berry/mushroom/herb forms and actual geometry modules. Terrain seam/edge work remains independent. A representative cave/environment level must pass native art review before Dev Kit implementation; no Phase 0 until user approval.
