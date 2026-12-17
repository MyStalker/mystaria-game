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
		"landed": game.landed / maxf(game.poured, 0.0001), "fills": [game.mould_fill(0), game.mould_fill(1)], "overflowed": game.overflowed}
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
	check_eq(ctx.par_seconds, 60.0, "par for two moulds is 60 s (recipe step; thick metal has to be poured cell by cell)")
	for role in [&"tongs", &"crucible", &"mould"]:
		check(ctx.has_implement(role), "the cast step hands over the %s" % role)
	await _silence()


func test_perfect_player_is_never_capped_by_grade() -> void:
	var worst := _play(CraftGrade.C, &"low", CastingBots.Perfect.new())
	var best := _play(CraftGrade.S, &"high", CastingBots.Perfect.new())
	check(not worst.result.failed and not best.result.failed, "the perfect player never fails")
	check(worst.verdict.score >= 90.0, "perfect play scores an S with the grade C kit on Low stations (got %.1f)" % worst.verdict.score)
	check(best.verdict.score >= 97.0, "perfect play scores about 100 with the grade S kit on High stations (got %.1f)" % best.verdict.score)
	check_eq(worst.verdict.grade, CraftGrade.S, "grade C tools do not cap the grade")
	check(worst.result.seconds <= 75.0, "with the worst kit, clean brisk play still makes par (took %.1f s)" % worst.result.seconds)
	check_near(worst.landed, 1.0, 0.01, "every drop lands in a mould")
	for f in worst.fills:
		check_near(f, 1.0, 0.03, "each mould is filled to its line")
	await _silence()


func test_typical_player_scores_clearly_lower_with_the_worst_kit() -> void:
	var low := _typical_mean(CraftGrade.C, &"low")
	var high := _typical_mean(CraftGrade.S, &"high")
	print("        typical player over %d runs: grade C kit on Low %.1f, grade S kit on High %.1f" % [TYPICAL_RUNS, low, high])
	check(low <= high - 10.0, "the C kit is clearly harder for a typical player (%.1f against %.1f)" % [low, high])
	# Exact metal and thick metal that must be poured cell by cell: with the starting kit's
	# swaying crucible a typical pour often wastes enough to run dry.
	check(low < 60.0, "typical play with the C kit often runs the crucible dry (%.1f)" % low)
	check(high >= 75.0 and high < 95.0, "typical play with the S kit on the S forge averages an A (%.1f)" % high)


func test_metal_spreads_slowly_so_the_stream_must_be_moved() -> void:
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as CastingMinigame
	var m := game.moulds[0]
	var far := m.sprue
	for c in m.cells:
		if m.cell_centre(c, game.cfg.cell_px).distance_to(m.cell_centre(m.sprue, game.cfg.cell_px)) > m.cell_centre(far, game.cfg.cell_px).distance_to(m.cell_centre(m.sprue, game.cfg.cell_px)):
			far = c
	m.metal[m.sprue] = m.depth[m.sprue]
	for i in 30:
		game.advance(1.0 / 30.0)
	check(m.metal[far] < m.depth[far] * 0.1, "a second after filling the sprue, the far end of the mould has barely any metal (%.2f of %.0f)" % [m.metal[far], m.depth[far]])
	game.queue_free()
	await _silence()


func test_the_crucible_holds_only_what_the_moulds_need() -> void:
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as CastingMinigame
	var capacity := 0.0
	for m in game.moulds:
		capacity += m.capacity
	check_near(game.metal_start, capacity, 0.001, "no spare metal: exactly the moulds' capacity")
	game.queue_free()
	var perfect := _play(CraftGrade.C, &"low", CastingBots.Perfect.new())
	check_eq(perfect.verdict.grade, CraftGrade.S, "a clean pour still fills every mould and reaches S (%.1f)" % perfect.verdict.score)
	var splashy := _play(CraftGrade.S, &"high", CastingBots.Splasher.new())
	check(splashy.result.failed and splashy.result.fail_reason == &"ran_out", "metal splashed out is metal a mould will lack: it runs dry")
	await _silence()


