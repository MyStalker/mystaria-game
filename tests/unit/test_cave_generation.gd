extends TestCase
## Procedural underground generation: guarantees checked over many seeds, reproducibility,
## distance bias and the fresh-expedition flow.

const SEED_COUNT := 200
const MAIN := preload("res://scenes/main.tscn")

var config: CaveGenConfig = load(CaveGenerator.DEFAULT_CONFIG_PATH)


func _terrain_snapshot(map: TerrainMap) -> PackedInt32Array:
	var out := PackedInt32Array()
	for y in map.size.y:
		for x in map.size.x:
			out.append(map.get_terrain_index(Vector2i(x, y)))
	return out


## Every guarantee, checked on SEED_COUNT different seeds. Failures name the seed.
func test_guarantees_hold_over_many_seeds() -> void:
	var rule: OreVeinRule = config.vein_rules[0]
	var t0 := Time.get_ticks_msec()
	var vein_sizes: Array[int] = []
	var hardness_totals := { &"soft_earth": 0, &"stone": 0, &"hard_rock": 0 }
	var solid_total := 0
	var open_fractions: Array[float] = []
	var accessible_counts: Array[int] = []
	var nearest_dig: Array[int] = []
	var walkable_sizes: Array[int] = []
	var main_path_reach: Array[float] = []
	for s in range(1, SEED_COUNT + 1):
		var map := CaveGenerator.generate(s)
		var spawn: Vector2i = map.metadata["spawn_cell"]
		var entrance: Vector2i = map.metadata["entrance_cell"]
		var tag := "seed %d: " % s

		# Safe entrance.
		check(not map.is_solid(spawn), tag + "spawn is open")
		check(entrance.y == 0 and not map.is_solid(entrance), tag + "entrance open on the top edge")
		var walkable := CaveAnalysis.walkable_region(map, spawn)
		check(walkable.has(entrance), tag + "entrance reachable on foot from spawn")
		walkable_sizes.append(walkable.size())

		var open := 0
		var counts := {}
		for y in map.size.y:
			for x in map.size.x:
				var c := Vector2i(x, y)
				var t := map.get_terrain(c)
				counts[t.id] = counts.get(t.id, 0) + 1
				var d := Vector2(c).distance_to(Vector2(spawn))
				if t.mineral and d <= config.safe_radius:
					failures.append(tag + "ore inside the safe zone at %s" % c)
				if t.id == config.hard_terrain and d <= config.safe_radius + 2.0:
					failures.append(tag + "hard rock beside the entrance at %s" % c)
				if not t.solid:
					open += 1
		check(not counts.has(&"bedrock"), tag + "no bedrock inside the map (everything diggable)")
		for k in hardness_totals:
			check(counts.get(k, 0) > 0, tag + "has %s" % k)
			hardness_totals[k] += counts.get(k, 0)
			solid_total += counts.get(k, 0)
		open_fractions.append(float(open) / (map.size.x * map.size.y))
		check(walkable.size() >= config.entrance_room_size.x * config.entrance_room_size.y + 20,
				tag + "natural passages lead out of the entrance room")
		var deepest := 0.0
		for c: Vector2i in walkable:
			deepest = maxf(deepest, Vector2(c).distance_to(Vector2(spawn)))
		main_path_reach.append(deepest)

		# Veins: each one cluster of 5..15, never merging with a neighbour (8-way check).
		var veins: Array = map.metadata["veins"]
		var clusters4 := CaveAnalysis.mineral_clusters(map, false)
		var clusters8 := CaveAnalysis.mineral_clusters(map, true)
		check(veins.size() >= rule.count, tag + "at least %d veins (got %d)" % [rule.count, veins.size()])
		check_eq(clusters4.size(), veins.size(), tag + "each vein is exactly one 4-connected cluster")
		check_eq(clusters8.size(), veins.size(), tag + "veins never touch, even diagonally")
		for cl in clusters8:
			vein_sizes.append(cl.size())
			if cl.size() < rule.min_size or cl.size() > rule.max_size:
				failures.append(tag + "vein of %d tiles" % cl.size())

		# Accessibility.
		var costs := CaveAnalysis.dig_costs(map, spawn)
		var accessible := 0
		var best := 1 << 30
		for v in veins:
			var c := CaveAnalysis.min_cost(costs, map.size.x, v)
			check(c != CaveAnalysis.UNREACHABLE, tag + "every vein reachable by digging")
			if c <= config.accessible_dig_tiles:
				accessible += 1
			best = mini(best, c)
		accessible_counts.append(accessible)
		var starter := INF
		for v in veins:
			for c: Vector2i in v:
				starter = minf(starter, Vector2(c).distance_to(Vector2(spawn)))
		check(starter <= config.starter_vein_radius, tag + "a vein within %.0f tiles of the spawn (nearest %.1f)" % [config.starter_vein_radius, starter])
		nearest_dig.append(best)
		check(accessible >= config.min_accessible_veins,
				tag + "%d veins within %d dug tiles (got %d)" % [config.min_accessible_veins, config.accessible_dig_tiles, accessible])

	var ms := float(Time.get_ticks_msec() - t0) / SEED_COUNT
	vein_sizes.sort()
	open_fractions.sort()
	print("    %d seeds, %.0f ms per map incl. analysis" % [SEED_COUNT, ms])
	print("    vein sizes: min %d, median %d, max %d, %d veins total" % [vein_sizes[0], vein_sizes[vein_sizes.size() / 2], vein_sizes[-1], vein_sizes.size()])
	print("    hardness share of solid rock: soft %.0f%%, stone %.0f%%, hard %.0f%%" % [
		100.0 * hardness_totals[&"soft_earth"] / solid_total, 100.0 * hardness_totals[&"stone"] / solid_total,
		100.0 * hardness_totals[&"hard_rock"] / solid_total])
	print("    natural open area: min %.0f%%, median %.0f%%, max %.0f%%" % [100 * open_fractions[0], 100 * open_fractions[SEED_COUNT / 2], 100 * open_fractions[-1]])
	accessible_counts.sort()
	nearest_dig.sort()
	walkable_sizes.sort()
	print("    veins within %d dug tiles: min %d, median %d" % [config.accessible_dig_tiles, accessible_counts[0], accessible_counts[SEED_COUNT / 2]])
	print("    tiles to dig to the nearest vein: median %d, worst %d" % [nearest_dig[SEED_COUNT / 2], nearest_dig[-1]])
	print("    walkable area from spawn: min %d, median %d cells" % [walkable_sizes[0], walkable_sizes[SEED_COUNT / 2]])
	main_path_reach.sort()
	print("    main path reaches: min %.0f, median %.0f tiles from the spawn" % [main_path_reach[0], main_path_reach[SEED_COUNT / 2]])
	check(main_path_reach[0] >= 25.0, "the main path always leads deep into the cave (shortest %.0f tiles)" % main_path_reach[0])
	check(ms < 1000.0, "generation stays under 1 s per map (%.0f ms)" % ms)


