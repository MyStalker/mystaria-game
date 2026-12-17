class_name QuenchingConfig
extends Resource
## Every number the quenching minigame plays by (BLACKSMITHING_DESIGN.md section 9.4).
## The values live in res://data/config/crafting/quenching.tres; TUNING.md in this folder
## explains each one in plain words. Par time is on the recipe step.
##
## The head is a set of blocks, like the forging grid. Each block hardens while it is under a
## liquid and cools in open air while it is not. Distances are in world units: the scene is
## 1000 wide and 640 tall, and it is scaled to fit the screen.
##
## Tool and station grade never change a score. The tongs' grade sets how firmly they grip
## (how far an off-centre grab sags and how much the head swings); the quench tank's grade
## sets how easily the oil boils.

@export_group("Head shapes")
## Head shapes by name, one line per row. "." is empty, "1" a thin block, "2" a medium block and
## "3" a thick block. Thin parts harden and cool fastest. The quench step uses the shape the
## recipe's forge step names.
@export var shapes: Dictionary[StringName, String] = {}
## Shape used when the recipe names none, or one that is not listed.
@export var fallback_shape: StringName = &"pickaxe_head"
## Painted layers for a head shape: the path without the ending of its _cold, _quenched,
## _glow_mask and _cracks PNGs. The art's top-left corner sits on the top-left corner of the
## shape's first cell (row 0, column 0). A shape with no art is drawn as coloured blocks.
@export var shape_art: Dictionary[StringName, String] = {&"pickaxe_head": "res://assets/ui/quench/quench_head_pickaxe"}
## Pixels per world unit in those layers.
@export var shape_art_px_per_unit: float = 2.0
## Size of one block, in world units.
@export var cell_size: float = 28.0
## Hardening speed of thin, medium and thick blocks, as a multiple of hardness_per_second.
@export var hardening_thin: float = 1.8
@export var hardening_medium: float = 1.0
@export var hardening_thick: float = 1.0
## Cooling speed of thin, medium and thick blocks (in air and in a liquid), as a multiple.
@export var cooling_thin: float = 1.4
@export var cooling_medium: float = 1.0
@export var cooling_thick: float = 0.75

@export_group("Heat")
## Temperature of the head as it arrives from the forge, in forge degrees.
@export var start_temperature: float = 950.0
## Degrees per second a medium block loses in open air. Open air is how the head cools whenever
## it is not in a bucket. A block that drops below the material's quench_min_temperature (800 for
## Boughsteel) before it has been in a liquid can no longer harden.
@export var air_cool_per_second: float = 6.0
## Share of the temperature difference that flows between touching blocks each second.
@export var conduction_per_second: float = 0.008
## How fast a block in a liquid falls toward the bath's temperature (share per second).
@export var liquid_cool_oil: float = 0.35
@export var liquid_cool_water: float = 1.0

@export_group("Hardening")
## Hardness gained per second by a medium block fully under oil, with the bath calm.
@export var hardness_per_second: float = 15.0
## How fast water hardens, as a multiple of hardness_per_second. Fast and twitchy.
@export var hardening_rate_water: float = 3.0
## How fast oil hardens. The Guide's medium for Boughsteel tools.
@export var hardening_rate_oil: float = 1.0
## Share of hardening a fully boiling bath takes away (the vapour keeps the liquid off the metal).
@export_range(0.0, 1.0) var boil_hardening_slowdown: float = 0.4

