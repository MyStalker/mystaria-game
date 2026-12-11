extends TestCase
## The casting minigame (features/crafting/minigames/casting/), played by scripted players through
## CraftBench. Covers the checks every minigame owes (BLACKSMITHING_DESIGN.md section 17 and
## features/crafting/MINIGAME_INTERFACE.md).

const DEF := preload("res://features/crafting/minigames/casting/minigame.tres")
const TYPICAL_RUNS := 16


func _context(kit: int, tier: StringName, extra: Dictionary = {}) -> CraftMinigameContext:
	var options := {"kit_grade": kit, "station_tier": tier, "seed": 7}
	options.merge(extra, true)
	return CraftBench.context(&"boughsteel_billets", &"cast", options)


func _play(kit: int, tier: StringName, bot: Variant, extra: Dictionary = {}) -> Dictionary:
	var ctx := _context(kit, tier, extra)
	var game := CraftBench.open(DEF.scene, ctx, self) as CastingMinigame
	var result := CraftBench.play(game, bot.play)
	var out := {"result": result, "verdict": CraftBench.judge(ctx.rules, result), "game": game,
		"landed": game.landed / maxf(game.poured, 0.0001), "fills": [game.mould_fill(0), game.mould_fill(1)]}
	game.queue_free()
	return out


func _typical_mean(kit: int, tier: StringName) -> float:
	var total := 0.0
	for i in TYPICAL_RUNS:
		total += _play(kit, tier, CastingBots.Typical.new(100 + i)).verdict.score
	return total / TYPICAL_RUNS


## Pours play sounds; stop them so none is still playing when the runner quits (Godot reports a
## leaked playback otherwise), as test_structure_stability.gd does.
func _silence() -> void:
	for p in Audio.get_children():
		if p is AudioStreamPlayer or p is AudioStreamPlayer2D:
			p.stop()
	await get_tree().create_timer(Audio.QUIT_SILENCE_SECONDS + 0.05).timeout


func _tweaked(changes: Dictionary) -> CastingConfig:
	var cfg := (DEF.config as CastingConfig).duplicate() as CastingConfig
	for key in changes:
		cfg.set(key, changes[key])
	return cfg


func test_casting_is_registered_for_the_cast_operation() -> void:
	CraftMinigames.reload()
	var def := CraftMinigames.find(&"cast")
	check(CraftMinigames.has_real(&"cast"), "a real minigame is registered for cast")
	check_eq(def.scene, DEF.scene, "the cast step plays the casting scene")
	check(def.config is CastingConfig, "its settings come from casting.tres")
	check_eq(def.config.resource_path, "res://data/config/crafting/casting.tres", "settings live in data/config/crafting")
	var ctx := _context(CraftGrade.C, &"low")
	check_eq(ctx.par_seconds, 12.0, "par for two moulds is 12 s (recipe step)")
	for role in [&"tongs", &"crucible", &"mould"]:
		check(ctx.has_implement(role), "the cast step hands over the %s" % role)
	await _silence()


func test_perfect_player_is_never_capped_by_grade() -> void:
	var worst := _play(CraftGrade.C, &"low", CastingBots.Perfect.new())
	var best := _play(CraftGrade.S, &"high", CastingBots.Perfect.new())
	check(not worst.result.failed and not best.result.failed, "the perfect player never fails")
	check(worst.verdict.score >= 97.0, "perfect play scores about 100 with the grade C kit on Low stations (got %.1f)" % worst.verdict.score)
	check(best.verdict.score >= 97.0, "perfect play scores about 100 with the grade S kit on High stations (got %.1f)" % best.verdict.score)
	check_eq(worst.verdict.grade, CraftGrade.S, "grade C tools do not cap the grade")
	check(worst.result.seconds <= 12.0, "with the worst kit, clean brisk play still makes par (took %.1f s)" % worst.result.seconds)
	check_near(worst.landed, 1.0, 0.001, "every drop lands in a mould")
	for f in worst.fills:
		check_near(f, 1.0, 0.03, "each mould is filled to its line")
	await _silence()


