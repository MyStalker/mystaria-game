# Development log: Assignment 001, Playable Mining Prototype

Newest entries first. Each entry records what was implemented, how it was tested, known bugs,
configurable values, architectural decisions, deviations from approved design and open questions.
"Verified" means an automated or manual test actually ran; anything else is marked untested.

---

## 2026-12-10: Caves v3, coal / copper / ruby, deeper veins grow, prospector symbols

Stalker approved the long caves and asked for three ores (coal common, copper less common with
smaller veins, ruby rare, 1–3 tiles, only near the end), veins that grow larger deeper in, a
generator that is tuned from one config, a 5-screen cave for this test, and prospector symbols.

### Changes
- **Ores**: new terrain and items `coal_ore_rock` → coal (hardness 5) and `ruby_ore_rock` →
  ruby (hardness 8); copper (6) unchanged. Per 5-screen cave: about 10 coal veins, 5 copper,
  2 ruby. Ruby only in the last quarter of the path and within 10 tiles of it.
- **Veins grow with depth**: each rule sets a size range at the entrance and at the exit door,
  and a vein's size comes from how far along the path it is. Coal 5–8 → 10–16, copper 3–5 → 6–10,
  ruby 1–2 → 2–3.
- **One config, plain settings**: `data/config/cave_generation.tres` now sizes everything from
  `main_path_screens` (map size, room counts and ore counts scale with it). Ore rules use
  `veins_per_screen`, `min_veins`, `appears_from`/`appears_until` (share of the path),
  `max_tiles_from_path`, `size_at_entrance`/`size_at_exit` and `exposed_share`. Hardness along
  the path is now `along_path_hardness_at_exit` (relative to the path, so it works at any
  length). New `min_path_rooms` (2). New guide `docs/CAVE_TUNING.md` lists every setting.
