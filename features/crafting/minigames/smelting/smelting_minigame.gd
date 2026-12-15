class_name SmeltingMinigame
extends CraftMinigame
## Smelting (BLACKSMITHING_DESIGN.md section 9.1): melt the charge by keeping the furnace inside
## the temperature band, and keep the fire bed under the crucible fed, even and clear of ash.
##
##   Space (or click the bellows)   pump: each pump adds heat over one stroke
##   Hold left click on the coal    scoop coal onto the shovel, a handful of pieces at a time
##   Left click over the fire bed   drop the whole shovelful there (it lands under the blade)
##   Hold right click in the bed    brush: sweeps the way the mouse last moved, shoves light coal,
##                                  destroys any ash or powder it touches; heavy lumps stop it
##   Shift + left click in the bed  smack the coal with the shovel: lumps break into smaller
##                                  pieces and powder (wasted fuel), to dig down to the ash
##
## Heat leaks away all the time. Coal pieces are physics objects (SmeltingFirebox); each burns
## down, faster when hotter, and drops ash that settles at the bottom of the bed. Ash and powder
## choke the airflow so pumps do less, and ash left there fills the box. Each piece heats the
## area around it: a fire piled on one side heats the crucible unevenly and cracks it (F). With
## no coal the fire dies (F). The melt bar fills only while the temperature is in the band,
## fastest in the ideal zone. Too long above the band burns the charge (F).
##
## Speed = par / time to fill the melt bar. Precision = share of the melting time spent near the
## ideal heat (full credit in the ideal zone, partial credit out to the band edge), minus
## penalties for time above the band and time with a lopsided fire.
##
## Tool and station grade only make play harder (weaker pumps, a narrower ideal zone, a visible
## draught, a smaller and swinging shovel); none of it touches the scores. All timing runs on the
## dt handed to _tick(), and the firebox on fixed physics steps. Numbers:
## res://data/config/crafting/smelting.tres. Contract: features/crafting/MINIGAME_INTERFACE.md.

const CUE_DIR := "res://features/crafting/minigames/smelting/cues/"
const ROAR_CUE := &"smelt_fire_roar"

var cfg: SmeltingConfig

# --- What the furnace is doing (read by the view, the tests and the scripted players) ----------

## Furnace temperature in degrees.
var temperature: float = 0.0
## The fire bed: coal pieces, ash and powder, the brush (physics).
var firebox: SmeltingFirebox
## Coal burning in the fire bed, in lumps.
var fuel: float:
	get:
		return firebox.fuel() if firebox else 0.0
## Ash and powder in the box, in ash units (what chokes the pumps).
var ash: float:
	get:
		return firebox.dust_grains() * cfg.ash_per_grain if firebox else 0.0
## Melt progress, 0 to 1. The step completes at 1.
var melt: float = 0.0
## Seconds spent above the band so far (the burn meter). The charge burns at burn_seconds_to_fail.
var burn_seconds: float = 0.0
## Minigame seconds left in the current bellows stroke (0 = bellows at rest).
var stroke_left: float = 0.0
## True when Space was pressed during a stroke; the next stroke starts as this one ends.
var pump_queued: bool = false
## Coal pieces on the shovel (fuel of each, in lumps).
var shovel_load: Array[float] = []
## True while the left button is held on the coal pile.
var scooping: bool = false
## True while the right button is held: the brush is in the bed.
var brushing: bool = false
## Where the player holds the brush (firebox units) and which way it sweeps (+1 right, -1 left).
var brush_anchor := Vector2.ZERO
var brush_facing: float = 1.0
## Where the current sweep is, 0 to 1 (forward stroke first, then the lift back).
var brush_phase: float = 0.0
## Minigame seconds before the shovel can smack again.
var smack_left: float = 0.0
## Fuel-weighted position of the coal across the bed, -1 (left wall) to 1 (right wall).
var balance: float = 0.0
## The uneven meter: seconds of lopsided fire, easing off while it is even. Cracks at the limit.
var uneven_seconds: float = 0.0

# --- Fixed for this step, worked out in _start() from the material, implements and config -------

