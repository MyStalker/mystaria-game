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
## Cosmetic, never scored: one-shot impact splashes on the mould ({pos, t}), whether the stream
## was landing / splashing last tick, and the gap before a lasting splash shows another impact.
var _impacts: Array[Dictionary] = []
var _was_landing: bool = false
var _was_splashing: bool = false
var _impact_gap: float = 0.0
## True once the pour is complete and the castings have left their moulds (drawn as the finished
## pieces, red-hot, cooling over RELEASE_COOL_SECONDS of real time). Visual only.
var released: bool = false
var release_seconds: float = 0.0
## Shift held: the mould's cells and depths show (the painted mould hides the grid otherwise).
var inspecting: bool = false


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
		"Hold Shift to see the mould's cells and how deep each one is.",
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
	_tick_impacts(f, dt)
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
	released = true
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
		if key == KEY_SHIFT or event.keycode == KEY_SHIFT:
			set_inspecting(event.pressed)
		elif key == KEY_W or key == KEY_UP:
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
			p.age = 0.0
			return
	_puddles.append({"pos": at, "size": clampf(3.0 + amount * 4.0, 3.0, 16.0), "age": 0.0})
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
	for p in _puddles:
		p.age = p.get("age", 0.0) + dt


## One-shot impacts: when the stream touches down, when it starts splashing, and again every
## IMPACT_REPEAT seconds while a splash lasts. Cosmetic only.
func _tick_impacts(f: float, dt: float) -> void:
	var keep: Array[Dictionary] = []
	for im in _impacts:
		im.t += dt
		if im.t < IMPACT_SECONDS:
			keep.append(im)
	_impacts = keep
	var landing := f > 0.0 and metal_left > 0.0
	_impact_gap -= dt
	if (landing and not _was_landing) or (splashing and (not _was_splashing or _impact_gap <= 0.0)):
		_impacts.append({"pos": stream_pos(), "t": 0.0, "flow": f})
		_impact_gap = IMPACT_REPEAT
	_was_landing = landing
	_was_splashing = splashing


func _process(delta: float) -> void:
	super(delta)
	if released and not running:
		advance_release(delta)


## Moves the cooling of the released castings on (real seconds; visual only, also for captures).
func advance_release(seconds: float) -> void:
	release_seconds += seconds
	queue_redraw()


## Shows or hides the mould's cells (Shift). Visual only.
func set_inspecting(on: bool) -> void:
	if inspecting != on:
		inspecting = on
		queue_redraw()


# --- Drawing (Morrie's painted art via CastingArt; plain shapes when it is missing) ---------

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


## Painted-art layout (visual only; CastingArt holds the paths and canvas anchors).
## Size of the tongs-held crucible on the bench (its canvas is 160 x 256).
const CRUCIBLE_SCALE := 0.8
## From where the stream lands to the painted spout while pouring, in bench pixels: the crucible
## is held below and to the left, tipped forward, so the stream arcs up the screen onto the mould.
const STREAM_DROP := Vector2(-26.0, 96.0)
## Width of the pour strip (52 px at its spout end) at a trickle and at full flow.
const STREAM_SCALE_THIN := 0.32
const STREAM_SCALE_FULL := 0.72
## Impact one-shot (three frames, 250 ms) and how often a lasting splash shows a new one.
const IMPACT_SECONDS := 0.25
const IMPACT_REPEAT := 0.3
## Seconds a spill takes to go from the hot puddle to the cooled one.
const SPILL_COOL_SECONDS := 5.0
## Seconds a released casting takes to cool from red-hot to the painted metal.
const RELEASE_COOL_SECONDS := 8.0
## Aim cross size (its canvas is 48 x 48).
const AIM_SCALE := 0.75
## Darkening over an empty cavity cell by depth (deeper reads darker, without drawing the grid).
const DEPTH_SHADE := [0.0, 0.0, 0.14, 0.32]
## The mould plate is drawn a little darker than painted so molten metal stands out from it.
const PLATE_TINT := Color(0.7, 0.62, 0.58)


