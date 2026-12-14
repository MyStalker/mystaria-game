extends TestCase
## Tactical combat inside a real World on an underground map: overworld initiation (ambush, miss,
## swing completes first), mode switch and input lock, shared survival resources, click movement,
## enemy turns, freeze and join, End Combat, disengage stun, no free reset, expedition exit escape,
## tactical cave-in timing and instant support break, and the --combat-test scenario.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }
# Natural room rows 1-4; a shaft is dug below x = 5 by the cave-in tests. Far chamber on the right
# (x 22..26) out of sight behind the wall for freeze/join checks.
const ROWS := [
	"##############################",
	"#................#############",
	"#................#############",
	"#................#####.......#",
	"#.............................",
	"###########################..#",
	"##############################",
	"##############################",
	"##############################",
	"##############################",
	"##############################",
	"##############################",
]

var world: World
var feature: CombatFeature


func _make_world(kind: StringName = &"underground") -> World:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(4, 2)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, kind)
	feature = get_tree().get_first_node_in_group(&"combat") as CombatFeature
	return world


func _cleanup() -> void:
	if is_instance_valid(world) and not world.is_queued_for_deletion():
		world.queue_free()
	await get_tree().process_frame


func _stats() -> PlayerStats:
	return (get_tree().get_first_node_in_group(&"player_stats") as SurvivalFeature).stats


func _select_sword() -> void:
	var belt := world.context.tools
	for i in belt.tools.size():
		if belt.tools[i].def.id == &"sword":
			belt.select(i)


## Swings at `target` (placed next to Rascal) and waits for the swing to resolve.
func _swing_at(target: EnemyActor) -> void:
	_select_sword()
	world.rascal.face_toward(target.global_position)
	world.rascal.aim_direction = (target.global_position - world.rascal.global_position).normalized()
	feature.mouse_cell_override = target.combatant.cell
	check(feature.start_swing(), "swing started")
	await physics_frames(40)


## Waits until it is Rascal's turn and no animation is playing.
func _wait_player_turn(max_frames: int = 600) -> void:
	for i in max_frames:
		if not feature.in_combat or (feature.is_player_turn() and not feature.is_busy()):
			return
		await get_tree().process_frame


func test_feature_loads_and_adds_sword() -> void:
	_make_world()
	check(feature != null, "combat feature loaded")
	check(world.context.tools.find(&"sword") != null, "sword added to the tool belt")
	check_eq(_stats().config.max_health, float(HeroSheet.get_persistent().max_hp()), "survival HP equals hero sheet HP (151)")
	await _cleanup()


func test_ambush_entry_mode_switch_and_shared_hp() -> void:
	_make_world()
	feature.hero.weapon = HeroSheet.equipment(&"starter_sword")  # plain sword: no test frost
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(5, 2))
	feature.dice_script = [15, 1, 20]  # opening hit, Rascal initiative 1, runt 20
	_select_sword()
	world.rascal.aim_direction = Vector2.RIGHT
	feature.mouse_cell_override = Vector2i(5, 2)
	feature.start_swing()
	check(not feature.in_combat, "combat waits for the swing animation to finish")
	await physics_frames(40)
	check(feature.in_combat, "hit on an unaware runt starts combat")
	check_eq(feature.encounter.opening, Encounter.Opening.PARTY_AMBUSH, "ambush context")
	check_eq(runt.combatant.pool.hp, 10, "opening damage once (45 - 35)")
	check(not world.rascal.input_enabled, "WASD / mining / support input locked")
	var surv := get_tree().get_first_node_in_group(&"player_stats") as SurvivalFeature
	check(surv.combat_mode, "survival in combat mode (no sprint regeneration)")
	check(surv.hud_panel.combat_layout, "combat HUD layout: bigger HP/MP, food/water hidden")
	check(feature.hud.visible, "tactical HUD shown")
	check(world.context.hud.tool_panels_hidden(), "overworld tool UI hidden")
	check_eq(world.context.hud.hotbar.current_tab(), &"combat", "the hotbar switched to the Combat tab")
	var before := world.context.tools.selected_index
	Input.parse_input_event(Keybinds.event_for(KEY_2))
	await get_tree().process_frame
	await get_tree().process_frame
	check_eq(world.context.tools.selected_index, before, "tool keys do nothing in combat")
	check_eq(feature.encounter.player().actions_left, 1, "ambush turn: opening Quick used one action")
	check(not feature.action_state(Encounter.QUICK_ATTACK).ok, "no second attack")
	check_eq(world.rascal.global_position, Grid.cell_to_world(Vector2i(4, 2)), "Rascal snapped to his cell")
	# Enemy turn: the runt hits back through survival's health.
	feature.dice_script = []
	feature.encounter.dice.script([15])
	await _wait_player_turn()
	feature.end_turn_pressed()
	await _wait_player_turn()
	check(_stats().health < 151.0, "runt damage lands on survival health")

	check_eq(feature.encounter.player().pool.get_hp(), roundi(_stats().health), "one shared HP value")
	await _cleanup()


