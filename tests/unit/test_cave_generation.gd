extends TestCase
## Procedural underground generation: guarantees checked over many seeds, reproducibility,
## distance bias and the fresh-expedition flow.

const SEED_COUNT := 200
## One screen width at the default zoom (1280 px / (32 px * 2)).
const SCREEN_TILES := 20.0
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
	var screens := config.main_path_screens
	var t0 := Time.get_ticks_msec()
	var vein_sizes: Array[int] = []
	var hardness_totals := { &"soft_earth": 0, &"stone": 0, &"hard_rock": 0 }
	var solid_total := 0
	var open_fractions: Array[float] = []
	var accessible_counts: Array[int] = []
	var nearest_dig: Array[int] = []
	var walkable_sizes: Array[int] = []
	var exit_walks: Array[int] = []
	var exposed_counts: Array[int] = []
	var wide_shares: Array[float] = []
	var path_rooms: Array[int] = []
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

		# Long main path to an exit door, mostly 2+ tiles wide, with rooms; side rooms off it.
		var exit: Vector2i = map.metadata["exit_cell"]
		var walk := _walk_distances(map, spawn)
		check(walk.has(exit), tag + "exit door reachable on foot")
		exit_walks.append(walk.get(exit, 0))
		var main_cells: Array = map.metadata["main_path_cells"]
		var main_set := {}
		for c in main_cells:
			main_set[c] = true
		var wide := 0
		for c: Vector2i in main_cells:
			if _in_open_square(map, c):
				wide += 1
		wide_shares.append(float(wide) / main_cells.size())
		var kinds := {}
		for room in map.metadata["rooms"]:
			kinds[room.kind] = kinds.get(room.kind, 0) + 1
			if room.kind == &"side":
				check(walk.has(room.centre), tag + "side room %s joined to the path" % room.centre)
			elif room.kind == &"sealed":
				check(not walk.has(room.centre), tag + "sealed room %s has no tunnel" % room.centre)
		path_rooms.append(kinds.get(&"path", 0))
		var want_side := roundi(config.side_rooms_per_screen * screens)
		check(kinds.get(&"side", 0) >= want_side - 1, tag + "side rooms placed (%d of %d)" % [kinds.get(&"side", 0), want_side])

		# Veins: each one cluster within its rule's size range for its depth, in its rule's window,
		# never merging with a neighbour (8-way check).
		var veins: Array = map.metadata["veins"]
		var vein_terrain: Array = map.metadata["vein_terrain"]
		var vein_along: Array = map.metadata["vein_along"]
		var clusters4 := CaveAnalysis.mineral_clusters(map, false)
		var clusters8 := CaveAnalysis.mineral_clusters(map, true)
		check_eq(clusters4.size(), veins.size(), tag + "each vein is exactly one 4-connected cluster")
		check_eq(clusters8.size(), veins.size(), tag + "veins never touch, even diagonally")
		var path_dist := CaveAnalysis.distance_field(map.size, main_cells)
		var want_exposed := 0
		var want_buried := 0
		for rule: OreVeinRule in config.vein_rules:
			var n := 0
			for i in veins.size():
				if vein_terrain[i] == rule.terrain_id:
					n += 1
					var sizes := rule.size_range(vein_along[i])
					var size: int = veins[i].size()
					vein_sizes.append(size)
					if size < sizes.x or size > sizes.y:
						failures.append(tag + "%s vein of %d tiles at %.2f along (allowed %s)" % [rule.terrain_id, size, vein_along[i], sizes])
					var start: Vector2i = veins[i][0]
					if not rule.allows(vein_along[i], path_dist[start.y * map.size.x + start.x]):
						failures.append(tag + "%s vein outside its window (%.2f along, %.1f tiles off the path)" % [rule.terrain_id, vein_along[i], path_dist[start.y * map.size.x + start.x]])
			var count := rule.vein_count(screens)
			check(n >= count, tag + "%d %s veins (got %d)" % [count, rule.terrain_id, n])
			want_exposed += roundi(count * rule.exposed_share)
			want_buried += count - roundi(count * rule.exposed_share)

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
		var exposed := 0
		var buried := 0
		for v in veins:
			var shows := false
			for c: Vector2i in v:
				for d in Grid.NEIGHBORS_4:
					if map.in_bounds(c + d) and not map.is_solid(c + d):
						shows = true
			if shows:
				exposed += 1
			else:
				buried += 1
		exposed_counts.append(exposed)
		check(exposed >= want_exposed, tag + "at least %d veins exposed on walls (got %d)" % [want_exposed, exposed])
		check(buried >= want_buried, tag + "at least %d veins fully buried (got %d)" % [want_buried, buried])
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
	exit_walks.sort()
	wide_shares.sort()
	path_rooms.sort()
	exposed_counts.sort()
	print("    shortest walk from entrance to exit door: min %d, median %d, max %d tiles (%.1f / %.1f / %.1f screens)" % [
		exit_walks[0], exit_walks[SEED_COUNT / 2], exit_walks[-1],
		exit_walks[0] / SCREEN_TILES, exit_walks[SEED_COUNT / 2] / SCREEN_TILES, exit_walks[-1] / SCREEN_TILES])
	print("    main path tiles inside a 2x2 open square: min %.0f%%, median %.0f%%" % [100 * wide_shares[0], 100 * wide_shares[SEED_COUNT / 2]])
	print("    rooms on the main path: min %d, median %d" % [path_rooms[0], path_rooms[SEED_COUNT / 2]])
	print("    exposed veins: min %d, median %d" % [exposed_counts[0], exposed_counts[SEED_COUNT / 2]])
	var median_screens := exit_walks[SEED_COUNT / 2] / SCREEN_TILES
	check(absf(median_screens - screens) <= 1.0, "median main path about %.0f screens (%.1f)" % [screens, median_screens])
	check(exit_walks[0] / SCREEN_TILES >= screens * 0.7, "no main path much shorter than asked (%.1f screens)" % (exit_walks[0] / SCREEN_TILES))
	check(wide_shares[0] >= 0.9, "main path is 2+ tiles wide almost everywhere")
	check(path_rooms[0] >= config.min_path_rooms, "every main path passes through at least %d rooms" % config.min_path_rooms)
	check(ms < 1000.0, "generation stays under 1 s per map (%.0f ms)" % ms)


