class_name SmeltingMinigame
extends CraftMinigame
## Smelting (BLACKSMITHING_DESIGN.md section 9.1): melt the charge by keeping the furnace inside
## the temperature band, and keep the fire bed under the crucible fed, even and clear of ash.
##
##   Space (or click the bellows)   pump: each pump adds heat over one stroke
##   Move the mouse                 the shovel follows, a little behind (it has weight)
##   Hold left click on the coal    scoop coal onto the shovel, piece by piece, until it is full
##   Mouse wheel                    tilt the blade a little (limited either way; it never flips)
##   Left click anywhere else       tip the shovel out: the coal pours off the tip
##   Hold right click in the bed    brush: sweeps the way the mouse last moved, shoves light coal,
##                                  destroys any ash or powder it touches; heavy lumps stop it
##   Hold Shift over the bed        take up the coal hammer (the shovel must be empty; it is set
##                                  aside while the hammer is in hand)
##   Shift + hold left click        wind the hammer back (it pulls back further the longer it is
##                                  held, no overcharge); let go to swing it down on the coal
##                                  under it. Each piece of coal has durability: blows crack it
##                                  and it breaks into smaller pieces and powder (wasted fuel)
##                                  only when its durability runs out. Weak taps only chip.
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
## The shovel is a small physics world too (SmeltingShovel): coal sits on the blade by friction,
## stays on through calm carrying, and slides off a jerked, slammed-to-a-stop or over-tilted
## blade. Coal that falls over the bed is fuel there; anywhere else it goes back to the pile.
##
## Tool and station grade only make play harder (weaker pumps, a narrower ideal zone, a visible
## draught, a smaller shovel that carries less, a weaker hammer that needs more blows); none of it
## touches the scores. No shovel or hammer moves left and right by itself (Stalker, Dec 15). All timing runs on the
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
## The coal shovel: blade, tilt, the coal on it and coal falling from it (physics).
var shovel: SmeltingShovel
## Coal pieces on the shovel (fuel of each, in lumps). A readout of `shovel`.
var shovel_load: Array[float]:
	get:
		var out: Array[float] = []
		if shovel:
			for p in shovel.pieces:
				if p.on_blade:
					out.append(p.fuel)
		return out
## True while the left button is held to scoop (coal comes on while the blade is in the pile).
var scooping: bool = false
## True while the right button is held: the brush is in the bed.
var brushing: bool = false
## Where the player holds the brush (firebox units) and which way it sweeps (+1 right, -1 left).
var brush_anchor := Vector2.ZERO
var brush_facing: float = 1.0
## Where the current sweep is, 0 to 1 (forward stroke first, then the lift back).
var brush_phase: float = 0.0
## The coal hammer (Stalker, Dec 15: coal has durability and needs the hammer to break): the
## shared hold-to-charge swing, no overcharge, with a swing on the minigame clock.
var hammer := CraftHammerCharge.new()
## True while Shift is held: the hammer is in hand (shown over the bed when the shovel is empty).
var hammer_in_hand: bool = false
## Where the hammer is aimed (firebox units); it comes straight down at this x.
var hammer_aim := Vector2.ZERO
## Power of the hammer implement (the step's hammer, else a neutral stand-in): 1.00 best.
var hammer_power: float = 1.0
## The last blow that landed: {"point", "power", "damage", "hit", "damaged", "broken",
## "powder_fuel"} (empty before the first).
var last_blow: Dictionary = {}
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
## How big the shovel's blade is against the best one (1.0): shovel power ^ shovel_size_exponent.
## Stalker (Dec 15): "make the shovel stop moving left to right ... Shovels of higher quality should
## be larger, scooping more coal at once." So the shovel's sway is not used at all; its power sets
## both what it carries and how big it is.
var shovel_size: float = 1.0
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
## Shovelfuls tipped out with coal on them.
var drops: int = 0
## Coal spilled off the shovel: pieces that landed in the bed anyway, and pieces that fell on the
## floor or the pile (gone back to the pile).
var spilled_into_bed: int = 0
var spilled_on_floor: int = 0
## Coal the shovel has put into the bed so far, tipped or spilled, in lumps.
var coal_into_bed: float = 0.0
var sweeps: int = 0
## Hammer blows landed, and coal pieces they broke.
var hammer_swings: int = 0
var lumps_broken: int = 0
var powder_fuel: float = 0.0

