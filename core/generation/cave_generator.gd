class_name CaveGenerator
extends RefCounted
## Builds a procedural underground expedition map (a TerrainMap) from a seed.
##
##   var map := CaveGenerator.generate(12345)            # default config
##   var map := CaveGenerator.generate(seed, my_config)  # custom CaveGenConfig
##
## Same seed + same config = identical map, so any expedition can be reproduced for debugging.
##
## Layout: an entrance room at the top edge -> one long main path that winds from side to side
## down to an exit door near the bottom, 2–3 tiles wide, opening into rooms where it turns ->
## side rooms off the main path joined by short narrow tunnels, plus sealed pockets found only by
## digging -> rock that starts soft at the entrance and along the main path and hardens with
## distance from both -> ore veins, a few exposed on walls and the rest buried -> accessibility
## guarantees.
##
## Metadata written to the map:
##   seed, generator, spawn_cell, entrance_cell (top opening), exit_cell (exit door),
##   obstacles (empty), natural_open_cells (Array[Vector2i], open before any excavation: natural,
##   stable passages), main_path_cells (Array[Vector2i]), rooms (Array of {centre, kind} with
##   kind &"path", &"side", &"sealed" or &"exit"), veins (Array of Array[Vector2i]),
##   vein_terrain (Array[StringName], parallel to veins), vein_along (Array[float], how far along
##   the path each vein started, 0..1), main_path_screens.

const DEFAULT_CONFIG_PATH := "res://data/config/cave_generation.tres"
const GENERATOR_ID := "caves_v2"
const VEIN_ATTEMPTS := 40
const SEED_SAMPLES := 400

var config: CaveGenConfig
var rng := RandomNumberGenerator.new()

var _w: int
var _h: int
var _open: PackedByteArray        # 1 = open floor
var _main: PackedByteArray        # 1 = part of the main path (entrance room, path, its rooms, exit room)
var _solid_kind: PackedInt32Array # terrain index for solid cells
var _vein_id: PackedInt32Array    # -1 = no vein
var _veins: Array = []            # Array of Array[Vector2i]
var _vein_terrain: Array[StringName] = []
var _rooms: Array = []
var _buried_only := false
var _spawn: Vector2i
var _entrance: Vector2i
var _exit: Vector2i
var _room: Rect2i
var _size: Vector2i
var _max_progress := 1.0
var _vein_along: Array[float] = []
var _path_distance: PackedFloat32Array
var _path_progress: PackedFloat32Array
var _blocks: Vector2i
var _path_blocks := {}


static func generate(seed: int, p_config: CaveGenConfig = null) -> TerrainMap:
	var gen := CaveGenerator.new()
	gen.config = p_config if p_config != null else load(DEFAULT_CONFIG_PATH)
	return gen.build(seed)


## A fresh random seed for a new expedition (not reproducible; log it to reproduce).
static func random_seed() -> int:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r.randi() & 0x7fffffff


func build(seed: int) -> TerrainMap:
	rng.seed = seed
	_size = config.map_size()
	_w = _size.x
	_h = _size.y
	_open = PackedByteArray()
	_open.resize(_w * _h)
	_main = PackedByteArray()
	_main.resize(_w * _h)
	_vein_id = PackedInt32Array()
	_vein_id.resize(_w * _h)
	_vein_id.fill(-1)
	_veins.clear()
	_vein_terrain.clear()
	_vein_along.clear()
	_rooms.clear()

	_place_entrance()
	_build_main_path()
	_measure_from_main_path()
	_build_side_rooms()
	_assign_hardness(seed)

	var natural_open: Array[Vector2i] = []
	for y in _h:
		for x in _w:
			if _open[y * _w + x]:
				natural_open.append(Vector2i(x, y))

	var exposable := _wall_cells_beside_open()
	for rule in config.vein_rules:
		var count := rule.vein_count(config.main_path_screens)
		var exposed := roundi(count * rule.exposed_share)
		for i in count:
			if i < exposed:
				_place_exposed_vein(rule, exposable)
			else:
				_buried_only = true
				_place_vein(rule, _random_vein_seed(rule))
				_buried_only = false

	var map := _write_map()
	_guarantee_access(map)

	map.metadata["seed"] = seed
	map.metadata["generator"] = GENERATOR_ID
	map.metadata["spawn_cell"] = _spawn
	map.metadata["entrance_cell"] = _entrance
	map.metadata["exit_cell"] = _exit
	map.metadata["obstacles"] = [] as Array[Vector2i]
	map.metadata["natural_open_cells"] = natural_open
	map.metadata["main_path_cells"] = _main_cells()
	map.metadata["rooms"] = _rooms
	map.metadata["veins"] = _veins
	map.metadata["vein_terrain"] = _vein_terrain
	map.metadata["vein_along"] = _vein_along
	map.metadata["main_path_screens"] = config.main_path_screens
	return map


