extends Control
## Plays the quenching minigame with the perfect scripted player for a while and saves a
## screenshot. Needs a display (on Linux CI: xvfb-run). Usage:
##   godot --path . res://tests/capture_quenching.tscn -- --out=/tmp/quench.png [--kit=c --tier=low --seconds=6 --slide --steady]
## --slide shows the buckets sliding with nothing held; --steady shows Shift held;
## --inspect lets go of the head first and shows Shift held with empty tongs (the parts show);
## --size=WxH sets the window (1920x1080 is native). --dipped stops at the first moment the held
## head is at least a third under the liquid (the painted tank front must cover it at that depth).

func _ready() -> void:
	var out := "user://quenching.png"
	var kit := CraftGrade.S
	var tier := &"high"
	var seconds := 6.0
	var slide := false
	var steady := false
	var dipped := false
	var inspect := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--kit="):
			kit = maxi(CraftGrade.from_letter(arg.trim_prefix("--kit=")), CraftGrade.C)
		elif arg.begins_with("--tier="):
			tier = StringName(arg.trim_prefix("--tier="))
		elif arg.begins_with("--seconds="):
			seconds = arg.trim_prefix("--seconds=").to_float()
		elif arg == "--slide":
			slide = true
		elif arg == "--steady":
			steady = true
		elif arg == "--dipped":
			dipped = true
		elif arg == "--inspect":
			inspect = true
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.offset_top = 100  # room for the step bar in the real crafting screen
	add_child(stage)
	var ctx := CraftBench.context(&"boughsteel_pickaxe", &"quench", {"kit_grade": kit, "station_tier": tier, "seed": 7})
	var game := CraftBench.open(CraftMinigames.find(&"quench").scene, ctx, stage) as QuenchingMinigame
	var bot := QuenchingBots.Perfect.new()
	if slide:
		# Nothing held: slam the buckets left and back so the liquid sloshes and spills.
		game.set_scroll(-1)
		while game.elapsed() < seconds:
			if game.elapsed() > seconds * 0.6:
				game.set_scroll(1)
			game.advance(1.0 / 60.0)
	else:
		while game.running and game.elapsed() < seconds:
			bot.play(game, 1.0 / 60.0)
			game.advance(1.0 / 60.0)
			if dipped and game.hold == QuenchingMinigame.Hold.HELD and game.submerged_count() * 3 >= game.block_count():
				print("dipped at %.2f s: %d of %d parts under" % [game.elapsed(), game.submerged_count(), game.block_count()])
				break
	if steady:
		game.set_steady(true)
	if inspect:
		game.release()
		for i in 90:
			game.advance(1.0 / 60.0)
		game.set_inspecting(true)
	game.mouse_world = game.block_world(0) if game.hold != QuenchingMinigame.Hold.HELD else Vector2(-1000, -1000)
	game.queue_redraw()
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("Saved ", out)
	get_tree().quit()
