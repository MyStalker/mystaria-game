extends TestCase
## The smelting minigame (BLACKSMITHING_DESIGN.md sections 9.1 and 17), played by scripted players
## through CraftBench. The checks every minigame owes are in features/crafting/MINIGAME_INTERFACE.md.

const DEF := preload("res://features/crafting/minigames/smelting/minigame.tres")
const TYPICAL_SEEDS := [1, 2, 3, 4, 5, 6, 7, 8]


func _open(options: Dictionary) -> SmeltingMinigame:
	var opts := {"seed": 7}
	opts.merge(options, true)
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", opts)
	return CraftBench.open(DEF.scene, ctx, self) as SmeltingMinigame


func _play(options: Dictionary, player: Callable) -> Dictionary:
	var game := _open(options)
	var result := CraftBench.play(game, player)
	var out := {"result": result, "verdict": CraftBench.judge(game.context.rules, result),
		"lumps": game.lumps_added, "pumps": game.pumps}
	game.queue_free()
	return out


func _kit(grade: int, tier: StringName, extra: Dictionary = {}) -> Dictionary:
	var o := {"kit_grade": grade, "station_tier": tier}
	o.merge(extra, true)
	return o


func _typical_mean(options: Dictionary) -> float:
	var total := 0.0
	for s in TYPICAL_SEEDS:
		var opts := options.duplicate()
		opts["seed"] = s
		total += _play(opts, SmeltingBots.typical(s)).verdict.score
	return total / TYPICAL_SEEDS.size()


func test_smelting_is_registered_for_the_smelt_operation() -> void:
	var def := CraftMinigames.find(&"smelt")
	check(def != CraftMinigames.stand_in(), "smelt steps no longer use the stand-in")
	check_eq(def.operation, &"smelt", "registered for smelt")
	check(def.config is SmeltingConfig, "its settings come from smelting.tres")
	var game := _open({})
	check(game is SmeltingMinigame, "the scene's root is the smelting minigame")
	check(game.cfg == def.config, "the minigame plays by the registered config")
	check(not game.guide_lines().is_empty(), "the Guide gets controls and bands")
	game.queue_free()


func test_perfect_player_is_never_capped_by_grade() -> void:
	for tier: StringName in [&"high", &"low"]:
		for grade in [CraftGrade.S, CraftGrade.A, CraftGrade.B, CraftGrade.C]:
			var out := _play(_kit(grade, tier), SmeltingBots.perfect)
			var label := "kit %s, %s stations" % [CraftGrade.letter(grade), tier]
			check(not out.result.failed, "perfect play does not fail (%s): %s" % [label, out.result.fail_text])
			check(out.verdict.score >= 95.0, "perfect play scores about 100 (%s, got %.1f)" % [label, out.verdict.score])
			check_eq(out.verdict.grade, CraftGrade.S, "perfect play is an S (%s)" % label)
	var best := _play(_kit(CraftGrade.S, &"high"), SmeltingBots.perfect)
	check(best.verdict.score >= 97.0, "perfect play with the S kit on High stations scores at least 97 (got %.1f)" % best.verdict.score)


func test_typical_player_scores_clearly_lower_with_the_worst_kit() -> void:
	var best := _typical_mean(_kit(CraftGrade.S, &"high"))
	var worst := _typical_mean(_kit(CraftGrade.C, &"low"))
	check(best >= 85.0, "typical play with the S kit on High stations is a high A or better (mean %.1f)" % best)
	check(worst >= 55.0 and worst < 80.0, "typical play with the C kit on Low stations is around a B (mean %.1f)" % worst)
	check(best - worst >= 10.0, "the kit makes a clear difference (S/High %.1f vs C/Low %.1f)" % [best, worst])


func test_overheating_burns_the_charge() -> void:
	var out := _play(_kit(CraftGrade.C, &"low"), SmeltingBots.burner)
	check(out.result.failed, "pumping without stopping fails")
	check_eq(out.result.fail_reason, &"burned", "the charge burns")
	check_eq(out.verdict.grade, CraftGrade.F, "a burned charge is an F")
	check(out.result.fail_text != "", "the review card gets a plain sentence")


