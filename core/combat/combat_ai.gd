class_name CombatAI
extends RefCounted
## Enemy turn decisions, kept apart from the rules. `next_step` looks at the encounter and returns
## one step; the caller performs it through the same Encounter API the player uses (so the AI can
## never act illegally) and asks again until it gets &"end".
##
## Profiles (EnemyDef.ai_profile, Milestone 2):
## - &"swarm" (runt, Horde): close in on the nearest able foe and spread around it, so several
##   runts build Pressure instead of queueing behind each other.
## - &"brawler" (miner, Kharak stats without the boss charge): close in on the nearest foe and hit
##   as hard as possible: move then Full Attack when that fits, otherwise Dash + Quick Attack.
## - &"skirmisher" (hunter): mobile ranged. Steps away from adjacent foes (paying the normal
##   disengage check), keeps at least `preferred_range_tiles`, shoots with a clear line, and moves
##   to a firing position when it has none.
## Incapacitated enemies (canon: they still act after their stunned turn, -4 to hit, half damage)
## do not move: they only attack a foe already in reach. This is an AI choice, not a rule.

const MAX_MOVES_PER_TURN := 3


static func next_step(enc: Encounter, c: Combatant) -> Dictionary:
	if c != enc.current() or not enc.active:
		return { "type": &"end" }
	var target := nearest_target(enc, c)
	if target == null:
		return { "type": &"end" }
	if c.state == Combatant.State.INCAPACITATED:
		var atk := _attack_if_possible(enc, c, target)
		return atk if not atk.is_empty() else { "type": &"end" }
	match c.ai_profile:
		&"skirmisher":
			return _skirmisher(enc, c, target)
		&"swarm":
			return _melee(enc, c, target, true)
		_:
			return _melee(enc, c, target, false)


# --- Melee (swarm / brawler) ----------------------------------------------------------------

static func _melee(enc: Encounter, c: Combatant, target: Combatant, spread: bool) -> Dictionary:
	if c.gap_to(target) <= c.reach:
		var atk := _attack_if_possible(enc, c, target)
		return atk if not atk.is_empty() else { "type": &"end" }
	if c.moves_this_turn >= MAX_MOVES_PER_TURN:
		return { "type": &"end" }
	var reach := enc.grid.reachable(c.cell, c.footprint, maxi(c.move_left(), 0), c)
	var best: Variant = _best_adjacent(enc, c, target, reach.cost, spread)
	if best != null:
		return { "type": &"move", "cell": best }
	# Cannot reach this turn on ordinary movement: Dash once (keeps a Quick Attack possible).
	if c.dash_level == 0 and c.actions_left >= 1:
		return { "type": &"dash" }
	return _walk_toward(enc, c, target, reach.cost)


# --- Ranged (skirmisher) --------------------------------------------------------------------

static func _skirmisher(enc: Encounter, c: Combatant, target: Combatant) -> Dictionary:
	var threats := _adjacent_threats(enc, c)
	# 1. Too close: step back to a firing position first (if it has movement and hasn't shot yet).
	if not threats.is_empty() and not c.offensive_used and c.moves_this_turn == 0 and c.move_left() > 0:
		var spot: Variant = firing_position(enc, c, target, maxi(c.move_left(), 0))
		if spot != null and spot != c.cell:
			return { "type": &"move", "cell": spot }
	# 2. Shoot if it can.
	var atk := _attack_if_possible(enc, c, target)
	if not atk.is_empty():
		return atk
	if c.offensive_used:
		# Already shot: back off to preferred range with leftover movement, then end.
		var pref: int = c.def.preferred_range_tiles if c.def else 0
		if threats.is_empty() and c.gap_to(target) < pref and c.moves_this_turn < MAX_MOVES_PER_TURN and c.move_left() > 0:
			var spot2: Variant = firing_position(enc, c, target, c.move_left())
			if spot2 != null and spot2 != c.cell:
				return { "type": &"move", "cell": spot2 }
		return { "type": &"end" }
	# Held at a foe's guard already this turn: one disengage attempt per turn.
	if not threats.is_empty() and c.moves_this_turn > 0:
		return { "type": &"end" }
	# 3. No shot from here: find a firing position within movement, else Dash, else walk closer.
	if c.moves_this_turn < MAX_MOVES_PER_TURN and c.move_left() > 0:
		var spot3: Variant = firing_position(enc, c, target, c.move_left())
		if spot3 != null and spot3 != c.cell:
			return { "type": &"move", "cell": spot3 }
	if c.dash_level == 0 and c.actions_left >= 2 and c.moves_this_turn < MAX_MOVES_PER_TURN:
		return { "type": &"dash" }
	if c.moves_this_turn < MAX_MOVES_PER_TURN:
		var reach := enc.grid.reachable(c.cell, c.footprint, maxi(c.move_left(), 0), c)
		return _walk_toward(enc, c, target, reach.cost)
	return { "type": &"end" }


