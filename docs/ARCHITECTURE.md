# Mining prototype architecture

Status: implementation notes for Assignment 001. Not design canon. Engine: **Godot 4.7.2-stable**,
GDScript, GL Compatibility renderer (widest Windows GPU support), 1280×720 base viewport.

## Principles

- **Simulation and presentation are separate.** Gameplay state lives in plain `RefCounted`
  classes (`TerrainMap`, `Inventory`, `ToolInstance`, `ToolBelt`). Nodes render it and react to its
  signals. Rascal is the exception: he is a `CharacterBody2D` because collision is physics.
- **Data-driven definitions.** Terrain, items and tools are `.tres` resources in `res://data/`,
  loaded automatically by the `Defs` autoload. Adding a terrain or tool is a new file, not code.
- **Event bus for feedback.** Systems announce outcomes on `Events` (strikes, breaks, readings,
  collapses...). Audio, particles and HUD listen. Systems should not call each other for feedback.
- **Features plug in, they don't edit shared scenes.** See *Feature folders* below.
- **Lean.** Only what the assignment needs; extension points are hooks, not frameworks.

## Layout

```
project.godot             autoloads, input map, physics layer names (shared: change sparingly)
default_bus_layout.tres   audio buses: Master, SFX, Ambience
autoload/
  defs.gd                 Defs: registry of TerrainDef / ItemDef / ToolDef resources
  events.gd               Events: global signal bus (the cross-feature contract)
  debug_flags.gd          DebugFlags: overlay toggles, all OFF by default (F1–F6)
  audio.gd                Audio: stub, owned by the audio thread
core/
  grid/grid.gd            Grid: TILE_SIZE (32 px), cell<->world conversions, neighbour lists
  grid/terrain_map.gd     TerrainMap: terrain + damage per cell, cell_changed/damage_changed
  data/*.gd               TerrainDef, ItemDef, ToolDef (Resource classes), ToolInstance
  inventory/              Inventory (slots, stacks, capacity), ToolBelt (carried tools, 1–3)
data/
  terrain/*.tres          floor, soft_earth, stone, hard_rock, copper_ore_rock, rubble, bedrock
  items/*.tres            copper_ore, wooden_support, basic_pickaxe, prospector
  config/*.tres           tunables (rascal_movement.tres)
actors/rascal/            Rascal body, placeholder visual, MovementConfig, FollowCamera
world/
  world.tscn / world.gd   World: builds a map, spawns Rascal, loads features, emits world_ready
  world_context.gd        WorldContext: what features receive in setup()
  terrain_view.gd         TileMapLayer mirroring TerrainMap (art + collision)
  hud.gd                  CanvasLayer; features call hud.add_panel(control)
  aim_indicator.gd        hovered-cell outline; features may set .color each frame
  grid_overlay.gd         F2 debug grid
  sandbox_map.gd          hand-made movement test room (milestone 1)
  obstacle.gd             placeholder environmental obstacle (physics layer 2)
features/                 one folder per gameplay feature (see below)
scenes/main.tscn          entry point (currently opens the sandbox; becomes the test hub)
tests/                    headless test runner + unit/test_*.gd
docs/                     this file, DEVLOG.md
```

## Key contracts

### Grid and terrain
- `Grid.TILE_SIZE = 32`. A cell `(x, y)` covers pixels `[x*32, x*32+32)`. `Grid.cell_to_world`
  returns the cell centre.
- `TerrainMap` stores a terrain index + accumulated damage (work units) per cell. Outside the map
  everything is `bedrock` (solid, unbreakable). `set_terrain()` clears damage and emits
  `cell_changed`; `TerrainView` repaints the tile and its collision automatically, so excavation
  only ever touches `TerrainMap`.
- `TerrainDef.hardness` is work to break. Strikes = `ceil(hardness / ToolDef.mining_power)`.
  Basic pickaxe power 1.0 gives soft earth 2, stone 4, ore rock 6, hard rock 8.
- Ore is a terrain type (`copper_ore_rock`) with `drop_item`. `rubble` has no drop, so collapsed
  ground can never yield ore.
