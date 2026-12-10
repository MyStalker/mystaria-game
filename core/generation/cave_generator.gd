class_name CaveGenerator
extends RefCounted
## Builds a procedural underground expedition map (a TerrainMap) from a seed.
##
##   var map := CaveGenerator.generate(12345)            # default config
##   var map := CaveGenerator.generate(seed, my_config)  # custom CaveGenConfig
##
## Same seed + same config = identical map, so any expedition can be reproduced for debugging.
##
## Steps: entrance room at the top edge -> cellular-automaton caverns -> winding natural tunnels
## linking the entrance to the nearest few caverns -> hardness that starts soft at the exit and
## along the main path and rises with distance from both ->
## ore veins grown as single connected clusters -> accessibility guarantee.
##
## Metadata written to the map:
##   seed, generator, spawn_cell, entrance_cell (the way out), obstacles (empty),
##   natural_open_cells (Array[Vector2i], open before any excavation: natural, stable passages),
##   veins (Array of Array[Vector2i]), vein_terrain (Array[StringName], parallel to veins).

const DEFAULT_CONFIG_PATH := "res://data/config/cave_generation.tres"
const GENERATOR_ID := "caves_v1"
const VEIN_ATTEMPTS := 40
const SEED_CANDIDATES := 12

var config: CaveGenConfig
var rng := RandomNumberGenerator.new()

var _w: int
var _h: int
var _open: PackedByteArray        # 1 = open floor
var _solid_kind: PackedInt32Array # terrain index for solid cells
var _vein_id: PackedInt32Array    # -1 = no vein
var _veins: Array = []            # Array of Array[Vector2i]
var _vein_terrain: Array[StringName] = []
var _spawn: Vector2i
var _path_distance: PackedFloat32Array
var _entrance: Vector2i
var _room: Rect2i
var _max_dist: float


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
	_w = config.map_size.x
	_h = config.map_size.y
	_open = PackedByteArray()
	_open.resize(_w * _h)
	_vein_id = PackedInt32Array()
	_vein_id.resize(_w * _h)
	_vein_id.fill(-1)
	_veins.clear()
	_vein_terrain.clear()

	_place_entrance()
	_grow_caverns()
	_carve(_room)
	_open[_idx(_entrance)] = 1
	_connect_caverns()
	_assign_hardness(seed)

	var natural_open: Array[Vector2i] = []
	for y in _h:
		for x in _w:
			if _open[y * _w + x]:
				natural_open.append(Vector2i(x, y))

	for rule in config.vein_rules:
		for i in rule.count:
			_place_vein(rule, _random_vein_seed(rule))

	var map := _write_map()
	_guarantee_access(map)

	map.metadata["seed"] = seed
	map.metadata["generator"] = GENERATOR_ID
	map.metadata["spawn_cell"] = _spawn
	map.metadata["entrance_cell"] = _entrance
	map.metadata["obstacles"] = [] as Array[Vector2i]
	map.metadata["natural_open_cells"] = natural_open
	map.metadata["veins"] = _veins
	map.metadata["vein_terrain"] = _vein_terrain
	return map


# --- Entrance --------------------------------------------------------------------------------

func _place_entrance() -> void:
	var rs := config.entrance_room_size
	var ex := rng.randi_range(maxi(rs.x, _w / 3), mini(_w - rs.x - 1, _w * 2 / 3))
	_room = Rect2i(ex - rs.x / 2, 1, rs.x, rs.y)
	_entrance = Vector2i(ex, 0)
	_spawn = Vector2i(ex, 1 + rs.y / 2)
	var far := Vector2(_spawn).distance_to(Vector2(0, _h - 1))
	_max_dist = maxf(far, Vector2(_spawn).distance_to(Vector2(_w - 1, _h - 1)))


# --- Natural caverns -------------------------------------------------------------------------

