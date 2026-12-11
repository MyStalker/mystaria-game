extends TestCase
## Milestone 2 pure simulation: enemy profiles, AI behaviour (swarm, brawler, skirmisher,
## incapacitated), ranged attacks and stray arrows, overworld aiming and enemy sprint MP, capture,
## XP deduplication across incapacitation / capture / death / delivery, bounty contracts, unique
## Kharak identities, the 400 XP route and natural spawn planning. Dice are scripted where the
## outcome matters.

const LEGEND := { ".": &"floor", "#": &"stone" }
const ROOM := [
	"####################",
	"#..................#",
	"#..................#",
	"#..................#",
	"#..................#",
	"#..................#",
	"#..................#",
	"####################",
]
const RUNT := preload("res://data/combat/enemies/runt.tres")
const MINER := preload("res://data/combat/enemies/miner.tres")
const HUNTER := preload("res://data/combat/enemies/hunter.tres")
const KHARAK := preload("res://data/combat/enemies/kharak.tres")
const BOUNTY := preload("res://data/combat/bounty_config.tres")
const Spawner := preload("res://features/combat/enemy_spawner.gd")

var stats: PlayerStats


func _setup(rows: Array = ROOM) -> Encounter:
	var map := TerrainMap.from_rows(PackedStringArray(rows), LEGEND)
	var enc := Encounter.new(map, CombatConfig.new(), CombatDice.new(7))
	enc.progression = Progression.new()
	var sc := SurvivalConfig.new()
	sc.max_health = 151
	stats = PlayerStats.new(sc)
	var rascal := Combatant.from_hero(HeroSheet.benchmark(1), PlayerStatsPool.new(stats))
	rascal.cell = Vector2i(3, 3)
	enc.add(rascal)
	return enc


func _enemy(enc: Encounter, def: EnemyDef, cell: Vector2i, id: StringName) -> Combatant:
	var c := Combatant.from_enemy(def, id)
	c.cell = cell
	enc.add(c)
	return c


## Starts combat with Rascal acting first (he rolls 20, every enemy 1).
func _start_rascal_first(enc: Encounter) -> void:
	var rolls := [20]
	for i in enc.combatants.size() - 1:
		rolls.append(1)
	enc.dice.script(rolls)
	enc.start(Encounter.Opening.NORMAL)


## Ends turns until `c` is the current combatant.
func _skip_to(enc: Encounter, c: Combatant) -> void:
	for i in 20:
		if enc.current() == c:
			return
		enc.end_turn()


## Runs an AI turn for the current combatant (as the feature does), at most `limit` steps.
func _run_ai(enc: Encounter, c: Combatant, limit: int = 12) -> Array:
	var steps := []
	for i in limit:
		var st := CombatAI.next_step(enc, c)
		steps.append(st)
		match st.type:
			&"move": enc.move(c, st.cell)
			&"dash": enc.dash(c, false)
			&"attack": enc.attack(c, st.target, st.kind)
			_: break
	return steps


func _types(steps: Array) -> Array:
	return steps.map(func(s: Dictionary) -> StringName: return s.type)


# --- Data -----------------------------------------------------------------------------------

func test_enemy_profiles_keep_approved_numbers() -> void:
	var expect := {
		RUNT: [1, 45, 19, 0, 0, 0, 0, 13, 6, 2, &"swarm"],
		MINER: [2, 100, 40, 8, 8, 1, 0, 20, 6, 8, &"brawler"],
		HUNTER: [4, 125, 46, 8, 18, 3, 3, 18, 7, 16, &"skirmisher"],
		KHARAK: [6, 250, 68, 18, 14, 3, 1, 30, 6, 40, &"brawler"],
	}
	for d: EnemyDef in expect:
		var e: Array = expect[d]
		check_eq([d.level, d.max_hp, d.raw_hit, d.armor, d.ap, d.attack_bonus, d.agility, d.max_mp, d.move_tiles, d.xp, d.ai_profile], e, "%s profile" % d.id)
		check(not d.has_shimmer, "%s has no Shimmer Guard" % d.id)
	check(HUNTER.ranged_range_tiles > 1, "hunter is ranged")
	check_eq(RUNT.ranged_range_tiles + MINER.ranged_range_tiles + KHARAK.ranged_range_tiles, 0, "others melee")
	check(KHARAK.unique and KHARAK.footprint == 2 and KHARAK.boss, "Kharak unique 2x2 boss")
	check_eq(RUNT.sprint_stop_fraction, 0.5, "enemies stop sprinting at half MP")