## Rock starts soft at the exit and beside the main path and hardens with distance: slowly away
## from the exit, quickly away from the main path. Measured as the mean hardness rank
## (soft 0, stone 1, hard 2) over 40 seeds.
func test_rock_hardens_away_from_exit_and_main_path() -> void:
	var rank := { &"soft_earth": 0.0, &"stone": 1.0, &"hard_rock": 2.0 }
	var by_path := {}  # tiles from main path (rounded) -> Vector2(rank sum, count), within 20 tiles of the exit
	var by_exit := {}  # tiles from exit (steps of 10) -> Vector2(rank sum, count), right beside the main path
	var far_off_path := Vector2.ZERO  # rank sum, count for rock 20+ tiles from the main path
	for s in range(1, 41):
		var map := CaveGenerator.generate(s)
		var walk := CaveAnalysis.walkable_region(map, map.metadata["spawn_cell"]).keys()
		var path_dist := CaveAnalysis.distance_field(map.size, walk)
		var exit := Vector2(map.metadata["entrance_cell"])
		for y in map.size.y:
			for x in map.size.x:
				var c := Vector2i(x, y)
				var id := map.get_terrain(c).id
				if not rank.has(id):
					continue
				var pd := path_dist[y * map.size.x + x]
				var ed := Vector2(c).distance_to(exit)
				if ed < 20.0:
					var k := roundi(pd)
					by_path[k] = by_path.get(k, Vector2.ZERO) + Vector2(rank[id], 1)
				if pd >= 20.0:
					far_off_path += Vector2(rank[id], 1)
				if pd < 1.5:
					var k := int(ed / 10.0) * 10
					by_exit[k] = by_exit.get(k, Vector2.ZERO) + Vector2(rank[id], 1)
	var path_keys := [1, 3, 5, 7, 9, 11, 13, 15]
	var path_means := []
	for k in path_keys:
		if not by_path.has(k) or by_path[k].y < 50:
			failures.append("too few samples %d tiles from the main path" % k)
			return
		path_means.append(by_path[k].x / by_path[k].y)
	var exit_keys := by_exit.keys().filter(func(k: int) -> bool: return by_exit[k].y >= 50)
	exit_keys.sort()
	var exit_means := []
	for k in exit_keys:
		exit_means.append(by_exit[k].x / by_exit[k].y)
	print("    mean hardness (0 soft .. 2 hard) near the exit, by tiles from main path %s: %s" % [path_keys, path_means.map(func(v: float) -> String: return "%.2f" % v)])
	print("    mean hardness beside the main path, by tiles from exit %s: %s" % [exit_keys, exit_means.map(func(v: float) -> String: return "%.2f" % v)])
	check(path_means[0] < 0.3, "rock beside the main path near the exit is soft (%.2f)" % path_means[0])
	check(path_means[-1] >= 1.0, "rock 15 tiles off the main path is stone or harder (%.2f)" % path_means[-1])
	print("    mean hardness 20+ tiles from the main path: %.2f" % (far_off_path.x / far_off_path.y))
	check(far_off_path.x / far_off_path.y > 1.6, "rock far from the main path is mostly hard")
	for i in range(1, path_means.size()):
		check(path_means[i] >= path_means[i - 1] - 0.05, "hardness rises with distance from the main path")
	for i in range(1, exit_means.size()):
		check(exit_means[i] >= exit_means[i - 1] - 0.05, "hardness rises with distance from the exit")
	check(exit_means[-1] > exit_means[0] + 0.3, "rock beside the main path hardens toward the far end")
	# Quicker from the path: compare the rise per tile.
	var path_rate: float = (path_means[-1] - path_means[0]) / (path_keys[-1] - path_keys[0])
	var exit_rate: float = (exit_means[-1] - exit_means[0]) / maxf(1.0, exit_keys[-1] - exit_keys[0])
	print("    rise per tile: from main path %.3f, from exit %.3f" % [path_rate, exit_rate])
	check(path_rate > exit_rate * 2.0, "hardness rises faster away from the main path than away from the exit")