func test_fire_dies_without_more_coal() -> void:
	for tier: StringName in [&"high", &"low"]:
		var out := _play(_kit(CraftGrade.C, tier), SmeltingBots.coal_forgetter)
		check(out.result.failed, "never adding coal fails (%s)" % tier)
		check_eq(out.result.fail_reason, &"fire_out", "the fire goes out (%s)" % tier)


func test_never_reaching_the_band_times_out() -> void:
	var out := _play(_kit(CraftGrade.S, &"high"), SmeltingBots.dawdler)
	check(out.result.failed, "staying below the band fails")
	check_eq(out.result.fail_reason, &"timeout", "it times out")
	check_near(out.result.seconds, 90.0, 0.1, "after three par times")


func test_running_out_of_coal_in_the_pack_kills_the_fire() -> void:
	var session := CraftSession.standalone(_kit(CraftGrade.S, &"high"))
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"session": session, "seed": 7})
	ctx.practice = false
	var game := CraftBench.open(DEF.scene, ctx, self) as SmeltingMinigame
	check(not game.add_coal(), "with no coal to hand a lump cannot be added")
	check(game.message.contains("No coal"), "the player is told why")
	var result := CraftBench.play(game, SmeltingBots.perfect)
	check(result.failed and result.fail_reason == &"fire_out", "so the fire dies")
	game.queue_free()


func test_speed_slider_does_not_change_the_score() -> void:
	for player_name in ["perfect", "typical"]:
		var scores := []
		var seconds := []
		for speed in [1.0, 0.5]:
			var player: Callable = SmeltingBots.perfect if player_name == "perfect" else SmeltingBots.typical(3)
			var out := _play(_kit(CraftGrade.C, &"low", {"speed": speed, "seed": 3}), player)
			scores.append(out.verdict.score)
			seconds.append(out.result.seconds)
		check_near(scores[1], scores[0], 1.5, "%s play scores the same at 50%% speed" % player_name)
		check_near(seconds[1], seconds[0], 1.0, "%s play takes the same minigame time at 50%% speed" % player_name)


func test_grade_only_changes_difficulty() -> void:
	var best := _open(_kit(CraftGrade.S, &"high"))
	var worst := _open(_kit(CraftGrade.C, &"low"))
	check_near(best.pump_heat, 40.0, 0.01, "S bellows add 40 degrees a pump")
	check_near(worst.pump_heat, 28.0, 0.01, "C / Low bellows add 28")
	check_near(best.ideal_half, 30.0, 0.01, "the ideal zone is 30 either side at High")
	check_near(worst.ideal_half, 21.0, 0.01, "and 21 at Low")
	check_near(best.draught_amplitude, 0.0, 0.001, "no draught at High")
	check_near(worst.draught_amplitude, 12.0, 0.001, "a 12 degree draught at Low")
	check(worst.heat_arrival > best.heat_arrival, "worse bellows deliver their heat later")
	check_near(best.shovel_swing, 0.0, 0.001, "the S shovel does not swing")
	check(worst.scoop_amount < best.scoop_amount, "a C shovel clears less per scoop")
	check_eq(worst.melt_seconds, best.melt_seconds, "the work to do never changes with grade")
	check_eq(worst.context.par_seconds, best.context.par_seconds, "nor does par")
	best.queue_free()
	worst.queue_free()


func test_every_sway_is_visible_and_truthful() -> void:
	var game := _open(_kit(CraftGrade.C, &"low"))
	var pushes := []
	var offsets := []
	for i in 240:
		game.advance(1.0 / 60.0)
		pushes.append(game.draught_push)
		offsets.append(game.shovel_offset())
	check(pushes.max() > 1.0 and pushes.min() < -1.0, "the draught swings both ways, shown by the needle and arrow")
	check(offsets.max() > 0.5 and offsets.min() < -0.5, "the C shovel swings across the ash door, drawn on it")
	# The hollow marker (forecast) tells the truth about heat on its way.
	for i in 4:
		game.pump()
		for k in 21:
			game.advance(1.0 / 60.0)
	var predicted := game.forecast(game.heat_arrival)
	var start := game.elapsed()
	while game.elapsed() < start + game.heat_arrival - 0.0001:
		game.advance(1.0 / 60.0)
	check_near(game.temperature, predicted, 1.0, "the hollow marker shows where the heat really goes")
	game.queue_free()
	var calm := _open(_kit(CraftGrade.S, &"high"))
	for i in 120:
		calm.advance(1.0 / 60.0)
		check(absf(calm.draught_push) < 0.001 and calm.shovel_offset() == 0.0, "no sway at all with the best kit")
	calm.queue_free()


