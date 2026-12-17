class_name ForgingMinigame
extends CraftMinigame
## Forging (BLACKSMITHING_DESIGN.md section 9.3): hammer and chisel a hot billet into the target
## shape drawn on the anvil, then press Done.
##
## Controls (mouse and Space): hover the anvil to aim, hold the left mouse button to charge the
## swing and let go to strike. Letting go inside the charge bar's sweet spot gives a full blow;
## too early carries less; holding past it makes the hammer rattle off the aim. A blow drives
## metal away from the hammer: hit the top of a lump to push its excess down, its left side to
## push it right, its centre to spread it. Click a tool on the rack (or keys 1 to 6, right-click
## swaps hammer and chisel) to change tools. Hold Space (or hold the mouse on the forge) and the
## tongs carry the piece into the fire over a second; let go and they carry it back out.
##
## Grade rules (MINIGAME_INTERFACE.md): grade never touches the score. A lower-grade hammer or
## chisel moves less metal per blow and sways further along a steady figure 8 (grade S does not
## sway); a lower-grade anvil has a narrower sweet spot; a Low forge cools faster and reheats
## slower. The landing marker is always drawn exactly where the blow would land right now, so the
## sway and any rattle are always visible and can be steered against.
##
## Heat and strain: the fire raises strain as well as heat. Strain above the limit (75 %) eats
## precision quickly; out of the fire it falls twice as fast as the heat does.

signal blow_struck(info: Dictionary)

const CUES_DIR := "res://features/crafting/minigames/forging/cues/"
## Morrie's painted forge art (registered cells, finished silhouettes, strain stopwatch).
const Art := preload("res://features/crafting/minigames/forging/forging_art.gd")
const DESIGNS: Array[StringName] = [&"hammer", &"chisel"]
const WEIGHTS: Array[StringName] = [&"light", &"standard", &"heavy"]

var cfg: ForgingConfig
var wp: ForgingWorkpiece
var shape_name: StringName

## Tool rack: six slots (hammer light/standard/heavy, chisel light/standard/heavy). Each slot is
## {design, weight, implement (CraftImplement or null), material, available, burnt, scorch, why}.
var slots: Array[Dictionary] = []
var current_slot: int = -1

## Aim point in grid units (cell x spans [x, x + 1)).
var aim: Vector2 = Vector2(-10, -10)
var temperature: float = 0.0
## True while the piece sits in the fire (the tongs have finished carrying it in).
var in_forge: bool = false
## True while Space (or the mouse on the forge) is held.
var forge_held: bool = false
## Where the tongs are: 0 = the piece is on the anvil, 1 = it is in the fire.
var tongs: float = 0.0
## Seconds the piece has been in the fire this visit.
var fire_seconds: float = 0.0
## 0 to 1. Rises in the fire, falls out of it; above cfg.strain_limit it damages the piece.
var strain: float = 0.0
## Precision lost to strain so far.
var strain_damage: float = 0.0
## Strain that has crept up from overworking: out of the fire, strain falls no lower than this.
var overwork_strain: float = 0.0

## The hold-to-charge swing (shared with other striking minigames).
var hammer := CraftHammerCharge.new()

var blows: int = 0
var blows_on_time: int = 0
var reheats: int = 0
var message: String = ""
var _message_time: float = 0.0
var _chimed: bool = false
## Distance travelled along the unit figure 8 (see figure_eight_at).
var _sway_u: float = 0.0
var _strain_fall: float = 0.1
var _forge_by_mouse: bool = false
var _band_min: float = 900.0
var _band_max: float = 1150.0
var _half_below: float = 800.0
var _burn_above: float = 1250.0
var _cool_rate: float = 25.0
var _heat_rate: float = 125.0
var _shake_rng := RandomNumberGenerator.new()
## How the workpiece material handles (Adamantite: half speed, double mass).
var handling := CraftHandling.new()

# Placeholder effects, all advanced by the minigame clock.
var _sparks: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _flash: Dictionary = {}
var _shake: float = 0.0
var _vis_time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _done_button: Button
var _piece_tex: Texture2D
var _piece_tex_shape: StringName = &"-"
var _layout: Dictionary = {}
## Presentation only: true once Done has finished the piece, so the screen shows it lifted off the
## grid as its finished silhouette; and the seconds it has been cooling since (the step clock has
## stopped, so this runs on the frame clock).
var _released: bool = false
var _release_seconds: float = 0.0


# --- Contract ----------------------------------------------------------------------------------

func _start() -> void:
	cfg = context.config as ForgingConfig
	if cfg == null:
		cfg = load("res://data/config/crafting/forging.tres")
	CraftAudio.register_cues(CUES_DIR)
	_rng.seed = context.rng_seed
	_sway_u = _rng.randf() * figure_eight_length()
	shape_name = context.step.params.get("shape", cfg.fallback_shape) if context.step != null else cfg.fallback_shape
	if not cfg.shapes.has(shape_name):
		shape_name = cfg.fallback_shape
	if starts_from_casting():
		wp = ForgingWorkpiece.from_casting(cfg.shape_rows(shape_name), cfg.billet_spare_share, cfg.flat_thickness,
				casting_evenness(), Vector2(cfg.cast_fill_thin_worst, cfg.cast_fill_thin_best),
				Vector2(cfg.cast_fill_near_worst, cfg.cast_fill_near_best))
	else:
		wp = ForgingWorkpiece.from_rows(cfg.shape_rows(shape_name), cfg.billet_spare_share, cfg.flat_thickness)

	var mat := context.material
	handling = context.handling()
	if mat != null:
		_band_min = mat.value(&"forge_band_min", _band_min)
		_band_max = mat.value(&"forge_band_max", _band_max)
		_half_below = mat.value(&"forge_half_below", _half_below)
		_burn_above = mat.value(&"forge_burn_above", _burn_above)
	var forge := context.implement(&"forge")
	_cool_rate = (_band_max - _band_min) / maxf(0.1, forge.by_power(cfg.cool_seconds_high, cfg.cool_seconds_low)) * cfg.heat_loss_multiplier
	_heat_rate = (_band_max - _band_min) / maxf(0.1, forge.by_power(cfg.reheat_seconds_high, cfg.reheat_seconds_low))
	_strain_fall = cfg.strain_fall_vs_heat / maxf(0.1, forge.by_power(cfg.cool_seconds_high, cfg.cool_seconds_low))
	_shake_rng.seed = context.rng_seed + 17
	hammer.sweet_centre = cfg.sweet_centre
	# The forge tier's room for error widens (or narrows) the hammer's sweet spot.
	hammer.sweet_half_width = context.implement(&"anvil").by_precision(cfg.sweet_half_width_best, cfg.sweet_half_width_worst) * context.tolerance()
	hammer.shake_cells_max = cfg.overcharge_shake_cells
	hammer.shake_interval = cfg.overcharge_shake_interval
	temperature = cfg.start_temperature if cfg.start_temperature > 0.0 else _band_max

	_build_rack()
	for i in slots.size():
		if slots[i].design == &"hammer" and slots[i].available:
			if current_slot < 0 or slots[i].weight == &"standard":
				current_slot = i
	if current_slot < 0:
		current_slot = 1
	hammer.fill_seconds = charge_seconds()
	_build_ui()
	play_sound(&"forge_start")


func _tick(dt: float) -> void:
	_vis_time += dt
	_sway_u += dt * sway_speed() / maxf(0.05, sway_cells())
	var step := dt / maxf(0.01, tongs_seconds())
	if forge_held:
		hammer.cancel()
		tongs = minf(1.0, tongs + step)
		if tongs >= 1.0 and not in_forge:
			in_forge = true
			fire_seconds = 0.0
			reheats += 1
			play_sound(&"forge_reheat")
	elif tongs > 0.0:
		if in_forge:
			in_forge = false
			play_sound(&"forge_take_out")
		tongs = maxf(0.0, tongs - step)
	if in_forge:
		temperature = minf(temperature + _heat_rate * dt, _burn_above + 150.0)
		fire_seconds += dt
		var rise := 1.0 / maxf(0.1, cfg.strain_full_seconds)
		var before := strain
		strain = minf(1.0, strain + rise * dt)
		# Count only the part of this tick spent above the limit, whatever the frame length.
		if strain > cfg.strain_limit:
			var above := dt if before >= cfg.strain_limit else (strain - cfg.strain_limit) / rise
			strain_damage += cfg.strain_damage_per_second * minf(dt, above)
		# burn_seconds_in_forge 0 = no hard limit (the default): strain is the soft cost of a long visit.
		if cfg.burn_seconds_in_forge > 0.0 and fire_seconds > cfg.burn_seconds_in_forge:
			play_sound(&"forge_burn")
			fail(&"burned", "The piece was left in the fire too long and burned.")
			return
	else:
		temperature = maxf(20.0, temperature - _cool_rate * dt)
		if strain > cfg.strain_limit:
			var above := (strain - cfg.strain_limit) / maxf(0.0001, _strain_fall)
			strain_damage += cfg.strain_damage_per_second * minf(dt, above)
		strain = maxf(overwork_strain, strain - _strain_fall * dt)
		if piece_on_anvil():
			hammer.tick(dt, _shake_rng)
	_tick_overwork(dt)
	_tick_effects(dt)
	if _message_time > 0.0:
		_message_time -= dt
		if _message_time <= 0.0:
			message = ""
	queue_redraw()


## After Done the step clock stops; the finished piece keeps cooling on the frame clock (looks only).
func _process(delta: float) -> void:
	super(delta)
	if _released and not running:
		_release_seconds += delta
		queue_redraw()


func _guide_lines() -> Array[String]:
	var lines: Array[String] = [
		"Forging: match the glowing outline. The match % is always shown; press Done when happy.",
		"Hover the anvil to aim. Hold the left mouse button to charge the swing; let go in the green sweet spot for a full blow. Too early moves less metal; past the spot the hammer rattles off the aim.",
		"Hammer: metal moves away from the hammer. Hit the top of a thick lump to push its extra metal down, its left side to push it right; hit its centre to spread it four ways. Flat cells (1.0) do not move.",
		"Chisel: cuts metal out of a cell. Push the spare metal off the end of the piece, then cut it away.",
		"Working heat %d to %d. Below %d metal moves half as far. Hold Space (or hold the mouse on the forge) to reheat: the tongs take %s s each way.%s" % [
			roundi(_band_min), roundi(_band_max), roundi(_half_below), str(snappedf(tongs_seconds(), 0.1)),
			(" More than %d s in the fire burns the piece." % roundi(cfg.burn_seconds_in_forge)) if cfg.burn_seconds_in_forge > 0.0 else " There is no time limit in the fire, but long visits build strain."],
		"Strain rises while the piece is in the fire and falls twice as fast as heat outside it. Above %d%% it quickly costs precision: reheat in short visits." % roundi(cfg.strain_limit * 100.0),
		"Tools: keys 1 to 6 or click the rack; right-click swaps hammer and chisel. Light tools are precise but weak and burn on hot work; heavy tools move three cells at once.",
		"Cutting below %d%% of the metal the shape needs is an F. Done below %d%% match is an F." % [
			roundi(cfg.min_mass_share * 100.0), roundi(cfg.match_for_zero_precision * 100.0)],
	]
	return lines


