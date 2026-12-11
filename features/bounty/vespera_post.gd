class_name VesperaPost
extends Node2D
## Placeholder for Dame Vespera at her guard post in the start area: a dark armoured figure with a
## red cape beside a bounty board. The real town, dialogue and reactions come later; this is the
## delivery and contract hook (TACTICAL_COMBAT_DESIGN: deliver to Dame Vespera only).

var highlighted := false:
	set(v):
		if v != highlighted:
			highlighted = v
			queue_redraw()


func _ready() -> void:
	z_index = 1


func _draw() -> void:
	# Bounty board.
	draw_rect(Rect2(10, -2, 3, 14), Color("5a3d22"))
	draw_rect(Rect2(4, -14, 16, 12), Color("a87b4f"))
	draw_rect(Rect2(4, -14, 16, 12), Color("5a3d22"), false, 1.0)
	for i in 3:
		draw_rect(Rect2(6 + i * 5, -12, 4, 5), Color("e8e0c8"))
	# Vespera: shadow, cape, spiked black armour, helm plume.
	draw_circle(Vector2(-4, 10), 8, Color(0, 0, 0, 0.3))
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -6), Vector2(-14, 10), Vector2(4, 10), Vector2(1, -6)]), Color("7a1d2a"))
	draw_rect(Rect2(-10, -6, 12, 15), Color("23232a"))
	draw_circle(Vector2(-4, -11), 6, Color("2e2e36"))
	draw_rect(Rect2(-7, -12, 7, 2), Color("d8c06a"))
	for x in [-11, 2]:
		draw_colored_polygon(PackedVector2Array([Vector2(x, -6), Vector2(x + 2, -11), Vector2(x + 4, -6)]), Color("3a3a44"))
	draw_line(Vector2(3, -4), Vector2(3, 12), Color("9aa0a6"), 2)  # spear
	draw_colored_polygon(PackedVector2Array([Vector2(1, -4), Vector2(3, -10), Vector2(5, -4)]), Color("c8ccd0"))
	if highlighted:
		draw_rect(Rect2(-16, -20, 38, 34), Color(1, 0.95, 0.6, 0.95), false, 1.5)
