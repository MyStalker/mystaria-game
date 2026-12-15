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
	# R3: tolerance 3 s -> 5 s. Two faces (and the turn between them) about double the scripted
	# player's steps, and with them the frame-rounding of each step; the score is unchanged.
	check_near(half.result.seconds, full.result.seconds, 5.0, "in the same minigame time")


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

## R4 (Stalker: "the ONLY thing that should cause rotation is Q and E. Not mouse movement"):
## replaces R3's test_ctrl_moves_the_tool_without_turning_it (moving used to turn the tool unless
## Ctrl was held). Moving now never turns it, with or without Ctrl, and the wheel does nothing.
func test_mouse_movement_never_turns_the_tool() -> void:
	var game := _open(_ctx())
	game.set_anchors_preset(Control.PRESET_TOP_LEFT)
	game.size = Vector2(1600, 900)
	game._layout()
	game.set_pose(Vector2(20.0, -4.0), 0.0)
	game.move_tip(Vector2(20.0, 4.0))
	check_near(game.angle, 0.0, 0.0001, "moving the tool keeps its angle")
	check_eq(game.tip, Vector2(20.0, 4.0), "but moves it")
	# Real mouse events: motion in every direction, with and without Ctrl, and the wheel.
	var at := game.to_screen(Vector2(20.0, 4.0))
	for k in 40:
		var ev := InputEventMouseMotion.new()
		ev.position = at + Vector2(cos(k * 0.7), sin(k * 1.3)) * 30.0 * (k % 5)
		ev.relative = Vector2(cos(k * 0.7), sin(k * 1.3)) * 30.0
		ev.ctrl_pressed = k % 2 == 0
		game._gui_input(ev)
	check_near(game.angle, 0.0, 0.0001, "mouse motion never turns the tool")
	for button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = button
		wheel.pressed = true
		wheel.position = at
		game._gui_input(wheel)
	check_near(game.angle, 0.0, 0.0001, "nor does the mouse wheel")
	_key(game, KEY_CTRL, true)
	_key(game, KEY_SHIFT, true)
	check(game.focus_held, "Shift still focuses")
	_key(game, KEY_SHIFT, false)
	check(not game.focus_held, "letting go of Shift ends the focus")
	_key(game, KEY_CTRL, false)
	check_near(game.angle, 0.0, 0.0001, "modifier keys turn nothing either")
	game.queue_free()


func test_q_and_e_turn_the_tool() -> void:
	var game := _open(_ctx())
	game.set_pose(Vector2(20.0, -4.0), 0.0)
	var step := deg_to_rad(game.cfg.rotate_step_degrees)
	_key(game, KEY_E, true)
	_key(game, KEY_E, false)
	check_near(game.angle, step, 0.0001, "a tap of E turns the tool one step")
	_key(game, KEY_Q, true)
	_key(game, KEY_Q, false)
	check_near(game.angle, 0.0, 0.0001, "a tap of Q turns it back")
	# Held: keeps turning on the minigame clock, and stops when let go.
	_key(game, KEY_E, true)
	_run(game, 1.0)
	var held := game.angle
	var expect := step + deg_to_rad(game.cfg.rotate_hold_degrees_per_second) * (1.0 - game.cfg.rotate_hold_delay_seconds)
	check_near(held, expect, 0.05, "holding E keeps turning it (%.2f rad)" % held)
	_key(game, KEY_E, false)
	_run(game, 0.5)
	check_near(game.angle, held, 0.0001, "letting go stops it")
	# Half speed turns it just as far per minigame second.
	var slow := _open(_ctx(CraftGrade.C, &"low", {"speed": 0.5}))
	slow.set_pose(Vector2(20.0, -4.0), 0.0)
	_key(slow, KEY_E, true)
	var t0 := slow.elapsed()
	while slow.elapsed() - t0 < 1.0 - 0.0001:
		slow.advance(1.0 / 60.0)
	check_near(slow.angle, held, 0.05, "the same turn per minigame second at half speed")
	slow.queue_free()
	# A grabbed saw is locked to its line: Q / E do nothing then.
	game.set_pose(Vector2(4.4, -3.0), PI * 0.5)
	game.saw_grab()
	_key(game, KEY_Q, true)
	_run(game, 0.5)
	_key(game, KEY_Q, false)
	check_near(game.angle, PI * 0.5, 0.0001, "a saw in the cut does not turn")
	game.queue_free()


