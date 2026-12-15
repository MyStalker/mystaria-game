extends TestCase
## Lamps and fire (Stalker, 2026-12-15): Rascal's lantern starts lit and lights at least half the
## screen; every enemy carries a slightly dimmer lantern; random standing lamps keep about a
## quarter of the cave lit; lamps can be attacked (10 hp) and a broken one sets its tile and the
## eight round it on fire, dealing 50 fire damage to everyone in that block; moving through fire
## in combat builds 50 Burning once per turn; fire lights its surroundings and burns out after
## 18 s out of combat or one 6 s round in combat; water turns to steam instead of burning.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor" }
## An open hall big enough for the whole lantern disc.
const HALL := [
	"##########################",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#............S...........#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"#........................#",
	"##########################",
]

var world: World


func _map(rows: Array) -> TerrainMap:
	var map := TerrainMap.from_rows(PackedStringArray(rows), LEGEND)
	for y in rows.size():
		var x: int = rows[y].find("S")
		if x >= 0:
			map.metadata["spawn_cell"] = Vector2i(x, y)
	return map


func _make_world(map: TerrainMap) -> World:
	SurvivalFeature.reset_persistent_stats()
	HeroSheet.reset_persistent()
	BountyLedger.reset_persistent()
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	return world


func _lighting() -> Node:
	return get_tree().get_first_node_in_group(&"lighting")


func _combat() -> CombatFeature:
	return get_tree().get_first_node_in_group(&"combat") as CombatFeature


## Puts out every fixed light (torches, lamps) and every enemy lantern; Rascal's stays.
func _fixed_lights_off() -> void:
	for n in get_tree().get_nodes_in_group(&"light_source"):
		if n is EnemyLantern:
			n.doused = true
		elif n is CaveLight:
			n.set_on(false)
	_lighting().update_now()


func _teardown() -> void:
	if world != null:
		world.free()
		world = null
	await get_tree().process_frame


func _wait_player_turn(max_frames: int = 600) -> void:
	var f := _combat()
	for i in max_frames:
		if not f.in_combat or (f.is_player_turn() and not f.is_busy()):
			return
		await get_tree().process_frame


func _lamp_at(cell: Vector2i) -> CaveLight:
	var l: Node = _lighting()
	var props: Node2D = world.get_node("Props")
	return l._spawn_lamp(cell, props)


# --- Rascal's lantern ------------------------------------------------------------------------

func test_lantern_starts_lit_and_lights_half_the_screen() -> void:
	_make_world(_map(HALL))
	await physics_frames(2)
	_fixed_lights_off()
	var lantern: CarriedLantern = _lighting().lantern
	check(lantern != null and lantern.light_is_on(), "Rascal's lantern starts lit")
	# Default zoom 2.0 on the 1280x720 base: 20 x 11.25 tiles = 225 tiles on screen.
	var screen_tiles := (1280.0 / 2.0 / Grid.TILE_SIZE) * (720.0 / 2.0 / Grid.TILE_SIZE)
	var lit := 0
	var map: TerrainMap = world.context.terrain
	for c in map.cells():
		if _lighting().is_cell_lit(c):
			lit += 1
	check(lit >= screen_tiles * 0.5, "in the open it lights at least half the screen (%d of %d tiles)" % [lit, int(screen_tiles)])
	await _teardown()


# --- Enemy lanterns ---------------------------------------------------------------------------

func test_enemies_carry_slightly_dimmer_lanterns() -> void:
	_make_world(_map(HALL))
	await physics_frames(2)
	var combat := _combat()
	var runt := combat.spawn_enemy(combat.enemy_def(&"runt"), Vector2i(4, 2))
	await physics_frames(2)
	var el := runt.get_meta(&"lantern", null) as EnemyLantern
	check(el != null, "the runt carries a lantern")
	if el == null:
		await _teardown()
		return
	var mine: float = _lighting().lantern.light_radius_tiles()
	check(el.light_is_on(), "it is lit")
	check(el.light_radius_tiles() < mine and el.light_radius_tiles() >= mine * 0.8,
			"slightly less light than Rascal's (%.2f vs %.2f tiles)" % [el.light_radius_tiles(), mine])
	# With every other light out, the runt's own lantern lights the floor round it.
	_fixed_lights_off()
	el.doused = false
	_lighting().toggle_lantern()
	_lighting().update_now()
	check(_lighting().is_cell_lit(Vector2i(6, 2)), "its light reaches two tiles away")
	check(not _lighting().is_cell_lit(Vector2i(20, 10)), "but not across the hall")
	# A downed runt drops its light.
	runt.combatant.state = Combatant.State.INCAPACITATED
	check(not el.light_is_on(), "an incapacitated runt's lantern goes out")
	await _teardown()


# --- Lamps ------------------------------------------------------------------------------------

