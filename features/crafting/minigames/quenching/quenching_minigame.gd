class_name QuenchingMinigame
extends CraftMinigame
## Quenching (BLACKSMITHING_DESIGN.md section 9.4): harden the forged head evenly, without
## cracking it, by cooling it in the right medium for the right time.
##
## Play: click the water bucket, the oil tank or open air. Hold the mouse button (or Space) to
## lower the head in. Keep it level by moving the mouse left or right against the tongs' tilt,
## and stir with small up-and-down strokes so no steam jacket forms. Release to lift it out once
## the hardness needle sits on the centre line of the green band.
##
## Grade never lowers the score. Worse tongs add a visible tilt sway to level out; a worse quench
## tank needs quicker stirring. Every number is in res://data/config/crafting/quenching.tres.
## Every player action is a public method (choose_medium, lower, move_hand, lift_out) so
## scripted players (QuenchingBots) drive it exactly as the mouse does.

enum Phase { CHOOSE, READY, IN, DONE }

const MEDIA: Array[StringName] = [&"water", &"oil", &"air"]
const MEDIUM_NAMES := {&"water": "Water bucket", &"oil": "Oil tank", &"air": "Open air"}
const CUE_DIR := "res://features/crafting/minigames/quenching/cues/"
## State key on the forge station: quenches left in the oil tank.
const OIL_STATE_KEY := &"quench_oil_left"

var cfg: QuenchingConfig
var phase: Phase = Phase.CHOOSE
var medium: StringName = &""

## Forge degrees. Falls while the head waits in the tongs; drawn on the thermometer.
var temperature: float = 0.0
## Temperature when the head went in.
var entry_temperature: float = 0.0
## True if it went in below the material's quench_min_temperature: it cannot harden properly.
var cold_entry: bool = false
## 0 (out) to 1 (fully in).
var depth: float = 0.0
## 0 to 100. The hardness gauge.
var hardness: float = 0.0
## 0 to stress_to_crack. The stress gauge.
var stress: float = 0.0
## 0 (none) to 1 (fully formed): steam that gathers round the head when it is not stirred.
var jacket: float = 0.0
## Current unevenness of the cooling (0 = perfectly even). Drives stress.
var unevenness: float = 0.0
## Degrees the head is tilted right now (the tongs' sway plus the player's correction).
var tilt: float = 0.0
## Where the mouse was when the head went in, and where it is now.
var anchor := Vector2.ZERO
var hand := Vector2.ZERO
## Stir strokes made so far, and minigame seconds since the last one.
var strokes: int = 0
var since_stroke: float = 0.0
## Seconds between strokes that keep the bath even (from the quench tank's grade).
var stroke_interval: float = 0.5
## Biggest tilt sway the tongs give, in degrees (0 with the best tongs).
var sway_amplitude: float = 0.0
## Quenches left in the oil tank (the station's lasting state).
var oil_left: int = 0
## Plain sentence shown above the scene.
var message: String = ""

var _sway_phase_a: float = 0.0
var _sway_phase_b: float = 0.0
var _stroke_dir: float = 0.0
var _stroke_travel: float = 0.0
var _stroke_counted: bool = false
var _band_chimed: bool = false
var _bubble_timer: float = 0.0
var _out_of_stamina: bool = false
var _hover: StringName = &""
var _fx_rng := RandomNumberGenerator.new()
## Cosmetic steam and bubble particles: {pos, vel, life, max_life, size, kind}.
var _particles: Array[Dictionary] = []
var _crack_flash: float = 0.0


# --- Contract -----------------------------------------------------------------------------------

func _start() -> void:
	cfg = context.config as QuenchingConfig
	if cfg == null:
		cfg = QuenchingConfig.new()
	CraftAudio.register_cues(CUE_DIR)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var rng := RandomNumberGenerator.new()
	rng.seed = context.rng_seed
	_sway_phase_a = rng.randf() * TAU
	_sway_phase_b = rng.randf() * TAU
	_fx_rng.seed = context.rng_seed + 1
	sway_amplitude = cfg.tilt_sway_degrees_max * context.sway(&"tongs")
	stroke_interval = 1.0 / maxf(context.implement(&"quench_tank").by_precision(cfg.stir_needed_per_second, cfg.stir_needed_per_second_worst_tank), 0.01)
	temperature = cfg.start_temperature
	tilt = drift_degrees_at(0.0)
	oil_left = cfg.oil_flask_quenches
	if context.station != null:
		oil_left = int(context.station.state.get(OIL_STATE_KEY, cfg.oil_flask_quenches))
	message = "Choose how to cool it: click the water bucket, the oil tank or open air."
	queue_redraw()


