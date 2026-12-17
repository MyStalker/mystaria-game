class_name QuenchingMinigame
extends CraftMinigame
## Quenching (BLACKSMITHING_DESIGN.md section 9.4): harden the forged head evenly, without
## cracking it, by cooling each part of it in the right liquid for the right time.
##
## The head is made of blocks, like the forging grid. Thin blocks (the tips) harden fast, thick
## ones (the middle) slowly. Every block hardens only while it is under a liquid and otherwise
## cools in open air, so the craft is to dip the right parts for the right time: for a pickaxe,
## dip the tips a little, lift out when they are done, flip the head over and dip the middle.
##
## The head is a physics object. It starts on a shelf. Click it to grab it with the tongs where
## the mouse is: grab it near the balance point or the far end sags. Move the mouse to carry it;
## it swings with its weight. Hold A or D to turn it. When nothing is held, A and D slide the
## oil and water buckets along their rail instead; the liquid sloshes and can spill. The oil
## boils harder the more hot metal is in it, which slows hardening and builds stress. Press
## Enter (or click Done) to finish.
##
## Grade never lowers the score. Worse tongs grip more loosely; a worse quench tank boils
## sooner. Every number is in res://data/config/crafting/quenching.tres. Every player action is
## a public method (grab, release, move_tongs, set_turn, set_scroll, finish) so scripted players
## (QuenchingBots) drive it exactly as the mouse and keys do.

enum Hold { RESTING, HELD, FALLING }

const MEDIA: Array[StringName] = [&"oil", &"water"]
const MEDIUM_NAMES := {&"oil": "Oil tank", &"water": "Water bucket"}
const CUE_DIR := "res://features/crafting/minigames/quenching/cues/"
## Morrie's painted wall, tank shells and tongs (presentation only).
const QArt := preload("res://features/crafting/minigames/quenching/quenching_art.gd")
## State key on the forge station: quenches left in the oil tank.
const OIL_STATE_KEY := &"quench_oil_left"
## The scene, in world units. It is scaled to fit the screen.
const WORLD := Vector2(1000.0, 640.0)
const SHELF := Rect2(20.0, 200.0, 340.0, 18.0)
const RIM_Y := 390.0
const WALL := 14.0
const FLOOR_Y := 630.0
## Where the first bucket's middle sits on screen with the rail at rest.
const BUCKET_HOME_X := 680.0
## Physics step, in minigame seconds. Everything runs in fixed steps so a run repeats exactly.
const STEP := 1.0 / 120.0


## One bucket on the rail: its liquid is a row of columns that carry waves.
class Bucket:
	extends RefCounted
	var id: StringName
	## Middle of the bucket on the rail (world x when the rail is at rest).
	var rail_x: float = 0.0
	var width: float = 560.0
	var depth: float = 210.0
	var h := PackedFloat32Array()
	var v := PackedFloat32Array()
	var start_volume: float = 0.0
	var bath: float = 20.0
	var bath_start: float = 20.0
	## 0 (still) to 1 (boiling hard).
	var boil: float = 0.0
	## Liquid lost over the rim, in square world units.
	var spilled: float = 0.0
	## How far the head in the liquid raises its level.
	var displaced: float = 0.0
	## Share of the head's blocks under the surface right now (0 to 1).
	var head_share: float = 0.0

	func dx() -> float:
		return width / maxf(h.size(), 1)

	func volume() -> float:
		var total := 0.0
		for x in h:
			total += x
		return total * dx()

	## 0 (empty) to 1 (as full as it started).
	func fill_share() -> float:
		return volume() / start_volume if start_volume > 0.0 else 0.0

	func mean_height() -> float:
		return volume() / width


var cfg: QuenchingConfig
## The config as written, before the forge tier scaled its bands. The metal's physics (how fast
## a part in the green slows down) reads this, so a better forge never changes how the metal acts.
var physics_cfg: QuenchingConfig
var shape_name: StringName = &""
## Plain sentence shown above the scene.
var message: String = ""
var finished_by_player: bool = false

# --- The head ---------------------------------------------------------------------------------
## Each block's centre relative to the head's centre of mass, with the head level.
var blk_local := PackedVector2Array()
## 1 thin, 2 medium, 3 thick.
var blk_thick := PackedInt32Array()
var blk_temp := PackedFloat32Array()
var blk_hard := PackedFloat32Array()
## How much of each block is under a liquid (0 to 1), and which liquid.
var blk_sub := PackedFloat32Array()
var blk_medium: Array[StringName] = []
## 1 once the block has been in a liquid.
var blk_dipped := PackedByteArray()
## 1 if the block cooled below the material's quench temperature in open air before it was ever
## dipped: it can no longer harden.
var blk_missed := PackedByteArray()
## Block `i`'s cell in the shape (column, row).
var blk_cell: Array[Vector2i] = []
## Touching blocks, as index pairs (flat: i0, j0, i1, j1, ...).
var pairs := PackedInt32Array()
var mass: float = 1.0
## How the workpiece material handles (Adamantite: half speed, double mass). Mass goes into the
## blocks (so a heavy head is slower to get moving, keeps swinging and sinks harder against the
## liquid's lift); speed caps how fast the hand can carry and turn it. Gravity is untouched.
var handling := CraftHandling.new()
var inertia: float = 1.0

var hold: Hold = Hold.RESTING
## What the head rests on when it is not held: &"shelf", &"floor", &"oil" or &"water".
var rest_on: StringName = &"shelf"
var body_pos := Vector2.ZERO
var body_vel := Vector2.ZERO
## Radians, clockwise on screen. 0 is the way it lies on the shelf.
var theta: float = 0.0
var omega: float = 0.0
## The angle the tongs try to hold (A and D move it).
var theta_target: float = 0.0
## Where on the head the tongs hold it, relative to the centre of mass (head level).
var grab_local := Vector2.ZERO
var pivot := Vector2.ZERO
var pivot_vel := Vector2.ZERO
var tongs_target := Vector2.ZERO
var turn_input: int = 0
var _turn_dir: int = 0
## True while Shift is held: the head keeps its angle (no turning, no swinging). It still moves
## with the mouse.
var steady: bool = false
## True while Shift is held with the tongs empty: the head's parts (its squares) and how hard
## each one is show over the painted head. Hidden the rest of the time, and always while the head
## is held. Visual only.
var inspecting: bool = false
var _shift_down: bool = false
## 0 to 1: how firmly the tongs grip (1 with the best tongs).
var grip_strength: float = 1.0
## Biggest up-and-down bob the tongs give, in world units (0 with the best tongs).
var sway_amplitude: float = 0.0
var _sway_phase_a: float = 0.0
var _sway_phase_b: float = 0.0
## How many hot blocks under the surface make the oil boil fully (from the quench tank grade).
var boil_blocks_for_full: float = 14.0

# --- The buckets ------------------------------------------------------------------------------
var buckets: Array[Bucket] = []
var scroll_input: int = 0
var rail_offset: float = 0.0
var rail_vel: float = 0.0
var rail_accel: float = 0.0
var rail_min: float = 0.0
var rail_max: float = 0.0

# --- Results so far ---------------------------------------------------------------------------
## 0 to stress_to_crack. The stress gauge.
var stress: float = 0.0
## Where the stress came from: thermal shock, boiling, and hot parts next to quenched ones.
var stress_sources := {"shock": 0.0, "boil": 0.0, "gradient": 0.0}
var cracked: bool = false
## Quenches left in the oil tank (the station's lasting state).
var oil_left: int = 0
var oil_taken: bool = false
var media_used: Array[StringName] = []
var mouse_world := Vector2(-1000, -1000)

var _acc: float = 0.0
var _step_time: float = 0.0
var _keys_held := {}
var _was_in := {}
var _bubble_timer: float = 0.0
var _band_timer: float = 0.0
var _splash_timer: float = 0.0
var _out_of_stamina: bool = false
var _fx_rng := RandomNumberGenerator.new()
## Cosmetic steam, bubble and droplet particles in world units: {pos, vel, life, max_life, size, kind}.
var _particles: Array[Dictionary] = []
var _crack_flash: float = 0.0
## Presentation clock for the ripple pulse (S09-quenching).
var _ripple_time: float = 0.0
## The tanks' painted front trim, drawn over the head (and under its hardness marks, tongs and
## steam), clipped to the scene. Null when the art is missing.
var _tank_front: Control = null


# --- Contract -----------------------------------------------------------------------------------

## Degrees the head always starts above the material's quench minimum.
const MIN_START_MARGIN := 100.0


func _start() -> void:
	cfg = context.config as QuenchingConfig
	if cfg == null:
		cfg = QuenchingConfig.new()
	# The forge tier widens or narrows the green band used for judging (A forge: as
	# configured). The metal itself behaves the same: physics reads physics_cfg.
	physics_cfg = cfg
	cfg = cfg.scaled_for_tolerance(context.tolerance())
	CraftAudio.register_cues(CUE_DIR)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_fx_rng.seed = context.rng_seed + 1
	var rng := RandomNumberGenerator.new()
	rng.seed = context.rng_seed
	_sway_phase_a = rng.randf() * TAU
	_sway_phase_b = rng.randf() * TAU
	sway_amplitude = cfg.tongs_bob_max * clampf(context.sway(&"tongs"), 0.0, 1.0)
	grip_strength = 1.0 - (1.0 - cfg.grip_share_worst_tongs) * clampf(context.sway(&"tongs"), 0.0, 1.0)
	boil_blocks_for_full = context.implement(&"quench_tank").by_precision(cfg.boil_blocks_for_full, cfg.boil_blocks_for_full_worst_tank)
	oil_left = cfg.oil_flask_quenches
	if context.station != null:
		oil_left = int(context.station.state.get(OIL_STATE_KEY, cfg.oil_flask_quenches))
	_build_head()
	_build_head_art()
	_build_buckets()
	_build_tank_front()
	message = "Click the head to grab it with the tongs. The middle balances best."
	queue_redraw()


func _tick(dt: float) -> void:
	_acc += dt
	while _acc >= STEP and running:
		_acc -= STEP
		_step(STEP)
	if running and hold == Hold.HELD and not spend_stamina_for(&"quench_per_second", dt):
		if not _out_of_stamina:
			_out_of_stamina = true
			message = "Out of working stamina and mana: Rascal's arms are tiring."
	_tick_fx(dt)
	_update_head_art()
	_update_tank_front()
	queue_redraw()


