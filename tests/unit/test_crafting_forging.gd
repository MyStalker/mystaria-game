extends TestCase
## The forging minigame (BLACKSMITHING_DESIGN.md 9.3, features/crafting/MINIGAME_INTERFACE.md),
## played by scripted players through CraftBench.

const DEF := preload("res://features/crafting/minigames/forging/minigame.tres")
const CONFIG := preload("res://data/config/crafting/forging.tres")
const RECIPES: Array[StringName] = [&"boughsteel_pickaxe", &"boughsteel_hammer", &"boughsteel_chisel", &"boughsteel_shovel", &"boughsteel_tongs"]


func _ctx(recipe: StringName, kit: int, tier: StringName, extra: Dictionary = {}) -> CraftMinigameContext:
	var opts := {"kit_grade": kit, "station_tier": tier, "seed": 7}
	opts.merge(extra, true)
	return CraftBench.context(recipe, &"forge", opts)


func _open(ctx: CraftMinigameContext) -> ForgingMinigame:
	return CraftBench.open(DEF.scene, ctx, self) as ForgingMinigame


func _play(recipe: StringName, kit: int, tier: StringName, player: Callable, extra: Dictionary = {}, real_step: float = 1.0 / 60.0) -> Dictionary:
	var ctx := _ctx(recipe, kit, tier, extra)
	var game := _open(ctx)
	var result := CraftBench.play(game, player, real_step)
	var verdict := CraftBench.judge(ctx.rules, result)
	var out := {"result": result, "score": verdict.score, "grade": verdict.grade, "blows": game.blows, "match": game.wp.match_ratio()}
	game.queue_free()
	return out


func _typical_average(kit: int, tier: StringName, runs: int = 6) -> float:
	var total := 0.0
	for i in runs:
		total += _play(&"boughsteel_pickaxe", kit, tier, ForgingBots.typical(i + 1)).score
	return total / runs


# --- Registration and contract ------------------------------------------------------------------

func test_registered_for_the_forge_operation() -> void:
	CraftMinigames.reload()
	check(CraftMinigames.has_real(&"forge"), "a real minigame is registered for forge")
	check_eq(CraftMinigames.find(&"forge").scene, DEF.scene, "forge steps play the forging scene")
	var ctx := _ctx(&"boughsteel_pickaxe", CraftGrade.C, &"low")
	check(ctx.config is ForgingConfig, "the step is handed the forging config")


func test_every_forge_shape_is_valid() -> void:
	for shape: StringName in CONFIG.shapes:
		var rows := CONFIG.shape_rows(shape)
		check_eq(rows.size(), CONFIG.grid_rows, "%s has %d rows" % [shape, CONFIG.grid_rows])
		var wp := ForgingWorkpiece.from_rows(rows, CONFIG.billet_spare_share)
		check(wp.target_mass > 0.0, "%s has a target" % shape)
		check_near(wp.start_mass, wp.target_mass * (1.0 + CONFIG.billet_spare_share), 0.01, "%s billet holds the shape's metal plus spare" % shape)
	for recipe in RECIPES:
		var ctx := _ctx(recipe, CraftGrade.C, &"low")
		check(CONFIG.shapes.has(ctx.step.params.get("shape", &"")), "%s names a shape that exists" % recipe)


# --- Design section 17 checks -------------------------------------------------------------------

func test_perfect_player_is_never_capped_by_grade() -> void:
	var best := _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", ForgingBots.perfect())
	var worst := _play(&"boughsteel_pickaxe", CraftGrade.C, &"low", ForgingBots.perfect())
	check(best.score >= 97.0, "perfect play, S kit on High stations: %.1f" % best.score)
	check(worst.score >= 97.0, "perfect play, C kit on Low stations: %.1f" % worst.score)
	check_eq(worst.grade, CraftGrade.S, "grade C tools do not cap the grade")


func test_perfect_player_reaches_s_on_every_shape_with_the_worst_kit() -> void:
	for recipe in RECIPES:
		var out := _play(recipe, CraftGrade.C, &"low", ForgingBots.perfect())
		check(out.score >= 97.0, "%s with the C kit on Low stations: %.1f" % [recipe, out.score])


func test_a_skilled_player_can_reach_s() -> void:
	# Stalker asked to make sure S is really reachable, not only for a flawless script. A typical
	# player (human aim error and half a second of thought per blow) with good tools on the A
	# forge should get an S most of the time.
	var s_count := 0
	for i in 4:
		if _play(&"boughsteel_pickaxe", CraftGrade.S, &"a", ForgingBots.typical(i + 1)).grade == CraftGrade.S:
			s_count += 1
	check(s_count >= 3, "a typical player with the S kit on the A forge gets an S in %d of 4 tries" % s_count)