## True when this step works a piece cast in the shape's own mould (a "..._casting" input, or the
## step's "start" setting is "casting") rather than a billet.
func starts_from_casting() -> bool:
	if context.step != null:
		if String(context.step.params.get("start", "")) == "casting":
			return true
		for id in context.step.inputs:
			if String(id).ends_with("_casting"):
				return true
	for input in context.inputs:
		if String(input.get("item_id", "")).ends_with("_casting"):
			return true
	return false


## How evenly the casting filled out, from its grade (C 0.25 ... S 1.0; unknown: the config).
func casting_evenness() -> float:
	for input in context.inputs:
		if String(input.get("item_id", "")).ends_with("_casting"):
			var g: int = input.get("grade", CraftGrade.NONE)
			if g >= CraftGrade.C:
				return clampf(float(g) / float(CraftGrade.S), 0.0, 1.0)
	return cfg.cast_evenness_unknown


# --- Player actions (public so scripted players can call them) ---------------------------------

## Aims at a point in grid units.
func aim_at(point: Vector2) -> void:
	aim = point


## Aims at a cell, `toward` it by `lean` cells from its centre (0 = the centre).
func aim_at_cell(cell: Vector2i, toward: Vector2i = Vector2i.ZERO, lean: float = 0.3) -> void:
	aim = Vector2(cell) + Vector2(0.5, 0.5) + Vector2(toward) * lean


func select_slot(index: int) -> bool:
	if index < 0 or index >= slots.size() or index == current_slot:
		return index == current_slot
	if not slots[index].available or slots[index].burnt:
		_say(slots[index].why if not slots[index].burnt else "That tool burned.")
		return false
	current_slot = index
	hammer.cancel()
	hammer.fill_seconds = charge_seconds()
	play_sound(&"forge_tool_pick")
	return true


## Picks the tool of a design and weight ("hammer", "standard").
func select_tool(design: StringName, weight: StringName = &"standard") -> bool:
	return select_slot(slot_index(design, weight))


func slot_index(design: StringName, weight: StringName) -> int:
	return DESIGNS.find(design) * 3 + WEIGHTS.find(weight)


## Swaps between hammer and chisel of the same weight (right-click).
func swap_design() -> void:
	var s := current()
	var other: StringName = &"chisel" if s.design == &"hammer" else &"hammer"
	if not select_tool(other, s.weight):
		for w in WEIGHTS:
			if select_tool(other, w):
				return


func current() -> Dictionary:
	return slots[current_slot]


## Seconds the tongs take to carry the piece into the fire: slower with a heavy piece.
func tongs_seconds() -> float:
	return cfg.tongs_seconds / handling.speed


## Speed of the piece's sway in the tongs: a heavy piece swings slower (it has more momentum to
## turn round).
func sway_speed() -> float:
	return cfg.sway_speed_cells_per_second * handling.speed


## Starts holding Space: the tongs carry the piece into the fire (tongs_seconds()).
func hold_forge() -> void:
	if not accepting_input():
		return
	forge_held = true


## Lets go of Space: the tongs carry the piece back out, the same animation reversed.
func release_forge() -> void:
	if not running:
		return
	forge_held = false
	_forge_by_mouse = false
	if in_forge:
		in_forge = false
		play_sound(&"forge_take_out")


## The same as hold_forge and release_forge (kept for scripted players).
func put_in_forge() -> void:
	hold_forge()


func take_out() -> void:
	release_forge()


## True when the piece lies on the anvil (not in the fire and not in the tongs).
func piece_on_anvil() -> bool:
	return tongs <= 0.0


## Starts charging a swing (left mouse button down). Returns true if the hammer is now winding up.
func begin_charge() -> bool:
	if not accepting_input() or not piece_on_anvil() or forge_held:
		if accepting_input() and not piece_on_anvil():
			_say("Let go of Space: the piece is still in the tongs.")
		return false
	hammer.hold()
	return true


## Lets go of the swing (left mouse button up) and strikes with the charge built so far.
func release_charge() -> Dictionary:
	if not hammer.charging:
		return {}
	var r := hammer.release()
	# The release point is where the marker was this instant, rattle included.
	return _strike(r.power, r.in_sweet, r.charge, r.shake)


## Strikes at once with a swing let go in the centre of the sweet spot (a full, steady blow).
## For scripted players and tests; the mouse goes through begin_charge and release_charge.
func strike() -> Dictionary:
	hammer.cancel()
	return _strike(1.0, true, hammer.sweet_centre, Vector2.ZERO)


## Strikes with the current tool. Returns a dictionary describing the blow (empty if no blow was
## struck).
func _strike(charge_power: float, in_sweet: bool, charge: float, shake: Vector2) -> Dictionary:
	if not accepting_input():
		return {}
	if not piece_on_anvil():
		_say("Let go of Space: the piece is still in the tongs.")
		return {}
	var slot := current()
	if not slot.available or slot.burnt:
		_say("That tool cannot be used.")
		return {}
	if not spend_stamina_for(StringName("blow_%s" % slot.weight)):
		_say("Out of breath: wait a moment for working stamina.")
		play_sound(&"forge_tired")
		return {}
	var land := aim + sway_offset_now() + shake
	var cell := Vector2i(floori(land.x), floori(land.y))
	var dir := push_direction(land)
	var on_time := in_sweet
	var heat := heat_share()
	var mat: CraftMaterialDef = slot.material
	var imp: CraftImplement = slot.implement
	var force := mat.force_per_action if mat != null else 1.0
	if context.material != null and context.material.resistant_stock and mat != null:
		force *= mat.force_on_resistant_stock
	var power := (imp.power if imp != null else 1.0) * force * heat * charge_power
	var wide := mat != null and mat.area >= cfg.wide_area_from
	var info := {"design": slot.design, "weight": slot.weight, "cell": cell, "dir": dir,
		"on_time": on_time, "in_sweet": in_sweet, "charge": charge, "charge_power": charge_power, "overcharged": hammer.overcharge(charge) > 0.0, "landing": land, "heat": heat, "moved": 0.0, "cut": 0.0}

	blows += 1
	if on_time:
		blows_on_time += 1
	_strain_from_blow(in_sweet)

	if not wp.in_grid(cell):
		play_impact(&"forge_miss")
		_popup("Missed", land, Color(0.75, 0.75, 0.8))
	elif slot.design == &"hammer":
		var r := wp.hammer(cell, dir, cfg.metal_moved_per_blow * power, wide)
		info.moved = r.moved
		info.to = r.to
		if r.moved > 0.0:
			play_impact(&"forge_ring_bright" if on_time and heat >= 0.999 else &"forge_ring_dull")
			for c in r.to:
				_flash[c] = 0.25
		else:
			play_impact(&"forge_thud")
		_sparks_at(land, 6 + roundi(10.0 * power) if r.moved > 0.0 else 3, heat)
		_shake = maxf(_shake, (3.0 + 5.0 * force) * handling.mass)
	else:
		var r := wp.chisel(cell, cfg.metal_cut_per_blow * power, wide)
		info.cut = r.cut
		info.needed = r.needed
		play_impact(&"forge_chisel" if r.cut > 0.0 else &"forge_thud")
		_sparks_at(land, 4 if r.cut > 0.0 else 2, heat, r.cut > 0.0)
		_shake = maxf(_shake, (2.0 + 2.0 * force) * handling.mass)
		if r.cut > 0.0:
			_flash[cell] = 0.25
	if wp.in_grid(cell):
		_popup("Clean!" if on_time else ("Wild!" if hammer.overcharge(charge) > 0.0 else "Weak"), land, Color(1.0, 0.85, 0.35) if on_time else Color(0.85, 0.55, 0.45))

	_scorch(slot)
	if wp.in_grid(cell):
		wear_action(slot.design)
	blow_struck.emit(info)
	if wp.total_mass() < cfg.min_mass_share * wp.target_mass - ForgingWorkpiece.EPS:
		play_sound(&"forge_fail")
		fail(&"cut_too_much", "Too much metal was cut away to make the shape.")
		return info
	var m := wp.match_ratio()
	if not _chimed and m >= cfg.chime_match:
		_chimed = true
		play_sound(&"forge_match_chime")
	return info


## Ends the step (the Done button).
func finish() -> void:
	if not accepting_input():
		return
	var m := wp.match_ratio()
	add_note("Shape match: %d%%" % roundi(m * 100.0))
	add_note("Blows in the sweet spot: %d of %d" % [blows_on_time, blows])
	if wp.cut_needed > 0.01:
		add_note("Metal cut that the shape needed: %d%%" % roundi(100.0 * wp.cut_needed / wp.target_mass))
	if strain_damage > 0.005:
		add_note("Precision lost to strain in the fire: %d%%" % roundi(strain_damage * 100.0))
	if m < cfg.match_for_zero_precision:
		play_sound(&"forge_fail")
		fail(&"unfinished", "The piece was nowhere near the shape.")
		return
	play_sound(&"forge_done")
	_released = true
	# The last blow's sparks and words would otherwise hang still over the finished piece.
	_sparks.clear()
	_popups.clear()
	_flash.clear()
	complete(precision_now())


# --- Readouts (also what the screen draws) ----------------------------------------------------

## Precision the piece would score if Done were pressed now.
func precision_now() -> float:
	var span := maxf(0.0001, cfg.match_for_full_precision - cfg.match_for_zero_precision)
	var p := clampf((wp.match_ratio() - cfg.match_for_zero_precision) / span, 0.0, 1.0)
	p -= cfg.cut_needed_penalty * wp.cut_needed / maxf(0.0001, wp.target_mass)
	p -= strain_damage
	return clampf(p, 0.0, 1.0)


