extends TestCase
## The quenching minigame (BLACKSMITHING_DESIGN.md section 9.4), driven by scripted players
## through CraftBench. Covers the checks every minigame owes (design section 17) and the physics
## rework: a block-built head that hardens part by part, open air as the default cooling, the
## head as a weighted object in the tongs, and sloshing, spilling, boiling buckets.

const DEF := preload("res://features/crafting/minigames/quenching/minigame.tres")
const SEEDS := 10


func _context(kit: int, tier: StringName, options: Dictionary = {}) -> CraftMinigameContext:
	var o := {"kit_grade": kit, "station_tier": tier, "seed": 7}
	o.merge(options, true)
	return CraftBench.context(&"boughsteel_pickaxe", &"quench", o)


func _open(kit: int = CraftGrade.S, tier: StringName = &"high", options: Dictionary = {}) -> QuenchingMinigame:
	return CraftBench.open(DEF.scene, _context(kit, tier, options), self) as QuenchingMinigame


func _play(ctx: CraftMinigameContext, bot: Object) -> Dictionary:
	var game := CraftBench.open(DEF.scene, ctx, self) as QuenchingMinigame
	var result := CraftBench.play(game, bot.play)
	var verdict := CraftBench.judge(ctx.rules, result)
	var out := {"result": result, "score": verdict.score, "grade": verdict.grade, "summary": game.block_summary(),
		"stress": game.stress, "game_oil_left": game.oil_left, "hardness": Array(game.blk_hard)}
	game.queue_free()
	return out


func _score(kit: int, tier: StringName, bot: Object, options: Dictionary = {}) -> Dictionary:
	return _play(_context(kit, tier, options), bot)


func _typical_average(kit: int, tier: StringName, medium: StringName = &"") -> float:
	var total := 0.0
	for s in SEEDS:
		total += _score(kit, tier, QuenchingBots.Typical.new(s + 1, medium)).score
	return total / SEEDS


## Steps the minigame with nobody playing.
func _wait(game: QuenchingMinigame, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		game.advance(1.0 / 60.0)


## Grabs the head at `at` and carries it above the oil, then lowers it until `rows` rows from the
## bottom are under (0 = just above the surface).
func _hold_over_oil(game: QuenchingMinigame, at: Vector2) -> void:
	check(game.grab(at), "the head can be grabbed")
	game.move_tongs(Vector2(QuenchingMinigame.BUCKET_HOME_X, 250))
	_wait(game, 2.5)


# --- Registration and scoring -------------------------------------------------------------------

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
		check(out.score >= 95.0, label + ": perfect play scores about 100 (got %.1f)" % out.score)
		check_eq(out.grade, CraftGrade.S, label + ": grade is never capped by tools or stations")
		check_eq(out.summary.band, out.hardness.size(), label + ": every one of the %d blocks ends in the green band" % out.hardness.size())


func test_typical_player_scores_well_and_the_c_kit_is_never_easier() -> void:
	# Quenching is deliberately forgiving (the green-band and neighbour settings), so a typical
	# player absorbs most of what the worse tongs and tank add; the extra bob and boiling still
	# show and still cost a careless player.
	var best := _typical_average(CraftGrade.S, &"high")
	var worst := _typical_average(CraftGrade.C, &"low")
	check(best >= 88.0, "typical player with the S kit on High stations: a high A or an S (avg %.1f)" % best)
	check(worst >= 80.0, "the forgiving rules carry a typical player with the C kit too (avg %.1f)" % worst)
	check(worst <= best + 1.0, "the C kit is never easier (%.1f against %.1f)" % [worst, best])


func test_water_is_allowed_but_plays_worse_for_boughsteel() -> void:
	var oil := _typical_average(CraftGrade.S, &"high")
	var water := _typical_average(CraftGrade.S, &"high", &"water")
	check(water < oil - 10.0, "a typical player does clearly worse in water (%.1f against %.1f in oil)" % [water, oil])
	var perfect_water := _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new(&"water"))
	check(not perfect_water.result.failed, "water is a legal choice")
	check(perfect_water.score < _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new()).score - 5.0, "even perfect play scores clearly less in water than in oil")
	check(perfect_water.result.notes.has("Cooled in: water."), "the review names the water")


