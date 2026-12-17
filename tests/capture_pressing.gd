extends Node
## Screenshots of the powder pressing and sintering minigames. Needs a display; on Linux use
## xvfb-run.
##   godot --path . res://tests/capture_pressing.tscn -- --out=/tmp/pressing
##   add --size=1920x1080 for another window size (default 1280x720)
## Writes <out>_idle.png (ore in the bin, die empty), <out>_hand.png (a lump in the paw over the
## die), <out>_crush.png (grade C hammer pulled half back over a big lump), <out>_swing.png (the
## hammer half way down its swing after a full charge), <out>_brush.png (the powder
## heaped where it was crushed, the brush screeding it), <out>_pressed.png (a press that shows
## uneven columns and a lump left), <out>_even.png (a flat compact ready to take out) and
## <out>_sinter.png (sintering: the compacts soaking in the furnace).

const PRESS := preload("res://features/crafting/minigames/pressing/minigame.tres")
const SINTER := preload("res://features/crafting/minigames/sintering/minigame.tres")


func _ready() -> void:
	var out := "user://pressing"
	var win := Vector2i(1280, 720)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var wh := arg.trim_prefix("--size=").split("x")
			win = Vector2i(int(wh[0]), int(wh[1]))
	get_window().size = win
	await _frames(2)
	var game := _open_press()
	var view: PressingView = game._view
	# Idle: the ore still in the bin, nothing in the die.
	_run(game, 0.2)
	await _frames(3)
	_shot(out + "_idle.png")
	# A lump in the paw, held over the die.
	game.pick_ore()
	view.pointer = view.to_screen(Vector2(game.tray.width * 0.3, -6.0))
	view.hover = &"die"
	await _frames(3)
	_shot(out + "_hand.png")
	game.drop_ore(game.tray.width * 0.5 / game.lumps_total)
	view.hover = &""
	# Load every lump evenly.
	var i := 1
	while not game.bin.is_empty():
		game.pick_ore()
		game.drop_ore(game.tray.width * (i + 0.5) / game.lumps_total)
		i += 1
	_run(game, 1.5)
	var big: SmeltingFirebox.Piece = game.tray.pieces[0]
	for p in game.tray.pieces:
		if p.fuel > big.fuel:
			big = p
	game.tray.strike(big.pos, game.cfg.strike_work)
	_run(game, 0.8)
	game.start_charge(big.pos)
	view.hover = &"die"
	view.pointer = view.to_screen(big.pos)
	_run(game, game.hammer.seconds_to(0.6))
	await _frames(3)
	_shot(out + "_crush.png")
	_run(game, game.hammer.fill_seconds)
	game.aim(big.pos - game.drift_offset())
	game.release_strike()
	_run(game, game.cfg.swing_seconds * 0.5)
	await _frames(3)
	_shot(out + "_swing.png")
	_run(game, 0.5)

	# Crush everything but leave one lump, then start brushing.
	var guard := 0
	while game.tray.pieces.size() > 1 and guard < 200:
		var target: SmeltingFirebox.Piece = game.tray.pieces[0]
		game.tray.strike(target.pos, game.cfg.strike_work * 2.0)
		_run(game, 0.3)
		guard += 1
	_run(game, 1.5)
	var y := game.tray.height - (game.tray.mean_grains() + 0.5) * game.tray.cfg.grain_height - game.cfg.brush_height * 0.5
	game.start_brush(Vector2(8.0, y))
	var x := 8.0
	for k in 40:
		x += 0.6
		game.move_brush(Vector2(x, y))
		game.advance(1.0 / 60.0)
	await _frames(3)
	_shot(out + "_brush.png")
	game.stop_brush()
	_run(game, 0.5)

	game.compress()
	_run(game, game.cfg.compress_seconds + 0.1)
	await _frames(3)
	_shot(out + "_pressed.png")
	game.queue_free()

	var flat := _open_press()
	for k in 60 * 90:
		if flat.press_fresh and flat.last_press.evenness >= 0.99 and not flat.pressing():
			break
		PressingBots.perfect(flat, 1.0 / 60.0)
		flat.advance(1.0 / 60.0)
	await _frames(3)
	_shot(out + "_even.png")
	flat.queue_free()

	var ctx := CraftBench.context(&"adamantite_billets", &"sinter", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var sinter := CraftBench.open(SINTER.scene, ctx, self) as SinteringMinigame
	sinter.size = get_viewport().get_visible_rect().size
	for k in 60 * 12:
		SmeltingBots.perfect(sinter, 1.0 / 60.0)
		sinter.advance(1.0 / 60.0)
	await _frames(3)
	_shot(out + "_sinter.png")
	get_tree().quit()


func _open_press() -> PressingMinigame:
	var ctx := CraftBench.context(&"adamantite_billets", &"press", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var game := CraftBench.open(PRESS.scene, ctx, self) as PressingMinigame
	game.size = get_viewport().get_visible_rect().size
	return game


func _run(game: CraftMinigame, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		game.advance(1.0 / 60.0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved ", path)
