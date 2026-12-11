class_name CaveInSystem
extends RefCounted
## Simulation of wooden supports and cave-ins. No nodes, no rendering, no input: StructureFeature
## drives it every physics frame with advance(delta) and handles Rascal and inventory.
##
## Rules (values in StructureConfig):
## - After any change (digging, rubble, a support going up or down) stability is recomputed.
## - Every critical dug tile that is not already falling starts a cave-in: a Zone made of that tile
##   and the unsafe tiles joined to it. The zone gets `warning_seconds` of warning
##   (Events.collapse_warning), then turns to rubble (Events.collapse_happened).
## - Overlapping trouble: a tile belongs to at most one zone. New critical ground next to a zone that
##   is already falling forms its own zone with its own full warning, so every tile always gets the
##   whole warning time.
## - Reinforcing: on each recompute a zone drops the tiles that became stable. If none of its tiles
##   is critical any more the whole cave-in is called off (Events.collapse_cancelled). If only part
##   was braced, the old warning is cancelled and the rest re-announced with the time remaining.
## - Taking a support down is just another change: tiles it held become critical and fall after the
##   usual warning, or at once when remove_support(cell, true) (broken after the danger symbol).
## - Rubble braces its neighbours (rubble_braces), so a cave-in that blocks a tunnel does not set off
##   a chain of others beyond it.

## One pending cave-in.
class Zone:
	extends RefCounted
	var id: int
	## Tiles that will collapse.
	var cells: Array[Vector2i] = []
	## The cell list last sent with Events.collapse_warning (listeners key on it).
	var announced: Array[Vector2i] = []
	var time_left: float
	var total_time: float
	## Tiles the roof will spare when it comes down (set by before_collapse; e.g. Rascal had nowhere
	## safe to go).
	var spared: Array[Vector2i] = []

	func has(cell: Vector2i) -> bool:
		return cells.has(cell)

	## 0 when the warning starts, 1 when the roof comes down.
	func progress() -> float:
		return 1.0 - clampf(time_left / maxf(total_time, 0.001), 0.0, 1.0)


## Stability levels or supports changed (for views and the debug overlay).
signal stability_changed
## The set of pending cave-ins changed (started, braced, cancelled or collapsed).
signal zones_changed

var terrain: TerrainMap
var config: StructureConfig
var stability: StabilityMap
var zones: Array[Zone] = []
## Called with the Zone just before its tiles turn to rubble. Used to move Rascal out from under
## it (or add cells to zone.spared). Optional.
var before_collapse: Callable
## Random source for unstable tiles caving in by themselves (seed it in tests).
var rng := RandomNumberGenerator.new()

var _supports: Dictionary = {}
var _next_id := 1
var _collapsing := false
## While true, new zones collapse at once without a warning (see remove_support).
var _instant := false
var _instant_zones: Array[Zone] = []


func _init(p_terrain: TerrainMap, p_config: StructureConfig, natural_cells: Variant = null) -> void:
	terrain = p_terrain
	config = p_config
	stability = StabilityMap.new(terrain, config, natural_cells)
	stability.supports = _supports
	refresh()


# --- Supports ------------------------------------------------------------------------------

func has_support(cell: Vector2i) -> bool:
	return _supports.has(cell)


func support_cells() -> Array:
	return _supports.keys()


func can_place_support(cell: Vector2i) -> bool:
	return terrain.in_bounds(cell) and not terrain.is_solid(cell) and not _supports.has(cell)


## Puts a support up on an open tile. Stability updates at once; braced cave-ins are called off.
func place_support(cell: Vector2i) -> bool:
	if not can_place_support(cell):
		return false
	_supports[cell] = true
	Events.support_placed.emit(cell)
	refresh(true)
	return true


## Takes a support down. Tiles it was holding may start to cave in: after the usual warning, or at
## once with no warning when `instant` (a support broken on purpose after the danger symbol).
func remove_support(cell: Vector2i, instant: bool = false) -> bool:
	if not _supports.has(cell):
		return false
	_supports.erase(cell)
	Events.support_removed.emit(cell)
	_instant = instant
	_instant_zones.clear()
	refresh(true)
	_instant = false
	for z in _instant_zones.duplicate():
		collapse(z)
	_instant_zones.clear()
	return true


## True if taking the support at `cell` down would start a cave-in.
func removal_is_unsafe(cell: Vector2i) -> bool:
	return _supports.has(cell) and stability.removal_would_be_critical(cell)


# --- Cave-ins ------------------------------------------------------------------------------

func zone_at(cell: Vector2i) -> Zone:
	for z in zones:
		if z.has(cell):
			return z
	return null


## Every tile in a pending cave-in (cell -> Zone).
func pending_cells() -> Dictionary:
	var out := {}
	for z in zones:
		for c in z.cells:
			out[c] = z
	return out


## Advances warning timers and brings down zones whose time is up. Call once per physics frame.
func advance(delta: float) -> void:
	refresh()
	if config.unstable_collapse_chance_per_second > 0.0 and delta > 0.0:
		_roll_unstable(delta)
	for z in zones.duplicate():
		z.time_left -= delta
		if z.time_left <= 0.0:
			collapse(z)


## Recomputes stability if anything changed (or `force`), updates pending zones and starts new ones.
func refresh(force: bool = false) -> void:
	if _collapsing or not (force or stability.dirty):
		return
	stability.recompute()
	_update_zones()
	_trigger_critical()
	stability_changed.emit()


