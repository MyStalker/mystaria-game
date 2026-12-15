class_name CastingMinigame
extends CraftMinigame
## Casting (BLACKSMITHING_DESIGN.md section 9.2), seen from above: each craft has its own mould,
## and the player pours the molten charge into it before the metal freezes.
##
## Mouse: move to aim the crucible's spout over the mould. W pours faster, S pours slower (the
## flow stays where you leave it). Thick, deep parts of the mould take a fast pour; thin edges and
## tips splash metal out unless the flow is slow while the stream is over them. Metal spreads
## from cell to cell on its own, deepest parts first; pour too fast near the top and the pile
## under the stream spills over. Space sets the crucible down once every mould is past the 80%
## mark; it also ends by itself once every mould is in its band with nothing pouring.
##
## Implements (all only make clean play harder; none lowers the best score):
##   crucible  stream sway (drawn: the stream drifts in a figure of eight, a ring shows its reach)
##   tongs     precision: how quickly the spout follows the mouse (the aim cross shows where it is
##             heading); power: how quickly W and S change the flow
##   mould     how wide the "perfect" band on each mould's fill bar is
##
## Every action is a public method (aim, hold_faster, hold_slower, set_flow_goal, stop_pouring,
## finish) so scripted players drive the same simulation the keys and mouse do. All timing runs
## on the dt handed to _tick().

const BENCH_SIZE := Vector2(1280.0, 620.0)
const CUE_DIR := "res://features/crafting/minigames/casting/cues/"
## Centre of the mould area on the bench (play-affecting sizes are in CastingConfig).
const MOULD_AREA_CENTRE := Vector2(640.0, 330.0)
const AIM_RECT := Rect2(130.0, 90.0, 1020.0, 470.0)
## Simulation sub-steps per second for pouring and spreading.
const SUBSTEPS_PER_SECOND := 240.0

class Mould:
	var shape: CastingMould
	var cols: int = 0
	var rows: int = 0
	## Top-left corner of the cavity grid, in bench pixels.
	var origin: Vector2 = Vector2.ZERO
	## Per cell, row by row: depth (0 = no cavity) and metal held (depth units).
	var depth: PackedFloat32Array = PackedFloat32Array()
	var metal: PackedFloat32Array = PackedFloat32Array()
	## Indexes of the cavity cells.
	var cells: PackedInt32Array = PackedInt32Array()
	var capacity: float = 0.0
	## The deepest cell nearest the middle: the best place to pour.
	var sprue: int = 0
	var reached_band: bool = false

	func index(x: int, y: int) -> int:
		return y * cols + x

	func cell_centre(i: int, cell_px: float) -> Vector2:
		return origin + Vector2((i % cols) + 0.5, (i / cols) + 0.5) * cell_px

	func rect(cell_px: float) -> Rect2:
		return Rect2(origin, Vector2(cols, rows) * cell_px)

var cfg: CastingConfig
var moulds: Array[Mould] = []
## Where the tongs are heading (the mouse) and where the spout actually is, in bench pixels.
var aim_pos: Vector2 = Vector2(640.0, 330.0)
var crucible_pos: Vector2 = Vector2(640.0, 330.0)
## Flow from 0 (not pouring) to 1 (full). W and S move it at flow_ramp per second.
var flow_level: float = 0.0
## Metal still in the crucible, in depth units.
var metal_left: float = 0.0
var metal_start: float = 0.0
## Bookkeeping, in depth units.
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
## True while the stream is splashing (too fast for the cell it lands on).
var splashing: bool = false
## Settled from the implements in _start().
var tolerance: float = 0.05
var sway_reach: float = 0.0
var aim_follow: float = 14.0
## How the metal in the crucible handles (Adamantite: half speed, double mass). A heavy charge
## makes the crucible slow to start and slow to stop (it has momentum), and slow to tilt.
var handling := CraftHandling.new()
var crucible_vel := Vector2.ZERO
var flow_ramp: float = 2.0