func test_typical_player_with_either_kit() -> void:
	var s_kit := _typical_average(CraftGrade.S, &"high")
	var c_kit := _typical_average(CraftGrade.C, &"low")
	print("        typical player, pickaxe head: S kit / High %.1f, C kit / Low %.1f" % [s_kit, c_kit])
	check(s_kit >= 80.0, "typical player with the S kit gets a high A or better (%.1f)" % s_kit)
	# Slower heat loss (Dec 15 playtest) made forging easier for everyone: the C kit typical
	# player now lands at a high A. The gap to the S kit is still kept.
	# One tool quality and no sway for now (Dec 17): the kit no longer makes forging harder, and
	# without the sway to lag behind the typical bot plays it almost cleanly.
	check(c_kit >= 60.0, "typical player with the C kit passes well (%.1f)" % c_kit)
	check(absf(s_kit - c_kit) < 5.0, "and about matches the S kit (%.1f against %.1f)" % [c_kit, s_kit])


func test_bad_player_fails_by_cutting_too_much() -> void:
	var r: CraftMinigameResult = _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", ForgingBots.over_cutter()).result
	check(r.failed, "cutting the billet away is an F")
	check_eq(r.fail_reason, &"cut_too_much", "failed for cutting too much")


func test_no_hard_time_limit_in_the_fire() -> void:
	# Dec 17, 2026: no hard time limits. A long visit only builds strain (the soft cost).
	check_eq(CONFIG.burn_seconds_in_forge, 0.0, "burning in the fire is off by default")
	var ctx := _ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high")
	var game := _open(ctx)
	var player := ForgingBots.burner()
	var step := 1.0 / 60.0
	for i in 60 * 20:
		player.call(game, step)
		if game.running:
			game.advance(step)
	check(game.running, "20 s in the fire does not end the step")
	check(game.strain_damage > 0.0, "but the long visit costs precision through strain")
	game.queue_free()


func test_bad_player_fails_by_burning_the_piece_when_switched_on() -> void:
	var on := CONFIG.duplicate() as ForgingConfig
	on.burn_seconds_in_forge = 5.0
	var r: CraftMinigameResult = _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", ForgingBots.burner(), {"config": on}).result
	check(r.failed, "leaving the piece in the fire is an F when the switch is on")
	check_eq(r.fail_reason, &"burned", "failed by burning")
	check_near(r.seconds, 0.5 + CONFIG.tongs_seconds + 5.0, 0.1, "it burns burn_seconds_in_forge after the tongs set it in the fire")


func test_bad_player_fails_by_timeout() -> void:
	# Time limits are off for now (Dec 17, 2026); this checks the switch still works.
	var limits: CraftGradesConfig = load("res://data/config/crafting/grades.tres")
	limits.timeout_par_multiple = 3.0
	var r: CraftMinigameResult = _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", ForgingBots.idler()).result
	check(r.failed, "doing nothing is an F")
	check_eq(r.fail_reason, &"timeout", "failed by timeout")
	limits.timeout_par_multiple = 0.0


func test_bad_player_fails_by_pressing_done_on_a_raw_billet() -> void:
	var r: CraftMinigameResult = _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", ForgingBots.quitter()).result
	check(r.failed, "Done on an unworked billet is an F, not a free speed score")
	check_eq(r.fail_reason, &"unfinished", "failed as unfinished")


func test_half_speed_gives_the_same_score() -> void:
	for kit in [[CraftGrade.C, &"low"], [CraftGrade.S, &"high"]]:
		var full := _play(&"boughsteel_pickaxe", kit[0], kit[1], ForgingBots.perfect(), {"speed": 1.0})
		var half := _play(&"boughsteel_pickaxe", kit[0], kit[1], ForgingBots.perfect(), {"speed": 0.5})
		check_near(half.score, full.score, 1.0, "perfect player, kit %s: 50%% speed scores as 100%%" % CraftGrade.letter(kit[0]))
	# A human-like player's mistakes depend on the exact frame a click falls on, so compare the same
	# play in minigame time: at half speed every real frame is half as long in the minigame.
	var t_full := _play(&"boughsteel_pickaxe", CraftGrade.C, &"low", ForgingBots.typical(3), {"speed": 1.0}, 1.0 / 60.0)
	var t_half := _play(&"boughsteel_pickaxe", CraftGrade.C, &"low", ForgingBots.typical(3), {"speed": 0.5}, 2.0 / 60.0)
	check_near(t_half.score, t_full.score, 0.01, "typical player: the same play at 50% speed scores as at 100%")
	check_near((t_half.result as CraftMinigameResult).seconds, (t_full.result as CraftMinigameResult).seconds, 0.01, "and takes the same minigame time")


