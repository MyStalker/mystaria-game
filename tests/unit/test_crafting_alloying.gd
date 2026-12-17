extends TestCase
## The alloying minigame (spec section 6; SMITHING_EXPANSION.md), played by scripted players
## through CraftBench. The checks every minigame owes are in features/crafting/MINIGAME_INTERFACE.md.

const DEF := preload("res://features/crafting/minigames/alloying/minigame.tres")
const TYPICAL_SEEDS := [1, 2, 3, 4, 5, 6, 7, 8]
const RECIPES := {&"boughsteel": &"boughsteel_billets", &"adamantite": &"adamantite_billets"}


func _open(alloy: StringName, options: Dictionary) -> AlloyingMinigame:
	var opts := {"seed": 7}
	opts.merge(options, true)
	var ctx := CraftBench.context(RECIPES[alloy], &"alloy", opts)
	return CraftBench.open(DEF.scene, ctx, self) as AlloyingMinigame


func _play(alloy: StringName, options: Dictionary, player: Callable) -> Dictionary:
	var game := _open(alloy, options)
	var result := CraftBench.play(game, player)
	var out := {"result": result, "verdict": CraftBench.judge(game.context.rules, result),
		"evenness": game.evenness_now, "ratio_error": game.ratio_error()}
	game.queue_free()
	return out


func _kit(grade: int, tier: StringName, extra: Dictionary = {}) -> Dictionary:
	var o := {"kit_grade": grade, "station_tier": tier}
	o.merge(extra, true)
	return o


func _typical_mean(alloy: StringName, options: Dictionary) -> float:
	var total := 0.0
	for s in TYPICAL_SEEDS:
		var opts := options.duplicate()
		opts["seed"] = s
		total += _play(alloy, opts, AlloyingBots.typical(s)).verdict.score
	return total / TYPICAL_SEEDS.size()


func test_alloying_is_registered_for_the_alloy_operation() -> void:
	var def := CraftMinigames.find(&"alloy")
	check(def != CraftMinigames.stand_in(), "alloy steps no longer use the stand-in")
	check_eq(def.operation, &"alloy", "registered for alloy")
	check(def.config is AlloyingConfig, "its settings come from alloying.tres")
	var game := _open(&"boughsteel", {})
	check(game is AlloyingMinigame, "the scene's root is the alloying minigame")
	check(game.cfg == def.config, "the minigame plays by the registered config")
	check(not game.guide_lines().is_empty(), "the Guide gets controls and targets")
	game.queue_free()


func test_each_alloy_mixes_its_own_ingredients() -> void:
	var b := _open(&"boughsteel", {})
	check_eq(b.mix.ingredients, [&"iron_ore", &"coal"] as Array[StringName], "Boughsteel is iron ore and coal (the carbon)")
	check_near(b.targets[0], 0.75, 0.0001, "three parts iron")
	check_near(b.targets[1], 0.25, 0.0001, "to one part coal")
	b.queue_free()
	var a := _open(&"adamantite", {})
	check_eq(a.mix.ingredients, [&"sintered_tungsten", &"iron_ore"] as Array[StringName], "Adamantite is sintered tungsten and iron ore")
	check_near(a.targets[0], 2.0 / 3.0, 0.0001, "two parts tungsten to one of iron (the configurable default)")
	a.queue_free()


func test_perfect_player_is_never_capped_by_grade() -> void:
	for tier: StringName in [&"high", &"low"]:
		for grade in [CraftGrade.S, CraftGrade.A, CraftGrade.B, CraftGrade.C]:
			var out := _play(&"boughsteel", _kit(grade, tier), AlloyingBots.perfect)
			var label := "kit %s, %s stations" % [CraftGrade.letter(grade), tier]
			check(not out.result.failed, "perfect play does not fail (%s): %s" % [label, out.result.fail_text])
			check(out.verdict.score >= 97.0, "perfect play scores about 100 (%s, got %.1f)" % [label, out.verdict.score])
			check_eq(out.verdict.grade, CraftGrade.S, "perfect play is an S (%s)" % label)


func test_perfect_adamantite_is_slower_but_still_an_s() -> void:
	var light := _play(&"boughsteel", _kit(CraftGrade.C, &"low"), AlloyingBots.perfect)
	var heavy := _play(&"adamantite", _kit(CraftGrade.C, &"low"), AlloyingBots.perfect)
	check(heavy.result.seconds > light.result.seconds + 1.0, "stirring the heavy charge takes longer (%.1f s vs %.1f s)" % [heavy.result.seconds, light.result.seconds])
	check(heavy.verdict.score >= 95.0, "perfect Adamantite alloying still scores about 100 (got %.1f)" % heavy.verdict.score)
	check_eq(heavy.verdict.grade, CraftGrade.S, "and is an S")


