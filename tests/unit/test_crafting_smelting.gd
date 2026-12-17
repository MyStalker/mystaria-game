extends TestCase
## The smelting minigame (BLACKSMITHING_DESIGN.md sections 9.1 and 17), played by scripted players
## through CraftBench. The checks every minigame owes are in features/crafting/MINIGAME_INTERFACE.md.

const DEF := preload("res://features/crafting/minigames/smelting/minigame.tres")
const TYPICAL_SEEDS := [1, 2, 3, 4, 5, 6, 7, 8]


func _open(options: Dictionary) -> SmeltingMinigame:
	var opts := {"seed": 7}
	opts.merge(options, true)
	var billets: int = opts.get("charge_billets", 0)
	opts.erase("charge_billets")
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", opts)
	if billets > 0:
		# A bigger (or smaller) charge: the same recipe step with more billets to melt.
		ctx.step = ctx.step.duplicate()
		ctx.step.params = ctx.step.params.duplicate()
		ctx.step.params["charge_billets"] = billets
	return CraftBench.open(DEF.scene, ctx, self) as SmeltingMinigame


func _play(options: Dictionary, player: Callable) -> Dictionary:
	var game := _open(options)
	var result := CraftBench.play(game, player)
	var out := {"result": result, "verdict": CraftBench.judge(game.context.rules, result),
		"lumps": game.lumps_added, "pumps": game.pumps, "swings": game.hammer_swings}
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


## Holds the shovel in the coal pile until it is full (the scripted way a person scoops).
func _fill(game: SmeltingMinigame) -> void:
	var sh := game.shovel
	var s := {}
	var pile := Vector2(sh.pile_rect.get_center().x, sh.pile_rect.position.y + 4.0)
	for i in 240:
		if SmeltingBots._carry(game, s, pile, 1.0 / 60.0, game.cfg.bot_carry_speed, game.cfg.bot_carry_accel):
			break
		game.advance(1.0 / 60.0)
	game.start_scooping()
	for i in 240:
		game.advance(1.0 / 60.0)
		if not game.scooping:
			break
	for i in 30:
		game.advance(1.0 / 60.0)
	game.set_meta(&"carry", s)


## Carries the shovel to each point in turn at the scripted players' calm pace times `haste`.
func _carry_to(game: SmeltingMinigame, points: Array, haste: float = 1.0) -> void:
	var s: Dictionary = game.get_meta(&"carry", {})
	for d: Vector2 in points:
		for i in 600:
			if SmeltingBots._carry(game, s, d, 1.0 / 60.0, game.cfg.bot_carry_speed * haste, game.cfg.bot_carry_accel * haste):
				break
			game.advance(1.0 / 60.0)
	game.set_meta(&"carry", s)


## Over the pile at carrying height, and in the bed (pouring at `x`) at carrying height.
func _above_pile(game: SmeltingMinigame) -> Vector2:
	return Vector2(game.shovel.pile_rect.get_center().x, game.cfg.bot_carry_y)


func _above_bed(game: SmeltingMinigame, x: float = 50.0) -> Vector2:
	return Vector2(x - (game.shovel.pour_x() - game.shovel.pos.x), game.cfg.bot_carry_y)


func test_smelting_is_registered_for_the_smelt_operation() -> void:
	var def := CraftMinigames.find(&"smelt")
	check(def != CraftMinigames.stand_in(), "smelt steps no longer use the stand-in")
	check_eq(def.operation, &"smelt", "registered for smelt")
	check(def.config is SmeltingConfig, "its settings come from smelting.tres")
	var game := _open({})
	check(game is SmeltingMinigame, "the scene's root is the smelting minigame")
	check(game.cfg == def.config, "the minigame plays by the registered config")
	check(not game.guide_lines().is_empty(), "the Guide gets controls and bands")
	game.queue_free()


func test_perfect_player_is_never_capped_by_grade() -> void:
	for tier: StringName in [&"high", &"low"]:
		for grade in [CraftGrade.S, CraftGrade.A, CraftGrade.B, CraftGrade.C]:
			var out := _play(_kit(grade, tier), SmeltingBots.perfect)
			var label := "kit %s, %s stations" % [CraftGrade.letter(grade), tier]
			check(not out.result.failed, "perfect play does not fail (%s): %s" % [label, out.result.fail_text])
			check(out.verdict.score >= 95.0, "perfect play scores about 100 (%s, got %.1f)" % [label, out.verdict.score])
			check_eq(out.verdict.grade, CraftGrade.S, "perfect play is an S (%s)" % label)
	var best := _play(_kit(CraftGrade.S, &"high"), SmeltingBots.perfect)
	check(best.verdict.score >= 97.0, "perfect play with the S kit on High stations scores at least 97 (got %.1f)" % best.verdict.score)


func test_typical_player_scores_clearly_lower_with_the_worst_kit() -> void:
	var best := _typical_mean(_kit(CraftGrade.S, &"high"))
	var worst := _typical_mean(_kit(CraftGrade.C, &"low"))
	check(best >= 85.0, "typical play with the S kit on High stations is a high A or better (mean %.1f)" % best)
	check(worst >= 55.0 and worst < 80.0, "typical play with the C kit on Low stations is around a B (mean %.1f)" % worst)
	check(best - worst >= 10.0, "the kit makes a clear difference (S/High %.1f vs C/Low %.1f)" % [best, worst])


func test_overheating_burns_the_charge() -> void:
	var out := _play(_kit(CraftGrade.C, &"low"), SmeltingBots.burner)
	check(out.result.failed, "pumping without stopping fails")
	check_eq(out.result.fail_reason, &"burned", "the charge burns")
	check_eq(out.verdict.grade, CraftGrade.F, "a burned charge is an F")
	check(out.result.fail_text != "", "the review card gets a plain sentence")


func test_fire_dies_without_more_coal() -> void:
	for tier: StringName in [&"high", &"low"]:
		var out := _play(_kit(CraftGrade.C, tier), SmeltingBots.coal_forgetter)
		check(out.result.failed, "never adding coal fails (%s)" % tier)
		check_eq(out.result.fail_reason, &"fire_out", "the fire goes out (%s)" % tier)


func test_never_reaching_the_band_times_out() -> void:
	# Time limits are off for now (Dec 17, 2026); this checks the switch still works.
	var limits: CraftGradesConfig = load("res://data/config/crafting/grades.tres")
	limits.timeout_par_multiple = 3.0
	var out := _play(_kit(CraftGrade.S, &"high"), SmeltingBots.dawdler)
	check(out.result.failed, "staying below the band fails")
	check_eq(out.result.fail_reason, &"timeout", "it times out")
	check_near(out.result.seconds, 90.0, 0.1, "after three par times")
	limits.timeout_par_multiple = 0.0


func test_running_out_of_coal_in_the_pack_kills_the_fire() -> void:
	var session := CraftSession.standalone(_kit(CraftGrade.S, &"high"))
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"session": session, "seed": 7})
	ctx.practice = false
	var game := CraftBench.open(DEF.scene, ctx, self) as SmeltingMinigame
	check(not game.start_scooping(), "with no coal to hand the shovel cannot scoop")
	check(game.message.contains("No coal"), "the player is told why")
	var result := CraftBench.play(game, SmeltingBots.perfect)
	check(result.failed and result.fail_reason == &"fire_out", "so the fire dies")
	game.queue_free()