func test_typical_player_scores_clearly_lower_with_the_worst_kit() -> void:
	var low := _typical_mean(CraftGrade.C, &"low")
	var high := _typical_mean(CraftGrade.S, &"high")
	print("        typical player over %d runs: grade C kit on Low %.1f, grade S kit on High %.1f" % [TYPICAL_RUNS, low, high])
	check(low <= high - 10.0, "the C kit is clearly harder for a typical player (%.1f against %.1f)" % [low, high])
	check(low >= 55.0 and low < 80.0, "typical play with the C kit averages around a B (%.1f)" % low)
	check(high >= 80.0 and high < 95.0, "typical play with the S kit averages a high A (%.1f)" % high)
	await _silence()


func test_trickling_freezes_the_metal() -> void:
	var out := _play(CraftGrade.S, &"high", CastingBots.Trickler.new())
	check(out.result.failed, "trickling into one mould ends in failure")
	check_eq(out.result.fail_reason, &"froze", "the metal froze")
	check(out.result.seconds < 30.0, "trickling chills it faster than the 30 s freeze time (froze at %.1f s)" % out.result.seconds)
	check_eq(out.verdict.grade, CraftGrade.F, "frozen short of min_fill is an F")
	await _silence()


func test_spilling_runs_the_crucible_dry() -> void:
	var out := _play(CraftGrade.S, &"high", CastingBots.Spiller.new())
	check(out.result.failed, "pouring onto the bench ends in failure")
	check_eq(out.result.fail_reason, &"ran_out", "the crucible ran dry")
	check_eq(out.verdict.grade, CraftGrade.F, "running out short of min_fill is an F")
	await _silence()


func test_doing_nothing_times_out() -> void:
	var out := _play(CraftGrade.S, &"high", {"play": func(_g: CastingMinigame, _dt: float) -> void: pass})
	check(out.result.failed, "never pouring ends in failure")
	check_eq(out.result.fail_reason, &"timeout", "after three par times")
	await _silence()


func test_pouring_too_fast_splashes_and_costs_precision() -> void:
	var clean := _play(CraftGrade.S, &"high", CastingBots.Perfect.new())
	var splashy := _play(CraftGrade.S, &"high", CastingBots.Splasher.new())
	check(not splashy.result.failed, "a splashy pour can still finish")
	check(splashy.landed < 0.85, "full flow splashes metal out of the moulds (landed %.2f)" % splashy.landed)
	check(splashy.result.precision_score < clean.result.precision_score - 0.05, "splashing costs precision")
	var noted := false
	for n in splashy.result.notes:
		noted = noted or n.begins_with("Splashed out")
	check(noted, "the review says how much splashed")
	await _silence()


func test_speed_slider_does_not_change_the_score() -> void:
	# A deliberately off-centre but repeatable player, so the score is not simply 100.
	var scores := []
	for speed in [1.0, 0.5]:
		var bot := CastingBots.Perfect.new()
		bot.aim_offset = 17.0
		var out := _play(CraftGrade.C, &"low", bot, {"speed": speed})
		scores.append(out.verdict.score)
	check(scores[0] < 99.0, "the test player is imperfect (%.1f)" % scores[0])
	check_near(scores[1], scores[0], 0.5, "half speed gives the same score")
	await _silence()


func test_grade_changes_difficulty_and_every_sway_is_visible() -> void:
	var cfg := DEF.config as CastingConfig
	var low := CraftBench.open(DEF.scene, _context(CraftGrade.C, &"low"), self) as CastingMinigame
	var high := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as CastingMinigame
	check_near(low.sway_reach, cfg.stream_sway_max, 0.001, "the worst crucible sways the stream by stream_sway_max")
	check_near(high.sway_reach, 0.0, 0.001, "the best crucible does not sway")
	check_near(low.tolerance, cfg.fill_tolerance_worst, 0.0001, "the worst moulds have the narrowest perfect band")
	check_near(high.tolerance, cfg.fill_tolerance_best, 0.0001, "the best moulds have the widest perfect band")
	check_near(low.aim_follow, cfg.aim_follow_worst, 0.001, "the worst tongs lag the most")
	check_near(high.tilt_follow, cfg.tilt_follow_best, 0.001, "the best tongs tip quickest")
	# The sway is part of where the stream is drawn and lands: no hidden error.
	var seen := 0.0
	for i in 60:
		low.advance(1.0 / 30.0)
		check_near(low.stream_x() - low.crucible_x, low.sway_at(low.elapsed()), 0.0001, "the stream lands where it is drawn")
		seen = maxf(seen, absf(low.sway_at(low.elapsed())))
	check(seen > cfg.stream_sway_max * 0.5, "the sway really moves the stream (%.1f px)" % seen)
	low.queue_free()
	high.queue_free()
	await _silence()