func _tick(dt: float) -> void:
	match phase:
		Phase.CHOOSE, Phase.READY:
			temperature = maxf(20.0, temperature - cfg.waiting_cool_per_second * dt)
			tilt = drift_degrees_at(elapsed())
		Phase.IN:
			_tick_in(dt)
	_tick_fx(dt)
	queue_redraw()


func _guide_lines() -> Array[String]:
	var c := cfg if cfg != null else QuenchingConfig.new()
	var lines: Array[String] = [
		"Click a medium: water bucket, oil tank or open air. Oil is right for Boughsteel tools.",
		"Hold the mouse button (or Space) to lower the head in. Release to lift it out.",
		"Lift out when the hardness needle is on the centre line: %d (green band %d to %d)." % [roundi(c.target_centre), roundi(c.target_min), roundi(c.target_max)],
		"Below %d it is too soft, above %d it is brittle: both are an F." % [roundi(c.acceptable_min), roundi(c.acceptable_max)],
		"Stir with small up-and-down strokes before the stir bar runs out, or a steam jacket forms.",
		"Keep the head level: move the mouse left or right against the tilt.",
		"Uneven cooling builds stress. A full stress gauge cracks the head.",
		"Water hardens three times as fast and builds stress far faster. Air never gets there for Boughsteel.",
	]
	if context != null and context.material != null:
		lines.append("Go in at %d degrees or hotter. The head cools while it waits." % roundi(context.material.value(&"quench_min_temperature", 800.0)))
	return lines


# --- Player actions (the mouse and scripted players both call these) ---------------------------

## Picks the cooling medium. Allowed until the head goes in. False if refused (oil tank empty
## and no flask to refill it).
func choose_medium(m: StringName) -> bool:
	if not accepting_input() or not (phase == Phase.CHOOSE or phase == Phase.READY) or not MEDIA.has(m):
		return false
	if m == &"oil" and oil_left <= 0 and consumable_count(cfg.oil_item) <= 0:
		message = "The oil tank is empty and there is no quenching oil to refill it."
		play_sound(&"quench_refused")
		return false
	medium = m
	phase = Phase.READY
	play_sound(&"quench_select")
	message = "Hold the mouse button (or Space) to lower it into the %s." % _medium_word(m)
	queue_redraw()
	return true


## Starts holding the head in the chosen medium. `at` is where the mouse is (stage pixels):
## moving it sideways from here levels the tilt, moving it up and down stirs.
func lower(at: Vector2 = Vector2.ZERO) -> bool:
	if not accepting_input() or phase != Phase.READY:
		return false
	if medium == &"oil":
		if oil_left <= 0:
			if not use_consumable(cfg.oil_item, 1):
				message = "The oil tank is empty and there is no quenching oil to refill it."
				return false
			oil_left = cfg.oil_flask_quenches
			add_note("Refilled the oil tank with a flask of quenching oil.")
		oil_left -= 1
		if context.station != null and not context.practice:
			context.station.state[OIL_STATE_KEY] = oil_left
	phase = Phase.IN
	anchor = at
	hand = at
	since_stroke = 0.0
	_stroke_dir = 0.0
	_stroke_travel = 0.0
	entry_temperature = temperature
	cold_entry = temperature < _min_temperature()
	play_sound(StringName("quench_enter_%s" % medium))
	message = "Stir with small up-and-down strokes, keep it level, and let go on the centre line."
	if cold_entry:
		message = "It went in below %d degrees: too cold to harden." % roundi(_min_temperature())
	queue_redraw()
	return true