var band_min: float = 1250.0
var band_max: float = 1400.0
var ideal: float = 1325.0
## Degrees either side of `ideal` that count as ideal (shrinks with furnace and bellows precision).
var ideal_half: float = 30.0
var furnace_max: float = 1500.0
var heat_loss: float = 25.0
## Heat of one pump with a clean bed and no ash (heat_per_pump x bellows power).
var pump_heat: float = 40.0
## Seconds one pump's heat takes to arrive (longer with worse bellows).
var heat_arrival: float = 0.35
## Largest draught swing in degrees (0 with High furnace and bellows).
var draught_amplitude: float = 0.0
## How far the shovel blade swings, 0 to 1 (the shovel's sway).
var shovel_swing: float = 0.0
## Coal one shovelful carries, in lumps (shovel_capacity_lumps x shovel power).
var shovel_capacity: float = 1.5
## Seconds of ideal-zone melting the charge needs.
var melt_seconds: float = 20.0

# --- Bookkeeping for the score and the review ----------------------------------------------------

## True once the temperature has first reached the band; precision is measured from then on.
var reached_band: bool = false
var measured_seconds: float = 0.0
var credit_seconds: float = 0.0
var ideal_seconds: float = 0.0
var overheat_seconds: float = 0.0
var lopsided_seconds: float = 0.0
var pumps: int = 0
## Whole lumps of coal taken from the pack (the shovel draws on one at a time as it needs it).
var lumps_added: int = 0
## Coal scooped so far, in lumps.
var coal_scooped: float = 0.0
var drops: int = 0
var sweeps: int = 0
var smacks: int = 0
var powder_fuel: float = 0.0

## Short message shown under the furnace ("The fire bed is full."), and minigame seconds left.
var message: String = ""
var message_left: float = 0.0
## Per-tick change caused by the draught, in degrees per second (drawn as an arrow).
var draught_push: float = 0.0

## Heat on its way from recent pumps: [heat still to arrive, degrees per second].
var _heat_packets: Array[Vector2] = []
var _draught_phase := Vector2.ZERO
var _shovel_phase: float = 0.0
var _scoop_accum: float = 0.0
var _phys_accum: float = 0.0
var _rng := RandomNumberGenerator.new()
var _was_over: bool = false
var _warned_fuel: bool = false
var _view: SmeltingView
var _roar: AudioStreamPlayer


func _start() -> void:
	cfg = context.config as SmeltingConfig
	if cfg == null:
		push_warning("Smelting: context.config is not a SmeltingConfig; using defaults")
		cfg = SmeltingConfig.new()
	var mat := context.material
	band_min = mat.value(&"smelt_band_min", 1250.0) if mat else 1250.0
	band_max = mat.value(&"smelt_band_max", 1400.0) if mat else 1400.0
	ideal = mat.value(&"smelt_ideal", (band_min + band_max) * 0.5) if mat else (band_min + band_max) * 0.5
	var furnace := context.implement(&"furnace")
	var bellows := context.implement(&"bellows")
	var shovel := context.implement(&"shovel")
	furnace_max = furnace.value(&"furnace_max_temperature", 1500.0)
	heat_loss = furnace.value(&"furnace_heat_loss_per_second", 25.0)
	# Grade only makes play harder. Nothing below touches a score.
	pump_heat = cfg.heat_per_pump * bellows.power
	heat_arrival = maxf(bellows.by_precision(cfg.heat_arrival_seconds_best, cfg.heat_arrival_seconds_worst), 0.01)
	# The forge tier's room for error widens (or narrows) the melting band and the ideal zone
	# around the ideal temperature. The A forge plays exactly as configured.
	var tol := context.tolerance()
	band_min = ideal - (ideal - band_min) * tol
	band_max = ideal + (band_max - ideal) * tol
	var station_precision := (furnace.precision + bellows.precision) * 0.5
	ideal_half = minf(cfg.ideal_half_width * station_precision * tol, (band_max - band_min) * 0.5)
	draught_amplitude = cfg.draught_sway_max * (furnace.sway + bellows.sway) * 0.5
	shovel_swing = shovel.sway
	shovel_capacity = cfg.shovel_capacity_lumps * shovel.power
	var billets: float = float(context.step.params.get("charge_billets", 2)) if context.step else 2.0
	melt_seconds = cfg.melt_seconds_per_billet * billets

	temperature = cfg.start_temperature
	var rng := RandomNumberGenerator.new()
	rng.seed = context.rng_seed
	_draught_phase = Vector2(rng.randf() * TAU, rng.randf() * TAU)
	_shovel_phase = rng.randf() * TAU
	_rng.seed = context.rng_seed + 101
	_lay_start_bed()

	CraftAudio.register_cues(CUE_DIR)
	_build_view()
	_start_roar()


