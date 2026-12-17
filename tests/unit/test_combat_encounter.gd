extends TestCase
## Encounter simulation without any nodes: actions, commitment, movement, defenses, Shimmer,
## incapacitation, XP, openings, joins and ending. Dice are scripted where the outcome matters.

const LEGEND := { ".": &"floor", "#": &"stone" }
const ROOM := [
	"##############",
	"#............#",
	"#............#",
	"#.....#......#",
	"#............#",
	"#............#",
	"##############",
]
const RUNT := preload("res://data/combat/enemies/runt.tres")
const MINER := preload("res://data/combat/enemies/miner.tres")

var stats: PlayerStats
var config: CombatConfig


func _setup(rolls: Array = []) -> Encounter:
	var map := TerrainMap.from_rows(PackedStringArray(ROOM), LEGEND)
	config = CombatConfig.new()
	var dice := CombatDice.new(7)
	dice.script(rolls)
	var enc := Encounter.new(map, config, dice)
	enc.progression = Progression.new()
	var sc := SurvivalConfig.new()
	sc.max_health = 151
	stats = PlayerStats.new(sc)
	var rascal := Combatant.from_hero(HeroSheet.benchmark(1), PlayerStatsPool.new(stats))
	rascal.cell = Vector2i(2, 2)
	enc.add(rascal)
	return enc


func _runt(enc: Encounter, cell: Vector2i, id: StringName = &"runt_a", def: EnemyDef = RUNT) -> Combatant:
	var r := Combatant.from_enemy(def, id)
	r.cell = cell
	enc.add(r)
	return r


## Rascal initiative 20, runt 1 -> Rascal acts first.
func _start_rascal_first(enc: Encounter) -> void:
	enc.dice.script([20, 1])
	enc.start(Encounter.Opening.NORMAL)


func test_initiative_and_two_actions_one_attack() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	_start_rascal_first(enc)
	var r := enc.player()
	check_eq(enc.current(), r, "higher initiative acts first")
	check_eq(r.actions_left, 2, "two actions")
	enc.dice.script([15])
	var a := enc.attack(r, runt, Encounter.QUICK_ATTACK)
	check(a.ok and a.hit, "quick attack hits")
	check_eq(a.bonus, -2, "Quick Attack -2")
	check_eq(r.actions_left, 1, "quick costs one action")
	check(not enc.can_attack(r, runt, Encounter.QUICK_ATTACK).ok, "at most one offensive attack per turn")
	check(enc.can_use(r, Encounter.DASH).ok, "remaining action is usable for non-offensive actions")


func test_full_attack_costs_both_actions_without_penalty() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	_start_rascal_first(enc)
	var r := enc.player()
	enc.dice.script([10])
	var a := enc.attack(r, runt, Encounter.FULL_ATTACK)
	check_eq(a.bonus, 0, "Full Attack has no commitment penalty")
	check(a.hit, "10 + 0 meets 10")
	check_eq(a.damage, 35, "35 raw vs AR 0")
	check_eq(runt.pool.hp, 10, "runt 45 -> 10")
	check_eq(r.actions_left, 0, "both actions spent")


func test_preview_spends_nothing() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	_start_rascal_first(enc)
	var r := enc.player()
	var hist := enc.dice.history.size()
	var p := enc.attack_preview(r, runt, Encounter.QUICK_ATTACK)
	check_near(p.chance, 0.45, 0.001, "quick preview 45%")
	var m := enc.preview_move(r, Vector2i(2, 4))
	check(m.ok, "move preview ok")
	check_eq([r.actions_left, r.move_used, r.cell, runt.pool.hp, enc.dice.history.size()], [2, 0, Vector2i(2, 2), 45, hist], "nothing spent or rolled")