func test_config_values_change_behaviour_without_code() -> void:
	var weak := CONFIG.duplicate() as ForgingConfig
	weak.metal_moved_per_blow = 0.4
	var normal := _play(&"boughsteel_hammer", CraftGrade.S, &"high", ForgingBots.perfect())
	var more := _play(&"boughsteel_hammer", CraftGrade.S, &"high", ForgingBots.perfect(), {"config": weak})
	check(more.blows > normal.blows, "less metal per blow needs more blows (%d against %d)" % [more.blows, normal.blows])
	var slow := CONFIG.duplicate() as ForgingConfig
	slow.burn_seconds_in_forge = 2.0
	var r: CraftMinigameResult = _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", ForgingBots.burner(), {"config": slow}).result
	check_near(r.seconds, 2.5 + CONFIG.tongs_seconds, 0.1, "burn time comes from the config")
	var shaped := CONFIG.duplicate() as ForgingConfig
	shaped.shapes = CONFIG.shapes.duplicate()
	shaped.shapes[&"pickaxe_head"] = "..............\n..............\n..............\n....BBBBBB....\n....BBBBBB....\n..............\n..............\n.............."
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high", {"config": shaped}))
	check_near(game.wp.target_mass, 12.0, 0.001, "the shape comes from the config")
	game.queue_free()


# --- Grade changes difficulty, never the score ---------------------------------------------------

func test_stations_change_difficulty_and_tools_are_one_quality() -> void:
	var c_game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.C, &"low"))
	var s_game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	check_near(c_game.blow_amount(&"hammer"), CONFIG.metal_moved_per_blow * 0.7, 0.001, "a grade C hammer moves 0.7 of a full blow")
	check_near(s_game.blow_amount(&"hammer"), CONFIG.metal_moved_per_blow * 0.7, 0.001, "and so does a grade S hammer: one tool quality for now (Dec 17)")
	check_near(c_game.hammer.sweet_half_width, CONFIG.sweet_half_width_worst, 0.001, "the A forge's anvil has the configured narrow sweet spot")
	check_near(s_game.hammer.sweet_half_width, CONFIG.sweet_half_width_best * 1.2, 0.001, "the S forge's anvil the widest (x1.2 room for error)")
	check_near(c_game.sway_cells(), 0.0, 0.0001, "no hammer sways (sway is off outside smelting, Dec 17)")
	check_near(s_game.sway_cells(), 0.0, 0.0001, "at any grade")
	check(c_game.cooling_per_second() > s_game.cooling_per_second(), "a Low forge loses heat faster")
	check(c_game.heating_per_second() < s_game.heating_per_second(), "a Low forge reheats slower")
	check_eq(c_game.context.par_seconds, s_game.context.par_seconds, "par never changes with tools")
	c_game.queue_free()
	s_game.queue_free()


## Holds the left button until the charge reaches `share`, steering against the sway as it goes
## so that the aim stays on `target`.
func _charge_to(game: ForgingMinigame, share: float, target: Vector2) -> void:
	game.aim_at(target - game.sway_offset_now())
	game.begin_charge()
	while game.hammer.charge < share - 0.0001:
		game.advance(1.0 / 60.0)
		game.aim_at(target - game.sway_offset_now())


func test_every_sway_is_drawn_where_the_blow_lands() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.C, &"low"))
	var hits: Array[Dictionary] = []
	game.blow_struck.connect(func(info: Dictionary) -> void: hits.append(info))
	var target := Vector2(6.8, 3.5)
	# Let go in the sweet spot, steering against the sway: a full blow exactly on target.
	_charge_to(game, game.hammer.sweet_centre, target)
	var shown := game.landing_point_now()
	check(shown.is_equal_approx(game.aim + game.sway_offset_now()), "the marker is drawn at the aim plus the sway")
	game.release_charge()
	check(hits.size() == 1 and (hits[0].landing as Vector2).is_equal_approx(shown), "the blow lands exactly where the marker showed")
	check(hits[0].in_sweet, "let go in the sweet spot")
	check_near(hits[0].charge_power, 1.0, 0.0001, "a full blow")
	check((hits[0].landing as Vector2).is_equal_approx(target), "steering against the sway lands exactly on target, even with grade C tools")
	# Let go early: the blow lands where shown but carries less.
	_charge_to(game, game.hammer.sweet_low() * 0.5, target)
	game.release_charge()
	check(not hits[1].in_sweet, "too early is outside the sweet spot")
	check(hits[1].charge_power < 0.6, "and moves less metal (%d%%)" % roundi(hits[1].charge_power * 100.0))
	game.queue_free()
	# Grade S: the marker never moves off the aim while charging normally.
	var s_game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	s_game.aim_at(target)
	s_game.begin_charge()
	var still := true
	while s_game.hammer.charge < s_game.hammer.sweet_high() - 0.02:
		s_game.advance(1.0 / 60.0)
		still = still and s_game.landing_point_now().is_equal_approx(s_game.aim)
	check(still, "a grade S tool holds the marker dead on the aim up to the sweet spot")
	s_game.queue_free()