- `TerrainMap.metadata`: `spawn_cell` (Vector2i), `seed`, `obstacles` (Array[Vector2i]); generators
  may add more keys. The cave generator adds `entrance_cell`, `exit_cell` (exit door at the end of
  the main path), `natural_open_cells` (open at generation: natural, stable passages),
  `main_path_cells`, `rooms`, `veins` and `vein_terrain`.
- `TerrainDef.mineral` marks prospectable ore terrain. Surface mineral nodes can join group
  `&"mineral_deposit"` (any `Node2D`) to be found by the surface prospector scan.

### Cave generation (`core/generation/`)
`CaveGenerator.generate(seed, config = null) -> TerrainMap`; tunables in
`data/config/cave_generation.tres` (`CaveGenConfig` with `OreVeinRule` entries). `CaveAnalysis`
has dig-cost search, walkable region and ore clusters. `scenes/main.gd` `start_expedition(seed)`
(F9, or `-- --seed=N`) discards the current map and emits `expedition_ended`/`expedition_started`.
`features/expedition/` places the exit door; using it emits `expedition_exit_requested`, and
`scenes/main.gd` returns to the start area.

### Surface mining area (`features/surface/`)
`SurfaceGenerator.generate(seed, config = null) -> TerrainMap` builds an open meadow (`grass`)
with unminable `rock_outcrop` clumps, trees and visible mineral nodes (`coal_node`,
`copper_node`, `ruby_node` terrain). Tunables in `data/config/surface_mining.tres`
(`SurfaceConfig` with `SurfaceNodeRule` entries), explained in `docs/SURFACE_TUNING.md`. Nodes
are ordinary mineral terrain, so mining and the surface prospector work on them unchanged.
`scenes/main.gd` `start_surface(seed)` (F11, the start-area signpost via
`Events.surface_area_requested`, or `-- --surface`) opens it; its signpost home emits
`expedition_exit_requested`. Map kind `&"surface"`: visibility, expedition door and (expected)
structure features stay off there.

### Crafting (`features/crafting/`)
Rules are plain classes in `features/crafting/core/` (`CraftRun` drives a run; `CraftSession`
bundles rules, content, inventory, workshop, progress, mana and the minigame clock). Minigames
plug in through `features/crafting/minigame/` as described in
`features/crafting/MINIGAME_INTERFACE.md`. Grades ride on the ordinary `Inventory` through
`CraftItems`. `CraftingFeature.progress()` and `CraftingFeature.workshop()` are the shared,
world-outliving state. Numbers: `data/config/crafting/` (`docs/CRAFTING_TUNING.md`).

### Physics layers
1 `terrain` (solid tiles) · 2 `obstacles` (props, supports) · 3 `player`. Rascal collides with 1 and 2.

### Rascal (`actors/rascal/rascal.gd`)
- Continuous movement: velocity eases toward `intent * speed`; `intent` is WASD from
  `Input.get_vector` (length ≤ 1, so diagonals are normalized). Circle collider, radius 9 px.
- `move_state` (IDLE/WALK/SPRINT), `facing` (TOWARD_CAMERA / AWAY_FROM_CAMERA), `facing_left`.
- `aim_world_position`, `aim_cell`, `aim_direction` refreshed every physics frame from the mouse.
- Hooks: `sprint_permitted` (survival blocks sprint), `speed_multiplier` (future magic, etc.),
  `move_intent_override` / `sprint_override` (tests, cutscenes, combat alignment),
  `input_enabled`, `face_toward(world_pos)` (e.g. while mining).
- Emits `Events.player_moved(distance, sprinting)` each moving frame and `Events.footstep` per stride.
- `$Visual` is a replaceable placeholder; any replacement just needs `facing`, `facing_left`,
  `moving`, `sprinting` properties. Equipment overlay layers belong inside it.

### Features (`res://features/<name>/feature.tscn`)
`World.start()` instances every `features/*/feature.tscn` (alphabetical) under `$Features` and calls
`setup(context: WorldContext)` if present. A feature:
- checks `context.kind` (`&"sandbox"`, `&"underground"`, `&"surface"`, `&"hub"`) and frees itself
  if it doesn't apply;