# --- Entrance and exit -----------------------------------------------------------------------

func _place_entrance() -> void:
	var rs := config.entrance_room_size
	var ex := rng.randi_range(maxi(rs.x, _w / 3), mini(_w - rs.x - 1, _w * 2 / 3))
	_room = Rect2i(ex - rs.x / 2, 1, rs.x, rs.y)
	_entrance = Vector2i(ex, 0)
	_spawn = Vector2i(ex, 1 + rs.y / 2)
	for y in range(_room.position.y, _room.end.y):
		for x in range(_room.position.x, _room.end.x):
			_set_open(Vector2i(x, y), true)
	_set_open(_entrance, true)


# --- Main path -------------------------------------------------------------------------------

## The map is split into square blocks of `block_size` tiles. The main path is a random walk
## through those blocks that never revisits one and prefers to turn, so it winds back and forth
## and changes direction often without crossing itself. Each step is a 2–3 tile wide tunnel
## between jittered block centres; many blocks along the way hold a room. The last block holds
## the exit door's room.
func _build_main_path() -> void:
	var bs := config.block_size
	_blocks = Vector2i(_w / bs, _h / bs)
	var start := Vector2i(clampi(_spawn.x / bs, 0, _blocks.x - 1), 0)
	var route := _block_route(start, config.path_blocks())
	var pts: Array[Vector2i] = [Vector2i(_spawn.x, _room.end.y - 1)]
	for i in range(1, route.size()):
		pts.append(_block_point(route[i]))
	_path_blocks = {}
	for blk in route:
		_path_blocks[blk] = true
	_exit = pts[-1]
	for i in pts.size() - 1:
		# Each stretch stays inside its two blocks, a tile in from their outer edges, so
		# stretches in neighbouring blocks never merge into shortcuts.
		var clip := _block_rect(route[i]).merge(_block_rect(route[i + 1])).grow(-1)
		if i == 0:
			clip = clip.merge(_room)
		_path_segment(pts[i], pts[i + 1], rng.randi_range(config.path_width_min, config.path_width_max), true, clip)
		if i + 1 < pts.size() - 1 and rng.randf() < config.path_room_chance:
			var rx := rng.randi_range(config.room_radius_min, config.room_radius_max)
			var ry := rng.randi_range(config.room_radius_min, config.room_radius_max)
			_room_blob(pts[i + 1], rx, ry, true, _block_rect(route[i + 1]).grow(-1))
			_rooms.append({ "centre": pts[i + 1], "kind": &"path" })
	# Top up to the minimum number of rooms on the path, at turns that don't have one yet.
	var turns_free: Array = []
	for i in range(1, pts.size() - 1):
		if not _rooms.any(func(room: Dictionary) -> bool: return room.centre == pts[i]):
			turns_free.append(i)
	_shuffle(turns_free)
	while _rooms.size() < config.min_path_rooms and not turns_free.is_empty():
		var i: int = turns_free.pop_back()
		var rx := rng.randi_range(config.room_radius_min, config.room_radius_max)
		var ry := rng.randi_range(config.room_radius_min, config.room_radius_max)
		_room_blob(pts[i], rx, ry, true, _block_rect(route[i]).grow(-1))
		_rooms.append({ "centre": pts[i], "kind": &"path" })
	_room_blob(_exit, 4, 3, true, _block_rect(route[-1]).grow(-1))
	_rooms.append({ "centre": _exit, "kind": &"exit" })


