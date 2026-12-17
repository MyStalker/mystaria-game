extends TestCase
## The powder pressing minigame (smithing expansion section 7), played by scripted players through
## CraftBench. The checks every minigame owes are in features/crafting/MINIGAME_INTERFACE.md; the
## acceptance tests for powder processing are in the spec's section 11.

const DEF := preload("res://features/crafting/minigames/pressing/minigame.tres")
const TYPICAL_SEEDS := [1, 2, 3, 4, 5, 6, 7, 8]


func _open(options: Dictionary) -> PressingMinigame:
	var opts := {"seed": 7}
	opts.merge(options, true)
	var units: int = opts.get("batch_units", 0)
	opts.erase("batch_units")
	var workpiece: CraftWorkpiece = opts.get("workpiece")
	opts.erase("workpiece")
	var ctx := CraftBench.context(&"adamantite_billets", &"press", opts)
	if units > 0:
		# A bigger (or smaller) batch: the same step with more ore to crush and spread.
		ctx.step = ctx.step.duplicate()
		ctx.step.params = ctx.step.params.duplicate()
		ctx.step.params["batch_units"] = units
	ctx.workpiece = workpiece
	return CraftBench.open(DEF.scene, ctx, self) as PressingMinigame


func _play(options: Dictionary, player: Callable) -> Dictionary:
	var game := _open(options)
	var result := CraftBench.play(game, player)
	var out := {"result": result, "verdict": CraftBench.judge(game.context.rules, result),
		"swings": game.swings, "presses": game.presses, "lumps": game.lumps_total,
		"evenness": game.last_press.get("evenness", -1.0), "coarse": game.last_press.get("coarse", -1.0)}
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
		total += _play(opts, PressingBots.typical(s)).verdict.score
	return total / TYPICAL_SEEDS.size()


## Advances a game by `seconds` of minigame time with no player.
func _wait(game: CraftMinigame, seconds: float) -> void:
	var t := 0.0
	while t < seconds and game.running:
		game.advance(1.0 / 60.0)
		t += 1.0 / 60.0


## Loads every lump evenly and lets them land.
func _load_all(game: PressingMinigame) -> void:
	var i := 0
	while not game.bin.is_empty():
		game.pick_ore()
		game.drop_ore(game.tray.width * (i + 0.5) / game.lumps_total)
		i += 1
	_wait(game, 1.5)


func _space() -> InputEventKey:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_SPACE
	ev.physical_keycode = KEY_SPACE
	return ev


# --- Registration -------------------------------------------------------------------------------

func test_pressing_is_registered_for_the_press_operation() -> void:
	var def := CraftMinigames.find(&"press")
	check(def != CraftMinigames.stand_in(), "press steps no longer use the stand-in")
	check_eq(def.operation, &"press", "registered for press")
	check(def.config is PressingConfig, "its settings come from pressing.tres")
	var game := _open({})
	check(game is PressingMinigame, "the scene's root is the pressing minigame")
	check(game.cfg == def.config, "the minigame plays by the registered config")
	check(game.tray is SmeltingFirebox, "the powder is the smelting fire bed's simulation, reused")
	check(not game.guide_lines().is_empty(), "the Guide gets controls")
	check_near(game.batch_par, game.cfg.par_seconds_per_unit * 4.0, 0.01, "par scales with the batch (4 units)")
	game.queue_free()


# --- The checks every minigame owes ------------------------------------------------------------

func test_perfect_player_is_never_capped_by_grade() -> void:
	for tier: StringName in [&"high", &"low"]:
		for grade in [CraftGrade.S, CraftGrade.A, CraftGrade.B, CraftGrade.C]:
			var out := _play(_kit(grade, tier), PressingBots.perfect)
			var label := "kit %s, %s stations" % [CraftGrade.letter(grade), tier]
			check(not out.result.failed, "perfect play does not fail (%s): %s" % [label, out.result.fail_text])
			check(out.verdict.score >= 95.0, "perfect play scores about 100 (%s, got %.1f)" % [label, out.verdict.score])
			check_eq(out.verdict.grade, CraftGrade.S, "perfect play is an S (%s)" % label)


