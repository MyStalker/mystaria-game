extends TestCase
## The fireless carving minigame (SMITHING_EXPANSION.md, spec section 8; features/crafting/
## MINIGAME_INTERFACE.md), played by scripted players through CraftBench and through a real
## crafting run.

const DEF := preload("res://features/crafting/minigames/carving/minigame.tres")
const CONFIG := preload("res://data/config/crafting/carving.tres")
const SAW := CarvingMinigame.SAW
const CHISEL := CarvingMinigame.CHISEL
const FILE := CarvingMinigame.FILE


func _ctx(kit: int = CraftGrade.C, tier: StringName = &"low", extra: Dictionary = {}) -> CraftMinigameContext:
	var opts := {"kit_grade": kit, "station_tier": tier, "seed": 7}
	opts.merge(extra, true)
	return CraftBench.context(&"trufula_haft", &"carve", opts)


func _open(ctx: CraftMinigameContext) -> CarvingMinigame:
	return CraftBench.open(DEF.scene, ctx, self) as CarvingMinigame


func _play(kit: int, tier: StringName, player: Callable, extra: Dictionary = {}) -> Dictionary:
	var ctx := _ctx(kit, tier, extra)
	var game := _open(ctx)
	var result := CraftBench.play(game, player)
	var verdict := CraftBench.judge(ctx.rules, result)
	var out := {"result": result, "score": verdict.score, "grade": verdict.grade, "game": game, "ctx": ctx,
		"measure": game.block.measure(), "wear_by": game.wear_by.duplicate(), "removed_by": game.removed_by.duplicate()}
	game.queue_free()
	return out


func _typical_average(kit: int, tier: StringName, runs: int = 4) -> float:
	var total := 0.0
	for i in runs:
		total += _play(kit, tier, CarvingBots.typical(i + 1), {"seed": i + 3}).score
	return total / runs


## Runs the minigame for `seconds` of minigame time with no player.
func _run(game: CarvingMinigame, seconds: float) -> void:
	var t := 0.0
	while t < seconds and game.running:
		game.advance(1.0 / 60.0)
		t += 1.0 / 60.0


## A session whose rack also holds Adamantite carving tools (they are picked over Boughsteel on
## Trufula because they cut it faster).
func _adamantite_ctx() -> CraftMinigameContext:
	var s := CraftSession.standalone({"kit_grade": CraftGrade.C, "station_tier": &"low"})
	for id in [&"adamantite_carving_saw", &"adamantite_carving_chisel", &"adamantite_file"]:
		CraftItems.add(s.workshop.rack, id, 1, CraftGrade.C)
	return CraftBench.context(&"trufula_haft", &"carve", {"session": s, "seed": 7})


# --- Registration -----------------------------------------------------------------------------------

func test_registered_for_the_carve_operation() -> void:
	CraftMinigames.reload()
	check(CraftMinigames.has_real(&"carve"), "a real minigame is registered for carve")
	check_eq(CraftMinigames.find(&"carve").scene, DEF.scene, "carve steps play the carving scene")
	check(_ctx().config is CarvingConfig, "the step is handed the carving config")


func test_the_haft_step_needs_no_fire() -> void:
	var ctx := _ctx()
	check_eq(ctx.step.station, &"workbench", "carving happens at the workbench")
	check_eq(ctx.material.id, &"trufula", "on Trufula")
	check(not ctx.material.allows(&"forge") and not ctx.material.allows(&"smelt"), "which is never fired")
	check_eq(StringName(ctx.step.params.get("shape", &"")), &"haft", "the step carves the haft shape")


# --- The contract checks ------------------------------------------------------------------------------

func test_perfect_player_is_never_capped_by_grade() -> void:
	var c := _play(CraftGrade.C, &"low", CarvingBots.perfect())
	var s := _play(CraftGrade.S, &"high", CarvingBots.perfect())
	check(not c.result.failed and c.score >= 97.0, "C kit, Low stations: %.1f (%s)" % [c.score, c.result.fail_reason])
	check(not s.result.failed and s.score >= 97.0, "S kit, High stations: %.1f" % s.score)


func test_half_speed_scores_the_same() -> void:
	var full := _play(CraftGrade.C, &"low", CarvingBots.perfect(), {"speed": 1.0})
	var half := _play(CraftGrade.C, &"low", CarvingBots.perfect(), {"speed": 0.5})
	check_near(half.score, full.score, 1.0, "speed 0.5 scores like speed 1.0")
	check_near(half.result.seconds, full.result.seconds, 3.0, "in the same minigame time")