var _faster: bool = false
## True while the flow is changing this tick (passing through a trickle on the way up or down
## does not chill the metal; holding a trickle does).
var _ramping: bool = false
var _slower: bool = false
## A flow the scripted players (or nothing) are moving towards at flow_ramp; -1 = none.
var _goal: float = -1.0
var _settle: float = 0.0
var _glug_timer: float = 0.0
var _message: String = ""
var _message_left: float = 0.0
var _tired: bool = false
var _seconds_chilling: float = 0.0
var _seconds_splashing: float = 0.0
## Cosmetic droplets and puddles on the mould face; they never touch the score.
var _drops: Array[Dictionary] = []
var _puddles: Array[Dictionary] = []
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
	_font = MinigameArt.font()
	_visual_rng.seed = context.rng_seed

	# The forge tier's room for error widens (or narrows) the "perfect fill" band.
	tolerance = cfg.fill_tolerance(context.implement(&"mould")) * context.tolerance()
	sway_reach = cfg.stream_sway_max * context.sway(&"crucible")
	var tongs := context.implement(&"tongs")
	aim_follow = tongs.by_precision(cfg.aim_follow_best, cfg.aim_follow_worst)
	flow_ramp = tongs.by_power(cfg.flow_ramp_best, cfg.flow_ramp_worst)
	handling = context.handling()
	flow_ramp *= handling.speed

	if context.material != null:
		heat_max = context.material.value(&"pour_max", 1400.0)
		heat_min = context.material.value(&"pour_min", 1250.0)
	heat = heat_max

	var params: Dictionary = context.step.params if context.step != null else {}
	var count: int = maxi(1, int(params.get("moulds", 1)))
	var shape := CastingMould.load_id(String(params.get("mould", "billet")))
	_build_moulds(shape, count)
	var capacity := 0.0
	for m in moulds:
		capacity += m.capacity
	metal_left = capacity * (1.0 + cfg.spare_metal_share)
	metal_start = metal_left
	# Start with the spout just left of the first mould, so the first move is a short one.
	var first := moulds[0].rect(cfg.cell_px)
	crucible_pos = _clamp_aim(Vector2(first.position.x - 50.0, first.get_center().y))
	aim_pos = crucible_pos
	grab_focus()
	queue_redraw()


func _build_moulds(shape: CastingMould, count: int) -> void:
	var size_px := Vector2(shape.width(), shape.height()) * cfg.cell_px
	# Side by side if they fit across the bench, otherwise stacked two to a row.
	var per_row := count
	while per_row > 1 and per_row * size_px.x + (per_row - 1) * cfg.mould_gap > AIM_RECT.size.x - 40.0:
		per_row -= 1
	var row_count := ceili(float(count) / per_row)
	var block := Vector2(per_row * size_px.x + (per_row - 1) * cfg.mould_gap, row_count * size_px.y + (row_count - 1) * cfg.mould_gap)
	var top_left := MOULD_AREA_CENTRE - block * 0.5
	for k in count:
		var m := Mould.new()
		m.shape = shape
		m.cols = shape.width()
		m.rows = shape.height()
		m.origin = top_left + Vector2((k % per_row) * (size_px.x + cfg.mould_gap), (k / per_row) * (size_px.y + cfg.mould_gap))
		m.depth.resize(m.cols * m.rows)
		m.metal.resize(m.cols * m.rows)
		var centre := Vector2(m.cols - 1, m.rows - 1) * 0.5
		var best := -1.0
		for y in m.rows:
			for x in m.cols:
				var i := m.index(x, y)
				var d := shape.depth_at(x, y)
				m.depth[i] = d
				m.metal[i] = 0.0
				if d <= 0:
					continue
				m.cells.append(i)
				m.capacity += d
				var rank := d * 100.0 - Vector2(x, y).distance_to(centre)
				if rank > best:
					best = rank
					m.sprue = i
		moulds.append(m)


func _guide_lines() -> Array[String]:
	var lines: Array[String] = [
		"You are looking down on the mould. Move the mouse to aim the crucible's spout.",
		"W pours faster, S pours slower. The flow stays where you leave it; hold S to stop.",
		"Darker cells are deeper. Thick parts take a fast pour; thin edges and tips splash unless you pour slowly over them.",
		"The tick on the flow gauge is the fastest flow the cell under the stream takes without splashing.",
		"Metal spreads into the rest of the mould by itself. Near the top, a fast pour piles up and spills: slow down to finish.",
		"Fill every mould into its green band (within %.1f%% of full) before the heat gauge reaches %d°." % [tolerance * 100.0, roundi(heat_min)],
		"Space sets the crucible down once every mould is past %d%%. It also stops by itself once every mould is in its band." % roundi(cfg.min_fill * 100.0),
	]
	if sway_reach > 0.05:
		lines.append("This crucible makes the stream drift up to %d px in a figure of eight (the pale ring). Steer against it." % roundi(sway_reach))
	return lines


# --- Player actions (the keys, the mouse and scripted players all use these) ------------------

## Points the tongs at a bench position. The spout follows at the tongs' speed.
func aim(pos: Vector2) -> void:
	if not accepting_input():
		return
	aim_pos = _clamp_aim(pos)


## W held (true) or let go (false): the flow rises at the tongs' speed while held.
func hold_faster(on: bool) -> void:
	if not accepting_input():
		return
	if on and not _faster and flow_level <= 0.0:
		play_sound(&"cast_grip")
	_faster = on
	_goal = -1.0


