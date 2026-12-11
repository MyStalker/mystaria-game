class_name CastingBots
## Scripted players for the casting minigame, used by tests and tuning
## (tests/unit/test_crafting_casting.gd). Each is called before every step as
## bot.play(game, dt) and acts only through the minigame's public actions, exactly as the keys
## and mouse do: aim(), set_flow_goal() (holding W or S until the flow gets there),
## stop_pouring(), finish().


## Plays as well as the rules allow. It pours into each mould's deepest cell (the sprue) first,
## just under that cell's safe flow, slowing as the metal there nears the brim. Once the body is
## full it moves to whichever part still has the most room (thin arms and tips that the metal
## cannot reach in time), stopping the stream before it crosses the mould face, and fills them at
## their own slower safe flow. It holds the stream on target against the visible sway (leading the
## tongs' lag) and stops so the last of the stream brings the mould exactly to full.
class Perfect:
	extends RefCounted
	## Share of the target cell's safe flow it pours at.
	var safe_share: float = 0.97
	## Pours at this flow regardless of the cell (tests use it for a careless pour); -1 = off.
	var fixed_flow: float = -1.0
	## Bench pixels to aim off the chosen cell (0 = dead centre). Tests use it for a deliberately
	## imperfect but repeatable player.
	var aim_offset: Vector2 = Vector2.ZERO
	var _index: int = 0
	var _cell: int = -1
	var _stopping: bool = false
	var _wait: float = 0.0
	## How much more metal than the room around the stream it lets flow while stopping, because the
	## metal spreads away meanwhile.
	var room_allowance: float = 12.0

	## Room left in a cell, as a share of its depth.
	static func room(m: CastingMinigame.Mould, c: int) -> float:
		return 1.0 - m.metal[c] / m.depth[c]

	## The next cell to pour into: the sprue while the body has room, else the cell with the most
	## room (the nearest of equals).
	func pick_cell(g: CastingMinigame, i: int) -> int:
		var m := g.moulds[i]
		# The body, while it has room. After that too, unless some part is still mostly empty
		# (metal levels out into parts that are already well on their way by itself).
		var emptiest := 0.0
		for c in m.cells:
			emptiest = maxf(emptiest, room(m, c))
		if room(m, m.sprue) > 0.08 or emptiest < 0.4:
			return m.sprue
		var from := m.cell_centre(_cell if _cell >= 0 else m.sprue, g.cfg.cell_px)
		var best := m.sprue
		var best_rank := -INF
		for c in m.cells:
			var rank := room(m, c) - m.cell_centre(c, g.cfg.cell_px).distance_to(from) * 0.0005
			if rank > best_rank:
				best_rank = rank
				best = c
		return best

	func target(g: CastingMinigame, i: int) -> Vector2:
		return g.moulds[i].cell_centre(_cell, g.cfg.cell_px) + aim_offset

	func play(g: CastingMinigame, dt: float) -> void:
		if not g.running:
			return
		if _index >= g.mould_count():
			g.stop_pouring()
			if g.flow() <= 0.0:
				g.finish()
			return
		var cfg := g.cfg
		var m := g.moulds[_index]
		if _stopping:
			if g.flow_level <= 0.0:
				_stopping = false
			else:
				CastingBots.lead_aim(g, target(g, _index), g.elapsed() + dt, 1.0)
				return
		# Done pouring this mould: wait for the metal to settle, then move on.
		if g.mould_volume(_index) + CastingBots.tail(g, _index) >= 1.0:
			if g.flow_level > 0.0:
				_stopping = true
				g.stop_pouring()
				return
			_wait += dt
			if g.mould_fill(_index) >= 1.0 - g.tolerance * 0.5 or _wait > 2.0:
				_index += 1
				_cell = -1
				_wait = 0.0
			return
		# Keep the current cell until it is nearly full (the sprue is always worth checking).
		if _cell < 0 or _cell == m.sprue or near_room(g, m, _cell) < 0.25:
			var next := pick_cell(g, _index)
			if _cell >= 0 and next != _cell and g.flow_level > 0.0:
				var gap := (m.cell_centre(next, cfg.cell_px) - m.cell_centre(_cell, cfg.cell_px)).length()
				if gap > cfg.cell_px * 1.5:
					# Too far to drag the stream across: stop first, then move.
					_stopping = true
					g.stop_pouring()
					return
			_cell = next
		var tgt := target(g, _index)
		var t := g.elapsed() + dt
		CastingBots.lead_aim(g, tgt, t, 1.0)
		var here := g.crucible_pos + g.sway_at(t)
		var off := (here - tgt).length()
		if fixed_flow >= 0.0:
			if off < 2.0 or g.flow_level > 0.0:
				g.set_flow_goal(fixed_flow)
			return
		var f := g.safe_flow_at(tgt) * safe_share
		if off > 2.0:
			f = minf(f, g.safe_flow_at(here) * safe_share)
			if g.flow_level <= 0.0:
				return
		# Never faster than it can stop before the room around the stream is used up (the metal
		# also runs off while it stops, hence the allowance).
		f = minf(f, sqrt(g.flow_ramp * near_room(g, m, _cell) * room_allowance / cfg.pour_rate))
		g.set_flow_goal(maxf(f, cfg.trickle_flow * 1.05) if near_room(g, m, _cell) > 0.25 else f)

	## Room (depth units) in a cell and, at half weight, its neighbours: what the stream there can
	## still pour before it spills.
	static func near_room(g: CastingMinigame, m: CastingMinigame.Mould, c: int) -> float:
		var total := maxf(0.0, m.depth[c] + g.cfg.meniscus * 0.5 - m.metal[c])
		var x := c % m.cols
		var y := c / m.cols
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if nx < 0 or ny < 0 or nx >= m.cols or ny >= m.rows:
				continue
			var o := m.index(nx, ny)
			if m.depth[o] > 0.0:
				total += 0.5 * maxf(0.0, m.depth[o] - m.metal[o])
		return total