- adds world-space visuals under `context.overlay_root` (or its own node with a `z_index`),
  HUD widgets via `context.hud.add_panel()`;
- reads input itself (`primary_action`, `secondary_action`, `interact`, ...) and only acts when its
  tool is selected (`context.tools.selected_of_type(...)`).

### Input map (all defined up front so nobody edits `project.godot` for input)
`move_up/down/left/right` WASD · `sprint` Shift · `primary_action` LMB · `secondary_action` RMB ·
`interact` E · `tool_1..3` 1–3 · `zoom_in/out` wheel, +/- · `debug_info_panel` F1 · `debug_grid` F2 ·
`debug_line_of_sight` F3 · `debug_stability` F4 · `debug_hidden_ore` F5 · `debug_danger_range` F6 ·
`debug_restore_all` F7 · `debug_repair_tool` F8 · `debug_new_expedition` F9 · `debug_panel` F10 ·
`debug_surface_area` F11 (added by the surface thread).

## File ownership for parallel work

Each thread works mostly inside its own folders. Shared files may receive **small additive edits**
only (a new signal, a new field, a new `.tres`); call them out in the PR description.

| Thread | Owns | Expected shared touches |
|---|---|---|
| Visibility | `features/visibility/` | maybe `TerrainView` draw order |
| Survival & sprint | `features/survival/` (stats, sprint reserve, home recovery, F6/F7) | sets `Rascal.sprint_permitted`; new signals in `events.gd` |
| Excavation & tools | `features/mining/` (strikes, crack overlay, particles, durability, repair, F8) | `data/items/*` tool stats, `data/terrain/*` values |
| Caves & prospector | `core/generation/`, `features/prospector/`, F5/F9 | `scenes/main.gd` (to launch an expedition), new terrain `.tres` |
| Audio | `autoload/audio.gd`, `audio/`, `default_bus_layout.tres` | none expected |
| Supports & cave-ins (wave 3) | `features/structure/` | `data/items/wooden_support.tres` |
| Surface mining (wave 3) | `features/surface/`, surface map generator | |
| Crafting core (blacksmithing thread 1) | `features/crafting/` (core, minigame contract, screens, test workshop), `data/config/crafting/`, `data/recipes/`, `data/stations/` | `data/items/*` crafting items; `events.gd` Crafting section |
| Crafting minigames (threads 2 to 5) | `features/crafting/minigames/<name>/`, `data/config/crafting/<name>.tres`, `tests/unit/test_crafting_<name>.gd` | none: see `features/crafting/MINIGAME_INTERFACE.md` |
| Integration (wave 4) | `scenes/` hub, HUD layout, `export_presets.cfg`, docs | everything, carefully |

Work-cost hooks between threads: the excavation thread should ask survival whether work is
possible before each strike. Survival (`features/survival/`) puts its feature node in group
`&"player_stats"`; call `try_spend_work(units) -> bool` before a strike (one unit = one basic
pickaxe strike) and skip the strike on false. Also: `can_work(units)`, `apply_damage(amount,
source)` (cave-ins), and `.stats` (the `PlayerStats`).

Tests: put feature tests in `tests/unit/test_<feature>_*.gd` extending `TestCase`.

### Shop (`features/shop/`)
`Shop` holds the rules (prices, buy, sell) as plain logic; `ShopFeature` places Mel's stall in
the start area (`config.stall_map_kinds`) and opens `ShopScreen` with E. Prices and stock are in
`data/config/crafting/shop.tres` (`ShopConfig` with `ShopEntry` lines), explained in
`docs/SHOP_TUNING.md`. Silver (two decimals) is `CraftProgress.silver`, reached through
`ShopFeature.progress()` (which uses `CraftingFeature.progress()` when present). Stock and the
starting-silver flag live in `ShopFeature.state()`, which survives map changes and restocks after
a productive expedition (`Events.item_collected` between `expedition_started` and
`expedition_ended`). Announces `Events.shop_bought` / `shop_sold`.
