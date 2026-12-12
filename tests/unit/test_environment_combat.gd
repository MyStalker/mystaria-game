extends TestCase
## The environment inside tactical combat: difficult water and ice on the shared grid, steam and
## smoke Attack penalties and vision blocking, round-based ageing, and (in a real World) the
## environment feature: clock pause in combat, reservoir refill on tactical moves, collapse
## hazards mirrored from the structure feature, hostile vision through steam, and the
## --environment-test scenario.

const LEGEND := { ".": &"floor", "#": &"stone" }
const ROOM := [
	"##############",
	"#............#",
	"#............#",
	"#............#",
	"#............#",
	"##############",
]
const RUNT := preload("res://data/combat/enemies/runt.tres")
const WORLD := preload("res://world/world.tscn")

var env: TacticalEnvironment
var world: World


func _setup(rolls: Array = []) -> Encounter:
	var map := TerrainMap.from_rows(PackedStringArray(ROOM), LEGEND)
	var dice := CombatDice.new(7)
	dice.script(rolls)
	var enc := Encounter.new(map, CombatConfig.new(), dice)
	env = TacticalEnvironment.new(map, EnvironmentConfig.new())
	enc.set_environment(env)
	var sc := SurvivalConfig.new()
	sc.max_health = 151
	var rascal := Combatant.from_hero(HeroSheet.benchmark(1), PlayerStatsPool.new(PlayerStats.new(sc)))
	rascal.cell = Vector2i(2, 2)
	enc.add(rascal)
	return enc


func _runt(enc: Encounter, cell: Vector2i) -> Combatant:
	var r := Combatant.from_enemy(RUNT, &"runt_env")
	r.cell = cell
	enc.add(r)
	return r


func test_ice_and_deep_water_cost_double_puddles_do_not() -> void:
	var enc := _setup()
	_runt(enc, Vector2i(12, 4))
	enc.dice.script([20, 1])
	enc.start(Encounter.Opening.NORMAL)
	var me := enc.player()
	env.deposit_water(Vector2i(3, 2), 1)
	check_eq(enc.preview_move(me, Vector2i(3, 2)).cost, 1, "a puddle costs a normal step")
	env.add_ice(Vector2i(2, 3))
	check_eq(enc.preview_move(me, Vector2i(2, 3)).cost, 2, "ice costs 2")
	env.set_deep_water(Vector2i(1, 2))
	check_eq(enc.preview_move(me, Vector2i(1, 2)).cost, 2, "deep water costs 2")
	env.set_river(Vector2i(1, 1))
	check_eq(enc.preview_move(me, Vector2i(1, 1)).cost, 2, "a river costs 2")
	var mv := enc.move(me, Vector2i(2, 3))
	check(mv.ok, "moved onto ice")
	check_eq(me.move_used, 2, "spent 2 of 6 tiles")


func test_steam_penalises_attacks_along_the_line() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	enc.dice.script([20, 1])
	enc.start(Encounter.Opening.NORMAL)
	var me := enc.player()
	var clear := enc.attack_preview(me, runt, Encounter.QUICK_ATTACK)
	env.make_steam(Vector2i(3, 2), 1)
	var veiled := enc.attack_preview(me, runt, Encounter.QUICK_ATTACK)
	check_eq(enc.concealment_between(me, runt), 1, "the runt's own tile is steamed: -1")
	check_eq(veiled.bonus, clear.bonus - 1, "preview shows the -1")
	enc.dice.script([10])
	var r := enc.attack(me, runt, Encounter.QUICK_ATTACK)
	check_eq(r.concealment, 1, "the roll carries the penalty")
	check_eq(r.bonus, clear.bonus - 1, "applied to the attack bonus")