## Moves the hand holding the tongs (stage pixels). Sideways levels the tilt; up and down stirs.
func move_hand(pos: Vector2) -> void:
	if not accepting_input() or phase != Phase.IN:
		return
	var dy := pos.y - hand.y
	hand = pos
	if is_zero_approx(dy):
		return
	var dir := signf(dy)
	if dir != _stroke_dir:
		_stroke_dir = dir
		_stroke_travel = 0.0
		_stroke_counted = false
	_stroke_travel += absf(dy)
	if not _stroke_counted and _stroke_travel >= cfg.stroke_min_pixels:
		_stroke_counted = true
		strokes += 1
		since_stroke = 0.0
		if medium != &"air":
			play_sound(&"quench_stir")


## Lifts the head out and ends the step.
func lift_out() -> void:
	if not accepting_input() or phase != Phase.IN:
		return
	phase = Phase.DONE
	play_sound(&"quench_lift")
	var h := roundi(hardness)
	add_note("Medium: %s%s." % [_medium_word(medium), " (the Guide's choice)" if _is_recommended(medium) else ""])
	add_note("Hardness at lift-out: %d (aim %d, green band %d to %d)." % [h, roundi(cfg.target_centre), roundi(cfg.target_min), roundi(cfg.target_max)])
	add_note("Stress: %d of %d." % [roundi(stress), roundi(cfg.stress_to_crack)])
	if medium == &"oil" and not context.practice:
		add_note("Oil left in the tank: %d of %d quenches." % [oil_left, cfg.oil_flask_quenches])
	if hardness < cfg.acceptable_min:
		var why := "Hardness %d is below %d: the head is too soft to hold an edge." % [h, roundi(cfg.acceptable_min)]
		if cold_entry:
			why = "It went in at %d degrees, below %d, so it could not harden." % [roundi(entry_temperature), roundi(_min_temperature())]
		elif medium == &"air":
			why = "Open air cools Boughsteel far too slowly to harden it."
		message = why
		fail(&"too_soft", why)
		return
	if hardness > cfg.acceptable_max:
		message = "Hardness %d is over %d: the head is brittle and would shatter." % [h, roundi(cfg.acceptable_max)]
		fail(&"too_hard", message)
		return
	var precision := final_precision()
	message = "Lifted out at hardness %d with stress %d." % [h, roundi(stress)]
	complete(precision)


# --- Read-outs (drawn on screen; scripted players read them too) --------------------------------

## The tongs' own tilt at minigame time `t`, before the player's correction. Always visible:
## it is how the head tilts when the mouse is not moved sideways.
func drift_degrees_at(t: float) -> float:
	if sway_amplitude <= 0.0:
		return 0.0
	var slow := sin(TAU * t / maxf(cfg.tilt_sway_cycle_seconds, 0.01) + _sway_phase_a)
	var quick := sin(TAU * t / maxf(cfg.tilt_wobble_cycle_seconds, 0.01) + _sway_phase_b)
	return sway_amplitude * ((1.0 - cfg.tilt_wobble_share) * slow + cfg.tilt_wobble_share * quick)


## Hardness gained per second right now (0 when out).
func hardening_per_second() -> float:
	if phase != Phase.IN:
		return 0.0
	var rate := cfg.hardness_per_second * cfg.hardening_rate(medium) * depth * (1.0 - cfg.jacket_hardening_slowdown * jacket)
	if cold_entry:
		rate *= cfg.cold_hardening_factor
	return rate


## Precision the step would get if lifted out now (0 to 1).
func final_precision() -> float:
	return clampf(cfg.hardness_score(hardness) - cfg.stress_penalty(stress), 0.0, 1.0)


## The medium the Guide recommends for this material (oil for Boughsteel).
func recommended_medium() -> StringName:
	if context.material != null and context.material.quench_medium != &"":
		return context.material.quench_medium
	return &"oil"


## Seconds left before the next stir stroke is due (negative when overdue).
func stroke_time_left() -> float:
	return stroke_interval - since_stroke


## A sensible place to grab the tongs: above the chosen vessel.
func hold_point() -> Vector2:
	var r := vessel_rect(medium if medium != &"" else &"oil")
	return Vector2(r.get_center().x, r.position.y - 40.0)


# --- Simulation ---------------------------------------------------------------------------------

