class_name CastingMinigame
extends CraftMinigame
## Casting (BLACKSMITHING_DESIGN.md section 9.2): pour the molten charge into the billet moulds,
## each to its line, before the metal freezes.
##
## Mouse: move to aim the crucible. Hold the left button and drag down to tip it (further down,
## faster pour); let go and it rights itself. Space sets the crucible down once every mould is
## past the 80% mark; it also ends by itself once every mould sits on or above its band.
##
## Implements (all only make clean play harder; none lowers the best score):
##   crucible  stream sway (drawn: the stream swings and brackets show its reach)
##   tongs     how quickly the crucible follows the mouse and the drag (the aim marker shows
##             where it is heading)
##   mould     how wide the "perfect" band around each line is (drawn on the mould)
##
## Every action is a public method (aim, set_tilt, release, finish) so scripted players drive
## the same simulation the mouse does. All timing runs on the dt handed to _tick().

const BENCH_SIZE := Vector2(1280.0, 620.0)
const CUE_DIR := "res://features/crafting/minigames/casting/cues/"
## Visual layout in bench pixels (play-affecting sizes are in CastingConfig).
const LIP_Y := 168.0
const MOULD_TOP_Y := 372.0
const MOULD_DEPTH := 132.0
const BENCH_TOP_Y := 520.0
const AIM_MIN_X := 150.0
const AIM_MAX_X := 1130.0

class Mould:
	var x: float = 0.0
	## 1.0 is the line.
	var fill: float = 0.0
	var reached_band: bool = false

var cfg: CastingConfig
var moulds: Array[Mould] = []
## Where the tongs are heading (the mouse) and where the crucible actually is, in bench pixels.
var aim_x: float = 640.0
var crucible_x: float = 640.0
## 0 upright to 1 fully tipped, and the tip the player is asking for.
var tilt: float = 0.0
var tilt_target: float = 0.0
## Metal still in the crucible, in moulds' worth.
var metal_left: float = 0.0
## Bookkeeping, in moulds' worth.
var poured: float = 0.0
var landed: float = 0.0
var splashed: float = 0.0
var missed: float = 0.0
var overflowed: float = 0.0
## Metal heat in degrees, from the material's pour_max down to pour_min (frozen).
var heat: float = 1400.0
var heat_max: float = 1400.0
var heat_min: float = 1250.0
var pour_started: bool = false
var chilling: bool = false
## Settled from the implements in _start().
var tolerance: float = 0.05
var sway_reach: float = 0.0
var aim_follow: float = 16.0
var tilt_follow: float = 10.0

var _settle: float = 0.0
var _glug_timer: float = 0.0
var _gripping: bool = false
var _grip_y: float = 0.0
var _message: String = ""
var _message_left: float = 0.0
var _tired: bool = false
var _seconds_chilling: float = 0.0
var _seconds_splashing: float = 0.0
## Cosmetic droplets only; they never touch the score.
var _drops: Array[Dictionary] = []
var _visual_rng := RandomNumberGenerator.new()
var _font: Font


func _start() -> void:
	cfg = context.config as CastingConfig
	if cfg == null:
		cfg = CastingConfig.new()
	CraftAudio.register_cues(CUE_DIR)
	set_score_weights(cfg.speed_weight, cfg.precision_weight)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_font = ThemeDB.fallback_font
	_visual_rng.seed = context.rng_seed

	tolerance = cfg.fill_tolerance(context.implement(&"mould"))
	sway_reach = cfg.stream_sway_max * context.sway(&"crucible")
	var tongs := context.implement(&"tongs")
	aim_follow = tongs.by_precision(cfg.aim_follow_best, cfg.aim_follow_worst)
	tilt_follow = tongs.by_power(cfg.tilt_follow_best, cfg.tilt_follow_worst)

	if context.material != null:
		heat_max = context.material.value(&"pour_max", 1400.0)
		heat_min = context.material.value(&"pour_min", 1250.0)
	heat = heat_max

	var count: int = maxi(1, int(context.step.params.get("moulds", 2)) if context.step != null else 2)
	var first := BENCH_SIZE.x * 0.5 - cfg.mould_spacing * (count - 1) * 0.5
	for i in count:
		var m := Mould.new()
		m.x = first + cfg.mould_spacing * i
		moulds.append(m)
	metal_left = count * (1.0 + cfg.spare_metal_share)
	# Start with the crucible to the left of the first mould, so the first move is a short one.
	crucible_x = clampf(moulds[0].x - cfg.mould_spacing * 0.5, AIM_MIN_X, AIM_MAX_X)
	aim_x = crucible_x
	queue_redraw()


