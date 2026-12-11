class_name SmeltingBots
## Scripted players for the smelting minigame, for tests and tuning (design section 17). Each is a
## Callable for CraftBench.play(): player.call(game, dt). They act only through the minigame's
## public actions (pump, add_coal, scoop_ash), exactly like a person would.
##
##   perfect        holds the heat on the ideal temperature, counters the draught, tops up coal
##                  and clears ash at the best moments, scoops with the shovel dead centre
##   typical()      a person: reads the thermometer late and a little wrong, does chores when
##                  they notice them, aims the shovel roughly (error sizes in smelting.tres)
##   burner         pumps without stopping: the charge burns
##   coal_forgetter perfect heat but never adds coal: the fire dies
##   dawdler        keeps the furnace just below the band: the step times out


## The best play: pump so each stroke lands the heat on the ideal, allowing for the stroke
## already under way, heat loss and the draught's visible push.
static func perfect(game: SmeltingMinigame, _dt: float) -> void:
	if not game.running:
		return
	_perfect_chores(game, true)
	_perfect_pump(game)


static func coal_forgetter(game: SmeltingMinigame, _dt: float) -> void:
	if not game.running:
		return
	_perfect_chores(game, false)
	_perfect_pump(game)


static func burner(game: SmeltingMinigame, _dt: float) -> void:
	if game.running:
		game.pump()


static func dawdler(game: SmeltingMinigame, _dt: float) -> void:
	if not game.running:
		return
	if game.fuel < 1.5:
		game.add_coal()
	if game.ash >= 2.0:
		game.scoop_ash()
	if game.stroke_left <= 0.0 and game.temperature < game.band_min - 40.0:
		game.pump()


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


static func _perfect_chores(game: SmeltingMinigame, add_coal: bool) -> void:
	var cfg := game.cfg
	# Coal: top up when a whole lump fits and the furnace is warm enough to take the chill.
	if add_coal and game.fuel + 1.0 <= cfg.fuel_bed_max_lumps and game.fuel < cfg.full_fire_lumps + 0.4 \
			and game.temperature >= game.ideal - 4.0:
		game.add_coal()
	# Ash: clear it while the furnace is warm, with the shovel over the centre mark.
	if game.scoop_left <= 0.0 and game.ash >= game.scoop_amount * 0.9 and game.temperature >= game.ideal \
			and absf(game.shovel_offset()) <= 0.04:
		game.scoop_ash()


## A person playing: sees the thermometer late and slightly wrong, aims at the ideal without
## allowing for the stroke under way or the draught, does chores when noticed.
static func typical(seed: int = 7) -> Callable:
	var s := TypicalState.new()
	s.rng.seed = seed
	return func(game: SmeltingMinigame, _dt: float) -> void: s.act(game)


class TypicalState:
	extends RefCounted

	var rng := RandomNumberGenerator.new()
	var history: Array[Vector2] = []    # (minigame time, temperature)
	var error: float = 0.0
	var next_look: float = 0.0
	var coal_noticed: float = -1.0
	var ash_noticed: float = -1.0
	var aim_tolerance: float = -1.0
	var busy_until: float = -1.0

	func act(game: SmeltingMinigame) -> void:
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

		# Pump when the reading looks below the ideal (not while busy with a chore).
		if now >= busy_until and game.stroke_left <= 0.0 and seen < game.ideal - 4.0:
			game.pump()

		# Coal when the fuel looks low, a moment after noticing.
		if game.fuel < cfg.full_fire_lumps + 0.2 and game.fuel + 1.0 <= cfg.fuel_bed_max_lumps:
			if coal_noticed < 0.0:
				coal_noticed = now
			elif now - coal_noticed >= cfg.bot_chore_delay:
				busy_until = maxf(busy_until, now + cfg.bot_chore_seconds)
				if now - coal_noticed >= cfg.bot_chore_delay + cfg.bot_chore_seconds * 0.5:
					game.add_coal()
					coal_noticed = -1.0
		else:
			coal_noticed = -1.0

		# Ash when pumps feel weak, clicking the shovel roughly near the centre.
		if game.ash >= 2.0 and game.scoop_left <= 0.0:
			if ash_noticed < 0.0:
				ash_noticed = now
				aim_tolerance = maxf(0.05, rng.randf() * cfg.bot_shovel_aim_error)
			elif now - ash_noticed >= cfg.bot_chore_delay:
				busy_until = maxf(busy_until, now + cfg.bot_chore_seconds * 0.5)
				var off := absf(game.shovel_offset()) / maxf(game.shovel_swing, 0.001)
				if game.shovel_swing <= 0.0 or off <= aim_tolerance:
					game.scoop_ash()
					ash_noticed = -1.0
