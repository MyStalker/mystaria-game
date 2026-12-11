extends RefCounted
## Natural enemy placement for ordinary underground expeditions (Milestone 2). PROVISIONAL: the
## design fixes the population (nine runts, nine miners, nine hunters over the slice) but not how
## caves are stocked. Each cave gets a few groups that suit the active contract, so every
## expedition offers enough eligible targets without farming exploits from respawning uniques.
## Kharak leaders are not placed here: their boss arenas are Milestone 4.

## Contract target -> list of groups (EnemyDef ids). After the last contract: a mixed cave.
const GROUPS := {
	&"runt": [[&"runt", &"runt"], [&"runt"], [&"runt", &"runt"]],
	&"miner": [[&"miner"], [&"miner", &"runt"], [&"miner", &"runt", &"runt"]],
	&"hunter": [[&"hunter"], [&"hunter", &"miner"], [&"hunter", &"runt", &"runt"]],
	&"kharak": [[&"hunter", &"miner"], [&"miner", &"runt"], [&"hunter"]],
	&"": [[&"hunter", &"miner"], [&"miner", &"runt"], [&"runt", &"runt"]],
}
## Groups stay at least this far (path tiles) from Rascal's arrival and from each other.
const MIN_FROM_SPAWN := 14
const MIN_BETWEEN_GROUPS := 12
const MAX_SEARCH := 90


## Returns [{def: StringName, cell: Vector2i}] for the map. Deterministic for a given seed.
static func plan(terrain: TerrainMap, spawn: Vector2i, ledger: BountyLedger, seed_value: int) -> Array:
	var target: StringName = &""
	if ledger != null and ledger.active() != null:
		target = ledger.active().target_enemy
	var groups: Array = GROUPS.get(target, GROUPS[&""])
	var dist := _distances(terrain, spawn, MAX_SEARCH)
	var candidates: Array[Vector2i] = []
	var exit_cell: Variant = terrain.metadata.get("exit_cell")
	for c in dist:
		if dist[c] >= MIN_FROM_SPAWN and (exit_cell == null or Vector2(c).distance_to(Vector2(exit_cell)) > 4.0):
			candidates.append(c)
	candidates.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var anchors: Array[Vector2i] = []
	var out: Array = []
	var used := {}
	for g in groups:
		var anchor: Variant = null
		for attempt in 40:
			if candidates.is_empty():
				break
			var c: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
			var ok := true
			for a in anchors:
				if Vector2(a).distance_to(Vector2(c)) < MIN_BETWEEN_GROUPS:
					ok = false
					break
			if ok:
				anchor = c
				break
		if anchor == null:
			continue
		anchors.append(anchor)
		var near := _distances(terrain, anchor, 3)
		var cells := near.keys()
		cells.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return near[x] < near[y] or (near[x] == near[y] and x < y))
		var i := 0
		for def_id in g:
			while i < cells.size() and used.has(cells[i]):
				i += 1
			if i >= cells.size():
				break
			used[cells[i]] = true
			out.append({ "def": def_id, "cell": cells[i] })
			i += 1
	return out


static func _distances(terrain: TerrainMap, start: Vector2i, max_d: int) -> Dictionary:
	var dist := { start: 0 }
	var q: Array[Vector2i] = [start]
	var head := 0
	while head < q.size():
		var c := q[head]
		head += 1
		if dist[c] >= max_d:
			continue
		for d in Grid.NEIGHBORS_4:
			var n: Vector2i = c + d
			if dist.has(n) or not terrain.in_bounds(n) or terrain.is_solid(n):
				continue
			dist[n] = dist[c] + 1
			q.append(n)
	return dist
