class_name EnemyActor
extends Node2D
## Enemy body. Holds the persistent Combatant (so HP and state survive disengagement), draws its
## four-way character sprite (CharacterSprites) with an HP bar (outside combat; in combat the small
## under-feet bars of CombatantFootBars), and plays reusable lunge / recoil / flash / fall
## feedback. Overworld behaviour (idle, notice, approach) is driven by CombatFeature.

var combatant: Combatant
## Overworld stun after disengagement (seconds left).
var stun_time := 0.0
## Shown above the head when the enemy notices Rascal.
var alert_time := 0.0
var highlighted := false
## FacingDir.DOWN / UP / LEFT / RIGHT (sprite char_<character>_<facing>).
var facing: int = FacingDir.DOWN:
	set(v):
		if v != facing:
			facing = v
			queue_redraw()
## Overworld sprint state (MP) and hunter shot timer (Milestone 2).
var stamina := EnemyStamina.new()
var sprinting := false
var shot_cooldown := 0.8
## Captive walking behind Rascal (drawn upright with bound hands).
var escorting := false
## Set by CombatantFootBars while this body fights: its HP, Mana and status show in the small bars
## under its feet (v05), so the overhead HP bar steps aside (no duplicate bars).
var underfoot := false

var _shown_hp := 0.0
var _flash := 0.0
## Clock for the incapacitated red pulse.
var _pulse_t := 0.0
## Incapacitated enemies stay upright and pulse red (Stalker, 2026-12-11: they can still attack).
const PULSE_COLOR := Color(0.95, 0.12, 0.1)
const PULSE_SPEED := 6.0
var _offset := Vector2.ZERO
var _tween: Tween
## Feet sit this far below the footprint centre, per tile of footprint.
const FEET_Y := 11.0
## Walk bob while the body moves (any cause: overworld walk, tactical path, escort).
var _bob := 0.0
var _bob_t := 0.0
var _last_pos := Vector2.INF


func _ready() -> void:
	add_to_group(&"hidden_when_unseen")
	add_to_group(&"combat_enemies")
	add_to_group(&"casts_shadow")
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
	var from := global_position
	var dir := facing
	for c in path:
		var target := footprint_centre(c)
		dir = FacingDir.from_vector(target - from, dir)
		_tween.tween_callback(set.bind(&"facing", dir))
		_tween.tween_property(self, "global_position", target, step)
		from = target
	return step * path.size()


func lunge(toward: Vector2, scale_time: float = 1.0) -> float:
	var d := (toward - global_position).normalized() * 10.0
	face_toward(toward)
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
	_pulse_t += delta
	var moving := _last_pos != Vector2.INF and global_position.distance_to(_last_pos) > 0.05
	_last_pos = global_position
	var lift := 0.0
	if moving and combatant and combatant.state != Combatant.State.DEAD:
		_bob_t += delta * (16.0 if sprinting else 11.0)
		lift = absf(sin(_bob_t)) * 2.0
	_bob = lerpf(_bob, lift, clampf(delta * 20.0, 0.0, 1.0))
	if combatant:
		# Smooth HP bar.
		_shown_hp = lerpf(_shown_hp, combatant.pool.get_hp(), minf(1.0, delta * 8.0))
	queue_redraw()


