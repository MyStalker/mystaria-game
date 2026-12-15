class_name CraftHammerCharge
extends RefCounted
## A hold-to-charge hammer swing, shared by the minigames that strike (forging, assembly).
##
## Hold the button: charge rises from 0 to 1 over `fill_seconds`. Let go inside the sweet spot
## (sweet_centre ± sweet_half_width) for a full blow. Let go early and the blow carries only part
## of its power. Hold past the sweet spot and the hammer starts to shake: shake_offset() jumps to
## a new random point every `shake_interval` seconds, further the more it is overcharged.
##
## Pure logic on the minigame clock: call tick(dt, rng) from the minigame's _tick, hold() and
## release() from its input. Nothing here reads real time, so half-speed play scores the same.

## Seconds from empty to a full charge while held.
var fill_seconds: float = 0.6
## Centre of the sweet spot (share of a full charge).
var sweet_centre: float = 0.75
## Half the sweet spot's width (0.08: the spot runs from 0.67 to 0.83).
var sweet_half_width: float = 0.08
## How far (in cells, or any unit the minigame draws in) the hammer shakes at a full overcharge.
var shake_cells_max: float = 0.6
## Seconds between shake jumps: small means a fast, random rattle.
var shake_interval: float = 0.03

## True while the button is held.
var charging: bool = false
## 0 to 1.
var charge: float = 0.0

var _shake := Vector2.ZERO
var _shake_clock: float = 0.0


func hold() -> void:
	if charging:
		return
	charging = true
	charge = 0.0
	_shake = Vector2.ZERO
	_shake_clock = 0.0


## Drops the swing without striking.
func cancel() -> void:
	charging = false
	charge = 0.0
	_shake = Vector2.ZERO


func tick(dt: float, rng: RandomNumberGenerator = null) -> void:
	if not charging:
		return
	charge = minf(1.0, charge + dt / maxf(0.01, fill_seconds))
	var over := overcharge()
	if over <= 0.0:
		_shake = Vector2.ZERO
		_shake_clock = 0.0
		return
	_shake_clock -= dt
	if _shake_clock <= 0.0:
		_shake_clock = shake_interval
		var a := rng.randf() * TAU if rng != null else randf() * TAU
		var r := sqrt(rng.randf() if rng != null else randf())
		_shake = Vector2.from_angle(a) * r * shake_cells_max * over
	else:
		# Keep the current jump, but never bigger than the overcharge allows right now.
		_shake = _shake.limit_length(shake_cells_max * over)


## Lets go. Returns {charge, in_sweet, error (charge minus the sweet centre), power, shake}.
## Does nothing (returns {}) if the button was not held.
func release() -> Dictionary:
	if not charging:
		return {}
	var out := {"charge": charge, "in_sweet": in_sweet(), "error": charge - sweet_centre,
		"power": power_share(charge), "shake": _shake}
	charging = false
	charge = 0.0
	_shake = Vector2.ZERO
	return out


func sweet_low() -> float:
	return clampf(sweet_centre - sweet_half_width, 0.0, 1.0)


func sweet_high() -> float:
	return clampf(sweet_centre + sweet_half_width, 0.0, 1.0)


func in_sweet(value: float = -1.0) -> bool:
	if value < 0.0:
		value = charge
	return value >= sweet_low() and value <= sweet_high()


## 0 inside or below the sweet spot, rising to 1 at a full charge.
func overcharge(value: float = -1.0) -> float:
	if value < 0.0:
		value = charge
	var hi := sweet_high()
	if value <= hi:
		return 0.0
	return clampf((value - hi) / maxf(0.0001, 1.0 - hi), 0.0, 1.0)


## Share of a full blow a release at `value` carries: rises to 1 at the sweet spot's low edge,
## stays 1 above it (overcharging costs aim, not power).
func power_share(value: float) -> float:
	return clampf(value / maxf(0.0001, sweet_low()), 0.0, 1.0)


## Where the shake has carried the hammer right now (zero unless overcharged).
func shake_offset() -> Vector2:
	return _shake if charging else Vector2.ZERO


## Seconds of holding that reach `value` from empty.
func seconds_to(value: float) -> float:
	return clampf(value, 0.0, 1.0) * fill_seconds