func test_speed_slider_does_not_change_the_score() -> void:
	var scores := []
	var seconds := []
	for speed in [1.0, 0.5]:
		var out := _play(_kit(CraftGrade.C, &"low", {"speed": speed, "seed": 3}), SmeltingBots.perfect)
		scores.append(out.verdict.score)
		seconds.append(out.result.seconds)
	check_near(scores[1], scores[0], 1.5, "perfect play scores the same at 50% speed")
	check_near(seconds[1], seconds[0], 1.0, "perfect play takes the same minigame time at 50% speed")
	# The coal is real physics, so a typical player's game drifts apart from frame to frame like
	# a person's would; on average it plays the same.
	var mean := [0.0, 0.0]
	var mean_seconds := [0.0, 0.0]
	for s in [1, 2, 3, 4]:
		for k in 2:
			var out := _play(_kit(CraftGrade.C, &"low", {"speed": [1.0, 0.5][k], "seed": s}), SmeltingBots.typical(s))
			mean[k] += out.verdict.score / 4.0
			mean_seconds[k] += out.result.seconds / 4.0
	check_near(mean[1], mean[0], 5.0, "typical play scores about the same at 50% speed")
	check_near(mean_seconds[1], mean_seconds[0], 2.0, "typical play takes about the same minigame time at 50% speed")


func test_forge_tier_widens_or_narrows_the_zones() -> void:
	var zones := {}
	for tier in [&"c", &"b", &"a", &"s"]:
		var g := _open(_kit(CraftGrade.B, tier))
		zones[tier] = [g.ideal_half, g.band_max - g.band_min]
		g.queue_free()
	check_near(zones[&"a"][1], 150.0, 0.01, "the A forge keeps the configured melting band (1250 to 1400)")
	check(zones[&"c"][0] < zones[&"b"][0] and zones[&"b"][0] < zones[&"a"][0] and zones[&"a"][0] < zones[&"s"][0], "each better forge widens the ideal zone %s" % str(zones))
	check(zones[&"c"][1] < zones[&"b"][1] and zones[&"b"][1] < zones[&"a"][1] and zones[&"a"][1] < zones[&"s"][1], "and the melting (good) band")


func test_grade_only_changes_difficulty() -> void:
	var best := _open(_kit(CraftGrade.S, &"high"))
	var worst := _open(_kit(CraftGrade.C, &"low"))
	check_near(best.pump_heat, 40.0, 0.01, "S bellows add 40 degrees a pump")
	check_near(worst.pump_heat, 28.0, 0.01, "C / Low bellows add 28")
	check_near(best.ideal_half, 36.0, 0.01, "the ideal zone is 36 either side with the S forge (30 x 1.2 room for error)")
	check_near(worst.ideal_half, 21.0, 0.01, "and 21 with the A forge (the old Low tuning)")
	check_near(best.draught_amplitude, 0.0, 0.001, "no draught at High")
	check_near(worst.draught_amplitude, 12.0, 0.001, "a 12 degree draught at Low")
	check(worst.heat_arrival > best.heat_arrival, "worse bellows deliver their heat later")
	# Stalker (Dec 15): no shovel moves left and right by itself; a better one is bigger instead.
	check_near(best.shovel_size, 1.0, 0.001, "the S shovel is full size")
	check(worst.shovel_size < 0.85, "a C shovel is clearly smaller (%.2f)" % worst.shovel_size)
	check_near(best.shovel.grip, worst.shovel.grip, 0.0001, "every shovel grips the coal the same")
	check_near(best.shovel.wobble, worst.shovel.wobble, 0.0001, "and rocks the same")
	check_near(best.shovel_capacity, 1.5, 0.001, "the S shovel carries 1.5 lumps")
	check_near(worst.shovel_capacity, 1.05, 0.001, "a C shovel carries less (1.05)")
	check_eq(worst.melt_seconds, best.melt_seconds, "the work to do never changes with grade")
	check_eq(worst.context.par_seconds, best.context.par_seconds, "nor does par")
	best.queue_free()
	worst.queue_free()


func test_every_sway_is_visible_and_truthful() -> void:
	var game := _open(_kit(CraftGrade.C, &"low"))
	var pushes := []
	for i in 240:
		game.advance(1.0 / 60.0)
		pushes.append(game.draught_push)
	check(pushes.max() > 1.0 and pushes.min() < -1.0, "the draught swings both ways, shown by the needle and arrow")
	check_near(game.shovel.angle, 0.0, 0.0001, "a shovel held still stays level")
	# The hollow marker (forecast) tells the truth about heat on its way.
	for i in 4:
		game.pump()
		for k in 21:
			game.advance(1.0 / 60.0)
	var predicted := game.forecast(game.heat_arrival)
	var start := game.elapsed()
	while game.elapsed() < start + game.heat_arrival - 0.0001:
		game.advance(1.0 / 60.0)
	check_near(game.temperature, predicted, 1.0, "the hollow marker shows where the heat really goes")
	game.queue_free()
	var calm := _open(_kit(CraftGrade.S, &"high"))
	for i in 120:
		calm.advance(1.0 / 60.0)
		check(absf(calm.draught_push) < 0.001 and calm.shovel.angle == 0.0, "no sway at all with the best kit")
	calm.queue_free()
	# Updated Dec 15 (Stalker: "make the shovel stop moving left to right"): the shovel's grade no
	# longer adds any sway. The blade still tilts when it is jerked (drawn, so the player sees it),
	# but every shovel the same: the same move rocks the S and the C shovel alike.
	var rock := {}
	for grade in [CraftGrade.S, CraftGrade.C]:
		var g := _open(_kit(grade, &"high"))
		g.move_shovel(_above_pile(g))
		for i in 90:
			g.advance(1.0 / 60.0)
		g.move_shovel(_above_pile(g) + Vector2(60, 0))
		var most := 0.0
		for i in 90:
			g.advance(1.0 / 60.0)
			most = maxf(most, absf(g.shovel.angle))
		rock[grade] = most
		g.queue_free()
	check(rock[CraftGrade.S] > deg_to_rad(2.0), "a jerk still tilts the blade, visibly (%.1f degrees)" % rad_to_deg(rock[CraftGrade.S]))
	check_near(rock[CraftGrade.C], rock[CraftGrade.S], deg_to_rad(0.5), "and the C shovel no more than the S (%.1f vs %.1f degrees)" % [rad_to_deg(rock[CraftGrade.C]), rad_to_deg(rock[CraftGrade.S])])


