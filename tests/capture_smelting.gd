extends Control
## Plays the smelting minigame with the perfect scripted player for a while and saves a
## screenshot. Needs a display (on Linux CI: xvfb-run). Usage:
##   godot --path . res://tests/capture_smelting.tscn -- --out=/tmp/smelt.png [--kit=c --tier=low --seconds=12 --pose=shovel|brush]

func _ready() -> void:
	var out := "user://smelting.png"
	var kit := CraftGrade.C
	var tier := &"low"
	var seconds := 12.0
	var pose := "shovel"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--kit="):
			kit = maxi(CraftGrade.from_letter(arg.trim_prefix("--kit=")), CraftGrade.C)
		elif arg.begins_with("--tier="):
			tier = StringName(arg.trim_prefix("--tier="))
		elif arg.begins_with("--pose="):
			pose = arg.trim_prefix("--pose=")
		elif arg.begins_with("--seconds="):
			seconds = arg.trim_prefix("--seconds=").to_float()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.offset_top = 100  # room for the step bar in the real crafting screen
	add_child(stage)
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"kit_grade": kit, "station_tier": tier, "seed": 7})
	var game := CraftBench.open(CraftMinigames.find(&"smelt").scene, ctx, stage) as SmeltingMinigame
	while game.running and game.elapsed() < seconds:
		SmeltingBots.perfect(game, 1.0 / 60.0)
		game.advance(1.0 / 60.0)
	game.stop_brush()
	# Some ash on the floor and a few falling, so the bed shows what it does.
	game.firebox.lay_ash(36)
	game.firebox.burn(0.1)
	var view: SmeltingView = game._view
	if pose == "brush":
		var y := game.firebox.height - 3.0
		game.start_brush(Vector2(16, y))
		for i in 14:
			game.move_brush(Vector2(16.0 + i * 0.6, y))
			game.advance(1.0 / 60.0)
		view.pointer = view.to_screen(game.brush_anchor)
	else:
		game.start_scooping()
		for i in 12:
			game.advance(1.0 / 60.0)
		game.stop_scooping()
		view.pointer = view.to_screen(Vector2(38, -6))
	view.hover = view.hit(view.pointer)
	view.queue_redraw()
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("Saved ", out)
	get_tree().quit()
