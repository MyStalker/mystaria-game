class_name CaveGenConfig
extends Resource
## Every tunable of the procedural caves, in one place:
## res://data/config/cave_generation.tres (edit in the inspector or as text).
## docs/CAVE_TUNING.md explains each setting in plain words with examples.
## All values are prototype starting points, not balance.

## One "screen" = this many tiles of walking (the view is 20 tiles wide at default zoom).
const SCREEN_TILES := 20.0
## Measured: one block of main path is about 12 tiles of walking.
const TILES_PER_BLOCK := 11.9
## The map holds this many blocks per block of main path, leaving room for side rooms.
const MAP_BLOCKS_PER_PATH_BLOCK := 1.85

@export_group("Size")
## How long the main path is, from the entrance to the exit door, in screens of walking.
## The map grows or shrinks to fit. Ore and room counts scale with it.
@export var main_path_screens: float = 5.0
@export var floor_terrain: StringName = &"floor"

@export_group("Entrance")
## Open room at the top edge where Rascal arrives. Its walls are ordinary excavatable terrain.
@export var entrance_room_size := Vector2i(7, 5)
## No ore and no hard rock within this many tiles of the spawn cell.
@export var safe_radius: float = 5.0

@export_group("Main path")
## The map is planned in square blocks of this many tiles. The main path visits one block per
## step and never revisits one, so neighbouring stretches stay apart.
@export var block_size: int = 12
## Chance at each block of turning rather than carrying straight on (higher = more winding).
@export_range(0.0, 1.0) var path_turn_preference: float = 0.7
## Width of the main path's tunnels in tiles (picked per stretch). 2+ avoids one-tile crawls.
@export var path_width_min: int = 2
@export var path_width_max: int = 3
## Chance of a room in each block the path passes through.
@export_range(0.0, 1.0) var path_room_chance: float = 0.45
## At least this many rooms on the main path, whatever the dice say.
@export var min_path_rooms: int = 2
## Room half-size in tiles (rooms are irregular ellipses). Keep below block_size / 2.
@export var room_radius_min: int = 3
@export var room_radius_max: int = 5
## 0 = straight tunnels, 1 = fully random walk.
@export_range(0.0, 0.9) var tunnel_wander: float = 0.3

@export_group("Side rooms")
## Rooms beside the main path, joined to it by a short narrow tunnel, per screen of path.
@export var side_rooms_per_screen: float = 0.5
## Sealed pockets with no tunnel (found only by digging), per screen of path.
@export var sealed_rooms_per_screen: float = 0.25
@export var side_room_radius_min: int = 2
@export var side_room_radius_max: int = 4

@export_group("Rock hardness")
## Terrain used for the soft / ordinary / hard bands.
@export var soft_terrain: StringName = &"soft_earth"
@export var medium_terrain: StringName = &"stone"
@export var hard_terrain: StringName = &"hard_rock"
## Rock starts soft at the entrance and along the main path and hardens two ways:
##   score = (how far along the path, 0..1) * along_path_hardness_at_exit
##           + tiles_from_main_path * path_hardness_per_tile + noise * hardness_noise_amount
## Below soft_threshold is soft, above hard_threshold is hard, in between is ordinary stone.
## Slow change along the path (Stalker, 2026-12-10): how much the score has risen by the exit.
@export var along_path_hardness_at_exit: float = 1.2
## Quicker change away from the main path, per tile.
@export var path_hardness_per_tile: float = 0.1
## Irregular blending between bands (0 = clean contour lines).
@export var hardness_noise_amount: float = 0.45
@export var hardness_noise_frequency: float = 0.09
@export var soft_threshold: float = 0.6
@export var hard_threshold: float = 1.8

@export_group("Ore")
## One rule per ore type (how common, where along the path, vein sizes). See OreVeinRule.
## The first rule is also used for the guaranteed nearby veins below, so list the commonest first.
@export var vein_rules: Array[OreVeinRule] = []
## Accessibility guarantee: at least this many veins reachable from the spawn by digging
## through no more than `accessible_dig_tiles` solid tiles (the ore tile included).
@export var min_accessible_veins: int = 2
@export var accessible_dig_tiles: int = 3
## Starter-vein guarantee: a vein within this many tiles (straight line) of the spawn, so the
## first prospector sweep finds something. 0 disables.
@export var starter_vein_radius: float = 10.0


## Blocks the main path passes through.
func path_blocks() -> int:
	return maxi(3, ceili(main_path_screens * SCREEN_TILES / TILES_PER_BLOCK))


## Map size in tiles, square, just big enough for the path plus side rooms.
func map_size() -> Vector2i:
	var side := maxi(3, ceili(sqrt(path_blocks() * MAP_BLOCKS_PER_PATH_BLOCK)))
	return Vector2i(side, side) * block_size
