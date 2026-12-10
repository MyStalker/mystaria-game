class_name ExitDoor
extends Node2D
## Placeholder exit door at the end of a cave's main path: a timber frame around a dark opening
## with light spilling out. Purely visual; it does not block movement.

var highlighted := false:
	set(v):
		if v != highlighted:
			highlighted = v
			queue_redraw()


func _draw() -> void:
	var t := float(Grid.TILE_SIZE)
	var frame := Rect2(-t * 0.5, -t * 0.9, t, t * 1.3)
	draw_rect(Rect2(frame.position + Vector2(2, 3), frame.size), Color(0, 0, 0, 0.35))
	draw_rect(frame, Color("6b4a2b"))
	var opening := frame.grow(-4)
	opening.size.y += 4
	draw_rect(opening, Color("f2d68a"))
	draw_rect(Rect2(opening.position, Vector2(opening.size.x, opening.size.y * 0.45)), Color("fff3c8"))
	draw_rect(Rect2(frame.position, Vector2(frame.size.x, 5)), Color("4a321c"))
	if highlighted:
		draw_rect(frame.grow(2), Color(1, 0.95, 0.6, 0.95), false, 1.5)