# --- AI -------------------------------------------------------------------------------------

func test_swarm_runts_spread_around_target_for_pressure() -> void:
	var enc := _setup()
	var a := _enemy(enc, RUNT, Vector2i(9, 3), &"r1")
	var b := _enemy(enc, RUNT, Vector2i(3, 6), &"r2")
	_start_rascal_first(enc)
	enc.dice.script([1, 1, 1, 1])  # runt attacks miss (natural 1); no damage noise
	_skip_to(enc, a)
	_run_ai(enc, a)
	_skip_to(enc, b)
	_run_ai(enc, b)
	var me := enc.player()
	check(a.gap_to(me) == 1 and b.gap_to(me) == 1, "both runts reached Rascal")
	check(a.gap_to(b) > 1, "second runt took a side away from the first (spread): %s %s" % [a.cell, b.cell])
	check_eq(enc.pressure_on(me), 1, "two adjacent runts put 1 Pressure on Rascal")


func test_brawler_miner_prefers_full_attack() -> void:
	var enc := _setup()
	var m := _enemy(enc, MINER, Vector2i(7, 3), &"m1")
	_start_rascal_first(enc)
	_skip_to(enc, m)
	enc.dice.script([12])
	var steps := _run_ai(enc, m)
	check_eq(_types(steps), [&"move", &"attack", &"end"], "walk in, attack, end")
	check_eq(steps[1].kind, Encounter.FULL_ATTACK, "Full Attack when both actions remain")
	check_eq(stats.health, 151.0 - 40, "miner AP 8 beats AR 4: full 40")


func test_kharak_stats_use_brawler_with_two_by_two_footprint() -> void:
	var enc := _setup()
	var k := _enemy(enc, KHARAK, Vector2i(9, 3), &"kh")
	_start_rascal_first(enc)
	_skip_to(enc, k)
	enc.dice.script([12])
	var steps := _run_ai(enc, k)
	check(_types(steps).has(&"attack"), "Kharak closes in and attacks")
	check_eq(k.gap_to(enc.player()), 1, "adjacent with its 2x2 body")
	check_eq(stats.health, 151.0 - 68, "68 raw, AP 14 beats AR 4: 68 damage")


func test_hunter_shoots_from_range_with_full_attack() -> void:
	var enc := _setup()
	var h := _enemy(enc, HUNTER, Vector2i(10, 3), &"h1")
	_start_rascal_first(enc)
	_skip_to(enc, h)
	enc.dice.script([15])
	var steps := _run_ai(enc, h)
	check_eq(steps[0].type, &"attack", "already in range with a clear line: shoots first")
	check_eq(steps[0].kind, Encounter.FULL_ATTACK, "Full Attack")
	check(h.gap_to(enc.player()) >= 2, "keeps its distance")
	check_eq(stats.health, 151.0 - 46, "46 raw, AP 18 beats AR 4")


func test_hunter_steps_away_when_adjacent_then_shoots() -> void:
	var enc := _setup()
	var h := _enemy(enc, HUNTER, Vector2i(4, 3), &"h1")
	_start_rascal_first(enc)
	_skip_to(enc, h)
	# Disengage roll 20 (gets away), then the shot.
	enc.dice.script([20, 15])
	var steps := _run_ai(enc, h)
	check_eq(steps[0].type, &"move", "moves first when a foe is adjacent")
	check(h.gap_to(enc.player()) >= 2, "no longer adjacent")
	check(_types(steps).has(&"attack"), "then shoots")
	check(h.offensive_used, "it attacked this turn")