func _draw() -> void:
	if cfg == null:
		return
	var bench_tex := CastingArt.bench()
	if bench_tex != null:
		_draw_cover(bench_tex, Rect2(Vector2.ZERO, size))
	else:
		MinigameArt.draw_backdrop(self, Rect2(Vector2.ZERO, size), COL_WALL)
	draw_set_transform(_bench_offset(), 0.0, Vector2.ONE * _bench_scale())
	if bench_tex == null:
		draw_rect(Rect2(Vector2(0, 70), Vector2(BENCH_SIZE.x, BENCH_SIZE.y - 100)), COL_BENCH)
	for i in moulds.size():
		if not _draw_mould_art(i):
			_draw_mould(i)
	_draw_puddles()
	if not _draw_crucible_art():
		_draw_crucible()
		if flow() > 0.0:
			_draw_stream()
	if running:
		_draw_impacts()
	# Live fill readouts stay on top of the crucible.
	for i in moulds.size():
		_draw_fill_bar(i)
	_draw_aim()
	for d in _drops if running else []:
		draw_circle(d.pos, 2.5, COL_METAL.lerp(COL_METAL_HOT, clampf(d.life * 2.0, 0.0, 1.0)))
	_draw_flow_gauge()
	_draw_heat_gauge()
	_draw_text_panel()
	draw_set_transform(Vector2.ZERO)


## Draws `tex` over `rect`, cropped (never stretched) to cover it.
func _draw_cover(tex: Texture2D, rect: Rect2) -> void:
	var ts := tex.get_size()
	var k := maxf(rect.size.x / ts.x, rect.size.y / ts.y)
	var src_size := rect.size / k
	draw_texture_rect_region(tex, rect, Rect2((ts - src_size) * 0.5, src_size))


func _metal_colour() -> Color:
	var share := clampf((heat - heat_min) / maxf(heat_max - heat_min, 1.0), 0.0, 1.0)
	return COL_METAL.lerp(COL_METAL_HOT, share * 0.6)


## Heat as a share of the pour range: 1 fresh from the furnace, 0 frozen.
func heat_share() -> float:
	return clampf((heat - heat_min) / maxf(heat_max - heat_min, 1.0), 0.0, 1.0)


func _mould_id(m: Mould) -> String:
	return m.shape.resource_path.get_file().get_basename() if m.shape != null else ""


func _cell_rect(m: Mould, c: int) -> Rect2:
	var cp := cfg.cell_px
	return Rect2(m.origin + Vector2(c % m.cols, c / m.cols) * cp, Vector2(cp, cp))


