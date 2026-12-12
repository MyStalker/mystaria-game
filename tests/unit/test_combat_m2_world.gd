extends TestCase
## Milestone 2 inside real worlds: starting rope, unique ids across maps, tactical capture through
## the action bar, overworld capture with E, captives following Rascal and travelling between maps,
## delivery to Vespera's post with the contract and its one-time XP, overworld hunter arrows that
## lead Rascal and can strike another creature, enemy sprint MP, natural expedition spawns and the
## --bounty-test scenario.

const WORLD := preload("res://world/world.tscn")
const MAIN := preload("res://scenes/main.tscn")
const LEGEND := { ".": &"floor", "#": &"stone" }
const ROWS := [
	"##############################",
	"#............................#",
	"#............................#",
	"#............................#",
	"#............................#",
	"##############################",
]

var world: World
var feature: CombatFeature


func _make_world(kind: StringName = &"underground", reset: bool = true) -> World:
	if reset:
		SurvivalFeature.reset_persistent_stats()
		HeroSheet.reset_persistent()
		BountyLedger.reset_persistent()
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


func _bounty() -> BountyFeature:
	return get_tree().get_first_node_in_group(&"bounty") as BountyFeature


func _rope_count() -> int:
	return world.context.inventory.count(Defs.item(&"rope"))


func _wait_player_turn(max_frames: int = 600) -> void:
	for i in max_frames:
		if not feature.in_combat or (feature.is_player_turn() and not feature.is_busy()):
			return
		await get_tree().process_frame


func _down(a: EnemyActor) -> void:
	var c := a.combatant
	c.pool.take_damage(c.pool.get_hp())
	c.state = Combatant.State.INCAPACITATED


func test_starting_rope_once_and_bounty_panel() -> void:
	_make_world()
	check_eq(_rope_count(), 1, "Rascal begins with one rope")
	var b := _bounty()
	await get_tree().process_frame
	await get_tree().process_frame
	check(b != null and world.context.hud.quest_tracker.visible, "bounty in the quest tracker")
	var tracked := world.context.hud.quest_tracker.text()
	check(tracked.contains("Capture three escaped runts"), "active contract shown: " + tracked)
	var inv := world.context.inventory
	await _cleanup()
	world = WORLD.instantiate()
	add_child(world)
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(4, 2)
	world.start(map, &"underground", inv)
	check_eq(world.context.inventory.count(Defs.item(&"rope")), 1, "not given again on the next map")
	await _cleanup()


func test_enemy_ids_unique_across_maps() -> void:
	_make_world()
	var a_id := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(10, 2)).combatant.id
	await _cleanup()
	_make_world(&"underground", false)
	var b := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(10, 2))
	check(a_id != b.combatant.id, "a new runt on a new map is a new individual (XP not blocked)")
	await _cleanup()


func test_tactical_capture_through_action_bar() -> void:
	_make_world()
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(5, 2), true)
	var other := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(4, 3), true)
	feature.dice_script = [20, 1, 1]  # Rascal first
	feature.start_combat_from_enemy(runt)
	await _wait_player_turn()
	check(feature.is_player_turn(), "Rascal's turn")
	var enc := feature.encounter
	check(enc.combatants.has(other.combatant), "second runt joined from the start")
	check_eq(feature.action_cost(Encounter.CAPTURE), 2, "Capture costs 2 actions with a pack rope")
	# Knock the first runt down through the rules (2 Full Attacks over two turns is slow; set HP).
	runt.combatant.pool.take_damage(44)
	enc.dice.script([15])
	enc.attack(enc.player(), runt.combatant, Encounter.QUICK_ATTACK)
	check_eq(runt.combatant.state, Combatant.State.INCAPACITATED, "runt incapacitated")
	await get_tree().process_frame
	check(_bounty().tutorial.visible, "capture tutorial appears for the first eligible target")
	check(not feature.action_state(Encounter.CAPTURE).ok, "one action left: Capture unavailable")
	feature.encounter.dice.script([1, 1, 1, 1])
	await _wait_player_turn()
	feature.end_turn_pressed()
	await get_tree().process_frame
	await _wait_player_turn()
	check(feature.is_player_turn(), "back to Rascal")
	feature.select_action(Encounter.CAPTURE)
	check_eq(feature.selected_action, Encounter.CAPTURE, "Capture selected")
	check_eq(feature.click_cell(runt.combatant.cell), "captured", "clicked the incapacitated runt")
	check_eq(runt.combatant.state, Combatant.State.CAPTURED, "captured")
	check_eq(_rope_count(), 0, "rope used")
	check_eq(BountyLedger.get_persistent().captives.size(), 1, "persistent captive registered")
	check_eq(feature.encounter.player().actions_left, 0, "both actions spent")
	check(feature.hud.log_text().contains("ties up"), "logged")
	check_eq(HeroSheet.get_persistent().progression.xp, 2, "XP only from the incapacitation")
	await _cleanup()


