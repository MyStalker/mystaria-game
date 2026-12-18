extends RefCounted
## Level-aware terrain: one material per (x, y, level). Every gameplay query takes a full
## Vector3i, so a spot under a bridge and the spot on top of it are never the same place.
##
## "Level" is terrain height, in blocks. How tall a wall is DRAWN lives in view/wall_visuals.gd
## and must never be read from here.

enum { AIR, SOFT, STONE, HARD, ORE, RUBBLE, BEDROCK, BRICK, PLANK, STAIR, PROP }

const NAMES := ["air", "soft earth", "stone", "hard rock", "ore", "rubble", "bedrock", "brick", "plank", "stair", "support"]
## Strikes with a power-1 pickaxe. Earth, stone, ore, hard rock and rubble match V11. 0 = cannot be mined.
const HARDNESS := [0, 2, 4, 8, 6, 2, 0, 0, 0, 0, 0]
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const SIX: Array[Vector3i] = [
	Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0),
	Vector3i(0, 0, 1), Vector3i(0, 0, -1),  # down last: a stack search tries it first
]
const UP := Vector3i(0, 0, 1)

var size: Vector3i
var vox := PackedByteArray()
## Index into DIRS of the uphill direction. Only meaningful on STAIR.
var stair_dir := PackedByteArray()
## 1 = open since generation (or settled after a fall): a natural, stable passage.
var natural := PackedByteArray()
var water := PackedInt32Array()


func _init(p_size: Vector3i, fill: int = STONE) -> void:
	size = p_size
	var n := size.x * size.y * size.z
	vox.resize(n)
	vox.fill(fill)
	stair_dir.resize(n)
	natural.resize(n)
	water.resize(n)


func in_bounds(c: Vector3i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.z >= 0 and c.x < size.x and c.y < size.y and c.z < size.z


func idx(c: Vector3i) -> int:
	return c.x + size.x * (c.y + size.y * c.z)


func cell_of(i: int) -> Vector3i:
	var layer := size.x * size.y
	@warning_ignore("integer_division")
	return Vector3i(i % size.x, (i % layer) / size.x, i / layer)


func get_v(c: Vector3i) -> int:
	return vox[idx(c)] if in_bounds(c) else BEDROCK


func set_v(c: Vector3i, v: int) -> void:
	vox[idx(c)] = v


## A body, a projectile or water can occupy this block.
func is_open(c: Vector3i) -> bool:
	var v := get_v(c)
	return v == AIR or v == STAIR or v == PROP


func is_solid(c: Vector3i) -> bool:
	return not is_open(c)


## A body can stand here: room for it, and a floor (or a stair tread) under its feet.
func standable(c: Vector3i) -> bool:
	if not in_bounds(c):
		return false
	var v := vox[idx(c)]
	if v == STAIR:
		return true
	return (v == AIR or v == PROP) and is_solid(c - UP)


func stair_vec(c: Vector3i) -> Vector2i:
	return DIRS[stair_dir[idx(c)]]


## Every standable level in one column, lowest first.
func floors(x: int, y: int) -> Array[int]:
	var out: Array[int] = []
	for z in range(1, size.z):
		if standable(Vector3i(x, y, z)):
			out.append(z)
	return out


func matter_count() -> int:
	return vox.size() - vox.count(AIR)


func water_total() -> int:
	var n := 0
	for u in water:
		n += u
	return n


func digest() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(vox)
	ctx.update(stair_dir)
	ctx.update(natural)
	ctx.update(water.to_byte_array())
	return ctx.finish().hex_encode()


## Where a body ends up after the ground changed: falls to the floor below, or is pushed to the
## nearest standable spot if its block filled in.
func settle_body(c: Vector3i) -> Vector3i:
	if is_open(c):
		var down := c
		while down.z > 0:
			if standable(down):
				return down
			down -= UP
	var seen := {c: true}
	var queue: Array[Vector3i] = [c]
	var head := 0
	while head < queue.size():
		var q := queue[head]
		head += 1
		if standable(q):
			return q
		for d in SIX:
			var n := q + d
			if in_bounds(n) and not seen.has(n):
				seen[n] = true
				queue.append(n)
	return c