func _guide_lines() -> Array[String]:
	return [
		"Space (or click the bellows): pump. Each pump adds heat; heat leaks away all the time.",
		"Melting band %d to %d degrees, ideal %d (the gold zone, %d either side with this furnace)." % [roundi(band_min), roundi(band_max), roundi(ideal), roundi(ideal_half)],
		"The melt bar only fills inside the band, fastest in the gold zone.",
		"Hold left click on the coal pile to fill the shovel (%.1f lumps with this shovel). Left click over the fire bed to drop it all; it lands under the blade, so with a worse shovel wait for the swing." % shovel_capacity,
		"Each piece heats the area around it. Keep the coal even across the bed: a fire piled on one side cracks the crucible.",
		"Burnt coal drops ash to the bottom. Ash makes every pump weaker and fills the box. Hold right click in the bed to brush: move the mouse left or right to sweep that way. The brush destroys ash and powder and shoves light coal.",
		"Big lumps stop the brush. Shift + left click smacks them into smaller pieces, but some of the coal is lost as powder.",
		"Above %d degrees the burn meter fills. %d seconds in total burns the charge." % [roundi(band_max), roundi(cfg.burn_seconds_to_fail)],
		"The hollow marker left of the thermometer shows where the heat already on its way will take the furnace. Worse bellows deliver their heat later, so watch it rather than the real marker.",
		"Watch the draught needle on the chimney: it pushes the heat up and down slowly. Pump a little more when it pulls down.",
	]


# --- Player actions. Input handlers and scripted players call only these. ----------------------

## Pumps the bellows. During a stroke, the press is remembered and pumps when the stroke ends.
## Returns false when nothing happened (not running, or no stamina or mana).
func pump() -> bool:
	if not accepting_input():
		return false
	if stroke_left > 0.0:
		pump_queued = true
		return true
	return _start_stroke()


## Starts filling the shovel from the coal pile (left button held on the pile). Pieces come
## on in _tick() until the shovel is full or the button is let go (stop_scooping()). False if
## the shovel is already full or there is no coal to hand.
func start_scooping() -> bool:
	if not accepting_input():
		return false
	if shovel_fuel() >= shovel_capacity - cfg.piece_fuel_min * 0.5:
		_say("The shovel is full. Click over the fire bed to drop it.")
		play_sound(&"smelt_refused")
		return false
	if coal_scooped >= float(lumps_added) - 0.0001 and consumable_count(&"coal") < 1:
		_say("No coal left to add.")
		play_sound(&"smelt_refused")
		return false
	scooping = true
	return true


func stop_scooping() -> void:
	scooping = false


## Coal on the shovel, in lumps.
func shovel_fuel() -> float:
	var f := 0.0
	for v in shovel_load:
		f += v
	return f


## Where coal dropped with the mouse at `x` lands (firebox units): under the swinging blade.
func landing_x(x: float) -> float:
	return clampf(x + shovel_offset() * cfg.shovel_drop_sway, 0.0, firebox.width)


## Drops the whole shovelful into the bed with the mouse at `x` (firebox units). The pieces fall
## from the grate under the blade and cannot be picked up again. False if the shovel is empty,
## the bed is full there, or there is no stamina.
func drop_coal(x: float) -> bool:
	if not accepting_input():
		return false
	if shovel_load.is_empty():
		_say("The shovel is empty: hold left click on the coal pile first.")
		play_sound(&"smelt_refused")
		return false
	var lx := landing_x(x)
	if firebox.surface_y(lx) < cfg.drop_min_clearance:
		_say("The fire bed is full there.")
		play_sound(&"smelt_refused")
		return false
	if not spend_stamina_for(&"add_fuel"):
		_say_tired()
		return false
	scooping = false
	var dropped := 0.0
	# The shovelful tips out as a loose clump under the blade: rows of pieces side by side,
	# none overlapping, so they fall together rather than bursting apart.
	var rows: Array = [[]]
	var row_w := 0.0
	for f in shovel_load:
		var d := 2.0 * SmeltingFirebox.radius_for(f, cfg.coal_radius_per_lump) + 0.4
		if row_w + d > cfg.drop_clump_width and not rows[-1].is_empty():
			rows.append([])
			row_w = 0.0
		rows[-1].append(f)
		row_w += d
	var y := 0.0
	for row: Array in rows:
		var widths: Array[float] = []
		var total := 0.0
		var rmax := 0.0
		for f: float in row:
			var r := SmeltingFirebox.radius_for(f, cfg.coal_radius_per_lump)
			widths.append(2.0 * r + 0.4)
			total += 2.0 * r + 0.4
			rmax = maxf(rmax, r)
		var px := lx - total * 0.5
		for i in row.size():
			firebox.add_piece(Vector2(px + widths[i] * 0.5, y + rmax + 0.2), row[i],
					Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(5.0, 20.0)))
			px += widths[i]
			dropped += row[i]
		y += 2.0 * rmax + 0.4
	shovel_load.clear()
	temperature = maxf(cfg.ambient_temperature, temperature - cfg.coal_chill * dropped)
	drops += 1
	_warned_fuel = false
	play_sound(&"smelt_coal")
	return true