func test_lamps_keep_a_quarter_of_the_cave_lit() -> void:
	for seed in [12345, 777]:
		_make_world(CaveGenerator.generate(seed))
		await physics_frames(2)
		var l: Node = _lighting()
		check(l.lamps_placed > 0, "seed %d: lamps were scattered (%d)" % [seed, l.lamps_placed])
		check(l.fixed_coverage >= 0.25, "seed %d: torches and lamps light a quarter of the floor (%.0f%%)" % [seed, l.fixed_coverage * 100.0])
		check(l.fixed_coverage < 0.4, "seed %d: about a quarter, not most of it (%.0f%%)" % [seed, l.fixed_coverage * 100.0])
		var all_ten := true
		for lamp: CaveLight in l.lamps:
			if lamp.max_hp != 10 or lamp.hp != 10:
				all_ten = false
		check(all_ten, "seed %d: every lamp has 10 hp" % seed)
		var spawn: Vector2i = world.context.terrain.metadata.spawn_cell
		var clear := true
		for lamp: CaveLight in l.lamps:
			if maxi(absi(lamp.cell.x - spawn.x), absi(lamp.cell.y - spawn.y)) <= 2:
				clear = false
		check(clear, "seed %d: no lamp on or right next to the spawn" % seed)
		await _teardown()
	# Same seed, same lamps.
	_make_world(CaveGenerator.generate(777))
	await physics_frames(2)
	var first: Array = _lighting().lamps.map(func(x: CaveLight) -> Vector2i: return x.cell)
	await _teardown()
	_make_world(CaveGenerator.generate(777))
	await physics_frames(2)
	var second: Array = _lighting().lamps.map(func(x: CaveLight) -> Vector2i: return x.cell)
	check_eq(second, first, "a cave always gets the same lamps")
	await _teardown()


func test_breaking_a_lamp_sets_three_by_three_on_fire_and_burns_who_stands_there() -> void:
	_make_world(_map(HALL))
	await physics_frames(2)
	var combat := _combat()
	var lamp := _lamp_at(Vector2i(8, 3))
	var runt := combat.spawn_enemy(combat.enemy_def(&"runt"), Vector2i(9, 4))
	var far := combat.spawn_enemy(combat.enemy_def(&"runt"), Vector2i(20, 9))
	await physics_frames(1)
	var hp_before := runt.combatant.pool.total()
	var far_before := far.combatant.pool.total()
	check(not lamp.take_damage(9), "9 damage: the lamp still stands")
	check_eq(lamp.hp, 1, "1 hp left")
	check(lamp.take_damage(4), "the 10th point breaks it")
	check(lamp.is_broken and not lamp.light_is_on(), "a broken lamp gives no light")
	var fire: CaveFire = _lighting().fire
	check_eq(fire.burning_cells().size(), 9, "its tile and the eight round it are burning")
	check(fire.is_burning(Vector2i(7, 2)) and fire.is_burning(Vector2i(9, 4)), "corners included")
	check(not fire.is_burning(Vector2i(10, 3)), "two tiles away is not")
	var lost := hp_before - runt.combatant.pool.total()
	check(lost == 50 or runt.combatant.state != Combatant.State.ACTIVE,
			"the runt in the block takes 50 fire damage (lost %d)" % lost)
	check_eq(far.combatant.pool.total(), far_before, "the runt across the hall is untouched")
	check(runt.combatant.aware, "and it knows something happened")
	# Fire is a light: the burning block is lit with every other light out.
	_fixed_lights_off()
	_lighting().toggle_lantern()
	_lighting().update_now()
	check(_lighting().is_cell_lit(Vector2i(8, 3)), "the fire lights its own tiles")
	check(_lighting().is_cell_lit(Vector2i(10, 3)), "and a little round them")
	check(lamp.take_damage(10) == false, "a broken lamp cannot break again")
	await _teardown()


func test_rascal_in_the_blast_takes_fire_damage_out_of_combat() -> void:
	_make_world(_map(HALL))
	await physics_frames(2)
	var survival := get_tree().get_first_node_in_group(&"player_stats")
	var st: PlayerStats = survival.stats
	st.health = st.max_health()
	var before := st.health
	var rc := _combat().rascal_cell()
	var lamp := _lamp_at(rc + Vector2i(1, 0))
	lamp.take_damage(10)
	await physics_frames(1)
	check(st.health < before, "Rascal, standing next to the lamp, is burned (%.0f -> %.0f)" % [before, st.health])
	check(not _combat().in_combat, "a lamp breaking does not start a fight by itself")
	await _teardown()