func test_actions() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	var t0 := game.temperature
	for i in 10:
		game.pump()
	check_eq(game.pumps, 1, "mashing Space during a stroke starts only one pump")
	check(game.pump_queued, "and remembers one more")
	for i in 60:
		game.advance(1.0 / 60.0)
	check_eq(game.pumps, 2, "the remembered press pumps when the stroke ends")
	check(game.temperature > t0 + 40.0, "two pumps heat the furnace")

	# Shovel (Stalker, Dec 15: physics instead of click-to-fill): it follows the mouse, a little
	# behind; holding left click with it in the pile scoops pieces on until it is full.
	check(not game.tip(), "an empty shovel tips nothing")
	game.move_shovel(_above_bed(game))
	game.advance(0.1)
	check(game.shovel.pos.distance_to(game.shovel.target) > 1.0, "the shovel lags a little behind the mouse")
	_carry_to(game, [_above_bed(game)])
	check(game.start_scooping(), "holding left click starts scooping")
	game.advance(0.4)
	check_near(game.shovel_fuel(), 0.0, 0.0001, "but nothing comes on until the blade is in the pile")
	game.stop_scooping()
	var s := {}
	var pile := Vector2(game.shovel.pile_rect.get_center().x, game.shovel.pile_rect.position.y + 4.0)
	for i in 300:
		if SmeltingBots._carry(game, s, pile, 1.0 / 60.0, game.cfg.bot_carry_speed, game.cfg.bot_carry_accel):
			break
		game.advance(1.0 / 60.0)
	check(game.shovel.in_pile(), "carried down into the pile")
	check(game.start_scooping(), "holding in the pile scoops")
	game.advance(0.25)
	var part := game.shovel_fuel()
	check(part > 0.0 and part < game.shovel_capacity, "a short hold picks up a little (%.2f lumps)" % part)
	game.stop_scooping()
	game.advance(0.5)
	check_near(game.shovel_fuel(), part, 0.0001, "letting go stops scooping")
	check(game.start_scooping(), "holding again carries on")
	for i in 120:
		game.advance(1.0 / 60.0)
	check_near(game.shovel_fuel(), game.shovel_capacity, 0.08, "the shovel fills to what it can carry")
	check(not game.scooping, "and stops when full")
	check(game.shovel.load_count() >= 3, "several pieces, none a whole lump (%d)" % game.shovel.load_count())
	for f in game.shovel_load:
		check(f < 1.0, "a piece is less than a whole lump")
	check(not game.start_brush(Vector2(10, 55)), "the brush waits until the shovel is tipped out")
	game.set_meta(&"carry", s)
	_carry_to(game, [_above_pile(game), _above_bed(game)])
	var fuel := game.fuel
	var carried := game.shovel_fuel()
	var pieces := game.firebox.pieces.size()
	var delivered := game.coal_into_bed
	check_near(carried, game.shovel_capacity, 0.08, "carried calmly, the whole shovelful is still on")
	check(game.tip(), "a click over the bed tips the shovel out")
	check(game.shovel.tipping(), "the blade turns over")
	for i in 120:
		game.advance(1.0 / 60.0)
	check(game.shovel.is_empty(), "the shovel is empty again")
	check(not game.shovel.tipping(), "and the blade has come back")
	check(game.firebox.pieces.size() > pieces, "the pieces are in the bed")
	check_near(game.coal_into_bed - delivered, carried, 0.0001, "every piece lands in the fire bed")
	check(game.fuel > fuel + carried * 0.8, "where it is fuel")
	check_eq(game.spilled_on_floor, 0, "none fell on the floor")
	game.set_paused(true)
	check(not game.pump(), "nothing happens while the Guide is open")
	check(not game.start_scooping(), "nor scooping")
	check(not game.start_brush(Vector2(10, 55)), "nor brushing")
	check(not game.start_hammer(Vector2(50, 50)), "nor taking up the hammer")
	game.queue_free()


func test_dropped_coal_falls_and_settles() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	var box := game.firebox
	_fill(game)
	_carry_to(game, [_above_pile(game), _above_bed(game)])
	var before := box.pieces.size()
	check(game.tip(), "tipped")
	for i in 40:
		game.advance(1.0 / 60.0)
	var fresh := box.pieces.slice(before)
	check(fresh.size() >= 3, "the shovelful came down into the bed (%d pieces)" % fresh.size())
	for i in 120:
		game.advance(1.0 / 60.0)
	for k in fresh.size():
		var p: SmeltingFirebox.Piece = fresh[k]
		check(p.pos.y > 10.0, "a tipped piece falls into the bed (%.1f)" % p.pos.y)
		check(p.vel.length() < 20.0, "and comes to rest (speed %.1f)" % p.vel.length())
		check(p.pos.y <= box.height - p.r + 0.1, "inside the box")
	# Pieces do not overlap much once settled.
	var worst := 0.0
	for i in box.pieces.size():
		for j in range(i + 1, box.pieces.size()):
			var a := box.pieces[i]
			var b := box.pieces[j]
			worst = maxf(worst, a.r + b.r - a.pos.distance_to(b.pos))
	check(worst < 2.0, "settled pieces barely overlap (worst %.2f)" % worst)
	game.queue_free()


func test_firebox_ash_falls_to_the_bottom_and_the_brush_destroys_it() -> void:
	var cfg: SmeltingConfig = DEF.config
	var box := SmeltingFirebox.new(cfg, 3)
	# A lump on the floor, burning: its ash falls through the coal and settles at the bottom.
	var lump := box.add_piece(Vector2(50, box.height - 10), 0.3)
	for i in 60:
		box.step(1.0 / 60.0)
	box.burn(0.2)
	check(box.falling.size() > 0, "burnt coal drops ash grains")
	for i in 120:
		box.step(1.0 / 60.0)
	check_eq(box.falling.size(), 0, "the ash has settled")
	var grains := box.dust_grains()
	check_eq(grains, roundi(0.2 * cfg.ash_per_coal / cfg.ash_per_grain), "one grain per %.3f ash" % cfg.ash_per_grain)
	check(box.dust_top(lump.pos.x - 2, lump.pos.x + 2) > 0.0, "the ash lies under the coal")
	check(lump.pos.y < box.height - lump.r - 0.5, "and the coal now rests on the ash")
	# Dust slides off steep heaps.
	var flat := SmeltingFirebox.new(cfg, 3)
	for i in 12:
		flat.columns[10].append(SmeltingFirebox.ASH)
	for i in 60:
		flat.step(1.0 / 60.0)
	check(flat.columns[10].size() <= 3, "a tall heap slides flat (%d left)" % flat.columns[10].size())
	check_eq(flat.dust_grains(), 12, "without losing any")
	# The brush sweeping along the floor destroys the ash it touches.
	box.pieces.clear()
	box.lay_ash(40)
	var total := box.dust_grains()
	box.brush_active = true
	box.brush_facing = 1.0
	for i in 60:
		var x := 6.0 + i * (box.width - 12.0) / 59.0
		box.brush_rect = Rect2(x - cfg.brush_width * 0.5, box.height - cfg.brush_height, cfg.brush_width, cfg.brush_height)
		box.step(1.0 / 60.0)
	check(box.dust_grains() < total / 3, "a pass along the floor clears the ash (%d of %d left)" % [box.dust_grains(), total])
	check(box.grains_brushed >= total - box.dust_grains(), "brushed grains are counted")