func _guide_lines() -> Array[String]:
	var c := cfg if cfg != null else QuenchingConfig.new()
	var lines: Array[String] = [
		"Click the head to grab it with the tongs where the mouse is. Grab it near the middle: grab one end and the other end sags.",
		"Move the mouse to carry it. Hold A or D to turn it. Click again to let go (over the shelf to put it back).",
		"When you are not holding it, A and D slide the oil tank and the water bucket along the rail. Stop gently or they slosh and spill.",
		"A part hardens only while it is under the liquid. Thin parts harden fast, thick parts slowly. Out of the liquid it cools in open air.",
		"Lift each part out when it reaches the centre line, %d (green band %d to %d). Below %d is too soft, above %d brittle." % [roundi(c.target_centre), roundi(c.target_min), roundi(c.target_max), roundi(c.acceptable_min), roundi(c.acceptable_max)],
		"For a pickaxe: dip the tips a little and lift out, then flip it over and dip the middle.",
		"The oil boils harder the more hot metal is in it. Boiling slows hardening and builds stress. Water hardens fast but stresses the metal.",
		"While you hold it, Shift locks the head's angle: it will not turn or swing, but still moves with the mouse.",
		"With the tongs empty, hold Shift to see the head's parts and how hard each one is.",
		"A part in the green is slow to change, and a part being quenched hardens its neighbours a little, so a careful dip evens out.",
		"Press Enter or click Done when every part is in the green. An S needs at least 98% accuracy (the precision shown on the right); half green with the rest in the yellow is still an A. Mostly green is never an F.",
	]
	if context != null and context.material != null:
		lines.append("Dip each part before it cools below %d degrees in open air, or it cannot harden." % roundi(_min_temperature()))
	return lines


# --- Setup --------------------------------------------------------------------------------------

func _build_head() -> void:
	shape_name = _shape_for_recipe()
	var rows := cfg.shape_rows(shape_name)
	var cells: Array[Vector2i] = []
	var index := {}
	for y in rows.size():
		var row := rows[y]
		for x in row.length():
			var ch := row[x]
			if ch in ["1", "2", "3"]:
				index[Vector2i(x, y)] = cells.size()
				cells.append(Vector2i(x, y))
				blk_cell.append(Vector2i(x, y))
				blk_thick.append(int(ch))
	var cs := cfg.cell_size
	var centre := Vector2.ZERO
	for c in cells:
		centre += Vector2(c) * cs
	centre /= maxf(cells.size(), 1)
	for c in cells:
		blk_local.append(Vector2(c) * cs - centre)
		blk_temp.append(_start_temperature())
		blk_hard.append(0.0)
		blk_sub.append(0.0)
		blk_medium.append(&"")
		blk_dipped.append(0)
		blk_missed.append(0)
	for c in cells:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			if index.has(c + d):
				pairs.append(index[c])
				pairs.append(index[c + d])
	handling = context.handling()
	mass = block_mass() * cells.size()
	inertia = 0.0
	for p in blk_local:
		inertia += block_mass() * (p.length_squared() + cs * cs / 6.0)
	# Lying on the shelf, level, toward its left end.
	var lowest := 0.0
	var left := 0.0
	for p in blk_local:
		lowest = maxf(lowest, p.y + cs * 0.5)
		left = minf(left, p.x - cs * 0.5)
	body_pos = Vector2(SHELF.position.x + 10.0 - left, SHELF.position.y - lowest)
	hold = Hold.RESTING
	rest_on = &"shelf"


func _shape_for_recipe() -> StringName:
	if context.step != null and context.step.params.has("quench_shape"):
		return StringName(context.step.params["quench_shape"])
	if context.recipe != null:
		for s in context.recipe.steps:
			if s != null and s.params.has("shape") and cfg.shapes.has(StringName(s.params["shape"])):
				return StringName(s.params["shape"])
	return cfg.fallback_shape


func _build_buckets() -> void:
	var x := BUCKET_HOME_X
	for id in MEDIA:
		var b := Bucket.new()
		b.id = id
		b.rail_x = x
		b.width = cfg.bucket_inner_width
		b.depth = cfg.bucket_depth
		var n := maxi(cfg.fluid_columns, 4)
		var level := cfg.bucket_fill * b.depth
		if id == &"oil" and not oil_available():
			level = 0.0
		b.h.resize(n)
		b.v.resize(n)
		for i in n:
			b.h[i] = level
			b.v[i] = 0.0
		b.start_volume = cfg.bucket_fill * b.depth * b.width
		b.bath_start = cfg.oil_bath_start if id == &"oil" else cfg.water_bath_start
		b.bath = b.bath_start
		buckets.append(b)
		x += b.width + 2.0 * WALL + cfg.bucket_gap
	# The rail can bring each bucket's middle to BUCKET_HOME_X.
	rail_max = 0.0
	rail_min = BUCKET_HOME_X - buckets[-1].rail_x


# --- Player actions (the mouse, the keys and scripted players all call these) -------------------

## Grabs the head with the tongs at `at` (world units). False if `at` is not on the head.
func grab(at: Vector2) -> bool:
	if not accepting_input() or hold == Hold.HELD:
		return false
	var i := block_at(at)
	if i < 0:
		play_sound(&"quench_refused")
		return false
	# Hold exactly where the click was, clamped onto the block that was hit.
	var local := (at - body_pos).rotated(-theta)
	var half := cfg.cell_size * 0.5
	local.x = clampf(local.x, blk_local[i].x - half, blk_local[i].x + half)
	local.y = clampf(local.y, blk_local[i].y - half, blk_local[i].y + half)
	grab_local = local
	pivot = body_pos + local.rotated(theta)
	pivot_vel = body_vel
	tongs_target = pivot
	theta_target = theta
	omega = 0.0 if hold == Hold.RESTING else omega
	hold = Hold.HELD
	rest_on = &""
	_refresh_inspecting()
	play_sound(&"quench_select")
	message = "Carry it with the mouse. Hold A or D to turn it. Dip the parts that need hardening."
	queue_redraw()
	return true


## Opens the tongs. Over the shelf the head is put back; anywhere else it drops.
func release() -> void:
	if not accepting_input() or hold != Hold.HELD:
		return
	hold = Hold.FALLING
	steady = false
	_refresh_inspecting()
	body_vel = pivot_vel
	turn_input = 0
	play_sound(&"quench_lift")
	message = "Let go. A and D slide the buckets now. Press Enter when every part is in the green."
	queue_redraw()


## Moves the hand holding the tongs toward `pos` (world units). The head follows with its weight.
func move_tongs(pos: Vector2) -> void:
	if not accepting_input():
		return
	tongs_target = Vector2(clampf(pos.x, 0.0, WORLD.x), clampf(pos.y, 0.0, WORLD.y))


## -1 (A), 0 or 1 (D). While the head is held this turns it; when let go, the angle settles on
## the next turn_snap_degrees.
func set_turn(dir: int) -> void:
	dir = clampi(dir, -1, 1)
	if dir == turn_input:
		return
	if dir == 0:
		_snap_turn()
	else:
		_turn_dir = dir
	turn_input = dir


## Shift: lock the head's angle (no turning, no swinging) while `on`. It still follows the mouse
## up, down, left and right.
func set_steady(on: bool) -> void:
	if on == steady:
		return
	steady = on
	if on:
		theta_target = theta
		omega = 0.0
	queue_redraw()


## Shift with the tongs empty: show the head's parts and their hardness while `on`. Visual only.
## Ignored while the head is held (Shift locks the angle then).
func set_inspecting(on: bool) -> void:
	on = on and hold != Hold.HELD
	if on == inspecting:
		return
	inspecting = on
	queue_redraw()
	if _head_overlay != null:
		_head_overlay.queue_redraw()


func _refresh_inspecting() -> void:
	set_inspecting(_shift_down)


## Turns the held head by one snap step, like a quick tap of A or D.
func tap_turn(dir: int) -> void:
	if hold != Hold.HELD or dir == 0 or steady:
		return
	theta_target += signf(dir) * deg_to_rad(maxf(cfg.turn_snap_degrees, 0.5))
	theta_target = deg_to_rad(snappedf(rad_to_deg(theta_target), maxf(cfg.turn_snap_degrees, 0.5)))


## -1 (A: buckets slide left), 0 or 1 (D: right). Only works while nothing is held.
func set_scroll(dir: int) -> void:
	scroll_input = clampi(dir, -1, 1)


## Ends the step and judges every block.
func finish() -> void:
	if not accepting_input():
		return
	finished_by_player = true
	_judge()


# --- Read-outs (drawn on screen; scripted players read them too) --------------------------------

func block_count() -> int:
	return blk_local.size()


## World position of block `i`'s centre.
func block_world(i: int) -> Vector2:
	return body_pos + blk_local[i].rotated(theta)


## Block `i` relative to the tongs (where it would be with the tongs at the origin), at angle `angle`.
func block_from_grip(i: int, angle: float) -> Vector2:
	return (blk_local[i] - grab_local).rotated(angle)


## True if block `i` can still harden (it went into a liquid before it cooled too far).
func can_harden(i: int) -> bool:
	return blk_missed[i] == 0


## The block under `at` (world units), or -1.
func block_at(at: Vector2) -> int:
	var local := (at - body_pos).rotated(-theta)
	var reach := cfg.cell_size * (0.5 + cfg.grab_reach_cells)
	var best := -1
	var best_d := INF
	for i in blk_local.size():
		var d := local - blk_local[i]
		if absf(d.x) <= reach and absf(d.y) <= reach and d.length() < best_d:
			best_d = d.length()
			best = i
	return best


## The point on the head nearest its centre of mass: where it balances in the tongs.
func balance_point() -> Vector2:
	var best := Vector2.ZERO
	var best_d := INF
	var half := cfg.cell_size * 0.5
	for p in blk_local:
		var q := Vector2(clampf(0.0, p.x - half, p.x + half), clampf(0.0, p.y - half, p.y + half))
		if q.length() < best_d:
			best_d = q.length()
			best = q
	return body_pos + best.rotated(theta)


func bucket(id: StringName) -> Bucket:
	for b in buckets:
		if b.id == id:
			return b
	return null


## The bucket's inside, in world units, where it is on the rail now.
func bucket_inner(b: Bucket) -> Rect2:
	return Rect2(b.rail_x + rail_offset - b.width * 0.5, RIM_Y, b.width, b.depth)


## Rail offset that brings bucket `id`'s middle to x = BUCKET_HOME_X.
func rail_offset_for(id: StringName) -> float:
	var b := bucket(id)
	return BUCKET_HOME_X - b.rail_x if b != null else 0.0


## World y of the liquid surface at world x (the mean level if `x` is outside the bucket).
func surface_y(b: Bucket, x: float) -> float:
	var r := bucket_inner(b)
	var col := int((x - r.position.x) / b.dx())
	if col < 0 or col >= b.h.size():
		return r.end.y - (b.mean_height() + b.displaced)
	return r.end.y - (b.h[col] + b.displaced)