func test_overcharging_rattles_the_hammer() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	var hits: Array[Dictionary] = []
	game.blow_struck.connect(func(info: Dictionary) -> void: hits.append(info))
	game.aim_at(Vector2(6.5, 3.5))
	game.begin_charge()
	for i in roundi(game.charge_seconds() * 60.0) + 10:
		game.advance(1.0 / 60.0)
	check_near(game.hammer.overcharge(), 1.0, 0.0001, "held to full: fully overcharged")
	var spots := {}
	var far := 0.0
	for i in 30:
		game.advance(1.0 / 60.0)
		spots[game.landing_point_now()] = true
		far = maxf(far, game.landing_point_now().distance_to(game.aim))
	check(spots.size() >= 10, "the marker jumps about fast and at random (%d spots in half a second)" % spots.size())
	check(far > CONFIG.overcharge_shake_cells * 0.3 and far <= CONFIG.overcharge_shake_cells + 0.001, "up to the rattle size, even with a grade S hammer (%.2f cells)" % far)
	var shown := game.landing_point_now()
	game.release_charge()
	check((hits[0].landing as Vector2).is_equal_approx(shown), "the blow lands where the rattle had it")
	check(hits[0].overcharged and not hits[0].in_sweet, "it counts as overcharged")
	check_near(hits[0].charge_power, 1.0, 0.0001, "overcharging costs aim, not power")
	game.queue_free()


func test_sway_is_a_steady_figure_eight() -> void:
	# Sway is off by default (Dec 17); this checks the figure 8 still works when switched on.
	var on := CONFIG.duplicate() as ForgingConfig
	on.sway_cells_c = 1.2
	on.sway_cells_b = 0.6
	var c_game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.C, &"low", {"config": on}))
	var b_game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.B, &"low", {"config": on}))
	for game: ForgingMinigame in [c_game, b_game]:
		var amp := game.sway_cells()
		var dt := 1.0 / 60.0
		var lap := ForgingMinigame.figure_eight_length() * amp / CONFIG.sway_speed_cells_per_second
		var prev := game.sway_offset_now()
		var lo := 1e9
		var hi := 0.0
		var box := Rect2(prev, Vector2.ZERO)
		var crossings := 0
		for i in ceili(lap / dt):
			game.advance(dt)
			var now := game.sway_offset_now()
			var step := now.distance_to(prev)
			lo = minf(lo, step)
			hi = maxf(hi, step)
			box = box.expand(now)
			if signf(now.x) != signf(prev.x) and absf(now.y) < amp * 0.1:
				crossings += 1
			prev = now
		var speed := CONFIG.sway_speed_cells_per_second * dt
		check(lo > speed * 0.9 and hi < speed * 1.1, "grade %s: the sway moves at one steady speed (%.4f to %.4f cells a frame)" % [CraftGrade.letter(game.current().implement.grade), lo, hi])
		check_near(box.size.x, 2.0 * amp, amp * 0.05, "it reaches the full sway either side")
		check_near(box.size.y, amp, amp * 0.05, "and half as far up and down")
		check(crossings >= 2, "it crosses through the middle twice a lap: a figure 8")
	c_game.queue_free()
	b_game.queue_free()


# --- Rules of the metal ---------------------------------------------------------------------------

func test_hammer_pushes_only_excess_toward_the_side_hit() -> void:
	var wp := ForgingWorkpiece.from_rows(PackedStringArray(["....", ".B#.", "...."]), 0.0)
	check_near(wp.at(Vector2i(1, 1)), 2.0, 0.001, "the billet cell holds both cells' metal")
	var r := wp.hammer(Vector2i(1, 1), Vector2i.RIGHT, 0.6)
	check_near(r.moved, 0.6, 0.001, "a blow moves up to its amount")
	check_near(wp.at(Vector2i(2, 1)), 0.6, 0.001, "into the neighbour on the side hit")
	wp.hammer(Vector2i(1, 1), Vector2i.RIGHT, 5.0)
	check_near(wp.at(Vector2i(1, 1)), 1.0, 0.001, "a cell never drops below flat by hammering")
	check_near(wp.match_ratio(), 1.0, 0.001, "two flat cells on the outline match 100%")
	check_near(wp.hammer(Vector2i(1, 1), Vector2i.RIGHT, 1.0).moved, 0.0, 0.001, "a flat cell does not move")


func test_hammer_centre_spreads_and_heavy_hammer_moves_three_cells() -> void:
	var wp := ForgingWorkpiece.from_rows(PackedStringArray([".....", ".....", "..B..", ".....", "....."]), 4.0)
	wp.hammer(Vector2i(2, 2), Vector2i.ZERO, 2.0)
	for d in ForgingWorkpiece.DIRS:
		check_near(wp.at(Vector2i(2, 2) + d), 0.5, 0.001, "spreading sends a quarter each way")
	var wide := ForgingWorkpiece.from_rows(PackedStringArray([".B.", ".B.", ".B.", "..."]), 1.0)
	wide.hammer(Vector2i(1, 1), Vector2i.RIGHT, 1.0, true)
	for y in 3:
		check_near(wide.at(Vector2i(2, y)), 1.0, 0.001, "a heavy hammer pushes all three cells in its face (row %d)" % y)


