class_name ForgingBots
## Scripted players for the forging minigame, used by the tests and for tuning. Each returns a
## Callable for CraftBench.play(game, player): it is called as player.call(game, dt) before
## every step and acts only through the minigame's public actions.
##
##   perfect()   flawless timing and aim, standard hammer and chisel, never wastes a blow
##   typical()   human-like aim and timing error and thinking time (sizes in forging.tres)
##   over_cutter(), burner(), idler(), quitter()   deliberately bad, one per F route


## The next sensible action on this piece: {"design", "cell", "dir"}, or {} when finished.
## 1. Fill the gap nearest to the excess metal, pushing from the nearest excess toward it.
## 2. When nothing is short, trim the leftover excess off with the chisel.
## 3. Cut away every cell of metal outside the outline.
## `per_blow` is the metal one hammer blow moves (used to prefer full blows).
static func next_action(wp: ForgingWorkpiece, per_blow: float = 1.0) -> Dictionary:
	var sources: Array[Vector2i] = []
	for i in wp.metal.size():
		if wp.metal[i] > wp.flat + ForgingWorkpiece.EPS:
			sources.append(wp.cell_of(i))
	var through_shape := func(c: Vector2i) -> bool: return wp.is_target(c)
	if not sources.is_empty():
		var deficits := wp.deficit_cells()
		if not deficits.is_empty():
			var from_sources := wp.distances_from(sources, through_shape)
			var goal := Vector2i(-1, -1)
			for d in deficits:
				var dd := from_sources[wp.index(d)]
				if dd > 0 and (goal.x < 0 or dd < from_sources[wp.index(goal)]):
					goal = d
			if goal.x >= 0:
				var step := _push_toward(wp, sources, [goal] as Array[Vector2i], per_blow)
				if not step.is_empty():
					return step
		# Nothing (reachable) is short: trim the leftover excess off the thickest cell.
		var thickest := sources[0]
		for c in sources:
			if wp.at(c) > wp.at(thickest):
				thickest = c
		return {"design": &"chisel", "cell": thickest, "dir": Vector2i.ZERO}
	var spill := wp.spill_cells()
	if not spill.is_empty():
		var worst := spill[0]
		for c in spill:
			if wp.at(c) > wp.at(worst):
				worst = c
		return {"design": &"chisel", "cell": worst, "dir": Vector2i.ZERO}
	return {}


## One push from a source toward the nearest of `goals` (walking through the shape). Picks the
## source that moves the most useful metal per blow still needed: metal moved (capped by the blow
## and by what the goal lacks) divided by the steps it still has to travel.
static func _push_toward(wp: ForgingWorkpiece, sources: Array[Vector2i], goals: Array[Vector2i], per_blow: float) -> Dictionary:
	var dist := wp.distances_from(goals, func(c: Vector2i) -> bool: return wp.is_target(c))
	var need := 0.0
	for g in goals:
		need = maxf(need, wp.flat - wp.at(g))
	need = maxf(need, 0.05)
	var best := {}
	var best_value := -1.0
	for c in sources:
		var d := dist[wp.index(c)]
		if d <= 0:
			continue
		var value := minf(minf(wp.excess(c), per_blow), need) / d
		if value <= best_value:
			continue
		for dir in ForgingWorkpiece.DIRS:
			var nb := c + dir
			if wp.is_target(nb) and dist[wp.index(nb)] == d - 1:
				best = {"design": &"hammer", "cell": c, "dir": dir}
				best_value = value
				break
	return best


static func _touches_target(wp: ForgingWorkpiece, c: Vector2i) -> bool:
	for d in ForgingWorkpiece.DIRS:
		if wp.is_target(c + d):
			return true
	return false