func _guide_lines() -> Array[String]:
	var lines: Array[String] = [
		"Move the mouse to aim the crucible over a mould.",
		"Hold the left button and drag down to tip it: further down, faster pour. Let go to right it.",
		"Keep the flow gauge in its green band (%d%% to %d%%). Too fast splashes; a trickle chills the metal." % [roundi(cfg.ideal_flow_min * 100.0), roundi(cfg.ideal_flow_max * 100.0)],
		"Fill each mould to its white line. The green band around the line counts as perfect (±%.1f%%)." % (tolerance * 100.0),
		"Every mould must pass the red mark (%d%%) before the heat gauge reaches %d°, or the billets are lost." % [roundi(cfg.min_fill * 100.0), roundi(heat_min)],
		"Space sets the crucible down. It also stops by itself once every mould is on its band.",
	]
	if sway_reach > 0.05:
		lines.append("This crucible makes the stream sway up to %d px either way (the pale brackets). Steer against it." % roundi(sway_reach))
	return lines


# --- Player actions (the mouse and scripted players both use these) ---------------------------

## Points the tongs at a bench x position. The crucible follows at the tongs' speed.
func aim(x: float) -> void:
	if not accepting_input():
		return
	aim_x = clampf(x, AIM_MIN_X, AIM_MAX_X)


## Asks for a tilt from 0 (upright) to 1 (fully tipped). The crucible follows at the tongs' speed.
func set_tilt(target: float) -> void:
	if not accepting_input():
		return
	if target > 0.0 and tilt_target <= 0.0:
		play_sound(&"cast_grip")
	tilt_target = 0.0 if _tired else clampf(target, 0.0, 1.0)


## Lets the crucible right itself.
func release() -> void:
	set_tilt(0.0)


## Sets the crucible down and ends the step. Refused (false) while a mould is under min_fill.
func finish() -> bool:
	if not accepting_input():
		return false
	for m in moulds:
		if m.fill < cfg.min_fill:
			_say("Every mould needs at least %d%% before you can set the crucible down." % roundi(cfg.min_fill * 100.0))
			return false
	_complete_pour()
	return true


# --- Readouts (for drawing, the review and scripted players) ----------------------------------

## The tilt at which metal starts to flow for a given flow (0 to 1).
func tilt_for_flow(f: float) -> float:
	return cfg.pour_start_tilt + clampf(f, 0.0, 1.0) * (1.0 - cfg.pour_start_tilt)


## Flow (0 to 1) at a given tilt.
func flow_at(t: float) -> float:
	if t <= cfg.pour_start_tilt:
		return 0.0
	return clampf((t - cfg.pour_start_tilt) / (1.0 - cfg.pour_start_tilt), 0.0, 1.0)


func flow() -> float:
	return 0.0 if metal_left <= 0.0 else flow_at(tilt)


## The visible sway of the stream at minigame time `t` (bench pixels, + is right).
func sway_at(t: float) -> float:
	if sway_reach <= 0.0:
		return 0.0
	var p := maxf(cfg.stream_sway_period, 0.05)
	return sway_reach * (0.75 * sin(TAU * t / p) + 0.25 * sin(TAU * t * 3.0 / p + 1.3))


## Where the stream lands now, in bench x.
func stream_x() -> float:
	return crucible_x + sway_at(elapsed())


func stream_half_width(f: float) -> float:
	return cfg.stream_width_at_full_flow * 0.5 * (0.4 + 0.6 * f)


func mould_count() -> int:
	return moulds.size()


func mould_x(i: int) -> float:
	return moulds[i].x


func mould_fill(i: int) -> float:
	return moulds[i].fill


## Precision (0 to 1) if the step ended now.
func precision_now() -> float:
	var landed_share := landed / poured if poured > 0.0 else 0.0
	var line := 0.0
	for m in moulds:
		line += line_score(m.fill)
	line /= maxf(1.0, moulds.size())
	var total := cfg.landed_weight + cfg.fill_weight
	if total <= 0.0:
		return 0.0
	return (cfg.landed_weight * landed_share + cfg.fill_weight * line) / total