func test_typical_player_with_either_kit() -> void:
	var best := _typical_mean(_kit(CraftGrade.S, &"high"))
	var worst := _typical_mean(_kit(CraftGrade.C, &"low"))
	check(best >= 82.0, "typical play with the S kit is an A (mean %.1f)" % best)
	check(worst >= 55.0, "typical play with the C kit still passes comfortably (mean %.1f)" % worst)
	# One tool quality for now (Dec 17): only the station tier can still differ.
	check(best >= worst, "Low stations are no easier (S %.1f vs C %.1f)" % [best, worst])


func test_pressing_lumps_is_an_f() -> void:
	var out := _play(_kit(CraftGrade.C, &"low"), PressingBots.no_crush)
	check(not out.result.failed, "taking out an uncrushed compact is allowed")
	check(out.coarse > 0.9, "the press shows the ore is still in lumps (%.2f)" % out.coarse)
	check_eq(out.verdict.grade, CraftGrade.F, "and it grades F (score %.1f)" % out.verdict.score)


func test_unspread_powder_scores_lower() -> void:
	var even := _play(_kit(CraftGrade.S, &"high"), PressingBots.perfect)
	var heaped := _play(_kit(CraftGrade.S, &"high"), PressingBots.no_brush)
	check(heaped.evenness < even.evenness - 0.05, "never brushing leaves it uneven (%.2f vs %.2f)" % [heaped.evenness, even.evenness])
	check(heaped.verdict.score < even.verdict.score, "and scores lower")


func test_never_pressing_times_out() -> void:
	# Time limits are off for now (Dec 17, 2026); this checks the switch still works.
	var limits: CraftGradesConfig = load("res://data/config/crafting/grades.tres")
	limits.timeout_par_multiple = 3.0
	var out := _play(_kit(CraftGrade.S, &"high"), PressingBots.dawdler)
	check(out.result.failed, "loading and waiting fails")
	check_eq(out.result.fail_reason, &"timeout", "it times out")
	limits.timeout_par_multiple = 0.0


func test_speed_slider_does_not_change_the_score() -> void:
	var scores := []
	for speed in [1.0, 0.5]:
		scores.append(_play(_kit(CraftGrade.C, &"low", {"speed": speed, "seed": 3}), PressingBots.perfect).verdict.score)
	check_near(scores[1], scores[0], 1.5, "perfect play scores the same at 50% speed")


func test_config_changes_behaviour_without_code() -> void:
	var cfg := (DEF.config as PressingConfig).duplicate() as PressingConfig
	var base := _play(_kit(CraftGrade.S, &"high"), PressingBots.perfect)
	cfg.toughness_per_unit *= 2.0
	var tough := _play(_kit(CraftGrade.S, &"high", {"config": cfg}), PressingBots.perfect)
	check(tough.swings > base.swings, "tougher ore takes more strikes (%d vs %d)" % [tough.swings, base.swings])
	cfg = (DEF.config as PressingConfig).duplicate() as PressingConfig
	cfg.lumps_per_ore = 4
	var g := _open({"config": cfg})
	check_eq(g.lumps_total, 16, "4 ore in 4 lumps each")
	g.queue_free()


# --- Spec section 11: powder processing ----------------------------------------------------------