func test_blows_drive_metal_away_from_the_hammer() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	check_eq(game.push_direction(Vector2(5.5, 3.1)), Vector2i.DOWN, "hitting the top of a cell pushes the metal down")
	check_eq(game.push_direction(Vector2(5.5, 3.9)), Vector2i.UP, "hitting the bottom pushes it up")
	check_eq(game.push_direction(Vector2(5.1, 3.5)), Vector2i.RIGHT, "hitting the left side pushes it right")
	check_eq(game.push_direction(Vector2(5.9, 3.5)), Vector2i.LEFT, "hitting the right side pushes it left")
	check_eq(game.push_direction(Vector2(5.5, 3.5)), Vector2i.ZERO, "hitting the centre spreads it")
	var cell := Vector2i(5, 3)
	var below := game.wp.at(cell + Vector2i.DOWN)
	var above := game.wp.at(cell + Vector2i.UP)
	game.aim_at(Vector2(5.5, 3.2))
	game.strike()
	check(game.wp.at(cell + Vector2i.DOWN) > below, "a blow on the top of a lump sends metal down, away from the hammer")
	check_near(game.wp.at(cell + Vector2i.UP), above, 0.0001, "and none up")
	game.queue_free()


func _cast_ctx(kit: int, tier: StringName, cast_grade: int) -> CraftMinigameContext:
	var ctx := _ctx(&"boughsteel_pickaxe", kit, tier)
	ctx.inputs = [{"item_id": &"boughsteel_pick_head_casting", "qty": 1, "grade": cast_grade}]
	return ctx


func test_a_cast_pick_head_starts_in_the_shape() -> void:
	var game := _open(_cast_ctx(CraftGrade.S, &"high", CraftGrade.B))
	check(game.starts_from_casting(), "a pick head casting input starts the forge from the casting")
	var wp := game.wp
	var outside := 0.0
	var short := 0
	for i in wp.metal.size():
		if wp.target[i] == 1:
			check(wp.metal[i] > 0.0, "every cell of the shape already holds metal (%s)" % wp.cell_of(i))
			if wp.metal[i] < wp.flat - 0.01:
				short += 1
		else:
			outside += wp.metal[i]
	check_near(outside, 0.0, 0.0001, "nothing outside the mould's shape")
	check(short > 0, "the thin edges start short, so there is forging to do (%d cells)" % short)
	check_near(wp.total_mass(), wp.target_mass * (1.0 + CONFIG.billet_spare_share), 0.001, "the same metal as a billet")
	var billet := ForgingWorkpiece.from_rows(CONFIG.shape_rows(&"pickaxe_head"), CONFIG.billet_spare_share)
	check(wp.match_ratio() > billet.match_ratio() + 0.15, "a casting starts much closer to the shape than a billet (%.2f against %.2f)" % [wp.match_ratio(), billet.match_ratio()])
	var good := _open(_cast_ctx(CraftGrade.S, &"high", CraftGrade.S))
	var poor := _open(_cast_ctx(CraftGrade.S, &"high", CraftGrade.C))
	check(good.wp.match_ratio() > poor.wp.match_ratio(), "a better casting starts more even (%.2f against %.2f)" % [good.wp.match_ratio(), poor.wp.match_ratio()])
	check(good.wp.match_ratio() < CONFIG.match_for_zero_precision, "even the best casting needs forging before Done can pass (%.2f)" % good.wp.match_ratio())
	var hammer_game := _open(_ctx(&"boughsteel_hammer", CraftGrade.S, &"high"))
	check(not hammer_game.starts_from_casting(), "recipes made from billets still start from the billet")
	hammer_game.queue_free()
	game.queue_free()
	good.queue_free()
	poor.queue_free()


func test_perfect_player_reaches_s_from_a_casting_with_the_worst_kit() -> void:
	for cast_grade in [CraftGrade.C, CraftGrade.S]:
		var ctx := _cast_ctx(CraftGrade.C, &"low", cast_grade)
		var game := _open(ctx)
		var result := CraftBench.play(game, ForgingBots.perfect())
		var verdict := CraftBench.judge(ctx.rules, result)
		check(verdict.score >= 97.0, "a grade %s casting, C kit on Low stations: %.1f" % [CraftGrade.letter(cast_grade), verdict.score])
		game.queue_free()