## How well one fill sits on its line: 1 inside the band, falling to 0 at fill_error_for_zero
## beyond it.
func line_score(fill: float) -> float:
	var err := absf(fill - 1.0)
	if err <= tolerance:
		return 1.0
	if cfg.fill_error_for_zero <= 0.0:
		return 0.0
	return clampf(1.0 - (err - tolerance) / cfg.fill_error_for_zero, 0.0, 1.0)


# --- Simulation -------------------------------------------------------------------------------

func _tick(dt: float) -> void:
	crucible_x += (aim_x - crucible_x) * (1.0 - exp(-aim_follow * dt))
	tilt += (tilt_target - tilt) * (1.0 - exp(-tilt_follow * dt))
	if tilt < 0.0005 and tilt_target <= 0.0:
		tilt = 0.0
	var f := flow()
	chilling = false
	if f > 0.0:
		_pour(f, dt)
	elif _tired and context.stamina.current > 1.0:
		_tired = false
	_cool(f, dt)
	_tick_drops(dt)
	if _message_left > 0.0:
		_message_left -= dt
	queue_redraw()
	if not running:
		return
	if heat <= heat_min:
		_end(&"froze", "The metal froze before the moulds were full.")
		return
	if metal_left <= 0.000001:
		_end(&"ran_out", "The crucible ran dry before the moulds were full.")
		return
	_check_settled(f, dt)


func _pour(f: float, dt: float) -> void:
	if not pour_started:
		pour_started = true
	if not spend_stamina_for(&"pour_per_second", dt):
		_tired = true
		tilt_target = 0.0
		_say("Your arms are spent: the crucible tips back until your stamina returns.")
	var amount := minf(f * cfg.pour_rate * dt, metal_left)
	metal_left -= amount
	poured += amount
	var sx := stream_x()
	var hw := stream_half_width(f)
	var splash_share := 0.0
	if f > cfg.ideal_flow_max and cfg.ideal_flow_max < 1.0:
		splash_share = cfg.splash_share_at_full_flow * (f - cfg.ideal_flow_max) / (1.0 - cfg.ideal_flow_max)
		_seconds_splashing += dt
	var in_moulds := 0.0
	for m in moulds:
		var share := _overlap(sx - hw, sx + hw, m.x - cfg.mould_mouth_width * 0.5, m.x + cfg.mould_mouth_width * 0.5) / (2.0 * hw)
		if share <= 0.0:
			continue
		in_moulds += share
		var into := amount * share * (1.0 - splash_share)
		splashed += amount * share * splash_share
		m.fill += into
		if m.fill > cfg.brim_fill:
			var over := m.fill - cfg.brim_fill
			m.fill = cfg.brim_fill
			overflowed += over
			into -= over
			_spawn_drops(Vector2(m.x + cfg.mould_mouth_width * 0.5, MOULD_TOP_Y), 1, dt * 30.0)
		landed += into
		if not m.reached_band and m.fill >= 1.0 - tolerance:
			m.reached_band = true
			play_sound(&"cast_tink")
	missed += amount * maxf(0.0, 1.0 - in_moulds)
	if in_moulds < 0.999:
		_spawn_drops(Vector2(sx, BENCH_TOP_Y), 1, dt * 40.0 * (1.0 - in_moulds))
		play_sound(&"cast_sizzle")
	if splash_share > 0.0:
		_spawn_drops(Vector2(sx, _landing_y(sx)), 2, dt * 80.0 * splash_share)
		play_sound(&"cast_splash")
	# Glugs come faster with more flow; the cue gets deeper as the stream thickens.
	_glug_timer -= dt
	if _glug_timer <= 0.0:
		_glug_timer = lerpf(cfg.glug_interval_slow, cfg.glug_interval_fast, f)
		if f < cfg.ideal_flow_min:
			play_sound(&"cast_pour_thin")
		elif f <= cfg.ideal_flow_max:
			play_sound(&"cast_pour")
		else:
			play_sound(&"cast_pour_heavy")