func test_hunter_without_line_moves_to_a_firing_position() -> void:
	var rows := [
		"####################",
		"#..................#",
		"#.......#..........#",
		"#.......#..........#",
		"#.......#..........#",
		"#..................#",
		"####################",
	]
	var enc := _setup(rows)
	enc.player().cell = Vector2i(5, 3)
	var h := _enemy(enc, HUNTER, Vector2i(12, 3), &"h1")
	check(not LineOfSight.clear(enc.grid.terrain, h.cell, enc.player().cell), "wall blocks the line at the start")
	_start_rascal_first(enc)
	_skip_to(enc, h)
	enc.dice.script([15])
	var steps := _run_ai(enc, h)
	check_eq(steps[0].type, &"move", "moves to get a line")
	check(LineOfSight.clear(enc.grid.terrain, h.cell, enc.player().cell), "has a clear line after moving")
	check(_types(steps).has(&"attack"), "and shoots")


func test_incapacitated_enemy_does_not_move() -> void:
	var enc := _setup()
	var m := _enemy(enc, MINER, Vector2i(8, 3), &"m1")
	_start_rascal_first(enc)
	m.state = Combatant.State.INCAPACITATED
	_skip_to(enc, m)
	var start := m.cell
	var steps := _run_ai(enc, m)
	check_eq(_types(steps), [&"end"], "out of reach: no move, no attack")
	check_eq(m.cell, start, "stayed where it fell")


# --- Ranged rules and stray arrows ------------------------------------------------------------

func test_ranged_reach_needs_range_and_clear_line() -> void:
	var enc := _setup()
	var h := _enemy(enc, HUNTER, Vector2i(14, 3), &"h1")
	_start_rascal_first(enc)
	_skip_to(enc, h)
	check_eq(h.gap_to(enc.player()), 11, "gap 11 tiles")
	check(not enc.can_attack(h, enc.player(), Encounter.QUICK_ATTACK).ok, "11 tiles: beyond the 10-tile bow")
	h.cell = Vector2i(13, 3)
	check(enc.can_attack(h, enc.player(), Encounter.QUICK_ATTACK).ok, "10 tiles: in range")
	h.cell = Vector2i(18, 3)
	enc.player().cell = Vector2i(1, 3)
	var far := enc.can_attack(h, enc.player(), Encounter.QUICK_ATTACK)
	check(not far.ok and far.reason == "Out of range", "beyond 10 tiles: out of range")
	var runt := Combatant.from_enemy(RUNT, &"r1")
	check_eq(runt.attack_range(), 1, "melee foes keep melee reach")
	check_eq(h.attack_range(), 10, "hunter attack range 10")


func test_missed_arrow_can_strike_a_creature_behind_the_target() -> void:
	var enc := _setup()
	var me := enc.player()
	me.cell = Vector2i(6, 3)
	var h := _enemy(enc, HUNTER, Vector2i(12, 3), &"h1")
	var runt := _enemy(enc, RUNT, Vector2i(3, 3), &"r_behind")
	_start_rascal_first(enc)
	_skip_to(enc, h)
	check(enc.stray_cells(h, me).has(Vector2i(3, 3)), "the runt stands on the arrow's line past Rascal")
	enc.dice.script([2, 15])  # miss Rascal, then the stray roll hits the runt
	var r := enc.attack(h, me, Encounter.QUICK_ATTACK)
	check(not r.hit, "shot at Rascal misses")
	check(not r.stray.is_empty() and r.stray.target == runt, "the arrow flies on to the runt")
	check(r.stray.hit, "stray roll hits")
	check_eq(runt.pool.get_hp(), 0, "46 damage drops the 45 HP runt")
	check_eq(runt.state, Combatant.State.INCAPACITATED, "runt incapacitated by friendly fire")
	check_eq(stats.health, 151.0, "Rascal unhurt")


func test_stray_arrow_stops_at_rock() -> void:
	var rows := [
		"####################",
		"#..................#",
		"#..#...............#",
		"#..#...............#",
		"#..................#",
		"####################",
	]
	var enc := _setup(rows)
	var me := enc.player()
	me.cell = Vector2i(6, 3)
	var h := _enemy(enc, HUNTER, Vector2i(12, 3), &"h1")
	_enemy(enc, RUNT, Vector2i(2, 3), &"r_hidden")
	_start_rascal_first(enc)
	_skip_to(enc, h)
	check(not enc.stray_cells(h, me).has(Vector2i(2, 3)), "rock wall at x=3 stops the arrow")


