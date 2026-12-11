class_name QuenchingConfig
extends Resource
## Every number the quenching minigame plays by (BLACKSMITHING_DESIGN.md section 9.4).
## The values live in res://data/config/crafting/quenching.tres; TUNING.md in this folder
## explains each one in plain words. Par time is on the recipe step (8 s for the pick head).
##
## Tool and station grade never change a score. The tongs' grade only sets how much visible
## tilt sway there is to level out; the quench tank's grade only sets how often you must stir.

@export_group("Before it goes in")
## Temperature of the head as it arrives from the forge, in forge degrees.
@export var start_temperature: float = 950.0
## Degrees per second the head loses while it waits in the tongs. From 950 at 30 per second it
## reaches 800 (the lowest temperature that still hardens Boughsteel) after 5 seconds.
@export var waiting_cool_per_second: float = 30.0
## Seconds it takes to lower the head fully in once the mouse is held. While it is only part
## way in, it cools unevenly.
@export var lower_seconds: float = 0.35

@export_group("Hardening")
## Hardness gained per second at hardening rate 1.0, fully in, with no steam jacket.
## Oil (rate 1.0) therefore reaches the centre of the band, 78, in about 5.2 seconds.
@export var hardness_per_second: float = 15.0
## How fast water hardens, as a multiple of hardness_per_second. Fast and twitchy.
@export var hardening_rate_water: float = 3.0
## How fast oil hardens. The Guide's medium for Boughsteel tools.
@export var hardening_rate_oil: float = 1.0
## How fast open air hardens. Too slow to reach the band for Boughsteel before the step times out.
@export var hardening_rate_air: float = 0.1
## Share of hardening the steam jacket can take away when it is fully formed (0.5 = half speed).
@export_range(0.0, 1.0) var jacket_hardening_slowdown: float = 0.5
## Share of the normal hardening that still happens if the head went in below the material's
## quench_min_temperature (800 for Boughsteel). 0 means it cannot harden at all.
@export_range(0.0, 1.0) var cold_hardening_factor: float = 0.0

@export_group("Hardness bands (0 to 100)")
## Lowest hardness of the target band (green on the gauge).
@export var target_min: float = 70.0
## Highest hardness of the target band.
@export var target_max: float = 85.0
## The centre line to lift out at for full marks.
@export var target_centre: float = 78.0
## Lifting out below this is an F: the head is too soft to hold an edge.
@export var acceptable_min: float = 60.0
## Lifting out above this is an F: the head is brittle.
@export var acceptable_max: float = 92.0
## Within this many points of the centre counts as dead on (hardness part of precision = 1).
@export var centre_tolerance: float = 1.5
## Hardness part of precision at the edge of the target band (70 or 85).
@export_range(0.0, 1.0) var score_at_target_edge: float = 0.6
## Hardness part of precision at the edge of the acceptable range (60 or 92).
@export_range(0.0, 1.0) var score_at_acceptable_edge: float = 0.2

@export_group("Stress")
## Stress at which the head cracks (an F with a sharp ping).
@export var stress_to_crack: float = 100.0
## Stress that costs nothing: a little is unavoidable.
@export var stress_free: float = 10.0
## How much precision is lost as stress climbs from stress_free to stress_to_crack.
@export_range(0.0, 1.0) var stress_penalty_at_crack: float = 0.6
## Stress per second when cooling is fully uneven (unevenness 1) at stress rate 1.0.
@export var uneven_stress_per_second: float = 20.0
## How harshly water turns uneven cooling into stress (multiplies uneven_stress_per_second).
@export var stress_rate_water: float = 2.5
## The same for oil.
@export var stress_rate_oil: float = 1.0
## The same for open air.
@export var stress_rate_air: float = 0.2
## Stress per second from thermal shock even when cooling is perfectly even, in water. This is
## what makes water the wrong choice for Boughsteel even for a careful player.
@export var shock_stress_per_second_water: float = 10.0
## The same in oil.
@export var shock_stress_per_second_oil: float = 1.0
## The same in open air.
@export var shock_stress_per_second_air: float = 0.0

