extends Node
## R3 screenshots of the carving minigame (Stalker's whittling notes). Needs a display; on Linux
## use xvfb-run.
##   godot --path . res://tests/capture_carving_r3.tscn -- --out=/tmp/carve --size=1920x1080
## Writes <out>_log.png (the fresh log, saw lined up), <out>_focus.png (part-way sawn, Shift held:
## waste see-through, the shape's blocks showing), <out>_turned.png (side face done, turned to the
## top face), <out>_review.png (finished piece on the turntable beside the target) and
## <out>_review_rough.png (a careless carve: the top face sawn wide and mostly unfiled, waste hanging off).

const DEF := preload("res://features/crafting/minigames/carving/minigame.tres")


func _ready() -> void:
	var out := "user://carving_r3"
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
	_shot(out + "_log.png")

	var player := CarvingBots.perfect()
	_play_until(game, player, func(g: CarvingMinigame) -> bool: return g.fell_cells > 300 and g.engaged and g.kerf_length > 6.0)
	game.set_focus_held(true)
	await _frames(3)
	_shot(out + "_focus.png")
	game.set_focus_held(false)

	_play_until(game, player, func(g: CarvingMinigame) -> bool: return g.face == CarvingMinigame.FACE_TOP)
	var cy := game.block.centre_y()
	game.set_pose(Vector2(30.0, cy - game.block.half_at(30.0) - 4.0), 0.0)
	await _frames(3)
	_shot(out + "_turned.png")

	_play_until(game, player, func(g: CarvingMinigame) -> bool: return g.reviewing)
	game.review_angle = deg_to_rad(35.0)
	await _frames(3)
	_shot(out + "_review.png")
	game.queue_free()

	# A careless carve: the top face sawn wide and only a third of it filed.
	var rough := _open()
	var sloppy := CarvingBots._runner(func(g: CarvingMinigame) -> Array:
		var ops: Array = []
		for f in 2:
			ops.append_array(CarvingBots._saw_ops(g, g.cfg.bot_saw_margin_cells + 1.5 * f, f))
			var files := CarvingBots._file_ops(g, f)
			for k in files.size():
				if f == 0 or k % 3 == 0:
					ops.append(files[k])
		ops.append({"kind": "finish"})
		return ops)
	_play_until(rough, sloppy, func(g: CarvingMinigame) -> bool: return g.reviewing)
	rough.review_angle = deg_to_rad(-30.0)
	await _frames(3)
	_shot(out + "_review_rough.png")
	get_tree().quit()


func _open() -> CarvingMinigame:
	var ctx := CraftBench.context(&"trufula_haft", &"carve", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var game := CraftBench.open(DEF.scene, ctx, self) as CarvingMinigame
	game.size = get_viewport().get_visible_rect().size
	return game


func _play_until(game: CarvingMinigame, player: Callable, done: Callable) -> void:
	for i in 60 * 400:
		if not game.running or done.call(game):
			return
		player.call(game, 1.0 / 60.0)
		if done.call(game):
			return
		game.advance(1.0 / 60.0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved ", path)
