class_name AlloyingMinigame
extends CraftMinigame
## Alloying (spec section 6): a short stage before smelting. Pour the ingredients into the mixing
## crucible in the right proportions, stir them until the charge is even, then tip it out as an
## alloy charge for the furnace. Both the proportions and the evenness make up precision.
##
##   Load   hold left click on an ingredient's bin to pour it in. The gauge on the right counts
##          only what has landed; grains still falling are drawn, so let go a little early.
##   Mix    hold left click in the crucible and move the mouse: the paddle blends what it passes
##          through. A heavy charge (Adamantite) drags the paddle: half speed, slow to get going.
##   Tip    Space (or the button) tips the charge out and ends the step.
##
## Which alloy is mixed comes from the step's `alloy` param, its ingredients and proportions from
## alloying.tres. All numbers: AlloyingConfig. Rules every minigame keeps:
## features/crafting/MINIGAME_INTERFACE.md.

const PANEL_WIDTH := 330.0

var cfg: AlloyingConfig
var mix: AlloyingMixDef
var bed: AlloyingBed
var handling: CraftHandling

## Target share of each ingredient.
var targets := PackedFloat32Array()
## Share either side of each target that counts as exact (furnace precision).
var ratio_tolerance: float = 0.03
## Evenness that counts as fully mixed (furnace precision).
var evenness_full: float = 0.95
## Evenness right now (updated every step).
var evenness_now: float = 1.0

## Ingredient being poured, or -1.
var pouring: int = -1
var _pour_acc: float = 0.0
var _load_cells_unpaid: float = 0.0
var poured := PackedInt32Array()

## Where the player's hand is, in crucible units (column, row; y up).
var hand := Vector2.ZERO
## The paddle: where it is, how fast it moves, and whether it is down in the charge.
var paddle := Vector2.ZERO
var paddle_vel := Vector2.ZERO
var stirring: bool = false
## The paddle's recent path through the charge, one point per cell travelled (newest last).
var wake: Array[Vector2] = []
## Cells of paddle travel through the charge, in total.
var stir_distance: float = 0.0
var _stir_unpaid: float = 0.0
var _level_owed: float = 0.0
## Seconds a warning stays up before the next hint replaces it.
var _message_hold: float = 0.0
var _sound_cooldown: float = 0.0

var message: String = ""

var _tip_button: Button
var _down_button: Button


func _start() -> void:
	cfg = context.config as AlloyingConfig
	CraftAudio.register_cues("res://features/crafting/minigames/alloying/cues/")
	mix = _find_mix()
	targets = mix.target_shares()
	var furnace := context.implement(context.step.station if context.step.station != &"" else &"furnace")
	ratio_tolerance = furnace.by_precision(cfg.ratio_tolerance_best, cfg.ratio_tolerance_worst)
	evenness_full = furnace.by_precision(cfg.evenness_full_best, cfg.evenness_full_worst)
	handling = context.handling()
	bed = AlloyingBed.new(cfg.bed_columns, cfg.bed_rows, mix.kinds(), cfg.repose_step, context.rng_seed)
	poured.resize(mix.kinds())
	hand = Vector2(cfg.bed_columns * 0.5, cfg.fill_rows * 0.5)
	paddle = hand
	set_score_weights(cfg.speed_weight, cfg.precision_weight)
	message = _hint()
	_build_buttons()


func _tick(dt: float) -> void:
	_sound_cooldown = maxf(_sound_cooldown - dt, 0.0)
	_step_pour(dt)
	bed.step(dt, cfg.fall_seconds)
	_step_paddle(dt)
	evenness_now = bed.evenness()
	_message_hold = maxf(_message_hold - dt, 0.0)
	if _message_hold <= 0.0:
		message = _hint()
	queue_redraw()