func test_typical_player_scores_clearly_lower_with_the_worst_kit() -> void:
	var best := _typical_mean(&"boughsteel", _kit(CraftGrade.S, &"high"))
	var worst := _typical_mean(&"boughsteel", _kit(CraftGrade.C, &"low"))
	check(best >= 85.0, "typical play with the S kit on High stations is a high A or better (mean %.1f)" % best)
	check(worst >= 55.0 and worst < 80.0, "typical play with the C kit on Low stations is around a B (mean %.1f)" % worst)
	check(best - worst >= 10.0, "the kit makes a clear difference (S/High %.1f vs C/Low %.1f)" % [best, worst])


func test_wrong_proportions_ruin_the_charge() -> void:
	var out := _play(&"boughsteel", _kit(CraftGrade.S, &"high"), AlloyingBots.one_sided)
	check(out.result.failed, "only iron ore is not Boughsteel")
	check_eq(out.result.fail_reason, &"wrong_ratio", "the charge will not take")


func test_an_unstirred_charge_is_ruined() -> void:
	var out := _play(&"boughsteel", _kit(CraftGrade.S, &"high"), AlloyingBots.no_stir)
	check(out.ratio_error < 0.01, "the proportions were right (error %.3f)" % out.ratio_error)
	check(out.result.failed, "but it was never mixed")
	check_eq(out.result.fail_reason, &"unmixed", "poured in streaks")


func test_doing_nothing_times_out() -> void:
	# Time limits are off for now (Dec 17, 2026); this checks the switch still works.
	var limits: CraftGradesConfig = load("res://data/config/crafting/grades.tres")
	limits.timeout_par_multiple = 3.0
	var out := _play(&"boughsteel", _kit(CraftGrade.S, &"high"), AlloyingBots.idle)
	check(out.result.failed and out.result.fail_reason == &"timeout", "an empty crucible times out")
	limits.timeout_par_multiple = 0.0


func test_tipping_out_too_little_is_refused() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_measure(game, 0, 0, 60)
	_tip_all(game, 0)
	check(not game.finish(), "a few handfuls cannot be tipped out")
	check(game.running, "the step goes on")
	check(game.message.contains("fill"), "the player is told to fill it to the line")
	game.queue_free()


func test_both_proportions_and_evenness_count() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	# Load exactly, settle, and read the precision before and after stirring.
	CraftBench.play(game, func(g: AlloyingMinigame, dt: float) -> void:
		var plan := PackedFloat32Array([g.target_cells(0), g.target_cells(1)])
		if not AlloyingBots._load(g, plan, dt):
			g.set_paused(true), 1.0 / 60.0, 20.0)
	check_near(game.ratio_quality(), 1.0, 0.0001, "exact proportions are full marks for that part")
	check(game.mix_quality() < 0.05, "an unstirred charge earns nothing for evenness (%.2f)" % game.mix_quality())
	check(game.precision_now() < 0.6, "so precision is about half (%.2f)" % game.precision_now())
	game.queue_free()


func test_stirring_never_changes_what_was_loaded() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	var before := PackedFloat32Array()
	CraftBench.play(game, func(g: AlloyingMinigame, dt: float) -> void:
		if g.stir_distance > 0.0 and g.evenness_now > 0.8:
			g.set_paused(true)
			return
		AlloyingBots.perfect(g, dt), 1.0 / 60.0, 60.0)
	check(game.stir_distance > 0.0, "the paddle stirred")
	var totals := game.bed.totals()
	check_near(totals[0] + totals[1], float(game.bed.filled()), 0.0001, "every cell is counted once")
	var mean := game.bed.cell_mean()
	check_near(mean[0], game.bed.settled_shares()[0], 0.02, "the blend in the cells still matches what was poured (%.3f vs %.3f)" % [mean[0], game.bed.settled_shares()[0]])
	game.queue_free()


func test_speed_slider_does_not_change_the_score() -> void:
	var scores := []
	var seconds := []
	for speed in [1.0, 0.5]:
		var out := _play(&"boughsteel", _kit(CraftGrade.C, &"low", {"speed": speed, "seed": 3}), AlloyingBots.perfect)
		scores.append(out.verdict.score)
		seconds.append(out.result.seconds)
	check_near(scores[1], scores[0], 1.0, "perfect play scores the same at 50% speed")
	check_near(seconds[1], seconds[0], 1.0, "and takes the same minigame time (%.2f vs %.2f)" % [seconds[1], seconds[0]])
	var typical := []
	for speed in [1.0, 0.5]:
		typical.append(_play(&"boughsteel", _kit(CraftGrade.C, &"low", {"speed": speed, "seed": 3}), AlloyingBots.typical(3)).verdict.score)
	check_near(typical[1], typical[0], 3.0, "typical play scores about the same at 50% speed")