## Metal a blow of a tool would move or cut right now (power x force x heat).
func blow_amount(design: StringName, weight: StringName = &"standard") -> float:
	var slot := slots[slot_index(design, weight)]
	var mat: CraftMaterialDef = slot.material
	var imp: CraftImplement = slot.implement
	var force := mat.force_per_action if mat != null else 1.0
	if context.material != null and context.material.resistant_stock and mat != null:
		force *= mat.force_on_resistant_stock
	var per := cfg.metal_moved_per_blow if design == &"hammer" else cfg.metal_cut_per_blow
	return per * (imp.power if imp != null else 1.0) * force * heat_share()


## Seconds the current tool takes to charge from empty to full.
func charge_seconds() -> float:
	return cfg.charge_seconds(current().weight) if current_slot >= 0 else cfg.charge_seconds_standard


## Seconds of holding still needed to reach the sweet spot's centre from the current charge.
func seconds_to_sweet() -> float:
	return maxf(0.0, hammer.sweet_centre - hammer.charge) * hammer.fill_seconds


## How far (in cells) the current tool sways at the widest point of its figure 8, by its grade
## (cfg.sway_cells_c / _b / _a; none at grade S unless a light tool is scorched).
func sway_cells() -> float:
	if current_slot < 0:
		return 0.0
	var slot := current()
	var imp: CraftImplement = slot.implement
	var off := cfg.sway_cells_for_grade(imp.grade) if imp != null and not imp.missing else 0.0
	var mat: CraftMaterialDef = slot.material
	if mat != null:
		off *= sqrt(maxf(0.05, mat.fine_control))
		if not mat.safe_on_hot_work and mat.ignite_seconds > 0.0:
			off += cfg.scorch_sway_cells * clampf(slot.scorch / mat.ignite_seconds, 0.0, 1.0)
	return off


## Where the sway has carried the landing point from the aim right now (cells).
func sway_offset_now() -> Vector2:
	var amp := sway_cells()
	if amp <= 0.0:
		return Vector2.ZERO
	return figure_eight_at(_sway_u) * amp


## Where the sway had the landing point `seconds` ago (what a player reacting that late sees).
func sway_offset_ago(seconds: float) -> Vector2:
	var amp := sway_cells()
	if amp <= 0.0:
		return Vector2.ZERO
	return figure_eight_at(_sway_u - seconds * sway_speed() / maxf(0.05, amp)) * amp


## Where a blow would land if let go now: the aim plus the sway plus any overcharge rattle. The
## marker is drawn here, so the player always sees it.
func landing_point_now() -> Vector2:
	return aim + sway_offset_now() + hammer.shake_offset()


# A figure 8 one cell wide each side of the centre (half as tall), sampled so that equal steps
# of distance are equal steps along the curve: the landing point travels it at a steady speed.
static var _eight_points := PackedVector2Array()
static var _eight_lengths := PackedFloat32Array()


static func _build_eight() -> void:
	if not _eight_points.is_empty():
		return
	var n := 256
	var total := 0.0
	for k in n + 1:
		var t := TAU * k / n
		var p := Vector2(sin(t), 0.5 * sin(2.0 * t))
		if k > 0:
			total += p.distance_to(_eight_points[k - 1])
		_eight_points.append(p)
		_eight_lengths.append(total)


## Length of the unit figure 8 (in units of its half-width).
static func figure_eight_length() -> float:
	_build_eight()
	return _eight_lengths[_eight_lengths.size() - 1]


## The point `u` along the unit figure 8 (wraps round).
static func figure_eight_at(u: float) -> Vector2:
	_build_eight()
	var d := fposmod(u, figure_eight_length())
	var i := clampi(_eight_lengths.bsearch(d), 1, _eight_lengths.size() - 1)
	var a := _eight_lengths[i - 1]
	var b := _eight_lengths[i]
	return _eight_points[i - 1].lerp(_eight_points[i], (d - a) / maxf(0.000001, b - a))


## Which way a hammer blow landing at `point` pushes: away from the side of the cell that was
## hit (the metal travels away from the hammer), or ZERO (spread) near the centre.
func push_direction(point: Vector2) -> Vector2i:
	var cell := Vector2(floorf(point.x), floorf(point.y))
	var d := point - cell - Vector2(0.5, 0.5)
	if maxf(absf(d.x), absf(d.y)) < cfg.spread_zone_cells:
		return Vector2i.ZERO
	if absf(d.x) >= absf(d.y):
		return Vector2i(-1 if d.x > 0.0 else 1, 0)
	return Vector2i(0, -1 if d.y > 0.0 else 1)


## Share of a full blow that lands at the current heat (1 in the working band).
func heat_share() -> float:
	if temperature >= _band_min:
		return 1.0
	var span := maxf(1.0, _band_min - _half_below)
	if temperature >= _half_below:
		return lerpf(cfg.cold_share_at_half, 1.0, (temperature - _half_below) / span)
	return clampf(cfg.cold_share_at_half * (temperature - (_half_below - span)) / span, 0.0, 1.0)


func band() -> Vector2:
	return Vector2(_band_min, _band_max)


func cooling_per_second() -> float:
	return _cool_rate


func heating_per_second() -> float:
	return _heat_rate


# --- Tool rack -------------------------------------------------------------------------------

func _build_rack() -> void:
	slots.clear()
	var rules := context.rules
	for design in DESIGNS:
		var handed: CraftImplement = context.implement(design)
		var handed_weight: StringName = &"standard"
		if handed.material != null:
			handed_weight = handed.material.weight_class
		for weight in WEIGHTS:
			var mat := _material_for_weight(weight)
			var slot := {"design": design, "weight": weight, "implement": null, "material": mat,
				"available": false, "burnt": false, "scorch": 0.0, "why": ""}
			if weight == handed_weight and not handed.missing:
				slot.implement = handed
				slot.material = handed.material if handed.material != null else mat
				slot.available = true
			elif mat != null:
				var item_id := StringName("%s_%s" % [mat.id, design])
				var grade := CraftGrade.NONE
				if context.practice and cfg.practice_offers_all_weights:
					grade = handed.grade if not handed.missing else CraftGrade.S
				elif context.store != null:
					var stacks := context.store.stacks(item_id)
					if not stacks.is_empty():
						grade = stacks[0].grade
				if grade != CraftGrade.NONE:
					var imp := CraftImplements.tool(rules, design, item_id, grade)
					imp.material = mat
					imp.display_name = "%s %s" % [mat.display_name, design]
					slot.implement = imp
					slot.available = true
				else:
					slot.why = "Rascal has no %s %s." % [mat.display_name, design]
			if weight == handed_weight and handed.missing:
				# Tests with no tools at all still get a neutral standard tool.
				slot.implement = handed
				slot.available = true
			slots.append(slot)


func _material_for_weight(weight: StringName) -> CraftMaterialDef:
	if context.rules == null or context.rules.materials == null:
		return null
	for m in context.rules.materials.materials:
		if m.weight_class == weight:
			return m
	return null


func _scorch(slot: Dictionary) -> void:
	var mat: CraftMaterialDef = slot.material
	if mat == null or mat.safe_on_hot_work or temperature <= mat.safe_temperature:
		return
	slot.scorch += cfg.hot_contact_seconds_per_blow
	if slot.scorch >= mat.ignite_seconds:
		slot.burnt = true
		play_sound(&"forge_tool_burn")
		add_note("The %s caught fire on the hot metal." % (slot.implement as CraftImplement).display_name)
		_say("The %s caught fire!" % (slot.implement as CraftImplement).display_name)
		for i in slots.size():
			if slots[i].available and not slots[i].burnt and slots[i].design == slot.design:
				current_slot = i
				break
	else:
		play_sound(&"forge_scorch")
		_say("Scorching! Light tools are for cooler metal.")


# --- Input ------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not accepting_input():
		return
	if event is InputEventMouseMotion:
		var g := screen_to_grid(event.position)
		if _on_anvil(event.position):
			aim_at(g)
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _forge_by_mouse:
			release_forge()
			accept_event()
		elif hammer.charging:
			if _on_anvil(event.position):
				aim_at(screen_to_grid(event.position))
			release_charge()
			accept_event()
	elif event is InputEventMouseButton and event.pressed:
		var pos: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			if _layout.has("forge") and (_layout.forge as Rect2).has_point(pos):
				hold_forge()
				_forge_by_mouse = forge_held
			elif _rack_slot_at(pos) >= 0:
				select_slot(_rack_slot_at(pos))
			elif _on_anvil(pos):
				aim_at(screen_to_grid(pos))
				begin_charge()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			hammer.cancel()
			swap_design()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			for k in range(1, slots.size()):
				if select_slot(posmod(current_slot + step * k, slots.size())):
					break
			accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if _is_space_release(event):
		if forge_held and not _forge_by_mouse:
			release_forge()
			get_viewport().set_input_as_handled()
		return
	if not accepting_input():
		return
	if CraftMinigame.is_space_press(event):
		hold_forge()
		_forge_by_mouse = false
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode - KEY_1
		if k >= 0 and k < slots.size():
			select_slot(k)
			get_viewport().set_input_as_handled()


## Seconds into the step at which the metal counts as overworked (the soft time limit).
func overwork_after_seconds() -> float:
	return maxf(cfg.overwork_min_seconds, context.par_seconds * cfg.overwork_after_par_multiple)


## True once the soft time limit has passed (the warning is showing).
func overworked() -> bool:
	return elapsed() >= overwork_after_seconds()


## True once the grace after the warning has run out and strain is creeping up.
func overwork_creeping() -> bool:
	return elapsed() >= overwork_after_seconds() + cfg.overwork_grace_seconds


## Soft time limit: past the grace, strain creeps up slowly whether the piece is in the fire or
## not, and the part that has crept up no longer falls away.
func _tick_overwork(dt: float) -> void:
	if not overwork_creeping():
		return
	var creep := cfg.overwork_strain_per_second * dt
	overwork_strain = minf(1.0, overwork_strain + creep)
	var before := strain
	strain = minf(1.0, maxf(strain, overwork_strain))
	if not in_forge and strain > cfg.strain_limit and before >= cfg.strain_limit:
		pass  # Damage above the limit was already counted by the out-of-fire branch.
	elif strain > cfg.strain_limit and before < strain:
		strain_damage += cfg.strain_damage_per_second * minf(dt, (strain - maxf(before, cfg.strain_limit)) / maxf(0.0001, cfg.overwork_strain_per_second))


## Adds strain for a blow that was not clean.
func _strain_from_blow(in_sweet: bool) -> void:
	if in_sweet or cfg.imperfect_hit_strain <= 0.0:
		return
	strain = minf(1.0, strain + cfg.imperfect_hit_strain)


static func _is_space_release(event: InputEvent) -> bool:
	return event is InputEventKey and not event.pressed \
			and (event.physical_keycode == KEY_SPACE or event.keycode == KEY_SPACE)


