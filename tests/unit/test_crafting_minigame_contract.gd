extends TestCase
## The minigame plug-in contract (features/crafting/MINIGAME_INTERFACE.md), exercised with the
## stand-in minigame through CraftBench exactly as a minigame thread's scripted players would.

const STAND_IN := preload("res://features/crafting/standin/minigame.tres")


func _play_stand_in(options: Dictionary, speed: float, precision: float) -> Dictionary:
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", options)
	var game := CraftBench.open(STAND_IN.scene, ctx, self) as CraftStandInMinigame
	var result := CraftBench.play(game, func(g: CraftStandInMinigame, _dt: float) -> void:
		g.speed_value = speed
		g.precision_value = precision
		if g.elapsed() >= 1.0:
			g.submit())
	game.queue_free()
	return {"result": result, "ctx": ctx, "verdict": CraftBench.judge(ctx.rules, result)}


func test_context_hands_over_step_material_and_implements() -> void:
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"kit_grade": CraftGrade.C, "station_tier": &"low"})
	check_eq(ctx.operation, &"smelt", "operation comes from the step")
	check_eq(ctx.par_seconds, 30.0, "par comes from the recipe step")
	check_eq(ctx.timeout_seconds, INF, "no time limit while timeout_par_multiple is 0")
	check_eq(ctx.rules.grades.timeout_for(30.0), INF, "time limits are off")
	check(ctx.material != null and ctx.material.id == &"boughsteel", "the workpiece material is handed over")
	check_eq(ctx.material.value(&"smelt_ideal"), 1325.0, "material temperatures are readable by name")
	check(ctx.has_implement(&"shovel"), "the step's tool design is an implement")
	check(ctx.has_implement(&"furnace"), "the station is an implement")
	check(ctx.has_implement(&"bellows"), "each station part slot is an implement")
	check_near(ctx.power(&"shovel"), 0.7, 0.001, "grade C tool power")
	check_near(ctx.precision(&"bellows"), 0.7, 0.001, "Low station part precision")
	check_near(ctx.sway(&"bellows"), 1.0, 0.001, "the worst precision gives full sway")
	check_eq(ctx.implement(&"furnace").value(&"furnace_max_temperature"), 1500.0, "Low furnace tier value")
	check_eq(ctx.stamina_cost(&"bellows_pump"), 1.0, "named stamina costs come from stamina.tres")


func test_better_kit_and_station_change_implements_only() -> void:
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"kit_grade": CraftGrade.S, "station_tier": &"high"})
	# One tool quality for now (Dec 17): a grade S tool works at the standard (C) power.
	check_near(ctx.power(&"shovel"), 0.7, 0.001, "tools work at the standard quality")
	check_eq(ctx.implement(&"shovel").describe(), ctx.implement(&"shovel").display_name, "and show no grade")
	check_near(ctx.sway(&"bellows"), 0.0, 0.001, "the best precision gives no sway")
	check_eq(ctx.implement(&"furnace").value(&"furnace_max_temperature"), 1900.0, "High furnace tier value")
	check_eq(ctx.implement(&"furnace").value(&"furnace_heat_loss_per_second"), 15.0, "High furnace heat loss")
	check_eq(ctx.par_seconds, 30.0, "par never changes with tools")
	var imp := ctx.implement(&"bellows")
	check_near(imp.by_precision(0.20, 0.14), 0.20, 0.0001, "by_precision gives the best value at the best precision")
	var low := CraftBench.context(&"boughsteel_billets", &"smelt", {"station_tier": &"low"}).implement(&"bellows")
	check_near(low.by_precision(0.20, 0.14), 0.14, 0.0001, "by_precision gives the worst value at the worst precision")
	check_near(low.by_power(40.0, 28.0), 28.0, 0.0001, "by_power scales with power")