func _grow_caverns() -> void:
	var reserve := _room.grow(3)
	for y in range(2, _h - 2):
		for x in range(2, _w - 2):
			if not reserve.has_point(Vector2i(x, y)) and rng.randf() < config.cavern_open_chance:
				_open[y * _w + x] = 1
	for step in config.cavern_smoothing_steps:
		var next := _open.duplicate()
		for y in range(2, _h - 2):
			for x in range(2, _w - 2):
				if reserve.has_point(Vector2i(x, y)):
					continue
				var solid := 0
				for d in Grid.NEIGHBORS_8:
					var n := Vector2i(x, y) + d
					if n.x < 2 or n.y < 2 or n.x >= _w - 2 or n.y >= _h - 2 or not _open[n.y * _w + n.x]:
						solid += 1
				if solid >= 5:
					next[y * _w + x] = 0
				elif solid <= 3:
					next[y * _w + x] = 1
		_open = next
	# Drop specks, trim halls that are too large, then drop pieces the trim left behind.
	for cavern in _open_components():
		if cavern.size() < config.min_cavern_cells:
			_fill(cavern)
		elif cavern.size() > config.max_cavern_cells:
			_trim(cavern)
	for cavern in _open_components():
		if cavern.size() < config.min_cavern_cells:
			_fill(cavern)


func _trim(cavern: Array) -> void:
	var centre := Vector2.ZERO
	for c: Vector2i in cavern:
		centre += Vector2(c)
	centre /= cavern.size()
	cavern.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_squared_to(centre) < Vector2(b).distance_squared_to(centre))
	_fill(cavern.slice(config.max_cavern_cells))


func _open_components() -> Array:
	var seen := PackedByteArray()
	seen.resize(_w * _h)
	var out: Array = []
	for y in _h:
		for x in _w:
			var i := y * _w + x
			if seen[i] or not _open[i]:
				continue
			var comp: Array[Vector2i] = []
			var stack: Array[Vector2i] = [Vector2i(x, y)]
			seen[i] = 1
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				comp.append(c)
				for d in Grid.NEIGHBORS_4:
					var n: Vector2i = c + d
					if not _in(n):
						continue
					var j := _idx(n)
					if seen[j] or not _open[j]:
						continue
					seen[j] = 1
					stack.append(n)
			out.append(comp)
	return out


# --- Natural tunnels -------------------------------------------------------------------------

## Builds the main path: a winding trunk tunnel from the entrance room down to a cavern about
## `main_path_depth` of the way across the map, joining any caverns it passes through. Then
## `connected_caverns` side branches link the nearest remaining caverns to that network.
func _connect_caverns() -> void:
	var caverns := _caverns_off_network()
	if caverns.is_empty():
		return
	var trunk_end: Array = caverns[0]
	var best_gap := INF
	for cav in caverns:
		var gap := absf(_depth(Vector2i(_centroid(cav).round())) - config.main_path_depth)
		if gap < best_gap:
			best_gap = gap
			trunk_end = cav
	_link(_network_cells(), trunk_end)
	for i in config.connected_caverns:
		caverns = _caverns_off_network()
		if caverns.is_empty():
			return
		var network := _network_cells()
		var best: Array = caverns[0]
		var best_d := INF
		for cav in caverns:
			var centre := _centroid(cav)
			for n in network:
				var d := Vector2(n).distance_squared_to(centre)
				if d < best_d:
					best_d = d
					best = cav
		_link(network, best)


## Tunnels from the network cell nearest to `cavern` into it.
func _link(network: Array[Vector2i], cavern: Array) -> void:
	var centre := _centroid(cavern)
	var from := network[0]
	var fd := INF
	for n in network:
		var d := Vector2(n).distance_squared_to(centre)
		if d < fd:
			fd = d
			from = n
	var target: Vector2i = cavern[0]
	var td := INF
	for c: Vector2i in cavern:
		var d := Vector2(c).distance_squared_to(Vector2(from))
		if d < td:
			td = d
			target = c
	_tunnel(from, target, cavern)


## Open cells walkable from the spawn (the main path so far).
func _network_cells() -> Array[Vector2i]:
	for comp in _open_components():
		if comp.has(_spawn):
			return comp
	return [_spawn]


func _caverns_off_network() -> Array:
	var out: Array = []
	for comp in _open_components():
		if not comp.has(_spawn):
			out.append(comp)
	return out