func test_ctrl_q_and_e_turn_the_work_and_r_no_longer_does() -> void:
	var game := _open(_ctx())
	var a0 := game.angle
	_key(game, KEY_R, true)
	check_eq(game.face, CarvingMinigame.FACE_SIDE, "R no longer turns the work (R4)")
	_key_ctrl(game, KEY_E)
	check_eq(game.face, CarvingMinigame.FACE_TOP, "Ctrl + E turns the work a quarter turn")
	check_near(game.angle, a0, 0.0001, "and leaves the tool's angle alone")
	_key_ctrl(game, KEY_Q)
	check_eq(game.face, CarvingMinigame.FACE_SIDE, "Ctrl + Q turns it back")
	check_eq(game.turns, 2, "two turns")
	game.queue_free()


func _key_ctrl(game: CarvingMinigame, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.ctrl_pressed = true
	ev.pressed = true
	game._unhandled_input(ev)
	ev = ev.duplicate()
	ev.pressed = false
	game._unhandled_input(ev)


func _key(game: CarvingMinigame, key: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = pressed
	game._unhandled_input(ev)


## First row with wood at or below the log's top edge in every column listed (R3: the blank is a
## log, so the top rows of a column may never have held wood).
func _wood_row(game: CarvingMinigame, columns: Array) -> int:
	var row := 0
	for i in columns:
		var j := 0
		while j < game.block.h and not game.block.present(i, j):
			j += 1
		row = maxi(row, j)
	return row


func test_saw_cuts_along_its_locked_line_and_lumps_fall_away() -> void:
	var game := _open(_ctx())
	# A slanted cut across the left end of the log, well clear of the shape (R3: the log's corners
	# are rounded off, so the old cut across the block's top-left corner found almost no wood).
	var from := Vector2(4.4, -3.0)
	var dir := Vector2(0.02, 1.0).normalized()
	game.set_pose(from, dir.angle())
	check(game.saw_grab(), "the handle is grabbed")
	var a0 := game.angle
	for k in 400:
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
	check(game.fell_cells > 0, "the end it cut free fell away")
	check(not game.block.column_has_wood(2) and not game.block.column_has_wood(1), "all of it")
	# Everything that went is near the line or was cut free; wood beyond the line is untouched.
	check(game.block.present(12, _wood_row(game, [12])), "wood away from the cut is untouched")
	game.queue_free()


func test_chisel_strikes_take_a_chip_where_it_points() -> void:
	var game := _open(_ctx())
	game.select_tool(CHISEL)
	# R3: rows measured from the log's top edge (the blank is a log, not a block).
	var r0 := _wood_row(game, [36, 40, 42])
	var edge := Vector2(40.0, r0 + 0.5)
	game.set_pose(edge, 0.0)
	check(game.hold_hammer(), "the hammer is raised over the chisel")
	while game.hammer.charge < game.hammer.sweet_centre:
		game.advance(1.0 / 60.0)
	var info := game.release_hammer()
	check(info.removed > 0.0, "a clean blow knocks out a chip (%.1f)" % info.removed)
	check(not game.block.present(42, r0), "ahead of the edge, along the chisel")
	check(game.block.present(36, r0), "not behind it")
	_run(game, game.cfg.chisel_recover_seconds + 0.05)
	# Angled: a second chip pointing down-right takes wood on that diagonal.
	var r1 := _wood_row(game, [60, 62])
	game.set_pose(Vector2(60.0, r1 - 0.5), deg_to_rad(35.0))
	game.hold_hammer()
	while game.hammer.charge < game.hammer.sweet_centre:
		game.advance(1.0 / 60.0)
	game.release_hammer()
	check(not game.block.present(62, r1 + 1) and game.block.present(62, r1 + 6), "an angled strike chips along its angle")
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
	# R3: the top layer is wherever the log's bark starts in this column.
	var r := _wood_row(game, [60])
	game.set_pose(Vector2(60.0, r + 1.0), 0.0)
	check(game.file_grab(), "the file is laid on the top face")
	game.file_stroke(game.cfg.file_length_cells)
	game.advance(1.0 / 60.0)
	var filed: float = game.removed_by[FILE]
	check(filed > 0.0 and filed < 6.0, "a stroke the file's length shaves only a little (%.2f)" % filed)
	check_near(game.block.value(60, r + 2), 1.0, 0.0001, "the layer below is untouched until it is exposed")
	check(game.block.value(60, r) < 1.0 and game.block.value(60, r) > 0.0, "the top layer is thinner")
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


# --- R3: the log, two faces, focus and the review (Stalker's playtest notes) ------------------------------

## Plays until Finish puts the piece on the turntable (or the step ends).
func _play_to_review(game: CarvingMinigame, player: Callable) -> void:
	for k in 60 * 600:
		if game.reviewing or not game.running:
			return
		player.call(game, 1.0 / 60.0)
		if not game.reviewing:
			game.advance(1.0 / 60.0)


func test_the_blank_is_a_log_not_a_block() -> void:
	var game := _open(_ctx())
	for f in 2:
		var b: CarvingBlock = game.faces[f]
		check(not b.present(0, 0) and not b.present(b.w - 1, 0) and not b.present(0, b.h - 1) and not b.present(b.w - 1, b.h - 1),
			"face %d: the corners are rounded off (no wood there)" % f)
		check(not b.in_log(0, 0) and b.in_log(b.w / 2, b.h / 2), "face %d: wood outside the outline never existed" % f)
		var all_target_in := true
		var outside := 0
		var bark := 0
		var ends := 0
		for j in b.h:
			for i in b.w:
				var k := b.idx(i, j)
				if b.target[k] == 1 and not b.in_log(i, j):
					all_target_in = false
				if b.skin[k] == CarvingBlock.SKIN_NONE:
					outside += 1
					check(b.cells[k] == 0.0, "face %d: no wood at (%d, %d) outside the log" % [f, i, j])
				elif b.skin[k] == CarvingBlock.SKIN_BARK:
					bark += 1
				elif b.skin[k] == CarvingBlock.SKIN_END:
					ends += 1
		check(all_target_in, "face %d: the whole target shape lies inside the log" % f)
		check(outside > b.w * 2, "face %d: a band outside the log on both sides (%d cells)" % [f, outside])
		check(bark > b.w * 2, "face %d: bark on the outside cells (%d)" % [f, bark])
		check(ends > b.h * 2, "face %d: end grain at the sawn ends (%d)" % [f, ends])
		check_eq(b.waste_cells, b.w * b.h - b.target_cells - outside, "face %d: only wood in the log counts as waste" % f)
		# The outline wanders a little: the log is not a perfect band.
		var tops := {}
		for i in range(10, b.w - 10):
			tops[snappedf(b.log_top[i], 0.25)] = true
		check(tops.size() > 3, "face %d: the bark line is irregular (%d heights)" % [f, tops.size()])
	check(game.faces[0].log_top != game.faces[1].log_top, "the two faces have their own bumps")
	check_near(game.measure().waste_removed_share, 0.0, 0.0001, "nothing carved yet")
	game.queue_free()


func test_turning_the_work_switches_faces() -> void:
	var game := _open(_ctx())
	check_eq(game.face, CarvingMinigame.FACE_SIDE, "work starts on the side face")
	check(game.block == game.faces[0], "the side face's grid is being worked")
	check(game.faces[0].target_cells != game.faces[1].target_cells, "each face has its own target profile")
	# A cut on the side face.
	game.set_pose(Vector2(-2.0, 10.0), Vector2(1.0, -1.0).angle())
	game.saw_grab()
	for k in 120:
		game.saw_stroke(1.4 if k % 2 == 0 else -1.4)
		game.advance(1.0 / 60.0)
	check(game.engaged, "the saw is in the cut")
	var side_before := game.faces[0].cells.duplicate()
	var top_before := game.faces[1].cells.duplicate()
	_key_ctrl(game, KEY_E)
	check_eq(game.face, CarvingMinigame.FACE_TOP, "Ctrl + E turns the work to the top face at once (R before R4)")
	check(game.block == game.faces[1], "and its grid is the one worked now")
	check(not game.engaged, "turning lets go of the saw")
	check_eq(game.faces[0].cells, side_before, "the side face keeps its cuts")
	check_eq(game.faces[1].cells, top_before, "the top face is untouched by them")
	# Work on the top face only touches the top face.
	game.select_tool(FILE)
	var r := _wood_row(game, [60])
	game.set_pose(Vector2(60.0, r + 1.0), 0.0)
	game.file_grab()
	for k in 10:
		game.file_stroke(2.0)
		game.advance(1.0 / 60.0)
	game.file_release()
	check(game.faces[1].cells != top_before, "filing works the top face")
	check_eq(game.faces[0].cells, side_before, "and leaves the side face alone")
	game.turn_work()
	check_eq(game.face, CarvingMinigame.FACE_SIDE, "the button turns it back")
	check_eq(game.turns, 2, "two turns")
	# Precision is measured over both faces: one carved face is far from a finished piece.
	var m := game.measure()
	var a := game.faces[0].measure()
	var b := game.faces[1].measure()
	check_near(m.excess, a.excess + b.excess, 0.001, "waste left is counted on both faces")
	check(m.excess_depth > a.excess_depth * 0.3, "averaged all round the piece")
	game.queue_free()


func test_an_end_sawn_off_one_face_is_gone_from_the_other() -> void:
	var game := _open(_ctx())
	var x := game.faces[0].profile[0].x - 2.5
	game.set_pose(Vector2(x, -4.0), PI * 0.5)
	game.saw_grab()
	for k in 600:
		if game.kerf_length > game.block.h + 8.0:
			break
		game.saw_stroke(1.5 if k % 2 == 0 else -1.5)
		game.advance(1.0 / 60.0)
	game.saw_release()
	_run(game, 0.3)
	check(not game.faces[0].column_has_wood(1), "the end fell off the side face")
	check(not game.faces[1].column_has_wood(1), "and is gone from the top face too")
	check(game.faces[1].column_has_wood(roundi(x) + 3), "the rest of the top face is still there")
	game.queue_free()


func test_focus_spends_stamina_then_mana() -> void:
	var ctx := _ctx()
	ctx.practice = false
	var game := _open(ctx)
	var pool := ctx.stamina
	var start: float = pool.current
	game.set_focus_held(true)
	check(game.focus_held, "Shift focuses")
	_run(game, 2.0)
	check(pool.current < start - 1.0, "focusing spends working stamina (%.1f of %.1f left)" % [pool.current, start])
	check(game.result.stamina_spent > 0.0 and game.result.mana_spent == 0.0, "from the pool while it lasts")
	check_near(game.result.stamina_spent, (game.cfg.focus_stamina_per_second) * 2.0, 0.2, "at the configured rate per second")
	# Pool empty: it carries on from mana.
	pool.current = 0.0
	var mana_before := pool.vitals.mana()
	_run(game, 1.0)
	check(game.focus_held, "still focused")
	check(game.result.mana_spent > 0.0 and pool.vitals.mana() < mana_before, "once the pool is empty it costs mana (%.2f)" % game.result.mana_spent)
	# Nothing left at all: focus drops.
	pool.current = 0.0
	pool.vitals.spend_mana(pool.vitals.mana())
	_run(game, 0.2)
	check(not game.focus_held, "with no stamina or mana focus drops")
	game.set_focus_held(false)
	# Not focusing costs nothing.
	var spent: float = game.result.stamina_spent + game.result.mana_spent
	_run(game, 1.0)
	check_near(game.result.stamina_spent + game.result.mana_spent, spent, 0.0001, "letting go stops the cost")
	game.queue_free()


func test_focus_shows_the_target_through_see_through_waste() -> void:
	var game := _open(_ctx())
	var b := game.block
	var waste := Vector2i(-1, -1)
	var tgt := Vector2i(b.w / 2, roundi(b.centre_y()))
	for j in b.h:
		if b.present(b.w / 2, j) and not b.is_target(b.w / 2, j) and b.skin[b.idx(b.w / 2, j)] == CarvingBlock.SKIN_WOOD:
			waste = Vector2i(b.w / 2, j)
			break
	check(waste.x >= 0, "found a waste cell")
	game.face_texture(game.face, false)
	var plain: Image = game._face_images[game.face].duplicate()
	game.face_texture(game.face, true)
	var focus: Image = game._face_images[game.face]
	check(focus.get_pixelv(waste).a < plain.get_pixelv(waste).a * 0.5, "the waste goes see-through")
	check_near(focus.get_pixelv(tgt).a, 1.0, 0.01, "the target stays solid")
	check(game.block.target_grid_segments().size() > 100, "and its blocks are drawn as a grid")
	game.queue_free()


func test_finishing_shows_the_piece_turning_before_it_is_handed_in() -> void:
	var game := _open(_ctx())
	_play_to_review(game, CarvingBots.perfect())
	check(game.reviewing and game.running, "Finish puts the piece on the turntable; the step is not over yet")
	var t := game.elapsed()
	var a0 := game.review_angle
	for k in 120:
		game.advance(1.0 / 60.0)
	check_near(game.elapsed(), t, 0.0001, "the clock is stopped while it is looked over (no time, no timeout)")
	# R4: only Q / E turn the piece (it used to turn by itself, by dragging and with R).
	check_near(game.review_angle, a0, 0.0001, "the piece no longer turns by itself")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(600, 400)
	game._gui_input(press)
	var drag := InputEventMouseMotion.new()
	drag.position = Vector2(800, 500)
	drag.relative = Vector2(200, 100)
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._gui_input(drag)
	_key(game, KEY_R, true)
	check_near(game.review_angle, a0, 0.0001, "nor by dragging, nor with R")
	_key(game, KEY_E, true)
	for k in 30:
		game.advance(1.0 / 60.0)
	_key(game, KEY_E, false)
	var spun := game.review_angle
	check(spun - a0 > 0.3, "holding E turns it (%.2f rad)" % (spun - a0))
	game.advance(0.5)
	check_near(game.review_angle, spun, 0.0001, "and it stops when E is let go")
	_key(game, KEY_Q, true)
	for k in 30:
		game.advance(1.0 / 60.0)
	_key(game, KEY_Q, false)
	check_near(game.review_angle, a0, 0.02, "holding Q turns it back")
	_key_ctrl(game, KEY_E)
	check_near(wrapf(game.review_angle - a0, -PI, PI), PI * 0.5, 0.02, "Ctrl + E turns it a quarter turn")
	check(game.running and game.reviewing, "still on the turntable")
	check_near(game.elapsed(), t, 0.0001, "turning it costs no time")
	# A perfect carve looks exactly like the target shape; nothing hangs off.
	var piece := CarvingTurntable.volumes(game._review_boxes)
	var shape := CarvingTurntable.volumes(game._review_target_boxes)
	check(piece.waste <= shape.target * 0.02, "almost no waste left hanging off (%.0f of %.0f)" % [piece.waste, shape.target])
	check(piece.target >= shape.target * 0.98, "the shape is all there (%.0f of %.0f)" % [piece.target, shape.target])
	check(game.reference_art() == null, "no final art yet: the target shape turns beside it as the reference")
	# Keep carving goes back; the second Finish hands it in.
	game.keep_carving()
	check(not game.reviewing and game.running, "Keep carving goes back to work")
	game.finish()
	check(game.reviewing, "Finish again")
	game.hand_in()
	check(not game.running and not game.result.failed, "Hand it in ends the step")
	check(game.result.precision_score > 0.97, "with the precision measured at Finish (%.3f)" % game.result.precision_score)
	check_near(game.result.seconds, t, 0.05, "and the time at Finish")
	game.queue_free()


func test_a_rough_carve_shows_waste_hanging_off() -> void:
	var game := _open(_ctx())
	# Only the side face sawn: the top face's waste is still all there.
	var ops := CarvingBots.saw_cuts(game.faces[0], game.saw_half_width() + 1.2)
	var player := CarvingBots._runner(func(g: CarvingMinigame) -> Array:
		var out: Array = []
		for c in ops:
			out.append({"kind": "saw", "from": c.from, "to": c.to, "face": 0})
		out.append({"kind": "finish"})
		return out)
	_play_to_review(game, player)
	check(game.reviewing and game.running, "on the turntable")
	var piece := CarvingTurntable.volumes(game._review_boxes)
	check(piece.waste > piece.target * 0.2, "uncarved wood shows as bits hanging off (%.0f vs %.0f)" % [piece.waste, piece.target])
	game.hand_in()
	check(game.result.precision_score < 0.5, "and scores low (%.2f)" % game.result.precision_score)
	game.queue_free()


func test_both_faces_are_put_down_and_picked_up() -> void:
	var game := _open(_ctx())
	game.set_pose(Vector2(-2.0, 10.0), Vector2(1.0, -1.0).angle())
	game.saw_grab()
	for k in 200:
		game.saw_stroke(1.4 if k % 2 == 0 else -1.4)
		game.advance(1.0 / 60.0)
	game.saw_release()
	_run(game, 0.2)
	game.turn_work()
	game.select_tool(FILE)
	var r := _wood_row(game, [70])
	game.set_pose(Vector2(70.0, r + 1.0), 0.0)
	game.file_grab()
	for k in 20:
		game.file_stroke(2.0)
		game.advance(1.0 / 60.0)
	game.file_release()
	game.put_down()
	var side: PackedFloat32Array = game.faces[0].cells.duplicate()
	var top: PackedFloat32Array = game.faces[1].cells.duplicate()
	var state: Dictionary = game.result.state
	game.queue_free()
	var w := CraftWorkpiece.new()
	w.state = state
	var ctx2 := _ctx()
	ctx2.workpiece = w
	var again := _open(ctx2)
	check_eq(again.face, CarvingMinigame.FACE_TOP, "it comes back with the top face up")
	var worst := 0.0
	for k in side.size():
		worst = maxf(worst, maxf(absf(side[k] - again.faces[0].cells[k]), absf(top[k] - again.faces[1].cells[k])))
	check(worst <= 0.5 / 255.0 + 0.0001, "both faces exactly as they were (worst %.4f)" % worst)
	again.queue_free()


# --- R4: the tool bar and up to 99 tools (Stalker's notes after the full demo) -----------------------------

func test_the_tool_bar_has_a_labelled_button_with_icon_and_hotkey_per_tool() -> void:
	var game := _open(_ctx())
	game.set_anchors_preset(Control.PRESET_TOP_LEFT)
	game.size = Vector2(1600, 900)
	game._layout()
	check(game.tool_bar != null and game.tool_bar.visible, "the tool bar is up")
	check_eq(game.tool_bar.buttons.size(), CarvingMinigame.ROLES.size(), "one button per tool")
	var labels := {SAW: "Saw", CHISEL: "Chisel", FILE: "File"}
	for k in CarvingMinigame.ROLES.size():
		var r: StringName = CarvingMinigame.ROLES[k]
		var b := game.tool_bar.button_for(r)
		check(b != null, "a button for %s" % r)
		check_eq(game.tool_label(r), labels[r], "labelled %s" % labels[r])
		check_eq(CarvingMinigame.tool_hotkey(r), k + 1, "%s is number %d" % [labels[r], k + 1])
		check(b.tooltip_text.begins_with("%d  %s" % [k + 1, labels[r]]), "its tooltip names the key and the tool")
		check(game.cfg.tool_icons.get(r, null) == null, "no final icon yet for %s: the placeholder is drawn" % r)
		check_eq(b.copies_text(), "4 at hand", "the demo kit's four copies are counted")
	# The bar sits under the bench, inside the stage, clear of the right-hand column.
	var bar := Rect2(game.tool_bar.position, game.tool_bar.size)
	check(bar.end.y <= game.size.y - 100.0 and bar.position.y > game._origin.y + game.block.h * game._cell_px + 60.0, "under the bench (%s)" % bar)
	check(bar.end.x <= game.size.x - CraftToolTray.WIDTH - 16.0, "clear of the tool tray")
	# Clicking a button takes that tool.
	game.tool_bar.button_for(FILE).pressed.emit()
	check_eq(game.role, FILE, "clicking the File button takes the file")
	check_eq(game.tool_bar.button_for(FILE).visual_state(), &"selected", "and shows it selected")
	game.finish()
	check(not game.tool_bar.visible, "the bar is hidden on the review")
	game.queue_free()


func test_number_keys_select_the_tools() -> void:
	var game := _open(_ctx())
	for k in [[KEY_2, CHISEL], [KEY_3, FILE], [KEY_1, SAW], [KEY_KP_3, FILE], [KEY_KP_2, CHISEL]]:
		_key(game, k[0], true)
		_key(game, k[0], false)
		check_eq(game.role, k[1], "key %s picks %s" % [OS.get_keycode_string(k[0]), k[1]])
	game.queue_free()


func test_choosing_a_broken_tool_takes_a_spare() -> void:
	var ctx := _ctx()
	var game := _open(ctx)
	var first := ctx.implement(SAW).copy_index
	ctx.charge_wear(SAW, ctx.tool_condition(SAW).max / ctx.tool_wear_factor(SAW) + 1.0)
	check(not game.tool_ready(SAW), "the saw in hand broke")
	check_eq(game.tool_bar.button_for(SAW).copies_text(), "Broken: 3 spares", "the button says so")
	_key(game, KEY_2, true)
	_key(game, KEY_1, true)
	check_eq(game.role, SAW, "1 takes the saw again")
	check(game.tool_ready(SAW) and ctx.implement(SAW).copy_index != first, "with a working spare in hand")
	check_eq(game.working_copies(SAW), 3, "three working saws left")
	game.queue_free()


## "As well as being able to bring up to 99" (R4, read as: carving tools stack to 99, so up to 99
## of each can be brought to the bench in one slot; a guess, see the R4 notes in TUNING.md).
func test_up_to_99_carving_tools_can_be_brought_and_are_counted() -> void:
	var pack := Inventory.new(6)
	for id in [&"boughsteel_carving_saw", &"adamantite_carving_saw", &"boughsteel_carving_chisel",
			&"adamantite_carving_chisel", &"boughsteel_file", &"adamantite_file"]:
		var item := CraftItems.variant(id, CraftGrade.C)
		check_eq(pack.stack_limit(item), 99, "%s stacks to 99" % id)
	var left := CraftItems.add(pack, &"boughsteel_carving_saw", 120, CraftGrade.C)
	check_eq(left, 0, "120 saws fit")
	check_eq(pack.slots[0].qty, 99, "99 in the first slot")
	check_eq(pack.slots[1].qty, 21, "the rest in the next")
	# A session that brings 99 of each carving tool: every copy tracked and counted on the bar.
	var s := CraftSession.standalone({"kit_grade": CraftGrade.C, "station_tier": &"low"})
	for id in [&"boughsteel_carving_saw", &"boughsteel_carving_chisel", &"boughsteel_file"]:
		for st in CraftItems.stacks(s.workshop.rack, id):
			CraftItems.remove(s.workshop.rack, id, st.qty, st.grade)
		CraftItems.add(s.workshop.rack, id, 99, CraftGrade.C)
		check_eq(CraftItems.count(s.workshop.rack, id), 99, "99 %s on the rack" % id)
	var ctx := CraftBench.context(&"trufula_haft", &"carve", {"session": s, "seed": 7})
	var game := _open(ctx)
	for r in CarvingMinigame.ROLES:
		check_eq(ctx.tool_copies(r).size(), 99, "99 copies of %s tracked" % r)
		check_eq(game.tool_bar.button_for(r).copies_text(), "99 at hand", "and counted on its button")
	# Wearing one out still leaves 98.
	ctx.charge_wear(SAW, ctx.tool_condition(SAW).max / ctx.tool_wear_factor(SAW) + 1.0)
	game.choose_tool(SAW)
	check(game.tool_ready(SAW), "a spare is taken")
	check_eq(game.working_copies(SAW), 98, "98 left")
	# The Shimmer still holds tools one to a slot (inventory design), only the pack and rack stack.
	var big := Inventory.starting_pack()
	check_eq(big.shimmer.stack_limit(CraftItems.variant(&"boughsteel_carving_saw", CraftGrade.C)), 1, "the Shimmer keeps one tool a slot")
	game.queue_free()
