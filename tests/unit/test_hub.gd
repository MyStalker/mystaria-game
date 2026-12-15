extends TestCase
## The test hub (Assignment 001 section 15): the game starts there and every station does its
## job: caves, surface, restore, repair, supports, debug panel, ore bin, practice room, bed.

const MAIN := preload("res://scenes/main.tscn")
const HUB_CONFIG := preload("res://data/config/hub.tres")

var main: Node


func _boot() -> void:
	SurvivalFeature.reset_persistent_stats()
	MiningFeature.reset_persistent_xp()
	HubActions.stockpile.clear()
	main = MAIN.instantiate()
	add_child(main)
	await physics_frames(3)


func _cleanup() -> void:
	for f in DebugFlags.FLAGS:
		DebugFlags.set_flag(f, false)
	if is_instance_valid(main):
		main.queue_free()
	for p in Audio.get_children():
		if p is AudioStreamPlayer or p is AudioStreamPlayer2D:
			p.stop()
	await get_tree().create_timer(Audio.QUIT_SILENCE_SECONDS + 0.05).timeout


func _hub() -> HubFeature:
	return main.world.features.get_node_or_null(^"Hub") as HubFeature


func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	# Real frames too: after a slow frame (a cave being generated) Godot runs several physics
	# steps at once, before the next frame delivers the key press.
	await get_tree().process_frame
	await get_tree().process_frame
	await physics_frames(3)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await physics_frames(1)


## Walks Rascal to a station (teleport beside it), waits for the prompt and presses E.
func _use_station(id: StringName) -> void:
	var hub := _hub()
	var s := hub.station(id)
	main.world.rascal.global_position = s.global_position + Vector2(0, 14)
	await physics_frames(2)
	await get_tree().process_frame
	await get_tree().process_frame
	check(hub.station_in_range() == s, "standing at the %s station" % id)
	check(hub._prompt.visible and hub._prompt.text.begins_with("E:"), "prompt shown at %s (%s)" % [id, hub._prompt.text])
	check(s.highlighted, "%s highlighted" % id)
	await _press(&"interact")


func test_game_starts_in_a_lit_hub_with_every_station() -> void:
	await _boot()
	var w: World = main.world
	check_eq(w.context.kind, &"hub", "the game starts in the hub")
	var hub := _hub()
	check(hub != null, "hub feature loaded")
	for id in [&"cave", &"restore", &"repair", &"supports", &"debug", &"stash", &"practice", &"home", &"surface"]:
		var s := hub.station(id)
		check(s != null, "station %s exists" % id)
		if s != null:
			check(not w.context.terrain.is_solid(Grid.world_to_cell(s.global_position)), "%s stands on open ground" % id)
			check(not s.title.is_empty(), "%s has a name over it" % id)
	check(w.features.get_node_or_null(^"Mining") == null or w.features.get_node(^"Mining").is_queued_for_deletion(), "no mining in the hub")
	check(w.features.get_node_or_null(^"Visibility") == null or w.features.get_node(^"Visibility").is_queued_for_deletion(), "no fog in the hub")
	check(w.features.get_node_or_null(^"Structure") == null or w.features.get_node(^"Structure").is_queued_for_deletion(), "no cave-ins in the hub")
	# The bed and the signpost stand where the hub names them.
	var bed := w.get_node_or_null(^"Props/HomeBed") as Node2D
	check(bed != null and bed.global_position.distance_to(hub.station(&"home").global_position) < 1.0, "bed at the Bed station")
	await get_tree().process_frame
	var surface := w.features.get_node_or_null(^"Surface") as SurfaceFeature
	check(surface != null and surface.sign_post != null
			and surface.sign_post.global_position.distance_to(hub.station(&"surface").global_position) < 1.0, "signpost at the Trail station")
	# No two usable things are close enough for their prompts to overlap.
	for a in hub.stations:
		for b in hub.stations:
			if a != b:
				check(a.global_position.distance_to(b.global_position) > 2.0 * HUB_CONFIG.use_range_tiles * Grid.TILE_SIZE,
						"%s and %s are well apart" % [a.id, b.id])
	check(not main.debug_panel.is_open(), "debug panel closed at the start")
	await _cleanup()


func test_cave_entrance_starts_an_expedition_and_the_ladder_returns() -> void:
	await _boot()
	var pack: Inventory = main.world.context.inventory
	await _use_station(&"cave")
	check_eq(main.world.context.kind, &"underground", "the cave entrance opens a cave")
	check(main.world.context.inventory == pack, "pack carried into the cave")
	var first_seed: int = main.world.context.terrain.metadata["seed"]
	var hub := _hub()
	var ladder := hub.station(&"way_out") if hub != null else null
	check(ladder != null, "a ladder stands at the cave entrance")
	if ladder == null:
		await _cleanup()
		return
	check(hub.station_in_range() == null, "the ladder is not in reach where Rascal arrives")
	await _use_station(&"way_out")
	check_eq(main.world.context.kind, &"hub", "the ladder leads back to the hub")
	# Going in again makes a different cave.
	await _use_station(&"cave")
	check_eq(main.world.context.kind, &"underground", "a second expedition starts")
	check(main.world.context.terrain.metadata["seed"] != first_seed, "and it is a new cave")
	await _press(&"debug_return_hub")
	check_eq(main.world.context.kind, &"hub", "F12 returns to the hub from anywhere")
	await _cleanup()