func test_heavy_charge_drags_the_paddle() -> void:
	var light := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	var heavy := _open(&"adamantite", _kit(CraftGrade.S, &"high"))
	check_near(heavy.paddle_max_speed(), light.paddle_max_speed() * 0.5, 0.001, "the paddle moves at half speed through Adamantite")
	var reach := {}
	for g: AlloyingMinigame in [light, heavy]:
		g.set_hand(Vector2(2, 5))
		g.start_stir()
		g.set_hand(Vector2(40, 5))
		g.advance(0.05)
		reach[g] = g.paddle_vel.length()
	check(reach[heavy] < reach[light] * 0.6, "and gets going more slowly (%.1f vs %.1f cells/s after 0.05 s)" % [reach[heavy], reach[light]])
	check(heavy.handling.mass > light.handling.mass, "the mass comes from materials.tres, not from this minigame")
	light.queue_free()
	heavy.queue_free()


func test_config_changes_behaviour_without_code() -> void:
	var cfg: AlloyingConfig = DEF.config.duplicate(true)
	cfg.mix_for(&"boughsteel").parts = PackedFloat32Array([1, 1])
	cfg.fill_rows = 10
	var game := _open(&"boughsteel", {"config": cfg})
	check_near(game.targets[0], 0.5, 0.0001, "the target proportions come from the config")
	check_eq(game.target_cells(0), 240, "and so does the size of the charge")
	game.queue_free()
	var out := _play(&"boughsteel", {"config": cfg}, AlloyingBots.perfect)
	check(not out.result.failed and out.verdict.grade == CraftGrade.S, "a perfect player follows the new recipe")
	var strict: AlloyingConfig = DEF.config.duplicate(true)
	strict.fail_evenness = 0.99
	out = _play(&"boughsteel", _kit(CraftGrade.S, &"high", {"config": strict}), AlloyingBots.perfect)
	check(out.result.failed and out.result.fail_reason == &"unmixed", "a stricter evenness limit fails what used to pass")


func test_putting_the_charge_down_keeps_it() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	CraftBench.play(game, func(g: AlloyingMinigame, dt: float) -> void:
		if g.stir_distance > 0.0 and g.evenness_now > 0.5:
			g.put_down()
			return
		AlloyingBots.perfect(g, dt), 1.0 / 60.0, 60.0)
	var r := game.result
	check(r.suspended, "the charge is put down as unfinished work")
	check_eq(r.stage, "Mixing", "labelled as mixing")
	var filled := game.bed.filled()
	var even := game.evenness_now
	game.queue_free()
	var ctx := CraftBench.context(&"boughsteel_billets", &"alloy", _kit(CraftGrade.S, &"high"))
	ctx.workpiece = CraftWorkpiece.new()
	ctx.workpiece.state = r.state
	ctx.workpiece.seconds = r.seconds
	var again := CraftBench.open(DEF.scene, ctx, self) as AlloyingMinigame
	check_eq(again.bed.filled(), filled, "the powder is all still there")
	check_near(again.evenness_now, even, 0.0001, "mixed as far as it was")
	check_near(again.elapsed(), r.seconds, 0.0001, "the time already spent still counts")
	var done := CraftBench.play(again, AlloyingBots.perfect)
	check(not done.failed, "and it can be finished")
	again.queue_free()


func test_real_run_alloy_grade_reaches_the_billets() -> void:
	var s := CraftSession.standalone({"rules": CraftRules.load_default(true)})
	CraftItems.add(s.inventory, &"iron_ore", 6)
	CraftItems.add(s.inventory, &"coal", 3)
	var run := s.start_run(&"boughsteel_billets")
	check_eq(run.current().step.id, &"alloy", "from raw ore the run starts with alloying")
	var ctx := run.begin_manual()
	check(ctx != null, "the step begins: %s" % run.last_error)
	var game := CraftBench.open(CraftMinigames.find(&"alloy").scene, ctx, self) as AlloyingMinigame
	check(game != null, "the alloy step opens this minigame")
	var result := CraftBench.play(game, AlloyingBots.perfect)
	game.queue_free()
	var review := run.finish_manual(result)
	check(review != null and review.passed(), "perfect alloying passes")
	check_eq(review.grade, CraftGrade.S, "as an S")
	check_eq(CraftItems.count(s.inventory, &"boughsteel_alloy_charge", CraftGrade.S), 1, "leaving an S alloy charge for the furnace")


# --- The bench: two measuring cups and the mixing bin (Stalker's playtest, Dec 15) -------------

## Lays the bench out at a known size (the scene root is anchored full rect).
func _size(game: AlloyingMinigame) -> void:
	game.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	game.size = Vector2(1600, 800)


