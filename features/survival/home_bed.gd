class_name HomeBed
extends Node2D
## Placeholder home recovery spot (a bedroll). The survival feature lets Rascal sleep here with
## the interact key when he is close enough. Purely visual; it does not block movement.

var highlighted := false:
	set(v):
		if v != highlighted:
			highlighted = v
			queue_redraw()


func _draw() -> void:
	var r := Rect2(-13, -9, 26, 18)
	draw_rect(Rect2(r.position + Vector2(0, 2), r.size), Color(0, 0, 0, 0.3))
	draw_rect(r, Color("7d5a3c"))
	draw_rect(Rect2(-13, -9, 26, 6), Color("c9b48a"))  # blanket fold
	draw_rect(Rect2(-10, -8, 8, 5), Color("efe6d2"))  # pillow
	if highlighted:
		draw_rect(r.grow(2), Color(1, 0.95, 0.6, 0.9), false, 1.5)