func _draw() -> void:
	if combatant == null:
		return
	var s := float(combatant.footprint)
	var col := Color.WHITE
	var down := combatant.state != Combatant.State.ACTIVE
	if combatant.state == Combatant.State.DEAD:
		col = Color(0.45, 0.45, 0.45)
	elif combatant.state == Combatant.State.INCAPACITATED:
		col = col.lerp(PULSE_COLOR, incapacitated_pulse() * 0.7)
	elif down and combatant.state != Combatant.State.CAPTURED:
		col = col.darkened(0.3)
	if combatant.is_frozen_solid():
		col = col * Color(0.62, 0.86, 1.15)
	elif combatant.statuses.severity(StatusCatalog.FREEZE) == StatusSet.Severity.STANDARD:
		col = col * Color(0.85, 0.95, 1.08)
	col = col.lerp(Color(4, 4, 4), _flash * 0.6)
	var o := _offset
	var feet := o + Vector2(0, FEET_Y * s)
	if highlighted:
		draw_set_transform(feet, 0.0, Vector2(1, 0.45))
		draw_arc(Vector2.ZERO, 14 * s, 0, TAU, 32, Color(1, 0.9, 0.4, 0.9), 2.0 / 0.45 * 0.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if combatant.state == Combatant.State.INCAPACITATED:
		var k := incapacitated_pulse()
		draw_circle(o + Vector2(0, -2 * s), (15 + 2 * k) * s, Color(PULSE_COLOR, 0.12 + 0.18 * k))
	var captured := combatant.state == Combatant.State.CAPTURED
	if combatant.state == Combatant.State.DEAD:
		CharacterSprites.draw_character(self, character_id(), FacingDir.DOWN, feet, col, true)
		draw_line(o + Vector2(-6, -6), o + Vector2(6, 6), Color(0.8, 0.1, 0.1), 2)
		draw_line(o + Vector2(6, -6), o + Vector2(-6, 6), Color(0.8, 0.1, 0.1), 2)
	else:
		if sprinting:
			var back := -FacingDir.to_vector(facing)
			var across := back.orthogonal()
			for i in 2:
				var a := o + Vector2(0, -4 * s) + back * 13.0 * s + across * (i * 5.0 - 2.5) * s
				draw_line(a, a + back * 6.0, Color(1, 1, 1, 0.5 - 0.1 * i), 1.5)
		CharacterSprites.draw_character(self, character_id(), facing, feet, col, false, _bob)
		if captured:
			_draw_rope(o + Vector2(0, -_bob), s)
	# HP bar outside combat (only once hurt, highlighted or carrying a status); in combat the
	# under-feet bars (CombatantFootBars) carry it.
	var w := 22.0 * s
	var top := -30.0 * s
	var has_status := not combatant.statuses.is_empty()
	if not underfoot and combatant.state != Combatant.State.CAPTURED and (combatant.pool.get_hp() < combatant.pool.get_max_hp() or highlighted or has_status):
		draw_rect(Rect2(-w / 2, top, w, 3), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-w / 2, top, w * clampf(_shown_hp / combatant.pool.get_max_hp(), 0, 1), 3), Color("d0453c"))
		if has_status:
			# Status buildup over the HP bar (frost light blue), icons just left of the bar.
			var entries := combatant.statuses.entries()
			UiStatusOverlay.draw_on(self, Rect2(-w / 2, top, w, 3), entries, _pulse_t, false)
			var isz := 8.0
			var x := -w / 2 - isz - 1.0
			for i in range(entries.size() - 1, -1, -1):
				UiStatusOverlay.draw_icon(self, Rect2(x, top + 1.5 - isz / 2, isz, isz), entries[i])
				x -= isz + 1.0
	if alert_time > 0.0:
		_draw_text(Vector2(-3, top - 4), "!", Color(1, 0.85, 0.2))
	if stun_time > 0.0:
		_draw_text(Vector2(-6, top - 4), "zz", Color(0.7, 0.8, 1.0))


## Cast-shadow source for the lighting feature (ActorShadowLayer). The fallen cast none.
func shadow_caster_info() -> Dictionary:
	if combatant == null or combatant.state == Combatant.State.DEAD:
		return {}
	var s := float(combatant.footprint)
	return CharacterSprites.shadow_caster_info(character_id(), facing, global_position + _offset + Vector2(0, FEET_Y * s))


## The four-way sprite set this enemy draws (char_<id>_<facing>).
func character_id() -> StringName:
	if combatant == null or combatant.def == null:
		return &"kobold_runt"
	if combatant.def.character_id != &"":
		return combatant.def.character_id
	return StringName("kobold_" + String(combatant.def.id))


## Turns to look at a world position (four-way). Positions almost on top of it change nothing.
func face_toward(world_pos: Vector2) -> void:
	var d := world_pos - global_position
	if d.length() > 1.0:
		facing = FacingDir.from_vector(d, facing)


## Captives: rope wound round the arms, with a lead trailing behind.
func _draw_rope(o: Vector2, s: float) -> void:
	var rope := Color("cbb27a")
	draw_line(o + Vector2(-8, -5) * s, o + Vector2(8, -3) * s, rope, 2)
	draw_line(o + Vector2(-8, -1) * s, o + Vector2(8, 1) * s, rope, 2)
	draw_line(o + Vector2(8, -1) * s, o + Vector2(12, 6) * s, rope, 1)


## 0..1 strength of the red pulse on an incapacitated enemy (0 when not incapacitated).
func incapacitated_pulse() -> float:
	if combatant == null or combatant.state != Combatant.State.INCAPACITATED:
		return 0.0
	return 0.35 + 0.65 * (0.5 + 0.5 * sin(_pulse_t * PULSE_SPEED))


func _draw_text(p: Vector2, t: String, c: Color) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color.BLACK)
	draw_string(font, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
