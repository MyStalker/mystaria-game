extends TestCase
## Line of sight, monochrome memory, concealment and the minimap (features/visibility).

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "$": &"iron_ore_rock", ",": &"soft_earth", "S": &"floor" }

## Two rooms split by a one-tile stone wall; ore hidden in the far room and inside the rock.
const TWO_ROOMS := [
	"###########",
	"#...#.....#",
	"#.S.#..$..#",
	"#...#.....#",
	"####$######",
	"###########",
]

var world: World


func _map(rows: Array) -> TerrainMap:
	var map := TerrainMap.from_rows(PackedStringArray(rows), LEGEND)
	for y in rows.size():
		var x: int = rows[y].find("S")
		if x >= 0:
			map.metadata["spawn_cell"] = Vector2i(x, y)
	return map


func _eye(cell: Vector2i, offset := Vector2(0.5, 0.5)) -> Vector2:
	return (Vector2(cell) + offset) * Grid.TILE_SIZE


func _make_world(rows: Array, kind: StringName = &"underground") -> World:
	world = WORLD.instantiate()
	add_child(world)
	world.start(_map(rows), kind)
	return world


func _feature() -> Node:
	return get_tree().get_first_node_in_group(&"visibility")


func _teardown() -> void:
	if world != null:
		world.free()
		world = null


# --- Simulation ----------------------------------------------------------------------------

func test_walls_block_sight_and_hidden_ore_stays_hidden() -> void:
	var map := _map(TWO_ROOMS)
	var vis := VisibilityMap.new(map)
	vis.update(_eye(Vector2i(2, 2)))
	check(vis.is_visible(Vector2i(1, 1)) and vis.is_visible(Vector2i(3, 3)), "own room visible")
	check(vis.is_visible(Vector2i(4, 2)), "dividing wall face visible")
	check(vis.is_visible(Vector2i(0, 0)), "room corner wall visible")
	for cell in [Vector2i(5, 2), Vector2i(7, 2), Vector2i(9, 1), Vector2i(10, 2)]:
		check_eq(vis.get_state(cell), VisibilityMap.UNSEEN, "far room %s concealed" % cell)
	check(not vis.is_explored(Vector2i(7, 2)), "ore in far room concealed")
	# Ore one tile inside the rock below the floor: the stone above it is visible, it is not.
	check(vis.is_visible(Vector2i(4, 4)), "ore cell exposed at the room's corner is visible")
	check(not vis.is_explored(Vector2i(4, 5)), "rock behind the wall face concealed")
	check_eq(vis.remembered_terrain_index(Vector2i(7, 2)), VisibilityMap.NO_SNAPSHOT, "no snapshot of unseen ore")


func test_second_layer_of_rock_never_visible_from_any_position() -> void:
	# Every eye position inside the corridor that Rascal can occupy (>= 9 px from walls).
	var rows := [
		"######################",
		"######################",
		"#....................#",
		"######################",
		"######################",
	]
	var map := _map(rows)
	var vis := VisibilityMap.new(map)
	var leaks := 0
	for x in range(1, 21):
		for oy in [9.0, 16.0, 23.0]:
			for ox in [9.0, 16.0, 23.0]:
				vis.update(Vector2(x * 32 + ox, 2 * 32 + oy))
				for cx in range(-1, 23):
					for cy in [-1, 0, 4, 5]:
						if vis.is_visible(Vector2i(cx, cy)):
							leaks += 1
	check_eq(leaks, 0, "no cell beyond the corridor's wall faces is ever visible")


func test_long_corridor_walls_visible_from_off_centre_eye() -> void:
	var rows := [
		"##############################",
		"#............................#",
		"##############################",
	]
	var vis := VisibilityMap.new(_map(rows))
	# Eye hugging the north wall; the south wall far down the corridor must still be seen.
	vis.update(Vector2(1 * 32 + 16, 1 * 32 + 9))
	for x in range(1, 29):
		check(vis.is_visible(Vector2i(x, 2)), "south wall %d visible" % x)
		check(vis.is_visible(Vector2i(x, 0)), "north wall %d visible" % x)
		check(vis.is_visible(Vector2i(x, 1)), "corridor %d visible" % x)


