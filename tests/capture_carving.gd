extends Node
## Screenshots of the carving minigame. Needs a display; on Linux use xvfb-run.
##   godot --path . res://tests/capture_carving.tscn -- --out=/tmp/carving
##   add --size=1280x720 for another window size (default 1600x900)
## Writes <out>_start.png (fresh blank, saw lined up with its cut line), <out>_saw.png (part-way
## through sawing, a lump falling), <out>_top.png (the same moment with the work turned to its top
## face), <out>_chisel.png (chisel aimed with the hammer charging and an
## overcut warning), <out>_file.png (filing the last of the waste), <out>_broken.png (a broken saw
## and its spares in the tool tray) and <out>_done.png (finished haft, with one gouge).

const DEF := preload("res://features/crafting/minigames/carving/minigame.tres")


func _ready() -> void:
	var out := "user://carving"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var win := Vector2i(1600, 900)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			var wh := arg.trim_prefix("--size=").split("x")
			win = Vector2i(int(wh[0]), int(wh[1]))
	get_window().size = win
	await _frames(2)

	var game := _open()
	var cuts := CarvingBots.saw_cuts(game.block, game.saw_half_width() + game.cfg.bot_saw_margin_cells)
	var first: Dictionary = cuts[2]
	game.set_pose(first.from + (first.to - first.from).normalized() * 3.0, (first.to - first.from).angle())
	await _frames(3)
	_shot(out + "_start.png")

	# Part-way through the saw cuts, with the saw in a cut.
	var player := CarvingBots.perfect()
	_play_until(game, player, func(g: CarvingMinigame) -> bool: return g.fell_cells > 300 and g.engaged and g.kerf_length > 6.0)
	await _frames(3)
	_shot(out + "_saw.png")
	# The other view mid-carve: the top face up, then back to the side.
	game.turn_to(1)
	await _frames(3)
	_shot(out + "_top.png")
	game.turn_to(0)
	await _frames(2)

	# All sawing done: the chisel aimed slightly into the shape, hammer in the green.
	_play_until(game, player, func(g: CarvingMinigame) -> bool: return g.role == CarvingMinigame.FILE)
	if game.engaged:
		game.file_release()
	game.select_tool(CarvingMinigame.CHISEL)
	var cy := game.block.centre_y()
	game.set_pose(Vector2(70.0, cy - game.block.half_at(70.0) - 1.8), deg_to_rad(12.0))
	game.hold_hammer()
	_run(game, game.hammer.seconds_to(game.hammer.sweet_centre))
	await _frames(3)
	_shot(out + "_chisel.png")
	game.hammer.cancel()

	# Filing.
	_play_until(game, player, func(g: CarvingMinigame) -> bool: return g.role == CarvingMinigame.FILE and g.engaged and g.removed_by[CarvingMinigame.FILE] > 90.0)
	await _frames(3)
	_shot(out + "_file.png")

	# A broken saw: two copies worn out, one half worn, the tray shows them.
	game.file_release()
	game.select_tool(CarvingMinigame.SAW)
	var ctx := game.context
	var copies := ctx.tool_copies(CarvingMinigame.SAW)
	for c in copies:
		if c.equipped:
			ctx.workshop.wear.charge(c.item_id, c.grade, c.index, c.max)
	ctx.workshop.wear.charge(copies[1].item_id, copies[1].grade, copies[1].index, copies[1].max * 0.55)
	game.tool_broken.emit(CarvingMinigame.SAW)
	await _frames(3)
	_shot(out + "_broken.png")
	game.take_spare(CarvingMinigame.SAW)

	# Finish the filing, with one gouge filed into the shape on the way.
	_play_until(game, player, func(g: CarvingMinigame) -> bool: return g.removed_by[CarvingMinigame.FILE] > 200.0)
	if game.engaged:
		game.file_release()
	game.select_tool(CarvingMinigame.FILE)
	game.set_pose(Vector2(45.0, cy + game.block.half_at(45.0) - 0.6), 0.0)
	game.file_grab()
	for i in 50:
		game.file_stroke(1.5)
		game.advance(1.0 / 60.0)
	game.file_release()
	_play_until(game, player, func(g: CarvingMinigame) -> bool: return g.measure().waste_removed_share > 0.995)
	if game.engaged:
		game.file_release()
	game.set_pose(Vector2(60.0, -6.0), PI * 0.5)
	await _frames(3)
	_shot(out + "_done.png")
	get_tree().quit()


func _open() -> CarvingMinigame:
	var ctx := CraftBench.context(&"trufula_haft", &"carve", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var game := CraftBench.open(DEF.scene, ctx, self) as CarvingMinigame
	game.size = get_viewport().get_visible_rect().size
	return game


func _play_until(game: CarvingMinigame, player: Callable, done: Callable) -> void:
	for i in 60 * 200:
		if not game.running or done.call(game):
			return
		player.call(game, 1.0 / 60.0)
		game.advance(1.0 / 60.0)


func _run(game: CarvingMinigame, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		game.advance(1.0 / 60.0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved ", path)
