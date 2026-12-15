class_name PointLightSource
extends Node2D
## A plain light source for LightField: a point on the ground with a radius and a flame height.
## Use it for a campfire, a glowing crystal or a test light; it draws nothing itself (add art and
## a PointLight2D as children if it should glow on screen). Joins group &"light_source".

@export var radius_tiles := 4.0
@export var height_px := 20.0
@export var on := true


func _init(p_radius_tiles: float = 4.0, p_height_px: float = 20.0) -> void:
	radius_tiles = p_radius_tiles
	height_px = p_height_px
	add_to_group(&"light_source")


func light_origin() -> Vector2:
	return global_position


func light_height() -> float:
	return height_px


func light_radius_tiles() -> float:
	return radius_tiles


func light_is_on() -> bool:
	return on