## Rock starts soft at the exit and beside the main path and hardens with distance: slowly away
## from the exit, quickly away from the main path. Measured as the mean hardness rank
## (soft 0, stone 1, hard 2) over 40 seeds.
func test_rock_hardens_away_from_entrance_and_main_path() -> void:
	var rank := { &"soft_earth": 0.0, &"stone": 1.0, &"hard_rock": 2.0 }
	var by_path := {}  # tiles from main path (rounded) -> Vector2(rank sum, count), first 30% of the path
	var by_progress := {}  # share of the path walked (steps of 0.2) -> Vector2(rank sum, count), walls of the path
	var far_off_path := Vector2.ZERO  # rank sum, count for rock 20+ tiles from the main path
	for s in range(1, 41):
		var map := CaveGenerator.generate(s)
		var main: Array = map.metadata["main_path_cells"]
		var path_dist := CaveAnalysis.distance_field(map.size, main)
		var walk := _walk_distances(map, map.metadata["spawn_cell"])
		var path_len := float(walk[map.metadata["exit_cell"]])
		# Progress of each map cell = walking distance of the nearest main-path cell (8-way spread).
		var progress := {}
		var frontier: Array = []
		for c: Vector2i in main:
			progress[c] = walk.get(c, 0)
			frontier.append(c)
		while not frontier.is_empty():
			var next: Array = []
			for c: Vector2i in frontier:
				for d in Grid.NEIGHBORS_8:
					var n: Vector2i = c + d
					if map.in_bounds(n) and not progress.has(n):
						progress[n] = progress[c]
						next.append(n)
			frontier = next
		for y in map.size.y:
			for x in map.size.x:
				var c := Vector2i(x, y)
				var id := map.get_terrain(c).id
				if not rank.has(id):
					continue
				var pd := path_dist[y * map.size.x + x]
				var pr: float = minf(progress[c] / path_len, 0.999)
				if pd >= 20.0:
					far_off_path += Vector2(rank[id], 1)
				if pr < 0.3:
					var k := roundi(pd)
					by_path[k] = by_path.get(k, Vector2.ZERO) + Vector2(rank[id], 1)
				if pd < 1.5:
					var k := int(pr * 5) * 20
					by_progress[k] = by_progress.get(k, Vector2.ZERO) + Vector2(rank[id], 1)
	var path_keys := [1, 3, 5, 7, 9, 11, 13]
	var path_means := []
	for k in path_keys:
		if not by_path.has(k) or by_path[k].y < 50:
			failures.append("too few samples %d tiles from the main path" % k)
			return
		path_means.append(by_path[k].x / by_path[k].y)
	var prog_keys := by_progress.keys().filter(func(k: int) -> bool: return by_progress[k].y >= 50)
	prog_keys.sort()
	var prog_means := []
	for k in prog_keys:
		prog_means.append(by_progress[k].x / by_progress[k].y)
	print("    mean hardness (0 soft .. 2 hard) in the first 30%% of the path, by tiles from main path %s: %s" % [path_keys, path_means.map(func(v: float) -> String: return "%.2f" % v)])
	print("    mean hardness of the main path's walls, by %% of the path walked %s: %s" % [prog_keys, prog_means.map(func(v: float) -> String: return "%.2f" % v)])
	print("    mean hardness 20+ tiles from the main path: %.2f (%d tiles)" % [far_off_path.x / maxf(1.0, far_off_path.y), far_off_path.y])
	check(path_means[0] < 0.3, "the main path's walls near the entrance are soft (%.2f)" % path_means[0])
	check(path_means[-1] >= 1.0, "rock 13 tiles off the main path is stone or harder (%.2f)" % path_means[-1])
	if far_off_path.y >= 50:
		check(far_off_path.x / far_off_path.y > 1.6, "rock far from the main path is mostly hard")
	for i in range(1, path_means.size()):
		check(path_means[i] >= path_means[i - 1] - 0.05, "hardness rises with distance from the main path")
	for i in range(1, prog_means.size()):
		check(prog_means[i] >= prog_means[i - 1] - 0.1, "hardness rises with distance walked along the path")
	check(prog_means[-1] > prog_means[0] + 0.5, "the main path's walls harden toward the exit door")
	var path_rate: float = (path_means[-1] - path_means[0]) / (path_keys[-1] - path_keys[0])
	# Per tile along the path, using the median path length of these caves (~100 tiles).
	var prog_rate: float = (prog_means[-1] - prog_means[0]) / maxf(1.0, (prog_keys[-1] - prog_keys[0]) / 100.0 * config.main_path_screens * SCREEN_TILES)
	print("    rise per tile: away from the main path %.3f, along it %.4f" % [path_rate, prog_rate])
	check(path_rate > prog_rate * 2.0, "hardness rises faster away from the main path than along it")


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