func test_brush_shoves_light_coal_and_stops_at_heavy_lumps() -> void:
	var cfg: SmeltingConfig = DEF.config
	var box := SmeltingFirebox.new(cfg, 5)
	var light := box.add_piece(Vector2(40, box.height - 4), 0.15)
	var heavy := box.add_piece(Vector2(80, box.height - 7), 0.6)
	for i in 30:
		box.step(1.0 / 60.0)
	var lx := light.pos.x
	var hx: float
	box.brush_active = true
	box.brush_facing = 1.0
	var blocked := false
	for i in 60:
		var x := 20.0 + i * 0.5
		box.brush_rect = Rect2(x - 6, box.height - 5, 12, 5)
		box.step(1.0 / 60.0)
	box.brush_active = false
	for i in 30:
		box.step(1.0 / 60.0)
	hx = heavy.pos.x
	box.brush_active = true
	check(light.pos.x > lx + 10.0, "the brush shoves a light piece the way it sweeps (%.1f to %.1f)" % [lx, light.pos.x])
	for i in 40:
		box.brush_rect = Rect2(heavy.pos.x - heavy.r - 8.0 + i * 0.3, box.height - 5, 12, 5)
		box.step(1.0 / 60.0)
		blocked = blocked or box.brush_blocked
	check(blocked, "a heavy lump stops the brush")
	check_near(heavy.pos.x, hx, 1.5, "and does not move")
	box.brush_active = false
	# Hammer blows (Stalker, Dec 15: coal has durability) break the lump into smaller pieces and
	# powder once its durability runs out.
	var fuel := box.fuel()
	var at := box.strike_point(heavy.pos.x)
	var first := box.hammer(at, cfg.hammer_hit_damage, cfg.hammer_head_radius, cfg.hammer_splash_radius, cfg.hammer_splash_share)
	check(first.hit == heavy, "the hammer lands on the lump")
	check_eq(first.broken, 0, "one full blow only cracks a 0.6 lump")
	var hit := box.hammer(at, cfg.hammer_hit_damage, cfg.hammer_head_radius, cfg.hammer_splash_radius, cfg.hammer_splash_share)
	check_eq(hit.broken, 1, "the second full blow breaks it")
	check(not box.pieces.has(heavy), "the lump is gone")
	check(box.pieces.size() >= 3, "broken into smaller pieces (%d in the bed)" % box.pieces.size())
	for p in box.pieces:
		if p != light:
			check(p.fuel <= cfg.brush_push_max_fuel, "each small enough to brush (%.2f)" % p.fuel)
	check_near(box.fuel(), fuel - hit.powder_fuel, 0.001, "the powder is fuel lost")
	check_near(hit.powder_fuel, 0.6 * cfg.break_powder_share, 0.001, "a quarter of it")
	check(box.dust_counts().y > 0, "the powder falls into the bed")
	for i in 120:
		box.step(1.0 / 60.0)
	var powder := box.dust_counts().y
	box.brush_active = true
	for i in 100:
		var x := 6.0 + i * (box.width - 12.0) / 99.0
		box.brush_rect = Rect2(x - 6, box.height - 5, 12, 5)
		box.step(1.0 / 60.0)
	check(box.dust_counts().y < powder, "powder the brush touches is destroyed (%d of %d left)" % [box.dust_counts().y, powder])


func test_brush_follows_the_mouse_direction() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	var y := game.firebox.height - 3.0
	check(game.start_brush(Vector2(20, y)), "right click in the bed starts brushing")
	check_eq(game.brush_facing, 1.0, "from the left it sweeps towards the middle")
	game.move_brush(Vector2(14, y))
	check_eq(game.brush_facing, -1.0, "moving the mouse left turns it to sweep left")
	game.move_brush(Vector2(18, y))
	check_eq(game.brush_facing, 1.0, "and right again")
	var sweeps := game.sweeps
	for i in 60:
		game.advance(1.0 / 60.0)
	check(game.sweeps > sweeps + 1, "holding the button keeps brushing (%d sweeps)" % (game.sweeps - sweeps))
	var head := game.brush_head()
	check(head.end.y <= game.firebox.height + 0.001 and head.position.x >= 0.0, "the head stays in the box")
	game.stop_brush()
	check(not game.brushing and not game.firebox.brush_active, "letting go lifts the brush out")
	game.queue_free()


func test_brushing_clears_ash_in_the_minigame() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	game.firebox.lay_ash(60)
	var ash := game.ash
	var y := game.firebox.height - 2.0
	game.start_brush(Vector2(4, y))
	for i in 90:
		game.move_brush(Vector2(4.0 + i * 1.0, y))
		game.advance(1.0 / 60.0)
	game.stop_brush()
	check(game.ash < ash * 0.6, "a pass along the floor clears ash (%.2f to %.2f)" % [ash, game.ash])
	check(game.airflow() > 1.0 - game.cfg.airflow_loss_per_ash * ash, "so pumps get stronger")
	game.queue_free()


func test_coal_piled_on_one_side_cracks_the_crucible() -> void:
	for tier: StringName in [&"high", &"low"]:
		var out := _play(_kit(CraftGrade.C, tier), SmeltingBots.piler)
		check(out.result.failed, "piling the coal against one wall fails (%s)" % tier)
		check_eq(out.result.fail_reason, &"cracked", "the crucible cracks (%s)" % tier)
		check(out.result.fail_text.contains("one side"), "and the review says why")
	var game := _open(_kit(CraftGrade.S, &"high"))
	check(absf(game.balance) < game.cfg.balance_limit, "the starting bed is even (%.2f)" % game.balance)
	for p in game.firebox.pieces:
		p.pos.x = 8.0 + fposmod(p.pos.x, 12.0)
	game.advance(1.0 / 60.0)
	check(game.balance < -game.cfg.balance_limit and game.lopsided(), "coal on the left reads lopsided (%.2f)" % game.balance)
	var t := game.elapsed()
	while game.running and game.elapsed() < t + 1.0:
		game.advance(1.0 / 60.0)
	check(game.uneven_seconds > 0.9, "the uneven meter fills while it stays that way")
	game.queue_free()


func test_bulk_needs_the_brush() -> void:
	var one := _play(_kit(CraftGrade.C, &"low", {"charge_billets": 1}), SmeltingBots.no_brush)
	check(not one.result.failed, "one billet without ever brushing is fine")
	check(one.verdict.score >= 85.0, "and scores well (%.1f)" % one.verdict.score)
	var bulk := _play(_kit(CraftGrade.C, &"low", {"charge_billets": 6}), SmeltingBots.no_brush)
	check(bulk.result.failed, "six billets without brushing chokes the fire on ash")
	var done := _play(_kit(CraftGrade.C, &"low", {"charge_billets": 6}), SmeltingBots.perfect)
	check(not done.result.failed, "brushing as you go melts six (%s)" % done.result.fail_text)


func test_costs_are_paid_and_recorded() -> void:
	var session := CraftSession.standalone(_kit(CraftGrade.C, &"low", {"max_mana": 100.0}))
	CraftItems.add(session.inventory, &"coal", 5)
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"session": session, "seed": 7})
	ctx.practice = false
	var game := CraftBench.open(DEF.scene, ctx, self) as SmeltingMinigame
	var result := CraftBench.play(game, SmeltingBots.perfect)
	check(not result.failed, "a real run with coal in the pack completes")
	check(game.lumps_added >= 1, "a normal run needs at least one extra lump")
	check(game.coal_scooped <= game.lumps_added + 0.0001, "the shovel never takes more than the lumps drawn")
	check_eq(result.consumables.get(&"coal", 0), game.lumps_added, "every lump drawn is recorded")
	check_eq(CraftItems.count(session.inventory, &"coal"), 5 - game.lumps_added, "and taken from the pack")
	check(result.stamina_spent > 0.0, "pumps, shovelfuls and sweeps cost working stamina")
	check(result.mana_spent <= 10.0, "par-pace play with the worst kit costs little or no mana (%.1f)" % result.mana_spent)
	check(not result.notes.is_empty(), "the review gets notes")
	game.queue_free()


