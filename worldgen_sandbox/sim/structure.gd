extends RefCounted
## Cave-ins. Two separate rules:
##
## 1. FLOATING: blocks with no face-to-face chain of blocks back to bedrock fall at once, in the
##    same call that cut them loose. No warning and no timer.
## 2. UNSAFE ROOF (the smaller collapse): the roof over a dug tile too far from support comes down
##    after V11's 3-second warning, which a support cancels. The cavity closes, and everything
##    resting on that roof sinks by the cavity's height. Terrain above really gets lower.
##
## With solid rock all the way up there is nothing to lower, so rubble just fills the hole (V11).

const W := preload("res://sim/voxel_world.gd")
const UNSTABLE := 4          # V11 structure.tres: up to 3 steps is stable, 4 is unstable
const CRITICAL := 5          # 5 or more falls, and takes joined unstable tiles with it
const WARNING_SECONDS := 3.0
const AROUND: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(1, 1, 0), Vector3i(-1, 1, 0), Vector3i(1, -1, 0), Vector3i(-1, -1, 0),
]

var world: W
## Dug blocks: {Vector3i: steps to the nearest support}.
var dug := {}
## Roof tiles about to fall: {Vector3i: seconds left}.
var pending := {}


func _init(p_world: W) -> void:
	world = p_world


## Takes one block out and resolves what that does. Returns collapse events (often none):
## {kind, lowered: {Vector2i: levels}, crushed: Array[Vector3i], blocks: int, changed}.
func remove_block(c: Vector3i) -> Array:
	world.set_v(c, W.AIR)
	world.natural[world.idx(c)] = 0
	dug[c] = 0
	return _settle([c])


func place_support(c: Vector3i) -> bool:
	if world.get_v(c) != W.AIR or not world.standable(c):
		return false
	world.set_v(c, W.PROP)
	_refresh()
	return true


## As in V11, pulling a support that was holding the roof skips the warning.
func remove_support(c: Vector3i) -> Array:
	if world.get_v(c) != W.PROP:
		return []
	var already := pending.duplicate()
	world.set_v(c, W.AIR)
	var events := _settle([c])
	var now: Array[Vector3i] = []
	for p: Vector3i in pending:
		if not already.has(p):
			now.append(p)
	if not now.is_empty():
		events.append_array(_lower_roof(now))
	return events


func tick(dt: float) -> Array:
	var due: Array[Vector3i] = []
	for c: Vector3i in pending:
		pending[c] -= dt
		if pending[c] <= 0.0:
			due.append(c)
	return _lower_roof(due) if not due.is_empty() else []


func _settle(changed: Array) -> Array:
	var events := _drop_floating(changed)
	_refresh()
	return events


# --- 1. Floating blocks ---------------------------------------------------------------------

func _drop_floating(changed: Array) -> Array:
	var events := []
	var queue := changed.duplicate()
	var anchored := {}
	while not queue.is_empty():
		var c: Vector3i = queue.pop_back()
		for d: Vector3i in [Vector3i.ZERO] + W.SIX:
			var n := c + d
			if not world.in_bounds(n) or world.get_v(n) == W.AIR or anchored.has(n):
				continue
			var piece := _floating_piece(n, anchored)
			if piece.is_empty():
				continue
			var ev := _fall(piece)
			events.append(ev)
			queue.append_array(ev.changed)
			anchored.clear()
	return events


## The whole connected piece if nothing ties it to bedrock, else empty.
func _floating_piece(from: Vector3i, anchored: Dictionary) -> Array[Vector3i]:
	var seen := {from: true}
	var stack: Array[Vector3i] = [from]
	var out: Array[Vector3i] = []
	while not stack.is_empty():
		var c: Vector3i = stack.pop_back()
		if world.get_v(c) == W.BEDROCK or anchored.has(c):
			anchored.merge(seen)
			return []
		out.append(c)
		for d in W.SIX:
			var n := c + d
			if world.in_bounds(n) and not seen.has(n) and world.get_v(n) != W.AIR:
				seen[n] = true
				stack.append(n)
	return out


func _fall(piece: Array[Vector3i]) -> Dictionary:
	piece.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z < b.z)
	var was := {}
	var old_top := {}
	var new_top := {}
	var wet := {}
	for c in piece:
		was[c] = true
		old_top[Vector2i(c.x, c.y)] = c.z
		world.set_v(c, W.AIR)
		world.natural[world.idx(c)] = 1
	var changed := []
	var crushed: Array[Vector3i] = []
	for c in piece:
		var to := c
		while to.z > 0 and world.get_v(to - W.UP) == W.AIR:
			to -= W.UP
		var i := world.idx(to)
		if not was.has(to):
			crushed.append(to)
		if world.water[i] > 0:
			wet[to] = world.water[i]
			world.water[i] = 0
		world.vox[i] = W.RUBBLE
		world.natural[i] = 0
		new_top[Vector2i(c.x, c.y)] = to.z
		changed.append(c)
		changed.append(to)
	for c: Vector3i in wet:
		_spill(c, wet[c])
	var lowered := {}
	for xy: Vector2i in old_top:
		lowered[xy] = old_top[xy] - new_top[xy]
	return {"kind": &"floating", "lowered": lowered, "crushed": crushed, "blocks": piece.size(), "changed": changed}