## World y of the bucket's mean liquid level, the head's displacement included.
func level_y(id: StringName) -> float:
	var b := bucket(id)
	return bucket_inner(b).end.y - (b.mean_height() + b.displaced)


## True if there is oil to quench in (the tank, or a flask to refill it).
func oil_available() -> bool:
	return context.practice or oil_taken or oil_left > 0 or consumable_count(cfg.oil_item) > 0


## Blocks under a liquid right now.
func submerged_count() -> int:
	var n := 0
	for s in blk_sub:
		if s > 0.01:
			n += 1
	return n


## Hardness gained per second by block `i` right now.
func hardening_per_second(i: int) -> float:
	if blk_sub[i] <= 0.0 or blk_missed[i] != 0:
		return 0.0
	var b := bucket(blk_medium[i])
	var boil := b.boil if b != null else 0.0
	return cfg.hardness_per_second * cfg.hardening_rate(blk_medium[i]) * cfg.thickness_hardening(blk_thick[i]) * quench_share(blk_sub[i]) * (1.0 - cfg.boil_hardening_slowdown * boil) * green_relax(blk_hard[i])


## How much of its normal hardening a block still takes at hardness `h`: all of it below the green
## band, easing down across the band to green_hardening_share at the centre line and above. Metal
## already in the green is slow to change, which makes the timing forgiving.
func green_relax(h: float) -> float:
	if h <= physics_cfg.target_min:
		return 1.0
	return lerpf(1.0, cfg.green_hardening_share, clampf((h - physics_cfg.target_min) / maxf(cfg.target_centre - physics_cfg.target_min, 0.001), 0.0, 1.0))


## How much of a block's full hardening it gets when `sub` of it is under the surface: a block
## mostly under counts fully, one barely touching hardly at all.
func quench_share(sub: float) -> float:
	return clampf((sub - 0.25) / 0.5, 0.0, 1.0)


## The tongs' own bob at minigame time `t`, before the player's correction (world units, down is
## positive). Move the mouse against it to hold the head still.
func drift_at(t: float) -> Vector2:
	if sway_amplitude <= 0.0:
		return Vector2.ZERO
	var slow := sin(TAU * t / maxf(cfg.bob_cycle_seconds, 0.01) + _sway_phase_a)
	var quick := sin(TAU * t / maxf(cfg.bob_wobble_cycle_seconds, 0.01) + _sway_phase_b)
	return Vector2(0.0, sway_amplitude * ((1.0 - cfg.bob_wobble_share) * slow + cfg.bob_wobble_share * quick))


## Precision the step would get if finished now (0 to 1).
func final_precision() -> float:
	return clampf(mean_block_score() - cfg.stress_penalty(stress), 0.0, 1.0)


func mean_block_score() -> float:
	if blk_hard.is_empty():
		return 0.0
	var total := 0.0
	for h in blk_hard:
		total += cfg.hardness_score(h)
	return total / blk_hard.size()


## {"soft": n, "band": n, "ok": n, "brittle": n, "missed": n}
func block_summary() -> Dictionary:
	var out := {"soft": 0, "band": 0, "ok": 0, "brittle": 0, "missed": 0}
	for i in blk_hard.size():
		var h := blk_hard[i]
		if h < cfg.acceptable_min:
			out.soft += 1
		elif h > cfg.acceptable_max:
			out.brittle += 1
		elif h >= cfg.target_min and h <= cfg.target_max:
			out.band += 1
		else:
			out.ok += 1
		if blk_missed[i] != 0:
			out.missed += 1
	return out


## The medium the Guide recommends for this material (oil for Boughsteel).
func recommended_medium() -> StringName:
	if context.material != null and context.material.quench_medium != &"":
		return context.material.quench_medium
	return &"oil"


# --- Simulation ---------------------------------------------------------------------------------

func _step(h: float) -> void:
	_step_time += h
	_step_rail(h)
	_step_turn(h)
	_update_submersion()
	match hold:
		Hold.HELD:
			_step_held(h)
		Hold.FALLING:
			_step_falling(h)
		Hold.RESTING:
			if rest_on in MEDIA:
				body_pos.x += rail_vel * h
	_resolve_collisions()
	_update_submersion()
	for b in buckets:
		_step_fluid(b, h)
	_step_heat(h)
	_step_stress(h)
	_step_sounds(h)


## Mass of one block of this workpiece (block_mass x the material's mass multiplier).
func block_mass() -> float:
	return cfg.block_mass * handling.mass


func _step_rail(h: float) -> void:
	var before := rail_vel
	var dir := scroll_input if hold != Hold.HELD else 0
	if dir != 0:
		rail_vel = clampf(rail_vel + dir * cfg.scroll_accel * h, -cfg.scroll_max_speed, cfg.scroll_max_speed)
	else:
		rail_vel = move_toward(rail_vel, 0.0, cfg.scroll_friction * h)
	rail_offset += rail_vel * h
	if rail_offset > rail_max:
		rail_offset = rail_max
		rail_vel = -rail_vel * cfg.scroll_bounce if rail_vel > 0.0 else rail_vel
	elif rail_offset < rail_min:
		rail_offset = rail_min
		rail_vel = -rail_vel * cfg.scroll_bounce if rail_vel < 0.0 else rail_vel
	rail_accel = (rail_vel - before) / h


func _step_turn(h: float) -> void:
	if hold != Hold.HELD or turn_input == 0 or steady:
		return
	theta_target += turn_input * deg_to_rad(cfg.turn_degrees_per_second * handling.speed) * h


func _snap_turn() -> void:
	var step := maxf(cfg.turn_snap_degrees, 0.5)
	var deg := rad_to_deg(theta_target)
	deg = ceilf(deg / step - 0.001) * step if _turn_dir > 0 else floorf(deg / step + 0.001) * step
	theta_target = deg_to_rad(deg)


func _step_held(h: float) -> void:
	var k_hand := cfg.hand_stiffness / maxf(mass, 0.3)
	var a := (tongs_target + drift_at(_step_time) - pivot) * k_hand - pivot_vel * 2.0 * sqrt(k_hand)
	a = a.limit_length(cfg.hand_max_accel / maxf(mass, 0.3))
	var g := Vector2(0.0, cfg.gravity)
	# The liquid lifts and drags each part that is in it.
	var torque := 0.0
	var drag_total := Vector2.ZERO
	for i in blk_local.size():
		if blk_sub[i] <= 0.0:
			continue
		var r := (blk_local[i] - grab_local).rotated(theta)
		var vel := pivot_vel + Vector2(-r.y, r.x) * omega
		var f := Vector2(0.0, -cfg.buoyancy(blk_medium[i]) * cfg.block_mass * cfg.gravity * blk_sub[i])
		var drag := -vel * cfg.liquid_drag * cfg.block_mass * blk_sub[i]
		drag_total += drag
		torque += r.cross(f + drag)
	a += drag_total / mass
	pivot_vel += a * h
	if not handling.is_reference():
		pivot_vel = pivot_vel.limit_length(cfg.hand_max_speed * handling.speed)
	pivot += pivot_vel * h
	if steady:
		# Shift locks the angle: the head moves with the hand but does not turn or swing.
		omega = 0.0
		body_pos = pivot - grab_local.rotated(theta)
		body_vel = pivot_vel
		return
	# The head swings about the tongs: gravity (and the hand's own acceleration) pull its centre
	# of mass, the grip pulls it back toward the angle you set.
	var k_grip := cfg.grip_stiffness * grip_strength
	var r_com := -grab_local.rotated(theta)
	var i_pivot := inertia + mass * grab_local.length_squared()
	var c_grip := 2.0 * cfg.grip_damping_ratio * sqrt(k_grip * i_pivot)
	torque += r_com.cross((g - a) * mass)
	torque += k_grip * (theta_target - theta) - c_grip * omega
	omega += torque / i_pivot * h
	theta += omega * h
	body_pos = pivot - grab_local.rotated(theta)
	body_vel = pivot_vel


func _step_falling(h: float) -> void:
	var force := Vector2(0.0, cfg.gravity * mass)
	var torque := 0.0
	for i in blk_local.size():
		if blk_sub[i] <= 0.0:
			continue
		var r := blk_local[i].rotated(theta)
		var vel := body_vel + Vector2(-r.y, r.x) * omega
		var f := Vector2(0.0, -cfg.buoyancy(blk_medium[i]) * cfg.block_mass * cfg.gravity * blk_sub[i]) - vel * cfg.liquid_drag * cfg.block_mass * blk_sub[i]
		force += f
		torque += r.cross(f)
	body_vel += force / mass * h
	body_pos += body_vel * h
	omega += torque / inertia * h
	omega *= exp(-1.5 * h)
	theta += omega * h


func _solids() -> Array:
	var out := [[SHELF, &"shelf"], [Rect2(-200.0, FLOOR_Y, WORLD.x + 400.0, 200.0), &"floor"]]
	for b in buckets:
		var r := bucket_inner(b)
		out.append([Rect2(r.position.x - WALL, r.position.y, WALL, r.size.y + WALL), b.id])
		out.append([Rect2(r.end.x, r.position.y, WALL, r.size.y + WALL), b.id])
		out.append([Rect2(r.position.x - WALL, r.end.y, r.size.x + 2.0 * WALL, WALL), b.id])
	return out


## Pushes the head out of the shelf, the floor and the bucket walls.
func _resolve_collisions() -> void:
	var solids := _solids()
	var half := cfg.cell_size * 0.5
	for _iter in 4:
		var best_push := Vector2.ZERO
		var best_owner: StringName = &""
		for i in blk_local.size():
			var c := block_world(i)
			var box := Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0)
			for s in solids:
				var r: Rect2 = s[0]
				if not box.intersects(r):
					continue
				var push_l := r.position.x - box.end.x
				var push_r := r.end.x - box.position.x
				var push_u := r.position.y - box.end.y
				var push_d := r.end.y - box.position.y
				var px := push_l if absf(push_l) < absf(push_r) else push_r
				var py := push_u if absf(push_u) < absf(push_d) else push_d
				var push := Vector2(px, 0.0) if absf(px) < absf(py) else Vector2(0.0, py)
				if push.length() > best_push.length():
					best_push = push
					best_owner = s[1]
		if best_push == Vector2.ZERO:
			return
		body_pos += best_push
		var n := best_push.normalized()
		if hold == Hold.HELD:
			pivot += best_push
			if pivot_vel.dot(n) < 0.0:
				pivot_vel -= n * pivot_vel.dot(n)
			body_vel = pivot_vel
		elif hold == Hold.FALLING:
			if body_vel.dot(n) < 0.0:
				body_vel -= n * body_vel.dot(n)
			if best_push.y < 0.0:
				hold = Hold.RESTING
				rest_on = best_owner
				body_vel = Vector2.ZERO
				omega = 0.0
				if rest_on == &"shelf":
					message = "Back on the shelf. Click it to grab it again, or press Enter to finish."


