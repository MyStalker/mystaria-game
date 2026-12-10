extends TestCase
## Survival feature inside a real World: sprint reserve vs danger, regeneration, home bed, HUD.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor" }
# Long open hall so Rascal can walk or sprint for a while in either direction.
const HALL := [
	"############################################################",
	"#..........................................................#",
	"#..........................................................#",
	"#.............................S............................#",
	"#..........................................................#",
	"#..........................................................#",
	"############################################################",
]

var world: World


func _make_world(kind: StringName = &"test") -> World:
	SurvivalFeature.reset_persistent_stats()
	var map := TerrainMap.from_rows(PackedStringArray(HALL), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(30, 3)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, kind)
	return world


func _feature() -> SurvivalFeature:
	return get_tree().get_first_node_in_group(&"player_stats") as SurvivalFeature


func _speed_tiles(r: Rascal) -> float:
	return r.velocity.length() / Grid.TILE_SIZE


func _add_danger(cell: Vector2i, view_range: float) -> DangerSource:
	var d := DangerSource.new()
	d.view_range_tiles = view_range
	d.position = Grid.cell_to_world(cell)
	world.add_child(d)
	return d


func test_feature_loads_and_exposes_player_stats() -> void:
	_make_world()
	var f := _feature()
	check(f != null, "a node in group player_stats exists")
	if f == null:
		return
	check(f.has_method("try_spend_work"), "try_spend_work exposed")
	check(f.try_spend_work(1.0), "work can be paid")
	check(f.hud_panel != null and f.hud_panel.is_inside_tree(), "survival bars added to the HUD")
	for stat in [&"health", &"mana", &"sprint", &"food", &"water"]:
		check(f.hud_panel._bars.has(stat), "bar for %s" % stat)
	check(f.debug_danger_marker == null, "no debug enemy on a test map")
	check(f.home == null, "no home bed on a test map")
	world.queue_free()


func test_walking_costs_nothing_and_refills_reserve() -> void:
	_make_world()
	var f := _feature()
	var s := f.stats
	s.debug_set(&"sprint", 0.0)
	var r := world.rascal
	r.move_intent_override = Vector2.RIGHT
	await physics_frames(60)
	check(s.sprint_reserve > 0.0, "reserve regenerated while walking (%.3f)" % s.sprint_reserve)
	check_eq(s.food, s.config.max_food, "walking uses no food")
	check_eq(s.water, s.config.max_water, "walking uses no water")
	check_eq(s.mana, s.config.max_mana, "walking uses no mana")
	r.move_intent_override = Vector2.ZERO
	await physics_frames(15)
	var idle_value := s.sprint_reserve
	await physics_frames(60)
	check_eq(s.sprint_reserve, idle_value, "standing still does not regenerate")
	world.queue_free()


func test_safe_sprint_is_free_and_does_not_regenerate() -> void:
	_make_world()
	var s := _feature().stats
	s.debug_set(&"sprint", 5.0)
	var r := world.rascal
	r.move_intent_override = Vector2.LEFT
	r.sprint_override = true
	await physics_frames(60)
	check_near(_speed_tiles(r), r.config.walk_speed_tiles * r.config.sprint_multiplier, 0.01, "sprinting at 2x")
	check_eq(s.sprint_reserve, 5.0, "safe sprint neither costs nor regenerates")
	check_eq(s.mana, s.config.max_mana, "no mana spent")
	world.queue_free()


func test_danger_sprint_drains_reserve_then_mana_then_stops() -> void:
	_make_world()
	var f := _feature()
	var s := f.stats
	var r := world.rascal
	# View range 20 tiles -> danger radius 60 tiles: the whole hall is in danger.
	_add_danger(Vector2i(30, 1), 20.0)
	await physics_frames(2)
	check(f.in_danger, "in danger")
	s.debug_set(&"mana", 2.0)
	r.move_intent_override = Vector2.RIGHT
	r.sprint_override = true
	await physics_frames(20)
	check_near(_speed_tiles(r), r.config.walk_speed_tiles * r.config.sprint_multiplier, 0.01, "sprints while reserve lasts")
	check(s.sprint_reserve < s.max_sprint_reserve(), "reserve drains")
	check_eq(s.mana, 2.0, "mana untouched while reserve lasts")
	s.debug_set(&"sprint", 0.0)
	await physics_frames(5)
	check(s.mana < 2.0, "mana used once reserve is empty")
	await physics_frames(60)
	check_eq(s.mana, 0.0, "mana exhausted")
	check(not r.sprint_permitted, "sprint blocked")
	check_near(_speed_tiles(r), r.config.walk_speed_tiles, 0.01, "falls back to walking speed")
	check_eq(r.move_state, Rascal.MoveState.WALK, "state WALK")
	check_eq(s.sprint_reserve, 0.0, "holding Shift while blocked does not regenerate")
	r.sprint_override = false
	await physics_frames(10)
	check(s.sprint_reserve > 0.0, "releasing Shift and walking regenerates again")
	world.queue_free()