@export_group("Hardness bands (0 to 100)")
## Lowest hardness of the target band (green).
@export var target_min: float = 70.0
## Highest hardness of the target band.
@export var target_max: float = 85.0
## The centre line: a block here scores full marks.
@export var target_centre: float = 78.0
## A block below this is too soft to hold an edge.
@export var acceptable_min: float = 60.0
## A block above this is brittle.
@export var acceptable_max: float = 92.0
## Within this many points of the centre counts as dead on.
@export var centre_tolerance: float = 1.5
## Score of a block at the edge of the target band (70 or 85). At 1.0 every part in the green
## scores full marks, so accuracy is how much of the head is in the green: with the 98 % needed
## for an S, about one part in the yellow is still allowed.
@export_range(0.0, 1.0) var score_at_target_edge: float = 1.0
## Score of a block just outside the green band, in the yellow.
@export_range(0.0, 1.0) var score_just_outside_target: float = 0.7
## Score of a block at the edge of the acceptable range (60 or 92).
@export_range(0.0, 1.0) var score_at_acceptable_edge: float = 0.35
## A block's own hardening eases down across the green band to this share of normal at the
## centre line and above: metal already in the green is slow to change.
@export_range(0.0, 1.0) var green_hardening_share: float = 0.25
## Share of a quenching block's hardening that its touching neighbours (out of the liquid) take
## along with it, as its heat is drawn out through them.
@export_range(0.0, 1.0) var neighbour_hardening_share: float = 0.3
## That share is multiplied by this for a neighbour already in the green.
@export_range(0.0, 1.0) var neighbour_share_when_green: float = 0.1
## With at least this share of blocks in the green, the head is never an F for soft or brittle
## parts, and its precision is at least mostly_green_precision_floor (a B at par time).
@export_range(0.0, 1.0) var mostly_green_share: float = 0.6
@export_range(0.0, 1.0) var mostly_green_precision_floor: float = 0.3
## Finishing with more than this share of blocks too soft (or more than this share brittle) is
## an F.
@export_range(0.0, 1.0) var bad_block_share: float = 0.25
## True: an S needs (nearly) every part in the green. More than s_off_green_share outside it
## caps the step at A.
@export var s_needs_all_green: bool = true
## Share of the parts that may sit outside the green and still allow an S (0.1 = one part in ten).
@export_range(0.0, 1.0) var s_off_green_share: float = 0.1
## Precision (accuracy) needed for an S, on top of the S score. Below it the step is capped at A.
@export_range(0.0, 1.0) var s_min_precision: float = 0.98
## With at least this share of parts in the green and every other part in the yellow (none too
## soft or brittle), the step is at least an A, whatever the clock says (a crack is still an F).
## 0 turns the rule off.
@export_range(0.0, 1.0) var a_floor_green_share: float = 0.5

@export_group("Stress")
## Stress at which the head cracks (an F with a sharp ping).
@export var stress_to_crack: float = 100.0
## Stress that costs nothing: a little is unavoidable.
@export var stress_free: float = 10.0
## How much precision is lost as stress climbs from stress_free to stress_to_crack.
@export_range(0.0, 1.0) var stress_penalty_at_crack: float = 1.0
## Stress per second from thermal shock with the whole head under water. Scaled by the share of
## the head that is in. Makes water the wrong choice for Boughsteel even for a careful player.
@export var shock_stress_per_second_water: float = 20.0
## The same under oil.
@export var shock_stress_per_second_oil: float = 1.0
## Stress per second with the whole head in a fully boiling bath, at stress rate 1.
@export var boil_stress_per_second: float = 12.0
## Boiling below this (0 to 1) builds no stress; above it, stress climbs steeply to the full rate.
@export_range(0.0, 0.95) var boil_stress_free: float = 0.65
## How harshly water turns boiling into stress (multiplies boil_stress_per_second).
@export var stress_rate_water: float = 2.5
## The same for oil.
@export var stress_rate_oil: float = 1.0
## Temperature difference between touching blocks that does no harm.
@export var gradient_free_degrees: float = 500.0
## Stress per second for each touching pair 1000 degrees past gradient_free_degrees.
@export var gradient_stress_per_second: float = 1.0

