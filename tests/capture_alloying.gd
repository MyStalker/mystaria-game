extends Control
## Plays the alloying minigame with the perfect scripted player up to a moment and saves a
## screenshot. Needs a display (on Linux CI: xvfb-run). Usage:
##   godot --path . res://tests/capture_alloying.tscn -- --out=/tmp/alloy.png [--alloy=boughsteel|adamantite --pose=idle|scoop|carry|pour|stir|mixed|bench|book --grade=S|C --size=WxH --no-art]
## Poses: idle (the bench as the step opens, nothing measured), scoop (the shovel down in the coal, filling), carry (a loaded shovel held over cup 2),
## pour (that shovelful tipping into cup 2), bench (the three containers: iron ore and coal
## measured in the two cups, cup 1 part-way tipped into the mixing bin), book (the recipe book
## open over the bench), stir (mid-stir, the default), mixed (fully mixed). --grade is the kit's
## grade (default C on Low stations; S uses High stations).
## --no-art draws the old shapes (comparison).
## --size sets the window (default: the project's); the stage is the logical viewport below a
## 100 px step bar, as in the crafting screen.

const DT := 1.0 / 60.0

func _ready() -> void:
	var out := "user://alloying.png"
	var alloy := "boughsteel"
	var pose := "stir"
	var grade := CraftGrade.C
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--alloy="):
			alloy = arg.trim_prefix("--alloy=")
		elif arg.begins_with("--pose="):
			pose = arg.trim_prefix("--pose=")
		elif arg.begins_with("--grade="):
			grade = CraftGrade.S if arg.trim_prefix("--grade=") == "S" else CraftGrade.C
		elif arg.begins_with("--size="):
			var parts := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(int(parts[0]), int(parts[1]))
		elif arg == "--no-art":
			AlloyingArt.enabled = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.offset_top = 100  # room for the step bar in the real crafting screen
	add_child(stage)
	await get_tree().process_frame
	await get_tree().process_frame
	var recipe := &"adamantite_billets" if alloy == "adamantite" else &"boughsteel_billets"
	var ctx := CraftBench.context(recipe, &"alloy", {"kit_grade": grade, "station_tier": &"high" if grade == CraftGrade.S else &"low", "seed": 7})
	var game := CraftBench.open(CraftMinigames.find(&"alloy").scene, ctx, stage) as AlloyingMinigame
	if pose == "idle":
		for i in 30:
			game.advance(DT)
	elif pose == "bench" or pose == "book":
		_stage_bench(game)
		if pose == "book":
			game.open_book()
	elif pose in ["scoop", "carry", "pour"]:
		_stage_shovel(game, pose)
	else:
		var stop := func(g: AlloyingMinigame) -> bool:
			match pose:
				"mixed":
					return g.stir_distance > 0.0 and g.evenness_now >= g.evenness_full
				_:
					return g.stirring and g.evenness_now > 0.55
		while game.running and not stop.call(game):
			AlloyingBots.perfect(game, DT)
			game.advance(DT)
	game.queue_redraw()
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("Saved ", out, " at ", get_viewport().get_visible_rect().size)
	get_tree().quit()


## Both cups measured, cup 1 part-way tipped into the mixing bin.
func _stage_bench(game: AlloyingMinigame) -> void:
	_measure(game, 0, 0, game.target_cells(0))
	_measure(game, 1, 1, game.target_cells(1))
	_carry(game, AlloyingBots._supply_point(game, 0) + Vector2(0, -24))
	game.start_tip(0)
	while game.cup_cells[0] > game.target_cells(0) * 0.45:
		game.advance(DT)


## The shovel with coal: filling in its supply, held loaded over cup 2, or tipping into it.
func _stage_shovel(game: AlloyingMinigame, pose: String) -> void:
	_measure(game, 0, 0, game.target_cells(0))
	_carry(game, AlloyingBots._supply_point(game, 1))
	game.start_scooping(1)
	var want := minf(game.target_cells(1), game.shovel_capacity)
	while game.scooping and game.shovel_cells() < (want * 0.55 if pose == "scoop" else want - 0.5):
		_hold(game, AlloyingBots._supply_point(game, 1))
	if pose == "scoop":
		return
	game.stop_scooping()
	_carry(game, AlloyingBots._cup_pour_point(game, 1))
	if pose == "pour":
		game.tip()
		for i in 14:
			_hold(game, game.shovel.target)


## Measures `cells` of `kind` into `cup` a shovelful at a time (as the tests do).
func _measure(game: AlloyingMinigame, kind: int, cup: int, cells: int) -> void:
	for trip in 10:
		var still := float(cells - game.cup_cells[cup])
		if still < game.cfg.cells_per_grain * 0.5:
			return
		_carry(game, AlloyingBots._supply_point(game, kind))
		game.start_scooping(kind)
		while game.scooping and game.shovel_cells() < minf(still, game.shovel_capacity) - 0.5:
			_hold(game, AlloyingBots._supply_point(game, kind))
		game.stop_scooping()
		_carry(game, AlloyingBots._cup_pour_point(game, cup))
		game.tip()
		while game.shovel.tipping() or AlloyingBots._falling(game.shovel) > 0:
			_hold(game, game.shovel.target)


func _carry(game: AlloyingMinigame, point: Vector2) -> void:
	var sc := game.shovel.cfg
	for i in 900:
		if AlloyingBots._carry(game, AlloyingBots._state(game), point, DT, sc.bot_carry_speed, sc.bot_carry_accel):
			return
		game.advance(DT)


func _hold(game: AlloyingMinigame, point: Vector2) -> void:
	var sc := game.shovel.cfg
	AlloyingBots._carry(game, AlloyingBots._state(game), point, DT, sc.bot_carry_speed, sc.bot_carry_accel)
	game.advance(DT)
