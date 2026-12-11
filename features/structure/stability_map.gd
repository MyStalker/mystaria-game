class_name StabilityMap
extends RefCounted
## Simulation of local structural stability (MINING_DESIGN.md: "measured by distance from
## effective support or stable natural passage"). No nodes, no rendering.
##
## Every open tile gets a distance in steps through open ground to the nearest anchor:
## - natural passages (open when the map was generated) are anchors and always stable;
## - tiles holding a wooden support are anchors;
## - settled rubble braces the open tiles beside it (StructureConfig.rubble_braces).
## Dug tiles then sort by distance: <= stable_max_distance STABLE, <= unstable_max_distance
## UNSTABLE, otherwise (or with no path to any anchor) CRITICAL.
##
## Steps are 8-way when StructureConfig.diagonal_steps is on. A diagonal step needs at least one of
## the two tiles beside it open, so stability never leaks through a diagonal crack in solid rock.
##
## Only dug tiles (open, not natural) are searched, so a recompute costs a few hundred cells even on
## a large cave. Call recompute() after changes; `dirty` says whether one is needed.

enum Level { SOLID = -1, STABLE = 0, UNSTABLE = 1, CRITICAL = 2 }

## Distance reported for dug tiles that no anchor reaches.
const UNREACHABLE := 1 << 20

var terrain: TerrainMap
var config: StructureConfig
## Cells with a wooden support (cell -> true). Owned by CaveInSystem; read here.
var supports: Dictionary = {}
## True when terrain or supports changed since the last recompute().
var dirty := true

var _natural: Dictionary = {}
var _dug: Dictionary = {}
var _rubble: Dictionary = {}
var _dist: Dictionary = {}
var _rubble_index := -1


## `natural_cells`: open cells at generation (map metadata `natural_open_cells`). When null, every
## open cell of the map as it is now counts as natural (hand-made test maps, sandbox).
func _init(p_terrain: TerrainMap, p_config: StructureConfig, natural_cells: Variant = null) -> void:
	terrain = p_terrain
	config = p_config
	_rubble_index = Defs.terrain_index(config.rubble_terrain)
	if natural_cells == null:
		natural_cells = terrain.metadata.get("natural_open_cells")
	if natural_cells != null:
		for c: Vector2i in natural_cells:
			_natural[c] = true
	for y in terrain.size.y:
		for x in terrain.size.x:
			var c := Vector2i(x, y)
			if natural_cells == null and not terrain.is_solid(c):
				_natural[c] = true
			_classify(c)
	terrain.cell_changed.connect(_on_cell_changed)


# --- Queries -------------------------------------------------------------------------------

func is_natural(cell: Vector2i) -> bool:
	return _natural.has(cell)


## Open tile that was dug out (not natural).
func is_dug(cell: Vector2i) -> bool:
	return _dug.has(cell)


func dug_cells() -> Array:
	return _dug.keys()


## Steps from the nearest anchor: 0 for natural passages and supports, UNREACHABLE for dug tiles no
## anchor reaches, -1 for solid tiles.
func distance(cell: Vector2i) -> int:
	if terrain.is_solid(cell):
		return -1
	if _natural.has(cell) or supports.has(cell):
		return 0
	return _dist.get(cell, UNREACHABLE)


func level(cell: Vector2i) -> Level:
	var d := distance(cell)
	if d < 0:
		return Level.SOLID
	return level_for_distance(d)


func level_for_distance(d: int) -> Level:
	if d <= config.stable_max_distance:
		return Level.STABLE
	if d <= config.unstable_max_distance:
		return Level.UNSTABLE
	return Level.CRITICAL


func is_unsafe(cell: Vector2i) -> bool:
	var l := level(cell)
	return l == Level.UNSTABLE or l == Level.CRITICAL


## Dug cells at a given level, in no particular order.
func cells_at_level(wanted: Level) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Vector2i in _dug:
		if level(c) == wanted:
			out.append(c)
	return out


## Open neighbours reachable in one step (8-way or 4-way, never through a diagonal crack).
func step_neighbours(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in (Grid.NEIGHBORS_8 if config.diagonal_steps else Grid.NEIGHBORS_4):
		if _step_allowed(cell, d):
			out.append(cell + d)
	return out


# --- Update --------------------------------------------------------------------------------

## Recomputes every dug tile's distance. Multi-source BFS from the anchors that touch dug ground.
func recompute() -> void:
	dirty = false
	_dist.clear()
	var frontier: Array[Vector2i] = []
	var dirs := Grid.NEIGHBORS_8 if config.diagonal_steps else Grid.NEIGHBORS_4
	# Sources at distance 0: supports on dug ground, and natural / rubble anchors next to dug ground.
	var sources := {}
	for c: Vector2i in supports:
		if _dug.has(c):
			sources[c] = true
	for c: Vector2i in _dug:
		for d in dirs:
			var n: Vector2i = c + d
			if sources.has(n):
				continue
			if _natural.has(n) or (config.rubble_braces and _rubble.has(n)):
				sources[n] = true
	for c: Vector2i in sources:
		if _dug.has(c):
			_dist[c] = 0
		frontier.append(c)
	var step := 0
	while not frontier.is_empty():
		step += 1
		var next: Array[Vector2i] = []
		for c in frontier:
			for d in dirs:
				var n: Vector2i = c + d
				if not _dug.has(n) or _dist.has(n):
					continue
				if not _step_allowed(c, d):
					continue
				_dist[n] = step
				next.append(n)
		frontier = next


## Distances as they would be without the support at `cell` (for "is it safe to take down?").
## Leaves the current state untouched.
func preview_without_support(cell: Vector2i) -> Dictionary:
	var saved := _dist.duplicate()
	var was_dirty := dirty
	var had := supports.has(cell)
	supports.erase(cell)
	recompute()
	var out := _dist.duplicate()
	if had:
		supports[cell] = true
	_dist = saved
	dirty = was_dirty
	return out


## Would removing the support at `cell` leave any dug tile critical?
func removal_would_be_critical(cell: Vector2i) -> bool:
	var preview := preview_without_support(cell)
	for c: Vector2i in _dug:
		if c == cell:
			continue
		if level_for_distance(preview.get(c, UNREACHABLE)) == Level.CRITICAL:
			return true
	return _dug.has(cell) and level_for_distance(preview.get(cell, UNREACHABLE)) == Level.CRITICAL


# --- Internals -----------------------------------------------------------------------------

func _step_allowed(from: Vector2i, d: Vector2i) -> bool:
	if d.x != 0 and d.y != 0:
		# Diagonal: at least one of the two tiles beside the step must be open.
		return not terrain.is_solid(from + Vector2i(d.x, 0)) or not terrain.is_solid(from + Vector2i(0, d.y))
	return true


func _classify(cell: Vector2i) -> void:
	var idx := terrain.get_terrain_index(cell)
	if idx == _rubble_index:
		_rubble[cell] = true
	else:
		_rubble.erase(cell)
	if not terrain.is_solid(cell) and not _natural.has(cell):
		_dug[cell] = true
	else:
		_dug.erase(cell)


func _on_cell_changed(cell: Vector2i) -> void:
	_classify(cell)
	dirty = true