func _cool(f: float, dt: float) -> void:
	if not pour_started or cfg.freeze_seconds <= 0.0:
		return
	var rate := (heat_max - heat_min) / cfg.freeze_seconds
	if f > 0.0 and f < cfg.ideal_flow_min:
		chilling = true
		_seconds_chilling += dt
		rate *= cfg.chill_cooling_factor
	heat -= rate * dt


func _check_settled(f: float, dt: float) -> void:
	if f > 0.0 or tilt > cfg.pour_start_tilt:
		_settle = 0.0
		return
	for m in moulds:
		if m.fill < 1.0 - tolerance:
			_settle = 0.0
			return
	_settle += dt
	if _settle >= cfg.settle_seconds:
		_complete_pour()


## The metal froze or ran out: fine if every mould is past min_fill, otherwise an F.
func _end(reason: StringName, text: String) -> void:
	for m in moulds:
		if m.fill < cfg.min_fill:
			play_sound(&"cast_freeze")
			add_note("Fills: %s." % _fills_text())
			fail(reason, text)
			return
	_complete_pour()


func _complete_pour() -> void:
	if not running:
		return
	var p := precision_now()
	var landed_share := landed / poured if poured > 0.0 else 0.0
	add_note("Metal in the moulds: %d%% of what was poured." % roundi(landed_share * 100.0))
	add_note("Fills against the line: %s (perfect within ±%.1f%%)." % [_fills_text(), tolerance * 100.0])
	if splashed > 0.005:
		add_note("Splashed out by pouring too fast: %d%% of a mould." % roundi(splashed * 100.0))
	if missed > 0.005:
		add_note("Missed the moulds: %d%% of a mould." % roundi(missed * 100.0))
	if overflowed > 0.005:
		add_note("Overflowed: %d%% of a mould." % roundi(overflowed * 100.0))
	if _seconds_chilling > 0.05:
		add_note("Trickled (chilling the metal) for %.1f s." % _seconds_chilling)
	play_sound(&"cast_done")
	complete(p)


func _fills_text() -> String:
	var parts := PackedStringArray()
	for m in moulds:
		parts.append("%d%%" % roundi(m.fill * 100.0))
	return ", ".join(parts)


static func _overlap(a0: float, a1: float, b0: float, b1: float) -> float:
	return maxf(0.0, minf(a1, b1) - maxf(a0, b0))


func _say(text: String) -> void:
	_message = text
	_message_left = 3.0


# --- Input ------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not accepting_input():
		return
	if event is InputEventMouseMotion:
		var p := _to_bench(event.position)
		aim(p.x)
		if _gripping:
			set_tilt((p.y - _grip_y) / maxf(cfg.tilt_drag_px, 1.0))
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p := _to_bench(event.position)
		if event.pressed:
			_gripping = true
			# Grab where the drag is now, so pressing again continues from the current tilt.
			_grip_y = p.y - tilt * cfg.tilt_drag_px
			grab_focus()
		else:
			_gripping = false
			release()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if accepting_input() and CraftMinigame.is_space_press(event):
		finish()
		get_viewport().set_input_as_handled()


func _bench_scale() -> float:
	return maxf(0.01, minf(size.x / BENCH_SIZE.x, size.y / BENCH_SIZE.y))


func _bench_offset() -> Vector2:
	return (size - BENCH_SIZE * _bench_scale()) * 0.5


func _to_bench(local: Vector2) -> Vector2:
	return (local - _bench_offset()) / _bench_scale()


# --- Cosmetic droplets ------------------------------------------------------------------------

func _spawn_drops(at: Vector2, spread: int, expected: float) -> void:
	# `expected` droplets on average this tick; cosmetic only.
	var n := int(expected) + (1 if _visual_rng.randf() < fmod(expected, 1.0) else 0)
	for i in mini(n, 6):
		_drops.append({
			"pos": at + Vector2(_visual_rng.randf_range(-6, 6), -2),
			"vel": Vector2(_visual_rng.randf_range(-90.0, 90.0) * spread, _visual_rng.randf_range(-260.0, -90.0)),
			"life": _visual_rng.randf_range(0.35, 0.7),
		})
	if _drops.size() > 160:
		_drops = _drops.slice(_drops.size() - 160)