func test_large_ore_pieces_progressively_shed_fragments() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	var tray := game.tray
	var big := tray.load_lump(50.0, 1.0)
	_wait(game, 1.0)
	var work := game.cfg.strike_work
	var hit := tray.strike(big.pos, work)
	check_eq(hit.shattered, 0, "one strike does not crack a big lump through")
	check_eq(hit.chipped, 1, "but chips it")
	check(tray.pieces.size() >= 2, "a smaller fragment breaks away (%d pieces)" % tray.pieces.size())
	check(big.fuel < 1.0, "the big lump is smaller")
	check(tray.crack_of(big) > 0.0, "and cracked")
	var strikes := 1
	while tray.pieces.has(big) and strikes < 20:
		_wait(game, 0.3)
		tray.strike(big.pos, work)
		strikes += 1
	check(strikes >= 3, "a big lump takes several strikes (%d)" % strikes)
	check(not tray.pieces.has(big), "and then cracks into pieces")
	_wait(game, 1.0)
	var small: SmeltingFirebox.Piece = null
	for p in tray.pieces:
		if small == null or p.fuel < small.fuel:
			small = p
	if small != null:
		tray.strike(small.pos, work)
		check(not tray.pieces.has(small), "a small fragment crushes in one strike")
	check_near(tray.lump_ore() + tray.powder_ore(), 1.0, 0.011, "no ore is lost or made: every unit is a lump or powder")
	check(tray.dust_counts().y > 0, "repeated strikes make powder")
	game.queue_free()


func test_bigger_batches_need_more_ore_and_work_but_grade_the_same() -> void:
	var small := _play(_kit(CraftGrade.S, &"high"), PressingBots.perfect)
	var big := _play(_kit(CraftGrade.S, &"high", {"batch_units": 12}), PressingBots.perfect)
	check_eq(small.lumps, 8, "4 ore in 8 lumps")
	check_eq(big.lumps, 24, "an armour-sized batch: 12 ore in 24 lumps")
	check(big.swings > small.swings * 2, "and far more strikes (%d vs %d)" % [big.swings, small.swings])
	check(big.result.seconds > small.result.seconds * 1.8, "and time (%.0f s vs %.0f s)" % [big.result.seconds, small.result.seconds])
	check(big.verdict.score >= 95.0, "but perfect play still scores about 100: grading is normalised to the batch (got %.1f)" % big.verdict.score)


func test_the_brush_redistributes_powder_without_losing_any() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	var tray := game.tray
	# A heap of powder against the left wall.
	for i in 6:
		for k in 30:
			tray.columns[i].append(SmeltingFirebox.POWDER)
	tray.loaded_ore = 180 * tray.cfg.powder_fuel_per_grain
	var before := tray.dust_grains()
	var spread_before: float = tray.report().unevenness
	var y := tray.height - 4.0 * tray.cfg.grain_height
	game.start_brush(Vector2(5.0, y))
	var x := 5.0
	while x < tray.width - 5.0:
		x += 0.6
		game.move_brush(Vector2(x, y))
		game.advance(1.0 / 60.0)
	game.stop_brush()
	_wait(game, 1.0)
	check_eq(tray.dust_grains(), before, "the brush moves powder; it does not destroy it")
	var far := 0
	for i in range(10, tray.columns.size()):
		far += tray.columns[i].size()
	check(far >= 10, "powder was carried across the die (%d grains past the heap)" % far)
	check(tray.report().unevenness < spread_before * 0.85, "and the die is more even (%.2f from %.2f)" % [tray.report().unevenness, spread_before])
	game.queue_free()


func _flat_layer(game: PressingMinigame, grains: int) -> void:
	var tray := game.tray
	for col in tray.columns:
		for k in grains:
			col.append(SmeltingFirebox.POWDER)
	tray.loaded_ore = tray.columns.size() * grains * tray.cfg.powder_fuel_per_grain


func _column_sizes(game: PressingMinigame) -> Array:
	var out := []
	for col in game.tray.columns:
		out.append(col.size())
	return out