func test_trickling_freezes_the_metal() -> void:
	var out := _play(CraftGrade.S, &"high", CastingBots.Trickler.new())
	check(out.result.failed, "trickling into one mould ends in failure")
	check_eq(out.result.fail_reason, &"froze", "the metal froze")
	check(out.result.seconds < (DEF.config as CastingConfig).freeze_seconds, "trickling chills it faster than the freeze time (froze at %.1f s)" % out.result.seconds)
	check_eq(out.verdict.grade, CraftGrade.F, "frozen short of min_fill is an F")
	await _silence()


func test_spilling_runs_the_crucible_dry() -> void:
	var out := _play(CraftGrade.S, &"high", CastingBots.Spiller.new())
	check(out.result.failed, "pouring onto the bench ends in failure")
	check_eq(out.result.fail_reason, &"ran_out", "the crucible ran dry")
	check_eq(out.verdict.grade, CraftGrade.F, "running out short of min_fill is an F")
	await _silence()


func test_doing_nothing_times_out() -> void:
	# Time limits are off for now (Dec 17, 2026); this checks the switch still works.
	var limits: CraftGradesConfig = load("res://data/config/crafting/grades.tres")
	limits.timeout_par_multiple = 3.0
	var out := _play(CraftGrade.S, &"high", {"play": func(_g: CastingMinigame, _dt: float) -> void: pass})
	check(out.result.failed, "never pouring ends in failure")
	check_eq(out.result.fail_reason, &"timeout", "after three par times")
	await _silence()
	limits.timeout_par_multiple = 0.0


func test_pouring_fast_over_thin_cells_splashes_and_costs_precision() -> void:
	var clean := _play(CraftGrade.S, &"high", CastingBots.Perfect.new())
	# With the crucible holding exactly what the moulds need, give this test spare metal so the
	# splashy pour can finish and its precision be compared.
	var roomy: CastingConfig = (DEF.config as CastingConfig).duplicate()
	roomy.spare_metal_share = 3.0
	var splashy := _play(CraftGrade.S, &"high", CastingBots.Splasher.new(), {"config": roomy})
	check(not splashy.result.failed, "a splashy pour can still finish when there is spare metal")
	check(splashy.landed < 0.85, "a fast pour over the thin rim splashes metal out (kept %.2f)" % splashy.landed)
	check(splashy.result.precision_score < clean.result.precision_score - 0.05, "splashing costs precision")
	var noted := false
	for n in splashy.result.notes:
		noted = noted or n.begins_with("Splashed out")
	check(noted, "the review says how much splashed")
	await _silence()


func test_thick_cells_take_a_faster_pour_than_thin_ones() -> void:
	var cfg := DEF.config as CastingConfig
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as CastingMinigame
	var m := game.moulds[0]
	var thick := -1
	var thin := -1
	for c in m.cells:
		if m.depth[c] >= 3.0 and thick < 0:
			thick = c
		if m.depth[c] <= 2.0 and thin < 0:
			thin = c
	var thick_pos := m.cell_centre(thick, cfg.cell_px)
	var thin_pos := m.cell_centre(thin, cfg.cell_px)
	check(game.safe_flow_at(thick_pos) > game.safe_flow_at(thin_pos), "a thick cell takes a faster pour (%.2f against %.2f)" % [game.safe_flow_at(thick_pos), game.safe_flow_at(thin_pos)])
	check_near(game.safe_flow_at(Vector2(5, 5)), 0.0, 0.0001, "the mould face takes no metal")
	game.queue_free()
	await _silence()


func test_pouring_fast_to_the_top_spills_over() -> void:
	# Full flow on the sprue until the crucible would be empty: the pile under the stream spills.
	var out := _play(CraftGrade.S, &"high", {"play": func(g: CastingMinigame, _dt: float) -> void:
		g.aim(g.sprue_pos(0))
		g.set_flow_goal(g.safe_flow_at(g.sprue_pos(0)))})
	check(out.overflowed > 0.0, "pouring fast on past full spills metal over the top")
	await _silence()