## Random walk biased toward `target`; carves 1–2 wide. Stops on entering the target cavern.
func _tunnel(from: Vector2i, target: Vector2i, target_cells: Array) -> Array[Vector2i]:
	var lookup := {}
	for c in target_cells:
		lookup[c] = true
	var carved: Array[Vector2i] = []
	var c := from
	var guard := (_w + _h) * 8
	while guard > 0 and not lookup.has(c):
		guard -= 1
		var delta := target - c
		var step := Vector2i.ZERO
		if rng.randf() < config.tunnel_wander:
			step = Grid.NEIGHBORS_4[rng.randi_range(0, 3)]
		elif absi(delta.x) > absi(delta.y) or (absi(delta.x) == absi(delta.y) and rng.randf() < 0.5):
			step = Vector2i(signi(delta.x), 0)
		else:
			step = Vector2i(0, signi(delta.y))
		var n := c + step
		if n.x < 1 or n.y < 1 or n.x >= _w - 1 or n.y >= _h - 1:
			continue
		c = n
		if not _open[_idx(c)]:
			_open[_idx(c)] = 1
			carved.append(c)
		if rng.randf() < config.tunnel_wide_chance:
			var side := c + (Vector2i(0, 1) if step.x != 0 else Vector2i(1, 0))
			if side.x >= 1 and side.y >= 1 and side.x < _w - 1 and side.y < _h - 1 and not _open[_idx(side)]:
				_open[_idx(side)] = 1
				carved.append(side)
	return carved


# --- Hardness --------------------------------------------------------------------------------

func _assign_hardness(seed: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = config.hardness_noise_frequency
	noise.fractal_octaves = 2
	var soft := Defs.terrain_index(config.soft_terrain)
	var medium := Defs.terrain_index(config.medium_terrain)
	var hard := Defs.terrain_index(config.hard_terrain)
	_path_distance = _distance_from_main_path()
	_solid_kind = PackedInt32Array()
	_solid_kind.resize(_w * _h)
	for y in _h:
		for x in _w:
			var cell := Vector2i(x, y)
			var v := Vector2(cell).distance_to(Vector2(_entrance)) * config.exit_hardness_per_tile \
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


## Distance in tiles from every cell to the nearest main-path cell: the open ground walkable from
## the spawn (entrance room, trunk tunnel, side branches and the caverns they join).
func _distance_from_main_path() -> PackedFloat32Array:
	return CaveAnalysis.distance_field(Vector2i(_w, _h), _network_cells())


# --- Ore veins -------------------------------------------------------------------------------

## Picks a start cell, favouring distance from the entrance according to the rule's bias.
func _random_vein_seed(rule: OreVeinRule) -> Vector2i:
	var best := Vector2i(-1, -1)
	var total := 0.0
	var picks: Array[Vector2i] = []
	var weights: Array[float] = []
	for i in SEED_CANDIDATES:
		var c := Vector2i(rng.randi_range(1, _w - 2), rng.randi_range(1, _h - 2))
		if not _can_hold_ore(c, -2):
			continue
		var wgt := pow(0.1 + _depth(c), rule.distance_bias)
		picks.append(c)
		weights.append(wgt)
		total += wgt
	if picks.is_empty():
		return best
	var r := rng.randf() * total
	for i in picks.size():
		r -= weights[i]
		if r <= 0.0:
			return picks[i]
	return picks[-1]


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
	var target := rng.randi_range(rule.min_size, rule.max_size)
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
	if cells.size() < rule.min_size:
		for c in cells:
			_vein_id[_idx(c)] = -1
		return false
	_veins.append(cells)
	_vein_terrain.append(rule.terrain_id)
	return true


## True if `cell` may become ore for vein `id`: inside the map, solid, outside the safe zone,
## not already ore, and not touching (even diagonally) a different vein, so every vein stays a
## separate cluster of the intended size. Pass id = -2 to test for a brand-new vein.
func _can_hold_ore(cell: Vector2i, id: int) -> bool:
	if not _in(cell) or _open[_idx(cell)] or _vein_id[_idx(cell)] != -1:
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
	var map := TerrainMap.new(config.map_size, config.medium_terrain)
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


## 0 at the spawn, 1 at the farthest corner of the map (straight-line distance).
func _depth(cell: Vector2i) -> float:
	return clampf(Vector2(cell).distance_to(Vector2(_spawn)) / _max_dist, 0.0, 1.0)


func _carve(rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_open[y * _w + x] = 1


func _fill(cells: Array) -> void:
	for c: Vector2i in cells:
		_open[_idx(c)] = 0


func _centroid(cells: Array) -> Vector2:
	var s := Vector2.ZERO
	for c: Vector2i in cells:
		s += Vector2(c)
	return s / maxi(1, cells.size())


func _idx(c: Vector2i) -> int:
	return c.y * _w + c.x


func _in(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < _w and c.y < _h