func test_every_listed_failure_is_an_f() -> void:
	# Time limits are off for now (Dec 17, 2026); this checks the switch still works.
	var limits: CraftGradesConfig = load("res://data/config/crafting/grades.tres")
	limits.timeout_par_multiple = 3.0
	var routes := {
		&"crack": &"cracked",      # whole head held under water: the stress gauge fills
		&"early": &"too_soft",     # lifted out far too soon
		&"late": &"too_hard",      # held under until every part is brittle
		&"air": &"too_soft",       # never dipped: open air does not harden Boughsteel
		&"cold": &"too_soft",      # every part went below 800 degrees before it was dipped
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
	var air := _score(CraftGrade.S, &"high", QuenchingBots.Bad.new(&"air"))
	check(air.result.fail_text.contains("open air"), "the air failure says why: " + air.result.fail_text)
	limits.timeout_par_multiple = 0.0


func test_speed_slider_gives_the_same_score() -> void:
	for make in [func() -> Object: return QuenchingBots.Perfect.new(), func() -> Object: return QuenchingBots.Typical.new(1)]:
		for kit in [CraftGrade.S, CraftGrade.C]:
			var tier := &"high" if kit == CraftGrade.S else &"low"
			var full := _score(kit, tier, make.call(), {"speed": 1.0})
			var half := _score(kit, tier, make.call(), {"speed": 0.5})
			check_near(half.score, full.score, 5.0, "50%% speed scores as 100%% (kit %s)" % CraftGrade.letter(kit))
			check_near(half.result.seconds, full.result.seconds, 2.0, "and takes about the same minigame seconds")


func test_the_chisel_quenches_too() -> void:
	var ctx := CraftBench.context(&"boughsteel_chisel", &"quench", {"kit_grade": CraftGrade.S, "station_tier": &"high", "seed": 7})
	var game := CraftBench.open(DEF.scene, ctx, self) as QuenchingMinigame
	check_eq(game.shape_name, &"chisel", "the chisel's head is its own shape")
	var result := CraftBench.play(game, QuenchingBots.Perfect.new().play)
	check(not result.failed, "a perfect chisel quench succeeds")
	check(CraftBench.judge(ctx.rules, result).score >= 90.0, "and scores an S")
	game.queue_free()


# --- The head: blocks, open air, per-part hardening ---------------------------------------------

func test_the_head_is_large_and_built_from_blocks() -> void:
	var game := _open()
	check_eq(game.shape_name, &"pickaxe_head", "the pickaxe's quench uses the pickaxe head shape")
	# The crescent traced from Morrie's cold art (Dec 17, 2026).
	check_eq(game.block_count(), 34, "the head is 34 blocks")
	var lo := INF
	var hi := -INF
	for i in game.block_count():
		lo = minf(lo, game.block_world(i).x)
		hi = maxf(hi, game.block_world(i).x)
	check(hi - lo > 0.3 * QuenchingMinigame.WORLD.x, "the head spans a third of the scene (%.0f of %.0f)" % [hi - lo, QuenchingMinigame.WORLD.x])
	var thin := 0
	var thick := 0
	for i in game.block_count():
		thin += 1 if game.blk_thick[i] == 1 else 0
		thick += 1 if game.blk_thick[i] == 3 else 0
	check(thin == 12 and thick == 13, "thin tips and a thick middle (%d thin, %d thick)" % [thin, thick])
	var tip_thick := [game.blk_thick[0], game.blk_thick[game.block_count() - 1]]
	check(tip_thick == [1, 1], "both ends of the crescent are thin")
	game.queue_free()


func test_open_air_is_the_default_cooling_not_a_bucket() -> void:
	check_eq(QuenchingMinigame.MEDIA, [&"oil", &"water"] as Array[StringName], "there are only the oil and water buckets")
	var game := _open()
	check_eq(game.hold, QuenchingMinigame.Hold.RESTING, "the head starts resting")
	check_eq(game.rest_on, &"shelf", "on the shelf")
	var start := game.blk_temp[0]
	_wait(game, 3.0)
	check(game.blk_temp[0] < start - 10.0, "it cools in open air while it waits (%.0f to %.0f)" % [start, game.blk_temp[0]])
	var hardest := 0.0
	for h in game.blk_hard:
		hardest = maxf(hardest, h)
	check_near(hardest, 0.0, 0.001, "open air does not harden it")
	var thin_drop := 950.0 - game.blk_temp[game.blk_thick.find(1)]
	var thick_drop := 950.0 - game.blk_temp[game.blk_thick.find(3)]
	check(thin_drop > thick_drop, "the thin tips cool faster than the thick middle (%.0f against %.0f)" % [thin_drop, thick_drop])
	game.queue_free()


func test_only_the_parts_under_the_liquid_harden_and_thin_parts_harden_faster() -> void:
	var game := _open()
	_hold_over_oil(game, game.balance_point())
	# Lower until the tip of the blade (the three bottom rows) is under, and no further.
	var bottom := -INF
	for i in game.block_count():
		bottom = maxf(bottom, game.blk_local[i].y)
	var tip_blocks: Array[int] = []
	var thick_blocks: Array[int] = []
	for i in game.block_count():
		if game.blk_local[i].y > bottom - game.cfg.cell_size * 2.5:
			tip_blocks.append(i)
		elif game.blk_thick[i] == 3:
			thick_blocks.append(i)
	var top := INF
	for i in tip_blocks:
		top = minf(top, game.block_from_grip(i, 0.0).y - game.cfg.cell_size * 0.5)
	# The level rises as the head goes in, so keep following it, like a player would.
	for i in 120:
		game.move_tongs(Vector2(QuenchingMinigame.BUCKET_HOME_X, game.level_y(&"oil") - top - 2.0))
		game.advance(1.0 / 60.0)
	var tips := 0.0
	for i in tip_blocks:
		tips += game.blk_hard[i] / tip_blocks.size()
	var middle := 0.0
	for i in thick_blocks:
		middle = maxf(middle, game.blk_hard[i])
	check(tips > 25.0, "the dipped tips harden (%.1f)" % tips)
	check(middle < tips * 0.5, "the middle, still in the air, only takes a little from its dipped neighbours (%.1f against %.1f)" % [middle, tips])
	var dipped_share := float(tip_blocks.size()) / game.block_count()
	check(game.bucket(&"oil").head_share > dipped_share * 0.6, "the oil tank knows how much of the head is in it (%.2f of %.2f)" % [game.bucket(&"oil").head_share, dipped_share])
	var thin_rate := game.cfg.thickness_hardening(1)
	var thick_rate := game.cfg.thickness_hardening(3)
	check(thin_rate > thick_rate, "a thin block hardens faster than a thick one (%.1f against %.1f)" % [thin_rate, thick_rate])
	game.queue_free()


func test_a_part_left_too_long_in_open_air_can_no_longer_harden() -> void:
	var game := _open()
	for i in game.block_count():
		game.blk_temp[i] = 805.0
	_wait(game, 2.0)
	var missed: int = game.block_summary().missed
	check(missed > 0, "parts that drop below 800 before being dipped are marked (%d)" % missed)
	for i in game.block_count():
		if not game.can_harden(i):
			game.blk_sub[i] = 1.0
			game.blk_medium[i] = &"oil"
			check_near(game.hardening_per_second(i), 0.0, 0.001, "a part that went cold cannot harden even when dipped")
			break
	game.queue_free()


# --- Forgiveness: neighbours, the green band, grading -------------------------------------------

## Finishes a fresh game with the given hardness for every block (in order) and returns the verdict.
func _grade_with(hardness: Array) -> Dictionary:
	var ctx := _context(CraftGrade.S, &"a")
	var game := CraftBench.open(DEF.scene, ctx, self) as QuenchingMinigame
	for i in game.block_count():
		game.blk_hard[i] = hardness[i % hardness.size()]
	game.media_used.append(&"oil")
	game.finish()
	var verdict := CraftBench.judge(ctx.rules, game.result)
	var out := {"result": game.result, "score": verdict.score, "grade": verdict.grade}
	game.queue_free()
	return out


func test_a_quenching_block_hardens_its_neighbours_but_hardly_a_green_one() -> void:
	var game := _open()
	# Block 15 (a thin arm block) sits under block 7's neighbour column; find a touching pair.
	var a := game.pairs[0]
	var c := game.pairs[1]
	game.blk_sub[a] = 1.0
	game.blk_medium[a] = &"oil"
	var before := game.blk_hard[c]
	game._step_heat(0.5)
	var plain := game.blk_hard[c] - before
	check(plain > 0.5, "a neighbour out of the liquid hardens a little with it (%.2f)" % plain)
	game.blk_hard[c] = game.cfg.target_centre
	game.blk_sub[a] = 1.0
	game.blk_medium[a] = &"oil"
	game._step_heat(0.5)
	var green := game.blk_hard[c] - game.cfg.target_centre
	check(green < plain * 0.2, "a neighbour already in the green barely changes (%.3f against %.2f)" % [green, plain])
	game.queue_free()


func test_metal_in_the_green_is_slow_to_change() -> void:
	var game := _open()
	game.blk_sub[0] = 1.0
	game.blk_medium[0] = &"oil"
	game.blk_hard[0] = 40.0
	var soft_rate := game.hardening_per_second(0)
	game.blk_hard[0] = game.cfg.target_centre
	var green_rate := game.hardening_per_second(0)
	check_near(green_rate, soft_rate * game.cfg.green_hardening_share, 0.01, "on the centre line a block hardens at green_hardening_share of its pace")
	game.queue_free()


func test_mostly_green_is_never_an_f_and_grades_rise_with_it() -> void:
	var c := (DEF.config as QuenchingConfig)
	var perfect := _grade_with([c.target_centre])
	check_eq(perfect.grade, CraftGrade.S, "every part on the centre line is an S (%.1f)" % perfect.score)
	var near := _grade_with([c.target_centre, c.target_centre, c.target_centre + 5.0, c.target_centre - 6.0])
	check(near.grade >= CraftGrade.A, "every part in the green but off centre is at least an A (%.1f)" % near.score)
	# Two thirds in the green, the rest just short of it.
	var mostly := _grade_with([c.target_centre, c.target_centre, c.acceptable_min - 5.0])
	check(not mostly.result.failed, "mostly green with the rest not quite there is not an F")
	check(mostly.grade >= CraftGrade.B, "it is at least a B (%.1f)" % mostly.score)
	var mostly_hard := _grade_with([c.target_centre, c.target_centre, c.acceptable_max + 4.0])
	check(mostly_hard.grade >= CraftGrade.B, "the same with a few parts over-hard (%.1f)" % mostly_hard.score)
	var poor := _grade_with([c.target_centre, c.acceptable_min - 10.0])
	check(poor.result.failed, "half too soft is still an F")


func test_shift_locks_the_angle_but_the_head_still_moves() -> void:
	var game := _open()
	_hold_over_oil(game, game.block_world(23))  # an end grab: it wants to swing
	game.set_steady(true)
	var pivot := game.pivot
	var angle := game.theta
	game.move_tongs(pivot + Vector2(200, 100))
	game.set_turn(1)
	_wait(game, 1.0)
	game.set_turn(0)
	check(game.pivot.distance_to(pivot) > 50.0, "the head still follows the mouse while Shift is held")
	check_near(game.theta, angle, 0.001, "A and D do not turn it and it does not swing")
	game.set_steady(false)
	game.set_turn(1)
	_wait(game, 0.5)
	game.set_turn(0)
	check(absf(game.theta - angle) > 0.05, "let go of Shift and A and D turn it again")
	game.queue_free()


func test_the_parts_show_only_with_shift_and_empty_tongs() -> void:
	var game := _open()
	check(not game.inspecting, "the parts are hidden by default")
	game.set_inspecting(true)
	check(game.inspecting, "Shift with empty tongs shows the parts")
	game.set_inspecting(false)
	check(game.grab(game.block_world(12)), "the head can be grabbed")
	game.set_inspecting(true)
	check(not game.inspecting, "while the head is held, Shift never shows the parts")
	# Shift held down through a grab and a let-go: hidden while held, shown again after.
	game.release()
	var shift := InputEventKey.new()
	shift.physical_keycode = KEY_SHIFT
	shift.pressed = true
	game._unhandled_input(shift)
	check(game.inspecting, "pressing Shift with empty tongs shows the parts")
	check(game.grab(game.block_world(12)), "the head can be grabbed again")
	check(not game.inspecting, "grabbing the head hides them")
	game.release()
	check(game.inspecting, "letting go with Shift still down shows them again")
	shift = shift.duplicate()
	shift.pressed = false
	game._unhandled_input(shift)
	check(not game.inspecting, "letting go of Shift hides them")
	game.queue_free()


func test_s_needs_98_percent_accuracy_and_half_green_half_yellow_is_an_a() -> void:
	var c: QuenchingConfig = DEF.config
	var yellow := (c.acceptable_min + c.target_min) * 0.5
	var all_green := _grade_with([c.target_min + 1.0, c.target_max - 1.0, c.target_centre])
	check_eq(all_green.grade, CraftGrade.S, "every part in the green, even near the edges, is an S (%.1f)" % all_green.score)
	var half := _grade_with([c.target_centre, yellow])
	check_eq(half.grade, CraftGrade.A, "half green and half yellow is an A (%.1f)" % half.score)
	var game := _open(CraftGrade.S, &"a")
	var n := game.block_count()
	game.queue_free()
	# Every green part scores full marks; S needs 98 % accuracy, so one part just into the yellow
	# still allows it and three do not.
	var allowed := 1
	var few: Array = []
	var many: Array = []
	for i in n:
		few.append(c.target_max + 2.0 if i < allowed else c.target_centre)
		many.append(c.target_max + 2.0 if i < allowed + 2 else c.target_centre)
	var few_out := _grade_with(few)
	check_eq(few_out.grade, CraftGrade.S, "%d of %d parts just out of the green still allows an S (%.1f, accuracy %.3f)" % [allowed, n, few_out.score, few_out.result.precision_score])
	var many_out := _grade_with(many)
	check_eq(many_out.grade, CraftGrade.A, "%d out of the green is under 98%% accuracy: capped at A (%.1f, accuracy %.3f)" % [allowed + 2, many_out.score, many_out.result.precision_score])


func test_a_better_forge_widens_the_green_band() -> void:
	var a := _open(CraftGrade.S, &"a")
	var s := _open(CraftGrade.S, &"s")
	var cc := _open(CraftGrade.S, &"c")
	var wa := a.cfg.target_max - a.cfg.target_min
	check(s.cfg.target_max - s.cfg.target_min > wa, "the S forge's green band is wider than the A forge's")
	check(cc.cfg.target_max - cc.cfg.target_min < wa, "the C forge's green band is narrower")
	check_eq(a.cfg.target_min, (DEF.config as QuenchingConfig).target_min, "the A forge plays as configured")
	for g in [a, s, cc]:
		g.queue_free()


func test_grabbing_the_middle_balances_and_grabbing_an_end_sags() -> void:
	var game := _open()
	_hold_over_oil(game, game.balance_point())
	check(absf(rad_to_deg(game.theta)) < 2.0, "grabbed at the balance point it hangs level (%.1f deg)" % rad_to_deg(game.theta))
	game.queue_free()
	var sags := {}
	for kit in [CraftGrade.S, CraftGrade.C]:
		var g := _open(kit, &"high")
		_hold_over_oil(g, g.block_world(23))  # the left tip
		sags[kit] = absf(rad_to_deg(g.theta))
		check(sags[kit] > 20.0, "kit %s: grabbed by one end, the other half dips down (%.0f deg)" % [CraftGrade.letter(kit), sags[kit]])
		g.queue_free()
	# One tool quality for now (Dec 17): every pair of tongs grips the same.
	check_near(sags[CraftGrade.C], sags[CraftGrade.S], 0.5, "every pair of tongs grips alike (%.0f against %.0f deg)" % [sags[CraftGrade.C], sags[CraftGrade.S]])


func test_the_head_has_weight_and_momentum() -> void:
	var game := _open()
	# Grab a part above the balance point, so the weight hangs below the tongs.
	var above := game.balance_point() + Vector2(0.0, -game.cfg.cell_size)
	var grip := game.balance_point()
	for i in game.block_count():
		if game.block_world(i).distance_to(above) < grip.distance_to(above):
			grip = game.block_world(i)
	check(game.grab(grip), "grabbed")
	check(game.mass > 0.9, "the pickaxe head has weight (%.2f)" % game.mass)
	game.move_tongs(game.pivot + Vector2(400, 0))
	_wait(game, 0.1)
	check(game.pivot.distance_to(game.tongs_target) > 100.0, "the hand cannot teleport the head: it accelerates")
	var swing := 0.0
	for i in 60:
		game.advance(1.0 / 60.0)
		swing = maxf(swing, absf(game.omega))
	check(swing > 0.2, "a quick move swings it in the tongs (%.2f rad/s)" % swing)
	game.release()
	var y := game.body_pos.y
	_wait(game, 0.2)
	check(game.body_pos.y > y + 5.0, "let go, it falls")
	game.queue_free()


func test_a_and_d_turn_the_held_head_and_slide_the_buckets_otherwise() -> void:
	var game := _open()
	# Nothing held: D slides the buckets, building up speed the longer it is held.
	game.set_scroll(-1)
	_wait(game, 0.3)
	var early := absf(game.rail_vel)
	_wait(game, 0.4)
	check(absf(game.rail_vel) > early + 100.0, "the buckets build up speed the longer A is held (%.0f then %.0f)" % [early, absf(game.rail_vel)])
	check(game.rail_offset < -50.0, "A slides them left (%.0f)" % game.rail_offset)
	game.set_scroll(0)
	_wait(game, 1.5)
	check_near(game.rail_vel, 0.0, 0.01, "they coast to a stop once let go")
	# Held: A and D turn the head instead.
	check(game.grab(game.balance_point()), "grabbed")
	var rail := game.rail_offset
	game.set_scroll(1)
	game.set_turn(1)
	_wait(game, 0.5)
	game.set_turn(0)
	game.set_scroll(0)
	check_near(game.rail_offset, rail, 0.01, "the buckets stay put while the head is held")
	check(rad_to_deg(game.theta_target) >= 55.0, "D turns the head gradually (%.0f deg after half a second)" % rad_to_deg(game.theta_target))
	var deg := rad_to_deg(game.theta_target)
	check_near(deg, snappedf(deg, game.cfg.turn_snap_degrees), 0.01, "and settles on a whole step when let go (%.2f deg)" % deg)
	game.queue_free()


func test_tongs_bob_is_visible_and_can_be_cancelled() -> void:
	# The bob is off by default (no sway outside smelting, Dec 17); every pair of tongs holds still.
	var best := _open(CraftGrade.S)
	check_near(best.sway_amplitude, 0.0, 0.001, "tongs hold the head still by default")
	check_near(best.grip_strength, best.cfg.grip_share_worst_tongs, 0.001, "and grip at the one standard quality")
	best.queue_free()
	# Switched back on, the bob still works and can be cancelled.
	var on := (DEF.config as QuenchingConfig).duplicate() as QuenchingConfig
	on.tongs_bob_max = 18.0
	var game := _open(CraftGrade.C, &"low", {"config": on})
	check_near(game.sway_amplitude, game.cfg.tongs_bob_max, 0.001, "switched on, tongs bob up to tongs_bob_max")
	check_near(game.grip_strength, game.cfg.grip_share_worst_tongs, 0.001, "and grip more loosely")
	check(game.grab(game.balance_point()), "grabbed")
	var hold := game.pivot
	var lo := INF
	var hi := -INF
	for i in 180:
		game.move_tongs(hold)
		game.advance(1.0 / 60.0)
		if i > 60:
			lo = minf(lo, game.pivot.y)
			hi = maxf(hi, game.pivot.y)
	check(hi - lo > 10.0, "held still, the head visibly bobs (%.1f)" % (hi - lo))
	lo = INF
	hi = -INF
	for i in 180:
		game.move_tongs(hold - game.drift_at(game.elapsed() + 1.0 / 60.0))
		game.advance(1.0 / 60.0)
		if i > 60:
			lo = minf(lo, game.pivot.y)
			hi = maxf(hi, game.pivot.y)
	check(hi - lo < 3.0, "moving the mouse against the bob holds it steady (%.1f)" % (hi - lo))
	game.queue_free()


func test_letting_go_drops_the_head_onto_what_is_below() -> void:
	var game := _open()
	check(game.grab(game.balance_point()), "grabbed")
	game.move_tongs(Vector2(QuenchingMinigame.BUCKET_HOME_X, 250))
	_wait(game, 2.0)
	game.release()
	_wait(game, 2.0)
	check_eq(game.hold, QuenchingMinigame.Hold.RESTING, "dropped over the oil, it comes to rest")
	check_eq(game.rest_on, &"oil", "in the oil tank")
	check(game.submerged_count() > 20, "fully under (%d blocks)" % game.submerged_count())
	game.queue_free()
	var g2 := _open()
	check(g2.grab(g2.balance_point()), "grabbed")
	g2.move_tongs(g2.pivot + Vector2(0, -40))
	_wait(g2, 1.0)
	g2.release()
	_wait(g2, 1.0)
	check_eq(g2.rest_on, &"shelf", "let go over the shelf, it lands back on the shelf")
	g2.queue_free()


# --- The buckets --------------------------------------------------------------------------------

func test_the_buckets_slosh_and_spill_when_slammed() -> void:
	var game := _open()
	var oil := game.bucket(&"oil")
	var start := oil.volume()
	game.set_scroll(-1)
	_wait(game, 0.4)
	game.set_scroll(0)
	_wait(game, 0.3)
	var lo := INF
	var hi := -INF
	for x in oil.h:
		lo = minf(lo, x)
		hi = maxf(hi, x)
	check(hi - lo > 8.0, "sliding the buckets sloshes the liquid (surface %.0f to %.0f)" % [lo, hi])
	check_near(oil.volume() + oil.spilled, start, start * 0.01, "sloshing keeps the liquid (only spills lose it)")
	# Full speed into the end stop.
	game.set_scroll(-1)
	_wait(game, 3.0)
	game.set_scroll(1)
	_wait(game, 2.0)
	game.set_scroll(0)
	_wait(game, 2.0)
	var spilled := 0.0
	for b in game.buckets:
		spilled += b.spilled
	check(spilled > 0.0, "slamming the rail into its end spills some over the rim")
	var emptier := false
	for b in game.buckets:
		emptier = emptier or b.fill_share() < 0.995
	check(emptier, "a bucket that spilled is less full")
	game.queue_free()


func test_the_water_bucket_is_off_screen_until_slid_over() -> void:
	var game := _open()
	var water := game.bucket_inner(game.bucket(&"water"))
	check(water.get_center().x > QuenchingMinigame.WORLD.x, "the water bucket starts off screen to the right")
	check_near(game.rail_offset_for(&"oil"), 0.0, 0.001, "the oil tank starts in the middle")
	game.queue_free()


func test_oil_boils_harder_the_more_hot_metal_is_in_it() -> void:
	var little := _open()
	_hold_over_oil(little, little.balance_point())
	var top := INF
	for i in range(23, 27):
		top = minf(top, little.block_from_grip(i, 0.0).y - little.cfg.cell_size * 0.5)
	little.move_tongs(Vector2(QuenchingMinigame.BUCKET_HOME_X, little.level_y(&"oil") - top))
	_wait(little, 1.0)
	var some := little.bucket(&"oil").boil
	var lots := _open()
	_hold_over_oil(lots, lots.balance_point())
	lots.move_tongs(Vector2(QuenchingMinigame.BUCKET_HOME_X, lots.level_y(&"oil") + 60.0))
	_wait(lots, 1.0)
	var full := lots.bucket(&"oil").boil
	check(full > some + 0.2, "the whole head boils the oil far harder than its tips (%.2f against %.2f)" % [full, some])
	var i_in := -1
	for i in lots.block_count():
		if lots.blk_sub[i] >= 0.99:
			i_in = i
			break
	var boiling := lots.hardening_per_second(i_in)
	lots.bucket(&"oil").boil = 0.0
	check(lots.hardening_per_second(i_in) > boiling, "boiling slows the hardening")
	little.queue_free()
	lots.queue_free()


func test_a_worse_quench_tank_boils_sooner() -> void:
	var high := _open(CraftGrade.C, &"high")
	var low := _open(CraftGrade.S, &"low")
	check_near(high.boil_blocks_for_full, high.cfg.boil_blocks_for_full, 0.001, "a High tank takes boil_blocks_for_full hot blocks to boil fully")
	check_near(low.boil_blocks_for_full, low.cfg.boil_blocks_for_full_worst_tank, 0.001, "a Low tank boils with fewer")
	check_near(low.sway_amplitude, 0.0, 0.001, "the tongs, not the station, set the bob")
	high.queue_free()
	low.queue_free()


# --- Oil, stamina, pausing, notes, config, sounds -----------------------------------------------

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
	check(not game.oil_available(), "an empty tank with no flask has no oil")
	check_near(game.bucket(&"oil").volume(), 0.0, 0.001, "and the oil tank is drawn empty")
	check(game.bucket(&"water").volume() > 0.0, "water is still there")
	game.queue_free()


func test_practice_leaves_the_tank_alone_and_costs_nothing() -> void:
	var session := CraftSession.standalone({})
	var forge := session.workshop.station(&"forge")
	var out := _play(_context(CraftGrade.C, &"low", {"session": session}), QuenchingBots.Perfect.new())
	check(not forge.state.has(QuenchingMinigame.OIL_STATE_KEY), "practice does not use the station's oil")
	check_near(out.result.stamina_spent, 0.0, 0.001, "practice costs no stamina")


func test_stamina_is_paid_while_the_head_is_held() -> void:
	var session := CraftSession.standalone({"kit_grade": CraftGrade.S, "station_tier": &"high"})
	var ctx := _context(CraftGrade.S, &"high", {"session": session})
	ctx.practice = false
	var out := _play(ctx, QuenchingBots.Perfect.new())
	var held: float = out.result.seconds - 0.2
	check_near(out.result.stamina_spent, 0.5 * held, 1.0, "quench_per_second from stamina.tres while held (%.1f s)" % held)
	check_near(out.result.mana_spent, 0.0, 0.001, "a normal quench costs no mana")


func test_pausing_freezes_the_bath() -> void:
	var game := _open(CraftGrade.C, &"low")
	_hold_over_oil(game, game.balance_point())
	game.move_tongs(Vector2(QuenchingMinigame.BUCKET_HOME_X, game.level_y(&"oil") + 40.0))
	_wait(game, 1.0)
	var h := game.blk_hard.duplicate()
	var s := game.stress
	var t := game.blk_temp.duplicate()
	game.set_paused(true)
	_wait(game, 3.0)
	game.finish()
	check(game.blk_hard == h, "no hardening while the Guide is open")
	check(game.blk_temp == t, "no cooling while the Guide is open")
	check_near(game.stress, s, 0.0001, "no stress while the Guide is open")
	check(game.running, "input is ignored while paused")
	game.queue_free()


func test_review_notes_explain_the_result() -> void:
	var out := _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new())
	var notes := "\n".join(out.result.notes)
	check(notes.contains("oil"), "the note names the medium: " + notes)
	var n: int = out.hardness.size()
	check(notes.contains("Parts in the green band: %d of %d" % [n, n]), "the note counts the parts in the green: " + notes)
	check(notes.contains("Stress"), "the note gives the stress")