@export_group("Holding the head")
## Pull of gravity, in world units per second squared.
@export var gravity: float = 1500.0
## Mass of one block. The pickaxe head has 27 blocks.
@export var block_mass: float = 0.037
## How firmly the best tongs hold the head at the angle you set. Lower grips let an off-centre
## grab sag further and let the head swing more.
@export var grip_stiffness: float = 200000.0
## Share of grip_stiffness the worst tongs give.
@export_range(0.05, 1.0) var grip_share_worst_tongs: float = 0.7
## How far, in world units, the worst tongs make the head bob up and down on their own. The best
## tongs hold it dead still. Visible on screen; cancel it by moving the mouse against it.
## Dec 17 (Stalker): no tool sway anywhere except smelting, so 0 by default.
@export var tongs_bob_max: float = 0.0
## Seconds for one slow bob, and for the quicker wobble laid over it.
@export var bob_cycle_seconds: float = 2.8
@export var bob_wobble_cycle_seconds: float = 1.15
## Share of the bob that is the quick wobble.
@export_range(0.0, 1.0) var bob_wobble_share: float = 0.35
## Damping of the head's swing in the tongs (0 = swings for ever, 1 = no overshoot).
@export_range(0.0, 1.0) var grip_damping_ratio: float = 0.7
## How quickly Rascal's hand follows the mouse (higher is snappier).
@export var hand_stiffness: float = 60.0
## Fastest the hand can accelerate a head of mass 1, in world units per second squared.
## Heavier heads accelerate more slowly.
@export var hand_max_accel: float = 3000.0
## Fastest the hand carries a head, in world units per second, for materials that handle
## differently from Boughsteel (it is multiplied by their manipulation_speed: Adamantite 0.5).
## Boughsteel itself is not capped, so its feel is unchanged.
@export var hand_max_speed: float = 1400.0
## Degrees per second A and D turn the head while it is held.
@export var turn_degrees_per_second: float = 120.0
## When A or D is let go, the angle settles on the next multiple of this many degrees.
@export var turn_snap_degrees: float = 5.0
## How far outside a block a click still grabs it, in blocks.
@export var grab_reach_cells: float = 0.4
## Lift from a liquid as a share of the weight of the part that is in (oil, water).
@export var buoyancy_oil: float = 0.11
@export var buoyancy_water: float = 0.13
## How strongly a liquid resists the head moving through it.
@export var liquid_drag: float = 6.0

@export_group("Buckets")
## Inside width and depth of each bucket, in world units. The screen is 1000 wide, so the
## buckets do not both fit at once: A and D slide them along the rail.
@export var bucket_inner_width: float = 560.0
@export var bucket_depth: float = 210.0
## How full each bucket starts.
@export_range(0.1, 1.0) var bucket_fill: float = 0.7
## Space between the two buckets on the rail.
@export var bucket_gap: float = 140.0
## Speed the buckets gain per second while A or D is held (so they build up speed).
@export var scroll_accel: float = 1400.0
## Fastest the buckets slide.
@export var scroll_max_speed: float = 900.0
## Speed the buckets lose per second once A and D are let go.
@export var scroll_friction: float = 1600.0
## Share of the speed kept (reversed) when the rail hits its end stop.
@export_range(0.0, 1.0) var scroll_bounce: float = 0.3
## Columns the liquid surface is simulated with.
@export var fluid_columns: int = 48
## Speed of waves across the surface.
@export var wave_speed: float = 420.0
## How quickly waves die away (per second).
@export var wave_damping: float = 0.8
## How strongly sliding the buckets tips the liquid toward the back (slosh).
@export var slosh_gain: float = 0.35
## How strongly the head moving in the liquid makes waves.
@export var splash_gain: float = 0.3

@export_group("Boiling")
## Hot blocks under the surface that make the oil boil fully with the best quench tank. A block
## counts fully when it is 900 degrees hotter than the bath.
@export var boil_blocks_for_full: float = 24.0
## The same with the worst quench tank: it boils with less hot metal in it.
@export var boil_blocks_for_full_worst_tank: float = 15.0
## Seconds the boil takes to follow the hot metal in the bath.
@export var boil_response_seconds: float = 0.3
## How hard boiling shakes the surface.
@export var boil_agitation: float = 160.0
## Temperature the oil and the water start at.
@export var oil_bath_start: float = 40.0
@export var water_bath_start: float = 18.0
## Bath degrees gained for every block-degree of heat taken in, with a full bucket. Less liquid
## (after a spill) heats up faster.
@export var bath_heat_per_block_degree: float = 0.002
## Degrees per second the bath loses back toward its starting temperature.
@export var bath_cool_per_second: float = 0.5

@export_group("Oil")
## Quenches one flask of oil lasts. The tank starts full; when it is empty, the first dip into
## oil uses one flask from Rascal's pack or the workshop store to refill it.
@export var oil_flask_quenches: int = 5
## The item that refills the tank.
@export var oil_item: StringName = &"quenching_oil"

@export_group("Sound")
## Seconds between bubbling sounds while the head is in a liquid.
@export var bubble_interval_seconds: float = 0.4

