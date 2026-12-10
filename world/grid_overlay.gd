extends Node2D
## Debug overlay (F2): draws tile grid lines around the camera. Off by default.

var camera: Camera2D


func _ready() -> void:
	visible = DebugFlags.is_on(&"grid")
	DebugFlags.changed.connect(func(flag: StringName, on: bool) -> void:
		if flag == &"grid":
			visible = on)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if camera == null:
		return
	var half := get_viewport_rect().size / camera.zoom / 2.0
	var top_left := Grid.world_to_cell(camera.global_position - half) - Vector2i.ONE
	var bottom_right := Grid.world_to_cell(camera.global_position + half) + Vector2i.ONE * 2
	var t := Grid.TILE_SIZE
	var c := Color(1, 1, 1, 0.15)
	for x in range(top_left.x, bottom_right.x):
		draw_line(Vector2(x * t, top_left.y * t), Vector2(x * t, bottom_right.y * t), c)
	for y in range(top_left.y, bottom_right.y):
		draw_line(Vector2(top_left.x * t, y * t), Vector2(bottom_right.x * t, y * t), c)
