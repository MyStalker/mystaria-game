extends TestCase
## Drives Rascal through real physics frames in a real World scene.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor", "o": &"floor" }
const OPEN_ROOM := [
	"####################",
	"#..................#",
	"#..................#",
	"#..................#",
	"#........S.........#",
	"#..................#",
	"#..................#",
	"#..................#",
	"####################",
]

var world: World


func _make_world(rows: Array) -> World:
	var map := TerrainMap.from_rows(PackedStringArray(rows), LEGEND)
	for y in rows.size():
		var x: int = rows[y].find("S")
		if x >= 0:
			map.metadata["spawn_cell"] = Vector2i(x, y)
		x = rows[y].find("o")
		if x >= 0:
			map.metadata["obstacles"] = [Vector2i(x, y)]
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"test")
	return world


func _speed_tiles(r: Rascal) -> float:
	return r.velocity.length() / Grid.TILE_SIZE


func test_walk_speed_and_continuous_position() -> void:
	_make_world(OPEN_ROOM)
	var r := world.rascal
	var start := r.global_position
	r.move_intent_override = Vector2.RIGHT
	await physics_frames(7)
	var moved := r.global_position.x - start.x
	check(moved > 0.0, "moved right")
	check(fmod(moved, Grid.TILE_SIZE) != 0.0, "position is not tile-snapped (moved %.2f px)" % moved)
	await physics_frames(20)
	check_near(_speed_tiles(r), r.config.walk_speed_tiles, 0.01, "reaches walk speed")
	check_eq(r.move_state, Rascal.MoveState.WALK, "state WALK")


func test_diagonal_speed_is_normalized() -> void:
	_make_world(OPEN_ROOM)
	var r := world.rascal
	r.move_intent_override = Vector2(1, 1)
	await physics_frames(20)
	check_near(_speed_tiles(r), r.config.walk_speed_tiles, 0.01, "diagonal speed equals walk speed")
	check_near(absf(r.velocity.x), absf(r.velocity.y), 0.01, "moves at 45 degrees")


func test_sprint_is_faster_and_can_be_blocked() -> void:
	_make_world(OPEN_ROOM)
	var r := world.rascal
	r.move_intent_override = Vector2.LEFT
	r.sprint_override = true
	await physics_frames(20)
	check_near(_speed_tiles(r), r.config.walk_speed_tiles * r.config.sprint_multiplier, 0.01, "sprint speed")
	check_eq(r.move_state, Rascal.MoveState.SPRINT, "state SPRINT")
	r.sprint_permitted = false
	await physics_frames(20)
	check_near(_speed_tiles(r), r.config.walk_speed_tiles, 0.01, "blocked sprint falls back to walking")


func test_stops_when_input_released() -> void:
	_make_world(OPEN_ROOM)
	var r := world.rascal
	r.move_intent_override = Vector2.UP
	await physics_frames(15)
	r.move_intent_override = Vector2.ZERO
	await physics_frames(10)
	check_eq(r.velocity, Vector2.ZERO, "decelerates to a stop")
	check_eq(r.move_state, Rascal.MoveState.IDLE, "state IDLE")


func test_walls_block_movement() -> void:
	_make_world(OPEN_ROOM)
	var r := world.rascal
	r.move_intent_override = Vector2(1, -0.3)
	r.sprint_override = true
	await physics_frames(240)
	var cell := Grid.world_to_cell(r.global_position)
	check(not world.context.terrain.is_solid(cell), "never inside a solid cell (at %s)" % cell)
	var wall_x := 19 * Grid.TILE_SIZE
	check(r.global_position.x <= wall_x - r.config.collision_radius + 0.5, "stopped at east wall (x=%.1f)" % r.global_position.x)
	check(r.global_position.y >= Grid.TILE_SIZE + r.config.collision_radius - 0.5, "stopped at north wall")


func test_slides_along_wall() -> void:
	_make_world(OPEN_ROOM)
	var r := world.rascal
	r.move_intent_override = Vector2(1, 1)
	await physics_frames(120)
	var y_before := r.global_position.y
	await physics_frames(30)
	check(r.global_position.x > Grid.cell_to_world(Vector2i(9, 0)).x + 64, "kept moving east along south wall")
	check_near(r.global_position.y, y_before, 0.5, "pinned against south wall")


## Steers toward a point like a player would; returns true if reached within max_frames.
func _walk_to(r: Rascal, target: Vector2, max_frames: int = 180) -> bool:
	for i in max_frames:
		var d := target - r.global_position
		if d.length() < 3.0:
			r.move_intent_override = Vector2.ZERO
			return true
		r.move_intent_override = d.normalized()
		await get_tree().physics_frame
	r.move_intent_override = Vector2.ZERO
	return false