## The painted mould: Morrie's registered plate when the live cavity is the one it was painted
## for, otherwise the same paint laid cell by cell on the live cavity. Metal shows per cell from
## the cell's own fill, molten, then cooling, then the cold material as the heat falls. False when
## the art is missing (the code drawing runs instead).
func _draw_mould_art(i: int) -> bool:
	var m := moulds[i]
	var id := _mould_id(m)
	var cp := cfg.cell_px
	var k := cp / CastingArt.SRC_CELL
	var registered := CastingArt.is_registered(id, m.shape.rows) and CastingArt.mould_layer(id, "empty") != null
	var src_id := id if registered else "billet"
	var empty := CastingArt.mould_layer(src_id, "empty")
	var molten := CastingArt.mould_layer(src_id, "fill_molten")
	var cooling := CastingArt.mould_layer(src_id, "fill_cooling")
	if empty == null or molten == null or cooling == null:
		return false
	var mat_id := String(context.material.id) if context != null and context.material != null else "boughsteel"
	var cold := CastingArt.mould_layer(src_id, "fill_" + mat_id)
	if cold == null:
		cold = CastingArt.mould_layer(src_id, "fill_boughsteel")
	var pad := CastingArt.SRC_PAD * k
	var plate := Rect2(m.origin - Vector2(pad, pad), Vector2(m.cols, m.rows) * cp + Vector2(pad, pad) * 2.0)
	# Plate and empty cavity.
	if registered:
		draw_texture_rect(empty, plate, false, PLATE_TINT)
	else:
		_draw_plate_cell_by_cell(m, plate, empty)
	# Deeper reads darker (the guide says so), with no lines between cells.
	for c in m.cells:
		var shade: float = DEPTH_SHADE[clampi(int(m.depth[c]), 0, 3)]
		if shade > 0.0:
			draw_rect(_cell_rect(m, c), Color(0, 0, 0, shade))
	if released:
		_draw_released(m, id, mat_id)
		_draw_inspection(m)
		return true
	# Metal, per cell, from the cell data.
	var hs := heat_share()
	var cool_a := clampf((1.0 - hs) / 0.7, 0.0, 1.0)
	var cold_a := clampf((0.35 - hs) / 0.35, 0.0, 1.0)
	for c in m.cells:
		var share := clampf(m.metal[c] / m.depth[c], 0.0, 1.0)
		if share <= 0.0:
			continue
		var a := smoothstep(0.0, 0.85, share)
		var dst := _cell_rect(m, c)
		var src := _src_cell(m, c, registered)
		draw_texture_rect_region(molten, dst, src, Color(1, 1, 1, a))
		if hs > 0.0:
			# Fresh metal glows; the glow goes as it cools.
			draw_texture_rect_region(molten, dst, src, Color(1.0, 0.84, 0.42, 0.5 * a * hs))
			draw_rect(dst, Color(1.0, 0.7, 0.22, 0.3 * a * hs))
		if cool_a > 0.0:
			draw_texture_rect_region(cooling, dst, src, Color(1, 1, 1, a * cool_a))
		if cold_a > 0.0 and cold != null:
			draw_texture_rect_region(cold, dst, src, Color(1, 1, 1, a * cold_a))
		if m.metal[c] > m.depth[c] + 0.02:
			# Bulging above the face: about to spill over.
			draw_circle(dst.get_center(), cp * 0.42, Color(1.0, 0.95, 0.8, 0.3))
	_draw_cavity_walls(m)
	# Where to pour: the painted ring on the live sprue cell.
	var ring := CastingArt.sprue_ring()
	if ring != null:
		var rs := ring.get_size() * k
		draw_texture_rect(ring, Rect2(m.cell_centre(m.sprue, cp) - rs * 0.5, rs), false, Color(1, 1, 1, 0.85))
	else:
		draw_arc(m.cell_centre(m.sprue, cp), cp * 0.32, 0.0, TAU, 20, Color(1, 1, 1, 0.35), 1.5)
	_draw_inspection(m)
	return true


## Source rect, in the paint, of cell c: its own cell on a registered plate; otherwise the billet
## plate's cell at the same place, wrapped (the billet cavity is a full 10 x 3 block).
func _src_cell(m: Mould, c: int, registered: bool) -> Rect2:
	var x := c % m.cols
	var y := c / m.cols
	if not registered:
		x = x % 10
		y = y % 3
	return Rect2(Vector2(CastingArt.SRC_PAD, CastingArt.SRC_PAD) + Vector2(x, y) * CastingArt.SRC_CELL, Vector2.ONE * CastingArt.SRC_CELL)


