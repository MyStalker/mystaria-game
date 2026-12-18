extends RefCounted
## Turns a drawn layout into blocks. Used for rooms and for the two proof layouts.

const W := preload("res://sim/voxel_world.gd")
const STAIRS := {">": 0, "v": 1, "<": 2, "^": 3}


## Feet level (relative to base) of every open tile, including stairs. Rock is absent.
static func levels(rows: Array) -> Dictionary:
	var out := {}
	var todo: Array[Vector2i] = []
	for y in rows.size():
		for x in (rows[y] as String).length():
			var ch: String = rows[y][x]
			if ch.is_valid_int():
				out[Vector2i(x, y)] = ch.to_int()
			elif STAIRS.has(ch):
				todo.append(Vector2i(x, y))
	var progress := true
	while progress and not todo.is_empty():
		progress = false
		for p: Vector2i in todo.duplicate():
			var low: Vector2i = p - W.DIRS[STAIRS[rows[p.y][p.x]]]
			if out.has(low):
				var low_is_stair := STAIRS.has(rows[low.y][low.x])
				out[p] = out[low] + (1 if low_is_stair else 0)
				todo.erase(p)
				progress = true
	assert(todo.is_empty(), "A stair has no floor at its low end")
	return out


## Carves the drawing at `at`. `headroom` is open levels above the highest floor; -1 = open sky.
static func stamp(w: W, t: Dictionary, at: Vector2i, base: int, headroom: int = 2) -> void:
	var rows: Array = t.floor
	var lv := levels(rows)
	var highest := 0
	for p: Vector2i in lv:
		highest = maxi(highest, lv[p])
	var ceiling := w.size.z if headroom < 0 else base + highest + headroom
	for y in rows.size():
		for x in (rows[y] as String).length():
			var p := Vector2i(x, y)
			var ch: String = rows[y][x]
			var col := at + p
			if not lv.has(p):
				if ch == "B" or ch == "O":
					var top := mini(w.size.z, base + int(t.get("wall_levels", 4)))
					for z in range(1, top):
						w.set_v(Vector3i(col.x, col.y, z), W.BRICK if ch == "B" else W.ORE)
				continue
			var feet: int = base + lv[p]
			for z in range(1, feet):  # open-sky layouts start empty: raised ground needs a body
				if w.get_v(Vector3i(col.x, col.y, z)) == W.AIR:
					w.set_v(Vector3i(col.x, col.y, z), W.STONE)
			open_column(w, col, feet, ceiling)
			if STAIRS.has(ch):
				var c := Vector3i(col.x, col.y, feet)
				w.set_v(c, W.STAIR)
				w.stair_dir[w.idx(c)] = STAIRS[ch]
	var deck: Array = t.get("deck", [])
	for y in deck.size():
		for x in (deck[y] as String).length():
			if deck[y][x] == "=":
				var c := Vector3i(at.x + x, at.y + y, base + int(t.deck_level) - 1)
				w.set_v(c, W.PLANK)
				w.natural[w.idx(c)] = 0
	for p: Vector2i in t.get("supports", []):
		w.set_v(Vector3i(at.x + p.x, at.y + p.y, base + lv[p]), W.PROP)
	if t.has("flood"):
		for p: Vector2i in lv:
			if lv[p] == 0:
				w.water[w.idx(Vector3i(at.x + p.x, at.y + p.y, base))] = t.flood


static func open_column(w: W, col: Vector2i, feet: int, ceiling: int) -> void:
	for z in range(feet, ceiling):
		var c := Vector3i(col.x, col.y, z)
		w.set_v(c, W.AIR)
		w.natural[w.idx(c)] = 1


## Bedrock floor and edges; `roofed` adds a bedrock cap so caves have no accidental sky.
static func seal(w: W, walls: bool, roofed: bool) -> void:
	for y in w.size.y:
		for x in w.size.x:
			var edge := x == 0 or y == 0 or x == w.size.x - 1 or y == w.size.y - 1
			for z in w.size.z:
				if z == 0 or (roofed and z == w.size.z - 1) or (walls and edge):
					w.set_v(Vector3i(x, y, z), W.BEDROCK)