## A point near the middle of a block, kept clear of the block's edges so neighbouring stretches
## of path stay apart.
func _block_rect(blk: Vector2i) -> Rect2i:
	return Rect2i(blk * config.block_size, Vector2i(config.block_size, config.block_size))


func _block_point(blk: Vector2i) -> Vector2i:
	var bs := config.block_size
	var j := maxi(1, bs / 6)
	var c := blk * bs + Vector2i(bs / 2, bs / 2) + Vector2i(rng.randi_range(-j, j), rng.randi_range(-j, j))
	return Vector2i(clampi(c.x, 3, _w - 4), clampi(c.y, 3, _h - 4))


## Self-avoiding random walk over blocks, depth-first with backtracking, aiming for `length`
## blocks and ending in the bottom two rows of blocks. Turns are tried before going straight
## (with probability `path_turn_preference`). Returns the best route found within the budget.
func _block_route(start: Vector2i, length: int) -> Array[Vector2i]:
	var best: Array[Vector2i] = [start]
	for attempt in 30:
		var route := _block_route_attempt(start, length)
		if _route_better(route, best, length):
			best = route
		if best.size() >= length and best[-1].y >= _blocks.y - 2:
			break
	return best


func _block_route_attempt(start: Vector2i, length: int) -> Array[Vector2i]:
	var route: Array[Vector2i] = [start]
	var used := { start: true }
	var best: Array[Vector2i] = route.duplicate()
	var options: Array = [_block_moves(start, Vector2i.ZERO, used)]
	var budget := 2000
	while not options.is_empty() and budget > 0:
		budget -= 1
		var moves: Array = options[-1]
		var done := route.size() >= length and route[-1].y >= _blocks.y - 2
		if moves.is_empty() or route.size() >= length:
			if _route_better(route, best, length):
				best = route.duplicate()
			if done:
				break
			options.pop_back()
			used.erase(route.pop_back())
			continue
		var next: Vector2i = moves.pop_front()
		if used.has(next):
			continue
		var heading := next - route[-1]
		route.append(next)
		used[next] = true
		options.append(_block_moves(next, heading, used))
	return best


## Prefers routes that reach the target length, then ones ending lower on the map.
func _route_better(a: Array[Vector2i], b: Array[Vector2i], length: int) -> bool:
	var la := mini(a.size(), length)
	var lb := mini(b.size(), length)
	if la != lb:
		return la > lb
	return a[-1].y > b[-1].y


func _block_moves(blk: Vector2i, heading: Vector2i, used: Dictionary) -> Array:
	var turns: Array = []
	var straight: Array = []
	for d in Grid.NEIGHBORS_4:
		var n: Vector2i = blk + d
		if n.x < 0 or n.y < 0 or n.x >= _blocks.x or n.y >= _blocks.y or used.has(n):
			continue
		if d == heading:
			straight.append(n)
		else:
			turns.append(n)
	_shuffle(turns)
	# Drift downward overall: going back up is tried last, so the path spreads across the map
	# and ends far from the entrance.
	turns.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - blk).y > (b - blk).y and (b - blk).y < 0)
	if straight.is_empty():
		return turns
	if rng.randf() < config.path_turn_preference:
		return turns + straight
	return straight + turns


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = arr[i]
		arr[i] = arr[j]
		arr[j] = t


