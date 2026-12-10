# Development log: Assignment 001, Playable Mining Prototype

Newest entries first. Each entry records what was implemented, how it was tested, known bugs,
configurable values, architectural decisions, deviations from approved design and open questions.
"Verified" means an automated or manual test actually ran; anything else is marked untested.

---

## 2026-12-10: Wave 2, underground visibility and minimap

Branch `claude/project-thread-u018iy`. Feature folder `features/visibility/`.

### Implemented
- **Line of sight** (`VisibilityMap`, simulation only). A cell is visible when a straight line
  from Rascal's exact position (not his cell) reaches any part of it without crossing a
  vision-blocking cell. Omnidirectional, independent of facing. A line passing exactly through a
  corner is blocked if either side cell blocks, so there is no seeing through a diagonal crack
  where two walls touch. Wall cells tucked into a room's inside corner are shown when both walls
  beside the corner are seen (otherwise every room corner was a black notch).
- **Three states per cell.** Visible: live, full colour. Remembered: last-observed snapshot of the
  terrain, monochrome. Unseen: black. Changes out of sight (e.g. a collapse) do not reach the
  memory until the cell is seen again.
- **Rendering.** `MemoryLayer` (a collision-free TileMapLayer inside TerrainView) draws the
  remembered snapshot over the live tiles; `FogRenderer` (one quad, `fog.gdshader`) blacks out
  unseen cells and greys remembered ones. Fog uses hard cell edges so nothing concealed bleeds
  through. Fog sits at z 5: above terrain and props, below feature overlays (z 10).
- **Excavation updates sight before the next frame is drawn** (terrain changes in sight trigger a
  deferred recompute in the same frame).
- **Minimap** in the top-right corner (`Minimap`). Same rules: visible cells in colour, remembered
  cells grey, unseen cells blank, ore only once exposed. A 40×40-cell window centred on Rascal.
  The F1 debug label now sits under it.
- **F3** (`debug_line_of_sight`) lifts the fog and tints cells by state: green visible, blue
  remembered, red unseen.
- Hooks for later: node in group `&"visibility"` answers `is_cell_visible(cell)` /
  `is_cell_explored(cell)`; nodes in group `&"hidden_when_unseen"` (future creatures) are hidden
  whenever their cell is out of sight. Visibility is not enemy detection and nothing reads it as such.
- Active on `underground` and `sandbox` maps (configurable), so the sandbox shows it today.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-10)
`godot --headless --path . res://tests/test_runner.tscn` → **41 passed, 0 failed** (16 new in
`tests/unit/test_visibility.gd`). Covered:
- Walls block sight; the far room and ore inside rock stay concealed with no snapshot.
- From 540 eye positions along a corridor, no cell beyond the first wall face is ever visible.
- Long corridor: both walls stay visible end to end even with Rascal hugging one side.
- Diagonal cracks between touching walls never leak sight (adjacent and from every position in
  the room).
- Memory: cells leaving sight become remembered; an out-of-sight collapse leaves the memory
  showing floor (live tiles and collision are rubble); seeing it again updates the snapshot.
- In a running world: breaking a wall reveals the room behind it before the next frame, fog and
  minimap update (ore appears in colour on the minimap only once exposed); remembered cells show
  monochrome on both; the memory layer has no collision; facing does not change sight; the
  `hidden_when_unseen` group works; the feature skips non-enabled map kinds; the minimap sits in
  the top-right corner; the sight extent covers the whole screen at every zoom level.
- Flood fill vs brute force over 60 random positions in the sandbox: misses 35 of 8,657 visible
  cells (0.4%), all far cells seen only through hairline slivers. Misses hide; they never reveal.
- Timing: sandbox big hall 5 ms per recompute at a 32-tile extent; a fully open 80×80 floor
  takes ~50 ms at 32 tiles but ~7 ms at the default-zoom extent (~13 tiles), which is why the
  extent is bounded by the screen by default.
- Rendering checked by eye under Xvfb (`tests/capture_visibility.tscn` walks Rascal around the
  sandbox and saves play, zoomed-out and F3 screenshots).

**Not yet verified:** Windows, real keyboard/mouse play, procedural cave maps (generation lands in
another wave-2 thread), and frame time on large open caverns at the widest zoom.

