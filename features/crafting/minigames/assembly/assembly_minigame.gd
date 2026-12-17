class_name AssemblyMinigame
extends CraftMinigame
## Assembly (BLACKSMITHING_DESIGN.md section 9.5): drive the handle home with a mallet-like
## hammer until the head is seated. The easiest step of the chain.
##
## Controls: hold the left mouse button (or Space) to wind the hammer back (it pulls back further
## the longer you hold, up to full), let go to swing it down onto the end of the handle. The blow
## lands at the end of the swing (swing_seconds), where the hammer was when you let go. There is
## no overcharge (Stalker, Dec 15: the same hammer as crush and press): holding at full costs
## nothing, but weak swings do much less (drive = charge ^ power_exponent). Use full blows to
## drive, and a lighter tap to finish exactly home.
##
## Every blow bends the handle a little (less as it goes home). Move the hammer sideways (mouse,
## or A and D) so it lands square on the top of the leaning handle: a square blow straightens it
## toward the centre, a full one most. Land beyond the top and the blow pushes it back past
## straight (overcorrected); land short of it and it leans further.
##
## The step ends by itself the moment the head is home (within the fit's tolerance). Precision
## is lost for driving past home, for a leaning handle and for any split. A handle that splits
## through is an F.
##
## Two fits, picked by the step's "fit" setting (AssemblyFit):
##   haft  pickaxe and hammer: the handle runs through the eye; its swell locks in the taper.
##   tang  shovel and chisel: the handle, with its ferrule, is driven down onto the tang.
##
## Grade rules (MINIGAME_INTERFACE.md): a worse hammer drives less per blow, its charge rises
## faster (finishing taps are harder to time) and its square window is narrower; a Low workbench
## straightens less per blow. None of it lowers the best score.

signal blow_struck(info: Dictionary)

const CUES_DIR := "res://features/crafting/audio/cues/"

var cfg: AssemblyConfig
## How the head's material handles (Adamantite: double mass, deeper blows).
var handling := CraftHandling.new()
var fit: AssemblyFit
var fit_name: StringName = &"haft"
var hammer := CraftHammerCharge.new()

## 0 = the handle just started in, 1 = perfectly home. Above 1 is driven too far.
var seat: float = 0.0
## Lean of the handle in degrees (positive leans right).
var tilt: float = 0.0
## 0 to 1. At 1 the handle splits (F).
var split: float = 0.0
var blows: int = 0
var clean_blows: int = 0
## Seconds until the hammer can be raised again (counted from when a blow lands).
var recover: float = 0.0
## Share of the depth a full, square blow drives with this hammer.
var drive_full: float = 0.3
## Share of the lean a clean blow takes out on this workbench.
var straighten: float = 0.6
## Where the hammer is, in handle widths from the bench centre (positive is right).
var aim: float = 0.0
## Handle widths either side of the handle's top that still count as a square hit (wider with a
## better forge).
var square_tolerance: float = 0.08
## Square blows (within square_tolerance of the handle's top).
var square_blows: int = 0
## How far this hammer's head drifts side to side (hammer_sway_max_widths x its sway).
var hammer_drift: float = 0.0
var message: String = ""

var _message_time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _held_by_mouse: bool = false
var _vis_time: float = 0.0
var _impact: float = 0.0
var _last_offset: float = 0.0
var _last_aim: float = 0.0
var _drift_phase: float = 0.0
var _aim_keys: int = 0
var _keys_held := {}
## Where the handle pivots and how long it is on screen (set while drawing; the mouse uses them).
var _pivot := Vector2.ZERO
var _top_len: float = 200.0


# --- Contract ----------------------------------------------------------------------------------