func test_config_changes_behaviour_without_code() -> void:
	var cfg: SmeltingConfig = DEF.config.duplicate()
	cfg.heat_per_pump = 80.0
	cfg.melt_seconds_per_billet = 15.0
	cfg.burn_seconds_to_fail = 1.0
	cfg.shovel_capacity_lumps = 2.0
	var game := _open(_kit(CraftGrade.S, &"high", {"config": cfg}))
	check_near(game.pump_heat, 80.0, 0.01, "heat per pump comes from the config")
	check_near(game.melt_seconds, 30.0, 0.01, "melt time comes from the config")
	check_near(game.shovel_capacity, 2.0, 0.01, "shovel load comes from the config")
	game.queue_free()
	var slow := _play(_kit(CraftGrade.S, &"high", {"config": cfg}), SmeltingBots.perfect)
	var normal := _play(_kit(CraftGrade.S, &"high"), SmeltingBots.perfect)
	check(slow.result.seconds > normal.result.seconds + 5.0, "a longer melt takes longer to play")
	var quick_burn := _play(_kit(CraftGrade.S, &"high", {"config": cfg}), SmeltingBots.burner)
	var normal_burn := _play(_kit(CraftGrade.S, &"high"), SmeltingBots.burner)
	check(quick_burn.result.seconds < normal_burn.result.seconds, "the burn limit comes from the config")


# --- The physics shovel (Stalker, Dec 15) -------------------------------------------------------

func test_calm_carrying_spills_nothing() -> void:
	# At the scripted players' calm pace, and the typical player's quicker one, there and back
	# twice, with every shovel (each a different size since Dec 15): a full load arrives whole.
	for kit: Array in [[CraftGrade.S, &"high"], [CraftGrade.A, &"high"], [CraftGrade.B, &"low"], [CraftGrade.C, &"low"]]:
		for haste in [1.0, SmeltingConfig.new().bot_typical_carry_haste]:
			var game := _open(_kit(kit[0], kit[1]))
			_fill(game)
			var n := game.shovel.load_count()
			var f := game.shovel_fuel()
			_carry_to(game, [_above_pile(game), _above_bed(game, 30.0), _above_pile(game), _above_bed(game, 70.0)], haste)
			var label := "%s shovel, pace x%.2f" % [CraftGrade.letter(kit[0]), haste]
			check_eq(game.shovel.load_count(), n, "every piece is still on (%s)" % label)
			check_near(game.shovel_fuel(), f, 0.0001, "the full load arrives (%s)" % label)
			check_eq(game.spilled_on_floor + game.spilled_into_bed, 0, "nothing spilled (%s)" % label)
			game.queue_free()
	# Holding it still at the furthest it tilts by itself does not pour it either.
	var still := _open(_kit(CraftGrade.C, &"low"))
	_fill(still)
	_carry_to(still, [_above_pile(still)])
	var n := still.shovel.load_count()
	still.tilt_shovel(100.0)
	for i in 180:
		still.advance(1.0 / 60.0)
	check_near(still.shovel.angle, still.shovel.tilt_down_limit, 0.001, "the wheel tilts it only to its limit")
	check_eq(still.shovel.load_count(), n, "and held there, the coal stays on")
	still.queue_free()


func test_a_hard_jerk_spills_coal() -> void:
	for kit: Array in [[CraftGrade.S, &"high"], [CraftGrade.C, &"low"]]:
		var game := _open(_kit(kit[0], kit[1]))
		_fill(game)
		_carry_to(game, [_above_pile(game)])
		var n := game.shovel.load_count()
		var scooped := game.coal_scooped
		# Flick the mouse a long way at once and back.
		game.move_shovel(_above_pile(game) + Vector2(150, 0))
		for i in 30:
			game.advance(1.0 / 60.0)
		game.move_shovel(_above_pile(game))
		for i in 120:
			game.advance(1.0 / 60.0)
		var lost := n - game.shovel.load_count()
		var label := CraftGrade.letter(kit[0])
		check(lost >= 2, "a hard jerk throws coal off the %s shovel (%d of %d)" % [label, lost, n])
		check_eq(game.spilled_on_floor + game.spilled_into_bed, lost, "every piece that came off is counted (%s)" % label)
		if game.spilled_on_floor > 0:
			check(game.coal_scooped < scooped, "coal on the floor goes back to the pile (%s)" % label)
			check(game.message.contains("gently"), "and the player is told (%s)" % label)
		game.queue_free()
	# Over the bed (the whole blade inside the furnace), coal jerked off is fuel there.
	var bed := _open(_kit(CraftGrade.S, &"high"))
	_fill(bed)
	_carry_to(bed, [_above_pile(bed), _above_bed(bed, 60.0)])
	var on := bed.shovel_fuel()
	var delivered := bed.coal_into_bed
	# A flick towards the tip (Dec 15 R4: the blade faces left, so that is to the left).
	bed.move_shovel(_above_bed(bed, 60.0) + Vector2(40.0 * bed.shovel.facing, 0))
	for i in 12:
		bed.advance(1.0 / 60.0)
	bed.move_shovel(_above_bed(bed, 60.0))
	for i in 90:
		bed.advance(1.0 / 60.0)
	check(bed.spilled_into_bed > 0, "a jerk over the bed spills into it (%d pieces)" % bed.spilled_into_bed)
	# (Measured by what went in: the bed burns some of its fuel meanwhile.)
	check(bed.coal_into_bed > delivered + 0.1, "where it is added to the fire as fuel")
	check_near(bed.coal_into_bed - delivered + bed.shovel_fuel(), on, 0.0001, "no coal is lost in between")
	bed.queue_free()


func test_the_shovel_never_flips_without_a_click() -> void:
	var game := _open(_kit(CraftGrade.C, &"low"))
	_fill(game)
	var sh := game.shovel
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lo := 0.0
	var hi := 0.0
	# Five seconds of the worst handling: the mouse thrown about and the wheel spun both ways.
	for i in 300:
		if i % 4 == 0:
			game.move_shovel(Vector2(rng.randf_range(-100.0, 130.0), rng.randf_range(-60.0, 70.0)))
		if i % 7 == 0:
			game.tilt_shovel(rng.randf_range(-20.0, 20.0))
		game.advance(1.0 / 60.0)
		lo = minf(lo, sh.angle)
		hi = maxf(hi, sh.angle)
	check(hi <= sh.tilt_down_limit + 0.0001, "never tips down past its limit (%.1f of %.1f degrees)" % [rad_to_deg(hi), rad_to_deg(sh.tilt_down_limit)])
	check(lo >= -sh.tilt_up_limit - 0.0001, "never tips up past its limit (%.1f of %.1f degrees)" % [rad_to_deg(lo), -rad_to_deg(sh.tilt_up_limit)])
	check(sh.tilt_down_limit < deg_to_rad(45.0), "the limit is well short of upside down")
	check(not sh.tipping(), "only a click tips it out")
	# A click (with coal on) tips it past the limit to empty it, then it comes back.
	game.tilt_shovel(-100.0)
	_fill(game)
	_carry_to(game, [_above_pile(game)])
	check(game.tip(), "a click tips it")
	var most := 0.0
	for i in 120:
		game.advance(1.0 / 60.0)
		most = maxf(most, sh.angle)
	check(most > deg_to_rad(90.0), "past upright, so the coal pours off (%.0f degrees)" % rad_to_deg(most))
	check(sh.is_empty(), "it empties the shovel")
	check(sh.angle <= sh.tilt_down_limit + 0.0001 and not sh.tipping(), "and turns back within its limits")
	game.queue_free()


