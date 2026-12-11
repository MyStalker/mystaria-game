extends TestCase
## Survival feature inside a real World: sprint reserve, regeneration, home bed, HUD.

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


func test_feature_loads_and_exposes_player_stats() -> void:
	_make_world()
	var f := _feature()
	check(f != null, "a node in group player_stats exists")
	if f == null:
		return
	check(f.has_method("try_spend_work"), "try_spend_work exposed")
	check(f.try_spend_work(1.0), "work can be paid")
	check(f.hud_panel != null and f.hud_panel.is_inside_tree(), "survival bars added to the HUD")
	for stat in [&"health", &"mana", &"food", &"water"]:
		check(f.hud_panel._bars.has(stat), "bar for %s" % stat)
	check(not f.hud_panel._bars.has(&"sprint"), "no separate sprint bar")
	check(f.hud_panel.sprint_bar != null and f.hud_panel.sprint_bar.get_parent() == f.hud_panel._bars[&"mana"],
		"sprint reserve is overlaid on the mana bar")
	check(f.home == null, "no home bed on a test map")
	world.queue_free()


func test_walking_costs_nothing() -> void:
	_make_world()
	var s := _feature().stats
	var r := world.rascal
	r.move_intent_override = Vector2.RIGHT
	await physics_frames(60)
	check_eq(s.food, s.config.max_food, "walking uses no food")
	check_eq(s.water, s.config.max_water, "walking uses no water")
	check_eq(s.mana, s.config.max_mana, "walking uses no mana")
	world.queue_free()


func test_reserve_refills_standing_still_and_walking() -> void:
	_make_world()
	var s := _feature().stats
	var r := world.rascal
	s.debug_set(&"sprint", 0.0)
	await physics_frames(30)
	check(s.sprint_reserve > 0.0, "refills while standing still (%.3f)" % s.sprint_reserve)
	var standing := s.sprint_reserve
	r.move_intent_override = Vector2.RIGHT
	await physics_frames(30)
	check(s.sprint_reserve > standing, "refills while walking")
	check_eq(s.mana, s.config.max_mana, "refilling costs no mana")
	world.queue_free()


func test_sprint_always_costs_reserve_then_mana_then_stops() -> void:
	_make_world()
	var s := _feature().stats
	var r := world.rascal
	s.debug_set(&"mana", 2.0)
	r.move_intent_override = Vector2.RIGHT
	r.sprint_override = true
	await physics_frames(20)
	check_near(_speed_tiles(r), r.config.walk_speed_tiles * r.config.sprint_multiplier, 0.01, "sprints at 2x")
	check(s.sprint_reserve < s.max_sprint_reserve(), "reserve drains with no enemy around")
	check_eq(s.mana, 2.0, "mana untouched while reserve lasts")
	s.debug_set(&"sprint", 0.0)
	await physics_frames(5)
	check(s.mana < 2.0, "mana used once reserve is empty")
	await physics_frames(60)
	check_eq(s.mana, 0.0, "mana exhausted")
	check(not r.sprint_permitted, "sprint blocked")
	check_near(_speed_tiles(r), r.config.walk_speed_tiles, 0.01, "falls back to walking speed")
	check_eq(r.move_state, Rascal.MoveState.WALK, "state WALK")
	check(s.sprint_reserve > 0.0, "reserve refills while walking with Shift held")
	await physics_frames(30)
	check(not r.sprint_permitted, "stays blocked until Shift is released (no walk/sprint flicker)")
	r.sprint_override = false
	await physics_frames(2)
	check(r.sprint_permitted, "sprint allowed again after releasing Shift")
	r.sprint_override = true
	await physics_frames(10)
	check_eq(r.move_state, Rascal.MoveState.SPRINT, "sprints on the refilled reserve")
	world.queue_free()


func test_sandbox_has_home_bed() -> void:
	SurvivalFeature.reset_persistent_stats()
	world = WORLD.instantiate()
	add_child(world)
	world.start(SandboxMap.build(), &"sandbox")
	var f := _feature()
	check(f.home != null, "home bed placed")
	if f.home == null:
		world.queue_free()
		return
	var map := world.context.terrain
	check(not map.is_solid(Grid.world_to_cell(f.home.global_position)), "bed on open floor")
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
	# Parsed input is flushed on process frames; wait for one so this press is used up here.
	await get_tree().process_frame
	await get_tree().process_frame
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
