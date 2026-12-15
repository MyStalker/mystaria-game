class_name AlloyingBots
## Scripted players for the alloying minigame, for tests and tuning. Each is a Callable for
## CraftBench.play(): player.call(game, dt). They act only through the minigame's public actions
## (start_pour, stop_pour, start_tip, stop_tip, set_hand, start_stir, stop_stir, finish), as a
## person does with the mouse and Space.
##
## Loading goes through the measuring cups like a person: scoop an ingredient into a cup until the
## scale reads its share of the fill line (from the recipe book), tip the cup into the mixing bin,
## next ingredient. An amount bigger than a cup is measured in two cupfuls.
##
##   perfect     measures each ingredient to exactly its share of the fill line, then stirs the
##               whole crucible in rows until it is fully mixed, and tips it out
##   typical()   a person: lets go of each bin a little off the target (bot_ratio_error), stirs
##               with a wobbly hand and stops when it looks about mixed (bot_stop_evenness)
##   one_sided   fills the crucible with the first ingredient only: the charge will not take (F)
##   no_stir     perfect proportions, never stirs: poured in streaks (F)
##   idle        does nothing: the step times out (F)


static func perfect(game: AlloyingMinigame, dt: float) -> void:
	if not game.running:
		return
	var plan := PackedFloat32Array()
	for k in game.mix.kinds():
		plan.append(game.target_cells(k))
	if _load(game, plan, dt):
		return
	if game.evenness_now < game.evenness_full + 0.005:
		_stir_rows(game, _waypoints(game))
		return
	game.finish()


static func one_sided(game: AlloyingMinigame, dt: float) -> void:
	if not game.running:
		return
	var plan := PackedFloat32Array()
	plan.resize(game.mix.kinds())
	plan[0] = game.cfg.fill_cells()
	if not _load(game, plan, dt):
		game.finish()


static func no_stir(game: AlloyingMinigame, dt: float) -> void:
	if not game.running:
		return
	var plan := PackedFloat32Array()
	for k in game.mix.kinds():
		plan.append(game.target_cells(k))
	if not _load(game, plan, dt):
		game.finish()


static func idle(_game: AlloyingMinigame, _dt: float) -> void:
	pass


static func typical(seed: int = 7) -> Callable:
	var s := TypicalState.new()
	s.rng.seed = seed
	return func(game: AlloyingMinigame, dt: float) -> void: s.act(game, dt)


class TypicalState:
	extends RefCounted

	var rng := RandomNumberGenerator.new()
	var plan := PackedFloat32Array()
	var stop_at: float = 0.95
	var wobble := Vector2.ZERO
	var wobble_t: float = 0.0
	var wait: float = 0.0

	func act(game: AlloyingMinigame, dt: float) -> void:
		if not game.running:
			return
		var cfg := game.cfg
		if plan.is_empty():
			# How far off they let go: the first ingredient's share is off by a normal error,
			# the others fill up to the line in the right proportion among themselves.
			var n := game.mix.kinds()
			var first := clampf(game.targets[0] + rng.randfn(0.0, cfg.bot_ratio_error), 0.0, 1.0)
			var rest := 1.0 - game.targets[0]
			for k in n:
				var share := first if k == 0 else (game.targets[k] / rest * (1.0 - first) if rest > 0.0 else 0.0)
				plan.append(roundf(cfg.fill_cells() * share))
			stop_at = clampf(rng.randfn(cfg.bot_stop_evenness, cfg.bot_stop_evenness_spread), cfg.evenness_zero, 0.999)
		if wait > 0.0:
			wait -= dt
			return
		if AlloyingBots._load(game, plan, dt):
			return
		if game.evenness_now < stop_at:
			wobble_t -= dt
			if wobble_t <= 0.0:
				wobble = Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))
				wobble_t = 0.3
			AlloyingBots._stir_rows(game, AlloyingBots._waypoints(game))
			if game.stirring:
				game.set_hand(game.hand + wobble)
			return
		if game.stirring:
			game.stop_stir()
			wait = cfg.bot_reaction_seconds
			return
		game.finish()


## Measures and tips toward `plan` (cells of each ingredient in the mixing bin, counting grains
## in the air): ingredient by ingredient, scoop into a cup until the scale reads what is still
## needed (at most a cupful), tip that cup into the bin, repeat. True while there is still
## measuring, tipping or settling to do.
static func _load(game: AlloyingMinigame, plan: PackedFloat32Array, dt: float) -> bool:
	if game.tipping >= 0:
		return true  # the cup tips until it is empty, then stops by itself
	var per_step := game.handling.scale_speed(game.cfg.pour_cells_per_second) * dt
	for k in plan.size():
		var remaining := plan[k] - game.cells_of(k)
		if remaining <= 0.5 and game.cup_cells_of(k) == 0:
			continue
		# Iron in cup 1, coal in cup 2 (and so on), when that cup is free.
		var cup := k % game.cup_kind.size()
		if game.cup_cells[cup] > 0 and game.cup_kind[cup] != k:
			cup = game.cup_for(k)
		if cup < 0:
			# Both cups hold something else: tip the first one in.
			game.stop_pour()
			game.start_tip(0)
			return true
		var want := minf(remaining, game.cfg.cup_capacity_cells())
		if game.cup_cells[cup] + per_step * 0.5 < want - 0.5:
			if game.pouring != k or game.pour_cup != cup:
				game.start_pour(k, cup)
			return true
		game.stop_pour()
		if game.cup_cells[cup] > 0:
			game.start_tip(cup)
			return true
	if game.pouring >= 0:
		game.stop_pour()
		return true
	return not game.bed.falling.is_empty()


## Rows to sweep the paddle along: back and forth across the crucible, bottom to the fill line.
static func _waypoints(game: AlloyingMinigame) -> Array[Vector2]:
	var cfg := game.cfg
	var r := cfg.paddle_radius
	var pts: Array[Vector2] = []
	var bottom := r * 0.6
	var top := float(Array(game.bed.heights).max()) - r * 0.6
	var lines := maxi(int(ceil((top - bottom) / (r * 1.3))) + 1, 1)
	var right := true
	for j in lines:
		var y := lerpf(bottom, top, float(j) / maxf(lines - 1, 1))
		pts.append(Vector2(r * 0.4 if right else cfg.bed_columns - r * 0.4, y))
		pts.append(Vector2(cfg.bed_columns - r * 0.4 if right else r * 0.4, y))
		right = not right
	return pts


## Next waypoint per minigame instance.
static var _next := {}


## Moves the hand along the waypoints (stirring), one waypoint after another, round and round.
static func _stir_rows(game: AlloyingMinigame, pts: Array[Vector2]) -> void:
	var key: int = game.get_instance_id()
	var i: int = _next.get(key, 0) % pts.size()
	if not game.stirring:
		game.set_hand(pts[i])
		game.start_stir()
	if game.paddle.distance_to(pts[i]) < 1.5:
		i = (i + 1) % pts.size()
		_next[key] = i
	game.set_hand(pts[i])