## A live cavity with no registered plate: the billet plate's rim (nine-slice, so the corners
## keep their shape), the plate's face laid over the cell box in mirrored tiles (no seams), the
## empty cavity from the billet's deep cells, and a soft shadow where the cavity meets the face.
func _draw_plate_cell_by_cell(m: Mould, plate: Rect2, empty: Texture2D) -> void:
	var pad := CastingArt.SRC_PAD
	var ts := empty.get_size()
	var k := plate.size.x / (m.cols * CastingArt.SRC_CELL + pad * 2.0)
	var dp := pad * k
	var xs := [0.0, pad, ts.x - pad, ts.x]
	var ys := [0.0, pad, ts.y - pad, ts.y]
	var dx := [plate.position.x, plate.position.x + dp, plate.end.x - dp, plate.end.x]
	var dy := [plate.position.y, plate.position.y + dp, plate.end.y - dp, plate.end.y]
	for a in 3:
		for b in 3:
			if a == 1 and b == 1:
				continue
			draw_texture_rect_region(empty, Rect2(dx[a], dy[b], dx[a + 1] - dx[a], dy[b + 1] - dy[b]),
					Rect2(xs[a], ys[b], xs[a + 1] - xs[a], ys[b + 1] - ys[b]), PLATE_TINT)
	# Face: the widest clean stretch of painted face (under the pick head plate's cavity, or the
	# billet plate's top rim), mirrored tile to tile.
	var face_tex := CastingArt.mould_layer("pickaxe_head", "empty")
	var face_src := Rect2(74.0, 140.0, 244.0, 52.0)
	if face_tex == null:
		face_tex = empty
		face_src = Rect2(pad, 3.0, ts.x - pad * 2.0, pad - 6.0)
	var inner := Rect2(dx[1], dy[1], dx[2] - dx[1], dy[2] - dy[1])
	var tile := face_src.size * k
	var ny := ceili(inner.size.y / tile.y)
	var nx := ceili(inner.size.x / tile.x)
	for ty in ny:
		for tx in nx:
			var dst := Rect2(inner.position + Vector2(tx, ty) * tile, tile).intersection(inner)
			_draw_mirrored(face_tex, dst, face_src, tile, tx % 2 == 1, ty % 2 == 1)
	var cp := cfg.cell_px
	var cav := Rect2(Vector2(pad + CastingArt.SRC_CELL * 2.0, pad + CastingArt.SRC_CELL), Vector2(CastingArt.SRC_CELL * 6.0, CastingArt.SRC_CELL))
	for c in m.cells:
		var x := c % m.cols
		var y := c / m.cols
		var src := Rect2(cav.position + Vector2(CastingArt.SRC_CELL * ((x + y) % 6), 0.0), Vector2.ONE * CastingArt.SRC_CELL)
		draw_texture_rect_region(empty, _cell_rect(m, c).grow(0.5), src)


## Draws the part of the tile `src` (drawn `tile` big, mirrored as asked) that falls in `dst`
## (dst starts at the tile's top-left; it may be cut short at the right and bottom).
func _draw_mirrored(tex: Texture2D, dst: Rect2, src: Rect2, tile: Vector2, flip_h: bool, flip_v: bool) -> void:
	if dst.size.x <= 0.0 or dst.size.y <= 0.0:
		return
	var ts := tex.get_size()
	var u := dst.size.x / tile.x
	var v := dst.size.y / tile.y
	var u0 := src.position.x / ts.x
	var u1 := (src.position.x + src.size.x * u) / ts.x
	var v0 := src.position.y / ts.y
	var v1 := (src.position.y + src.size.y * v) / ts.y
	if flip_h:
		u0 = src.end.x / ts.x
		u1 = (src.end.x - src.size.x * u) / ts.x
	if flip_v:
		v0 = src.end.y / ts.y
		v1 = (src.end.y - src.size.y * v) / ts.y
	var pts := PackedVector2Array([dst.position, Vector2(dst.end.x, dst.position.y), dst.end, Vector2(dst.position.x, dst.end.y)])
	var uvs := PackedVector2Array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)])
	draw_polygon(pts, PackedColorArray([PLATE_TINT, PLATE_TINT, PLATE_TINT, PLATE_TINT]), uvs, tex)