func test_changing_the_config_changes_behaviour() -> void:
	var cfg: QuenchingConfig = (DEF.config as QuenchingConfig).duplicate()
	cfg.hardening_rate_oil = 1.6
	var normal := _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new())
	var tuned := _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new(), {"config": cfg})
	check(tuned.result.seconds < normal.result.seconds - 2.0, "faster oil finishes sooner (%.1f s against %.1f s)" % [tuned.result.seconds, normal.result.seconds])
	var shifted: QuenchingConfig = (DEF.config as QuenchingConfig).duplicate()
	shifted.target_centre = 74.0
	var aimed := _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new(), {"config": shifted})
	var mean := 0.0
	for h in aimed.hardness:
		mean += h / aimed.hardness.size()
	check_near(mean, 74.0, 3.0, "the perfect player follows the new centre line (mean %.1f)" % mean)
	var harsh: QuenchingConfig = (DEF.config as QuenchingConfig).duplicate()
	harsh.stress_to_crack = 4.0
	var cracked := _score(CraftGrade.S, &"high", QuenchingBots.Perfect.new(), {"config": harsh})
	check_eq(cracked.result.fail_reason, &"cracked", "a lower crack threshold cracks even perfect play")


func test_every_sound_cue_exists() -> void:
	CraftAudio.register_cues(QuenchingMinigame.CUE_DIR)
	for cue in [&"quench_select", &"quench_refused", &"quench_enter_water", &"quench_enter_oil", &"quench_enter_air",
			&"quench_bubble", &"quench_stir", &"quench_band", &"quench_crack", &"quench_lift"]:
		check(Audio.cues.has(cue), "cue %s is registered" % cue)


