class_name CastingBots
## Scripted players for the casting minigame, used by tests and tuning
## (tests/unit/test_crafting_casting.gd). Each is called before every step as
## bot.play(game, dt) and acts only through the minigame's public actions, exactly as the mouse
## does: aim(), set_tilt(), release(), finish().


## Plays as well as the rules allow: tracks the visible sway exactly (leading the tongs' lag),
## pours just under the top of the ideal flow band, and lets go at the moment that brings each
## mould to its line.
class Perfect:
	extends RefCounted
	## Flow it pours at, as a share of the way through the ideal band (0 = its bottom, 1 = its top).
	var band_position: float = 0.95
	## Bench pixels to aim off the centre of each mould (0 = dead centre). Tests use it to make a
	## deliberately imperfect but repeatable player.
	var aim_offset: float = 0.0
	var _index: int = 0

	func play(g: CastingMinigame, dt: float) -> void:
		if not g.running:
			return
		if _index >= g.mould_count():
			if g.flow() <= 0.0:
				g.finish()
			return
		var target := g.mould_x(_index) + aim_offset
		var t := g.elapsed() + dt
		# Lead the tongs: aim where the crucible must be so that, after its lag, the stream lands
		# in the middle of the mould despite the sway.
		var desired := target - g.sway_at(t)
		var slope := -(g.sway_at(t + 0.01) - g.sway_at(t - 0.01)) / 0.02
		g.aim(desired + slope / g.aim_follow)
		var off := absf(g.crucible_x + g.sway_at(t) - target)
		var cfg := g.cfg
		var flow_target := lerpf(cfg.ideal_flow_min, cfg.ideal_flow_max, band_position)
		if g.tilt_target > 0.0:
			if g.mould_fill(_index) + CastingBots.tail_after_release(g, dt) >= 1.0:
				g.release()
		elif g.flow() <= 0.0:
			if g.mould_fill(_index) + CastingBots.tail_after_release(g, dt) >= 1.0 - g.tolerance * 0.5:
				_index += 1
			elif off < 1.5:
				g.set_tilt(g.tilt_for_flow(flow_target))