## A soft shadow on the cavity side of every edge where the cavity meets the mould face, drawn
## over the metal so the cavity's outline reads even when it is full.
func _draw_cavity_walls(m: Mould) -> void:
	var cp := cfg.cell_px
	var wall := 5.0 * cp / CastingArt.SRC_CELL
	for c in m.cells:
		var x := c % m.cols
		var y := c / m.cols
		var r := _cell_rect(m, c)
		for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var nx := x + d.x
			var ny := y + d.y
			if nx >= 0 and ny >= 0 and nx < m.cols and ny < m.rows and m.depth[m.index(nx, ny)] > 0.0:
				continue
			for band in 3:
				var w := wall * (band + 1) / 3.0
				var e: Rect2
				match d:
					Vector2i(-1, 0): e = Rect2(r.position, Vector2(w, cp))
					Vector2i(1, 0): e = Rect2(Vector2(r.end.x - w, r.position.y), Vector2(w, cp))
					Vector2i(0, -1): e = Rect2(r.position, Vector2(cp, w))
					_: e = Rect2(Vector2(r.position.x, r.end.y - w), Vector2(cp, w))
				draw_rect(e, Color(0.05, 0.02, 0.01, 0.22))


## Shift: the cell grid and each cell's depth, as the code drawing showed them.
func _draw_inspection(m: Mould) -> void:
	if not inspecting:
		return
	for c in m.cells:
		var cell := _cell_rect(m, c)
		draw_rect(cell, Color(0, 0, 0, 0.45), false, 1.0)
		_text(cell.get_center() + Vector2(0, 5), str(int(m.depth[c])), 13, Color(1, 1, 1, 0.8), true)


## The castings out of their moulds: the approved finished piece, red-hot at first and cooling
## continuously to its painted colour.
func _draw_released(m: Mould, id: String, mat_id: String) -> void:
	var piece := CastingArt.released(id, StringName(mat_id))
	if piece.is_empty():
		return
	var cells: Rect2 = piece.cells
	var cp := cfg.cell_px
	var rect := Rect2(m.origin + cells.position * cp, cells.size * cp)
	var hot := clampf(1.0 - release_seconds / RELEASE_COOL_SECONDS, 0.0, 1.0)
	var tex: Texture2D = piece.tex
	if hot > 0.0:
		# Heat haze around the piece.
		for g in 3:
			draw_texture_rect(tex, rect.grow(3.0 + 3.0 * g), false, Color(1.0, 0.38, 0.08, 0.16 * hot))
	draw_texture_rect(tex, rect, false, Color.WHITE.lerp(Color(1.0, 0.4, 0.15), 0.9 * hot))
	if hot > 0.0:
		# Glowing metal: the painted piece washed towards a bright orange-red, fading as it cools.
		draw_texture_rect(tex, rect, false, Color(1.0, 0.5 + 0.2 * hot, 0.18, 0.7 * hot))


## Fill bar under the mould: green band = perfect, red mark = min_fill (live readout, code-drawn).
func _draw_fill_bar(i: int) -> void:
	var m := moulds[i]
	var r := m.rect(cfg.cell_px)
	var bar := Rect2(r.position.x, r.end.y + 30.0, r.size.x, 10.0)
	draw_rect(bar, Color(0.16, 0.15, 0.17))
	draw_rect(Rect2(bar.position.x + bar.size.x * (1.0 - tolerance), bar.position.y - 4, bar.size.x * tolerance, bar.size.y + 8), COL_BAND)
	var fill := fill_of(m)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill, bar.size.y)), _metal_colour())
	var mx := bar.position.x + bar.size.x * cfg.min_fill
	draw_line(Vector2(mx, bar.position.y - 5), Vector2(mx, bar.end.y + 5), COL_MIN, 3.0)
	var colour := COL_TEXT
	if fill >= 1.0 - tolerance:
		colour = Color(0.5, 1.0, 0.6)
	_text(Vector2(r.get_center().x, bar.end.y + 22), "%s  %d%%" % [m.shape.display_name, roundi(fill * 100.0)], 16, colour, true)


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


