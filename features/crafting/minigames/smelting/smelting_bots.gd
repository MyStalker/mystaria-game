class_name SmeltingBots
## Scripted players for the smelting minigame, for tests and tuning (design section 17). Each is a
## Callable for CraftBench.play(): player.call(game, dt). They act only through the minigame's
## public actions (pump, move_shovel, start_scooping, stop_scooping, tip, start_brush, move_brush,
## stop_brush, start_hammer, aim_hammer, release_hammer), exactly like a person would with the mouse and Space. They carry the
## shovel calmly (accelerating and stopping gently), so they do not spill coal.
##
##   perfect        holds the heat on the ideal temperature, counters the draught, carries a full
##                  shovel over in good time and tips it where it evens the fire, brushes the ash
##                  off the floor from both walls in to the middle, breaks lumps that stop the
##                  brush with fully wound-back hammer blows
##   typical()      a person: reads the thermometer late and a little wrong, does chores when
##                  they notice them, carries the shovel a little quicker, tips coal roughly,
##                  brushes later, lets the hammer go early now and then (error sizes in
##                  smelting.tres)
##   burner         pumps without stopping: the charge burns
##   no_brush       perfect heat and coal but never brushes: fine for one billet, choked in bulk
##   coal_forgetter perfect heat but never adds coal: the fire dies
##   dawdler        keeps the furnace just below the band: the step times out
##   piler          perfect heat, but always drops the coal against the left wall: the crucible
##                  cracks


## Blows a scripted player tries on one lump before leaving it (it has rolled under other coal).
const BOT_HAMMER_MAX_BLOWS := 8


static func perfect(game: SmeltingMinigame, dt: float) -> void:
	if not game.running:
		return
	var s := _state(game)
	_coal_chore(game, s, dt, true, 0.0)
	_brush_chore(game, s, dt, 0.5, 0.25)
	_perfect_pump(game)


## Perfect heat and coal, but never brushes: fine for a small charge, choked by ash in bulk.
static func no_brush(game: SmeltingMinigame, dt: float) -> void:
	if not game.running:
		return
	_coal_chore(game, _state(game), dt, true, 0.0)
	_perfect_pump(game)


static func coal_forgetter(game: SmeltingMinigame, _dt: float) -> void:
	if not game.running:
		return
	_perfect_pump(game)


static func burner(game: SmeltingMinigame, _dt: float) -> void:
	if game.running:
		game.pump()


static func dawdler(game: SmeltingMinigame, dt: float) -> void:
	if not game.running:
		return
	_coal_chore(game, _state(game), dt, true, 0.0)
	if game.stroke_left <= 0.0 and game.temperature < game.band_min - 40.0:
		game.pump()


static func piler(game: SmeltingMinigame, dt: float) -> void:
	if not game.running:
		return
	_coal_chore(game, _state(game), dt, false, 0.0, 4.0, 1.0, 2.0)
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
		game.set_meta(&"bot", {"pass": -1, "plan": [], "blocked_for": 0.0, "rest_until": 0.0, "stop_short": 14.0, "coal": "idle"})
	return game.get_meta(&"bot")


