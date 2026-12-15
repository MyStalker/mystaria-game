extends Control
## Plays the smelting minigame with the perfect scripted player for a while and saves a
## screenshot. Needs a display (on Linux CI: xvfb-run). Usage:
##   godot --path . res://tests/capture_smelting.tscn -- --out=/tmp/smelt.png [--kit=c --tier=low
##       --seconds=12 --pose=shovel|brush|brush_left|none --size=1920x1080 --stage=WxH
##       --state=normal|cold|uneven|hot|cooling|pump|done --reduced --full]
## States only stage what the furnace looks like (they move coal or hold the heat the way play
## could); the art and effects read the simulation either way. --stage gives the minigame a
## smaller stage (a smaller viewport); --full fills the shovel; --reduced turns on reduced effects
## for this run only (the settings file is not touched).

func _ready() -> void:
	var out := "user://smelting.png"
	var kit := CraftGrade.C
	var tier := &"low"
	var seconds := 12.0
	var pose := "shovel"
	var state := "normal"
	var stage_size := Vector2.ZERO
	var full := false
	AccessibilitySettings.persist = false
	AccessibilitySettings.reset()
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
		elif arg.begins_with("--state="):
			state = arg.trim_prefix("--state=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
		elif arg.begins_with("--stage="):
			var p := arg.trim_prefix("--stage=").split("x")
			stage_size = Vector2(p[0].to_int(), p[1].to_int())
		elif arg == "--reduced":
			AccessibilitySettings.set_reduced_effects(true)
		elif arg == "--full":
			full = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Control.new()
	if stage_size == Vector2.ZERO:
		stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.offset_top = 100  # room for the step bar in the real crafting screen
	else:
		stage.position = Vector2(40, 100)
		stage.size = stage_size
	add_child(stage)
	var ctx := CraftBench.context(&"boughsteel_billets", &"smelt", {"kit_grade": kit, "station_tier": tier, "seed": 7})
	var game := CraftBench.open(CraftMinigames.find(&"smelt").scene, ctx, stage) as SmeltingMinigame
	var view: SmeltingView = game._view
	if stage_size != Vector2.ZERO:
		game.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		game.size = stage_size
		view.size = stage_size
	var dt := 1.0 / 60.0
	while game.running and game.elapsed() < seconds:
		SmeltingBots.perfect(game, dt)
		game.advance(dt)
	game.stop_brush()
	# Some ash on the floor and a few falling, so the bed shows what it does.
	game.firebox.lay_ash(36)
	game.firebox.burn(0.1)
	match state:
		"cold":
			_settle(game, 1.5, game.cfg.display_min_temperature - 150.0)
		"hot":
			_settle(game, 0.8, game.band_max + 40.0)
		"uneven":
			for p in game.firebox.pieces:
				p.pos.x = minf(p.pos.x, 30.0)
				p.prev = p.pos
			_settle(game, 1.2, game.temperature)
		"cooling":
			# No pumps: the heat leaks away and the fire sinks.
			for i in 60 * 6:
				if not game.running:
					break
				game.advance(dt)
		"pump":
			_settle(game, 0.6, game.temperature)
			game.pump()
			for i in 9:
				game.advance(dt)
		"done":
			while game.running and game.elapsed() < 120.0:
				SmeltingBots.perfect(game, dt)
				game.advance(dt)
		_:
			_settle(game, 0.4, game.temperature)
	if pose == "brush" or pose == "brush_left":
		var left := pose == "brush_left"
		var y := game.firebox.height - 3.0
		var x0 := 84.0 if left else 16.0
		game.start_brush(Vector2(x0, y))
		for i in 14:
			game.move_brush(Vector2(x0 + (-i if left else i) * 0.6, y))
			game.advance(dt)
		view.pointer = view.to_screen(game.brush_anchor)
	elif pose == "shovel":
		game.start_scooping()
		for i in (60 if full else 12):
			game.advance(dt)
		game.stop_scooping()
		view.pointer = view.to_screen(Vector2(38, -6))
	view.hover = view.hit(view.pointer) if pose != "none" else &""
	view.queue_redraw()
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("Saved ", out)
	get_tree().quit()


## Lets the fire run a moment with the heat held at `temp` and no play, so the effects settle on
## the staged state.
func _settle(game: SmeltingMinigame, seconds: float, temp: float) -> void:
	var t := 0.0
	while t < seconds and game.running:
		game.temperature = temp
		game.advance(1.0 / 60.0)
		t += 1.0 / 60.0
	game.temperature = temp