func test_the_brush_moves_only_with_the_hand() -> void:
	# Stalker, Dec 17: the crushing brush moves only when the hand moves; only smelting's brush
	# sweeps by itself.
	var game := _open(_kit(CraftGrade.S, &"high"))
	var tray := game.tray
	_flat_layer(game, 8)
	_wait(game, 0.5)
	var y := tray.height - 9.0 * tray.cfg.grain_height
	check(game.start_brush(Vector2(30.0, y)), "the brush goes down in the die")
	var head0 := game.brush_head().get_center()
	var cols0 := _column_sizes(game)
	var strokes0 := game.strokes
	_wait(game, 2.0)
	check_near(game.brush_head().get_center().x, head0.x, 0.001, "held still for 2 s, the brush does not move")
	check_eq(_column_sizes(game), cols0, "and moves no powder")
	check(not game.brush_down(), "a brush held still is not sweeping")
	check_eq(game.strokes, strokes0, "and holding it still costs no strokes (no wear, no stamina)")
	# Move the hand 20 units right in one go: the head follows exactly that far, then stops.
	game.move_brush(Vector2(50.0, y))
	_wait(game, 0.05)
	check(game.brush_down(), "moving the hand sweeps the brush")
	check(game.brush_facing > 0.0, "the way the hand moved")
	_wait(game, 1.0)
	check_near(game.brush_head().get_center().x, head0.x + 20.0, 0.01, "the head goes exactly as far as the hand (%.2f)" % (game.brush_head().get_center().x - head0.x))
	var cols1 := _column_sizes(game)
	_wait(game, 1.0)
	check_near(game.brush_head().get_center().x, head0.x + 20.0, 0.01, "and stays there once the hand stops")
	check_eq(_column_sizes(game), cols1, "pushing nothing more")
	# Back left 5 units.
	game.move_brush(Vector2(45.0, y))
	_wait(game, 0.5)
	check_near(game.brush_head().get_center().x, head0.x + 15.0, 0.01, "moving back brings it back as far")
	check(game.brush_facing < 0.0, "turned the other way")
	game.stop_brush()
	game.queue_free()


func test_a_heavy_lump_stops_the_brush_but_it_can_back_away() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	var tray := game.tray
	var lump := tray.add_piece(Vector2(60.0, tray.height - 4.0), 1.0)
	_wait(game, 1.5)
	var y := lump.pos.y
	game.start_brush(Vector2(20.0, y))
	var x := 20.0
	while x < 90.0:
		x += 1.0
		game.move_brush(Vector2(x, y))
		game.advance(1.0 / 60.0)
	_wait(game, 0.3)
	var head := game.brush_head()
	check(head.end.x <= lump.pos.x - lump.r * 0.5, "the head stops at the lump (head ends %.1f, lump at %.1f)" % [head.end.x, lump.pos.x])
	check(tray.pieces.has(lump) and absf(lump.pos.x - 60.0) < 1.0, "the heavy lump is not shoved")
	var stuck_x := head.get_center().x
	game.move_brush(Vector2(x - 10.0, y))
	_wait(game, 0.5)
	check_near(game.brush_head().get_center().x, stuck_x - 10.0, 0.01, "moving the hand back frees it at once")
	game.stop_brush()
	game.queue_free()


func test_space_presses_and_the_cycle_can_repeat() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	check(not game.compress(), "the press waits until all the ore is in")
	_load_all(game)
	game._unhandled_input(_space())
	check(game.pressing(), "Space brings the press down")
	_wait(game, game.cfg.compress_seconds + 0.1)
	check_eq(game.presses, 1, "one press")
	check(game.press_fresh, "the reading is current")
	check(game.last_press.coarse > 0.9, "and shows the lumps were never crushed")
	# Crush a little, and the reading is out of date.
	game.start_charge(game.tray.pieces[0].pos)
	_wait(game, game.hammer.fill_seconds)
	game.release_strike()
	_wait(game, 0.5)
	check(not game.press_fresh, "changing the work makes the last press out of date")
	check(not game.take_out(), "so the compact cannot be taken out")
	check(game.running, "the work goes on")
	game._unhandled_input(_space())
	_wait(game, game.cfg.compress_seconds + 0.1)
	check_eq(game.presses, 2, "pressing again is fine: no fixed number of presses")
	check(game.take_out(), "then it can be taken out")
	check(not game.running and not game.result.failed, "and the step completes")
	game.queue_free()


