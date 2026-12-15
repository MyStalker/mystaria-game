class_name LightOccluderField
extends Node2D
## The rock that blocks rendered light: LightOccluder2D shapes along every rock cell that touches
## open floor, rebuilt (batched) whenever the terrain changes, so a dug hole or a cave-in passes
## or blocks light by its real shape. One field serves every light in the world.
##
## A far-wall face (rock with open floor directly south) keeps only a thin occluder along its top,
## so the face itself still catches the light while the rock behind it stays dark. Consecutive
## cells of the same kind on a row merge into one shape.

const FACE_DEPTH := 10.0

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
			var kind := _kind(Vector2i(x, y))
			if kind == 0:
				x += 1
				continue
			var x0 := x
			while x <= map.size.x and _kind(Vector2i(x, y)) == kind:
				x += 1
			var rect := Rect2(Vector2(x0, y) * t, Vector2((x - x0) * t, FACE_DEPTH if kind == 2 else t))
			_add(rect)


## 0: no occluder (open, or rock buried away from any floor); 1: full block; 2: wall face.
func _kind(cell: Vector2i) -> int:
	if not map.blocks_vision(cell):
		return 0
	var exposed := false
	for d in Grid.NEIGHBORS_8:
		if _open(cell + d):
			exposed = true
			break
	if not exposed:
		return 0
	return 2 if _open(cell + Vector2i(0, 1)) else 1


func _open(cell: Vector2i) -> bool:
	return map.in_bounds(cell) and not map.blocks_vision(cell)


func _add(rect: Rect2) -> void:
	var poly := OccluderPolygon2D.new()
	poly.polygon = PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var occ := LightOccluder2D.new()
	occ.occluder = poly
	add_child(occ)
	shapes += 1
