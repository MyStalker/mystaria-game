# Water depth: proposed acceptance contract, 2026-12-22

Design and tests to prepare before the Stage 5 source interface handoff. This is not a change to the shipped mechanics or the actual liquid unit/capacity schema. Do not implement against historical prototype units. Claire retains environment integration; isolated depth solver and rendering fit pending ownership confirmation.

## Reference fixture

A dry approach at bed elevation 0, a half-depth trench cell at -18 world units, a full-depth open basin cell at -36, connected along an unobstructed lip at -18. Outer spill lip at 0, sealed neighboring cavity at a lower elevation. Source, drain, and a valid escape route. Same horizontal cell area. Values below use an abstract reference volume where one unit raises a full cell's level by one world unit; convert to the deployed fixed-point units and assert conservation and surface heights within one actual quantization step. This is an oracle fixture, not a proposed spell-ammo exchange rate.

| Case | Reference volume / action | Expected |
|---|---|---|
| Empty | 0 | Both beds dry. No dark water decal or stale wet geometry. |
| Isolated puddle | 4 into deep basin | Basin depth 4, surface -32; shelf remains dry. |
| Fill to shelf | 18 into basin | Basin depth 18, surface -18; shelf has no positive water depth. |
| Connected pool | 26 total | Basin depth 22, shelf depth 4; common waterline -14. |
| Near overflow | 50 total | Basin depth 34, shelf depth 16; common waterline -2; no spill. |
| Full pool | 54 total | Basin depth 36, shelf depth 18, both waterlines 0. Exact outer lip threshold. |
| Overflow | Add 1 beyond full | One reference unit flows via valid outer spill route; no route through sealed neighbor. Account for downstream storage, no deletion. |
| Drain | Remove 28 from full | Return to volume 26 connected-pool state; if sink is empty, no negative volume or hidden reservoir. |
| Drain below shelf | Remove 10 from 26 | Basin depth 16, surface -20; shelf dries and no old surface remains there. |
| Sealed vs opened | Separate low neighbor with blocking rock, then cut real opening | No transfer through closed rock. After valid breach, transfer locally with conserved sum. First visible accepted cut and water/occupancy use coherent committed state. |
| Cave-in and topology | Block a wet cell, reopen route | Displaced water explicitly reroutes or is tracked in a bounded reservoir; no water inside solid rock and no silent loss. Preserve existing game-approved semantics if different. |
| Source/outlet | Multiple pulses, blocked and open outlet | Count actual emitted/drained units; store overflow rather than double-debit. Empty-drain and full-source boundaries safe. |
| Save/load and area transition | Persist a partially filled and frozen fixture | Same logical volume/elevation/ownership and visuals after reentry; no residue, duplicate entities or ghost pools. |
| Wakecraft | Refill with partial free capacity, repeated request, pour, drain, freeze/thaw/steam | Use actual live costs/refund/in-flight inventory and existing contact effect. Track sources, sinks, held/reserved water, frozen/steam state if represented; no net invention. Do not silently expand existing deep-water freeze rules. |

## Visual and traversal acceptance

- One waterline and no artificial rim where the underwater bed steps. Depth tint changes continuously; shallow floor visible, half-tier shelf recognizable, full pool darker. Irregular soft shoreline only where liquid meets air/bank, preserve prior connected GPU painter as parity reference; no bright repeated rings, hard squares or light leaking through solid walls.
- Stairs, ramps, waterfalls, portal views, natural spring and fissure on both stone/silt; real camera movement and dynamic held lantern, enemy/player occlusion. Distinguish downhill puddle flow from wide river. Same scene before and after accepted wall cut, both lamps.
- Existing half-tier auto-hop design and wet movement slowdown/no dodge roll. Full-depth swimming/ice bridges are separate unapproved decisions. First safe pilot can disable deep entry and ensure an escape route if water rises around actor. AI uses authoritative depth and connectivity not art color.
- Water simulation uses local bounded dirty columns + neighboring openings, stable update order and settled frontier. Convergence with no per-tick all-map regeneration, no GPU readback for gameplay. Geometry and surface publication refer to the same logical revision. Large burst may be queued, but never display water over an invalid opening or silently drop volume.

## Measurement

Record unchanged native Stage 5 baseline at matching hardware, settings, camera, and test route. Then test isolated pour, cluster, full trench, spill, drain, breach, cave-in, transition, and repeated casts. Record liquid solve, water mesh/publication, GPU water draw (separate), and total frame median/p95/p99/max plus first-visible-correct event latency. Provisional local CPU water pulse aim <1ms p95 ordinary activity and no meaningful total-frame regression, with correctness first. 2ms lighting target is separate; 16.7ms total frame target for 60 FPS. Include unaccounted/presentation intervals and weaker hardware test later. Do not call static art or synthetic solve native gameplay acceptance.
