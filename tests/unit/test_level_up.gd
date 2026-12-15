extends TestCase
## Leveling up: the progression rules (attribute points, TP, fifth-level increases, mana from END
## and Mana Capacity training, Agility training), the hero sheet as survival's single source of
## maximum health and mana, and the work-in-progress Level Up page (steppers, before/after preview,
## Confirm / Reset, refused in combat) with its level-up notice.

const WORLD := preload("res://world/world.tscn")
const LEGEND := { ".": &"floor", "#": &"stone", "S": &"floor" }
const ROWS := ["#######", "#..S..#", "#######"]

var world: World


func _make_world() -> World:
	SurvivalFeature.reset_persistent_stats()
	MiningFeature.reset_persistent_xp()
	HeroSheet.reset_persistent()
	BountyLedger.reset_persistent()
	var map := TerrainMap.from_rows(PackedStringArray(ROWS), LEGEND)
	map.metadata["spawn_cell"] = Vector2i(3, 1)
	world = WORLD.instantiate()
	add_child(world)
	world.start(map, &"underground")
	return world


func _cleanup() -> void:
	if is_instance_valid(world):
		world.queue_free()
	HeroSheet.reset_persistent()
	BountyLedger.reset_persistent()
	SurvivalFeature.reset_persistent_stats()
	MiningFeature.reset_persistent_xp()
	await get_tree().process_frame


## Gives the hero exactly enough XP to reach `lvl` (through Progression, so leveled_up fires).
static func _xp_to(hero: HeroSheet, lvl: int) -> void:
	var need := CombatRules.xp_for_level(lvl) - hero.progression.xp
	if need > 0:
		hero.progression.award_contract(StringName("test_xp_%d" % lvl), need)


# --- Rules ----------------------------------------------------------------------------------

func test_mana_comes_from_endurance_and_compensation() -> void:
	check_eq(CombatRules.natural_mp(9.0), 19, "END 9: floor(9) + 10")
	check_eq(CombatRules.natural_mp(14.0), 24, "END 14: 24")
	check_eq(CombatRules.natural_mp(9.9), 19, "effective END is rounded down")
	for lvl in range(1, 6):
		check_eq(HeroSheet.benchmark(lvl).max_mp(), [19, 20, 21, 22, 24][lvl - 1], "benchmark L%d MP matches the approved table" % lvl)
	check_eq(CombatRules.max_mp(9.0, 3), 34, "three Mana Capacity ranks add 15")


func test_training_price_ladders() -> void:
	var mana := HeroTraining.MANA_CAPACITY
	for r in range(1, 21):
		check_eq(HeroTraining.rank_cost(mana, r), [2, 3, 4, 5][(r - 1) / 5], "Mana Capacity rank %d" % r)
	check_eq(HeroTraining.rank_cost(mana, 21), -1, "no rank 21")
	for band in [[5, 10], [10, 25], [15, 45], [20, 70]]:
		check_eq(HeroTraining.cost_between(mana, 0, band[0]), band[1], "cumulative TP at rank %d" % band[0])
	var agi := HeroTraining.AGILITY
	var want := {1: 2, 4: 2, 5: 8, 6: 8, 7: 14, 9: 22, 11: 32, 13: 44, 15: 58, 17: 74, 18: 74, 19: 92, 21: 112}
	for r: int in want:
		check_eq(HeroTraining.rank_cost(agi, r), want[r], "Agility rank %d" % r)
	check_eq(HeroTraining.total_cost({mana: 2, agi: 1}), 6, "costs add up across options")


func test_tp_income() -> void:
	check_eq(CombatRules.tp_earned(1, 0), 2, "level 1: 2 TP")
	check_eq(CombatRules.tp_earned(1, 2), 3, "both level-1 points in Skill: 3 TP (Codex example)")
	check_eq(CombatRules.tp_earned(5, 3), 11, "level 5, three invested Skill: 11 TP (Codex example)")
	check_eq(CombatRules.tp_earned(1, 12), 8, "all 12 starting points in Skill: floor(2 + 6)")
	check_near(CombatRules.tp_per_invested_skill(10), 0.5, 0.0001, "0.5 through level 10")
	check_near(CombatRules.tp_per_invested_skill(25), 1.0, 0.0001, "1 at level 25")
	check_near(CombatRules.tp_per_invested_skill(40), 1.6, 0.0001, "linear between 25 and 50")
	check_near(CombatRules.tp_per_invested_skill(150), 2.5, 0.0001, "the last anchor holds past 100")
	check_eq(CombatRules.attribute_points_earned(1, 10), 12, "12 allocatable points at level 1")


