class_name SurfaceConfig
extends Resource
## Every tunable of the surface mining area, in one place:
## res://data/config/surface_mining.tres (edit in the Inspector or as text).
## docs/SURFACE_TUNING.md explains each setting in plain words. Prototype values, not balance.
##
## Pickaxe power, swing speed, durability, work costs and the inventory are shared with
## underground mining and are NOT set here (see data/items/ and features/mining/).

@export_group("Getting there")
## Map kinds that get a signpost to the surface area beside Rascal's start (E to go).
## F11 also opens it from anywhere, and `-- --surface` launches straight into it.
@export var trail_from_kinds: Array[StringName] = [&"sandbox", &"hub"]
## How close Rascal must be to a signpost to use it, in tiles.
@export var sign_use_range_tiles: float = 1.3
## Seconds the "welcome" hint stays up on arriving at the surface (0 = never shown).
@export var arrival_hint_seconds: float = 8.0

@export_group("Area")
## Size of the meadow in tiles (width, height). The view is about 20 x 11 tiles at default zoom.
@export var area_size := Vector2i(56, 36)
@export var ground_terrain: StringName = &"grass"
## Unminable rock used for outcrops and for the area's edge.
@export var outcrop_terrain: StringName = &"rock_outcrop"
## Open ground around the arrival point: no nodes, trees or outcrops within this many tiles.
@export var arrival_clearing_tiles: float = 4.0

@export_group("Scenery")
## Trees: round obstacles that block walking (not mining or sight).
@export var trees: int = 45
## Rock outcrops: clumps of unminable rock. Count, and size of each clump in tiles (min, max).
@export var outcrops: int = 7
@export var outcrop_size := Vector2i(3, 8)

@export_group("Mineral nodes")
## One rule per ore. The ores here are the only ones found on the surface.
@export var node_rules: Array[SurfaceNodeRule] = []
## Minimum clear ground between two nodes, in tiles. Keeps nodes visibly separate.
@export var node_gap_tiles: int = 2
## Trees and outcrops keep this many tiles away from nodes so every side can be mined.
@export var node_clearance_tiles: int = 1
