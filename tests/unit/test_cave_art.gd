extends TestCase
## The painted cave (features/cave_art): Morrie's approved cave art drawn over the generated
## underground cave. The art must load, dress the same seed the same way every time, leave the
## spawn, ladder and exit clear, and change nothing the game plays on (terrain, collision, route).

const MAIN := preload("res://scenes/main.tscn")
const SEEDS: Array[int] = [12345, 777]


func test_every_sprite_in_the_manifest_loads() -> void:
	var lib := CaveArtLibrary.shared()
	check(lib != null and lib.ppu > 0, "library loaded with a pixel scale")
	var names := lib.names()
	check(names.size() >= 50, "manifest lists the cave sprites (%d)" % names.size())
	for n in names:
		var tex := lib.texture(n)
		check(tex != null, "%s loads" % n)
		var ws := lib.world_size(n)
		check(ws.x > 0 and ws.y > 0, "%s has a world size" % n)
	for flame in [&"flame_lantern", &"flame_torch"]:
		check(lib.flame_frames(flame).size() >= 3, "%s has animation frames" % flame)


func test_same_seed_dresses_the_same_way() -> void:
	for seed in SEEDS:
		var a := CaveDressingPlan.build(CaveGenerator.generate(seed))
		var b := CaveDressingPlan.build(CaveGenerator.generate(seed))
		check_eq(JSON.stringify(_summary(a)), JSON.stringify(_summary(b)), "seed %d repeats exactly" % seed)
	var one := CaveDressingPlan.build(CaveGenerator.generate(SEEDS[0]))
	var two := CaveDressingPlan.build(CaveGenerator.generate(SEEDS[1]))
	check(JSON.stringify(_summary(one)) != JSON.stringify(_summary(two)), "different seeds dress differently")


func test_plan_has_the_demo_landmarks() -> void:
	for seed in SEEDS:
		var map := CaveGenerator.generate(seed)
		var plan := CaveDressingPlan.build(map)
		var kinds := plan.lights.map(func(l: Dictionary) -> StringName: return l.kind)
		check(kinds.has(&"wall_torch"), "seed %d: torch near the start" % seed)
		check(kinds.has(&"oil_lantern"), "seed %d: lantern by the exit" % seed)
		check(plan.pool_cell.x >= 0, "seed %d: alcove pool" % seed)
		check(plan.mine_room >= 0, "seed %d: worked tunnel" % seed)
		var sprites := plan.props.map(func(p: Dictionary) -> StringName: return p.sprite)
		check(sprites.has(&"collapsed_shaft"), "seed %d: collapsed shaft" % seed)


func test_props_keep_the_start_ladder_and_exit_clear() -> void:
	for seed in SEEDS:
		var map := CaveGenerator.generate(seed)
		var plan := CaveDressingPlan.build(map)
		for key in ["spawn_cell", "entrance_cell", "exit_cell"]:
			var c: Variant = map.metadata.get(key)
			if c == null:
				continue
			var radius := 3 if key == "exit_cell" else 2
			for p in plan.props:
				var cell: Vector2i = p.cell
				var near := absi(cell.x - c.x) <= radius and absi(cell.y - c.y) <= radius
				check(not near, "seed %d: %s is not next to %s" % [seed, p.sprite, key])
		for p in plan.props:
			check(not map.is_solid(p.cell), "seed %d: %s stands on open floor" % [seed, p.sprite])


func test_painted_cave_changes_no_terrain_or_collision() -> void:
	# Two runs of the same seed, one painted and one classic, must play on identical ground.
	var painted := await _boot_world(12345, true)
	var classic := await _boot_world(12345, false)
	check(painted.has_art, "painted cave is active underground")
	check(not classic.has_art, "classic cave has no painted art")
	check_eq(painted.cells, classic.cells, "same terrain cells")
	check_eq(painted.collision, classic.collision, "same collision polygons on the terrain tiles")
	check(painted.route, "spawn still reaches the exit on foot")
	check(painted.prop_bodies == 0, "props add no collision bodies")


func test_lights_and_exit_art_are_in_the_scene() -> void:
	SurvivalFeature.reset_persistent_stats()
	var main := MAIN.instantiate()
	add_child(main)
	await physics_frames(3)
	main.start_expedition(12345)
	await physics_frames(3)
	var art := get_tree().get_first_node_in_group(&"cave_art")
	check(art != null, "painted cave node exists")
	var lights := get_tree().get_nodes_in_group(&"cave_light")
	check(lights.size() >= 2, "torch and lantern lit (%d lights)" % lights.size())
	var door: Node = null
	for n in main.world.find_children("*", "", true, false):
		if n.get_script() != null and n.get_script().resource_path.ends_with("exit_door.gd"):
			door = n
	check(door != null and door.get("art") != null, "exit door wears the painted frame")
	main.queue_free()
	await physics_frames(2)