func _update_submersion() -> void:
	var half := cfg.cell_size * 0.5
	for b in buckets:
		b.head_share = 0.0
	for i in blk_local.size():
		blk_sub[i] = 0.0
		blk_medium[i] = &""
		var c := block_world(i)
		for b in buckets:
			var r := bucket_inner(b)
			if c.x < r.position.x or c.x > r.end.x or c.y + half < RIM_Y - b.depth:
				continue
			var s := surface_y(b, c.x)
			var sub := clampf((c.y + half - s) / cfg.cell_size, 0.0, 1.0)
			if sub > 0.0:
				blk_sub[i] = sub
				blk_medium[i] = b.id
				b.head_share += sub
			break
	var n := maxf(blk_local.size(), 1)
	for b in buckets:
		b.displaced = b.head_share * cfg.cell_size * cfg.cell_size / b.width
		b.head_share /= n


func _step_fluid(b: Bucket, h: float) -> void:
	var n := b.h.size()
	var dx := b.dx()
	var c2 := cfg.wave_speed * cfg.wave_speed / (dx * dx)
	var r := bucket_inner(b)
	# Waves from the head moving through the liquid.
	var kick := 0.0
	for i in blk_local.size():
		if blk_medium[i] != b.id:
			continue
		var col := clampi(int((block_world(i).x - r.position.x) / dx), 0, n - 1)
		var dv := body_vel.y * cfg.splash_gain * blk_sub[i] * h * 20.0
		b.v[col] += dv
		kick += dv
	var noise_total := 0.0
	var acc := PackedFloat32Array()
	acc.resize(n)
	for i in n:
		var hl := b.h[maxi(i - 1, 0)]
		var hr := b.h[mini(i + 1, n - 1)]
		var a := c2 * (hl + hr - 2.0 * b.h[i]) - cfg.wave_damping * b.v[i]
		# Sliding the buckets tips the liquid toward the back.
		a -= rail_accel * cfg.slosh_gain * (((i + 0.5) / n) - 0.5) * 2.0
		if b.boil > 0.0 and b.h[i] > 0.0:
			var kickn := _fx_rng.randf_range(-1.0, 1.0) * b.boil * cfg.boil_agitation
			a += kickn * 10.0
			noise_total += kickn * 10.0
		acc[i] = a
	var mean_fix := noise_total / n
	for i in n:
		b.v[i] += (acc[i] - mean_fix) * h - kick / n
		b.h[i] = maxf(0.0, b.h[i] + b.v[i] * h)
	# Over the rim it goes.
	for i in n:
		var over := b.h[i] + b.displaced - b.depth
		if over > 0.0:
			b.h[i] -= minf(over, b.h[i])
			b.spilled += over * dx
			if b.v[i] > 0.0:
				b.v[i] *= 0.5
			if _splash_timer <= 0.0:
				_splash_timer = 0.25
				play_sound(&"quench_stir")
			var x := r.position.x + (i + 0.5) * dx
			var out_dir := -1.0 if i < n / 2 else 1.0
			_particles.append({"pos": Vector2(x, RIM_Y - 2.0), "vel": Vector2(out_dir * _fx_rng.randf_range(40, 160), -_fx_rng.randf_range(60, 200)),
				"life": 0.0, "max_life": 0.9, "size": _fx_rng.randf_range(3, 6), "kind": 2, "medium": b.id})


func _step_heat(h: float) -> void:
	var min_t := _min_temperature()
	var heat_in := {}
	var hot := {}
	for b in buckets:
		heat_in[b.id] = 0.0
		hot[b.id] = 0.0
	for i in blk_local.size():
		var t := blk_temp[i]
		var cool_f := cfg.thickness_cooling(blk_thick[i])
		var sub := blk_sub[i]
		var lost := 0.0
		if sub > 0.0:
			var b := bucket(blk_medium[i])
			var before_h := blk_hard[i]
			blk_hard[i] = minf(100.0, blk_hard[i] + hardening_per_second(i) * h)
			if before_h < cfg.target_min and blk_hard[i] >= cfg.target_min and _band_timer <= 0.0:
				_band_timer = 0.3
				play_sound(&"quench_band")
			lost = (t - b.bath) * minf(1.0, cfg.liquid_cool(b.id) * cool_f * sub * h)
			heat_in[b.id] += lost
			hot[b.id] += sub * clampf((t - b.bath) / 900.0, 0.0, 1.0)
			blk_dipped[i] = 1
			if not media_used.has(b.id):
				media_used.append(b.id)
		var air := cfg.air_cool_per_second * cool_f * (1.0 - sub) * h
		blk_temp[i] = maxf(20.0, t - lost - air)
		if blk_dipped[i] == 0 and blk_missed[i] == 0 and blk_temp[i] < min_t:
			blk_missed[i] = 1
	# A block being quenched draws the heat out of its neighbours too, so they harden a little
	# along with it. Far less so for a neighbour already in the green.
	if cfg.neighbour_hardening_share > 0.0:
		var rates := PackedFloat32Array()
		rates.resize(blk_local.size())
		for i in blk_local.size():
			rates[i] = hardening_per_second(i)
		for p in range(0, pairs.size(), 2):
			var a := pairs[p]
			var c := pairs[p + 1]
			_spill_into(a, rates[c], h)
			_spill_into(c, rates[a], h)
	# Heat flows between touching blocks.
	var k := cfg.conduction_per_second * h
	for p in range(0, pairs.size(), 2):
		var a := pairs[p]
		var c := pairs[p + 1]
		var flow := (blk_temp[a] - blk_temp[c]) * k
		blk_temp[a] -= flow
		blk_temp[c] += flow
	for b in buckets:
		var fill := maxf(b.fill_share(), 0.15)
		b.bath += heat_in[b.id] * cfg.bath_heat_per_block_degree / fill
		b.bath = move_toward(b.bath, b.bath_start, cfg.bath_cool_per_second * h)
		var target := clampf(hot[b.id] / maxf(boil_blocks_for_full, 0.1), 0.0, 1.0)
		b.boil += (target - b.boil) * clampf(h / maxf(cfg.boil_response_seconds, 0.01), 0.0, 1.0)
		if b.id == &"oil" and b.head_share > 0.0 and not oil_taken:
			_take_oil()


func _spill_into(i: int, neighbour_rate: float, h: float) -> void:
	if neighbour_rate <= 0.0 or blk_missed[i] != 0 or blk_sub[i] >= 0.99:
		return
	var share := cfg.neighbour_hardening_share
	if blk_hard[i] >= physics_cfg.target_min:
		share *= cfg.neighbour_share_when_green
	blk_hard[i] = minf(100.0, blk_hard[i] + neighbour_rate * share * h)
	blk_dipped[i] = 1


func _take_oil() -> void:
	oil_taken = true
	if context.practice:
		return
	if oil_left <= 0:
		if use_consumable(cfg.oil_item, 1):
			oil_left = cfg.oil_flask_quenches
			add_note("Refilled the oil tank with a flask of quenching oil.")
		else:
			return
	oil_left -= 1
	if context.station != null:
		context.station.state[OIL_STATE_KEY] = oil_left


func _step_stress(h: float) -> void:
	for b in buckets:
		if b.head_share <= 0.0:
			continue
		var shock := cfg.shock_stress_per_second(b.id) * b.head_share * h
		var over := clampf((b.boil - cfg.boil_stress_free) / maxf(1.0 - cfg.boil_stress_free, 0.01), 0.0, 1.0)
		var boiling := cfg.stress_rate(b.id) * cfg.boil_stress_per_second * over * over * b.head_share * h
		stress += shock + boiling
		stress_sources.shock += shock
		stress_sources.boil += boiling
	for p in range(0, pairs.size(), 2):
		var d := absf(blk_temp[pairs[p]] - blk_temp[pairs[p + 1]]) - cfg.gradient_free_degrees
		if d > 0.0:
			var g := d / 1000.0 * cfg.gradient_stress_per_second * h
			stress += g
			stress_sources.gradient += g
	if stress >= cfg.stress_to_crack and running:
		stress = cfg.stress_to_crack
		cracked = true
		_crack_flash = 1.0
		play_sound(&"quench_crack")
		message = "Ping! The head cracked: the cooling was too harsh or too uneven."
		_add_common_notes()
		fail(&"cracked", "The head cracked from harsh, uneven cooling. Use oil, keep the bath from boiling hard and dip one part at a time.")


func _step_sounds(h: float) -> void:
	_band_timer -= h
	_splash_timer -= h
	for b in buckets:
		var now_in := b.head_share > 0.0
		var was_in: bool = _was_in.get(b.id, false)
		if now_in and not was_in:
			play_sound(StringName("quench_enter_%s" % b.id))
		elif was_in and not now_in:
			play_sound(&"quench_enter_air")
		_was_in[b.id] = now_in
	if submerged_count() > 0:
		_bubble_timer -= h
		if _bubble_timer <= 0.0:
			_bubble_timer = cfg.bubble_interval_seconds
			play_sound(&"quench_bubble")


