# Smelting Forge — Bellows and Fire VFX Handoff

**Status:** Approved visual direction and implementation brief. Artwork is approved and archived in the ChatGPT Library. Binary repository transfer, Godot integration, and runtime verification are still pending.

## Objective

Implement the approved front-facing smelting forge bellows and responsive fire effects using the existing smelting simulation. The effects communicate fuel state, temperature, and bellows airflow. They must not alter smelting calculations, action timing, resource consumption, or player input behavior.

Claude Code owns implementation and engine validation. Stalker is final authority on visual changes. This brief distinguishes approved behavior from suggested technical approaches.

## Governing references

- `CREATIVE_STUDIO_GUIDE.md` — project workflow and authority.
- `SMELTING_PIPELINE.md` — approved smelting art layers, fuel/effect requirements, and production acceptance direction.
- `BLACKSMITHING_DESIGN.md` — approved smelting gameplay loop and implement/station principles.
- `ASSET_CATALOGUE.md` — persistent asset IDs, exact Library records, and approval status.

Use the current main-branch versions. The existing smelting simulation remains authoritative for fuel, temperature, ash, and bellows state. Do not create a parallel gameplay simulation for visuals.

## Approved visual assets

All source art is archived in the ChatGPT Library under `/Mystaria Development Studio/Forge Production/Approved Components/`. The exact persistent Library IDs and technical details are in `ASSET_CATALOGUE.md`.

| Asset ID | Asset | Role |
|---|---|---|
| SMELT-FORGE-001 | Forge base | Static front-facing furnace architecture; keep chamber contents separate. |
| SMELT-BELLOWS-003 | Wooden/metal bellows frame | Stationary structure and nozzle. Do not squash or stretch the wood/metal. |
| SMELT-BELLOWS-004 | Expanded leather layer | Expanded endpoint for the deformable burgundy leather. |
| SMELT-BELLOWS-005 | Compressed leather layer | Compressed endpoint for the deformable burgundy leather. |
| SMELT-GUST-001 | Air gust | Brief horizontal airflow streak effect, travelling left-to-right. |
| SMELT-FIRE-002 | Flame particle | Small upward flame particle emitted independently by each burning coal. |
| SMELT-EMBER-001 | Ember particle | Small glowing fragment for occasional sparks and bellows-driven scatter. |
| SMELT-GLOW-001 | Heat glow | Diffuse orange-red watercolor wash beneath individual hot/burning coals. |
| SMELT-SMOKE-001 | Smoke particle | Sparse diffuse smoke puff. |
| SMELT-FIRE-003 | Shared flame source sheet | Preserved source master for three larger flame shapes. |
| SMELT-FIRE-004A | Tall shared flame | Large upward flame silhouette. |
| SMELT-FIRE-004B | Broad shared flame | Shorter, wider shared flame silhouette. |
| SMELT-FIRE-004C | Windswept shared flame | Right-leaning flame silhouette for airflow response. |
| SMELT-FIRE-001 | Fire-band spritesheet | Approved alternate-use reference only. It is not the primary coal fire system. |

The three SMELT-FIRE-004 component textures are individual RGBA crops from the approved source sheet, each with 32 px transparent safety padding. The source sheet is preserved unchanged.

## Bellows behavior

### Approved behavior

- The wooden support frame and metal nozzle remain stationary.
- The burgundy leather body compresses toward its centerline when the player pumps.
- The nozzle/forge attachment point remains fixed.
- Expanded and compressed leather endpoints are approved references.
- Do not deform the wooden frame or metal nozzle.

### Implementation guidance

Use a deformable mesh, shader, or equivalent method to interpolate the leather between its expanded and compressed states. Register both endpoints to a common canvas and fixed nozzle anchor before runtime use. If the current frame asset contains moving wooden arms that need independent pivots, isolate and animate those only if this can be done without distorting the timber; preserve the stationary frame structure.

## Fire system

### 1. Individual coal flames — required

Every burning coal is its own visual fire source.

- Attach the emitter to the coal instance so the flame follows it if the coal moves.
- Cold/unlit coal produces no flame.
- Smoldering coal may show only a restrained glow and occasional tiny ember.
- Burning coal emits small upward flame particles using SMELT-FIRE-002.
- Flame height, emission, brightness, and heat glow respond to the existing coal temperature/fuel state.
- When a coal is consumed or extinguished by the simulation, its flame and glow fade out with it.
- Do not use one continuous flame strip across the whole fuel bed.

The flame texture is static artwork. The flame must nevertheless be visibly animated at runtime: continuously spawn and move particles upward, vary scale/rotation/opacity/lifetime, and introduce subtle shape wavering/deformation. It should read as flickering fire, not as a static sticker drifting upward.

### 2. Shared overarching flames — required

Use a restrained shared-flame layer in addition to individual coal emitters.