func test_dirt_trim_follows_the_exposed_cap_edge_with_elbows_at_turns() -> void:
	SurvivalFeature.reset_persistent_stats()
	var main := MAIN.instantiate()
	add_child(main)
	await physics_frames(3)
	main.start_expedition(12345)
	await physics_frames(3)
	var art := get_tree().get_first_node_in_group(&"cave_art")
	var trim: CaveWallTrimView = art.trim
	check(trim != null and trim.visible, "the dirt trim is drawn in the painted cave")
	var found := trim.find_corners()
	var outer: Array = found.outer.keys()
	var inner: Array = found.inner.keys()
	check(outer.size() > 0 and inner.size() > 0, "both kinds of turn are found (%d outer, %d inner)" % [outer.size(), inner.size()])
	var quads := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]
	for p in outer:
		var caps := quads.filter(func(q: Vector2i) -> bool: return trim.is_cap(p + q))
		check(caps.size() == 1 or caps.size() == 2, "outer turn %s: a bank sticking out (%d cap cells)" % [p, caps.size()])
		if caps.size() == 2:
			check(caps[0].x != caps[1].x and caps[0].y != caps[1].y, "outer turn %s with two caps only where they touch corner to corner" % p)
	for p in inner:
		var caps := quads.filter(func(q: Vector2i) -> bool: return trim.is_cap(p + q))
		check_eq(caps.size(), 3, "inner turn %s: a notch cut into the bank" % p)
	for p in outer + inner:
		for q in quads:
			check(not trim.walls.is_face(p + q) or not trim.is_cap(p + q), "a far-wall face is never part of the cap")
	main.queue_free()
	await physics_frames(2)


func test_hub_and_practice_room_get_painted_walls_without_cave_props() -> void:
	SurvivalFeature.reset_persistent_stats()
	var main := MAIN.instantiate()
	add_child(main)
	await physics_frames(3)
	for room: String in ["hub", "practice"]:
		if room == "practice":
			main.open_practice_room()
			await physics_frames(3)
		var art: CaveArtFeature = main.world.context.world.features.find_child("CaveArt", false, false)
		check(art != null and art.walls != null, "%s has painted walls" % room)
		if art == null:
			continue
		check(art.library.is_d, "%s uses the D art" % room)
		check(art.prop_nodes.is_empty() and art.light_nodes.is_empty(), "%s has no cave props or lights" % room)
		check(art.ambient == null, "%s is not dimmed" % room)
	main.queue_free()
	await physics_frames(2)


func test_visible_walls_cast_no_light_occluder() -> void:
	var map := TerrainMap.from_rows(PackedStringArray([
		"######",
		"#..###",
		"#..###",
		"######",
		"######",
	]), { ".": &"floor", "#": &"stone" })
	var field := LightOccluderField.new()
	add_child(field)
	field.setup(map)
	var covered := {}
	for occ: LightOccluder2D in field.get_children():
		var p := occ.occluder.polygon
		for y in range(int(p[0].y), int(p[2].y), Grid.TILE_SIZE):
			for x in range(int(p[0].x), int(p[2].x), Grid.TILE_SIZE):
				covered[Grid.world_to_cell(Vector2(x, y))] = true
	for wall: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(3, 1), Vector2i(3, 3), Vector2i(1, 3)]:
		check(not covered.has(wall), "the wall at %s is not shadowed" % wall)
	check(covered.has(Vector2i(4, 1)), "the rock behind the wall still blocks light")
	field.queue_free()


# --- Helpers -----------------------------------------------------------------------------------

func _summary(plan: CaveDressingPlan) -> Dictionary:
	return {
		"decals": plan.decals.map(func(d: Dictionary) -> Array: return [d.sprite, d.cell, d.pos]),
		"props": plan.props.map(func(d: Dictionary) -> Array: return [d.sprite, d.cell, d.pos, d.flip]),
		"lights": plan.lights.map(func(d: Dictionary) -> Array: return [d.kind, d.cell]),
		"themes": plan.room_themes,
	}


func _boot_world(seed: int, painted: bool) -> Dictionary:
	CaveArtFeature.enabled = painted
	SurvivalFeature.reset_persistent_stats()
	var main := MAIN.instantiate()
	add_child(main)
	await physics_frames(3)
	main.start_expedition(seed)
	await physics_frames(3)
	var world: World = main.world
	var map: TerrainMap = world.context.terrain
	var out := {}
	var art := get_tree().get_first_node_in_group(&"cave_art")
	out.has_art = art != null
	var cells := []
	var collision := []
	var tv: TileMapLayer = world.terrain_view.layer
	for c in map.cells():
		cells.append([c, map.get_terrain_index(c)])
		var data := tv.get_cell_tile_data(c)
		if data != null:
			var polys := []
			for i in data.get_collision_polygons_count(0):
				polys.append(data.get_collision_polygon_points(0, i))
			collision.append([c, polys])
	out.cells = JSON.stringify(cells)
	out.collision = JSON.stringify(collision)
	out.route = _route(map, map.metadata.spawn_cell, map.metadata.exit_cell)
	var bodies := 0
	if art != null:
		for p in art.prop_nodes:
			bodies += p.find_children("*", "CollisionObject2D", true, false).size()
	out.prop_bodies = bodies
	main.queue_free()
	await physics_frames(2)
	CaveArtFeature.enabled = true
	return out


func _route(map: TerrainMap, from: Vector2i, to: Vector2i) -> bool:
	var seen := { from: true }
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == to:
			return true
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if not seen.has(n) and map.in_bounds(n) and not map.is_solid(n):
				seen[n] = true
				queue.append(n)
	return false