# --- Overworld aiming and sprint ------------------------------------------------------------

func test_arrows_lead_a_moving_target() -> void:
	var shooter := Vector2(0, 0)
	var target := Vector2(200, 0)
	var vel := Vector2(0, 80)
	var speed := 300.0
	var aim := Ballistics.lead(shooter, target, vel, speed)
	var t := Ballistics.intercept_time(shooter, target, vel, speed)
	check(t > 0.0, "intercept exists")
	check_near(shooter.distance_to(aim), speed * t, 0.01, "arrow reaches the aim point at time t")
	check_near(aim.distance_to(target + vel * t), 0.0, 0.01, "target is there at time t")
	check(aim.y > 0.0, "aims ahead of a target moving down")
	check_eq(Ballistics.lead(shooter, target, Vector2.ZERO, speed), target, "standing target: aim straight at it")
	check_eq(Ballistics.lead(shooter, target, Vector2(1000, 0), speed), target, "uncatchable target: aim at it")


func test_enemy_sprint_spends_mp_and_stops_at_half() -> void:
	var pool := ResourcePool.new(45, 13)
	var st := EnemyStamina.new()
	check(st.update(pool, RUNT, true), "full MP: sprints when chasing")
	check(not EnemyStamina.new().update(pool, RUNT, false), "not chasing: walks")
	for i in 20:
		if st.update(pool, RUNT, true):
			st.spend(pool, RUNT, 1.0)
	check(pool.get_mp() <= 7 and pool.get_mp() >= 6, "spent down to about half (13 -> 6 or 7, got %d)" % pool.get_mp())
	check(not st.update(pool, RUNT, true), "stops sprinting at half")
	st.regen(pool, RUNT, 2.0)
	check(not st.update(pool, RUNT, true), "does not restart just above half")
	st.regen(pool, RUNT, 20.0)
	check(st.update(pool, RUNT, true), "sprints again after recovering")


# --- Capture --------------------------------------------------------------------------------

func _incapacitate(enc: Encounter, target: Combatant) -> void:
	target.pool.take_damage(target.pool.get_hp())
	target.state = Combatant.State.INCAPACITATED
	target.stunned_turns = 1
	enc.progression.award_defeat(target.id, target.xp)


func test_capture_rules_and_costs() -> void:
	var enc := _setup()
	var me := enc.player()
	var runt := _enemy(enc, RUNT, Vector2i(4, 3), &"r1")
	var other := _enemy(enc, RUNT, Vector2i(10, 3), &"r2")
	_start_rascal_first(enc)
	check_eq(enc.capture_cost(1), 2, "pack rope: 1 action to retrieve + 1 to tie")
	check_eq(enc.capture_cost(0), 1, "Shimmer/bandolier rope: tie only")
	check_eq(enc.can_capture(me, runt, true, 1).reason, "Only incapacitated enemies can be captured", "active foe refused")
	_incapacitate(enc, runt)
	_incapacitate(enc, other)
	check_eq(enc.can_capture(me, other, true, 1).reason, "Stand next to her first", "must be adjacent")
	check_eq(enc.can_capture(me, runt, false, 1).reason, "No rope left", "needs a restraint")
	me.actions_left = 1
	check_eq(enc.can_capture(me, runt, true, 1).reason, "Needs 2 actions", "two actions from the pack")
	check(enc.can_capture(me, runt, true, 0).ok, "one action is enough with free retrieval")
	me.actions_left = 2
	var got := []
	enc.captured.connect(func(_by: Combatant, t: Combatant) -> void: got.append(t))
	var r := enc.capture(me, runt, true, 1)
	check(r.ok, "captured")
	check_eq(runt.state, Combatant.State.CAPTURED, "state captured")
	check_eq(me.actions_left, 0, "spent both actions")
	check(not me.offensive_used, "capture is not an attack")
	check_eq(got, [runt], "captured signal")
	check(not enc.can_attack(me, runt, Encounter.QUICK_ATTACK).ok, "a captive cannot be attacked")
	check(enc.can_end(func(_h: Combatant, _p: Combatant) -> bool: return true), "End Combat available")
	enc.end_turn()
	check(not enc.order.has(runt) or enc.current() != runt, "captive takes no turns")
	for i in 4:
		check(enc.current() != runt, "captive never acts")
		enc.end_turn()


