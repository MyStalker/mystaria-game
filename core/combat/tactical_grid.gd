class_name TacticalGrid
extends RefCounted
## Tactical movement over the shared TerrainMap: the same map the overworld uses, no arena bounds.
## A footprint fits where every cell is open (not solid, not an obstacle) and not occupied by another
## combatant. Steps go to the 8 neighbours; a diagonal step costs 1 tile like a straight one and
## cannot cut a corner past a solid cell (PROVISIONAL, see docs/COMBAT_M1_PLAN.md). Entering a
## difficult cell costs 2.

var terrain: TerrainMap
## cell -> true for placeholder obstacles and other blocking props.
var blocked: Dictionary = {}
## cell -> true for difficult terrain set by systems (later: deep water, ice). Terrain ids listed in
## CombatConfig.difficult_terrain also count.
var difficult: Dictionary = {}
var difficult_terrain: Array[StringName] = []
## Shared layered environment (deep water, rivers and ice are difficult). Optional.
var environment: TacticalEnvironment
## Live occupants (Array of Combatant); kept by Encounter.
var occupants: Array = []
## Search limit so a huge open cave never costs much.
var max_search_tiles := 30


func _init(p_terrain: TerrainMap) -> void:
	terrain = p_terrain
	for c in p_terrain.metadata.get("obstacles", []):
		blocked[c] = true


func is_open(c: Vector2i) -> bool:
	return terrain.in_bounds(c) and not terrain.is_solid(c) and not blocked.has(c)


func occupant_at(c: Vector2i, ignore: Combatant = null) -> Combatant:
	for o in occupants:
		if o != ignore and o.state != Combatant.State.DEAD and o.occupies(c):
			return o
	return null


## True if a footprint of size `fp` with top-left `c` can stand there (ignoring `mover` itself).
func fits(c: Vector2i, fp: int, mover: Combatant = null) -> bool:
	for y in fp:
		for x in fp:
			var cc := c + Vector2i(x, y)
			if not is_open(cc) or occupant_at(cc, mover) != null:
				return false
	return true


func is_difficult(c: Vector2i) -> bool:
	if difficult.has(c) or difficult_terrain.has(terrain.get_terrain(c).id):
		return true
	return environment != null and environment.is_difficult(c)


## Cost of moving a footprint onto top-left `c` (2 if any newly entered cell is difficult).
func enter_cost(c: Vector2i, fp: int) -> int:
	for y in fp:
		for x in fp:
			if is_difficult(c + Vector2i(x, y)):
				return 2
	return 1


func can_step(from: Vector2i, to: Vector2i, fp: int, mover: Combatant) -> bool:
	if not fits(to, fp, mover):
		return false
	var d := to - from
	if d.x != 0 and d.y != 0:
		# No corner cutting: both orthogonal intermediate positions must be clear of solid ground.
		if not _footprint_clear_of_solid(from + Vector2i(d.x, 0), fp) or not _footprint_clear_of_solid(from + Vector2i(0, d.y), fp):
			return false
	return true


func _footprint_clear_of_solid(c: Vector2i, fp: int) -> bool:
	for y in fp:
		for x in fp:
			if not is_open(c + Vector2i(x, y)):
				return false
	return true


## Dijkstra from `start` within `budget` tiles. Returns {cost: {cell: int}, prev: {cell: cell}}.
func reachable(start: Vector2i, fp: int, budget: int, mover: Combatant) -> Dictionary:
	var cost := { start: 0 }
	var prev := {}
	var frontier: Array = [[0, start]]
	var limit := mini(budget, max_search_tiles)
	while not frontier.is_empty():
		# Small open sets: a linear pick of the cheapest is plenty.
		var bi := 0
		for i in frontier.size():
			if frontier[i][0] < frontier[bi][0]:
				bi = i
		var item: Array = frontier[bi]
		frontier.remove_at(bi)
		var c: Vector2i = item[1]
		if item[0] > cost.get(c, 1 << 30):
			continue
		for d in Grid.NEIGHBORS_8:
			var n: Vector2i = c + d
			if not can_step(c, n, fp, mover):
				continue
			var nc: int = item[0] + enter_cost(n, fp)
			if nc > limit or nc >= cost.get(n, 1 << 30):
				continue
			cost[n] = nc
			prev[n] = c
			frontier.append([nc, n])
	return { "cost": cost, "prev": prev }


## Path (excluding start) to `goal` from a reachable() result, or [] if unreachable.
static func path_to(result: Dictionary, start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not result.cost.has(goal) or goal == start:
		return out
	var c := goal
	while c != start:
		out.push_front(c)
		c = result.prev[c]
	return out


## Nearest cell (by steps over open ground) where a footprint fits, for snapping onto the grid.
func nearest_fit(c: Vector2i, fp: int, mover: Combatant = null, max_steps: int = 8) -> Variant:
	if fits(c, fp, mover):
		return c
	var seen := { c: true }
	var frontier: Array[Vector2i] = [c]
	for i in max_steps:
		var next: Array[Vector2i] = []
		for f in frontier:
			for d in Grid.NEIGHBORS_8:
				var n: Vector2i = f + d
				if seen.has(n) or not terrain.in_bounds(n):
					continue
				seen[n] = true
				if fits(n, fp, mover):
					return n
				if is_open(n):
					next.append(n)
		frontier = next
	return null
