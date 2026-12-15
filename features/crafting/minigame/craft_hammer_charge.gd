class_name CraftHammerCharge
extends RefCounted
## A hold-to-charge hammer swing, shared by the minigames that strike (forging, carving,
## pressing, assembly).
##
## Hold the button: charge rises from 0 to 1 over `fill_seconds`. Let go inside the sweet spot
## (sweet_centre ± sweet_half_width) for a full blow. Let go early and the blow carries only part
## of its power. Hold past the sweet spot and the hammer starts to shake: shake_offset() jumps to
## a new random point every `shake_interval` seconds, further the more it is overcharged.
##
## No-overcharge mode (`no_overcharge`, off by default; pressing and assembly turn it on): there
## is no sweet spot and no shake. The charge rises to full and holds there; a full hold is a full
## blow and holding longer costs nothing. Weak swings do much less: power = charge ^
## `power_exponent` (2: half a charge carries a quarter of a blow).
##
## The swing (`swing_seconds`, 0 by default = the blow lands on release, as forging and carving
## expect): after release() the hammer swings down for swing_seconds and tick() returns the blow
## (the same dictionary release() gave) on the tick it lands. pullback() is the hammer's pose for
## drawing (CraftHammerView): it grows with the charge, then falls back to 0 during the swing.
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

## No sweet spot and no shake: the charge rises to full and holds there with no penalty.
var no_overcharge: bool = false
## With no_overcharge: a release at charge c carries c ^ power_exponent of a full blow.
var power_exponent: float = 2.0
## Seconds the hammer takes to swing down onto the target after release (minigame clock). 0: the
## blow lands at once and tick() never returns one.
var swing_seconds: float = 0.0

## True while the button is held.
var charging: bool = false
## True while the hammer is swinging down (after release, before the blow lands).
var swinging: bool = false
## 0 to 1 through the swing.
var swing_t: float = 0.0
## 0 to 1.
var charge: float = 0.0

var _shake := Vector2.ZERO
var _shake_clock: float = 0.0
## The blow on its way down (what release() returned).
var _blow: Dictionary = {}


func hold() -> void:
	if charging or swinging:
		return
	charging = true
	charge = 0.0
	_shake = Vector2.ZERO
	_shake_clock = 0.0


## Drops the swing without striking (also a swing already on its way down).
func cancel() -> void:
	charging = false
	charge = 0.0
	_shake = Vector2.ZERO
	swinging = false
	swing_t = 0.0
	_blow = {}


## Advances the charge (or the swing). Returns the blow on the tick a swing lands, else {}.
func tick(dt: float, rng: RandomNumberGenerator = null) -> Dictionary:
	if swinging:
		swing_t += dt / maxf(0.001, swing_seconds)
		if swing_t >= 1.0:
			var landed := _blow
			swinging = false
			swing_t = 0.0
			_blow = {}
			return landed
		return {}
	if not charging:
		return {}
	charge = minf(1.0, charge + dt / maxf(0.01, fill_seconds))
	var over := overcharge()
	if over <= 0.0:
		_shake = Vector2.ZERO
		_shake_clock = 0.0
		return {}
	_shake_clock -= dt
	if _shake_clock <= 0.0:
		_shake_clock = shake_interval
		var a := rng.randf() * TAU if rng != null else randf() * TAU
		var r := sqrt(rng.randf() if rng != null else randf())
		_shake = Vector2.from_angle(a) * r * shake_cells_max * over
	else:
		# Keep the current jump, but never bigger than the overcharge allows right now.
		_shake = _shake.limit_length(shake_cells_max * over)
	return {}


## Lets go. Returns {charge, in_sweet, error (charge minus the sweet centre), power, shake}.
## Does nothing (returns {}) if the button was not held. With swing_seconds > 0 the hammer then
## swings down and tick() hands back this same blow when it lands: apply it then, not now.
## With no_overcharge, in_sweet means a full charge and error is charge minus 1.
func release() -> Dictionary:
	if not charging:
		return {}
	var centre := 1.0 if no_overcharge else sweet_centre
	var out := {"charge": charge, "in_sweet": in_sweet(), "error": charge - centre,
		"power": power_share(charge), "shake": _shake}
	charging = false
	charge = 0.0
	_shake = Vector2.ZERO
	if swing_seconds > 0.0:
		swinging = true
		swing_t = 0.0
		_blow = out
	return out


## The blow on its way down ({} unless swinging). A minigame may add keys to it (where it was
## aimed at release); they come back with the landed blow.
func blow_in_flight() -> Dictionary:
	return _blow


## How far the hammer is pulled back, 0 (resting on the target) to 1 (fully drawn back): the
## charge while held, then falling back to 0 through the swing, faster at the end.
func pullback() -> float:
	if charging:
		return charge
	if swinging:
		var c: float = _blow.get("charge", 0.0)
		return c * (1.0 - swing_t * swing_t)
	return 0.0


## Seconds left until a swing lands (0 when not swinging).
func swing_left() -> float:
	return (1.0 - swing_t) * swing_seconds if swinging else 0.0


func sweet_low() -> float:
	if no_overcharge:
		return 1.0
	return clampf(sweet_centre - sweet_half_width, 0.0, 1.0)


func sweet_high() -> float:
	if no_overcharge:
		return 1.0
	return clampf(sweet_centre + sweet_half_width, 0.0, 1.0)


func in_sweet(value: float = -1.0) -> bool:
	if value < 0.0:
		value = charge
	if no_overcharge:
		return value >= 1.0 - 0.0001
	return value >= sweet_low() and value <= sweet_high()


## 0 inside or below the sweet spot, rising to 1 at a full charge. Always 0 with no_overcharge.
func overcharge(value: float = -1.0) -> float:
	if no_overcharge:
		return 0.0
	if value < 0.0:
		value = charge
	var hi := sweet_high()
	if value <= hi:
		return 0.0
	return clampf((value - hi) / maxf(0.0001, 1.0 - hi), 0.0, 1.0)


## Share of a full blow a release at `value` carries: rises to 1 at the sweet spot's low edge,
## stays 1 above it (overcharging costs aim, not power). With no_overcharge: value ^
## power_exponent, so weak swings do much less and only a full hold is a full blow.
func power_share(value: float) -> float:
	if no_overcharge:
		return pow(clampf(value, 0.0, 1.0), maxf(power_exponent, 0.01))
	return clampf(value / maxf(0.0001, sweet_low()), 0.0, 1.0)


## The charge that carries `power` of a full blow (the inverse of power_share).
func charge_for_power(power: float) -> float:
	power = clampf(power, 0.0, 1.0)
	if no_overcharge:
		return pow(power, 1.0 / maxf(power_exponent, 0.01))
	return power * sweet_low()


## Where the shake has carried the hammer right now (zero unless overcharged).
func shake_offset() -> Vector2:
	return _shake if charging else Vector2.ZERO


## True while the hammer is in use (held or on its way down).
func busy() -> bool:
	return charging or swinging


## Seconds of holding that reach `value` from empty.
func seconds_to(value: float) -> float:
	return clampf(value, 0.0, 1.0) * fill_seconds