func test_xp_once_across_incapacitation_capture_death_and_delivery() -> void:
	var enc := _setup()
	var me := enc.player()
	var runt := _enemy(enc, RUNT, Vector2i(4, 3), &"r1")
	var miner := _enemy(enc, MINER, Vector2i(3, 4), &"m1")
	_start_rascal_first(enc)
	var ledger := BountyLedger.new(BOUNTY, enc.progression)
	# Runt: incapacitated by Rascal's blows (+2), then captured and delivered (+0).
	enc.dice.script([15])
	enc.attack(me, runt, Encounter.FULL_ATTACK)
	enc.end_turn()
	_skip_to(enc, me)
	enc.dice.script([15])
	enc.attack(me, runt, Encounter.FULL_ATTACK)
	check_eq(runt.state, Combatant.State.INCAPACITATED, "runt down")
	check_eq(enc.progression.xp, 2, "+2 on incapacitation")
	enc.end_turn()
	_skip_to(enc, me)
	check(enc.capture(me, runt, true, 1).ok, "captured")
	ledger.capture(runt)
	check_eq(enc.progression.xp, 2, "capture adds nothing")
	# Miner: incapacitated (+8) then killed (+0).
	_incapacitate_via_rules(enc, miner)
	check_eq(enc.progression.xp, 10, "+8 on incapacitation")
	enc.end_turn()
	_skip_to(enc, me)
	enc.dice.script([15])
	enc.attack(me, miner, Encounter.QUICK_ATTACK)
	check_eq(miner.state, Combatant.State.DEAD, "killed afterwards")
	check_eq(enc.progression.xp, 10, "death adds nothing")
	var d := ledger.deliver_all()
	check_eq(d.delivered, 1, "runt delivered")
	check_eq(enc.progression.xp, 10, "delivery adds nothing (contract incomplete)")
	check(ledger.capture(runt) == null, "a delivered individual cannot be captured again")
	check_eq(ledger.deliver_all().delivered, 0, "nor delivered twice")


func _incapacitate_via_rules(enc: Encounter, target: Combatant) -> void:
	# Damage through the encounter so _award runs exactly as in play.
	target.pool.take_damage(target.pool.get_hp() - 1)
	var info := { "critical": false }
	enc._apply_damage(target, 1, info)


# --- Contracts and the XP route -------------------------------------------------------------

func _captive(def: EnemyDef, id: StringName) -> Combatant:
	var c := Combatant.from_enemy(def, id)
	c.state = Combatant.State.CAPTURED
	return c


func test_contracts_sequential_banked_and_xp_once() -> void:
	var prog := Progression.new()
	var ledger := BountyLedger.new(BOUNTY, prog)
	check_eq(ledger.active().id, &"contract_runts", "runt contract active at the start")
	check(ledger.accept_next().is_empty(), "cannot accept another while one is active")
	# An early miner capture is banked for later, not wasted.
	ledger.capture(_captive(MINER, &"m_early"))
	ledger.capture(_captive(RUNT, &"r1"))
	ledger.capture(_captive(RUNT, &"r2"))
	var d := ledger.deliver_all()
	check_eq(d.delivered, 3, "three captives delivered")
	check_eq(d.ropes_returned, 3, "ropes come back (provisional)")
	check(d.completed.is_empty(), "two runts: not complete")
	check_eq(ledger.progress(), 2, "2/3 runts")
	ledger.capture(_captive(RUNT, &"r3"))
	d = ledger.deliver_all()
	check_eq(d.completed.size(), 1, "third runt completes the contract")
	check_eq(d.xp, 4, "contract XP 4")
	check_eq(d.silver, 75, "75 silver")
	check_eq(prog.xp, 4, "only contract XP here (enemy XP comes from combat)")
	check(ledger.try_complete().is_empty(), "no second completion")
	check_eq(prog.award_contract(&"contract_runts", 4), 0, "contract XP never twice")
	var acc := ledger.accept_next()
	check_eq(acc.contract.id, &"contract_miners", "next contract: miners")
	check_eq(acc.ropes, 2, "two ropes on accepting (provisional)")
	check_eq(ledger.progress(), 1, "the early miner already counts")


