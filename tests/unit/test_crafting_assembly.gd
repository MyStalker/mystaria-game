extends TestCase
## The assembly minigame (BLACKSMITHING_DESIGN.md 9.5, features/crafting/MINIGAME_INTERFACE.md),
## played by scripted players through CraftBench.

const DEF := preload("res://features/crafting/minigames/assembly/minigame.tres")
const CONFIG := preload("res://data/config/crafting/assembly.tres")


func _ctx(recipe: StringName, kit: int, tier: StringName, extra: Dictionary = {}) -> CraftMinigameContext:
	var opts := {"kit_grade": kit, "station_tier": tier, "seed": 7}
	opts.merge(extra, true)
	return CraftBench.context(recipe, &"assemble", opts)


func _play(recipe: StringName, kit: int, tier: StringName, player: Callable, extra: Dictionary = {}) -> Dictionary:
	var ctx := _ctx(recipe, kit, tier, extra)
	var game := CraftBench.open(DEF.scene, ctx, self) as AssemblyMinigame
	var result := CraftBench.play(game, player)
	var verdict := CraftBench.judge(ctx.rules, result)
	var out := {"result": result, "score": verdict.score, "grade": verdict.grade, "blows": game.blows,
		"seat": game.seat, "tilt": game.tilt, "split": game.split, "fit": game.fit_name}
	game.queue_free()
	return out


func _typical_average(recipe: StringName, kit: int, tier: StringName, runs: int = 12) -> float:
	var total := 0.0
	for i in runs:
		total += _play(recipe, kit, tier, AssemblyBots.typical(i + 1), {"seed": i + 3}).score
	return total / runs


# --- Registration and the recipes -------------------------------------------------------------------

func test_registered_for_the_assemble_operation() -> void:
	CraftMinigames.reload()
	check(CraftMinigames.has_real(&"assemble"), "a real minigame is registered for assemble")
	check_eq(CraftMinigames.find(&"assemble").scene, DEF.scene, "assemble steps play the assembly scene")
	check(_ctx(&"boughsteel_pickaxe", CraftGrade.C, &"low").config is AssemblyConfig, "the step is handed the assembly config")


func test_assembly_is_a_played_step_with_a_hammer() -> void:
	for recipe: StringName in [&"boughsteel_pickaxe", &"boughsteel_hammer", &"boughsteel_shovel"]:
		var step := _ctx(recipe, CraftGrade.C, &"low").step
		check(not step.automatic, "%s: assembly is played, not automatic" % recipe)
		check(step.tools.has(&"hammer"), "%s: assembly uses the hammer" % recipe)


func test_each_item_picks_its_fit() -> void:
	check_eq(_play(&"boughsteel_pickaxe", CraftGrade.S, &"high", AssemblyBots.perfect()).fit, &"haft", "the pickaxe is hafted through the eye")
	check_eq(_play(&"boughsteel_hammer", CraftGrade.S, &"high", AssemblyBots.perfect()).fit, &"haft", "the hammer is hafted too")
	check_eq(_play(&"boughsteel_shovel", CraftGrade.S, &"high", AssemblyBots.perfect()).fit, &"tang", "the shovel goes on a tang")


# --- Design section 17 checks ------------------------------------------------------------------------

func test_perfect_player_scores_about_100_with_either_kit() -> void:
	for recipe: StringName in [&"boughsteel_pickaxe", &"boughsteel_shovel"]:
		var best := _play(recipe, CraftGrade.S, &"high", AssemblyBots.perfect())
		var worst := _play(recipe, CraftGrade.C, &"low", AssemblyBots.perfect())
		check(best.score >= 97.0, "%s, S kit on High: %.1f" % [recipe, best.score])
		check(worst.score >= 97.0, "%s, C kit on Low: %.1f" % [recipe, worst.score])
		check(worst.blows > best.blows, "%s: the C hammer needs more blows (%d against %d)" % [recipe, worst.blows, best.blows])


func test_typical_player_does_worse_with_the_c_kit() -> void:
	for recipe: StringName in [&"boughsteel_pickaxe", &"boughsteel_shovel"]:
		var s := _typical_average(recipe, CraftGrade.S, &"high")
		var c := _typical_average(recipe, CraftGrade.C, &"low")
		check(c < s, "%s: typical C kit %.1f is below S kit %.1f" % [recipe, c, s])
		check(s >= 90.0, "%s: assembly is the easiest step, a typical player gets an S with the S kit (%.1f)" % [recipe, s])
		check(c >= 75.0, "%s: and at least an A with the C kit (%.1f)" % [recipe, c])


func test_overcharging_every_blow_splits_the_handle() -> void:
	for recipe: StringName in [&"boughsteel_pickaxe", &"boughsteel_shovel"]:
		var out := _play(recipe, CraftGrade.C, &"low", AssemblyBots.basher())
		check(out.result.failed, "%s: always holding to full is an F" % recipe)
		check_eq(out.result.fail_reason, &"split", "%s: the handle split" % recipe)