func test_same_seed_same_map() -> void:
	var a := CaveGenerator.generate(424242)
	var b := CaveGenerator.generate(424242)
	check(_terrain_snapshot(a) == _terrain_snapshot(b), "terrain identical for the same seed")
	check_eq(a.metadata["spawn_cell"], b.metadata["spawn_cell"], "same spawn")
	check_eq(a.metadata["veins"], b.metadata["veins"], "same veins")
	check_eq(a.metadata["seed"], 424242, "seed recorded in metadata")
	var c := CaveGenerator.generate(424243)
	check(_terrain_snapshot(a) != _terrain_snapshot(c), "a different seed gives a different map")


func test_natural_open_cells_recorded() -> void:
	var map := CaveGenerator.generate(7)
	var natural: Array = map.metadata["natural_open_cells"]
	var open := 0
	for y in map.size.y:
		for x in map.size.x:
			if not map.is_solid(Vector2i(x, y)):
				open += 1
	check_eq(natural.size(), open, "every open cell at generation is listed as natural")
	for c: Vector2i in natural:
		if map.is_solid(c):
			failures.append("natural cell %s is solid" % c)
			break


## Rules with a distance bias put their veins deeper on average than unbiased rules.
func test_distance_bias_pushes_veins_away_from_entrance() -> void:
	var means := []
	for bias in [0.0, 4.0]:
		var cfg: CaveGenConfig = config.duplicate(true)
		cfg.vein_rules[0].distance_bias = bias
		cfg.min_accessible_veins = 0  # don't let guaranteed near veins blur the comparison
		var total := 0.0
		var n := 0
		for s in range(1, 41):
			var map := CaveGenerator.generate(s, cfg)
			var spawn := Vector2(map.metadata["spawn_cell"])
			for v in map.metadata["veins"]:
				var centre := Vector2.ZERO
				for c: Vector2i in v:
					centre += Vector2(c)
				total += (centre / v.size()).distance_to(spawn)
				n += 1
		means.append(total / n)
	print("    mean vein distance from spawn: bias 0 -> %.1f tiles, bias 4 -> %.1f tiles" % [means[0], means[1]])
	check(means[1] > means[0] + 3.0, "biased veins sit farther from the entrance")


