extends Control
## Plays the sintering minigame (adamantite billets) with smelting's perfect scripted player up to
## a moment and saves a screenshot. Needs a display (on Linux CI: xvfb-run). Usage:
##   godot --path . res://tests/capture_sintering.tscn -- --out=/tmp/sinter.png
##       [--state=idle|active|done|slump --size=WxH --kit=c --tier=low --no-art]
## States: idle (the compacts just put in, the furnace not yet worked: pressed and cold), active
## (half soaked: glowing, part sintered), done (a moment before the soak bar fills: sintered),
## slump (part soaked, then held above the band for most of the slump meter). --size sets the
## window (default: the project's); the stage is the logical viewport below a 100 px step bar, as
## in the crafting screen. --no-art draws the old shapes tray for comparison.

const DT := 1.0 / 60.0


func _ready() -> void:
	var out := "user://sintering.png"
	var state := "active"
	var kit := CraftGrade.C
	var tier := &"low"
	AccessibilitySettings.persist = false
	AccessibilitySettings.reset()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--state="):
			state = arg.trim_prefix("--state=")
		elif arg.begins_with("--kit="):
			kit = maxi(CraftGrade.from_letter(arg.trim_prefix("--kit=")), CraftGrade.C)
		elif arg.begins_with("--tier="):
			tier = StringName(arg.trim_prefix("--tier="))
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			get_window().size = Vector2i(p[0].to_int(), p[1].to_int())
		elif arg == "--no-art":
			SinteringArt.enabled = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.offset_top = 100  # room for the step bar in the real crafting screen
	add_child(stage)
	await get_tree().process_frame
	await get_tree().process_frame
	var ctx := CraftBench.context(&"adamantite_billets", &"sinter", {"kit_grade": kit, "station_tier": tier, "seed": 7})
	var game := CraftBench.open(CraftMinigames.find(&"sinter").scene, ctx, stage) as SinteringMinigame
	match state:
		"idle":
			for i in 30:
				game.advance(DT)
		"active":
			_play_until(game, 0.5)
		"done":
			_play_until(game, 0.97)
		"slump":
			_play_until(game, 0.4)
			var t := 0.0
			while game.running and game.burn_seconds < game.cfg.burn_seconds_to_fail * 0.8 and t < 30.0:
				game.temperature = game.band_max + 40.0
				game.advance(DT)
				t += DT
	print("sinter %s: soak %.2f, %.0f degrees, slump %.1f s, running %s" % [state, game.melt, game.temperature, game.burn_seconds, game.running])
	game.queue_redraw()
	game._view.queue_redraw()
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("Saved ", out, " at ", get_viewport().get_visible_rect().size)
	get_tree().quit()


func _play_until(game: SinteringMinigame, soak: float) -> void:
	while game.running and game.melt < soak and game.elapsed() < 180.0:
		SmeltingBots.perfect(game, DT)
		game.advance(DT)