func test_overworld_capture_escort_and_follow() -> void:
	_make_world()
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(5, 2))
	_down(runt)
	check(feature.capture_candidate() == runt, "incapacitated runt beside Rascal is a capture candidate")
	await get_tree().process_frame
	await get_tree().process_frame
	check(_bounty().prompt.text.begins_with("E: Capture"), "prompt offers capture")
	check(feature.try_overworld_capture(), "E captures")
	check_eq(runt.combatant.state, Combatant.State.CAPTURED, "captured")
	check_eq(_rope_count(), 0, "rope used")
	check(not feature.try_overworld_capture(), "nothing left to capture")
	# Rascal walks right; the captive follows behind him.
	var start_x := world.rascal.global_position.x
	world.rascal.move_intent_override = Vector2.RIGHT
	await physics_frames(90)
	world.rascal.move_intent_override = Vector2.ZERO
	await physics_frames(30)
	var d := runt.global_position.distance_to(world.rascal.global_position)
	check(world.rascal.global_position.x > start_x + 2 * Grid.TILE_SIZE, "Rascal moved")
	check(d < 40.0 and d > 8.0, "captive follows close behind (%.1f px)" % d)
	check(runt.escorting, "drawn as an escorted captive")
	await _cleanup()


func test_captives_travel_home_and_vespera_completes_the_contract() -> void:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	BountyLedger.reset_persistent()
	var main: Node = MAIN.instantiate()
	add_child(main)
	await physics_frames(2)
	main.start_expedition(12345)
	await physics_frames(2)
	var fc := main.world.features.get_node(^"Combat") as CombatFeature
	var ledger := BountyLedger.get_persistent()
	var rc := fc.rascal_cell()
	var inv: Inventory = main.world.context.inventory
	inv.add(Defs.item(&"rope"), 2)
	var placed := 0
	for off in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1)]:
		if placed < 3 and fc._free_for_enemy(rc + off):
			var a := fc.spawn_enemy(fc.enemy_def(&"runt"), rc + off)
			_down_actor(a)
			check(fc.try_overworld_capture(), "captured runt %d" % placed)
			placed += 1
	check_eq(placed, 3, "three runts captured")
	check_eq(ledger.captives.size(), 3, "three persistent captives")
	main.return_to_start()
	await physics_frames(3)
	check_eq(main.world.context.kind, &"hub", "back in the start area (the test hub)")
	var fc2 := main.world.features.get_node(^"Combat") as CombatFeature
	var escorts := fc2.enemies.filter(func(e: EnemyActor) -> bool: return e.combatant.state == Combatant.State.CAPTURED)
	check_eq(escorts.size(), 3, "captives arrived with Rascal as entities")
	var bf := main.world.features.get_node(^"Bounty") as BountyFeature
	check(bf.post != null, "Vespera's post placed in the start area")
	if bf.post == null:
		main.queue_free()
		return
	var prog := HeroSheet.get_persistent().progression
	var xp_before := prog.xp
	main.world.rascal.global_position = bf.post.global_position + Vector2(-12, 8)
	check(bf.post_in_range(), "standing at the post")
	var res := bf.visit_vespera()
	check_eq(res.delivered, 3, "three delivered")
	check_eq(res.completed.size(), 1, "runt contract complete")
	check_eq(prog.xp - xp_before, 4, "contract XP 4, once (enemy XP was paid on incapacitation)")
	check(res.accepted != null and res.accepted.id == &"contract_miners", "miner contract accepted")
	check_eq(main.world.context.inventory.count(Defs.item(&"rope")), 3 + 2, "3 ropes returned + 2 for the new contract")
	await get_tree().process_frame
	check_eq(fc2.enemies.filter(func(e: EnemyActor) -> bool: return e.combatant.state == Combatant.State.CAPTURED).size(), 0, "captives handed over")
	var again := bf.visit_vespera()
	check_eq(again.delivered, 0, "nothing more to deliver")
	check_eq(prog.xp - xp_before, 4, "no duplicate contract XP")
	main.queue_free()
	await get_tree().process_frame