func test_the_shovel_is_deterministic_for_a_seed() -> void:
	var runs := []
	for k in 2:
		var game := _open(_kit(CraftGrade.C, &"low", {"seed": 11}))
		_fill(game)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for i in 240:
			if i % 5 == 0:
				game.move_shovel(Vector2(rng.randf_range(-90.0, 110.0), rng.randf_range(-40.0, 40.0)))
			game.advance(1.0 / 60.0)
		var desc := []
		for p in game.shovel.pieces:
			desc.append(p.pos)
		for p in game.firebox.pieces:
			desc.append(p.pos)
		runs.append([desc, game.spilled_on_floor, game.spilled_into_bed, game.shovel.pos, game.shovel.angle])
		game.queue_free()
	check_eq(str(runs[0]), str(runs[1]), "the same seed and the same moves give exactly the same shovel and bed")
	var a := _play(_kit(CraftGrade.C, &"low", {"seed": 4}), SmeltingBots.perfect)
	var b := _play(_kit(CraftGrade.C, &"low", {"seed": 4}), SmeltingBots.perfect)
	check_eq(a.verdict.score, b.verdict.score, "and a scripted game scores the same every time")


func test_bench_opens_the_smelting_minigame() -> void:
	var bench: Node = load("res://features/crafting/bench/minigame_bench.tscn").instantiate()
	add_child(bench)
	await get_tree().process_frame
	# Alloying comes before smelting in every Boughsteel chain now, so it is the first real
	# minigame the bench finds with no arguments (--operation=smelt opens smelting).
	check(bench._game is AlloyingMinigame, "with no arguments the bench plays the first real minigame, alloying")
	bench.queue_free()
	await get_tree().process_frame


# --- The coal hammer (Stalker, Dec 15: "I want this coal to have durability and need to be hit
# with a hammer in order to break.") --------------------------------------------------------------

## A furnace with one big lump of `fuel` alone on the floor in the middle of the bed (everything
## else cleared away), settled. `hammer_grade` >= 0 gives the step a real hammer of that grade.
func _lump_game(fuel: float, hammer_grade: int = -1, seed: int = 7) -> SmeltingMinigame:
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"seed": seed, "kit_grade": CraftGrade.S, "station_tier": &"high"})
	if hammer_grade >= 0:
		ctx.implements[&"hammer"] = CraftImplements.tool(ctx.rules, &"hammer", &"boughsteel_hammer", hammer_grade)
	var game := CraftBench.open(DEF.scene, ctx, self) as SmeltingMinigame
	var box := game.firebox
	box.pieces.clear()
	for c in box.columns:
		c.clear()
	box.falling.clear()
	box.add_piece(Vector2(box.width * 0.5, box.height - 10.0), fuel)
	# Enough small coal at both walls to keep the fire alight (too small to take any blow).
	for x in [8.0, 16.0, box.width - 16.0, box.width - 8.0]:
		box.add_piece(Vector2(x, box.height - 4.0), 0.2)
	for i in 30:
		box.step(1.0 / 60.0)
	return game


func _lump(game: SmeltingMinigame) -> SmeltingFirebox.Piece:
	for p in game.firebox.pieces:
		if p.fuel > 0.3:
			return p
	return null


## One swing at the lump: hold for `hold` seconds, let go, wait for it to land.
func _swing(game: SmeltingMinigame, target: Vector2, hold: float) -> Dictionary:
	if not game.start_hammer(target):
		return {}
	var t := 0.0
	while t < hold - 0.0001:
		game.advance(1.0 / 60.0)
		t += 1.0 / 60.0
	var swing := game.release_hammer()
	for i in 30:
		game.advance(1.0 / 60.0)
		if not game.hammer.busy():
			break
	return swing


func test_coal_durability_scales_with_size() -> void:
	var cfg: SmeltingConfig = DEF.config
	var box := SmeltingFirebox.new(cfg, 3)
	var small := box.add_piece(Vector2(20, 50), 0.25)
	var mid := box.add_piece(Vector2(50, 50), 0.4)
	var big := box.add_piece(Vector2(80, 50), 0.6)
	var tiny := box.add_piece(Vector2(35, 50), 0.12)
	check(small.durability_max < mid.durability_max and mid.durability_max < big.durability_max, "bigger pieces are tougher (%.2f, %.2f, %.2f)" % [small.durability_max, mid.durability_max, big.durability_max])
	check_near(big.durability_max, cfg.coal_durability_per_lump * 0.6, 0.0001, "durability is coal_durability_per_lump per lump")
	check_near(small.durability, small.durability_max, 0.0001, "a fresh piece is whole")
	check(small.durability_max <= cfg.hammer_hit_damage, "a small piece breaks with one full blow")
	check(big.durability_max > cfg.hammer_hit_damage, "a big lump does not")
	check(not box.breakable(tiny), "tiny bits cannot be broken further")
	var hit := box.hammer(box.strike_point(tiny.pos.x), 5.0, 0.5, 0.0, 0.0)
	check(hit.hit == tiny and hit.broken == 0 and box.pieces.has(tiny), "the hammer does nothing to a tiny bit")
	check_near(box.damage_share(tiny), 0.0, 0.0001, "and it shows no cracks")
	# Burning down weakens a piece in proportion but keeps its cracks.
	big.durability = big.durability_max * 0.5
	box.burn(0.3)
	check(big.durability_max < cfg.coal_durability_per_lump * 0.6, "burning makes it weaker")
	check_near(box.damage_share(big), 0.5, 0.001, "and keeps the cracks it had")


func test_a_weak_tap_does_not_break_a_big_lump() -> void:
	var game := _lump_game(0.55)
	var lump := _lump(game)
	check(lump != null, "a big lump lies in the bed")
	var before := lump.durability
	var swing := _swing(game, lump.pos, game.cfg.hammer_fill_seconds * 0.3)
	check(not swing.is_empty(), "a quick tap swings")
	check(swing.power < 0.15, "a short wind-up carries little power (%.2f)" % swing.power)
	check(game.firebox.pieces.has(lump), "a weak tap does not break the lump")
	check(lump.durability < before, "but chips it (%.2f of %.2f left)" % [lump.durability, before])
	check(game.last_blow.hit == lump, "the blow landed on it")
	for i in 4:
		_swing(game, lump.pos, game.cfg.hammer_fill_seconds * 0.3)
	check(game.firebox.pieces.has(lump), "five weak taps still do not break it")
	check(SmeltingView.crack_stage(game.firebox.damage_share(lump)) >= 1, "it shows cracks")
	check_eq(game.lumps_broken, 0, "nothing broken")
	game.queue_free()


func test_full_swings_break_a_big_lump() -> void:
	var game := _lump_game(0.55)
	var lump := _lump(game)
	var fuel := game.fuel
	var blows := 0
	var stages: Array[int] = []
	while game.firebox.pieces.has(lump) and blows < 10:
		_swing(game, lump.pos, game.cfg.hammer_fill_seconds + 0.05)
		blows += 1
		if game.firebox.pieces.has(lump):
			stages.append(SmeltingView.crack_stage(game.firebox.damage_share(lump)))
	var need := ceili(game.cfg.coal_durability_per_lump * 0.55 / game.cfg.hammer_hit_damage)
	check_eq(blows, need, "full blows break it after its durability runs out (%d blows)" % need)
	check(blows >= 2, "a big lump takes more than one full blow")
	check(not stages.is_empty() and stages[0] >= 2, "a full blow cracks it visibly (stage %s)" % str(stages))
	check_eq(game.lumps_broken, 1, "one lump broken")
	check(game.firebox.pieces.size() >= 6, "into smaller pieces (%d in the bed)" % game.firebox.pieces.size())
	check(game.powder_fuel > 0.0, "losing some coal as powder")
	check(game.fuel < fuel, "which is fuel lost")
	check_eq(game.hammer_swings, blows, "every blow counted")
	game.queue_free()
	# A weaker hammer needs more blows (grade only makes it harder): a 0.75 lump takes 2 full
	# blows of the stand-in (best) hammer and 3 of a grade C one.
	var counts := []
	for grade in [-1, CraftGrade.C]:
		var g := _lump_game(0.75, grade)
		var l := _lump(g)
		var n := 0
		while g.firebox.pieces.has(l) and n < 10:
			_swing(g, l.pos, g.cfg.hammer_fill_seconds + 0.05)
			n += 1
		counts.append([n, g.hammer_power])
		g.queue_free()
	check_near(counts[0][1], 1.0, 0.0001, "the stand-in hammer is neutral (power %.2f)" % counts[0][1])
	check(counts[1][1] < 1.0, "the C hammer is weaker (%.2f)" % counts[1][1])
	check(counts[1][0] > counts[0][0], "and takes more blows (%d vs %d)" % [counts[1][0], counts[0][0]])