func test_heavy_smoke_blocks_direct_attacks() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(2, 4))
	enc.dice.script([20, 1])
	enc.start(Encounter.Opening.NORMAL)
	var me := enc.player()
	me.cell = Vector2i(2, 1)
	me.reach = 3  # a long reach so the line crosses tiles (melee beside a cloud is rarely blocked)
	for y in range(2, 5):
		env._atmos[Vector2i(2, y)] = { TacticalEnvironment.SMOKE: 60.0, TacticalEnvironment.STEAM: 60.0 }
	env._atmos[me.cell] = { TacticalEnvironment.SMOKE: 60.0 }
	check_eq(enc.concealment_between(me, runt), 9, "three smoke+steam tiles: -9 (own tile not counted)")
	check(enc.can_attack(me, runt, Encounter.QUICK_ATTACK).ok, "-9 still allows the attack")
	env._atmos.erase(Vector2i(2, 4))
	env.add_smoke(Vector2i(2, 4), 1)
	env.make_steam(Vector2i(2, 4), 0)
	env._atmos[Vector2i(2, 4)][TacticalEnvironment.STEAM] = 60.0
	env.config.smoke_penalty_per_tile = 3
	check_eq(enc.concealment_between(me, runt), 12, "denser smoke: -12")
	var r := enc.can_attack(me, runt, Encounter.QUICK_ATTACK)
	check(not r.ok, "-10 or worse blocks the direct attack")


func test_environment_ages_one_round_per_combat_round() -> void:
	var enc := _setup()
	_runt(enc, Vector2i(12, 4))
	env.make_steam(Vector2i(6, 2), 1)
	enc.dice.script([20, 1])
	enc.start(Encounter.Opening.NORMAL)
	check_eq(env.rounds, 0, "round 1 starts without ageing")
	check_near(env.steam_seconds(Vector2i(6, 2)), 60.0, 0.001, "full minute left")
	for i in 3:
		enc.end_turn()  # Rascal
		enc.end_turn()  # runt
	check_eq(enc.round_number, 4, "three more rounds")
	check_eq(env.rounds, 3, "environment advanced three rounds")
	check_near(env.steam_seconds(Vector2i(6, 2)), 42.0, 0.001, "18 s of steam used up")


# --- In a real World ------------------------------------------------------------------------

