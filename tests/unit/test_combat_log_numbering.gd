extends TestCase
## Stalker, 2026-12-12: incapacitated targets are 20% easier to hit (defense target -4 on the d20),
## namesake enemies are numbered when combat starts, and the combat log window highlights final
## results and underlines names.

const LEGEND := { ".": &"floor", "#": &"stone" }
const ROOM := [
	"##########",
	"#........#",
	"#........#",
	"#........#",
	"#........#",
	"##########",
]
const RUNT := preload("res://data/combat/enemies/runt.tres")
const MINER := preload("res://data/combat/enemies/miner.tres")


func _setup() -> Encounter:
	var map := TerrainMap.from_rows(PackedStringArray(ROOM), LEGEND)
	var enc := Encounter.new(map, CombatConfig.new(), CombatDice.new(3))
	enc.progression = Progression.new()
	var sc := SurvivalConfig.new()
	sc.max_health = 151
	var rascal := Combatant.from_hero(HeroSheet.benchmark(1), PlayerStatsPool.new(PlayerStats.new(sc)))
	rascal.cell = Vector2i(2, 2)
	enc.add(rascal)
	return enc


func _enemy(enc: Encounter, def: EnemyDef, cell: Vector2i, id: StringName) -> Combatant:
	var c := Combatant.from_enemy(def, id)
	c.cell = cell
	enc.add(c)
	return c


func test_incapacitated_target_is_four_points_easier_to_hit() -> void:
	var enc := _setup()
	var runt := _enemy(enc, RUNT, Vector2i(3, 2), &"r1")
	enc.start()
	var me := enc.player()
	var before: Dictionary = enc.attack_preview(me, runt, Encounter.QUICK_ATTACK)
	runt.state = Combatant.State.INCAPACITATED
	var after: Dictionary = enc.attack_preview(me, runt, Encounter.QUICK_ATTACK)
	check_eq(after.target, before.target - 4, "defense target drops by 4")
	check_eq(enc.config.incapacitated_defense_penalty, -4, "tunable defaults to -4")
	if before.chance <= 0.75 and before.chance >= 0.1:
		check_near(after.chance - before.chance, 0.2, 0.001, "+20 percentage points of hit chance")


func test_incapacitated_rascal_is_easier_to_hit_too() -> void:
	var enc := _setup()
	var runt := _enemy(enc, RUNT, Vector2i(3, 2), &"r1")
	enc.start()
	var me := enc.player()
	var before: Dictionary = enc.attack_preview(runt, me, Encounter.QUICK_ATTACK)
	me.state = Combatant.State.INCAPACITATED
	var after: Dictionary = enc.attack_preview(runt, me, Encounter.QUICK_ATTACK)
	check_eq(after.target, before.target - 4, "the rule follows the target's state, whoever it is")


func test_attack_line_names_the_incapacitated_bonus() -> void:
	var enc := _setup()
	var runt := _enemy(enc, RUNT, Vector2i(3, 2), &"r1")
	var lines: Array[String] = []
	enc.log_line.connect(func(t: String) -> void: lines.append(t))
	enc.dice.script([20, 1])
	enc.start()
	runt.state = Combatant.State.INCAPACITATED
	enc.dice.script([10])
	enc.attack(enc.player(), runt, Encounter.QUICK_ATTACK)
	check(lines.any(func(t: String) -> bool: return t.contains("incapacitated target −4")), "log shows the −4")


func test_namesakes_are_numbered_when_combat_starts() -> void:
	var enc := _setup()
	var a := _enemy(enc, RUNT, Vector2i(4, 2), &"r1")
	var b := _enemy(enc, RUNT, Vector2i(5, 2), &"r2")
	var m := _enemy(enc, MINER, Vector2i(6, 2), &"m1")
	enc.start()
	check_eq(a.display_name, "Kobold runt 1", "first runt numbered")
	check_eq(b.display_name, "Kobold runt 2", "second runt numbered")
	check_eq(m.display_name, MINER.display_name, "a lone miner keeps its name")
	check_eq(enc.player().display_name, "Rascal", "Rascal keeps his name")


func test_joiner_takes_next_number_and_names_reset_after() -> void:
	var enc := _setup()
	var a := _enemy(enc, RUNT, Vector2i(4, 2), &"r1")
	enc.start()
	check_eq(a.display_name, "Kobold runt", "a single runt is not numbered")
	var b := Combatant.from_enemy(RUNT, &"r2")
	b.cell = Vector2i(5, 3)
	enc.join(b)
	check_eq(a.display_name, "Kobold runt 1", "the runt already fighting becomes 1")
	check_eq(b.display_name, "Kobold runt 2", "the newcomer becomes 2")
	enc.finish(Encounter.Outcome.ENDED_MANUAL)
	check_eq(a.display_name, "Kobold runt", "names go back after the fight")
	check_eq(b.display_name, "Kobold runt", "names go back after the fight")


func test_log_highlights_results_and_underlines_names() -> void:
	var names := { "Rascal": UiCombatLog.NAME_PARTY, "Kobold runt 1": UiCombatLog.NAME_HOSTILE,
		"Kobold runt 12": UiCombatLog.NAME_HOSTILE }
	var s := UiCombatLog.format_line("Rascal Quick Attack → Kobold runt 12: d20 14 + 2 = 16 vs 11: hit, 20 raw − max(0, AR 2 − AP 0) = 18 damage.", names)
	check(s.contains("[u][color=#%s]Rascal[/color][/u]" % UiCombatLog.NAME_PARTY.to_html(false)), "Rascal underlined")
	check(s.contains("Kobold runt 12[/color][/u]"), "longest name matched whole")
	check(not s.contains("Kobold runt 1[/color][/u]2"), "no partial name match")
	check(s.contains("[b][color=#%s]16[/color][/b] vs 11" % UiCombatLog.RESULT.to_html(false)), "final die result bold gold")
	check(s.contains("hit[/color][/b]"), "hit highlighted")
	check(s.contains("18[/color][/b] damage"), "final damage highlighted")
	var miss := UiCombatLog.format_line("Kobold runt 1 Quick Attack → Rascal: d20 3 + 0 = 3 vs 12: miss.", names)
	check(miss.contains("miss[/color][/b]."), "miss highlighted")
	var ini := UiCombatLog.format_line("Rascal initiative: d20 12 + Agility 0 = 12", names)
	check(ini.ends_with("12[/color][/b]"), "initiative total highlighted")
	check(UiCombatLog.format_line("Round 2.").contains("Round 2"), "round divider")
	check(UiCombatLog.format_line("odd [b] text").contains("[lb]b]"), "brackets escaped")


func test_log_window_keeps_plain_lines() -> void:
	var w := UiCombatLog.new()
	add_child(w)
	w.names = { "Rascal": UiCombatLog.NAME_PARTY }
	w.add_line("Rascal initiative: d20 12 + Agility 0 = 12")
	check_eq(w.log_text(), "Rascal initiative: d20 12 + Agility 0 = 12", "plain text kept")
	w.set_collapsed(true)
	check(w.is_collapsed(), "collapses")
	w.queue_free()