# --- Adamantite (regression: Dec 15 playtest) ---------------------------------------------------

func _adamantite_context(kit: int = CraftGrade.S, tier: StringName = &"high") -> CraftMinigameContext:
	var ctx := _context(kit, tier)
	var mats := load("res://data/config/crafting/materials.tres") as CraftMaterialsConfig
	ctx.material = mats.find(&"adamantite")
	return ctx


func test_adamantite_starts_hot_enough_to_harden() -> void:
	var ctx := _adamantite_context()
	check(ctx.material != null, "Adamantite is in the materials config")
	var game := CraftBench.open(DEF.scene, ctx, self) as QuenchingMinigame
	var min_t := ctx.material.value(&"quench_min_temperature")
	for i in game.block_count():
		check(game.blk_temp[i] > min_t + 50.0, "every Adamantite part starts well above its quench minimum (%.0f vs %.0f)" % [game.blk_temp[i], min_t])
	_wait(game, 1.0)
	check_eq(game.block_summary().missed, 0, "no Adamantite part is too cold to harden a second in")
	_hold_over_oil(game, game.balance_point())
	game.move_tongs(Vector2(QuenchingMinigame.BUCKET_HOME_X, 420))
	_wait(game, 3.0)
	var hardened := 0
	for i in game.block_count():
		if game.blk_hard[i] > 1.0:
			hardened += 1
	check(hardened > 0, "dipped Adamantite parts gain hardness (%d did)" % hardened)
	game.queue_free()