## Spilled metal: the painted hot puddle, crossfading to the cooled one. Code circles without art.
func _draw_puddles() -> void:
	var hot_tex := CastingArt.spill(true)
	var cool_tex := CastingArt.spill(false)
	if hot_tex == null or cool_tex == null:
		for p in _puddles:
			draw_circle(p.pos, p.size, COL_COLD_METAL.lerp(COL_METAL, 0.35))
		return
	# Painted puddle: content about 226 x 114 px of the 250 x 260 canvas, centred at (125, 115).
	for p in _puddles:
		var k: float = p.size * 3.2 / 226.0
		var rect := Rect2(p.pos - Vector2(125.0, 115.0) * k, hot_tex.get_size() * k)
		var hot := clampf(1.0 - float(p.get("age", 0.0)) / SPILL_COOL_SECONDS, 0.0, 1.0)
		if hot < 1.0:
			draw_texture_rect(cool_tex, rect, false)
		if hot > 0.0:
			draw_texture_rect(hot_tex, rect, false, Color(1, 1, 1, hot))


func _draw_impacts() -> void:
	if CastingArt.impact(0) == null:
		return
	for im in _impacts:
		var t: float = im.t * 1000.0
		var frame := 0
		var edge: float = CastingArt.SPLASH_FRAME_MS[0]
		while frame < 2 and t >= edge:
			frame += 1
			edge += CastingArt.SPLASH_FRAME_MS[frame]
		var tex := CastingArt.impact(frame)
		if tex == null:
			continue
		var k := 0.26 * (0.6 + 0.4 * float(im.get("flow", 1.0)))
		var sz := tex.get_size() * k
		draw_texture_rect(tex, Rect2(im.pos - Vector2(125.0, 130.0) * k, sz), false)


## Where the painted crucible's grip (tongs pivot) sits: the same place for both poses, so the
## crucible tips about the hand and the poured stream leaves the painted spout.
func crucible_grip() -> Vector2:
	var pour_spout: Vector2 = (CastingArt.CRUCIBLE_SPOUT[&"pour"] - CastingArt.CRUCIBLE_GRIP[&"pour"]) * CRUCIBLE_SCALE
	return crucible_pos + STREAM_DROP - pour_spout


## The pose (upright / pour) and level (full / half / low) the painted crucible shows.
func crucible_pose() -> StringName:
	return &"pour" if flow_level > 0.0 and metal_left > 0.0 else &"upright"


func crucible_level() -> StringName:
	return CastingArt.crucible_level(metal_left / maxf(metal_start, 0.0001))


## Where the stream leaves the painted spout, in bench pixels.
func spout_pos() -> Vector2:
	var pose := crucible_pose()
	return crucible_grip() + (CastingArt.CRUCIBLE_SPOUT[pose] - CastingArt.CRUCIBLE_GRIP[pose]) * CRUCIBLE_SCALE


## The tongs-held crucible and its pour strip. False without the art (code drawing instead).
func _draw_crucible_art() -> bool:
	var pose := crucible_pose()
	var tex := CastingArt.crucible(pose, crucible_level())
	if tex == null:
		return false
	var grip := crucible_grip()
	var origin: Vector2 = grip - CastingArt.CRUCIBLE_GRIP[pose] * CRUCIBLE_SCALE
	draw_texture_rect(tex, Rect2(origin, CastingArt.CRUCIBLE_CANVAS * CRUCIBLE_SCALE), false)
	if flow() > 0.0:
		_draw_stream_art()
	if sway_reach > 0.05:
		draw_arc(crucible_pos, sway_reach, 0.0, TAU, 32, Color(COL_SWAY, 0.45), 1.5)
	return true