func test_typical_player_scores_lower_with_the_c_kit() -> void:
	var c := _typical_average(CraftGrade.C, &"low")
	var s := _typical_average(CraftGrade.S, &"high")
	check(c < s, "typical C kit %.1f is lower than S kit %.1f" % [c, s])
	check(s - c >= 10.0, "clearly lower: about a B against an A, from the cruder tools' visible sway (%.1f vs %.1f)" % [c, s])
	check(s < 95.0, "a typical player is clearly short of perfect (%.1f)" % s)
	check(c >= 35.0, "but still passes (%.1f)" % c)


func test_bad_players_get_an_f_by_each_route() -> void:
	var severed := _play(CraftGrade.C, &"low", CarvingBots.severer())
	check(severed.result.failed and severed.result.fail_reason == &"severed", "sawing the haft in two is an F")
	var gouged := _play(CraftGrade.C, &"low", CarvingBots.gouger())
	check(gouged.result.failed and gouged.result.fail_reason == &"overcut", "filing deep into the shape is an F (%s)" % gouged.result.fail_reason)
	var idle := _play(CraftGrade.C, &"low", CarvingBots.idler())
	check(idle.result.failed and idle.result.fail_reason == &"timeout", "never carving times out")


func test_config_changes_behaviour_without_code() -> void:
	var cfg := CONFIG.duplicate() as CarvingConfig
	var base := _open(_ctx())
	base.set_pose(Vector2(10.0, -3.0), PI * 0.5)
	base.saw_grab()
	for k in 30:
		base.saw_stroke(1.5 if k % 2 == 0 else -1.5)
		base.advance(1.0 / 60.0)
	var base_len := base.kerf_length
	base.queue_free()
	cfg.saw_bite_best *= 2.0
	cfg.saw_bite_worst *= 2.0
	var fast := _open(_ctx(CraftGrade.C, &"low", {"config": cfg}))
	fast.set_pose(Vector2(10.0, -3.0), PI * 0.5)
	fast.saw_grab()
	for k in 30:
		fast.saw_stroke(1.5 if k % 2 == 0 else -1.5)
		fast.advance(1.0 / 60.0)
	check(fast.kerf_length > base_len * 1.3, "a bigger saw bite cuts further per stroke (%.2f vs %.2f)" % [fast.kerf_length, base_len])
	fast.queue_free()
	var shape_cfg := CONFIG.duplicate() as CarvingConfig
	shape_cfg.shapes = {&"haft": PackedVector2Array([Vector2(0.1, 0.3), Vector2(0.9, 0.3)])}
	var slim := _open(_ctx(CraftGrade.C, &"low", {"config": shape_cfg}))
	check(slim.block.target_cells < base.block.target_cells, "the target shape comes from the config")
	slim.queue_free()


# --- The three tools --------------------------------------------------------------------------------

func test_shift_moves_the_tool_without_turning_it() -> void:
	var game := _open(_ctx())
	game.set_pose(Vector2(20.0, -4.0), 0.0)
	game.set_rotation_locked(true)
	game.move_tip(Vector2(20.0, 4.0))
	check_near(game.angle, 0.0, 0.0001, "with Shift held the blade keeps its angle")
	check_eq(game.tip, Vector2(20.0, 4.0), "but still moves")
	game.set_rotation_locked(false)
	game.move_tip(Vector2(20.0, 12.0))
	check(absf(game.angle) > 0.2, "without Shift it turns toward the way it is moved (%.2f)" % game.angle)
	game.queue_free()


func test_saw_cuts_along_its_locked_line_and_lumps_fall_away() -> void:
	var game := _open(_ctx())
	# A cut across the top-left corner, well clear of the shape.
	var from := Vector2(-2.0, 10.0)
	var dir := Vector2(1.0, -1.0).normalized()
	game.set_pose(from, dir.angle())
	check(game.saw_grab(), "the handle is grabbed")
	var a0 := game.angle
	for k in 240:
		game.saw_stroke(1.4 if k % 2 == 0 else -1.4)
		# Sideways mouse movement does not turn or move a grabbed saw.
		game.move_tip(game.tip + Vector2(0.0, 5.0))
		game.advance(1.0 / 60.0)
	check_eq(game.angle, a0, "the blade stays locked to the cutting line")
	check(game.kerf_length > 4.0, "reciprocating strokes run the kerf along the line (%.1f)" % game.kerf_length)
	game.saw_release()
	_run(game, 0.3)
	check(game.removed_by[SAW] > 0.0, "the saw took wood out")
	check_near(game.overcut_by[SAW], 0.0, 0.0001, "none of it from the shape")
	check(game.fell_cells > 0, "the corner it cut free fell away")
	# Everything that went is near the line or was cut free; nothing below the line went.
	check(game.block.present(2, game.block.h - 2), "wood away from the cut is untouched")
	game.queue_free()


