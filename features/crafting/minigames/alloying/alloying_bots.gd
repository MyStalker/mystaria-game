class_name AlloyingBots
## Scripted players for the alloying minigame, for tests and tuning. Each is a Callable for
## CraftBench.play(): player.call(game, dt). They act only through the minigame's public actions
## (move_shovel, start_scooping, stop_scooping, tip, tip_cup, set_hand, start_stir, stop_stir,
## finish), as a person does with the mouse and Space.
##
## Loading goes through the shovel and the measuring cups like a person (Dec 15 R4): carry the
## shovel to the ingredient's supply, scoop until the shovel holds what the cup still needs (at most
## a shovelful), carry it calmly over the cup and tip it in, again until the scale reads the
## ingredient's share of the fill line (from the recipe book), then tip the cup into the mixing
## bin; next ingredient. Grains that miss the cup go back to the supply and are scooped again. The
## carrying is smelting's (SmeltingBots._carry: speeding up and slowing down calmly, so nothing is
## spilled), straight from the supply to the point over the cup.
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
			var grain := float(cfg.cells_per_grain)
			for k in n:
				var share := first if k == 0 else (game.targets[k] / rest * (1.0 - first) if rest > 0.0 else 0.0)
				# The scale reads whole grains off the shovel: they stop at the nearest one.
				plan.append(roundf(cfg.fill_cells() * share / grain) * grain)
			stop_at = clampf(rng.randfn(cfg.bot_stop_evenness, cfg.bot_stop_evenness_spread), cfg.evenness_zero, 0.999)
		if wait > 0.0:
			wait -= dt
			return
		if AlloyingBots._load(game, plan, dt, game.shovel.cfg.bot_typical_carry_haste):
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
## in the air): ingredient by ingredient, shovelfuls into a cup until its scale reads what is still
## needed (at most a cupful), then that cup into the bin; repeat. `haste` scales the carrying pace
## (the typical player is a little quicker). True while there is still measuring, tipping or
## settling to do.
static func _load(game: AlloyingMinigame, plan: PackedFloat32Array, dt: float, haste: float = 1.0) -> bool:
	var s := _state(game)
	var sh := game.shovel
	var sc := sh.cfg
	var speed := sc.bot_carry_speed * haste
	var accel := sc.bot_carry_accel * haste
	if game.tipping >= 0:
		return true  # the cup tips until it is empty, then stops by itself
	if sh.tipping() or _falling(sh) > 0:
		# Hold still while it pours; once the blade is empty, head back for the next shovelful.
		if sh.is_empty() and s.has("next"):
			_carry(game, s, s.next, dt, speed, accel)
		else:
			_carry(game, s, sh.target, dt, speed, accel)
		return true
	var held := sh.load_kind()
	for k in plan.size():
		var need := plan[k] - game.cells_of(k)
		var cup := k % game.cup_kind.size()
		if game.cup_cells[cup] > 0 and game.cup_kind[cup] != k:
			cup = game.cup_for(k)
		if cup < 0:
			# Both cups hold something else: tip the first one in.
			game.tip_cup(0)
			return true
		var in_cup := float(game.cup_cells[cup]) if game.cup_kind[cup] == k else 0.0
		if need <= 0.5 and in_cup <= 0.0 and held != k:
			continue
		# A cup holds whole grains: as many as fit under its capacity.
		var cup_room := float(game.cfg.cup_capacity_cells() / game.cfg.cells_per_grain * game.cfg.cells_per_grain)
		var want := minf(need, cup_room)
		var on := game.shovel_cells() if held == k else 0.0
		if held >= 0 and held != k:
			# Something else on the blade (a person's slip): tip it back into its own supply.
			_pour_at(game, s, _supply_pour_point(game, held), dt, speed, accel)
			return true
		# Fill the shovel in the supply with what the cup still needs (at most a shovelful).
		var fill := minf(want - in_cup, game.shovel_capacity)
		var full := game.shovel_cells() >= game.shovel_capacity - game.cfg.cells_per_grain * 0.5
		if in_cup < want - 0.5 and on < fill - 0.5 and not full:
			if game.scooping:
				_carry(game, s, _supply_point(game, k), dt, speed, accel)
				if game.shovel_cells() >= fill - 0.5 or not game.scooping:
					game.stop_scooping()
				return true
			if _carry(game, s, _supply_point(game, k), dt, speed, accel):
				game.start_scooping(k)
			return true
		if game.scooping:
			game.stop_scooping()   # let go: the shovel holds what the cup needs
		if on > 0.0:
			s.next = _supply_point(game, k)
			_pour_at(game, s, _cup_pour_point(game, cup), dt, speed, accel)
			return true
		if in_cup > 0.0:
			game.tip_cup(cup)
			return true
	if game.scooping:
		game.stop_scooping()
	return not game.bed.falling.is_empty()


## Carries the shovel to `point` (where its pour lands right) and tips it out once it is there and
## still.
static func _pour_at(game: AlloyingMinigame, s: Dictionary, point: Vector2, dt: float, speed: float, accel: float) -> void:
	if _carry(game, s, point, dt, speed, accel):
		game.tip()


## Where to hold the blade to scoop from supply `k`: over its middle, down in the heap.
static func _supply_point(game: AlloyingMinigame, k: int) -> Vector2:
	var r := game.supply_box(k)
	return Vector2(r.get_center().x, r.position.y + r.size.y * 0.3)


## Where to hold the blade so a tip-out pours into the middle of cup `cup`: its pour line on the
## cup's middle, the blade's floor bot_pour_height over the rim.
static func _cup_pour_point(game: AlloyingMinigame, cup: int) -> Vector2:
	var r := game.cup_box(cup)
	var sh := game.shovel
	return Vector2(r.get_center().x - (sh.pour_x() - sh.pos.x), r.position.y - game.cfg.bot_pour_height)


## Where to hold the blade so a tip-out pours back into supply `k`.
static func _supply_pour_point(game: AlloyingMinigame, k: int) -> Vector2:
	var r := game.supply_box(k)
	var sh := game.shovel
	return Vector2(r.get_center().x - (sh.pour_x() - sh.pos.x), r.position.y - game.cfg.bot_pour_height)


## Moves the hand (the mouse) towards `dest` the way a person carries a shovel: speeding up and
## slowing down at `accel`, no faster than `speed` (smelting's scripted carry, SmeltingBots._carry,
## for this bench). True once the blade itself is there and still.
static func _carry(game: AlloyingMinigame, s: Dictionary, dest: Vector2, dt: float, speed: float, accel: float) -> bool:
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
	# (The blade may be held short of the hand, over the bin or a tub: it counts as there once it
	# has come to rest where the hand puts it.)
	return hand == dest and sh.pos.distance_to(sh.target) < 1.5 and sh.vel.length() < 10.0


## Grains in the air off the shovel.
static func _falling(sh: AlloyingShovel) -> int:
	var n := 0
	for p in sh.pieces:
		if not p.on_blade:
			n += 1
	return n


## The scripted hand's own state, kept on the minigame.
static func _state(game: AlloyingMinigame) -> Dictionary:
	if not game.has_meta(&"alloy_bot"):
		game.set_meta(&"alloy_bot", {})
	return game.get_meta(&"alloy_bot")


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
