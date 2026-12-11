class_name CombatDice
extends RefCounted
## Seeded d20 source for tactical combat. Tests can queue exact rolls with `script()`; queued rolls
## are used first, then the seeded generator. Every roll is recorded in `history` for the log.

var rng := RandomNumberGenerator.new()
var _queue: Array[int] = []
var history: Array[int] = []


func _init(seed_value: int = 0) -> void:
	rng.seed = seed_value


## Queue exact results for the next rolls (tests and scripted scenarios).
func script(rolls: Array) -> void:
	for r in rolls:
		_queue.append(int(r))


func queued() -> int:
	return _queue.size()


func d20() -> int:
	var r: int
	if not _queue.is_empty():
		r = _queue.pop_front()
	else:
		r = rng.randi_range(1, 20)
	history.append(r)
	return r


## Uniform float for non-d20 decisions (tie-breaks, AI variety). Not scripted.
func randf() -> float:
	return rng.randf()
