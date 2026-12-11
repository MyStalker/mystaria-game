extends TestCase
## The quenching minigame (BLACKSMITHING_DESIGN.md section 9.4), driven by scripted players
## through CraftBench. Covers the checks every minigame owes (design section 17).

const DEF := preload("res://features/crafting/minigames/quenching/minigame.tres")
const SEEDS := 10


func _context(kit: int, tier: StringName, options: Dictionary = {}) -> CraftMinigameContext:
	var o := {"kit_grade": kit, "station_tier": tier, "seed": 7}
	o.merge(options, true)
	return CraftBench.context(&"boughsteel_pickaxe", &"quench", o)


func _play(ctx: CraftMinigameContext, bot: Object) -> Dictionary:
	var game := CraftBench.open(DEF.scene, ctx, self) as QuenchingMinigame
	var result := CraftBench.play(game, bot.play)
	var verdict := CraftBench.judge(ctx.rules, result)
	var out := {"result": result, "score": verdict.score, "grade": verdict.grade, "hardness": game.hardness, "stress": game.stress, "game_oil_left": game.oil_left}
	game.queue_free()
	return out


func _score(kit: int, tier: StringName, bot: Object, options: Dictionary = {}) -> Dictionary:
	return _play(_context(kit, tier, options), bot)


func _typical_average(kit: int, tier: StringName, medium: StringName = &"") -> float:
	var total := 0.0
	for s in SEEDS:
		total += _score(kit, tier, QuenchingBots.Typical.new(s + 1, medium)).score
	return total / SEEDS


func test_registered_for_the_quench_operation() -> void:
	var def := CraftMinigames.find(&"quench")
	check_eq(def.resource_path, DEF.resource_path, "quench steps use this minigame instead of the stand-in")
	check(def.config is QuenchingConfig, "its settings come from quenching.tres")
	check(_context(CraftGrade.C, &"low").config is QuenchingConfig, "the context hands the settings over")
	check(CraftBench.context(&"boughsteel_chisel", &"quench").config is QuenchingConfig, "the chisel's quench step uses it too")


func test_perfect_player_scores_about_100_with_any_kit() -> void:
	for combo in [[CraftGrade.S, &"high"], [CraftGrade.C, &"low"], [CraftGrade.C, &"high"], [CraftGrade.S, &"low"]]:
		var out := _score(combo[0], combo[1], QuenchingBots.Perfect.new())
		var label := "kit %s, %s stations" % [CraftGrade.letter(combo[0]), combo[1]]
		check(not out.result.failed, label + ": no failure")
		check(out.score >= 97.0, label + ": perfect play scores about 100 (got %.1f)" % out.score)
		check_eq(out.grade, CraftGrade.S, label + ": grade is never capped by tools or stations")


func test_typical_player_scores_clearly_lower_with_the_c_kit() -> void:
	var best := _typical_average(CraftGrade.S, &"high")
	var worst := _typical_average(CraftGrade.C, &"low")
	check(best >= 85.0, "typical player with the S kit on High stations: a high A or better (avg %.1f)" % best)
	check(worst >= 55.0 and worst < 75.0, "typical player with the C kit on Low stations: a B (avg %.1f)" % worst)
	check(best - worst >= 15.0, "the C kit is clearly harder (%.1f against %.1f)" % [best, worst])


func test_water_is_allowed_but_plays_worse_for_boughsteel() -> void:
	var oil := _typical_average(CraftGrade.S, &"high")
	var water := _typical_average(CraftGrade.S, &"high", &"water")
	check(water < oil - 10.0, "a typical player does clearly worse in water (%.1f against %.1f in oil)" % [water, oil])
	var perfect_water := _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new(&"water"))
	check(not perfect_water.result.failed, "water is a legal choice")
	check(perfect_water.score < _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new()).score, "even perfect play scores less in water than in oil")


func test_every_listed_failure_is_an_f() -> void:
	var routes := {
		&"crack": &"cracked",      # stress gauge fills
		&"early": &"too_soft",     # lifted out below the acceptable range
		&"late": &"too_hard",      # lifted out above it
		&"air": &"too_soft",       # air never gets Boughsteel into the band
		&"cold": &"too_soft",      # went in below 800 degrees
		&"idle": &"timeout",       # never finished
	}
	for mistake: StringName in routes:
		var out := _score(CraftGrade.S, &"high", QuenchingBots.Bad.new(mistake))
		check(out.result.failed, "%s: the step fails" % mistake)
		check_eq(out.result.fail_reason, routes[mistake], "%s: the reason" % mistake)
		check_eq(out.grade, CraftGrade.F, "%s: an F" % mistake)
		check(out.result.fail_text != "", "%s: a plain sentence for the review card" % mistake)
	var cold := _score(CraftGrade.S, &"high", QuenchingBots.Bad.new(&"cold"))
	check(cold.result.fail_text.contains("800"), "the cold failure names the temperature: " + cold.result.fail_text)