- Initial target: approximately 2–3 larger shared flame instances across the fuel bed. Treat count, placement and scale as tuning values, not hardcoded design constants.
- Place them in gaps between coal groups so they visually connect individual coal fires.
- Reuse the tall, broad and windswept approved shapes; vary which shape is used, its scale, phase, and timing.
- Animate continuously with gentle independent wavering, shape deformation, scale variation, and opacity changes.
- Avoid synchronized movement, a solid wall of fire, or flames that conceal the coal silhouettes and interaction targets.
- Shared flames should fade down when the fuel bed is cold/empty and become more vigorous as the existing simulation indicates stronger burning.

### 3. Bellows response — required

When the existing bellows pump action fires:

- Compress the leather bellows.
- Briefly show the approved air gust travelling from the left bellows toward the right across the coal bed.
- Push individual flame particles rightward while retaining an upward component; briefly increase their height/intensity/emission.
- Make the shared flames visibly surge and lean right, especially the approved windswept shape.
- Scatter a modest number of embers to the right.
- Push existing smoke particles rightward briefly, then let them resume their slow rising drift.
- Let the effect recover smoothly to its normal upward flicker after the pump impulse.

The gust's approximate 0.3 s display duration is a provisional visual starting point only. Tune against the actual pump animation and simulation timing. Visual effects must not delay, accelerate, or otherwise alter the gameplay pump action.

### 4. Heat glow, embers and smoke

- Place each coal's diffuse heat glow beneath the coal/flame layers. Scale and opacity should follow its existing temperature state.
- Use embers sparingly. Most may rise gently; a pump event can add a brief directional scatter.
- Keep smoke sparse and translucent. It should rise, expand, rotate subtly, and fade; pump airflow temporarily pushes it right.
- Do not allow glow overlap to wash out the coal bed. Do not let smoke obscure coal targets.

## Suggested layer order

1. Furnace chamber background.
2. Per-coal heat glows.
3. Coal sprites/fuel bed.
4. Shared flames emerging from gaps between coal groups.
5. Individual coal flames, with origins anchored at the coal surfaces.
6. Embers and ash/dust particles.
7. Smoke particles.
8. Existing foreground furnace lip/frame as required by the approved scene composition.

Confirm the actual existing scene layers and masks before finalizing this order. The foreground lip may need to render above some effects to preserve depth.

## Suggested technical approach (not a mandated engine design)

- Drive all visual state from the existing smelting simulation's coal temperature, fuel quantity, and pump event.
- Use GPU particles, lightweight custom particle nodes, animated meshes, or shaders where they fit the current Godot architecture.
- Prefer instanced emitters and shared materials over a separate expensive simulation for every pixel.
- Apply a short-lived rightward airflow impulse to particles and flame deformation; blend back to upward motion rather than snapping.
- Randomize phase and emission timing per coal/shared flame to avoid synchronized flicker.
- Keep particle counts bounded and expose visual tuning values in configuration/resources rather than burying them in logic.
- Confirm alpha import/filtering and inspect the effects over the actual furnace background at the prototype's target resolution.

Claude may propose a simpler or more robust implementation if a technique proves unsuitable, but should preserve the approved visual behavior and request approval before changing the intended appearance.

## Acceptance tests

1. A cold fuel bed displays no active flame particles or shared flame layer; only simulation-appropriate residual effects may remain.
2. Each burning coal visibly produces its own upward-moving, continuously flickering flame.
3. Flames remain attached to moving coal sprites.
4. Shared flames bridge gaps between coal groups without hiding individual coal silhouettes or hit targets.
5. Individual and shared flames animate independently and do not visibly pulse in unison.
6. Higher simulated heat produces a visibly stronger fire response without changing heat calculations.
7. Pumping visibly compresses the leather while the wood/nozzle remain fixed.
8. A pump impulse drives the gust left-to-right and makes both flame layers lean/surge right, with embers and smoke reacting briefly.
9. All effects recover smoothly to normal upward movement after the pump impulse.
10. Consuming/extinguishing fuel fades the corresponding flame/glow and eventually the shared fire layer.
11. Practice mode and actual smelting use the same visual behavior.
12. Visual effects do not block coal selection, shovelling, ash brushing, or other existing interaction targets.
13. No VFX code changes gameplay temperature, fuel, ash, stamina, mana, scoring, timing, or input rules.
14. Performance remains stable at the maximum expected number of visible coals and particles.

## Outstanding technical preparation

- Import the Library-approved binaries into the repository under `assets/ui/smelting/forge/` and verify each against the catalogue/manifest.
- Align bellows frame, nozzle and leather endpoint anchors on a common canvas.
- Confirm the shared flame component crops and per-coal flame particle read well at in-game scale.
- Inspect alpha fringes and glow overlap over the actual furnace background.
- Validate the deformation, particle response, layering, input hit regions, and performance in Godot.

## Status

- Artwork approval: complete for the assets listed above.
- Library preservation: verified for the source sheet and three extracted shared-flame components.
- Catalogue: updated on main with the shared flame source and component records.
- Binary repository transfer: pending.
- Godot implementation and runtime verification: not claimed.