## A capable human: reacts after a delay, aims with a wandering error, only partly steers against
## the sway, picks a fast-ish flow with some error (and does not adjust it for the cell under the
## stream), eases off near full and stops a little early or late. Error sizes come from the
## "Scripted typical player" settings in casting.tres.
class Typical:
	extends RefCounted
	var rng := RandomNumberGenerator.new()
	var _index: int = 0
	var _aim_error: Vector2 = Vector2.ZERO
	var _flow_error: float = 0.0
	var _let_go_at: float = -1.0
	var _stop_in: float = -1.0
	var _ease_in: float = -1.0
	var _eased: bool = false
	var _pour_in: float = -1.0
	var _wait: float = 0.0
	var _finish_in: float = -1.0
	var _stopping: bool = false

	func _init(seed_value: int = 1) -> void:
		rng.seed = seed_value

	func play(g: CastingMinigame, dt: float) -> void:
		if not g.running:
			return
		var cfg := g.cfg
		var e := cfg.bot_aim_error_px * sqrt(2.0 * dt / 0.8)
		_aim_error += (-_aim_error / 0.8) * dt + Vector2(rng.randfn(), rng.randfn()) * e
		_flow_error += (-_flow_error / 1.0) * dt + cfg.bot_flow_error * sqrt(2.0 * dt / 1.0) * rng.randfn()
		_flow_error = clampf(_flow_error, -2.0 * cfg.bot_flow_error, 2.0 * cfg.bot_flow_error)

		if _index >= g.mould_count():
			g.stop_pouring()
			if _finish_in < 0.0:
				_finish_in = cfg.bot_reaction_seconds
			_finish_in -= dt
			if _finish_in <= 0.0 and g.flow() <= 0.0:
				g.finish()
			return

		var tgt := g.sprue_pos(_index)
		var seen := g.sway_at(g.elapsed() - cfg.bot_reaction_seconds)
		g.aim(tgt - cfg.bot_sway_counter_share * seen + _aim_error)
		var vol := g.mould_volume(_index)
		var fast := 0.78
		var slow := cfg.safe_flow(1) + 0.05

		if _stopping:
			if g.flow_level <= 0.0:
				_stopping = false
			return
		if g.flow_level > 0.0 and _stop_in < 0.0:
			if not _eased and vol >= cfg.bot_ease_off_fill and _ease_in < 0.0:
				_ease_in = cfg.bot_reaction_seconds
			if _ease_in >= 0.0:
				_ease_in -= dt
				if _ease_in < 0.0:
					_eased = true
			g.set_flow_goal(clampf((slow if _eased else fast) + _flow_error, 0.05, 1.0))
			if vol >= _let_go_at:
				_stop_in = cfg.bot_reaction_seconds
			return
		if _stop_in >= 0.0:
			_stop_in -= dt
			if _stop_in < 0.0:
				g.stop_pouring()
				_stopping = true
			return
		if g.flow() > 0.0:
			return
		# Not pouring. Is this mould done (it sees the fill bar reach the band)?
		var fill := g.mould_fill(_index)
		if fill >= 1.0 - g.tolerance:
			_next()
			return
		if vol >= 0.97:
			# Wait a moment for the metal to spread; move on if it is close enough.
			_wait += dt
			if _wait > 1.0 and fill >= cfg.min_fill + 0.05:
				_next()
			if _wait < 1.0:
				return
		if (g.crucible_pos - tgt).length() > 8.0:
			_pour_in = -1.0
			return
		if _pour_in < 0.0:
			_pour_in = cfg.bot_reaction_seconds
		_pour_in -= dt
		if _pour_in > 0.0:
			return
		_pour_in = -1.0
		_wait = 0.0
		_eased = vol >= cfg.bot_ease_off_fill
		_ease_in = -1.0
		g.set_flow_goal(clampf((slow if _eased else fast) + _flow_error, 0.05, 1.0))
		# It stops when it thinks the rest of the stream (and its own reaction) will bring the
		# mould to full, give or take.
		var flow_at_end := slow
		var reaction := flow_at_end * cfg.pour_rate * cfg.bot_reaction_seconds / g.moulds[_index].capacity
		var ramp_tail := flow_at_end * flow_at_end / (2.0 * cfg.flow_ramp_best) * cfg.pour_rate / g.moulds[_index].capacity
		_let_go_at = 1.0 - reaction - ramp_tail + rng.randfn() * cfg.bot_stop_error

	func _next() -> void:
		_index += 1
		_wait = 0.0
		_pour_in = -1.0
		_stop_in = -1.0
		_eased = false