## The flashing soft-time-limit warning.
func overwork_warning() -> String:
	if overwork_creeping():
		return "Overworked: the metal is straining more the longer you work it."
	return "The metal is getting strained from being worked too long. Strain rises in %d s." % ceili(overwork_after_seconds() + cfg.overwork_grace_seconds - elapsed())


func _say(text: String) -> void:
	message = text
	_message_time = 2.5


# --- Layout and drawing (placeholder art) -----------------------------------------------------

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	_done_button = Button.new()
	_done_button.text = "Done"
	_done_button.focus_mode = Control.FOCUS_NONE
	_done_button.custom_minimum_size = Vector2(200, 44)
	_done_button.add_theme_font_size_override("font_size", 20)
	_done_button.pressed.connect(finish)
	add_child(_done_button)
	resized.connect(_relayout)
	_relayout()


func _relayout() -> void:
	var s := size if size.x > 10.0 else Vector2(1280, 620)
	# Side panels grow with the stage from the 1280x620 base (native sizes at 1080p).
	var u := clampf(minf(s.x / 1280.0, s.y / 620.0), 1.0, 1.4)
	var left := 200.0 * u
	var right := 250.0 * u
	var top := 70.0 * u
	var avail := Vector2(s.x - left - right - 60.0, s.y - top - 70.0)
	var anvil_tex := UiTheme.tex(UiTokens.FORGE_ANVIL)
	var cell := 0.0
	var origin := Vector2.ZERO
	var art := Rect2()
	if anvil_tex != null:
		# The work grid sits on the anvil's flat face (S09-forging); the whole anvil, horn and
		# heel, fits the stage, so the cell size follows from the painting.
		var face := UiTokens.FORGE_ANVIL_FACE
		var per_cell := minf(face.size.x / wp.columns, face.size.y / wp.rows)
		var a := anvil_tex.get_size()
		cell = floorf(minf(avail.x / (a.x / per_cell), avail.y / (a.y / per_cell)))
		cell = maxf(cell, 16.0)
		var k := cell / per_cell
		art = Rect2(Vector2(left + 30.0 + (avail.x - a.x * k) * 0.5, top + (avail.y - a.y * k) * 0.5), a * k)
		var grid_src := Vector2(wp.columns, wp.rows) * per_cell
		origin = art.position + (face.position + (face.size - grid_src) * 0.5) * k
	else:
		cell = floorf(minf(avail.x / wp.columns, avail.y / wp.rows))
		cell = maxf(cell, 16.0)
		var grid_px := Vector2(wp.columns, wp.rows) * cell
		origin = Vector2(left + 30.0 + (avail.x - grid_px.x) * 0.5, top + 10.0)
	var grid_size := Vector2(wp.columns, wp.rows) * cell
	var rack := Rect2(Vector2(s.x - right + 10.0, top), Vector2(right - 20.0, 300.0 * u))
	var slot_w := (rack.size.x - 10.0) / 3.0
	_layout = {
		"u": u,
		"cell": cell,
		"origin": origin,
		"anvil": Rect2(origin - Vector2(14, 14), grid_size + Vector2(28, 28)),
		"anvil_art": art,
		"forge": Rect2(Vector2(20, top + 40.0 * u), Vector2(left - 30.0, 220.0 * u)),
		"rack": rack,
		"slot": Vector2(slot_w, minf(slot_w * 4.0 / 3.0, 100.0 * u)),
		"gauge": Rect2(Vector2(20, top + 320.0 * u), Vector2(left - 30.0, 26.0 * u)),
		"strain": Rect2(Vector2(20, top + 392.0 * u), Vector2(left - 30.0, 16.0 * u)),
	}
	if _done_button != null:
		_done_button.custom_minimum_size = UiTokens.BUTTON_MIN if u > 1.2 else Vector2(200, 44)
		_done_button.size = _done_button.custom_minimum_size
		_done_button.position = Vector2(s.x - right + 10.0 + (right - 20.0 - _done_button.size.x) * 0.5, s.y - 70.0)


## A font size from the 1280x620 base, grown with the stage.
func _fs(base: int) -> int:
	return maxi(base, roundi(base * float(_layout.get("u", 1.0))))


func screen_to_grid(pos: Vector2) -> Vector2:
	if _layout.is_empty():
		return Vector2(-10, -10)
	return (pos - (_layout.origin as Vector2)) / float(_layout.cell)


func grid_to_screen(g: Vector2) -> Vector2:
	return (_layout.origin as Vector2) + g * float(_layout.cell)


func _on_anvil(pos: Vector2) -> bool:
	return _layout.has("anvil") and (_layout.anvil as Rect2).has_point(pos)


func _rack_slot_rect(i: int) -> Rect2:
	var r: Rect2 = _layout.rack
	var slot: Vector2 = _layout.slot
	var row := i / 3
	var col := i % 3
	return Rect2(r.position + Vector2(col * (slot.x + 5.0), 26.0 * float(_layout.u) + row * (slot.y + 12.0)), slot)


func _rack_slot_at(pos: Vector2) -> int:
	if not _layout.has("rack"):
		return -1
	for i in slots.size():
		if _rack_slot_rect(i).has_point(pos):
			return i
	return -1


func _heat_colour(t: float) -> Color:
	# Dull grey-red when cold, through cherry and orange, to yellow-white near burning.
	var stops := [[400.0, Color(0.32, 0.30, 0.30)], [_half_below, Color(0.55, 0.12, 0.08)],
		[_band_min, Color(0.80, 0.22, 0.06)], [_band_max, Color(1.0, 0.62, 0.12)],
		[_burn_above, Color(1.0, 0.95, 0.70)]]
	if t <= stops[0][0]:
		return stops[0][1]
	for i in range(1, stops.size()):
		if t <= stops[i][0]:
			var a: float = stops[i - 1][0]
			var b: float = stops[i][0]
			return (stops[i - 1][1] as Color).lerp(stops[i][1], (t - a) / maxf(1.0, b - a))
	return stops[-1][1]


func _draw() -> void:
	if wp == null or _layout.is_empty():
		return
	var font := UiTheme.ui_font()
	var s := size if size.x > 10.0 else Vector2(1280, 620)
	_draw_backdrop(s)
	var shake := Vector2.ZERO
	if _shake > 0.0:
		shake = Vector2(sin(_vis_time * 91.0), cos(_vis_time * 77.0)) * _shake
	var cell: float = _layout.cell
	var origin: Vector2 = (_layout.origin as Vector2) + shake

	# Header: shape, match, time.
	var m := wp.match_ratio()
	var title := "Forge: %s" % String(shape_name).replace("_", " ").capitalize()
	draw_string(UiTheme.heading_font(), Vector2(20, 30 * float(_layout.u)), title, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(22), UiTokens.TEXT)
	var match_col := Color(0.6, 0.6, 0.65).lerp(Color(1.0, 0.85, 0.3), clampf((m - cfg.match_for_zero_precision) / maxf(0.01, cfg.match_for_full_precision - cfg.match_for_zero_precision), 0.0, 1.0))
	draw_string(UiTheme.heading_font(), Vector2(s.x * 0.5 - 90.0, 34 * float(_layout.u)), "Match %d%%" % roundi(m * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(28), match_col)
	var t_col := Color(0.85, 0.85, 0.9) if elapsed() <= context.par_seconds else Color(1.0, 0.6, 0.5)
	var rx: float = (_layout.rack as Rect2).position.x
	draw_string(font, Vector2(rx, 30 * float(_layout.u)), "Time %.1f / par %d s" % [elapsed(), roundi(context.par_seconds)], HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(16), t_col)
	draw_string(font, Vector2(rx, 50 * float(_layout.u)), "Speed so far %d%%   Precision %d%%" % [roundi(speed_score_now() * 100.0), roundi(precision_now() * 100.0)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.72, 0.78))
	# Soft time limit: a flashing warning once the metal has been worked too long.
	if overworked():
		var flash := 0.55 + 0.45 * sin(_vis_time * 9.0)
		draw_string(UiTheme.heading_font(), Vector2(s.x * 0.5 - 300.0, 62 * float(_layout.u)), overwork_warning(), HORIZONTAL_ALIGNMENT_CENTER, 600.0, _fs(17), Color(1.0, 0.42, 0.25, flash))

	# Anvil.
	var anvil: Rect2 = _layout.anvil
	anvil.position += shake
	var anvil_tex := UiTheme.tex(UiTokens.FORGE_ANVIL)
	var art := anvil_tex != null and (_layout.anvil_art as Rect2).size.x > 0.0
	if art:
		var ar: Rect2 = _layout.anvil_art
		draw_texture_rect(anvil_tex, Rect2(ar.position + shake, ar.size), false)
	else:
		draw_rect(Rect2(anvil.position + Vector2(anvil.size.x * 0.3, anvil.size.y), Vector2(anvil.size.x * 0.4, 30.0)), Color(0.16, 0.16, 0.18))
		draw_rect(anvil, Color(0.22, 0.22, 0.25))
		draw_rect(anvil.grow(-4.0), Color(0.27, 0.27, 0.30))

	# Metal and outline. Once Done has finished the piece it is lifted off the grid and shown as
	# its finished silhouette instead (when that art exists).
	var piece_col := _heat_colour(temperature)
	var on_anvil := piece_on_anvil()
	var released := showing_release()
	if released:
		_draw_released(origin, cell)
	for y in (0 if released else wp.rows):
		for x in wp.columns:
			var c := Vector2i(x, y)
			var r := Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell))
			var amount := wp.at(c)
			var tgt := wp.is_target(c)
			if tgt:
				draw_rect(r.grow(-1.0), Color(0.36, 0.33, 0.30, 0.55) if not art else Color(0.12, 0.1, 0.14, 0.32))
			if amount > 0.001 and on_anvil:
				var fill := clampf(amount / wp.flat, 0.0, 1.0)
				var col := piece_col
				var inner := r.grow(-cell * 0.5 * (1.0 - sqrt(fill)) - 1.0)
				if art:
					_draw_metal_cell(c, r, inner, fill, amount, tgt, piece_col)
				else:
					draw_rect(inner, col)
				if amount > wp.flat + 0.05 and art:
					draw_string(font, r.position + Vector2(3, cell - 4), "+%.1f" % (amount - wp.flat), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(11), Color(0.12, 0.05, 0.02))
				elif amount > wp.flat + 0.05:
					# Thick (excess) metal: a raised lump that grows with the extra metal.
					var extra := amount - wp.flat
					var lump := r.grow(-cell * 0.5 * (1.0 - clampf(0.35 + 0.3 * extra, 0.35, 0.9)))
					draw_rect(lump.grow(2.0), col.darkened(0.45))
					draw_rect(lump, col.lightened(0.25 + 0.1 * minf(extra, 2.0)))
					draw_string(font, r.position + Vector2(3, cell - 4), "+%.1f" % extra, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.12, 0.05, 0.02))
				if not tgt:
					# Spill outside the outline: hatched.
					for k in 3:
						var a := r.position + Vector2(k * cell / 3.0, cell)
						draw_line(a, a + Vector2(cell / 3.0, -cell), Color(0.95, 0.3, 0.25, 0.8), 2.0)
			if _flash.has(c):
				var flash_tex := UiTheme.tex(UiTokens.FORGE_FX_FLASH)
				var fa := float(_flash[c]) / 0.25
				if flash_tex != null and not AccessibilitySettings.reduced_effects():
					var fs := r.size * (1.0 + 0.6 * (1.0 - fa))
					draw_texture_rect(flash_tex, Rect2(r.get_center() - fs * 0.5, fs), false, Color(1, 1, 1, 0.85 * fa))
				else:
					draw_rect(r, Color(1, 1, 0.8, 0.6 * fa))
	if not released:
		if on_anvil:
			_draw_piece_art(origin, cell, piece_col)
		_draw_outline(origin, cell)

	# Aim ring, landing point and push preview.
	if on_anvil and running and wp.in_grid(Vector2i(floori(aim.x), floori(aim.y))):
		_draw_ring(origin, cell)

	# Forge.
	_draw_forge(font)
	# Tongs carrying the piece between the anvil and the fire.
	if not on_anvil:
		_draw_tongs(origin, cell)
	# Tool rack.
	_draw_rack(font)
	# Stamina.
	if context.stamina != null and not context.practice:
		var sr := Rect2(Vector2(20, s.y - 46.0), Vector2(170 * float(_layout.u), 12 * float(_layout.u)))
		draw_rect(sr, UiTokens.MINIGAME_TRACK)
		draw_rect(Rect2(sr.position, Vector2(sr.size.x * clampf(context.stamina.current / maxf(1.0, context.stamina.capacity()), 0.0, 1.0), sr.size.y)), UiTokens.STAMINA)
		draw_string(font, sr.position + Vector2(0, -4), "Working stamina", HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), UiTokens.TEXT_DIM)

	# Effects.
	for sp in _sparks:
		var p := origin + (sp.pos as Vector2) * cell
		var a := clampf(sp.life * 2.0, 0.0, 1.0)
		var fx_tex := UiTheme.tex(UiTokens.FORGE_FX_CHIP if sp.get("chip", false) else UiTokens.FORGE_FX_SPARK) if art else null
		if fx_tex != null:
			var sz := cell * (0.32 if sp.get("chip", false) else 0.26)
			draw_set_transform(p, (sp.vel as Vector2).angle() + PI * 0.25, Vector2.ONE)
			draw_texture_rect(fx_tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color(1, 1, 1, a))
			draw_set_transform_matrix(Transform2D.IDENTITY)
		else:
			draw_circle(p, 2.0, Color(1.0, 0.8 + 0.2 * sp.life, 0.4, a))
	for pu in _popups:
		var p := origin + (pu.pos as Vector2) * cell + Vector2(-20, -18 - 30.0 * (1.0 - pu.life))
		var col: Color = pu.colour
		col.a = clampf(pu.life * 1.5, 0.0, 1.0)
		draw_string(font, p, pu.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
	if message != "":
		draw_string(font, Vector2(s.x * 0.5 - 260.0, s.y - 20.0), message, HORIZONTAL_ALIGNMENT_LEFT, 520, 16, Color(1.0, 0.75, 0.5))
	if m >= cfg.match_for_full_precision:
		draw_string(font, Vector2(s.x - 240.0, s.y - 84.0), "Shape matched!", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.85, 0.3))