func test_new_game_starts_from_the_benchmark_allocation() -> void:
	HeroSheet.reset_persistent()
	var h := HeroSheet.get_persistent()
	check_eq([h.str_attr, h.end_attr, h.dex_attr, h.int_attr, h.skl_attr], [13.0, 9.0, 5.0, 5.0, 5.0], "innate 5s + 8 STR + 4 END")
	check_eq(h.allocated[&"str"], 8, "8 allocated to STR")
	check_eq(h.allocated[&"end"], 4, "4 allocated to END")
	check_eq(h.unspent_attribute_points(), 0, "all 12 starting points spent")
	check_eq(h.unspent_tp(), 2, "2 TP unspent")
	check_eq(h.max_hp(), 151, "HP unchanged")
	check_eq(h.max_mp(), 19, "MP 19")
	check_eq(h.agility(), 0, "Agility unchanged")
	HeroSheet.reset_persistent()


func test_levels_grant_points_and_fifth_level_increases() -> void:
	var h := HeroSheet.benchmark(1)
	_xp_to(h, 2)
	check_eq(h.level, 2, "the sheet follows the XP level")
	check_eq(h.unspent_attribute_points(), 2, "2 attribute points")
	check_eq(h.unspent_tp(), 4, "2 more TP (4 unspent)")
	check_eq(h.str_attr, 13.0, "no automatic attribute change at level 2")
	_xp_to(h, 5)
	check_eq(h.level, 5, "level 5")
	check_eq([h.str_attr, h.end_attr, h.dex_attr, h.int_attr, h.skl_attr], [14.0, 10.0, 6.0, 6.0, 6.0], "+1 to all five at level 5")
	check_eq(h.unspent_attribute_points(), 8, "2 per level since 1")
	check_eq(h.unspent_tp(), 10, "TP 2 x 5")
	check_eq(h.tp_earned(), 10, "milestone Skill is not invested Skill")
	# Lazy sync (XP set directly, as tests and captures do).
	var g := HeroSheet.benchmark(1)
	g.progression.xp = CombatRules.xp_for_level(3)
	check_eq(g.sync_level(), 2, "sync grants the two missed levels")
	check_eq(g.level, 3, "level 3")


func test_plans_are_checked_and_applied_only_on_request() -> void:
	var h := HeroSheet.benchmark(1)
	_xp_to(h, 2)
	check(h.plan_error({"attributes": {&"str": 3}}) != "", "3 points refused with 2 to spend")
	check(h.plan_error({"attributes": {&"str": -1}}) != "", "no taking back allocated points")
	# Skill allocated in the same plan pays for training: floor(4 + 0.5 x 2) = 5 TP.
	var plan := {"attributes": {&"skl": 2}, "training": {HeroTraining.MANA_CAPACITY: 2, HeroTraining.AGILITY: 0}}
	check_eq(h.plan_error(plan), "", "2 Skill then 2 Mana Capacity ranks (4 of 5 TP)")
	check(h.plan_error({"training": {HeroTraining.AGILITY: 3}}) != "", "6 TP refused with 4")
	var preview := h.preview(plan)
	check_eq(preview.max_mp(), 29, "preview: 19 + 10")
	check_eq(h.max_mp(), 19, "the sheet itself is untouched by a preview")
	check_eq(h.apply_plan(plan), "", "applied")
	check_eq(h.skl_attr, 7.0, "Skill 7")
	check_eq(h.allocated[&"skl"], 2, "2 allocated to Skill")
	check_eq(h.max_mp(), 29, "MP 29")
	check_eq(h.unspent_tp(), 1, "1 TP left (5 - 4)")
	check_eq(h.unspent_attribute_points(), 0, "no attribute points left")
	check(h.apply_plan({"training": {HeroTraining.AGILITY: 1}}) != "", "1 TP cannot buy an Agility rank")
	check_eq(h.ranks(HeroTraining.AGILITY), 0, "a refused plan changes nothing")