func test_chisel_trims_excess_before_cutting_into_metal() -> void:
	var wp := ForgingWorkpiece.from_rows(PackedStringArray(["B#"]), 0.3)
	check_near(wp.at(Vector2i(0, 0)), 2.6, 0.001, "the billet holds the shape plus 30% spare")
	var r := wp.chisel(Vector2i(0, 0), 3.0)
	check_near(r.cut, 1.6, 0.001, "a thick cell loses only its excess")
	check_near(r.needed, 0.0, 0.001, "trimming excess cuts nothing the shape needed")
	r = wp.chisel(Vector2i(0, 0), 0.4)
	check_near(r.needed, 0.4, 0.001, "cutting into a flat shape cell is needed metal")
	check_near(wp.cut_needed, 0.4, 0.001, "and is recorded against precision")


func test_cold_metal_moves_less_and_reheating_restores_it() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	check_near(game.heat_share(), 1.0, 0.001, "the piece starts at working heat")
	var band := game.band()
	var to_half := (band.y - game.context.material.value(&"forge_half_below")) / game.cooling_per_second()
	for i in roundi(to_half * 60.0):
		game.advance(1.0 / 60.0)
	check_near(game.heat_share(), CONFIG.cold_share_at_half, 0.03, "at the half temperature a blow moves half as far")
	game.put_in_forge()
	for i in roundi((CONFIG.tongs_seconds + CONFIG.reheat_seconds_high * 1.5) * 60.0):
		game.advance(1.0 / 60.0)
	game.take_out()
	for i in roundi(CONFIG.tongs_seconds * 60.0) + 1:
		game.advance(1.0 / 60.0)
	check(game.piece_on_anvil(), "the tongs bring it back to the anvil")
	check_near(game.heat_share(), 1.0, 0.001, "a reheat brings it back to working heat")
	check(game.running, "a short reheat does not burn it")
	game.queue_free()


func test_heat_rises_twice_as_fast_as_before() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	var span := game.band().y - game.band().x
	check_near(game.heating_per_second(), span / 1.0, 0.01, "a High forge reheats through the band in 1 s (was 2)")
	game.queue_free()
	var low := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.C, &"low"))
	check_near(low.heating_per_second(), span / 1.25, 0.01, "a Low forge in 1.25 s (was 2.5)")
	low.queue_free()


func test_heat_falls_half_as_fast_as_before() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	var span := game.band().y - game.band().x
	check_near(game.cooling_per_second(), span / 30.0, 0.01, "a High forge piece takes 30 s to cool through the band (heat falls half as fast since the Dec 15 playtest)")
	game.queue_free()
	var low := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.C, &"low"))
	check_near(low.cooling_per_second(), span / 24.0, 0.01, "a Low forge piece takes 24 s")
	low.queue_free()


func test_holding_space_moves_the_piece_with_tongs() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	var dt := 1.0 / 60.0
	game.hold_forge()
	for i in 30:
		game.advance(dt)
	check(not game.in_forge and game.tongs > 0.4 and game.tongs < 0.6, "half a second in, the tongs are halfway to the fire")
	check(game.strike().is_empty(), "no blows while the piece is in the tongs")
	for i in 31:
		game.advance(dt)
	check(game.in_forge, "after a second the piece is in the fire")
	var t := game.temperature
	game.advance(0.5)
	check(game.temperature > t, "and heats while Space is held")
	game.release_forge()
	game.advance(dt)
	check(not game.in_forge and not game.piece_on_anvil(), "letting go lifts it out; the tongs carry it back")
	for i in 30:
		game.advance(dt)
	check(not game.piece_on_anvil(), "half a second later it is still on its way")
	for i in 31:
		game.advance(dt)
	check(game.piece_on_anvil(), "a second after letting go it is back on the anvil")
	game.queue_free()


func test_strain_builds_in_the_fire_and_costs_precision() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	var dt := 1.0 / 60.0
	# A raw billet scores no precision, so count the loss directly.
	game.hold_forge()
	for i in roundi(CONFIG.tongs_seconds * 60.0):
		game.advance(dt)
	var inside := 0.0
	while game.strain < CONFIG.strain_limit - 0.02:
		game.advance(dt)
		inside += dt
	check_near(inside, (CONFIG.strain_limit - 0.02) * CONFIG.strain_full_seconds, 0.05, "strain rises steadily in the fire")
	check_near(game.strain_damage, 0.0, 0.0001, "below the limit strain does no harm")
	for i in 60:
		game.advance(dt)
	check(game.strain > CONFIG.strain_limit, "kept in, strain passes the limit")
	check(game.strain_damage > 0.15, "and quickly costs precision (%d%% in about a second)" % roundi(game.strain_damage * 100.0))
	game.release_forge()
	var s0 := game.strain
	var t0 := game.temperature
	for i in 60:
		game.advance(dt)
	var span := game.band().y - game.band().x
	var heat_fall := (t0 - game.temperature) / span
	check_near((s0 - game.strain) / heat_fall, CONFIG.strain_fall_vs_heat / CONFIG.heat_loss_multiplier, 0.05, "out of the fire strain keeps its old timing while heat falls at heat_loss_multiplier")
	game.queue_free()


