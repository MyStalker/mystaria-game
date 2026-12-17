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
		# One tool quality for now (Dec 17): every kit swings the same hammer.
		check_eq(worst.blows, best.blows, "%s: every hammer needs the same blows" % recipe)


func test_typical_player_does_worse_with_the_c_kit() -> void:
	for recipe: StringName in [&"boughsteel_pickaxe", &"boughsteel_shovel"]:
		var s := _typical_average(recipe, CraftGrade.S, &"high")
		var c := _typical_average(recipe, CraftGrade.C, &"low")
		check(c < s, "%s: typical C kit %.1f is below S kit %.1f" % [recipe, c, s])
		check(s >= 90.0, "%s: assembly is the easiest step, a typical player gets an S with the S kit (%.1f)" % [recipe, s])
		check(c >= 75.0, "%s: and at least an A with the C kit (%.1f)" % [recipe, c])


## Changed Dec 15 (Stalker: "you cannot charge it too much here"): holding every blow to full used
## to shake the hammer and split the handle (an F). Now a full hold is just a full blow; the cost
## of never tapping is driving the last blow past home.
func test_holding_every_blow_to_full_overdrives_but_does_not_shake() -> void:
	var perfect := _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", AssemblyBots.perfect())
	var out := _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", AssemblyBots.basher())
	check(not out.result.failed, "always holding to full is no longer an F")
	check(out.seat > 1.0 + CONFIG.haft.seat_tolerance, "but the last full blow drives the head past home (%.2f)" % out.seat)
	check(out.score < perfect.score, "and scores below a finishing tap (%.1f against %.1f)" % [out.score, perfect.score])


func test_never_swinging_times_out() -> void:
	# Time limits are off for now (Dec 17, 2026); this checks the switch still works.
	var limits: CraftGradesConfig = load("res://data/config/crafting/grades.tres")
	limits.timeout_par_multiple = 3.0
	var out := _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", AssemblyBots.idler())
	check(out.result.failed, "doing nothing is an F")
	check_eq(out.result.fail_reason, &"timeout", "by timeout")
	limits.timeout_par_multiple = 0.0


func test_half_speed_scores_the_same() -> void:
	var full := _play(&"boughsteel_pickaxe", CraftGrade.C, &"low", AssemblyBots.typical(4), {"speed": 1.0})
	var half := _play(&"boughsteel_pickaxe", CraftGrade.C, &"low", AssemblyBots.typical(4), {"speed": 0.5})
	check_near(half.score, full.score, 3.0, "half speed %.1f against full %.1f" % [half.score, full.score])


func test_config_changes_behaviour_without_code() -> void:
	var cfg := CONFIG.duplicate(true) as AssemblyConfig
	cfg.haft.seat_per_blow_best = 0.1
	cfg.haft.seat_per_blow_worst = 0.07
	var slow := _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", AssemblyBots.perfect(), {"config": cfg})
	var normal := _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", AssemblyBots.perfect())
	check(slow.blows > normal.blows * 2, "a smaller drive per blow takes more blows (%d against %d)" % [slow.blows, normal.blows])


# --- The mechanics ---------------------------------------------------------------------------------

## A game whose blows add no random bend, so a test can see exactly what one blow does.
func _steady_game(kit: int = CraftGrade.S, tier: StringName = &"high") -> AssemblyMinigame:
	var cfg: AssemblyConfig = (DEF.config as AssemblyConfig).duplicate(true)
	cfg.haft.bend_per_blow_degrees = 0.0
	cfg.haft.start_bend_degrees = 0.0
	var ctx := _ctx(&"boughsteel_pickaxe", kit, tier, {"config": cfg})
	return CraftBench.open(DEF.scene, ctx, self) as AssemblyMinigame


## One blow applied at once (as it lands), `charge` 1 (full) by default.
func _blow(game: AssemblyMinigame, charge: float = 1.0) -> Dictionary:
	game.recover = 0.0
	return game.strike({"charge": charge, "in_sweet": game.hammer.in_sweet(charge), "power": game.hammer.power_share(charge), "shake": Vector2.ZERO})