func _tick_in(dt: float) -> void:
	depth = minf(1.0, depth + dt / maxf(cfg.lower_seconds, 0.001))
	since_stroke += dt
	if medium == &"air":
		jacket = 0.0
	else:
		jacket = clampf((since_stroke - stroke_interval) / maxf(cfg.jacket_build_seconds, 0.001), 0.0, 1.0)
	tilt = drift_degrees_at(elapsed()) + (hand.x - anchor.x) / maxf(cfg.pixels_per_degree, 0.001)
	var tilt_u := maxf(0.0, absf(tilt) - cfg.tilt_free_degrees) / maxf(cfg.tilt_full_unevenness_degrees, 0.001)
	unevenness = cfg.depth_unevenness * (1.0 - depth) + tilt_u + jacket
	stress += (cfg.shock_stress_per_second(medium) + cfg.stress_rate(medium) * cfg.uneven_stress_per_second * unevenness) * dt
	var before := hardness
	hardness = minf(100.0, hardness + hardening_per_second() * dt)
	temperature = lerpf(entry_temperature, 80.0 if medium != &"air" else entry_temperature - 200.0, clampf(hardness / cfg.acceptable_max, 0.0, 1.0))
	if not _band_chimed and before < cfg.target_min and hardness >= cfg.target_min:
		_band_chimed = true
		play_sound(&"quench_band")
	if not spend_stamina_for(&"quench_per_second", dt):
		if not _out_of_stamina:
			_out_of_stamina = true
			message = "Out of working stamina and mana: Rascal's arms are tiring."
	if medium != &"air":
		_bubble_timer -= dt
		if _bubble_timer <= 0.0:
			_bubble_timer = cfg.bubble_interval_seconds
			play_sound(&"quench_bubble")
	if stress >= cfg.stress_to_crack:
		stress = cfg.stress_to_crack
		phase = Phase.DONE
		_crack_flash = 1.0
		play_sound(&"quench_crack")
		message = "Ping! The head cracked: the cooling was too uneven."
		add_note("Medium: %s. Hardness when it cracked: %d." % [_medium_word(medium), roundi(hardness)])
		fail(&"cracked", "The head cracked from uneven cooling. Stir, keep it level and go fully in.")


func _min_temperature() -> float:
	return context.material.value(&"quench_min_temperature", 800.0) if context.material != null else 800.0


func _is_recommended(m: StringName) -> bool:
	return m == recommended_medium()


func _medium_word(m: StringName) -> String:
	match m:
		&"water": return "water"
		&"oil": return "oil"
		&"air": return "open air"
	return String(m)


# --- Input --------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var v := vessel_at(event.position)
		if v != _hover:
			_hover = v
			queue_redraw()
		if accepting_input() and phase == Phase.IN:
			move_hand(event.position)
		return
	if not accepting_input():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var v := vessel_at(event.position)
			if (phase == Phase.CHOOSE or phase == Phase.READY) and v != &"" and v != medium:
				choose_medium(v)
			elif phase == Phase.READY:
				lower(event.position)
			accept_event()
		elif phase == Phase.IN:
			lift_out()
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not accepting_input() or not (event is InputEventKey) or event.echo:
		return
	if event.physical_keycode != KEY_SPACE and event.keycode != KEY_SPACE:
		return
	if event.pressed and phase == Phase.READY:
		lower(get_local_mouse_position())
		get_viewport().set_input_as_handled()
	elif not event.pressed and phase == Phase.IN:
		lift_out()
		get_viewport().set_input_as_handled()


# --- Layout -------------------------------------------------------------------------------------

func _scene_width() -> float:
	return size.x * 0.68


func vessel_rect(m: StringName) -> Rect2:
	var w := _scene_width()
	var i := MEDIA.find(m)
	var vw := w * 0.22
	var gap := (w - 3.0 * vw) / 4.0
	var x := gap + i * (vw + gap)
	var top := size.y * 0.56
	return Rect2(x, top, vw, size.y * 0.34)


func vessel_at(pos: Vector2) -> StringName:
	for m in MEDIA:
		if vessel_rect(m).grow(8.0).has_point(pos):
			return m
	return &""