@export_group("Uneven cooling")
## Unevenness while the head is only part way in: this times the share that is still out.
@export var depth_unevenness: float = 1.0
## Tilt, in degrees, that does no harm.
@export var tilt_free_degrees: float = 1.0
## Tilt beyond tilt_free_degrees that counts as fully uneven (unevenness 1).
@export var tilt_full_unevenness_degrees: float = 6.0
## How far the tongs tilt the head on their own, in degrees, with the worst tongs. The best
## tongs hold it dead level. Visible on screen; level it by moving the mouse left or right.
@export var tilt_sway_degrees_max: float = 8.0
## Seconds for one slow swing of the tilt.
@export var tilt_sway_cycle_seconds: float = 2.8
## Seconds for one quick wobble laid over the slow swing.
@export var tilt_wobble_cycle_seconds: float = 1.15
## Share of the tilt that is the quick wobble (the rest is the slow swing).
@export_range(0.0, 1.0) var tilt_wobble_share: float = 0.35
## Mouse pixels to the side per degree of correction.
@export var pixels_per_degree: float = 8.0
## Stir strokes needed per second with the best quench tank. A stroke is one move of the mouse
## up or down of at least stroke_min_pixels.
@export var stir_needed_per_second: float = 2.0
## Stir strokes needed per second with the worst quench tank (a less even bath).
@export var stir_needed_per_second_worst_tank: float = 2.6
## Seconds overdue for a stroke before the steam jacket is fully formed (unevenness 1).
@export var jacket_build_seconds: float = 0.6
## Smallest mouse movement up or down that counts as a stir stroke.
@export var stroke_min_pixels: float = 10.0

@export_group("Oil")
## Quenches one flask of oil lasts. The tank starts full; when it is empty, choosing oil uses
## one flask from Rascal's pack or the workshop store to refill it.
@export var oil_flask_quenches: int = 5
## The item that refills the tank.
@export var oil_item: StringName = &"quenching_oil"

@export_group("Sound")
## Seconds between bubbling sounds while the head is in a liquid.
@export var bubble_interval_seconds: float = 0.4

@export_group("Typical scripted player (tests only)")
## Seconds a typical player takes to click a medium.
@export var typical_choose_seconds: float = 1.2
## Seconds between seeing something and reacting (lowering, levelling the tilt).
@export var typical_reaction_seconds: float = 0.3
## Hand unsteadiness to the side, in pixels (one standard deviation).
@export var typical_hand_jitter_pixels: float = 4.0
## Average seconds between stir strokes.
@export var typical_stroke_interval_seconds: float = 0.36
## Spread of the stroke rhythm, in seconds (one standard deviation).
@export var typical_stroke_jitter_seconds: float = 0.08
## Chance that a stroke is followed by a moment of distraction.
@export_range(0.0, 1.0) var typical_lapse_chance: float = 0.1
## Extra seconds a distraction lasts.
@export var typical_lapse_seconds: float = 0.35
## How far, in pixels, a typical stroke moves the mouse.
@export var typical_stroke_pixels: float = 18.0
## Timing error when lifting out, in seconds (one standard deviation).
@export var typical_release_error_seconds: float = 0.15


func hardening_rate(medium: StringName) -> float:
	match medium:
		&"water": return hardening_rate_water
		&"oil": return hardening_rate_oil
		&"air": return hardening_rate_air
	return 0.0


func stress_rate(medium: StringName) -> float:
	match medium:
		&"water": return stress_rate_water
		&"oil": return stress_rate_oil
		&"air": return stress_rate_air
	return 0.0


func shock_stress_per_second(medium: StringName) -> float:
	match medium:
		&"water": return shock_stress_per_second_water
		&"oil": return shock_stress_per_second_oil
		&"air": return shock_stress_per_second_air
	return 0.0


## The hardness part of precision for a lift-out hardness: 1 at the centre, falling to
## score_at_target_edge at the band's edges and score_at_acceptable_edge at the acceptable edges.
func hardness_score(hardness: float) -> float:
	var d := hardness - target_centre
	var dist := absf(d)
	if dist <= centre_tolerance:
		return 1.0
	var band_edge := (target_max if d > 0.0 else target_min) - target_centre
	var ok_edge := (acceptable_max if d > 0.0 else acceptable_min) - target_centre
	band_edge = absf(band_edge)
	ok_edge = absf(ok_edge)
	if dist <= band_edge:
		return lerpf(1.0, score_at_target_edge, (dist - centre_tolerance) / maxf(band_edge - centre_tolerance, 0.001))
	return maxf(0.0, lerpf(score_at_target_edge, score_at_acceptable_edge, (dist - band_edge) / maxf(ok_edge - band_edge, 0.001)))


## Precision lost to stress.
func stress_penalty(stress: float) -> float:
	var span := maxf(stress_to_crack - stress_free, 0.001)
	return stress_penalty_at_crack * clampf((stress - stress_free) / span, 0.0, 1.0)