### Known issues / deviations
- **Sight extent follows the screen.** Sight is evaluated out to just past the screen corner at
  the current zoom (capped at 32 tiles). Everything on screen is correct, but parts of a large open
  cavern that were never on screen are not mapped on the minimap until they are. Turn off
  `limit_sight_to_screen` to always use 32 tiles (slower in open caverns).
- Sight is recomputed every 4 px of movement, not every frame.
- Remembered cells keep a terrain snapshot only. Remembered tile damage is not drawn separately;
  crack overlays from the mining feature draw on top and are greyed like everything else.
- Static props (obstacles) in remembered areas are shown live but greyed; only nodes in
  `hidden_when_unseen` are hidden. Moving creatures should join that group.
- Rascal can still be drawn over the north wall (milestone 1 known issue); no wall cutaway yet.

### Configurable values (`data/config/visibility.tres`)
| Value | Current |
|---|---|
| Map kinds with line of sight | underground, sandbox |
| Max sight extent | 32 tiles |
| Limit extent to the screen (+ margin) | on, +2 tiles |
| Recompute after Rascal moves | 4 px |
| Remembered brightness / lift / tint | 0.75 / 0.1 / slightly cool |
| Unseen colour | black |
| Minimap cell size / window | 5 px / 40 cells (200 px square) |

### Shared files touched
- `world/hud.gd`: new `add_corner_panel(control)`; the F1 debug label moved into that top-right
  column, under any corner panels. No behaviour change otherwise.
- `data/config/visibility.tres` (new).

### Open questions
- Should remembered areas also keep a snapshot of objects (supports, dropped items) rather than
  greying the live ones?
- Is the screen-bounded sight extent acceptable, or should sight map large caverns beyond the
  screen at some performance cost?
- Minimap: toggle key, zoom, or entrance marker wanted? (No input action reserved yet.)

---

## 2026-12-10: Milestone 1, project foundation and movement

Branch `claude/project-thread-sfbmi4`. Engine Godot 4.7.2-stable (matches Stalker's install).

### Changes after first review (Stalker, 2026-12-10)
- Sprint is now **2.0× walking speed** (8 tiles/s), up from 1.7×.
- Standing still, Rascal now **faces the mouse**; while moving he faces his movement direction.
  A 4 px dead zone stops him flickering when the cursor is right on top of him.
- Placeholder art recoloured to Stalker's reference palette (charcoal-purple fur, cream belly,
  snout and horns, pale spots on the back), keeping the original simple shapes. Only a faint
  wobble on the body and head edges hints at fur. No tail. (A fluffier version with a big striped
  tail was tried and rejected by Stalker.)
- Default zoom (2×) confirmed as correct.

### Implemented
- Godot project (GDScript, GL Compatibility renderer, 1280×720, canvas_items stretch).
- Square tile grid (`Grid`, 32 px tiles) and simulation-side `TerrainMap` (terrain + per-cell damage,
  change signals, bedrock outside bounds).
- Data-driven definitions: `TerrainDef`, `ItemDef`, `ToolDef` resources and the `Defs` registry.
  Seven terrain types (floor, soft earth, stone, hard rock, copper-bearing rock, rubble, bedrock),
  four items (copper ore, wooden support, basic pickaxe, prospector).
- `ToolInstance` (per-tool durability), `ToolBelt` (carried tools, select with 1/2/3),
  minimal slot `Inventory` (stacking, capacity). No gameplay uses them yet.
- `Events` bus with the signals the wave-2 features need (movement, strikes, breaks, readings,
  supports, collapses, damage). `DebugFlags` with all overlays off by default.
- `TerrainView`: TileMapLayer built at runtime from terrain definitions, with generated placeholder
  tile art and per-tile collision; repaints automatically when `TerrainMap` changes.
- Rascal: continuous WASD movement with acceleration/deceleration, normalized diagonals, circle
  collider that fits one-tile tunnels, Shift sprint (movement only, no cost yet), mouse aim
  (`aim_cell`, `aim_direction`), toward/away facing with horizontal mirroring, walk bob,
  footstep events. Placeholder kobold drawn with primitives.