## S held (true) or let go (false): the flow falls at the tongs' speed while held.
func hold_slower(on: bool) -> void:
	if not accepting_input():
		return
	_slower = on
	_goal = -1.0


## Moves the flow towards `f` at the tongs' speed, exactly as holding W or S until it gets there.
func set_flow_goal(f: float) -> void:
	if not accepting_input():
		return
	f = clampf(f, 0.0, 1.0)
	if f > 0.0 and flow_level <= 0.0 and (_goal <= 0.0):
		play_sound(&"cast_grip")
	_goal = f


## Same as holding S until the stream stops.
func stop_pouring() -> void:
	set_flow_goal(0.0)


## Sets the crucible down and ends the step. Refused (false) while a mould is under min_fill.
func finish() -> bool:
	if not accepting_input():
		return false
	for m in moulds:
		if fill_of(m) < cfg.min_fill:
			_say("Every mould needs at least %d%% before you can set the crucible down." % roundi(cfg.min_fill * 100.0))
			return false
	_complete_pour()
	return true


# --- Readouts (for drawing, the review and scripted players) ----------------------------------

func flow() -> float:
	return 0.0 if metal_left <= 0.0 else flow_level


## The visible drift of the stream at minigame time `t` (bench pixels): a figure of eight.
func sway_at(t: float) -> Vector2:
	if sway_reach <= 0.0:
		return Vector2.ZERO
	var p := maxf(cfg.stream_sway_period, 0.05)
	var a := TAU * t / p
	return Vector2(sin(a), 0.8 * sin(2.0 * a)) * sway_reach


## Where the stream lands now, in bench pixels.
func stream_pos() -> Vector2:
	return crucible_pos + sway_at(elapsed())


func stream_radius(f: float) -> float:
	return cfg.stream_width_at_full_flow * 0.5 * (0.4 + 0.6 * f)


func mould_count() -> int:
	return moulds.size()


## Where to aim to pour into mould i's deepest part.
func sprue_pos(i: int) -> Vector2:
	return moulds[i].cell_centre(moulds[i].sprue, cfg.cell_px)


## Fill of mould i: the average, over its cells, of how full each cell is (1 = every cell full).
func mould_fill(i: int) -> float:
	return fill_of(moulds[i])


## Metal in mould i as a share of what it holds (it may not have spread out yet).
func mould_volume(i: int) -> float:
	var m := moulds[i]
	var total := 0.0
	for c in m.cells:
		total += m.metal[c]
	return total / maxf(m.capacity, 0.0001)


## How close the highest metal in mould i is to spilling over: 0 = at the brim, negative below it.
func mould_peak(i: int) -> float:
	var m := moulds[i]
	var peak := -INF
	for c in m.cells:
		if m.metal[c] > 0.0:
			peak = maxf(peak, m.metal[c] - m.depth[c])
	return peak if peak > -INF else -3.0


static func fill_of(m: Mould) -> float:
	if m.cells.is_empty():
		return 0.0
	var total := 0.0
	for c in m.cells:
		total += minf(m.metal[c] / m.depth[c], 1.0)
	return total / m.cells.size()


## [mould index, cell index] under a bench position, or [-1, -1] on the mould face.
func cell_at(pos: Vector2) -> Vector2i:
	for k in moulds.size():
		var m := moulds[k]
		var local := (pos - m.origin) / cfg.cell_px
		var x := floori(local.x)
		var y := floori(local.y)
		if x < 0 or y < 0 or x >= m.cols or y >= m.rows:
			continue
		var i := m.index(x, y)
		if m.depth[i] > 0.0:
			return Vector2i(k, i)
	return Vector2i(-1, -1)


## The fastest flow the cell at `pos` takes without splashing (0 on the mould face).
func safe_flow_at(pos: Vector2) -> float:
	var hit := cell_at(pos)
	if hit.x < 0:
		return 0.0
	return cfg.safe_flow(int(moulds[hit.x].depth[hit.y]))


## Precision (0 to 1) if the step ended now.
func precision_now() -> float:
	var kept := kept_score()
	var line := 0.0
	for m in moulds:
		line += line_score(fill_of(m))
	line /= maxf(1.0, moulds.size())
	var total := cfg.landed_weight + cfg.fill_weight
	if total <= 0.0:
		return 0.0
	return (cfg.landed_weight * kept + cfg.fill_weight * line) / total


## The "metal kept" part of precision: 1 with nothing wasted, 0 at waste_for_zero wasted.
func kept_score() -> float:
	if poured <= 0.0:
		return 0.0
	var wasted := 1.0 - clampf(landed / poured, 0.0, 1.0)
	return clampf(1.0 - wasted / maxf(cfg.waste_for_zero, 0.01), 0.0, 1.0)


