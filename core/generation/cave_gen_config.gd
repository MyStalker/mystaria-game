class_name CaveGenConfig
extends Resource
## Tunable settings for procedural underground expeditions. Edit
## res://data/config/cave_generation.tres in the inspector. All values are prototype starting
## points, not balance.

@export_group("Map")
## Map size in tiles. Everything outside is unbreakable bedrock.
@export var map_size := Vector2i(72, 56)
@export var floor_terrain: StringName = &"floor"

@export_group("Entrance")
## Open room at the top edge where Rascal arrives. Its walls are ordinary excavatable terrain.
@export var entrance_room_size := Vector2i(7, 5)
## No ore and no hard rock within this many tiles of the spawn cell.
@export var safe_radius: float = 5.0

@export_group("Natural passages")
## Chance a tile starts open before smoothing. Higher = more and larger caverns.
@export_range(0.0, 1.0) var cavern_open_chance: float = 0.42
## Cellular-automaton smoothing passes (more = rounder caverns).
@export var cavern_smoothing_steps: int = 5
## Caverns smaller than this are filled back in.
@export var min_cavern_cells: int = 12
## Caverns larger than this are trimmed by refilling the cells farthest from their centre,
## so one open hall can't swallow the map.
@export var max_cavern_cells: int = 160
## The main path: a winding trunk tunnel from the entrance to a cavern about this far across the
## map (0 = at the entrance, 1 = the farthest corner), joining caverns it passes on the way.
## Rock is softest along the main path (see Hardness).
@export_range(0.0, 1.0) var main_path_depth: float = 0.8
## Side branches: how many more caverns are linked to the main path by natural tunnels. The rest
## are sealed pockets the player finds by digging.
@export var connected_caverns: int = 2
## 0 = straight tunnels, 1 = fully random walk.
@export_range(0.0, 0.9) var tunnel_wander: float = 0.4
## Chance each tunnel step is carved two tiles wide (room to place supports).
@export_range(0.0, 1.0) var tunnel_wide_chance: float = 0.35

@export_group("Hardness")
## Terrain used for the soft / ordinary / hard bands. At least three hardness categories.
@export var soft_terrain: StringName = &"soft_earth"
@export var medium_terrain: StringName = &"stone"
@export var hard_terrain: StringName = &"hard_rock"
## Rock starts soft at the exit and along the main path (the passages you can walk from the
## entrance), and gets harder with distance from both:
##   score = tiles_from_exit * exit_hardness_per_tile + tiles_from_main_path * path_hardness_per_tile
##           + noise * hardness_noise_amount
## Below soft_threshold is soft, above hard_threshold is hard, in between is ordinary stone.
## Slow increase away from the exit (Stalker, 2026-12-10).
@export var exit_hardness_per_tile: float = 0.008
## Quicker increase away from the main path.
@export var path_hardness_per_tile: float = 0.1
## Irregular blending between bands (0 = clean contour lines).
@export var hardness_noise_amount: float = 0.45
@export var hardness_noise_frequency: float = 0.09
@export var soft_threshold: float = 0.6
@export var hard_threshold: float = 1.8

@export_group("Ore")
@export var vein_rules: Array[OreVeinRule] = []
## Accessibility guarantee: at least this many veins must be reachable from the spawn by
## digging through no more than `accessible_dig_tiles` solid tiles (the ore tile included).
@export var min_accessible_veins: int = 2
@export var accessible_dig_tiles: int = 3
## Starter-vein guarantee: at least one vein has a tile within this many tiles (straight line)
## of the spawn, so the first prospector sweep from the entrance finds something. 0 disables.
@export var starter_vein_radius: float = 10.0
