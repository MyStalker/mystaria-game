class_name HiddenOreOverlay
extends Node2D
## F5 debug overlay: outlines every mineral (ore) cell on the map, hidden or not, drawn above
## everything else including fog. Off by default (DebugFlags &"hidden_ore").

const COLOR := Color(1.0, 0.78, 0.2, 0.9)

var map: TerrainMap
var _cells: Array[Vector2i] = []


func _ready() -> void:
	z_as_relative = false
	z_index = 200
	visible = DebugFlags.is_on(&"hidden_ore")
	DebugFlags.changed.connect(_on_flag)


func bind(p_map: TerrainMap) -> void:
	map = p_map
	map.cell_changed.connect(_on_cell_changed)
	_rebuild()


func _on_cell_changed(_cell: Vector2i) -> void:
	_rebuild()


func _on_flag(flag: StringName, enabled: bool) -> void:
	if flag == &"hidden_ore":
		visible = enabled
		_rebuild()


func _rebuild() -> void:
	if not visible or map == null:
		return
	_cells.clear()
	for y in map.size.y:
		for x in map.size.x:
			if map.get_terrain(Vector2i(x, y)).mineral:
				_cells.append(Vector2i(x, y))
	queue_redraw()


func ore_cell_count() -> int:
	return _cells.size()


func _draw() -> void:
	for c in _cells:
		var r := Grid.cell_rect(c).grow(-3)
		draw_rect(r, Color(COLOR, 0.25), true)
		draw_rect(r, COLOR, false, 2.0)