func _judge() -> void:
	var n := maxi(blk_hard.size(), 1)
	var s := block_summary()
	_add_common_notes()
	var mostly_green := mostly_green()
	if not mostly_green and float(s.soft) / n > cfg.bad_block_share:
		var why := "%d of %d parts are too soft (below %d) to hold an edge." % [s.soft, n, roundi(cfg.acceptable_min)]
		if s.missed * 2 >= s.soft and s.missed * 2 >= n:
			why = "%d parts cooled below %d degrees in open air before they reached the liquid, so they could not harden." % [s.missed, roundi(_min_temperature())]
		elif media_used.is_empty():
			why = "It only cooled in open air, which is far too slow to harden %s." % (context.material.display_name if context.material else "it")
		elif s.missed * 2 >= s.soft:
			why = "%d parts cooled below %d degrees in open air before they reached the liquid, so they could not harden." % [s.missed, roundi(_min_temperature())]
		message = why
		fail(&"too_soft", why)
		return
	if not mostly_green and float(s.brittle) / n > cfg.bad_block_share:
		message = "%d of %d parts are over %d: the head is brittle and would shatter." % [s.brittle, n, roundi(cfg.acceptable_max)]
		fail(&"too_hard", message)
		return
	var precision := final_precision()
	if mostly_green and precision < cfg.mostly_green_precision_floor:
		precision = cfg.mostly_green_precision_floor
		add_note("Most of it is in the green, so it is graded as a sound head despite the rest.")
	var green_share := float(s.band) / n
	if precision < cfg.s_min_precision - 0.0001:
		result.grade_cap = CraftGrade.A
		add_note("Accuracy %d%%: an S needs at least %d%%." % [floori(precision * 100.0), roundi(cfg.s_min_precision * 100.0)])
	var off_green: int = blk_hard.size() - int(s.band)
	if cfg.s_needs_all_green and float(off_green) / maxf(blk_hard.size(), 1) > cfg.s_off_green_share + 0.0001:
		result.grade_cap = CraftGrade.A
		add_note("More than %d%% of the parts are outside the green, so the best grade is A." % roundi(cfg.s_off_green_share * 100.0))
	if cfg.a_floor_green_share > 0.0 and green_share + 0.0001 >= cfg.a_floor_green_share and s.soft == 0 and s.brittle == 0:
		result.grade_floor = CraftGrade.A
		if s.band < blk_hard.size():
			add_note("At least half the head is in the green and the rest in the yellow: at least an A.")
	message = "Done: %d of %d parts in the green, stress %d." % [s.band, n, roundi(stress)]
	complete(precision)


## True when enough of the head is in the green band that it can never be an F for soft or
## brittle parts (a crack or a timeout still is).
func mostly_green() -> bool:
	return blk_hard.size() > 0 and float(block_summary().band) / blk_hard.size() >= cfg.mostly_green_share


func _add_common_notes() -> void:
	var s := block_summary()
	var n := blk_hard.size()
	var used := []
	for m in media_used:
		used.append(_medium_word(m) + (" (the Guide's choice)" if m == recommended_medium() else ""))
	add_note("Cooled in: %s." % (", ".join(used) if not used.is_empty() else "open air only"))
	add_note("Parts in the green band: %d of %d (soft %d, brittle %d)." % [s.band, n, s.soft, s.brittle])
	if s.missed > 0:
		add_note("Parts that cooled below %d degrees before being dipped: %d." % [roundi(_min_temperature()), s.missed])
	add_note("Average hardness score: %d%%. Stress: %d of %d." % [roundi(mean_block_score() * 100.0), roundi(stress), roundi(cfg.stress_to_crack)])
	if stress > cfg.stress_free:
		var words := {"shock": "thermal shock from the liquid", "boil": "a hard-boiling bath", "gradient": "quenched parts right next to hot ones"}
		var worst := "shock"
		for k in stress_sources:
			if stress_sources[k] > stress_sources[worst]:
				worst = k
		add_note("Most of the stress came from %s." % words[worst])
	for b in buckets:
		if b.spilled > b.start_volume * 0.02:
			add_note("Spilled %d%% of the %s." % [roundi(100.0 * b.spilled / b.start_volume), _medium_word(b.id)])
	if oil_taken and not context.practice:
		add_note("Oil left in the tank: %d of %d quenches." % [oil_left, cfg.oil_flask_quenches])


func _min_temperature() -> float:
	return context.material.value(&"quench_min_temperature", 800.0) if context.material != null else 800.0


## Temperature the head arrives at from the forge: the material's own quench_start_temperature
## (Boughsteel 950, Adamantite 1100), else the config's. It always starts well above the
## material's quench minimum, so no part is already too cold to harden on the first frame.
## (Adamantite once started at 950 against a 950 minimum: every part was marked too cold at
## once, the head went from hot to cold without hardening and the progress bar never moved.)
func _start_temperature() -> float:
	var start := cfg.start_temperature
	if context.material != null:
		start = context.material.value(&"quench_start_temperature", start)
	return maxf(start, _min_temperature() + MIN_START_MARGIN)


func _medium_word(m: StringName) -> String:
	match m:
		&"water": return "water"
		&"oil": return "oil"
	return String(m)


# --- Input --------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_world = screen_to_world(event.position)
		if accepting_input() and hold == Hold.HELD:
			move_tongs(mouse_world)
		return
	if not accepting_input():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		grab_focus()
		if done_button_rect().has_point(event.position):
			finish()
		elif hold == Hold.HELD:
			release()
		else:
			var w := screen_to_world(event.position)
			if grab(w):
				move_tongs(w)
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not accepting_input() or not (event is InputEventKey) or event.echo:
		return
	var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	match key:
		KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT:
			_keys_held[key] = event.pressed
			var dir := 0
			if _keys_held.get(KEY_A, false) or _keys_held.get(KEY_LEFT, false):
				dir -= 1
			if _keys_held.get(KEY_D, false) or _keys_held.get(KEY_RIGHT, false):
				dir += 1
			set_turn(dir if hold == Hold.HELD else 0)
			set_scroll(dir if hold != Hold.HELD else 0)
			get_viewport().set_input_as_handled()
		KEY_SHIFT:
			_shift_down = event.pressed
			set_steady(event.pressed and hold == Hold.HELD)
			_refresh_inspecting()
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			if event.pressed:
				finish()
				get_viewport().set_input_as_handled()


# --- Layout -------------------------------------------------------------------------------------

func _scene_width() -> float:
	return size.x * 0.7


func _world_scale() -> float:
	return minf(_scene_width() / WORLD.x, maxf(size.y - 110.0, 100.0) / WORLD.y)


func _world_origin() -> Vector2:
	var s := _world_scale()
	return Vector2((_scene_width() - WORLD.x * s) * 0.5, 62.0)


func world_to_screen(p: Vector2) -> Vector2:
	return _world_origin() + p * _world_scale()


func screen_to_world(p: Vector2) -> Vector2:
	return (p - _world_origin()) / _world_scale()


func done_button_rect() -> Rect2:
	var x0 := _scene_width()
	return Rect2(x0 + 16.0, size.y - 64.0, size.x - x0 - 32.0, 40.0)


# --- Drawing (placeholder art) ------------------------------------------------------------------

func _tick_fx(dt: float) -> void:
	_ripple_time += dt
	_crack_flash = maxf(0.0, _crack_flash - dt * 1.5)
	for b in buckets:
		if b.head_share <= 0.0 and b.boil < 0.05:
			continue
		var r := bucket_inner(b)
		var want := (b.boil * 40.0 + b.head_share * 20.0) * dt
		while want > 0.0:
			if _fx_rng.randf() < want:
				var x := _fx_rng.randf_range(r.position.x + 10, r.end.x - 10)
				# Bubbles rise from the metal; steam leaves the surface.
				_particles.append({"pos": Vector2(x, surface_y(b, x) - 2.0), "vel": Vector2(_fx_rng.randf_range(-15, 15), -_fx_rng.randf_range(40, 90)),
					"life": 0.0, "max_life": _fx_rng.randf_range(0.6, 1.2), "size": _fx_rng.randf_range(8, 18), "kind": 0, "medium": b.id})
			want -= 1.0
	for i in blk_local.size():
		if blk_sub[i] > 0.0 and _fx_rng.randf() < dt * 6.0 * clampf(blk_temp[i] / 600.0, 0.0, 1.0):
			_particles.append({"pos": block_world(i) + Vector2(_fx_rng.randf_range(-10, 10), 0), "vel": Vector2(0, -_fx_rng.randf_range(60, 120)),
				"life": 0.0, "max_life": 0.35, "size": _fx_rng.randf_range(2, 5), "kind": 1, "medium": blk_medium[i]})
	for p in _particles:
		p.life += dt
		p.pos += p.vel * dt
		if p.kind == 2:
			p.vel.y += cfg.gravity * 0.5 * dt
	_particles = _particles.filter(func(p: Dictionary) -> bool: return p.life < p.max_life)
	if _particles.size() > 400:
		_particles = _particles.slice(_particles.size() - 400)


func _draw() -> void:
	if context == null or cfg == null:
		return
	var font := get_theme_default_font()
	var sw := _scene_width()
	var s := _world_scale()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.08, 0.09))
	var wall := _draw_wall_art()
	# Back wall with the forge glowing, the floor, the rail.
	var forge := _wr(Rect2(860, 60, 120, 220))
	draw_rect(forge, Color(0.28, 0.17, 0.13))
	var mouth := Rect2(forge.position + forge.size * Vector2(0.2, 0.45), forge.size * Vector2(0.6, 0.3))
	draw_rect(mouth, Color(1.0, 0.45, 0.1))
	draw_circle(mouth.get_center(), forge.size.x * 0.6, Color(1.0, 0.45, 0.1, 0.06))
	if not wall:
		draw_rect(_wr(Rect2(-100, FLOOR_Y, WORLD.x + 200, 60)), Color(0.16, 0.13, 0.11))
	draw_line(world_to_screen(Vector2(0, FLOOR_Y - 4)), world_to_screen(Vector2(WORLD.x, FLOOR_Y - 4)), Color(0.35, 0.33, 0.32), 4.0 * s)
	# The shelf.
	draw_rect(_wr(SHELF), Color(0.45, 0.3, 0.17))
	for bx in [SHELF.position.x + 30.0, SHELF.end.x - 40.0]:
		var p := PackedVector2Array([world_to_screen(Vector2(bx, SHELF.end.y)), world_to_screen(Vector2(bx + 12, SHELF.end.y)), world_to_screen(Vector2(bx + 12, SHELF.end.y + 50)), world_to_screen(Vector2(bx, SHELF.end.y + 30))])
		draw_colored_polygon(p, Color(0.32, 0.22, 0.13))
	draw_string(font, world_to_screen(Vector2(SHELF.position.x, SHELF.end.y + 22)), "Shelf", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 0.55, 0.5))
	for b in buckets:
		_draw_bucket(b, font)
	if _head_art == null:
		_draw_head(self, font)
		_draw_particles(self)
	_draw_offscreen_hints(font)
	draw_rect(Rect2(0, 0, sw, 58), Color(0.09, 0.08, 0.09, 0.9))
	draw_string(font, Vector2(18, 26), message, HORIZONTAL_ALIGNMENT_LEFT, sw - 30, 17, Color(0.95, 0.92, 0.85))
	var guide := "Guide: oil for %s. Each part to hardness %d, then lift it out." % [context.material.display_name if context.material else "this", roundi(cfg.target_centre)]
	draw_string(font, Vector2(18, 48), guide, HORIZONTAL_ALIGNMENT_LEFT, sw - 30, 13, Color(0.7, 0.72, 0.78))
	_draw_controls(font)
	_draw_panel(font)
	if _crack_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.35 * _crack_flash))


