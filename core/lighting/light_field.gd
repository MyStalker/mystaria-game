class_name LightField
extends RefCounted
## Which cells are lit, and how brightly, from every light source in a world. Simulation only:
## no nodes, no rendering. The lighting feature feeds it the sources each physics frame.
##
## A light source is any node in group &"light_source" that answers:
##   light_origin() -> Vector2      world position of the flame, projected onto the ground
##   light_height() -> float        how high the flame hangs above the ground, world pixels
##   light_radius_tiles() -> float  how far it lights, in tiles (eye-to-cell-centre distance)
##   light_is_on() -> bool
## Wall torches, the exit lantern and Rascal's carried lantern all do; a torch-carrying enemy or a
## campfire only has to join the group and answer the same four.
##
## A cell is lit when a straight line from the flame reaches any part of it without crossing a
## cell that blocks vision (the same geometry as Rascal's sight, so rock faces facing the flame
## are lit and the rock behind them is not) and it lies within the light's radius. Its level is
## the strongest light reaching it: 1 at the flame, falling to LIT_EDGE_LEVEL at the radius.

signal changed

## Level at the very edge of a light's radius (anything lit is at least this bright).
const LIT_EDGE_LEVEL := 0.12
## A carried light is re-traced once it moves this far (world pixels).
const RETRACE_DISTANCE_PX := 2.0

var terrain: TerrainMap
var grid_size: Vector2i
var _offset := Vector2i(-1, -1)
var _level := PackedFloat32Array()
## instance id -> { node, sight: VisibilityMap, origin: Vector2, radius: float, cells: Array[int], levels: PackedFloat32Array }
var _sources := {}
var _dirty := true


func _init(p_terrain: TerrainMap) -> void:
	terrain = p_terrain
	grid_size = terrain.size + Vector2i(2, 2)
	_level.resize(grid_size.x * grid_size.y)


# --- Queries -------------------------------------------------------------------------------

## 0 when dark, otherwise LIT_EDGE_LEVEL..1.
func level_at(cell: Vector2i) -> float:
	var i := _index(cell)
	return 0.0 if i < 0 else _level[i]


func is_lit(cell: Vector2i) -> bool:
	return level_at(cell) > 0.0


## How strongly one source lights a world point (0..1, 0 when its light cannot reach the cell).
func source_level_at(source: Node, world_pos: Vector2) -> float:
	var s: Dictionary = _sources.get(source.get_instance_id(), {})
	if s.is_empty():
		return 0.0
	var cell := Grid.world_to_cell(world_pos)
	if not s.sight.is_visible(cell):
		return 0.0
	return falloff(world_pos.distance_to(s.origin) / Grid.TILE_SIZE, s.radius)


## Sources currently on, as nodes.
func active_sources() -> Array[Node]:
	var out: Array[Node] = []
	for id in _sources:
		var n: Node = _sources[id].node
		if is_instance_valid(n):
			out.append(n)
	return out


## Light level at `dist_tiles` from a light of radius `radius` (0 beyond it).
static func falloff(dist_tiles: float, radius: float) -> float:
	if radius <= 0.0 or dist_tiles > radius:
		return 0.0
	var t := clampf(dist_tiles / radius, 0.0, 1.0)
	return lerpf(1.0, LIT_EDGE_LEVEL, t * t)


# --- Update --------------------------------------------------------------------------------

## Brings the field up to date with these source nodes. Re-traces only the sources that moved,
## switched, changed radius or saw the terrain change inside their light. Emits `changed` and
## returns true when any lit cell changed.
func update(nodes: Array) -> bool:
	var seen := {}
	for n in nodes:
		if not is_instance_valid(n) or not n.light_is_on():
			continue
		var id: int = n.get_instance_id()
		seen[id] = true
		var origin: Vector2 = n.light_origin()
		var radius: float = n.light_radius_tiles()
		var s: Dictionary = _sources.get(id, {})
		if s.is_empty():
			s = { "node": n, "sight": VisibilityMap.new(terrain, radius), "origin": Vector2.INF, "radius": -1.0 }
			_sources[id] = s
		if s.origin.distance_to(origin) >= RETRACE_DISTANCE_PX or s.radius != radius or s.sight.needs_update():
			s.origin = origin
			s.radius = radius
			s.sight.max_sight_tiles = radius + 0.75
			s.sight.update(origin)
			_dirty = true
	for id in _sources.keys():
		if not seen.has(id):
			_sources.erase(id)
			_dirty = true
	if not _dirty:
		return false
	_dirty = false
	_rebuild()
	changed.emit()
	return true


## Forces every source to re-trace on the next update (terrain edits from tests or tools).
func invalidate() -> void:
	for id in _sources:
		_sources[id].origin = Vector2.INF


func _rebuild() -> void:
	_level.fill(0.0)
	var t := float(Grid.TILE_SIZE)
	for id in _sources:
		var s: Dictionary = _sources[id]
		var o: Vector2 = s.origin / t
		for cell in s.sight.visible_cells():
			var i := _index(cell)
			if i < 0:
				continue
			var d := _distance_to_cell(o, cell)
			var lv := falloff(d, s.radius)
			if lv > _level[i]:
				_level[i] = lv


## Distance (tiles) from a point to the nearest part of a cell: a wall face is lit along its
## whole face when the near edge is in reach, not only when its centre is.
static func _distance_to_cell(o: Vector2, cell: Vector2i) -> float:
	var nearest := Vector2(clampf(o.x, cell.x, cell.x + 1.0), clampf(o.y, cell.y, cell.y + 1.0))
	return o.distance_to(nearest)


func _index(cell: Vector2i) -> int:
	var x := cell.x - _offset.x
	var y := cell.y - _offset.y
	if x < 0 or y < 0 or x >= grid_size.x or y >= grid_size.y:
		return -1
	return y * grid_size.x + x
