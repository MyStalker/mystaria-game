class_name CraftClock
extends RefCounted
## The minigame clock (BLACKSMITHING_DESIGN.md section 14). Everything inside a minigame runs on
## it: heat, cooling, fuel, freezing, stamina regeneration and the timer par is measured
## against. The "Minigame speed" slider only changes `speed`, so a slowed run scores exactly as
## it would at full speed.

## 1.0 = normal, 0.5 = half speed.
var speed: float = 1.0
## True while the Guide is open: time stands still.
var paused: bool = false
## Minigame seconds since the clock started.
var elapsed: float = 0.0


## Turns real seconds into minigame seconds and moves the clock on. Returns the minigame seconds.
func advance(real_delta: float) -> float:
	if paused or real_delta <= 0.0:
		return 0.0
	var dt := real_delta * maxf(speed, 0.0)
	elapsed += dt
	return dt


func reset() -> void:
	elapsed = 0.0
	paused = false
