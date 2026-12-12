extends Node
## Screenshots of the assembly minigame. Needs a display; on Linux use xvfb-run.
##   godot --path . res://tests/capture_assembly.tscn -- --out=/tmp/assembly
## Writes <out>_haft.png (pickaxe, hammer charging in the sweet spot), <out>_haft_shake.png
## (overcharged: the hammer shakes, a cocked handle) and <out>_tang.png (shovel on its tang).

const DEF := preload("res://features/crafting/minigames/assembly/minigame.tres")


func _ready() -> void:
	var out := "user://assembly"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	get_window().size = Vector2i(1280, 720)
	var game := _open(&"boughsteel_pickaxe")
	_blow(game, game.hammer.sweet_centre)
	_blow(game, game.hammer.sweet_centre)
	game.set_aim(game.handle_top())
	game.hold_hammer()
	_run(game, game.hammer.seconds_to(game.hammer.sweet_centre))
	await _frames(3)
	_shot(out + "_haft.png")
	game.hammer.cancel()
	# Leaning handle with the hammer moved over its top: the hammer tilts around the handle.
	game.tilt = 8.0
	game.set_aim(game.handle_top())
	await _frames(3)
	_shot(out + "_lean.png")
	game.tilt = 5.0
	game.split = 0.25
	game.hold_hammer()
	_run(game, game.hammer.fill_seconds * 0.97)
	await _frames(3)
	_shot(out + "_haft_shake.png")
	game.queue_free()

	game = _open(&"boughsteel_shovel")
	_blow(game, game.hammer.sweet_centre)
	_blow(game, game.hammer.sweet_centre)
	game.hold_hammer()
	_run(game, game.hammer.seconds_to(0.35))
	await _frames(3)
	_shot(out + "_tang.png")
	get_tree().quit()


func _open(recipe: StringName) -> AssemblyMinigame:
	var ctx := CraftBench.context(recipe, &"assemble", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var game := CraftBench.open(DEF.scene, ctx, self) as AssemblyMinigame
	game.size = Vector2(1280, 720)
	return game


func _blow(game: AssemblyMinigame, charge: float) -> void:
	game.set_aim(game.handle_top())
	game.hold_hammer()
	_run(game, game.hammer.seconds_to(charge))
	game.release_hammer()
	_run(game, game.cfg.recover_seconds + 0.05)


func _run(game: AssemblyMinigame, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		game.advance(1.0 / 60.0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved ", path)