# --- 2. Unsafe roofs -------------------------------------------------------------------------

## Steps from each dug tile to natural ground, a support or rubble, along the same level only.
func _refresh() -> void:
	var queue: Array[Vector3i] = []
	for c: Vector3i in dug.keys():
		if not world.is_open(c) or world.natural[world.idx(c)] == 1:
			dug.erase(c)
			continue
		dug[c] = 999
		if world.get_v(c) == W.PROP:
			dug[c] = 0
		else:
			for d in AROUND:
				var n := c + d
				if world.get_v(n) == W.RUBBLE or (world.is_open(n) and world.natural[world.idx(n)] == 1):
					dug[c] = 1
					break
	for want: int in [0, 1]:
		for c: Vector3i in dug:
			if dug[c] == want:
				queue.append(c)
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in AROUND:
			var n := c + d
			if dug.has(n) and dug[n] > dug[c] + 1:
				dug[n] = dug[c] + 1
				queue.append(n)
	var falling := {}
	var grow: Array[Vector3i] = []
	for c: Vector3i in dug:
		if dug[c] >= CRITICAL and _loose_roof(c):
			falling[c] = true
			grow.append(c)
	while not grow.is_empty():
		var c: Vector3i = grow.pop_back()
		for d in AROUND:
			var n := c + d
			if dug.has(n) and not falling.has(n) and dug[n] >= UNSTABLE and _loose_roof(n):
				falling[n] = true
				grow.append(n)
	for c: Vector3i in pending.keys():
		if not falling.has(c):
			pending.erase(c)
	for c: Vector3i in falling:
		if not pending.has(c):
			pending[c] = WARNING_SECONDS


func _loose_roof(c: Vector3i) -> bool:
	var v := world.get_v(c + W.UP)
	return world.is_solid(c + W.UP) and v != W.BEDROCK and v != W.PLANK


func _lower_roof(cells: Array[Vector3i]) -> Array:
	var lowered := {}
	var crushed: Array[Vector3i] = []
	var changed := []
	var blocks := 0
	for c in cells:
		if not world.is_open(c) or not _loose_roof(c):
			continue
		var bottom := c.z
		while world.get_v(Vector3i(c.x, c.y, bottom - 1)) == W.AIR:
			bottom -= 1
		var height := c.z - bottom + 1
		# The ground resting on this roof, up to the next open space. A stair or support
		# standing on it rides down too; decks are tied sideways, so they stay put.
		var run: Array[int] = []
		var dirs: Array[int] = []
		var z := c.z + 1
		while true:
			var up := Vector3i(c.x, c.y, z)
			var v := world.get_v(up)
			if v == W.AIR or v == W.BEDROCK or v == W.PLANK:
				break
			run.append(v)
			dirs.append(world.stair_dir[world.idx(up)])
			z += 1
			if v == W.STAIR or v == W.PROP:
				break
		var sinks := world.get_v(Vector3i(c.x, c.y, z)) != W.BEDROCK
		var units := 0
		var top := bottom + run.size() if sinks else c.z + 1
		for zz in range(bottom, z):
			var at := Vector3i(c.x, c.y, zz)
			var i := world.idx(at)
			units += world.water[i]
			world.water[i] = 0
			changed.append(at)
			if zz <= c.z:
				crushed.append(at)
			if not sinks:
				if zz <= c.z:
					world.vox[i] = W.RUBBLE
				continue
			var k := zz - bottom
			if k < run.size():
				world.vox[i] = W.RUBBLE if k < height else run[k]
				world.stair_dir[i] = dirs[k]
				world.natural[i] = 1 if world.vox[i] == W.STAIR else 0
			else:
				world.vox[i] = W.AIR
				world.natural[i] = 1
		blocks += run.size() if sinks else height
		if sinks:
			lowered[Vector2i(c.x, c.y)] = height
		if units > 0:
			_spill(Vector3i(c.x, c.y, top), units)
	for c in cells:
		pending.erase(c)
	if changed.is_empty():
		return []
	var events := [{"kind": &"roof", "lowered": lowered, "crushed": crushed, "blocks": blocks, "changed": changed}]
	events.append_array(_settle(changed))
	return events


## Displaced water goes to the nearest open block. It is never deleted.
func _spill(c: Vector3i, units: int) -> void:
	var seen := {c: true}
	var queue: Array[Vector3i] = [c]
	var head := 0
	while head < queue.size():
		var q := queue[head]
		head += 1
		if world.in_bounds(q) and world.is_open(q):
			world.water[world.idx(q)] += units
			return
		for d in [W.UP] + W.SIX:
			var n: Vector3i = q + d
			if world.in_bounds(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
