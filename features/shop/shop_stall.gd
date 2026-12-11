class_name ShopStall
extends Node2D
## Placeholder market stall: a striped awning over a counter with a coin sign. Purely visual;
## it does not block movement. The shop feature opens the stall screen with E nearby.

var highlighted := false:
	set(v):
		if v != highlighted:
			highlighted = v
			queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-15, -4, 30, 14), Color(0, 0, 0, 0.3))
	# Posts and counter.
	draw_rect(Rect2(-14, -22, 3, 26), Color("6b4a2b"))
	draw_rect(Rect2(11, -22, 3, 26), Color("6b4a2b"))
	draw_rect(Rect2(-15, -4, 30, 10), Color("8a6239"))
	draw_rect(Rect2(-15, -4, 30, 3), Color("a87b4f"))
	# Goods on the counter: an ore lump, a handle, a pick head.
	draw_circle(Vector2(-8, -6), 2.5, Color(0.55, 0.36, 0.3))
	draw_rect(Rect2(-3, -7, 7, 2), Color(0.7, 0.52, 0.3))
	draw_rect(Rect2(6, -8, 5, 3), Color(0.7, 0.7, 0.75))
	# Striped awning.
	for i in 6:
		var c := Color("c94b3f") if i % 2 == 0 else Color("efe6d2")
		draw_rect(Rect2(-17 + i * 34.0 / 6.0, -28, 34.0 / 6.0 + 0.5, 7), c)
	draw_rect(Rect2(-17, -28, 34, 7), Color("5a2a24"), false, 1.0)
	# Silver coin sign.
	draw_circle(Vector2(0, -32), 4.0, Color("c9ccd3"))
	draw_circle(Vector2(0, -32), 4.0, Color("6e7078"), false, 1.0)
	if highlighted:
		draw_rect(Rect2(-19, -38, 38, 50), Color(1, 0.95, 0.6, 0.95), false, 1.5)