func test_working_too_long_warns_then_strain_creeps_up() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	var dt := 1.0 / 60.0
	var limit := game.overwork_after_seconds()
	check(limit >= CONFIG.overwork_min_seconds, "the soft limit is never sooner than the minimum")
	check(not game.overworked(), "no warning at the start")
	while game.elapsed() < limit - 0.5:
		game.advance(dt)
	check(not game.overworked(), "no warning just before the soft limit")
	check_near(game.strain, 0.0, 0.0001, "and no strain without the fire")
	for i in 60:
		game.advance(dt)
	check(game.overworked(), "past the soft limit the warning shows")
	check(game.overwork_warning().contains("strained"), "the warning says the metal is getting strained")
	check(not game.overwork_creeping(), "strain waits out the grace first")
	while game.elapsed() < limit + CONFIG.overwork_grace_seconds - 0.2:
		game.advance(dt)
	check_near(game.strain, 0.0, 0.0001, "strain has not moved during the grace")
	for i in 60 * 5:
		game.advance(dt)
	check(game.overwork_creeping(), "after the grace strain creeps")
	check(game.strain > 0.5 * 4.8 * CONFIG.overwork_strain_per_second, "strain creeps up out of the fire (%.3f)" % game.strain)
	check(game.strain < 5.2 * CONFIG.overwork_strain_per_second + 0.001, "but only slowly")
	game.queue_free()


func test_unclean_blows_add_strain_and_clean_ones_do_not() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	game.strike()
	check_near(game.strain, 0.0, 0.0001, "a clean blow adds no strain")
	game._strike(0.6, false, 0.2, Vector2.ZERO)
	check_near(game.strain, CONFIG.imperfect_hit_strain, 0.0001, "a blow outside the sweet spot adds strain")
	game.queue_free()


func test_pick_head_art_sits_on_the_outline_and_fades_in_with_the_match() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	check(game.piece_texture() != null, "the Boughsteel pick head art is imported")
	var box := game.piece_art_cells()
	check_eq(box, CONFIG.piece_art_rect[&"pickaxe_head"], "placed where the outline was traced from it")
	# The outline is Morrie's crescent: nearly every target cell has painted metal under its centre.
	var img := game.piece_texture().get_image()
	if img.is_compressed():
		img.decompress()
	var covered := 0
	var cells := 0
	for i in game.wp.metal.size():
		var c := game.wp.cell_of(i)
		if not game.wp.is_target(c):
			continue
		cells += 1
		var uv := (Vector2(c) + Vector2(0.5, 0.5) - box.position) / box.size
		var px := Vector2i(clampi(int(uv.x * img.get_width()), 0, img.get_width() - 1), clampi(int(uv.y * img.get_height()), 0, img.get_height() - 1))
		covered += 1 if uv.x >= 0.0 and uv.y >= 0.0 and uv.x <= 1.0 and uv.y <= 1.0 and img.get_pixelv(px).a > 0.3 else 0
	check(covered >= int(cells * 0.8), "the outline follows the crescent (%d of %d cells under the art)" % [covered, cells])
	check_near(game.piece_art_alpha(), 0.0, 0.0001, "a raw billet shows no art")
	game.wp.metal = game.wp.metal.duplicate()
	for i in game.wp.metal.size():
		game.wp.metal[i] = game.wp.flat if game.wp.is_target(game.wp.cell_of(i)) else 0.0
	check_near(game.piece_art_alpha(), 1.0, 0.0001, "a finished shape shows it fully")
	game.queue_free()
	var hammer := _open(_ctx(&"boughsteel_hammer", CraftGrade.S, &"high"))
	check(hammer.piece_texture() == null and hammer.piece_art_cells() == Rect2(), "shapes without art keep the cells alone")
	hammer.queue_free()


func test_strain_damage_lowers_the_score() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	game.wp.metal = game.wp.metal.duplicate()
	for i in game.wp.metal.size():
		game.wp.metal[i] = game.wp.flat if game.wp.is_target(game.wp.cell_of(i)) else 0.0
	check_near(game.precision_now(), 1.0, 0.001, "a perfect shape scores full precision")
	game.strain_damage = 0.3
	check_near(game.precision_now(), 0.7, 0.001, "strain damage comes straight off precision")
	game.queue_free()


# --- Tools, stamina ---------------------------------------------------------------------------------