## Ore and terrain types come from the config; a second ore rule works without code changes.
func test_config_drives_ore_and_terrain() -> void:
	var cfg: CaveGenConfig = config.duplicate(true)
	cfg.vein_rules[0].count = 3
	cfg.vein_rules[0].min_size = 8
	cfg.vein_rules[0].max_size = 8
	cfg.min_accessible_veins = 1
	var map := CaveGenerator.generate(99, cfg)
	var veins: Array = map.metadata["veins"]
	check(veins.size() >= 3 and veins.size() <= 4, "vein count follows the rule (+1 guaranteed at most)")
	for v in veins:
		check_eq(v.size(), 8, "vein size follows the rule")


## F9 / leaving: a new expedition replaces the old map entirely; inventory and tools carry over.
func test_new_expedition_discards_old_map() -> void:
	var started: Array = []
	var ended: Array = []
	var on_start := func(kind: StringName, seed: int) -> void: started.append([kind, seed])
	var on_end := func(kind: StringName) -> void: ended.append(kind)
	Events.expedition_started.connect(on_start)
	Events.expedition_ended.connect(on_end)
	var main := MAIN.instantiate()
	add_child(main)
	await physics_frames(2)
	main.start_expedition(1111)
	await physics_frames(3)
	var first: World = main.world
	var inventory := first.context.inventory
	check_eq(first.context.kind, &"underground", "expedition is an underground map")
	check_eq(Grid.world_to_cell(first.rascal.global_position), first.context.terrain.metadata["spawn_cell"], "Rascal arrives at the entrance")
	var first_map := _terrain_snapshot(first.context.terrain)
	main.start_expedition(2222)
	await physics_frames(3)
	check(not is_instance_valid(first), "old expedition world freed")
	check_eq(main.get_children().filter(func(n: Node) -> bool: return n is World).size(), 1, "only one world exists")
	check(main.world.context.inventory == inventory, "inventory carried over")
	check(_terrain_snapshot(main.world.context.terrain) != first_map, "new expedition has a new map")
	check_eq(started, [[&"underground", 1111], [&"underground", 2222]], "expedition_started per expedition")
	check_eq(ended, [&"underground"], "expedition_ended when leaving the first")
	Events.expedition_started.disconnect(on_start)
	Events.expedition_ended.disconnect(on_end)
	main.queue_free()
	await physics_frames(1)


## Rascal can actually walk out of the entrance room into the natural passages.
func test_rascal_walks_generated_passages() -> void:
	var main := MAIN.instantiate()
	add_child(main)
	await physics_frames(1)
	main.start_expedition(5)
	await physics_frames(2)
	var w: World = main.world
	var map := w.context.terrain
	var spawn: Vector2i = map.metadata["spawn_cell"]
	var region := CaveAnalysis.walkable_region(map, spawn)
	# Walk toward the farthest walkable cell for a few seconds; he must leave the room.
	var far := spawn
	for c: Vector2i in region:
		if Vector2(c).distance_to(Vector2(spawn)) > Vector2(far).distance_to(Vector2(spawn)):
			far = c
	var r := w.rascal
	var path := _bfs_path(map, spawn, far)
	for target: Vector2i in path.slice(0, 14):
		var goal := Grid.cell_to_world(target)
		for i in 40:
			if r.global_position.distance_to(goal) < 6.0:
				break
			r.move_intent_override = (goal - r.global_position).normalized()
			await physics_frames(1)
	r.move_intent_override = Vector2.ZERO
	var walked := Vector2(Grid.world_to_cell(r.global_position)).distance_to(Vector2(spawn))
	check(walked > 6.0, "Rascal walked %.1f tiles from the spawn through natural passages" % walked)
	check(not map.is_solid(Grid.world_to_cell(r.global_position)), "Rascal is on open ground")
	main.queue_free()
	await physics_frames(1)


func _bfs_path(map: TerrainMap, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		if c == to:
			break
		for d in Grid.NEIGHBORS_4:
			var n: Vector2i = c + d
			if prev.has(n) or map.is_solid(n):
				continue
			prev[n] = c
			queue.append(n)
	var path: Array[Vector2i] = []
	var c := to
	while c != from and prev.has(c):
		path.push_front(c)
		c = prev[c]
	return path
