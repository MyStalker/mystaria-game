class_name AssemblyBots
## Scripted players for the assembly minigame, used by the tests and for tuning. Each returns a
## Callable for CraftBench.play(game, player): called as player.call(game, dt) before every step,
## acting only through hold_hammer() and release_hammer().
##
##   perfect()   puts the hammer square on the handle's top and lets go exactly where it
##               means to: full blows in the sweet spot, then a tap that stops the head home
##   typical()   human-like aim and release error, misjudges the last tap, pauses between blows
##               (sizes in assembly.tres)
##   basher(), idler()   deliberately bad, one per F route (split, timeout)


## The charge a player aiming for home would let go at, given how far is left.
static func _plan(game: AssemblyMinigame, estimate_scale: float = 1.0) -> float:
	var left := game.remaining()
	if left > game.drive_full * 1.02:
		return game.hammer.sweet_centre
	return game.charge_for(left * estimate_scale)


## Lets go on the last tick that does not pass `target`.
static func _drive(game: AssemblyMinigame, dt: float, target: float) -> void:
	if not game.hammer.charging:
		game.hold_hammer()
		return
	if game.hammer.charge + dt / maxf(0.01, game.hammer.fill_seconds) > target:
		game.release_hammer()


static func perfect() -> Callable:
	return func(game: AssemblyMinigame, dt: float) -> void:
		game.set_aim(game.handle_top())
		_drive(game, dt, _plan(game))


static func typical(seed_value: int = 1) -> Callable:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var state := {"target": -1.0, "wait": 0.0}
	return func(game: AssemblyMinigame, dt: float) -> void:
		var cfg := game.cfg
		if not game.hammer.charging:
			if state.wait > 0.0:
				state.wait -= dt
				return
			# It moves the hammer over the handle's top, a little off.
			game.set_aim(game.handle_top() + rng.randfn(0.0, cfg.typical_aim_error_widths))
			var aim := _plan(game, 1.0 + rng.randfn(0.0, cfg.typical_estimate_error))
			state.target = clampf(aim + rng.randfn(0.0, cfg.typical_release_error_seconds / maxf(0.01, game.hammer.fill_seconds)), 0.02, 1.0)
			if game.hold_hammer():
				state.wait = maxf(0.0, rng.randfn(cfg.typical_think_seconds, cfg.typical_think_seconds * 0.3))
			return
		if game.hammer.charge + dt / maxf(0.01, game.hammer.fill_seconds) > state.target:
			game.release_hammer()


## Holds every blow to a full charge: the hammer shakes, the handle cocks and splits.
static func basher() -> Callable:
	return func(game: AssemblyMinigame, dt: float) -> void:
		_drive(game, dt, 1.01)


## Never swings: the step times out.
static func idler() -> Callable:
	return func(_game: AssemblyMinigame, _dt: float) -> void:
		pass
