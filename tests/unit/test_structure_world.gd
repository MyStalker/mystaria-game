extends TestCase
## Supports and cave-ins in a real World: the feature loads underground only, supports are placed
## and recovered through the inventory with hold timing and reach, a cave-in hurts and relocates
## Rascal (or spares his tile), sounds play, unseen collapses stay out of his memory, rubble digs
## out empty, F4 shows the overlay, and leaving mid-warning stops the rumble.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }
# Natural corridor on row 1 (x 1..9). Shaft dug at x = 5 by each test.
const ROWS := [
	"###########",
	"#.........#",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
	"###########",
]

var world: World
var feature: StructureFeature
var cues: Array[StringName] = []


func _make_world(kind: StringName = &"underground") -> World:
	SurvivalFeature.reset_persistent_stats()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(5, 1)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, kind)
	feature = world.features.get_node_or_null(^"Structure") as StructureFeature
	cues.clear()
	Audio.cue_played.connect(_on_cue)
	return world


func _on_cue(id: StringName, _player: Node) -> void:
	cues.append(id)


func _cleanup() -> void:
	if Audio.cue_played.is_connected(_on_cue):
		Audio.cue_played.disconnect(_on_cue)
	if is_instance_valid(world) and not world.is_queued_for_deletion():
		world.queue_free()
	for p in Audio.get_children():
		if p is AudioStreamPlayer or p is AudioStreamPlayer2D:
			p.stop()
	await get_tree().create_timer(Audio.QUIT_SILENCE_SECONDS + 0.05).timeout


func _dig_shaft(depth: int) -> void:
	for d in range(1, depth + 1):
		world.context.terrain.set_terrain(Vector2i(5, 1 + d), &"floor")
	feature.system.refresh()


func _place_rascal(cell: Vector2i) -> void:
	world.rascal.global_position = Grid.cell_to_world(cell)
	var vis := world.features.get_node_or_null(^"Visibility")
	if vis != null:
		vis.refresh()


func _supports() -> int:
	return world.context.inventory.count(Defs.item(&"wooden_support"))


func test_loads_underground_only() -> void:
	_make_world(&"sandbox")
	check(feature == null or not is_instance_valid(feature) or feature.is_queued_for_deletion(), "no cave-ins in the sandbox")
	await _cleanup()
	_make_world(&"underground")
	check(feature != null, "structure feature loaded underground")
	check_eq(_supports(), 10, "topped up to 10 wooden supports")
	check(world.context.hud.find_child("StructurePanel", true, false) != null, "HUD panel added")
	await _cleanup()


func test_place_and_recover_support() -> void:
	_make_world()
	_dig_shaft(2)
	_place_rascal(Vector2i(5, 2))
	var cell := Vector2i(5, 3)
	check_eq(feature.act_on(cell), StructureFeature.Action.DONE, "support placed")
	check(feature.system.has_support(cell), "support recorded")
	check_eq(_supports(), 9, "one support used")
	check(cues.has(&"support_place"), "placement sound")
	check_eq(feature.check_action(Vector2i(5, 4)), StructureFeature.Action.BLOCKED, "not inside rock")
	check_eq(feature.check_action(Vector2i(9, 1)), StructureFeature.Action.OUT_OF_REACH, "not out of reach")
	world.context.terrain.set_terrain(Vector2i(6, 3), &"floor")
	_place_rascal(Vector2i(5, 1))
	check_eq(feature.check_action(Vector2i(6, 3)), StructureFeature.Action.OUT_OF_REACH, "not past the corner of a wall")
	_place_rascal(Vector2i(5, 2))
	check_eq(feature.act_on(cell), StructureFeature.Action.DONE, "support taken down")
	check(not feature.system.has_support(cell), "support gone")
	check_eq(_supports(), 10, "item recovered")
	check(cues.has(&"support_remove"), "removal sound")
	world.context.inventory.remove(Defs.item(&"wooden_support"), 10)
	check_eq(feature.check_action(cell), StructureFeature.Action.NO_ITEM, "needs a support in the inventory")
	await _cleanup()


func test_hold_to_place_takes_time() -> void:
	_make_world()
	_dig_shaft(2)
	_place_rascal(Vector2i(5, 2))
	var cell := Vector2i(5, 3)
	feature.target_override = cell
	feature.hold_override = true
	var cfg := feature.config
	await physics_frames(int(cfg.place_seconds * 60.0 * 0.5))
	check(not feature.system.has_support(cell), "not up after half the hold time")
	check(feature.view.action_progress > 0.2, "progress ring filling")
	await physics_frames(int(cfg.place_seconds * 60.0 * 0.5) + 6)
	check(feature.system.has_support(cell), "up after the hold time")
	await physics_frames(int(cfg.remove_seconds * 60.0) + 6)
	check(feature.system.has_support(cell), "holding on doesn't immediately take it back down")
	feature.hold_override = false
	await physics_frames(1)
	feature.hold_override = true
	await physics_frames(int(cfg.remove_seconds * 60.0) + 6)
	check(not feature.system.has_support(cell), "release and hold again takes it down")
	feature.hold_override = false
	await _cleanup()


