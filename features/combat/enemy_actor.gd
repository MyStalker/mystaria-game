class_name EnemyActor
extends Node2D
## Placeholder enemy body. Holds the persistent Combatant (so HP and state survive disengagement),
## draws a primitive kobold with an HP bar, and plays reusable lunge / recoil / flash / fall
## feedback. Overworld behaviour (idle, notice, approach) is driven by CombatFeature.

var combatant: Combatant
## Overworld stun after disengagement (seconds left).
var stun_time := 0.0
## Shown above the head when the enemy notices Rascal.
var alert_time := 0.0
var highlighted := false
var facing_left := false

var _shown_hp := 0.0
var _flash := 0.0
var _offset := Vector2.ZERO
var _tween: Tween


func _ready() -> void:
	add_to_group(&"hidden_when_unseen")
	add_to_group(&"combat_enemies")
	z_index = 2
	_shown_hp = combatant.pool.get_hp() if combatant else 0.0


func cell() -> Vector2i:
	return combatant.cell


## Places the body on its footprint centre.
func snap_to_cell() -> void:
	global_position = footprint_centre(combatant.cell)


func footprint_centre(c: Vector2i) -> Vector2:
	var fp := combatant.footprint
	return Grid.cell_to_world(c) + Vector2(fp - 1, fp - 1) * Grid.TILE_SIZE * 0.5


## Walks the tactical path. Returns the duration.
func animate_path(path: Array, tiles_per_second: float) -> float:
	_kill_tween()
	_tween = create_tween()
	var step := 1.0 / maxf(tiles_per_second, 0.1)
	for c in path:
		var target := footprint_centre(c)
		facing_left = target.x < global_position.x if absf(target.x - global_position.x) > 1.0 else facing_left
		_tween.tween_property(self, "global_position", target, step)
	return step * path.size()


func lunge(toward: Vector2, scale_time: float = 1.0) -> float:
	var d := (toward - global_position).normalized() * 10.0
	facing_left = toward.x < global_position.x
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(self, "_offset", d, 0.08 * scale_time)
	_tween.tween_property(self, "_offset", Vector2.ZERO, 0.12 * scale_time)
	return 0.2 * scale_time


func recoil(from: Vector2) -> void:
	_flash = 1.0
	var d := (global_position - from).normalized() * 6.0
	var t := create_tween()
	t.tween_property(self, "_offset", d, 0.06)
	t.tween_property(self, "_offset", Vector2.ZERO, 0.14)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()


func _process(delta: float) -> void:
	stun_time = maxf(0.0, stun_time - delta)
	alert_time = maxf(0.0, alert_time - delta)
	_flash = maxf(0.0, _flash - delta * 5.0)
	if combatant:
		# Smooth HP bar.
		_shown_hp = lerpf(_shown_hp, combatant.pool.get_hp(), minf(1.0, delta * 8.0))
	queue_redraw()


func _draw() -> void:
	if combatant == null:
		return
	var fp := combatant.footprint
	var s := float(fp)
	var col: Color = combatant.def.color if combatant.def else Color.GRAY
	var down := combatant.state != Combatant.State.ACTIVE
	if combatant.state == Combatant.State.DEAD:
		col = col.darkened(0.6)
	elif down:
		col = col.darkened(0.3)
	col = col.lerp(Color.WHITE, _flash)
	var o := _offset
	draw_set_transform(o, 0.0, Vector2(-1 if facing_left else 1, 1) * s)
	if highlighted:
		draw_arc(Vector2(0, 2), 14, 0, TAU, 24, Color(1, 0.9, 0.4, 0.9), 2.0)
	draw_circle(Vector2(0, 9), 9, Color(0, 0, 0, 0.3))
	if down:
		# Lying on the ground.
		draw_rect(Rect2(-10, 0, 20, 8), col)
		draw_circle(Vector2(10, 3), 5, col.lightened(0.1))
		if combatant.state == Combatant.State.DEAD:
			draw_line(Vector2(-6, -6), Vector2(6, 6), Color(0.8, 0.1, 0.1), 2)
			draw_line(Vector2(6, -6), Vector2(-6, 6), Color(0.8, 0.1, 0.1), 2)
	else:
		# Tail, body, head, snout, ears: a placeholder kobold.
		draw_line(Vector2(-5, 6), Vector2(-12, 9), col.darkened(0.2), 3)
		draw_rect(Rect2(-6, -2, 12, 11), col)
		draw_circle(Vector2(0, -6), 6, col.lightened(0.1))
		draw_rect(Rect2(3, -7, 5, 3), col.lightened(0.2))
		draw_line(Vector2(-3, -10), Vector2(-5, -15), col.darkened(0.1), 2)
		draw_line(Vector2(2, -10), Vector2(3, -15), col.darkened(0.1), 2)
		draw_circle(Vector2(3, -7), 1.2, Color.BLACK)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# HP bar (only once hurt or in combat context).
	var w := 22.0 * s
	var top := -20.0 * s
	if combatant.pool.get_hp() < combatant.pool.get_max_hp() or highlighted:
		draw_rect(Rect2(-w / 2, top, w, 3), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-w / 2, top, w * clampf(_shown_hp / combatant.pool.get_max_hp(), 0, 1), 3), Color("d0453c"))
	if alert_time > 0.0:
		_draw_text(Vector2(-3, top - 4), "!", Color(1, 0.85, 0.2))
	if stun_time > 0.0:
		_draw_text(Vector2(-6, top - 4), "zz", Color(0.7, 0.8, 1.0))


func _draw_text(p: Vector2, t: String, c: Color) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color.BLACK)
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