## How well one fill sits: 1 inside the band, falling to 0 at fill_error_for_zero beyond it.
func line_score(fill: float) -> float:
	var err := maxf(0.0, 1.0 - fill)
	if err <= tolerance:
		return 1.0
	if cfg.fill_error_for_zero <= 0.0:
		return 0.0
	return clampf(1.0 - (err - tolerance) / cfg.fill_error_for_zero, 0.0, 1.0)


# --- Simulation -------------------------------------------------------------------------------

func _tick(dt: float) -> void:
	if handling.is_reference():
		crucible_pos += (aim_pos - crucible_pos) * (1.0 - exp(-aim_follow * dt))
	else:
		# Heavy metal: the hand asks for the same follow, at the material's speed, but the crucible
		# can only change speed at heavy_aim_accel / mass, so it lags and overshoots a little.
		var want: Vector2 = (aim_pos - crucible_pos) * aim_follow * handling.speed
		crucible_vel = handling.steer(crucible_vel, want, cfg.heavy_aim_accel, dt)
		crucible_pos += crucible_vel * dt
	_ramp_flow(dt)
	var f := flow()
	chilling = false
	splashing = false
	if f <= 0.0 and _tired and context.stamina.current > 1.0:
		_tired = false
	# Pouring and spreading run in fixed small sub-steps (1/240 s), so the result does not depend
	# on the frame rate or the speed slider.
	var steps := maxi(1, ceili(dt * SUBSTEPS_PER_SECOND - 0.0001))
	var h := dt / steps
	for _k in steps:
		if f > 0.0 and metal_left > 0.0:
			_pour(f, h)
		for m in moulds:
			_spread(m, h)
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


func _ramp_flow(dt: float) -> void:
	var before := flow_level
	var step := flow_ramp * dt
	if _tired:
		flow_level = maxf(0.0, flow_level - step)
	elif _faster and not _slower:
		flow_level = minf(1.0, flow_level + step)
	elif _slower and not _faster:
		flow_level = maxf(0.0, flow_level - step)
	elif _goal >= 0.0:
		flow_level = move_toward(flow_level, _goal, step)
	if flow_level < 0.0005:
		flow_level = 0.0
	_ramping = not is_equal_approx(before, flow_level)


func _pour(f: float, dt: float) -> void:
	if not pour_started:
		pour_started = true
	if not spend_stamina_for(&"pour_per_second", dt):
		_tired = true
		_goal = 0.0
		_say("Your arms are spent: the crucible tips back until your stamina returns.")
	var amount := minf(f * cfg.pour_rate * dt, metal_left)
	metal_left -= amount
	poured += amount
	var sp := stream_pos()
	var r := stream_radius(f)
	# The stream lands on a small disc: nine sample points share it out between cells.
	var samples: Array[Vector2] = [Vector2.ZERO]
	for k in 8:
		samples.append(Vector2.from_angle(TAU * k / 8.0) * r * 0.7)
	var share := amount / samples.size()
	var miss_here := 0.0
	var splash_here := 0.0
	for s in samples:
		var hit := cell_at(sp + s)
		if hit.x < 0:
			missed += share
			miss_here += share
			continue
		var m := moulds[hit.x]
		var over := f - cfg.safe_flow(int(m.depth[hit.y]))
		var out := 0.0
		if over > 0.0:
			out = clampf(over * 10.0 * cfg.splash_per_tenth_over, 0.0, cfg.splash_share_max)
		splashed += share * out
		splash_here += share * out
		m.metal[hit.y] += share * (1.0 - out)
		landed += share * (1.0 - out)
	if miss_here > 0.0:
		_spawn_drops(sp, 1, dt * 40.0 * miss_here / maxf(amount, 0.0001))
		_add_puddle(sp, miss_here)
		play_sound(&"cast_sizzle")
	if splash_here > 0.0:
		splashing = true
		_seconds_splashing += dt
		_spawn_drops(sp, 2, dt * 80.0 * splash_here / maxf(amount, 0.0001))
		_add_puddle(sp + Vector2(_visual_rng.randf_range(-22, 22), _visual_rng.randf_range(-22, 22)), splash_here)
		play_sound(&"cast_splash")
	# Glugs come faster with more flow; the cue gets deeper as the stream thickens.
	_glug_timer -= dt
	if _glug_timer <= 0.0:
		_glug_timer = lerpf(cfg.glug_interval_slow, cfg.glug_interval_fast, f)
		if f < 0.35:
			play_sound(&"cast_pour_thin")
		elif f <= 0.75:
			play_sound(&"cast_pour")
		else:
			play_sound(&"cast_pour_heavy")