## Steam, bubbles and drops. Drawn over the head: by the head's art layer when it has one.
func _draw_particles(ci: CanvasItem) -> void:
	var s := _world_scale()
	for p in _particles:
		var a: float = 1.0 - p.life / p.max_life
		var pos := world_to_screen(p.pos)
		match int(p.kind):
			0:
				ci.draw_circle(pos, p.size * s * (1.0 + p.life), Color(0.9, 0.9, 0.95, 0.22 * a))
			1:
				ci.draw_arc(pos, p.size * s, 0, TAU, 10, Color(0.85, 0.9, 1.0, 0.6 * a), 1.0)
			2:
				ci.draw_circle(pos, p.size * s, _liquid_colour(p.medium).lightened(0.1) * Color(1, 1, 1, a))


func _wr(r: Rect2) -> Rect2:
	return Rect2(world_to_screen(r.position), r.size * _world_scale())


func _liquid_colour(m: StringName) -> Color:
	return Color(0.55, 0.38, 0.1, 0.92) if m == &"oil" else Color(0.25, 0.5, 0.85, 0.85)


func _draw_bucket(b: Bucket, font: Font) -> void:
	var r := bucket_inner(b)
	if r.end.x < -40.0 or r.position.x > WORLD.x + 40.0:
		return
	var s := _world_scale()
	var shell := Color(0.24, 0.24, 0.26) if b.id == &"oil" else Color(0.36, 0.25, 0.16)
	var rear := QArt.tex(QArt.TANK_REAR)
	if rear != null:
		# Morrie's rear shell (rim, sides, dark inside) behind the liquid; its sides are the walls.
		var m: Array = QArt.TANK_REAR_MARGINS
		_nine_slice(self, rear, m, _wr(_tank_outer(b)), WALL * s / float(m[0]), _tank_tint(b))
	else:
		draw_rect(_wr(Rect2(r.position.x - WALL, r.position.y, WALL, r.size.y + WALL)), shell)
		draw_rect(_wr(Rect2(r.end.x, r.position.y, WALL, r.size.y + WALL)), shell)
		draw_rect(_wr(Rect2(r.position.x - WALL, r.end.y, r.size.x + 2.0 * WALL, WALL)), shell)
		draw_rect(_wr(r), Color(0.06, 0.06, 0.07))
	# The liquid surface, column by column.
	var pts := PackedVector2Array()
	pts.append(world_to_screen(Vector2(r.position.x, r.end.y)))
	var dx := b.dx()
	for i in b.h.size():
		pts.append(world_to_screen(Vector2(r.position.x + (i + 0.5) * dx, r.end.y - minf(b.h[i] + b.displaced, b.depth))))
	pts.append(world_to_screen(Vector2(r.end.x, r.end.y)))
	if b.mean_height() > 2.0:
		var col := _liquid_colour(b.id)
		col = col.lerp(Color(0.85, 0.5, 0.15, 0.92), clampf((b.bath - b.bath_start) / 120.0, 0.0, 0.5)) if b.id == &"oil" else col
		if not _draw_liquid_art(b, r, pts, col):
			draw_colored_polygon(pts, col)
			draw_polyline(pts.slice(1, pts.size() - 1), col.lightened(0.35), 2.0)
	var label := String(MEDIUM_NAMES[b.id])
	if b.id == recommended_medium():
		label += " (Guide)"
	# Labels sit inside the bucket, near the bottom, over the liquid.
	var lp := world_to_screen(Vector2(r.position.x, r.end.y - 62))
	draw_string(font, lp + Vector2(1, 13), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x * s, 14, Color(0, 0, 0, 0.6))
	draw_string(font, lp + Vector2(0, 12), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x * s, 14, Color(1.0, 0.95, 0.75))
	var info := "%d%% full, %d degrees" % [roundi(100.0 * b.fill_share()), roundi(b.bath)]
	if b.boil > 0.05:
		info += ", boiling %d%%" % roundi(b.boil * 100.0)
	if b.id == &"oil":
		if not oil_available():
			info = "Empty: no quenching oil to refill it"
		elif not context.practice:
			info += "  (tank: %d of %d quenches)" % [oil_left, cfg.oil_flask_quenches]
	draw_string(font, lp + Vector2(1, 29), info, HORIZONTAL_ALIGNMENT_CENTER, r.size.x * s, 12, Color(0, 0, 0, 0.6))
	draw_string(font, lp + Vector2(0, 28), info, HORIZONTAL_ALIGNMENT_CENTER, r.size.x * s, 12, Color(0.95, 0.92, 0.85))


## The painted quench liquid (approved reference art in assets/ui/quench): the body texture fills
## the wave polygon, the surface strip follows the waves, and a ripple ring marks where the head
## is in the liquid (smooth, irregular, then broken as the bath boils). Water uses the blue body;
## oil tints the neutral body. Presentation only: the polygon is the simulation's own columns.
func _draw_liquid_art(b: Bucket, r: Rect2, pts: PackedVector2Array, col: Color) -> bool:
	var water := b.id == &"water"
	var body := UiTheme.tex(UiTokens.QUENCH_BODY if water else UiTokens.QUENCH_BODY_NEUTRAL)
	var surface := UiTheme.tex(UiTokens.QUENCH_SURFACE if water else UiTokens.QUENCH_SURFACE_NEUTRAL)
	if body == null or surface == null:
		return false
	var top := world_to_screen(r.position)
	var span := r.size * _world_scale()
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append(Vector2(clampf((p.x - top.x) / span.x, 0.0, 1.0), clampf((p.y - top.y) / span.y, 0.0, 1.0)))
	var tint := Color(1, 1, 1, col.a) if water else Color(col.r * 1.45, col.g * 1.45, col.b * 1.45, col.a)
	draw_colored_polygon(pts, tint, uvs, body)
	# Surface band, column by column along the waves.
	var band := 14.0 * _world_scale()
	var line := pts.slice(1, pts.size() - 1)
	for i in line.size() - 1:
		var a := line[i]
		var c := line[i + 1]
		var u0 := clampf((a.x - top.x) / span.x, 0.0, 1.0)
		var u1 := clampf((c.x - top.x) / span.x, 0.0, 1.0)
		draw_polygon(PackedVector2Array([a + Vector2(0, -band * 0.35), c + Vector2(0, -band * 0.35), c + Vector2(0, band * 0.65), a + Vector2(0, band * 0.65)]),
			PackedColorArray([tint, tint, tint, tint]), PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)]), surface)
	if b.head_share > 0.0:
		var kind := 0 if b.boil < 0.3 else (1 if b.boil < 0.7 else 2)
		var ripple := UiTheme.tex(UiTokens.QUENCH_RIPPLES[kind])
		if ripple != null:
			# One ring where each part breaks the surface.
			var still := AccessibilitySettings.reduced_effects()
			for i in blk_local.size():
				if blk_medium[i] != b.id or blk_sub[i] <= 0.0 or blk_sub[i] >= 1.0:
					continue
				var x := clampf(block_world(i).x, r.position.x + 20.0, r.end.x - 20.0)
				var at := world_to_screen(Vector2(x, surface_y(b, x)))
				var w := cfg.cell_size * 1.8 * _world_scale()
				var grow := 1.0 if still else 0.85 + 0.15 * sin(_ripple_time * 4.0 + i)
				var size_px := Vector2(w, w * 0.3) * grow
				draw_texture_rect(ripple, Rect2(at - size_px * 0.5, size_px), false, Color(1, 1, 1, 0.7))
	return true


func _draw_head(ci: CanvasItem, font: Font) -> void:
	var s := _world_scale()
	var half := cfg.cell_size * 0.5
	var hover := block_at(mouse_world) if inspecting else -1
	var painted := _head_art != null
	for i in blk_local.size():
		var c := block_world(i)
		var corners := PackedVector2Array()
		for d in [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]:
			corners.append(world_to_screen(c + d.rotated(theta)))
		if not painted:
			ci.draw_colored_polygon(corners, _heat_colour(blk_temp[i]))
		if not inspecting:
			# The parts and their hardness show only with Shift and empty tongs; the painted head
			# carries the look the rest of the time (no squares).
			continue
		# Hardness fill: a bar up the side of the block, coloured by where it stands. Over the
		# painted head it is a lighter mark, so the metal shows through.
		var hf := clampf(blk_hard[i] / 100.0, 0.0, 1.0)
		var state_col := _hardness_colour(i)
		if hf > 0.03:
			var bar := PackedVector2Array()
			for d in [Vector2(-half + 3, half - 3 - (2 * half - 6) * hf), Vector2(-half + 8, half - 3 - (2 * half - 6) * hf), Vector2(-half + 8, half - 3), Vector2(-half + 3, half - 3)]:
				bar.append(world_to_screen(c + d.rotated(theta)))
			ci.draw_colored_polygon(bar, state_col * Color(1, 1, 1, 0.7) if painted else state_col)
		if painted:
			if blk_hard[i] > 1.0:
				var mark := corners.duplicate()
				mark.append(corners[0])
				ci.draw_polyline(mark, state_col * Color(1, 1, 1, 0.35), 1.2)
		else:
			var outline := corners.duplicate()
			outline.append(corners[0])
			ci.draw_polyline(outline, state_col if blk_hard[i] > 1.0 else Color(0.15, 0.1, 0.08), float(blk_thick[i]) * 0.8 + 0.6)
		if blk_missed[i] != 0:
			ci.draw_line(corners[0], corners[2], Color(0.6, 0.7, 1.0, 0.8), 1.5)
	if hover >= 0:
		var c := block_world(hover)
		ci.draw_rect(Rect2(world_to_screen(c - Vector2(half, half)), Vector2(half, half) * 2.0 * s), Color(1, 0.95, 0.6), false, 2.0)
	if hold != Hold.HELD:
		# The balance point: grab here and the head hangs level.
		var bp := world_to_screen(balance_point())
		ci.draw_circle(bp, 5.0, Color(1, 1, 1, 0.8))
		ci.draw_arc(bp, 9.0, 0, TAU, 16, Color(1, 1, 1, 0.6), 1.5)
	else:
		# The tongs: two long arms up and to the right from where they grip.
		var grip := world_to_screen(pivot)
		var hand := grip + Vector2(150, -170) * s
		var tongs_tex := QArt.tex(QArt.TONGS)
		if tongs_tex != null:
			# Morrie's tongs: the jaw on the grip, the handles toward the same hand point.
			var art := QArt.TONGS_HAND - QArt.TONGS_JAW
			var want := hand - grip
			var k := want.length() / art.length()
			ci.draw_set_transform(grip, want.angle() - art.angle(), Vector2(k, k))
			ci.draw_texture(tongs_tex, -QArt.TONGS_JAW)
			ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		else:
			ci.draw_line(grip + Vector2(-4, 3), hand + Vector2(-3, 0), Color(0.55, 0.55, 0.58), 5.0)
			ci.draw_line(grip + Vector2(4, -3), hand + Vector2(3, 0), Color(0.45, 0.45, 0.48), 5.0)
			ci.draw_circle(grip, 6.0, Color(0.3, 0.3, 0.32))
	if cracked and not painted:
		var c := world_to_screen(body_pos)
		ci.draw_line(c + Vector2(-10, -14), c + Vector2(5, 0), Color.BLACK, 3.0)
		ci.draw_line(c + Vector2(5, 0), c + Vector2(-3, 12), Color.BLACK, 3.0)