func test_no_sight_through_diagonal_crack() -> void:
	# Walls (3,2) and (2,3) touch only at a corner: the two rooms must stay separate to the eye
	# from every position Rascal can take in the first room.
	var rows := [
		"######",
		"#..###",
		"#..###",
		"###..#",
		"###..#",
		"######",
	]
	var vis := VisibilityMap.new(_map(rows))
	var seen_through := 0
	for cell in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]:
		for off in [Vector2(0.29, 0.29), Vector2(0.5, 0.5), Vector2(0.71, 0.71), Vector2(0.71, 0.29), Vector2(0.29, 0.71), Vector2(0.6, 0.7)]:
			vis.update(_eye(cell, off))
			for target in [Vector2i(3, 3), Vector2i(4, 3), Vector2i(3, 4), Vector2i(4, 4)]:
				if vis.is_visible(target):
					seen_through += 1
	check_eq(seen_through, 0, "no sight through the diagonal crack")


func test_diagonal_corner_between_two_walls_blocks() -> void:
	# Classic diagonal gap: walls at (2,1) and (1,2) touch at the corner of (1,1) and (2,2).
	var rows := [
		"#####",
		"#.#.#",
		"##..#",
		"#...#",
		"#####",
	]
	var vis := VisibilityMap.new(_map(rows))
	vis.update(_eye(Vector2i(1, 1)))
	check(not vis.is_visible(Vector2i(2, 2)), "cannot see past a corner where two walls touch")
	check(not vis.is_visible(Vector2i(3, 3)), "nor further along the diagonal")
	check(vis.is_visible(Vector2i(2, 1)) and vis.is_visible(Vector2i(1, 2)), "the two touching walls are seen")