## Where the head is drawn: hanging in the middle, above its vessel, or in it.
func _head_centre() -> Vector2:
	if medium == &"":
		return Vector2(_scene_width() * 0.5, size.y * 0.4)
	var r := vessel_rect(medium)
	var above := Vector2(r.get_center().x, r.position.y - 46.0)
	var inside := Vector2(r.get_center().x, r.position.y + r.size.y * 0.42)
	var p := above.lerp(inside, depth)
	if phase == Phase.IN or phase == Phase.DONE:
		p.y += clampf((hand.y - anchor.y) * 0.35, -10.0, 10.0)
	return p


# --- Drawing (placeholder art) ------------------------------------------------------------------

func _tick_fx(dt: float) -> void:
	_crack_flash = maxf(0.0, _crack_flash - dt * 1.5)
	if phase == Phase.IN and medium != &"air":
		var r := vessel_rect(medium)
		var head := _head_centre()
		var heat := clampf((temperature - 80.0) / 800.0, 0.0, 1.0)
		var want := (6.0 if medium == &"water" else 3.0) * (0.3 + heat) * dt * 10.0
		while want > 0.0:
			if _fx_rng.randf() < want:
				_particles.append({"pos": Vector2(head.x + _fx_rng.randf_range(-50, 50), r.position.y + 4.0),
					"vel": Vector2(_fx_rng.randf_range(-12, 12), -_fx_rng.randf_range(30, 70)),
					"life": 0.0, "max_life": _fx_rng.randf_range(0.6, 1.2), "size": _fx_rng.randf_range(6, 14), "kind": 0})
			want -= 1.0
		if _fx_rng.randf() < dt * 14.0:
			_particles.append({"pos": head + Vector2(_fx_rng.randf_range(-45, 45), _fx_rng.randf_range(-6, 10)),
				"vel": Vector2(0, -_fx_rng.randf_range(40, 80)), "life": 0.0, "max_life": 0.4, "size": _fx_rng.randf_range(2, 4), "kind": 1})
	for p in _particles:
		p.life += dt
		p.pos += p.vel * dt
	_particles = _particles.filter(func(p: Dictionary) -> bool: return p.life < p.max_life)


func _draw() -> void:
	if context == null or cfg == null:
		return
	var font := get_theme_default_font()
	var sw := _scene_width()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.08, 0.09))
	# Forge glow on the back wall and a floor.
	draw_rect(Rect2(0, size.y * 0.9, sw, size.y * 0.1), Color(0.16, 0.13, 0.11))
	# The forge the head came from, glowing at the back.
	var forge := Rect2(sw * 0.82, size.y * 0.14, sw * 0.15, size.y * 0.3)
	draw_rect(forge, Color(0.28, 0.17, 0.13))
	for row in 6:
		var y := forge.position.y + row * forge.size.y / 6.0
		draw_line(Vector2(forge.position.x, y), Vector2(forge.end.x, y), Color(0.18, 0.1, 0.08), 2.0)
	var mouth := Rect2(forge.position.x + forge.size.x * 0.2, forge.position.y + forge.size.y * 0.45, forge.size.x * 0.6, forge.size.y * 0.3)
	draw_rect(mouth, Color(1.0, 0.45, 0.1))
	draw_circle(mouth.get_center(), forge.size.x * 0.5, Color(1.0, 0.45, 0.1, 0.07))
	draw_string(font, Vector2(18, 30), message, HORIZONTAL_ALIGNMENT_LEFT, sw - 30, 18, Color(0.95, 0.92, 0.85))
	var guide := "Guide: oil for %s. Aim for hardness %d." % [context.material.display_name if context.material else "this", roundi(cfg.target_centre)]
	draw_string(font, Vector2(18, 54), guide, HORIZONTAL_ALIGNMENT_LEFT, sw - 30, 14, Color(0.7, 0.72, 0.78))
	for m in MEDIA:
		_draw_vessel(m, font)
	_draw_head()
	_draw_level(font)
	for p in _particles:
		var a: float = 1.0 - p.life / p.max_life
		if p.kind == 0:
			draw_circle(p.pos, p.size * (1.0 + p.life), Color(0.9, 0.9, 0.95, 0.25 * a))
		else:
			draw_arc(p.pos, p.size, 0, TAU, 10, Color(0.85, 0.9, 1.0, 0.6 * a), 1.0)
	_draw_panel(font)
	if _crack_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.35 * _crack_flash))