## A capable human: reacts after a delay, aims with a wandering error, only partly steers
## against the sway, picks a flow near the middle of the band with some error, eases off near the
## line and lets go a little early or late. Error sizes come from the "Scripted typical player"
## settings in casting.tres.
class Typical:
	extends RefCounted
	var rng := RandomNumberGenerator.new()
	var _index: int = 0
	var _aim_error: float = 0.0
	var _flow_error: float = 0.0
	## Fill at which this pour will be let go (decided once per pour).
	var _let_go_at: float = -1.0
	## Minigame seconds until a decision already taken is carried out.
	var _release_in: float = -1.0
	var _tilt_in: float = -1.0
	var _ease_in: float = -1.0
	var _eased: bool = false
	var _finish_in: float = -1.0
	## The tail of metal it expects after letting go, learned on good tongs.
	var _learned_tail: float = -1.0

	func _init(seed_value: int = 1) -> void:
		rng.seed = seed_value

	func play(g: CastingMinigame, dt: float) -> void:
		if not g.running:
			return
		var cfg := g.cfg
		# Wandering errors (smooth, about a second to change).
		_aim_error += (-_aim_error / 0.8) * dt + cfg.bot_aim_error_px * sqrt(2.0 * dt / 0.8) * rng.randfn()
		_flow_error += (-_flow_error / 1.0) * dt + cfg.bot_flow_error * sqrt(2.0 * dt / 1.0) * rng.randfn()
		# It watches the flow gauge, so its drift never runs far past twice its usual size.
		_flow_error = clampf(_flow_error, -2.0 * cfg.bot_flow_error, 2.0 * cfg.bot_flow_error)
		if _learned_tail < 0.0:
			_learned_tail = CastingBots.tail_for(cfg, g.tilt_for_flow(lerpf(cfg.ideal_flow_min, cfg.ideal_flow_max, 0.15)), cfg.tilt_follow_best, dt)

		if _index >= g.mould_count():
			if _finish_in < 0.0:
				_finish_in = cfg.bot_reaction_seconds
			_finish_in -= dt
			if _finish_in <= 0.0 and g.flow() <= 0.0:
				g.finish()
			return

		var target := g.mould_x(_index)
		# It sees the sway a reaction time late and steers against only part of it.
		var seen_sway := g.sway_at(g.elapsed() - cfg.bot_reaction_seconds)
		g.aim(target - cfg.bot_sway_counter_share * seen_sway + _aim_error)
		var fill := g.mould_fill(_index)

		if g.tilt_target > 0.0:
			# The hand drifts a little while holding the drag; it keeps its flow near what it wants.
			if _release_in < 0.0 and _ease_in < 0.0:
				var want_now := cfg.ideal_flow_min + 0.08 if _eased else 0.58
				g.set_tilt(g.tilt_for_flow(clampf(want_now + _flow_error, 0.05, 1.0)))
			if _release_in < 0.0 and not _eased and fill >= cfg.bot_ease_off_fill and _ease_in < 0.0:
				_ease_in = cfg.bot_reaction_seconds
			if _ease_in >= 0.0:
				_ease_in -= dt
				if _ease_in < 0.0:
					_eased = true
					g.set_tilt(g.tilt_for_flow(clampf(cfg.ideal_flow_min + 0.08 + _flow_error * 0.5, 0.05, 1.0)))
			if _release_in < 0.0 and fill >= _let_go_at:
				_release_in = cfg.bot_reaction_seconds
			if _release_in >= 0.0:
				_release_in -= dt
				if _release_in < 0.0:
					g.release()
			return

		if g.flow() > 0.0:
			return
		# Upright and still. Is this mould done (it sees the band)?
		if fill >= 1.0 - g.tolerance:
			_index += 1
			_tilt_in = -1.0
			return
		var off := absf(g.crucible_x - target)
		if off > 8.0:
			_tilt_in = -1.0
			return
		if _tilt_in < 0.0:
			_tilt_in = cfg.bot_reaction_seconds
		_tilt_in -= dt
		if _tilt_in > 0.0:
			return
		_tilt_in = -1.0
		_eased = fill >= cfg.bot_ease_off_fill
		_ease_in = -1.0
		var want := 0.58 if not _eased else cfg.ideal_flow_min + 0.08
		g.set_tilt(g.tilt_for_flow(clampf(want + _flow_error, 0.05, 1.0)))
		# Let go when it thinks the rest of the stream will bring it to the line, give or take,
		# allowing for its own reaction time.
		var flow_at_end := cfg.ideal_flow_min + 0.08
		_let_go_at = 1.0 - _learned_tail - flow_at_end * cfg.pour_rate * cfg.bot_reaction_seconds + rng.randfn() * cfg.bot_stop_error


## Pours slowly over the first mould and never moves on: the trickle chills the metal and it
## freezes with the second mould empty (F, froze).
class Trickler:
	extends RefCounted

	func play(g: CastingMinigame, _dt: float) -> void:
		g.aim(g.mould_x(0))
		if absf(g.crucible_x - g.mould_x(0)) < 2.0:
			g.set_tilt(g.tilt_for_flow(0.12))


## Pours at full flow onto the bench between the moulds until the crucible is empty
## (F, ran out).
class Spiller:
	extends RefCounted

	func play(g: CastingMinigame, _dt: float) -> void:
		g.aim((g.mould_x(0) + g.mould_x(g.mould_count() - 1)) * 0.5)
		g.set_tilt(1.0)


## Pours every mould at flow 0.8, above the ideal band, then stops at the line: it finishes, but a
## fifth of the metal splashes out and precision suffers.
class Splasher:
	extends Perfect

	func _init() -> void:
		band_position = 4.0 / 3.0   # 0.4 + 0.3 x 4/3 = flow 0.8


## Metal (in moulds' worth) that still leaves the crucible after letting go now.
static func tail_after_release(g: CastingMinigame, dt: float) -> float:
	return tail_for(g.cfg, g.tilt, g.tilt_follow, dt)


## The same for a given tilt and tongs speed, stepping exactly as the minigame does.
static func tail_for(cfg: CastingConfig, start_tilt: float, follow: float, dt: float) -> float:
	if dt <= 0.0:
		return 0.0
	var t := start_tilt
	var decay := exp(-follow * dt)
	var total := 0.0
	for i in 2000:
		t *= decay
		if t <= cfg.pour_start_tilt:
			break
		total += (t - cfg.pour_start_tilt) / (1.0 - cfg.pour_start_tilt) * cfg.pour_rate * dt
	return total
