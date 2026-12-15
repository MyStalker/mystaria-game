class_name SurfaceGenerator
extends RefCounted
## Builds the surface mining area: an open meadow with trees, unminable rock outcrops and small,
## visible mineral nodes (coal, Trufula root, iron and adamantite by default). No tunnels: the
## only excavatable terrain is the nodes themselves. Pure simulation, returns a TerrainMap.
##
##   var map := SurfaceGenerator.generate(12345)             # default config
##   var map := SurfaceGenerator.generate(seed, my_config)   # custom SurfaceConfig
##
## The same seed and config always give the same area. Every node is guaranteed to be reachable
## on foot from the arrival point with at least one open side to mine from.
##
## Map metadata written (besides `spawn_cell` and `seed`):
##   `trailhead_cell`  Vector2i: the signpost back home, just below the spawn.
##   `trees`           Array[Vector2i]: tree cells (obstacles placed by the surface feature).
##   `nodes`           Array of Array[Vector2i]: the cells of each mineral node.
##   `node_terrain`    Array[StringName]: each node's terrain id (parallel to `nodes`).
##   `area`            &"surface".

const DEFAULT_CONFIG := preload("res://data/config/surface_mining.tres")
## Layouts are re-rolled (deterministically) if a node ends up walled in by scenery.
const MAX_ATTEMPTS := 8
## Candidate spots compared when placing each node.
const NODE_CANDIDATES := 24

var config: SurfaceConfig
var rng := RandomNumberGenerator.new()
var map: TerrainMap
var spawn: Vector2i
var trailhead: Vector2i
var _node_of := {}          # Vector2i -> node index
var _nodes: Array = []      # Array of Array[Vector2i]
var _node_terrain: Array[StringName] = []
var _trees := {}            # Vector2i -> true
var _max_distance := 1.0


static func generate(seed: int, p_config: SurfaceConfig = null) -> TerrainMap:
	var cfg := p_config if p_config != null else DEFAULT_CONFIG
	for attempt in MAX_ATTEMPTS:
		var gen := SurfaceGenerator.new()
		var m := gen._build(cfg, seed, attempt, true)
		if gen.all_nodes_reachable():
			return m
	# Scenery kept walling nodes in (only possible with extreme settings): drop it.
	var bare := SurfaceGenerator.new()
	return bare._build(cfg, seed, MAX_ATTEMPTS, false)


static func random_seed() -> int:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r.randi() & 0x7fffffff


func _build(cfg: SurfaceConfig, seed: int, attempt: int, scenery: bool) -> TerrainMap:
	config = cfg
	rng.seed = seed if attempt == 0 else hash([seed, attempt])
	var size := Vector2i(maxi(cfg.area_size.x, 12), maxi(cfg.area_size.y, 12))
	map = TerrainMap.new(size, cfg.ground_terrain, cfg.outcrop_terrain)
	spawn = Vector2i(size.x / 2, size.y - 4)
	trailhead = Vector2i(size.x / 2, size.y - 2)
	_max_distance = maxf(1.0, _farthest_distance())

	# Rarest (furthest-out) ore first, so it gets the far spots before commoner ore fills them.
	var rules: Array[SurfaceNodeRule] = cfg.node_rules.duplicate()
	rules.sort_custom(func(a: SurfaceNodeRule, b: SurfaceNodeRule) -> bool:
		return a.min_tiles_from_arrival > b.min_tiles_from_arrival)
	for rule in rules:
		var count := rng.randi_range(rule.nodes_min, maxi(rule.nodes_min, rule.nodes_max))
		for i in count:
			_place_node(rule)

	if scenery:
		for i in cfg.outcrops:
			_place_outcrop()
		for i in cfg.trees:
			_place_tree()

	var tree_list: Array[Vector2i] = []
	for c: Vector2i in _trees:
		tree_list.append(c)
	map.metadata["area"] = &"surface"
	map.metadata["seed"] = seed
	map.metadata["spawn_cell"] = spawn
	map.metadata["trailhead_cell"] = trailhead
	map.metadata["trees"] = tree_list
	map.metadata["nodes"] = _nodes
	map.metadata["node_terrain"] = _node_terrain
	return map


# --- Nodes ----------------------------------------------------------------------------------

