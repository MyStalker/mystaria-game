class_name SmeltingBots
## Scripted players for the smelting minigame, for tests and tuning (design section 17). Each is a
## Callable for CraftBench.play(): player.call(game, dt). They act only through the minigame's
## public actions (pump, start_scooping, stop_scooping, drop_coal, start_brush, move_brush,
## stop_brush, smack), exactly like a person would with the mouse and Space.
##
##   perfect        holds the heat on the ideal temperature, counters the draught, shovels coal
##                  in where it evens the fire (waiting for the swinging blade), brushes the ash
##                  off the floor from both walls in to the middle, smacks lumps that stop the brush
##   typical()      a person: reads the thermometer late and a little wrong, does chores when
##                  they notice them, drops coal roughly, brushes later (error sizes in smelting.tres)
##   burner         pumps without stopping: the charge burns
##   no_brush       perfect heat and coal but never brushes: fine for one billet, choked in bulk
##   coal_forgetter perfect heat but never adds coal: the fire dies
##   dawdler        keeps the furnace just below the band: the step times out
##   piler          perfect heat, but always drops the coal against the left wall: the crucible
##                  cracks


static func perfect(game: SmeltingMinigame, dt: float) -> void:
	if not game.running:
		return
	var s := _state(game)
	_coal_chore(game, s, true, 0.0, 0.05)
	_brush_chore(game, s, dt, 0.5, 0.25)
	_perfect_pump(game)


## Perfect heat and coal, but never brushes: fine for a small charge, choked by ash in bulk.
static func no_brush(game: SmeltingMinigame, _dt: float) -> void:
	if not game.running:
		return
	_coal_chore(game, _state(game), true, 0.0, 0.05)
	_perfect_pump(game)


static func coal_forgetter(game: SmeltingMinigame, _dt: float) -> void:
	if not game.running:
		return
	_perfect_pump(game)


static func burner(game: SmeltingMinigame, _dt: float) -> void:
	if game.running:
		game.pump()


static func dawdler(game: SmeltingMinigame, _dt: float) -> void:
	if not game.running:
		return
	_coal_chore(game, _state(game), true, 0.0, 0.05)
	if game.stroke_left <= 0.0 and game.temperature < game.band_min - 40.0:
		game.pump()


static func piler(game: SmeltingMinigame, _dt: float) -> void:
	if not game.running:
		return
	if game.shovel_load.is_empty() and not game.scooping and game.fuel < game.cfg.full_fire_lumps + 4.0:
		game.start_scooping()
	if not game.scooping and not game.shovel_load.is_empty():
		game.drop_coal(2.0)
	_perfect_pump(game)


static func _perfect_pump(game: SmeltingMinigame) -> void:
	if game.stroke_left > 0.0 and game.pump_queued:
		return
	# Look ahead over the time a pump started now takes to arrive. Pump if that keeps the heat
	# closer to the ideal on average than not pumping.
	var horizon := game.stroke_left + game.heat_arrival
	var err_without := 0.0
	var err_with := 0.0
	for k in range(1, 9):
		var tau := horizon * k / 8.0
		err_without += pow(game.forecast(tau) - game.ideal, 2.0)
		err_with += pow(game.forecast(tau, true) - game.ideal, 2.0)
	if err_with < err_without:
		game.pump()


static func _state(game: SmeltingMinigame) -> Dictionary:
	if not game.has_meta(&"bot"):
		game.set_meta(&"bot", {"pass": -1, "plan": [], "blocked_for": 0.0, "rest_until": 0.0, "stop_short": 14.0})
	return game.get_meta(&"bot")


## Coal: fill the shovel when the bed runs low and the furnace can take the chill, then drop it
## where it evens the fire, once the blade is within `aim` of the mouse. `drop_error` (firebox
## units) is how far off a person drops.
static func _coal_chore(game: SmeltingMinigame, s: Dictionary, wait_for_heat: bool, drop_error: float, aim: float) -> void:
	var cfg := game.cfg
	if game.shovel_load.is_empty() and not game.scooping and game.fuel < cfg.full_fire_lumps + 0.5 \
			and (not wait_for_heat or game.temperature >= game.ideal - 4.0 or game.fuel < cfg.full_fire_lumps):
		game.start_scooping()
	if game.scooping or game.shovel_load.is_empty():
		return
	if game.shovel_swing > 0.0 and absf(game.shovel_offset()) > aim:
		return
	var w := game.firebox.width
	var target := clampf(w * 0.5 - game.balance * w * 0.4 + drop_error, 8.0, w - 8.0)
	if not game.drop_coal(target):
		game.drop_coal(w * 0.5 + drop_error)


