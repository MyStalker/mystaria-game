class_name TrailSign
extends Node2D
## Placeholder signpost: a wooden post with an arrow-shaped board. Used for the trail from the
## start area to the surface mining area and for the way back home. Purely visual; it does not
## block movement. `pointing_up` flips the arrow (up = away to the surface, down = home).

var pointing_up := true
var board_color := Color("a87b4f")
var highlighted := false:
	set(v):
		if v != highlighted:
			highlighted = v
			queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-2, -6, 5, 18), Color(0, 0, 0, 0.3))
	draw_rect(Rect2(-2, -10, 4, 20), Color("6b4a2b"))
	var tip := -26.0 if pointing_up else -6.0
	var base := -12.0 if pointing_up else -20.0
	var board := PackedVector2Array([Vector2(-9, base), Vector2(-9, (base + tip) * 0.5 + (2 if pointing_up else -2)),
		Vector2(0, tip), Vector2(9, (base + tip) * 0.5 + (2 if pointing_up else -2)), Vector2(9, base)])
	draw_colored_polygon(board, board_color)
	draw_polyline(board + PackedVector2Array([board[0]]), board_color.darkened(0.45), 1.0)
	if highlighted:
		draw_rect(Rect2(-12, -29, 24, 41), Color(1, 0.95, 0.6, 0.95), false, 1.5)
