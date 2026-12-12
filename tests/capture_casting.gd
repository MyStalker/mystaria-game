extends Control
## Plays the casting minigame with the perfect scripted player for a while and saves a
## screenshot. Needs a display (on Linux CI: xvfb-run). Usage:
##   godot --path . res://tests/capture_casting.tscn -- --out=/tmp/cast.png [--kit=c --tier=low --seconds=4 --recipe=boughsteel_pickaxe --mould=billet --moulds=1]

func _ready() -> void:
	var out := "user://casting.png"
	var kit := CraftGrade.C
	var tier := &"low"
	var seconds := 4.0
	var mould := ""
	var count := 1
	var recipe := &"boughsteel_billets"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--kit="):
			kit = maxi(CraftGrade.from_letter(arg.trim_prefix("--kit=")), CraftGrade.C)
		elif arg.begins_with("--tier="):
			tier = StringName(arg.trim_prefix("--tier="))
		elif arg.begins_with("--seconds="):
			seconds = arg.trim_prefix("--seconds=").to_float()
		elif arg.begins_with("--mould="):
			mould = arg.trim_prefix("--mould=")
		elif arg.begins_with("--recipe="):
			recipe = StringName(arg.trim_prefix("--recipe="))
		elif arg.begins_with("--moulds="):
			count = arg.trim_prefix("--moulds=").to_int()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.offset_top = 100  # room for the step bar in the real crafting screen
	add_child(stage)
	var ctx := CraftBench.context(recipe, &"cast", {"kit_grade": kit, "station_tier": tier, "seed": 7})
	if mould != "":
		ctx.step = ctx.step.duplicate()
		ctx.step.params = {"mould": mould, "moulds": count}
	var game := CraftBench.open(CraftMinigames.find(&"cast").scene, ctx, stage) as CastingMinigame
	var bot := CastingBots.Perfect.new()
	while game.running and game.elapsed() < seconds:
		bot.play(game, 1.0 / 60.0)
		game.advance(1.0 / 60.0)
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("Saved ", out)
	get_tree().quit()
