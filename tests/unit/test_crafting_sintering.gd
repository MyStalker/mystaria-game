extends TestCase
## The sintering minigame (smithing expansion section 7): the smelting furnace reused to soak the
## pressed compacts in a band below melting. Played by the smelting scripted players through
## CraftBench; the checks every minigame owes are in features/crafting/MINIGAME_INTERFACE.md.

const DEF := preload("res://features/crafting/minigames/sintering/minigame.tres")
const TYPICAL_SEEDS := [1, 2, 3, 4, 5, 6, 7, 8]


func _open(options: Dictionary) -> SinteringMinigame:
	var opts := {"seed": 7}
	opts.merge(options, true)
	var ctx := CraftBench.context(&"adamantite_billets", &"sinter", opts)
	return CraftBench.open(DEF.scene, ctx, self) as SinteringMinigame


func _play(options: Dictionary, player: Callable) -> Dictionary:
	var game := _open(options)
	var result := CraftBench.play(game, player)
	var out := {"result": result, "verdict": CraftBench.judge(game.context.rules, result)}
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


func test_sintering_is_registered_and_reuses_the_smelting_furnace() -> void:
	var def := CraftMinigames.find(&"sinter")
	check(def != CraftMinigames.stand_in(), "sinter steps no longer use the stand-in")
	check_eq(def.operation, &"sinter", "registered for sinter")
	check(def.config is SinteringConfig, "its settings come from sintering.tres")
	check(def.config is SmeltingConfig, "which is a smelting furnace config, tuned apart")
	var game := _open({})
	check(game is SmeltingMinigame, "the scene is the smelting minigame with a sintering goal")
	check(game.cfg == def.config, "the minigame plays by the registered config")
	var cfg := def.config as SinteringConfig
	check_near(game.ideal, cfg.sinter_ideal, 0.01, "the ideal is the sintering one, not the material's smelting heat")
	check(game.band_max < game.context.material.value(&"smelt_band_min", 9999.0), "the band is below melting")
	check_eq(game.compacts, 2, "two compacts from the recipe's inputs")
	check_near(game.melt_seconds, cfg.soak_seconds_per_compact * 2.0, 0.01, "soak time scales with the compacts")
	check(not game.supports_suspend(), "hot work is not put down part-way")
	check(not game.guide_lines().is_empty(), "the Guide gets controls and the band")
	game.queue_free()


func test_perfect_player_is_never_capped_by_grade() -> void:
	for tier: StringName in [&"high", &"low"]:
		for grade in [CraftGrade.S, CraftGrade.C]:
			var out := _play(_kit(grade, tier), SmeltingBots.perfect)
			var label := "kit %s, %s stations" % [CraftGrade.letter(grade), tier]
			check(not out.result.failed, "perfect play does not fail (%s): %s" % [label, out.result.fail_text])
			check(out.verdict.score >= 95.0, "perfect play scores about 100 (%s, got %.1f)" % [label, out.verdict.score])
			check_eq(out.verdict.grade, CraftGrade.S, "perfect play is an S (%s)" % label)


func test_typical_player_scores_lower_with_the_worst_kit() -> void:
	var best := _typical_mean(_kit(CraftGrade.S, &"high"))
	var worst := _typical_mean(_kit(CraftGrade.C, &"low"))
	check(best >= 80.0, "typical play with the S kit on High stations is an A (mean %.1f)" % best)
	check(worst >= 50.0, "typical play with the C kit on Low stations passes (mean %.1f)" % worst)
	check(best - worst >= 8.0, "the kit makes a clear difference (S/High %.1f vs C/Low %.1f)" % [best, worst])


func test_overheating_slumps_the_compacts() -> void:
	var out := _play(_kit(CraftGrade.C, &"low"), SmeltingBots.burner)
	check(out.result.failed, "pumping without stopping fails")
	check_eq(out.result.fail_reason, &"slumped", "the compacts slump")
	check(out.result.fail_text.contains("slumped"), "the review card says so: %s" % out.result.fail_text)
	check_eq(out.verdict.grade, CraftGrade.F, "an F")


func test_the_fire_still_needs_feeding() -> void:
	var out := _play(_kit(CraftGrade.C, &"low"), SmeltingBots.coal_forgetter)
	check(out.result.failed and out.result.fail_reason == &"fire_out", "never adding coal lets the fire die")


func test_speed_slider_does_not_change_the_score() -> void:
	var scores := []
	for speed in [1.0, 0.5]:
		scores.append(_play(_kit(CraftGrade.C, &"low", {"speed": speed, "seed": 3}), SmeltingBots.perfect).verdict.score)
	check_near(scores[1], scores[0], 1.5, "perfect play scores the same at 50% speed")


func test_config_changes_behaviour_without_code() -> void:
	var cfg := (DEF.config as SinteringConfig).duplicate() as SinteringConfig
	var base := _play(_kit(CraftGrade.S, &"high"), SmeltingBots.perfect)
	cfg.soak_seconds_per_compact *= 2.0
	var long := _play(_kit(CraftGrade.S, &"high", {"config": cfg}), SmeltingBots.perfect)
	check(long.result.seconds > base.result.seconds + 10.0, "a longer soak takes longer (%.1f s vs %.1f s)" % [long.result.seconds, base.result.seconds])
	cfg = (DEF.config as SinteringConfig).duplicate() as SinteringConfig
	cfg.sinter_ideal = 1350.0
	var g := _open({"config": cfg})
	check_near(g.ideal, 1350.0, 0.01, "the ideal comes from the config")
	g.queue_free()