func _advance(game: AlloyingMinigame, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		game.advance(1.0 / 60.0)
		t += 1.0 / 60.0


## The scripted hand's carry (AlloyingBots._carry) until the blade is at `point` and still.
func _carry_to(game: AlloyingMinigame, point: Vector2, haste: float = 1.0) -> bool:
	var s := AlloyingBots._state(game)
	var sc := game.shovel.cfg
	for i in 900:
		if AlloyingBots._carry(game, s, point, 1.0 / 60.0, sc.bot_carry_speed * haste, sc.bot_carry_accel * haste):
			return true
		game.advance(1.0 / 60.0)
	return false


## Carries the shovel to supply `kind`, holds left click there until it holds about `cells` (or is
## full), and lets go.
func _scoop(game: AlloyingMinigame, kind: int, cells: float) -> void:
	check(_carry_to(game, AlloyingBots._supply_point(game, kind)), "the shovel reaches the %s supply" % game.mix.label(kind))
	check(game.start_scooping(kind), "scooping %s starts" % game.mix.label(kind))
	var s := AlloyingBots._state(game)
	var sc := game.shovel.cfg
	while game.scooping and game.shovel_cells() < cells - 0.5:
		AlloyingBots._carry(game, s, AlloyingBots._supply_point(game, kind), 1.0 / 60.0, sc.bot_carry_speed, sc.bot_carry_accel)
		game.advance(1.0 / 60.0)
	game.stop_scooping()


## Carries the loaded shovel over `cup`, tips it out and waits until every grain has landed.
func _pour_into(game: AlloyingMinigame, cup: int) -> bool:
	check(_carry_to(game, AlloyingBots._cup_pour_point(game, cup)), "the shovel reaches cup %d" % (cup + 1))
	if not game.tip():
		return false
	_settle(game)
	return true


## Holds the hand still until the shovel has tipped out and come back, and nothing is in the air.
func _settle(game: AlloyingMinigame) -> void:
	for i in 900:
		if not game.shovel.tipping() and AlloyingBots._falling(game.shovel) == 0:
			return
		_carry_to_once(game, game.shovel.target)
	check(false, "the shovel settles")


func _carry_to_once(game: AlloyingMinigame, point: Vector2) -> void:
	var sc := game.shovel.cfg
	AlloyingBots._carry(game, AlloyingBots._state(game), point, 1.0 / 60.0, sc.bot_carry_speed, sc.bot_carry_accel)
	game.advance(1.0 / 60.0)


## Measures about `cells` of ingredient `kind` into `cup` with the shovel, a shovelful at a time
## (to the nearest grain).
func _measure(game: AlloyingMinigame, kind: int, cup: int, cells: int) -> void:
	for trip in 10:
		var still := float(cells - game.cup_cells[cup])
		if still < game.cfg.cells_per_grain * 0.5:
			return
		_scoop(game, kind, minf(still, game.shovel_capacity))
		check(_pour_into(game, cup), "the shovelful tips into cup %d" % (cup + 1))
	check(false, "the cup fills within ten shovelfuls")


## Tips `cup` into the bin until it is empty and lets the grains land.
func _tip_all(game: AlloyingMinigame, cup: int) -> void:
	game.start_tip(cup)
	while game.tipping >= 0:
		game.advance(1.0 / 60.0)
	_advance(game, game.cfg.fall_seconds + 0.1)


## Moves the mouse to `at` (screen) in small steps over `seconds`, the minigame running.
func _mouse_to(game: AlloyingMinigame, at: Vector2, seconds: float = 1.0) -> void:
	var from := game._mouse
	var n := maxi(int(seconds * 60.0), 1)
	for i in n:
		var move := InputEventMouseMotion.new()
		move.position = from.lerp(at, float(i + 1) / n)
		game._gui_input(move)
		game.advance(1.0 / 60.0)
	_advance(game, 0.5)


func _click(game: AlloyingMinigame, at: Vector2, pressed: bool = true, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = at
	game._gui_input(e)


func test_the_bench_has_two_measuring_cups_and_the_mixing_bin() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	check_eq(game.cup_kind.size(), 2, "two measuring cups")
	check(not game.crucible_rect().intersects(game.cup_rect(0)) and not game.crucible_rect().intersects(game.cup_rect(1)), "they stand apart from the mixing bin")
	_measure(game, 0, 0, 100)
	check_eq(game.bed.filled() + game.bed.falling.size(), 0, "scooping goes into the cup, not the bin")
	check_near(game.cup_grams(0), game.cup_cells[0] * game.cfg.grams_per_cell, 0.001, "the scale weighs the cup")
	check(game.cup_cells[0] >= 100, "the cup holds what was scooped (%d cells)" % game.cup_cells[0])
	check(game.grams_text(game.cup_cells[0]).ends_with(" g"), "and reads in grams (%s)" % game.grams_text(game.cup_cells[0]))
	var before := game.cup_cells[0]
	_tip_all(game, 0)
	check_eq(game.cup_cells[0], 0, "tipping empties the cup")
	check_eq(game.cup_kind[0], -1, "and frees it for another ingredient")
	check_near(game.cells_of(0), float(before), 0.5, "everything in the cup went into the bin")
	game.queue_free()


func test_a_cup_refuses_a_second_ingredient() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_measure(game, 0, 0, 60)
	var iron := game.cup_cells[0]
	_scoop(game, 1, 30)
	check(not _pour_into(game, 0), "a shovel of coal will not tip into the cup holding iron ore")
	check(not game.shovel.tipping(), "nothing pours")
	check(game.message.contains("Cup 1 holds iron ore"), "the player is told why: %s" % game.message)
	_advance(game, 0.3)
	check_eq(game.cup_cells[0], iron, "the cup still holds only its iron ore")
	check_eq(game.cup_kind[0], 0, "of one kind")
	check(_pour_into(game, 1), "the other cup takes the coal")
	check_eq(game.cup_kind[1], 1, "cup 2 holds coal")
	game.queue_free()


func test_a_cup_can_be_dumped_or_scooped_back_into_its_supply() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_measure(game, 0, 0, 100)
	var full := game.cup_cells[0]
	var scooped := game.scoop_back(0)
	check_eq(scooped, game.cfg.scoop_cells, "right click scoops a little back out")
	check_eq(game.cup_cells[0], full - scooped, "and the scale reads less")
	check_eq(game.dump_cup(0), full - scooped, "dumping pours the rest back")
	check_eq(game.cup_cells[0], 0, "the cup is empty")
	check_eq(game.cup_kind[0], -1, "and can take any ingredient")
	_scoop(game, 1, 30)
	check(_pour_into(game, 0), "such as coal")
	check_eq(game.cup_kind[0], 1, "cup 1 now holds coal")
	game.queue_free()
	# Right click on the cup, through the mouse.
	var g2 := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_size(g2)
	_measure(g2, 1, 1, 40)
	var had := g2.cup_cells[1]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	click.position = g2.cup_rect(1).get_center()
	g2._gui_input(click)
	check_eq(g2.cup_cells[1], had - g2.cfg.scoop_cells, "a right click on the cup scoops from it")
	g2.queue_free()


# Stalker (Dec 15 R4): "For dragging on alloy, make it instead so it works off a shovel visibly
# filling up. Use the same shovels and controls as for smelt." Replaces the old drag test.
func test_the_mouse_fills_the_shovel_in_a_supply_and_tips_it_into_a_cup() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_size(game)
	game._mouse = game.bench_to_screen(game.shovel.pos)
	var supply := game.bench_to_screen(AlloyingBots._supply_point(game, 0))
	_mouse_to(game, supply)
	check_eq(game.shovel.supply_under(), 0, "the mouse carries the blade into the iron ore")
	_click(game, supply)
	check(game.scooping, "holding left click in the supply scoops")
	_advance(game, 0.8)
	var on := game.shovel_cells()
	check(on > 0.0, "the shovel fills (%.0f cells)" % on)
	_click(game, supply, false)
	check(not game.scooping, "letting go stops it")
	_advance(game, 0.3)
	check_near(game.shovel_cells(), on, 0.5, "and what is on the blade stays there")
	check_eq(game.shovel.load_kind(), 0, "all of it iron ore")
	# Over the bin the shovel will not pour: it is measured in a cup first.
	var bin := game.bench_to_screen(Vector2(game.bin_box().get_center().x, -30.0))
	_mouse_to(game, bin, 1.5)
	_click(game, bin)
	check(not game.shovel.tipping(), "a click over the bin does not tip the shovel")
	check(game.message.contains("cup first"), "the player is told to measure it: %s" % game.message)
	_click(game, bin, false)
	# Over cup 1 a click tips it in.
	var over_cup := game.bench_to_screen(AlloyingBots._cup_pour_point(game, 0))
	_mouse_to(game, over_cup, 1.5)
	_click(game, over_cup)
	check(game.shovel.tipping(), "a left click over the cup tips the shovel")
	_click(game, over_cup, false)
	for i in 300:
		if not game.shovel.tipping() and AlloyingBots._falling(game.shovel) == 0:
			break
		game.advance(1.0 / 60.0)
	check(game.shovel.is_empty(), "the shovel is empty")
	check_near(float(game.cup_cells[0]), on, 0.5, "and the cup's scale has all of it")
	check_eq(game.spilled_grains, 0, "nothing was spilled on the way")
	# With the shovel empty, a click on the cup tips the cup into the bin.
	var in_cup := game.cup_cells[0]
	_click(game, game.cup_rect(0).get_center())
	check_eq(game.tipping, 0, "a click on the cup tips it in")
	_advance(game, 2.0)
	check_eq(game.cup_cells[0], 0, "until it is empty")
	check_near(game.cells_of(0), float(in_cup), 0.5, "all of it in the bin")
	game.queue_free()


func test_the_shovel_visibly_fills_grain_by_grain() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	check(game.shovel.is_empty(), "the shovel starts empty")
	check(_carry_to(game, AlloyingBots._supply_point(game, 1)), "it reaches the coal")
	game.start_scooping(1)
	var counts := []
	for i in 4:
		_advance(game, 0.1)
		var on_blade := game.shovel.pieces.filter(func(p: SmeltingShovel.Piece) -> bool: return p.on_blade).size()
		counts.append(on_blade)
		check_near(game.shovel_cells(), on_blade * float(game.cfg.cells_per_grain), 0.01, "every grain drawn on the blade is what it holds")
	for i in range(1, counts.size()):
		check(counts[i] > counts[i - 1], "more grains on the blade the longer it is held (%s)" % str(counts))
	check(game.shovel.pieces.all(func(p: SmeltingShovel.Piece) -> bool: return p.kind == 1), "all of them coal")
	check(game.shovel_label().begins_with(game.grams_text(game.shovel_cells())), "the label under the blade reads its load: %s" % game.shovel_label())
	check(game.shovel_label().contains(game.grams_text(game.shovel_capacity)), "out of what it can carry")
	_advance(game, 20.0)
	check(not game.scooping, "a full shovel stops scooping by itself")
	check(game.shovel_cells() <= game.shovel_capacity + 0.01, "and holds no more than it can carry")
	game.queue_free()


func test_the_shovel_matches_smelting_and_kit_grade_no_longer_matters() -> void:
	var best := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	var worst := _open(&"boughsteel", _kit(CraftGrade.C, &"low"))
	var smelt_def := preload("res://features/crafting/minigames/smelting/minigame.tres")
	for g: AlloyingMinigame in [best, worst]:
		var power := g.context.power(&"shovel")
		check_near(g.shovel_capacity, g.cfg.shovel_capacity_cells * power, 0.001, "capacity is the config's times the shovel's power")
		var sctx := CraftBench.context(&"boughsteel_billets", &"smelt", _kit(CraftGrade.S if g == best else CraftGrade.C, &"high" if g == best else &"low"))
		var smelt := CraftBench.open(smelt_def.scene, sctx, self) as SmeltingMinigame
		check_near(g.shovel_size, smelt.shovel_size, 0.0001, "the same shovel as in smelting (size %.2f)" % g.shovel_size)
		check_near(g.shovel.blade_length, smelt.shovel.blade_length, 0.0001, "the same blade length")
		smelt.queue_free()
	# One tool quality for now (Dec 17): the kit grade no longer changes the shovel.
	check_near(worst.shovel_size, best.shovel_size, 0.0001, "every shovel is the same size (%.2f vs %.2f)" % [worst.shovel_size, best.shovel_size])
	check_near(worst.shovel_capacity, best.shovel_capacity, 0.0001, "and carries the same (%.0f vs %.0f cells)" % [worst.shovel_capacity, best.shovel_capacity])
	for g: AlloyingMinigame in [best, worst]:
		_carry_to(g, AlloyingBots._supply_point(g, 0))
		g.start_scooping(0)
		_advance(g, 30.0)
	check_near(worst.shovel_cells(), best.shovel_cells(), 0.5, "so a full shovelful is the same powder (%.0f vs %.0f)" % [worst.shovel_cells(), best.shovel_cells()])
	best.queue_free()
	worst.queue_free()


# Stalker (Dec 15 R4): "make sure both shovels face the left."
func test_both_shovels_face_left() -> void:
	var alloy := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	var smelt_def := preload("res://features/crafting/minigames/smelting/minigame.tres")
	var smelt := CraftBench.open(smelt_def.scene, CraftBench.context(&"boughsteel_billets", &"smelt", {"seed": 7}), self) as SmeltingMinigame
	for sh: SmeltingShovel in [alloy.shovel, smelt.shovel]:
		check_eq(sh.facing, -1.0, "the shovel faces left")
		check(sh.tip().x < sh.pos.x, "its tip is left of its middle")
		check(sh.pour_x() < sh.pos.x, "it pours off its left end")
		check(sh.to_world(-sh.half_length(), 0.0).x > sh.pos.x, "its heel (and handle) is on the right")
	# The art (which faces left itself) is drawn at one scale both ways, unmirrored.
	check_eq(UiTokens.SHOVEL_LEFT_SQUASH, 1.0, "the painting is not squashed")
	alloy.queue_free()
	smelt.queue_free()


func test_the_bin_returns_to_its_supply_only_while_it_holds_one_ingredient() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_measure(game, 0, 0, 200)
	_tip_all(game, 0)
	check(game.bin_return_option().ok, "a bin of iron ore alone can go back")
	check(game.return_bin(), "and does")
	check_eq(game.bed.filled() + game.bed.falling.size(), 0, "the bin is empty")
	check_eq(game.bed.totals()[0], 0.0, "nothing is counted in it")
	# A crumb of coal in the iron: it cannot go back.
	_measure(game, 0, 0, 200)
	_tip_all(game, 0)
	_measure(game, 1, 1, game.cfg.cells_per_grain)
	_tip_all(game, 1)
	check(game.cells_of(1) >= 1.0, "a grain of coal went in")
	var filled := game.bed.filled()
	var option := game.bin_return_option()
	check(not option.ok and not option.transmute, "mixed powder cannot go back to the supplies")
	check(not game.return_bin(), "the return is refused")
	check(game.message.contains("mixed"), "with a clear message: %s" % game.message)
	check_eq(game.bed.filled(), filled, "and the bin keeps its charge")
	game.queue_free()


func test_transmutation_separates_a_mixed_bin_for_mana() -> void:
	var progress := CraftProgress.new()
	progress.learn_transmutation(&"alloy")
	var opts := _kit(CraftGrade.S, &"high", {"progress": progress})
	var ctx := CraftBench.context(RECIPES[&"boughsteel"], &"alloy", opts)
	ctx.practice = false
	check(ctx.transmutation_known, "the context says transmutation is learned")
	var game := CraftBench.open(DEF.scene, ctx, self) as AlloyingMinigame
	_measure(game, 0, 0, 200)
	_tip_all(game, 0)
	_measure(game, 1, 1, 10)
	_tip_all(game, 1)
	var option := game.bin_return_option()
	check(option.ok and option.transmute, "a mixed bin can be transmuted apart")
	check_near(option.mana, 3.0, 0.001, "for the step's transmutation cost (1 work unit x 3 mana)")
	var mana_before: float = ctx.stamina.vitals.mana()
	check(game.return_bin(), "it goes back")
	check_eq(game.bed.filled() + game.bed.falling.size(), 0, "the bin is empty again")
	check_near(ctx.stamina.vitals.mana(), mana_before - 3.0, 0.001, "real mana was paid")
	check_near(game.result.mana_spent, 3.0, 0.001, "and recorded")
	check(game.guide_lines().any(func(l: String) -> bool: return l.contains("transmute")), "the Guide mentions it")
	game.queue_free()
	var plain := CraftBench.context(RECIPES[&"boughsteel"], &"alloy", _kit(CraftGrade.S, &"high"))
	check(not plain.transmutation_known, "without it, the context says so")


func test_ratio_bars_no_longer_show_the_target() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	check(not game.show_ratio_target, "the target marker and band are off")
	CraftBench.play(game, func(g: AlloyingMinigame, dt: float) -> void:
		var plan := PackedFloat32Array([g.target_cells(0), g.target_cells(1)])
		if not AlloyingBots._load(g, plan, dt):
			g.set_paused(true), 1.0 / 60.0, 20.0)
	for k in game.mix.kinds():
		var label := game.ratio_bar_label(k)
		check(not label.to_lower().contains("target"), "bar %d's label names no target: %s" % [k, label])
	check(label_has_share(game, 0), "the bars still show what is in the bin")
	for line in game.guide_lines():
		check(not line.contains("75%") and not line.contains("25%"), "the Guide does not give the proportions away: %s" % line)
	check(not game.message.contains("75") and not game.message.contains("target"), "nor does the hint line")
	check_near(game.ratio_quality(), 1.0, 0.0001, "scoring still uses the recipe's proportions")
	game.queue_free()


func label_has_share(game: AlloyingMinigame, k: int) -> bool:
	return game.ratio_bar_label(k).contains("%d%%" % roundi(game.bed.settled_shares()[k] * 100.0))


func test_the_recipe_book_lists_every_alloy_and_tier_with_blanks_where_undecided() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	var entries := game.book_entries()
	check_eq(entries.size(), game.cfg.mixes.size(), "one page for every alloy in alloying.tres")
	var names := entries.map(func(e: Dictionary) -> StringName: return e.alloy)
	check(names.has(&"boughsteel") and names.has(&"adamantite"), "Boughsteel and Adamantite are both in it")
	for e: Dictionary in entries:
		check_eq(e.rows.size(), game.cfg.book_quality_tiers, "%s lists Quality I to %d" % [e.name, game.cfg.book_quality_tiers])
		check_eq(e.grades, CraftGrade.ITEM_GRADES, "%s has a column for every grade letter (C, B, A, S)" % e.name)
		for row: Dictionary in e.rows:
			check_eq(row.cells.size(), CraftGrade.ITEM_GRADES.size(), "%s %s: one cell per grade" % [e.name, row.label])
	var b: Dictionary = entries[names.find(&"boughsteel")]
	check_eq(b.rows[0].label, "Quality I", "the first tier is Quality I")
	check(not b.rows[0].blank, "Boughsteel Quality I is decided")
	check_eq(b.rows[0].cells[0], "75 : 25", "three parts iron ore to one of coal, from the config")
	check_eq(b.ingredients, PackedStringArray(["Iron ore", "Coal"]), "in the order of its ingredients")
	var a: Dictionary = entries[names.find(&"adamantite")]
	check_eq(a.rows[0].cells[3], "67 : 33", "Adamantite Quality I, grade S: two parts tungsten to one of iron")
	for e: Dictionary in entries:
		for q in range(1, e.rows.size()):
			var row: Dictionary = e.rows[q]
			check(row.blank, "%s %s is not decided: left blank" % [e.name, row.label])
			for cell in row.cells:
				check_eq(cell, AlloyingMinigame.BLANK, "a blank placeholder, not a made-up number")
	# A tier the config does define shows up without code.
	var cfg: AlloyingConfig = DEF.config.duplicate(true)
	cfg.mix_for(&"boughsteel").quality_parts = [PackedFloat32Array(), PackedFloat32Array([4, 1])] as Array[PackedFloat32Array]
	var g2 := _open(&"boughsteel", {"config": cfg})
	var b2: Dictionary = g2.book_entries()[0]
	check_eq(b2.rows[1].cells[2], "80 : 20", "Quality II comes from the config once it is decided")
	check_eq(b2.rows[0].cells[2], "75 : 25", "an empty Quality I entry falls back to the scored proportions")
	game.queue_free()
	g2.queue_free()


func test_the_book_opens_with_a_click_and_closes_with_a_click_or_escape() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_size(game)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = game.book_rect().get_center()
	game._gui_input(click)
	check(game.book_open, "a click on the book opens it")
	var again := InputEventMouseButton.new()
	again.button_index = MOUSE_BUTTON_LEFT
	again.pressed = true
	again.position = Vector2(400, 300)
	game._gui_input(again)
	check(not game.book_open, "a click closes it")
	game.open_book()
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	game._input(esc)
	check(not game.book_open, "Escape closes it")
	game.queue_free()


func test_putting_down_keeps_what_is_in_the_cups() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	_measure(game, 0, 0, 120)
	_measure(game, 1, 1, 40)
	var cups := [game.cup_cells[0], game.cup_cells[1]]
	game.put_down()
	var r := game.result
	game.queue_free()
	var ctx := CraftBench.context(&"boughsteel_billets", &"alloy", _kit(CraftGrade.S, &"high"))
	ctx.workpiece = CraftWorkpiece.new()
	ctx.workpiece.state = r.state
	ctx.workpiece.seconds = r.seconds
	var again := CraftBench.open(DEF.scene, ctx, self) as AlloyingMinigame
	check_eq([again.cup_cells[0], again.cup_cells[1]], cups, "the cups are as they were left")
	check_eq([again.cup_kind[0], again.cup_kind[1]], [0, 1], "each with its own ingredient")
	again.queue_free()


func test_right_click_empties_the_shovel_back_into_its_supply() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	check(_carry_to(game, AlloyingBots._supply_point(game, 1)), "it reaches the coal")
	game.start_scooping(1)
	_advance(game, 0.5)
	game.stop_scooping()
	check(game.shovel_cells() > 0.0, "the shovel holds coal")
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = game.size * 0.5
	game._gui_input(ev)
	check(game.shovel.is_empty(), "a right click empties it")
	check_eq(game.cells_of(1), 0.0, "nothing went into the bin")
	check(Array(game.cup_cells).all(func(n: int) -> bool: return n == 0), "or into a cup")
	game.queue_free()


func test_alloying_shovel_is_a_little_steadier_than_the_furnace_one() -> void:
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	var sc := game.cfg.shovel_settings()
	check(game.shovel.grip > sc.shovel_grip, "it grips its grains better than at the furnace")
	check(game.shovel.wobble < sc.shovel_wobble, "and pitches less under a jerk")
	game.queue_free()


## Morrie's grain sizes (Dec 17) are texture variations only: the size the simulation draws a
## grain at picks the nearest painted size, and the art switched off leaves the old shapes.
func test_painted_grains_follow_the_drawn_size_and_fall_back_without_art() -> void:
	var g := AlloyingArt.grain(&"coal", 6.0)
	check(g != null and (g.get_width() == 5 or g.get_width() == 7), "a 6 px grain uses the 5 or 7 px painting")
	check_eq(AlloyingArt.grain(&"iron_ore", 30.0).get_width(), 14, "larger grains use the 14 px painting")
	check_eq(AlloyingArt.grain(&"sintered_tungsten", 9.0).get_width(), 10, "a 9 px grain the 10 px one")
	AlloyingArt.enabled = false
	check(AlloyingArt.tex(AlloyingArt.CUP) == null, "without the art there is no texture")
	var game := _open(&"boughsteel", _kit(CraftGrade.S, &"high"))
	check(game.book_open_rect().size.x > 0.0, "the old book layout still works")
	game.queue_free()
	AlloyingArt.enabled = true