func test_actions() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	var t0 := game.temperature
	for i in 10:
		game.pump()
	check_eq(game.pumps, 1, "mashing Space during a stroke starts only one pump")
	check(game.pump_queued, "and remembers one more")
	for i in 60:
		game.advance(1.0 / 60.0)
	check_eq(game.pumps, 2, "the remembered press pumps when the stroke ends")
	check(game.temperature > t0 + 40.0, "two pumps heat the furnace")
	var fuel := game.fuel
	check(game.add_coal(), "a lump fits in the bed")
	check_near(game.fuel, fuel + 1.0, 0.001, "adding coal fills the bed")
	check(not game.add_coal(), "the bed is full")
	game.ash = 3.0
	check(game.scoop_ash(), "ash can be shovelled")
	check_near(game.ash, 2.0, 0.001, "the S shovel clears a whole unit with no spill")
	check(not game.scoop_ash(), "one scoop at a time")
	game.set_paused(true)
	check(not game.pump(), "nothing happens while the Guide is open")
	game.queue_free()


func test_costs_are_paid_and_recorded() -> void:
	var session := CraftSession.standalone(_kit(CraftGrade.C, &"low", {"max_mana": 100.0}))
	CraftItems.add(session.inventory, &"coal", 5)
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"session": session, "seed": 7})
	ctx.practice = false
	var game := CraftBench.open(DEF.scene, ctx, self) as SmeltingMinigame
	var result := CraftBench.play(game, SmeltingBots.perfect)
	check(not result.failed, "a real run with coal in the pack completes")
	check(game.lumps_added >= 1, "a normal run needs at least one extra lump")
	check_eq(result.consumables.get(&"coal", 0), game.lumps_added, "every added lump is recorded")
	check_eq(CraftItems.count(session.inventory, &"coal"), 5 - game.lumps_added, "and taken from the pack")
	check(result.stamina_spent > 0.0, "pumps, lumps and scoops cost working stamina")
	check(result.mana_spent <= 10.0, "par-pace play with the worst kit costs little or no mana (%.1f)" % result.mana_spent)
	check(not result.notes.is_empty(), "the review gets notes")
	game.queue_free()


func test_config_changes_behaviour_without_code() -> void:
	var cfg: SmeltingConfig = DEF.config.duplicate()
	cfg.heat_per_pump = 80.0
	cfg.melt_seconds_per_billet = 15.0
	cfg.burn_seconds_to_fail = 1.0
	var game := _open(_kit(CraftGrade.S, &"high", {"config": cfg}))
	check_near(game.pump_heat, 80.0, 0.01, "heat per pump comes from the config")
	check_near(game.melt_seconds, 30.0, 0.01, "melt time comes from the config")
	game.queue_free()
	var slow := _play(_kit(CraftGrade.S, &"high", {"config": cfg}), SmeltingBots.perfect)
	var normal := _play(_kit(CraftGrade.S, &"high"), SmeltingBots.perfect)
	check(slow.result.seconds > normal.result.seconds + 5.0, "a longer melt takes longer to play")
	var quick_burn := _play(_kit(CraftGrade.S, &"high", {"config": cfg}), SmeltingBots.burner)
	var normal_burn := _play(_kit(CraftGrade.S, &"high"), SmeltingBots.burner)
	check(quick_burn.result.seconds < normal_burn.result.seconds, "the burn limit comes from the config")


func test_bench_opens_the_smelting_minigame() -> void:
	var bench: Node = load("res://features/crafting/bench/minigame_bench.tscn").instantiate()
	add_child(bench)
	await get_tree().process_frame
	check(bench._game is SmeltingMinigame, "with no arguments the bench plays smelting, the first real minigame")
	bench.queue_free()
	await get_tree().process_frame