func test_natural_twenty_confirmation_doubles_post_armor_damage() -> void:
	var enc := _setup()
	var miner := _runt(enc, Vector2i(3, 2), &"miner_a", MINER)
	_start_rascal_first(enc)
	enc.dice.script([20, 12])
	var a := enc.attack(enc.player(), miner, Encounter.FULL_ATTACK)
	check(a.critical, "confirmed")
	check_eq(a.damage, 54, "(35 - 8) x 2")
	var enc2 := _setup()
	var m2 := _runt(enc2, Vector2i(3, 2), &"miner_b", MINER)
	_start_rascal_first(enc2)
	enc2.dice.script([20, 1])
	var b := enc2.attack(enc2.player(), m2, Encounter.FULL_ATTACK)
	check(b.hit and not b.critical, "failed confirmation is still a normal hit")
	check_eq(b.damage, 27, "normal damage")
	enc2.end_turn()
	enc2.dice.script([1])
	var c := enc2.attack(m2, enc2.player(), Encounter.FULL_ATTACK)
	check(not c.hit, "natural 1 misses")


func test_quick_confirmation_reuses_penalised_bonus() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	_start_rascal_first(enc)
	enc.dice.script([20, 11])
	var a := enc.attack(enc.player(), runt, Encounter.QUICK_ATTACK)
	check(not a.critical, "11 - 2 = 9 < 10: same -2 applies to confirmation")


func test_movement_blocked_occupied_and_difficult() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	_start_rascal_first(enc)
	var r := enc.player()
	config.zone_of_control = false
	check(not enc.preview_move(r, Vector2i(6, 3)).ok, "wall cell")
	check(not enc.preview_move(r, Vector2i(3, 2)).ok, "occupied cell, no overlapping footprints")
	check(not enc.preview_move(r, Vector2i(12, 2)).ok, "beyond 6 tiles")
	check(enc.preview_move(r, Vector2i(8, 2)).ok, "exactly 6 tiles (path around the runt)")
	enc.grid.difficult[Vector2i(2, 3)] = true
	var p := enc.preview_move(r, Vector2i(2, 3))
	check_eq(p.cost, 2, "difficult terrain costs 2")
	var mv := enc.move(r, Vector2i(2, 4))
	check(mv.ok, "split movement part 1")
	check_eq(r.move_used, 2, "diagonal around difficult cell costs 2")
	check(enc.move(r, Vector2i(2, 5)).ok, "split movement part 2")
	check_eq(r.move_left(), 3, "6 - 3 left")
	check_eq(r.actions_left, 2, "ordinary movement costs no action")
	enc.dash(r)
	check_eq(r.move_left(), 9, "Dash doubles the allowance")
	check_eq(r.actions_left, 1, "Dash costs one action")


func test_hostile_movement_control_and_double_dash() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	_start_rascal_first(enc)
	var r := enc.player()
	enc.dice.script([2])  # 2 + 0 vs 10: held
	var mv := enc.move(r, Vector2i(1, 2))
	check(mv.stopped, "leaving the zone is contested and can fail")
	check_eq(r.cell, Vector2i(2, 2), "stopped at the boundary")
	var enc2 := _setup()
	_runt(enc2, Vector2i(3, 2))
	_start_rascal_first(enc2)
	var r2 := enc2.player()
	enc2.dash(r2, true)
	var hist := enc2.dice.history.size()
	var mv2 := enc2.move(r2, Vector2i(1, 1))
	check(mv2.ok and not mv2.stopped, "Double Dash ignores the first tile for zone of control")
	check_eq(enc2.dice.history.size(), hist, "no contest rolled")
	check_eq(r2.cell, Vector2i(1, 1), "escaped")


