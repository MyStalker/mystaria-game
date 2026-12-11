class_name SurfaceTree
extends Obstacle
## Placeholder tree for the surface area: a round obstacle (physics layer 2, blocks walking but
## not sight or mining) drawn as a trunk and a leafy crown. Replace the drawing with art later.


func _init() -> void:
	radius = 12.0
	color = Color("3f6b34")


func _draw() -> void:
	draw_circle(Vector2(2, 6), radius + 1.0, Color(0, 0, 0, 0.28))
	draw_rect(Rect2(-2.5, 0, 5, 9), Color("5a3d24"))
	draw_circle(Vector2(0, -6), radius, color)
	draw_circle(Vector2(-4, -10), radius * 0.45, color.lightened(0.18))
	draw_circle(Vector2(5, -3), radius * 0.35, color.darkened(0.15))
