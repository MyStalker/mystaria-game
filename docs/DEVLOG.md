# Development log: Assignment 001, Playable Mining Prototype

Newest entries first. Each entry records what was implemented, how it was tested, known bugs,
configurable values, architectural decisions, deviations from approved design and open questions.
"Verified" means an automated or manual test actually ran; anything else is marked untested.

---

## 2026-12-10: Wave 2, survival, mana and sprint reserve

Branch `claude/project-thread-dmnswm`. Folder `features/survival/`, config `data/config/survival.tres`.

### Changes after first playtest (Stalker, 2026-12-10)
- **Sprinting always costs the sprint reserve**, with or without enemies nearby. The
  danger-proximity rule (3x enemy view range), the red test enemy, the F6 danger rings and the
  `danger_proximity_changed` signal are removed. This replaces the assignment's danger rule.
- **The reserve refills for free whenever Rascal isn't sprinting**, standing still or moving
  (4 per second; empty to full in 5 s. Doubled from 2 per second at Stalker's request.)
- **The sprint reserve is a thin translucent bar laid over the bottom of the mana bar** instead of
  a bar of its own.
- **At 0 health nothing happens outside battle**; defeat belongs to future combat. Health already
  clamped at 0 with no other effect, so no code change.
- Unchanged: once the reserve is empty, sprinting draws ordinary mana (provisional). Once both are
  empty, sprint is blocked until Shift is released, so a trickle of regeneration can't make Rascal
  flicker between walking and sprinting.

### Implemented
- `PlayerStats` (simulation only): health, mana, food, water and a separate sprint reserve sized at
  20% of maximum mana. No stamina; walking costs nothing.
- **Work costs.** `try_spend_work(units)` charges food and water at 1:2. Whatever food or water is
  missing is paid in mana (reserve energy), including a partial shortfall. If mana can't cover it,
  the work is refused and nothing is spent; `Events.work_energy_exhausted` fires once per episode.
  Walking is never blocked. One work unit = one basic pickaxe strike (the excavation thread decides).
- **Sprint reserve** (as revised above). Sprinting drains the reserve, then ordinary mana
  (provisional, can be turned off in config). With neither left, sprint is blocked and Rascal walks.
- **Home recovery.** A placeholder bedroll near spawn on sandbox and hub maps (or wherever map
  metadata `home_cell` says). Press E beside it to sleep: mana full, health raised to at least 50%
  (never lowered), sprint reserve full, no free food or water.
- **HUD.** Prototype bars for health, mana (with the sprint reserve overlaid), food and water,
  top left, plus status lines (out of food/water so work uses mana, too exhausted to work, sleep
  prompt). The final HUD layout is wave 4.
- **Debug.** F6 shows buttons that refill or empty each stat. F7 refills everything.
- Stats persist between worlds (`SurvivalFeature.persistent_stats`), so leaving an expedition keeps
  Rascal's state. `reset_persistent_stats()` starts fresh.
- New signal on `Events`: `player_rested(location)`.
  Survival emits the existing `player_damaged` and `work_energy_exhausted`.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-10, after the playtest changes)
`godot --headless --path . res://tests/test_runner.tscn` → **43 passed, 0 failed** (18 survival). Covered:
- Stats: start full, reserve is 20% of max mana; work uses food and water at exactly 1:2 and no mana;
  missing food is paid in mana while water is still used; a partial shortfall only charges mana for
  the shortfall; unaffordable work is refused with nothing spent and announced once per episode;
  sprint uses reserve, then mana, then stops; mana fallback can be disabled; regeneration is free
  and caps at max; home sleep follows the baseline rules; damage clamps at 0 and emits
  `player_damaged`; each debug restore works.
- In a real World with physics frames: the feature joins group `player_stats`; the HUD has health,
  mana, food and water bars with the sprint reserve overlaid on mana and no separate sprint bar;
  walking costs no food, water or mana; the reserve refills standing still and walking at no cost;
  sprinting with no enemy around drains reserve, then mana, then drops Rascal to walking speed,
  stays blocked while Shift is held and resumes after it is released; the sandbox gets a bed on open
  floor; E sleeps only when beside the bed; F7 refills everything; stats carry over to a new world.
- The movement test that blocks sprint by hand still passes: survival only changes
  `Rascal.sprint_permitted` when its own verdict changes.
- Rendered the sandbox under Xvfb and checked the mana bar with the reserve overlay by eye.

**Not yet verified:** Windows, real keyboard feel, and the excavation thread actually calling
`try_spend_work` (its branch isn't merged yet).

### Configurable values (prototype, not balance) — `data/config/survival.tres`
| Value | Current |
|---|---|
| Max health / mana / food / water | 100 / 100 / 100 / 100 |
| Sprint reserve | 20% of max mana (20) |
| Food per work unit / water per work unit | 0.25 / 0.5 (about 400 strikes of food, 200 of water) |
| Mana per missing food / per missing water | 2.0 / 2.0 (1.5 mana per strike with both empty) |
| Sprint cost | 0.5 per tile (full reserve ≈ 40 tiles ≈ 5 s at sprint speed) |
| Reserve regen when not sprinting | 4 per second (empty to full in 5 s) |
| Mana sprint fallback | on |
| Home sleep health floor / bed reach | 50% / 1.5 tiles |

### Architectural decisions
- Stats are a plain `RefCounted`; the feature node owns frame logic and is the `player_stats`
  group member other features call. Survival runs its physics step before Rascal's
  (`process_physics_priority = -10`) so the sprint verdict applies the same frame.
- Sprint cost is per tile moved (from `Events.player_moved`), so pushing into a wall costs
  nothing; regeneration is per second.
- Home placement comes from the map kind or `home_cell` metadata, so the wave-4 hub can position it.

### Deviations from approved design
- Sprinting costs the reserve everywhere, not only within 3x an enemy's view range, and the reserve
  refills while standing still. Both per Stalker's playtest direction, replacing the assignment.
- The mana fallback for sprinting is the assignment's provisional choice.

### Open questions for creative direction
1. ~~What happens at 0 health?~~ answered: nothing outside battle; defeat is for future combat.
2. ~~Should sprint danger need line of sight?~~ moot: sprint now always costs the reserve.
3. ~~Should safe sprinting refill the reserve?~~ answered: the reserve refills whenever Rascal isn't
   sprinting, standing or moving.
4. Are the work costs roughly right? From full, Rascal can strike about 200 times before water runs
   out, then about 100 more with mana covering the water (food still lasts). With both provisions
   empty, a full mana bar pays for about 66 strikes.
5. Once the reserve is empty, should sprinting keep drawing ordinary mana (current), or stop?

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
