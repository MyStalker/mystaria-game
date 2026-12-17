extends TestCase
## Additive HP/d20 arithmetic, the approved slice balance, XP and Combat Lab parity fixtures.

const ENEMY_DIR := "res://data/combat/enemies/"


func _enemy(id: String) -> EnemyDef:
	return load(ENEMY_DIR + id + ".tres")


func _hits_to_exhaust(raw: int, ap: int, armor: int, hp: int) -> int:
	var dmg := CombatRules.mitigate(raw, ap, armor)
	return -1 if dmg <= 0 else ceili(float(hp) / dmg)


func test_enemy_profiles_match_approved_table() -> void:
	# id: [level, hp, raw hit, AR, AP, Attack, Agility, MP, move, XP]
	var table := {
		"runt": [1, 45, 19, 0, 0, 0, 0, 13, 6, 2],
		"miner": [2, 100, 40, 8, 8, 1, 0, 20, 6, 8],
		"hunter": [4, 125, 46, 8, 18, 3, 3, 18, 7, 16],
		"kharak": [6, 250, 68, 18, 14, 3, 1, 30, 6, 40],
	}
	for id in table:
		var e := _enemy(id)
		var v: Array = table[id]
		check_eq([e.level, e.max_hp, e.raw_hit, e.armor, e.ap, e.attack_bonus, e.agility, e.max_mp, e.move_tiles, e.xp], v, "%s profile" % id)
		check(not e.has_shimmer, "%s has no Shimmer Guard" % id)
	check_eq(_enemy("kharak").footprint, 2, "Kharak 2x2 footprint")
	check(_enemy("kharak").boss, "Kharak is a boss")


func test_grade_multipliers_on_equipment_ratings() -> void:
	var swords := [&"boughsteel_sword_c", &"boughsteel_sword_b", &"boughsteel_sword_a", &"boughsteel_sword_s"]
	var armors := [&"medium_armor_c", &"medium_armor_b", &"medium_armor_a", &"medium_armor_s"]
	check_eq(swords.map(func(i: StringName) -> int: return HeroSheet.equipment(i).rating()), [24, 32, 40, 48], "sword WR C/B/A/S")
	check_eq(armors.map(func(i: StringName) -> int: return HeroSheet.equipment(i).rating()), [15, 20, 25, 30], "armor AR C/B/A/S")
	check_eq(HeroSheet.equipment(&"starter_sword").rating(), 12, "starter sword WR")
	check_eq(HeroSheet.equipment(&"starter_armor").rating(), 4, "starter armor AR")
	check_eq(HeroSheet.equipment(&"boughsteel_sword_s").ap, 0, "reference sword slashing AP 0")


func test_benchmark_build_table() -> void:
	# level: [STR, END, HP, raw hit, AR]. AR is half of worn armor AR (4/15/20/25/30), rounded down.
	var table := { 1: [13, 9, 151, 35, 2], 2: [14, 10, 155, 48, 7], 3: [15, 11, 159, 57, 10], 4: [16, 12, 163, 66, 12], 5: [18, 14, 171, 76, 15] }
	for l in table:
		var h := HeroSheet.benchmark(l)
		check_eq([int(h.str_attr), int(h.end_attr), h.max_hp(), h.raw_hit(), h.armor_rating()], table[l], "benchmark L%d" % l)
	check_eq([HeroSheet.benchmark(5).dex_attr, HeroSheet.benchmark(5).int_attr, HeroSheet.benchmark(5).skl_attr], [6.0, 6.0, 6.0], "L5 +1 all")


func test_reference_damage_arithmetic() -> void:
	var ids := ["runt", "miner", "hunter", "kharak"]
	var l1 := HeroSheet.benchmark(1)
	var l5 := HeroSheet.benchmark(5)
	check_eq(ids.map(func(i: String) -> int: return _hits_to_exhaust(l1.raw_hit(), l1.weapon_ap(), _enemy(i).armor, _enemy(i).max_hp)), [2, 4, 5, 15], "L1 hits to exhaust")
	check_eq(ids.map(func(i: String) -> int: return _hits_to_exhaust(l5.raw_hit(), l5.weapon_ap(), _enemy(i).armor, _enemy(i).max_hp)), [1, 2, 2, 5], "L5 hits to exhaust")
	check_eq(ids.map(func(i: String) -> int: return CombatRules.mitigate(_enemy(i).raw_hit, _enemy(i).ap, l1.armor_rating())), [17, 40, 46, 68], "L1 incoming")
	check_eq(ids.map(func(i: String) -> int: return CombatRules.mitigate(_enemy(i).raw_hit, _enemy(i).ap, l5.armor_rating())), [4, 33, 46, 67], "L5 incoming")


