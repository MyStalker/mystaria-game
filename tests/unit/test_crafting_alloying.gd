extends TestCase
## The alloying minigame (spec section 6; SMITHING_EXPANSION.md), played by scripted players
## through CraftBench. The checks every minigame owes are in features/crafting/MINIGAME_INTERFACE.md.

const DEF := preload("res://features/crafting/minigames/alloying/minigame.tres")
const TYPICAL_SEEDS := [1, 2, 3, 4, 5, 6, 7, 8]
const RECIPES := {&"boughsteel": &"boughsteel_billets", &"adamantite": &"adamantite_billets"}


func _open(alloy: StringName, options: Dictionary) -> AlloyingMinigame:
	var opts := {"seed": 7}
	opts.merge(options, true)
	var ctx := CraftBench.context(RECIPES[alloy], &"alloy", opts)
	return CraftBench.open(DEF.scene, ctx, self) as AlloyingMinigame


func _play(alloy: StringName, options: Dictionary, player: Callable) -> Dictionary:
	var game := _open(alloy, options)
	var result := CraftBench.play(game, player)
	var out := {"result": result, "verdict": CraftBench.judge(game.context.rules, result),
		"evenness": game.evenness_now, "ratio_error": game.ratio_error()}
	game.queue_free()
	return out


func _kit(grade: int, tier: StringName, extra: Dictionary = {}) -> Dictionary:
	var o := {"kit_grade": grade, "station_tier": tier}
	o.merge(extra, true)
	return o


func _typical_mean(alloy: StringName, options: Dictionary) -> float:
	var total := 0.0
	for s in TYPICAL_SEEDS:
		var opts := options.duplicate()
		opts["seed"] = s
		total += _play(alloy, opts, AlloyingBots.typical(s)).verdict.score
	return total / TYPICAL_SEEDS.size()


func test_alloying_is_registered_for_the_alloy_operation() -> void:
	var def := CraftMinigames.find(&"alloy")
	check(def != CraftMinigames.stand_in(), "alloy steps no longer use the stand-in")
	check_eq(def.operation, &"alloy", "registered for alloy")
	check(def.config is AlloyingConfig, "its settings come from alloying.tres")
	var game := _open(&"boughsteel", {})
	check(game is AlloyingMinigame, "the scene's root is the alloying minigame")
	check(game.cfg == def.config, "the minigame plays by the registered config")
	check(not game.guide_lines().is_empty(), "the Guide gets controls and targets")
	game.queue_free()


func test_each_alloy_mixes_its_own_ingredients() -> void:
	var b := _open(&"boughsteel", {})
	check_eq(b.mix.ingredients, [&"iron_ore", &"coal"] as Array[StringName], "Boughsteel is iron ore and coal (the carbon)")
	check_near(b.targets[0], 0.75, 0.0001, "three parts iron")
	check_near(b.targets[1], 0.25, 0.0001, "to one part coal")
	b.queue_free()
	var a := _open(&"adamantite", {})
	check_eq(a.mix.ingredients, [&"sintered_tungsten", &"iron_ore"] as Array[StringName], "Adamantite is sintered tungsten and iron ore")
	check_near(a.targets[0], 2.0 / 3.0, 0.0001, "two parts tungsten to one of iron (the configurable default)")
	a.queue_free()


func test_perfect_player_is_never_capped_by_grade() -> void:
	for tier: StringName in [&"high", &"low"]:
		for grade in [CraftGrade.S, CraftGrade.A, CraftGrade.B, CraftGrade.C]:
			var out := _play(&"boughsteel", _kit(grade, tier), AlloyingBots.perfect)
			var label := "kit %s, %s stations" % [CraftGrade.letter(grade), tier]
			check(not out.result.failed, "perfect play does not fail (%s): %s" % [label, out.result.fail_text])
			check(out.verdict.score >= 97.0, "perfect play scores about 100 (%s, got %.1f)" % [label, out.verdict.score])
			check_eq(out.verdict.grade, CraftGrade.S, "perfect play is an S (%s)" % label)


func test_perfect_adamantite_is_slower_but_still_an_s() -> void:
	var light := _play(&"boughsteel", _kit(CraftGrade.C, &"low"), AlloyingBots.perfect)
	var heavy := _play(&"adamantite", _kit(CraftGrade.C, &"low"), AlloyingBots.perfect)
	check(heavy.result.seconds > light.result.seconds + 1.0, "stirring the heavy charge takes longer (%.1f s vs %.1f s)" % [heavy.result.seconds, light.result.seconds])
	check(heavy.verdict.score >= 95.0, "perfect Adamantite alloying still scores about 100 (got %.1f)" % heavy.verdict.score)
	check_eq(heavy.verdict.grade, CraftGrade.S, "and is an S")


