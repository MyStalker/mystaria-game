class_name ProspectorScan
## Prospector simulation: pure functions over a TerrainMap, no nodes or rendering.
##
## Underground: a mouse-aimed cone scan through terrain. It only answers "is there ore in this
## direction?". The reading carries the cone's own axis, never the position or bearing of the
## ore it found, so it cannot reveal concealed tiles.
## Surface: a radius scan that points toward the nearest remaining deposit.
##
## What counts as a deposit: any TerrainDef with `mineral = true`, plus any extra positions the
## caller passes in (e.g. surface mineral nodes in group &"mineral_deposit").

enum Mode { UNDERGROUND, SURFACE }


class Reading:
	extends RefCounted
	var mode: Mode
	## True when ore was found.
	var positive := false
	## Underground: the scanned cone's axis when positive. Surface: unit vector toward the
	## nearest deposit when positive. Vector2.ZERO when negative.
	var direction := Vector2.ZERO
	## Surface only: distance to the nearest deposit in tiles (-1 underground or when negative).
	var distance_tiles := -1.0
	## The scan's reach in tiles (cone length or surface radius), for presentation.
	var range_tiles := 0.0
	## Underground only: the cone's full angle in degrees.
	var cone_degrees := 0.0


## Is any mineral cell centre within `range_tiles` of `origin` (world px) and inside the cone of
## `cone_degrees` around `direction`? Walls do not block the scan.
static func scan_cone(map: TerrainMap, origin: Vector2, direction: Vector2, range_tiles: float,
		cone_degrees: float) -> Reading:
	var reading := Reading.new()
	reading.mode = Mode.UNDERGROUND
	reading.range_tiles = range_tiles
	reading.cone_degrees = cone_degrees
	if direction == Vector2.ZERO:
		return reading
	var axis := direction.normalized()
	var reach := range_tiles * Grid.TILE_SIZE
	var min_cos := cos(deg_to_rad(cone_degrees * 0.5))
	var centre := Grid.world_to_cell(origin)
	var r := ceili(range_tiles) + 1
	for y in range(centre.y - r, centre.y + r + 1):
		for x in range(centre.x - r, centre.x + r + 1):
			var cell := Vector2i(x, y)
			if not map.in_bounds(cell) or not map.get_terrain(cell).mineral:
				continue
			var to := Grid.cell_to_world(cell) - origin
			var dist := to.length()
			if dist > reach:
				continue
			# Ore under or touching Rascal counts whichever way he aims.
			if dist < Grid.TILE_SIZE * 0.5 or to.normalized().dot(axis) >= min_cos:
				reading.positive = true
				reading.direction = axis
				return reading
	return reading


## Nearest mineral cell (or extra deposit position) within `radius_tiles` of `origin`.
static func scan_surface(map: TerrainMap, origin: Vector2, radius_tiles: float,
		extra_deposits: Array = []) -> Reading:
	var reading := Reading.new()
	reading.mode = Mode.SURFACE
	reading.range_tiles = radius_tiles
	var reach := radius_tiles * Grid.TILE_SIZE
	var best := INF
	var best_pos := Vector2.ZERO
	var centre := Grid.world_to_cell(origin)
	var r := ceili(radius_tiles) + 1
	for y in range(maxi(0, centre.y - r), mini(map.size.y, centre.y + r + 1)):
		for x in range(maxi(0, centre.x - r), mini(map.size.x, centre.x + r + 1)):
			var cell := Vector2i(x, y)
			if not map.get_terrain(cell).mineral:
				continue
			var d := origin.distance_to(Grid.cell_to_world(cell))
			if d < best:
				best = d
				best_pos = Grid.cell_to_world(cell)
	for p: Vector2 in extra_deposits:
		var d := origin.distance_to(p)
		if d < best:
			best = d
			best_pos = p
	if best <= reach:
		reading.positive = true
		reading.distance_tiles = best / Grid.TILE_SIZE
		var to := best_pos - origin
		reading.direction = to.normalized() if to != Vector2.ZERO else Vector2.DOWN
	return reading


## Eight-way compass word for a direction (screen up = north).
static func compass(direction: Vector2) -> String:
	if direction == Vector2.ZERO:
		return "-"
	const NAMES := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	var a := fposmod(direction.angle(), TAU)
	return NAMES[int(round(a / (TAU / 8.0))) % 8]
