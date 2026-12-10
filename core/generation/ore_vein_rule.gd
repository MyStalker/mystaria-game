class_name OreVeinRule
extends Resource
## How one kind of ore is scattered through a generated cave. Add a rule per ore type in the
## CaveGenConfig resource; no generator code changes needed.

## Terrain placed for each ore-bearing tile (a TerrainDef id, e.g. &"copper_ore_rock").
@export var terrain_id: StringName = &"copper_ore_rock"
## Veins to place per map. The generator may add extra veins to satisfy the accessibility rule.
@export var count: int = 30
## How many of those veins show on a passage or room wall. The rest are buried: no tile of a
## buried vein touches open ground, so it is only found by prospecting and digging.
@export var exposed: int = 8
## Tiles per vein (inclusive). Every vein is one 4-connected cluster of this size.
@export var min_size: int = 5
@export var max_size: int = 15
## 0 = veins spread evenly. Higher values favour locations farther from the entrance
## (use for rare or valuable ores). Prototype copper uses a small bias.
@export var distance_bias: float = 0.5
## How strongly veins stretch along one random axis (0 = round blobs, 2+ = elongated seams).
@export var elongation: float = 1.5
