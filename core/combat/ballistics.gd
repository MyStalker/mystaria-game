class_name Ballistics
extends RefCounted
## Overworld projectile aiming (hunters "lead moving targets with their overworld arrows").
## Pure math: no nodes.


## Point to aim at so a projectile fired from `shooter` at `speed` meets a target at `target`
## moving with constant `target_velocity`. Falls back to the target's current position when no
## intercept exists (target faster than the arrow and moving away).
static func lead(shooter: Vector2, target: Vector2, target_velocity: Vector2, speed: float) -> Vector2:
	var t := intercept_time(shooter, target, target_velocity, speed)
	if t < 0.0:
		return target
	return target + target_velocity * t


## Smallest positive time at which the projectile meets the target, or -1.
static func intercept_time(shooter: Vector2, target: Vector2, target_velocity: Vector2, speed: float) -> float:
	var d := target - shooter
	var a := target_velocity.dot(target_velocity) - speed * speed
	var b := 2.0 * d.dot(target_velocity)
	var c := d.dot(d)
	if absf(a) < 0.0001:
		if absf(b) < 0.0001:
			return -1.0
		var t0 := -c / b
		return t0 if t0 > 0.0 else -1.0
	var disc := b * b - 4.0 * a * c
	if disc < 0.0:
		return -1.0
	var sq := sqrt(disc)
	var t1 := (-b - sq) / (2.0 * a)
	var t2 := (-b + sq) / (2.0 * a)
	var t := INF
	for x in [t1, t2]:
		if x > 0.0 and x < t:
			t = x
	return t if t != INF else -1.0