- Follow camera: fixed orientation, smoothed follow, stepped zoom (mouse wheel or +/-).
- World scene with automatic feature loading (`features/<name>/feature.tscn`), HUD host, hovered-cell
  outline, F1 debug info panel, F2 grid overlay, placeholder obstacles.
- Sandbox room exercising every terrain type, corridors, pillars and obstacles (main scene for now).
- Headless test runner (`tests/test_runner.tscn`) and a screenshot helper.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-10)
`godot --headless --path . res://tests/test_runner.tscn` → **25 passed, 0 failed** (after review changes). Covered:
- Data: all terrain registered; basic pickaxe needs 2/4/6/8 strikes on soft/stone/ore/hard;
  bedrock unbreakable; rubble drops nothing; tool durability clamps and repairs; inventory stacking
  and overflow; tool belt selection.
- Terrain map: grid conversions (including negatives), damage ratio, terrain change clears damage
  and emits once, out-of-bounds is bedrock, sandbox parses.
- Movement (real physics frames in a real World): position not tile-snapped; reaches 4.0 tiles/s;
  diagonal speed equals straight speed; sprint reaches 8.0 tiles/s and falls back to walking when
  `sprint_permitted` is false; stops when input released; never enters solid cells; slides along
  walls; navigates a one-tile winding tunnel; a wall cell becomes passable the moment it is set to
  floor (excavation path); obstacles block; facing toward/away and left/right follow movement;
  footsteps only while moving; camera settles on Rascal, zooms, never rotates.
- World: main scene boots, emits `world_ready` once, tiles mirror the map, debug flags default off.
- Main scene also ran 120 frames headless with no errors or warnings, and rendered correctly under
  Xvfb (screenshot checked by eye).

**Not yet verified:** running on Windows, real keyboard/mouse feel (tests drive movement through
`move_intent_override`), and performance on large procedural maps.

### Known issues
- Rascal is drawn on top of wall tiles directly north of him; there is no depth sorting between
  terrain and actors yet. Expected to be revisited with the visibility/cutaway wall work.
- Placeholder art only; tile art is generated from colours at startup.

### Configurable values (prototype, not balance)
| Value | Where | Current |
|---|---|---|
| Tile size | `core/grid/grid.gd` `TILE_SIZE` | 32 px |
| Walk speed | `data/config/rascal_movement.tres` | 4.0 tiles/s |
| Sprint multiplier | same | 2.0× (8 tiles/s) |
| Acceleration / deceleration | same | 60 / 80 tiles/s² (≈0.07 s to full speed) |
| Footstep stride | same | 0.55 tiles |
| Collision radius | same | 9 px |
| Zoom levels | `FollowCamera.zoom_levels` | 1.0–3.0, default 2.0 |
| Terrain hardness | `data/terrain/*.tres` | soft 2, stone 4, ore 6, hard 8, rubble 2 |
| Basic pickaxe | `data/items/basic_pickaxe.tres` | power 1.0, 0.35 s swing, 200 durability, 1.75-tile reach |
| Prospector | `data/items/prospector.tres` | 12-tile range, 30° cone, 40-tile surface radius |
| Inventory capacity | `World.DEFAULT_INVENTORY_CAPACITY` | 12 slots |

### Architectural decisions
- GDScript and the GL Compatibility renderer: simplest toolchain, broadest Windows GPU support.
- Ore is a terrain type with a drop rather than a separate ore layer; rubble is a terrain with no
  drop. Simple, and makes "rubble never yields ore" structural.
- Features load from `features/*/feature.tscn` so parallel threads don't edit the same scene file.
- Every input action and debug key is defined now so later threads don't edit `project.godot`.
- Rascal faces toward/away based on movement direction, or the mouse when standing still
  (sprites are toward/away only per Stage 3); features can turn him with `face_toward()`.

### Deviations from approved design
- None known. Sprint costs, survival and visibility are intentionally not in this milestone.

### Open questions for creative direction
1. ~~Sprint speed~~ answered: 2× for now. Walk speed (4 tiles/s) still to be judged in play.
2. ~~Face the mouse when idle?~~ answered: yes, implemented.
3. ~~Zoom~~ answered: default zoom is correct.
