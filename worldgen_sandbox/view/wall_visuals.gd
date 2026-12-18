extends RefCounted
## How tall walls are DRAWN. Purely cosmetic: nothing in sim/, gen/ or check/ may load this.
## Terrain height is the level in sim/voxel_world.gd, and the two can be tuned independently.

const W := preload("res://sim/voxel_world.gd")
## Drawn face height in tiles at scale 1.
const TILES := {W.BRICK: 0.95, W.BEDROCK: 0.6, W.HARD: 0.6, W.STONE: 0.55, W.ORE: 0.55, W.SOFT: 0.45, W.RUBBLE: 0.25}

## The sandbox's "Wall draw height" slider.
var scale := 1.0


func pixels(material: int, tile: float) -> float:
	return float(TILES.get(material, 0.0)) * tile * scale