# --- Tools and unfinished work -------------------------------------------------------------------

func test_a_broken_hammer_stops_striking_and_keeps_the_work() -> void:
	var session := CraftSession.standalone(_kit(CraftGrade.C, &"low"))
	CraftItems.add(session.workshop.rack, &"boughsteel_hammer", 1, CraftGrade.C)
	var game := _open({"session": session})
	_load_all(game)
	var imp := game.context.implement(&"hammer")
	var left := session.workshop.wear.durability(imp.item_id, imp.grade, imp.copy_index)
	session.workshop.wear.charge(imp.item_id, imp.grade, imp.copy_index, left - 0.5)
	var ore_before := game.tray.lump_ore() + game.tray.powder_ore()
	var broke := []
	game.tool_broken.connect(func(r: StringName) -> void: broke.append(r))
	game.start_charge(game.tray.pieces[0].pos)
	_wait(game, 0.45)
	game.release_strike()
	_wait(game, game.cfg.swing_seconds + 0.05)
	check_eq(broke, [&"hammer"], "the hammer breaks on the strike (when it lands)")
	check(game.context.tool_broken(&"hammer"), "the copy in hand is broken")
	check(not game.start_charge(game.tray.pieces[0].pos), "and cannot strike again")
	check(game.running, "the step goes on")
	check_near(game.tray.lump_ore() + game.tray.powder_ore(), ore_before, 0.011, "the work in the die is kept")
	var copies := game.context.tool_copies(&"hammer")
	check_eq(copies.size(), 2, "the tray lists both hammers")
	var spare: Dictionary = copies.filter(func(c: Dictionary) -> bool: return not c.broken)[0]
	check(game.swap_tool(&"hammer", spare.item_id, spare.grade, spare.index), "the spare can be taken in hand")
	check(game.start_charge(game.tray.pieces[0].pos), "and crushing goes on")
	game.queue_free()


func test_put_down_and_resume_keeps_the_die_exactly() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	_load_all(game)
	for i in 3:
		game.start_charge(game.tray.pieces[0].pos)
		_wait(game, 0.45)
		game.release_strike()
		_wait(game, 0.6)
	_wait(game, 1.5)
	var snap := game.tray.snapshot()
	var seconds := game.elapsed()
	check(game.put_down(), "the work can be put down")
	check(game.result.suspended, "as unfinished work")
	check(game.result.stage != "", "with a stage name (%s)" % game.result.stage)
	var w := CraftWorkpiece.new()
	w.state = game.result.state
	w.seconds = game.result.seconds
	game.queue_free()
	var again := _open({"kit_grade": CraftGrade.S, "station_tier": &"high", "workpiece": w})
	check_eq(again.tray.pieces.size(), (snap.pieces as Array).size(), "the same lumps come back")
	check_eq(again.tray.snapshot().columns, snap.columns, "the powder is where it was")
	check_near(again.elapsed(), seconds, 0.05, "the time so far counts towards the speed score")
	check(again.bin.is_empty(), "the ore is still all in the die")
	var result := CraftBench.play(again, PressingBots.perfect)
	check(not result.failed, "and the work can be finished")
	again.queue_free()



# --- In a real run --------------------------------------------------------------------------------