func test_rascal_walks_through_supports() -> void:
	_make_world()
	_dig_shaft(3)
	feature.system.place_support(Vector2i(5, 3))  # one-tile-wide shaft: the support fills its width
	_place_rascal(Vector2i(5, 2))
	world.rascal.move_intent_override = Vector2.DOWN
	await physics_frames(40)
	world.rascal.move_intent_override = null
	check_eq(Grid.world_to_cell(world.rascal.global_position), Vector2i(5, 4), "walked through the support to the end of the shaft")
	await _cleanup()


func test_load_bearing_support_needs_a_second_click() -> void:
	_make_world()
	var survival := world.features.get_node(^"Survival") as SurvivalFeature
	_dig_shaft(3)
	var support := Vector2i(5, 4)
	feature.system.place_support(support)
	_dig_shaft(6)
	check(feature.system.zones.is_empty(), "supported shaft is safe")
	_place_rascal(Vector2i(5, 6))
	var health := survival.stats.health
	var warned := []
	var cb := func(c: Array[Vector2i], s: float) -> void: warned.append(c)
	Events.collapse_warning.connect(cb)
	check_eq(feature.act_on(support), StructureFeature.Action.UNSAFE, "first try refused")
	check(feature.system.has_support(support), "support still up")
	check(feature.view.danger_symbol_visible(), "danger symbol over Rascal's head")
	check(feature.in_danger_window(), "the next click within the window will break it")
	check_eq(feature.act_on(support), StructureFeature.Action.DONE, "second try breaks it")
	Events.collapse_warning.disconnect(cb)
	check(not feature.system.has_support(support), "support gone and back in the bag")
	check(warned.is_empty(), "no warning: the roof falls at once")
	check_eq(world.context.terrain.get_terrain(Vector2i(5, 7)).id, &"rubble", "roof fell instantly")
	check_near(survival.stats.health, health - 70.0, 0.01, "70 damage when caught")
	check_eq(Grid.world_to_cell(world.rascal.global_position), Vector2i(5, 4), "moved to the nearest safe tile")
	check(cues.has(&"cave_in"), "cave-in sound")
	await _cleanup()


func test_danger_window_expires_and_click_breaks_without_hold() -> void:
	_make_world()
	_dig_shaft(3)
	var support := Vector2i(5, 4)
	feature.system.place_support(support)
	_dig_shaft(6)
	_place_rascal(Vector2i(5, 3))
	check_eq(feature.act_on(support), StructureFeature.Action.UNSAFE, "refused")
	check_near(feature._danger_window_until - StructureFeature._now(), feature.config.unsafe_removal_window_seconds, 0.5, "window lasts 60 s")
	feature._danger_window_until = StructureFeature._now() - 1.0  # 60 s later
	check_eq(feature.act_on(support), StructureFeature.Action.UNSAFE, "after the window: refused again with the symbol")
	# Within the window a plain click (one frame of the button) breaks it, no hold needed.
	feature.target_override = support
	feature.hold_override = true
	await physics_frames(2)
	feature.hold_override = false
	check(not feature.system.has_support(support), "a click breaks it")
	await _cleanup()


func test_cave_in_hurts_and_relocates_rascal() -> void:
	_make_world()
	var survival := world.features.get_node(^"Survival") as SurvivalFeature
	_dig_shaft(5)
	_place_rascal(Vector2i(5, 6))  # bottom of the shaft, inside the cave-in
	check_eq(feature.system.zones.size(), 1, "cave-in pending")
	await physics_frames(2)
	check(feature.danger_seconds() > 0.0, "HUD warns Rascal he is under it")
	check(Audio.is_rumbling(), "rumble during the warning")
	var health := survival.stats.health
	feature.system.advance(feature.config.warning_seconds + 0.1)
	check_near(survival.stats.health, health - feature.config.collapse_damage, 0.01, "cave-in damage")
	var now := Grid.world_to_cell(world.rascal.global_position)
	check(not world.context.terrain.is_solid(now), "moved onto open ground")
	check_eq(now, Vector2i(5, 4), "moved to the nearest safe tile, up the shaft the way he came")
	check_eq(world.context.terrain.get_terrain(Vector2i(5, 6)).id, &"rubble", "his old tile is rubble")
	check(cues.has(&"cave_in"), "cave-in sound")
	check(cues.has(&"player_hurt"), "hurt sound")
	await physics_frames(2)
	check(not Audio.is_rumbling(), "rumble stops (pending %s, audio %s)" % [feature.system.zones.size(), Audio._warnings])
	check(feature.danger_seconds() < 0.0, "danger line cleared")
	# Rascal can walk away: physics agrees with the relocation.
	var before := world.rascal.global_position
	world.rascal.move_intent_override = Vector2.UP
	await physics_frames(20)
	world.rascal.move_intent_override = null
	check(world.rascal.global_position.y < before.y, "free to walk after relocation")
	await _cleanup()