func test_signpost_bed_and_practice_room() -> void:
	await _boot()
	# Signpost (the surface feature's own) from the hub.
	var surface := main.world.features.get_node(^"Surface") as SurfaceFeature
	main.world.rascal.global_position = surface.sign_post.global_position + Vector2(0, 10)
	await physics_frames(2)
	await _press(&"interact")
	check_eq(main.world.context.kind, &"surface", "the signpost leads to the surface mining area")
	var there := main.world.features.get_node(^"Surface") as SurfaceFeature
	main.world.rascal.global_position = there.sign_post.global_position
	await physics_frames(2)
	await _press(&"interact")
	check_eq(main.world.context.kind, &"hub", "and its signpost leads back to the hub")

	# Bed: sleeping restores mana.
	var survival := main.world.features.get_node(^"Survival") as SurvivalFeature
	survival.stats.debug_set(&"mana", 10.0)
	main.world.rascal.global_position = survival.home.global_position + Vector2(0, 10)
	await physics_frames(2)
	await get_tree().process_frame
	await get_tree().process_frame
	check(survival._prompt.visible, "sleep prompt shown at the bed")
	await _press(&"interact")
	check_near(survival.stats.mana, survival.stats.max_mana(), 0.01, "sleeping restores mana (the hero's maximum)")

	# Practice room and its door back.
	await _use_station(&"practice")
	check_eq(main.world.context.kind, &"sandbox", "the practice door opens the practice room")
	check(main.world.features.get_node_or_null(^"Mining") != null, "mining works in the practice room")
	var door := _hub().station(&"hub_door")
	check(door != null, "a door back to the hub stands in the practice room")
	if door != null:
		await _use_station(&"hub_door")
		check_eq(main.world.context.kind, &"hub", "the door leads back to the hub")
	await _cleanup()


func test_restore_repair_and_supports_stations() -> void:
	await _boot()
	var ctx: WorldContext = main.world.context
	var survival := main.world.features.get_node(^"Survival") as SurvivalFeature
	for stat in [&"health", &"mana", &"food", &"water", &"sprint"]:
		survival.stats.debug_set(stat, 1.0)
	await _use_station(&"restore")
	for stat in [&"health", &"mana", &"food", &"water", &"sprint"]:
		check_near(survival.stats.get_value(stat), survival.stats.get_max(stat), 0.01, "%s restored" % stat)

	var pick := ctx.tools.tools[0]
	pick.durability = 0
	var repaired: Array = []
	var cb := func(id: StringName) -> void: repaired.append(id)
	Events.tool_repaired.connect(cb)
	await _use_station(&"repair")
	Events.tool_repaired.disconnect(cb)
	check_eq(pick.durability, pick.def.max_durability, "pickaxe repaired at the anvil")
	check(repaired.has(pick.def.id), "repair announced")

	var supports := Defs.item(&"wooden_support")
	var before := ctx.inventory.count(supports)
	await _use_station(&"supports")
	check_eq(ctx.inventory.count(supports), before + HUB_CONFIG.supports_per_visit, "timber pile hands out supports")
	check(ctx.hud.hint_text().contains("supports"), "and says so (%s)" % ctx.hud.hint_text())
	await _use_station(&"supports")
	check_eq(ctx.inventory.count(supports), before + 2 * HUB_CONFIG.supports_per_visit, "and again on the next visit")
	await _cleanup()


func test_test_board_opens_the_debug_panel() -> void:
	await _boot()
	await _use_station(&"debug")
	check(main.debug_panel.is_open(), "the test board opens the debug panel")
	await _press(&"debug_panel")
	check(not main.debug_panel.is_open(), "F10 closes it")
	await _press(&"debug_panel")
	check(main.debug_panel.is_open(), "F10 opens it")
	main.debug_panel.close()
	await _cleanup()


func test_ore_bin_takes_materials_and_keeps_a_tally() -> void:
	await _boot()
	var ctx: WorldContext = main.world.context
	var ore: ItemDef = null
	for item: ItemDef in Defs.all_items():
		if item.category == ItemDef.Category.MATERIAL:
			ore = item
			break
	check(ore != null, "a material item is defined")
	if ore == null:
		await _cleanup()
		return
	ctx.inventory.add(ore, 7)
	ctx.inventory.move_stack_to(ctx.inventory.shimmer, 0)
	ctx.inventory.add(ore, 4)
	var supports := Defs.item(&"wooden_support")
	ctx.inventory.add(supports, 3)
	await _use_station(&"stash")
	check_eq(ctx.inventory.count(ore), 0, "ore left the pack and the Shimmer")
	check_eq(ctx.inventory.count(supports), 3, "supports stay with Rascal")
	check_eq(int(HubActions.stockpile.get(ore.id, 0)), 11, "the bin counts what it holds")
	check(_hub().station(&"stash").note.contains("11"), "the bin shows its total (%s)" % _hub().station(&"stash").note)
	await _cleanup()