func test_the_adamantite_chain_presses_and_sinters_for_real() -> void:
	var s := CraftSession.standalone({"rules": CraftRules.load_default(true), "kit_grade": CraftGrade.C, "station_tier": &"low", "max_mana": 1000.0})
	CraftItems.add(s.inventory, &"tungsten_ore", 4)
	CraftItems.add(s.inventory, &"coal", 10)
	var run := s.start_run(&"adamantite_billets")
	var ctx := run.begin_manual()
	check(ctx != null, "the press step starts: %s" % run.last_error)
	if ctx == null:
		return
	check_eq(ctx.operation, &"press", "with the press")
	check_eq(CraftItems.count(s.inventory, &"tungsten_ore"), 0, "the ore is taken")
	var press := CraftBench.open(CraftMinigames.find(&"press").scene, ctx, self) as PressingMinigame
	check(press != null, "the pressing minigame plays it")
	# Load and crush a little, then put it down.
	_load_all(press)
	press.start_charge(press.tray.pieces[0].pos)
	_wait(press, 0.45)
	press.release_strike()
	_wait(press, 1.0)
	var lumps := press.tray.pieces.size()
	press.put_down()
	check(run.finish_manual(press.result) == null, "putting it down gives no review")
	press.queue_free()
	check_eq(s.workshop.workpieces.size(), 1, "the half-crushed batch waits as unfinished work")
	var w := s.workshop.workpieces[0]
	check_eq(w.step_id, &"press", "at the press step")
	var run2 := s.resume_run(w)
	var ctx2 := run2.begin_manual()
	check(ctx2 != null and ctx2.workpiece == w, "it can be picked up again")
	var press2 := CraftBench.open(CraftMinigames.find(&"press").scene, ctx2, self) as PressingMinigame
	check_eq(press2.tray.pieces.size(), lumps, "with the same lumps in the die")
	var result := CraftBench.play(press2, PressingBots.perfect)
	press2.queue_free()
	var review := run2.finish_manual(result)
	check(review != null and review.passed(), "the pressing passes")
	if review != null:
		check(review.grade >= CraftGrade.A, "with a good grade (%s, score %.1f)" % [CraftGrade.letter(review.grade), review.score])
	check_eq(CraftItems.count(s.inventory, &"tungsten_compact"), 2, "two tungsten compacts")
	check(s.workshop.workpieces.is_empty(), "the unfinished work is done")
	# Sintering is the next step of the same run.
	var ctx3 := run2.begin_manual()
	check(ctx3 != null and ctx3.operation == &"sinter", "sintering comes next: %s" % run2.last_error)
	if ctx3 == null:
		return
	var sinter := CraftBench.open(CraftMinigames.find(&"sinter").scene, ctx3, self) as SinteringMinigame
	check(sinter != null, "the sintering minigame plays it")
	var r3 := CraftBench.play(sinter, SmeltingBots.perfect)
	sinter.queue_free()
	var review3 := run2.finish_manual(r3)
	check(review3 != null and review3.passed(), "the sintering passes")
	check_eq(CraftItems.count(s.inventory, &"sintered_tungsten"), 2, "two sintered tungsten")
	check_eq(run2.current().step.operation, &"alloy", "and the chain moves on to alloying")


# --- The hammer (Stalker, Dec 15: charge, pull back, swing; no overcharge; weak swings do less) ----

## A die with one big lump in the middle, settled.
func _one_lump(game: PressingMinigame, size: float = 1.0) -> SmeltingFirebox.Piece:
	game.bin.clear()
	var p := game.tray.load_lump(50.0, size)
	_wait(game, 1.0)
	return p


func test_hammer_pulls_back_with_the_charge() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	var lump := _one_lump(game)
	var rest := CraftHammerView.pose_for(game.hammer)
	check(game.start_charge(lump.pos), "the hammer can be wound back")
	var poses: Array[float] = []
	var heights: Array[float] = []
	for i in 4:
		_wait(game, game.hammer.fill_seconds * 0.25)
		var pose := CraftHammerView.pose_for(game.hammer)
		poses.append(pose)
		heights.append(CraftHammerView.face_point(Vector2.ZERO, pose, 100.0).length())
	check(poses[0] > rest, "holding starts pulling it back (%.2f from %.2f)" % [poses[0], rest])
	for i in 3:
		check(poses[i + 1] > poses[i], "and it pulls back further the longer it is held (%.2f then %.2f)" % [poses[i], poses[i + 1]])
		check(heights[i + 1] > heights[i], "the head swings further away from the lump (%.0f then %.0f)" % [heights[i], heights[i + 1]])
	check_near(poses[3], 1.0, 0.02, "fully drawn back at a full charge")
	game.queue_free()