## The shape's painted piece (Morrie's Boughsteel pick head), or null for shapes without art.
## Kept on the node: a texture loaded only inside _draw would be freed before it is rendered.
func piece_texture() -> Texture2D:
	if _piece_tex_shape != shape_name:
		_piece_tex_shape = shape_name
		var path: String = cfg.piece_art.get(shape_name, "")
		_piece_tex = load(path) if path != "" and ResourceLoader.exists(path) else null
	return _piece_tex


## Where the piece art sits, in grid cells: fitted to the target outline's width and centred on
## it (the outline is the shape the art shows).
func piece_art_cells() -> Rect2:
	var tex := piece_texture()
	if tex == null:
		return Rect2()
	if cfg.piece_art_rect.has(_piece_tex_shape):
		return cfg.piece_art_rect[_piece_tex_shape]
	var lo := Vector2i(wp.columns, wp.rows)
	var hi := Vector2i(-1, -1)
	for y in wp.rows:
		for x in wp.columns:
			if wp.is_target(Vector2i(x, y)):
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < 0:
		return Rect2()
	var box := Rect2(Vector2(lo), Vector2(hi - lo + Vector2i.ONE))
	var h := box.size.x * float(tex.get_height()) / float(tex.get_width())
	return Rect2(Vector2(box.position.x, box.get_center().y - h * 0.5), Vector2(box.size.x, h))


## How much of the piece art shows (0 to 1): it fades in as the match rises.
func piece_art_alpha() -> float:
	return clampf((wp.match_ratio() - cfg.piece_art_match_from) / maxf(0.01, cfg.piece_art_match_full - cfg.piece_art_match_from), 0.0, 1.0)


func _draw_piece_art(origin: Vector2, cell: float, heat_col: Color) -> void:
	var tex := piece_texture()
	var a := piece_art_alpha()
	if tex == null or a <= 0.0:
		return
	var box := piece_art_cells()
	var rect := Rect2(origin + box.position * cell, box.size * cell)
	# Cold, the art as painted; hot, washed toward the metal's heat colour.
	var hot := clampf((temperature - 400.0) / maxf(1.0, _band_max - 400.0), 0.0, 1.0)
	var tint := Color.WHITE.lerp(heat_col.lightened(0.35), 0.8 * hot)
	draw_texture_rect(tex, rect, false, Color(tint, a))


func _draw_outline(origin: Vector2, cell: float) -> void:
	var col := Color(1.0, 0.92, 0.55, 0.65 + 0.25 * sin(_vis_time * 3.0))
	for y in wp.rows:
		for x in wp.columns:
			var c := Vector2i(x, y)
			if not wp.is_target(c):
				continue
			var p := origin + Vector2(x, y) * cell
			if not wp.is_target(c + Vector2i.UP):
				draw_line(p, p + Vector2(cell, 0), col, 2.0)
			if not wp.is_target(c + Vector2i.DOWN):
				draw_line(p + Vector2(0, cell), p + Vector2(cell, cell), col, 2.0)
			if not wp.is_target(c + Vector2i.LEFT):
				draw_line(p, p + Vector2(0, cell), col, 2.0)
			if not wp.is_target(c + Vector2i.RIGHT):
				draw_line(p + Vector2(cell, 0), p + Vector2(cell, cell), col, 2.0)


func _draw_ring(origin: Vector2, cell: float) -> void:
	var land := landing_point_now()
	var land_px := origin + land * cell
	var aim_px := origin + aim * cell
	var over := hammer.overcharge()
	var sweet := hammer.charging and hammer.in_sweet()
	var mark_col := Color(1.0, 0.3, 0.2) if over > 0.0 else (Color(0.5, 1.0, 0.45) if sweet else Color(1.0, 0.85, 0.3))
	# The figure 8 the landing point travels, faint, so its next move is never a surprise.
	var amp := sway_cells()
	if amp > 0.005:
		_build_eight()
		var path := PackedVector2Array()
		for k in range(0, _eight_points.size(), 4):
			path.append(aim_px + _eight_points[k] * amp * cell)
		path.append(aim_px + _eight_points[0] * amp * cell)
		draw_polyline(path, Color(0.85, 0.88, 1.0, 0.22), 1.5, true)
	# Aim cross, and a line to where the blow would land now (the visible sway and rattle).
	draw_line(aim_px - Vector2(6, 0), aim_px + Vector2(6, 0), Color(1, 1, 1, 0.8), 1.5)
	draw_line(aim_px - Vector2(0, 6), aim_px + Vector2(0, 6), Color(1, 1, 1, 0.8), 1.5)
	if land.distance_to(aim) > 0.02:
		draw_line(aim_px, land_px, Color(1.0, 0.5, 0.4, 0.8), 1.5)
	# Landing marker: a hammer-face circle where the blow lands.
	var face_tex := UiTheme.tex(UiTokens.FORGE_ROUND_MARKER)
	if face_tex != null:
		var fr := cell * 0.3
		draw_texture_rect(face_tex, Rect2(land_px - Vector2(fr, fr), Vector2(fr, fr) * 2.0), false, Color(1, 1, 1, 0.55))
	draw_arc(land_px, cell * 0.28, 0, TAU, 32, mark_col, 3.0)
	draw_circle(land_px, 3.5, mark_col)
	_draw_charge_bar(aim_px + Vector2(-cell, cell * 0.75), cell * 2.0)
	# Preview: which cell(s) the metal goes to.
	var c := Vector2i(floori(land.x), floori(land.y))
	if not wp.in_grid(c):
		return
	var slot := current()
	var cell_rect := Rect2(origin + Vector2(c) * cell, Vector2(cell, cell))
	if slot.design == &"chisel":
		draw_rect(cell_rect.grow(-2.0), Color(0.6, 0.9, 1.0, 0.9), false, 2.0)
		draw_line(cell_rect.position + Vector2(4, 4), cell_rect.end - Vector2(4, 4), Color(0.6, 0.9, 1.0, 0.7), 2.0)
		return
	var dir := push_direction(land)
	var centre := cell_rect.get_center()
	var arrow_col := Color(1.0, 0.95, 0.6, 0.9) if wp.excess(c) > 0.0 else Color(0.6, 0.6, 0.6, 0.6)
	if dir == Vector2i.ZERO:
		for d in ForgingWorkpiece.DIRS:
			_arrow(centre, centre + Vector2(d) * cell * 0.7, arrow_col)
	else:
		_arrow(centre, centre + Vector2(dir) * cell * 0.9, arrow_col)


