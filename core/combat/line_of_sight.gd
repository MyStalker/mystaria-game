class_name LineOfSight
extends RefCounted
## Cell-to-cell sight over a TerrainMap (cells that block vision stop it). Used for perception,
## joins, hostile vision for End Combat and attack lines. Pure and cheap: samples the segment
## between cell centres every quarter tile.

static func clear(map: TerrainMap, from: Vector2i, to: Vector2i) -> bool:
	if from == to:
		return true
	var a := Vector2(from) + Vector2(0.5, 0.5)
	var b := Vector2(to) + Vector2(0.5, 0.5)
	var steps := ceili(a.distance_to(b) * 4.0)
	for i in range(1, steps):
		var p := a.lerp(b, float(i) / steps)
		var c := Vector2i(floori(p.x), floori(p.y))
		if c != from and c != to and map.blocks_vision(c):
			return false
	# A diagonal squeeze between two vision-blocking corners is closed.
	var d := to - from
	if absi(d.x) == 1 and absi(d.y) == 1:
		if map.blocks_vision(from + Vector2i(d.x, 0)) and map.blocks_vision(from + Vector2i(0, d.y)):
			return false
	return true


## True if `to` is within `range_tiles` (centre to centre) and in clear sight from `from`.
static func sees(map: TerrainMap, from: Vector2i, to: Vector2i, range_tiles: float) -> bool:
	if Vector2(from).distance_to(Vector2(to)) > range_tiles + 0.001:
		return false
	return clear(map, from, to)
