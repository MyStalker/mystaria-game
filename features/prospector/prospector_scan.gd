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
enum Strength { NONE, FAINT, MODERATE, STRONG }

## Underground signal strength: each ore tile in the cone adds 1.0 when right beside Rascal,
## falling to 0.25 at the edge of the range. The total is bucketed into faint / moderate / strong
## at these thresholds, so more ore, or nearer ore, reads stronger. Prototype values.
const NEAR_WEIGHT := 1.0
const FAR_WEIGHT := 0.25
const MODERATE_SIGNAL := 2.0
const STRONG_SIGNAL := 5.0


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
	## Underground only: rough signal strength (NONE when negative). Never a count or position.
	var strength: Strength = Strength.NONE
	## Which ores were picked up (TerrainDef ids), softest first. Underground: every ore type in
	## the cone. Surface: the nearest deposit's type. Types only, never positions or counts.
	var found: Array[StringName] = []
	## The scan's reach in tiles (cone length or surface radius), for presentation.
	var range_tiles := 0.0
	## Underground only: the cone's full angle in degrees.
	var cone_degrees := 0.0


## Is any mineral cell centre within `range_tiles` of `origin` (world px) and inside the cone of
## `cone_degrees` around `direction`? If so, how strong is the signal (see NEAR_WEIGHT)?
## Walls do not block the scan.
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
	var signal_total := 0.0
	var types := {}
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
				signal_total += lerpf(NEAR_WEIGHT, FAR_WEIGHT, dist / reach)
				types[map.get_terrain(cell).id] = true
	if signal_total > 0.0:
		reading.positive = true
		reading.found = sort_types(types.keys())
		reading.direction = axis
		if signal_total >= STRONG_SIGNAL:
			reading.strength = Strength.STRONG
		elif signal_total >= MODERATE_SIGNAL:
			reading.strength = Strength.MODERATE
		else:
			reading.strength = Strength.FAINT
	return reading


## Nearest mineral cell (or extra deposit) within `radius_tiles` of `origin`. `extra_deposits`
## are positions; `extra_ids` (optional, parallel) name each one's terrain type for the symbol.
static func scan_surface(map: TerrainMap, origin: Vector2, radius_tiles: float,
		extra_deposits: Array = [], extra_ids: Array = []) -> Reading:
	var reading := Reading.new()
	reading.mode = Mode.SURFACE
	reading.range_tiles = radius_tiles
	var reach := radius_tiles * Grid.TILE_SIZE
	var best := INF
	var best_pos := Vector2.ZERO
	var best_id := &""
	var centre := Grid.world_to_cell(origin)
	var r := ceili(radius_tiles) + 1
	for y in range(maxi(0, centre.y - r), mini(map.size.y, centre.y + r + 1)):
		for x in range(maxi(0, centre.x - r), mini(map.size.x, centre.x + r + 1)):
			var cell := Vector2i(x, y)
			var terrain := map.get_terrain(cell)
			if not terrain.mineral:
				continue
			var d := origin.distance_to(Grid.cell_to_world(cell))
			if d < best:
				best = d
				best_pos = Grid.cell_to_world(cell)
				best_id = terrain.id
	for i in extra_deposits.size():
		var p: Vector2 = extra_deposits[i]
		var d := origin.distance_to(p)
		if d < best:
			best = d
			best_pos = p
			best_id = extra_ids[i] if i < extra_ids.size() else &""
	if best <= reach:
		reading.positive = true
		reading.distance_tiles = best / Grid.TILE_SIZE
		var to := best_pos - origin
		reading.direction = to.normalized() if to != Vector2.ZERO else Vector2.DOWN
		if best_id != &"":
			reading.found = [best_id] as Array[StringName]
	return reading


## Orders ore types for display: softest (commonest) first, then by id.
static func sort_types(ids: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in ids:
		out.append(id)
	out.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ha := Defs.terrain(a).hardness
		var hb := Defs.terrain(b).hardness
		return ha < hb if ha != hb else String(a) < String(b))
	return out


## Eight-way compass word for a direction (screen up = north).
static func compass(direction: Vector2) -> String:
	if direction == Vector2.ZERO:
		return "-"
	const NAMES := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	var a := fposmod(direction.angle(), TAU)
	return NAMES[int(round(a / (TAU / 8.0))) % 8]