# --- Painted wall and tanks (Morrie's 08 Quench art) ---------------------------------------------

## The painted wall and floor, laid in world units so its floor meets FLOOR_Y at any window size.
## Returns false (nothing drawn) when the art is missing.
func _draw_wall_art() -> bool:
	var wall := QArt.tex(QArt.WALL)
	if wall == null:
		return false
	var k := WORLD.x / QArt.WALL_PLAYFIELD_PX
	var top := FLOOR_Y - QArt.WALL_FLOOR_PX * k
	var dest := _wr(Rect2(0.0, top, WORLD.x, wall.get_height() * k))
	var src := Rect2(0.0, 0.0, QArt.WALL_PLAYFIELD_PX, wall.get_height())
	# Only inside the scene: never over the step bar above or the side panel.
	var clip := Rect2(Vector2.ZERO, Vector2(_scene_width(), size.y))
	_draw_region_clipped(wall, dest, src, clip)
	if dest.end.y < size.y:
		# A tall window: the floor's last band carries on to the bottom edge.
		var band := Rect2(0.0, wall.get_height() - 60.0, QArt.WALL_PLAYFIELD_PX, 60.0)
		_draw_region_clipped(wall, Rect2(dest.position.x, dest.end.y - 1.0, dest.size.x, size.y - dest.end.y + 1.0), band, clip)
	return true


## The part of `src` that lands inside `clip` when `src` is drawn into `dest`.
func _draw_region_clipped(tex: Texture2D, dest: Rect2, src: Rect2, clip: Rect2) -> void:
	var shown := dest.intersection(clip)
	if shown.size.x <= 0.0 or shown.size.y <= 0.0:
		return
	var per := src.size / dest.size
	draw_texture_rect_region(tex, shown, Rect2(src.position + (shown.position - dest.position) * per, shown.size * per))


## The tank's outside in world units: the inside plus a wall each side and below.
func _tank_outer(b: Bucket) -> Rect2:
	var r := bucket_inner(b)
	return Rect2(r.position.x - WALL, r.position.y, r.size.x + 2.0 * WALL, r.size.y + WALL)


func _tank_tint(b: Bucket) -> Color:
	return QArt.WATER_TANK_TINT if b.id == &"water" else Color.WHITE


## Draws `tex` into `dest` (screen) as a nine-slice: the borders `m` (left, top, right, bottom, in
## texture pixels) are scaled by `k` screen pixels per texture pixel, the middle stretches.
func _nine_slice(ci: CanvasItem, tex: Texture2D, m: Array, dest: Rect2, k: float, modulate: Color) -> void:
	var ts := tex.get_size()
	var sx := [0.0, float(m[0]), ts.x - float(m[2]), ts.x]
	var sy := [0.0, float(m[1]), ts.y - float(m[3]), ts.y]
	var dx := [dest.position.x, dest.position.x + float(m[0]) * k, dest.end.x - float(m[2]) * k, dest.end.x]
	var dy := [dest.position.y, dest.position.y + float(m[1]) * k, dest.end.y - float(m[3]) * k, dest.end.y]
	for j in 3:
		for i in 3:
			var src := Rect2(sx[i], sy[j], sx[i + 1] - sx[i], sy[j + 1] - sy[j])
			var to := Rect2(dx[i], dy[j], dx[i + 1] - dx[i], dy[j + 1] - dy[j])
			if src.size.x <= 0.0 or src.size.y <= 0.0 or to.size.x <= 0.0 or to.size.y <= 0.0:
				continue
			ci.draw_texture_rect_region(tex, to, src, modulate)


## The front trim layer: a child drawn after the painted head, so the head sits behind the tank's
## front posts and rail at whatever depth it is dipped, and before the hardness marks and tongs.
func _build_tank_front() -> void:
	if QArt.tex(QArt.TANK_FRONT) == null:
		return
	_tank_front = Control.new()
	_tank_front.name = "TankFront"
	_tank_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tank_front.clip_contents = true
	_tank_front.draw.connect(_draw_tank_fronts)
	add_child(_tank_front)
	if _head_overlay != null:
		move_child(_tank_front, _head_overlay.get_index())
	_update_tank_front()


func _update_tank_front() -> void:
	if _tank_front == null:
		return
	_tank_front.position = Vector2.ZERO
	_tank_front.size = Vector2(_scene_width(), size.y)
	_tank_front.queue_redraw()


## Each tank's front trim, its bottom on the rear shell's bottom and as wide; its posts stand a
## little above the rim, as painted.
func _draw_tank_fronts() -> void:
	var front := QArt.tex(QArt.TANK_FRONT)
	var rear := QArt.tex(QArt.TANK_REAR)
	if front == null:
		return
	var s := _world_scale()
	var m: Array = QArt.TANK_FRONT_MARGINS
	var k := WALL * s / float(m[0])
	var rise := maxf(0.0, front.get_height() - (rear.get_height() if rear != null else front.get_height())) * k
	for b in buckets:
		var r := bucket_inner(b)
		if r.end.x < -40.0 or r.position.x > WORLD.x + 40.0:
			continue
		var outer := _wr(_tank_outer(b))
		outer = outer.grow_individual(0.0, rise, 0.0, 0.0)
		_nine_slice(_tank_front, front, m, outer, k, _tank_tint(b))


# --- Painted head (Morrie's layers) --------------------------------------------------------------

const HEAD_SHADER := preload("res://features/crafting/minigames/quenching/quench_head.gdshader")

## The painted head and the layer over it (hardness marks, tongs, steam); null for a shape with
## no art, which is drawn as coloured blocks.
var _head_art: Sprite2D = null
var _head_overlay: Node2D = null
var _art_state: Image = null
var _art_state_tex: ImageTexture = null
## For each cell of the state grid, the block whose state it shows (the nearest one).
var _art_cell_block := PackedInt32Array()
## The art's top-left corner, relative to the head's centre (world units, unrotated).
var _art_origin := Vector2.ZERO


func _build_head_art() -> void:
	var prefix: String = cfg.shape_art.get(shape_name, "")
	if prefix == "" or not ResourceLoader.exists(prefix + "_cold.png"):
		return
	var cold: Texture2D = load(prefix + "_cold.png")
	var ppu := maxf(cfg.shape_art_px_per_unit, 0.01)
	var cs := cfg.cell_size
	var art_cells := cold.get_size() / ppu / cs
	var grid := Vector2i(ceili(art_cells.x - 0.001), ceili(art_cells.y - 0.001))
	for c in blk_cell:
		grid = Vector2i(maxi(grid.x, c.x + 1), maxi(grid.y, c.y + 1))
	# Every cell shows its nearest block, so the edge of the art never reads an empty cell.
	_art_cell_block.resize(grid.x * grid.y)
	for y in grid.y:
		for x in grid.x:
			var best := 0
			var best_d := INF
			for i in blk_cell.size():
				var d := Vector2(blk_cell[i] - Vector2i(x, y)).length_squared()
				if d < best_d:
					best_d = d
					best = i
			_art_cell_block[y * grid.x + x] = best
	# Cell (0, 0)'s centre is blk_local of a block there minus its cell offset.
	var cell0 := blk_local[0] - Vector2(blk_cell[0]) * cs
	_art_origin = cell0 - Vector2(cs, cs) * 0.5
	_art_state = Image.create(grid.x, grid.y, false, Image.FORMAT_RGBA8)
	_art_state_tex = ImageTexture.create_from_image(_art_state)
	var mat := ShaderMaterial.new()
	mat.shader = HEAD_SHADER
	mat.set_shader_parameter(&"quenched_tex", load(prefix + "_quenched.png"))
	mat.set_shader_parameter(&"glow_tex", load(prefix + "_glow_mask.png"))
	mat.set_shader_parameter(&"cracks_tex", load(prefix + "_cracks.png"))
	mat.set_shader_parameter(&"state_tex", _art_state_tex)
	mat.set_shader_parameter(&"state_scale", art_cells / Vector2(grid))
	_head_art = Sprite2D.new()
	_head_art.name = "HeadArt"
	_head_art.centered = false
	_head_art.texture = cold
	_head_art.material = mat
	add_child(_head_art)
	_head_overlay = Node2D.new()
	_head_overlay.name = "HeadOverlay"
	_head_overlay.draw.connect(func() -> void:
		_draw_head(_head_overlay, get_theme_default_font())
		_draw_particles(_head_overlay))
	add_child(_head_overlay)
	_update_head_art()


## How strongly part `i` glows (0 to 1) at its temperature: from a dull red at 450 degrees to
## yellow-white at 1000.
func head_glow(i: int) -> float:
	return smoothstep(450.0, 1000.0, blk_temp[i])


## How far part `i` has turned to the quenched look (0 to 1).
func head_quenched_look(i: int) -> float:
	return clampf(blk_hard[i] / maxf(cfg.target_centre, 1.0), 0.0, 1.0)


func _update_head_art() -> void:
	if _head_art == null:
		return
	var w := _art_state.get_width()
	for y in _art_state.get_height():
		for x in w:
			var i := _art_cell_block[y * w + x]
			_art_state.set_pixel(x, y, Color(head_glow(i), head_quenched_look(i), 0.0, 1.0))
	_art_state_tex.update(_art_state)
	var mat := _head_art.material as ShaderMaterial
	mat.set_shader_parameter(&"cracked", 1.0 if cracked else 0.0)
	var s := _world_scale()
	_head_art.position = world_to_screen(body_pos + _art_origin.rotated(theta))
	_head_art.rotation = theta
	_head_art.scale = Vector2.ONE * s / maxf(cfg.shape_art_px_per_unit, 0.01)
	_head_overlay.queue_redraw()


func _hardness_colour(i: int) -> Color:
	var h := blk_hard[i]
	if h > cfg.acceptable_max:
		return Color(1.0, 0.3, 0.3)
	if absf(h - cfg.target_centre) <= cfg.centre_tolerance:
		return Color(1.0, 0.9, 0.4)
	if h >= cfg.target_min and h <= cfg.target_max:
		return Color(0.4, 0.95, 0.45)
	if h >= cfg.acceptable_min:
		return Color(0.85, 0.85, 0.4)
	return Color(0.55, 0.75, 1.0)


