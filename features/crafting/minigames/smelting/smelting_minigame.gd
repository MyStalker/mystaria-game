class_name SmeltingMinigame
extends CraftMinigame
## Smelting (BLACKSMITHING_DESIGN.md section 9.1): melt the charge by keeping the furnace inside
## the temperature band.
##
##   Space (or click the bellows)  pump: each pump adds heat over one stroke
##   Click the coal pile            add a lump to the fire bed
##   Click the ash door             shovel out ash (click when the swinging shovel is centred)
##
## Heat leaks away all the time. Coal burns down, faster when hotter; with no coal the fire dies
## (F). Ash from burnt coal chokes the airflow so pumps do less. The melt bar fills only while
## the temperature is in the band, fastest in the ideal zone. Too long above the band burns the
## charge (F).
##
## Speed = par / time to fill the melt bar. Precision = share of the melting time spent near the
## ideal heat (full credit in the ideal zone, partial credit out to the band edge), minus a
## penalty for time above the band.
##
## Tool and station grade only make play harder (weaker pumps, a narrower ideal zone, a visible
## draught, a swinging shovel); none of it touches the scores. All timing runs on the dt handed
## to _tick(). Numbers: res://data/config/crafting/smelting.tres. Contract:
## features/crafting/MINIGAME_INTERFACE.md.

const CUE_DIR := "res://features/crafting/minigames/smelting/cues/"
const ROAR_CUE := &"smelt_fire_roar"

var cfg: SmeltingConfig

# --- What the furnace is doing (read by the view, the tests and the scripted players) ----------

## Furnace temperature in degrees.
var temperature: float = 0.0
## Coal burning in the fire bed, in lumps.
var fuel: float = 0.0
## Ash in the furnace.
var ash: float = 0.0
## Melt progress, 0 to 1. The step completes at 1.
var melt: float = 0.0
## Seconds spent above the band so far (the burn meter). The charge burns at burn_seconds_to_fail.
var burn_seconds: float = 0.0
## Minigame seconds left in the current bellows stroke (0 = bellows at rest).
var stroke_left: float = 0.0
## True when Space was pressed during a stroke; the next stroke starts as this one ends.
var pump_queued: bool = false
## Minigame seconds left in the current scoop (0 = shovel ready).
var scoop_left: float = 0.0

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
## How far the shovel swings across the ash door, 0 to 1 (the shovel's sway).
var shovel_swing: float = 0.0
## Ash one centred scoop clears (ash_per_scoop x shovel power).
var scoop_amount: float = 1.0
## Seconds of ideal-zone melting the charge needs.
var melt_seconds: float = 20.0

# --- Bookkeeping for the score and the review ----------------------------------------------------

## True once the temperature has first reached the band; precision is measured from then on.
var reached_band: bool = false
var measured_seconds: float = 0.0
var credit_seconds: float = 0.0
var ideal_seconds: float = 0.0
var overheat_seconds: float = 0.0
var pumps: int = 0
var lumps_added: int = 0
var scoops: int = 0
var ash_spilled: float = 0.0

## Short message shown under the furnace ("The fire bed is full."), and minigame seconds left.
var message: String = ""
var message_left: float = 0.0
## Per-tick change caused by the draught, in degrees per second (drawn as an arrow).
var draught_push: float = 0.0

## Heat on its way from recent pumps: [heat still to arrive, degrees per second].
var _heat_packets: Array[Vector2] = []
var _draught_phase := Vector2.ZERO
var _shovel_phase: float = 0.0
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
	var station_precision := (furnace.precision + bellows.precision) * 0.5
	ideal_half = minf(cfg.ideal_half_width * station_precision, (band_max - band_min) * 0.5)
	draught_amplitude = cfg.draught_sway_max * (furnace.sway + bellows.sway) * 0.5
	shovel_swing = shovel.sway
	scoop_amount = cfg.ash_per_scoop * shovel.power
	var billets: float = float(context.step.params.get("charge_billets", 2)) if context.step else 2.0
	melt_seconds = cfg.melt_seconds_per_billet * billets

	temperature = cfg.start_temperature
	fuel = cfg.start_fuel_lumps
	ash = cfg.start_ash
	var rng := RandomNumberGenerator.new()
	rng.seed = context.rng_seed
	_draught_phase = Vector2(rng.randf() * TAU, rng.randf() * TAU)
	_shovel_phase = rng.randf() * TAU

	CraftAudio.register_cues(CUE_DIR)
	_build_view()
	_start_roar()