## Carves a winding tunnel from `a` to `b`, `width` tiles wide. Always arrives: if the random walk
## runs long it finishes in a straight line.
func _path_segment(a: Vector2i, b: Vector2i, width: int, main: bool, clip := Rect2i()) -> void:
	if clip.size == Vector2i.ZERO:
		clip = Rect2i(1, 1, _w - 2, _h - 2)
	var c := a
	var guard := (_w + _h) * 6
	while c != b:
		var delta := b - c
		var step: Vector2i
		if guard > 0 and rng.randf() < config.tunnel_wander:
			step = Grid.NEIGHBORS_4[rng.randi_range(0, 3)]
		elif absi(delta.x) > absi(delta.y) or (absi(delta.x) == absi(delta.y) and rng.randf() < 0.5):
			step = Vector2i(signi(delta.x), 0)
		else:
			step = Vector2i(0, signi(delta.y))
		guard -= 1
		var n := c + step
		if guard > 0 and not clip.has_point(n):
			continue
		c = n
		_brush(c, width, main, clip)


func _brush(c: Vector2i, width: int, main: bool, clip: Rect2i) -> void:
	var lo := -(width - 1) / 2
	var bounds := clip.intersection(Rect2i(1, 1, _w - 2, _h - 2))
	for dy in range(lo, lo + width):
		for dx in range(lo, lo + width):
			var p := c + Vector2i(dx, dy)
			if bounds.has_point(p) or p == c:
				_set_open(p, main)


## An irregular elliptical room.
func _room_blob(centre: Vector2i, rx: int, ry: int, main: bool, clip := Rect2i()) -> void:
	var bounds := Rect2i(1, 1, _w - 2, _h - 2)
	if clip.size != Vector2i.ZERO:
		bounds = bounds.intersection(clip)
	for dy in range(-ry - 1, ry + 2):
		for dx in range(-rx - 1, rx + 2):
			var p := centre + Vector2i(dx, dy)
			if not bounds.has_point(p):
				continue
			var e := pow(dx / (rx + 0.5), 2.0) + pow(dy / (ry + 0.5), 2.0)
			if e <= 1.0 + (rng.randf() - 0.5) * 0.4:
				_set_open(p, main)


# --- Side rooms ------------------------------------------------------------------------------

## Rooms in blocks the main path doesn't use. Side rooms sit in blocks beside the path and get
## a narrow tunnel back to it; `sealed_rooms` sit anywhere free and have no tunnel.
func _build_side_rooms() -> void:
	var main_cells := _main_cells()
	var beside: Array = []
	var free: Array = []
	for y in _blocks.y:
		for x in _blocks.x:
			var blk := Vector2i(x, y)
			if _path_blocks.has(blk):
				continue
			free.append(blk)
			for d in Grid.NEIGHBORS_4:
				if _path_blocks.has(blk + d):
					beside.append(blk)
					break
	_shuffle(beside)
	_shuffle(free)
	var placed := {}
	var side_rooms := roundi(config.side_rooms_per_screen * config.main_path_screens)
	var sealed_rooms := roundi(config.sealed_rooms_per_screen * config.main_path_screens)
	for k in side_rooms + sealed_rooms:
		var sealed := k >= side_rooms
		var pool: Array = free if sealed else beside
		var blk: Variant = null
		for candidate in pool:
			# Only empty blocks, so a room can't merge with the entrance room or another room.
			if not placed.has(candidate) and not _rect_has_open(_block_rect(candidate).grow(1)):
				blk = candidate
				break
		if blk == null:
			continue
		placed[blk] = true
		var c := _block_point(blk)
		var r := rng.randi_range(config.side_room_radius_min, config.side_room_radius_max)
		_room_blob(c, r, maxi(2, r - rng.randi_range(0, 1)), false, _block_rect(blk).grow(-1))
		_set_open(c, false)
		_rooms.append({ "centre": c, "kind": &"sealed" if sealed else &"side" })
		if not sealed:
			var target := main_cells[0]
			var best := INF
			for m in main_cells:
				var md := Vector2(m).distance_squared_to(Vector2(c))
				if md < best:
					best = md
					target = m
			_path_segment(c, target, 2 if rng.randf() < 0.3 else 1, false,
					_block_rect(blk).merge(_block_rect(_block_of(target))).grow(-1))