func test_overworld_swing_that_connects_always_hits() -> void:
	# Stalker, 2026-12-11: a natural 2 (a miss in tactical combat) still hits in the overworld.
	_make_world()
	feature.hero.weapon = HeroSheet.equipment(&"starter_sword")  # plain sword: no test frost
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(5, 2))
	feature.dice_script = [2, 20, 1]
	await _swing_at(runt)
	check(feature.in_combat, "connected swing hits and starts combat")
	check_eq(runt.combatant.pool.hp, 10, "opening damage applied (45 - 35)")
	check(feature.hud.log_text().contains("always hits"), "log explains the guaranteed hit")
	await _cleanup()


func test_miss_does_not_start_combat_when_rolls_decide() -> void:
	# With the overworld always-hit option off, a rolled miss still only alerts the target.
	_make_world()
	feature.config = feature.config.duplicate()
	feature.config.overworld_attacks_always_hit = false
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(5, 2))
	feature.dice_script = [2]
	await _swing_at(runt)
	check(not feature.in_combat, "miss: no tactical combat")
	check(runt.combatant.aware, "target noticed Rascal")
	check(world.rascal.input_enabled, "overworld input still on")
	await _cleanup()


func test_swing_roots_rascal_through_recovery() -> void:
	_make_world()
	_select_sword()
	var r := world.rascal
	r.move_intent_override = Vector2.RIGHT
	check(feature.start_swing(), "swing at empty air started")
	var start := r.global_position
	await physics_frames(10)
	check(r.global_position.distance_to(start) < 0.5, "no movement during the swing")
	for i in 120:
		if not feature.swinging():
			break
		await get_tree().physics_frame
	check(feature.swing_locked(), "recovery window follows the swing")
	check(not feature.start_swing(), "cannot swing again during recovery")
	await physics_frames(5)
	check(r.global_position.distance_to(start) < 0.5, "no movement during recovery")
	await physics_frames(20)
	check(not feature.swing_locked(), "recovery ends after about 0.25 s")
	await physics_frames(10)
	check(r.global_position.distance_to(start) > 2.0, "movement resumes after recovery")
	r.move_intent_override = null
	await _cleanup()


func test_aware_enemy_approaches_and_starts_normal_combat() -> void:
	_make_world()
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(9, 2), true)
	for i in 300:
		if feature.in_combat:
			break
		await get_tree().physics_frame
	check(feature.in_combat, "aware runt closed in and started combat")
	check_eq(feature.encounter.opening, Encounter.Opening.NORMAL, "ordinary initiative")
	check(feature.encounter.combatants.has(runt.combatant), "runt participates")
	await _cleanup()


func test_click_move_end_turn_freeze_join_and_end_combat() -> void:
	_make_world()
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(5, 2))
	var far := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(25, 3))
	var far_pos := far.global_position
	feature.dice_script = [15, 20, 1]
	await _swing_at(runt)
	check(feature.in_combat, "combat started")
	check(not feature.encounter.combatants.has(far.combatant), "distant runt not involved")
	await _wait_player_turn()
	# Ambush turn: walk away along the room (movement is free; ZOC may hold Rascal).
	feature.encounter.config.zone_of_control = false
	check_eq(feature.click_cell(Vector2i(4, 4)), "moved", "ground click moves")
	await _wait_player_turn()
	check_eq(world.rascal.global_position, Grid.cell_to_world(Vector2i(4, 4)), "Rascal walked to the clicked cell")
	feature.end_turn_pressed()
	await _wait_player_turn()
	check_eq(far.global_position, far_pos, "uninvolved distant runt stays frozen")
	# Walk east along row 4 into the far chamber's sight: the far runt joins after the turn.
	feature.encounter.player().cell = Vector2i(19, 4)
	world.rascal.global_position = Grid.cell_to_world(Vector2i(19, 4))
	feature.end_turn_pressed()
	for i in 300:
		if feature.encounter.combatants.has(far.combatant):
			break
		await get_tree().process_frame
	check(feature.encounter.combatants.has(far.combatant), "far runt joins through perception")
	# Knock both out, then End Combat becomes available (it never ends on its own).
	runt.combatant.state = Combatant.State.INCAPACITATED
	far.combatant.state = Combatant.State.INCAPACITATED
	check(feature.can_end_combat(), "End Combat available")
	check(feature.in_combat, "combat did not end automatically")
	await _wait_player_turn()
	feature.end_combat_pressed()
	check(not feature.in_combat, "ended manually")
	check(world.rascal.input_enabled, "overworld input back")
	check(not world.context.hud.tool_panels_hidden(), "tool UI back")
	check(not (get_tree().get_first_node_in_group(&"player_stats") as SurvivalFeature).combat_mode, "survival back to exploration")
	await _cleanup()