func test_one_pour_point_does_not_fill_the_mould() -> void:
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as CastingMinigame
	var m := game.moulds[0]
	# Pour exactly one mould's worth into the sprue, slowly, then let it settle.
	for i in 600:
		m.metal[m.sprue] += m.capacity / 600.0
		game._spread(m, 1.0 / 60.0)
	for i in 120:
		game._spread(m, 1.0 / 60.0)
	var empty := 0
	for c in m.cells:
		if m.metal[c] < m.depth[c] * 0.1:
			empty += 1
	check(empty >= 5, "thick metal stays near where it is poured: %d of %d cells are still nearly empty" % [empty, m.cells.size()])
	check(game.mould_fill(0) < 0.8, "a mould's worth poured in one spot fills it only to %d%%: the rest spilled" % roundi(game.mould_fill(0) * 100.0))
	game.queue_free()
	await _silence()


func test_s_needs_98_percent_accuracy() -> void:
	var cfg := DEF.config as CastingConfig
	check_near(cfg.s_min_precision, 0.98, 0.0001, "casting.tres asks 98 % accuracy for an S")
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as CastingMinigame
	for m in game.moulds:
		for c in m.cells:
			m.metal[c] = m.depth[c]
	game.poured = game.metal_start
	game.landed = game.metal_start * 0.97
	game.finish()
	check(game.result.precision_score < 0.98, "wasting 3 %% leaves accuracy at %.3f" % game.result.precision_score)
	check_eq(game.result.grade_cap, CraftGrade.A, "so the step is capped at A")
	game.queue_free()
	await _silence()


func test_every_craft_names_its_own_mould() -> void:
	var billet := CastingMould.load_id("billet")
	var pick := CastingMould.load_id("pickaxe_head")
	check(billet != null and pick != null, "billet and pickaxe head moulds load")
	for shape in [billet, pick]:
		for row in shape.rows:
			check_eq(row.length(), shape.width(), "%s rows are all the same width" % shape.display_name)
	var ctx := _context(CraftGrade.S, &"high")
	check_eq(String(ctx.step.params.get("mould", "")), "billet", "the billet recipe's cast step names the billet mould")
	await _silence()