## Molten metal levels out: it runs from a cell whose surface is higher into a lower neighbour
## (deep cells fill first). Anything bulging more than `meniscus` above the face spills over.
## `dt` should be one sub-step; it is split further if spread_rate needs it to stay stable.
func _spread(m: Mould, dt: float) -> void:
	var steps := maxi(1, ceili(dt * cfg.spread_rate * 5.0 - 0.0001))
	var h := dt / steps
	var n := m.cols * m.rows
	var delta := PackedFloat32Array()
	delta.resize(n)
	for _s in steps:
		delta.fill(0.0)
		for c in m.cells:
			var x := c % m.cols
			var y := c / m.cols
			# Each pair once: right and down neighbours.
			for nb in [Vector2i(x + 1, y), Vector2i(x, y + 1)]:
				if nb.x >= m.cols or nb.y >= m.rows:
					continue
				var o := m.index(nb.x, nb.y)
				if m.depth[o] <= 0.0:
					continue
				var sa := m.metal[c] - m.depth[c]
				var sb := m.metal[o] - m.depth[o]
				# Thick metal: a cell only gives up what sits above spread_keep_share of its depth.
				var free_a := maxf(0.0, m.metal[c] - m.depth[c] * cfg.spread_keep_share)
				var free_b := maxf(0.0, m.metal[o] - m.depth[o] * cfg.spread_keep_share)
				var move := 0.0
				if sa > sb and free_a > 0.0:
					move = minf(cfg.spread_rate * h * (sa - sb) * 0.5, free_a * 0.25)
				elif sb > sa and free_b > 0.0:
					move = -minf(cfg.spread_rate * h * (sb - sa) * 0.5, free_b * 0.25)
				delta[c] -= move
				delta[o] += move
		for c in m.cells:
			m.metal[c] = maxf(0.0, m.metal[c] + delta[c])
	for c in m.cells:
		var limit := m.depth[c] + cfg.meniscus
		if m.metal[c] > limit:
			var over := m.metal[c] - limit
			m.metal[c] = limit
			overflowed += over
			landed -= over
			if _visual_rng.randf() < 0.3:
				_add_puddle(m.cell_centre(c, cfg.cell_px) + Vector2(_visual_rng.randf_range(-14, 14), _visual_rng.randf_range(-14, 14)), over)
	if not m.reached_band and fill_of(m) >= 1.0 - tolerance:
		m.reached_band = true
		play_sound(&"cast_tink")


func _cool(f: float, dt: float) -> void:
	if not pour_started or cfg.freeze_seconds <= 0.0:
		return
	var rate := (heat_max - heat_min) / cfg.freeze_seconds
	if f > 0.0 and f < cfg.trickle_flow and not _ramping:
		chilling = true
		_seconds_chilling += dt
		rate *= cfg.chill_cooling_factor
	heat -= rate * dt


func _check_settled(f: float, dt: float) -> void:
	if f > 0.0:
		_settle = 0.0
		return
	for m in moulds:
		if fill_of(m) < 1.0 - tolerance:
			_settle = 0.0
			return
	_settle += dt
	if _settle >= cfg.settle_seconds:
		_complete_pour()


## The metal froze or ran out: fine if every mould is past min_fill, otherwise an F.
func _end(reason: StringName, text: String) -> void:
	for m in moulds:
		if fill_of(m) < cfg.min_fill:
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
	var per := moulds[0].capacity if not moulds.is_empty() else 1.0
	add_note("Metal in the moulds: %d%% of what was poured." % roundi(landed_share * 100.0))
	add_note("Fills: %s (perfect within %.1f%% of full)." % [_fills_text(), tolerance * 100.0])
	if splashed > 0.005 * per:
		add_note("Splashed out by pouring too fast for the cell: %d%% of a mould." % roundi(splashed / per * 100.0))
	if overflowed > 0.005 * per:
		add_note("Spilled over the top: %d%% of a mould." % roundi(overflowed / per * 100.0))
	if missed > 0.005 * per:
		add_note("Missed the mould: %d%% of a mould." % roundi(missed / per * 100.0))
	if _seconds_chilling > 0.05:
		add_note("Trickled (chilling the metal) for %.1f s." % _seconds_chilling)
	if p < cfg.s_min_precision - 0.0001:
		result.grade_cap = CraftGrade.A
		add_note("Accuracy %d%%: an S needs at least %d%%." % [floori(p * 100.0), roundi(cfg.s_min_precision * 100.0)])
	play_sound(&"cast_done")
	complete(p)


func _fills_text() -> String:
	var parts := PackedStringArray()
	for m in moulds:
		parts.append("%d%%" % roundi(fill_of(m) * 100.0))
	return ", ".join(parts)