## Short message shown under the furnace ("The fire bed is full."), and minigame seconds left.
var message: String = ""
var message_left: float = 0.0
## Per-tick change caused by the draught, in degrees per second (drawn as an arrow).
var draught_push: float = 0.0

## Heat on its way from recent pumps: [heat still to arrive, degrees per second].
var _heat_packets: Array[Vector2] = []
var _draught_phase := Vector2.ZERO
var _scoop_accum: float = 0.0
## True once the stamina for the shovelful being scooped has been paid.
var _shovelful_paid: bool = false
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
	var shovel_tool := context.implement(&"shovel")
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
	shovel_capacity = cfg.shovel_capacity_lumps * shovel_tool.power
	shovel_size = pow(maxf(shovel_tool.power, 0.05), cfg.shovel_size_exponent)
	var billets: float = float(context.step.params.get("charge_billets", 2)) if context.step else 2.0
	melt_seconds = cfg.melt_seconds_per_billet * billets

	temperature = cfg.start_temperature
	var rng := RandomNumberGenerator.new()
	rng.seed = context.rng_seed
	_draught_phase = Vector2(rng.randf() * TAU, rng.randf() * TAU)
	_rng.seed = context.rng_seed + 101
	_lay_start_bed()
	shovel = SmeltingShovel.new(cfg, context.rng_seed + 13)
	shovel.bed_top = firebox.surface_y
	shovel.set_size(shovel_size)
	shovel.grip = cfg.shovel_grip
	shovel.wobble = cfg.shovel_wobble
	# The coal hammer. Smelt and sinter steps do not list one (the furnace's own coal hammer, like
	# sintering's shovel), so a neutral stand-in fills the role unless the step brings a hammer.
	if context.rules != null and not context.implements.has(&"hammer"):
		context.implements[&"hammer"] = CraftImplements.stand_in(context.rules, &"hammer")
	hammer_power = context.power(&"hammer")
	hammer.no_overcharge = true
	hammer.power_exponent = cfg.hammer_power_exponent
	hammer.fill_seconds = cfg.hammer_fill_seconds
	hammer.swing_seconds = cfg.hammer_swing_seconds

	CraftAudio.register_cues(CUE_DIR)
	_build_view()
	_start_roar()


## Review lines for coal that came off the shovel before it was tipped (sintering uses them too).
func _shovel_notes() -> void:
	if spilled_on_floor > 0:
		add_note("Coal spilled off the shovel onto the floor: %d pieces" % spilled_on_floor)
	if spilled_into_bed > 0:
		add_note("Coal spilled off the shovel into the bed: %d pieces" % spilled_into_bed)


