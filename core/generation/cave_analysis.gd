class_name CaveAnalysis
## Read-only queries over a TerrainMap used by the cave generator (to enforce its guarantees),
## by tests, and by debug overlays. Pure functions; no nodes.

const UNREACHABLE := -1


## Clusters of mineral (prospectable ore) cells. 4-connected by default; pass `diagonal` to also
## join diagonal neighbours (how a player would see touching veins). Each cluster is an
## Array[Vector2i].
static func mineral_clusters(map: TerrainMap, diagonal: bool = false) -> Array:
	var seen := PackedByteArray()
	seen.resize(map.size.x * map.size.y)
	var neighbours := Grid.NEIGHBORS_8 if diagonal else Grid.NEIGHBORS_4
	var clusters: Array = []
	for y in map.size.y:
		for x in map.size.x:
			var start := Vector2i(x, y)
			if seen[y * map.size.x + x] or not map.get_terrain(start).mineral:
				continue
			var cluster: Array[Vector2i] = []
			var stack: Array[Vector2i] = [start]
			seen[y * map.size.x + x] = 1
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				cluster.append(c)
				for d in neighbours:
					var n: Vector2i = c + d
					if not map.in_bounds(n):
						continue
					var i := n.y * map.size.x + n.x
					if seen[i] or not map.get_terrain(n).mineral:
						continue
					seen[i] = 1
					stack.append(n)
			clusters.append(cluster)
	return clusters


## Minimum number of solid tiles Rascal must break to stand in (or break) each cell, starting
## from `from`. Open cells cost 0 to enter, excavatable solid cells cost 1, unbreakable cells are
## impassable. Returns a flat array indexed y * size.x + x; UNREACHABLE where no path exists.
static func dig_costs(map: TerrainMap, from: Vector2i) -> PackedInt32Array:
	var w := map.size.x
	var costs := PackedInt32Array()
	costs.resize(w * map.size.y)
	costs.fill(UNREACHABLE)
	if not map.in_bounds(from):
		return costs
	# 0-1 BFS with a deque made of two arrays.
	var front: Array[Vector2i] = [from]
	var back: Array[Vector2i] = []
	costs[from.y * w + from.x] = 0
	var head := 0
	while head < front.size() or not back.is_empty():
		if head >= front.size():
			front = back
			back = []
			head = 0
		var c: Vector2i = front[head]
		head += 1
		var base := costs[c.y * w + c.x]
		for d in Grid.NEIGHBORS_4:
			var n: Vector2i = c + d
			if not map.in_bounds(n):
				continue
			var t := map.get_terrain(n)
			if t.solid and not t.excavatable:
				continue
			var step := 1 if t.solid else 0
			var i := n.y * w + n.x
			var cost := base + step
			if costs[i] != UNREACHABLE and costs[i] <= cost:
				continue
			# A cell can be improved at most once per cost level; stale entries are skipped above.
			costs[i] = cost
			if step == 0:
				front.append(n)
			else:
				back.append(n)
	return costs


## Open cells reachable on foot (no digging) from `from`, 4-connected.
static func walkable_region(map: TerrainMap, from: Vector2i) -> Dictionary:
	var region := {}
	if map.is_solid(from):
		return region
	var stack: Array[Vector2i] = [from]
	region[from] = true
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d in Grid.NEIGHBORS_4:
			var n: Vector2i = c + d
			if region.has(n) or not map.in_bounds(n) or map.is_solid(n):
				continue
			region[n] = true
			stack.append(n)
	return region


## Distance in tiles from every cell of a `size` grid to the nearest of `sources`, ignoring
## terrain. Two-pass chamfer distance (1 straight, 1.414 diagonal), a close approximation of
## straight-line distance. Flat array indexed y * size.x + x.
static func distance_field(size: Vector2i, sources: Array) -> PackedFloat32Array:
	var w := size.x
	var h := size.y
	var dist := PackedFloat32Array()
	dist.resize(w * h)
	dist.fill(1e9)
	for c: Vector2i in sources:
		if c.x >= 0 and c.y >= 0 and c.x < w and c.y < h:
			dist[c.y * w + c.x] = 0.0
	const D := 1.0
	const DD := 1.41421
	for y in h:
		for x in w:
			var i := y * w + x
			var v := dist[i]
			if x > 0:
				v = minf(v, dist[i - 1] + D)
			if y > 0:
				v = minf(v, dist[i - w] + D)
				if x > 0:
					v = minf(v, dist[i - w - 1] + DD)
				if x < w - 1:
					v = minf(v, dist[i - w + 1] + DD)
			dist[i] = v
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			var v := dist[i]
			if x < w - 1:
				v = minf(v, dist[i + 1] + D)
			if y < h - 1:
				v = minf(v, dist[i + w] + D)
				if x < w - 1:
					v = minf(v, dist[i + w + 1] + DD)
				if x > 0:
					v = minf(v, dist[i + w - 1] + DD)
			dist[i] = v
	return dist


## Fewest solid tiles to break to reach any cell of `cells`, given costs from dig_costs().
static func min_cost(costs: PackedInt32Array, width: int, cells: Array) -> int:
	var best := UNREACHABLE
	for c: Vector2i in cells:
		var v := costs[c.y * width + c.x]
		if v != UNREACHABLE and (best == UNREACHABLE or v < best):
			best = v
	return best