func _clamp_aim(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, AIM_RECT.position.x, AIM_RECT.end.x), clampf(p.y, AIM_RECT.position.y, AIM_RECT.end.y))


func _say(text: String) -> void:
	_message = text
	_message_left = 3.0


# --- Input ------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not accepting_input():
		return
	if event is InputEventMouseMotion:
		aim(_to_bench(event.position))
		accept_event()
	elif event is InputEventMouseButton and event.pressed:
		grab_focus()
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not accepting_input():
		return
	if CraftMinigame.is_space_press(event):
		finish()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and not event.echo:
		var key: Key = event.physical_keycode
		if key == KEY_W or key == KEY_UP:
			hold_faster(event.pressed)
			get_viewport().set_input_as_handled()
		elif key == KEY_S or key == KEY_DOWN:
			hold_slower(event.pressed)
			get_viewport().set_input_as_handled()


func _bench_scale() -> float:
	return maxf(0.01, minf(size.x / BENCH_SIZE.x, size.y / BENCH_SIZE.y))


func _bench_offset() -> Vector2:
	return (size - BENCH_SIZE * _bench_scale()) * 0.5


func _to_bench(local: Vector2) -> Vector2:
	return (local - _bench_offset()) / _bench_scale()


# --- Cosmetic droplets and puddles ------------------------------------------------------------

func _spawn_drops(at: Vector2, spread: int, expected: float) -> void:
	# `expected` droplets on average this tick; cosmetic only. Top-down, they fly outwards.
	var n := int(expected) + (1 if _visual_rng.randf() < fmod(expected, 1.0) else 0)
	for i in mini(n, 6):
		_drops.append({
			"pos": at,
			"vel": Vector2.from_angle(_visual_rng.randf() * TAU) * _visual_rng.randf_range(40.0, 120.0) * spread,
			"life": _visual_rng.randf_range(0.25, 0.5),
		})
	if _drops.size() > 160:
		_drops = _drops.slice(_drops.size() - 160)


func _add_puddle(at: Vector2, amount: float) -> void:
	for p in _puddles:
		if (p.pos as Vector2).distance_to(at) < 10.0:
			p.size = minf(p.size + amount * 4.0, 16.0)
			return
	_puddles.append({"pos": at, "size": clampf(3.0 + amount * 4.0, 3.0, 16.0)})
	if _puddles.size() > 120:
		_puddles = _puddles.slice(_puddles.size() - 120)