func test_agility_training_reaches_combat() -> void:
	var h := HeroSheet.benchmark(1)
	check_eq(h.apply_plan({"training": {HeroTraining.AGILITY: 1}}), "", "one Agility rank for 2 TP")
	check_eq(h.agility(), 1, "Agility +1")
	var c := Combatant.from_hero(h, ResourcePool.new(h.max_hp(), h.max_mp(), true), 5)
	check_eq(c.agility, 1, "the combatant gets the trained Agility")
	check_eq(CombatRules.defense_target(c.agility, 0), 11, "defense 11")


func test_survival_maxima_come_from_the_hero() -> void:
	var h := HeroSheet.benchmark(1)
	var s := PlayerStats.new(SurvivalFeature.DEFAULT_CONFIG, h)
	check_eq(s.max_mana(), 19.0, "max mana is the hero's MP")
	check_eq(s.mana, 19.0, "starts full")
	check_eq(s.max_health(), 151.0, "max health is the hero's HP")
	check_near(s.max_sprint_reserve(), 19.0 * s.config.sprint_reserve_fraction, 0.0001, "sprint reserve follows max mana")
	s.mana = 10.0
	h.apply_plan({"training": {HeroTraining.MANA_CAPACITY: 1}})
	check_eq(s.max_mana(), 24.0, "a Mana Capacity rank raises the maximum")
	check_eq(s.mana, 10.0, "no refill")
	s.home_rest()
	check_eq(s.mana, 24.0, "sleeping fills to the new maximum")
	# Linking an unlinked stats object cuts values above the new maximum.
	var u := PlayerStats.new(SurvivalFeature.DEFAULT_CONFIG)
	check_eq(u.mana, 100.0, "without a hero: the config's 100")
	u.link_hero(HeroSheet.benchmark(1))
	check_eq(u.mana, 19.0, "linked: cut to 19")


# --- Screen ---------------------------------------------------------------------------------

