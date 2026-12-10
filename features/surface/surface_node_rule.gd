class_name SurfaceNodeRule
extends Resource
## How one kind of ore appears as visible nodes in the surface mining area. One rule per ore in
## SurfaceConfig (res://data/config/surface_mining.tres); adding an ore is a new rule plus a node
## terrain file, no code changes. docs/SURFACE_TUNING.md explains each value in plain words.

## Terrain placed for each tile of the node (a TerrainDef id with mineral = true, e.g. &"coal_node").
@export var terrain_id: StringName = &"coal_node"
## How many nodes of this ore each visit has (picked between min and max).
@export var nodes_min: int = 4
@export var nodes_max: int = 6
## Size of each node in tiles (picked between min and max). A tile gives one ore when broken.
@export var tiles_min: int = 1
@export var tiles_max: int = 3
## Nodes of this ore are never closer than this to where Rascal arrives (tiles).
@export var min_tiles_from_arrival: float = 6.0
## 0 = scattered anywhere allowed; 1 = pushed as far from the arrival point as the area allows.
## Use it for rare ore that should be a walk away.
@export_range(0.0, 1.0) var prefer_far: float = 0.0
