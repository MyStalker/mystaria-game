extends TestCase


func test_grid_conversions() -> void:
	check_eq(Grid.world_to_cell(Vector2(0, 0)), Vector2i(0, 0), "origin")
	check_eq(Grid.world_to_cell(Vector2(31.9, 32.0)), Vector2i(0, 1), "boundary")
	check_eq(Grid.world_to_cell(Vector2(-1, -1)), Vector2i(-1, -1), "negative floors")
	check_eq(Grid.cell_to_world(Vector2i(2, 3)), Vector2(80, 112), "cell centre")


func test_set_terrain_emits_and_clears_damage() -> void:
	var map := TerrainMap.new(Vector2i(4, 4), &"stone")
	var changed: Array = []
	map.cell_changed.connect(func(c: Vector2i) -> void: changed.append(c))
	map.set_damage(Vector2i(1, 1), 3.0)
	check_near(map.get_damage_ratio(Vector2i(1, 1)), 0.75, 0.001, "damage ratio")
	map.set_terrain(Vector2i(1, 1), &"floor")
	check_eq(changed, [Vector2i(1, 1)], "cell_changed emitted once")
	check_eq(map.get_damage(Vector2i(1, 1)), 0.0, "damage cleared on terrain change")
	check(not map.is_solid(Vector2i(1, 1)), "floor not solid")


func test_out_of_bounds_is_solid_bedrock() -> void:
	var map := TerrainMap.new(Vector2i(2, 2), &"floor")
	check(map.is_solid(Vector2i(-1, 0)), "outside is solid")
	check_eq(map.get_terrain(Vector2i(5, 5)).id, &"bedrock", "outside is bedrock")
	map.set_terrain(Vector2i(9, 9), &"stone")  # must not crash


func test_sandbox_map_parses() -> void:
	var map := SandboxMap.build()
	check(map.metadata.has("spawn_cell"), "spawn present")
	check(not map.is_solid(map.metadata.spawn_cell), "spawn is open")
	check((map.metadata.obstacles as Array).size() > 0, "obstacles present")
