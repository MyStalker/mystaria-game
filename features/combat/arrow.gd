class_name CombatArrow
extends Node2D
## Placeholder arrow. Overworld arrows are real projectiles: they fly in a straight line, stop at
## solid rock, and whatever creature they touch first (Rascal or another kobold) receives the
## hunter's attack roll through CombatFeature. A missed roll lets the arrow fly on, so it can
## strike another creature. Tactical arrows are visual tracers only (the roll already happened).

const HIT_RADIUS := 9.0

var velocity := Vector2.ZERO
var shooter: EnemyActor
var max_distance := 400.0
## Tracer only: flies to `end_point` and disappears.
var visual_only := false
var end_point := Vector2.ZERO
## Creatures this arrow already rolled against (it cannot strike the same one twice).
var passed: Array = []
var _travelled := 0.0


func _init() -> void:
	z_index = 4


func _draw() -> void:
	var dir := velocity.normalized() if velocity.length() > 0.01 else Vector2.RIGHT
	var tail := -dir * 12.0
	draw_line(tail, Vector2.ZERO, Color("caa46a"), 2.0)
	draw_line(Vector2.ZERO, -dir * 3.0 + dir.orthogonal() * 2.5, Color("d8d8d8"), 2.0)
	draw_line(Vector2.ZERO, -dir * 3.0 - dir.orthogonal() * 2.5, Color("d8d8d8"), 2.0)
	draw_line(tail, tail - dir * 3.0 + dir.orthogonal() * 3.0, Color("e8e2d0"), 1.5)
	draw_line(tail, tail - dir * 3.0 - dir.orthogonal() * 3.0, Color("e8e2d0"), 1.5)


## Moves the arrow one step. Returns false when it should be removed.
func advance(delta: float, terrain: TerrainMap) -> bool:
	var step := velocity * delta
	if visual_only:
		var left := global_position.distance_to(end_point)
		if step.length() >= left:
			global_position = end_point
			return false
		global_position += step
		return true
	global_position += step
	_travelled += step.length()
	if _travelled > max_distance:
		return false
	var c := Grid.world_to_cell(global_position)
	if not terrain.in_bounds(c) or terrain.is_solid(c):
		return false
	return true