## The charge bar under the cursor: fills while the left button is held, green sweet spot, red
## past it (the hammer rattles there).
func _draw_charge_bar(at: Vector2, width: float) -> void:
	var u := float(_layout.get("u", 1.0))
	var track_tex := UiTheme.tex(UiTokens.FORGE_BAR_TRACK)
	var bar := Rect2(at, Vector2(maxf(width, 90.0 * u), 10.0 * u))
	bar.position.x = at.x + (width - bar.size.x) * 0.5
	if track_tex != null:
		# Painted iron track; the zones and the fill sit in its inner channel.
		var frame := bar.grow_individual(8.0 * u, 5.0 * u, 8.0 * u, 5.0 * u)
		_draw_three_slice(track_tex, frame, 40.0)
	else:
		draw_rect(bar.grow(2.0), Color(0.05, 0.05, 0.06, 0.85))
		draw_rect(bar, Color(0.2, 0.2, 0.23))
	var lo := bar.position.x + bar.size.x * hammer.sweet_low()
	var hi := bar.position.x + bar.size.x * hammer.sweet_high()
	draw_rect(Rect2(Vector2(lo, bar.position.y), Vector2(hi - lo, bar.size.y)), Color(0.3, 0.75, 0.3, 0.8))
	draw_rect(Rect2(Vector2(hi, bar.position.y), Vector2(bar.end.x - hi, bar.size.y)), Color(0.6, 0.15, 0.1, 0.6))
	if hammer.charging:
		var over := hammer.overcharge()
		var col := Color(1.0, 0.85, 0.3)
		if hammer.in_sweet():
			col = Color(0.6, 1.0, 0.5)
		elif over > 0.0:
			col = Color(1.0, 0.25, 0.2, 0.7 + 0.3 * sin(_vis_time * 40.0))
		var fill_rect := Rect2(bar.position, Vector2(bar.size.x * hammer.charge, bar.size.y))
		var fill_tex := UiTheme.tex(UiTokens.FORGE_BAR_FILL)
		if fill_tex != null:
			var src := Rect2(Vector2.ZERO, Vector2(fill_tex.get_width() * clampf(hammer.charge, 0.0, 1.0), fill_tex.get_height()))
			draw_texture_rect_region(fill_tex, fill_rect, src, col.lightened(0.2))
		else:
			draw_rect(fill_rect, col)
		var cx := bar.position.x + bar.size.x * hammer.charge
		var marker_tex := UiTheme.tex(UiTokens.FORGE_BAR_MARKER)
		if marker_tex != null:
			var mh := bar.size.y + 10.0 * u
			var mw := mh * marker_tex.get_width() / marker_tex.get_height() * 1.6
			draw_texture_rect(marker_tex, Rect2(Vector2(cx - mw * 0.5, bar.position.y - 5.0 * u), Vector2(mw, mh)), false)
		else:
			draw_line(Vector2(cx, bar.position.y - 3), Vector2(cx, bar.end.y + 3), Color.WHITE, 2.0)
	else:
		draw_string(UiTheme.ui_font(), bar.position + Vector2(0, bar.size.y + 15.0 * u), "Hold to charge", HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, _fs(11), Color(0.85, 0.85, 0.9, 0.75))


## A horizontal bar drawn in three pieces so its rounded ends keep their shape.
func _draw_three_slice(tex: Texture2D, r: Rect2, cap_src: float) -> void:
	var ts := tex.get_size()
	var cap := minf(r.size.y * cap_src / ts.y, r.size.x * 0.5)
	draw_texture_rect_region(tex, Rect2(r.position, Vector2(cap, r.size.y)), Rect2(0, 0, cap_src, ts.y))
	draw_texture_rect_region(tex, Rect2(r.position + Vector2(cap, 0), Vector2(r.size.x - cap * 2.0, r.size.y)), Rect2(cap_src, 0, ts.x - cap_src * 2.0, ts.y))
	draw_texture_rect_region(tex, Rect2(Vector2(r.end.x - cap, r.position.y), Vector2(cap, r.size.y)), Rect2(ts.x - cap_src, 0, cap_src, ts.y))


## Workshop backdrop under a dark wash, so the anvil and the panels read first.
func _draw_backdrop(s: Vector2) -> void:
	MinigameArt.draw_backdrop(self, Rect2(Vector2.ZERO, s), Color(0.04, 0.03, 0.035), 0.62)


## The painted metal is grey; cold iron keeps it, hot iron takes the heat colour but keeps
## enough light for the hammer marks to read.
func _metal_tint(heat_col: Color) -> Color:
	var hot := clampf(heat_col.r * 1.6 - 0.55, 0.0, 1.0)
	var glow := Color(1.0, clampf(heat_col.g * 0.9 + 0.2, 0.0, 0.95), clampf(heat_col.b * 0.9 + 0.15, 0.0, 0.8))
	var t := Color(0.95, 0.95, 0.97).lerp(glow, hot)
	t.a = 1.0
	return t


## A wash of the heat colour over painted metal, so hot iron glows (up to near white) without
## losing its hammer marks.
func _heat_wash(rect: Rect2, heat_col: Color, alpha: float) -> void:
	if heat_col.r <= 0.5:
		return
	var glow := heat_col.lightened(0.15)
	glow.a = clampf((heat_col.r - 0.5) * 0.6 + (heat_col.g - 0.3) * 0.4, 0.0, 0.5) * alpha
	draw_rect(rect.grow(-rect.size.x * 0.07), glow)


## One grid cell of metal, painted: hammered flat when full and in the outline, worked when
## partly drawn out or spilled, a thin smear when little is left, a lump on top of excess.
## Shapes with Morrie's registered paint (every shape but the crescent) draw each target cell from
## that painting's own 32 px cell, so the metal reads as one piece; spill outside the outline keeps
## the approved worked-metal texture.
func _draw_metal_cell(c: Vector2i, r: Rect2, inner: Rect2, fill: float, amount: float, tgt: bool, heat_col: Color) -> void:
	var tint := _metal_tint(heat_col)
	var reg := Art.registered(shape_name) if tgt else null
	if reg != null:
		_draw_registered_cell(reg, c, r, inner, fill, heat_col)
	else:
		var id := UiTokens.FORGE_METAL_WORKED
		var rect := inner
		if fill >= 0.95:
			id = UiTokens.FORGE_METAL_FLAT if tgt else UiTokens.FORGE_METAL_WORKED
			rect = r.grow(1.0)
		elif fill < 0.35:
			id = UiTokens.FORGE_METAL_THIN
			rect = r.grow(-1.0)
			tint.a = 0.45 + fill
		var tex := UiTheme.tex(id)
		if tex == null:
			draw_rect(inner, heat_col)
			return
		draw_texture_rect(tex, rect, false, tint)
		_heat_wash(rect, heat_col, tint.a)
	if amount > wp.flat + 0.05:
		var extra := amount - wp.flat
		var lump_tex := UiTheme.tex(UiTokens.FORGE_METAL_LUMP)
		var lump := r.grow(-r.size.x * 0.5 * (1.0 - clampf(0.45 + 0.25 * extra, 0.45, 0.95)))
		if lump_tex != null:
			draw_texture_rect(lump_tex, lump, false, tint.lightened(0.2 + 0.05 * minf(extra, 2.0)))


## One target cell from the registered paint: the cold metal, with the red-hot (warming) and
## orange-hot states of the same cell faded in by the piece's heat. A partly filled cell shows the
## matching middle of its painted cell, so the paint stays registered to the grid.
func _draw_registered_cell(reg: Texture2D, c: Vector2i, r: Rect2, inner: Rect2, fill: float, heat_col: Color) -> void:
	var cs := reg.get_size() / Vector2(wp.columns, wp.rows)
	var src := Rect2(Vector2(c) * cs, cs)
	var dest := r
	var a := 1.0
	if fill < 0.95:
		dest = inner
		if fill < 0.35:
			dest = r.grow(-1.0)
			a = 0.45 + fill
		src = Rect2(src.position + (dest.position - r.position) / r.size * cs, dest.size / r.size * cs)
	draw_texture_rect_region(reg, dest, src, Color(1, 1, 1, a))
	var warm := clampf((temperature - 450.0) / maxf(1.0, _half_below - 450.0), 0.0, 1.0)
	var hot := clampf((temperature - _band_min) / maxf(1.0, _band_max - _band_min), 0.0, 1.0)
	var warm_tex := Art.registered_state(shape_name, &"warming")
	var hot_tex := Art.registered_state(shape_name, &"hot")
	if warm > 0.0 and warm_tex != null:
		draw_texture_rect_region(warm_tex, dest, src, Color(1, 1, 1, a * warm))
	if hot > 0.0 and hot_tex != null:
		draw_texture_rect_region(hot_tex, dest, src, Color(1, 1, 1, a * hot))
	if temperature > _band_max:
		# Toward burning the paint washes to yellow-white, as the approved cells do.
		_heat_wash(dest, heat_col, a * clampf((temperature - _band_max) / maxf(1.0, _burn_above - _band_max), 0.0, 1.0))


# --- Finished silhouette (the piece lifted off the grid) ---------------------------------------

## The item this forge step makes (its output; on a bench step with none, the shape in the
## material, e.g. boughsteel_hammer_head).
func release_item_id() -> StringName:
	if context != null and context.step != null and context.step.output_item != &"":
		return context.step.output_item
	var mat_id: StringName = context.material.id if context != null and context.material != null else &"boughsteel"
	return Art.item_for(mat_id, shape_name)


## Morrie's finished silhouette for this step's item, or null.
func release_texture() -> Texture2D:
	return Art.released(release_item_id())


## True once Done has finished the piece and its silhouette is drawn in place of the grid cells.
func showing_release() -> bool:
	return _released and release_texture() != null


## The finished piece's temperature on screen: it keeps cooling after Done (looks only).
func release_temperature() -> float:
	return maxf(20.0, temperature - _cool_rate * _release_seconds)


## How hot metal art is tinted: as painted when cold, washed toward the heat colour when hot (the
## crescent's own rule).
func _hot_art_tint(t: float) -> Color:
	var hot := clampf((t - 400.0) / maxf(1.0, _band_max - 400.0), 0.0, 1.0)
	return Color.WHITE.lerp(_heat_colour(t).lightened(0.35), 0.8 * hot)


## Where the silhouette sits and which part of its canvas is drawn. The canvas is registered to
## the 14x8 grid; the crescent pick head is fitted to the crescent's traced placement instead.
func _release_rects(origin: Vector2, cell: float, tex: Texture2D) -> Array[Rect2]:
	if cfg.piece_art_rect.has(shape_name):
		var box: Rect2 = cfg.piece_art_rect[shape_name]
		var per := tex.get_size() / Vector2(wp.columns, wp.rows)
		var cells := Art.released_cells(release_item_id(), wp.columns, wp.rows)
		return [Rect2(origin + box.position * cell, box.size * cell), Rect2(cells.position * per, cells.size * per)]
	return [Rect2(origin, Vector2(wp.columns, wp.rows) * cell), Rect2(Vector2.ZERO, tex.get_size())]