func _heat_colour(t: float) -> Color:
	var stops := [[80.0, Color(0.32, 0.32, 0.34)], [500.0, Color(0.45, 0.2, 0.15)], [700.0, Color(0.8, 0.18, 0.08)], [900.0, Color(1.0, 0.5, 0.1)], [1100.0, Color(1.0, 0.85, 0.35)]]
	if t <= stops[0][0]:
		return stops[0][1]
	for i in range(1, stops.size()):
		if t <= stops[i][0]:
			return (stops[i - 1][1] as Color).lerp(stops[i][1], (t - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0]))
	return stops[-1][1]


## Arrows at the screen edge for a bucket that is off screen.
func _draw_offscreen_hints(font: Font) -> void:
	for b in buckets:
		var r := bucket_inner(b)
		var y := RIM_Y - 60.0
		if r.get_center().x > WORLD.x:
			var p := world_to_screen(Vector2(WORLD.x - 10, y))
			draw_colored_polygon(PackedVector2Array([p, p + Vector2(-16, -12), p + Vector2(-16, 12)]), Color(0.95, 0.85, 0.5))
			draw_string(font, p + Vector2(-200, -16), "%s  (A)" % MEDIUM_NAMES[b.id], HORIZONTAL_ALIGNMENT_RIGHT, 180, 13, Color(0.95, 0.85, 0.5))
		elif r.get_center().x < 0.0:
			var p := world_to_screen(Vector2(10, y))
			draw_colored_polygon(PackedVector2Array([p, p + Vector2(16, -12), p + Vector2(16, 12)]), Color(0.95, 0.85, 0.5))
			draw_string(font, p + Vector2(20, -16), "(D)  %s" % MEDIUM_NAMES[b.id], HORIZONTAL_ALIGNMENT_LEFT, 180, 13, Color(0.95, 0.85, 0.5))


## The key strip under the scene: what A and D do right now.
func _draw_controls(font: Font) -> void:
	var sw := _scene_width()
	var y := size.y - 40.0
	draw_rect(Rect2(0, y - 8, sw, 48), Color(0.07, 0.07, 0.08, 0.92))
	var x := 16.0
	var held := hold == Hold.HELD
	x = _key_cap(font, Vector2(x, y), "A", turn_input < 0 or (not held and scroll_input < 0))
	x = _key_cap(font, Vector2(x + 4, y), "D", turn_input > 0 or (not held and scroll_input > 0))
	var what := "turn the head" if held else "slide the buckets"
	draw_string(font, Vector2(x + 8, y + 19), what, HORIZONTAL_ALIGNMENT_LEFT, 160, 14, Color(0.95, 0.9, 0.7))
	x += 150.0
	if held:
		x = _key_cap(font, Vector2(x, y), "Shift", steady)
		draw_string(font, Vector2(x + 8, y + 19), "lock angle", HORIZONTAL_ALIGNMENT_LEFT, 100, 14, Color(0.95, 0.9, 0.7) if steady else Color(0.85, 0.85, 0.85))
		x += 100.0
	else:
		x = _key_cap(font, Vector2(x, y), "Shift", inspecting)
		draw_string(font, Vector2(x + 8, y + 19), "see parts", HORIZONTAL_ALIGNMENT_LEFT, 100, 14, Color(0.95, 0.9, 0.7) if inspecting else Color(0.85, 0.85, 0.85))
		x += 100.0
	x = _key_cap(font, Vector2(x, y), "Click", false)
	draw_string(font, Vector2(x + 8, y + 19), "let go" if held else "grab with the tongs", HORIZONTAL_ALIGNMENT_LEFT, 160, 14, Color(0.85, 0.85, 0.85))
	x += 60.0 if held else 170.0
	x = _key_cap(font, Vector2(x, y), "Enter", false)
	draw_string(font, Vector2(x + 8, y + 19), "done", HORIZONTAL_ALIGNMENT_LEFT, 80, 14, Color(0.85, 0.85, 0.85))


func _key_cap(font: Font, at: Vector2, text: String, lit: bool) -> float:
	var w := maxf(28.0, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 14.0)
	var r := Rect2(at, Vector2(w, 26))
	draw_rect(r, Color(0.95, 0.8, 0.35) if lit else Color(0.22, 0.22, 0.25))
	draw_rect(r, Color(0.6, 0.6, 0.62), false, 1.0)
	draw_string(font, at + Vector2(0, 18), text, HORIZONTAL_ALIGNMENT_CENTER, w, 14, Color(0.1, 0.1, 0.1) if lit else Color(0.95, 0.95, 0.95))
	return at.x + w


func _draw_panel(font: Font) -> void:
	var x0 := _scene_width()
	var pw := size.x - x0
	draw_rect(Rect2(x0, 0, pw, size.y), Color(0.12, 0.11, 0.13))
	var y := 30.0
	draw_string(font, Vector2(x0 + 14, y), "Time %.1f s  (par %.0f s)" % [elapsed(), context.par_seconds], HORIZONTAL_ALIGNMENT_LEFT, pw - 20, 15, Color(0.85, 0.85, 0.9))
	y += 30.0
	var s := block_summary()
	var n := blk_hard.size()
	var rows := [
		[Color(0.4, 0.95, 0.45), "In the green: %d of %d" % [s.band, n]],
		[Color(0.55, 0.75, 1.0), "Too soft yet: %d" % s.soft],
		[Color(1.0, 0.3, 0.3), "Brittle: %d" % s.brittle],
	]
	if s.missed > 0:
		rows.append([Color(0.6, 0.7, 1.0), "Went cold before a dip: %d" % s.missed])
	for row in rows:
		draw_rect(Rect2(x0 + 14, y - 11, 12, 12), row[0])
		draw_string(font, Vector2(x0 + 32, y), row[1], HORIZONTAL_ALIGNMENT_LEFT, pw - 40, 14, Color(0.88, 0.88, 0.9))
		y += 22.0
	y += 8.0
	# Hardness gauge: every block's hardness as a tick on one bar, with the bands.
	var hr := Rect2(x0 + 14, y, pw - 28, 26)
	draw_rect(hr, Color(0.06, 0.06, 0.07))
	_hband(hr, cfg.acceptable_min, cfg.acceptable_max, Color(0.55, 0.5, 0.2, 0.45))
	_hband(hr, cfg.target_min, cfg.target_max, Color(0.25, 0.64, 0.3, 0.8))
	for i in n:
		var hx := hr.position.x + hr.size.x * clampf(blk_hard[i] / 100.0, 0.0, 1.0)
		draw_line(Vector2(hx, hr.position.y + 3), Vector2(hx, hr.end.y - 3), _hardness_colour(i), 2.0)
	var cx := hr.position.x + hr.size.x * cfg.target_centre / 100.0
	draw_line(Vector2(cx, hr.position.y - 4), Vector2(cx, hr.end.y + 4), Color.WHITE, 2.0)
	draw_rect(hr, Color(0.5, 0.5, 0.55), false, 1.0)
	draw_string(font, Vector2(hr.position.x, hr.end.y + 16), "Hardness of every part (aim %d)" % roundi(cfg.target_centre), HORIZONTAL_ALIGNMENT_LEFT, hr.size.x, 12, Color(0.75, 0.78, 0.8))
	y = hr.end.y + 40.0
	# Stress.
	var sr := Rect2(x0 + 14, y, pw - 28, 16)
	draw_rect(sr, Color(0.06, 0.06, 0.07))
	var sf := clampf(stress / cfg.stress_to_crack, 0.0, 1.0)
	draw_rect(Rect2(sr.position, Vector2(sr.size.x * sf, sr.size.y)), Color(1, 0.9, 0.3).lerp(Color(0.9, 0.25, 0.25), sf))
	draw_rect(sr, Color(0.5, 0.5, 0.55), false, 1.0)
	draw_string(font, Vector2(sr.position.x, sr.end.y + 16), "Stress %d (cracks at %d)" % [roundi(stress), roundi(cfg.stress_to_crack)], HORIZONTAL_ALIGNMENT_LEFT, sr.size.x, 12, Color(1.0, 0.75, 0.7))
	y = sr.end.y + 40.0
	# The baths.
	for b in buckets:
		draw_string(font, Vector2(x0 + 14, y), "%s boil" % _medium_word(b.id).capitalize(), HORIZONTAL_ALIGNMENT_LEFT, 90, 13, Color(0.85, 0.82, 0.75))
		var br := Rect2(x0 + 100, y - 11, pw - 114, 12)
		draw_rect(br, Color(0.06, 0.06, 0.07))
		draw_rect(Rect2(br.position, Vector2(br.size.x * b.boil, br.size.y)), Color(1.0, 0.6, 0.2))
		draw_rect(br, Color(0.5, 0.5, 0.55), false, 1.0)
		y += 22.0
	y += 6.0
	draw_string(font, Vector2(x0 + 14, y), "Grip: %d%%   Held: %s" % [roundi(grip_strength * 100.0), "yes" if hold == Hold.HELD else "no"], HORIZONTAL_ALIGNMENT_LEFT, pw - 28, 12, Color(0.7, 0.72, 0.75))
	if hold == Hold.HELD:
		y += 18.0
		draw_string(font, Vector2(x0 + 14, y), "Angle %+d deg" % roundi(rad_to_deg(wrapf(theta, -PI, PI))), HORIZONTAL_ALIGNMENT_LEFT, pw - 28, 12, Color(0.7, 0.72, 0.75))
	var now := "If finished now: precision %d%%" % roundi(final_precision() * 100.0)
	draw_string(font, Vector2(x0 + 14, size.y - 78), now, HORIZONTAL_ALIGNMENT_LEFT, pw - 28, 13, Color(0.7, 0.75, 0.8))
	var dr := done_button_rect()
	draw_rect(dr, Color(0.25, 0.45, 0.3))
	draw_rect(dr, Color(0.6, 0.8, 0.6), false, 2.0)
	draw_string(font, dr.position + Vector2(0, 26), "Done (Enter)", HORIZONTAL_ALIGNMENT_CENTER, dr.size.x, 16, Color(0.95, 1.0, 0.95))


func _hband(r: Rect2, from: float, to: float, colour: Color) -> void:
	var x0 := r.position.x + r.size.x * from / 100.0
	var x1 := r.position.x + r.size.x * to / 100.0
	draw_rect(Rect2(x0, r.position.y, x1 - x0, r.size.y), colour)