## Puts the brush into the bed at `pos` (firebox units; right button pressed). It sweeps while
## held, the way the mouse last moved (towards the middle to begin with).
func start_brush(pos: Vector2) -> bool:
	if not accepting_input():
		return false
	if not spend_stamina_for(&"ash_scoop", cfg.brush_stamina_share):
		_say_tired()
		return false
	brushing = true
	brush_anchor = _clamp_to_box(pos)
	brush_facing = 1.0 if brush_anchor.x < firebox.width * 0.5 else -1.0
	brush_phase = 0.0
	sweeps += 1
	play_sound(&"smelt_ash")
	return true


## Moves the held brush. Moving left turns it to sweep left; moving right, right.
func move_brush(pos: Vector2) -> void:
	if not brushing:
		return
	var p := _clamp_to_box(pos)
	if absf(p.x - brush_anchor.x) > 0.25:
		brush_facing = signf(p.x - brush_anchor.x)
	brush_anchor = p


func stop_brush() -> void:
	brushing = false
	firebox.brush_active = false


## The bristle head right now (firebox units), and whether it is down in the bed (forward
## stroke) or lifted on the way back.
func brush_head() -> Rect2:
	var fwd := cfg.brush_forward_share
	var half := cfg.brush_reach * 0.5
	var off: float
	var lift := 0.0
	if brush_phase < fwd:
		off = lerpf(-half, half, brush_phase / fwd)
	else:
		off = lerpf(half, -half, (brush_phase - fwd) / maxf(1.0 - fwd, 0.001))
		lift = cfg.brush_height * 1.2
	var w := cfg.brush_width
	var h := cfg.brush_height
	var cx := clampf(brush_anchor.x + off * brush_facing, w * 0.5, firebox.width - w * 0.5)
	var cy := clampf(brush_anchor.y - lift, h * 0.5, firebox.height - h * 0.5)
	return Rect2(cx - w * 0.5, cy - h * 0.5, w, h)


func brush_down() -> bool:
	return brushing and brush_phase < cfg.brush_forward_share


## Smacks the coal at `pos` (firebox units) with the shovel (Shift + left click): lumps nearby
## break into smaller pieces, losing some fuel as powder. False if nothing was hit, the shovel
## is still swinging back, or there is no stamina.
func smack(pos: Vector2) -> bool:
	if not accepting_input() or smack_left > 0.0:
		return false
	if not spend_stamina_for(&"ash_scoop", cfg.smack_stamina_share):
		_say_tired()
		return false
	smack_left = cfg.smack_seconds
	var hit := firebox.smack(pos, cfg.smack_radius)
	if hit.broken == 0:
		return false
	wear_action(&"shovel")
	smacks += 1
	powder_fuel += hit.powder_fuel
	play_sound(&"smelt_coal")
	return true


# --- Readouts (view, scripted players, tests) ---------------------------------------------------

## Pump strength left after ash: 1 with no ash, 0.6 with 5 ash at the default settings.
func airflow() -> float:
	return clampf(1.0 - cfg.airflow_loss_per_ash * ash, 0.0, 1.0)


## How strongly the fire burns: 1 with at least full_fire_lumps of coal, less below.
func fire_strength() -> float:
	return clampf(fuel / maxf(cfg.full_fire_lumps, 0.001), 0.0, 1.0)


## Heat the next pump would add right now.
func next_pump_heat() -> float:
	return pump_heat * airflow() * fire_strength()