func test_never_swinging_times_out() -> void:
	var out := _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", AssemblyBots.idler())
	check(out.result.failed, "doing nothing is an F")
	check_eq(out.result.fail_reason, &"timeout", "by timeout")


func test_half_speed_scores_the_same() -> void:
	var full := _play(&"boughsteel_pickaxe", CraftGrade.C, &"low", AssemblyBots.typical(4), {"speed": 1.0})
	var half := _play(&"boughsteel_pickaxe", CraftGrade.C, &"low", AssemblyBots.typical(4), {"speed": 0.5})
	check_near(half.score, full.score, 3.0, "half speed %.1f against full %.1f" % [half.score, full.score])


func test_config_changes_behaviour_without_code() -> void:
	var cfg := CONFIG.duplicate(true) as AssemblyConfig
	cfg.haft.seat_per_blow_best = 0.1
	var slow := _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", AssemblyBots.perfect(), {"config": cfg})
	var normal := _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", AssemblyBots.perfect())
	check(slow.blows > normal.blows * 2, "a smaller drive per blow takes more blows (%d against %d)" % [slow.blows, normal.blows])


# --- The mechanics ---------------------------------------------------------------------------------

func test_a_clean_blow_straightens_and_an_overcharged_one_cocks() -> void:
	var ctx := _ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high")
	var game := CraftBench.open(DEF.scene, ctx, self) as AssemblyMinigame
	game.tilt = 6.0
	game.strike({"charge": game.hammer.sweet_centre, "in_sweet": true, "power": 1.0, "shake": Vector2.ZERO})
	check(absf(game.tilt) < 6.0 * 0.5, "a clean blow took out most of the lean (%.2f)" % game.tilt)
	check_eq(game.clean_blows, 1, "and counts as clean")
	var before := game.split
	game.recover = 0.0
	game.strike({"charge": 1.0, "in_sweet": false, "power": 1.0, "shake": Vector2(0.5, 0.0)})
	check(game.tilt > 2.0, "a shaking blow landing right of centre leans the handle right (%.2f)" % game.tilt)
	check(game.split > before, "and starts to split it")
	game.queue_free()


func test_step_ends_once_home_and_overdriving_costs_precision() -> void:
	var ctx := _ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high")
	var game := CraftBench.open(DEF.scene, ctx, self) as AssemblyMinigame
	game.seat = 0.9
	game.strike({"charge": 1.0, "in_sweet": false, "power": 1.0, "shake": Vector2.ZERO})
	check(not game.running, "the step ended as soon as the head was home")
	check(game.result.precision_score < 0.8, "a full blow from 90 %% drove it well past home: precision %.2f" % game.result.precision_score)
	game.queue_free()


# --- In a real run ---------------------------------------------------------------------------------

func test_a_split_handle_keeps_the_head() -> void:
	var s := CraftSession.standalone({})
	CraftItems.add(s.inventory, &"boughsteel_pick_head_hardened", 1, CraftGrade.A)
	CraftItems.add(s.inventory, &"wooden_handle", 1)
	var run := s.start_run(&"boughsteel_pickaxe")
	check_eq(run.current().step.id, &"assemble", "the run starts at assembly")
	var ctx := run.begin_manual()
	check(ctx != null, "assembly can be started by hand: %s" % run.last_error)
	var result := CraftMinigameResult.new()
	result.failed = true
	result.fail_reason = &"split"
	var review := run.finish_manual(result)
	check_eq(review.grade, CraftGrade.F, "a split is an F")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_pick_head_hardened", CraftGrade.A), 1, "the grade A head comes back")
	check_eq(CraftItems.count(s.inventory, &"wooden_handle"), 0, "the handle is lost")
	check(review.scrap.is_empty(), "no metal is scrapped")


func test_the_head_grade_still_caps_the_tool() -> void:
	var s := CraftSession.standalone({})
	CraftItems.add(s.inventory, &"boughsteel_pick_head_hardened", 1, CraftGrade.B)
	CraftItems.add(s.inventory, &"wooden_handle", 1)
	var run := s.start_run(&"boughsteel_pickaxe")
	var ctx := run.begin_manual()
	var game := CraftBench.open(DEF.scene, ctx, self) as AssemblyMinigame
	var result := CraftBench.play(game, AssemblyBots.perfect())
	game.queue_free()
	var review := run.finish_manual(result)
	check_eq(review.earned_grade, CraftGrade.S, "a perfect fit earns an S")
	check_eq(review.grade, CraftGrade.B, "but the pickaxe is only as good as its B head")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_pickaxe", CraftGrade.B), 1, "a grade B pickaxe was made")