## Best reachable cell (within `budget` tiles) from which `c` can shoot `target`: in range with a
## clear line, not adjacent to any able foe, as close to the preferred range as possible, then
## cheapest. Null if none.
static func firing_position(enc: Encounter, c: Combatant, target: Combatant, budget: int) -> Variant:
	var reach := enc.grid.reachable(c.cell, c.footprint, budget, c)
	var pref: int = c.def.preferred_range_tiles if c.def else 3
	var best: Variant = null
	var best_score := INF
	for cell in reach.cost:
		var gap := Combatant.gap_cells(cell, c.footprint, target.cell, target.footprint)
		if gap > c.attack_range() or gap < 2:
			continue
		if _threatened_at(enc, c, cell):
			continue
		if not LineOfSight.clear(enc.grid.terrain, cell, target.cell):
			continue
		var score: float = absf(gap - pref) * 2.0 + reach.cost[cell] * 0.5
		if score < best_score:
			best_score = score
			best = cell
	return best


# --- Shared helpers -------------------------------------------------------------------------

static func _attack_if_possible(enc: Encounter, c: Combatant, target: Combatant) -> Dictionary:
	if c.offensive_used:
		return {}
	if c.actions_left >= 2 and enc.can_attack(c, target, Encounter.FULL_ATTACK).ok:
		return { "type": &"attack", "target": target, "kind": Encounter.FULL_ATTACK }
	if c.actions_left >= 1 and enc.can_attack(c, target, Encounter.QUICK_ATTACK).ok:
		return { "type": &"attack", "target": target, "kind": Encounter.QUICK_ATTACK }
	return {}


static func nearest_target(enc: Encounter, c: Combatant) -> Combatant:
	var best: Combatant = null
	var best_d := INF
	for p in enc.combatants:
		if not c.is_hostile_to(p) or p.state != Combatant.State.ACTIVE:
			continue
		var d := p.centre().distance_to(c.centre())
		if d < best_d:
			best_d = d
			best = p
	return best


static func _adjacent_threats(enc: Encounter, c: Combatant) -> Array[Combatant]:
	var out: Array[Combatant] = []
	for p in enc.combatants:
		if c.is_hostile_to(p) and p.state == Combatant.State.ACTIVE and c.gap_to(p) <= 1:
			out.append(p)
	return out


static func _threatened_at(enc: Encounter, c: Combatant, cell: Vector2i) -> bool:
	for p in enc.combatants:
		if c.is_hostile_to(p) and p.state == Combatant.State.ACTIVE \
				and Combatant.gap_cells(cell, c.footprint, p.cell, p.footprint) <= 1:
			return true
	return false


## Cheapest reachable cell in reach of `target`. With `spread`, cells next to allies already
## around the target cost more, so a group surrounds the target instead of bunching up.
static func _best_adjacent(enc: Encounter, c: Combatant, target: Combatant, costs: Dictionary, spread: bool = false) -> Variant:
	var best: Variant = null
	var best_score := INF
	for cell in costs:
		if cell == c.cell:
			continue
		if Combatant.gap_cells(cell, c.footprint, target.cell, target.footprint) > c.reach:
			continue
		var score := float(costs[cell])
		if spread:
			for o in enc.combatants:
				if o != c and o.team == c.team and o.state == Combatant.State.ACTIVE \
						and Combatant.gap_cells(cell, c.footprint, o.cell, o.footprint) <= 1:
					score += 1.5
		if score < best_score - 0.001:
			best_score = score
			best = cell
	return best


static func _walk_toward(_enc: Encounter, c: Combatant, target: Combatant, costs: Dictionary) -> Dictionary:
	if c.move_left() <= 0 or c.moves_this_turn >= MAX_MOVES_PER_TURN:
		return { "type": &"end" }
	var closest: Variant = null
	var closest_d := INF
	for cell in costs:
		if cell == c.cell:
			continue
		var d := Vector2(cell).distance_to(Vector2(target.cell))
		if d < closest_d - 0.001:
			closest_d = d
			closest = cell
	if closest != null and closest_d < Vector2(c.cell).distance_to(Vector2(target.cell)) - 0.001:
		return { "type": &"move", "cell": closest }
	return { "type": &"end" }