## Ore by depth over 60 seeds: coal commonest with the biggest veins; Trufula root and iron less
## common with smaller veins, and as rare as each other; adamantite rare, 1-3 tiles and only near
## the end; veins grow along the path.
func test_ore_types_rarity_and_depth() -> void:
	var stats := {}  # terrain id -> {count, size_sum, near: Vector2(sum, n), far: Vector2(sum, n), min_along}
	for s in range(1, 61):
		var map := CaveGenerator.generate(s)
		var veins: Array = map.metadata["veins"]
		for i in veins.size():
			var id: StringName = map.metadata["vein_terrain"][i]
			var along: float = map.metadata["vein_along"][i]
			var size: int = veins[i].size()
			if not stats.has(id):
				stats[id] = { "count": 0, "size": 0, "near": Vector2.ZERO, "far": Vector2.ZERO, "min_along": 1.0, "max_size": 0 }
			var st: Dictionary = stats[id]
			st.count += 1
			st.size += size
			st.max_size = maxi(st.max_size, size)
			st.min_along = minf(st.min_along, along)
			if along < 0.33:
				st.near += Vector2(size, 1)
			elif along > 0.66:
				st.far += Vector2(size, 1)
	for id in [&"coal_ore_rock", &"trufula_root_rock", &"iron_ore_rock", &"adamantite_ore_rock"]:
		var st: Dictionary = stats.get(id, { "count": 0, "size": 0, "near": Vector2.ZERO, "far": Vector2.ZERO, "min_along": 1.0, "max_size": 0 })
		print("    %s: %.1f veins per cave, mean size %.1f, largest %d; near the entrance %.1f, near the exit %.1f; earliest at %.2f along" % [
			id, st.count / 60.0, float(st.size) / maxi(1, st.count), st.max_size,
			st.near.x / maxf(1.0, st.near.y), st.far.x / maxf(1.0, st.far.y), st.min_along])
	var coal: Dictionary = stats[&"coal_ore_rock"]
	var trufula: Dictionary = stats[&"trufula_root_rock"]
	var iron: Dictionary = stats[&"iron_ore_rock"]
	var adamantite: Dictionary = stats[&"adamantite_ore_rock"]
	for st in [trufula, iron]:
		check(coal.count > st.count and st.count > adamantite.count, "coal commonest, then Trufula root and iron, then adamantite")
		check(float(coal.size) / coal.count > float(st.size) / st.count, "Trufula root and iron veins smaller than coal")
		check(st.count >= 60, "every cave has Trufula root and iron")
	# "As rare as": the same number of veins and the same amount to mine, within a tenth.
	check(absf(iron.count - trufula.count) <= 0.1 * trufula.count,
			"iron has as many veins as Trufula root (%d vs %d)" % [iron.count, trufula.count])
	check(absf(iron.size - trufula.size) <= 0.1 * trufula.size,
			"iron has as many tiles as Trufula root (%d vs %d)" % [iron.size, trufula.size])
	check(adamantite.max_size <= 3, "adamantite veins are 1-3 tiles")
	check(adamantite.min_along >= 0.75 - 0.001, "adamantite only in the last quarter of the path")
	check(adamantite.count >= 60, "every cave has an adamantite vein")
	for st in [coal, trufula, iron]:
		check(st.far.x / st.far.y > st.near.x / st.near.y + 2.0, "veins are larger deeper along the path")
	for old in [&"copper_ore_rock", &"ruby_ore_rock", &"diamond_ore_rock"]:
		check(not stats.has(old), "no %s" % old)


