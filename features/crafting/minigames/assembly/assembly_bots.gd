class_name AssemblyBots
## Scripted players for the assembly minigame, used by the tests and for tuning. Each returns a
## Callable for CraftBench.play(game, player): called as player.call(game, dt) before every step,
## acting only through hold_hammer() and release_hammer().
##
##   perfect()   puts the hammer square on the handle's top and lets go exactly where it
##               means to: full blows (held to full), then a tap that stops the head home
##   typical()   human-like aim and release error, misjudges the last tap, pauses between blows
##               (sizes in assembly.tres)
##   basher()    holds every blow to full, finishing taps included: no overcharge any more, so
##               it is not an F, but it drives the last blow past home
##   idler()     never swings: the F by timeout


## The charge a player aiming for home would let go at, given how far is left.
static func _plan(game: AssemblyMinigame, estimate_scale: float = 1.0) -> float:
	var left := game.remaining()
	if left > game.drive_full * 1.02:
		return 1.0
	return game.charge_for(left * estimate_scale)


## Lets go on the last tick that does not pass `target` (at full for a target of 1 or more: the
## charge holds there).
static func _drive(game: AssemblyMinigame, dt: float, target: float) -> void:
	if not game.hammer.charging:
		game.hold_hammer()
		return
	if _ready_to_let_go(game, dt, target):
		game.release_hammer()


static func _ready_to_let_go(game: AssemblyMinigame, dt: float, target: float) -> bool:
	if target >= 1.0:
		return game.hammer.charge >= 1.0
	return game.hammer.charge + dt / maxf(0.01, game.hammer.fill_seconds) > target


static func perfect() -> Callable:
	return func(game: AssemblyMinigame, dt: float) -> void:
		# It leads the hammer's visible drift exactly.
		game.set_aim(game.handle_top() - game.drift_offset())
		_drive(game, dt, _plan(game))


static func typical(seed_value: int = 1) -> Callable:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var state := {"target": -1.0, "wait": 0.0, "aim_error": 0.0}
	return func(game: AssemblyMinigame, dt: float) -> void:
		var cfg := game.cfg
		if game.hammer.swinging:
			return
		if not game.hammer.charging:
			if state.wait > 0.0:
				state.wait -= dt
				return
			# It moves the hammer over the handle's top, a little off.
			state.aim_error = rng.randfn(0.0, cfg.typical_aim_error_widths)
			game.set_aim(game.handle_top() + state.aim_error - game.drift_offset() * cfg.typical_sway_follow)
			var aim := _plan(game, 1.0 + rng.randfn(0.0, cfg.typical_estimate_error))
			state.target = clampf(aim + rng.randfn(0.0, cfg.typical_release_error_seconds / maxf(0.01, game.hammer.fill_seconds)), 0.02, 1.0)
			if game.hold_hammer():
				state.wait = maxf(0.0, rng.randfn(cfg.typical_think_seconds, cfg.typical_think_seconds * 0.3))
			return
		# While it winds up it keeps leading the drift, only partly.
		game.set_aim(game.handle_top() + state.aim_error - game.drift_offset() * cfg.typical_sway_follow)
		if _ready_to_let_go(game, dt, state.target):
			game.release_hammer()


## Holds every blow to a full charge, the last one too, so it overdrives past home.
static func basher() -> Callable:
	return func(game: AssemblyMinigame, dt: float) -> void:
		_drive(game, dt, 1.01)


## Never swings: the step times out.
static func idler() -> Callable:
	return func(_game: AssemblyMinigame, _dt: float) -> void:
		pass