func _draw_released(origin: Vector2, cell: float) -> void:
	var tex := release_texture()
	if tex == null:
		return
	var rects := _release_rects(origin, cell, tex)
	draw_texture_rect_region(tex, rects[0], rects[1], _hot_art_tint(release_temperature()))


## The piece in the tongs, off the grid: the billet's painting fading into the finished
## silhouette as the match rises (a cast piece is already in shape). Returns the painted extent on
## screen, or an empty rect when there is no art (the old bar is drawn then).
func _draw_carried_piece(centre: Vector2, u: float) -> Rect2:
	var item := release_item_id()
	var done_tex := Art.released(item)
	var mat_id: StringName = context.material.id if context.material != null else &"boughsteel"
	var billet_id := StringName("%s_billet" % mat_id)
	var billet_tex: Texture2D = null if starts_from_casting() else Art.released(billet_id)
	if done_tex == null and billet_tex == null:
		return Rect2()
	var a := 1.0 if billet_tex == null else (0.0 if done_tex == null else piece_art_alpha())
	var pc := 12.0 * u
	var grid := Vector2(wp.columns, wp.rows)
	var canvas := Rect2(centre - grid * pc * 0.5, grid * pc)
	var tint := _hot_art_tint(temperature)
	if billet_tex != null and a < 1.0:
		draw_texture_rect(billet_tex, canvas, false, Color(tint, 1.0 - a))
	if done_tex != null and a > 0.0:
		draw_texture_rect(done_tex, canvas, false, Color(tint, a))
	var cells := Art.released_cells(item if a >= 0.5 else billet_id, wp.columns, wp.rows)
	return Rect2(canvas.position + cells.position * pc, cells.size * pc)


func _arrow(a: Vector2, b: Vector2, col: Color) -> void:
	draw_line(a, b, col, 3.0)
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([b + d * 6.0, b - d * 6.0 + n * 6.0, b - d * 6.0 - n * 6.0]), col)


