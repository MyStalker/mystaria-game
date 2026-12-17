extends Control
## Plays the casting minigame with the perfect scripted player for a while and saves a
## screenshot. Needs a display (on Linux CI: xvfb-run). Usage:
##   godot --path . res://tests/capture_casting.tscn -- --out=/tmp/cast.png [--kit=c --tier=low --seconds=4 --recipe=boughsteel_pickaxe --mould=billet --moulds=1]
## Extra (art review): --until-left=0.2 stops once the crucible holds that share of its charge;
## --aim-offset=0,-60 and --fixed-flow=0.9 make the scripted player miss or splash; --heat=0.2
## shows the metal at that share of its pour heat (cooling fill); --release=2 lets the released
## castings cool that many seconds after a finished pour (use a long --seconds); --inspect holds
## Shift; --offset-seconds=3 drops the aim offset after that long (the spill then cools). Window size: put --resolution 960x540 before --path.

func _ready() -> void:
	var out := "user://casting.png"
	var kit := CraftGrade.C
	var tier := &"low"
	var seconds := 4.0
	var mould := ""
	var count := 1
	var recipe := &"boughsteel_billets"
	var until_left := -1.0
	var aim_offset := Vector2.ZERO
	var fixed_flow := -1.0
	var heat_share := -1.0
	var release := -1.0
	var inspect := false
	var offset_seconds := INF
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
		elif arg.begins_with("--until-left="):
			until_left = arg.trim_prefix("--until-left=").to_float()
		elif arg.begins_with("--aim-offset="):
			var xy := arg.trim_prefix("--aim-offset=").split(",")
			aim_offset = Vector2(xy[0].to_float(), xy[1].to_float())
		elif arg.begins_with("--fixed-flow="):
			fixed_flow = arg.trim_prefix("--fixed-flow=").to_float()
		elif arg.begins_with("--heat="):
			heat_share = arg.trim_prefix("--heat=").to_float()
		elif arg.begins_with("--release="):
			release = arg.trim_prefix("--release=").to_float()
		elif arg.begins_with("--offset-seconds="):
			offset_seconds = arg.trim_prefix("--offset-seconds=").to_float()
		elif arg == "--inspect":
			inspect = true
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
	game.manual_ticking = true
	var bot := CastingBots.Perfect.new()
	bot.aim_offset = aim_offset
	bot.fixed_flow = fixed_flow
	while game.running and game.elapsed() < seconds:
		if until_left >= 0.0 and game.metal_left <= game.metal_start * until_left:
			break
		if game.elapsed() >= offset_seconds:
			bot.aim_offset = Vector2.ZERO
		bot.play(game, 1.0 / 60.0)
		game.advance(1.0 / 60.0)
	if heat_share >= 0.0:
		game.heat = lerpf(game.heat_min, game.heat_max, heat_share)
	if release >= 0.0 and game.released:
		game.advance_release(release)
	if inspect:
		game.set_inspecting(true)
	print("Capture: running=%s released=%s fills=%s left=%.2f heat=%d level=%s pose=%s" % [game.running, game.released,
			[game.mould_fill(0), game.mould_fill(game.mould_count() - 1)], game.metal_left / game.metal_start, roundi(game.heat), game.crucible_level(), game.crucible_pose()])
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("Saved ", out)
	get_tree().quit()