func _start() -> void:
	# The painted sprites are drawn well below their painted size: sample their mipmaps.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cfg = context.config as AssemblyConfig
	if cfg == null:
		cfg = load("res://data/config/crafting/assembly.tres")
	CraftAudio.register_cues(CUES_DIR)
	_rng.seed = context.rng_seed
	fit_name = context.step.params.get("fit", cfg.default_fit) if context.step != null else cfg.default_fit
	if not cfg.fit_names().has(fit_name):
		fit_name = cfg.default_fit
	fit = cfg.fit(fit_name)
	var hammer_imp := context.implement(&"hammer")
	# The shared striking hammer (crush and press uses the same): no overcharge, weak swings do
	# much less, and the blow lands at the end of the swing.
	hammer.no_overcharge = true
	hammer.power_exponent = cfg.power_exponent
	hammer.swing_seconds = cfg.swing_seconds
	hammer.fill_seconds = hammer_imp.by_precision(cfg.charge_fill_seconds_best, cfg.charge_fill_seconds_worst)
	# The forge tier's room for error widens (or narrows) the square window.
	square_tolerance = hammer_imp.by_precision(fit.square_tolerance_widths, fit.square_tolerance_widths_worst) * context.tolerance()
	tilt = _random_bend(fit.start_bend_degrees)
	hammer_drift = cfg.hammer_sway_max_widths * hammer_imp.sway
	_drift_phase = _rng.randf() * TAU
	drive_full = hammer_imp.by_power(fit.seat_per_blow_best, fit.seat_per_blow_worst)
	# A heavier head takes more blows to drive home: each blow's push is shared by more mass.
	handling = context.handling()
	drive_full /= handling.mass
	var bench_role: StringName = context.step.station if context.step != null and context.step.station != &"" else &"workbench"
	straighten = context.implement(bench_role).by_precision(fit.straighten_best, fit.straighten_worst)
	set_score_weights(cfg.speed_weight, cfg.precision_weight)
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP


func _tick(dt: float) -> void:
	_vis_time += dt
	if _aim_keys != 0:
		set_aim(aim + _aim_keys * cfg.aim_keys_widths_per_second * dt)
	recover = maxf(0.0, recover - dt)
	var landed := hammer.tick(dt, _rng)
	if not landed.is_empty():
		strike(landed)
	_impact = maxf(0.0, _impact - dt * 4.0)
	if _message_time > 0.0:
		_message_time -= dt
		if _message_time <= 0.0:
			message = ""
	queue_redraw()


func _guide_lines() -> Array[String]:
	var lines: Array[String] = [
		"Hold the left mouse button (or Space) to wind the hammer back. Let go to swing it down onto the handle; the blow lands a moment later, where the hammer was when you let go.",
		"Hold until it is fully back (the bar fills) for a full blow. Holding longer costs nothing, but a weak swing drives much less: half a charge drives a quarter as far.",
		"Every blow bends the handle a little. Move the hammer (mouse, or A and D) over the top of the leaning handle so it lands square: that straightens it. Overshoot and it swings back past straight; fall short and it leans further. The bending eases off as it goes home.",
		"Let go early for a lighter tap: finish with one so the head stops exactly home (the white tick beside the bar). Driving past home splits the wood.",
		"The step ends by itself once the head is home.",
	]
	if fit_name == &"tang":
		lines.append("Tang fit: the handle is driven down onto the blade's spike until the ferrule meets the shoulder. Wood splits easily here, so keep the blows clean.")
	else:
		lines.append("Haft fit: the handle runs through the eye of the head and its swell locks in the taper.")
	return lines


# --- Actions (scripted players call these) ------------------------------------------------------

## Puts the hammer `widths` handle widths from the bench centre (positive is right).
func set_aim(widths: float) -> void:
	aim = clampf(widths, -cfg.aim_max_widths, cfg.aim_max_widths)


## Where the hammer head has drifted from where it is put right now, in handle widths. 0 with
## the best hammer. The blow lands at the aim plus this (taken when the hammer is let go).
func drift_offset(at: float = -1.0) -> float:
	if hammer_drift <= 0.0 or cfg.hammer_sway_period_seconds <= 0.0:
		return 0.0
	var t := elapsed() if at < 0.0 else at
	return sin(TAU * t / cfg.hammer_sway_period_seconds + _drift_phase) * hammer_drift


## Where the top of the leaning handle is, in handle widths from the bench centre: where a square
## blow has to land.
func handle_top() -> float:
	return tilt / maxf(fit.tilt_degrees_per_offset, 0.001)

## Starts winding the hammer back. False if it cannot be raised now (still swinging or just
## landed).
func hold_hammer() -> bool:
	if not accepting_input() or recover > 0.0 or hammer.busy():
		return false
	hammer.hold()
	return true