const WROWS := [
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


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	EnvironmentFeature.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(WROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(4, 2)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	return world


func _cleanup() -> void:
	if is_instance_valid(world) and not world.is_queued_for_deletion():
		world.queue_free()
	await get_tree().process_frame


func _wait_player_turn(f: CombatFeature, max_frames: int = 600) -> void:
	for i in max_frames:
		if not f.in_combat or (f.is_player_turn() and not f.is_busy()):
			return
		await get_tree().process_frame


func test_feature_clock_pauses_in_combat_and_tactical_moves_refill() -> void:
	_make_world()
	var ef := get_tree().get_first_node_in_group(&"environment") as EnvironmentFeature
	var cf := get_tree().get_first_node_in_group(&"combat") as CombatFeature
	check(ef != null and ef.env != null, "environment feature loaded")
	check(world.hud.find_child("EnvironmentPanel", true, false) == null, "no reservoir line on the HUD")
	ef.env.make_steam(Vector2i(10, 2), 1)
	await physics_frames(30)
	check(ef.env.steam_seconds(Vector2i(10, 2)) < 60.0, "overworld: steam ages in real time")
	# Start combat with a runt next to Rascal.
	var runt := cf.spawn_enemy(cf.enemy_def(&"runt"), Vector2i(5, 2))
	cf.dice_script = [15, 20, 1]
	for i in world.context.tools.tools.size():
		if world.context.tools.tools[i].def.id == &"sword":
			world.context.tools.select(i)
	world.rascal.aim_direction = Vector2.RIGHT
	cf.mouse_cell_override = Vector2i(5, 2)
	cf.start_swing()
	await physics_frames(40)
	check(cf.in_combat, "combat started")
	check(ef.turn_based, "environment follows rounds in combat")
	check(cf.encounter.environment == ef.env, "encounter shares the environment")
	var t := ef.env.steam_seconds(Vector2i(10, 2))
	await physics_frames(30)
	check_near(ef.env.steam_seconds(Vector2i(10, 2)), t, 0.0001, "no real-time ageing in combat")
	# Tactical move through a river refills the reservoir.
	await _wait_player_turn(cf)
	var me := cf.encounter.player()
	var river := me.cell + Vector2i(0, 1)
	ef.env.set_river(river)
	ef.reservoir.units = 0
	check(cf.encounter.grid.is_difficult(river), "the river is difficult on the tactical grid")
	cf.selected_action = &""
	var res := cf.click_cell(river)
	check_eq(res, "moved", "moved into the river")
	check(me.cell == river, "arrived")
	check_eq(ef.reservoir.units, 3, "walking through the river refilled 3 units")
	runt.combatant.state = Combatant.State.INCAPACITATED
	cf.end_combat_pressed()
	check(not cf.in_combat and not ef.turn_based, "back to real time after combat")
	await _cleanup()


func test_hostile_vision_blocked_by_thick_steam_and_smoke() -> void:
	_make_world()
	var ef := get_tree().get_first_node_in_group(&"environment") as EnvironmentFeature
	var cf := get_tree().get_first_node_in_group(&"combat") as CombatFeature
	var runt := cf.spawn_enemy(cf.enemy_def(&"runt"), Vector2i(10, 2))
	var me := Combatant.new()
	me.cell = Vector2i(4, 2)
	check(cf._sees(runt.combatant, me), "clear air: the runt sees Rascal")
	for x in range(5, 10):
		ef.env._atmos[Vector2i(x, 2)] = { TacticalEnvironment.SMOKE: 60.0 }
	check(not cf._sees(runt.combatant, me), "five smoke tiles (-10) hide Rascal")
	await _cleanup()


func test_collapse_warnings_appear_on_the_hazard_layer() -> void:
	_make_world()
	var ef := get_tree().get_first_node_in_group(&"environment") as EnvironmentFeature
	var sf := get_tree().get_first_node_in_group(&"structure") as StructureFeature
	# Dig a shaft south of x = 5 deep enough to go critical (same trick as the structure tests).
	var dug: Array[Vector2i] = []
	for y in range(5, 10):
		var c := Vector2i(5, y)
		if world.context.terrain.in_bounds(c):
			world.context.terrain.set_terrain(c, &"floor")
			dug.append(c)
	await physics_frames(3)
	var pending := sf.system.pending_cells()
	check(not pending.is_empty(), "the shaft is critical: a cave-in is pending")
	for c in pending:
		check(ef.env.is_hazard(c, TacticalEnvironment.COLLAPSE), "pending cave-in tile %s is a hazard" % c)
	for z in sf.system.zones.duplicate():
		sf.system.collapse(z)
	await physics_frames(2)
	for c in pending:
		check(not ef.env.is_hazard(c), "hazard cleared once the roof fell (%s)" % c)
	await _cleanup()


func test_environment_test_scenario_is_repeatable() -> void:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	EnvironmentFeature.reset_persistent()
	world = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	var ef := get_tree().get_first_node_in_group(&"environment") as EnvironmentFeature
	var a := ef.build_test_scenario()
	check(a.river.size() > 0, "river painted")
	check(a.pool.size() > 0, "deep pool painted")
	check_eq(a.puddles.size(), 4, "four puddles")
	check(a.ice.size() > 0, "ice painted")
	check_eq(a.steam.size(), 9, "one puddle of steam")
	check(a.has("runt"), "test runt spawned")
	await _cleanup()
	EnvironmentFeature.reset_persistent()
	world = WORLD.instantiate()
	add_child(world)
	world.start(CaveGenerator.generate(12345), &"underground")
	ef = get_tree().get_first_node_in_group(&"environment") as EnvironmentFeature
	var b := ef.build_test_scenario()
	check_eq(b.river, a.river, "same river")
	check_eq(b.ice, a.ice, "same ice")
	check_eq(b.steam, a.steam, "same steam")
	check_eq(b.runt, a.runt, "same runt cell")
	await _cleanup()