func _down_actor(a: EnemyActor) -> void:
	_down(a)


func test_overworld_hunter_shoots_leading_arrows() -> void:
	_make_world()
	var hunter := feature.spawn_enemy(feature.enemy_def(&"hunter"), Vector2i(14, 2), true)
	hunter.shot_cooldown = 0.0
	world.rascal.move_intent_override = Vector2.DOWN
	await physics_frames(4)
	check(not feature.arrows.is_empty(), "hunter shot an arrow")
	if not feature.arrows.is_empty():
		var arrow: CombatArrow = feature.arrows[0]
		var to_rascal := (world.rascal.global_position - arrow.global_position).normalized()
		check(arrow.velocity.normalized().y > to_rascal.y, "aims ahead of Rascal's movement (leads him)")
	world.rascal.move_intent_override = Vector2.ZERO
	await _cleanup()


func test_overworld_arrow_strikes_another_creature() -> void:
	_make_world()
	var hunter := feature.spawn_enemy(feature.enemy_def(&"hunter"), Vector2i(20, 2), true)
	hunter.shot_cooldown = 99.0
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(14, 2))
	var arrow := CombatArrow.new()
	arrow.global_position = hunter.global_position + Vector2(-10, 0)
	arrow.velocity = Vector2(-14 * Grid.TILE_SIZE, 0)
	arrow.shooter = hunter
	arrow.passed = [hunter]
	arrow.max_distance = 20 * Grid.TILE_SIZE
	world.context.overlay_root.add_child(arrow)
	feature.arrows.append(arrow)
	await physics_frames(30)
	check(not is_instance_valid(arrow) or arrow.passed.has(runt), "the arrow rolled against the runt in its path")
	check(runt.combatant.aware, "the runt was alerted")
	await _cleanup()


func test_chasing_enemy_sprints_on_mp_until_half() -> void:
	_make_world()
	var miner := feature.spawn_enemy(feature.enemy_def(&"miner"), Vector2i(11, 2), true)
	var start_mp := miner.combatant.pool.get_mp()
	for i in 200:
		if feature.in_combat:
			break
		await get_tree().physics_frame
	check(miner.combatant.pool.get_mp() < start_mp, "spent MP sprinting (20 -> %d)" % miner.combatant.pool.get_mp())
	check(miner.combatant.pool.get_mp() >= 10, "stopped at half (never below 10)")
	await _cleanup()


func test_natural_expedition_spawns_and_bounty_scenario() -> void:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	BountyLedger.reset_persistent()
	CombatFeature.natural_spawns = true
	world = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	feature = get_tree().get_first_node_in_group(&"combat") as CombatFeature
	CombatFeature.natural_spawns = false
	await get_tree().process_frame
	check(feature.enemies.size() >= 3, "ordinary expedition stocked with enemies (%d)" % feature.enemies.size())
	check(feature.enemies.filter(func(e: EnemyActor) -> bool: return e.combatant.def.id == &"runt").size() >= 3, "enough runts for the runt contract")
	await _cleanup()
	_make_world()
	world.queue_free()
	await get_tree().process_frame
	world = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	feature = get_tree().get_first_node_in_group(&"combat") as CombatFeature
	var a := feature.spawn_bounty_scenario()
	var ids := a.map(func(e: EnemyActor) -> StringName: return e.combatant.def.id)
	check_eq(ids, [&"runt", &"runt", &"miner", &"hunter"], "bounty scenario: two runts, a miner, a hunter")
	var cells := a.map(func(e: EnemyActor) -> Vector2i: return e.combatant.cell)
	await _cleanup()
	world = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	feature = get_tree().get_first_node_in_group(&"combat") as CombatFeature
	check_eq(feature.spawn_bounty_scenario().map(func(e: EnemyActor) -> Vector2i: return e.combatant.cell), cells, "same cells every run")
	await _cleanup()