func test_level_up_page_previews_and_confirms() -> void:
	_make_world()
	await physics_frames(2)
	var hero := HeroSheet.get_persistent()
	var stats := SurvivalFeature.persistent_stats
	check_eq(stats.max_mana(), 19.0, "in the world, survival max mana is the hero's 19")
	_xp_to(hero, 2)
	stats.mana = 12.0
	var window := world.hud.inventory_window
	window.open_level_up()
	await physics_frames(2)
	var page := window.level_up_page
	check_eq(window.current_page(), HudInventoryWindow.PAGE_LEVEL_UP, "Level up page open")
	check(page.find_child("WorkInProgress", true, false).visible, "marked work in progress")
	check_eq(window.page_tabs[HudInventoryWindow.PAGE_LEVEL_UP].text, "Level up (6)", "tab counts 2 attribute + 4 TP")
	check(page.confirm_button.disabled, "nothing to confirm yet")
	# Plan: +1 END, +1 Mana Capacity rank.
	(page.steppers["attr_end_plus"] as Button).pressed.emit()
	(page.steppers["train_mana_capacity_plus"] as Button).pressed.emit()
	await physics_frames(1)
	check_eq(page.pending("attr", &"end"), 1, "1 END planned")
	check_eq(hero.end_attr, 9.0, "nothing applied before Confirm")
	check_eq(hero.max_mp(), 19, "MP unchanged before Confirm")
	var after := page.after_sheet()
	var want := HeroStats.derived(after, load(Inventory.CONFIG_PATH))
	for r in want:
		check_eq((page.table_rows[r.id] as Button).get_meta("after").text, r.text, "after column shows the rules' %s" % r.id)
	check(page.changed_ids().has(&"health") and page.changed_ids().has(&"mana") and page.changed_ids().has(&"carry"), "END and Mana Capacity change health, mana, carrying: %s" % [page.changed_ids()])
	check(not page.changed_ids().has(&"damage"), "damage does not change")
	check_eq((page.table_rows[&"mana"] as Button).get_meta("now").text, "19", "mana now 19")
	check_eq((page.table_rows[&"mana"] as Button).get_meta("after").text, "25", "mana after: END 10 + 10 + 5")
	page.select(&"mana")
	check(page.detail_text().contains("Mana Capacity training"), "breakdown shows the training part: " + page.detail_text())
	check(not page.confirm_button.disabled, "Confirm enabled")
	# Reset drops the plan.
	page.reset_button.pressed.emit()
	check(page.is_empty_plan(), "Reset empties the plan")
	check(page.changed_ids().is_empty(), "nothing changes after Reset")
	# Plan again and confirm.
	page.step("attr", &"end", 1)
	page.step("attr", &"str", 1)
	page.step("train", HeroTraining.MANA_CAPACITY, 1)
	check(not page.can_step("attr", &"dex", 1), "no third attribute point")
	page.confirm_button.pressed.emit()
	await physics_frames(1)
	check_eq(hero.end_attr, 10.0, "END 10")
	check_eq(hero.str_attr, 14.0, "STR 14")
	check_eq(hero.ranks(HeroTraining.MANA_CAPACITY), 1, "1 Mana Capacity rank")
	check_eq(stats.max_mana(), 25.0, "survival max mana 25")
	check_eq(stats.mana, 12.0, "current mana not refilled")
	check_eq(stats.max_health(), float(hero.max_hp()), "survival max health follows END")
	check_eq(hero.unspent_attribute_points(), 0, "attribute points spent")
	check_eq(hero.unspent_tp(), 2, "2 TP left")
	check_eq(window.page_tabs[HudInventoryWindow.PAGE_LEVEL_UP].text, "Level up (2)", "tab counts what is left")
	check(page.is_empty_plan(), "plan cleared after Confirm")
	check(page.confirm_button.disabled, "nothing more to confirm")
	await _cleanup()


func test_spending_is_refused_in_combat() -> void:
	_make_world()
	await physics_frames(2)
	var fake: Node = get_tree().get_first_node_in_group(&"combat")
	check(fake != null, "the world has a combat feature")
	fake.set("in_combat", true)
	var window := world.hud.inventory_window
	window.open_level_up()
	await physics_frames(1)
	var page := window.level_up_page
	check(page.blocked_reason() != "", "blocked in combat")
	check(not page.can_step("train", HeroTraining.MANA_CAPACITY, 1), "no planning in combat")
	check((page.steppers["train_mana_capacity_plus"] as Button).disabled, "stepper disabled")
	check(page.confirm_button.disabled, "Confirm disabled")
	page.plan = {"attributes": {}, "training": {HeroTraining.MANA_CAPACITY: 1}}
	check(page.confirm() != "", "confirm refused")
	check_eq(HeroSheet.get_persistent().ranks(HeroTraining.MANA_CAPACITY), 0, "nothing bought")
	fake.set("in_combat", false)
	page.refresh()
	check_eq(page.confirm(), "", "allowed once combat is over")
	check_eq(HeroSheet.get_persistent().ranks(HeroTraining.MANA_CAPACITY), 1, "bought")
	await _cleanup()


func test_level_up_notice_opens_the_page() -> void:
	_make_world()
	await physics_frames(2)
	var notice := world.hud.level_up_notice
	notice.check()
	check(not notice.visible, "no notice at the start of a game")
	_xp_to(HeroSheet.get_persistent(), 2)
	notice.check()
	check(notice.visible, "notice after a level up")
	check(notice.message.text.contains("Hero level 2") and notice.message.text.contains("2 attribute points"), notice.message.text)
	notice.open_button.pressed.emit()
	await physics_frames(1)
	var window := world.hud.inventory_window
	check(window.visible, "pack window opened")
	check_eq(window.current_page(), HudInventoryWindow.PAGE_LEVEL_UP, "on the Level up page")
	check(not notice.visible, "the notice goes away")
	notice.check()
	check(not notice.visible, "and stays away for the same level")
	await _cleanup()