func _draw_vessel(m: StringName, font: Font) -> void:
	var r := vessel_rect(m)
	var lit := (_hover == m and (phase == Phase.CHOOSE or phase == Phase.READY)) or medium == m
	var rim := Color(0.95, 0.85, 0.5) if lit else Color(0.45, 0.42, 0.4)
	match m:
		&"water":
			var pts := PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end - Vector2(r.size.x * 0.1, 0), Vector2(r.position.x + r.size.x * 0.1, r.end.y)])
			draw_colored_polygon(pts, Color(0.33, 0.24, 0.16))
			var liquid := PackedVector2Array([r.position + Vector2(r.size.x * 0.03, 14), r.position + Vector2(r.size.x * 0.97, 14), r.end - Vector2(r.size.x * 0.12, 6), Vector2(r.position.x + r.size.x * 0.12, r.end.y - 6)])
			draw_colored_polygon(liquid, Color(0.25, 0.5, 0.85, 0.85))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), rim, 3.0)
		&"oil":
			draw_rect(r, Color(0.22, 0.22, 0.24))
			draw_rect(Rect2(r.position + Vector2(6, 18), r.size - Vector2(12, 24)), Color(0.42, 0.3, 0.08, 0.95))
			draw_line(r.position + Vector2(10, 22), r.position + Vector2(r.size.x * 0.5, 22), Color(0.85, 0.7, 0.3, 0.5), 2.0)
			draw_rect(r, rim, false, 3.0)
			var tank := "%d of %d quenches left" % [oil_left, cfg.oil_flask_quenches] if not context.practice else "Practice: oil is free"
			draw_string(font, Vector2(r.position.x, r.end.y + 38), tank, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color(0.75, 0.7, 0.6))
		&"air":
			draw_line(Vector2(r.get_center().x, r.position.y + 20), Vector2(r.get_center().x, r.end.y), Color(0.4, 0.38, 0.36), 6.0)
			draw_line(Vector2(r.position.x + 20, r.end.y), Vector2(r.end.x - 20, r.end.y), Color(0.4, 0.38, 0.36), 6.0)
			for i in 3:
				var y := r.position.y + 40.0 + i * 28.0
				draw_line(Vector2(r.position.x + 10, y), Vector2(r.position.x + r.size.x * 0.35, y), Color(0.7, 0.8, 0.9, 0.4), 2.0)
			draw_rect(r, rim if lit else Color(0.3, 0.3, 0.3, 0.5), false, 2.0)
	var label := String(MEDIUM_NAMES[m])
	if _is_recommended(m):
		label += " (Guide)"
	draw_string(font, Vector2(r.position.x, r.end.y + 20), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 15, rim)


func _draw_head() -> void:
	var c := _head_centre()
	var angle := deg_to_rad(tilt)
	# Tongs: two arms from above, rotating with the tilt.
	var up := Vector2(0, -1).rotated(angle)
	var side := Vector2(1, 0).rotated(angle)
	var grip := c + up * 18.0
	var top := c + up * 110.0
	draw_line(grip - side * 6.0, top - side * 3.0, Color(0.55, 0.55, 0.58), 5.0)
	draw_line(grip + side * 6.0, top + side * 3.0, Color(0.48, 0.48, 0.5), 5.0)
	# The pick head: a curved bar with an eye in the middle.
	var pts := PackedVector2Array()
	for i in 13:
		var f := i / 12.0
		var x := lerpf(-62.0, 62.0, f)
		pts.append(Vector2(x, -10.0 + 14.0 * pow(absf(x) / 62.0, 2.0)))
	for i in 13:
		var f := 1.0 - i / 12.0
		var x := lerpf(-62.0, 62.0, f)
		var thick := lerpf(16.0, 6.0, absf(x) / 62.0)
		pts.append(Vector2(x, -10.0 + thick + 14.0 * pow(absf(x) / 62.0, 2.0)))
	var xf := Transform2D(angle, c)
	var col := _heat_colour(temperature)
	draw_colored_polygon(xf * pts, col)
	draw_polyline(xf * (pts + PackedVector2Array([pts[0]])), col.darkened(0.45), 2.0)
	draw_circle(xf * Vector2(0, -2), 4.0, Color(0.1, 0.08, 0.08))
	if jacket > 0.02:
		draw_circle(c, 74.0, Color(0.95, 0.95, 1.0, 0.28 * jacket))
		draw_arc(c, 74.0, 0, TAU, 32, Color(1, 1, 1, 0.5 * jacket), 2.0)
	if phase == Phase.DONE and stress >= cfg.stress_to_crack:
		draw_line(xf * Vector2(-8, -12), xf * Vector2(4, 0), Color.BLACK, 3.0)
		draw_line(xf * Vector2(4, 0), xf * Vector2(-2, 10), Color.BLACK, 3.0)


