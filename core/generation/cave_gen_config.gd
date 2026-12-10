class_name CaveGenConfig
extends Resource
## Tunable settings for procedural underground expeditions. Edit
## res://data/config/cave_generation.tres in the inspector. All values are prototype starting
## points, not balance.

@export_group("Map")
## Map size in tiles. Everything outside is unbreakable bedrock.
@export var map_size := Vector2i(96, 96)
@export var floor_terrain: StringName = &"floor"

@export_group("Entrance and exit")
## Open room at the top edge where Rascal arrives. Its walls are ordinary excavatable terrain.
@export var entrance_room_size := Vector2i(7, 5)
## No ore and no hard rock within this many tiles of the spawn cell.
@export var safe_radius: float = 5.0

@export_group("Main path")
## The map is planned in square blocks of this many tiles. The main path visits one block per
## step and never revisits a block, so neighbouring stretches stay apart.
@export var block_size: int = 12
## How many blocks the main path passes through, entrance to exit door. Each block is roughly
## 12–16 tiles of walking. 34 blocks ≈ 400 tiles of walking ≈ 20 screen-widths at default zoom.
@export var main_path_blocks: int = 34
## Chance at each block of turning rather than carrying straight on (higher = more winding).
@export_range(0.0, 1.0) var path_turn_preference: float = 0.7
## Width of the main path's tunnels in tiles (picked per stretch). 2+ keeps it from being a
## one-tile crawl.
@export var path_width_min: int = 2
@export var path_width_max: int = 3
## Chance of a room in each block the path passes through.
@export_range(0.0, 1.0) var path_room_chance: float = 0.45
## Room half-size in tiles (rooms are irregular ellipses). Keep below block_size / 2.
@export var room_radius_min: int = 3
@export var room_radius_max: int = 5
## 0 = straight tunnels, 1 = fully random walk.
@export_range(0.0, 0.9) var tunnel_wander: float = 0.3

@export_group("Side rooms")
## Rooms in blocks beside the main path, each joined to it by a short narrow tunnel.
@export var side_rooms: int = 10
## Sealed pockets in free blocks, with no tunnel: found only by digging.
@export var sealed_rooms: int = 5
@export var side_room_radius_min: int = 2
@export var side_room_radius_max: int = 4

@export_group("Hardness")
## Terrain used for the soft / ordinary / hard bands. At least three hardness categories.
@export var soft_terrain: StringName = &"soft_earth"
@export var medium_terrain: StringName = &"stone"
@export var hard_terrain: StringName = &"hard_rock"
## Rock starts soft at the entrance (the way home) and along the main path, and gets harder
## the farther along the main path you are and the farther you are from it:
##   score = tiles_along_main_path * exit_hardness_per_tile
##           + tiles_from_main_path * path_hardness_per_tile + noise * hardness_noise_amount
## Below soft_threshold is soft, above hard_threshold is hard, in between is ordinary stone.
## Slow increase with distance travelled from the entrance (Stalker, 2026-12-10).
@export var exit_hardness_per_tile: float = 0.003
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