func test_tool_grade_never_caps_the_score() -> void:
	# The same perfect play must be an S with the worst kit on Low stations and with the best.
	var worst := _play_stand_in({"kit_grade": CraftGrade.C, "station_tier": &"low"}, 1.0, 1.0)
	var best := _play_stand_in({"kit_grade": CraftGrade.S, "station_tier": &"high"}, 1.0, 1.0)
	check_near(worst.verdict.score, 100.0, 0.001, "perfect play scores 100 with the grade C kit on Low stations")
	check_eq(worst.verdict.grade, CraftGrade.S, "grade C tools do not cap the grade")
	check_near(best.verdict.score, worst.verdict.score, 0.001, "kit and station grade do not enter the score")


func test_result_reports_scores_seconds_and_no_grade() -> void:
	var out := _play_stand_in({}, 0.8, 0.6)
	var r: CraftMinigameResult = out.result
	check(not r.failed, "a submitted step is not a failure")
	check_near(r.speed_score, 0.8, 0.001, "speed score is reported")
	check_near(r.precision_score, 0.6, 0.001, "precision score is reported")
	check_near(r.seconds, 1.0, 0.05, "minigame seconds are measured on the shared clock")
	check_near(out.verdict.score, 70.0, 0.001, "score = 100 x (0.5 x speed + 0.5 x precision)")
	check_eq(out.verdict.grade, CraftGrade.B, "70 is a B")


func test_speed_score_comes_from_the_clock_by_default() -> void:
	var ctx := CraftBench.context(&"boughsteel_pickaxe", &"quench")
	var game := CraftBench.open(STAND_IN.scene, ctx, self)
	var twice_par := ctx.par_seconds * 2.0
	var result := CraftBench.play(game, func(g: CraftMinigame, _dt: float) -> void:
		if g.elapsed() >= twice_par:
			g.complete(1.0))
	game.queue_free()
	check_near(result.speed_score, 0.5, 0.01, "twice par gives a speed score of one half")


func test_speed_slider_does_not_change_the_result() -> void:
	var scores := []
	for speed in [1.0, 0.5]:
		var ctx := CraftBench.context(&"boughsteel_pickaxe", &"quench", {"speed": speed})
		var game := CraftBench.open(STAND_IN.scene, ctx, self)
		var real := [0.0]
		var result := CraftBench.play(game, func(g: CraftMinigame, _dt: float) -> void:
			real[0] += 1.0 / 60.0
			if g.elapsed() >= 12.0:
				g.complete(0.9))
		game.queue_free()
		scores.append([result.speed_score, result.seconds, real[0]])
	check_near(scores[0][0], scores[1][0], 0.005, "half speed gives the same speed score")
	check_near(scores[0][1], scores[1][1], 0.05, "half speed measures the same minigame seconds")
	check_near(scores[1][2], scores[0][2] * 2.0, 0.1, "half speed takes twice as long in real time")


func test_timeout_fails_the_step() -> void:
	# Time limits are off for now (Dec 17, 2026); this checks the switch still works.
	var limits: CraftGradesConfig = load("res://data/config/crafting/grades.tres")
	limits.timeout_par_multiple = 3.0
	var ctx := CraftBench.context(&"boughsteel_pickaxe", &"quench")
	var game := CraftBench.open(STAND_IN.scene, ctx, self)
	var result := CraftBench.play(game)
	game.queue_free()
	check(result.failed, "doing nothing ends in failure")
	check_eq(result.fail_reason, &"timeout", "the reason is a timeout")
	check_near(result.seconds, ctx.par_seconds * 3.0, 0.1, "the timeout is three par times")
	check_eq(CraftBench.judge(ctx.rules, result).grade, CraftGrade.F, "a failed step is an F")
	limits.timeout_par_multiple = 0.0


func test_pausing_the_clock_freezes_the_minigame() -> void:
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt")
	var game := CraftBench.open(STAND_IN.scene, ctx, self)
	game.advance(1.0)
	game.set_paused(true)
	check(not game.accepting_input(), "a paused minigame ignores input")
	game.advance(5.0)
	check_near(game.elapsed(), 1.0, 0.001, "no minigame time passes while the Guide is open")
	game.set_paused(false)
	game.advance(1.0)
	check_near(game.elapsed(), 2.0, 0.001, "time resumes after the Guide closes")
	game.queue_free()