## The cave config lists exactly the four approved materials, coal first (the first rule also
## supplies the guaranteed veins by the entrance), with iron on the same settings as Trufula root
## apart from seam shape.
func test_cave_ore_rules_match_the_approved_materials() -> void:
	var ids: Array[StringName] = []
	var by_id := {}
	for r: OreVeinRule in config.vein_rules:
		ids.append(r.terrain_id)
		by_id[r.terrain_id] = r
	check_eq(ids, [&"coal_ore_rock", &"trufula_root_rock", &"iron_ore_rock", &"adamantite_ore_rock"] as Array[StringName], "vein rules")
	var t: OreVeinRule = by_id[&"trufula_root_rock"]
	var i: OreVeinRule = by_id[&"iron_ore_rock"]
	check_eq([i.veins_per_screen, i.min_veins, i.appears_from, i.appears_until, i.max_tiles_from_path, i.size_at_entrance, i.size_at_exit, i.exposed_share],
			[t.veins_per_screen, t.min_veins, t.appears_from, t.appears_until, t.max_tiles_from_path, t.size_at_entrance, t.size_at_exit, t.exposed_share],
			"iron is as rare as Trufula root")
	check(t.elongation > i.elongation, "Trufula root runs in longer seams than iron")


## Path length follows `main_path_screens`, so "make caves N screens long" is one number.
func test_path_length_follows_config() -> void:
	var lengths := {}
	for screens in [3.0, 10.0]:
		var cfg: CaveGenConfig = config.duplicate(true)
		cfg.main_path_screens = screens
		var walks: Array[int] = []
		for s in range(1, 21):
			var map := CaveGenerator.generate(s, cfg)
			walks.append(_walk_distances(map, map.metadata["spawn_cell"])[map.metadata["exit_cell"]])
		walks.sort()
		lengths[screens] = walks[10] / SCREEN_TILES
	print("    median main path: asked 3 -> %.1f screens, asked 10 -> %.1f screens" % [lengths[3.0], lengths[10.0]])
	check(absf(lengths[3.0] - 3.0) <= 1.0, "3-screen caves about 3 screens")
	check(absf(lengths[10.0] - 10.0) <= 1.5, "10-screen caves about 10 screens")