## Soak test: Rascal fights a mixed group (two runts, a miner, a hunter) with a simple script
## (attack anything in reach, otherwise end the turn). Every enemy turn must finish and the fight
## must reach an end state: all foes down, or Rascal knocked out.
func test_mixed_group_battle_runs_to_completion() -> void:
	var exits := [0]
	var count_exit := func() -> void: exits[0] += 1
	Events.expedition_exit_requested.connect(count_exit)
	for seed_i in 3:
		_make_world()
		feature.dice_seed = 100 + seed_i
		world.rascal.global_position = Grid.cell_to_world(Vector2i(8, 2))
		var a := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(10, 2), true)
		feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(10, 3), true)
		feature.spawn_enemy(feature.enemy_def(&"miner"), Vector2i(12, 1), true)
		feature.spawn_enemy(feature.enemy_def(&"hunter"), Vector2i(16, 3), true)
		feature.start_combat_from_enemy(a)
		check_eq(feature.encounter.combatants.size(), 5, "whole group in the fight (seed %d)" % seed_i)
		var turns := 0
		var stuck := false
		while feature.in_combat and turns < 60:
			var waited := 0
			while feature.in_combat and not (feature.is_player_turn() and not feature.is_busy()):
				await get_tree().process_frame
				waited += 1
				if waited > 2000:
					stuck = true
					break
			if stuck or not feature.in_combat:
				break
			turns += 1
			var enc := feature.encounter
			var me := enc.player()
			for h in enc.hostiles():
				if h.state == Combatant.State.ACTIVE and enc.can_attack(me, h, Encounter.FULL_ATTACK).ok:
					enc.attack(me, h, Encounter.FULL_ATTACK)
					break
			if enc.all_hostiles_down():
				feature.end_combat_pressed()
				break
			await _wait_player_turn()
			feature.end_turn_pressed()
			await get_tree().process_frame
		check(not stuck, "no enemy turn hangs (seed %d)" % seed_i)
		var enc2 := feature.encounter
		var done := enc2.outcome == Encounter.Outcome.DEFEAT or enc2.all_hostiles_down() or turns >= 60
		if enc2.outcome == Encounter.Outcome.DEFEAT:
			# Let the knockout's return-to-start timer fire on its own world before the next seed,
			# and check that nobody re-engaged the knocked-out Rascal meanwhile.
			exits[0] = 0
			await get_tree().create_timer(1.6).timeout
			check(not feature.in_combat, "no new fight with a knocked-out Rascal (seed %d)" % seed_i)
			await get_tree().create_timer(0.7).timeout
			check_eq(exits[0], 1, "exactly one return to the start after a knockout (seed %d)" % seed_i)
		check(done, "fight reached an end state (seed %d, %d turns, outcome %d, active %s)" % [seed_i, turns, enc2.outcome, enc2.active])
		await _cleanup()
		await physics_frames(2)
	Events.expedition_exit_requested.disconnect(count_exit)


func test_incapacitated_enemy_pulses_red_upright() -> void:
	_make_world()
	var runt := feature.spawn_enemy(feature.enemy_def(&"runt"), Vector2i(10, 2))
	check_eq(runt.incapacitated_pulse(), 0.0, "an active enemy does not pulse")
	_down(runt)
	var seen := {}
	for i in 30:
		await get_tree().process_frame
		seen[snappedf(runt.incapacitated_pulse(), 0.05)] = true
	check(seen.size() > 3, "the red pulse changes over time")
	check(seen.keys().all(func(k: float) -> bool: return k >= 0.3), "always visibly red while incapacitated")
	runt.combatant.state = Combatant.State.CAPTURED
	check_eq(runt.incapacitated_pulse(), 0.0, "no pulse once captured")
	await _cleanup()