## What to do next, for the line at the top.
func _hint() -> String:
	if stirring:
		if mix_quality() >= 1.0:
			return "Fully mixed. Press Space to tip the charge out."
		return "Keep stirring through the whole charge until the evenness bar reaches its marker."
	if bed.filled() + bed.falling.size() < cfg.fill_cells() * cfg.min_fill_share or ratio_error() > ratio_tolerance:
		return "Hold left click on a bin to pour. Grains in the air are not on the gauge yet: let go a little early."
	if mix_quality() < 1.0:
		return "Loaded. Now hold left click in the crucible and move the mouse to stir."
	return "Fully mixed. Press Space to tip the charge out."


## Shows a warning for a few seconds instead of the usual hint.
func _warn(text: String) -> void:
	message = text
	_message_hold = cfg.warning_seconds


func _guide_lines() -> Array[String]:
	var lines: Array[String] = []
	var parts := PackedStringArray()
	for k in mix.kinds():
		parts.append("%s %d%%" % [mix.label(k), roundi(targets[k] * 100.0)])
	lines.append("%s: %s, each within %.1f points." % [mix.display_name, ", ".join(parts), ratio_tolerance * 100.0])
	lines.append("Hold left click on a bin to pour it. Grains still falling are not on the gauge yet: let go a little before the target.")
	lines.append("Too much of one? Pour more of the others to bring it back, up to the brim.")
	lines.append("Hold left click in the crucible and move to stir. Fully mixed at %d%% evenness." % roundi(evenness_full * 100.0))
	lines.append("Space tips the charge out. Put it down keeps it for later.")
	var heavy := handling.describe()
	if heavy != "":
		lines.append(heavy + " The paddle drags and keeps going when you change direction.")
	return lines


func _supports_suspend() -> bool:
	return true


func _save_state() -> Dictionary:
	return {"bed": bed.save_state(), "poured": Array(poured), "stir_distance": stir_distance}


func _restore_state(state: Dictionary) -> void:
	bed.restore_state(state.get("bed", {}))
	var p: Array = state.get("poured", [])
	for k in mini(p.size(), poured.size()):
		poured[k] = int(p[k])
	stir_distance = float(state.get("stir_distance", 0.0))
	evenness_now = bed.evenness()
	_warn("Back to the crucible. The charge is as you left it.")


# --- Actions (scripted players call these too) ------------------------------------------------------

## Starts pouring ingredient `kind` from its bin.
func start_pour(kind: int) -> void:
	if not accepting_input() or kind < 0 or kind >= mix.kinds():
		return
	if pouring != kind:
		_pour_acc = 0.0
	pouring = kind
	stirring = false


func stop_pour() -> void:
	pouring = -1


## Moves the hand (the mouse) to `at`, in crucible units.
func set_hand(at: Vector2) -> void:
	hand = Vector2(clampf(at.x, 0.0, cfg.bed_columns), clampf(at.y, 0.0, cfg.bed_rows))
	if not stirring:
		paddle = hand


## Puts the paddle down into the charge at the hand.
func start_stir() -> void:
	if not accepting_input():
		return
	stop_pour()
	stirring = true
	paddle = hand
	paddle_vel = Vector2.ZERO
	wake.clear()


func stop_stir() -> void:
	stirring = false
	wake.clear()
	paddle_vel = Vector2.ZERO


## Tips the charge out and ends the step. False (with a message) if there is too little in.
func finish() -> bool:
	if not accepting_input():
		return false
	bed.land_all()
	stop_pour()
	stop_stir()
	if bed.filled() < cfg.fill_cells() * cfg.min_fill_share:
		_warn("Not enough in the crucible yet: fill it to the line first.")
		return false
	var err := ratio_error()
	var even := bed.evenness()
	add_note("Proportions: %s (target %s)." % [_shares_text(bed.settled_shares()), _shares_text(targets)])
	add_note("Mixing: %d%% even (fully mixed at %d%%)." % [roundi(even * 100.0), roundi(evenness_full * 100.0)])
	var heavy := handling.describe()
	if heavy != "":
		add_note(heavy)
	if err >= cfg.fail_ratio_error:
		play_sound(&"alloy_spoil")
		fail(&"wrong_ratio", "The proportions were so far off that the charge would not take.")
		return true
	if even < cfg.fail_evenness:
		play_sound(&"alloy_spoil")
		fail(&"unmixed", "The charge went into the furnace in streaks, barely mixed.")
		return true
	play_sound(&"alloy_tip")
	complete(precision_now())
	return true