func test_speed_slider_gives_the_same_score() -> void:
	for make in [func() -> Object: return QuenchingBots.Perfect.new(), func() -> Object: return QuenchingBots.Typical.new(3)]:
		for kit in [CraftGrade.S, CraftGrade.C]:
			var tier := &"high" if kit == CraftGrade.S else &"low"
			var full := _score(kit, tier, make.call(), {"speed": 1.0})
			var half := _score(kit, tier, make.call(), {"speed": 0.5})
			check_near(half.score, full.score, 2.0, "50%% speed scores as 100%% (kit %s)" % CraftGrade.letter(kit))
			check_near(half.result.seconds, full.result.seconds, 0.1, "and takes the same minigame seconds")


func test_tongs_sway_is_visible_and_can_be_levelled() -> void:
	var best := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as QuenchingMinigame
	check_near(best.sway_amplitude, 0.0, 0.001, "grade S tongs hold the head level")
	best.queue_free()
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.C, &"low"), self) as QuenchingMinigame
	check_near(game.sway_amplitude, 8.0, 0.001, "grade C tongs sway up to tilt_sway_degrees_max")
	var seen := 0.0
	for i in 60:
		game.advance(1.0 / 30.0)
		check_near(game.tilt, game.drift_degrees_at(game.elapsed()), 0.001, "the sway is the drawn tilt of the head")
		seen = maxf(seen, absf(game.tilt))
	check(seen > 3.0, "the head visibly tilts while it waits (%.1f deg)" % seen)
	game.choose_medium(&"oil")
	game.lower(Vector2(400, 300))
	var p := Vector2(400.0 - game.drift_degrees_at(game.elapsed() + 0.1) * game.cfg.pixels_per_degree, 300)
	game.move_hand(p)
	game.advance(0.1)
	check_near(game.tilt, 0.0, 0.01, "moving the mouse against the sway levels the head")
	game.queue_free()


func test_quench_tank_grade_sets_the_stir_tempo() -> void:
	var cfg: QuenchingConfig = DEF.config
	var high := CraftBench.open(DEF.scene, _context(CraftGrade.C, &"high"), self) as QuenchingMinigame
	var low := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"low"), self) as QuenchingMinigame
	check_near(high.stroke_interval, 1.0 / cfg.stir_needed_per_second, 0.001, "a High tank needs stir_needed_per_second")
	check_near(low.stroke_interval, 1.0 / cfg.stir_needed_per_second_worst_tank, 0.001, "a Low tank needs quicker stirring")
	check_near(high.sway_amplitude, 8.0, 0.001, "the tongs, not the station, set the tilt sway")
	check_near(low.sway_amplitude, 0.0, 0.001, "grade S tongs at a Low forge do not sway")
	high.queue_free()
	low.queue_free()


func test_neglecting_the_stir_forms_a_steam_jacket() -> void:
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as QuenchingMinigame
	game.choose_medium(&"oil")
	game.lower(Vector2(400, 300))
	for i in 20:
		game.advance(1.0 / 60.0)
	check_near(game.jacket, 0.0, 0.001, "no jacket while the stroke is not yet due")
	for i in 60:
		game.advance(1.0 / 60.0)
	check(game.jacket > 0.5, "a jacket forms once a stroke is overdue (%.2f)" % game.jacket)
	var slowed := game.hardening_per_second()
	game.move_hand(Vector2(400, 320))
	game.advance(1.0 / 60.0)
	check_near(game.jacket, 0.0, 0.001, "one stroke breaks it up")
	check(game.hardening_per_second() > slowed, "the jacket slows hardening")
	game.queue_free()


func test_changing_the_config_changes_behaviour() -> void:
	var cfg: QuenchingConfig = (DEF.config as QuenchingConfig).duplicate()
	cfg.hardening_rate_oil = 2.0
	cfg.target_centre = 74.0
	var normal := _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new())
	var tuned := _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new(), {"config": cfg})
	check(tuned.result.seconds < normal.result.seconds - 2.0, "faster oil finishes sooner (%.1f s against %.1f s)" % [tuned.result.seconds, normal.result.seconds])
	check_near(tuned.hardness, 74.0, 0.6, "the perfect player follows the new centre line")
	var harsh: QuenchingConfig = (DEF.config as QuenchingConfig).duplicate()
	harsh.stress_to_crack = 8.0
	var cracked := _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new(), {"config": harsh})
	check_eq(cracked.result.fail_reason, &"cracked", "a lower crack threshold cracks even perfect play")