func _place_node(rule: SurfaceNodeRule) -> void:
	var min_d := maxf(rule.min_tiles_from_arrival, config.arrival_clearing_tiles + 1.0)
	var best: Variant = null
	var best_score := -INF
	for i in NODE_CANDIDATES:
		var c := Vector2i(rng.randi_range(1, map.size.x - 2), rng.randi_range(1, map.size.y - 2))
		if not _node_cell_ok(c, min_d, -1):
			continue
		var score := lerpf(rng.randf(), _distance(c) / _max_distance, rule.prefer_far)
		if score > best_score:
			best_score = score
			best = c
	if best == null:
		return
	var index := _nodes.size()
	var cells: Array[Vector2i] = [best]
	_node_of[best] = index
	var target := rng.randi_range(maxi(1, rule.tiles_min), maxi(rule.tiles_min, rule.tiles_max))
	while cells.size() < target:
		var options: Array[Vector2i] = []
		for c in cells:
			for off in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
				var n: Vector2i = c + off
				if not _node_of.has(n) and _node_cell_ok(n, min_d, index) and not options.has(n):
					options.append(n)
		if options.is_empty():
			break
		var pick := options[rng.randi_range(0, options.size() - 1)]
		cells.append(pick)
		_node_of[pick] = index
	for c in cells:
		map.set_terrain(c, rule.terrain_id)
	_nodes.append(cells)
	_node_terrain.append(rule.terrain_id)


## A cell may join node `own` (-1 for a new node) when it is inside the area with a one-tile
## margin, far enough from the arrival point, and at least node_gap_tiles from any other node.
func _node_cell_ok(c: Vector2i, min_distance: float, own: int) -> bool:
	if c.x < 1 or c.y < 1 or c.x > map.size.x - 2 or c.y > map.size.y - 2:
		return false
	if _distance(c) < min_distance:
		return false
	var g := config.node_gap_tiles
	for dy in range(-g, g + 1):
		for dx in range(-g, g + 1):
			var n := c + Vector2i(dx, dy)
			if _node_of.has(n) and _node_of[n] != own:
				return false
	return true


# --- Scenery --------------------------------------------------------------------------------

func _place_outcrop() -> void:
	for attempt in 30:
		var start := Vector2i(rng.randi_range(0, map.size.x - 1), rng.randi_range(0, map.size.y - 1))
		if not _scenery_ok(start):
			continue
		var target := rng.randi_range(config.outcrop_size.x, maxi(config.outcrop_size.x, config.outcrop_size.y))
		var cells: Array[Vector2i] = [start]
		map.set_terrain(start, config.outcrop_terrain)
		for step in target * 4:
			if cells.size() >= target:
				break
			var from := cells[rng.randi_range(0, cells.size() - 1)]
			var n: Vector2i = from + [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP][rng.randi_range(0, 3)]
			if _scenery_ok(n):
				cells.append(n)
				map.set_terrain(n, config.outcrop_terrain)
		return


func _place_tree() -> void:
	for attempt in 30:
		var c := Vector2i(rng.randi_range(0, map.size.x - 1), rng.randi_range(0, map.size.y - 1))
		if _scenery_ok(c):
			_trees[c] = true
			return


## Scenery stays on open ground, out of the arrival clearing and clear of every node.
func _scenery_ok(c: Vector2i) -> bool:
	if not map.in_bounds(c) or map.get_terrain(c).id != config.ground_terrain or _trees.has(c):
		return false
	if c == trailhead or _distance(c) <= config.arrival_clearing_tiles:
		return false
	var k := config.node_clearance_tiles
	for dy in range(-k, k + 1):
		for dx in range(-k, k + 1):
			if _node_of.has(c + Vector2i(dx, dy)):
				return false
	return true


# --- Checks ---------------------------------------------------------------------------------

## Open cells reachable on foot from the spawn (4-connected, trees and solid terrain block).
func walkable_from_spawn() -> Dictionary:
	var seen := {spawn: true}
	var queue: Array[Vector2i] = [spawn]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for off in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var n: Vector2i = c + off
			if seen.has(n) or not map.in_bounds(n) or map.is_solid(n) or _trees.has(n):
				continue
			seen[n] = true
			queue.append(n)
	return seen


## True when every node has at least one side Rascal can walk up to.
func all_nodes_reachable() -> bool:
	var reach := walkable_from_spawn()
	if not reach.has(trailhead):
		return false
	for cells: Array in _nodes:
		var ok := false
		for c: Vector2i in cells:
			for off in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
				if reach.has(c + off):
					ok = true
		if not ok:
			return false
	return true


func _distance(c: Vector2i) -> float:
	return Vector2(c - spawn).length()


func _farthest_distance() -> float:
	var corners := [Vector2i.ZERO, Vector2i(map.size.x - 1, 0), Vector2i(0, map.size.y - 1), map.size - Vector2i.ONE]
	var best := 0.0
	for c: Vector2i in corners:
		best = maxf(best, _distance(c))
	return best