## Puts the unfinished charge down (an unfinished workpiece); nothing mixed so far is lost.
func put_down() -> void:
	if not accepting_input():
		return
	stop_pour()
	stop_stir()
	var fill := clampf(float(bed.filled()) / cfg.fill_cells(), 0.0, 1.0)
	var stage := "Loading" if fill < cfg.min_fill_share else "Mixing"
	suspend(stage, 0.5 * fill + 0.5 * mix_quality(), precision_now())


# --- Readouts -----------------------------------------------------------------------------------

## The largest gap between an ingredient's settled share and its target.
func ratio_error() -> float:
	var s := bed.settled_shares()
	var worst := 0.0
	for k in mix.kinds():
		worst = maxf(worst, absf(s[k] - targets[k]))
	return worst


## 0 to 1: the proportions part of precision.
func ratio_quality() -> float:
	if bed.filled() == 0:
		return 0.0
	var over := ratio_error() - ratio_tolerance
	if over <= 0.0:
		return 1.0
	return clampf(1.0 - over / maxf(cfg.ratio_zero_error - ratio_tolerance, 0.001), 0.0, 1.0)


## 0 to 1: the evenness part of precision.
func mix_quality() -> float:
	if bed.filled() == 0:
		return 0.0
	return clampf((evenness_now - cfg.evenness_zero) / maxf(evenness_full - cfg.evenness_zero, 0.001), 0.0, 1.0)


func precision_now() -> float:
	var w := clampf(cfg.ratio_share_of_precision, 0.0, 1.0)
	return w * ratio_quality() + (1.0 - w) * mix_quality()


## Cells the target asks for of ingredient `kind` in a charge up to the fill line.
func target_cells(kind: int) -> int:
	return roundi(cfg.fill_cells() * targets[kind])


## Settled plus falling cells of ingredient `kind`.
func cells_of(kind: int) -> float:
	return bed.totals()[kind] + bed.in_flight()[kind]


## Column the spout of ingredient `kind` pours at.
func spout_column(kind: int) -> float:
	var n := mix.kinds()
	var m := clampf(cfg.spout_margin_share, 0.0, 0.5)
	if n <= 1:
		return cfg.bed_columns * 0.5
	return cfg.bed_columns * (m + (1.0 - 2.0 * m) * float(kind) / (n - 1))


## Fastest the paddle can move through this charge, in cells per second.
func paddle_max_speed() -> float:
	return handling.scale_speed(cfg.paddle_max_speed)


# --- Simulation ---------------------------------------------------------------------------------

func _find_mix() -> AlloyingMixDef:
	var alloy: StringName = StringName(context.step.params.get("alloy", &""))
	var m := cfg.mix_for(alloy)
	if m == null and context.material != null:
		m = cfg.mix_for(context.material.id)
	if m == null and not cfg.mixes.is_empty():
		push_warning("Alloying: no mix '%s' in alloying.tres, using '%s'" % [alloy, cfg.mixes[0].alloy])
		m = cfg.mixes[0]
	return m


