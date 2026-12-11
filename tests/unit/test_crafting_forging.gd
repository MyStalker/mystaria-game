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


func test_typical_player_scores_clearly_lower_with_the_worse_kit() -> void:
	var s_kit := _typical_average(CraftGrade.S, &"high")
	var c_kit := _typical_average(CraftGrade.C, &"low")
	print("        typical player, pickaxe head: S kit / High %.1f, C kit / Low %.1f" % [s_kit, c_kit])
	check(s_kit >= 80.0, "typical player with the S kit gets a high A or better (%.1f)" % s_kit)
	check(c_kit >= 50.0 and c_kit < 80.0, "typical player with the C kit lands around a B (%.1f)" % c_kit)
	check(s_kit - c_kit >= 10.0, "the worse kit is clearly harder (%.1f against %.1f)" % [c_kit, s_kit])


func test_bad_player_fails_by_cutting_too_much() -> void:
	var r: CraftMinigameResult = _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", ForgingBots.over_cutter()).result
	check(r.failed, "cutting the billet away is an F")
	check_eq(r.fail_reason, &"cut_too_much", "failed for cutting too much")


func test_bad_player_fails_by_burning_the_piece() -> void:
	var r: CraftMinigameResult = _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", ForgingBots.burner()).result
	check(r.failed, "leaving the piece in the fire is an F")
	check_eq(r.fail_reason, &"burned", "failed by burning")
	check_near(r.seconds, 0.5 + CONFIG.burn_seconds_in_forge, 0.1, "it burns after burn_seconds_in_forge")


func test_bad_player_fails_by_timeout() -> void:
	var r: CraftMinigameResult = _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", ForgingBots.idler()).result
	check(r.failed, "doing nothing is an F")
	check_eq(r.fail_reason, &"timeout", "failed by timeout")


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
	weak.metal_moved_per_blow = 0.9
	var normal := _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", ForgingBots.perfect())
	var more := _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", ForgingBots.perfect(), {"config": weak})
	check(more.blows > normal.blows, "less metal per blow needs more blows (%d against %d)" % [more.blows, normal.blows])
	var slow := CONFIG.duplicate() as ForgingConfig
	slow.burn_seconds_in_forge = 2.0
	var r: CraftMinigameResult = _play(&"boughsteel_pickaxe", CraftGrade.S, &"high", ForgingBots.burner(), {"config": slow}).result
	check_near(r.seconds, 2.5, 0.1, "burn time comes from the config")
	var shaped := CONFIG.duplicate() as ForgingConfig
	shaped.shapes = CONFIG.shapes.duplicate()
	shaped.shapes[&"pickaxe_head"] = "..............\n..............\n..............\n....BBBBBB....\n....BBBBBB....\n..............\n..............\n.............."
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high", {"config": shaped}))
	check_near(game.wp.target_mass, 12.0, 0.001, "the shape comes from the config")
	game.queue_free()


# --- Grade changes difficulty, never the score ---------------------------------------------------

func test_grade_changes_how_forgiving_the_tools_are() -> void:
	var c_game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.C, &"low"))
	var s_game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.S, &"high"))
	check_near(c_game.blow_amount(&"hammer"), CONFIG.metal_moved_per_blow * 0.7, 0.001, "a grade C hammer moves 0.7 of a full blow")
	check_near(s_game.blow_amount(&"hammer"), CONFIG.metal_moved_per_blow, 0.001, "a grade S hammer moves a full blow")
	check_near(c_game.timing_window(), CONFIG.timing_window_worst, 0.001, "a Low anvil has the tightest ring")
	check_near(s_game.timing_window(), CONFIG.timing_window_best, 0.001, "a High anvil has the widest ring")
	check_near(c_game.max_offset_cells(), CONFIG.mistimed_offset_worst, 0.001, "a grade C hammer lands mistimed blows furthest off")
	check_near(s_game.max_offset_cells(), CONFIG.mistimed_offset_best, 0.001, "a grade S hammer lands them closest")
	check(c_game.cooling_per_second() > s_game.cooling_per_second(), "a Low forge loses heat faster")
	check(c_game.heating_per_second() < s_game.heating_per_second(), "a Low forge reheats slower")
	check_eq(c_game.context.par_seconds, s_game.context.par_seconds, "par never changes with tools")
	c_game.queue_free()
	s_game.queue_free()


func test_every_sway_is_drawn_where_the_blow_lands() -> void:
	var game := _open(_ctx(&"boughsteel_pickaxe", CraftGrade.C, &"low"))
	var hits: Array[Dictionary] = []
	game.blow_struck.connect(func(info: Dictionary) -> void: hits.append(info))
	game.aim_at(Vector2(6.8, 3.5))
	# Mistimed: struck straight after the previous ring reset.
	game.advance(0.05)
	var shown := game.landing_point_now()
	check(shown.distance_to(game.aim) > 0.1, "a mistimed blow is shown landing off the aim (%.2f cells)" % shown.distance_to(game.aim))
	game.strike()
	check(hits.size() == 1 and (hits[0].landing as Vector2).is_equal_approx(shown), "the blow lands exactly where the ring showed")
	check(not hits[0].on_time, "it counts as mistimed")
	# On time: struck as the ring closes.
	while game.time_to_close() > 1.0 / 60.0:
		game.advance(1.0 / 60.0)
	game.aim_at(Vector2(6.8, 3.5))
	check(game.landing_point_now().is_equal_approx(game.aim), "as the ring closes the landing point is the aim")
	game.strike()
	check(hits[1].on_time, "a blow as the ring closes is on time")
	check((hits[1].landing as Vector2).is_equal_approx(Vector2(6.8, 3.5)), "an on-time blow lands exactly on the aim, even with grade C tools")
	game.queue_free()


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
	for i in roundi(CONFIG.reheat_seconds_high * 1.5 * 60.0):
		game.advance(1.0 / 60.0)
	game.take_out()
	check_near(game.heat_share(), 1.0, 0.001, "a reheat brings it back to working heat")
	check(game.running, "a short reheat does not burn it")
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
	var before := game.max_offset_cells()
	game.aim_at_cell(Vector2i(5, 3), Vector2i.LEFT)
	game.strike()
	check(game.max_offset_cells() > before, "a scorched Trufula tool lands mistimed blows further off")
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
	check_eq(game.blows, 1, "a left click on the anvil strikes")
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	game._gui_input(right)
	check_eq(game.current().design, &"chisel", "a right click swaps to the chisel")
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	game._unhandled_input(space)
	check(game.in_forge, "Space puts the piece in the fire")
	game.set_paused(true)
	game._unhandled_input(space)
	check(game.in_forge, "nothing reacts while the Guide has paused the minigame")
	game.queue_free()