func _heat_colour(t: float) -> Color:
	var stops := [[80.0, Color(0.32, 0.32, 0.34)], [500.0, Color(0.45, 0.2, 0.15)], [700.0, Color(0.8, 0.18, 0.08)], [900.0, Color(1.0, 0.5, 0.1)], [1100.0, Color(1.0, 0.85, 0.35)]]
	if t <= stops[0][0]:
		return stops[0][1]
	for i in range(1, stops.size()):
		if t <= stops[i][0]:
			return (stops[i - 1][1] as Color).lerp(stops[i][1], (t - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0]))
	return stops[-1][1]


## A spirit level: the bubble shows the head's tilt. Green middle = no harm.
func _draw_level(font: Font) -> void:
	var sw := _scene_width()
	var r := Rect2(sw * 0.5 - 150, 74, 300, 22)
	draw_rect(r, Color(0.18, 0.2, 0.16))
	var free_w := cfg.tilt_free_degrees / 12.0 * r.size.x * 0.5
	draw_rect(Rect2(r.get_center().x - free_w, r.position.y, free_w * 2.0, r.size.y), Color(0.25, 0.55, 0.3, 0.8))
	var bx := r.get_center().x + clampf(tilt / 12.0, -1.0, 1.0) * (r.size.x * 0.5 - 10.0)
	var bad := absf(tilt) > cfg.tilt_free_degrees
	draw_circle(Vector2(bx, r.get_center().y), 9.0, Color(1.0, 0.55, 0.4) if bad else Color(0.85, 1.0, 0.75))
	draw_rect(r, Color(0.6, 0.6, 0.55), false, 2.0)
	var hint := "Level: %+.1f deg" % tilt
	if sway_amplitude > 0.0:
		hint += "   (tongs sway up to %.0f deg: move the mouse against it)" % sway_amplitude
	draw_string(font, Vector2(r.position.x - 80, r.end.y + 18), hint, HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 160, 13, Color(0.8, 0.8, 0.75))


