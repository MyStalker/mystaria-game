class_name QuenchingBots
## Scripted players for the quenching minigame. Each is a small object; pass its `play` method
## to CraftBench.play() and keep the object in a variable while it plays:
##
##     var bot := QuenchingBots.Perfect.new()
##     var result := CraftBench.play(game, bot.play)
##
## They only call the minigame's public actions (grab, move_tongs, set_turn, tap_turn,
## set_scroll, finish) and read what is drawn on screen (the head's blocks and their hardness,
## the liquid level), like a person would.


## The shared way of playing: slide the right bucket over, grab the head, carry it above the
## liquid, dip the lowest parts that still need hardening, lift out when they reach the centre
## line, flip the head over and do the same for the other side, then finish. The settings below
## make it play perfectly, like a person, or with one named mistake.
class Driver:
	extends RefCounted
	var medium: StringName = &""
	## Seconds between seeing something and acting on it.
	var reaction: float = 0.0
	## How far from the balance point the head is grabbed, in world units (along the head).
	var grab_offset: float = 0.0
	## Hand unsteadiness up and down while dipping (world units, one standard deviation).
	var jitter_size: float = 0.0
	## Spread of the lift-out timing (seconds, one standard deviation).
	var release_spread: float = 0.0
	## Tilt allowed before tapping A or D to level the head, in degrees.
	var level_tolerance: float = 1.5
	## Seconds late the bot sees the tongs' bob when moving against it (0: cancels it exactly).
	var bob_lag: float = 0.0
	## Seconds the bot expects between moving the tongs up and the part leaving the liquid.
	var lift_lag: float = 0.12
	## Dip everything at once instead of one side at a time.
	var plunge: bool = false
	## Hardness (mean of the dipped parts) to lift out at. Negative: the target centre.
	var lift_at: float = -1.0
	## Lift when the softest dipped part reaches lift_at instead of the mean.
	var lift_on_min: bool = false
	## Never lift out (and so never finish).
	var never_lift: bool = false
	## Do not dip at all: finish at this time (seconds) instead.
	var air_only_until: float = -1.0
	## Wait until every part is colder than the material's quench temperature before grabbing.
	var wait_until_cold: bool = false
	## Seconds to wait before starting.
	var start_delay: float = 0.2

	var hand_rng := RandomNumberGenerator.new()
	var release_rng := RandomNumberGenerator.new()
	var state: StringName = &"start"
	var _wait_until: float = 0.0
	var _jitter: float = 0.0
	var _next_jitter: float = 0.0
	var _release_error: float = 0.0
	var _dips: int = 0
	var _dip_set: Array[int] = []
	var _still_since: float = 0.0
	var _last_level_check: float = -1.0
	var _dip_started: float = 0.0

	## The angle the head is held at for the next dip (radians). Only ever increases, so the
	## bot always turns with D.
	var angle: float = 0.0

	func desired_angle() -> float:
		return angle

	## Moves the tongs to `target`, moving against the tongs' bob as it looked bob_lag seconds ago.
	func _hold_at(g: QuenchingMinigame, target: Vector2, t: float, dt: float) -> void:
		g.move_tongs(target - g.drift_at(maxf(0.0, t + dt - bob_lag)))

	## A curved head (one whose rows are not each a single thickness, like the crescent pick head)
	## has no row-by-row way in: dip it whole and lift when its thickest part reaches the line.
	## Parts already in the green barely change while the thick ones catch up.
	var _whole_head_for_curved_heads: bool = false
	var _shape_checked: bool = false

	func _check_shape(g: QuenchingMinigame) -> void:
		_shape_checked = true
		var rows := {}
		var curved := false
		for i in g.block_count():
			var key := roundi(g.blk_local[i].y)
			if rows.has(key) and rows[key] != g.blk_thick[i]:
				curved = true
				break
			rows[key] = g.blk_thick[i]
		if not curved:
			return
		if _whole_head_for_curved_heads and not plunge:
			plunge = true
			lift_on_min = true
		if plunge:
			angle = _flattest_angle(g)

	## The angle (in 5 degree steps) at which the head stands least tall, so all of it fits under
	## the liquid at once: for the crescent pick head, its arc held flat.
	func _flattest_angle(g: QuenchingMinigame) -> float:
		var best := 0.0
		var best_h := INF
		for step in 72:
			var a := deg_to_rad(step * 5.0)
			var lo := INF
			var hi := -INF
			for i in g.block_count():
				var y := g.block_from_grip(i, a).y
				lo = minf(lo, y)
				hi = maxf(hi, y)
			if hi - lo < best_h - 0.5:
				best_h = hi - lo
				best = a
		return best

	func play(g: QuenchingMinigame, dt: float) -> void:
		var t := g.elapsed()
		if not _shape_checked:
			_check_shape(g)
		if medium == &"":
			medium = g.recommended_medium()
		if t < _wait_until:
			return
		match state:
			&"start":
				if wait_until_cold:
					var hottest := 0.0
					for i in g.block_count():
						hottest = maxf(hottest, g.blk_temp[i])
					if hottest >= g._min_temperature():
						return
				if t >= start_delay:
					state = &"scroll"
			&"scroll":
				if _scroll_to(g, g.rail_offset_for(medium)):
					state = &"grab"
					_wait_until = t + reaction
			&"grab":
				var along := Vector2(grab_offset, 0.0).rotated(g.theta)
				if g.grab(g.balance_point() + along) or g.grab(g.balance_point()):
					state = &"carry"
			&"carry":
				var target := _carry_point(g)
				_hold_at(g, target, t, dt)
				if air_only_until >= 0.0:
					if t >= air_only_until:
						g.finish()
					return
				if _settled(g, target) and _levelled(g, t):
					_dip_set = _needy(g)
					if _dip_set.is_empty():
						_next_side(g, t)
					else:
						state = &"dip"
						_dip_started = t
						_dips += 1
						_release_error = release_rng.randfn(0.0, release_spread) if release_spread > 0.0 else 0.0
			&"dip":
				_levelled(g, t)
				if t >= _next_jitter:
					_jitter = hand_rng.randfn(0.0, jitter_size) if jitter_size > 0.0 else 0.0
					_next_jitter = t + 0.15
				var top := INF
				for i in _dip_set:
					top = minf(top, g.block_from_grip(i, desired_angle()).y - g.cfg.cell_size * 0.5)
				_hold_at(g, Vector2(_centre_x(g), g.level_y(medium) - top - 2.0 + _jitter), t, dt)
				if not never_lift and _ready_to_lift(g):
					state = &"lift"
			&"lift":
				_hold_at(g, _carry_point(g), t, dt)
				if g.submerged_count() == 0:
					_wait_until = t + reaction
					if plunge or _needy(g).is_empty() or _dips >= 2:
						_next_side(g, t)
					else:
						state = &"carry"
			&"flip":
				_hold_at(g, _carry_point(g, true), t, dt)
				if g.pivot.distance_to(_carry_point(g, true)) > 8.0 + g.sway_amplitude:
					return
				if g.theta_target < desired_angle() - deg_to_rad(g.cfg.turn_snap_degrees) * 0.5:
					g.set_turn(1)
				else:
					g.set_turn(0)
					state = &"carry"
					_wait_until = t + reaction

	## Picks the next way up to hold the head: level, an end down or upside down, whichever has
	## the thinnest parts left to dip at the bottom (they cool fastest). Finishes when none has.
	func _next_side(g: QuenchingMinigame, _t: float) -> void:
		if not plunge:
			var here := angle
			var best := -1.0
			var best_thick := 99
			for k in range(1, 4):
				angle = here + k * PI * 0.5
				var set := _needy(g)
				if set.is_empty():
					continue
				var thick: int = g.blk_thick[set[0]]
				if thick < best_thick:
					best_thick = thick
					best = angle
			angle = here
			if best >= 0.0:
				angle = best
				state = &"flip"
				_dips = 0
				return
		state = &"done"
		g.finish()

	## Slides the buckets until `target` offset; true once there and nearly still.
	func _scroll_to(g: QuenchingMinigame, target: float) -> bool:
		var err := target - g.rail_offset
		var v := g.rail_vel
		if absf(err) < 4.0 and absf(v) < 40.0:
			g.set_scroll(0)
			return true
		var brake := v * v / (2.0 * g.cfg.scroll_friction)
		if signf(v) == signf(err) and brake >= absf(err):
			g.set_scroll(0)
		else:
			g.set_scroll(int(signf(err)))
		return false

	## Above the bucket, with the lowest part a little clear of the liquid (and clear all round
	## while turning).
	func _carry_point(g: QuenchingMinigame, turning: bool = false) -> Vector2:
		var lowest := -INF
		for i in g.block_count():
			var r := g.block_from_grip(i, desired_angle())
			lowest = maxf(lowest, (r.length() if turning else r.y) + g.cfg.cell_size * 0.5)
		var y := minf(g.level_y(medium), QuenchingMinigame.RIM_Y) - 30.0 - lowest
		return Vector2(_centre_x(g), y)

	## Tongs x that puts the head (at the wanted angle) in the middle of the bucket.
	func _centre_x(g: QuenchingMinigame) -> float:
		var lo := INF
		var hi := -INF
		for i in g.block_count():
			var x := g.block_from_grip(i, desired_angle()).x
			lo = minf(lo, x)
			hi = maxf(hi, x)
		return QuenchingMinigame.BUCKET_HOME_X - (lo + hi) * 0.5

	func _settled(g: QuenchingMinigame, target: Vector2) -> bool:
		return g.pivot.distance_to(target) < 5.0 + g.sway_amplitude and g.pivot_vel.length() < 30.0 + 3.0 * g.sway_amplitude and absf(g.omega) < 0.08

	## Taps A or D when the head hangs more than level_tolerance off the angle wanted. True when level.
	func _levelled(g: QuenchingMinigame, t: float) -> bool:
		var off := rad_to_deg(g.theta - desired_angle())
		if t - _last_level_check > 0.1:
			_still_since = t
		_last_level_check = t
		if absf(off) <= level_tolerance:
			return true
		if absf(g.omega) > 0.1:
			_still_since = t
		elif t - _still_since >= maxf(reaction, 0.2):
			g.tap_turn(-1 if off > 0.0 else 1)
			_still_since = t
		return false

	## The lowest parts (at the wanted angle) that still need hardening, row by row from the bottom.
	func _needy(g: QuenchingMinigame) -> Array[int]:
		var rows := {}
		for i in g.block_count():
			var key := roundi(g.block_from_grip(i, desired_angle()).y / (g.cfg.cell_size * 0.5))
			if not rows.has(key):
				rows[key] = []
			rows[key].append(i)
		var keys := rows.keys()
		keys.sort()
		keys.reverse()
		var out: Array[int] = []
		var aim := _aim(g)
		var thickness := -1
		for k in keys:
			var all_needy := true
			for i in rows[k]:
				if plunge:
					continue
				if thickness < 0:
					thickness = g.blk_thick[i]
				# Only rows that harden at the same pace as the lowest one go in together.
				if not g.can_harden(i) or g.blk_hard[i] >= aim - 4.0 or g.blk_thick[i] != thickness:
					all_needy = false
			if not all_needy:
				break
			for i in rows[k]:
				out.append(i)
		return out

	func _aim(g: QuenchingMinigame) -> float:
		return lift_at if lift_at >= 0.0 else g.cfg.target_centre

	func _ready_to_lift(g: QuenchingMinigame) -> bool:
		var total := 0.0
		var lowest := INF
		var rate := 0.0
		var n := 0
		for i in _dip_set:
			if not g.can_harden(i):
				continue
			total += g.blk_hard[i]
			lowest = minf(lowest, g.blk_hard[i])
			rate += g.hardening_per_second(i)
			n += 1
		if n == 0:
			# Nothing left that can harden: hold it under a moment anyway, then give up.
			return g.submerged_count() > 0 and g.elapsed() - _dip_started > 2.0
		var h := lowest if lift_on_min else total / n
		return h + rate / n * (lift_lag + _release_error) >= _aim(g)