## Lets go of the hammer: it swings down and the blow lands swing_seconds later, where the hammer
## is now. Returns the swing ({charge, in_sweet, power, aim}; {} if nothing was held). The blow's
## info comes with blow_struck when it lands.
func release_hammer() -> Dictionary:
	if not hammer.charging:
		return {}
	if not accepting_input():
		hammer.cancel()
		return {}
	if not spend_stamina_for(cfg.blow_stamina_action):
		hammer.cancel()
		_say("Too tired to swing. Wait a moment for stamina to return.")
		return {}
	var r := hammer.release()
	# The aim, with the head's drift, is locked as the hammer comes down (the dictionary is the
	# blow in flight).
	r["aim"] = aim
	r["shake"] = Vector2(drift_offset(), 0.0)
	r["paid"] = true
	if not hammer.swinging:
		return strike(r)
	return r


## Applies one blow ({charge, in_sweet, power, shake}, and from a swing also aim and paid): what
## lands at the end of the swing. Tests call it directly.
func strike(r: Dictionary) -> Dictionary:
	if r.is_empty() or not accepting_input():
		return {}
	if not r.get("paid", false) and not spend_stamina_for(cfg.blow_stamina_action):
		_say("Too tired to swing. Wait a moment for stamina to return.")
		return {}
	var offset: float = (r.get("shake", Vector2.ZERO) as Vector2).x
	var at: float = r.get("aim", aim)
	# Where the hammer lands against the top of the leaning handle.
	var miss: float = at + offset - handle_top()
	var beyond := signf(miss) * maxf(0.0, absf(miss) - square_tolerance)
	var square := is_zero_approx(beyond)
	var glance := clampf(absf(beyond) / maxf(fit.glance_widths, 0.001), 0.0, 1.0)
	var power: float = r.power
	var drive: float = drive_full * power * (1.0 - glance * cfg.glance_drive_loss)
	var before := _overshoot_beyond_tolerance()
	var seat_before := seat
	var overcorrected := false
	seat += drive
	var added_split := 0.0
	if square:
		square_blows += 1
		# A square blow straightens in proportion to its power: a full one by `straighten`.
		tilt *= 1.0 - straighten * power
		if r.in_sweet:
			clean_blows += 1
	else:
		# Off square: the blow pushes the top away from the side it hit.
		var tilt_before := tilt
		tilt -= beyond * fit.push_degrees_per_width
		overcorrected = signf(tilt) != signf(tilt_before) and absf(tilt) > fit.tilt_tolerance_degrees * 0.5
	# Every blow bends the handle a little more, less as it goes home.
	tilt += _random_bend(fit.bend_per_blow_degrees * (1.0 - fit.bend_fade_with_seat * clampf(seat_before, 0.0, 1.0)))
	added_split += (_overshoot_beyond_tolerance() - before) * fit.split_per_overshoot
	split = clampf(split + added_split, 0.0, 1.0)
	blows += 1
	recover = cfg.recover_seconds
	_impact = 1.0
	_last_offset = offset
	_last_aim = at
	play_impact(&"craft_assemble_hit")
	wear_action(&"hammer")
	var info := {"charge": r.charge, "in_sweet": r.in_sweet, "power": power, "offset": offset,
		"drive": drive, "seat": seat, "tilt": tilt, "split": split, "square": square, "miss": miss,
		"overcorrected": overcorrected}
	if not square:
		_say("Overcorrected: it swung back past straight." if overcorrected else "Off square: the blow pushed the handle over.")
	elif not r.in_sweet:
		_say("A light tap." if power < 0.5 else "Not quite a full blow.")
	blow_struck.emit(info)
	if split >= 1.0:
		fail(&"split", fit.split_text)
	elif seat >= 1.0 - fit.seat_tolerance:
		_finish_seated()
	return info


# --- Scoring -------------------------------------------------------------------------------------

## Precision if the step ended now.
func precision_now() -> float:
	var loss := seat_penalty() * fit.overshoot_weight + tilt_penalty() * fit.tilt_weight \
			+ split * fit.split_precision_weight
	return clampf(1.0 - loss, 0.0, 1.0)


## 0 (home) to 1 (driven overshoot_for_zero past home).
func seat_penalty() -> float:
	var span := maxf(0.001, fit.overshoot_for_zero - fit.seat_tolerance)
	return clampf(_overshoot_beyond_tolerance() / span, 0.0, 1.0)


