extends RefCounted
## Conserved water units on exact levels: fall, run toward the nearest drop, then level out.
## A deck is solid, so water on a bridge has to run off its edge to reach the ground below.

const W := preload("res://sim/voxel_world.gd")
const CAPACITY := 3   # V7 pitch: 1 puddle, 2 wet, 3 pool


static func _room(w: W, c: Vector3i) -> bool:
	return w.in_bounds(c) and w.is_open(c) and w.water[w.idx(c)] < CAPACITY


## Moves each wet block's water by at most one unit. Returns units moved; 0 means settled.
static func step(w: W) -> int:
	var wet: Array[int] = []
	if w.water.count(0) == w.water.size():
		return 0
	for i in w.water.size():
		if w.water[i] > 0:
			wet.append(i)
	var moved := 0
	var fields := {}
	for i in wet:
		if w.water[i] <= 0:
			continue
		var c := w.cell_of(i)
		var to := Vector3i(-1, -1, -1)
		if _room(w, c - W.UP):
			to = c - W.UP
		else:
			if not fields.has(c.z):
				fields[c.z] = _drop_distance(w, c.z, wet)
			var dist: Dictionary = fields[c.z]
			var best: int = dist.get(Vector2i(c.x, c.y), 1 << 20)
			for d in W.DIRS:
				var n := c + Vector3i(d.x, d.y, 0)
				var nd: int = dist.get(Vector2i(n.x, n.y), 1 << 20)
				if nd < best and _room(w, n):
					best = nd
					to = n
			if to.x < 0:
				var low := w.water[i] - 1
				for d in W.DIRS:
					var n := c + Vector3i(d.x, d.y, 0)
					if w.in_bounds(n) and w.is_open(n) and w.water[w.idx(n)] < low:
						low = w.water[w.idx(n)]
						to = n
		if to.x >= 0:
			w.water[i] -= 1
			w.water[w.idx(to)] += 1
			moved += 1
	return moved


## Steps to the nearest place on this level where water can fall, around the wet blocks.
static func _drop_distance(w: W, z: int, wet: Array[int]) -> Dictionary:
	var region := {}
	var queue: Array[Vector2i] = []
	for i in wet:
		var c := w.cell_of(i)
		if c.z == z:
			region[Vector2i(c.x, c.y)] = true
			queue.append(Vector2i(c.x, c.y))
	var head := 0
	var drops: Array[Vector2i] = []
	while head < queue.size():
		var p := queue[head]
		head += 1
		if _room(w, Vector3i(p.x, p.y, z - 1)):
			drops.append(p)
			continue
		for d in W.DIRS:
			var n := p + d
			if not region.has(n) and w.is_open(Vector3i(n.x, n.y, z)):
				region[n] = true
				queue.append(n)
	var dist := {}
	for p in drops:
		dist[p] = 0
	head = 0
	while head < drops.size():
		var p := drops[head]
		head += 1
		for d in W.DIRS:
			var n := p + d
			if region.has(n) and not dist.has(n):
				dist[n] = dist[p] + 1
				drops.append(n)
	return dist


static func settle(w: W, max_steps: int = 2000) -> int:
	for n in max_steps:
		if step(w) == 0:
			return n
	return -1
