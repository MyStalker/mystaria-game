extends Node
## Screenshots of the assembly minigame. Needs a display; on Linux use xvfb-run.
##   godot --path . res://tests/capture_assembly.tscn -- --out=/tmp/assembly
##   add --size=1920x1080 for another window size (default 1280x720)
## Writes <out>_haft.png (pickaxe, hammer pulled half back), <out>_haft_full.png (fully back),
## <out>_haft_swing.png (half way down the swing), <out>_lean.png (leaning handle, the hammer
## moved over its top), <out>_tang.png (shovel on its tang, charging) and <out>_tang_swing.png.

const DEF := preload("res://features/crafting/minigames/assembly/minigame.tres")


func _ready() -> void:
	var out := "user://assembly"
	var win := Vector2i(1280, 720)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--size="):
			var wh := arg.trim_prefix("--size=").split("x")
			win = Vector2i(int(wh[0]), int(wh[1]))
	get_window().size = win
	await _frames(2)
	var game := _open(&"boughsteel_pickaxe")
	_blow(game, 1.0)
	_blow(game, 1.0)
	game.set_aim(game.handle_top() - game.drift_offset())
	game.hold_hammer()
	_run(game, game.hammer.seconds_to(0.5))
	await _frames(3)
	_shot(out + "_haft.png")
	_run(game, game.hammer.fill_seconds)
	await _frames(3)
	_shot(out + "_haft_full.png")
	game.set_aim(game.handle_top() - game.drift_offset())
	game.release_hammer()
	_run(game, game.cfg.swing_seconds * 0.5)
	await _frames(3)
	_shot(out + "_haft_swing.png")
	_run(game, game.cfg.recover_seconds + game.cfg.swing_seconds)
	# Leaning handle with the hammer moved over its top: the hammer tilts around the handle.
	game.tilt = 8.0
	game.set_aim(game.handle_top())
	await _frames(3)
	_shot(out + "_lean.png")
	game.queue_free()

	game = _open(&"boughsteel_shovel")
	_blow(game, 1.0)
	_blow(game, 1.0)
	game.set_aim(game.handle_top() - game.drift_offset())
	game.hold_hammer()
	_run(game, game.hammer.seconds_to(0.7))
	await _frames(3)
	_shot(out + "_tang.png")
	game.set_aim(game.handle_top() - game.drift_offset())
	game.release_hammer()
	_run(game, game.cfg.swing_seconds * 0.5)
	await _frames(3)
	_shot(out + "_tang_swing.png")
	get_tree().quit()


func _open(recipe: StringName) -> AssemblyMinigame:
	var ctx := CraftBench.context(recipe, &"assemble", {"kit_grade": CraftGrade.C, "station_tier": &"low", "seed": 7})
	var game := CraftBench.open(DEF.scene, ctx, self) as AssemblyMinigame
	game.size = get_viewport().get_visible_rect().size
	return game


func _blow(game: AssemblyMinigame, charge: float) -> void:
	game.set_aim(game.handle_top() - game.drift_offset())
	game.hold_hammer()
	_run(game, game.hammer.seconds_to(charge) + 0.02)
	game.set_aim(game.handle_top() - game.drift_offset())
	game.release_hammer()
	_run(game, game.cfg.swing_seconds + game.cfg.recover_seconds + 0.05)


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
