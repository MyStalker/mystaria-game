extends TestCase
## PlayerStats rules without a world: work costs, mana fallback, sprint reserve, home recovery.


func _stats() -> PlayerStats:
	var cfg: SurvivalConfig = load("res://data/config/survival.tres").duplicate()
	return PlayerStats.new(cfg)


func test_starts_full_with_reserve_at_40_percent_of_mana() -> void:
	var s := _stats()
	check_eq(s.health, s.config.max_health, "health full")
	check_eq(s.mana, s.config.max_mana, "mana full")
	check_eq(s.food, s.config.max_food, "food full")
	check_eq(s.water, s.config.max_water, "water full")
	check_near(s.max_sprint_reserve(), s.config.max_mana * 0.4, 0.001, "reserve is 40% of max mana: twice the old 20% free sprint (Stalker, Dec 17)")
	check_eq(s.sprint_reserve, s.max_sprint_reserve(), "reserve full")


func test_work_costs_one_food_to_two_water() -> void:
	var s := _stats()
	check(s.try_spend_work(4.0), "work affordable")
	var food_used := s.config.max_food - s.food
	var water_used := s.config.max_water - s.water
	check(food_used > 0.0, "food consumed")
	check_near(water_used, food_used * 2.0, 0.0001, "water consumed at twice the food rate")
	check_eq(s.mana, s.config.max_mana, "mana untouched while provisions last")
	check_eq(s.sprint_reserve, s.max_sprint_reserve(), "sprint reserve untouched by work")


func test_missing_food_is_paid_in_mana_and_water_still_used() -> void:
	var s := _stats()
	s.debug_set(&"food", 0.0)
	check(s.is_using_mana_reserve(), "flags mana reserve use")
	check(s.try_spend_work(1.0), "work still possible on mana")
	check_near(s.config.max_water - s.water, s.config.water_per_work_unit, 0.0001, "water portion still consumed")
	check_near(s.config.max_mana - s.mana, s.config.food_per_work_unit * s.config.mana_per_missing_food, 0.0001, "food portion paid in mana")


func test_partial_provisions_top_up_from_mana() -> void:
	var s := _stats()
	s.debug_set(&"water", 0.2)  # need 0.5
	check(s.try_spend_work(1.0), "affordable")
	check_eq(s.water, 0.0, "remaining water used up")
	check_near(s.config.max_mana - s.mana, 0.3 * s.config.mana_per_missing_water, 0.0001, "only the shortfall costs mana")


func test_exhausted_work_is_refused_without_spending() -> void:
	var s := _stats()
	s.debug_set(&"food", 0.0)
	s.debug_set(&"water", 0.0)
	var per_unit := s.config.food_per_work_unit * s.config.mana_per_missing_food \
		+ s.config.water_per_work_unit * s.config.mana_per_missing_water
	s.debug_set(&"mana", per_unit * 0.5)
	var count := [0]
	s.work_exhausted.connect(func() -> void: count[0] += 1)
	var mana_before := s.mana
	check(not s.can_work(1.0), "can_work false")
	check(not s.try_spend_work(1.0), "work refused")
	check(not s.try_spend_work(1.0), "still refused")
	check_eq(s.mana, mana_before, "nothing spent on refusal")
	check_eq(count[0], 1, "work_exhausted announced once per episode")
	s.debug_restore(&"food")
	s.debug_restore(&"water")
	check(s.try_spend_work(1.0), "works again after restoring provisions")
	s.debug_set(&"food", 0.0)
	s.debug_set(&"water", 0.0)
	s.debug_set(&"mana", 0.0)
	check(not s.try_spend_work(1.0), "refused again")
	check_eq(count[0], 2, "new episode announced again")


func test_sprint_uses_reserve_then_mana() -> void:
	var s := _stats()
	var reserve := s.sprint_reserve
	var tiles_in_reserve := reserve / s.config.sprint_cost_per_tile
	s.spend_sprint(tiles_in_reserve * 0.5)
	check_near(s.sprint_reserve, reserve * 0.5, 0.001, "half the reserve spent")
	check_eq(s.mana, s.config.max_mana, "mana untouched while reserve lasts")
	s.spend_sprint(tiles_in_reserve)  # half from reserve, half from mana
	check_eq(s.sprint_reserve, 0.0, "reserve empty")
	check_near(s.config.max_mana - s.mana, reserve * 0.5, 0.001, "overflow paid in mana")
	check(s.can_sprint(), "can still sprint on mana")
	s.debug_set(&"mana", 0.0)
	check(not s.can_sprint(), "no reserve and no mana: no sprint")


func test_mana_fallback_can_be_disabled() -> void:
	var s := _stats()
	s.config.sprint_uses_mana_when_reserve_empty = false
	s.debug_set(&"sprint", 0.0)
	check(not s.can_sprint(), "no reserve means no sprint")
	s.spend_sprint(10.0)
	check_eq(s.mana, s.config.max_mana, "mana untouched")


func test_regen_is_free_and_caps_at_max() -> void:
	var s := _stats()
	s.debug_set(&"sprint", 0.0)
	s.regen_sprint(1.5)
	check_near(s.sprint_reserve, 1.5 * s.config.sprint_regen_per_second, 0.0001, "regen per second")
	check_eq(s.mana, s.config.max_mana, "regen costs no mana")
	check_eq(s.food, s.config.max_food, "regen costs no food")
	s.regen_sprint(10000.0)
	check_eq(s.sprint_reserve, s.max_sprint_reserve(), "capped at max")


func test_home_rest_follows_baseline_rules() -> void:
	var s := _stats()
	s.debug_set(&"health", 20.0)
	s.debug_set(&"mana", 5.0)
	s.debug_set(&"food", 10.0)
	s.debug_set(&"water", 3.0)
	s.debug_set(&"sprint", 0.0)
	s.home_rest()
	check_eq(s.mana, s.config.max_mana, "mana fully restored")
	check_near(s.health, s.config.max_health * 0.5, 0.001, "health raised to 50%")
	check_eq(s.sprint_reserve, s.max_sprint_reserve(), "sprint reserve refilled")
	check_eq(s.food, 10.0, "no free food")
	check_eq(s.water, 3.0, "no free water")
	s.debug_set(&"health", 80.0)
	s.home_rest()
	check_eq(s.health, 80.0, "health above 50% is not reduced")


func test_damage_and_debug_restores() -> void:
	var s := _stats()
	var got := []
	var cb := func(amount: float, source: StringName) -> void: got.append([amount, source])
	Events.player_damaged.connect(cb)
	s.apply_damage(30.0, &"cave_in")
	Events.player_damaged.disconnect(cb)
	check_eq(s.health, s.config.max_health - 30.0, "damage applied")
	check_eq(got, [[30.0, &"cave_in"]], "player_damaged emitted")
	s.apply_damage(1000.0)
	check_eq(s.health, 0.0, "health clamps at zero")
	for stat in [&"health", &"mana", &"food", &"water", &"sprint"]:
		s.debug_set(stat, 0.0)
		s.debug_restore(stat)
		check_eq(s.get_value(stat), s.get_max(stat), "debug restore %s" % stat)
	for stat in [&"health", &"mana", &"food", &"water", &"sprint"]:
		s.debug_set(stat, 0.0)
	s.debug_restore(&"all")
	for stat in [&"health", &"mana", &"food", &"water", &"sprint"]:
		check_eq(s.get_value(stat), s.get_max(stat), "restore all refills %s" % stat)