func test_oil_tank_lasts_five_quenches_then_takes_a_flask() -> void:
	var session := CraftSession.standalone({"kit_grade": CraftGrade.S, "station_tier": &"high"})
	CraftItems.add(session.inventory, &"quenching_oil", 1)
	var forge := session.workshop.station(&"forge")
	for i in 5:
		var ctx := _context(CraftGrade.S, &"high", {"session": session})
		ctx.practice = false
		var out := _play(ctx, QuenchingBots.Perfect.new())
		check(not out.result.failed, "quench %d works" % (i + 1))
		check(not out.result.consumables.has(&"quenching_oil"), "quench %d uses oil already in the tank" % (i + 1))
	check_eq(forge.state.get(QuenchingMinigame.OIL_STATE_KEY), 0, "five quenches empty the tank")
	var ctx6 := _context(CraftGrade.S, &"high", {"session": session})
	ctx6.practice = false
	var sixth := _play(ctx6, QuenchingBots.Perfect.new())
	check_eq(sixth.result.consumables.get(&"quenching_oil", 0), 1, "the sixth quench refills the tank with a flask, recorded for repeats")
	check_eq(CraftItems.count(session.inventory, &"quenching_oil"), 0, "the flask is taken from Rascal's pack")
	check_eq(forge.state.get(QuenchingMinigame.OIL_STATE_KEY), 4, "a refilled tank has four quenches left after this one")
	forge.state[QuenchingMinigame.OIL_STATE_KEY] = 0
	var ctx7 := _context(CraftGrade.S, &"high", {"session": session})
	ctx7.practice = false
	var game := CraftBench.open(DEF.scene, ctx7, self) as QuenchingMinigame
	check(not game.choose_medium(&"oil"), "an empty tank with no flask refuses oil")
	check(game.choose_medium(&"water"), "water is still there")
	game.queue_free()


func test_practice_leaves_the_tank_alone_and_costs_nothing() -> void:
	var session := CraftSession.standalone({})
	var forge := session.workshop.station(&"forge")
	var out := _play(_context(CraftGrade.C, &"low", {"session": session}), QuenchingBots.Perfect.new())
	check(not forge.state.has(QuenchingMinigame.OIL_STATE_KEY), "practice does not use the station's oil")
	check_near(out.result.stamina_spent, 0.0, 0.001, "practice costs no stamina")


func test_stamina_is_paid_while_the_head_is_in_the_bath() -> void:
	var session := CraftSession.standalone({"kit_grade": CraftGrade.S, "station_tier": &"high"})
	var ctx := _context(CraftGrade.S, &"high", {"session": session})
	ctx.practice = false
	var out := _play(ctx, QuenchingBots.Perfect.new())
	# About 5.3 s in the oil at 0.5 per second.
	check_near(out.result.stamina_spent, 0.5 * 5.3, 0.4, "quench_per_second from stamina.tres while held in")
	check_near(out.result.mana_spent, 0.0, 0.001, "a normal quench costs no mana")


func test_pausing_freezes_the_bath() -> void:
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.C, &"low"), self) as QuenchingMinigame
	game.choose_medium(&"oil")
	game.lower(Vector2(400, 300))
	game.advance(1.0)
	var h := game.hardness
	var s := game.stress
	game.set_paused(true)
	game.advance(5.0)
	game.lift_out()
	check_near(game.hardness, h, 0.0001, "no hardening while the Guide is open")
	check_near(game.stress, s, 0.0001, "no stress while the Guide is open")
	check(game.running, "input is ignored while paused")
	game.queue_free()


func test_review_notes_explain_the_result() -> void:
	var out := _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new())
	var notes := "\n".join(out.result.notes)
	check(notes.contains("oil"), "the note names the medium")
	check(notes.contains("Hardness at lift-out: 78"), "the note gives the hardness: " + notes)
	check(notes.contains("Stress"), "the note gives the stress")


func test_every_sound_cue_exists() -> void:
	CraftAudio.register_cues(QuenchingMinigame.CUE_DIR)
	for cue in [&"quench_select", &"quench_refused", &"quench_enter_water", &"quench_enter_oil", &"quench_enter_air",
			&"quench_bubble", &"quench_stir", &"quench_band", &"quench_crack", &"quench_lift"]:
		check(Audio.cues.has(cue), "cue %s is registered" % cue)
