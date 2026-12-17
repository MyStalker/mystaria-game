class_name PressingBots
## Scripted players for the powder pressing minigame, for tests and tuning. Each is a Callable for
## CraftBench.play(): player.call(game, dt). They act only through the minigame's public actions
## (pick_ore, drop_ore, start_charge, aim, release_strike, start_brush, move_brush, stop_brush,
## compress, take_out), exactly like a person with the mouse, Shift and Space.
##
##   perfect        loads the lumps evenly across the die, strikes the biggest lump dead centre
##                  with a full charge until none are left, screeds the powder at the level (following
##                  the brush's bob, moving the pointer: the brush moves only with the hand), lifts
##                  the brush back over the powder between touch-up strokes, presses, and repeats
##                  until it is flat
##   typical()      a person: aims a little off and sometimes lets go before the hammer is fully
##                  back (a weaker blow), misses small pieces until the
##                  press shows them, holds the brush a little off the level, reacts late, and is
##                  happy with "even enough" (error sizes in pressing.tres)
##   no_crush       loads the ore and presses it as it is: lumps everywhere (F)
##   no_brush       crushes everything but never spreads the powder
##   dawdler        loads the ore and waits: the step times out (F)


static func perfect(game: PressingMinigame, dt: float) -> void:
	_play(game, dt, _state(game, 0, {}))


static func typical(seed: int) -> Callable:
	var s := {}
	return func(game: PressingMinigame, dt: float) -> void:
		_play(game, dt, _state(game, seed, s))


static func no_crush(game: PressingMinigame, _dt: float) -> void:
	if not game.running or game.pressing():
		return
	if _load(game, _state(game, 0, {}), 0.0):
		return
	if not game.settled():
		return
	if game.presses == 0:
		game.compress()
	elif game.press_fresh:
		game.take_out()


static func no_brush(game: PressingMinigame, _dt: float) -> void:
	if not game.running or game.pressing():
		return
	var s := _state(game, 0, {})
	if _load(game, s, 0.0):
		return
	if not game.settled() and not game.hammer.busy():
		return
	if _crush(game, s, 0.0, 0.0, 0.0):
		return
	if not game.settled():
		return
	if game.presses == 0 or not game.press_fresh:
		game.compress()
	else:
		game.take_out()


static func dawdler(game: PressingMinigame, _dt: float) -> void:
	if game.running:
		_load(game, _state(game, 0, {}), 0.0)


# --- Internals ----------------------------------------------------------------------------------

## Bot memory, kept on the minigame. `seed` 0 is the perfect player; anything else is a typical
## player seeded with it (errors drawn from its own generator).
static func _state(game: PressingMinigame, seed: int, holder: Dictionary) -> Dictionary:
	if holder.has("s") and holder.s.game == game.get_instance_id():
		return holder.s
	if seed == 0 and game.has_meta(&"bot"):
		return game.get_meta(&"bot")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var s := {"game": game.get_instance_id(), "typical": seed != 0, "rng": rng, "drops": 0,
		"wait": 0.0, "release_at": 1.0, "target": null, "passes": 0,
		"phase": &"crush", "dir": 1.0, "line_err": 0.0, "ignore_small": seed != 0}
	if seed == 0:
		game.set_meta(&"bot", s)
	else:
		holder["s"] = s
	return s


