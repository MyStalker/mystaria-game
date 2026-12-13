extends Control
## Plays the alloying minigame with the perfect scripted player up to a moment and saves a
## screenshot. Needs a display (on Linux CI: xvfb-run). Usage:
##   godot --path . res://tests/capture_alloying.tscn -- --out=/tmp/alloy.png [--alloy=boughsteel|adamantite --pose=pour|stir|mixed]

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
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.offset_top = 100  # room for the step bar in the real crafting screen
	add_child(stage)
	await get_tree().process_frame
	var recipe := &"adamantite_billets" if alloy == "adamantite" else &"boughsteel_billets"
	var ctx := CraftBench.context(recipe, &"alloy", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var game := CraftBench.open(CraftMinigames.find(&"alloy").scene, ctx, stage) as AlloyingMinigame
	var stop := func(g: AlloyingMinigame) -> bool:
		match pose:
			"pour":
				return g.pouring == 1 and g.cells_of(1) > g.target_cells(1) * 0.5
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
	print("Saved ", out)
	get_tree().quit()
