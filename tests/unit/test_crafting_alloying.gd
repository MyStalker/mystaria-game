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
	game.start_pour(0, 0)
	for i in 30:
		game.advance(1.0 / 60.0)
	game.stop_pour()
	game.start_tip(0)
	for i in 30:
		game.advance(1.0 / 60.0)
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


# --- The bench: two measuring cups and the mixing bin (Stalker's playtest, Dec 15) -------------

## Lays the bench out at a known size (the scene root is anchored full rect).
func _size(game: AlloyingMinigame) -> void:
	game.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	game.size = Vector2(1600, 800)


func _advance(game: AlloyingMinigame, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		game.advance(1.0 / 60.0)
		t += 1.0 / 60.0


## Scoops `cells` (about) of ingredient `kind` into `cup`.
func _measure(game: AlloyingMinigame, kind: int, cup: int, cells: int) -> void:
	check(game.start_pour(kind, cup), "scooping %s into cup %d starts" % [game.mix.label(kind), cup + 1])
	while game.cup_cells[cup] < cells and game.pouring >= 0:
		game.advance(1.0 / 60.0)
	game.stop_pour()


## Tips `cup` into the bin until it is empty and lets the grains land.
func _tip_all(game: AlloyingMinigame, cup: int) -> void:
	game.start_tip(cup)
	while game.tipping >= 0:
		game.advance(1.0 / 60.0)
	_advance(game, game.cfg.fall_seconds + 0.1)


func test_the_bench_has_two_measuring_cups_and_the_mixing_bin() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	check_eq(game.cup_kind.size(), 2, "two measuring cups")
	check(not game.crucible_rect().intersects(game.cup_rect(0)) and not game.crucible_rect().intersects(game.cup_rect(1)), "they stand apart from the mixing bin")
	_measure(game, 0, 0, 100)
	check_eq(game.bed.filled() + game.bed.falling.size(), 0, "scooping goes into the cup, not the bin")
	check_near(game.cup_grams(0), game.cup_cells[0] * game.cfg.grams_per_cell, 0.001, "the scale weighs the cup")
	check(game.cup_cells[0] >= 100, "the cup holds what was scooped (%d cells)" % game.cup_cells[0])
	check(game.grams_text(game.cup_cells[0]).ends_with(" g"), "and reads in grams (%s)" % game.grams_text(game.cup_cells[0]))
	var before := game.cup_cells[0]
	_tip_all(game, 0)
	check_eq(game.cup_cells[0], 0, "tipping empties the cup")
	check_eq(game.cup_kind[0], -1, "and frees it for another ingredient")
	check_near(game.cells_of(0), float(before), 0.5, "everything in the cup went into the bin")
	game.queue_free()


func test_a_cup_refuses_a_second_ingredient() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_measure(game, 0, 0, 60)
	var iron := game.cup_cells[0]
	check(not game.start_pour(1, 0), "coal cannot go into the cup holding iron ore")
	check_eq(game.pouring, -1, "nothing pours")
	check(game.message.contains("Cup 1 holds iron ore"), "the player is told why: %s" % game.message)
	_advance(game, 0.3)
	check_eq(game.cup_cells[0], iron, "the cup still holds only its iron ore")
	check_eq(game.cup_kind[0], 0, "of one kind")
	check(game.start_pour(1, 1), "the other cup takes the coal")
	game.queue_free()


func test_a_cup_can_be_dumped_or_scooped_back_into_its_supply() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_measure(game, 0, 0, 100)
	var full := game.cup_cells[0]
	var scooped := game.scoop_back(0)
	check_eq(scooped, game.cfg.scoop_cells, "right click scoops a little back out")
	check_eq(game.cup_cells[0], full - scooped, "and the scale reads less")
	check_eq(game.dump_cup(0), full - scooped, "dumping pours the rest back")
	check_eq(game.cup_cells[0], 0, "the cup is empty")
	check_eq(game.cup_kind[0], -1, "and can take any ingredient")
	check(game.start_pour(1, 0), "such as coal")
	game.queue_free()
	# Right click on the cup, through the mouse.
	var g2 := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_size(g2)
	_measure(g2, 1, 1, 40)
	var had := g2.cup_cells[1]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = g2.cup_rect(1).get_center()
	g2._gui_input(click)
	check_eq(g2.cup_cells[1], had - g2.cfg.scoop_cells, "a right click on the cup scoops from it")
	g2.queue_free()


func test_the_mouse_drags_from_a_supply_into_a_cup_and_a_cup_onto_the_bin() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_size(game)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = game.supply_rect(0).get_center()
	game._gui_input(press)
	check_eq(game.pouring, -1, "holding on the supply alone pours nothing")
	var move := InputEventMouseMotion.new()
	move.position = game.cup_rect(0).get_center()
	game._gui_input(move)
	check_eq(game.pouring, 0, "dragged onto cup 1, the iron ore scoops in")
	check_eq(game.pour_cup, 0, "into that cup")
	_advance(game, 0.5)
	move = InputEventMouseMotion.new()
	move.position = game.crucible_rect().get_center()
	game._gui_input(move)
	check_eq(game.pouring, -1, "over the bin a supply pours nothing: it is measured in a cup first")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = move.position
	game._gui_input(release)
	var in_cup := game.cup_cells[0]
	check(in_cup > 0, "the cup has iron ore in it")
	press = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = game.cup_rect(0).get_center()
	game._gui_input(press)
	move = InputEventMouseMotion.new()
	move.position = game.crucible_rect().get_center()
	game._gui_input(move)
	check_eq(game.tipping, 0, "the cup dragged onto the bin tips in")
	_advance(game, 1.5)
	check_eq(game.cup_cells[0], 0, "until it is empty")
	check_near(game.cells_of(0), float(in_cup), 0.5, "all of it in the bin")
	game.queue_free()


func test_the_bin_returns_to_its_supply_only_while_it_holds_one_ingredient() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_measure(game, 0, 0, 200)
	_tip_all(game, 0)
	check(game.bin_return_option().ok, "a bin of iron ore alone can go back")
	check(game.return_bin(), "and does")
	check_eq(game.bed.filled() + game.bed.falling.size(), 0, "the bin is empty")
	check_eq(game.bed.totals()[0], 0.0, "nothing is counted in it")
	# A crumb of coal in the iron: it cannot go back.
	_measure(game, 0, 0, 200)
	_tip_all(game, 0)
	_measure(game, 1, 1, 1)
	_tip_all(game, 1)
	check(game.cells_of(1) >= 1.0, "a crumb of coal went in")
	var filled := game.bed.filled()
	var option := game.bin_return_option()
	check(not option.ok and not option.transmute, "mixed powder cannot go back to the supplies")
	check(not game.return_bin(), "the return is refused")
	check(game.message.contains("mixed"), "with a clear message: %s" % game.message)
	check_eq(game.bed.filled(), filled, "and the bin keeps its charge")
	game.queue_free()


func test_transmutation_separates_a_mixed_bin_for_mana() -> void:
	var progress := CraftProgress.new()
	progress.learn_transmutation(&"alloy")
	var opts := _kit(CraftGrade.S, &"high", {"progress": progress})
	var ctx := CraftBench.context(RECIPES[&"boughsteel"], &"alloy", opts)
	ctx.practice = false
	check(ctx.transmutation_known, "the context says transmutation is learned")
	var game := CraftBench.open(DEF.scene, ctx, self) as AlloyingMinigame
	_measure(game, 0, 0, 200)
	_tip_all(game, 0)
	_measure(game, 1, 1, 10)
	_tip_all(game, 1)
	var option := game.bin_return_option()
	check(option.ok and option.transmute, "a mixed bin can be transmuted apart")
	check_near(option.mana, 3.0, 0.001, "for the step's transmutation cost (1 work unit x 3 mana)")
	var mana_before: float = ctx.stamina.vitals.mana()
	check(game.return_bin(), "it goes back")
	check_eq(game.bed.filled() + game.bed.falling.size(), 0, "the bin is empty again")
	check_near(ctx.stamina.vitals.mana(), mana_before - 3.0, 0.001, "real mana was paid")
	check_near(game.result.mana_spent, 3.0, 0.001, "and recorded")
	check(game.guide_lines().any(func(l: String) -> bool: return l.contains("transmute")), "the Guide mentions it")
	game.queue_free()
	var plain := CraftBench.context(RECIPES[&"boughsteel"], &"alloy", _kit(CraftGrade.S, &"high"))
	check(not plain.transmutation_known, "without it, the context says so")


func test_ratio_bars_no_longer_show_the_target() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	check(not game.show_ratio_target, "the target marker and band are off")
	CraftBench.play(game, func(g: AlloyingMinigame, dt: float) -> void:
		var plan := PackedFloat32Array([g.target_cells(0), g.target_cells(1)])
		if not AlloyingBots._load(g, plan, dt):
			g.set_paused(true), 1.0 / 60.0, 20.0)
	for k in game.mix.kinds():
		var label := game.ratio_bar_label(k)
		check(not label.to_lower().contains("target"), "bar %d's label names no target: %s" % [k, label])
	check(label_has_share(game, 0), "the bars still show what is in the bin")
	for line in game.guide_lines():
		check(not line.contains("75%") and not line.contains("25%"), "the Guide does not give the proportions away: %s" % line)
	check(not game.message.contains("75") and not game.message.contains("target"), "nor does the hint line")
	check_near(game.ratio_quality(), 1.0, 0.0001, "scoring still uses the recipe's proportions")
	game.queue_free()


func label_has_share(game: AlloyingMinigame, k: int) -> bool:
	return game.ratio_bar_label(k).contains("%d%%" % roundi(game.bed.settled_shares()[k] * 100.0))


func test_the_recipe_book_lists_every_alloy_and_tier_with_blanks_where_undecided() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	var entries := game.book_entries()
	check_eq(entries.size(), game.cfg.mixes.size(), "one page for every alloy in alloying.tres")
	var names := entries.map(func(e: Dictionary) -> StringName: return e.alloy)
	check(names.has(&"boughsteel") and names.has(&"adamantite"), "Boughsteel and Adamantite are both in it")
	for e: Dictionary in entries:
		check_eq(e.rows.size(), game.cfg.book_quality_tiers, "%s lists Quality I to %d" % [e.name, game.cfg.book_quality_tiers])
		check_eq(e.grades, CraftGrade.ITEM_GRADES, "%s has a column for every grade letter (C, B, A, S)" % e.name)
		for row: Dictionary in e.rows:
			check_eq(row.cells.size(), CraftGrade.ITEM_GRADES.size(), "%s %s: one cell per grade" % [e.name, row.label])
	var b: Dictionary = entries[names.find(&"boughsteel")]
	check_eq(b.rows[0].label, "Quality I", "the first tier is Quality I")
	check(not b.rows[0].blank, "Boughsteel Quality I is decided")
	check_eq(b.rows[0].cells[0], "75 : 25", "three parts iron ore to one of coal, from the config")
	check_eq(b.ingredients, PackedStringArray(["Iron ore", "Coal"]), "in the order of its ingredients")
	var a: Dictionary = entries[names.find(&"adamantite")]
	check_eq(a.rows[0].cells[3], "67 : 33", "Adamantite Quality I, grade S: two parts tungsten to one of iron")
	for e: Dictionary in entries:
		for q in range(1, e.rows.size()):
			var row: Dictionary = e.rows[q]
			check(row.blank, "%s %s is not decided: left blank" % [e.name, row.label])
			for cell in row.cells:
				check_eq(cell, AlloyingMinigame.BLANK, "a blank placeholder, not a made-up number")
	# A tier the config does define shows up without code.
	var cfg: AlloyingConfig = DEF.config.duplicate(true)
	cfg.mix_for(&"boughsteel").quality_parts = [PackedFloat32Array(), PackedFloat32Array([4, 1])] as Array[PackedFloat32Array]
	var g2 := _open(&"boughsteel", {"config": cfg})
	var b2: Dictionary = g2.book_entries()[0]
	check_eq(b2.rows[1].cells[2], "80 : 20", "Quality II comes from the config once it is decided")
	check_eq(b2.rows[0].cells[2], "75 : 25", "an empty Quality I entry falls back to the scored proportions")
	game.queue_free()
	g2.queue_free()


func test_the_book_opens_with_a_click_and_closes_with_a_click_or_escape() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_size(game)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = game.book_rect().get_center()
	game._gui_input(click)
	check(game.book_open, "a click on the book opens it")
	var again := InputEventMouseButton.new()
	again.button_index = MOUSE_BUTTON_LEFT
	again.pressed = true
	again.position = Vector2(400, 300)
	game._gui_input(again)
	check(not game.book_open, "a click closes it")
	game.open_book()
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	game._input(esc)
	check(not game.book_open, "Escape closes it")
	game.queue_free()


func test_putting_down_keeps_what_is_in_the_cups() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_measure(game, 0, 0, 120)
	_measure(game, 1, 1, 40)
	var cups := [game.cup_cells[0], game.cup_cells[1]]
	game.put_down()
	var r := game.result
	game.queue_free()
	var ctx := CraftBench.context(&"boughsteel_billets", &"alloy", _kit(CraftGrade.S, &"high"))
	ctx.workpiece = CraftWorkpiece.new()
	ctx.workpiece.state = r.state
	ctx.workpiece.seconds = r.seconds
	var again := CraftBench.open(DEF.scene, ctx, self) as AlloyingMinigame
	check_eq([again.cup_cells[0], again.cup_cells[1]], cups, "the cups are as they were left")
	check_eq([again.cup_kind[0], again.cup_kind[1]], [0, 1], "each with its own ingredient")
	again.queue_free()