func _draw_panel(font: Font) -> void:
	var x0 := _scene_width()
	var pw := size.x - x0
	draw_rect(Rect2(x0, 0, pw, size.y), Color(0.12, 0.11, 0.13))
	var gh := size.y * 0.58
	var gy := 70.0
	var col_w := pw / 3.0
	draw_string(font, Vector2(x0 + 12, 30), "Time %.1f s  (par %.0f s)" % [elapsed(), context.par_seconds], HORIZONTAL_ALIGNMENT_LEFT, pw - 20, 15, Color(0.85, 0.85, 0.9))
	# Thermometer.
	var tr := Rect2(x0 + col_w * 0.5 - 12, gy, 24, gh)
	_draw_gauge(tr, temperature / 1200.0, Color(0.95, 0.45, 0.15))
	var min_t := _min_temperature()
	_draw_mark(tr, min_t / 1200.0, Color(0.6, 0.8, 1.0), "%d" % roundi(min_t), font)
	draw_string(font, Vector2(tr.position.x - 40, tr.end.y + 20), "Heat %d" % roundi(temperature), HORIZONTAL_ALIGNMENT_CENTER, 104, 14, Color(0.9, 0.8, 0.7))
	# Hardness gauge with the acceptable range, the green band and the centre line.
	var hr := Rect2(x0 + col_w * 1.5 - 16, gy, 32, gh)
	draw_rect(hr, Color(0.06, 0.06, 0.07))
	_band(hr, cfg.acceptable_min, cfg.acceptable_max, Color(0.55, 0.5, 0.2, 0.45))
	_band(hr, cfg.target_min, cfg.target_max, Color(0.25, 0.64, 0.3, 0.8))
	var hf := clampf(hardness / 100.0, 0.0, 1.0)
	draw_rect(Rect2(hr.position.x + 10, hr.end.y - hr.size.y * hf, hr.size.x - 20, hr.size.y * hf), Color(0.9, 0.92, 0.98))
	draw_rect(hr, Color(0.5, 0.5, 0.55), false, 1.0)
	_draw_mark(hr, cfg.target_centre / 100.0, Color(1, 1, 1), "%d" % roundi(cfg.target_centre), font)
	draw_string(font, Vector2(hr.position.x - 40, hr.end.y + 20), "Hardness %d" % roundi(hardness), HORIZONTAL_ALIGNMENT_CENTER, 112, 14, Color(0.85, 0.95, 0.85))
	# Stress gauge.
	var sr := Rect2(x0 + col_w * 2.5 - 12, gy, 24, gh)
	_draw_gauge(sr, stress / cfg.stress_to_crack, Color(0.9, 0.25, 0.25).lerp(Color(1, 0.9, 0.3), 1.0 - stress / cfg.stress_to_crack))
	draw_string(font, Vector2(sr.position.x - 40, sr.end.y + 20), "Stress %d" % roundi(stress), HORIZONTAL_ALIGNMENT_CENTER, 104, 14, Color(1.0, 0.75, 0.7))
	# Stir bar: drains until the next stroke is due.
	var by := gy + gh + 48.0
	if medium != &"air":
		var bar := Rect2(x0 + 16, by, pw - 32, 16)
		draw_rect(bar, Color(0.06, 0.06, 0.07))
		var left := clampf(stroke_time_left() / stroke_interval, 0.0, 1.0) if phase == Phase.IN else 1.0
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), Color(0.4, 0.7, 1.0) if left > 0.0 else Color(1, 0.4, 0.3))
		draw_rect(bar, Color(0.5, 0.5, 0.55), false, 1.0)
		var stir_text := "Stir: a stroke every %.2f s" % stroke_interval
		if phase == Phase.IN and jacket > 0.0:
			stir_text = "Steam jacket! Stir now"
		draw_string(font, Vector2(bar.position.x, bar.end.y + 18), stir_text, HORIZONTAL_ALIGNMENT_LEFT, bar.size.x, 13, Color(0.8, 0.85, 0.95))
	# Score so far (not a grade).
	if phase == Phase.IN:
		var now := "If lifted now: precision %d%%" % roundi(final_precision() * 100.0)
		if hardness < cfg.acceptable_min:
			now = "Too soft to lift out yet (below %d)" % roundi(cfg.acceptable_min)
		elif hardness > cfg.acceptable_max:
			now = "Too hard: brittle above %d" % roundi(cfg.acceptable_max)
		draw_string(font, Vector2(x0 + 16, size.y - 18), now, HORIZONTAL_ALIGNMENT_LEFT, pw - 32, 13, Color(0.7, 0.75, 0.8))


func _draw_gauge(r: Rect2, fill: float, colour: Color, background := true) -> void:
	if background:
		draw_rect(r, Color(0.06, 0.06, 0.07))
	var f := clampf(fill, 0.0, 1.0)
	draw_rect(Rect2(r.position.x + 4, r.end.y - r.size.y * f, r.size.x - 8, r.size.y * f), colour)
	draw_rect(r, Color(0.5, 0.5, 0.55), false, 1.0)


func _band(r: Rect2, from: float, to: float, colour: Color) -> void:
	var y0 := r.end.y - r.size.y * to / 100.0
	var y1 := r.end.y - r.size.y * from / 100.0
	draw_rect(Rect2(r.position.x, y0, r.size.x, y1 - y0), colour)


func _draw_mark(r: Rect2, at: float, colour: Color, text: String, font: Font) -> void:
	var y := r.end.y - r.size.y * clampf(at, 0.0, 1.0)
	draw_line(Vector2(r.position.x - 6, y), Vector2(r.end.x + 6, y), colour, 2.0)
	draw_string(font, Vector2(r.end.x + 8, y + 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, colour)