## Plays as well as possible: grabs the balance point, dips one side at a time in the Guide's
## medium and lifts out on the centre line.
class Perfect:
	extends Driver

	func _init(p_medium: StringName = &"") -> void:
		medium = p_medium
		_whole_head_for_curved_heads = true


## Plays like a person: takes a moment to react, grabs a little off the balance point, levels
## only when the tilt is plain to see, has an unsteady hand and lifts out a little early or
## late. Every error size is a setting in quenching.tres (the "Typical scripted player" group).
## Seeded, so a run repeats exactly.
class Typical:
	extends Driver
	var _seed: int = 1
	var _ready_cfg: bool = false

	func _init(seed_value: int = 1, p_medium: StringName = &"") -> void:
		_seed = seed_value
		medium = p_medium
		hand_rng.seed = seed_value * 3 + 1
		release_rng.seed = seed_value * 3 + 3
		_whole_head_for_curved_heads = true

	func play(g: QuenchingMinigame, dt: float) -> void:
		if not _ready_cfg:
			_ready_cfg = true
			var c := g.cfg
			var grab_rng := RandomNumberGenerator.new()
			grab_rng.seed = _seed * 3 + 2
			reaction = c.typical_reaction_seconds
			bob_lag = c.typical_reaction_seconds
			start_delay = 0.8
			grab_offset = clampf(grab_rng.randfn(0.0, c.typical_grab_error_cells), -4.0, 4.0) * c.cell_size
			jitter_size = c.typical_hand_jitter
			release_spread = c.typical_release_error_seconds
			level_tolerance = c.typical_level_tolerance_degrees
		super.play(g, dt)


## Deliberately bad players, one per F route in the design.
## &"crack": water, dunks the whole head and never lifts it out.
## &"early": oil, dunks the whole head and finishes at hardness 40 (too soft).
## &"late": oil, holds the whole head under until every part is over 96 (brittle).
## &"air": never dips it, finishes after 15 seconds (too soft).
## &"cold": waits until every part is below 800 degrees, then quenches in oil (too soft).
## &"idle": never does anything (timeout).
class Bad:
	extends Driver
	var mistake: StringName

	func _init(p_mistake: StringName) -> void:
		mistake = p_mistake
		match mistake:
			&"crack":
				medium = &"water"
				plunge = true
				never_lift = true
			&"early":
				medium = &"oil"
				plunge = true
				lift_at = 40.0
			&"late":
				medium = &"oil"
				plunge = true
				lift_at = 96.0
				lift_on_min = true
			&"air":
				medium = &"oil"
				air_only_until = 15.0
			&"cold":
				medium = &"oil"
				plunge = true
				wait_until_cold = true

	func play(g: QuenchingMinigame, dt: float) -> void:
		if mistake == &"idle":
			return
		super.play(g, dt)