func test_disengage_chance_preview_and_dash_bonus() -> void:
	var enc := _setup()
	_runt(enc, Vector2i(3, 2))
	_start_rascal_first(enc)
	var r := enc.player()
	var p := enc.preview_move(r, Vector2i(1, 2))
	check(not p.contest.is_empty(), "moving away previews a disengage contest")
	check_near(p.contest.chance, 0.55, 0.0001, "d20 + 0 vs 10 + 0: 55%")
	check_eq(enc.dice.history.size(), 2, "preview rolls nothing (only initiative so far)")
	check(enc.preview_move(r, Vector2i(3, 3)).contest.is_empty(), "staying next to the runt is not contested")
	enc.dash(r)
	check_eq(enc.escape_bonus(r), 2, "Dash +2")
	check_near(enc.preview_move(r, Vector2i(1, 2)).contest.chance, 0.65, 0.0001, "+2 = +10 points")
	enc.dice.script([8])  # 8 + 2 = 10 vs 10: gets away thanks to the Dash
	var mv := enc.move(r, Vector2i(1, 2))
	check(mv.ok and not mv.stopped, "Dash bonus decides the contest")
	var enc2 := _setup()
	_runt(enc2, Vector2i(3, 2))
	_start_rascal_first(enc2)
	var r2 := enc2.player()
	enc2.dash(r2, true)
	check_eq(enc2.escape_bonus(r2), 4, "Double Dash +4")
	check(enc2.preview_move(r2, Vector2i(1, 2)).contest.is_empty(), "Double Dash: first tile is free")


func test_parry_trigger_rules() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	var other := _runt(enc, Vector2i(3, 3), &"runt_b")
	enc.dice.script([20, 1, 1])
	enc.start()
	var r := enc.player()
	check(not enc.prepare_defense(r, Encounter.FULL_PARRY, null).ok, "needs a trigger")
	check(enc.prepare_defense(r, Encounter.HALF_PARRY, runt).ok, "trigger on an enemy")
	check_eq(r.actions_left, 1, "Half Parry costs one action")
	enc.end_turn()
	# runt_b attacks first or second depending on order; the parry only applies to runt_a.
	var p_other := enc.attack_preview(other, r, Encounter.FULL_ATTACK)
	var p_runt := enc.attack_preview(runt, r, Encounter.FULL_ATTACK)
	check_eq(p_runt.target - p_other.target, config.half_parry_bonus, "parry applies only against its trigger")


func test_shimmer_overflow_and_emergency_break() -> void:
	var enc := _setup()
	var r := enc.player()
	stats.health = 10
	var res := r.pool.take_damage(25)
	check(res.shimmer_activated, "reserve activates when ordinary HP runs out")
	check_eq([stats.health, stats.shimmer], [0.0, 136.0], "overflow carries into the reserve")
	var enc2 := _setup()
	var r2 := enc2.player()
	var res2 := r2.pool.take_damage(155)
	check(res2.emergency_break, "155 >= ceil(0.51 x 302)")
	check_eq([stats.health, stats.shimmer_state], [151.0, ResourcePool.Shimmer.BROKEN], "hit negated, guard broken")


func test_incapacitation_death_and_xp_once() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	_start_rascal_first(enc)
	var r := enc.player()
	# Plain sword: this test is about incapacitation, not the test ice sword's frost.
	r.hit_status = &""
	enc.dice.script([15])
	enc.attack(r, runt, Encounter.FULL_ATTACK)
	enc.end_turn()
	# Runt's turn: it attacks back.
	enc.dice.script([15])
	enc.attack(runt, r, Encounter.FULL_ATTACK)
	check_eq(stats.health, 134.0, "runt deals 19 - AR 2 (half of the starter armor's 4) = 17")
	enc.end_turn()
	enc.dice.script([15])
	enc.attack(r, runt, Encounter.FULL_ATTACK)
	check_eq(runt.state, Combatant.State.INCAPACITATED, "0 HP incapacitates, no Shimmer")
	check_eq(enc.progression.xp, 2, "runt XP awarded")
	check(enc.all_hostiles_down(), "all foes down")
	check(enc.active, "combat does not end by itself")
	enc.end_turn()
	check_eq(enc.current(), r, "incapacitated runt is stunned on its first turn")
	enc.dice.script([15])
	enc.attack(r, runt, Encounter.QUICK_ATTACK)
	check_eq(runt.state, Combatant.State.DEAD, "direct damage kills an incapacitated target")
	check_eq(enc.progression.xp, 2, "no second XP award for the same individual")