func test_finish_is_refused_until_every_mould_is_usable() -> void:
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as CastingMinigame
	check(not game.finish(), "Space does nothing while the moulds are empty")
	check(game.running, "the step goes on")
	game.queue_free()
	await _silence()


func test_pouring_spends_working_stamina_outside_practice() -> void:
	var ctx := _context(CraftGrade.S, &"high")
	ctx.practice = false
	var game := CraftBench.open(DEF.scene, ctx, self) as CastingMinigame
	var result := CraftBench.play(game, CastingBots.Perfect.new().play)
	game.queue_free()
	check(not result.failed, "the pour completes")
	check(result.stamina_spent > 1.0, "tilting the crucible costs working stamina (%.2f)" % result.stamina_spent)
	check(result.stamina_spent < result.seconds * 0.5 + 0.01, "at most pour_per_second for every second")
	check_near(result.mana_spent, 0.0, 0.001, "a clean pour costs no real mana")
	await _silence()


func test_casting_leans_to_precision() -> void:
	var out := _play(CraftGrade.S, &"high", CastingBots.Perfect.new())
	check_near(out.result.speed_weight, 0.4, 0.0001, "speed weighs 0.4")
	check_near(out.result.precision_weight, 0.6, 0.0001, "precision weighs 0.6")
	await _silence()


func test_changing_the_config_changes_play_without_code() -> void:
	var quick := _play(CraftGrade.S, &"high", CastingBots.Perfect.new(), {"config": _tweaked({"pour_rate": 0.72})})
	var normal := _play(CraftGrade.S, &"high", CastingBots.Perfect.new())
	check(quick.result.seconds < normal.result.seconds - 2.0, "a faster pour_rate fills sooner (%.1f s against %.1f s)" % [quick.result.seconds, normal.result.seconds])
	var cold := _play(CraftGrade.S, &"high", CastingBots.Perfect.new(), {"config": _tweaked({"freeze_seconds": 3.0})})
	check_eq(cold.result.fail_reason, &"froze", "a short freeze_seconds freezes even a perfect pour")
	var steady := CraftBench.open(DEF.scene, _context(CraftGrade.C, &"low", {"config": _tweaked({"stream_sway_max": 0.0})}), self) as CastingMinigame
	check_near(steady.sway_reach, 0.0, 0.001, "stream_sway_max 0 removes the sway")
	steady.queue_free()
	await _silence()


func test_mouse_aims_and_drag_tips_the_crucible() -> void:
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as CastingMinigame
	game.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	game.size = CastingMinigame.BENCH_SIZE
	var move := InputEventMouseMotion.new()
	move.position = Vector2(game.mould_x(0), 200)
	game._gui_input(move)
	check_near(game.aim_x, game.mould_x(0), 0.01, "moving the mouse aims the tongs")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = move.position
	game._gui_input(press)
	var drag := InputEventMouseMotion.new()
	drag.position = move.position + Vector2(0, game.cfg.tilt_drag_px * 0.5)
	game._gui_input(drag)
	check_near(game.tilt_target, 0.5, 0.01, "dragging down half the drag distance asks for half tilt")
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	game._gui_input(up)
	check_near(game.tilt_target, 0.0, 0.001, "letting go rights the crucible")
	game.queue_free()
	await _silence()


func test_pause_freezes_the_pour() -> void:
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as CastingMinigame
	game.aim(game.mould_x(0))
	game.set_tilt(0.8)
	game.advance(1.0)
	var fill := game.mould_fill(0)
	var heat := game.heat
	game.set_paused(true)
	game.advance(5.0)
	check_near(game.mould_fill(0), fill, 0.0001, "no metal flows while the Guide is open")
	check_near(game.heat, heat, 0.0001, "the metal does not cool while the Guide is open")
	game.queue_free()
	await _silence()


func test_sound_cues_are_registered() -> void:
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as CastingMinigame
	for cue in [&"cast_pour", &"cast_pour_thin", &"cast_pour_heavy", &"cast_splash", &"cast_sizzle", &"cast_tink", &"cast_grip", &"cast_done", &"cast_freeze"]:
		check(Audio.cues.has(cue) and not (Audio.cues[cue] as SoundCue).streams.is_empty(), "cue %s has a sound" % cue)
	game.queue_free()
	await _silence()
