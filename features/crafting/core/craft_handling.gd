class_name CraftHandling
extends RefCounted
## How a workpiece of one material feels in the hands, for every minigame that moves one around
## (tongs in casting and quenching, the billet on the anvil, the head on the haft, a blank in the
## carving clamp). Built from the workpiece's CraftMaterialDef (materials.tres), so a new heavy
## or light material needs no minigame code:
##
##     var h := context.handling()
##     var speed := cfg.move_speed * h.speed              # half as fast for Adamantite
##     vel = h.steer(vel, target_vel, cfg.accel, dt)      # heavier pieces take longer to get going
##     impulse = h.impact(impulse)                        # and hit harder when they collide
##
## Speed and mass are separate settings on purpose (the smithing expansion asks for both): a
## minigame that only changed a rigid body's mass would not move half as fast, and halving
## gravity would make the piece float. Nothing here touches gravity.

## Share of normal manipulation speed (Adamantite 0.5).
var speed: float = 1.0
## Mass relative to Boughsteel (Adamantite 2.0).
var mass: float = 1.0
## Pitch for impact sounds (below 1 is deeper).
var impact_pitch: float = 1.0
var material_id: StringName = &""


static func for_material(m: CraftMaterialDef) -> CraftHandling:
	var h := CraftHandling.new()
	if m != null:
		h.speed = maxf(m.manipulation_speed, 0.05)
		h.mass = maxf(m.mass_multiplier, 0.05)
		h.impact_pitch = m.impact_pitch
		h.material_id = m.id
	return h


## True when the workpiece handles differently from Boughsteel.
func is_reference() -> bool:
	return is_equal_approx(speed, 1.0) and is_equal_approx(mass, 1.0)


## A speed limit scaled to this material (move speeds, turn rates, lift rates).
func scale_speed(value: float) -> float:
	return value * speed


## Acceleration available for a push of `base_accel`: a heavier piece gets going more slowly.
func accel(base_accel: float) -> float:
	return base_accel / mass


## Moves a velocity toward `target` (already speed-scaled) with acceleration `base_accel` / mass.
## Works for floats and Vector2s.
func steer(current: Variant, target: Variant, base_accel: float, dt: float) -> Variant:
	var step := accel(base_accel) * dt
	if current is Vector2:
		return (current as Vector2).move_toward(target, step)
	return move_toward(float(current), float(target), step)


## Damping per second for a moving piece: heavier pieces keep their momentum longer.
func damping(base_damping: float) -> float:
	return base_damping / mass


## Impulse a collision passes on, scaled by mass (heavier pieces hit harder).
func impact(impulse: Variant) -> Variant:
	return impulse * mass


## A plain-language line for the review and Guide, or "" for Boughsteel.
func describe() -> String:
	if is_reference():
		return ""
	return "Heavy work: %d%% mass, moves at %d%% speed." % [roundi(mass * 100.0), roundi(speed * 100.0)]