func test_incapacitated_enemy_attacks_at_minus_four_for_half() -> void:
	var enc := _setup()
	var miner := _runt(enc, Vector2i(3, 2), &"miner_a", MINER)
	_start_rascal_first(enc)
	miner.state = Combatant.State.INCAPACITATED
	enc.end_turn()
	enc.dice.script([18])
	var a := enc.attack(miner, enc.player(), Encounter.FULL_ATTACK)
	check_eq(a.bonus, 1 - 4, "-4 to hit")
	check_eq(a.damage, 20, "half of 40")


func test_opening_attack_ambush_and_single_commitment() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	runt.aware = false
	var r := enc.player()
	r.hit_status = &""  # plain sword: a frozen runt would lose the turn this test checks
	enc.dice.script([12])
	var a := enc.resolve_opening(r, runt)
	check(a.hit and not a.target_was_aware, "opening hit on an unaware target")
	check(enc.resolve_opening(r, runt).is_empty(), "opening resolves exactly once")
	check_eq(runt.pool.hp, 10, "opening damage applied once")
	enc.dice.script([1, 20])
	enc.start(Encounter.Opening.PARTY_AMBUSH)
	check(enc.ambush_round, "ambush turn")
	check_eq(enc.current(), r, "Rascal acts in the ambush turn even with lower initiative")
	check_eq(r.actions_left, 1, "opening Quick Attack used one action")
	check(not enc.can_attack(r, runt, Encounter.QUICK_ATTACK).ok, "no second attack in the first turn")
	enc.end_turn()
	check(not enc.ambush_round, "ordinary round after the ambush turn")
	check_eq(enc.current(), runt, "initiative order: runt 20 first")


func test_opening_miss_does_not_start_combat_but_alerts() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	runt.aware = false
	enc.dice.script([3])
	var a := enc.resolve_opening(enc.player(), runt)
	check(not a.hit, "missed")
	check(not enc.active, "a miss does not start tactical combat")
	check(runt.aware, "the target notices")


func test_join_and_end_conditions() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	_start_rascal_first(enc)
	var late := Combatant.from_enemy(RUNT, &"runt_late")
	late.cell = Vector2i(10, 5)
	enc.dice.script([5])
	enc.join(late)
	check(enc.combatants.has(late), "joined")
	check(late.aware, "joiner is aware")
	var nobody_sees := func(_h: Combatant, _p: Combatant) -> bool: return false
	var all_see := func(_h: Combatant, _p: Combatant) -> bool: return true
	check(enc.can_end(nobody_sees), "End Combat available without hostile vision")
	check(not enc.can_end(all_see), "not while an able hostile sees Rascal")
	runt.state = Combatant.State.INCAPACITATED
	late.state = Combatant.State.INCAPACITATED
	check(enc.can_end(all_see), "available when every foe is incapacitated")
	enc.finish(Encounter.Outcome.ENDED_MANUAL)
	check(not enc.active, "ended manually")


func test_hazard_avoidance_and_damage() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(3, 2))
	_start_rascal_first(enc)
	enc.dice.script([15, 3])
	var ok := enc.resolve_hazard(enc.player(), 12, 70, "cave-in")
	check(ok.avoided, "Reflex success avoids")
	var bad := enc.resolve_hazard(enc.player(), 12, 70, "cave-in")
	check(not bad.avoided, "failure")
	check_eq(bad.damage, 68, "70 - AR 2 (half of the starter armor's 4)")
	check_eq(stats.health, 83.0, "applied to shared survival health")
	check(runt != null, "unused")


func test_ai_closes_in_and_attacks() -> void:
	var enc := _setup()
	var runt := _runt(enc, Vector2i(9, 4))
	enc.dice.script([1, 20])
	enc.start()
	check_eq(enc.current(), runt, "runt first")
	enc.dice.script([15, 15, 15])
	for i in 10:
		var step := CombatAI.next_step(enc, runt)
		match step.type:
			&"move": enc.move(runt, step.cell)
			&"dash": enc.dash(runt)
			&"attack": enc.attack(runt, step.target, step.kind)
			_: break
	check_eq(runt.gap_to(enc.player()), 1, "runt reached Rascal")
	check(runt.offensive_used, "and attacked")
	check(stats.health < 151.0, "Rascal took damage")
