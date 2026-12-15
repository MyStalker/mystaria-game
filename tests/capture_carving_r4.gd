extends Node
## R4 screenshots of the carving minigame (Stalker's notes after the full demo: Q / E are the only
## turning, a tool bar with labelled, numbered buttons, up to 99 tools). Needs a display; on Linux
## use xvfb-run.
##   godot --path . res://tests/capture_carving_r4.tscn -- --out=/tmp/carve --size=1920x1080
## Writes <out>_bar.png (fresh log, saw in hand, the tool bar under the bench),
## <out>_chisel.png (2 pressed: chisel in hand, turned with E), <out>_broken.png (the saw in hand
## broken: its button says so, one spare short), <out>_99.png (99 of each tool brought along),
## <out>_small.png (the 1280 x 620 minimum stage) and <out>_review.png (the review, turned with E).

const DEF := preload("res://features/crafting/minigames/carving/minigame.tres")


func _ready() -> void:
	var out := "user://carving_r4"
	var win := Vector2i(1920, 1080)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var p := arg.trim_prefix("--size=").split("x")
			win = Vector2i(p[0].to_int(), p[1].to_int())
	get_window().size = win
	await _frames(2)

	var game := _open()
	var cuts := CarvingBots.saw_cuts(game.block, game.saw_half_width() + game.cfg.bot_saw_margin_cells)
	var first: Dictionary = cuts[2]
	game.set_pose(first.from + (first.to - first.from).normalized() * 3.0, (first.to - first.from).angle())
	await _frames(3)
	_shot(out + "_bar.png")

	_key(game, KEY_2, true)
	_key(game, KEY_2, false)
	var cy := game.block.centre_y()
	game.set_pose(Vector2(70.0, cy - game.block.half_at(70.0) - 3.0), deg_to_rad(60.0))
	_key(game, KEY_E, true)
	for i in 30:
		game.advance(1.0 / 60.0)
	_key(game, KEY_E, false)
	await _frames(3)
	_shot(out + "_chisel.png")

	_key(game, KEY_1, true)
	var ctx := game.context
	ctx.charge_wear(CarvingMinigame.SAW, ctx.tool_condition(CarvingMinigame.SAW).max / ctx.tool_wear_factor(CarvingMinigame.SAW) + 1.0)
	await _frames(3)
	_shot(out + "_broken.png")
	game.queue_free()

	var s := CraftSession.standalone({"kit_grade": CraftGrade.C, "station_tier": &"low"})
	for id in [&"boughsteel_carving_saw", &"boughsteel_carving_chisel", &"boughsteel_file"]:
		for st in CraftItems.stacks(s.workshop.rack, id):
			CraftItems.remove(s.workshop.rack, id, st.qty, st.grade)
		CraftItems.add(s.workshop.rack, id, 99, CraftGrade.C)
	var many := _open(CraftBench.context(&"trufula_haft", &"carve", {"session": s, "seed": 7}))
	many.select_tool(CarvingMinigame.FILE)
	many.set_pose(Vector2(60.0, cy - many.block.half_at(60.0) - 2.0), 0.0)
	await _frames(3)
	_shot(out + "_99.png")
	many.queue_free()

	get_window().size = Vector2i(1280, 620)
	await _frames(3)
	var small := _open()
	await _frames(3)
	_shot(out + "_small.png")
	small.queue_free()
	get_window().size = win
	await _frames(3)

	var done := _open()
	var player := CarvingBots.perfect()
	for i in 60 * 400:
		if not done.running or done.reviewing:
			break
		player.call(done, 1.0 / 60.0)
		done.advance(1.0 / 60.0)
	_key(done, KEY_E, true)
	for i in 25:
		done.advance(1.0 / 60.0)
	_key(done, KEY_E, false)
	await _frames(3)
	_shot(out + "_review.png")
	get_tree().quit()


func _open(ctx: CraftMinigameContext = null) -> CarvingMinigame:
	if ctx == null:
		ctx = CraftBench.context(&"trufula_haft", &"carve", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var game := CraftBench.open(DEF.scene, ctx, self) as CarvingMinigame
	game.size = get_viewport().get_visible_rect().size
	return game


func _key(game: CarvingMinigame, key: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = pressed
	game._unhandled_input(ev)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved ", path)