func _guide_lines() -> Array[String]:
	return [
		"Space (or click the bellows): pump. Each pump adds heat; heat leaks away all the time.",
		"Melting band %d to %d degrees, ideal %d (the gold zone, %d either side with this furnace)." % [roundi(band_min), roundi(band_max), roundi(ideal), roundi(ideal_half)],
		"The melt bar only fills inside the band, fastest in the gold zone.",
		"The shovel follows the mouse a little behind. Hold left click with it on the coal pile to fill it (%.1f lumps with this shovel), carry it over the fire bed and left click to tip it out; the coal pours off the tip (the dashed line)." % shovel_capacity,
		"Carry it calmly: a jerk, a hard stop or tilting it too far makes coal slide off. What falls over the bed still burns there; the rest goes back to the pile. The mouse wheel tilts the blade a little either way; it never flips by itself and never drifts sideways: it goes where you hold it. A better shovel is bigger and carries more coal at once.",
		"Each piece heats the area around it. Keep the coal even across the bed: a fire piled on one side cracks the crucible.",
		"Burnt coal drops ash to the bottom. Ash makes every pump weaker and fills the box. Hold right click in the bed to brush: move the mouse left or right to sweep that way. The brush destroys ash and powder and shoves light coal.",
		"Big lumps stop the brush. Hold Shift for the coal hammer (with the shovel empty; the line under the furnace always shows it), hold left click to wind it up and let go: it comes straight down on the coal under your aim. Every piece has durability: blows crack it and it breaks into smaller pieces only when that runs out (a big lump takes about %d full blows with this hammer, a weak tap only chips). Some of the coal is lost as powder; the smallest bits cannot be broken." % _blows_for(cfg.piece_fuel_max),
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


## Moves the shovel: where the player holds it (the mouse), in firebox units. The blade follows
## with a little lag (SmeltingShovel). Held still while the brush is in the bed.
func move_shovel(pos: Vector2) -> void:
	if shovel == null or brushing or hammer_active():
		return
	shovel.move_to(pos)


## Tilts the held blade by `steps` mouse wheel notches (positive tips it down), within its limits.
func tilt_shovel(steps: float) -> void:
	if not accepting_input():
		return
	shovel.turn(steps)


## Starts scooping (left button held on the coal pile). While it is held and the blade is in the
## pile, pieces come onto the blade in _tick() and settle there, until the shovel holds what it
## can carry or the button is let go (stop_scooping()). False if the shovel is already full,
## there is no coal to hand, or (for a new shovelful) no stamina.
func start_scooping() -> bool:
	if not accepting_input() or hammer.busy():
		return false
	if shovel_fuel() >= shovel_capacity - cfg.piece_fuel_min * 0.5:
		_say("The shovel is full. Carry it over the fire bed and click to tip it out.")
		play_sound(&"smelt_refused")
		return false
	if coal_scooped >= float(lumps_added) - 0.0001 and consumable_count(&"coal") < 1:
		_say("No coal left to add.")
		play_sound(&"smelt_refused")
		return false
	if shovel.is_empty() and not _shovelful_paid:
		# A new shovelful costs its stamina once (as dropping one did before).
		if not spend_stamina_for(&"add_fuel"):
			_say_tired()
			return false
		_shovelful_paid = true
	scooping = true
	return true


func stop_scooping() -> void:
	scooping = false


## Coal on the shovel, in lumps.
func shovel_fuel() -> float:
	return shovel.load_fuel() if shovel else 0.0


## Roughly where coal tipped out now would come down (firebox units, x).
func pour_x() -> float:
	return shovel.pour_x()


## Tips the shovel out (left click away from the coal pile and the bellows): the blade turns past
## its limit, the coal slides off the tip and falls, then the blade comes back. False if the
## shovel is empty or already tipping, or the bed is full where it would pour.
func tip() -> bool:
	if not accepting_input():
		return false
	if shovel.is_empty():
		_say("The shovel is empty: hold left click with it on the coal pile first.")
		play_sound(&"smelt_refused")
		return false
	if shovel.tipping():
		return false
	var px := pour_x()
	if px >= 0.0 and px <= firebox.width and firebox.surface_y(px) < cfg.drop_min_clearance:
		_say("The fire bed is full there.")
		play_sound(&"smelt_refused")
		return false
	scooping = false
	shovel.start_tip()
	drops += 1
	_shovelful_paid = false
	play_sound(&"smelt_coal")
	return true


## Puts the brush into the bed at `pos` (firebox units; right button pressed). It sweeps while
## held, the way the mouse last moved (towards the middle to begin with).
func start_brush(pos: Vector2) -> bool:
	if not accepting_input():
		return false
	hammer.cancel()
	# Guess (Dec 15 rework): the brush takes the hand that holds the shovel, so a loaded shovel has
	# to be tipped out first. Otherwise the shovel would have to catch up with the mouse afterwards
	# and throw its coal about.
	if not shovel.is_empty():
		_say("Tip the coal off the shovel before you brush.")
		play_sound(&"smelt_refused")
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


## Takes the coal hammer up or puts it down (Shift held or let go). With the hammer in hand the
## shovel is set aside: it stays where it is until the hammer is put down.
func set_hammer_in_hand(on: bool) -> void:
	hammer_in_hand = on


## True while the hammer, not the shovel, is in hand (Shift held with an empty shovel, or a swing
## under way). The view draws it over the bed.
func hammer_active() -> bool:
	return hammer.busy() or (hammer_in_hand and shovel != null and shovel.is_empty() and not shovel.tipping() and not brushing)


## Starts winding the hammer back, aimed at `pos` (firebox units; Shift + left click in the bed).
## Guess (Stalker's words leave it open): the hammer takes the hand that holds the shovel, as the
## brush does, so a loaded shovel has to be tipped out first; an empty shovel is set aside.
## False if the shovel still holds coal, a swing is under way, or input is not accepted.
func start_hammer(pos: Vector2) -> bool:
	if not accepting_input() or hammer.busy():
		return false
	if not shovel.is_empty() or shovel.tipping():
		_say("Tip the coal off the shovel before you take up the hammer.")
		play_sound(&"smelt_refused")
		return false
	scooping = false
	stop_brush()
	aim_hammer(pos)
	hammer.hold()
	return true


## Moves the aim while the hammer is wound back (the mouse).
func aim_hammer(pos: Vector2) -> void:
	hammer_aim = _clamp_to_box(pos)


func cancel_hammer() -> void:
	hammer.cancel()


## Where the hammer would land right now (firebox units): straight down from the aim onto
## whatever lies highest there. While it swings, where it was let go.
func hammer_point() -> Vector2:
	if hammer.swinging:
		return firebox.strike_point(float(hammer.blow_in_flight().get("x", hammer_aim.x)))
	return firebox.strike_point(hammer_aim.x)


## Lets the hammer go: it swings down and the blow lands hammer_swing_seconds later, straight down
## at the aim's x as it is now. Pays the swing's stamina (hammer_stamina_share of ash_scoop).
## Returns the swing ({charge, power, ...}) or {} if nothing was swung.
func release_hammer() -> Dictionary:
	if not hammer.charging:
		return {}
	if not accepting_input():
		hammer.cancel()
		return {}
	if not spend_stamina_for(&"ash_scoop", cfg.hammer_stamina_share):
		hammer.cancel()
		_say_tired()
		return {}
	var swing := hammer.release()
	swing["x"] = hammer_aim.x
	if not hammer.swinging:
		_land_hammer(swing)
	return swing


## Damage one blow at `charge` (0 to 1 of a full wind-up) does to the piece under the head:
## hammer_hit_damage x the hammer's power x charge ^ hammer_power_exponent.
func blow_damage(charge: float) -> float:
	return cfg.hammer_hit_damage * hammer_power * hammer.power_share(charge)


## Full blows of this hammer a piece of `fuel_lumps` takes to break.
func _blows_for(fuel_lumps: float) -> int:
	return ceili(cfg.coal_durability_per_lump * fuel_lumps / maxf(blow_damage(1.0), 0.0001) - 0.0001)


## The end of the swing: the blow lands on the coal under the head.
func _land_hammer(swing: Dictionary) -> Dictionary:
	var point := firebox.strike_point(float(swing.get("x", hammer_aim.x)))
	var damage := blow_damage(float(swing.get("charge", 0.0)))
	var hit := firebox.hammer(point, damage, cfg.hammer_head_radius, cfg.hammer_splash_radius, cfg.hammer_splash_share)
	hammer_swings += 1
	hit["point"] = point
	hit["power"] = swing.get("power", 0.0)
	hit["damage"] = damage
	last_blow = hit
	if hit.damaged > 0:
		wear_action(&"hammer")
		play_sound(&"smelt_coal")
	if hit.broken > 0:
		lumps_broken += hit.broken
		powder_fuel += hit.powder_fuel
	elif hit.hit != null and not firebox.breakable(hit.hit):
		_say("That piece is too small to break.")
	return hit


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
		# (A hair of tolerance and the overshoot carried into the next stroke, so strokes keep the
		# same length on the minigame clock whatever the frame rate or game speed.)
		if stroke_left <= 0.000001:
			var over := maxf(-stroke_left, 0.0)
			stroke_left = 0.0
			if pump_queued:
				pump_queued = false
				if _start_stroke():
					stroke_left = maxf(0.000001, stroke_left - over)
	message_left = maxf(0.0, message_left - dt)
	var landed := hammer.tick(dt, _rng)
	if not landed.is_empty():
		_land_hammer(landed)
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
	if not scooping or not shovel.in_pile() or shovel.tipping():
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
		shovel.scoop_piece(piece)


## Coal that came off the shovel: into the bed it is fuel there (and chills the furnace a little,
## as a shovelful always has); anywhere else it goes back to the pile (it can be scooped again
## without drawing more coal from the pack).
func _collect_shovel_coal() -> void:
	for p in shovel.into_bed:
		var v := Vector2(clampf(p.vel.x, -cfg.coal_max_side_speed, cfg.coal_max_side_speed), clampf(p.vel.y, 0.0, cfg.coal_max_speed))
		firebox.add_piece(Vector2(p.pos.x, maxf(p.pos.y, p.r)), p.fuel, v)
		temperature = maxf(cfg.ambient_temperature, temperature - cfg.coal_chill * p.fuel)
		coal_into_bed += p.fuel
		if not shovel.tipping():
			spilled_into_bed += 1
		_warned_fuel = false
	shovel.into_bed.clear()
	if not shovel.to_pile.is_empty():
		# Coal rolling off a heaped shovel while it is still in the pile just goes back: no spill.
		var spill := not shovel.tipping() and not shovel.in_pile()
		for p in shovel.to_pile:
			coal_scooped = maxf(0.0, coal_scooped - p.fuel)
			if spill:
				spilled_on_floor += 1
		if spill:
			_say("Coal fell off the shovel: carry it more gently.")
		shovel.to_pile.clear()


func _tick_brush(dt: float) -> void:
	firebox.brush_active = false
	if not brushing:
		return
	# A heavy lump, or more coal than the bristles can shove, stops the forward stroke until the
	# brush is moved or the lump broken with the hammer.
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
		shovel.step(h)
		_collect_shovel_coal()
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
	if lumps_broken > 0:
		add_note("Coal broken with the hammer: %d pieces in %d blows" % [lumps_broken, hammer_swings])
	if powder_fuel > 0.05:
		add_note("Coal lost as powder: %.1f lumps" % powder_fuel)
	_shovel_notes()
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
	if event is InputEventKey and (event.keycode == KEY_SHIFT or event.physical_keycode == KEY_SHIFT):
		set_hammer_in_hand(event.pressed)
		if _view:
			_view.queue_redraw()
		return
	if accepting_input() and CraftMinigame.is_space_press(event):
		pump()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if _view == null:
		return
	if event is InputEventMouseMotion:
		_view.pointer = event.position
		_view.hover = _view.hit(event.position)
		set_hammer_in_hand(event.shift_pressed)
		if brushing:
			move_brush(_view.to_box(event.position))
		elif hammer.charging:
			aim_hammer(_view.to_box(event.position))
		else:
			move_shovel(_view.to_box(event.position))
		_view.queue_redraw()
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	_view.pointer = mb.position
	if not mb.pressed:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if hammer.charging:
				release_hammer()
			stop_scooping()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			stop_brush()
		accept_event()
		return
	if not accepting_input():
		return
	# The wheel tilts the blade (down tips it towards pouring), within its limits.
	if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		tilt_shovel((1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0) * maxf(mb.factor, 1.0))
		accept_event()
		return
	var where := _view.hit(mb.position)
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if where == &"firebox":
			start_brush(_view.to_box(mb.position))
		accept_event()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	set_hammer_in_hand(mb.shift_pressed)
	if mb.shift_pressed and where == &"firebox":
		start_hammer(_view.to_box(mb.position))
	elif where == &"coal":
		start_scooping()
	elif where == &"bellows" and shovel.is_empty():
		pump()
	else:
		tip()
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