func test_typical_player_scores_clearly_lower_with_the_worst_kit() -> void:
	var best := _typical_mean(&"boughsteel", _kit(CraftGrade.S, &"high"))
	var worst := _typical_mean(&"boughsteel", _kit(CraftGrade.C, &"low"))
	check(best >= 85.0, "typical play with the S kit on High stations is a high A or better (mean %.1f)" % best)
	check(worst >= 55.0 and worst < 80.0, "typical play with the C kit on Low stations is around a B (mean %.1f)" % worst)
	check(best - worst >= 10.0, "the kit makes a clear difference (S/High %.1f vs C/Low %.1f)" % [best, worst])


func test_wrong_proportions_ruin_the_charge() -> void:
	var out := _play(&"boughsteel", _kit(CraftGrade.S, &"high"), AlloyingBots.one_sided)
	check(out.result.failed, "only iron ore is not Boughsteel")
	check_eq(out.result.fail_reason, &"wrong_ratio", "the charge will not take")


func test_an_unstirred_charge_is_ruined() -> void:
	var out := _play(&"boughsteel", _kit(CraftGrade.S, &"high"), AlloyingBots.no_stir)
	check(out.ratio_error < 0.01, "the proportions were right (error %.3f)" % out.ratio_error)
	check(out.result.failed, "but it was never mixed")
	check_eq(out.result.fail_reason, &"unmixed", "poured in streaks")


func test_doing_nothing_times_out() -> void:
	var out := _play(&"boughsteel", _kit(CraftGrade.S, &"high"), AlloyingBots.idle)
	check(out.result.failed and out.result.fail_reason == &"timeout", "an empty crucible times out")


func test_tipping_out_too_little_is_refused() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	game.start_pour(0)
	for i in 30:
		game.advance(1.0 / 60.0)
	game.stop_pour()
	check(not game.finish(), "a few handfuls cannot be tipped out")
	check(game.running, "the step goes on")
	check(game.message.contains("fill"), "the player is told to fill it to the line")
	game.queue_free()


func test_both_proportions_and_evenness_count() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	# Load exactly, settle, and read the precision before and after stirring.
	CraftBench.play(game, func(g: AlloyingMinigame, dt: float) -> void:
		var plan := PackedFloat32Array([g.target_cells(0), g.target_cells(1)])
		if not AlloyingBots._load(g, plan, dt):
			g.set_paused(true), 1.0 / 60.0, 20.0)
	check_near(game.ratio_quality(), 1.0, 0.0001, "exact proportions are full marks for that part")
	check(game.mix_quality() < 0.05, "an unstirred charge earns nothing for evenness (%.2f)" % game.mix_quality())
	check(game.precision_now() < 0.6, "so precision is about half (%.2f)" % game.precision_now())
	game.queue_free()


func test_stirring_never_changes_what_was_loaded() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	var before := PackedFloat32Array()
	CraftBench.play(game, func(g: AlloyingMinigame, dt: float) -> void:
		if g.stir_distance > 0.0 and g.evenness_now > 0.8:
			g.set_paused(true)
			return
		AlloyingBots.perfect(g, dt), 1.0 / 60.0, 60.0)
	check(game.stir_distance > 0.0, "the paddle stirred")
	var totals := game.bed.totals()
	check_near(totals[0] + totals[1], float(game.bed.filled()), 0.0001, "every cell is counted once")
	var mean := game.bed.cell_mean()
	check_near(mean[0], game.bed.settled_shares()[0], 0.02, "the blend in the cells still matches what was poured (%.3f vs %.3f)" % [mean[0], game.bed.settled_shares()[0]])
	game.queue_free()


func test_speed_slider_does_not_change_the_score() -> void:
	var scores := []
	var seconds := []
	for speed in [1.0, 0.5]:
		var out := _play(&"boughsteel", _kit(CraftGrade.C, &"low", {"speed": speed, "seed": 3}), AlloyingBots.perfect)
		scores.append(out.verdict.score)
		seconds.append(out.result.seconds)
	check_near(scores[1], scores[0], 1.0, "perfect play scores the same at 50% speed")
	check_near(seconds[1], seconds[0], 1.0, "and takes the same minigame time (%.2f vs %.2f)" % [seconds[1], seconds[0]])
	var typical := []
	for speed in [1.0, 0.5]:
		typical.append(_play(&"boughsteel", _kit(CraftGrade.C, &"low", {"speed": speed, "seed": 3}), AlloyingBots.typical(3)).verdict.score)
	check_near(typical[1], typical[0], 3.0, "typical play scores about the same at 50% speed")


