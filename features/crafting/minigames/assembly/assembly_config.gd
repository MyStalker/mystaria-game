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
## The hammer is the shared CraftHammerCharge in no-overcharge mode (as in crush and press): the
## charge rises to full and holds there, with no sweet spot and no penalty for holding.
## Seconds of holding the mouse button from an empty charge to a full one, with the best
## hammer (grade S). A cruder hammer is harder to control: its charge rises faster, so a light
## finishing tap is harder to time.
@export var charge_fill_seconds_best: float = 0.9
## The same with the worst hammer (grade C).
@export var charge_fill_seconds_worst: float = 0.65
## How much weaker a partial swing is: a release at charge c drives c ^ this of a full blow.
## 2: half a charge drives a quarter as far.
@export var power_exponent: float = 2.0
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
## How far the hammer head drifts side to side from where it is put, in handle widths, with the
## worst hammer (sway 1); 0 with the best. Drawn: the hammer is where the blow will land, so the
## player leads the handle's top (as the crush-and-press hammer drifts over the die). Since the
## Dec 15 hammer has no sweet spot, this is what makes a crude hammer harder to land square.
## Dec 17 (Stalker): no tool sway anywhere except smelting, so 0 by default.
@export var hammer_sway_max_widths: float = 0.0
## Seconds for one drift back and forth.
@export var hammer_sway_period_seconds: float = 1.1
## Seconds the hammer takes to swing down onto the handle after you let go. The blow lands at
## the end of the swing (on the minigame clock, so the speed slider does not change it), where the
## hammer was when you let go.
@export var swing_seconds: float = 0.12
## Length of the drawn hammer, hand to head, in pixels (drawing only).
@export var hammer_length: float = 170.0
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
## Share of the hammer's drift a typical player allows for (the perfect player, all of it).
@export var typical_sway_follow: float = 0.5


func fit(fit_name: StringName) -> AssemblyFit:
	match fit_name:
		&"haft":
			return haft
		&"tang":
			return tang
	return haft if default_fit != &"tang" else tang


func fit_names() -> Array[StringName]:
	return [&"haft", &"tang"]
