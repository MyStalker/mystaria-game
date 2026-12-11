class_name CraftStationProp
extends Node2D
## Placeholder workshop station drawn from simple shapes: furnace, casting bench, forge (with
## anvil) and workbench. Purely visual; it does not block movement. A High tier station gets a
## brass trim so the test switch is visible in the world too.

var kind: StringName = &"workbench"
var high_tier := false:
	set(v):
		if v != high_tier:
			high_tier = v
			queue_redraw()
var highlighted := false:
	set(v):
		if v != highlighted:
			highlighted = v
			queue_redraw()
var _flicker := 0.0


func _process(delta: float) -> void:
	if kind == &"furnace" or kind == &"forge":
		_flicker += delta
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-14, 8, 28, 6), Color(0, 0, 0, 0.3))
	var trim := Color("c9a24a") if high_tier else Color(0, 0, 0, 0)
	match kind:
		&"furnace":
			draw_rect(Rect2(-13, -18, 26, 30), Color("7a3e2a"))
			for y in [-12, -4, 4]:
				draw_line(Vector2(-13, y), Vector2(13, y), Color("5a2c1e"), 1.0)
			var glow := 0.75 + 0.25 * sin(_flicker * 9.0)
			draw_rect(Rect2(-7, -2, 14, 10), Color(1.0, 0.55, 0.15, glow))
			draw_rect(Rect2(-5, -26, 10, 8), Color("4a2a20"))
			draw_rect(Rect2(10, -6, 8, 6), Color("8a6a4a"))  # bellows
		&"casting_bench":
			draw_rect(Rect2(-14, -4, 28, 5), Color("8c7a62"))
			draw_rect(Rect2(-12, 1, 3, 11), Color("6b5a44"))
			draw_rect(Rect2(9, 1, 3, 11), Color("6b5a44"))
			draw_colored_polygon(PackedVector2Array([Vector2(-10, -16), Vector2(-1, -16), Vector2(-3, -5), Vector2(-8, -5)]), Color("9a8c80"))
			draw_rect(Rect2(2, -8, 4, 4), Color("3a3a40"))
			draw_rect(Rect2(7, -8, 4, 4), Color("3a3a40"))
		&"forge":
			draw_rect(Rect2(-14, -14, 14, 26), Color("5c5a64"))
			var glow := 0.7 + 0.3 * sin(_flicker * 7.0)
			draw_rect(Rect2(-11, -8, 8, 6), Color(1.0, 0.45, 0.1, glow))
			draw_colored_polygon(PackedVector2Array([Vector2(1, -6), Vector2(16, -6), Vector2(13, -1), Vector2(10, -1), Vector2(10, 8), Vector2(5, 8), Vector2(5, -1), Vector2(1, -1)]), Color("3e3d44"))
			draw_rect(Rect2(3, 6, 12, 5), Color("3a5a78"))  # quench tank
		_:
			draw_rect(Rect2(-14, -6, 28, 6), Color("9a7044"))
			draw_rect(Rect2(-12, 0, 3, 12), Color("6b4a2b"))
			draw_rect(Rect2(9, 0, 3, 12), Color("6b4a2b"))
			draw_rect(Rect2(-6, -10, 12, 4), Color("b0b4bc"))
	if high_tier:
		draw_rect(Rect2(-15, -27, 30, 41), trim, false, 1.0)
	if highlighted:
		draw_rect(Rect2(-17, -30, 34, 46), Color(1, 0.95, 0.6, 0.95), false, 1.5)