func test_heavy_charge_drags_the_paddle() -> void:
	var light := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	var heavy := _open(&"adamantite", _kit(CraftGrade.S, &"high"))
	check_near(heavy.paddle_max_speed(), light.paddle_max_speed() * 0.5, 0.001, "the paddle moves at half speed through Adamantite")
	var reach := {}
	for g: AlloyingMinigame in [light, heavy]:
		g.set_hand(Vector2(2, 5))
		g.start_stir()
		g.set_hand(Vector2(40, 5))
		g.advance(0.05)
		reach[g] = g.paddle_vel.length()
	check(reach[heavy] < reach[light] * 0.6, "and gets going more slowly (%.1f vs %.1f cells/s after 0.05 s)" % [reach[heavy], reach[light]])
	check(heavy.handling.mass > light.handling.mass, "the mass comes from materials.tres, not from this minigame")
	light.queue_free()
	heavy.queue_free()


func test_config_changes_behaviour_without_code() -> void:
	var cfg: AlloyingConfig = DEF.config.duplicate(true)
	cfg.mix_for(&"boughsteel").parts = PackedFloat32Array([1, 1])
	cfg.fill_rows = 10
	var game := _open(&"boughsteel", {"config": cfg})
	check_near(game.targets[0], 0.5, 0.0001, "the target proportions come from the config")
	check_eq(game.target_cells(0), 240, "and so does the size of the charge")
	game.queue_free()
	var out := _play(&"boughsteel", {"config": cfg}, AlloyingBots.perfect)
	check(not out.result.failed and out.verdict.grade == CraftGrade.S, "a perfect player follows the new recipe")
	var strict: AlloyingConfig = DEF.config.duplicate(true)
	strict.fail_evenness = 0.99
	out = _play(&"boughsteel", _kit(CraftGrade.S, &"high", {"config": strict}), AlloyingBots.perfect)
	check(out.result.failed and out.result.fail_reason == &"unmixed", "a stricter evenness limit fails what used to pass")


func test_putting_the_charge_down_keeps_it() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	CraftBench.play(game, func(g: AlloyingMinigame, dt: float) -> void:
		if g.stir_distance > 0.0 and g.evenness_now > 0.5:
			g.put_down()
			return
		AlloyingBots.perfect(g, dt), 1.0 / 60.0, 60.0)
	var r := game.result
	check(r.suspended, "the charge is put down as unfinished work")
	check_eq(r.stage, "Mixing", "labelled as mixing")
	var filled := game.bed.filled()
	var even := game.evenness_now
	game.queue_free()
	var ctx := CraftBench.context(&"boughsteel_billets", &"alloy", _kit(CraftGrade.S, &"high"))
	ctx.workpiece = CraftWorkpiece.new()
	ctx.workpiece.state = r.state
	ctx.workpiece.seconds = r.seconds
	var again := CraftBench.open(DEF.scene, ctx, self) as AlloyingMinigame
	check_eq(again.bed.filled(), filled, "the powder is all still there")
	check_near(again.evenness_now, even, 0.0001, "mixed as far as it was")
	check_near(again.elapsed(), r.seconds, 0.0001, "the time already spent still counts")
	var done := CraftBench.play(again, AlloyingBots.perfect)
	check(not done.failed, "and it can be finished")
	again.queue_free()


func test_real_run_alloy_grade_reaches_the_billets() -> void:
	var s := CraftSession.standalone({"rules": CraftRules.load_default(true)})
	CraftItems.add(s.inventory, &"iron_ore", 6)
	CraftItems.add(s.inventory, &"coal", 3)
	var run := s.start_run(&"boughsteel_billets")
	check_eq(run.current().step.id, &"alloy", "from raw ore the run starts with alloying")
	var ctx := run.begin_manual()
	check(ctx != null, "the step begins: %s" % run.last_error)
	var game := CraftBench.open(CraftMinigames.find(&"alloy").scene, ctx, self) as AlloyingMinigame
	check(game != null, "the alloy step opens this minigame")
	var result := CraftBench.play(game, AlloyingBots.perfect)
	game.queue_free()
	var review := run.finish_manual(result)
	check(review != null and review.passed(), "perfect alloying passes")
	check_eq(review.grade, CraftGrade.S, "as an S")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_alloy_charge", CraftGrade.S), 1, "leaving an S alloy charge for the furnace")
