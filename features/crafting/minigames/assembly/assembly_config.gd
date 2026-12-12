class_name AssemblyConfig
extends Resource
## Every number in the assembly minigame (BLACKSMITHING_DESIGN.md section 9.5). The values live
## in res://data/config/crafting/assembly.tres; TUNING.md in this folder explains them in plain
## words. Assembly is meant to be the easiest step of the chain.

@export_group("Fits")
## Handle through the eye of the head (pickaxes, hammers).
@export var haft: AssemblyFit
## Handle driven onto the blade's tapered spike (shovels, chisels).
@export var tang: AssemblyFit
## Fit used when a step names none or one that is not listed.
@export var default_fit: StringName = &"haft"

@export_group("Hammer charge")
## Seconds of holding the mouse button from an empty charge to a full one, with the best
## hammer (grade S). A cruder hammer is harder to hold steady: its charge rises faster, so the
## sweet spot passes sooner.
@export var charge_fill_seconds_best: float = 0.9
## The same with the worst hammer (grade C).
@export var charge_fill_seconds_worst: float = 0.65
## Centre of the sweet spot, as a share of a full charge.
@export_range(0.1, 0.95) var sweet_centre: float = 0.7
## Half the sweet spot's width with the best hammer (grade S).
@export_range(0.01, 0.4) var sweet_half_width_best: float = 0.12
## Half the sweet spot's width with the worst hammer (grade C).
@export_range(0.01, 0.4) var sweet_half_width_worst: float = 0.08
## How far (in handle widths) the hammer shakes at a full overcharge. One width is a glancing blow.
@export var shake_max_widths: float = 0.9
## Seconds between shake jumps: small is a fast, random rattle.
@export var shake_interval: float = 0.03
## Share of a blow's drive lost per handle width it lands off centre.
@export_range(0.0, 1.0) var glance_drive_loss: float = 0.5
## Seconds after a blow before the hammer can be raised again.
@export var recover_seconds: float = 0.2
## Working stamina action a blow costs (an entry in stamina.tres action_costs).
@export var blow_stamina_action: StringName = &"blow_light"

@export_group("Aiming the hammer")
## Handle widths per second the hammer slides while A or D (or the arrow keys) is held. The
## mouse moves it directly.
@export var aim_keys_widths_per_second: float = 0.6
## Furthest the hammer can be moved either side of the bench centre, in handle widths.
@export var aim_max_widths: float = 1.2
## Seconds the hammer takes to swing down onto the handle after you let go (drawn only).
@export var swing_seconds: float = 0.06
## How many times the hammer's own tilt exaggerates its angle around the handle (drawn only), so
## moving it round the handle visibly turns it.
@export var hammer_tilt_visual: float = 3.0

@export_group("Scoring")
## Share of the score from speed. Assembly is about the fit, so precision weighs more.
@export_range(0.0, 1.0) var speed_weight: float = 0.3
## Share of the score from precision.
@export_range(0.0, 1.0) var precision_weight: float = 0.7

@export_group("Typical player (tests and tuning)")
## Standard deviation of when a typical player lets go, in seconds.
@export var typical_release_error_seconds: float = 0.07
## Typical player's error judging how hard the last blow must be (0.25 = 25 %).
@export var typical_estimate_error: float = 0.25
## Typical player's pause between blows, in seconds.
@export var typical_think_seconds: float = 0.5
## Standard deviation of where a typical player puts the hammer, in handle widths.
@export var typical_aim_error_widths: float = 0.06


func fit(fit_name: StringName) -> AssemblyFit:
	match fit_name:
		&"haft":
			return haft
		&"tang":
			return tang
	return haft if default_fit != &"tang" else tang


func fit_names() -> Array[StringName]:
	return [&"haft", &"tang"]