func _tick_drops(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for d in _drops:
		d.life -= dt
		if d.life <= 0.0:
			continue
		d.vel *= exp(-4.0 * dt)
		d.pos += d.vel * dt
		keep.append(d)
	_drops = keep


# --- Drawing (placeholder art: plain shapes, seen from above) ---------------------------------

const COL_WALL := Color(0.10, 0.09, 0.10)
const COL_BENCH := Color(0.27, 0.20, 0.14)
const COL_MOULD := Color(0.58, 0.53, 0.46)
const COL_MOULD_EDGE := Color(0.40, 0.36, 0.31)
const COL_CAVITY := [Color(0.0, 0.0, 0.0), Color(0.42, 0.38, 0.33), Color(0.30, 0.27, 0.24), Color(0.18, 0.16, 0.15)]
const COL_METAL := Color(1.0, 0.55, 0.12)
const COL_METAL_HOT := Color(1.0, 0.86, 0.45)
const COL_COLD_METAL := Color(0.45, 0.28, 0.20)
const COL_BAND := Color(0.25, 0.75, 0.35, 0.55)
const COL_MIN := Color(0.85, 0.27, 0.25)
const COL_TEXT := Color(0.92, 0.90, 0.86)
const COL_DIM := Color(0.65, 0.63, 0.60)
const COL_SWAY := Color(0.75, 0.85, 1.0, 0.7)
const COL_SPLASH := Color(1.0, 0.35, 0.25)


func _draw() -> void:
	if cfg == null:
		return
	MinigameArt.draw_backdrop(self, Rect2(Vector2.ZERO, size), COL_WALL)
	draw_set_transform(_bench_offset(), 0.0, Vector2.ONE * _bench_scale())
	draw_rect(Rect2(Vector2(0, 70), Vector2(BENCH_SIZE.x, BENCH_SIZE.y - 100)), COL_BENCH)
	for i in moulds.size():
		_draw_mould(i)
	for p in _puddles:
		draw_circle(p.pos, p.size, COL_COLD_METAL.lerp(COL_METAL, 0.35))
	_draw_crucible()
	if flow() > 0.0:
		_draw_stream()
	_draw_aim()
	for d in _drops:
		draw_circle(d.pos, 2.5, COL_METAL.lerp(COL_METAL_HOT, clampf(d.life * 2.0, 0.0, 1.0)))
	_draw_flow_gauge()
	_draw_heat_gauge()
	_draw_text_panel()
	draw_set_transform(Vector2.ZERO)


func _metal_colour() -> Color:
	var share := clampf((heat - heat_min) / maxf(heat_max - heat_min, 1.0), 0.0, 1.0)
	return COL_METAL.lerp(COL_METAL_HOT, share * 0.6)


func _draw_mould(i: int) -> void:
	var m := moulds[i]
	var cp := cfg.cell_px
	var r := m.rect(cp)
	draw_rect(r.grow(18.0), COL_MOULD_EDGE)
	draw_rect(r.grow(14.0), COL_MOULD)
	var metal_col := _metal_colour()
	for c in m.cells:
		var cell := Rect2(m.origin + Vector2(c % m.cols, c / m.cols) * cp, Vector2(cp, cp))
		var d := int(m.depth[c])
		draw_rect(cell, COL_CAVITY[d])
		var share := clampf(m.metal[c] / m.depth[c], 0.0, 1.0)
		if share > 0.0:
			# Metal shows as a glowing pool that grows with the fill; full cells are solid.
			var col := metal_col
			col.a = 0.45 + 0.55 * share
			var inset := (1.0 - share) * cp * 0.42
			draw_rect(cell.grow(-inset), col)
			if m.metal[c] > m.depth[c] + 0.02:
				draw_rect(cell, Color(1, 1, 1, 0.6), false, 2.0)
	# Thin cell borders so the depth steps read clearly.
	for c in m.cells:
		var cell := Rect2(m.origin + Vector2(c % m.cols, c / m.cols) * cp, Vector2(cp, cp))
		draw_rect(cell, Color(0, 0, 0, 0.25), false, 1.0)
	# The sprue: a small ring on the best place to pour.
	draw_arc(m.cell_centre(m.sprue, cp), cp * 0.32, 0.0, TAU, 20, Color(1, 1, 1, 0.35), 1.5)
	# Fill bar under the mould: green band = perfect, red mark = min_fill.
	var bar := Rect2(r.position.x, r.end.y + 30.0, r.size.x, 10.0)
	draw_rect(bar, Color(0.16, 0.15, 0.17))
	draw_rect(Rect2(bar.position.x + bar.size.x * (1.0 - tolerance), bar.position.y - 4, bar.size.x * tolerance, bar.size.y + 8), COL_BAND)
	var fill := fill_of(m)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill, bar.size.y)), metal_col)
	var mx := bar.position.x + bar.size.x * cfg.min_fill
	draw_line(Vector2(mx, bar.position.y - 5), Vector2(mx, bar.end.y + 5), COL_MIN, 3.0)
	var colour := COL_TEXT
	if fill >= 1.0 - tolerance:
		colour = Color(0.5, 1.0, 0.6)
	_text(Vector2(r.get_center().x, bar.end.y + 22), "%s  %d%%" % [m.shape.display_name, roundi(fill * 100.0)], 16, colour, true)


func _draw_stream() -> void:
	var f := flow()
	var sp := stream_pos()
	var r := stream_radius(f)
	draw_circle(sp, r * 1.6, Color(COL_METAL, 0.35))
	draw_circle(sp, r, COL_METAL)
	draw_circle(sp, r * 0.5, COL_METAL_HOT)
	if splashing:
		draw_arc(sp, r * 2.2, 0.0, TAU, 24, COL_SPLASH, 2.0)


func _draw_crucible() -> void:
	# Top-down: the crucible hangs just below the spout, tipped towards it, and the tongs come up
	# from the bottom of the screen. It is drawn see-through so the mould under it stays readable.
	var spout := crucible_pos
	var tip := flow_level
	var body := spout + Vector2(0, 62.0 - tip * 12.0)
	var shell := Color(0.62, 0.36, 0.26, 0.55)
	draw_line(body + Vector2(-14, 26), Vector2(body.x - 70, BENCH_SIZE.y), Color(0.22, 0.22, 0.25, 0.8), 8.0)
	draw_line(body + Vector2(14, 26), Vector2(body.x + 70, BENCH_SIZE.y), Color(0.22, 0.22, 0.25, 0.8), 8.0)
	draw_circle(body, 30.0, shell)
	draw_arc(body, 30.0, 0.0, TAU, 32, Color(0.35, 0.18, 0.12, 0.9), 3.0)
	var share := clampf(metal_left / maxf(metal_start, 0.01), 0.0, 1.0)
	if share > 0.0:
		draw_circle(body + Vector2(0, -tip * 6.0), 24.0 * sqrt(share), Color(_metal_colour(), 0.6))
	# The lip runs from the crucible up to the spout.
	draw_line(body + Vector2(0, -28), spout + Vector2(0, 4), Color(0.62, 0.36, 0.26, 0.8), 8.0)
	# The sway's reach: a pale ring around the spout.
	if sway_reach > 0.05:
		draw_arc(spout, sway_reach, 0.0, TAU, 32, Color(COL_SWAY, 0.45), 1.5)