## 0 (straight) to 1 (leaning tilt_for_zero_degrees).
func tilt_penalty() -> float:
	var span := maxf(0.001, fit.tilt_for_zero_degrees - fit.tilt_tolerance_degrees)
	return clampf((absf(tilt) - fit.tilt_tolerance_degrees) / span, 0.0, 1.0)


## Share of the depth still to drive (0 once home or past it).
func remaining() -> float:
	return maxf(0.0, 1.0 - seat)


## Charge that would drive exactly `depth` with a square blow (1, a full charge, at most).
func charge_for(depth: float) -> float:
	var power := clampf(depth / maxf(0.0001, drive_full), 0.0, 1.0)
	if power >= 1.0:
		return 1.0
	return hammer.charge_for_power(power)


func _overshoot_beyond_tolerance() -> float:
	return maxf(0.0, seat - 1.0 - fit.seat_tolerance)


func _finish_seated() -> void:
	var over_pct := roundi(maxf(0.0, seat - 1.0) * 100.0)
	if over_pct > 0:
		add_note("Driven %d%% past home." % over_pct)
	else:
		add_note("Seated home.")
	add_note("Handle lean: %.1f degrees." % absf(tilt))
	if split > 0.0:
		add_note("Split in the handle: %d%%." % roundi(split * 100.0))
	add_note("Blows: %d, %d of them clean, %d square on the handle." % [blows, clean_blows, square_blows])
	play_sound(&"craft_assemble")
	complete(precision_now())


func _say(text: String) -> void:
	message = text
	_message_time = 2.0


## A random bend up to `degrees` either way (at least half of it), from the step's seed.
func _random_bend(degrees: float) -> float:
	if degrees <= 0.0:
		return 0.0
	var sign := -1.0 if _rng.randf() < 0.5 else 1.0
	return sign * degrees * _rng.randf_range(0.5, 1.0)


# --- Input ----------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and accepting_input():
		set_aim(_widths_at_x(event.position.x))
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if hold_hammer():
				_held_by_mouse = true
		elif _held_by_mouse:
			_held_by_mouse = false
			release_hammer()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if key in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
			_keys_held[key] = event.pressed
			_aim_keys = (1 if _keys_held.get(KEY_D, false) or _keys_held.get(KEY_RIGHT, false) else 0) \
					- (1 if _keys_held.get(KEY_A, false) or _keys_held.get(KEY_LEFT, false) else 0)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and (event.physical_keycode == KEY_SPACE or event.keycode == KEY_SPACE) and not event.echo:
		if event.pressed:
			if hold_hammer():
				_held_by_mouse = false
		elif hammer.charging and not _held_by_mouse:
			release_hammer()
		get_viewport().set_input_as_handled()


# --- Drawing (placeholder art) ---------------------------------------------------------------------

const WOOD := Color(0.62, 0.45, 0.27)
const WOOD_DARK := Color(0.42, 0.29, 0.16)
const STEEL := Color(0.58, 0.6, 0.66)
const STEEL_DARK := Color(0.34, 0.36, 0.41)
const BENCH := Color(0.36, 0.26, 0.17)
const SWEET := Color(0.35, 0.78, 0.4)


func _draw() -> void:
	if fit == null:
		return
	var font := MinigameArt.font()
	var w := size.x
	var h := size.y
	var cx := w * 0.42
	var bench_y := h * 0.78
	var gap := 50.0 if fit_name != &"tang" else 0.0
	if not _draw_backdrop_art(bench_y):
		MinigameArt.draw_backdrop(self, Rect2(Vector2.ZERO, size), Color(0.09, 0.085, 0.1))
		# Workbench top.
		# The haft fit hangs the handle down through a hole in the bench.
		for side in [-1.0, 1.0]:
			var x0: float = cx + gap * 0.5 if side > 0.0 else cx - 330.0
			var width := 330.0 - gap * 0.5
			draw_rect(Rect2(x0, bench_y, width, 26), BENCH)
			draw_rect(Rect2(x0, bench_y + 26, width, 10), BENCH.darkened(0.3))
	elif gap > 0.0:
		# The hole through the painted bench top that the handle hangs down through.
		draw_rect(Rect2(cx - gap * 0.4, bench_y, gap * 0.8, 24.0), Color(0.05, 0.04, 0.04, 0.75))
	var travel := 90.0
	var top: Vector2
	if fit_name == &"tang":
		top = _draw_tang(cx, bench_y, travel)
	else:
		top = _draw_haft(cx, bench_y, travel)
	_draw_hammer(top)
	_draw_charge_bar(Vector2(w * 0.78, h * 0.18), Vector2(46, h * 0.56), font)
	_draw_gauges(Vector2(w * 0.86, h * 0.18), font)
	var title := "Assembly: %s" % fit.display_name
	draw_string(font, Vector2(24, 36), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, CraftUi.TEXT)
	draw_string(font, Vector2(24, 62), fit.blurb, HORIZONTAL_ALIGNMENT_LEFT, w * 0.68, 14, CraftUi.MUTED)
	draw_string(font, Vector2(24, h - 24), "Move the mouse (or A / D) to put the hammer over the handle's top. Hold the left button to wind it back, let go to swing: full for a full blow, early for a tap.", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, CraftUi.MUTED)
	if message != "":
		draw_string(font, Vector2(cx - 220, h * 0.14), message, HORIZONTAL_ALIGNMENT_CENTER, 440, 17, CraftUi.WARN)