static func _play(game: PressingMinigame, dt: float, s: Dictionary) -> void:
	if not game.running or game.pressing():
		return
	var cfg := game.cfg
	var typical: bool = s.typical
	var rng: RandomNumberGenerator = s.rng
	if s.wait > 0.0:
		s.wait -= dt
		return
	var react := cfg.bot_reaction_seconds if typical else 0.0
	if _load(game, s, cfg.bot_aim_error if typical else 0.0):
		s.wait = react * 0.5
		return
	# Crushing (between leveling passes too, if a press showed lumps).
	var min_size := 0.12 if s.ignore_small else 0.0
	if game.brushing and _lumps_left(game, min_size) and s.phase != &"level":
		game.stop_brush()
	if not game.brushing and _crush(game, s, cfg.bot_aim_error if typical else 0.0,
			cfg.bot_timing_error if typical else 0.0, min_size):
		return
	if game.hammer.busy():
		return
	if not game.brushing and not game.settled():
		return
	match s.phase:
		&"crush":
			s.phase = &"level"
			_begin_pass(game, s, rng, typical)
		&"level":
			if _level(game, s, dt):
				# The perfect player can see the surface is not flat yet and sweeps again before
				# pressing, unless the last sweep changed nothing (a touch-up that cannot do better).
				var ev_now: float = game.tray.report().evenness
				if not typical and s.passes < 14 and ev_now < 0.995:
					# The two full sweeps always lead on to touch-ups, even if the second sweep
					# did not help: the brush moves only with the hand, so a full sweep can carry
					# only so much and the touch-ups do the rest.
					if ev_now > float(s.get("last_even", -1.0)) + 0.0005 or s.passes <= 2:
						s.last_even = maxf(ev_now, float(s.get("last_even", -1.0)))
						_begin_pass(game, s, rng, typical)
						return
					s.stalled = true
				s.phase = &"press"
				s.wait = react
		&"press":
			if game.compress():
				s.phase = &"judge"
		&"judge":
			if not game.press_fresh:
				s.phase = &"press"
				return
			var ev: float = game.last_press.evenness
			var want := cfg.bot_accept_evenness if typical else 0.99
			var most := cfg.bot_max_passes if typical else 14
			# A press that shows lumps sends a person back to the hammer for the small ones too.
			if game.last_press.coarse > 0.0005:
				s.ignore_small = false
				s.phase = &"crush"
				s.wait = react
				return
			if ev >= want or s.passes >= most or s.get("stalled", false):
				game.take_out()
				return
			s.phase = &"level"
			s.wait = react
			_begin_pass(game, s, rng, typical)


## Tips the lumps in evenly across the die. True while still loading.
static func _load(game: PressingMinigame, s: Dictionary, aim_error: float) -> bool:
	if game.bin.is_empty() and game.in_hand <= 0.0:
		return false
	if game.in_hand <= 0.0:
		game.pick_ore()
		return true
	var n := maxi(game.lumps_total, 1)
	var x := game.tray.width * (float(s.drops) + 0.5) / n
	if aim_error > 0.0:
		x += (s.rng as RandomNumberGenerator).randfn(0.0, aim_error)
	if game.drop_ore(x):
		s.drops += 1
	return true


static func _lumps_left(game: PressingMinigame, min_size: float) -> bool:
	for p in game.tray.pieces:
		if p.fuel >= min_size:
			return true
	return false


## Strikes the biggest lump. True while there is crushing to do.
static func _crush(game: PressingMinigame, s: Dictionary, aim_error: float, timing_error: float, min_size: float) -> bool:
	var rng: RandomNumberGenerator = s.rng
	if game.hammer.swinging:
		return true
	if game.hammer.charging:
		var target = s.target
		if target != null and game.tray.pieces.has(target):
			var follow: float = game.cfg.bot_sway_follow if s.typical else 1.0
			game.aim((target as SmeltingFirebox.Piece).pos + s.aim_off - game.drift_offset() * follow)
		if game.hammer.charge >= s.release_at - 0.0001:
			game.release_strike()
			s.wait = 0.0 if aim_error <= 0.0 else game.cfg.bot_reaction_seconds * 0.4
		return true
	var best: SmeltingFirebox.Piece = null
	for p in game.tray.pieces:
		if p.fuel >= min_size and (best == null or p.fuel > best.fuel):
			best = p
	if best == null:
		return false
	# Wait for it to land before swinging at it.
	if best.vel.length() > 2.0 or not best.on_floor:
		return true
	s.target = best
	s.aim_off = Vector2(rng.randfn(0.0, aim_error), rng.randfn(0.0, aim_error) * 0.5) if aim_error > 0.0 else Vector2.ZERO
	# No overcharge: the perfect player holds to full; a person sometimes lets go a little early.
	s.release_at = clampf(1.0 - absf(rng.randfn(0.0, timing_error)), 0.4, 1.0) if timing_error > 0.0 else 1.0
	game.start_charge(best.pos + s.aim_off)
	return true