func _draw_aim() -> void:
	if sway_reach > 0.05:
		draw_circle(stream_pos(), 2.5, COL_SWAY)
	# Where the tongs are heading (the mouse): the spout lags behind it with cruder tongs.
	var a := aim_pos
	draw_line(a + Vector2(-9, 0), a + Vector2(-3, 0), Color(1, 1, 1, 0.7), 2.0)
	draw_line(a + Vector2(3, 0), a + Vector2(9, 0), Color(1, 1, 1, 0.7), 2.0)
	draw_line(a + Vector2(0, -9), a + Vector2(0, -3), Color(1, 1, 1, 0.7), 2.0)
	draw_line(a + Vector2(0, 3), a + Vector2(0, 9), Color(1, 1, 1, 0.7), 2.0)


func _draw_flow_gauge() -> void:
	var r := Rect2(64, 150, 26, 300)
	draw_rect(r, Color(0.16, 0.15, 0.17))
	var f := flow()
	var safe := safe_flow_at(stream_pos())
	var col := COL_METAL
	if f > 0.0 and f > safe:
		col = COL_SPLASH
	elif f > 0.0 and f < cfg.trickle_flow:
		col = Color(0.55, 0.75, 1.0)
	draw_rect(Rect2(r.position.x, r.end.y - r.size.y * f, r.size.x, r.size.y * f), col)
	# Safe flow for the cell under the stream, and the trickle line.
	var sy := r.end.y - r.size.y * safe
	draw_line(Vector2(r.position.x - 10, sy), Vector2(r.end.x + 10, sy), Color(0.5, 1.0, 0.6), 3.0)
	var ty := r.end.y - r.size.y * cfg.trickle_flow
	draw_line(Vector2(r.position.x - 4, ty), Vector2(r.end.x + 4, ty), Color(0.55, 0.75, 1.0, 0.8), 1.0)
	draw_rect(r, Color(0.5, 0.5, 0.5), false, 1.0)
	_text(Vector2(r.get_center().x, r.position.y - 34), "W  faster", 15, COL_TEXT if not _faster else COL_METAL_HOT, true)
	_text(Vector2(r.get_center().x, r.position.y - 14), "Flow", 16, COL_TEXT, true)
	_text(Vector2(r.get_center().x, r.end.y + 22), "S  slower", 15, COL_TEXT if not _slower else COL_METAL_HOT, true)
	var word := ""
	if f > 0.0 and f > safe:
		word = "splashing"
	elif f > 0.0 and f < cfg.trickle_flow:
		word = "trickle"
	elif f > 0.0:
		word = "steady"
	_text(Vector2(r.get_center().x, r.end.y + 44), word, 15, col, true)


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
	var top := "Aim with the mouse. W pours faster, S slower. Fast over thick parts, slow over thin edges."
	if not pour_started:
		top += "  The metal cools from the first pour."
	_text(Vector2(BENCH_SIZE.x * 0.5, 26), top, 16, COL_TEXT, true)
	var landed_text := "%d%%" % roundi(landed * 100.0 / poured) if poured > 0.0 else "-"
	var per := moulds[0].capacity if not moulds.is_empty() else 1.0
	var status := "Time %.1f s (par %d s)   Speed so far %d%%   Metal kept in moulds %s   Left in crucible: %.1f moulds' worth" % [
		elapsed(), roundi(context.par_seconds), roundi(speed_score_now() * 100.0), landed_text, metal_left / per]
	_text(Vector2(BENCH_SIZE.x * 0.5, 50), status, 14, COL_DIM, true)
	var tools := PackedStringArray()
	for role: StringName in [&"tongs", &"crucible", &"mould"]:
		if context.implements.has(role):
			tools.append(context.implement(role).describe())
	_text(Vector2(BENCH_SIZE.x * 0.5, BENCH_SIZE.y - 8), "  ·  ".join(tools), 14, COL_DIM, true)
	if _message_left > 0.0 and _message != "":
		_text(Vector2(BENCH_SIZE.x * 0.5, 74), _message, 16, Color(1, 0.75, 0.55), true)


func _text(at: Vector2, text: String, font_size: int, colour: Color, centred: bool = false) -> void:
	if _font == null or text == "":
		return
	var x := at.x
	if centred:
		x -= _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5
	draw_string(_font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
