# Development log: Assignment 001, Playable Mining Prototype

Newest entries first. Each entry records what was implemented, how it was tested, known bugs,
configurable values, architectural decisions, deviations from approved design and open questions.
"Verified" means an automated or manual test actually ran; anything else is marked untested.

---

## 2026-12-10: Excavation and pickaxe durability (sections 8 and 9)

### Changes after first playtest (Stalker, 2026-12-10)
- **Directional digging.** Rascal now digs the adjacent tile in the direction of the mouse; the
  cursor no longer needs to be over the tile. The target is the first solid cell along a ray from
  Rascal toward the mouse whose nearest edge is within reach. Reach is now measured to the tile's
  nearest edge, and the basic pickaxe reach changed from 1.75 to 1.0 tile (adjacent tiles only).
  The mouse-cell outline is hidden while the pickaxe is selected and the target tile is outlined
  instead.
- **Full inventory drops ore on the floor** as a pickup where the tile was, instead of losing it.
  Walking over it picks it up once there is room (`item_collected` fires then).
- Swing speed (0.35 s) approved as is.
- Tests: **51 passed, 0 failed** (4 new: directional targeting, edge-distance reach, digging
  toward the mouse in a real World, ore dropped and picked up). Checked a render by eye under Xvfb.

Branch `claude/project-thread-xarjnl`. Everything lives in `features/mining/` (see its README),
plus two small shared edits: `tool_repaired` signal and the stage-4 note on `tile_struck` in
`autoload/events.gd`.

### Implemented
- Mouse-directed excavation: hold left mouse with the pickaxe selected (key 1) to strike the
  cell under the cursor once per `swing_interval`. The first swing is immediate; releasing and
  clicking again cannot beat the swing timer. Holding over open ground or an unreachable wall
  does not swing, wear the tool or cost work.
- Reach and line of reach: the target must be within the tool's reach of Rascal's centre and some
  part of it must be visible in a straight line that crosses no other solid cell. No mining
  through walls or through a diagonal pinch; diagonal faces with an open side are mineable.
- Per-terrain work: damage accumulates in `TerrainMap`, so partly mined tiles keep their progress
  for the whole expedition. Strikes needed = `ceil(hardness / mining_power)`.
- Breaking: the cell becomes its `broken_into` terrain (floor) and is walkable at once; ore is
  awarded only on the breaking strike; rubble and stone award nothing. Mining XP is counted
  (prototype counter shown in the HUD panel).
- Five damage stages: undamaged, lightly cracked, heavily cracked, nearly destroyed (cracks plus
  missing corner chunks and darkening), broken. Reusable placeholder crack overlays are generated
  at startup (two variants); illustrated overlays can be dropped into `MiningConfig.crack_textures`.
- Strike feedback: stone chips thrown off the face toward Rascal in the rock's colour, a white
  hit flash, a small camera nudge, Rascal turns to the target and swings a placeholder pickaxe.
  Breaking adds a debris burst, dust, ore glints and a floating "+1 Copper ore". Sounds are the
  audio thread's: it listens to the Events below.
- Pickaxe: power, swing interval, reach, durability from `data/items/basic_pickaxe.tres`
  (`ToolDef`). Each landed strike costs `durability_per_strike`. At zero the pickaxe stays on the
  belt but refuses to strike, with a HUD hint. F8 repairs all carried tools.
- HUD panel: pickaxe name, durability bar (green, amber at 40%, red at 15%) and hints ("Pickaxe
  worn out", "Too tired to mine", "Inventory full"). Aim outline turns gold on a mineable cell,
  red on an unreachable, unbreakable or refused one.
- Work cost: one hook, `Excavation._try_spend_work()`, calls `try_spend_work(units)` on the
  survival node in group `player_stats` (PR 2), so no wiring is needed when survival merges.
  Without survival, work is always available.
- Events: `tool_swung`, `tile_struck` (stage 1-4, 4 = the breaking strike), `tile_broken`,
  `item_collected`, `tool_exhausted`, new `tool_repaired`.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-10)
`godot --headless --path . res://tests/test_runner.tscn` → **47 passed, 0 failed** (22 new).
- `test_mining_rules.gd` (13): basic pickaxe breaks soft earth / stone / ore rock / hard rock in
  2 / 4 / 6 / 8 strikes with the expected stage sequence; damage persists while mining elsewhere;
  ore only on break, none from rubble or stone; full inventory reports lost ore; floor, bedrock,
  out-of-map, out-of-reach, behind-a-wall and corner-pinch targets refused; diagonal face around
  an open corner allowed; refused strikes cost nothing; durability per strike, exhaustion keeps
  the tool, `tool_exhausted` once, repair; custom tool stats change strike counts without code;
  survival can refuse work and is asked for `work_per_strike`; event order and payloads.
- `test_mining_feature.gd` (9, real World and physics frames): feature loads, skips the hub;
  holding breaks stone after four swings at the 0.35 s cadence; release stops, click spam does
  not speed up; no mining with the prospector selected; crack overlay stages 1, 2, 3 then gone;
  chips, flash and swing animation spawn and the camera nudge returns to zero; ore lands in the
  inventory; worn-out pickaxe stops and is kept, F8 (real input event) repairs it; Rascal digs
  through a wall and walks through the new tunnel.
- Main scene ran 120 frames headless with no errors. Rendered under Xvfb and checked by eye:
  crack stages, hit flash, debris and popup all draw.

**Not yet verified:** real mouse feel on Windows, how strikes feel with sound (audio thread), and
survival refusing work in a real game (only tested with a stand-in stats node).

### Configurable values (prototype, not balance)
| Value | Where | Current |
|---|---|---|
| Mining power / swing interval / reach / durability | `data/items/basic_pickaxe.tres` | 1.0 / 0.35 s / 1.0 tile to the tile's edge / 200 |
| Floor pickup radius | `features/mining/ground_items.gd` `PICKUP_RADIUS` | 14 px |
| Terrain hardness | `data/terrain/*.tres` | soft 2, stone 4, ore 6, hard 8, rubble 2 |
| Durability per strike | `features/mining/mining_config.tres` | 1 |
| Work units per strike | same | 1.0 |
| Crack darkening per stage | same | 7% |
| Chips / debris / dust particles | same | 9 / 26 / 10 |
| Hit flash | same | 0.09 s at 45% |
| Camera nudge strike / break | same | 1.2 px / 3 px over 0.12 s |

### Decisions
- Swings only happen at a valid target, so the swing timer never eats a click aimed at air.
- The line-of-reach check samples the cell's centre, edge midpoints and corners: a wall face
  Rascal can see is mineable even when the line to its centre clips a neighbouring corner.
- ~~Ore that doesn't fit in a full inventory is lost~~ now dropped on the floor (Stalker).

### Open questions for creative direction
1. ~~Is 0.35 s per swing the right rhythm?~~ Answered: yes. Should mining slow Rascal's walking?
2. ~~Full inventory~~ answered: ore drops on the floor.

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
