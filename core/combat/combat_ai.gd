class_name CombatAI
extends RefCounted
## Enemy turn decisions, kept apart from the rules. `next_step` looks at the encounter and returns
## one step; the caller performs it through the same Encounter API the player uses (so the AI can
## never act illegally) and asks again until it gets &"end".
##
## Milestone 1 behaviour (runt test enemy): close in on the nearest able party member and hit it.
## Full Attack when both actions are left after moving, otherwise Quick. Dash only when it cannot
## reach this turn. Group tactics, ranged hunters and capture awareness are Milestone 2.

static func next_step(enc: Encounter, c: Combatant) -> Dictionary:
	if c != enc.current() or not enc.active:
		return { "type": &"end" }
	var target := _nearest_target(enc, c)
	if target == null:
		return { "type": &"end" }
	if c.gap_to(target) <= c.reach:
		if not c.offensive_used:
			if c.actions_left >= 2 and enc.can_attack(c, target, Encounter.FULL_ATTACK).ok:
				return { "type": &"attack", "target": target, "kind": Encounter.FULL_ATTACK }
			if c.actions_left >= 1 and enc.can_attack(c, target, Encounter.QUICK_ATTACK).ok:
				return { "type": &"attack", "target": target, "kind": Encounter.QUICK_ATTACK }
		return { "type": &"end" }
	# Not in reach: find the cheapest cell next to the target.
	var reach := enc.grid.reachable(c.cell, c.footprint, maxi(c.move_left(), 0), c)
	var best: Variant = _best_adjacent(enc, c, target, reach.cost)
	if best != null and c.moves_this_turn < 3:
		return { "type": &"move", "cell": best }
	# Cannot reach this turn: Dash once if that keeps a Quick Attack possible or no attack is left.
	if c.dash_level == 0 and c.actions_left >= 1 and c.moves_this_turn < 3:
		var wider := enc.grid.reachable(c.cell, c.footprint, c.move_left() + c.move_tiles, c)
		if _best_adjacent(enc, c, target, wider.cost) != null or c.actions_left >= 1:
			return { "type": &"dash" }
	# Otherwise walk as far as possible toward the target.
	if c.move_left() > 0 and c.moves_this_turn < 3:
		var closest: Variant = null
		var closest_d := INF
		for cell in reach.cost:
			if cell == c.cell:
				continue
			var d := Vector2(cell).distance_to(Vector2(target.cell))
			if d < closest_d - 0.001:
				closest_d = d
				closest = cell
		if closest != null and closest_d < Vector2(c.cell).distance_to(Vector2(target.cell)) - 0.001:
			return { "type": &"move", "cell": closest }
	return { "type": &"end" }


static func _nearest_target(enc: Encounter, c: Combatant) -> Combatant:
	var best: Combatant = null
	var best_d := INF
	for p in enc.combatants:
		if not c.is_hostile_to(p) or p.state != Combatant.State.ACTIVE:
			continue
		var d := Vector2(p.cell).distance_to(Vector2(c.cell))
		if d < best_d:
			best_d = d
			best = p
	return best


static func _best_adjacent(_enc: Encounter, c: Combatant, target: Combatant, costs: Dictionary) -> Variant:
	var best: Variant = null
	var best_cost := 1 << 30
	for cell in costs:
		if Combatant.gap_cells(cell, c.footprint, target.cell, target.footprint) <= c.reach \
				and costs[cell] < best_cost and cell != c.cell:
			best_cost = costs[cell]
			best = cell
	return best