## Flawless play with the standard tools: lets go in the sweet spot's centre, aims perfectly
## against the sway, reheats
## just in time and never lets the strain pass its limit.
static func perfect() -> Callable:
	return func(g: ForgingMinigame, dt: float) -> void:
		if not g.accepting_input():
			return
		if g.forge_held:
			# Out at the top of the band, or before the strain reaches its limit.
			if g.in_forge and (g.temperature >= g.band().y - g.heating_per_second() * dt \
					or g.strain >= g.cfg.strain_limit - 2.0 * dt / g.cfg.strain_full_seconds):
				g.take_out()
			return
		if not g.piece_on_anvil():
			return
		var action := next_action(g.wp, g.blow_amount(&"hammer", &"standard"))
		if action.is_empty():
			g.finish()
			return
		g.select_tool(action.design, &"standard")
		# Reheat if the metal would leave the working band before this blow falls.
		var wind_up := g.seconds_to_sweet() if g.hammer.charging else g.hammer.sweet_centre * g.charge_seconds()
		if g.temperature - g.cooling_per_second() * (wind_up + dt) < g.band().x:
			g.put_in_forge()
			return
		# Metal moves away from the hammer: hit the side opposite the way it should go, and steer
		# exactly against the visible sway.
		g.aim_at_cell(action.cell, -action.dir, 0.3 if action.design == &"hammer" else 0.0)
		g.aim_at(g.aim - g.sway_offset_now())
		if not g.hammer.charging:
			g.begin_charge()
		elif g.hammer.charge >= g.hammer.sweet_centre - 0.5 * dt / g.hammer.fill_seconds:
			g.release_charge()


## A human-like player: aims with some error, steers against the sway a reaction time late, lets go of
## the charge a little early or late, thinks before each blow and reheats a bit late. Same plan as the perfect player, so all the difference comes
## from how forgiving the tools are.
static func typical(seed_value: int = 1) -> Callable:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var state := {"action": {}, "aim": Vector2.ZERO, "think": -1.0, "target": -1.0}
	return func(g: ForgingMinigame, dt: float) -> void:
		if not g.accepting_input():
			return
		var cfg := g.cfg
		if g.forge_held:
			if g.in_forge and (g.temperature >= g.band().y - 25.0 or g.strain >= cfg.strain_limit):
				g.take_out()
			return
		if not g.piece_on_anvil():
			return
		if state.action.is_empty():
			var action := next_action(g.wp, g.blow_amount(&"hammer", &"standard"))
			# A person running long settles for a good-enough piece rather than time out.
			if action.is_empty() or (g.elapsed() > g.context.par_seconds * cfg.typical_give_up_par_multiple and g.precision_now() > 0.0):
				g.finish()
				return
			if g.temperature < g.band().x - cfg.typical_reheat_late_degrees:
				g.put_in_forge()
				return
			state.action = action
			var lean := cfg.typical_aim_lean_cells if action.design == &"hammer" else 0.0
			state.aim = Vector2(action.cell) + Vector2(0.5, 0.5) - Vector2(action.dir) * lean \
					+ Vector2(rng.randfn(0.0, cfg.typical_aim_error_cells), rng.randfn(0.0, cfg.typical_aim_error_cells))
			state.think = maxf(0.05, rng.randfn(cfg.typical_think_seconds, cfg.typical_think_seconds * 0.3))
			state.target = -1.0
		g.select_tool(state.action.design, &"standard")
		g.aim_at(state.aim - g.sway_offset_ago(cfg.typical_sway_lag_seconds))
		if state.think > 0.0:
			state.think -= dt
			if state.think <= 0.0:
				# Start the swing, meaning to let go near the sweet spot's centre.
				state.target = clampf(g.hammer.sweet_centre + rng.randfn(0.0, cfg.typical_charge_error), 0.05, 1.0)
				g.begin_charge()
			return
		if not g.hammer.charging:
			g.begin_charge()
			return
		if g.hammer.charge >= state.target - 0.0001:
			g.release_charge()
			state.action = {}


## Chisels the middle of the billet until too much metal is gone: F by cutting too much.
static func over_cutter() -> Callable:
	return func(g: ForgingMinigame, _dt: float) -> void:
		if not g.accepting_input():
			return
		g.select_tool(&"chisel", &"standard")
		for i in g.wp.metal.size():
			if g.wp.billet[i] == 1 and g.wp.metal[i] > 0.0:
				g.aim_at_cell(g.wp.cell_of(i))
				break
		g.strike()


## Puts the piece in the fire and walks away: F by burning.
static func burner() -> Callable:
	return func(g: ForgingMinigame, _dt: float) -> void:
		if g.accepting_input() and not g.forge_held and g.elapsed() >= 0.5:
			g.put_in_forge()


## Never does anything: F by timeout.
static func idler() -> Callable:
	return func(_g: ForgingMinigame, _dt: float) -> void:
		pass


## Presses Done straight away: F because the piece is nowhere near the shape.
static func quitter() -> Callable:
	return func(g: ForgingMinigame, _dt: float) -> void:
		if g.accepting_input() and g.elapsed() >= 0.5:
			g.finish()