func test_rack_offers_three_hammers_and_three_chisels() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.B, &"low"))
	check_eq(game.slots.size(), 6, "six tools on the rack")
	for slot in game.slots:
		check(slot.available, "practice offers the %s %s" % [slot.weight, slot.design])
		check_eq((slot.implement as CraftImplement).grade, CraftGrade.B, "at the kit's grade")
	check_eq((game.slots[game.slot_index(&"hammer", &"light")].material as CraftMaterialDef).id, &"trufula", "light is Trufula")
	check_eq((game.slots[game.slot_index(&"chisel", &"heavy")].material as CraftMaterialDef).id, &"adamantite", "heavy is Adamantite")
	check(game.blow_amount(&"hammer", &"heavy") > game.blow_amount(&"hammer", &"standard"), "a heavy hammer moves more per blow")
	check(game.blow_amount(&"hammer", &"light") < game.blow_amount(&"hammer", &"standard"), "a light hammer moves less")
	game.queue_free()


func test_trufula_tools_scorch_and_burn_on_hot_work() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	check(game.select_tool(&"hammer", &"light"), "the light hammer can be picked")
	var before := game.sway_cells()
	game.aim_at_cell(Vector2i(5, 3), Vector2i.LEFT)
	game.strike()
	check(game.slots[game.slot_index(&"hammer", &"light")].scorch > 0.0, "a Trufula tool scorches on hot work")
	check_near(game.sway_cells(), before, 0.0001, "but no longer sways for it (sway is off outside smelting)")
	var blows := ceili(game.slots[game.slot_index(&"hammer", &"light")].material.ignite_seconds / CONFIG.hot_contact_seconds_per_blow)
	for i in blows:
		game.strike()
	check(game.slots[game.slot_index(&"hammer", &"light")].burnt, "held to hot metal long enough it catches fire")
	check(game.current().weight != &"light", "the rack moves to another hammer")
	check(not game.select_tool(&"hammer", &"light"), "a burned tool cannot be picked again")
	game.queue_free()


func test_real_runs_pay_working_stamina_per_blow() -> void:
	var session := CraftSession.standalone({"kit_grade": CraftGrade.C, "station_tier": &"low"})
	var recipe := session.catalog.recipe(&"boughsteel_pickaxe")
	var ctx := session.build_context(recipe, recipe.step(&"forge"), [], CraftGrade.S, false)
	var game := _open(ctx)
	check(not game.slots[game.slot_index(&"hammer", &"light")].available, "outside practice only owned tools are on the rack")
	var pool := ctx.stamina.current
	game.aim_at_cell(Vector2i(5, 3), Vector2i.LEFT)
	game.strike()
	check_near(game.result.stamina_spent, ctx.stamina_cost(&"blow_standard"), 0.001, "a standard blow costs blow_standard stamina")
	check_near(ctx.stamina.current, pool - ctx.stamina_cost(&"blow_standard"), 0.001, "taken from the working stamina pool")
	ctx.stamina.current = 0.0
	ctx.stamina.vitals.spend_mana(ctx.stamina.vitals.mana())
	var blows := game.blows
	check(game.strike().is_empty(), "with no stamina and no mana the blow waits")
	check_eq(game.blows, blows, "and nothing is struck")
	game.queue_free()


func test_mouse_and_space_drive_the_same_actions() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	game.size = Vector2(1280, 620)
	game._relayout()
	var target := game.grid_to_screen(Vector2(5.2, 3.5))
	var motion := InputEventMouseMotion.new()
	motion.position = target
	game._gui_input(motion)
	check(game.aim.is_equal_approx(Vector2(5.2, 3.5)), "moving the mouse over the anvil aims")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = target
	game._gui_input(click)
	check(game.hammer.charging, "pressing the left button on the anvil starts the charge")
	check_eq(game.blows, 0, "nothing is struck yet")
	for i in roundi(game.hammer.seconds_to(game.hammer.sweet_centre) * 60.0):
		game.advance(1.0 / 60.0)
	var let_go := InputEventMouseButton.new()
	let_go.button_index = MOUSE_BUTTON_LEFT
	let_go.pressed = false
	let_go.position = target
	game._gui_input(let_go)
	check_eq(game.blows, 1, "letting go strikes")
	check(not game.hammer.charging, "and the charge empties")
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	game._gui_input(right)
	check_eq(game.current().design, &"chisel", "a right click swaps to the chisel")
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	game._unhandled_input(space)
	check(game.forge_held, "holding Space starts the tongs")
	game.advance(CONFIG.tongs_seconds + 0.05)
	check(game.in_forge, "a second later the piece is in the fire")
	var up := InputEventKey.new()
	up.keycode = KEY_SPACE
	up.pressed = false
	game._unhandled_input(up)
	check(not game.forge_held and not game.in_forge, "letting go of Space takes it out")
	game.advance(CONFIG.tongs_seconds + 0.05)
	var forge_px := (game._layout.forge as Rect2).get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = forge_px
	game._gui_input(press)
	check(game.forge_held, "holding the mouse on the forge does the same")
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = forge_px
	game._gui_input(release)
	check(not game.forge_held, "and letting go of the mouse takes it out")
	game.set_paused(true)
	game._unhandled_input(space)
	check(not game.forge_held, "nothing reacts while the Guide has paused the minigame")
	game.queue_free()