func test_escaping_in_time_avoids_damage() -> void:
	_make_world()
	var survival := world.features.get_node(^"Survival") as SurvivalFeature
	_dig_shaft(5)
	_place_rascal(Vector2i(5, 2))
	var health := survival.stats.health
	feature.system.advance(feature.config.warning_seconds + 0.1)
	check_eq(survival.stats.health, health, "clear of the falling tiles: no damage")
	check_eq(Grid.world_to_cell(world.rascal.global_position), Vector2i(5, 2), "not moved")
	await _cleanup()


func test_nowhere_safe_spares_rascal_tile() -> void:
	_make_world()
	_dig_shaft(5)
	_place_rascal(Vector2i(5, 6))
	# Pretend nothing else is explored: the roof spares the tile he is on instead.
	var cfg: StructureConfig = feature.config.duplicate()
	cfg.relocation_max_tiles = 0
	feature.config = cfg
	feature.system.advance(cfg.warning_seconds + 0.1)
	check(not world.context.terrain.is_solid(Vector2i(5, 6)), "his tile spared")
	check_eq(world.context.terrain.get_terrain(Vector2i(5, 5)).id, &"rubble", "the rest came down")
	check_eq(Grid.world_to_cell(world.rascal.global_position), Vector2i(5, 6), "left in place, never in rock")
	await _cleanup()


func test_unseen_collapse_stays_out_of_memory() -> void:
	_make_world()
	var vis := world.features.get_node(^"Visibility")
	_dig_shaft(5)
	_place_rascal(Vector2i(5, 3))
	var cell := Vector2i(5, 6)
	check(vis.is_cell_visible(cell), "Rascal sees the bottom of the shaft")
	_place_rascal(Vector2i(1, 1))  # round the corner, out of sight of the shaft
	check(not vis.is_cell_visible(cell) and vis.is_cell_explored(cell), "shaft remembered, not visible")
	await physics_frames(3)
	check_eq(feature.view.pebble_count(), 0, "no warning effects drawn where he can't see")
	feature.system.advance(feature.config.warning_seconds + 0.1)
	vis.refresh()
	check_eq(world.context.terrain.get_terrain(cell).id, &"rubble", "it collapsed")
	check_eq(vis.vis.remembered_terrain_index(cell), Defs.terrain_index(&"floor"), "memory still shows open floor")
	_place_rascal(Vector2i(5, 3))
	check_eq(vis.vis.remembered_terrain_index(Vector2i(5, 5)), Defs.terrain_index(&"rubble"), "seen again: memory updates")
	await _cleanup()


func test_rubble_digs_out_empty() -> void:
	_make_world()
	_dig_shaft(5)
	_place_rascal(Vector2i(5, 3))
	feature.system.advance(feature.config.warning_seconds + 0.1)
	_place_rascal(Vector2i(5, 4))
	var mining := world.features.get_node(^"Mining") as MiningFeature
	var pick := mining.selected_pickaxe()
	mining.target_override = Vector2i(5, 5)
	var items_before := 0
	for slot in world.context.inventory.slots:
		if slot != null:
			items_before += slot.qty
	var strikes := 0
	while world.context.terrain.is_solid(Vector2i(5, 5)) and strikes < 10:
		mining.swing(pick)
		strikes += 1
	check_eq(strikes, 2, "rubble breaks in 2 strikes with the basic pickaxe")
	var items_after := 0
	for slot in world.context.inventory.slots:
		if slot != null:
			items_after += slot.qty
	check_eq(items_after, items_before, "rubble gives nothing")
	await _cleanup()


func test_f4_overlay_and_leaving_mid_warning() -> void:
	_make_world()
	check(not feature.debug_overlay.visible, "F4 overlay off by default")
	DebugFlags.set_flag(&"stability", true)
	check(feature.debug_overlay.visible, "F4 shows the stability overlay")
	DebugFlags.set_flag(&"stability", false)
	_dig_shaft(5)
	await physics_frames(2)
	check(Audio.is_rumbling(), "rumbling")
	world.queue_free()
	await physics_frames(2)
	check(not Audio.is_rumbling(), "leaving the map stops the rumble")
	await _cleanup()