## The pour strip, stretched from the painted spout to where the stream lands; it thins with the
## flow. Plain circles without the art.
func _draw_stream_art() -> void:
	var tex := CastingArt.stream()
	if tex == null:
		_draw_stream()
		return
	var f := flow()
	var a := spout_pos()
	var b := stream_pos()
	var along := b - a
	if along.length() < 1.0:
		return
	var n := along.normalized().orthogonal()
	var half := tex.get_size().x * 0.5 * lerpf(STREAM_SCALE_THIN, STREAM_SCALE_FULL, f)
	var pts := PackedVector2Array([a - n * half, a + n * half, b + n * half, b - n * half])
	var uvs := PackedVector2Array([Vector2(1, 0), Vector2(0, 0), Vector2(0, CastingArt.STREAM_FOOT_V), Vector2(1, CastingArt.STREAM_FOOT_V)])
	var cols := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	draw_polygon(pts, cols, uvs, tex)
	if splashing and CastingArt.impact(0) == null:
		draw_arc(b, stream_radius(f) * 2.2, 0.0, TAU, 24, COL_SPLASH, 2.0)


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
	if released:
		return
	# Where the tongs are heading (the mouse): the spout lags behind it with cruder tongs.
	var a := aim_pos
	var cross := CastingArt.aim_cross()
	if cross != null:
		var sz := cross.get_size() * AIM_SCALE
		draw_texture_rect(cross, Rect2(a - sz * 0.5, sz), false)
		return
	draw_line(a + Vector2(-9, 0), a + Vector2(-3, 0), Color(1, 1, 1, 0.7), 2.0)
	draw_line(a + Vector2(3, 0), a + Vector2(9, 0), Color(1, 1, 1, 0.7), 2.0)
	draw_line(a + Vector2(0, -9), a + Vector2(0, -3), Color(1, 1, 1, 0.7), 2.0)
	draw_line(a + Vector2(0, 3), a + Vector2(0, 9), Color(1, 1, 1, 0.7), 2.0)


## A vertical gauge: the painted frame with its fill revealed from the bottom by cropping to
## `value` (0 to 1) and tinted `col`. Code bar without the art.
func _draw_gauge(r: Rect2, value: float, col: Color) -> void:
	value = clampf(value, 0.0, 1.0)
	var frame := CastingArt.gauge_frame()
	var fill := CastingArt.gauge_fill()
	if frame == null or fill == null:
		draw_rect(r, Color(0.16, 0.15, 0.17))
		draw_rect(Rect2(r.position.x, r.end.y - r.size.y * value, r.size.x, r.size.y * value), col)
		draw_rect(r, Color(0.5, 0.5, 0.5), false, 1.0)
		return
	draw_rect(r, Color(0.08, 0.07, 0.08, 0.85))
	var fs := fill.get_size()
	if value > 0.0:
		draw_texture_rect_region(fill, Rect2(r.position.x, r.end.y - r.size.y * value, r.size.x, r.size.y * value),
				Rect2(0.0, fs.y * (1.0 - value), fs.x, fs.y * value), col)
	draw_texture_rect(frame, Rect2(r.position - CastingArt.GAUGE_FILL_OFFSET, frame.get_size()), false)


func _draw_flow_gauge() -> void:
	var r := Rect2(64, 150, 26, 300)
	var f := flow()
	var safe := safe_flow_at(stream_pos())
	var col := COL_METAL
	if f > 0.0 and f > safe:
		col = COL_SPLASH
	elif f > 0.0 and f < cfg.trickle_flow:
		col = Color(0.55, 0.75, 1.0)
	_draw_gauge(r, f, col)
	# Safe flow for the cell under the stream, and the trickle line.
	var sy := r.end.y - r.size.y * safe
	draw_line(Vector2(r.position.x - 10, sy), Vector2(r.end.x + 10, sy), Color(0.5, 1.0, 0.6), 3.0)
	var ty := r.end.y - r.size.y * cfg.trickle_flow
	draw_line(Vector2(r.position.x - 4, ty), Vector2(r.end.x + 4, ty), Color(0.55, 0.75, 1.0, 0.8), 1.0)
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
	var share := heat_share()
	_draw_gauge(r, share, COL_METAL.lerp(COL_METAL_HOT, share * 0.6))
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
	if CastingArt.bench() != null:
		# A dark rim keeps live text readable over the painted bench and its wooden rails.
		draw_string_outline(_font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.05, 0.04, 0.05, 0.85))
	draw_string(_font, Vector2(x, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