func _block_of(c: Vector2i) -> Vector2i:
	return Vector2i(mini(c.x / config.block_size, _blocks.x - 1), mini(c.y / config.block_size, _blocks.y - 1))


func _rect_has_open(rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if _in(Vector2i(x, y)) and _open[y * _w + x]:
				return true
	return false


# --- Hardness --------------------------------------------------------------------------------

## For every cell: distance to the nearest main-path tile (`_path_distance`) and how far along
## the main path from the entrance that tile is (`_path_progress`), both in tiles. One
## multi-source search out from the main path, 8-way steps (1 straight, 1.414 diagonal).
func _measure_from_main_path() -> void:
	var n := _w * _h
	# Progress along the path: walk the main path from the spawn.
	var along := PackedFloat32Array()
	along.resize(n)
	along.fill(-1.0)
	var queue: Array[Vector2i] = [_spawn]
	along[_idx(_spawn)] = 0.0
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in Grid.NEIGHBORS_4:
			var nb: Vector2i = c + d
			if _in(nb) and _main[_idx(nb)] and along[_idx(nb)] < 0.0:
				along[_idx(nb)] = along[_idx(c)] + 1.0
				queue.append(nb)
	_path_distance = PackedFloat32Array()
	_path_distance.resize(n)
	_path_distance.fill(1e9)
	_path_progress = PackedFloat32Array()
	_path_progress.resize(n)
	# Dijkstra-lite: buckets by rounded distance are plenty for this.
	var frontier: Array[Vector2i] = []
	for y in _h:
		for x in _w:
			var i := y * _w + x
			if _main[i]:
				_path_distance[i] = 0.0
				_path_progress[i] = maxf(along[i], 0.0)
				frontier.append(Vector2i(x, y))
	while not frontier.is_empty():
		var next: Array[Vector2i] = []
		for c in frontier:
			var ci := _idx(c)
			for d in Grid.NEIGHBORS_8:
				var nb: Vector2i = c + d
				if not _in(nb):
					continue
				var step := 1.0 if d.x == 0 or d.y == 0 else 1.41421
				var ni := _idx(nb)
				if _path_distance[ci] + step < _path_distance[ni] - 0.001:
					_path_distance[ni] = _path_distance[ci] + step
					_path_progress[ni] = _path_progress[ci]
					next.append(nb)
		frontier = next
	_max_progress = maxf(1.0, along[_idx(_exit)])


## How far along the main path a cell is: 0 at the entrance, 1 at the exit door (cells off the
## path take the value of the nearest path tile).
func _along(cell: Vector2i) -> float:
	return clampf(_path_progress[_idx(cell)] / _max_progress, 0.0, 1.0)


func _assign_hardness(seed: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = config.hardness_noise_frequency
	noise.fractal_octaves = 2
	var soft := Defs.terrain_index(config.soft_terrain)
	var medium := Defs.terrain_index(config.medium_terrain)
	var hard := Defs.terrain_index(config.hard_terrain)
	_solid_kind = PackedInt32Array()
	_solid_kind.resize(_w * _h)
	for y in _h:
		for x in _w:
			var cell := Vector2i(x, y)
			var v := _along(cell) * config.along_path_hardness_at_exit \
					+ _path_distance[y * _w + x] * config.path_hardness_per_tile \
					+ noise.get_noise_2d(x, y) * config.hardness_noise_amount
			# Keep the first few metres around the entrance diggable with a basic pickaxe.
			if Vector2(cell).distance_to(Vector2(_spawn)) <= config.safe_radius + 2.0:
				v = minf(v, config.hard_threshold - 0.01)
			var kind := medium
			if v < config.soft_threshold:
				kind = soft
			elif v > config.hard_threshold:
				kind = hard
			_solid_kind[y * _w + x] = kind


# --- Ore veins -------------------------------------------------------------------------------

## A random start cell inside the rule's window along the path, or (-1, -1) if none was found.
func _random_vein_seed(rule: OreVeinRule) -> Vector2i:
	for i in SEED_SAMPLES:
		var c := Vector2i(rng.randi_range(1, _w - 2), rng.randi_range(1, _h - 2))
		if rule.allows(_along(c), _path_distance[_idx(c)]) and _can_hold_ore(c, -2):
			return c
	return Vector2i(-1, -1)


## Exposed veins start on a wall beside open ground, so part of them shows on a passage or
## room wall.
func _place_exposed_vein(rule: OreVeinRule, candidates: Array[Vector2i]) -> bool:
	var fitting: Array[Vector2i] = []
	for c in candidates:
		if rule.allows(_along(c), _path_distance[_idx(c)]):
			fitting.append(c)
	for attempt in VEIN_ATTEMPTS:
		if fitting.is_empty():
			return false
		if _try_grow(rule, fitting[rng.randi_range(0, fitting.size() - 1)]):
			return true
	return false


func _wall_cells_beside_open() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in _h:
		for x in _w:
			var c := Vector2i(x, y)
			if not _open[y * _w + x] and _touches_open(c):
				out.append(c)
	return out


func _touches_open(c: Vector2i) -> bool:
	for d in Grid.NEIGHBORS_4:
		var n := c + d
		if _in(n) and _open[_idx(n)]:
			return true
	return false


## Grows one vein from `start` as a single 4-connected cluster. Returns false (and changes
## nothing) if it can't reach the rule's minimum size there.
func _place_vein(rule: OreVeinRule, start: Vector2i, attempts: int = VEIN_ATTEMPTS) -> bool:
	for attempt in attempts:
		if start.x >= 0 and _try_grow(rule, start):
			return true
		start = _random_vein_seed(rule)
	return false


func _try_grow(rule: OreVeinRule, start: Vector2i) -> bool:
	var id := _veins.size()
	if not _can_hold_ore(start, id):
		return false
	var along_path := _along(start)
	var sizes := rule.size_range(along_path)
	var target := rng.randi_range(sizes.x, sizes.y)
	var angle := rng.randf() * TAU
	var axis := Vector2(cos(angle), sin(angle))
	var cells: Array[Vector2i] = [start]
	_vein_id[_idx(start)] = id
	while cells.size() < target:
		var frontier: Array[Vector2i] = []
		var weights: Array[float] = []
		var total := 0.0
		for c in cells:
			for d in Grid.NEIGHBORS_4:
				var n: Vector2i = c + d
				if not _can_hold_ore(n, id) or frontier.has(n):
					continue
				var offset := Vector2(n - start)
				var along := absf(offset.normalized().dot(axis)) if offset != Vector2.ZERO else 1.0
				var wgt := 1.0 + rule.elongation * along * along
				frontier.append(n)
				weights.append(wgt)
				total += wgt
		if frontier.is_empty():
			break
		var r := rng.randf() * total
		var pick := frontier[-1]
		for i in frontier.size():
			r -= weights[i]
			if r <= 0.0:
				pick = frontier[i]
				break
		cells.append(pick)
		_vein_id[_idx(pick)] = id
	if cells.size() < sizes.x:
		for c in cells:
			_vein_id[_idx(c)] = -1
		return false
	_veins.append(cells)
	_vein_terrain.append(rule.terrain_id)
	_vein_along.append(along_path)
	return true


## True if `cell` may become ore for vein `id`: inside the map, solid, outside the safe zone,
## not already ore, and not touching (even diagonally) a different vein, so every vein stays a
## separate cluster of the intended size. While placing buried veins, cells touching open
## ground are refused too. Pass id = -2 to test for a brand-new vein.
func _can_hold_ore(cell: Vector2i, id: int) -> bool:
	if not _in(cell) or _open[_idx(cell)] or _vein_id[_idx(cell)] != -1:
		return false
	if _buried_only and _touches_open(cell):
		return false
	if Vector2(cell).distance_to(Vector2(_spawn)) <= config.safe_radius:
		return false
	for d in Grid.NEIGHBORS_8:
		var n := cell + d
		if _in(n):
			var other := _vein_id[_idx(n)]
			if other != -1 and other != id:
				return false
	return true


# --- Accessibility ---------------------------------------------------------------------------

## Makes sure at least `min_accessible_veins` veins can be reached from the spawn by breaking no
## more than `accessible_dig_tiles` tiles, and that one vein lies within `starter_vein_radius`
## of the spawn. Adds veins where needed, always within easy digging reach.
func _guarantee_access(map: TerrainMap) -> void:
	if config.vein_rules.is_empty():
		return
	var rule: OreVeinRule = config.vein_rules[0]
	var costs := CaveAnalysis.dig_costs(map, _spawn)
	var reachable := 0
	var starter := config.starter_vein_radius <= 0.0
	for vein in _veins:
		var c := CaveAnalysis.min_cost(costs, _w, vein)
		if c != CaveAnalysis.UNREACHABLE and c <= config.accessible_dig_tiles:
			reachable += 1
		if not starter and _nearest(vein) <= config.starter_vein_radius:
			starter = true

	if not starter:
		# Candidate starts: diggable soon after arrival, inside the starter radius.
		var near: Array[Vector2i] = []
		for y in _h:
			for x in _w:
				var cell := Vector2i(x, y)
				var cost := costs[y * _w + x]
				var d := Vector2(cell).distance_to(Vector2(_spawn))
				if cost >= 1 and cost <= config.accessible_dig_tiles and d <= config.starter_vein_radius:
					near.append(cell)
		if _grow_from_candidates(rule, near, map):
			reachable += 1

	# Candidate starts: solid cells right beside walkable ground (cost 1).
	var beside: Array[Vector2i] = []
	for y in _h:
		for x in _w:
			if costs[y * _w + x] == 1:
				beside.append(Vector2i(x, y))
	while reachable < config.min_accessible_veins:
		if not _grow_from_candidates(rule, beside, map):
			break
		reachable += 1


## Tries random candidate cells until one grows a full vein; writes it into the map.
func _grow_from_candidates(rule: OreVeinRule, candidates: Array[Vector2i], map: TerrainMap) -> bool:
	for attempt in 200:
		if candidates.is_empty():
			return false
		var start: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
		if _try_grow(rule, start):
			for c: Vector2i in _veins[-1]:
				map.set_terrain(c, rule.terrain_id)
			return true
	return false


func _nearest(cells: Array) -> float:
	var best := INF
	for c: Vector2i in cells:
		best = minf(best, Vector2(c).distance_to(Vector2(_spawn)))
	return best


# --- Helpers ---------------------------------------------------------------------------------

func _write_map() -> TerrainMap:
	var map := TerrainMap.new(_size, config.medium_terrain)
	var floor_id := config.floor_terrain
	for y in _h:
		for x in _w:
			var cell := Vector2i(x, y)
			var i := y * _w + x
			if _open[i]:
				map.set_terrain(cell, floor_id)
			elif _vein_id[i] != -1:
				map.set_terrain(cell, _vein_terrain[_vein_id[i]])
			else:
				map.set_terrain(cell, Defs.terrain_by_index(_solid_kind[i]).id)
	return map


func _set_open(c: Vector2i, main: bool) -> void:
	_open[_idx(c)] = 1
	if main:
		_main[_idx(c)] = 1


func _main_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in _h:
		for x in _w:
			if _main[y * _w + x]:
				out.append(Vector2i(x, y))
	return out


func _idx(c: Vector2i) -> int:
	return c.y * _w + c.x


func _in(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < _w and c.y < _h