func _step_pour(dt: float) -> void:
	if pouring < 0:
		return
	# Tipping a scoop of heavy powder in is manipulation too: half speed for Adamantite.
	_pour_acc += handling.scale_speed(cfg.pour_cells_per_second) * dt
	while _pour_acc >= 1.0:
		if bed.filled() + bed.falling.size() >= cfg.capacity_cells():
			_warn("The crucible is full to the brim.")
			stop_pour()
			return
		if _load_cells_unpaid >= cfg.stamina_load_cells:
			if not spend_stamina_for(&"alloy_load"):
				_warn("Too tired to lift the bin. Wait a moment for your stamina.")
				stop_pour()
				return
			_load_cells_unpaid -= cfg.stamina_load_cells
		_pour_acc -= 1.0
		_load_cells_unpaid += 1.0
		var spread := cfg.stream_spread_columns
		bed.drop(pouring, spout_column(pouring) + bed.rng.randf_range(-spread, spread))
		poured[pouring] += 1
	if _sound_cooldown <= 0.0:
		play_sound(&"alloy_pour")
		_sound_cooldown = 0.25


func _step_paddle(dt: float) -> void:
	if not stirring:
		return
	var want := (hand - paddle) / maxf(cfg.paddle_follow_seconds, 0.001)
	want = want.limit_length(paddle_max_speed())
	paddle_vel = handling.steer(paddle_vel, want, cfg.paddle_accel, dt)
	var before := paddle
	paddle += paddle_vel * dt
	paddle = Vector2(clampf(paddle.x, 0.0, cfg.bed_columns), clampf(paddle.y, 0.0, cfg.bed_rows))
	if paddle != before + paddle_vel * dt:
		# Against the crucible wall: the paddle stops there.
		paddle_vel = (paddle - before) / dt
	var travel := paddle.distance_to(before)
	if travel <= 0.0:
		return
	# The wake keeps a point for every cell the paddle has moved, plus where it is now.
	if wake.is_empty() or paddle.distance_to(wake[wake.size() - 1]) >= 1.0:
		wake.append(paddle)
		while wake.size() > maxi(cfg.wake_length, 1):
			wake.remove_at(0)
	var path := wake.duplicate()
	path.append(paddle)
	var touched := bed.stir(path, cfg.paddle_radius, 1.0 - exp(-cfg.mix_per_cell * travel))
	if touched == 0:
		return
	_level_owed += travel * cfg.level_cells_per_cell
	if _level_owed >= 1.0:
		var r := cfg.paddle_radius
		bed.level(int(paddle.x - r), int(paddle.x + r), int(_level_owed))
		_level_owed -= floorf(_level_owed)
	stir_distance += travel
	_stir_unpaid += travel
	if _stir_unpaid >= cfg.stamina_stir_cells:
		_stir_unpaid -= cfg.stamina_stir_cells
		if not spend_stamina_for(&"alloy_stir"):
			_warn("Too tired to stir. Wait a moment for your stamina.")
			stop_stir()
			return
	if _sound_cooldown <= 0.0:
		play_impact(&"alloy_stir")
		_sound_cooldown = 0.3


func _shares_text(s: PackedFloat32Array) -> String:
	var parts := PackedStringArray()
	for k in mix.kinds():
		parts.append("%s %d%%" % [mix.label(k), roundi(s[k] * 100.0)])
	return ", ".join(parts)