## A new ore type is only a new rule (no code changes); counts and sizes follow the rule.
func test_config_drives_ore_and_terrain() -> void:
	var cfg: CaveGenConfig = config.duplicate(true)
	var extra := OreVeinRule.new()
	extra.terrain_id = &"hard_rock"  # any terrain works as a stand-in for a new ore
	cfg.vein_rules = [cfg.vein_rules[0], extra] as Array[OreVeinRule]
	cfg.vein_rules[0].veins_per_screen = 0.6
	cfg.vein_rules[0].min_veins = 3
	cfg.vein_rules[0].size_at_entrance = Vector2i(8, 8)
	cfg.vein_rules[0].size_at_exit = Vector2i(8, 8)
	extra.veins_per_screen = 0.0
	extra.min_veins = 0
	cfg.min_accessible_veins = 1
	cfg.starter_vein_radius = 0.0
	var map := CaveGenerator.generate(99, cfg)
	var veins: Array = map.metadata["veins"]
	check(veins.size() >= 3 and veins.size() <= 4, "vein count follows the rule (+1 guaranteed at most), got %d" % veins.size())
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


## The exit door sits at the end of the main path; using it discards the cave and returns to the
## start area. F9 afterwards gives a brand-new cave.
func test_exit_door_returns_to_start_area() -> void:
	var ended: Array = []
	var on_end := func(kind: StringName) -> void: ended.append(kind)
	Events.expedition_ended.connect(on_end)
	var main := MAIN.instantiate()
	add_child(main)
	await physics_frames(2)
	check(main.world.features.get_node_or_null("Expedition") == null, "no exit door in the start area")
	main.start_expedition(31337)
	await physics_frames(2)
	var cave: World = main.world
	var feature: Node = cave.features.get_node("Expedition")
	var exit_cell: Vector2i = cave.context.terrain.metadata["exit_cell"]
	check(feature.door != null and Grid.world_to_cell(feature.door.position) == exit_cell, "door placed at the exit cell")
	check(not feature.door_in_range(), "door out of reach from the entrance")
	cave.rascal.global_position = Grid.cell_to_world(exit_cell)
	await physics_frames(2)
	await get_tree().process_frame
	await get_tree().process_frame
	check(feature.door_in_range() and feature._prompt.visible, "prompt shows beside the door")
	feature.leave()
	await physics_frames(3)
	check(not is_instance_valid(cave), "cave discarded")
	check_eq(main.world.context.kind, &"sandbox", "back in the start area")
	check_eq(ended, [&"underground"], "expedition_ended fired once")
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


## Shortest walking distance (4-way steps over open ground) from `from` to every reachable cell.
func _walk_distances(map: TerrainMap, from: Vector2i) -> Dictionary:
	var dist := { from: 0 }
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in Grid.NEIGHBORS_4:
			var n: Vector2i = c + d
			if not dist.has(n) and map.in_bounds(n) and not map.is_solid(n):
				dist[n] = dist[c] + 1
				queue.append(n)
	return dist


## True if `c` lies in some fully open 2x2 square (the passage there is at least 2 wide).
func _in_open_square(map: TerrainMap, c: Vector2i) -> bool:
	for o in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
		var p: Vector2i = c + o
		if not map.is_solid(p) and not map.is_solid(p + Vector2i(1, 0)) \
				and not map.is_solid(p + Vector2i(0, 1)) and not map.is_solid(p + Vector2i(1, 1)):
			return true
	return false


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