func _tick_drops(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for d in _drops:
		d.life -= dt
		if d.life <= 0.0:
			continue
		d.vel.y += 900.0 * dt
		d.pos += d.vel * dt
		keep.append(d)
	_drops = keep


# --- Drawing (placeholder art: plain shapes) --------------------------------------------------

const COL_WALL := Color(0.10, 0.09, 0.10)
const COL_BENCH := Color(0.33, 0.24, 0.16)
const COL_BENCH_EDGE := Color(0.45, 0.33, 0.22)
const COL_MOULD := Color(0.55, 0.50, 0.44)
const COL_MOULD_DARK := Color(0.30, 0.27, 0.24)
const COL_METAL := Color(1.0, 0.55, 0.12)
const COL_METAL_HOT := Color(1.0, 0.86, 0.45)
const COL_BAND := Color(0.25, 0.75, 0.35, 0.45)
const COL_LINE := Color(1, 1, 1, 0.95)
const COL_MIN := Color(0.85, 0.27, 0.25)
const COL_TEXT := Color(0.92, 0.90, 0.86)
const COL_DIM := Color(0.65, 0.63, 0.60)
const COL_SWAY := Color(0.75, 0.85, 1.0, 0.7)


func _draw() -> void:
	if cfg == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), COL_WALL)
	draw_set_transform(_bench_offset(), 0.0, Vector2.ONE * _bench_scale())
	draw_rect(Rect2(0, BENCH_TOP_Y, BENCH_SIZE.x, BENCH_SIZE.y - BENCH_TOP_Y), COL_BENCH)
	draw_rect(Rect2(0, BENCH_TOP_Y, BENCH_SIZE.x, 6), COL_BENCH_EDGE)
	for i in moulds.size():
		_draw_mould(i)
	if flow() > 0.0:
		_draw_stream()
	_draw_sway_brackets()
	_draw_crucible()
	for d in _drops:
		draw_circle(d.pos, 2.5, COL_METAL.lerp(COL_METAL_HOT, clampf(d.life, 0.0, 1.0)))
	_draw_flow_gauge()
	_draw_heat_gauge()
	_draw_text_panel()
	draw_set_transform(Vector2.ZERO)


func _landing_y(sx: float) -> float:
	for m in moulds:
		if absf(sx - m.x) <= cfg.mould_mouth_width * 0.5:
			return _surface_y(m)
	return BENCH_TOP_Y


func _surface_y(m: Mould) -> float:
	var bottom := MOULD_TOP_Y + MOULD_DEPTH
	return bottom - MOULD_DEPTH * clampf(m.fill / cfg.brim_fill, 0.0, 1.0)


func _fill_y(fill: float) -> float:
	return MOULD_TOP_Y + MOULD_DEPTH - MOULD_DEPTH * clampf(fill / cfg.brim_fill, 0.0, 1.0)


func _draw_mould(i: int) -> void:
	var m := moulds[i]
	var w := cfg.mould_mouth_width
	var outer := Rect2(m.x - w * 0.5 - 16, MOULD_TOP_Y - 4, w + 32, MOULD_DEPTH + 20)
	draw_rect(outer, COL_MOULD)
	draw_rect(Rect2(m.x - w * 0.5, MOULD_TOP_Y, w, MOULD_DEPTH), COL_MOULD_DARK)
	# The perfect band and the line.
	var band_top := _fill_y(1.0 + tolerance)
	var band_bottom := _fill_y(1.0 - tolerance)
	draw_rect(Rect2(m.x - w * 0.5 - 10, band_top, w + 20, band_bottom - band_top), COL_BAND)
	# Metal.
	var top := _surface_y(m)
	if m.fill > 0.0:
		var glow := COL_METAL.lerp(COL_METAL_HOT, clampf((heat - heat_min) / maxf(heat_max - heat_min, 1.0), 0.0, 1.0) * 0.6)
		draw_rect(Rect2(m.x - w * 0.5, top, w, MOULD_TOP_Y + MOULD_DEPTH - top), glow)
	draw_line(Vector2(m.x - w * 0.5 - 12, _fill_y(1.0)), Vector2(m.x + w * 0.5 + 12, _fill_y(1.0)), COL_LINE, 2.0)
	var min_y := _fill_y(cfg.min_fill)
	draw_line(Vector2(m.x - w * 0.5 - 12, min_y), Vector2(m.x - w * 0.5 + 4, min_y), COL_MIN, 3.0)
	draw_line(Vector2(m.x + w * 0.5 - 4, min_y), Vector2(m.x + w * 0.5 + 12, min_y), COL_MIN, 3.0)
	var label := "%d%%" % roundi(m.fill * 100.0)
	var colour := COL_TEXT
	if m.fill >= 1.0 - tolerance and m.fill <= 1.0 + tolerance:
		colour = Color(0.5, 1.0, 0.6)
	elif m.fill > 1.0 + tolerance:
		colour = Color(1.0, 0.65, 0.4)
	_text(Vector2(m.x, MOULD_TOP_Y + MOULD_DEPTH + 44), label, 20, colour, true)


