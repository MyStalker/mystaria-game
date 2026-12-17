extends TestCase
## Status effects: frost buildup from the test ice sword and test runts, standard/advanced Freeze,
## Shatter, the three-round window, end-of-combat clearing and the shared status catalog.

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
const MINER := preload("res://data/combat/enemies/miner.tres")

var stats: PlayerStats


func _setup() -> Encounter:
	var map := TerrainMap.from_rows(PackedStringArray(ROOM), LEGEND)
	var enc := Encounter.new(map, CombatConfig.new(), CombatDice.new(7))
	enc.progression = Progression.new()
	var sc := SurvivalConfig.new()
	sc.max_health = 151
	stats = PlayerStats.new(sc)
	var rascal := Combatant.from_hero(HeroSheet.benchmark(1), PlayerStatsPool.new(stats))
	rascal.cell = Vector2i(2, 2)
	enc.add(rascal)
	return enc


func _foe(enc: Encounter, cell: Vector2i, id: StringName = &"runt_a", def: EnemyDef = RUNT) -> Combatant:
	var c := Combatant.from_enemy(def, id)
	c.cell = cell
	enc.add(c)
	return c


func _start_rascal_first(enc: Encounter) -> void:
	enc.dice.script([20, 1])
	enc.start(Encounter.Opening.NORMAL)


func test_ice_sword_and_runt_carry_frost() -> void:
	var sheet := HeroSheet.benchmark(1)
	check_eq(sheet.weapon.id, &"ice_sword", "level 1 test weapon is the ice sword")
	check_eq(sheet.weapon.rating(), 12, "ice sword keeps the starting sword's WR 12")
	check_eq(sheet.weapon.hit_status, StatusCatalog.FREEZE, "ice sword deals frost")
	check_eq(sheet.weapon.hit_status_ratio, 1.0, "frost equal to its damage")
	var l3 := HeroSheet.benchmark(3)
	check_eq(l3.weapon.hit_status, StatusCatalog.FREEZE, "later graded swords are icy too")
	check_eq(l3.weapon.rating(), HeroSheet.equipment(&"boughsteel_sword_b").rating(), "icy copy keeps its graded WR")
	check_eq(RUNT.hit_status, StatusCatalog.FREEZE, "runts inflict frost for testing")
	check_eq(RUNT.hit_status_ratio, 1.0, "runt frost equal to its damage")


func test_runt_hit_builds_frost_on_rascal_without_armor_reduction() -> void:
	var enc := _setup()
	var runt := _foe(enc, Vector2i(3, 2))
	enc.dice.script([1, 20])  # runt first
	enc.start(Encounter.Opening.NORMAL)
	var r := enc.player()
	check_eq(enc.current(), runt, "runt acts first")
	enc.dice.script([15])
	var a := enc.attack(runt, r, Encounter.FULL_ATTACK)
	check_eq(a.damage, 17, "19 raw - AR 2 (half of the starter armor's 4)")
	check_eq(a.status_buildup, 19, "buildup equals the raw hit, armor does not reduce it")
	check_eq(stats.statuses.buildup(StatusCatalog.FREEZE), 19, "Rascal's persistent status set holds it")
	check_eq(r.statuses, stats.statuses, "Rascal's combatant shares PlayerStats.statuses")
	check_eq(stats.statuses.severity(StatusCatalog.FREEZE), StatusSet.Severity.NONE, "19 < 134 effective status HP")
	var e: Dictionary = stats.statuses.entries()[0]
	check_eq(e.id, StatusCatalog.FREEZE, "entry id")
	check_near(e.fraction, 19.0 / 268.0, 0.001, "bar fraction is buildup over the advanced threshold")
	check_near(e.standard_fraction, 0.5, 0.001, "standard mark sits at half the bar")
	check_eq(e.color, StatusCatalog.color(StatusCatalog.FREEZE), "frost colour from the catalog")


func test_standard_freeze_halves_movement_and_adds_two_pressure() -> void:
	var enc := _setup()
	var miner := _foe(enc, Vector2i(3, 2), &"miner_a", MINER)
	_start_rascal_first(enc)
	check_eq(enc.pressure_on(miner), 0, "one adjacent foe gives no pressure")
	var sev := enc.apply_status(miner, StatusCatalog.FREEZE, 100)
	check_eq(sev, StatusSet.Severity.STANDARD, "100 buildup vs 100 HP: standard")
	check_eq(miner.move_allowance(), 3, "standard Freeze halves movement 6 -> 3")
	check_eq(enc.pressure_on(miner), 2, "standard Freeze grants two Pressure Points")
	check_eq(enc.apply_status(miner, StatusCatalog.FREEZE, 50), StatusSet.Severity.STANDARD, "150 < 200 stays standard")
	check_eq(enc.apply_status(miner, StatusCatalog.FREEZE, 50), StatusSet.Severity.ADVANCED, "200 reaches advanced")
	check(miner.is_frozen_solid(), "advanced Freeze freezes solid")
	check_eq(miner.move_allowance(), 0, "frozen solid cannot move")


