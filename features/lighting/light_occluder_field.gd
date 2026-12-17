class_name LightOccluderField
extends Node2D
## The rock that blocks rendered light: LightOccluder2D shapes along the rock just behind the
## walls, rebuilt (batched) whenever the terrain changes, so a dug hole or a cave-in passes or
## blocks light by its real shape. One field serves every light in the world.
##
## Rock touching open floor (side or corner) is the wall you see, so it has no occluder: a
## cell-shaped one there cut hard-edged dark squares out of the wall art at corners and ledges
## (Stalker, 2026-12-16). The occluders sit one cell further in. What can be seen or counts as lit
## is still decided by LightField and the fog, not by these shapes.

var map: TerrainMap
var shapes := 0
var _queued := false


func setup(p_map: TerrainMap) -> void:
	map = p_map
	name = "LightOccluders"
	map.cell_changed.connect(_on_cell_changed)
	rebuild()


func _on_cell_changed(_cell: Vector2i) -> void:
	if not _queued:
		_queued = true
		_rebuild_later.call_deferred()


func _rebuild_later() -> void:
	_queued = false
	rebuild()


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	shapes = 0
	var t := float(Grid.TILE_SIZE)
	for y in range(-1, map.size.y + 1):
		var x := -1
		while x <= map.size.x:
			if not _blocks(Vector2i(x, y)):
				x += 1
				continue
			var x0 := x
			while x <= map.size.x and _blocks(Vector2i(x, y)):
				x += 1
			_add(Rect2(Vector2(x0, y) * t, Vector2((x - x0) * t, t)))


## True for rock that is not itself a visible wall but lies right behind one.
func _blocks(cell: Vector2i) -> bool:
	if not map.blocks_vision(cell) or _is_wall(cell):
		return false
	for d in Grid.NEIGHBORS_8:
		if _is_wall(cell + d):
			return true
	return false


## Rock touching open floor.
func _is_wall(cell: Vector2i) -> bool:
	if not map.blocks_vision(cell):
		return false
	for d in Grid.NEIGHBORS_8:
		if _open(cell + d):
			return true
	return false


func _open(cell: Vector2i) -> bool:
	return map.in_bounds(cell) and not map.blocks_vision(cell)


func _add(rect: Rect2) -> void:
	var poly := OccluderPolygon2D.new()
	poly.polygon = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var occ := LightOccluder2D.new()
	occ.occluder = poly
	add_child(occ)
	shapes += 1