## Ash and balance: once `at_ash` has built up, brush the floor from the left wall towards the
## middle, then from the right wall towards the middle, stopping short of it so the coal the
## brush shoves along stays on its own side. When the fire is lopsided, brush only from the
## heavy side's wall to the middle. Any lump that
## stops the brush for `smack_after` seconds gets smacked.
static func _brush_chore(game: SmeltingMinigame, s: Dictionary, dt: float, at_ash: float, smack_after: float) -> void:
	var cfg := game.cfg
	var box := game.firebox
	var w := box.width
	var y := box.height - cfg.brush_height * 0.5
	if s.pass < 0:
		if game.elapsed() < s.rest_until or not game.shovel_load.is_empty() or game.scooping:
			return
		if game.lopsided():
			s.plan = [0] if game.balance < 0.0 else [1]
			s.stop_short = 4.0
		elif game.ash >= at_ash:
			s.stop_short = 14.0
			# The heavier side first, so the fire is never more lopsided between the two passes.
			s.plan = [1, 0] if game.balance > 0.0 else [0, 1]
		else:
			return
		_begin_pass(game, s, y)
		return
	if not game.brushing:
		s.pass = -1
		return
	# Stopped by a heavy lump: smack it.
	if box.brush_blocked and game.brush_down():
		s.blocked_for += dt
		if s.blocked_for >= smack_after and box.brush_blocker != null:
			game.smack(box.brush_blocker.pos)
			s.blocked_for = 0.0
		return
	s.blocked_for = 0.0
	# Jammed against a row of coal: this side is done, the coal stays where it is.
	if box.brush_jammed and game.brush_down():
		s.jammed_for = float(s.get("jammed_for", 0.0)) + dt
		if s.jammed_for >= 0.3:
			s.jammed_for = 0.0
			game.stop_brush()
			if not s.plan.is_empty():
				_begin_pass(game, s, y)
			else:
				s.pass = -1
				s.rest_until = game.elapsed() + 1.5
		return
	s.jammed_for = 0.0
	var dir := 1.0 if s.pass == 0 else -1.0
	var x := game.brush_anchor.x + dir * cfg.bot_brush_speed * dt
	var end: float = s.stop_short
	var done: bool = x >= w * 0.5 - end if s.pass == 0 else x <= w * 0.5 + end
	if done:
		game.stop_brush()
		if not s.plan.is_empty():
			_begin_pass(game, s, y)
		else:
			s.pass = -1
			s.rest_until = game.elapsed() + 1.5
		return
	game.move_brush(Vector2(x, y))


static func _begin_pass(game: SmeltingMinigame, s: Dictionary, y: float) -> void:
	s.pass = s.plan.pop_front()
	var half := game.cfg.brush_width * 0.5
	if not game.start_brush(Vector2(half if s.pass == 0 else game.firebox.width - half, y)):
		s.pass = -1


## A person playing: sees the thermometer late and slightly wrong, aims at the ideal without
## allowing for the stroke under way or the draught, does chores when noticed, drops coal
## roughly where it evens the fire, brushes once the ash is thick.
static func typical(seed: int = 7) -> Callable:
	var s := TypicalState.new()
	s.rng.seed = seed
	return func(game: SmeltingMinigame, dt: float) -> void: s.act(game, dt)


class TypicalState:
	extends RefCounted

	var rng := RandomNumberGenerator.new()
	var history: Array[Vector2] = []    # (minigame time, temperature)
	var error: float = 0.0
	var next_look: float = 0.0
	var coal_noticed: float = -1.0
	var ash_noticed: float = -1.0
	var drop_error: float = 0.0
	var aim_tolerance: float = 1.0
	var chores := {"pass": -1, "plan": [], "blocked_for": 0.0, "rest_until": 0.0, "stop_short": 14.0}

	func act(game: SmeltingMinigame, dt: float) -> void:
		if not game.running:
			return
		var cfg := game.cfg
		var now := game.elapsed()
		history.append(Vector2(now, game.temperature))
		while history.size() > 2 and history[1].x <= now - cfg.bot_reaction_seconds:
			history.pop_front()
		if now >= next_look:
			error = rng.randf_range(-cfg.bot_reading_error, cfg.bot_reading_error)
			next_look = now + cfg.bot_reading_interval
		var seen := history[0].y + error
		var busy := game.scooping or not game.shovel_load.is_empty() or game.brushing

		# Pump when the reading looks below the ideal (not while the hands are on a chore).
		if not busy and game.stroke_left <= 0.0 and seen < game.ideal - 4.0:
			game.pump()

		# Coal when the fuel looks low, a moment after noticing.
		if game.shovel_load.is_empty() and not game.scooping:
			if game.fuel < cfg.full_fire_lumps + 0.3 and not game.brushing:
				if coal_noticed < 0.0:
					coal_noticed = now
					drop_error = rng.randf_range(-cfg.bot_drop_error, cfg.bot_drop_error)
					aim_tolerance = maxf(0.05, rng.randf() * cfg.bot_shovel_aim_error)
				elif now - coal_noticed >= cfg.bot_chore_delay:
					SmeltingBots._coal_chore(game, chores, false, drop_error, aim_tolerance)
					coal_noticed = -1.0
		else:
			SmeltingBots._coal_chore(game, chores, false, drop_error, aim_tolerance)

		# Ash once it is thick, or a lopsided fire, a moment after noticing.
		if chores.pass < 0 and not busy:
			if game.ash >= cfg.bot_brush_at_ash or game.lopsided():
				if ash_noticed < 0.0:
					ash_noticed = now
				elif now - ash_noticed >= cfg.bot_chore_delay:
					SmeltingBots._brush_chore(game, chores, dt, 0.0, 1.0)
					ash_noticed = -1.0
		elif chores.pass >= 0:
			SmeltingBots._brush_chore(game, chores, dt, 0.0, 1.0)