@export_group("Typical scripted player (tests only)")
## Seconds between seeing something and reacting (grabbing, lowering, lifting).
@export var typical_reaction_seconds: float = 0.35
## How far from the balance point a typical player grabs, in blocks (one standard deviation).
@export var typical_grab_error_cells: float = 0.8
## Hand unsteadiness up and down, in world units (one standard deviation).
@export var typical_hand_jitter: float = 5.0
## Timing error when lifting out, in seconds (one standard deviation).
@export var typical_release_error_seconds: float = 0.15
## Tilt the typical player lets go before tapping A or D to level it, in degrees.
@export var typical_level_tolerance_degrees: float = 4.0


func hardening_rate(medium: StringName) -> float:
	match medium:
		&"water": return hardening_rate_water
		&"oil": return hardening_rate_oil
	return 0.0


func stress_rate(medium: StringName) -> float:
	match medium:
		&"water": return stress_rate_water
		&"oil": return stress_rate_oil
	return 0.0


func shock_stress_per_second(medium: StringName) -> float:
	match medium:
		&"water": return shock_stress_per_second_water
		&"oil": return shock_stress_per_second_oil
	return 0.0


func liquid_cool(medium: StringName) -> float:
	match medium:
		&"water": return liquid_cool_water
		&"oil": return liquid_cool_oil
	return 0.0


func buoyancy(medium: StringName) -> float:
	match medium:
		&"water": return buoyancy_water
		&"oil": return buoyancy_oil
	return 0.0


## Hardening multiple for a block thickness (1 thin, 2 medium, 3 thick).
func thickness_hardening(thickness: int) -> float:
	match thickness:
		1: return hardening_thin
		3: return hardening_thick
	return hardening_medium


## Cooling multiple for a block thickness.
func thickness_cooling(thickness: int) -> float:
	match thickness:
		1: return cooling_thin
		3: return cooling_thick
	return cooling_medium


## Rows of a shape, each a string of "." and "1" to "3".
func shape_rows(shape: StringName) -> PackedStringArray:
	var text: String = shapes.get(shape, shapes.get(fallback_shape, ""))
	var rows := PackedStringArray()
	for line in text.split("\n", false):
		var row := line.strip_edges()
		if row != "":
			rows.append(row)
	if rows.is_empty():
		rows = PackedStringArray([".....3333333.....", "...3333...3333...", ".1111.......1111.", "11.............11"])
	return rows


## The score of one block at a hardness: 1 at the centre, falling to score_at_target_edge at the
## band's edges and score_at_acceptable_edge at the acceptable edges, 0 outside.
func hardness_score(hardness: float) -> float:
	var d := hardness - target_centre
	var dist := absf(d)
	if dist <= centre_tolerance:
		return 1.0
	var band_edge := absf((target_max if d > 0.0 else target_min) - target_centre)
	var ok_edge := absf((acceptable_max if d > 0.0 else acceptable_min) - target_centre)
	if dist <= band_edge:
		return lerpf(1.0, score_at_target_edge, (dist - centre_tolerance) / maxf(band_edge - centre_tolerance, 0.001))
	if dist > ok_edge:
		return 0.0
	return maxf(0.0, lerpf(score_just_outside_target, score_at_acceptable_edge, (dist - band_edge) / maxf(ok_edge - band_edge, 0.001)))


## A copy with the green band and the acceptable range widened (tolerance above 1) or narrowed
## (below 1) around the centre line: the forge tier's room for error.
func scaled_for_tolerance(tolerance: float) -> QuenchingConfig:
	if is_equal_approx(tolerance, 1.0):
		return self
	var c: QuenchingConfig = duplicate()
	c.target_min = target_centre - (target_centre - target_min) * tolerance
	c.target_max = target_centre + (target_max - target_centre) * tolerance
	c.acceptable_min = target_centre - (target_centre - acceptable_min) * tolerance
	c.acceptable_max = target_centre + (acceptable_max - target_centre) * tolerance
	return c


## Precision lost to stress.
func stress_penalty(stress: float) -> float:
	var span := maxf(stress_to_crack - stress_free, 0.001)
	return stress_penalty_at_crack * clampf((stress - stress_free) / span, 0.0, 1.0)