func test_danger_range_is_three_times_view_range() -> void:
	_make_world()
	var f := _feature()
	var r := world.rascal
	var src := _add_danger(Vector2i(30, 3), 2.0)  # danger radius 6 tiles
	var tile := float(Grid.TILE_SIZE)
	check(f.is_position_in_danger(src.global_position + Vector2(5.9 * tile, 0)), "inside 3x view range")
	check(not f.is_position_in_danger(src.global_position + Vector2(6.1 * tile, 0)), "outside 3x view range")
	src.active = false
	check(not f.is_position_in_danger(src.global_position), "inactive source is harmless")
	src.active = true
	# Sprint out of range: reserve drains until Rascal leaves the radius, then stays put.
	r.global_position = src.global_position + Vector2(tile, 0)
	r.move_intent_override = Vector2.RIGHT
	r.sprint_override = true
	await physics_frames(70)  # ~9 tiles at 8 tiles/s
	check(not f.in_danger, "left the danger radius")
	var after_exit := f.stats.sprint_reserve
	check(after_exit < f.stats.max_sprint_reserve(), "paid while inside")
	await physics_frames(30)
	check_eq(f.stats.sprint_reserve, after_exit, "no cost once outside")
	world.queue_free()


func test_enemy_like_nodes_join_by_group() -> void:
	_make_world()
	var f := _feature()
	var enemy := Node2D.new()
	enemy.set_script(_enemy_script())
	enemy.position = world.rascal.global_position + Vector2(64, 0)
	world.add_child(enemy)
	enemy.add_to_group(DangerSource.GROUP)
	await physics_frames(2)
	check(f.in_danger, "any node in the group with view_range_tiles counts")
	world.queue_free()


func _enemy_script() -> GDScript:
	var gd := GDScript.new()
	gd.source_code = "extends Node2D\nvar view_range_tiles := 1.0\n"
	gd.reload()
	return gd


func test_sandbox_has_home_bed_and_test_enemy() -> void:
	SurvivalFeature.reset_persistent_stats()
	world = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
	var f := _feature()
	check(f.home != null, "home bed placed")
	check(f.debug_danger_marker != null, "test enemy placed")
	if f.home == null or f.debug_danger_marker == null:
		world.queue_free()
		return
	var map := world.context.terrain
	check(not map.is_solid(Grid.world_to_cell(f.home.global_position)), "bed on open floor")
	check(not map.is_solid(Grid.world_to_cell(f.debug_danger_marker.global_position)), "enemy on open floor")
	check(not f.in_danger, "spawn is outside the danger zone")
	world.queue_free()


func test_sleeping_at_home_with_interact() -> void:
	SurvivalFeature.reset_persistent_stats()
	world = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
	var f := _feature()
	var s := f.stats
	var r := world.rascal
	s.debug_set(&"mana", 3.0)
	s.debug_set(&"health", 10.0)
	s.debug_set(&"food", 40.0)
	var rested := [0]
	var cb := func(_loc: StringName) -> void: rested[0] += 1
	Events.player_rested.connect(cb)
	# Too far away: interact does nothing.
	r.global_position = f.home.global_position + Vector2(5 * Grid.TILE_SIZE, 0)
	await physics_frames(2)
	_press(&"interact")
	await physics_frames(2)
	check_eq(s.mana, 3.0, "no rest when far from the bed")
	r.global_position = f.home.global_position + Vector2(0, 10)
	await physics_frames(2)
	check(f.home_in_range(), "bed in range")
	_press(&"interact")
	await physics_frames(2)
	Events.player_rested.disconnect(cb)
	check_eq(s.mana, s.config.max_mana, "mana restored")
	check_near(s.health, s.config.max_health * 0.5, 0.001, "health raised to 50%")
	check_eq(s.food, 40.0, "food not restored")
	check_eq(rested[0], 1, "player_rested emitted once")
	world.queue_free()


func test_f7_restores_everything() -> void:
	_make_world()
	var s := _feature().stats
	for stat in [&"health", &"mana", &"food", &"water", &"sprint"]:
		s.debug_set(stat, 0.0)
	_press(&"debug_restore_all")
	await physics_frames(2)
	for stat in [&"health", &"mana", &"food", &"water", &"sprint"]:
		check_eq(s.get_value(stat), s.get_max(stat), "F7 refilled %s" % stat)
	world.queue_free()


func test_stats_persist_between_worlds() -> void:
	_make_world()
	var s := _feature().stats
	s.debug_set(&"food", 12.0)
	world.free()
	world = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
	check_eq(_feature().stats.food, 12.0, "food carried over to the next map")
	world.queue_free()


func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