func _draw_stream() -> void:
	var f := flow()
	var hw := stream_half_width(f)
	var sway := sway_at(elapsed())
	var sx := crucible_x + sway
	var end_y := _landing_y(sx)
	var points := PackedVector2Array()
	for k in 9:
		var t := k / 8.0
		# The sway grows along the fall, so the stream visibly swings from the lip.
		points.append(Vector2(crucible_x + sway * t * t, lerpf(LIP_Y, end_y, t)))
	draw_polyline(points, COL_METAL, hw * 2.0)
	draw_polyline(points, COL_METAL_HOT, maxf(1.5, hw * 0.7))
	draw_circle(Vector2(sx, end_y), hw * 1.1, COL_METAL_HOT)


func _draw_sway_brackets() -> void:
	if sway_reach <= 0.05:
		return
	# Pale brackets under the crucible show how far the stream can swing either way.
	var y := MOULD_TOP_Y - 26.0
	for side in [-1.0, 1.0]:
		var x: float = crucible_x + side * sway_reach
		draw_line(Vector2(x, y - 8), Vector2(x, y + 8), COL_SWAY, 2.0)
		draw_line(Vector2(x, y + 8), Vector2(x - side * 5.0, y + 8), COL_SWAY, 2.0)
	draw_line(Vector2(crucible_x - sway_reach, y), Vector2(crucible_x + sway_reach, y), Color(COL_SWAY, 0.25), 1.0)
	# Where the stream would land right now.
	draw_circle(Vector2(crucible_x + sway_at(elapsed()), y), 3.0, COL_SWAY)


func _draw_crucible() -> void:
	var lip := Vector2(crucible_x, LIP_Y)
	var angle := tilt * deg_to_rad(105.0)
	# Body hangs down-left of the lip and swings up as it tips; it pours over its right lip.
	var body := PackedVector2Array([Vector2(-70, 0), Vector2(0, 0), Vector2(-8, 70), Vector2(-62, 70)])
	var xf := Transform2D(angle, lip)
	var pts := PackedVector2Array()
	for p in body:
		pts.append(xf * p)
	draw_colored_polygon(pts, Color(0.62, 0.36, 0.26))
	pts.append(pts[0])
	draw_polyline(pts, Color(0.35, 0.18, 0.12), 3.0)
	# Molten surface inside, shown by how much is left.
	var share := clampf(metal_left / maxf(moulds.size() * (1.0 + cfg.spare_metal_share), 0.01), 0.0, 1.0)
	if share > 0.0:
		var depth := 64.0 * share
		var inner := PackedVector2Array([Vector2(-64 + (1.0 - share) * 4, 66 - depth), Vector2(-6 - (1.0 - share) * 6, 66 - depth), Vector2(-10, 66), Vector2(-60, 66)])
		var ipts := PackedVector2Array()
		for p in inner:
			ipts.append(xf * p)
		draw_colored_polygon(ipts, COL_METAL)
	# Tongs: two dark arms from the upper left to the crucible's waist.
	var grip := xf * Vector2(-66, 30)
	draw_line(grip, grip + Vector2(-120, -110), Color(0.22, 0.22, 0.25), 7.0)
	draw_line(grip + Vector2(0, 10), grip + Vector2(-112, -98), Color(0.32, 0.32, 0.36), 5.0)
	# Where the tongs are heading (the mouse): the crucible lags behind it with cruder tongs.
	var aim_tip := Vector2(aim_x, 92.0)
	draw_colored_polygon(PackedVector2Array([aim_tip, aim_tip + Vector2(-8, -12), aim_tip + Vector2(8, -12)]), Color(1, 1, 1, 0.55))
	draw_line(Vector2(crucible_x, 98), Vector2(crucible_x, 110), Color(1, 1, 1, 0.35), 2.0)