func test_perfect_adamantite_quench_scores_well_with_s_kit() -> void:
	var out := _play(_adamantite_context(), QuenchingBots.Perfect.new())
	check(not out.result.failed, "perfect Adamantite quench does not fail")
	check(out.score >= 90.0, "perfect Adamantite quench scores high (got %.1f)" % out.score)
	check_eq(out.summary.missed, 0, "no part went cold before the oil")


func test_the_pick_head_is_drawn_with_morries_layers() -> void:
	var game := _open()
	var art := game.get_node_or_null("HeadArt") as Sprite2D
	check(art != null, "the pick head is drawn from painted art, not coloured squares")
	if art == null:
		game.queue_free()
		return
	check(art.texture.resource_path.ends_with("quench_head_pickaxe_cold.png"), "its base is the cold layer")
	var mat := art.material as ShaderMaterial
	for p in [&"quenched_tex", &"glow_tex", &"cracks_tex"]:
		check(mat.get_shader_parameter(p) is Texture2D, "it has the %s layer" % p)
	# Every block sits on painted metal: the cold art is opaque under each block's centre.
	var img := art.texture.get_image()
	var covered := 0
	for i in game.block_count():
		var px := art.to_local(game.world_to_screen(game.block_world(i)))
		if Rect2(Vector2.ZERO, img.get_size()).has_point(px) and img.get_pixelv(Vector2i(px)).a > 0.3:
			covered += 1
	# Cells were traced from coverage, so a thin edge cell's centre can sit just off the paint.
	check(covered >= game.block_count() * 0.85, "the parts line up with the painting (%d of %d on the art)" % [covered, game.block_count()])
	# The glow follows each part's heat, and the quenched look its hardness.
	var hot := game.head_glow(0)
	game.blk_temp[0] = 400.0
	check(hot > 0.5 and game.head_glow(0) == 0.0, "a hot part glows and a cool one does not (%.2f, then %.2f)" % [hot, game.head_glow(0)])
	game.blk_hard[0] = game.cfg.target_centre
	check_near(game.head_quenched_look(0), 1.0, 0.001, "a part on the centre line shows the quenched layer")
	game.queue_free()
	var ctx := CraftBench.context(&"boughsteel_chisel", &"quench", {"kit_grade": CraftGrade.S, "station_tier": &"high", "seed": 7})
	var chisel := CraftBench.open(DEF.scene, ctx, self) as QuenchingMinigame
	check(chisel.get_node_or_null("HeadArt") == null, "a head with no art (the chisel) is still drawn as blocks")
	chisel.queue_free()


func test_the_painted_tank_front_sits_between_the_head_and_its_marks() -> void:
	var game := _open()
	var front := game.get_node_or_null("TankFront")
	var head := game.get_node_or_null("HeadArt")
	var marks := game.get_node_or_null("HeadOverlay")
	check(front != null, "the tank's painted front trim is a layer of its own")
	if front != null and head != null and marks != null:
		check(head.get_index() < front.get_index() and front.get_index() < marks.get_index(),
				"drawn over the dipped head and under its hardness marks and the tongs")
		check((front as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "and it never takes a click")
	game.queue_free()