## Brings a zone down now: Rascal is handled by before_collapse, then its tiles turn to rubble.
func collapse(zone: Zone) -> void:
	if not zones.has(zone):
		return
	if before_collapse.is_valid():
		before_collapse.call(zone)
	var fallen: Array[Vector2i] = []
	for c in zone.cells:
		if not zone.spared.has(c) and stability.is_dug(c):
			fallen.append(c)
	zones.erase(zone)
	_collapsing = true
	for c in fallen:
		terrain.set_terrain(c, config.rubble_terrain)
	_collapsing = false
	if not zone.announced.is_empty() and fallen != zone.announced:
		Events.collapse_cancelled.emit(zone.announced)
	if not fallen.is_empty():
		Events.collapse_happened.emit(fallen)
	zones_changed.emit()
	refresh(true)


## Calls off every pending zone without collapsing (the map is being discarded).
func cancel_all() -> void:
	for z in zones:
		if not z.announced.is_empty():
			Events.collapse_cancelled.emit(z.announced)
	zones.clear()
	zones_changed.emit()


# --- Relocation ----------------------------------------------------------------------------

## Nearest open tile to `start` that is not in `avoid`, found by walking open ground only (never
## through walls; `avoid` tiles may be walked through, they are still open). `is_explored(cell)`
## keeps Rascal out of chambers he has never seen. Ties go to the closest tile centre. Returns null
## if nothing qualifies within `max_steps`.
static func find_safe_cell(map: TerrainMap, start: Vector2i, avoid: Dictionary, max_steps: int,
		is_explored: Callable = Callable(), diagonal: bool = true) -> Variant:
	var dirs := Grid.NEIGHBORS_8 if diagonal else Grid.NEIGHBORS_4
	var seen := { start: true }
	var frontier: Array[Vector2i] = [start]
	for step in max_steps:
		var next: Array[Vector2i] = []
		var found: Array[Vector2i] = []
		for c in frontier:
			for d in dirs:
				var n: Vector2i = c + d
				if seen.has(n) or map.is_solid(n):
					continue
				if d.x != 0 and d.y != 0 and map.is_solid(c + Vector2i(d.x, 0)) and map.is_solid(c + Vector2i(0, d.y)):
					continue
				if is_explored.is_valid() and not is_explored.call(n):
					continue
				seen[n] = true
				next.append(n)
				if not avoid.has(n):
					found.append(n)
		if not found.is_empty():
			var best := found[0]
			for f in found:
				if Grid.cell_distance(start, f) < Grid.cell_distance(start, best):
					best = f
			return best
		frontier = next
		if frontier.is_empty():
			break
	return null


# --- Internals -----------------------------------------------------------------------------

func _update_zones() -> void:
	var changed := false
	for z in zones.duplicate():
		var keep: Array[Vector2i] = []
		var critical := false
		for c in z.cells:
			if not stability.is_dug(c):
				continue
			var l := stability.level(c)
			if l == StabilityMap.Level.STABLE:
				continue
			keep.append(c)
			if l == StabilityMap.Level.CRITICAL:
				critical = true
		if not critical:
			zones.erase(z)
			Events.collapse_cancelled.emit(z.announced)
			changed = true
		elif keep.size() != z.cells.size():
			z.cells = keep
			Events.collapse_cancelled.emit(z.announced)
			z.announced = keep.duplicate()
			Events.collapse_warning.emit(z.announced, z.time_left)
			changed = true
	if changed:
		zones_changed.emit()


func _trigger_critical() -> void:
	var pending := pending_cells()
	for c in stability.cells_at_level(StabilityMap.Level.CRITICAL):
		if pending.has(c):
			continue
		var cells := _flood_unsafe(c, pending)
		_start_zone(cells, pending)


func _roll_unstable(delta: float) -> void:
	var pending := pending_cells()
	var p := config.unstable_collapse_chance_per_second * delta
	for c in stability.cells_at_level(StabilityMap.Level.UNSTABLE):
		if pending.has(c):
			continue
		if rng.randf() < p:
			_start_zone(_flood_unsafe(c, pending, true), pending)


func _start_zone(cells: Array[Vector2i], pending: Dictionary) -> void:
	if cells.is_empty():
		return
	var z := Zone.new()
	z.id = _next_id
	_next_id += 1
	z.cells = cells
	z.time_left = config.warning_seconds
	z.total_time = config.warning_seconds
	zones.append(z)
	for c in cells:
		pending[c] = z
	if _instant:
		z.time_left = 0.0
		_instant_zones.append(z)
	else:
		z.announced = cells.duplicate()
		Events.collapse_warning.emit(z.announced, z.time_left)
	zones_changed.emit()


## The tiles that come down with `start`: it and every joined unsafe dug tile not already falling.
## With collapse_includes_unstable off, only joined critical tiles (or the unstable tiles of a
## patch that caved in by itself when `include_unstable` is set).
func _flood_unsafe(start: Vector2i, pending: Dictionary, include_unstable: bool = false) -> Array[Vector2i]:
	include_unstable = include_unstable or config.collapse_includes_unstable
	var out: Array[Vector2i] = [start]
	var seen := { start: true }
	var head := 0
	while head < out.size():
		var c := out[head]
		head += 1
		for n in stability.step_neighbours(c):
			if seen.has(n) or pending.has(n) or not stability.is_dug(n):
				continue
			seen[n] = true
			var l := stability.level(n)
			if l == StabilityMap.Level.CRITICAL or (include_unstable and l == StabilityMap.Level.UNSTABLE):
				out.append(n)
	out.sort()
	return out