## Where the shovel blade is in its swing: -1 (far left) to 1 (far right), 0 under the mouse.
## Always 0 with the grade S shovel.
func shovel_offset() -> float:
	if shovel_swing <= 0.0 or cfg.shovel_swing_period_seconds <= 0.0:
		return 0.0
	return sin(TAU * elapsed() / cfg.shovel_swing_period_seconds + _shovel_phase) * shovel_swing


## The draught's push on the temperature at minigame time `t`, in degrees (a slow swing of up to
## draught_amplitude either way). Deterministic and drawn on screen.
func draught_offset(t: float) -> float:
	if draught_amplitude <= 0.0 or cfg.draught_period_seconds <= 0.0:
		return 0.0
	var w := TAU / cfg.draught_period_seconds
	return draught_amplitude * (0.75 * sin(w * t + _draught_phase.x) + 0.25 * sin(1.7 * w * t + _draught_phase.y))


## Melting speed at a temperature, 0 to 1: 1 in the ideal zone, falling to melt_rate_at_band_edge
## at the band edges, 0 outside the band.
func melt_rate(t: float) -> float:
	if t < band_min or t > band_max:
		return 0.0
	var d := absf(t - ideal)
	if d <= ideal_half:
		return 1.0
	var edge := (band_max - ideal) if t > ideal else (ideal - band_min)
	if edge <= ideal_half:
		return 1.0
	return lerpf(1.0, cfg.melt_rate_at_band_edge, clampf((d - ideal_half) / (edge - ideal_half), 0.0, 1.0))


## Precision credit for a second at a temperature, 0 to 1: 1 in the ideal zone, 0 from
## credit_falloff_degrees beyond it, and 0 anywhere outside the band.
func credit(t: float) -> float:
	if t < band_min or t > band_max:
		return 0.0
	var beyond := absf(t - ideal) - ideal_half
	if beyond <= 0.0:
		return 1.0
	if cfg.credit_falloff_degrees <= 0.0:
		return 0.0
	return clampf(1.0 - beyond / cfg.credit_falloff_degrees, 0.0, 1.0)


## Precision the step would get if the melt finished right now.
func precision_now() -> float:
	if measured_seconds <= 0.0:
		return 0.0
	var lost := cfg.overheat_penalty * overheat_seconds + cfg.uneven_penalty * lopsided_seconds
	return clampf((credit_seconds - lost) / measured_seconds, 0.0, 1.0)


## True while the fire is piled too far to one side.
func lopsided() -> bool:
	return absf(balance) > cfg.balance_limit


## Heat still on its way from recent pumps (drawn as the hollow marker on the thermometer).
func heat_in_flight() -> float:
	var total := 0.0
	for p in _heat_packets:
		total += p.x
	return total


## Where the temperature is heading `seconds` from now if nothing else is done: heat already on
## its way from earlier pumps, heat loss and the draught's swing (all of it on screen). With
## `extra_pump`, as if one more pump started now. The hollow marker on the thermometer shows
## forecast(heat_arrival).
func forecast(seconds: float, extra_pump: bool = false) -> float:
	var t := temperature - heat_loss * seconds
	t += draught_offset(elapsed() + seconds) - draught_offset(elapsed())
	for p in _heat_packets:
		t += minf(p.x, p.y * seconds)
	if extra_pump:
		var h := next_pump_heat()
		t += minf(h, h / heat_arrival * seconds)
	return t


func in_ideal() -> bool:
	return absf(temperature - ideal) <= ideal_half


# --- Simulation --------------------------------------------------------------------------------

