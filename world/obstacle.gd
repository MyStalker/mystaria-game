class_name Obstacle
extends StaticBody2D
## Placeholder environmental obstacle (boulder, crate, support post ...). Blocks movement on
## physics layer 2 ("obstacles") but not vision. Replace the drawing with art later.

@export var radius := 11.0
@export var color := Color("7a6a58")


func _ready() -> void:
	collision_layer = 0b10
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)


func _draw() -> void:
	draw_circle(Vector2(0, 3), radius, Color(0, 0, 0, 0.3))
	draw_circle(Vector2.ZERO, radius, color)
	draw_circle(Vector2(-3, -4), radius * 0.35, color.lightened(0.25))