func test_unique_kharak_retire_when_captured() -> void:
	var ledger := BountyLedger.new(BOUNTY, Progression.new())
	check_eq(ledger.available_uniques().size(), 3, "three Kharak leaders exist")
	ledger.capture(_captive(KHARAK, &"kharak_river"))
	check_eq(ledger.available_uniques(), [&"kharak_tunnel", &"kharak_collapse"] as Array[StringName], "captured leader never respawns")
	ledger.deliver_all()
	check(not ledger.available_uniques().has(&"kharak_river"), "still retired after delivery")
	check_eq(ledger.unique_name(&"kharak_tunnel"), "Tunnel Kharak", "named identity")


func test_full_bounty_route_reaches_400_xp_and_level_5() -> void:
	var prog := Progression.new()
	var ledger := BountyLedger.new(BOUNTY, prog)
	var order := [[RUNT, 9], [MINER, 9], [HUNTER, 9]]
	var n := 0
	# Ordinary enemies: incapacitate (XP once), capture three for the contract, kill the rest.
	for pair in order:
		var def: EnemyDef = pair[0]
		for i in pair[1]:
			n += 1
			var id := StringName("%s_%d" % [def.id, n])
			prog.award_defeat(id, def.xp)
			prog.award_defeat(id, def.xp)  # a second "defeat" (capture/death) of the same individual
			if i < 3:
				ledger.capture(_captive(def, id))
		var d := ledger.deliver_all()
		check_eq(d.completed.size(), 1, "%s contract completes" % def.id)
		ledger.accept_next()
	for id in ledger.available_uniques():
		prog.award_defeat(id, KHARAK.xp)
		ledger.capture(_captive(KHARAK, id))
	var last := ledger.deliver_all()
	check_eq(last.completed.size(), 1, "Kharak contract completes")
	check(ledger.all_completed(), "all four contracts complete")
	check_eq(prog.xp, 400, "354 combat + 46 contract = 400 XP")
	check_eq(prog.level(), 5, "level 5 at the end of the slice")
	check_eq(ledger.silver_earned, 675, "675 silver over the four contracts")
	check(ledger.available_uniques().is_empty(), "no Kharak left to respawn")


# --- Natural spawns -------------------------------------------------------------------------

func test_spawner_plan_is_deterministic_and_follows_the_contract() -> void:
	var map := CaveGenerator.generate(12345)
	var spawn: Vector2i = map.metadata.spawn_cell
	var ledger := BountyLedger.new(BOUNTY, Progression.new())
	var a: Array = Spawner.plan(map, spawn, ledger, 99)
	var b: Array = Spawner.plan(map, spawn, ledger, 99)
	check(not a.is_empty(), "groups placed")
	check_eq(str(a), str(b), "same seed, same plan")
	var runts := a.filter(func(e: Dictionary) -> bool: return e.def == &"runt").size()
	check(runts >= 3, "runt contract: at least three runts (%d)" % runts)
	var cells := {}
	for e in a:
		check(not map.is_solid(e.cell), "placed on open ground")
		check(Vector2(e.cell).distance_to(Vector2(spawn)) > 4.0, "not on top of Rascal")
		check(not cells.has(e.cell), "no overlapping footprints")
		cells[e.cell] = true
	ledger.capture(_captive(RUNT, &"a"))
	ledger.capture(_captive(RUNT, &"b"))
	ledger.capture(_captive(RUNT, &"c"))
	ledger.deliver_all()
	ledger.accept_next()
	var m: Array = Spawner.plan(map, spawn, ledger, 99)
	check(m.any(func(e: Dictionary) -> bool: return e.def == &"miner"), "miner contract: miners placed")
	check(not m.any(func(e: Dictionary) -> bool: return e.def == &"kharak"), "Kharak never placed naturally (Milestone 4)")
