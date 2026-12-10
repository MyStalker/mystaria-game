extends Node2D
## Placeholder pickaxe held by Rascal while a pickaxe is selected, with a quick overhead swing
## toward the target on each strike. Added as a child of Rascal at runtime; drawn behind him when
## he faces away from the camera and in front otherwise. Replace with sprite layers later.

const HAND := Vector2(0, -14)
const HANDLE := Color("7a5634")
const HANDLE_DARK := Color("4e3520")

var rascal: Rascal
var config: MiningConfig
var head_color := Color(0.7, 0.7, 0.75)
var shown := false:
	set(v):
		shown = v
		visible = v

var _swing_t := -1.0
var _swing_dir := Vector2.RIGHT


func _ready() -> void:
	visible = shown


## Starts a swing toward a world position.
func swing_toward(world_pos: Vector2) -> void:
	var d := world_pos - (rascal.global_position + HAND)
	_swing_dir = d.normalized() if d.length_squared() > 0.01 else Vector2.RIGHT
	_swing_t = 0.0


func is_swinging() -> bool:
	return _swing_t >= 0.0


func _process(delta: float) -> void:
	if not shown or rascal == null:
		return
	if _swing_t >= 0.0:
		_swing_t += delta
		if _swing_t >= config.swing_visual_seconds:
			_swing_t = -1.0
	# Behind Rascal when he faces away, in front when he faces the camera.
	var behind := rascal.facing == Rascal.Facing.AWAY_FROM_CAMERA and not is_swinging()
	var want := 0 if behind else rascal.get_child_count() - 1
	if get_index() != want:
		rascal.move_child(self, want)
	queue_redraw()


func _draw() -> void:
	var angle: float
	var length := 13.0
	if _swing_t >= 0.0:
		# Wind back over the shoulder, then strike through the target direction.
		var k := clampf(_swing_t / config.swing_visual_seconds, 0.0, 1.0)
		var aim := _swing_dir.angle()
		var side := -1.0 if _swing_dir.x < 0.0 else 1.0
		angle = aim - side * lerpf(1.6, -0.15, ease(k, 0.35))
		length = 15.0
	else:
		# Resting on the shoulder, angled toward the side Rascal faces.
		angle = deg_to_rad(-150.0) if rascal.facing_left else deg_to_rad(-30.0)
	var hand := HAND + Vector2(-5.0 if rascal.facing_left else 5.0, 0.0) * (0.0 if _swing_t >= 0.0 else 1.0)
	var dir := Vector2.from_angle(angle)
	var tip := hand + dir * length
	draw_line(hand, tip, HANDLE_DARK, 3.0)
	draw_line(hand, tip, HANDLE, 1.6)
	var across := dir.orthogonal()
	var head := PackedVector2Array([
		tip + across * 6.0 - dir * 1.0,
		tip + across * 1.0 + dir * 2.0,
		tip - across * 6.0 - dir * 3.0,
		tip - across * 1.0 - dir * 1.5,
	])
	draw_colored_polygon(head, head_color)
	draw_polyline(head + PackedVector2Array([head[0]]), head_color.darkened(0.45), 1.0)