static func _begin_pass(game: PressingMinigame, s: Dictionary, rng: RandomNumberGenerator, typical: bool) -> void:
	s.passes += 1
	s.line_err = rng.randfn(0.0, game.cfg.bot_level_error) if typical else 0.0
	var w := game.tray.width
	var half := game.cfg.brush_width * 0.5
	# Alternate the sweep direction each pass: across the die and back.
	var a := half if s.passes % 2 == 1 else w - half
	var b := w - half if s.passes % 2 == 1 else half
	s.plan = [[a, b], [b, a]]
	if not typical and s.passes > 2:
		var touch := _touch_up(game)
		if not touch.is_empty():
			# The brush moves only with the hand, so carrying a big excess takes several strokes:
			# push it along, lift the brush back over the powder, and push again.
			s.plan = []
			for k in 3:
				s.plan.append(touch)
				s.plan.append([touch[1], touch[0], true])
	s.started = false


## The perfect player's touch-up: from the highest column to the nearest hole, so the excess is
## carried straight into it. [from x, to x], or [] if nothing is out.
static func _touch_up(game: PressingMinigame) -> Array:
	var tray := game.tray
	var rep := tray.report()
	var dev: PackedFloat32Array = rep.deviations
	var tol := game.cfg.even_tolerance_grains
	var hi := -1
	for i in dev.size():
		if dev[i] > tol and (hi < 0 or dev[i] > dev[hi]):
			hi = i
	var lo := -1
	for i in dev.size():
		if dev[i] < -tol and (lo < 0 or absi(i - hi) < absi(lo - hi) or hi < 0 and dev[i] < dev[lo]):
			lo = i
	if hi < 0 and lo < 0:
		return []
	var cw := tray.column_width()
	var half := game.cfg.brush_width * 0.5
	var w := tray.width
	if hi < 0:
		# Only a hole: bring powder from whichever side has more.
		hi = 0 if lo > dev.size() / 2 else dev.size() - 1
	if lo < 0:
		# Only a bump: spread it towards the middle.
		lo = dev.size() / 2
	var dir := 1.0 if lo > hi else -1.0
	var from := clampf((hi + 0.5) * cw - dir * (half + cw), half, w - half)
	var to := clampf((lo + 0.5) * cw + dir * (half + game.brush_reach * 0.5), half, w - half)
	return [from, to]


## Brushes along the legs of the plan with the head's bottom held at the level (and, for the
## perfect player, following the brush's visible bob). The brush moves only with the hand, so the
## bot moves the pointer along each leg at bot_brush_speed. A leg [from, to, true] is a return with
## the brush lifted clear of the powder. True when the plan is done.
static func _level(game: PressingMinigame, s: Dictionary, dt: float) -> bool:
	var cfg := game.cfg
	var tray := game.tray
	var gh := tray.cfg.grain_height
	var line: float = tray.height - (tray.mean_grains() + 0.5 + s.line_err) * gh
	var follow: float = 0.0 if s.typical else game.bob_offset(game.elapsed() + dt)
	var y: float = line - cfg.brush_height * 0.5 - follow
	var cur: Array = s.plan[mini(int(s.get("leg", 0)) if s.started else 0, s.plan.size() - 1)]
	if cur.size() > 2 and cur[2]:
		var top := 0
		for col in tray.columns:
			top = maxi(top, col.size())
		y = maxf(tray.height - (top + 2) * gh - cfg.brush_height * 0.5 - absf(follow) - cfg.brush_bob_max, cfg.brush_height * 0.5)
	if not s.started:
		var leg: Array = s.plan[0]
		if not game.start_brush(Vector2(leg[0], y)):
			return false
		s.started = true
		s.leg = 0
		s.x = leg[0]
		s.dir = signf(leg[1] - leg[0]) if leg[1] != leg[0] else 1.0
		game.move_brush(Vector2(s.x + s.dir, y))
		return false
	var leg: Array = s.plan[s.leg]
	s.x += s.dir * cfg.bot_brush_speed * dt
	if (s.dir > 0.0 and s.x >= leg[1]) or (s.dir < 0.0 and s.x <= leg[1]):
		s.x = leg[1]
		s.leg += 1
		if s.leg >= s.plan.size():
			game.stop_brush()
			return true
		var next: Array = s.plan[s.leg]
		s.x = next[0]
		s.dir = signf(next[1] - next[0]) if next[1] != next[0] else 1.0
	game.move_brush(Vector2(s.x, y))
	return false
