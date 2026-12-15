extends Node
## Screenshots of the forging minigame. Needs a display; on Linux use xvfb-run.
##   godot --path . res://tests/capture_forging.tscn -- --out=/tmp/forging
## Writes <out>_sway.png (grade C tools mid-piece: the marker on its figure 8), <out>_charge.png
## (charge bar in the sweet spot), <out>_overcharge.png (held to full: the hammer rattles),
## <out>_tongs.png
## (Space held, the tongs halfway to the fire) and <out>_strain.png (strain past its limit) and <out>_cast-start.png (a cast pick head on the anvil).

const DEF := preload("res://features/crafting/minigames/forging/minigame.tres")


func _ready() -> void:
	var out := "user://forging"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	get_window().size = Vector2i(1280, 720)
	var game := _open(CraftGrade.C, &"low")
	# Play a few seconds with the flawless scripted player, then hold the aim on a lump.
	var player := ForgingBots.perfect()
	for i in 360:
		player.call(game, 1.0 / 60.0)
		game.advance(1.0 / 60.0)
	game.release_forge()
	game.hammer.cancel()
	_run(game, 1.2)
	game.aim_at_cell(Vector2i(5, 3), Vector2i.UP, 0.3)
	_run(game, 0.4)
	await _frames(3)
	_shot(out + "_sway.png")

	game.begin_charge()
	_run(game, game.hammer.seconds_to(game.hammer.sweet_centre))
	await _frames(3)
	_shot(out + "_charge.png")
	_run(game, game.charge_seconds())
	await _frames(3)
	_shot(out + "_overcharge.png")
	game.hammer.cancel()

	game.hold_forge()
	_run(game, 0.5)
	await _frames(3)
	_shot(out + "_tongs.png")

	_run(game, 0.5 + 0.85 * game.cfg.strain_full_seconds)
	await _frames(3)
	_shot(out + "_strain.png")
	game.queue_free()

	# A pick head cast in its own mould: the forge starts from the cast shape.
	var ctx := CraftBench.context(&"boughsteel_pickaxe", &"forge", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	ctx.inputs = [{"item_id": &"boughsteel_pick_head_casting", "qty": 1, "grade": CraftGrade.B}]
	var cast := CraftBench.open(DEF.scene, ctx, self) as ForgingMinigame
	cast.size = Vector2(1280, 720)
	cast.aim_at_cell(Vector2i(6, 3), Vector2i.UP, 0.3)
	_run(cast, 0.3)
	await _frames(3)
	_shot(out + "_cast-start.png")
	get_tree().quit()


func _open(kit: int, tier: StringName) -> ForgingMinigame:
	var ctx := CraftBench.context(&"boughsteel_pickaxe", &"forge", {"kit_grade": kit, "station_tier": tier, "seed": 7})
	var game := CraftBench.open(DEF.scene, ctx, self) as ForgingMinigame
	game.size = Vector2(1280, 720)
	return game


func _run(game: ForgingMinigame, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		game.advance(1.0 / 60.0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved ", path)