func _guide_lines() -> Array[String]:
	return [
		"Space (or click the bellows): pump. Each pump adds heat; heat leaks away all the time.",
		"Melting band %d to %d degrees, ideal %d (the gold zone, %d either side with this furnace)." % [roundi(band_min), roundi(band_max), roundi(ideal), roundi(ideal_half)],
		"The melt bar only fills inside the band, fastest in the gold zone.",
		"Click the coal pile to add a lump. With no coal the fire dies and the charge is lost.",
		"Click the ash door to shovel ash out: ash makes every pump weaker. Click when the shovel is over the centre mark.",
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


## Adds one lump of coal to the fire bed. False if the bed is full, there is no coal, or no
## stamina.
func add_coal() -> bool:
	if not accepting_input():
		return false
	if fuel + 1.0 > cfg.fuel_bed_max_lumps + 0.001:
		_say("The fire bed is full.")
		play_sound(&"smelt_refused")
		return false
	if consumable_count(&"coal") < 1:
		_say("No coal left to add.")
		play_sound(&"smelt_refused")
		return false
	if not spend_stamina_for(&"add_fuel"):
		_say_tired()
		return false
	if not use_consumable(&"coal", 1):
		_say("No coal left to add.")
		return false
	fuel += 1.0
	temperature = maxf(cfg.ambient_temperature, temperature - cfg.coal_chill)
	lumps_added += 1
	_warned_fuel = false
	play_sound(&"smelt_coal")
	return true


## Shovels ash out through the ash door. How much comes out depends on where the swinging
## shovel is (see shovel_offset()). False if a scoop is under way, there is no ash, or no stamina.
func scoop_ash() -> bool:
	if not accepting_input() or scoop_left > 0.0:
		return false
	if ash <= 0.01:
		_say("There is no ash to clear.")
		play_sound(&"smelt_refused")
		return false
	if not spend_stamina_for(&"ash_scoop"):
		_say_tired()
		return false
	var spill := spill_share_now()
	var removed := minf(ash, scoop_amount * (1.0 - spill))
	ash -= removed
	ash_spilled += scoop_amount * spill
	temperature = maxf(cfg.ambient_temperature, temperature - cfg.ash_door_chill)
	scoop_left = cfg.scoop_seconds
	scoops += 1
	if spill > 0.15:
		_say("Spilled some: click when the shovel is over the centre mark.")
	play_sound(&"smelt_ash")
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


## Where the shovel is in its swing: -1 (far left) to 1 (far right), 0 over the centre mark.
## Always 0 with the grade S shovel.
func shovel_offset() -> float:
	if shovel_swing <= 0.0 or cfg.shovel_swing_period_seconds <= 0.0:
		return 0.0
	return sin(TAU * elapsed() / cfg.shovel_swing_period_seconds + _shovel_phase) * shovel_swing


## Share of a scoop that would spill if made now.
func spill_share_now() -> float:
	return cfg.shovel_spill_max * absf(shovel_offset())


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
	return clampf((credit_seconds - cfg.overheat_penalty * overheat_seconds) / measured_seconds, 0.0, 1.0)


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
	scoop_left = maxf(0.0, scoop_left - dt)
	message_left = maxf(0.0, message_left - dt)

	temperature -= heat_loss * dt
	var swing := draught_offset(t0 + dt) - draught_offset(t0)
	temperature += swing
	draught_push = swing / dt
	temperature = clampf(temperature, cfg.ambient_temperature, furnace_max)

	# Coal burns faster when hotter; burnt coal turns to ash.
	var burnt := minf(fuel, dt / cfg.coal_burn_seconds * maxf(cfg.min_burn_share, temperature / ideal))
	fuel -= burnt
	ash = minf(cfg.ash_max, ash + burnt * cfg.ash_per_coal)
	if fuel <= 0.0001:
		fuel = 0.0
		_end_badly(&"fire_out", "The fire went out: the bed ran out of coal.")
		return
	if fuel < cfg.fuel_low_warning_lumps and not _warned_fuel:
		_warned_fuel = true
		play_sound(&"smelt_fire_low")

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
		_view.queue_redraw()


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


func _finish_melt() -> void:
	add_note("Time in the ideal zone: %d%%" % roundi(100.0 * ideal_seconds / maxf(measured_seconds, 0.001)))
	if overheat_seconds > 0.0:
		add_note("Time above the band: %.1f s" % overheat_seconds)
	if lumps_added > 0:
		add_note("Coal added: %d" % lumps_added)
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
		_view.hover = _view.hit(event.position)
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not accepting_input():
		return
	match _view.hit(event.position):
		&"coal":
			add_coal()
		&"ash":
			scoop_ash()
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