## Changed Dec 15: there is no overcharge shake to cock the handle any more; a blow that lands
## right of the handle's top (aimed there) does it instead, and nothing splits.
func test_a_square_full_blow_straightens_and_an_off_square_one_cocks() -> void:
	var game := _steady_game()
	game.tilt = 6.0
	game.set_aim(game.handle_top())
	_blow(game)
	check(absf(game.tilt) < 6.0 * 0.5, "a square full blow took out most of the lean (%.2f)" % game.tilt)
	check_eq(game.clean_blows, 1, "and counts as clean")
	game.set_aim(game.handle_top() + 0.5)
	_blow(game)
	check(game.tilt < -2.0, "a blow landing right of the handle's top pushes it over to the left (%.2f)" % game.tilt)
	check_near(game.split, 0.0, 0.0001, "and full blows do not split it")
	game.queue_free()


func test_each_blow_bends_the_handle_less_as_it_goes_home() -> void:
	var cfg: AssemblyConfig = (DEF.config as AssemblyConfig).duplicate(true)
	cfg.haft.start_bend_degrees = 0.0
	var ctx := _ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high", {"config": cfg})
	var game := CraftBench.open(DEF.scene, ctx, self) as AssemblyMinigame
	check_near(game.tilt, 0.0, 0.0001, "no starting bend in this config")
	game.straighten = 0.0
	game.set_aim(0.0)
	var info := _blow(game, 0.3)
	var first := absf(info.tilt)
	check(first >= cfg.haft.bend_per_blow_degrees * 0.5 - 0.0001, "a blow bends the handle (%.2f degrees)" % first)
	game.seat = 0.95
	game.tilt = 0.0
	game.set_aim(0.0)
	info = _blow(game, 0.0)
	check(absf(info.tilt) < first, "a blow near home bends it less (%.2f against %.2f)" % [absf(info.tilt), first])
	game.queue_free()


func test_missing_the_top_leans_it_further_or_overcorrects() -> void:
	var game := _steady_game()
	game.tilt = 5.0
	game.set_aim(0.0)
	var short := _blow(game, 0.2)
	check(game.tilt > 5.0, "leaving the hammer in the middle hits the near side: it leans further (%.2f)" % game.tilt)
	check(not short.square, "and is not square")
	game.tilt = 5.0
	game.set_aim(game.handle_top() + 0.5)
	var far := _blow(game, 0.2)
	check(game.tilt < 0.0, "moving the hammer too far overcorrects it past straight (%.2f)" % game.tilt)
	check(far.overcorrected, "and says so")
	game.tilt = 5.0
	game.set_aim(game.handle_top())
	var square := _blow(game)
	check(square.square and absf(game.tilt) < 5.0, "right over the top it hits square and comes back toward the centre (%.2f)" % game.tilt)
	game.queue_free()


func test_perfect_aim_converges_on_straight() -> void:
	for recipe: StringName in [&"boughsteel_pickaxe", &"boughsteel_shovel"]:
		var out := _play(recipe, CraftGrade.C, &"a", AssemblyBots.perfect())
		check(out.score >= 95.0, "%s: square, clean blows end straight with the C kit on the A forge (%.1f)" % [recipe, out.score])


## Changed Dec 15: the hammer has no sweet spot any more, so the forge only widens the square
## window.
func test_a_better_forge_widens_the_square_window() -> void:
	var c := _steady_game(CraftGrade.B, &"c")
	var a := _steady_game(CraftGrade.B, &"a")
	var s := _steady_game(CraftGrade.B, &"s")
	check(c.square_tolerance < a.square_tolerance and a.square_tolerance < s.square_tolerance, "square window C < A < S forge")
	for g in [c, a, s]:
		check(g.hammer.no_overcharge, "the hammer has no sweet spot or overcharge")
		g.queue_free()


func test_the_blow_lands_after_the_swing_not_on_release() -> void:
	check(ResourceLoader.exists("res://features/crafting/audio/cues/craft_assemble_hit.tres"), "the hit sound cue exists")
	var game := _steady_game()
	var struck := []
	game.blow_struck.connect(func(info: Dictionary) -> void: struck.append(info))
	game.set_aim(game.handle_top())
	check(game.hold_hammer(), "the hammer can be wound back")
	_advance(game, game.hammer.fill_seconds * 1.1)
	game.set_aim(game.handle_top() - game.drift_offset())
	var swing := game.release_hammer()
	check(not swing.is_empty() and game.hammer.swinging, "letting go starts the swing down")
	check_eq(game.blows, 0, "nothing lands on release")
	check_near(game.seat, 0.0, 0.0001, "the handle has not moved")
	check(not game.hold_hammer(), "and the hammer cannot be wound back mid-swing")
	# Moving the hammer mid-swing does not move the blow: it lands where it was let go.
	var aimed := game.aim
	game.set_aim(aimed + 0.6)
	_advance(game, game.cfg.swing_seconds * 0.5)
	check_eq(game.blows, 0, "halfway down: still nothing")
	_advance(game, game.cfg.swing_seconds * 0.5 + 0.02)
	check_eq(struck.size(), 1, "the blow lands at the end of the swing")
	check(game.seat > 0.0, "and drives the handle")
	check(struck[0].square, "where the hammer was when it was let go")
	game.queue_free()