func _draw_forge(font: Font) -> void:
	var r: Rect2 = _layout.forge
	var u := float(_layout.u)
	var panel := UiTheme.build().get_stylebox("panel", "HudFrame")
	if panel != null:
		draw_style_box(panel, r)
	else:
		draw_rect(r, Color(0.2, 0.15, 0.13))
	var mouth := Rect2(r.position + Vector2(14, 40) * u, Vector2(r.size.x - 28.0 * u, r.size.y - 80.0 * u))
	var flicker := 0.5 + 0.5 * sin(_vis_time * 11.0) * sin(_vis_time * 7.3)
	if AccessibilitySettings.reduced_effects():
		flicker = 0.5
	var fire := Color(0.9, 0.35, 0.08).lerp(Color(1.0, 0.7, 0.2), flicker * (1.0 if in_forge else 0.35))
	draw_rect(mouth, Color(0.08, 0.05, 0.04))
	draw_rect(Rect2(mouth.position + Vector2(0, mouth.size.y * 0.55), Vector2(mouth.size.x, mouth.size.y * 0.45)), fire)
	_draw_forge_flames(mouth, flicker)
	var bar := Rect2(r.position + Vector2(14.0 * u, r.size.y - 30.0 * u), Vector2(r.size.x - 28.0 * u, 10.0 * u))
	if in_forge:
		var burns := cfg.burn_seconds_in_forge > 0.0
		var share := clampf(fire_seconds / cfg.burn_seconds_in_forge, 0.0, 1.0) if burns else clampf(strain, 0.0, 1.0)
		draw_rect(bar, Color(0.15, 0.1, 0.1))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * share, bar.size.y)), Color(1.0, 0.3 + 0.5 * (1.0 - share), 0.1))
		var label := ("In the fire: burns at %d s" % roundi(cfg.burn_seconds_in_forge)) if burns else ("In the fire: strain %d%%" % roundi(strain * 100.0))
		draw_string(font, bar.position + Vector2(0, -4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.8, 0.6))
	elif tongs > 0.0:
		draw_rect(bar, Color(0.15, 0.12, 0.1))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * tongs, bar.size.y)), Color(0.75, 0.7, 0.6))
		draw_string(font, bar.position + Vector2(0, -4), "Tongs: %s" % ("into the fire" if forge_held else "back to the anvil"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.9, 0.85, 0.75))
	draw_string(UiTheme.heading_font(), r.position + Vector2(14, 26) * u, "Forge", HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(16), UiTokens.TEXT)
	# Key cap: lights up while Space is held.
	var cap := Rect2(r.position + Vector2(r.size.x - 74.0 * u, 10.0 * u), Vector2(60, 22) * u)
	draw_rect(cap, Color(1.0, 0.75, 0.3) if forge_held else Color(0.3, 0.27, 0.25))
	draw_rect(cap, Color(0.9, 0.85, 0.75), false, 1.5)
	draw_string(font, cap.position + Vector2(0, 16 * u), "Space", HORIZONTAL_ALIGNMENT_CENTER, cap.size.x, _fs(13), Color(0.12, 0.08, 0.05) if forge_held else Color(0.9, 0.85, 0.75))
	var hint := "Let go to take it out" if forge_held else "Hold Space to reheat"
	draw_string(font, r.position + Vector2(14, r.size.y + 18 * u), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(13), Color(1.0, 0.8, 0.5) if forge_held else Color(0.8, 0.75, 0.7))

	# Temperature gauge with the working band.
	var g: Rect2 = _layout.gauge
	var lo := 400.0
	var hi := _burn_above + 150.0
	var x_of := func(t: float) -> float: return g.position.x + g.size.x * clampf((t - lo) / (hi - lo), 0.0, 1.0)
	draw_rect(g, Color(0.12, 0.12, 0.14))
	draw_rect(Rect2(Vector2(x_of.call(_half_below), g.position.y), Vector2(x_of.call(_band_min) - x_of.call(_half_below), g.size.y)), Color(0.5, 0.35, 0.15, 0.6))
	draw_rect(Rect2(Vector2(x_of.call(_band_min), g.position.y), Vector2(x_of.call(_band_max) - x_of.call(_band_min), g.size.y)), Color(0.3, 0.6, 0.3, 0.8))
	draw_rect(Rect2(Vector2(x_of.call(_burn_above), g.position.y), Vector2(g.end.x - x_of.call(_burn_above), g.size.y)), Color(0.7, 0.2, 0.15, 0.8))
	var tx: float = x_of.call(temperature)
	draw_line(Vector2(tx, g.position.y - 4), Vector2(tx, g.end.y + 4), Color.WHITE, 3.0)
	draw_string(font, g.position + Vector2(0, -6), "Heat %d (work %d to %d)" % [roundi(temperature), roundi(_band_min), roundi(_band_max)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, _heat_colour(temperature).lightened(0.3))
	if not in_forge and temperature < _band_min:
		draw_string(font, g.position + Vector2(0, g.size.y + 16), "Cooling: blows move %d%%" % roundi(heat_share() * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.6, 0.4))

	# Strain bar: rises in the fire, damages the piece above the limit.
	var sb: Rect2 = _layout.strain
	var over := strain > cfg.strain_limit
	var strain_col := Color(0.85, 0.75, 0.3).lerp(Color(1.0, 0.25, 0.2), clampf(strain / maxf(0.01, cfg.strain_limit), 0.0, 1.0)) if not over else Color(1.0, 0.2, 0.15, 0.75 + 0.25 * sin(_vis_time * 14.0))
	draw_string(font, sb.position + Vector2(0, -6), "Strain %d%% (harms above %d%%)" % [roundi(strain * 100.0), roundi(cfg.strain_limit * 100.0)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, strain_col.lightened(0.2))
	draw_rect(sb, Color(0.12, 0.12, 0.14))
	draw_rect(Rect2(sb.position, Vector2(sb.size.x * strain, sb.size.y)), strain_col)
	var lx := sb.position.x + sb.size.x * cfg.strain_limit
	draw_rect(Rect2(Vector2(lx, sb.position.y), Vector2(sb.end.x - lx, sb.size.y)), Color(0.8, 0.15, 0.1, 0.25))
	draw_line(Vector2(lx, sb.position.y - 4), Vector2(lx, sb.end.y + 4), Color(1.0, 0.4, 0.3), 2.0)
	if strain_damage > 0.0:
		draw_string(font, sb.position + Vector2(0, sb.size.y + 16), "Strain damage: -%d%% precision" % roundi(strain_damage * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.45, 0.35))
	_draw_strain_stopwatch(sb, u)


## Morrie's stopwatch as a dial for the existing strain (not a timer: nothing counts down). The
## needle turns with strain, a full turn at 100 %, so the strain limit (75 %) sits at nine
## o'clock; past the limit the face shows its warning tint. Drawn only when the art loads.
func _draw_strain_stopwatch(sb: Rect2, u: float) -> void:
	var over := strain > cfg.strain_limit
	var face := Art.tex(Art.STOPWATCH_FACE_WARNING if over else Art.STOPWATCH_FACE)
	var needle := Art.tex(Art.STOPWATCH_NEEDLE)
	if face == null or needle == null:
		return
	var side := 56.0 * u
	var r := Rect2(Vector2(sb.position.x + (sb.size.x - side) * 0.5, sb.end.y + 24.0 * u), Vector2(side, side))
	var k := side / face.get_width()
	draw_texture_rect(face, r, false)
	var centre := r.position + Art.STOPWATCH_FACE_PIVOT * k
	# The strain limit, marked on the dial from the limit round to the top.
	draw_arc(centre, 25.0 * k, -PI * 0.5 + TAU * cfg.strain_limit, PI * 1.5, 16, Color(0.85, 0.15, 0.1, 0.45), maxf(2.0, 5.0 * k))
	draw_set_transform(centre, TAU * clampf(strain, 0.0, 1.0), Vector2(k, k))
	draw_texture(needle, -Art.STOPWATCH_NEEDLE_PIVOT)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var cap := Art.tex(Art.STOPWATCH_PIVOT)
	if cap != null:
		var cs := cap.get_size() * k
		draw_texture_rect(cap, Rect2(centre - cs * 0.5, cs), false)


## The tongs carrying the piece from the anvil (tongs = 0) into the fire (tongs = 1).
func _draw_tongs(origin: Vector2, cell: float) -> void:
	var r: Rect2 = _layout.forge
	var u := float(_layout.u)
	var mouth := Rect2(r.position + Vector2(14, 40) * u, Vector2(r.size.x - 28.0 * u, r.size.y - 80.0 * u))
	var anvil_c := origin + Vector2(wp.columns, wp.rows) * cell * 0.5
	var fire_c := mouth.get_center() + Vector2(0, mouth.size.y * 0.1)
	var t := ease(tongs, -2.0)
	# Lift in an arc so the piece clears the anvil edge on its way.
	var p := anvil_c.lerp(fire_c, t) + Vector2(0, -60.0 * u * sin(PI * t))
	var piece := Rect2(p - Vector2(42, 12) * u, Vector2(84, 24) * u)
	var carried := _draw_carried_piece(p, u)
	var metal := UiTheme.tex(UiTokens.FORGE_METAL_FLAT)
	if carried.size.x > 0.0:
		piece = carried
	elif metal != null:
		# The bar as a row of hammered squares, so the texture is not stretched.
		var tint := _metal_tint(_heat_colour(temperature))
		var n := ceili(piece.size.x / piece.size.y)
		var sq := piece.size.x / n
		for i in n:
			var sq_rect := Rect2(piece.position + Vector2(i * sq, (piece.size.y - sq) * 0.5), Vector2(sq, sq)).grow(1.0)
			draw_texture_rect(metal, sq_rect, false, tint)
			_heat_wash(sq_rect, _heat_colour(temperature), 1.0)
	else:
		draw_rect(piece.grow(2.0), _heat_colour(temperature).darkened(0.5))
		draw_rect(piece, _heat_colour(temperature))
	var grip := piece.position + Vector2(piece.size.x, piece.size.y * 0.5)
	var open_tex := UiTheme.tex(UiTokens.FORGE_TONGS_OPEN)
	var grip_tex := UiTheme.tex(UiTokens.FORGE_TONGS_GRIP)
	if open_tex != null and grip_tex != null:
		# Open at the very ends of the 1-second carry (picking up / letting go), gripped between.
		var gripping := tongs > 0.08 and tongs < 0.97
		var tex := grip_tex if gripping else open_tex
		var hinge := UiTokens.FORGE_TONGS_HINGE_GRIP if gripping else UiTokens.FORGE_TONGS_HINGE_OPEN
		var k := UiTokens.FORGE_TONGS_LENGTH * u / tex.get_width()
		# The jaw tips sit on the piece's right end; the handles trail down to the right.
		var tip_src := Vector2(hinge.x + UiTokens.FORGE_TONGS_JAW.x, hinge.y)
		var rot := 0.15
		var xf := Transform2D(rot, Vector2(k, k), 0.0, grip - Vector2(tip_src.x * k, tip_src.y * k).rotated(rot) + Vector2(-piece.size.x * (0.25 if carried.size.x > 0.0 else 0.4), 0))
		draw_set_transform_matrix(xf)
		draw_texture(tex, Vector2.ZERO)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var pivot := grip + Vector2(46, 8)
	var handle := pivot + Vector2(110, 40)
	var iron := Color(0.32, 0.32, 0.36)
	draw_line(grip + Vector2(-10, -8), pivot, iron, 5.0)
	draw_line(grip + Vector2(-10, 8), pivot, iron, 5.0)
	draw_line(pivot, handle + Vector2(0, -10), iron, 6.0)
	draw_line(pivot, handle + Vector2(0, 10), iron, 6.0)
	draw_circle(pivot, 5.0, Color(0.5, 0.5, 0.55))


## Flames in the forge mouth, reusing the smelting forge VFX sprites (S09-forging).
func _draw_forge_flames(mouth: Rect2, flicker: float) -> void:
	var flame_ids: Array = [UiTokens.SMELT_FX_FLAME]
	var strength := 1.0 if in_forge else 0.55
	var glow := UiTheme.tex(UiTokens.SMELT_FX_GLOW)
	if glow != null:
		draw_texture_rect(glow, mouth.grow(mouth.size.x * 0.04), false, Color(1, 0.75, 0.45, 0.35 + 0.35 * strength * flicker))
	var n := 3
	for i in n:
		var tex := UiTheme.tex(flame_ids[i % flame_ids.size()])
		if tex == null:
			return
		var h := mouth.size.y * (0.55 + 0.25 * strength) * (0.85 + 0.15 * sin(_vis_time * (5.0 + i) + i * 1.7) if not AccessibilitySettings.reduced_effects() else 1.0)
		var w := h * tex.get_width() / tex.get_height()
		var x := mouth.position.x + mouth.size.x * (i + 0.5) / n - w * 0.5
		var col := Color(1, 1, 1, (0.55 + 0.4 * flicker) * strength)
		draw_texture_rect(tex, Rect2(Vector2(x, mouth.end.y - h), Vector2(w, h)), false, col)


func _draw_rack(font: Font) -> void:
	var r: Rect2 = _layout.rack
	var u := float(_layout.u)
	draw_string(font, r.position + Vector2(0, 14 * u), "Tools (1 to 6, right-click swaps)", HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(13), UiTokens.TEXT_DIM)
	var slot_tex := UiTheme.tex(UiTokens.FORGE_RACK_SLOT)
	var burn_tex := UiTheme.tex(UiTokens.FORGE_BURN)
	for i in slots.size():
		var slot := slots[i]
		var sr := _rack_slot_rect(i)
		var usable: bool = slot.available and not slot.burnt
		if slot_tex != null:
			var base_tint := Color.WHITE if usable else Color(0.55, 0.55, 0.58)
			if i == current_slot:
				base_tint = Color(1.25, 1.12, 0.9)
			draw_texture_rect(slot_tex, sr, false, base_tint)
		else:
			var bg := Color(0.17, 0.17, 0.2)
			if i == current_slot:
				bg = Color(0.32, 0.28, 0.18)
			draw_rect(sr, bg)
		if i == current_slot:
			draw_rect(sr.grow(1.0), UiTokens.GOLD, false, 2.0)
		if slot.burnt and burn_tex != null:
			draw_texture_rect(burn_tex, Rect2(sr.position + Vector2(0, sr.size.y * 0.15), Vector2(sr.size.x, sr.size.x * burn_tex.get_height() / burn_tex.get_width())), false)
		var tint := Color(0.85, 0.85, 0.9) if usable else Color(0.4, 0.4, 0.45)
		# Icon: a hammer head or a chisel, sized by weight.
		var w_scale := ({&"light": 0.7, &"standard": 1.0, &"heavy": 1.35}[slot.weight] as float) * u
		var c := sr.position + Vector2(sr.size.x * 0.5, 34 * u)
		if slot.design == &"hammer":
			draw_line(c + Vector2(0, -4), c + Vector2(0, 22), Color(0.55, 0.4, 0.25) if usable else tint, 4.0)
			draw_rect(Rect2(c - Vector2(14, 12) * w_scale, Vector2(28, 12) * w_scale), tint)
		else:
			draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -16) * w_scale, c + Vector2(4, -16) * w_scale, c + Vector2(4, 12) * w_scale, c + Vector2(0, 20) * w_scale, c + Vector2(-4, 12) * w_scale]), tint)
		draw_string(font, sr.position + Vector2(6, 16) * u, str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), UiTokens.TEXT_DIM)
		var label: String = String(slot.weight).capitalize()
		var mat: CraftMaterialDef = slot.material
		if mat != null:
			label = mat.display_name
		draw_string(font, sr.position + Vector2(6 * u, sr.size.y - 26 * u), label, HORIZONTAL_ALIGNMENT_LEFT, sr.size.x - 10 * u, _fs(11), tint)
		var sub := ""
		if slot.burnt:
			sub = "burned"
		elif usable:
			sub = "ready"
		else:
			sub = "not owned"
		draw_string(font, sr.position + Vector2(6 * u, sr.size.y - 10 * u), sub, HORIZONTAL_ALIGNMENT_LEFT, sr.size.x - 10 * u, _fs(11), tint)
		if mat != null and not mat.safe_on_hot_work and usable and mat.ignite_seconds > 0.0:
			var share := clampf(slot.scorch / mat.ignite_seconds, 0.0, 1.0)
			draw_rect(Rect2(sr.position + Vector2(2, sr.size.y - 4), Vector2((sr.size.x - 4) * share, 3)), Color(1.0, 0.4, 0.1))
	var cur := current()
	var imp: CraftImplement = cur.implement
	var lines := PackedStringArray()
	if imp != null:
		lines.append(imp.describe())
		lines.append("Moves %.2f per blow, charges in %.2f s" % [cfg.metal_moved_per_blow * imp.power * ((cur.material as CraftMaterialDef).force_per_action if cur.material != null else 1.0), charge_seconds()])
		lines.append("Sweet spot %d%% to %d%% (anvil)" % [roundi(hammer.sweet_low() * 100.0), roundi(hammer.sweet_high() * 100.0)])
		var sway := sway_cells()
		lines.append("Sway %.2f cells, steady figure 8" % sway if sway > 0.005 else "No sway (steady hand)")
		lines.append("Past the sweet spot it rattles")
	var y := _rack_slot_rect(5).end.y + 18.0 * u
	for line in lines:
		draw_string(font, Vector2(r.position.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, _fs(12), UiTokens.TEXT_DIM)
		y += 16.0 * u


# --- Effects (clock-driven) -------------------------------------------------------------------

func _sparks_at(point: Vector2, count: int, heat: float, chip := false) -> void:
	for k in count:
		var v := Vector2.from_angle(_rng.randf_range(-PI, 0.0)) * _rng.randf_range(2.0, 6.0) * (0.4 + heat)
		# "chip" is presentation only: chisel cuts throw metal chips instead of sparks.
		_sparks.append({"pos": point, "vel": v, "life": _rng.randf_range(0.3, 0.7), "chip": chip})


func _popup(text: String, point: Vector2, colour: Color) -> void:
	_popups.append({"text": text, "pos": point, "life": 0.7, "colour": colour})


func _tick_effects(dt: float) -> void:
	for sp in _sparks:
		sp.vel = (sp.vel as Vector2) + Vector2(0, 14.0) * dt
		sp.pos = (sp.pos as Vector2) + (sp.vel as Vector2) * dt
		sp.life -= dt
	_sparks.assign(_sparks.filter(func(sp: Dictionary) -> bool: return sp.life > 0.0))
	for pu in _popups:
		pu.life -= dt
	_popups.assign(_popups.filter(func(pu: Dictionary) -> bool: return pu.life > 0.0))
	for k in _flash.keys():
		_flash[k] -= dt
		if _flash[k] <= 0.0:
			_flash.erase(k)
	_shake = maxf(0.0, _shake - 40.0 * dt)