func test_ice_sword_freezes_runt_solid_and_it_loses_its_turn() -> void:
	var enc := _setup()
	var runt := _foe(enc, Vector2i(3, 2))
	_start_rascal_first(enc)
	var r := enc.player()
	enc.dice.script([15])
	var a := enc.attack(r, runt, Encounter.FULL_ATTACK)
	check_eq(a.damage, 35, "35 raw vs AR 0")
	check_eq(a.status_buildup, 35, "frost buildup equal to the damage")
	check_eq(runt.statuses.severity(StatusCatalog.FREEZE), StatusSet.Severity.ADVANCED, "35 >= 2 x 10 HP left: frozen solid")
	enc.end_turn()
	check_eq(enc.current(), r, "the frozen runt loses its turn")
	check_eq(enc.pressure_on(r), 0, "a frozen foe exerts no pressure")


func test_shatter_doubles_raw_and_breaks_the_ice() -> void:
	var enc := _setup()
	var miner := _foe(enc, Vector2i(3, 2), &"miner_a", MINER)
	_start_rascal_first(enc)
	enc.apply_status(miner, StatusCatalog.FREEZE, 250)
	check(miner.is_frozen_solid(), "frozen")
	var r := enc.player()
	enc.dice.script([15])
	var a := enc.attack(r, miner, Encounter.FULL_ATTACK)
	check(a.shatter, "a physical hit on a frozen target shatters")
	check_eq(a.raw, 70, "Shatter doubles incoming raw 35 -> 70")
	check_eq(a.damage, 70 - MINER.armor, "then armor applies")
	check(not miner.statuses.has(StatusCatalog.FREEZE), "the Freeze is removed")
	check_eq(a.status_buildup, 0, "the shattering blow adds no new frost")


func test_critical_doubles_buildup() -> void:
	var enc := _setup()
	var miner := _foe(enc, Vector2i(3, 2), &"miner_a", MINER)
	_start_rascal_first(enc)
	enc.dice.script([20, 20])
	var a := enc.attack(enc.player(), miner, Encounter.FULL_ATTACK)
	check(a.critical, "confirmed critical")
	check_eq(a.status_buildup, 70, "critical doubles buildup (35 x 2)")


func test_frost_thaws_after_three_rounds_without_contact() -> void:
	var enc := _setup()
	var miner := _foe(enc, Vector2i(8, 2), &"miner_a", MINER)
	_start_rascal_first(enc)
	enc.apply_status(miner, StatusCatalog.FREEZE, 10)
	check_eq(enc.round_number, 1, "round 1")
	for i in 4:
		if enc.round_number >= 3:
			break
		enc.end_turn()  # Rascal
		if enc.current() == miner:
			enc.end_turn()
	check_eq(enc.round_number, 3, "round 3")
	check(miner.statuses.has(StatusCatalog.FREEZE), "still within the window in round 3")
	while enc.round_number < 4:
		enc.end_turn()
	check(not miner.statuses.has(StatusCatalog.FREEZE), "thaws at the start of round 4")


func test_all_statuses_end_with_combat() -> void:
	var enc := _setup()
	var miner := _foe(enc, Vector2i(3, 2), &"miner_a", MINER)
	_start_rascal_first(enc)
	enc.apply_status(miner, StatusCatalog.FREEZE, 250)
	enc.apply_status(enc.player(), StatusCatalog.FREEZE, 50)
	check(stats.statuses.has(StatusCatalog.FREEZE), "Rascal has frost")
	enc.finish(Encounter.Outcome.ENDED_MANUAL)
	check(miner.statuses.is_empty(), "enemy statuses end with combat")
	check(stats.statuses.is_empty(), "Rascal's statuses end with combat")
	check(not miner.is_frozen_solid(), "no longer frozen")


func test_hero_status_hp_floor() -> void:
	var enc := _setup()
	_start_rascal_first(enc)
	stats.health = 10.0
	check_eq(enc.status_hp(enc.player()), 38, "Hero floor: max(10, ceil(25% of 151))")


func test_catalog_has_icons_for_every_mapped_status() -> void:
	check_eq(StatusCatalog.ids().size(), 19, "frost, burning, lightning plus the sixteen intended statuses")
	for id in StatusCatalog.ids():
		var d := StatusCatalog.def(id)
		if String(StatusCatalog.DEFS[id].art) != "":
			check(d.icon != "", "%s icon file exists" % id)
			check(StatusCatalog.icon_texture(id) != null, "%s icon loads" % id)
	check_eq(StatusCatalog.icon_path(StatusCatalog.FREEZE), "res://assets/ui/status/status_frost.png", "frost uses the snowflake")
	for art in StatusCatalog.SPARE_ART:
		check(ResourceLoader.exists("%sstatus_%s.png" % [StatusCatalog.ICON_DIR, art]), "spare art %s exists" % art)
	check(StatusCatalog.is_combat(StatusCatalog.FREEZE), "frost is a combat status")