func test_chisel_strikes_take_a_chip_where_it_points() -> void:
	var game := _open(_ctx())
	game.select_tool(CHISEL)
	var edge := Vector2(40.0, 0.5)
	game.set_pose(edge, 0.0)
	check(game.hold_hammer(), "the hammer is raised over the chisel")
	while game.hammer.charge < game.hammer.sweet_centre:
		game.advance(1.0 / 60.0)
	var info := game.release_hammer()
	check(info.removed > 0.0, "a clean blow knocks out a chip (%.1f)" % info.removed)
	check(not game.block.present(42, 0), "ahead of the edge, along the chisel")
	check(game.block.present(36, 0), "not behind it")
	_run(game, game.cfg.chisel_recover_seconds + 0.05)
	# Angled: a second chip pointing down-right takes wood on that diagonal.
	game.set_pose(Vector2(60.0, 0.0), deg_to_rad(35.0))
	game.hold_hammer()
	while game.hammer.charge < game.hammer.sweet_centre:
		game.advance(1.0 / 60.0)
	game.release_hammer()
	check(not game.block.present(62, 1) and game.block.present(62, 6), "an angled strike chips along its angle")
	check_eq(game.blows, 2, "two blows")
	game.queue_free()


func test_overcharged_chisel_blows_jump_off_their_mark() -> void:
	var game := _open(_ctx())
	game.select_tool(CHISEL)
	game.set_pose(Vector2(40.0, 0.5), 0.0)
	game.hold_hammer()
	_run(game, game.hammer.fill_seconds * 1.6)
	check(game.hammer.overcharge() > 0.5, "held past the green")
	var info := game.release_hammer()
	check((info.shake as Vector2).length() > 0.0, "the chisel was knocked off its mark (%s)" % str(info.shake))
	game.queue_free()


func test_file_takes_a_thin_layer_off_only_the_exposed_surface() -> void:
	var game := _open(_ctx())
	game.select_tool(FILE)
	game.set_pose(Vector2(60.0, 1.0), 0.0)
	check(game.file_grab(), "the file is laid on the top face")
	game.file_stroke(game.cfg.file_length_cells)
	game.advance(1.0 / 60.0)
	var filed: float = game.removed_by[FILE]
	check(filed > 0.0 and filed < 6.0, "a stroke the file's length shaves only a little (%.2f)" % filed)
	check_near(game.block.value(60, 2), 1.0, 0.0001, "the layer below is untouched until it is exposed")
	check(game.block.value(60, 0) < 1.0, "the top layer is thinner")
	game.queue_free()
	# Compare a stroke's worth of each tool.
	var saw := _open(_ctx())
	saw.set_pose(Vector2(60.0, -3.0), PI * 0.5)
	saw.saw_grab()
	for k in 6:
		saw.saw_stroke(game.cfg.file_length_cells)
		saw.advance(1.0 / 60.0)
	check(saw.removed_by[SAW] > filed, "the saw takes more per stroke than the file")
	saw.queue_free()


func test_overcuts_never_come_back() -> void:
	var game := _open(_ctx())
	var b := game.block
	var cy := b.centre_y()
	# As if the top waste had been sawn away already.
	for j in b.h:
		for i in b.w:
			if j < cy and not b.is_target(i, j):
				b.cells[b.idx(i, j)] = 0.0
	b.revision += 1
	var top := cy - b.half_at(60.0)
	game.select_tool(FILE)
	game.set_pose(Vector2(60.0, top + 0.5), 0.0)
	game.file_grab()
	for k in 120:
		game.file_stroke(1.5)
		game.advance(1.0 / 60.0)
	game.file_release()
	var over: float = game.measure().overcut
	check(over > 0.5, "filing below the outline cuts into the shape (%.2f)" % over)
	check(game.overcut_by[FILE] > 0.5, "and it is put down to the file")
	game.select_tool(CHISEL)
	game.set_pose(Vector2(10.0, 1.0), 0.0)
	game.hold_hammer()
	_run(game, game.hammer.fill_seconds * game.hammer.sweet_centre)
	game.release_hammer()
	game.select_tool(FILE)
	game.set_pose(Vector2(90.0, 1.0), 0.0)
	game.file_grab()
	for k in 30:
		game.file_stroke(1.5)
		game.advance(1.0 / 60.0)
	check(game.measure().overcut >= over - 0.0001, "and nothing done afterwards puts it back")
	game.queue_free()