func _tick(dt: float) -> void:
	var t0 := elapsed() - dt

	# Heat from earlier pumps arrives over heat_arrival seconds each.
	for i in range(_heat_packets.size() - 1, -1, -1):
		var p := _heat_packets[i]
		var part := minf(p.x, p.y * dt)
		temperature += part
		p.x -= part
		if p.x <= 0.0001:
			_heat_packets.remove_at(i)
		else:
			_heat_packets[i] = p
	# Bellows stroke; a press during it pumps again as it ends.
	if stroke_left > 0.0:
		stroke_left -= dt
		if stroke_left <= 0.0:
			stroke_left = 0.0
			if pump_queued:
				pump_queued = false
				_start_stroke()
	message_left = maxf(0.0, message_left - dt)
	smack_left = maxf(0.0, smack_left - dt)
	_tick_shovel(dt)
	_tick_brush(dt)
	_tick_firebox(dt)

	temperature -= heat_loss * dt
	var swing := draught_offset(t0 + dt) - draught_offset(t0)
	temperature += swing
	draught_push = swing / dt
	temperature = clampf(temperature, cfg.ambient_temperature, furnace_max)

	# Coal burns faster when hotter; burnt coal drops ash (in the firebox).
	var f := fuel
	firebox.burn(minf(f, dt / cfg.coal_burn_seconds * maxf(cfg.min_burn_share, temperature / ideal)))
	f = fuel
	if f <= 0.0001:
		_end_badly(&"fire_out", "The fire went out: the bed ran out of coal.")
		return
	if f < cfg.fuel_low_warning_lumps and not _warned_fuel:
		_warned_fuel = true
		play_sound(&"smelt_fire_low")

	# A fire piled on one side heats the crucible unevenly.
	balance = firebox.balance() if f >= cfg.balance_min_fuel else 0.0
	if lopsided():
		uneven_seconds += dt
		if reached_band:
			lopsided_seconds += dt
		if uneven_seconds >= cfg.uneven_seconds_to_fail:
			_end_badly(&"cracked", "The crucible cracked: the fire was piled on one side.")
			return
	else:
		uneven_seconds = maxf(0.0, uneven_seconds - dt * cfg.uneven_recovery_rate)

	# Melting and the score bookkeeping.
	if temperature >= band_min:
		reached_band = true
	if reached_band:
		measured_seconds += dt
		credit_seconds += credit(temperature) * dt
		if in_ideal():
			ideal_seconds += dt
		melt += melt_rate(temperature) * dt / melt_seconds
	var over := temperature > band_max
	if over:
		overheat_seconds += dt
		burn_seconds += dt
		if not _was_over:
			play_sound(&"smelt_overheat")
		if burn_seconds >= cfg.burn_seconds_to_fail:
			_end_badly(&"burned", "The charge burned: too long above %d degrees." % roundi(band_max))
			return
	_was_over = over

	if melt >= 1.0:
		melt = 1.0
		_finish_melt()
		return
	_update_roar()
	if _view:
		# Presentation only: the fire effects run on the same minigame clock.
		_view.advance_fx(dt)


func _start_stroke() -> bool:
	if not spend_stamina_for(&"bellows_pump"):
		_say_tired()
		return false
	stroke_left = cfg.pump_stroke_seconds
	var heat := next_pump_heat()
	_heat_packets.append(Vector2(heat, heat / heat_arrival))
	pumps += 1
	play_sound(&"smelt_bellows")
	return true


func _tick_shovel(dt: float) -> void:
	if not scooping:
		return
	_scoop_accum += dt * cfg.scoop_pieces_per_second
	while _scoop_accum >= 1.0:
		_scoop_accum -= 1.0
		var room := shovel_capacity - shovel_fuel()
		if room < cfg.piece_fuel_min * 0.5:
			scooping = false
			return
		var piece := minf(_rng.randf_range(cfg.piece_fuel_min, cfg.piece_fuel_max), room)
		# The shovel draws on the pack a whole lump at a time.
		if coal_scooped + piece > float(lumps_added) + 0.0001:
			if consumable_count(&"coal") < 1 or not use_consumable(&"coal", 1):
				scooping = false
				_say("No coal left to add.")
				return
			lumps_added += 1
		coal_scooped += piece
		shovel_load.append(piece)


func _tick_brush(dt: float) -> void:
	firebox.brush_active = false
	if not brushing:
		return
	# A heavy lump, or more coal than the bristles can shove, stops the forward stroke until the
	# brush is moved or the lump smacked.
	var stopped := (firebox.brush_blocked or firebox.brush_jammed) and brush_down()
	if not stopped:
		brush_phase += dt / maxf(cfg.brush_stroke_seconds, 0.01)
	if brush_phase >= 1.0:
		brush_phase = fmod(brush_phase, 1.0)
		if not spend_stamina_for(&"ash_scoop", cfg.brush_stamina_share):
			_say_tired()
			stop_brush()
			return
		sweeps += 1
	firebox.brush_active = brush_down()
	firebox.brush_rect = brush_head()
	firebox.brush_facing = brush_facing
	firebox.brush_push_max_fuel = cfg.brush_push_max_fuel