func test_fits_through_one_tile_winding_tunnel() -> void:
	_make_world([
		"##########",
		"#S.......#",
		"#######.##",
		"#######.##",
		"#######..#",
		"########.#",
		"##########",
	])
	var r := world.rascal
	for cell in [Vector2i(7, 1), Vector2i(7, 4), Vector2i(8, 4), Vector2i(8, 5)]:
		var ok: bool = await _walk_to(r, Grid.cell_to_world(cell))
		check(ok, "reached %s through one-tile tunnel" % cell)


func test_excavated_cell_becomes_traversable() -> void:
	_make_world([
		"#########",
		"#S..#...#",
		"#########",
	])
	var r := world.rascal
	r.move_intent_override = Vector2.RIGHT
	await physics_frames(60)
	check(Grid.world_to_cell(r.global_position).x < 4, "wall blocks before excavation")
	world.context.terrain.set_terrain(Vector2i(4, 1), &"floor")
	await physics_frames(60)
	check(Grid.world_to_cell(r.global_position).x > 4, "passes once cell is floor")


func test_obstacles_block_movement() -> void:
	_make_world([
		"##########",
		"#S...o...#",
		"##########",
	])
	var r := world.rascal
	r.move_intent_override = Vector2.RIGHT
	await physics_frames(90)
	check(r.global_position.x < Grid.cell_to_world(Vector2i(5, 1)).x - 15.0, "stopped by obstacle")


func test_facing_follows_movement_four_ways() -> void:
	_make_world(OPEN_ROOM)
	var r := world.rascal
	r.move_intent_override = Vector2.UP
	await physics_frames(3)
	check_eq(r.facing, FacingDir.UP, "moving up faces up")
	r.move_intent_override = Vector2(-1, 0.1)
	await physics_frames(3)
	check_eq(r.facing, FacingDir.LEFT, "mostly sideways faces left")
	check(r.facing_left, "leans left")
	r.move_intent_override = Vector2(1, 1).normalized()
	await physics_frames(3)
	check_eq(r.facing, FacingDir.RIGHT, "diagonal from the side: keeps the side view")
	r.move_intent_override = Vector2(1, -1).normalized()
	await physics_frames(3)
	check_eq(r.facing, FacingDir.RIGHT, "diagonal sharing the current axis: no flicker")
	r.move_intent_override = Vector2.DOWN
	await physics_frames(3)
	check_eq(r.facing, FacingDir.DOWN, "moving down faces down")
	check(not r.facing_left, "last lean was right")
	check_eq(r.visual.get("facing"), FacingDir.DOWN, "visual shows the same facing")


func test_movement_events() -> void:
	_make_world(OPEN_ROOM)
	var r := world.rascal
	var steps := [0]
	var distance := [0.0]
	var on_step := func(_p: Vector2, _s: bool) -> void: steps[0] += 1
	var on_move := func(d: float, _s: bool) -> void: distance[0] += d
	Events.footstep.connect(on_step)
	Events.player_moved.connect(on_move)
	await physics_frames(10)
	check_eq(steps[0], 0, "no footsteps while idle")
	r.move_intent_override = Vector2.RIGHT
	await physics_frames(60)
	Events.footstep.disconnect(on_step)
	Events.player_moved.disconnect(on_move)
	check(steps[0] >= 5, "footsteps while walking (%d)" % steps[0])
	check_near(distance[0], r.global_position.x - Grid.cell_to_world(Vector2i(9, 4)).x, 0.5, "player_moved sums to distance")


func test_camera_follows_and_zooms() -> void:
	_make_world(OPEN_ROOM)
	var r := world.rascal
	var cam := world.camera
	r.move_intent_override = Vector2.RIGHT
	await physics_frames(40)
	r.move_intent_override = Vector2.ZERO
	await physics_frames(60)
	check(cam.global_position.distance_to(r.global_position) < 1.0, "camera settles on Rascal")
	var z := cam.current_zoom_level()
	cam.step_zoom(-1)
	await physics_frames(60)
	check(cam.zoom.x < z, "zoomed out")
	check_eq(cam.rotation, 0.0, "camera never rotates")


func test_face_toward_point_with_dead_zone() -> void:
	_make_world(OPEN_ROOM)
	var r := world.rascal
	r.face_toward(r.global_position + Vector2(-20, -30))
	check_eq(r.facing, FacingDir.UP, "target mostly above: faces up")
	check(r.facing_left, "target left: leans left")
	r.face_toward(r.global_position + Vector2(3, 2), 4.0)
	check_eq(r.facing, FacingDir.UP, "inside dead zone: unchanged")
	check(r.facing_left, "inside dead zone: still left")
	r.face_toward(r.global_position + Vector2(10, 40), 4.0)
	check_eq(r.facing, FacingDir.DOWN, "target below: faces down")
	check(not r.facing_left, "target right: leans right")
	r.face_toward(r.global_position + Vector2(-50, 5), 4.0)
	check_eq(r.facing, FacingDir.LEFT, "target beside: faces left")