# --- Tool speed, wear and breakage ---------------------------------------------------------------------

func test_boughsteel_cuts_trufula_at_half_speed_and_four_times_the_wear_per_cell() -> void:
	var b_ctx := _ctx()
	var a_ctx := _adamantite_ctx()
	check_eq(a_ctx.implement(SAW).item_id, &"adamantite_carving_saw", "the Adamantite saw is picked for Trufula")
	var results := {}
	for key in ["boughsteel", "adamantite"]:
		var game := _open(b_ctx if key == "boughsteel" else a_ctx)
		game.set_pose(Vector2(30.0, -3.0), PI * 0.5)
		game.saw_grab()
		var strokes := 0
		while game.kerf_length < game.block.h * 0.4 + 3.0 and strokes < 5000:
			game.saw_stroke(1.5 if strokes % 2 == 0 else -1.5)
			game.advance(1.0 / 60.0)
			strokes += 1
		results[key] = {"strokes": strokes, "removed": game.removed_by[SAW], "wear": game.wear_by[SAW]}
		game.queue_free()
	var b: Dictionary = results.boughsteel
	var a: Dictionary = results.adamantite
	# The in-air run-in is free, so compare the strokes spent in the wood.
	check(float(b.strokes) / a.strokes > 1.6, "Boughsteel needs about twice the strokes (%d vs %d)" % [b.strokes, a.strokes])
	check_near(b.wear / b.removed, 4.0 * a.wear / a.removed, 0.0001, "and wears exactly 4x per cell removed: the slower cut does not add wear")


func test_a_broken_tool_stops_and_a_spare_resumes_without_losing_work() -> void:
	var ctx := _ctx()
	var game := _open(ctx)
	var max_d: float = ctx.tool_condition(SAW).max
	# Leave the saw in hand one cell of wear from breaking.
	ctx.charge_wear(SAW, (max_d - game.cfg.saw_wear_per_cell * ctx.tool_wear_factor(SAW) * 0.5) / ctx.tool_wear_factor(SAW))
	var broke := [false]
	game.tool_broken.connect(func(r: StringName) -> void: broke[0] = r == SAW)
	game.set_pose(Vector2(30.0, -3.0), PI * 0.5)
	game.saw_grab()
	for k in 400:
		if not game.engaged:
			break
		game.saw_stroke(1.5 if k % 2 == 0 else -1.5)
		game.advance(1.0 / 60.0)
	check(broke[0], "the saw broke")
	check(not game.engaged, "the cut stopped at once")
	check(ctx.tool_broken(SAW), "the copy in hand is marked broken")
	check(not game.saw_grab(), "and cannot be used")
	var before := game.block.cells.duplicate()
	var removed_before: float = game.removed_by[SAW]
	check(removed_before > 0.0, "it had cut some wood")
	check(game.result.notes.any(func(n: String) -> bool: return n.contains("broke")), "the break is on the review")
	check(game.running, "the work is kept: the step goes on")
	# Pick a spare the way the tray does.
	var spare := {}
	for c in game.tray.copies(SAW):
		if not c.broken and not c.equipped:
			spare = c
			break
	check(not spare.is_empty(), "the tray lists working spares")
	check_eq(game.tray.copies(SAW).filter(func(c: Dictionary) -> bool: return c.broken).size(), 1, "and the broken one")
	check(game.tray.pick(SAW, spare), "a spare is taken in hand from the tray")
	check(game.tool_ready(SAW), "and works")
	check_eq(game.block.cells, before, "swapping tools changed nothing on the work")
	check(game.saw_grab(), "sawing resumes")
	for k in 30:
		game.saw_stroke(1.5 if k % 2 == 0 else -1.5)
		game.advance(1.0 / 60.0)
	check(game.removed_by[SAW] > removed_before, "and carries on from where it stopped")
	check_eq(CraftItems.count(ctx.workshop.rack, &"boughsteel_carving_saw"), 4, "the broken saw stays in the workshop")
	game.queue_free()