func test_the_hammer_cannot_be_overcharged() -> void:
	var game := _lump_game(0.55)
	check(game.hammer.no_overcharge, "the coal hammer has no overcharge")
	var lump := _lump(game)
	var swing := _swing(game, lump.pos, game.cfg.hammer_fill_seconds * 6.0)
	check_near(swing.charge, 1.0, 0.0001, "holding long keeps a full wind-up")
	check_near(swing.power, 1.0, 0.0001, "and a full blow")
	check(game.last_blow.hit == lump, "it lands on the lump")
	check_near(game.last_blow.damage, game.cfg.hammer_hit_damage, 0.0001, "with a full blow's damage")
	# (The lump burns a little meanwhile, which scales its durability down but keeps the share.)
	check_near(game.firebox.damage_share(lump), game.blow_damage(1.0) / lump.durability_max, 0.02, "taken off its durability")
	check(game.blow_damage(0.5) < game.blow_damage(1.0) * 0.3, "half a wind-up does much less")
	game.queue_free()


func test_the_hammer_waits_for_an_empty_shovel_and_hits_neighbours_a_little() -> void:
	var game := _open(_kit(CraftGrade.S, &"high"))
	_fill(game)
	check(not game.start_hammer(Vector2(50, 40)), "a loaded shovel must be tipped out before the hammer")
	check(game.message.contains("shovel"), "and the player is told why")
	game.queue_free()
	var g2 := _lump_game(0.55)
	var box := g2.firebox
	var lump := _lump(g2)
	var side := box.add_piece(lump.pos + Vector2(lump.r + 6.5, 0.0), 0.3)
	var far := box.add_piece(lump.pos + Vector2(-lump.r - 20.0, 0.0), 0.3)
	for i in 30:
		box.step(1.0 / 60.0)
	_swing(g2, lump.pos, g2.cfg.hammer_fill_seconds + 0.05)
	check(g2.last_blow.hit == lump, "the blow lands on the lump")
	check_near(box.damage_share(lump), g2.blow_damage(1.0) / lump.durability_max, 0.02, "the piece under the head takes the whole blow")
	var splash := box.damage_share(side) * side.durability_max
	check(splash > 0.0 and splash < g2.blow_damage(1.0) * 0.5, "a piece touching it takes a little (%.2f)" % splash)
	check_near(box.damage_share(far), 0.0, 0.0001, "coal further off takes nothing")
	g2.queue_free()


func test_the_coal_hammer_is_deterministic_for_a_seed() -> void:
	var runs := []
	for k in 2:
		var game := _lump_game(0.6, -1, 21)
		var lump := _lump(game)
		_swing(game, lump.pos, 0.2)
		_swing(game, lump.pos + Vector2(2, 0), 0.55)
		_swing(game, lump.pos, 0.55)
		var desc := []
		for p in game.firebox.pieces:
			desc.append([p.pos, p.fuel, p.durability])
		runs.append([desc, game.lumps_broken, game.powder_fuel, game.firebox.dust_grains()])
		game.queue_free()
	check_eq(str(runs[0]), str(runs[1]), "the same seed and the same swings give exactly the same bed")
	var a := _play(_kit(CraftGrade.C, &"low", {"seed": 4, "charge_billets": 6}), SmeltingBots.perfect)
	var b := _play(_kit(CraftGrade.C, &"low", {"seed": 4, "charge_billets": 6}), SmeltingBots.perfect)
	check_eq(a.verdict.score, b.verdict.score, "a scripted bulk melt (with hammering) scores the same every time")
	check_eq(a.swings, b.swings, "with the same blows")


func test_bots_break_lumps_that_stop_the_brush() -> void:
	var game := _open(_kit(CraftGrade.S, &"high", {"charge_billets": 6}))
	CraftBench.play(game, SmeltingBots.perfect)
	check(game.hammer_swings > 0, "the perfect player swings the hammer in a bulk melt (%d blows)" % game.hammer_swings)
	check(game.lumps_broken > 0, "and breaks lumps (%d)" % game.lumps_broken)
	game.queue_free()


# --- R3 steady (Stalker, Dec 15): "let's make the shovel stop moving left to right in the smelt
# minigame, same for the new hammer. Be sure instructions are on screen to hold shift to switch to
# the hammer. Shovels of higher quality should be larger, scooping more coal at once." ----------

const ALL_KITS := [[CraftGrade.S, &"high"], [CraftGrade.A, &"high"], [CraftGrade.B, &"low"], [CraftGrade.C, &"low"]]


func test_no_shovel_drifts_left_or_right() -> void:
	for kit: Array in ALL_KITS:
		for loaded in [false, true]:
			var game := _open(_kit(kit[0], kit[1]))
			var sh := game.shovel
			var label := "%s shovel, %s" % [CraftGrade.letter(kit[0]), "loaded" if loaded else "empty"]
			if loaded:
				_fill(game)
			# Carried to the bed and held there: it comes to the mouse without swinging past it.
			# Loaded, at the scripted players' calm pace; empty, the mouse jumps there at once.
			var hold := _above_bed(game, 50.0)
			_carry_to(game, [_above_pile(game)])
			var past := 0.0
			var s: Dictionary = game.get_meta(&"carry", {})
			if not loaded:
				game.move_shovel(hold)
			for i in 240:
				if loaded:
					SmeltingBots._carry(game, s, hold, 1.0 / 60.0, game.cfg.bot_carry_speed, game.cfg.bot_carry_accel)
				game.advance(1.0 / 60.0)
				past = maxf(past, sh.pos.x - hold.x)
			check(past <= 0.01, "it never swings past where the mouse is (%s, %.3f units)" % [label, past])
			check_near(sh.pos.x, hold.x, 0.05, "and arrives where the mouse holds it (%s)" % label)
			# Held still for three seconds: not a hair left or right.
			var x0 := sh.pos.x
			var drift := 0.0
			for i in 180:
				game.advance(1.0 / 60.0)
				drift = maxf(drift, absf(sh.pos.x - x0))
			check(drift <= 0.01, "held still it stays put (%s, moved %.3f)" % [label, drift])
			# Moved only up and down: it moves only up and down.
			for y: float in [hold.y - 12.0, hold.y + 6.0, hold.y]:
				game.move_shovel(Vector2(hold.x, y))
				for i in 40:
					game.advance(1.0 / 60.0)
					drift = maxf(drift, absf(sh.pos.x - x0))
			check(drift <= 0.01, "moved up and down it does not move sideways (%s, %.3f)" % [label, drift])
			if loaded:
				check_eq(game.spilled_on_floor + game.spilled_into_bed, 0, "and spills nothing (%s)" % label)
			game.queue_free()