func test_natural_extremes_and_confirmation() -> void:
	check(not CombatRules.attack_hits(1, 30, 10), "natural 1 always misses")
	check(CombatRules.attack_hits(20, -30, 40), "natural 20 hits")
	check(CombatRules.attack_hits(10, 0, 10), "inclusive >=")
	check(not CombatRules.attack_hits(9, 0, 10), "below target misses")
	check(CombatRules.confirms(12, 0, 12), "confirmation uses same bonus and target")
	check(not CombatRules.confirms(11, 0, 12), "confirmation can fail")
	check(not CombatRules.confirms(1, 20, 5), "confirmation natural 1 fails")


func test_mitigation_fixed_ap_and_critical_after_armor() -> void:
	check_eq(CombatRules.mitigate(40, 10, 25), 25, "public guide example 40 raw, AP 10, AR 25")
	check_eq(CombatRules.mitigate(10, 0, 30), 0, "armor can fully stop a hit")
	check_eq(CombatRules.mitigate(40, 8, 4), 40, "AP never adds damage")
	check_eq(CombatRules.mitigate(35, 0, 8, true), 54, "critical doubles post-armor damage (27 x 2)")
	check_eq(CombatRules.fixed_ap(88, &"blunt"), 22, "Batch 1 warhammer fixture: AP 22")
	check_eq(CombatRules.fixed_ap(100, &"slashing"), 0, "slashing AP 0")
	check_eq(CombatRules.fixed_ap(51, &"piercing"), 25, "piercing 50% floor")


func test_quick_penalty_and_hit_chance() -> void:
	check_eq(CombatRules.QUICK_ATTACK_PENALTY, -2, "Quick Attack -2")
	check_near(CombatRules.hit_chance(0, 10), 0.55, 0.0001, "d20+0 vs 10: 11/20")
	check_near(CombatRules.hit_chance(-2, 10), 0.45, 0.0001, "Quick: 9/20")
	check_near(CombatRules.hit_chance(50, 10), 0.95, 0.0001, "natural 1 still misses")
	check_near(CombatRules.hit_chance(-50, 10), 0.05, 0.0001, "natural 20 still hits")
	check_eq(CombatRules.defense_target(3, 5), 7, "Pressure capped at 3 points (-6)")


func test_shimmer_emergency_threshold() -> void:
	check_eq(CombatRules.emergency_break_threshold(310, 310), 317, "public guide example")
	check_eq(CombatRules.emergency_break_threshold(370, 370), 378, "Codex example")
	check_eq(CombatRules.emergency_break_threshold(90, 90), 92, "Codex example")
	check_eq(CombatRules.emergency_break_threshold(151, 151), 155, "Rascal L1")


func test_xp_curve_and_route_total() -> void:
	check_eq([1, 2, 3, 4, 5].map(func(l: int) -> int: return CombatRules.xp_for_level(l)), [0, 20, 80, 200, 400], "cumulative XP")
	check_eq(CombatRules.xp_to_next(4), 200, "10 x L x (L+1)")
	var p := Progression.new()
	var defs := { "runt": 9, "miner": 9, "hunter": 9, "kharak": 3 }
	for id in defs:
		for i in defs[id]:
			var who := StringName("%s_%d" % [id, i])
			p.award_defeat(who, _enemy(id).xp)
			# Capture, later death and delivery of the same individual award nothing more.
			check_eq(p.award_defeat(who, _enemy(id).xp), 0, "no duplicate XP for %s" % who)
	check_eq(p.xp, 354, "combat XP route")
	for c in [["runts", 4], ["miners", 8], ["hunters", 14], ["kharak", 20]]:
		p.award_contract(StringName(c[0]), c[1])
		check_eq(p.award_contract(StringName(c[0]), c[1]), 0, "contract XP once")
	check_eq(p.xp, 400, "full route 400 XP")
	check_eq(p.level(), 5, "reaches level 5")


func test_combat_lab_parity_fixtures() -> void:
	# combat_lab/character_rules.py: natural_hp = max(1, floor(115 + marginal(END, 4, 3.5, 3))).
	check_eq([CombatRules.natural_hp(9), CombatRules.natural_hp(14), CombatRules.natural_hp(60), CombatRules.natural_hp(120), CombatRules.natural_hp(-5)], [151, 171, 350, 550, 95], "HP curve")
	# combat_lab/hp_d20_rules.py proficiency(): min(10, floor((primary + DEX/2) / 20)).
	check_eq(CombatRules.attack_attribute_bonus(13, 5), 0, "Rascal L1 Attack attribute bonus")
	check_eq(CombatRules.attack_attribute_bonus(18, 6), 1, "Rascal L5 Attack attribute bonus")
	check_eq(CombatRules.attack_attribute_bonus(400, 0), 10, "+10 ceiling")
	check_eq(CombatRules.agility_attribute_bonus(9, 5), 0, "Rascal L1 Agility")
	# hp_d20_rules.mitigate(raw, ap, armor, critical).
	check_eq(CombatRules.mitigate(213, 22, 115), 120, "Batch 1 warhammer fixture: 120 through armor 115")