## Coal: when the bed runs low, carry the shovel down to the pile, scoop it full, lift it straight
## up, carry it across over the bed and tip it out where it evens the fire. Every move is calm
## (SmeltingConfig.bot_carry_speed and bot_carry_accel, times `haste`), the way a person carries a
## full shovel, so no coal is spilled. `need_at` is the fuel (lumps above full_fire_lumps) at
## which they go for coal; with `wait_for_heat` they hold the full shovel over the bed until the
## furnace can take the chill. `drop_error` (firebox units) is how far off a person tips it.
static func _coal_chore(game: SmeltingMinigame, s: Dictionary, dt: float, wait_for_heat: bool,
		drop_error: float, need_at: float = 0.8, haste: float = 1.0, target_x: float = NAN) -> void:
	var cfg := game.cfg
	var sh := game.shovel
	var speed := cfg.bot_carry_speed * haste
	var accel := cfg.bot_carry_accel * haste
	var lift_y := cfg.bot_carry_y
	var pile := sh.pile_rect
	var pile_pt := Vector2(pile.get_center().x, pile.position.y + 4.0)
	var w := game.firebox.width
	var phase: String = s.get("coal", "idle")
	if phase == "idle":
		if game.brushing or s.get("pass", -1) >= 0:
			return
		if not sh.is_empty():
			phase = "up"
			s.wp = [Vector2(sh.pos.x, lift_y)]
		elif game.fuel < cfg.full_fire_lumps + need_at:
			phase = "down"
			s.wp = [Vector2(pile_pt.x, lift_y), pile_pt]
		else:
			return
		s.coal = phase
	if phase == "pour":
		_carry(game, s, sh.target, dt, speed, accel)
		if not sh.tipping():
			s.coal = "idle" if sh.is_empty() else "up"
			s.wp = [Vector2(sh.pos.x, lift_y)]
		return
	if phase == "scoop":
		_carry(game, s, pile_pt, dt, speed, accel)
		if not game.scooping:
			if sh.is_empty():
				s.coal = "idle"
			else:
				s.coal = "up"
				s.wp = [Vector2(sh.pos.x, lift_y)]
		return
	var wp: Array = s.wp
	if wp.is_empty() or not _carry(game, s, wp[0], dt, speed, accel):
		return
	wp.pop_front()
	if not wp.is_empty():
		return
	match phase:
		"down":
			if game.start_scooping():
				s.coal = "scoop"
			else:
				s.coal = "idle"
		"up":
			# Over the bed: aim the pour where it evens the fire.
			var aim := target_x
			if is_nan(aim):
				aim = clampf(w * 0.5 - game.balance * w * 0.4 + drop_error, 8.0, w - 8.0)
			s.coal = "cross"
			s.wp = [Vector2(aim - (sh.pour_x() - sh.pos.x), lift_y)]
		"cross":
			if wait_for_heat and not (game.fuel < cfg.full_fire_lumps + 0.5 \
					and (game.temperature >= game.ideal - 4.0 or game.fuel < cfg.full_fire_lumps)):
				s.wp = [sh.target]   # hold it there until the bed needs it and the furnace can take the chill
				return
			if game.tip():
				s.coal = "pour"
			else:
				# The bed is full there: try the middle.
				s.coal = "cross"
				s.wp = [Vector2(w * 0.5 - (sh.pour_x() - sh.pos.x) + float(s.get("retry", 0)) * 9.0, lift_y)]
				s.retry = int(s.get("retry", 0)) + 1


## Moves the hand (the mouse) towards `dest` the way a person carries a shovel: speeding up and
## slowing down at `accel`, no faster than `speed`. True once the blade itself is there and still.
static func _carry(game: SmeltingMinigame, s: Dictionary, dest: Vector2, dt: float, speed: float, accel: float) -> bool:
	var sh := game.shovel
	if not s.has("hand"):
		s.hand = sh.target
		s.hand_v = Vector2.ZERO
	var hand: Vector2 = s.hand
	var hv: Vector2 = s.hand_v
	var to := dest - hand
	var dist := to.length()
	var want := Vector2.ZERO
	if dist > 0.01:
		want = to / dist * minf(speed, sqrt(2.0 * accel * dist))
	var dv := want - hv
	if dv.length() > accel * dt:
		dv = dv.normalized() * accel * dt
	hv += dv
	hand += hv * dt
	if (dest - hand).length() < 0.25 and hv.length() <= accel * dt * 2.0:
		hand = dest
		hv = Vector2.ZERO
	s.hand = hand
	s.hand_v = hv
	game.move_shovel(hand)
	return hand == dest and sh.pos.distance_to(sh.target) < 1.5 and sh.vel.length() < 10.0


## Ash and balance: once `at_ash` has built up, brush the floor from the left wall towards the
## middle, then from the right wall towards the middle, stopping short of it so the coal the
## brush shoves along stays on its own side. When the fire is lopsided, brush only from the
## heavy side's wall to the middle. Any lump that
## stops the brush for `hammer_after` seconds gets broken with the hammer (_hammer_chore), then
## the pass carries on from where it stopped.
static func _brush_chore(game: SmeltingMinigame, s: Dictionary, dt: float, at_ash: float, hammer_after: float) -> void:
	var cfg := game.cfg
	var box := game.firebox
	var w := box.width
	var y := box.height - cfg.brush_height * 0.5
	if s.pass < 0:
		if game.elapsed() < s.rest_until or not game.shovel.is_empty() or game.scooping \
				or s.get("coal", "idle") != "idle":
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
	if s.has("hammer_on"):
		_hammer_chore(game, s, y)
		return
	if not game.brushing:
		s.pass = -1
		return
	# Stopped by a heavy lump: put the brush down, take up the hammer and break it.
	if box.brush_blocked and game.brush_down():
		s.blocked_for += dt
		if s.blocked_for >= hammer_after and box.brush_blocker != null:
			s.blocked_for = 0.0
			s.hammer_on = box.brush_blocker
			s.hammer_blows = 0
			s.resume_x = game.brush_anchor.x
			game.stop_brush()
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


