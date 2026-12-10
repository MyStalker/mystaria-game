class_name TerrainMap
extends RefCounted
## Simulation-side terrain: which TerrainDef occupies every cell and how much work has been
## applied to it. No nodes, no rendering. Presentation (TerrainView), visibility, mining,
## stability and generation all read and write through this API.
##
## Cells outside the map behave as `out_of_bounds_terrain` (unbreakable bedrock).

## Emitted whenever a cell's terrain changes (excavation, collapse, generation edits).
signal cell_changed(cell: Vector2i)
## Emitted whenever a cell's accumulated damage changes (including reset to 0).
signal damage_changed(cell: Vector2i, damage: float)

var size: Vector2i
## Free-form facts about this map (seed, entrance cell, expedition type ...).
var metadata: Dictionary = {}

var _terrain: PackedInt32Array
var _damage: PackedFloat32Array
var _out_of_bounds: int


func _init(p_size: Vector2i, fill: StringName = &"stone", out_of_bounds: StringName = &"bedrock") -> void:
	size = p_size
	_terrain = PackedInt32Array()
	_terrain.resize(size.x * size.y)
	_terrain.fill(Defs.terrain_index(fill))
	_damage = PackedFloat32Array()
	_damage.resize(size.x * size.y)
	_out_of_bounds = Defs.terrain_index(out_of_bounds)


## Builds a map from rows of characters using a legend { "#": &"stone", ".": &"floor", ... }.
static func from_rows(rows: PackedStringArray, legend: Dictionary) -> TerrainMap:
	var map := TerrainMap.new(Vector2i(rows[0].length(), rows.size()))
	for y in rows.size():
		for x in rows[y].length():
			var ch := rows[y][x]
			assert(legend.has(ch), "Unknown map character '%s'" % ch)
			map._terrain[y * map.size.x + x] = Defs.terrain_index(legend[ch])
	return map


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


func get_terrain(cell: Vector2i) -> TerrainDef:
	return Defs.terrain_by_index(get_terrain_index(cell))


func get_terrain_index(cell: Vector2i) -> int:
	if not in_bounds(cell):
		return _out_of_bounds
	return _terrain[cell.y * size.x + cell.x]


## Replaces a cell's terrain and clears its damage. Ignored outside the map.
func set_terrain(cell: Vector2i, terrain_id: StringName) -> void:
	if not in_bounds(cell):
		return
	var i := cell.y * size.x + cell.x
	var new_index := Defs.terrain_index(terrain_id)
	if _terrain[i] == new_index:
		return
	_terrain[i] = new_index
	if _damage[i] != 0.0:
		_damage[i] = 0.0
		damage_changed.emit(cell, 0.0)
	cell_changed.emit(cell)


func is_solid(cell: Vector2i) -> bool:
	return get_terrain(cell).solid


func blocks_vision(cell: Vector2i) -> bool:
	return get_terrain(cell).blocks_vision


func get_damage(cell: Vector2i) -> float:
	if not in_bounds(cell):
		return 0.0
	return _damage[cell.y * size.x + cell.x]


func set_damage(cell: Vector2i, value: float) -> void:
	if not in_bounds(cell):
		return
	_damage[cell.y * size.x + cell.x] = value
	damage_changed.emit(cell, value)


## Fraction of the cell's hardness already worked off, 0..1.
func get_damage_ratio(cell: Vector2i) -> float:
	var terrain := get_terrain(cell)
	if terrain.hardness <= 0.0:
		return 0.0
	return clampf(get_damage(cell) / terrain.hardness, 0.0, 1.0)


## Iterates every cell coordinate. Prefer direct loops in hot code.
func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			out.append(Vector2i(x, y))
	return out


## Pixel bounds of the whole map.
func world_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(size * Grid.TILE_SIZE))