func _tick_firebox(dt: float) -> void:
	var h := 1.0 / maxf(cfg.physics_steps_per_second, 1.0)
	_phys_accum += dt
	while _phys_accum >= h:
		_phys_accum -= h
		firebox.step(h)


func _lay_start_bed() -> void:
	firebox = SmeltingFirebox.new(cfg, context.rng_seed + 7)
	var n := maxi(1, ceili(cfg.start_fuel_lumps / 0.3))
	for i in n:
		var x := firebox.width * lerpf(0.25, 0.75, (i + 0.5) / n)
		firebox.add_piece(Vector2(x, firebox.height - 8.0 - (i % 2) * 6.0), cfg.start_fuel_lumps / n)
	firebox.lay_ash(roundi(cfg.start_ash / maxf(cfg.ash_per_grain, 0.0001)))
	for i in 90:
		firebox.step(1.0 / 60.0)
	balance = firebox.balance()


func _clamp_to_box(pos: Vector2) -> Vector2:
	return Vector2(clampf(pos.x, 0.0, firebox.width), clampf(pos.y, 0.0, firebox.height))


func _finish_melt() -> void:
	add_note("Time in the ideal zone: %d%%" % roundi(100.0 * ideal_seconds / maxf(measured_seconds, 0.001)))
	if overheat_seconds > 0.0:
		add_note("Time above the band: %.1f s" % overheat_seconds)
	if lopsided_seconds > 0.0:
		add_note("Time with the fire on one side: %.1f s" % lopsided_seconds)
	if lumps_added > 0:
		add_note("Coal added: %d" % lumps_added)
	if powder_fuel > 0.05:
		add_note("Coal lost as powder: %.1f lumps" % powder_fuel)
	play_sound(&"smelt_melt_done")
	_stop_roar()
	complete(precision_now())
	if _view:
		_view.queue_redraw()


func _end_badly(reason: StringName, text: String) -> void:
	play_sound(&"smelt_fail")
	_stop_roar()
	fail(reason, text)
	if _view:
		_view.queue_redraw()


func _say(text: String) -> void:
	message = text
	message_left = 2.5


func _say_tired() -> void:
	_say("Out of stamina and mana: wait a moment for working stamina to return.")
	play_sound(&"smelt_refused")


# --- Input -------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if accepting_input() and CraftMinigame.is_space_press(event):
		pump()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if _view == null:
		return
	if event is InputEventMouseMotion:
		_view.pointer = event.position
		_view.hover = _view.hit(event.position)
		if brushing:
			move_brush(_view.to_box(event.position))
		_view.queue_redraw()
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	_view.pointer = mb.position
	if not mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			stop_scooping()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			stop_brush()
		accept_event()
		return
	if not accepting_input():
		return
	var where := _view.hit(mb.position)
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if where == &"firebox":
			start_brush(_view.to_box(mb.position))
		accept_event()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	match where:
		&"coal":
			start_scooping()
		&"firebox":
			if mb.shift_pressed:
				smack(_view.to_box(mb.position))
			else:
				drop_coal(_view.to_box(mb.position).x)
		&"bellows":
			pump()
	accept_event()


# --- View and sound ----------------------------------------------------------------------------

func _build_view() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_view = SmeltingView.new()
	_view.game = self
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)


## The fire's roar: a loop whose loudness follows the temperature. Only where sound can be heard
## (not in headless test runs, where a playing loop at shutdown is reported as a leak).
func _start_roar() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cue: SoundCue = Audio.cues.get(ROAR_CUE)
	if cue == null or cue.streams.is_empty():
		return
	_roar = AudioStreamPlayer.new()
	_roar.stream = cue.streams[0]
	_roar.bus = cue.bus
	add_child(_roar)
	_update_roar()
	_roar.play()


func _update_roar() -> void:
	if _roar == null:
		return
	var cue: SoundCue = Audio.cues.get(ROAR_CUE)
	var k := clampf(inverse_lerp(cfg.display_min_temperature, band_max + 50.0, temperature), 0.0, 1.0)
	_roar.volume_db = (cue.volume_db if cue else 0.0) + lerpf(-22.0, 0.0, k)
	_roar.pitch_scale = lerpf(0.85, 1.15, k)


func _stop_roar() -> void:
	if _roar != null:
		_roar.stop()


func _exit_tree() -> void:
	_stop_roar()