## Breaks the lump in s.hammer_on with hammer blows until the brush can shove what is left: wind
## the hammer fully back over it (or, for a typical player, nearly: s.rng lets go up to
## bot_hammer_early early), let go, wait for the blow to land, again if it still holds. Then the
## brush goes back down where it stopped and the pass carries on. Gives up after
## bot_hammer_max_blows (the lump has rolled out of reach under other coal).
static func _hammer_chore(game: SmeltingMinigame, s: Dictionary, y: float) -> void:
	var h := game.hammer
	var lump: SmeltingFirebox.Piece = s.hammer_on
	if h.swinging:
		return
	if h.charging:
		if game.firebox.pieces.has(lump):
			game.aim_hammer(lump.pos)
		if h.charge >= float(s.get("release_at", 1.0)) - 0.0001:
			if not game.release_hammer().is_empty():
				s.hammer_blows = int(s.hammer_blows) + 1
		return
	var box := game.firebox
	var done := not box.pieces.has(lump) or lump.fuel <= game.cfg.brush_push_max_fuel or not box.breakable(lump)
	if done or int(s.hammer_blows) >= BOT_HAMMER_MAX_BLOWS:
		s.erase("hammer_on")
		if not done:
			# It will not break where it lies: leave this pass.
			s.pass = -1
			s.rest_until = game.elapsed() + 1.5
			return
		if not game.start_brush(Vector2(float(s.resume_x), y)):
			s.pass = -1
		return
	var rng: RandomNumberGenerator = s.get("rng")
	s.release_at = 1.0 if rng == null else 1.0 - rng.randf() * game.cfg.bot_hammer_early
	if not game.start_hammer(lump.pos):
		s.erase("hammer_on")
		s.pass = -1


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
	var chores := {"pass": -1, "plan": [], "blocked_for": 0.0, "rest_until": 0.0, "stop_short": 14.0, "coal": "idle"}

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
		# Eyes on the mouse while scooping, tipping or brushing; carrying, they still pump.
		var busy := game.scooping or game.shovel.tipping() or game.brushing or game.hammer.busy()

		# Pump when the reading looks below the ideal (not while the eyes are on a chore).
		# A press in the last frame of a stroke is remembered and pumps exactly as the stroke ends,
		# so the pumping keeps the same rhythm at any game speed.
		if not busy and game.stroke_left <= dt and not game.pump_queued and seen < game.ideal - 4.0:
			game.pump()

		# Coal when the fuel looks low, a moment after noticing.
		var haste := cfg.bot_typical_carry_haste
		if chores.coal == "idle" and game.shovel.is_empty():
			if game.fuel < cfg.full_fire_lumps + cfg.bot_typical_coal_at and not game.brushing and chores.pass < 0:
				if coal_noticed < 0.0:
					coal_noticed = now
					drop_error = rng.randf_range(-cfg.bot_drop_error, cfg.bot_drop_error)
				elif now - coal_noticed >= cfg.bot_chore_delay:
					SmeltingBots._coal_chore(game, chores, dt, false, drop_error, INF, haste)
					coal_noticed = -1.0
		else:
			SmeltingBots._coal_chore(game, chores, dt, false, drop_error, INF, haste)

		# Ash once it is thick, or a lopsided fire, a moment after noticing.
		chores.rng = rng
		if chores.pass < 0 and not busy and chores.coal == "idle" and game.shovel.is_empty():
			if game.ash >= cfg.bot_brush_at_ash or game.lopsided():
				if ash_noticed < 0.0:
					ash_noticed = now
				elif now - ash_noticed >= cfg.bot_chore_delay:
					SmeltingBots._brush_chore(game, chores, dt, 0.0, 1.0)
					ash_noticed = -1.0
		elif chores.pass >= 0:
			SmeltingBots._brush_chore(game, chores, dt, 0.0, 1.0)
