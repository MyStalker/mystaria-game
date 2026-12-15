extends Control
## Plays the alloying minigame with the perfect scripted player up to a moment and saves a
## screenshot. Needs a display (on Linux CI: xvfb-run). Usage:
##   godot --path . res://tests/capture_alloying.tscn -- --out=/tmp/alloy.png [--alloy=boughsteel|adamantite --pose=pour|stir|mixed|bench|book --size=WxH]
## Poses: pour (scooping coal into cup 2), bench (the three containers: iron ore and coal measured
## in the two cups, cup 1 part-way tipped into the mixing bin), book (the recipe book open over
## the bench), stir (mid-stir, the default), mixed (fully mixed).
## --size sets the window (default: the project's); the stage is the logical viewport below a
## 100 px step bar, as in the crafting screen.

func _ready() -> void:
	var out := "user://alloying.png"
	var alloy := "boughsteel"
	var pose := "stir"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--alloy="):
			alloy = arg.trim_prefix("--alloy=")
		elif arg.begins_with("--pose="):
			pose = arg.trim_prefix("--pose=")
		elif arg.begins_with("--size="):
			var parts := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(int(parts[0]), int(parts[1]))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.offset_top = 100  # room for the step bar in the real crafting screen
	add_child(stage)
	await get_tree().process_frame
	await get_tree().process_frame
	var recipe := &"adamantite_billets" if alloy == "adamantite" else &"boughsteel_billets"
	var ctx := CraftBench.context(recipe, &"alloy", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var game := CraftBench.open(CraftMinigames.find(&"alloy").scene, ctx, stage) as AlloyingMinigame
	if pose == "bench" or pose == "book":
		_stage_bench(game)
		if pose == "book":
			game.open_book()
	else:
		var stop := func(g: AlloyingMinigame) -> bool:
			match pose:
				"pour":
					return g.pouring == 1 and g.cup_cells[1] > g.target_cells(1) * 0.5
				"mixed":
					return g.stir_distance > 0.0 and g.evenness_now >= g.evenness_full
				_:
					return g.stirring and g.evenness_now > 0.55
		while game.running and not stop.call(game):
			AlloyingBots.perfect(game, 1.0 / 60.0)
			game.advance(1.0 / 60.0)
	game.queue_redraw()
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("Saved ", out, " at ", get_viewport().get_visible_rect().size)
	get_tree().quit()


## Both cups measured, cup 1 part-way tipped into the mixing bin.
func _stage_bench(game: AlloyingMinigame) -> void:
	game.start_pour(0, 0)
	while game.cup_cells[0] < game.target_cells(0) and game.pouring >= 0:
		game.advance(1.0 / 60.0)
	game.stop_pour()
	game.start_pour(1, 1)
	while game.cup_cells[1] < game.target_cells(1) and game.pouring >= 0:
		game.advance(1.0 / 60.0)
	game.stop_pour()
	game.start_tip(0)
	while game.cup_cells[0] > game.target_cells(0) * 0.45:
		game.advance(1.0 / 60.0)