func _advance(game: CraftMinigame, seconds: float) -> void:
	var t := 0.0
	while t < seconds - 0.00001:
		game.advance(1.0 / 120.0)
		t += 1.0 / 120.0


# --- The hammer (Stalker, Dec 15: charge, pull back, swing; no overcharge; weak swings do less) ----

func test_the_hammer_pulls_back_with_the_charge() -> void:
	var game := _steady_game()
	var rest := CraftHammerView.pose_for(game.hammer)
	game.hold_hammer()
	var last := rest
	var last_dist := CraftHammerView.face_point(Vector2.ZERO, rest, 100.0).length()
	for i in 4:
		_advance(game, game.hammer.fill_seconds * 0.25)
		var pose := CraftHammerView.pose_for(game.hammer)
		var dist := CraftHammerView.face_point(Vector2.ZERO, pose, 100.0).length()
		check(pose > last, "held longer, it pulls back further (%.2f after %.2f)" % [pose, last])
		check(dist > last_dist, "the head swings further from the handle's top (%.0f after %.0f)" % [dist, last_dist])
		last = pose
		last_dist = dist
	check_near(last, 1.0, 0.02, "fully back at a full charge")
	game.queue_free()


func test_holding_at_full_has_no_penalty() -> void:
	var game := _steady_game(CraftGrade.C, &"low")
	game.set_aim(game.handle_top())
	game.hold_hammer()
	_advance(game, game.hammer.fill_seconds * 4.0)
	check_near(game.hammer.charge, 1.0, 0.0001, "the charge holds at full")
	check(game.hammer.shake_offset() == Vector2.ZERO, "the hammer does not shake")
	# Lead the C hammer's visible drift so the blow lands square.
	game.set_aim(game.handle_top() - game.drift_offset())
	game.release_hammer()
	_advance(game, game.cfg.swing_seconds + 0.02)
	check_eq(game.blows, 1, "the blow landed")
	check_near(game.split, 0.0, 0.0001, "no split from a long hold")
	check_near(game.seat, game.drive_full, 0.0001, "and it drove a full blow")
	game.queue_free()


func test_a_weak_swing_drives_much_less() -> void:
	var game := _steady_game()
	game.set_aim(game.handle_top())
	var weak := _blow(game, 0.5)
	game.seat = 0.0
	var full := _blow(game)
	check_near(full.drive, game.drive_full, 0.0001, "a full blow drives a full step")
	check_near(weak.drive, full.drive * 0.25, 0.0001, "half a charge drives a quarter as far")
	check_near(game.charge_for(game.drive_full * 0.25), 0.5, 0.0001, "and the finishing-tap mark knows it")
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


func test_a_crude_hammer_drifts_visibly_and_can_be_led() -> void:
	# Sway is off outside smelting (Dec 17); this checks the switch still works when turned on.
	var best := _steady_game(CraftGrade.S, &"high")
	var worst := _steady_game(CraftGrade.C, &"low")
	check_near(best.drift_offset(), 0.0, 0.0001, "no hammer drifts by default")
	worst.hammer_drift = 0.25 * worst.context.sway(&"hammer")
	var seen := 0.0
	for i in 70:
		seen = maxf(seen, absf(worst.drift_offset(i / 60.0)))
	check(seen > worst.square_tolerance, "the C hammer drifts further than the square window (%.2f)" % seen)
	worst.set_aim(worst.handle_top() - worst.drift_offset())
	worst.hold_hammer()
	_advance(worst, worst.hammer.fill_seconds * 1.2)
	worst.set_aim(worst.handle_top() - worst.drift_offset())
	worst.release_hammer()
	var struck := []
	worst.blow_struck.connect(func(info: Dictionary) -> void: struck.append(info))
	_advance(worst, worst.cfg.swing_seconds + 0.02)
	check(struck.size() == 1 and struck[0].square, "leading the drift lands it square")
	best.queue_free()
	worst.queue_free()