func _draw_flow_gauge() -> void:
	var r := Rect2(64, 150, 26, 300)
	draw_rect(r, Color(0.16, 0.15, 0.17))
	var band_y0 := r.end.y - r.size.y * cfg.ideal_flow_max
	var band_y1 := r.end.y - r.size.y * cfg.ideal_flow_min
	draw_rect(Rect2(r.position.x - 6, band_y0, r.size.x + 12, band_y1 - band_y0), COL_BAND)
	var f := flow()
	var col := COL_METAL
	if f > cfg.ideal_flow_max:
		col = Color(1.0, 0.35, 0.25)
	elif f > 0.0 and f < cfg.ideal_flow_min:
		col = Color(0.55, 0.75, 1.0)
	draw_rect(Rect2(r.position.x, r.end.y - r.size.y * f, r.size.x, r.size.y * f), col)
	var ty := r.end.y - r.size.y * flow_at(tilt_target)
	draw_line(Vector2(r.position.x - 10, ty), Vector2(r.end.x + 10, ty), Color(1, 1, 1, 0.8), 2.0)
	draw_rect(r, Color(0.5, 0.5, 0.5), false, 1.0)
	_text(Vector2(r.get_center().x, r.position.y - 14), "Flow", 16, COL_TEXT, true)
	var word := "steady"
	if f <= 0.0:
		word = ""
	elif f > cfg.ideal_flow_max:
		word = "splashing"
	elif f < cfg.ideal_flow_min:
		word = "trickle"
	_text(Vector2(r.get_center().x, r.end.y + 22), word, 15, col, true)


func _draw_heat_gauge() -> void:
	var r := Rect2(1190, 150, 26, 300)
	draw_rect(r, Color(0.16, 0.15, 0.17))
	var share := clampf((heat - heat_min) / maxf(heat_max - heat_min, 1.0), 0.0, 1.0)
	draw_rect(Rect2(r.position.x, r.end.y - r.size.y * share, r.size.x, r.size.y * share), COL_METAL.lerp(COL_METAL_HOT, share * 0.6))
	draw_rect(r, Color(0.5, 0.5, 0.5), false, 1.0)
	_text(Vector2(r.get_center().x, r.position.y - 14), "Heat", 16, COL_TEXT, true)
	_text(Vector2(r.get_center().x, r.end.y + 22), "%d°" % roundi(heat), 15, COL_TEXT, true)
	_text(Vector2(r.get_center().x, r.end.y + 42), "freezes %d°" % roundi(heat_min), 12, COL_DIM, true)
	if chilling:
		_text(Vector2(r.get_center().x, r.position.y - 36), "Chilling!", 15, Color(0.55, 0.75, 1.0), true)


func _draw_text_panel() -> void:
	var top := "Aim with the mouse. Hold the left button and drag down to pour. Fill each mould to its line."
	if not pour_started:
		top += "  The metal starts cooling at the first pour."
	_text(Vector2(BENCH_SIZE.x * 0.5, 26), top, 16, COL_TEXT, true)
	var landed_text := "%d%%" % roundi(landed * 100.0 / poured) if poured > 0.0 else "-"
	var status := "Time %.1f s (par %d s)   Speed so far %d%%   Metal landed in moulds %s   Left in crucible: %.1f moulds' worth" % [
		elapsed(), roundi(context.par_seconds), roundi(speed_score_now() * 100.0), landed_text, metal_left]
	_text(Vector2(BENCH_SIZE.x * 0.5, 50), status, 14, COL_DIM, true)
	var tools := PackedStringArray()
	for role: StringName in [&"tongs", &"crucible", &"mould"]:
		if context.implements.has(role):
			tools.append(context.implement(role).describe())
	_text(Vector2(BENCH_SIZE.x * 0.5, BENCH_SIZE.y - 18), "  ·  ".join(tools), 14, COL_DIM, true)
	if _message_left > 0.0 and _message != "":
		_text(Vector2(BENCH_SIZE.x * 0.5, 74), _message, 16, Color(1, 0.75, 0.55), true)


func _text(at: Vector2, text: String, font_size: int, colour: Color, centred: bool = false) -> void:
	if _font == null or text == "":
		return
	var x := at.x
	if centred:
		x -= _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5
	draw_string(_font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
