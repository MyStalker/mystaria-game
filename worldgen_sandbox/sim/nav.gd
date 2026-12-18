extends RefCounted
## Movement between exact (x, y, level) spots. A deck and the ground beneath it are different
## nodes; the only links between levels are stairs, drops and jumps.

const W := preload("res://sim/voxel_world.gd")
const COST := {&"walk": 10, &"stair": 12, &"drop": 14, &"jump": 20}
const DEEP_WATER_COST := 10
## Per tile or level beyond the limits. Higher than any honest route, so a diagnostic path
## reports the leap that is closest to possible: usually the one worth fixing.
const IMPOSSIBLE_COST := 100000


## Every move from `a`: Array of [to: Vector3i, kind: StringName, cost: int].
static func edges(w: W, a: Vector3i, rules: RefCounted) -> Array:
	var out := []
	for d in W.DIRS:
		var e := _step(w, a, d, rules)
		if not e.is_empty():
			out.append(e)
		out.append_array(jumps(w, a, d, rules))
	return out


static func _edge(w: W, to: Vector3i, kind: StringName) -> Array:
	return [to, kind, COST[kind] + (DEEP_WATER_COST if w.water[w.idx(to)] >= 3 else 0)]


## Walking one tile: flat, along a stair, or off a low ledge. Empty when not allowed.
static func _step(w: W, a: Vector3i, d: Vector2i, rules: RefCounted) -> Array:
	var on_stair := w.get_v(a) == W.STAIR
	var uphill := w.stair_vec(a) if on_stair else Vector2i.ZERO
	var n := a + Vector3i(d.x, d.y, 0)
	# Off the top of a stair.
	if on_stair and d == uphill:
		var top := n + W.UP
		if w.is_open(a + W.UP) and w.standable(top) and (w.get_v(top) != W.STAIR or w.stair_vec(top) == d):
			return _edge(w, top, &"stair")
		return []
	if w.standable(n):
		var n_stair := w.get_v(n) == W.STAIR
		if on_stair and n_stair:
			return _edge(w, n, &"walk") if w.stair_vec(n) == uphill else []
		if n_stair:
			return _edge(w, n, &"stair") if w.stair_vec(n) == d else []
		if on_stair and d != -uphill:
			return []
		return _edge(w, n, &"walk")
	if not w.is_open(n):
		return []
	# Down onto the top of a stair.
	var below := n - W.UP
	if w.get_v(below) == W.STAIR:
		return _edge(w, below, &"stair") if w.stair_vec(below) == -d else []
	if on_stair:
		return []
	for k in range(1, rules.drop_max + 1):
		var land := n - W.UP * k
		if not w.is_open(land):
			break
		if w.standable(land):
			return _edge(w, land, &"drop")
	return []


## Every jump straight ahead over a real gap: the highest landing at each distance.
static func jumps(w: W, a: Vector3i, d: Vector2i, rules: RefCounted) -> Array:
	if w.get_v(a) == W.STAIR or not w.is_open(a + W.UP):
		return []
	var out := []
	var d3 := Vector3i(d.x, d.y, 0)
	for gap in range(0, rules.jump_gap + 1):
		if gap > 0:
			var mid := a + d3 * gap
			# The arc needs its own level and the one above. A floor here means: just walk.
			if not w.is_open(mid) or not w.is_open(mid + W.UP) or w.standable(mid):
				break
		for dz in range(rules.jump_rise, -rules.drop_max - 1, -1):
			if gap == 0 and dz <= 0:
				break
			var land := a + d3 * (gap + 1) + W.UP * dz
			if not w.standable(land) or w.get_v(land) == W.STAIR or not w.is_open(land + W.UP):
				continue
			var clear := true
			for z in range(mini(0, dz), maxi(0, dz) + 1):
				if dz < 0 and not w.is_open(Vector3i(land.x, land.y, a.z + z)):
					clear = false
				if dz > 0 and not w.is_open(a + d3 * gap + W.UP * z):
					clear = false
			if clear:
				out.append(_edge(w, land, &"jump"))
				break
	return out


static func _excess(a: Vector3i, b: Vector3i, limits: RefCounted) -> int:
	var gap := absi(b.x - a.x) + absi(b.y - a.y) - 1
	var dz := b.z - a.z
	return maxi(1, maxi(0, gap - limits.jump_gap) + maxi(0, dz - limits.jump_rise) + maxi(0, -dz - limits.drop_max))


static func reachable(w: W, from: Vector3i, rules: RefCounted) -> Dictionary:
	var seen := {}
	if not w.standable(from):
		return seen
	seen[from] = []
	var queue: Array[Vector3i] = [from]
	var head := 0
	while head < queue.size():
		var a := queue[head]
		head += 1
		var es := edges(w, a, rules)
		seen[a] = es
		for e in es:
			if not seen.has(e[0]):
				seen[e[0]] = []
				queue.append(e[0])
	return seen


## Cheapest route: {ok, steps: Array of {cell, kind}, impossible: Array of {from, to}}.
## With `limits` set, moves outside those limits are allowed at a huge cost and reported.
static func path(w: W, from: Vector3i, to: Vector3i, rules: RefCounted, limits: RefCounted = null) -> Dictionary:
	var best := {from: 0}
	var prev := {}
	var buckets := {0: [from]}
	var heap: Array[int] = [0]
	var done := {}
	while not heap.is_empty():
		var cost := heap[0]
		var bucket: Array = buckets[cost]
		if bucket.is_empty():
			buckets.erase(cost)
			heap.pop_front()
			continue
		var a: Vector3i = bucket.pop_back()
		if done.has(a):
			continue
		done[a] = true
		if a == to:
			break
		var es := edges(w, a, rules)
		var normal := {}
		if limits != null:
			for e in edges(w, a, limits):
				normal[e[0]] = true
				es.append(e)
		for e in es:
			var n: Vector3i = e[0]
			var impossible := limits != null and not normal.has(n)
			var c: int = cost + e[2] + (IMPOSSIBLE_COST * _excess(a, n, limits) if impossible else 0)
			if c < int(best.get(n, 1 << 40)):
				best[n] = c
				prev[n] = [a, e[1], impossible]
				if not buckets.has(c):
					buckets[c] = []
					heap.insert(heap.bsearch(c), c)
				buckets[c].append(n)
	if not done.has(to):
		return {"ok": false, "steps": [], "impossible": []}
	var steps := []
	var impossible_moves := []
	var at := to
	while at != from:
		var p: Array = prev[at]
		steps.append({"cell": at, "kind": p[1]})
		if p[2]:
			impossible_moves.append({"from": p[0], "to": at})
		at = p[0]
	steps.append({"cell": from, "kind": &"start"})
	steps.reverse()
	impossible_moves.reverse()
	return {"ok": true, "steps": steps, "impossible": impossible_moves}