func test_a_better_shovel_is_bigger_and_carries_more() -> void:
	var stage := Control.new()
	stage.size = Vector2(1920, 980)
	add_child(stage)
	var sizes := []
	var lengths := []
	var heels := []
	var drawn := []
	var carried := []
	var counts := []
	for kit: Array in ALL_KITS:
		var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"seed": 7, "kit_grade": kit[0], "station_tier": kit[1]})
		var game := CraftBench.open(DEF.scene, ctx, stage) as SmeltingMinigame
		game._view.size = stage.size
		var sh := game.shovel
		var label := CraftGrade.letter(kit[0])
		sizes.append(game.shovel_size)
		lengths.append(sh.blade_length)
		heels.append(sh.heel_height)
		drawn.append(game._view.shovel_blade_px())
		# The physics blade is the drawn one: its floor runs heel to tip over blade_length.
		var prof := sh._profile()
		check_near(prof[3].x - prof[0].x, sh.blade_length, 0.001, "the physics blade is as long as the drawn one (%s)" % label)
		check_near(prof[0].y, sh.heel_height, 0.001, "and its heel as high (%s)" % label)
		check_near(game._view.shovel_blade_px(), sh.blade_length * game._view.box_scale(), 0.001, "the painting is drawn at the blade's size (%s)" % label)
		_fill(game)
		check_near(game.shovel_fuel(), game.shovel_capacity, 0.08, "the %s shovel fills to what it carries (%.2f of %.2f)" % [label, game.shovel_fuel(), game.shovel_capacity])
		carried.append(game.shovel_fuel())
		counts.append(sh.load_count())
		game.queue_free()
	for i in range(1, ALL_KITS.size()):
		var a := CraftGrade.letter(ALL_KITS[i - 1][0])
		var b := CraftGrade.letter(ALL_KITS[i][0])
		check(sizes[i] < sizes[i - 1], "an %s shovel is bigger than a %s one (%.2f vs %.2f)" % [a, b, sizes[i - 1], sizes[i]])
		check(lengths[i] < lengths[i - 1] and heels[i] < heels[i - 1], "with a longer blade and a higher heel (%s vs %s)" % [a, b])
		check(drawn[i] < drawn[i - 1], "and it is drawn bigger (%s %.0f px vs %s %.0f px)" % [a, drawn[i - 1], b, drawn[i]])
		check(carried[i] < carried[i - 1], "and it carries more coal at once (%s %.2f vs %s %.2f)" % [a, carried[i - 1], b, carried[i]])
	check(drawn[0] - drawn[3] > 20.0, "the S and C shovels are clearly different sizes on screen (%.0f vs %.0f px)" % [drawn[0], drawn[3]])
	check(counts[3] >= 2, "a C shovel is still a useful shovel (%d pieces, %.2f lumps)" % [counts[3], carried[3]])
	stage.queue_free()


func test_the_coal_hammer_comes_down_where_it_is_aimed() -> void:
	var game := _open(_kit(CraftGrade.C, &"low"))
	var view: SmeltingView = game._view
	var box := game.firebox
	var lump := box.add_piece(Vector2(37.0, 8.0), 0.55)
	for i in 60:
		box.step(1.0 / 60.0)
	game.set_hammer_in_hand(true)
	check(game.start_hammer(Vector2(60.0, 20.0)), "the hammer is taken up and wound")
	game.aim_hammer(Vector2(lump.pos.x, 20.0))
	var opts := view.hammer_draw_opts()
	check(opts.get("straight", false), "the coal hammer is drawn straight up and down, not on an arc")
	var length := game.cfg.hammer_length
	var aim := game.hammer_aim.x
	var worst := 0.0
	var hits := game.hammer_swings
	var shook := false
	for i in 60:
		game.advance(1.0 / 60.0)
		var strike := game.hammer_point()
		var face := CraftHammerView.face_point_for(strike, CraftHammerView.pose_for(game.hammer), length, view.hammer_draw_opts())
		worst = maxf(worst, absf(face.x - aim))
		shook = shook or game.hammer.shake_offset() != Vector2.ZERO
	check(not shook, "it never shakes, however long it is held")
	check(worst <= 0.0001, "winding up, the head stays right over the aim (off by %.4f)" % worst)
	var released := game.release_hammer()
	check_near(float(released.get("x", -1.0)), aim, 0.0001, "let go, it is aimed where the mouse is")
	# The mouse moving on after the release does not drag the blow sideways.
	game.aim_hammer(Vector2(80.0, 20.0))
	var top := INF
	for i in 30:
		var strike := game.hammer_point()
		var face := CraftHammerView.face_point_for(strike, CraftHammerView.pose_for(game.hammer), length, view.hammer_draw_opts())
		if game.hammer.swinging:
			worst = maxf(worst, absf(face.x - aim))
			top = minf(top, face.y)
		game.advance(1.0 / 60.0)
	check(worst <= 0.0001, "and it comes straight down onto it (off by %.4f)" % worst)
	check(top < box.strike_point(aim).y - 1.0, "from above (it was raised)")
	check_eq(game.hammer_swings, hits + 1, "the blow landed")
	check(lump.durability < lump.durability_max, "on the lump that was aimed at")
	# The shared arc (pressing, assembly) is untouched.
	check(absf(CraftHammerView.face_point_for(Vector2.ZERO, 0.8, 100.0).x) > 10.0, "pressing and assembly keep the arc over the shoulder")
	game.queue_free()


func test_the_hammer_hint_is_always_on_screen() -> void:
	SmeltingView.furnace_art_enabled = true
	for stage_size: Vector2 in [Vector2(1920, 980), Vector2(1280, 640)]:
		var stage := Control.new()
		stage.size = stage_size
		add_child(stage)
		var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"seed": 7, "kit_grade": CraftGrade.C, "station_tier": &"low"})
		var game := CraftBench.open(DEF.scene, ctx, stage) as SmeltingMinigame
		var view: SmeltingView = game._view
		view.size = stage.size
		view._place_art()
		var label := "%dx%d" % [stage_size.x, stage_size.y]
		var hints := [view.bed_hint()]
		check(view.bed_hint().begins_with("Hold Shift: hammer"), "the line under the furnace reads Hold Shift: hammer (%s)" % label)
		var r := view.bed_hint_rect()
		check(Rect2(Vector2.ZERO, view.size).encloses(r), "it is inside the screen (%s, %s)" % [label, str(r)])
		check(not r.intersects(view.firebox_rect()) and not r.intersects(view.panel_rect()), "clear of the fire bed and the panel (%s)" % label)
		check(not r.intersects(Rect2(view.coal_rect().position.x, r.position.y, view.coal_rect().size.x + 1.0, r.size.y)) or r.position.x > view.coal_rect().end.x - 1.0, "and beside the coal pile's label (%s)" % label)
		_fill(game)
		hints.append(view.bed_hint())
		game.tip()
		for i in 90:
			game.advance(1.0 / 60.0)
		game.set_hammer_in_hand(true)
		hints.append(view.bed_hint())
		game.start_hammer(Vector2(50.0, 20.0))
		hints.append(view.bed_hint())
		for h: String in hints:
			check(h.contains("Shift") and h.contains("hammer"), "every state names Shift and the hammer (%s: %s)" % [label, h])
		check(game.guide_lines().any(func(l: String) -> bool: return l.contains("Hold Shift")), "the Guide says it too")
		check(DEF.guide_text.contains("hold Shift for the coal hammer"), "and so does the Guide page")
		stage.queue_free()