## Pours a trickle into the first mould and never moves on: the trickle chills the metal and it
## freezes with the mould far from full (F, froze).
class Trickler:
	extends RefCounted

	func play(g: CastingMinigame, _dt: float) -> void:
		g.aim(g.sprue_pos(0))
		if (g.crucible_pos - g.sprue_pos(0)).length() < 2.0:
			g.set_flow_goal(0.08)


## Pours at full flow onto the mould face between the moulds until the crucible is empty
## (F, ran out).
class Spiller:
	extends RefCounted

	func play(g: CastingMinigame, _dt: float) -> void:
		var a := g.moulds[0].rect(g.cfg.cell_px)
		var b := g.moulds[g.mould_count() - 1].rect(g.cfg.cell_px)
		g.aim(Vector2((a.end.x + b.position.x) * 0.5 if g.mould_count() > 1 else a.position.x - 40.0, a.get_center().y))
		g.set_flow_goal(1.0)


## Pours every mould fast (flow 0.8) onto its thinner rim instead of its thick middle: it finishes,
## but much of the metal splashes out over the mould face and precision suffers.
class Splasher:
	extends Perfect

	func _init() -> void:
		fixed_flow = 0.8

	func pick_cell(g: CastingMinigame, i: int) -> int:
		var m := g.moulds[i]
		# The shallowest cell nearest the sprue.
		var best := m.sprue
		var best_rank := INF
		var s := g.sprue_pos(i)
		for c in m.cells:
			var rank := m.depth[c] * 1000.0 + m.cell_centre(c, g.cfg.cell_px).distance_to(s)
			if rank < best_rank:
				best_rank = rank
				best = c
		return best


## Aims so that, after the tongs' lag, the stream lands on `target` despite the sway
## (`counter` = share of the sway steered against).
static func lead_aim(g: CastingMinigame, target: Vector2, t: float, counter: float) -> void:
	var desired := target - g.sway_at(t) * counter
	var slope := -(g.sway_at(t + 0.01) - g.sway_at(t - 0.01)) / 0.02 * counter
	g.aim(desired + slope / g.aim_follow)


## Metal (share of mould i) that still leaves the crucible while the flow ramps down to zero.
static func tail(g: CastingMinigame, i: int) -> float:
	var f := g.flow_level
	return f * f / (2.0 * g.flow_ramp) * g.cfg.pour_rate / maxf(g.moulds[i].capacity, 0.0001)