func test_stamina_spends_the_pool_then_real_mana() -> void:
	var session := CraftSession.standalone({"max_mana": 100.0})
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"session": session})
	ctx.practice = false
	var game := CraftBench.open(STAND_IN.scene, ctx, self)
	check_near(session.stamina.current, 30.0, 0.001, "the pool is 30% of 100 mana")
	check(game.spend_stamina(20.0), "spending inside the pool works")
	check_near(session.vitals.mana(), 100.0, 0.001, "the pool covers it: no mana spent")
	check(game.spend_stamina(25.0), "spending past the pool works while there is mana")
	check_near(session.stamina.current, 0.0, 0.001, "the pool is empty")
	check_near(session.vitals.mana(), 85.0, 0.001, "the 15 points the pool lacked came out of real mana")
	check_near(game.result.stamina_spent, 30.0, 0.001, "the result reports stamina spent from the pool")
	check_near(game.result.mana_spent, 15.0, 0.001, "the result reports mana spent")
	session.vitals.set_mana(0.0)
	check(not game.spend_stamina(5.0), "with no stamina and no mana the action is refused")
	game.advance(3.0)
	check_near(session.stamina.current, 3.0, 0.001, "the pool refills on the minigame clock (1 per second)")
	check(game.spend_stamina(3.0), "the action works again once the pool has refilled")
	game.queue_free()


func test_consumables_are_taken_and_reported() -> void:
	var session := CraftSession.standalone()
	CraftItems.add(session.inventory, &"coal", 2)
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"session": session})
	ctx.practice = false
	var game := CraftBench.open(STAND_IN.scene, ctx, self)
	check_eq(game.consumable_count(&"coal"), 2, "the minigame can see how much coal is to hand")
	check(game.use_consumable(&"coal", 1), "using a lump of coal works")
	check(game.use_consumable(&"coal", 1), "using the second works")
	check(not game.use_consumable(&"coal", 1), "there is no third lump")
	check_eq(CraftItems.count(session.inventory, &"coal"), 0, "the coal left the inventory")
	check_eq(game.result.consumables.get(&"coal", 0), 2, "the result reports the extra coal")
	game.queue_free()


func test_fail_reports_reason_and_is_final() -> void:
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt")
	var game := CraftBench.open(STAND_IN.scene, ctx, self)
	var emitted := []
	game.finished.connect(func(r: CraftMinigameResult) -> void: emitted.append(r))
	game.fail(&"burned", "The charge burned.")
	game.complete(1.0)
	check_eq(emitted.size(), 1, "finished is emitted exactly once")
	check(game.result.failed, "the result is a failure")
	check_eq(game.result.fail_reason, &"burned", "the reason is kept")
	check_eq(game.result.fail_text, "The charge burned.", "the sentence is kept")
	game.queue_free()


func test_score_weights_can_be_overridden() -> void:
	var ctx := CraftBench.context(&"boughsteel_billets", &"cast")
	var game := CraftBench.open(STAND_IN.scene, ctx, self)
	game.set_score_weights(0.4, 0.6)
	game.complete(1.0, 0.5)
	check_near(CraftBench.judge(ctx.rules, game.result).score, 80.0, 0.001, "0.4 x 0.5 + 0.6 x 1.0 = 80")
	game.queue_free()


func test_operations_without_a_minigame_use_the_stand_in() -> void:
	check(CraftMinigames.find(&"an_operation_nobody_made") == CraftMinigames.stand_in(), "unknown operations fall back to the stand-in")
	CraftMinigames.force_stand_in = true
	check(CraftMinigames.find(&"smelt") == CraftMinigames.stand_in(), "the test switch forces the stand-in")
	CraftMinigames.force_stand_in = false