## With the painted crucible art loaded, sintering must still show its tray of compacts, not
## the molten crucible (the painted crucible path used to return before the tray was drawn).
func test_sintering_never_shows_the_painted_crucible() -> void:
	var view := SinteringView.new()
	check(not view._draw_crucible_art(Rect2(0, 0, 100, 100), Color.WHITE), "sintering skips the crucible art")
	view.free()


## Stalker, Dec 15: coal has durability and needs the hammer to break; sintering reuses the
## furnace, so it gets the coal hammer too, from a neutral stand-in when the step lists none.
func test_sintering_breaks_coal_with_the_hammer() -> void:
	var game := _open(_kit(CraftGrade.C, &"low"))
	check(game.context.implements.has(&"hammer"), "the sinter step has a coal hammer")
	check(game.context.implement(&"hammer").missing, "the furnace's own (a stand-in; the step lists none)")
	check_near(game.hammer_power, 1.0, 0.0001, "a neutral hammer")
	var box := game.firebox
	var lump := box.add_piece(Vector2(box.width * 0.5, 6.0), 0.55)
	for i in 60:
		box.step(1.0 / 60.0)
	var blows := 0
	while box.pieces.has(lump) and blows < 8:
		check(game.start_hammer(lump.pos), "Shift + left click winds the hammer back")
		for i in 40:
			game.advance(1.0 / 60.0)
		game.release_hammer()
		for i in 20:
			game.advance(1.0 / 60.0)
		blows += 1
	check_eq(blows, 2, "two full blows break a big lump")
	check(game.lumps_broken >= 1, "it is counted")
	game.queue_free()


# R3 steady (Stalker, Dec 15): the coal hammer's Shift hint is on screen, and neither the shovel nor
# the hammer moves left and right by itself, in sintering too (it reuses the smelting furnace).
func test_the_hammer_hint_is_on_screen_and_nothing_drifts() -> void:
	SmeltingView.furnace_art_enabled = true
	var stage := Control.new()
	stage.size = Vector2(1920, 980)
	add_child(stage)
	var ctx := CraftBench.context(&"adamantite_billets", &"sinter", {"seed": 7, "kit_grade": CraftGrade.C, "station_tier": &"low"})
	var game := CraftBench.open(DEF.scene, ctx, stage) as SinteringMinigame
	var view: SmeltingView = game._view
	view.size = stage.size
	view._place_art()
	check(view is SinteringView, "the sintering view")
	check(view.bed_hint().begins_with("Hold Shift: hammer"), "the line under the furnace reads Hold Shift: hammer")
	check(Rect2(Vector2.ZERO, view.size).encloses(view.bed_hint_rect()), "on screen")
	check(game.guide_lines().any(func(l: String) -> bool: return l.contains("hold Shift")), "and the Guide says it")
	check(DEF.guide_text.contains("hold Shift"), "and so does the Guide page")
	check(view.hammer_draw_opts().get("straight", false), "the coal hammer comes straight down")
	# The shovel held still does not move sideways.
	var sh := game.shovel
	game.move_shovel(Vector2(30.0, game.cfg.bot_carry_y))
	for i in 120:
		game.advance(1.0 / 60.0)
	var x0 := sh.pos.x
	var drift := 0.0
	for i in 180:
		game.advance(1.0 / 60.0)
		drift = maxf(drift, absf(sh.pos.x - x0))
	check(drift <= 0.01, "a shovel held still stays put (moved %.3f)" % drift)
	stage.queue_free()


## "I want sintering to have no drift for now" (Stalker, December 16): the draught never pushes
## the heat, even with the worst furnace and bellows (where smelting's draught is strongest).
func test_sintering_has_no_drift_for_now() -> void:
	var game := _open({"station_tier": &"low", "kit_grade": CraftGrade.C})
	check_eq(game.draught_amplitude, 0.0, "no draught swing")
	for t in [0.0, 1.5, 3.0, 7.0, 11.0]:
		check_eq(game.draught_offset(t), 0.0, "no push at %.1f s" % t)
	game.queue_free()


## The painted compact states only read the simulation: they follow the soak bar and the slump
## meter, and the compacts glow only near the band.
func test_compact_states_follow_soak_heat_and_slump() -> void:
	var g := _open(_kit(CraftGrade.S, &"high"))
	var view := g._view as SinteringView
	g.melt = 0.0
	g.burn_seconds = 0.0
	g.temperature = g.band_min - 400.0
	var st := view.compact_states()
	check_eq(st.finished, 0.0, "nothing sintered at the start")
	check_eq(st.soaking, 0.0, "and no glow well below the band")
	check_eq(st.slumped, 0.0, "and no slump")
	g.melt = 1.0
	g.temperature = g.ideal
	g.burn_seconds = g.cfg.burn_seconds_to_fail * 0.5
	st = view.compact_states()
	check_eq(st.finished, 1.0, "a full soak shows the sintered compacts")
	check(st.soaking > 0.5, "they glow in the band")
	check_near(st.slumped, 0.5, 0.001, "the slump state follows the slump meter")
	g.queue_free()