func test_holding_at_full_has_no_overcharge_penalty() -> void:
	var game := _open(_kit(CraftGrade.C, &"low"))
	var lump := _one_lump(game)
	game.start_charge(lump.pos)
	_wait(game, game.hammer.fill_seconds * 4.0)
	check_near(game.hammer.charge, 1.0, 0.0001, "the charge holds at full")
	check(game.hammer.shake_offset() == Vector2.ZERO, "and the hammer does not shake")
	check_near(game.hammer.overcharge(), 0.0, 0.0001, "there is no overcharge")
	var swing := game.release_strike()
	check(swing.in_sweet, "a long hold is a full blow")
	check_near(swing.power, 1.0, 0.0001, "with full power")
	check(swing.point.distance_to(game.aim_point + game.drift_offset()) < 0.01, "and lands where it was aimed")
	game.queue_free()


func test_weak_swings_do_much_less() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	var h := game.hammer
	check_near(h.power_share(1.0), 1.0, 0.0001, "a full charge is a full blow")
	check_near(h.power_share(0.5), 0.25, 0.0001, "half a charge does a quarter (power = charge ^ %.1f)" % h.power_exponent)
	check(h.power_share(0.3) < 0.1, "a tap does very little")
	# In the die: a half-charged strike cracks a lump far less than a full one.
	var lump := _one_lump(game)
	game.start_charge(lump.pos)
	_wait(game, h.fill_seconds * 0.5)
	game.release_strike()
	_wait(game, game.cfg.swing_seconds + 0.02)
	var weak: float = game.tray.crack_of(lump)
	game.queue_free()
	var game2 := _open(_kit(CraftGrade.S, &"high"))
	var lump2 := _one_lump(game2)
	game2.start_charge(lump2.pos)
	_wait(game2, game2.hammer.fill_seconds * 1.2)
	game2.release_strike()
	_wait(game2, game2.cfg.swing_seconds + 0.02)
	var full: float = game2.tray.crack_of(lump2)
	check(full > 0.0 and weak < full * 0.4, "a half-charged strike cracks the lump much less (%.2f against %.2f)" % [weak, full])
	game2.queue_free()


func test_the_strike_lands_after_the_swing_not_on_release() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	var lump := _one_lump(game)
	var landed := []
	game.strike_landed.connect(func(hit: Dictionary) -> void: landed.append(hit))
	game.start_charge(lump.pos)
	_wait(game, game.hammer.fill_seconds * 1.1)
	var cracks := game.tray.crack_of(lump)
	var swing := game.release_strike()
	check(not swing.is_empty() and game.hammer.swinging, "letting go starts the swing")
	check(landed.is_empty() and game.swings == 0, "nothing is struck on release")
	check_near(game.tray.crack_of(lump), cracks, 0.0001, "the lump is untouched so far")
	check(not game.start_charge(lump.pos), "the hammer cannot be wound back mid-swing")
	_wait(game, game.cfg.swing_seconds * 0.5)
	check(landed.is_empty(), "halfway down: still nothing")
	check(CraftHammerView.pose_for(game.hammer) < CraftHammerView.swing_start_pose(game.hammer), "and the hammer is coming down")
	_wait(game, game.cfg.swing_seconds * 0.5 + 0.02)
	check_eq(landed.size(), 1, "the strike lands at the end of the swing")
	check_eq(game.swings, 1, "and counts then")
	check(landed[0].hit > 0, "on the lump")
	check(not game.hammer.swinging, "the hammer is free again")
	game.queue_free()