func test_disengage_stun_and_no_free_reset() -> void:
	_make_world()
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(5, 2))
	feature.dice_script = [15, 20, 1]
	await _swing_at(runt)
	await _wait_player_turn()
	feature.encounter.config.zone_of_control = false
	# Get out of sight behind the wall at (17, 2)... simulate by making the runt unable to see.
	runt.combatant.vision_tiles = 0.0
	check(feature.can_end_combat(), "no hostile vision: End Combat available")
	feature.end_combat_pressed()
	check_near(runt.stun_time, 0.5, 0.05, "disengaged enemy stunned 0.5 s")
	check(runt.combatant.aware, "still aware")
	check(not feature.start_swing(), "no free reset: the turn's attack was already used")
	await _cleanup()


func test_expedition_exit_guarantees_escape() -> void:
	_make_world()
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(5, 2))
	feature.dice_script = [15, 20, 1]
	await _swing_at(runt)
	var enc := feature.encounter
	check(not enc.can_end(func(_h: Combatant, _p: Combatant) -> bool: return true), "enemies still see Rascal")
	Events.expedition_exit_requested.emit()
	check_eq(enc.outcome, Encounter.Outcome.ESCAPED, "exit escapes regardless")
	check(not feature.in_combat, "tactical mode left")
	await get_tree().process_frame
	await _cleanup()


func test_tactical_cave_in_falls_after_one_rascal_turn() -> void:
	_make_world()
	var structure := get_tree().get_first_node_in_group(&"structure") as StructureFeature
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(10, 2))
	runt.combatant.vision_tiles = 0.0  # keep it from interfering
	feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(5, 2))
	feature.dice_script = [15, 20, 1]
	await _swing_at(feature.enemies[1])
	await _wait_player_turn()
	# Dig a deep shaft during Rascal's turn: its bottom becomes critical and warns.
	for d in range(1, 7):
		world.context.terrain.set_terrain(Vector2i(5, 4 + d), &"floor")
	structure.system.refresh()
	check(not structure.system.zones.is_empty(), "cave-in warned")
	var zone_cells: Array[Vector2i] = structure.system.zones[0].cells.duplicate()
	await physics_frames(240)  # well past the 3 s overworld warning
	check_eq(world.context.terrain.get_terrain(zone_cells[0]).id, &"floor", "real time does not bring it down in combat")
	feature.end_turn_pressed()  # warned during this turn: not yet
	await _wait_player_turn()
	check_eq(world.context.terrain.get_terrain(zone_cells[0]).id, &"floor", "still standing after the enemies' turn")
	feature.end_turn_pressed()  # end of Rascal's next full turn: it falls
	await get_tree().process_frame
	check_eq(world.context.terrain.get_terrain(zone_cells[0]).id, &"rubble", "falls at the end of Rascal's next complete turn")
	await _cleanup()


func test_breaking_load_bearing_support_collapses_instantly() -> void:
	_make_world()
	var structure := get_tree().get_first_node_in_group(&"structure") as StructureFeature
	for d in range(1, 7):
		world.context.terrain.set_terrain(Vector2i(4, 4 + d), &"floor")
	structure.system.place_support(Vector2i(4, 6))
	structure.system.refresh()
	check(structure.system.zones.is_empty(), "support holds the shaft")
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(5, 2))
	feature.dice_script = [15, 20, 1]
	await _swing_at(runt)
	await _wait_player_turn()
	feature.encounter.player().cell = Vector2i(4, 4)
	world.rascal.global_position = Grid.cell_to_world(Vector2i(4, 4))
	check(structure.system.removal_is_unsafe(Vector2i(4, 6)), "support is load-bearing")
	feature.select_action(Encounter.INTERACT)
	check_eq(feature.click_cell(Vector2i(4, 6)), "refused", "first try: danger symbol, nothing spent")
	check_eq(feature.encounter.player().actions_left, 1, "no action spent on the refusal")
	check_eq(feature.click_cell(Vector2i(4, 6)), "support", "second try breaks it")
	check_eq(world.context.terrain.get_terrain(Vector2i(4, 10)).id, &"rubble", "instant collapse, no turn delay")
	check_eq(feature.encounter.player().actions_left, 0, "breaking cost one action")
	await _cleanup()


func test_combat_test_scenario_places_runts_deterministically() -> void:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	var map := CaveGenerator.generate(12345)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	feature = get_tree().get_first_node_in_group(&"combat") as CombatFeature
	var a := feature.spawn_test_scenario()
	check_eq(a.size(), 2, "two runts placed")
	var cells := a.map(func(e: EnemyActor) -> Vector2i: return e.combatant.cell)
	await _cleanup()
	world = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	feature = get_tree().get_first_node_in_group(&"combat") as CombatFeature
	var b := feature.spawn_test_scenario()
	check_eq(b.map(func(e: EnemyActor) -> Vector2i: return e.combatant.cell), cells, "same cells every run")
	await _cleanup()