func test_running_out_of_every_carving_tool_puts_the_work_down() -> void:
	var ctx := _ctx()
	var game := _open(ctx)
	for r in [CHISEL, FILE]:
		for c in ctx.tool_copies(r):
			ctx.workshop.wear.charge(c.item_id, c.grade, c.index, c.max)
	for c in ctx.tool_copies(SAW):
		if not c.equipped:
			ctx.workshop.wear.charge(c.item_id, c.grade, c.index, c.max)
	ctx.charge_wear(SAW, ctx.tool_condition(SAW).max / ctx.tool_wear_factor(SAW) - 0.01)
	game.set_pose(Vector2(30.0, -3.0), PI * 0.5)
	game.saw_grab()
	CraftBench.play(game, func(g: CarvingMinigame, _dt: float) -> void: g.saw_stroke(1.5), 1.0 / 60.0, 20.0)
	check(game.result.suspended, "with no working tool left the work is put down, not failed")
	check(not game.result.failed, "nothing is lost")
	check(not (game.result.state as Dictionary).is_empty(), "its shape is kept")
	game.queue_free()


func test_the_demo_kit_carves_a_haft_with_tools_to_spare() -> void:
	for player in [CarvingBots.perfect(), CarvingBots.typical(2), CarvingBots.chiseller()]:
		var out := _play(CraftGrade.C, &"low", player)
		check(not out.result.failed, "the haft is finished on the demo kit (%s)" % out.result.fail_reason)
		var ctx: CraftMinigameContext = out.ctx
		for r in [SAW, CHISEL, FILE]:
			var broken := ctx.tool_copies(r).filter(func(c: Dictionary) -> bool: return c.broken).size()
			check(broken <= 2, "%s: %d of 4 copies broken" % [r, broken])
			check(float(out.wear_by[r]) <= ctx.tool_condition(r).max * 3.0, "%s wear %.0f leaves at least one fresh copy" % [r, out.wear_by[r]])


# --- Putting the work down --------------------------------------------------------------------------------

func test_put_down_and_picked_up_exactly_as_it_was() -> void:
	var ctx := _ctx()
	var game := _open(ctx)
	var player := CarvingBots.perfect()
	CraftBench.play(game, func(g: CarvingMinigame, dt: float) -> void:
		if g.elapsed() > 20.0:
			g.put_down()
		else:
			player.call(g, dt))
	var r := game.result
	check(r.suspended, "the work was put down")
	check(r.progress > 0.2 and r.progress < 1.0, "part-way (%.2f)" % r.progress)
	check(r.precision_so_far >= 0.0, "with its precision so far measured")
	var cells := game.block.cells.duplicate()
	var removed: float = game.removed_by[SAW]
	game.queue_free()

	var w := CraftWorkpiece.new()
	w.state = r.state
	w.seconds = r.seconds
	var ctx2 := _ctx()
	ctx2.workpiece = w
	var again := _open(ctx2)
	var max_diff := 0.0
	for k in cells.size():
		max_diff = maxf(max_diff, absf(cells[k] - again.block.cells[k]))
	check(max_diff <= 0.5 / 255.0 + 0.0001, "every cell comes back (worst %.4f)" % max_diff)
	check_near(again.removed_by[SAW], removed, 0.001, "with its totals")
	check(again.elapsed() >= r.seconds - 0.001, "the clock counts the earlier sitting")
	var out := CraftBench.play(again, CarvingBots.perfect())
	check(not out.failed and out.precision_score > 0.97, "and it can be finished (%.3f)" % out.precision_score)
	again.queue_free()


func test_a_real_run_carves_a_haft_across_two_sittings() -> void:
	var s := CraftSession.standalone({"max_mana": 400.0})
	CraftItems.add(s.inventory, &"trufula_root", 2)
	var run := s.start_run(&"trufula_haft")
	var ctx := run.begin_manual()
	check(ctx != null, "the haft can be started with the demo kit: %s" % run.last_error)
	var game := _open(ctx)
	var player := CarvingBots.perfect()
	var r := CraftBench.play(game, func(g: CarvingMinigame, dt: float) -> void:
		if g.elapsed() > 15.0:
			g.put_down()
		else:
			player.call(g, dt))
	game.queue_free()
	run.finish_manual(r)
	check_eq(s.workshop.workpieces.size(), 1, "the half-carved haft waits in the workshop")
	var again := s.resume_run(s.workshop.workpieces[0])
	var ctx2 := again.begin_manual()
	check(ctx2 != null and ctx2.workpiece != null, "it is picked up again: %s" % again.last_error)
	var game2 := _open(ctx2)
	var r2 := CraftBench.play(game2, CarvingBots.perfect())
	game2.queue_free()
	var review := again.finish_manual(r2)
	check(review != null and review.passed(), "the haft is finished")
	check_eq(CraftItems.count(s.inventory, &"trufula_haft"), 1, "one Trufula haft made")
	check_eq(s.workshop.workpieces.size(), 0, "nothing left unfinished")