func test_overworld_sword_and_combat_attack_can_target_a_lamp() -> void:
	_make_world(_map(HALL))
	await physics_frames(2)
	var combat := _combat()
	var rc := combat.rascal_cell()
	var lamp := _lamp_at(rc + Vector2i(1, 0))
	world.rascal.aim_direction = Vector2.RIGHT
	check(combat._pick_swing_lamp() == lamp, "with no enemy in reach the sword aims at the lamp")
	var swings := 0
	while not lamp.is_broken and swings < 12:
		combat._strike_lamp(lamp)
		swings += 1
	check(lamp.is_broken, "sword blows break it (%d swings)" % swings)
	check(not combat.in_combat, "hitting a lamp does not start combat")
	await _teardown()
	# In combat: the Attack action accepts a lamp as its target and spends the attack.
	_make_world(_map(HALL))
	await physics_frames(2)
	combat = _combat()
	rc = combat.rascal_cell()
	var lamp2 := _lamp_at(rc + Vector2i(0, -1))
	var runt := combat.spawn_enemy(combat.enemy_def(&"runt"), rc + Vector2i(3, 0), true)
	combat.dice_script = [20, 1, 1]
	combat.start_combat_from_enemy(runt)
	await _wait_player_turn()
	check(combat.is_player_turn(), "Rascal's turn")
	while combat.encounter.dice.queued() > 0:
		combat.encounter.dice.d20()  # drop leftover scripted rolls
	combat.encounter.dice.script([20])
	combat.select_action(Encounter.QUICK_ATTACK)
	var res := combat.click_cell(lamp2.cell)
	check_eq(res, "attacked lamp", "clicking the lamp with Attack selected hits it")
	check(lamp2.hp < 10, "the lamp lost hp (%d left; %s)" % [lamp2.hp, combat._last_log_line])
	check(combat.encounter.player().offensive_used, "it used Rascal's attack")
	combat.encounter.finish(Encounter.Outcome.ENDED_MANUAL)
	await _teardown()


# --- Fire -------------------------------------------------------------------------------------

func test_fire_burns_out_after_18_seconds_or_one_combat_round() -> void:
	var map := _map(HALL)
	var config: LightingConfig = load("res://data/config/lighting.tres")
	var fire := CaveFire.new()
	fire.setup(config, map)
	add_child(fire)
	fire.ignite([Vector2i(5, 5)])
	fire.age_seconds(17.5)
	check(fire.is_burning(Vector2i(5, 5)), "still burning after 17.5 s out of combat")
	fire.age_seconds(0.6)
	check(not fire.is_burning(Vector2i(5, 5)), "out after 18 s")
	fire.ignite([Vector2i(5, 5)])
	fire.age_turns(0.75)
	check(fire.is_burning(Vector2i(5, 5)), "still burning three quarters of a round into combat")
	fire.age_turns(0.3)
	check(not fire.is_burning(Vector2i(5, 5)), "out after one round (6 s) of combat")
	# Lit out of combat, finished in combat: each keeps its share.
	fire.ignite([Vector2i(5, 5)])
	fire.age_seconds(9.0)
	fire.age_turns(0.45)
	check(fire.is_burning(Vector2i(5, 5)), "half its life out of combat, then just under half a round")
	fire.age_turns(0.1)
	check(not fire.is_burning(Vector2i(5, 5)), "then out")
	check_eq(fire.ignite([Vector2i(0, 0)]).size(), 0, "rock never burns")
	fire.free()


func test_fire_on_water_makes_steam_and_water_puts_fire_out() -> void:
	var map := _map(HALL)
	var env := TacticalEnvironment.new(map)
	var config: LightingConfig = load("res://data/config/lighting.tres")
	var fire := CaveFire.new()
	fire.setup(config, map, env)
	add_child(fire)
	env.deposit_water(Vector2i(5, 5), 1)
	check_eq(fire.ignite([Vector2i(5, 5), Vector2i(6, 5)]).size(), 1, "only the dry tile catches")
	check(not fire.is_burning(Vector2i(5, 5)), "the wet tile does not burn")
	check(env.has_steam(Vector2i(5, 5)), "its water flashes to steam")
	env.deposit_water(Vector2i(6, 5), 1)
	check(not fire.is_burning(Vector2i(6, 5)), "water reaching a burning tile puts it out")
	fire.free()


func test_moving_through_fire_in_combat_builds_burning_once_per_turn() -> void:
	_make_world(_map(HALL))
	await physics_frames(2)
	var combat := _combat()
	var rc := combat.rascal_cell()
	var runt := combat.spawn_enemy(combat.enemy_def(&"runt"), rc + Vector2i(8, 3), true)
	combat.dice_script = [20, 1, 1]
	combat.start_combat_from_enemy(runt)
	await _wait_player_turn()
	check(combat.is_player_turn(), "Rascal's turn")
	var me := combat.encounter.player()
	var fire: CaveFire = _lighting().fire
	fire.ignite([me.cell + Vector2i(1, 0), me.cell + Vector2i(3, 0)])
	var start := me.cell
	combat.encounter.move(me, start + Vector2i(2, 0))
	check_eq(me.statuses.buildup(&"burning"), 50, "walking through a burning tile: 50 Burning buildup")
	combat.encounter.move(me, start + Vector2i(4, 0))
	check_eq(me.statuses.buildup(&"burning"), 50, "a second fire tile the same turn adds nothing")
	combat.encounter.finish(Encounter.Outcome.ENDED_MANUAL)
	await _teardown()