func test_flood_finds_nearly_every_visible_cell() -> void:
	# The flood fill is checked against a brute-force test of every cell in range. It may find a
	# few more (cells crossed by a clear sight line, room-corner walls). It may miss a cell seen
	# only through a hairline sliver at a grazing angle; that errs toward hiding, never revealing,
	# so we only require misses to be rare.
	var map := SandboxMap.build()
	var vis := VisibilityMap.new(map, 32.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var eyes := 0
	var missed := 0
	var total := 0
	while eyes < 60:
		var cell := Vector2i(rng.randi_range(0, map.size.x - 1), rng.randi_range(0, map.size.y - 1))
		if map.is_solid(cell):
			continue
		eyes += 1
		var eye := _eye(cell, Vector2(rng.randf_range(0.28, 0.72), rng.randf_range(0.28, 0.72)))
		vis.update(eye)
		var o := eye / Grid.TILE_SIZE
		for y in range(-1, map.size.y + 1):
			for x in range(-1, map.size.x + 1):
				var c := Vector2i(x, y)
				if (Vector2(c) + Vector2(0.5, 0.5) - o).length() > 32.0:
					continue
				if vis.cell_visible_from(o, c):
					total += 1
					if not vis.is_visible(c):
						missed += 1
	print("        flood missed %d of %d visible cells over %d eye positions" % [missed, total, eyes])
	check(total > 1000, "sample is meaningful")
	check(missed * 100 <= total, "misses under 1%% (%d of %d)" % [missed, total])


func test_sight_extent_limits_open_space() -> void:
	var map := TerrainMap.new(Vector2i(60, 5), &"floor")
	var vis := VisibilityMap.new(map, 10.0)
	vis.update(_eye(Vector2i(2, 2)))
	check(vis.is_visible(Vector2i(11, 2)), "inside extent visible")
	check(not vis.is_visible(Vector2i(14, 2)), "beyond extent not visible")


func test_memory_is_monochrome_snapshot_not_live() -> void:
	var map := _map(TWO_ROOMS)
	var vis := VisibilityMap.new(map)
	var log: Array = []
	vis.changed.connect(func(cells: Array[Vector2i]) -> void: log.append(cells.size()))
	vis.update(_eye(Vector2i(2, 2)))
	map.set_terrain(Vector2i(4, 2), &"floor")  # open the wall: now the far room can be seen
	check(vis.needs_update(), "a visible change requests an update")
	vis.update(_eye(Vector2i(2, 2)))
	check(vis.is_visible(Vector2i(7, 2)), "ore seen through the new opening")
	# Walk to the far room's east end and block the opening behind Rascal.
	vis.update(_eye(Vector2i(9, 1)))
	map.set_terrain(Vector2i(4, 2), &"stone")
	vis.update(_eye(Vector2i(9, 1)))
	check(vis.is_visible(Vector2i(4, 2)), "wall rebuilt in sight is seen")
	check_eq(vis.get_state(Vector2i(2, 2)), VisibilityMap.REMEMBERED, "start room remembered")
	# Out of sight, the start room floor collapses into rubble. Memory must not change.
	var before := log.size()
	map.set_terrain(Vector2i(2, 2), &"rubble")
	check(not vis.needs_update(), "out-of-sight change does not request an update")
	vis.update(_eye(Vector2i(9, 1)))
	check_eq(log.size(), before, "no visible change reported for an unseen collapse")
	check_eq(vis.remembered_terrain_index(Vector2i(2, 2)), Defs.terrain_index(&"floor"), "remembered snapshot still floor")
	# Seeing it again refreshes the snapshot.
	map.set_terrain(Vector2i(4, 2), &"floor")
	vis.update(_eye(Vector2i(3, 2)))
	check(vis.is_visible(Vector2i(2, 2)), "collapsed cell seen again")
	check_eq(vis.remembered_terrain_index(Vector2i(2, 2)), Defs.terrain_index(&"rubble"), "snapshot now rubble")


func test_update_is_fast_in_open_hall() -> void:
	var map := TerrainMap.new(Vector2i(80, 80), &"floor")
	var vis := VisibilityMap.new(map, 32.0)
	var t := Time.get_ticks_usec()
	for i in 10:
		vis.update(_eye(Vector2i(40, 40), Vector2(0.1 * i, 0.5)))
	var ms := (Time.get_ticks_usec() - t) / 10000.0
	print("        visibility update, open 80x80 hall, 32-tile extent: %.2f ms" % ms)
	var cave := SandboxMap.build()
	var vis2 := VisibilityMap.new(cave, 32.0)
	t = Time.get_ticks_usec()
	for i in 10:
		vis2.update(_eye(Vector2i(20, 12), Vector2(0.1 * i, 0.5)))
	var ms2 := (Time.get_ticks_usec() - t) / 10000.0
	print("        visibility update, sandbox big hall: %.2f ms" % ms2)
	check(ms2 < 16.0, "sandbox update under a frame (%.2f ms)" % ms2)


# --- In a running world -------------------------------------------------------------------

func test_feature_runs_underground_and_skips_other_kinds() -> void:
	_make_world(TWO_ROOMS, &"hub")
	await physics_frames(2)
	check(_feature() == null, "not active on the hub")
	check(world.hud.find_child("Minimap", true, false) == null, "no minimap on the hub")
	_teardown()
	await get_tree().process_frame
	_make_world(TWO_ROOMS)
	await physics_frames(2)
	var f := _feature()
	check(f != null, "active underground")
	if f != null:
		check(f.is_cell_visible(Vector2i(1, 1)), "spawn room visible at start")
		check(not f.is_cell_explored(Vector2i(7, 2)), "far room unexplored at start")
	_teardown()


func test_excavation_updates_sight_before_next_frame() -> void:
	_make_world(TWO_ROOMS)
	# Underground, only lit cells are seen: light the far room (the light cannot reach Rascal's
	# side through the rock until the break).
	var lamp := PointLightSource.new(4.0)
	lamp.position = Vector2(6.5, 2.5) * Grid.TILE_SIZE
	world.add_child(lamp)
	await physics_frames(2)
	var f := _feature()
	check(not f.is_cell_visible(Vector2i(7, 2)), "ore hidden before digging")
	check_eq(f.fog.value_at(Vector2i(7, 2)), 0, "fog opaque over hidden ore")
	check_eq(f.minimap.color_at(Vector2i(7, 2)).a, 0.0, "minimap blank over hidden ore")
	world.context.terrain.set_terrain(Vector2i(4, 2), &"floor")  # what a pickaxe break does
	await get_tree().process_frame
	check(f.is_cell_visible(Vector2i(7, 2)), "far room visible right after the break")
	check_eq(f.fog.value_at(Vector2i(7, 2)), 255, "fog cleared")
	var ore_color: Color = Defs.terrain(&"iron_ore_rock").drop_item.placeholder_color
	var shown: Color = f.minimap.color_at(Vector2i(7, 2))
	check(absf(shown.r - ore_color.r) + absf(shown.g - ore_color.g) + absf(shown.b - ore_color.b) < 0.02, "minimap shows exposed ore in colour (%s)" % shown)
	_teardown()


func test_remembered_cells_render_monochrome_snapshot() -> void:
	_make_world(TWO_ROOMS)
	await physics_frames(2)
	var f := _feature()
	var r := world.rascal
	world.context.terrain.set_terrain(Vector2i(4, 2), &"floor")
	r.global_position = _eye(Vector2i(9, 2))
	await physics_frames(2)
	check_eq(f.vis.get_state(Vector2i(1, 1)), VisibilityMap.REMEMBERED, "start room corner remembered")
	check_eq(f.fog.value_at(Vector2i(1, 1)), 128, "fog marks it monochrome")
	var mm: Color = f.minimap.color_at(Vector2i(1, 1))
	var grey_r: float = mm.r / f.config.remembered_tint.r
	var grey_g: float = mm.g / f.config.remembered_tint.g
	var grey_b: float = mm.b / f.config.remembered_tint.b
	check(mm.a > 0.9 and absf(grey_r - grey_g) < 0.02 and absf(grey_g - grey_b) < 0.02, "minimap remembered cell is grey (%s)" % mm)
	check_eq(f.memory.get_cell_atlas_coords(Vector2i(1, 1)).x, Defs.terrain_index(&"floor"), "memory layer draws the snapshot")
	check_eq(f.memory.get_cell_source_id(Vector2i(9, 2)), -1, "memory layer empty where visible")
	# Out-of-sight change keeps the old picture until seen.
	world.context.terrain.set_terrain(Vector2i(1, 1), &"rubble")
	await physics_frames(2)
	check_eq(f.memory.get_cell_atlas_coords(Vector2i(1, 1)).x, Defs.terrain_index(&"floor"), "memory still shows floor after unseen collapse")
	check_eq(world.terrain_view.layer.get_cell_atlas_coords(Vector2i(1, 1)).x, Defs.terrain_index(&"rubble"), "live tiles (and collision) are rubble")
	check(not f.memory.collision_enabled, "memory layer has no collision")
	_teardown()


func test_sight_follows_movement_and_ignores_facing() -> void:
	_make_world(TWO_ROOMS)
	await physics_frames(2)
	var f := _feature()
	var r := world.rascal
	var before: Array[Vector2i] = f.vis.visible_cells()
	r.face_toward(r.global_position + Vector2(0, -100))
	await physics_frames(2)
	r.face_toward(r.global_position + Vector2(0, 100))
	await physics_frames(2)
	check_eq(f.vis.visible_cells().size(), before.size(), "facing does not change sight")
	r.move_intent_override = Vector2.RIGHT
	await physics_frames(10)
	r.move_intent_override = Vector2.ZERO
	check(f.vis.visible_cells().has(Grid.world_to_cell(r.global_position)), "eye tracks Rascal")
	_teardown()


func test_hidden_when_unseen_group() -> void:
	_make_world(TWO_ROOMS)
	await physics_frames(1)
	var near := Node2D.new()
	near.position = _eye(Vector2i(1, 3))
	var far := Node2D.new()
	far.position = _eye(Vector2i(8, 2))
	for n in [near, far]:
		n.add_to_group(&"hidden_when_unseen")
		world.props.add_child(n)
	await physics_frames(2)
	check(near.visible, "creature in sight shown")
	check(not far.visible, "creature out of sight hidden")
	_teardown()


func test_minimap_sits_in_top_right_corner() -> void:
	_make_world(TWO_ROOMS)
	await physics_frames(2)
	await get_tree().process_frame
	var mm: Control = _feature().minimap
	var vp := Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))
	var rect := mm.get_global_rect()
	check(rect.size.x >= 150.0, "minimap has size (%s)" % rect.size)
	check(rect.end.x <= vp.x and rect.end.x > vp.x - 40.0, "flush with right edge (%s)" % rect)
	check(rect.position.y < 40.0, "at the top (%s)" % rect)
	_teardown()


func test_sight_extent_covers_the_screen_at_every_zoom() -> void:
	_make_world(TWO_ROOMS)
	await physics_frames(2)
	var f := _feature()
	var cam := world.camera
	for steps in [-5, 1, 1, 1, 1, 1]:
		cam.step_zoom(steps)
		for i in 60:
			await get_tree().physics_frame
		var half := cam.get_viewport_rect().size / (2.0 * cam.zoom.x * Grid.TILE_SIZE)
		check(f.vis.max_sight_tiles >= half.length(), "extent %.1f covers screen corner %.1f at zoom %.2f" % [f.vis.max_sight_tiles, half.length(), cam.zoom.x])
		check(f.vis.max_sight_tiles <= f.config.max_sight_tiles, "never above the configured cap")
	_teardown()