func test_the_pickaxe_is_cast_in_the_shape_it_is_forged_to() -> void:
	var forging := load("res://data/config/crafting/forging.tres") as ForgingConfig
	var drawing := forging.shape_rows(&"pickaxe_head")
	var pick := CastingMould.load_id("pickaxe_head")
	# Every cell of the forge's target shape is a cavity cell of the mould, and nothing else is.
	var forge_cells := 0
	for row in drawing:
		for ch in row:
			if ch == "#" or ch == "B":
				forge_cells += 1
	var mould_cells := 0
	for y in pick.height():
		for x in pick.width():
			if pick.depth_at(x, y) > 0:
				mould_cells += 1
	check_eq(mould_cells, forge_cells, "the mould has exactly the forge shape's cells")
	check_eq(CastingMould.rows_from_forge_shape(drawing), pick.rows, "the mould is built from the forge drawing")
	check(pick.depth_at(pick.width() / 2, 1) == 3, "the body (where the forge's billet sits) is thick")
	check(pick.depth_at(0, pick.height() - 1) == 1, "the tips are thin")

	# The pickaxe recipe alloys, smelts, casts into that mould, then forges the casting.
	var recipe := CraftCatalog.load_default().recipe(&"boughsteel_pickaxe")
	var ids: Array[StringName] = []
	for st in recipe.steps:
		ids.append(st.id)
	check_eq(ids.slice(0, 4), [&"alloy", &"smelt", &"cast", &"forge"] as Array[StringName], "alloy, smelt, cast, then forge")
	var cast := recipe.step(&"cast")
	check_eq(String(cast.params.get("mould", "")), "pickaxe_head", "the cast step pours the pickaxe head mould")
	check_eq(cast.output_item, &"boughsteel_pick_head_casting", "it makes a pick head casting")
	check(recipe.step(&"forge").inputs.has(&"boughsteel_pick_head_casting"), "the forge works that casting")
	check_eq(recipe.step(&"forge").params.get("shape"), &"pickaxe_head", "into the same shape")

	var pctx := CraftBench.context(&"boughsteel_pickaxe", &"cast", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var game := CraftBench.open(DEF.scene, pctx, self) as CastingMinigame
	check_eq(game.mould_count(), 1, "one pickaxe head mould")
	var result := CraftBench.play(game, CastingBots.Perfect.new().play)
	var verdict := CraftBench.judge(pctx.rules, result)
	print("        pickaxe head, perfect player, C kit on Low: %.1f in %.1f s (par %d s)" % [verdict.score, result.seconds, roundi(pctx.par_seconds)])
	check(not result.failed, "a perfect player can cast a pickaxe head")
	check_eq(verdict.grade, CraftGrade.S, "and reaches S with the worst kit (%.1f)" % verdict.score)
	game.queue_free()
	await _silence()


func test_speed_slider_does_not_change_the_score() -> void:
	# A deliberately off-centre but repeatable player, so the score is not simply 100.
	var scores := []
	for speed in [1.0, 0.5]:
		var bot := CastingBots.Perfect.new()
		bot.fixed_flow = 0.95  # a touch over the body's safe flow: it splashes a little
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
	check_near(high.tolerance, cfg.fill_tolerance_best * 1.2, 0.0001, "the best moulds on the S forge have the widest perfect band (x1.2 room for error)")
	check_near(low.aim_follow, cfg.aim_follow_worst, 0.001, "the worst tongs lag the most")
	check_near(high.flow_ramp, cfg.flow_ramp_best, 0.001, "the best tongs change the flow quickest")
	check_near(low.flow_ramp, cfg.flow_ramp_worst, 0.001, "the worst tongs change the flow slowest")
	# The sway is part of where the stream is drawn and lands: no hidden error.
	var seen := 0.0
	for i in 60:
		low.advance(1.0 / 30.0)
		check((low.stream_pos() - low.crucible_pos - low.sway_at(low.elapsed())).length() < 0.0001, "the stream lands where it is drawn")
		seen = maxf(seen, low.sway_at(low.elapsed()).length())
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
	var steady_pour := func() -> CastingBots.Perfect:
		var b := CastingBots.Perfect.new()
		b.fixed_flow = 0.8
		return b
	var quick := _play(CraftGrade.S, &"high", steady_pour.call(), {"config": _tweaked({"pour_rate": 64.0})})
	var normal := _play(CraftGrade.S, &"high", steady_pour.call())
	check(quick.result.seconds < normal.result.seconds - 1.0, "a faster pour_rate fills sooner (%.1f s against %.1f s)" % [quick.result.seconds, normal.result.seconds])
	var cold := _play(CraftGrade.S, &"high", CastingBots.Perfect.new(), {"config": _tweaked({"freeze_seconds": 3.0})})
	check_eq(cold.result.fail_reason, &"froze", "a short freeze_seconds freezes even a perfect pour")
	var steady := CraftBench.open(DEF.scene, _context(CraftGrade.C, &"low", {"config": _tweaked({"stream_sway_max": 0.0})}), self) as CastingMinigame
	check_near(steady.sway_reach, 0.0, 0.001, "stream_sway_max 0 removes the sway")
	steady.queue_free()
	await _silence()


func test_mouse_aims_and_w_s_change_the_flow() -> void:
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as CastingMinigame
	game.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	game.size = CastingMinigame.BENCH_SIZE
	var move := InputEventMouseMotion.new()
	move.position = game.sprue_pos(0)
	game._gui_input(move)
	check((game.aim_pos - game.sprue_pos(0)).length() < 0.01, "moving the mouse aims the spout")
	var w := InputEventKey.new()
	w.physical_keycode = KEY_W
	w.pressed = true
	game._unhandled_input(w)
	game.advance(0.25)
	check_near(game.flow_level, game.flow_ramp * 0.25, 0.02, "holding W raises the flow at the tongs' speed")
	w.pressed = false
	game._unhandled_input(w)
	var held := game.flow_level
	game.advance(0.5)
	check_near(game.flow_level, held, 0.0001, "letting go of W keeps the flow where it is")
	var s := InputEventKey.new()
	s.physical_keycode = KEY_S
	s.pressed = true
	game._unhandled_input(s)
	game.advance(1.0)
	check_near(game.flow_level, 0.0, 0.0001, "holding S slows the pour to a stop")
	game.queue_free()
	await _silence()


func test_pause_freezes_the_pour() -> void:
	var game := CraftBench.open(DEF.scene, _context(CraftGrade.S, &"high"), self) as CastingMinigame
	game.aim(game.sprue_pos(0))
	game.set_flow_goal(0.8)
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