- **Prospector symbols**: each scan shows one symbol over Rascal's head per ore type it picked
  up (underground: every type in the cone; surface: the nearest deposit's type), up to 9 in
  rows of 5. They hold 2.5 s and fade over 1 s. Symbols use the ore item's `icon` if set,
  otherwise a badge in the item's colour with its initial. The HUD line also names the types.
  Readings never carry positions or counts.

### Test results (Linux, Godot 4.7.2 headless)
`godot --headless --path . res://tests/test_runner.tscn` → **48 passed, 0 failed**. Over 200 seeds
of the 5-screen cave: entrance to exit door 84–120 tiles (median 102, 5.1 screens); path 2+ wide
on 97–100% of its tiles; 2+ rooms on every path; every vein within its rule's size range for its
depth and inside its window, none touching; exposure and accessibility guarantees hold.
Over 60 seeds: coal 10.4 veins per cave (mean 9.9 tiles; 7.2 near the entrance, 12.4 near the
exit), copper 5.0 (mean 6.0; 4.4 → 7.6), ruby 2.0 (mean 2.5, largest 3, earliest at 0.76 of the
path). Asking for 3 and 10 screens gave 3.4 and 9.8. Prospector: types reported per cone, 9-symbol
layout, symbols fade on time, surface scan shows the deposit's symbol. Screenshot of three
symbols over Rascal checked by eye under Xvfb.

---

## 2026-12-10: Caves v2, long winding main path, rooms and an exit door

Stalker asked for long caves (about 20 screens of main path) that wind and change direction
often, a path that is usually wider than one tile with frequent rooms, extra rooms off the main
path, ore both buried and exposed, and an exit door at the end. Entering stays on F9.

### Changes
- **Layout rewritten** (`CaveGenerator`, generator id `caves_v2`). Map is 96×96 tiles, planned in
  12-tile blocks. The main path is a self-avoiding random walk through 34 blocks that prefers to
  turn (70%) and drifts downward, so it snakes back and forth and ends near the bottom. Each step
  is a 2–3 tile wide tunnel; 45% of the blocks it visits hold an irregular room. Stretches are
  confined to their own blocks so neighbouring legs never merge into shortcuts.
- **Side rooms**: 10 rooms in empty blocks beside the path, each joined by a 1–2 tile tunnel,
  plus 5 sealed pockets with no tunnel (found by digging).
- **Exit door** at the end of the main path (`features/expedition/`): a placeholder doorway;
  stand at it and press E to leave. The cave is discarded and you return to the start area
  (`Events.expedition_exit_requested`, handled in `scenes/main.gd`). F9 still starts a new cave.
- **Ore**: 30 copper veins per cave; 8 start on a passage or room wall (exposed), the rest are
  fully buried (no tile touches open ground). `OreVeinRule.exposed` sets the split.
- **Hardness** keeps the approved gradient, now measured along the path: rock is soft at the
  entrance and along the main path and hardens slowly with distance walked along the path
  (0.003 per tile) and quickly with distance from it (0.1 per tile).
- Metadata adds `exit_cell`, `main_path_cells` and `rooms`.

### Test results (Linux, Godot 4.7.2 headless)
`godot --headless --path . res://tests/test_runner.tscn` → **45 passed, 0 failed**. Over 150 seeds:
- Shortest walk from entrance to exit door: 358–437 tiles, median 404 (17.9–21.9 screens,
  median 20.2, counting a screen as 20 tiles wide at default zoom). Exit always reachable on foot.
- 99–100% of main-path tiles sit in a fully open 2×2 square (path at least 2 wide).
- 6–14+ rooms on every main path (median 14); every side room is joined to the path on foot and
  every sealed room is not.
- Every vein one cluster of 5–15 tiles, none touching; at least 8 exposed and 22 buried in every
  cave; all earlier guarantees still hold (safe entrance, starter vein, accessibility).
- Solid rock 15% soft, 57% stone, 28% hard. Path walls near the entrance are all soft; walls turn
  to stone about 5–7 tiles off the path; rock 20+ tiles off the path is all hard; along the path
  the walls go from soft to stone over roughly the first 250 tiles walked.
- About 270 ms per map including the analysis.
- Exit door: placed at the exit cell, prompt shows beside it, using it discards the cave, returns
  to the start area and fires `expedition_ended` once; no door in the start area.
- Main scene with `-- --seed=17` ran 120 frames headless with no errors; screenshots of the
  entrance and the exit door checked by eye under Xvfb.

**Not yet verified:** how the length and winding feel in real play, and performance of the
combined build (visibility, mining) on the larger 96×96 map.

---

## 2026-12-10: Caves, revision after Stalker's first play

### Changes
- **Rock mix** (Stalker): rock starts soft and is gradually replaced by harder rock, slowly with
  distance from the exit and quickly with distance from the main path.
  - New **main path**: a winding trunk tunnel from the entrance to a cavern about 80% of the way
    across the map, joining the caverns it passes, plus 2 side branches (was: links to the 3
    nearest caverns). Over 200 seeds the main path reaches 43–55+ tiles from the spawn.
  - Hardness score = 0.008 per tile from the exit + 0.1 per tile from the main path + noise
    (±0.45). Soft below 0.6, hard above 1.8, stone between. Measured over 40 seeds: rock beside
    the main path near the exit is all soft, turning to stone about 5–7 tiles off the path, and
    rock 20+ tiles off the path is all hard. Beside the path, rock stays soft for about 30 tiles
    from the exit, then stone creeps in (mean rank 0.6 of 2 at 60+ tiles). The rise is about
    8 times faster per tile away from the path than away from the exit.
  - Overall share of solid rock over 200 seeds: 18% soft, 43% stone, 39% hard (was 25/46/29).
  - `CaveGenConfig`: `exit_hardness_per_tile`, `path_hardness_per_tile`, `hardness_noise_amount`,
    `main_path_depth` replace `depth_hardness_weight`; `connected_caverns` now counts side branches.
  - `CaveAnalysis.distance_field()` added (chamfer distance), used for the path distance.
- **Prospector sound payload** (agreed with the audio thread): `Events.prospect_reading` now carries
  `strength: int` (0 none, 1 faint, 2 moderate, 3 strong) so audio can raise volume and tone with
  ore found. Surface readings send 2 when a deposit is found.

### Test results
`godot --headless --path . res://tests/test_runner.tscn` → **44 passed, 0 failed**. New test
measures the hardness gradients above; the 200-seed guarantee test still passes and now also
checks that the main path always leads at least 25 tiles deep.

---

## 2026-12-10: Milestone 5 (part), procedural caves and the prospector

Branch `claude/project-thread-3ebhfw`. Covers assignment sections 7 and 10.

### Implemented
- **Seeded cave generator** (`core/generation/`). `CaveGenerator.generate(seed)` returns a
  `TerrainMap`. Same seed and config always give the same map. Steps:
  1. A safe entrance room (7×5) at a random spot on the top edge, with an opening in the top row
     (`entrance_cell`, the way out). Rascal spawns in the room.
  2. Natural caverns from a cellular automaton; specks are filled in and oversized halls trimmed.
  3. Winding 1–2 tile natural tunnels link the entrance to the nearest 3 caverns, branching from
     whichever part of the network is closest. Other caverns are sealed pockets found by digging.
  4. Three hardness bands (soft earth, stone, hard rock) from noise plus a depth term, so rock gets
     harder farther from the entrance. No hard rock near the entrance.
  5. Copper veins grown as single connected clusters of 5–15 tiles, stretched along a random axis
     so they read as seams. Veins never touch each other, even diagonally, so every vein the
     player uncovers is one vein of the intended size. A distance bias favours deeper spots.
  6. Guarantees: at least 2 veins reachable by breaking 3 tiles or fewer from the spawn, and at
     least one vein within 10 tiles of the spawn (so the first prospector sweep finds something).
     Extra veins are added beside the passages when a seed falls short.
- Map metadata: `seed`, `spawn_cell`, `entrance_cell`, `natural_open_cells` (open at generation,
  for the stability thread's "natural passages are stable" rule), `veins`, `vein_terrain`.
- `CaveAnalysis`: dig-cost search (fewest tiles to break to reach a cell), walkable region and
  ore clusters. Used by the generator's guarantees, the tests and debug.
- **Fresh expedition each entry**: F9 discards the current map and generates a new underground
  expedition with a random seed (inventory and tools carry over). The seed is printed and shown
  in the F1 panel; launch with `-- --seed=N` to reopen that exact cave. `expedition_ended` and
  `expedition_started` fire on `Events`. The integration pass will move this into the test hub.
- **Prospector** (`features/prospector/`, tool slot 2, click to scan, 0.8 s between scans).
  - Underground: a mouse-aimed cone (12 tiles, 30°) that sees through walls and reports a rough
    signal, "faint", "moderate" or "strong ore signal in that direction", or "nothing in that
    direction". More ore, or nearer ore, reads stronger. The reading carries the aim axis and the
    strength word only, not the bearing, distance or count, so it never reveals a tile. A faint
    cone outline shows the aim while the prospector is selected; a scan pulses the whole cone green
    (brighter for stronger signals) or red (nothing).
  - Surface maps (`kind == &"surface"`): a 40-tile radius scan. A ring sweeps out, then an arrow
    beside Rascal points to the nearest remaining deposit (the HUD says "deposit found, follow the
    arrow"; no distance, per Stalker), or the HUD says no deposits are in range.
    Deposits are terrain marked `mineral`, plus any node in group `&"mineral_deposit"` (hook for
    the surface thread's mineral nodes).
  - Every reading is announced on `Events.prospect_reading(positive, direction)` for audio.
- **F5 hidden-ore overlay**: outlines every ore tile, drawn above everything. Off by default.

### Test results (Linux, Godot 4.7.2 headless, 2026-12-10)
`godot --headless --path . res://tests/test_runner.tscn` → **43 passed, 0 failed** (25 existing + 18
new). New coverage:
- 200 seeds (1–200), every guarantee checked on each: spawn and entrance open and connected; no
  ore within 5 tiles and no hard rock within 7 tiles of the spawn; all three hardness types present;
  no bedrock inside the map; natural passages lead out of the room; every vein is one 4-connected
  cluster of 5–15 tiles and no two veins touch even diagonally; every vein reachable by digging;
  ≥2 veins within 3 dug tiles; a vein within 10 tiles of the spawn.
  Measured over those 200 seeds: vein sizes 5–15 (median 10, 2,593 veins); solid rock is 25% soft
  earth, 46% stone, 29% hard rock; natural open area 8–21% (median 14%); nearest vein needs a
  median of 1 dug tile (worst 3); walkable area from the spawn at least 111 tiles (median 174);
  about 100 ms per map including the analysis.
- Same seed gives an identical map; a different seed gives a different one.
- Distance bias: mean vein distance from the spawn rises from 33 to 42 tiles when the bias goes
  from 0 to 4 (40 seeds each).
- Vein count and size follow the config resource.
- F9 flow in the real main scene: new expedition replaces the old world (freed, only one world),
  inventory carried over, new map differs, `expedition_started`/`expedition_ended` fire correctly,
  Rascal arrives at the spawn cell.
- Rascal walks out of the entrance room along a generated passage with real physics.
- Prospector: cone finds ore through solid stone; misses it behind, to the side, out of range;
  cone width respected (10° off: found with 30°, missed with 16°); reading returns the aim, not the
  ore bearing, and the HUD text has no distances or coordinates; hard rock and rubble never read
  as ore. Strength: one distant tile reads faint, a few tiles at mid range moderate, a big nearby
  vein strong; a 12-direction sweep from the entrance over 30 caves gave 301 nothing, 30 faint,
  25 moderate, 4 strong. Surface scan picks the nearest deposit, re-targets after it is mined out, reports "none"
  out of range, and counts `mineral_deposit` nodes. In a real World: no scan with the pickaxe
  selected, cooldown blocks a double scan, readings reach `Events`, HUD updates, surface maps use
  surface mode. F5 overlay is off by default and updates when ore is mined.
- A full 12-direction sweep from the entrance finds ore in 30 of 30 generated caves.
- Main scene launched headless with `-- --seed=5` for 120 frames: no errors. Screenshots of an
  underground scan, the F5 overlay and a surface scan rendered under Xvfb and checked by eye.

**Not yet verified:** real mouse and keyboard play on Windows, how the cone feels in play, and
audio (nothing plays until the audio thread listens to `prospect_reading`).

### Known issues
- Ore tiles currently look different from plain rock everywhere on the map. Hiding them until
  seen is the visibility thread's job.
- The prospector pulse and F5 overlay draw above everything; once fog exists the pulse should
  stay uniform (it is) so it reveals nothing.
- No obstacles or props are placed in caves yet.

### Configurable values (prototype, not balance)
| Value | Where | Current |
|---|---|---|
| Map size | `data/config/cave_generation.tres` | 72×56 tiles |
| Entrance room, safe radius | same | 7×5, 5 tiles (no ore), +2 (no hard rock) |
| Cavern open chance, smoothing, min/max size | same | 0.42, 5 passes, 12–160 tiles |
| Tunnel wander, wide-tunnel chance | same | 0.4, 0.35 |
| Hardness per tile from exit / from main path, noise amount, frequency | same | 0.008 / 0.1, 0.45, 0.09 |
| Soft / hard thresholds | same | 0.6 / 1.8 |
| Main path depth, side branches | same | 0.8 of the map, 2 |
| Copper veins per map, size, distance bias, elongation | same (`vein_rules`) | 12, 5–15, 0.5, 1.5 |
| Accessibility guarantee | same | ≥2 veins within 3 dug tiles; 1 vein within 10 tiles |
| Prospector cone range / width | `data/items/prospector.tres` | 12 tiles / 30° |
| Prospector surface radius | same | 40 tiles |
| Time between scans | same (`swing_interval`) | 0.8 s |
| Signal strength weights / thresholds | `features/prospector/prospector_scan.gd` | 1.0 near → 0.25 at range per ore tile; moderate ≥ 2, strong ≥ 5 |

### Architectural decisions
- Generation is pure simulation (no nodes) and writes only a `TerrainMap` plus metadata, so the
  surface thread can write its own generator the same way.
- Ore types are `OreVeinRule` sub-resources in the config: a rare ore later is a new rule with a
  higher `distance_bias`, no code change.
- New `TerrainDef.mineral` flag marks prospectable terrain, instead of guessing from drop items.
- "Distance from the entrance" is straight-line tile distance from the spawn for now (the design
  leaves the metric open).

### Deviations from approved design
- None known.

### Open questions for creative direction
1. ~~Underground yes/no or rough strength?~~ answered: rough strength, implemented.
2. ~~Surface distance or arrow only?~~ answered: arrow only, implemented.
3. ~~Cave sizes and rock mix?~~ answered: rock softest near the exit and main path; revised.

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