# --- Input --------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not accepting_input():
		return
	if event is InputEventMouseMotion:
		set_hand(screen_to_bed(event.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		set_hand(screen_to_bed(event.position))
		if event.pressed:
			var bin := bin_at(event.position)
			if bin >= 0:
				start_pour(bin)
			elif crucible_rect().grow(12.0).has_point(event.position):
				start_stir()
		else:
			stop_pour()
			stop_stir()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if accepting_input() and CraftMinigame.is_space_press(event):
		finish()
		get_viewport().set_input_as_handled()


# --- Layout -------------------------------------------------------------------------------------

func _work_area() -> Rect2:
	return Rect2(Vector2(0, 70), Vector2(maxf(size.x - PANEL_WIDTH - 20.0, 400.0), maxf(size.y - 90.0, 300.0)))


func cell_size() -> float:
	var area := _work_area()
	return minf(area.size.x * 0.8 / cfg.bed_columns, area.size.y * 0.58 / cfg.bed_rows)


func crucible_rect() -> Rect2:
	var area := _work_area()
	var cs := cell_size()
	var w := cs * cfg.bed_columns
	var h := cs * cfg.bed_rows
	return Rect2(Vector2(area.position.x + (area.size.x - w) * 0.5, area.end.y - h - 20.0), Vector2(w, h))


func bin_rect(kind: int) -> Rect2:
	var cr := crucible_rect()
	var x := cr.position.x + spout_column(kind) * cell_size()
	var w := minf(150.0, cr.size.x / maxf(mix.kinds(), 1.0) - 16.0)
	return Rect2(Vector2(x - w * 0.5, cr.position.y - 150.0), Vector2(w, 84.0))


func bin_at(at: Vector2) -> int:
	for k in mix.kinds():
		if bin_rect(k).grow(6.0).has_point(at):
			return k
	return -1


func bed_to_screen(p: Vector2) -> Vector2:
	var cr := crucible_rect()
	var cs := cell_size()
	return Vector2(cr.position.x + p.x * cs, cr.end.y - p.y * cs)


func screen_to_bed(p: Vector2) -> Vector2:
	var cr := crucible_rect()
	var cs := cell_size()
	return Vector2((p.x - cr.position.x) / cs, (cr.end.y - p.y) / cs)


func _build_buttons() -> void:
	_tip_button = Button.new()
	_tip_button.text = "Tip out the charge (Space)"
	_tip_button.focus_mode = Control.FOCUS_NONE
	_tip_button.pressed.connect(finish)
	add_child(_tip_button)
	_down_button = Button.new()
	_down_button.text = "Put it down for later"
	_down_button.focus_mode = Control.FOCUS_NONE
	_down_button.pressed.connect(put_down)
	add_child(_down_button)
	_place_buttons()
	resized.connect(_place_buttons)


func _place_buttons() -> void:
	var x := size.x - PANEL_WIDTH
	_tip_button.position = Vector2(x, size.y - 104)
	_tip_button.size = Vector2(PANEL_WIDTH - 24, 40)
	_down_button.position = Vector2(x, size.y - 56)
	_down_button.size = Vector2(PANEL_WIDTH - 24, 36)


# --- Drawing (placeholder art) ------------------------------------------------------------------

func _draw() -> void:
	if bed == null:
		return
	var font := MinigameArt.font()
	MinigameArt.draw_backdrop(self, Rect2(Vector2.ZERO, size), Color(0.09, 0.08, 0.1))
	draw_string(font, Vector2(18, 26), message, HORIZONTAL_ALIGNMENT_LEFT, size.x - PANEL_WIDTH - 30, 17, Color(0.95, 0.92, 0.85))
	draw_string(font, Vector2(18, 48), "%s alloy: hold on a bin to pour, hold in the crucible to stir, Space to tip it out." % mix.display_name,
			HORIZONTAL_ALIGNMENT_LEFT, size.x - PANEL_WIDTH - 30, 13, Color(0.7, 0.72, 0.78))
	for k in mix.kinds():
		_draw_bin(k, font)
	_draw_crucible()
	_draw_falling()
	_draw_paddle()
	_draw_panel(font)


func _draw_bin(k: int, font: Font) -> void:
	var r := bin_rect(k)
	var col := mix.colour(k)
	var lit := pouring == k
	draw_rect(r, Color(0.22, 0.18, 0.15))
	draw_rect(Rect2(r.position + Vector2(8, 30), r.size - Vector2(16, 38)), col.darkened(0.1))
	for i in 9:
		var px := r.position.x + 12.0 + fmod(float(i) * 37.0, r.size.x - 24.0)
		draw_circle(Vector2(px, r.position.y + 34.0 + float(i % 3) * 5.0), 5.0, col.lightened(0.08 * (i % 2)))
	draw_rect(r, Color(1, 0.85, 0.45) if lit else Color(0.5, 0.42, 0.34), false, 3.0 if lit else 2.0)
	draw_string(font, r.position + Vector2(6, 20), mix.label(k), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12, 14, Color(0.95, 0.92, 0.85))
	var spout := Vector2(r.get_center().x, r.end.y)
	draw_colored_polygon(PackedVector2Array([spout + Vector2(-14, 0), spout + Vector2(14, 0), spout + Vector2(5, 16), spout + Vector2(-5, 16)]), Color(0.4, 0.34, 0.28))


func _draw_crucible() -> void:
	var cr := crucible_rect()
	var cs := cell_size()
	draw_rect(cr.grow(6.0), Color(0.3, 0.28, 0.3))
	draw_rect(cr, Color(0.13, 0.12, 0.13))
	for c in bed.cols:
		for r in bed.heights[c]:
			var s := bed.cell(c, r)
			var colour := Color(0, 0, 0)
			for k in mix.kinds():
				colour += mix.colour(k) * s[k]
			colour.a = 1.0
			var speckle := 0.9 + 0.1 * float(((c * 73 + r * 151) % 17)) / 16.0
			colour = Color(colour.r * speckle, colour.g * speckle, colour.b * speckle)
			draw_rect(Rect2(cr.position.x + c * cs, cr.end.y - (r + 1) * cs, cs + 0.5, cs + 0.5), colour)
	var fy := cr.end.y - cfg.fill_rows * cs
	var x := cr.position.x
	while x < cr.end.x:
		draw_line(Vector2(x, fy), Vector2(minf(x + 10.0, cr.end.x), fy), Color(1, 0.85, 0.45, 0.8), 2.0)
		x += 18.0
	draw_string(MinigameArt.font(), Vector2(cr.end.x + 10, fy + 5), "fill line", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.85, 0.45, 0.8))


func _draw_falling() -> void:
	var cs := cell_size()
	for g in bed.falling:
		var col := clampi(int(g.x), 0, bed.cols - 1)
		var top := bin_rect(g.kind).end.y + 16.0
		var land := bed_to_screen(Vector2(g.x, bed.heights[col])).y
		var y := lerpf(top, land, clampf(g.t / maxf(cfg.fall_seconds, 0.001), 0.0, 1.0))
		draw_rect(Rect2(bed_to_screen(Vector2(g.x, 0)).x - cs * 0.3, y, cs * 0.6, cs * 0.6), mix.colour(g.kind).lightened(0.15))


func _draw_paddle() -> void:
	var p := bed_to_screen(paddle)
	var rad := cfg.paddle_radius * cell_size()
	var colour := Color(0.72, 0.58, 0.38) if stirring else Color(0.72, 0.58, 0.38, 0.45)
	draw_line(p, p + Vector2(18, -crucible_rect().size.y * 0.7), colour.darkened(0.2), 6.0)
	draw_arc(p, rad, 0.0, TAU, 32, colour, 3.0 if stirring else 2.0)


func _draw_panel(font: Font) -> void:
	var x := size.x - PANEL_WIDTH
	var w := PANEL_WIDTH - 24.0
	draw_rect(Rect2(Vector2(x - 12, 60), Vector2(PANEL_WIDTH, size.y - 70)), Color(0.13, 0.12, 0.15, 0.95))
	var y := 88.0
	draw_string(font, Vector2(x, y), "Proportions", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.92, 0.85))
	y += 12.0
	var settled := bed.settled_shares()
	var air := bed.in_flight()
	var n := maxf(float(bed.filled()), 1.0)
	for k in mix.kinds():
		y += 22.0
		draw_string(font, Vector2(x, y), "%s  %d%%  (target %d%%)" % [mix.label(k), roundi(settled[k] * 100.0), roundi(targets[k] * 100.0)],
				HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(0.85, 0.85, 0.88))
		y += 6.0
		var bar := Rect2(Vector2(x, y), Vector2(w, 14))
		draw_rect(bar, Color(0.2, 0.2, 0.22))
		var band0 := clampf(targets[k] - ratio_tolerance, 0.0, 1.0)
		var band1 := clampf(targets[k] + ratio_tolerance, 0.0, 1.0)
		draw_rect(Rect2(Vector2(x + band0 * w, y - 3), Vector2((band1 - band0) * w, 20)), Color(1, 0.82, 0.35, 0.35))
		draw_rect(Rect2(bar.position, Vector2(settled[k] * w, 14)), mix.colour(k).lightened(0.15))
		var ghost := clampf(air[k] / n, 0.0, 1.0 - settled[k])
		if ghost > 0.0:
			draw_rect(Rect2(Vector2(x + settled[k] * w, y), Vector2(ghost * w, 14)), mix.colour(k).lightened(0.15), false, 1.0)
		draw_line(Vector2(x + targets[k] * w, y - 4), Vector2(x + targets[k] * w, y + 18), Color(1, 0.85, 0.45), 2.0)
		y += 18.0
	y += 26.0
	var fill := float(bed.filled()) / cfg.fill_cells()
	draw_string(font, Vector2(x, y), "Charge  %d%% of the fill line" % roundi(fill * 100.0), HORIZONTAL_ALIGNMENT_LEFT, w, 14, Color(0.85, 0.85, 0.88))
	y += 8.0
	draw_rect(Rect2(Vector2(x, y), Vector2(w, 10)), Color(0.2, 0.2, 0.22))
	draw_rect(Rect2(Vector2(x, y), Vector2(clampf(fill / cfg.capacity_share, 0.0, 1.0) * w, 10)), Color(0.6, 0.6, 0.66))
	var line_x := x + w / cfg.capacity_share
	draw_line(Vector2(line_x, y - 3), Vector2(line_x, y + 13), Color(1, 0.85, 0.45), 2.0)
	y += 40.0
	var empty := bed.filled() == 0
	draw_string(font, Vector2(x, y), "Evenness  %s  (fully mixed at %d%%)" % ["-" if empty else "%d%%" % roundi(evenness_now * 100.0), roundi(evenness_full * 100.0)],
			HORIZONTAL_ALIGNMENT_LEFT, w, 14, Color(0.85, 0.85, 0.88))
	y += 8.0
	draw_rect(Rect2(Vector2(x, y), Vector2(w, 14)), Color(0.2, 0.2, 0.22))
	var mq := mix_quality()
	if not empty:
		draw_rect(Rect2(Vector2(x, y), Vector2(evenness_now * w, 14)), Color(0.35, 0.65, 0.45).lerp(Color(0.85, 0.75, 0.3), 1.0 - mq))
	draw_line(Vector2(x + evenness_full * w, y - 4), Vector2(x + evenness_full * w, y + 18), Color(1, 0.85, 0.45), 2.0)
	y += 44.0
	draw_string(font, Vector2(x, y), "Precision so far  %d%%" % roundi(precision_now() * 100.0), HORIZONTAL_ALIGNMENT_LEFT, w, 15, Color(0.95, 0.92, 0.85))
	y += 22.0
	draw_string(font, Vector2(x, y), "Time  %.1f s  (par %.0f s)" % [elapsed(), context.par_seconds], HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(0.7, 0.72, 0.78))
	var heavy := handling.describe()
	if heavy != "":
		y += 22.0
		draw_string(font, Vector2(x, y), heavy, HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(0.95, 0.7, 0.5))
	y += 26.0
	if context.stamina != null and not context.practice:
		draw_string(font, Vector2(x, y), "Stamina  %d / %d" % [roundi(context.stamina.current), roundi(context.stamina.capacity())],
				HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(0.7, 0.72, 0.78))