## Morrie's painted assembly backdrop (candidate): cover the view with its bench top on the bench
## line, under a light wash so the readouts stay legible. False when the art is missing.
func _draw_backdrop_art(bench_y: float) -> bool:
	var back := AssemblyArt.tex("assembly_backdrop")
	if back == null:
		return false
	var ts := back.get_size()
	var k := maxf(size.x / ts.x, maxf(bench_y / AssemblyArt.BACKDROP_BENCH_Y, (size.y - bench_y) / (ts.y - AssemblyArt.BACKDROP_BENCH_Y)))
	var pos := Vector2((size.x - ts.x * k) * 0.5, bench_y - AssemblyArt.BACKDROP_BENCH_Y * k)
	draw_texture_rect(back, Rect2(pos, ts * k), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.085, 0.1, 0.55))
	return true


## Haft: the head lies across two bench blocks; the handle hangs down through its eye and its
## swell is driven into the eye. Returns where the handle's top end is.
func _draw_haft(cx: float, bench_y: float, travel: float) -> Vector2:
	var head_y := bench_y - 70.0
	# Bench blocks with a gap for the handle.
	var block := AssemblyArt.tex("haft_support_block")
	for bx in [cx - 150.0, cx + 40.0]:
		var br := Rect2(bx, head_y + 16, 110, bench_y - head_y - 16)
		if block != null:
			draw_texture_rect_region(block, br, AssemblyArt.BLOCK_REGION)
		else:
			draw_rect(br, BENCH.lightened(0.1))
	var lift := (1.0 - clampf(seat, 0.0, 1.3)) * travel
	var eye := Vector2(cx, head_y)
	# Handle: thin below the eye, swelling above it. Its swell shoulder sits `lift` above the eye.
	var handle_top := -(lift + 150.0)
	var frame := Transform2D(deg_to_rad(tilt), eye)
	var haft_art := _haft_texture()
	if haft_art != null:
		# Painted haft: grip end down, the tenon end up through the eye. The dark notch is the
		# swell's shoulder: it meets the seat mark when the handle is home.
		var trufula := haft_art != AssemblyArt.tex("wooden_haft_side")
		var src := AssemblyArt.TRUFULA_REGION if trufula else AssemblyArt.HAFT_REGION
		AssemblyArt.draw_bar(self, frame, haft_art, src, Vector2(0, -lift + 236.0), Vector2(0, handle_top), 34.0 if trufula else 26.0)
		draw_set_transform(eye, deg_to_rad(tilt), Vector2.ONE)
		draw_line(Vector2(-12, -lift - 14.0), Vector2(12, -lift - 14.0), Color(WOOD_DARK, 0.8), 2.0)
	else:
		draw_set_transform(eye, deg_to_rad(tilt), Vector2.ONE)
		draw_rect(Rect2(-10, -lift + 6, 20, 230), WOOD)
		draw_colored_polygon(PackedVector2Array([Vector2(-10, -lift + 6), Vector2(10, -lift + 6),
			Vector2(15, -lift - 30), Vector2(15, handle_top), Vector2(-15, handle_top), Vector2(-15, -lift - 30)]), WOOD)
	draw_line(Vector2(-15, handle_top), Vector2(15, handle_top), WOOD_DARK, 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_split(frame, handle_top, 1.0)
	# The head: Morrie's painted pick or hammer head with the handle through its eye, else a long,
	# slightly curved bar with points, the eye in the middle.
	var head_art := AssemblyArt.head_for(context.step.inputs if context.step else {})
	if head_art == AssemblyArt.tex("boughsteel_crescent_assembly_head"):
		var k := AssemblyArt.CRESCENT_SCALE
		draw_texture_rect(head_art, Rect2(eye - AssemblyArt.CRESCENT_EYE * k, head_art.get_size() * k), false)
	elif head_art != null:
		var k := AssemblyArt.HAMMER_HEAD_SCALE
		var foot := Vector2(cx, head_y + 16.0)
		draw_texture_rect(head_art, Rect2(foot - AssemblyArt.HAMMER_HEAD_FOOT * k, head_art.get_size() * k), false)
	else:
		var head := PackedVector2Array([Vector2(cx - 200, head_y + 14), Vector2(cx - 120, head_y - 4),
			Vector2(cx - 22, head_y - 14), Vector2(cx + 22, head_y - 14), Vector2(cx + 120, head_y - 4),
			Vector2(cx + 200, head_y + 14), Vector2(cx + 120, head_y + 8), Vector2(cx + 22, head_y + 16),
			Vector2(cx - 22, head_y + 16), Vector2(cx - 120, head_y + 8)])
		draw_colored_polygon(head, STEEL)
		draw_polyline(head + PackedVector2Array([head[0]]), STEEL_DARK, 2.0)
	# Seat mark: where the swell shoulder must reach.
	draw_line(Vector2(cx - 40, head_y - 14), Vector2(cx + 40, head_y - 14), Color(SWEET, 0.8), 2.0)
	_pivot = eye
	_top_len = -handle_top
	return eye + Vector2(0, handle_top).rotated(deg_to_rad(tilt))


## The handle the step fits: the carved Trufula haft (carving pack) or the painted wooden handle.
func _haft_texture() -> Texture2D:
	var inputs: Dictionary = context.step.inputs if context.step else {}
	if inputs.has(&"trufula_haft") and AssemblyArt.trufula_side() != null:
		return AssemblyArt.trufula_side()
	return AssemblyArt.tex("wooden_haft_side")


## A split running from `from_y` along the handle (local frame `frame`), `dir` 1 down, -1 up, as
## long as the split share says. Painted crack when there is art, else a line.
func _draw_split(frame: Transform2D, from_y: float, dir: float) -> void:
	if split <= 0.0:
		return
	var crack := AssemblyArt.tex("wood_split_overlay")
	var len := (130.0 if dir > 0.0 else 150.0) * split
	if crack != null:
		# Kept near its painted proportions (it reads as a thin line when squashed) and lifted a
		# little so the glowing edge shows against the dark handle.
		var w := minf(len * AssemblyArt.SPLIT_REGION.size.y / AssemblyArt.SPLIT_REGION.size.x, 36.0)
		AssemblyArt.draw_bar(self, frame, crack, AssemblyArt.SPLIT_REGION, Vector2(0, from_y), Vector2(3.0 * dir, from_y + dir * len), w, Color(1.35, 1.2, 1.1))
	else:
		draw_set_transform_matrix(frame)
		draw_line(Vector2(0, from_y), Vector2(3.0 * dir, from_y + dir * len), WOOD_DARK.darkened(0.5), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Tang: the blade stands in the vice, its tang pointing up; the handle with its ferrule is driven
## down onto the tang until the ferrule meets the shoulder. Returns where the handle's top end is.
func _draw_tang(cx: float, bench_y: float, travel: float) -> Vector2:
	# Vice jaws and the blade (a shovel blade, seen edge on as a plate).
	var base := AssemblyArt.tex("vice_screw_base")
	if base != null:
		var bw := 170.0
		var bh := bw * AssemblyArt.VICE_BASE_REGION.size.y / AssemblyArt.VICE_BASE_REGION.size.x
		draw_texture_rect_region(base, Rect2(cx - bw * 0.5, bench_y + 6.0 - bh, bw, bh), AssemblyArt.VICE_BASE_REGION)
	var jl := AssemblyArt.tex("vice_jaw_left")
	var jr := AssemblyArt.tex("vice_jaw_right")
	if jl != null and jr != null:
		draw_texture_rect_region(jl, Rect2(cx - 70, bench_y - 60, 40, 60), AssemblyArt.JAW_LEFT_REGION)
		draw_texture_rect_region(jr, Rect2(cx + 30, bench_y - 60, 40, 60), AssemblyArt.JAW_RIGHT_REGION)
	else:
		draw_rect(Rect2(cx - 70, bench_y - 60, 40, 60), STEEL_DARK)
		draw_rect(Rect2(cx + 30, bench_y - 60, 40, 60), STEEL_DARK)
	draw_rect(Rect2(cx - 28, bench_y - 110, 56, 110), STEEL)
	var shoulder := Vector2(cx, bench_y - 110)
	draw_line(shoulder + Vector2(-40, 0), shoulder + Vector2(40, 0), Color(SWEET, 0.8), 2.0)
	var lift := (1.0 - clampf(seat, 0.0, 1.3)) * travel
	var frame := Transform2D(deg_to_rad(tilt), shoulder)
	draw_set_transform(shoulder, deg_to_rad(tilt), Vector2.ONE)
	# The tang: a tapered spike (hidden in the handle once driven).
	draw_colored_polygon(PackedVector2Array([Vector2(-7, 0), Vector2(7, 0), Vector2(2, -80), Vector2(-2, -80)]), STEEL_DARK)
	# Handle with ferrule.
	var bottom := -lift
	var handle_top := bottom - 210.0
	var haft_art := _haft_texture()
	var ferrule := AssemblyArt.tex("ferrule_side")
	if haft_art != null:
		# Painted handle: grip end up, the end with the ferrule down on the tang.
		var trufula := haft_art != AssemblyArt.tex("wooden_haft_side")
		var src := AssemblyArt.TRUFULA_REGION if trufula else AssemblyArt.HAFT_REGION
		AssemblyArt.draw_bar(self, frame, haft_art, src, Vector2(0, handle_top), Vector2(0, bottom), 34.0 if trufula else 32.0)
		draw_set_transform(shoulder, deg_to_rad(tilt), Vector2.ONE)
	else:
		draw_rect(Rect2(-16, handle_top, 32, 210), WOOD)
	if ferrule != null:
		draw_texture_rect(ferrule, Rect2(-18, bottom - 22, 36, 22), false)
	else:
		draw_rect(Rect2(-18, bottom - 22, 36, 22), Color(0.72, 0.58, 0.32))
	draw_line(Vector2(-16, handle_top), Vector2(16, handle_top), WOOD_DARK, 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_split(frame, bottom - 22, -1.0)
	_pivot = shoulder
	_top_len = -handle_top
	return shoulder + Vector2(0, handle_top).rotated(deg_to_rad(tilt))


## The shared hammer (CraftHammerView), seen from the side like the bench: its face over where it
## is aimed (`aim`) on the arc of the handle's top, the hand off to the right. Holding the button
## pulls it up and back over the hand in proportion to the charge; after release it swings down
## onto the handle in swing_seconds and the blow lands at the end.
func _draw_hammer(top: Vector2) -> void:
	var at := aim + drift_offset()
	if hammer.swinging:
		var blow := hammer.blow_in_flight()
		at = float(blow.get("aim", aim)) + (blow.get("shake", Vector2.ZERO) as Vector2).x
	elif recover > 0.0:
		at = _last_aim + _last_offset
	# The hammer swings around the handle's pivot: aimed over a leaning handle it sits on the arc
	# above it and tilts with it, its face square to the line it would strike along.
	var angle := deg_to_rad(at * fit.tilt_degrees_per_offset)
	var face := _pivot + Vector2(0, -_top_len).rotated(angle)
	# Where a square blow must land: a faint guide line out along the handle's axis.
	draw_line(top + (top - _pivot).normalized() * 4.0, top + (top - _pivot).normalized() * 160.0, Color(1, 1, 1, 0.08), 2.0)
	# Resting on the handle just after a blow; otherwise hanging a little back, pulled back by the
	# charge, or on its way down.
	var pose := 0.0 if recover > 0.0 and not hammer.busy() else CraftHammerView.pose_for(hammer)
	var opts := {"tilt": angle * cfg.hammer_tilt_visual}
	if hammer.swinging:
		opts["trail"] = CraftHammerView.swing_start_pose(hammer)
	if not SharedHammerArt.draw(self, face, pose, cfg.hammer_length, opts):
		CraftHammerView.draw(self, face, pose, cfg.hammer_length, opts)
	# A small marker over the handle's top: green when the hammer would land square.
	var square := absf(aim + drift_offset() - handle_top()) <= square_tolerance
	draw_circle(top + Vector2(0, -6), 5.0, Color(SWEET, 0.9) if square else Color(CraftUi.WARN, 0.9))
	if _impact > 0.0 and not hammer.swinging:
		var hit := _pivot + Vector2(0, -_top_len).rotated(deg_to_rad((_last_aim + _last_offset) * fit.tilt_degrees_per_offset))
		var sparks := AssemblyArt.tex("seating_impact_sparks")
		if sparks != null:
			var ks := 0.35 + 0.15 * _impact
			draw_texture_rect(sparks, Rect2(hit - AssemblyArt.SPARKS_ORIGIN * ks, sparks.get_size() * ks), false, Color(1, 1, 1, _impact))
		else:
			draw_circle(hit, 18.0 * _impact, Color(1, 0.95, 0.7, 0.5 * _impact))


## Screen x of a hammer `widths` handle widths from the centre, matching how far the top of a
## handle leaning that much is drawn (so a hammer over the handle's top hits square).
func _x_at_widths(widths: float) -> float:
	return _pivot.x + _top_len * sin(deg_to_rad(widths * fit.tilt_degrees_per_offset))


## The reverse of _x_at_widths: handle widths for a screen x (the mouse).
func _widths_at_x(x: float) -> float:
	if fit == null or _top_len <= 0.0:
		return aim
	var s := clampf((x - _pivot.x) / _top_len, -1.0, 1.0)
	return rad_to_deg(asin(s)) / maxf(fit.tilt_degrees_per_offset, 0.001)


func _draw_charge_bar(origin: Vector2, bar: Vector2, font: Font) -> void:
	draw_string(font, origin + Vector2(-10, -12), "Charge", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, CraftUi.TEXT)
	draw_rect(Rect2(origin, bar), Color(0.16, 0.15, 0.19))
	# No sweet spot: it fills as the hammer winds back and turns green at full (a full blow).
	# Holding longer costs nothing.
	var c := hammer.charge
	var power := hammer.power_share(c)
	var col := SWEET if hammer.in_sweet() else Color(0.55, 0.53, 0.42).lerp(Color(0.85, 0.82, 0.6), power)
	draw_rect(Rect2(origin + Vector2(6, bar.y * (1.0 - c)), Vector2(bar.x - 12, bar.y * c)), col)
	draw_rect(Rect2(origin, bar), CraftUi.MUTED, false, 2.0)
	if hammer.charging:
		var label := "FULL" if hammer.in_sweet() else "power %d%%" % roundi(power * 100.0)
		draw_string(font, origin + Vector2(-20, bar.y + 20), label, HORIZONTAL_ALIGNMENT_CENTER, bar.x + 40, 14, SWEET if hammer.in_sweet() else CraftUi.MUTED)
	# Where a finishing tap would have to stop.
	var tap := charge_for(remaining())
	if remaining() > 0.0 and tap < 1.0:
		var y := origin.y + bar.y * (1.0 - tap)
		draw_line(Vector2(origin.x - 8, y), Vector2(origin.x, y), CraftUi.TEXT, 2.0)


func _draw_gauges(origin: Vector2, font: Font) -> void:
	var rows := [
		["Seated", clampf(seat, 0.0, 1.0), "%d%%" % roundi(seat * 100.0), CraftUi.GOOD],
		["Lean", tilt_penalty(), "%.1f°" % absf(tilt), CraftUi.WARN],
		["Split", split, "%d%%" % roundi(split * 100.0), Color(0.9, 0.4, 0.35)],
	]
	var y := origin.y
	for r in rows:
		draw_string(font, Vector2(origin.x, y), "%s  %s" % [r[0], r[2]], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, CraftUi.TEXT)
		draw_rect(Rect2(origin.x, y + 6, 150, 10), Color(0.16, 0.15, 0.19))
		draw_rect(Rect2(origin.x, y + 6, 150 * float(r[1]), 10), r[3])
		y += 44
	draw_string(font, Vector2(origin.x, y), "Fit so far: %d%%" % roundi(precision_now() * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, CraftUi.MUTED)
	draw_string(font, Vector2(origin.x, y + 22), "Blows: %d" % blows, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, CraftUi.MUTED)
